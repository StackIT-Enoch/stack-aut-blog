locals {
  RUNNER          = "blog"
  ORGANIZATION    = data.aws_ssm_parameter.organization.value
  ROLE_NAME       = data.aws_ssm_parameter.role_name.value
  GIT_REPO        = data.aws_ssm_parameter.git_repo.value
  GIT_REPO_BRANCH = "v1.1.0"
  INSTANCE_ROLE   = data.aws_ssm_parameter.instanceProfile.value
}
