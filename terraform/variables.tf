# AWS deployment region
variable "aws_region" {
  description = "AWS region used to deploy infrastructure"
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

# Kubernetes application domain
variable "domain_name" {
  description = "Public DNS domain for Kubernetes applications"
  type        = string
}