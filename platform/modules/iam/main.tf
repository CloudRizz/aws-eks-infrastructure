# Retrieve the current AWS partition
data "aws_partition" "current" {}

# Allow EKS Pod Identity to assume controller IAM roles
data "aws_iam_policy_document" "pod_identity_assume_role" {
  statement {
    effect = "Allow"

    actions = [
      "sts:AssumeRole",
      "sts:TagSession"
    ]

    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

# Create a dedicated IAM role for each controller
resource "aws_iam_role" "controllers" {
  for_each = local.controllers

  name               = "${var.name_prefix}-${each.key}"
  assume_role_policy = data.aws_iam_policy_document.pod_identity_assume_role.json
}

# Associate controller service accounts with IAM roles
resource "aws_eks_pod_identity_association" "controllers" {
  for_each = local.controllers

  cluster_name    = var.cluster_name
  namespace       = each.value.namespace
  service_account = each.value.service_account
  role_arn        = aws_iam_role.controllers[each.key].arn
}
