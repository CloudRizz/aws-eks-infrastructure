# Receive the shared resource naming prefix
variable "name_prefix" {
  description = "Naming prefix for EKS resources"
  type        = string
}

# Receive the VPC identifier
variable "vpc_id" {
  description = "ID of the VPC hosting the EKS cluster"
  type        = string
}

# Receive private subnet identifiers
variable "subnet_ids" {
  description = "Private subnets used by the EKS cluster"
  type        = list(string)
}

# Define the EKS module input contract
variable "config" {
  description = "EKS cluster and worker node configuration"

  type = object({
    kubernetes_version  = string
    instance_types      = list(string)
    min_size            = number
    max_size            = number
    desired_size        = number
    disk_size           = number
    public_access_cidrs = list(string)
  })

  validation {
    condition = (
      var.config.min_size >= 1 &&
      var.config.min_size <= var.config.desired_size &&
      var.config.desired_size <= var.config.max_size
    )
    error_message = "Node group sizes must satisfy minimum <= desired <= maximum."
  }

  validation {
    condition = (
      length(var.config.public_access_cidrs) > 0 &&
      alltrue([
        for cidr in var.config.public_access_cidrs :
        can(cidrnetmask(cidr)) && endswith(cidr, "/32")
      ])
    )
    error_message = "Public endpoint access must use specific IPv4 /32 addresses."
  }
}

# Receive the EBS CSI workload IAM role
variable "ebs_csi_role_arn" {
  description = "IAM role ARN for the EBS CSI driver"
  type        = string
}