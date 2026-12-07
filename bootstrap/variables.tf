# AWS deployment region
variable "aws_region" {
  description = "AWS region used by the project"
  type        = string
  default     = "eu-west-2"
}

# Project identifier
variable "project_name" {
  description = "Name of the infrastructure project"
  type        = string
  default     = "eks-infra"
}

# Deployment environment
variable "environment" {
  description = "Deployment environment identifier"
  type        = string
  default     = "dev"
}

# Existing parent DNS domain
variable "parent_domain" {
  description = "Existing public Route 53 parent domain"
  type        = string
}

# Dedicated application domain
variable "subdomain" {
  description = "Dedicated subdomain for Kubernetes applications"
  type        = string
}