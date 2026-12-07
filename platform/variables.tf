# AWS deployment region
variable "aws_region" {
  description = "AWS region hosting the EKS cluster"
  type        = string
}

# Project identifier
variable "project_name" {
  description = "Name of the infrastructure project"
  type        = string
}

# Deployment environment
variable "environment" {
  description = "Deployment environment identifier"
  type        = string
}

# Delegated application domain
variable "domain_name" {
  description = "Platform domain name"
  type        = string
}