terraform {
  required_version = ">= 1.6.0"
  # Bootstrap the state bucket separately, then uncomment and configure this.
  # backend "s3" {
  #   bucket         = "dv-akim-shakirov-0873-tf-state"
  #   key            = "campus-platform/terraform.tfstate"
  #   region         = "us-east-1"
  #   encrypt        = true
  #   use_lockfile   = true
  # }
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region  = var.aws_region
  profile = var.aws_cli_profile
  default_tags { tags = { Project = var.resource_prefix, ManagedBy = "terraform" } }
}
