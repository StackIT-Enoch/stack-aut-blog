# stack-Instance

This stack provisions the compute and load-balancing layer for a WordPress blog running on Amazon Linux 2023. An Application Load Balancer fronts an auto-scaling fleet of EC2 instances, each booted with a user-data script that wires up EFS-backed shared storage, a LAMP stack, and a WordPress site that reads its database credentials from SSM Parameter Store.

This stack is the runtime tier — it assumes the network (VPC, subnets, security groups), data tier (RDS, EFS), IAM instance profile, and SSM parameters for the database already exist in the target account.

---

## Architecture Overview

```
                          Application Load Balancer (public, HTTP:80)
                                          │
                                          ▼
                                  Target Group (HTTP:80)
                                          │
                          ┌───────────────┼───────────────┐
                          ▼               ▼               ▼
                       EC2 #1          EC2 #2          EC2 #3   ← Auto Scaling Group (1–3)
                          │               │               │       (AL2023, t2.micro, launch template)
                          └───────────────┼───────────────┘
                                          ▼
                          /var/www/html ← EFS mount (shared WordPress files)
                          /u01 … /u0N   ← LVM volumes carved from attached EBS disks
                                          │
                                          ▼
                                  RDS (MariaDB)  ← creds from SSM Parameter Store
```

The LB's DNS name is published to SSM (`/stack/blog/lb_dns`) so that the user-data script — which runs *on the instance, after* the LB exists — can pick it up and update the `siteurl` / `home` fields in WordPress to match.

All resources follow the naming convention:
`tf-{RUNNER}-{ORGANIZATION}-{purpose}`

---

## Load Balancer (`load-balancer.tf`)

### Target Group — `tf-{RUNNER}-{ORGANIZATION}-tg`

An HTTP target group on port 80, bound to the VPC. The ASG registers its instances against this target group; the LB then health-checks and routes traffic through it.

### Application Load Balancer — `tf-{RUNNER}-{ORGANIZATION}-lb`

A public-facing ALB (`internal = false`) spanning the subnets passed in via `subnet_ids`. The ALB needs at least two subnets in different availability zones — the variable defaults to six subnets, giving multi-AZ coverage for free.

`ip_address_type = "ipv4"` keeps this LB IPv4-only. Switch to `dualstack` if you need to serve IPv6 clients.

### Listener

A single HTTP listener on port 80 forwards all incoming traffic to the target group. No TLS termination is configured here — for a production site you'd add a 443 listener with an ACM certificate, and ideally redirect 80 → 443.

---

## Launch Template (`launch-template.tf`)

### Launch Template — `tf-{RUNNER}-{ORGANIZATION}-lt`

The blueprint that every instance in the ASG is launched from. Lives in its own file so the EBS block-device mappings are easy to find and tune independently of the ASG.

| Setting | Value | Why |
|---|---|---|
| `image_id` | `ami-0236922087fa98b6e` | Amazon Linux 2023 — `dnf`-based, matches the user-data script's package commands. |
| `instance_type` | `t2.micro` | Burstable, free-tier eligible. Fine for a small blog; bump up for sustained load. |
| `key_name` | `dev-servers` | SSH key pair — for debugging via SSH when needed. |
| `iam_instance_profile` | `arn:...:instance-profile/instanceRole` | Grants the instance permission to read SSM parameters and mount EFS. |
| `associate_public_ip_address` | `true` | Required so each instance can reach `api.wordpress.org`, GitHub, and AWS APIs during bootstrap. |
| `user_data` | `filebase64("user-data/user-data.sh")` | The bootstrap script. Base64-encoded as the AWS API expects. |

The instance profile (`instanceRole`) is provisioned outside this stack — it must grant `ssm:GetParameter` on `/stack/blog/*` and permission to mount the EFS filesystem.

### Block Device Mappings

The template attaches one root volume and four extra data volumes:

| Device | Size | Type | Purpose |
|---|---|---|---|
| `/dev/xvda` | 8 GiB | gp3 | Root volume (AL2023). |
| `/dev/sdb` | 8 GiB | gp3 | Data disk — picked up by the user-data LVM step. |
| `/dev/sdc` | 8 GiB | gp3 | Data disk — picked up by the user-data LVM step. |
| `/dev/sdd` | 8 GiB | gp3 | Data disk — picked up by the user-data LVM step. |
| `/dev/sde` | 8 GiB | gp3 | Data disk — picked up by the user-data LVM step. |

All volumes are `gp3` at 3000 IOPS / 125 MB/s throughput and have `delete_on_termination = true` so they don't outlive the instance. `encrypted = false` today — flip to `true` (and supply a KMS key) before this carries anything sensitive.

The four extra disks are intentionally non-root so the LVM step in user-data can discover them generically (`lsblk` excluding `xvda`) — adding or removing a disk in this file flows through to the volume group without script edits.

---

## Auto Scaling (`auto-scaling.tf`)

### Auto Scaling Group — `tf-{RUNNER}-{ORGANIZATION}-asg`

| Setting | Value | Why |
|---|---|---|
| `min_size` / `max_size` / `desired_capacity` | `1` / `3` / `1` | Starts with one instance, can scale to three. No scaling policies are attached, so scaling is manual today — adjust `desired_capacity` to grow the fleet. |
| `health_check_type` | `ELB` | Health is determined by the ALB's target group health checks, not just EC2 status. An instance that's running but failing HTTP requests gets replaced. |
| `health_check_grace_period` | `300` seconds | Gives the user-data script five minutes to install packages, mount EFS, and start httpd before the LB starts judging instance health. The script genuinely needs this time. |
| `force_delete` | `true` | Allows `terraform destroy` to remove the ASG even if instances are still terminating. Convenient for dev — avoid in production. |
| `vpc_zone_identifier` | `var.subnet_ids` | Spreads instances across the same subnets the LB serves, keeping traffic within-AZ where possible. |
| `target_group_arns` | ALB target group | Auto-registration: new instances are added to the LB target group on launch. |

The ASG depends on the SSM parameter `lb_dns`, which itself depends on the LB. This ensures the LB DNS is published *before* any instance launches and tries to read it from user-data.

> **Note:** The `load_balancers` field is set alongside `target_group_arns`, but `load_balancers` is for the legacy Classic Load Balancer attachment — for ALBs, only `target_group_arns` is needed. The line is harmless but redundant.

---

## SSM Parameter (`parameter.tf`)

A single SSM parameter is created in this stack:

| Name | Value | Consumer |
|---|---|---|
| `/stack/blog/lb_dns` | `aws_lb.tf-lb.dns_name` | The user-data script, which reads it to update WordPress's `siteurl` and `home` fields. |

The other parameters the user-data script reads (`/stack/blog/username`, `password`, `hostname`, `dbname`) are expected to already exist — they're owned by the data-tier stack that provisions RDS.

---

## User-Data Bootstrap (`user-data/user-data.sh`)

This is the heaviest piece of this stack and where most failure modes show up. The script runs once per instance launch and brings the host from a bare AL2023 AMI to a fully configured WordPress node.

### What it does, in order:

1. **Logs everything** to `/var/log/lamp_dep_script.log` via `exec > >(tee ...)` so the entire run is captured for debugging.
2. **Reads secrets from SSM** — DB username, password, hostname, database name, and the LB DNS. No secrets are baked into the AMI or the template.
3. **Fetches WordPress salts** from `api.wordpress.org/secret-key/1.1/salt/` — these get injected into `wp-config.php` to make session/cookie hashing unique per deployment.
4. **Mounts EFS** at `/var/www/html` via `nfs4`. The mount entry is added to `/etc/fstab` so it persists across reboots. The region is discovered from IMDSv2 (token-based metadata) rather than being hardcoded.
5. **Partitions and mounts attached EBS volumes via LVM** — installs `lvm2`, discovers every non-root disk with `lsblk` (filtering out `xvda`), creates a single primary partition on each via scripted `fdisk`, runs `pvcreate` over all of them, builds a `stack_vg` volume group, then carves one 5 GiB logical volume per disk (`Lv_u01`, `Lv_u02`, …). Each LV is formatted `ext4` and mounted at `/u01`, `/u02`, … in sequence. A final `df` check confirms the mounts came up and aborts loudly if not.
6. **Installs the LAMP stack** — `httpd`, `php`, `mariadb105-server`, plus PHP extensions WordPress needs (`mysqli`, `mbstring`, `xml`, `gd`).
7. **Clones or skips the WordPress repo** — if EFS already has WordPress files (because another instance brought them up first), the clone is skipped. This is what makes the fleet horizontally scalable — only the first instance to boot does the clone work; the rest just mount and serve.
8. **Generates `wp-config.php`** — replaces placeholders (`database_name_here`, `username_here`, etc.) with the SSM-sourced values, removes the WP placeholder salt block, and inserts the fresh salts from step 3.
9. **Enables `.htaccess` overrides** by flipping `AllowOverride None` → `AllowOverride All` on line 156 of `httpd.conf`. WordPress permalinks need this.
10. **Fixes ownership and permissions** on `/var/www` — adds `ec2-user` to the `apache` group, sets directory bits to `2775` (setgid, so new files inherit group), and file bits to `0664`.
11. **Starts and enables services** — `httpd`, `mariadb`, `php-fpm`. `systemctl enable` ensures they come back after a reboot.
12. **Reconciles WordPress URLs with the LB DNS** — connects to the RDS instance, reads the current `siteurl` and `home` values from `wp_options`, and if they don't match the LB DNS, updates them. This is what allows the blog to be served from a fresh LB DNS without manually editing the database after every redeploy.

### Why this design

EFS is the key to making the ASG actually horizontal. Without shared storage, every instance would clone a fresh copy of the repo and have its own `wp-config.php`, uploads, and plugin state — and a user uploading an image on instance A wouldn't see it from instance B. With EFS mounted at `/var/www/html`, all instances serve the same files, so any instance can handle any request.

The "check first, then clone" pattern in step 7 also means the script is **idempotent across instance launches** — re-running it on a fresh instance doesn't blow away the existing site.

The EBS+LVM step (5) is deliberately **disk-count-agnostic**: it discovers attached non-root disks at runtime rather than referencing them by name. Adding or removing a `block_device_mappings` entry in `launch-template.tf` automatically grows or shrinks the volume group on the next instance launch — no script edit required. The volumes are local to each instance (not shared like EFS), so they're suited for per-host scratch, logs, or caches rather than WordPress content.

---

## Variables (`vars.tf`)

| Variable | Default | Notes |
|---|---|---|
| `ACCOUNT_ID` | — | Required. Used to build the `assume_role` ARN in the provider. |
| `ROLE_NAME` | — | Required. The IAM role Terraform assumes in the target account. |
| `AWS_REGION` | `us-east-1` | Where the LB, ASG, and EC2 instances are created. Must match the region of the referenced VPC, subnets, EFS, and RDS. |
| `RUNNER` | — | Required. Embedded in every resource name. |
| `ORGANIZATION` | — | Required. Embedded in every resource name. |
| `subnet_ids` | List of 6 subnet IDs | Used by both the ALB and the ASG. Must be in the same VPC as `security_group_ids`. |
| `security_group_ids` | List of 3 SG IDs | Attached to both the ALB and instances. Must allow 80 in from the world (for the LB) and 80 in from the LB SG (for instances). |
| `usage` | `general` | Applied as the `Purpose` default tag. |
| `ENVIRONMENT` | `Development` | Applied as the `Environment` default tag. |
| `ManagedBy` | `terraform` | Applied as the `ManagedBy` default tag. |

The VPC ID itself (`vpc-0513533f2f1efbfbd`) is currently **hardcoded** in `load-balancer.tf` rather than being a variable — a likely cleanup target before this stack is used in another account or environment.

---
