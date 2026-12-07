# Provision the managed Kubernetes cluster
module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "21.29.0"

  # Configure cluster identity and Kubernetes version
  name               = "${var.name_prefix}-eks"
  kubernetes_version = var.config.kubernetes_version

  # Connect the cluster to the private network
  vpc_id     = var.vpc_id
  subnet_ids = var.subnet_ids

  # Restrict public API access and enable private connectivity
  endpoint_public_access       = true
  endpoint_private_access      = true
  endpoint_public_access_cidrs = var.config.public_access_cidrs

  # Manage cluster access through the EKS API
  authentication_mode                      = "API"
  enable_cluster_creator_admin_permissions = true

  # Use AWS-owned encryption instead of a customer-managed key
  create_kms_key    = false
  encryption_config = null

  # Use EKS Pod Identity instead of IRSA
  enable_irsa = false

  # Avoid extended Kubernetes support charges
  upgrade_policy = {
    support_type = "STANDARD"
  }

  # Allow destruction of the environment
  deletion_protection = false

  # Enable control plane logging
  enabled_log_types = [
    "api",
    "audit",
    "authenticator",
    "controllerManager",
    "scheduler"
  ]

  # Configure control plane log retention
  cloudwatch_log_group_retention_in_days = 7

  # Install foundational Kubernetes managed add-ons
  addons = local.cluster_addons

  # Provision the managed EC2 worker group
  eks_managed_node_groups = {
    general = {
      name = "${var.name_prefix}-general"
      # Configure a concise worker IAM role name
      iam_role_name            = "${var.name_prefix}-node"
      iam_role_use_name_prefix = false

      ami_type       = "AL2023_x86_64_STANDARD"
      capacity_type  = "ON_DEMAND"
      instance_types = var.config.instance_types

      # Configure worker capacity
      min_size     = var.config.min_size
      max_size     = var.config.max_size
      desired_size = var.config.desired_size

      # Use a custom launch template for worker security
      create_launch_template     = true
      use_custom_launch_template = true

      # Configure encrypted worker root volumes
      block_device_mappings = {
        root = {
          device_name = "/dev/xvda"

          ebs = {
            volume_size           = var.config.disk_size
            volume_type           = "gp3"
            encrypted             = true
            delete_on_termination = true
          }
        }
      }

      # Enforce IMDSv2 for instance metadata access
      metadata_options = {
        http_endpoint               = "enabled"
        http_tokens                 = "required"
        http_put_response_hop_limit = 1
      }

      # Limit simultaneous worker disruption during updates
      update_config = {
        max_unavailable = 1
      }
    }
  }
}
