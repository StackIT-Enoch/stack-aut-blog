variable "vpc_id" {
  type    = string
  default = "vpc-0513533f2f1efbfbd"
}

variable "subnet_ids" {
  type = list(string)
  default = [
    "subnet-07a021dfabf71422e",
    "subnet-0f94b3f479d10969b",
    "subnet-0409a8d26bb694cff",
    "subnet-028decafe31ca2549",
    "subnet-0cd407c60e5fc2301",
    "subnet-004ef57820b789ae3"
  ]
}

variable "security_group_ids" {
  type = list(string)
  default = [
    "sg-09d9ba12d1d08e1ef",
    "sg-03807845ea2b3747e",
    "sg-06be5f1640c2d75d8"
  ]
}

variable "db_security_group_ids" {
  type = list(string)
  default = [
    "sg-0ed5c322a55773a3e",
    "sg-03161ce36e603a64a"
  ]
}

variable "AWS_REGION" {
  type    = string
  default = "us-east-1"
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