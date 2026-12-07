# Configure the AWS provider and standard resource tags
provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
      Component   = "infrastructure"
    }
  }
}
