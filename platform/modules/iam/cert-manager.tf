# Define permissions for Route 53 DNS-01 challenges
data "aws_iam_policy_document" "cert_manager" {
  statement {
    sid    = "ManageChallengeRecords"
    effect = "Allow"

    actions = [
      "route53:ChangeResourceRecordSets",
      "route53:ListResourceRecordSets"
    ]

    resources = [local.hosted_zone_arn]
  }

  statement {
    sid       = "CheckDNSChanges"
    effect    = "Allow"
    actions   = ["route53:GetChange"]
    resources = ["arn:${data.aws_partition.current.partition}:route53:::change/*"]
  }
}

# Attach DNS challenge permissions to the cert-manager role
resource "aws_iam_role_policy" "cert_manager" {
  name   = "${var.name_prefix}-cert-manager"
  role   = aws_iam_role.controllers["cert-manager"].name
  policy = data.aws_iam_policy_document.cert_manager.json
}
