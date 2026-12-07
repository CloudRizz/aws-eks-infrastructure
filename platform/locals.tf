locals {
  # Generate consistent resource names
  name_prefix = "${var.project_name}-${var.environment}"

  # Derive the EKS cluster name
  cluster_name = "${local.name_prefix}-eks"
}
