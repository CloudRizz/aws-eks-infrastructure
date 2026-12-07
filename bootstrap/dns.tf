# Retrieve the existing parent hosted zone
data "aws_route53_zone" "parent" {
  name         = var.parent_domain
  private_zone = false
}

# Create a dedicated application hosted zone
resource "aws_route53_zone" "labs" {
  name          = var.subdomain
  comment       = "Dedicated DNS zone for Kubernetes applications"
  force_destroy = false
}

# Delegate the application subdomain
resource "aws_route53_record" "labs_delegation" {
  zone_id = data.aws_route53_zone.parent.zone_id
  name    = var.subdomain
  type    = "NS"
  ttl     = 300

  records = aws_route53_zone.labs.name_servers

  allow_overwrite = false
}