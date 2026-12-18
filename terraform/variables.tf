variable "aws_region" {
  type    = string
  default = "eu-central-1"
}
variable "resource_prefix" {
  type    = string
  default = "dv-akim-shakirov-0873"
}
variable "vpc_cidr" {
  type    = string
  default = "10.76.0.0/16"
}
variable "public_subnet_cidr" {
  type    = string
  default = "10.76.1.0/24"
}
variable "private_subnet_cidr" {
  type    = string
  default = "10.76.2.0/24"
}
variable "instance_type" {
  type    = string
  default = "t3.small"
}
variable "nat_instance_type" {
  type    = string
  default = "t3.small"
}
variable "use_existing_instance_profile" {
  type    = bool
  default = false
}
variable "admin_cidr" {
  type        = string
  default     = ""
  description = "Optional administrator CIDR for SSH; empty disables SSH."
}
variable "key_name" {
  type    = string
  default = null
}

variable "github_repository_subject" {
  type        = string
  default     = "repo:EQZD@68696155/dv-akim-shakirov-0873-campus-platform@1494937900"
  description = "Immutable GitHub OIDC subject prefix for this owner and repository."
}
variable "aws_cli_profile" {
  type        = string
  default     = "css4003"
  description = "AWS CLI profile used by the Terraform monitoring provisioner to run Kubernetes apply/delete through SSM."
}
