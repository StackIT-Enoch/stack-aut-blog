# stack-aut-blog

Terraform stack that provisions the compute and load-balancing layer for a
WordPress blog on AWS. An Application Load Balancer fronts an auto-scaling
fleet of EC2 instances (Amazon Linux 2023), each bootstrapped via user-data
into a LAMP host that shares `/var/www/html` over EFS and talks to an RDS
MySQL database restored from a snapshot.

This is the **runtime tier** — it assumes the network (VPC, subnets, security
groups), IAM instance profile, and SSM parameters referenced below already
exist in the target account.

## Architecture

```
                    Application Load Balancer (public, HTTP:80)
                                    │
                            Target Group (HTTP:80)
                                    │
                ┌───────────────────┼───────────────────┐
                ▼                   ▼                   ▼
             EC2 #1              EC2 #2              EC2 #3   ← Auto Scaling Group (1-3, t2.micro)
                │                   │                   │        target-tracking on CPU (80%)
                └───────────────────┼───────────────────┘
                                    ▼
                    /var/www/html ← EFS mount (shared WordPress files)
                                    │
                                    ▼
                          RDS MySQL (restored from `blog-snapshot`)

Route 53: blog.stack-enoch.com  →  CNAME  →  ALB DNS name
```

Each instance's user-data script (`scripts/user-data.sh`) mounts EFS, clones
the WordPress site content from git, writes `wp-config.php` from SSM-sourced
DB credentials, installs WP-CLI, forces login on the site, and points
`siteurl`/`home` at the load balancer's DNS name.

## Repository layout

| File | Purpose |
|---|---|
| `provider.tf`, `versions.tf` | AWS provider (with a second aliased provider for the domain account) and the S3 remote backend |
| `vars.tf` | Input variables — VPC, subnets, security groups, region, tags |
| `data.tf` | Data sources: SSM parameters (db/org/role/repo/instance profile), running ASG instances, latest custom AMI |
| `locals.tf` | Derived values (`RUNNER`, `ORGANIZATION`, `GIT_REPO`, etc.) pulled from SSM |
| `rds.tf` | RDS MySQL instance restored from the latest `blog-snapshot` |
| `launch-template.tf` | EC2 launch template — AMI, instance type, IAM profile, rendered user-data |
| `ec2.tf` | EFS filesystem + mount targets, ALB, target group, listener, Auto Scaling Group, CPU scaling policy |
| `route53.tf` | CNAME record (`blog.stack-enoch.com`) pointing at the ALB |
| `outputs.tf` | Public blog URL and instance IPs |
| `scripts/user-data.sh` | Instance bootstrap script (EFS mount, WordPress config, WP-CLI setup) |
| `Jenkinsfile` | CI/CD pipeline: AI source-code/secret audit, `terraform init/plan/apply/destroy`, Slack notifications |
| `docs/` | Versioned design notes and incident write-ups for this stack (see below) |

## Prerequisites

- Terraform >= 0.12 (pipeline uses 1.10)
- AWS credentials for the `stackprog-dev` profile, plus an assumable role in
  the domain account for the Route 53 record
- Pre-existing SSM parameters: `/stack/blog/dbname`, `/stack/blog/password`,
  `/stack/blog/username`, `/stack/blog/repo`, `/stack/orgname`,
  `/stack/role`, `/stack/instanceProfile`
- An RDS snapshot named `blog-snapshot` to restore from
- A custom AMI in the account referenced by `ami_owner_account_id`, tagged
  `ami-stack-*`

## Usage

```bash
terraform init
terraform plan -out=tfplan
terraform apply tfplan

# tear down
terraform plan -destroy -out=tfplan
terraform apply tfplan
```

In CI, this is driven by the `Jenkinsfile`, which runs an AI-assisted
secret/syntax scan before `apply`, then `init` → `plan` → `apply`/`destroy`
with Slack notifications at each stage.

## Docs

See [`docs/`](docs/) for the fuller architecture write-up
(`STACK-Instance.md`) and versioned notes on how the stack evolved:
initial deployment, RDS-from-snapshot, EBS/LVM volumes, the login-page
lockdown, CPU autoscaling, an ASG-loop incident, and the Jenkins CI/CD
pipeline.

## Outputs

- `blog_url` — public URL for the blog (`http://blog.stack-enoch.com`)
- `instance_ips` — public IPs of the running ASG instances
