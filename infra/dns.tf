locals {
  has_custom_domain   = var.domain_name != ""
  use_route53         = local.has_custom_domain && var.dns_provider == "route53"
  create_route53_zone = local.use_route53 && var.existing_route53_zone_id == ""
  use_external_dns    = local.has_custom_domain && var.dns_provider == "external"
  domain_aliases = local.has_custom_domain ? (
    var.include_www ? [var.domain_name, "www.${var.domain_name}"] : [var.domain_name]
  ) : []
  route53_zone_id = local.use_route53 ? (
    local.create_route53_zone
    ? aws_route53_zone.portfolio[0].zone_id
    : data.aws_route53_zone.existing[0].zone_id
  ) : ""
  route53_zone_arn = local.use_route53 ? (
    local.create_route53_zone
    ? aws_route53_zone.portfolio[0].arn
    : data.aws_route53_zone.existing[0].arn
  ) : ""
}

# Route 53 Hosted Zone (covered at $0/month when bundled into the CloudFront
# Flat-Rate FREE plan in the same AWS account).
resource "aws_route53_zone" "portfolio" {
  count = local.create_route53_zone ? 1 : 0
  name  = var.domain_name

  lifecycle {
    prevent_destroy = true
  }
}

data "aws_route53_zone" "existing" {
  count   = local.use_route53 && var.existing_route53_zone_id != "" ? 1 : 0
  zone_id = var.existing_route53_zone_id
}

# Free public TLS certificate in us-east-1 (required by CloudFront).
resource "aws_acm_certificate" "portfolio" {
  count    = local.has_custom_domain ? 1 : 0
  provider = aws.us_east_1

  domain_name               = var.domain_name
  subject_alternative_names = var.include_www ? ["www.${var.domain_name}"] : []
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

# Automatic DNS validation when Route 53 manages the zone.
resource "aws_route53_record" "acm_validation" {
  for_each = local.use_route53 ? {
    for dvo in aws_acm_certificate.portfolio[0].domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      type   = dvo.resource_record_type
      record = dvo.resource_record_value
    }
  } : {}

  zone_id         = local.route53_zone_id
  name            = each.value.name
  type            = each.value.type
  ttl             = 60
  records         = [each.value.record]
  allow_overwrite = true
}

resource "aws_acm_certificate_validation" "portfolio" {
  count    = local.has_custom_domain ? 1 : 0
  provider = aws.us_east_1

  certificate_arn = aws_acm_certificate.portfolio[0].arn
  validation_record_fqdns = local.use_route53 ? [
    for record in aws_route53_record.acm_validation : record.fqdn
  ] : null
}

# IPv4 (A) and IPv6 (AAAA) Alias records pointing to CloudFront when using Route 53.
resource "aws_route53_record" "cloudfront_a" {
  for_each = local.use_route53 ? toset(local.domain_aliases) : toset([])

  zone_id = local.route53_zone_id
  name    = each.value
  type    = "A"

  alias {
    name                   = aws_cloudfront_distribution.portfolio.domain_name
    zone_id                = aws_cloudfront_distribution.portfolio.hosted_zone_id
    evaluate_target_health = false
  }
}

resource "aws_route53_record" "cloudfront_aaaa" {
  for_each = local.use_route53 ? toset(local.domain_aliases) : toset([])

  zone_id = local.route53_zone_id
  name    = each.value
  type    = "AAAA"

  alias {
    name                   = aws_cloudfront_distribution.portfolio.domain_name
    zone_id                = aws_cloudfront_distribution.portfolio.hosted_zone_id
    evaluate_target_health = false
  }
}
