# Resource naming prefix
variable "name_prefix" {
  description = "Prefix used for IAM resource names"
  type        = string
}

# EKS cluster receiving Pod Identity associations
variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
}

# Hosted zone accessible by DNS controllers
variable "hosted_zone_id" {
  description = "Delegated Route 53 hosted zone ID"
  type        = string
}
