# Discover available standard availability zones
data "aws_availability_zones" "available" {
  state = "available"

  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

# Provision VPC and supporting networking resources
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.8.0"

  name = "${var.name_prefix}-vpc"
  cidr = var.config.cidr

  # Configure availability zones and subnets
  azs             = local.azs
  public_subnets  = local.public_subnets
  private_subnets = local.private_subnets

  # Configure outbound internet connectivity
  create_igw             = true
  enable_nat_gateway     = var.config.enable_nat_gateway
  single_nat_gateway     = var.config.single_nat_gateway
  one_nat_gateway_per_az = false

  # Enable VPC DNS resolution
  enable_dns_support   = true
  enable_dns_hostnames = true

  # Prevent automatic public IP assignment
  map_public_ip_on_launch = false

  # Restrict the default security group
  manage_default_security_group  = true
  default_security_group_ingress = []
  default_security_group_egress  = []

  # Enable public load balancer subnet discovery
  public_subnet_tags = {
    "kubernetes.io/role/elb" = "1"
  }

  # Enable internal load balancer subnet discovery
  private_subnet_tags = {
    "kubernetes.io/role/internal-elb" = "1"
  }
}
