data "aws_ssm_parameter" "dbname" {
  name = "/stack/blog/dbname"
}

data "aws_ssm_parameter" "password" {
  name            = "/stack/blog/password"
  with_decryption = true
}

data "aws_ssm_parameter" "username" {
  name = "/stack/blog/username"
}

data "aws_ssm_parameter" "cw-config" {
  name = "AmazonCloudWatch-linux"
}

data "aws_ssm_parameter" "organization" {
  name = "/stack/orgname"
}

data "aws_ssm_parameter" "role_name" {
  name = "/stack/role"
}

data "aws_ssm_parameter" "git_repo" {
  name = "/stack/blog/repo"
}

data "aws_ssm_parameter" "instanceProfile" {
  name = "/stack/instanceProfile"
}

data "aws_instances" "asg_nodes" {
  instance_state_names = ["running"]

  filter {
    name   = "tag:aws:autoscaling:groupName"
    values = [aws_autoscaling_group.tf-asg.name]
  }
}

# data "aws_ssm_parameter" "al2023_ami" {
#   name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
# }

data "aws_ami" "stack" {
  owners      = [var.ami_owner_account_id]
  most_recent = true

  filter {
    name   = "name"
    values = ["ami-stack-*"]
  }
}

data "aws_route53_zone" "root-domain" {
  name         = "blog.stack-enoch.com"
  private_zone = false
}