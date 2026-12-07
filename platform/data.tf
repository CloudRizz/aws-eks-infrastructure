# Retrieve the existing EKS cluster
data "aws_eks_cluster" "current" {
  name = local.cluster_name
}

# Retrieve the delegated public hosted zone
data "aws_route53_zone" "platform" {
  name         = var.domain_name
  private_zone = false
}
