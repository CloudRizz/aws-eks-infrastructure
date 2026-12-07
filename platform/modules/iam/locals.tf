locals {
  # Define controllers requiring AWS permissions
  controllers = {
    load-balancer = {
      namespace       = "kube-system"
      service_account = "aws-load-balancer-controller"
    }

    cert-manager = {
      namespace       = "cert-manager"
      service_account = "cert-manager"
    }

    external-dns = {
      namespace       = "external-dns"
      service_account = "external-dns"
    }
  }

  # Construct the delegated hosted zone ARN
  hosted_zone_arn = "arn:${data.aws_partition.current.partition}:route53:::hostedzone/${var.hosted_zone_id}"
}
