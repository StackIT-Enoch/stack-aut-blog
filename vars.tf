variable "AWS_REGION" {
  type    = string
  default = "us-east-1"
}

variable "availability_zones" {
  type    = set(string)
  default = ["us-east-1a", "us-east-1b"]
}

variable "key_name" {
  description = "Key pair name for EC2 instances"
  type        = string
  default     = "dev-servers"
}

variable "admin_emails" {
  type = set(string)
  default = [
    "enochayanwale@outlook.com",
    "awsenoch@gmail.com"
  ]
}

variable "usage" {
  type    = string
  default = "general"
}

variable "ENVIRONMENT" {
  type    = string
  default = "Development"
}

variable "ManagedBy" {
  default = "terraform"
}

variable "ami_owner_account_id" {
  type    = string
  default = "604175034089"
}