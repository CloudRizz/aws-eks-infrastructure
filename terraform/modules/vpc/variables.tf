# Resource naming prefix inherited from the root module
variable "name_prefix" {
  description = "Naming prefix for networking resources"
  type        = string
}

# Define the networking module input contract
variable "config" {
  description = "VPC networking configuration"

  type = object({
    cidr               = string
    az_count           = number
    enable_nat_gateway = bool
    single_nat_gateway = bool
  })

  # Restrict deployment to supported availability zone counts
  validation {
    condition     = contains([2, 3], var.config.az_count)
    error_message = "The VPC must use two or three availability zones."
  }

  # Require an IPv4 /16 network for subnet allocation
  validation {
    condition = (
      can(cidrnetmask(var.config.cidr)) &&
      endswith(var.config.cidr, "/16")
    )
    error_message = "The VPC CIDR must be a valid IPv4 /16 network."
  }
}
