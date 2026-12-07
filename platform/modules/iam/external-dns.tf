# Define permissions for application DNS records
data "aws_iam_policy_document" "external_dns" {
  statement {
    sid    = "ManageApplicationRecords"
    effect = "Allow"

    actions = [
      "route53:ChangeResourceRecordSets",
      "route53:ListResourceRecordSets"
    ]

    resources = [local.hosted_zone_arn]
  }

  statement {
    sid    = "DiscoverHostedZones"
    effect = "Allow"

    actions = [
      "route53:ListHostedZones",
      "route53:ListTagsForResource"
    ]

    resources = ["*"]
  }
}

# Attach DNS management permissions to the ExternalDNS role
resource "aws_iam_role_policy" "external_dns" {
  name   = "${var.name_prefix}-external-dns"
  role   = aws_iam_role.controllers["external-dns"].name
  policy = data.aws_iam_policy_document.external_dns.json
}
