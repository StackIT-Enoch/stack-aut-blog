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

data "aws_ssm_parameter" "al2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

## Not using as AMZN Linux2 is not supported for this stack. Using AL2023 instead.
# data "aws_ami" "stack" {
#   owners     = [var.ami_owner_account_id]
#   name_regex = "^"

#   filter {
#     name   = "name"
#     values = ["ami-stack-5"]
#   }
# }