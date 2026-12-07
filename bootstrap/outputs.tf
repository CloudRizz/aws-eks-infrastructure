# Remote state bucket
output "state_bucket_name" {
  description = "S3 bucket used for Terraform remote state"
  value       = aws_s3_bucket.terraform_state.id
}

# AWS deployment region
output "aws_region" {
  description = "AWS region used by the project"
  value       = var.aws_region
}

# Project identifier
output "project_name" {
  description = "Name of the infrastructure project"
  value       = var.project_name
}

# Deployment environment
output "environment" {
  description = "Deployment environment identifier"
  value       = var.environment
}

# Child hosted zone ID
output "hosted_zone_id" {
  description = "Route 53 hosted zone ID for Kubernetes applications"
  value       = aws_route53_zone.labs.zone_id
}

# Application domain
output "domain_name" {
  description = "Domain used by Kubernetes applications"
  value       = aws_route53_zone.labs.name
}

# Parent domain
output "parent_domain" {
  description = "Existing parent DNS domain"
  value       = var.parent_domain
}

# Parent hosted zone ID
output "parent_hosted_zone_id" {
  description = "Existing parent Route 53 hosted zone ID"
  value       = data.aws_route53_zone.parent.zone_id
}

# AWS account identifier
output "aws_account_id" {
  description = "AWS account hosting the infrastructure"
  value       = data.aws_caller_identity.current.account_id
}

# Authoritative nameservers
output "name_servers" {
  description = "Authoritative nameservers for the child hosted zone"
  value       = aws_route53_zone.labs.name_servers
}
