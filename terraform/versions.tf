terraform {
  # Require Terraform with native S3 state locking support
  required_version = ">= 1.10.0, < 2.0.0"

  required_providers {
    # AWS provider for infrastructure provisioning
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
