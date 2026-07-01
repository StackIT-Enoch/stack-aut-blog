terraform {
  required_version = ">= 0.12"

  backend "s3" {
    bucket       = "enoch-tf-state-bucket"
    key          = "stack-Blog/terraform.tfstate"
    region       = "us-east-1"
    #profile      = "stackprog-dev"
    role_arn = "arn:aws:iam::524558748095:role/Engineer"
    # assume_role {
    #   role_arn = "arn:aws:iam::524558748095:role/Engineer"
    # }
    # use_lockfile = true
  }
}

