# Retrieve the current AWS partition
data "aws_partition" "current" {}

# Define the shared EKS Pod Identity trust policy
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
