# Expose the VPC identifier
output "vpc_id" {
  description = "ID of the provisioned VPC"
  value       = module.vpc.vpc_id
}

# Expose the public subnet identifiers
output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = module.vpc.public_subnets
}

# Expose the private subnet identifiers
output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = module.vpc.private_subnets
}

# Expose the selected availability zones
output "availability_zones" {
  description = "Availability zones used by the VPC"
  value       = local.azs
}

# Expose the VPC CIDR block
output "vpc_cidr_block" {
  description = "IPv4 CIDR block of the VPC"
  value       = module.vpc.vpc_cidr_block
}
