locals {
  # Select available zones dynamically
  azs = slice(
    sort(data.aws_availability_zones.available.names),
    0,
    var.config.az_count
  )

  # Generate public subnet CIDR blocks
  public_subnets = [
    for index in range(var.config.az_count) :
    cidrsubnet(var.config.cidr, 8, index)
  ]

  # Generate private subnet CIDR blocks
  private_subnets = [
    for index in range(var.config.az_count) :
    cidrsubnet(var.config.cidr, 8, index + 10)
  ]
}
