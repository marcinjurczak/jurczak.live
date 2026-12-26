# Dynamically resolve AWS managed policies (never hardcode UUIDs).
data "aws_cloudfront_cache_policy" "caching_optimized" {
  name = "Managed-CachingOptimized"
}

data "aws_cloudfront_response_headers_policy" "managed_security_headers" {
  name = "Managed-SecurityHeadersPolicy"
}

resource "aws_cloudfront_origin_access_control" "site" {
  name                              = "${var.project_name}-s3-oac"
  description                       = "Origin Access Control for private portfolio S3 bucket"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"

  lifecycle {
    create_before_destroy = true
  }
}

# Custom response headers policy is only supported on PAYG distributions
# (CloudFront Flat-Rate FREE tier requires AWS Managed-SecurityHeadersPolicy).
resource "aws_cloudfront_response_headers_policy" "security_headers" {
  count = var.enable_cloudfront_free_plan ? 0 : 1

  name    = "${var.project_name}-security-headers"
  comment = "Browser security headers tailored for the portfolio static site"

  security_headers_config {
    strict_transport_security {
      access_control_max_age_sec = 31536000
      include_subdomains         = true
      preload                    = true
      override                   = true
    }

    content_type_options {
      override = true
    }

    frame_options {
      frame_option = "DENY"
      override     = true
    }

    referrer_policy {
      referrer_policy = "strict-origin-when-cross-origin"
      override        = true
    }

    content_security_policy {
      content_security_policy = "default-src 'self'; script-src 'self'; style-src 'self' https://fonts.googleapis.com; font-src 'self' https://fonts.gstatic.com; img-src 'self' data:; connect-src 'self'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'"
      override                = true
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Free CloudFront Function (Always Free up to 2M invocations/month) for clean
# extensionless URLs (e.g. /blog/homelab -> /blog/homelab.html) and /cv redirect.
resource "aws_cloudfront_function" "url_rewrite" {
  name    = "${var.project_name}-url-rewrite"
  runtime = "cloudfront-js-2.0"
  comment = "Rewrite extensionless paths to .html and redirect /cv to cv.jurczak.site"
  publish = true
  code    = file("${path.module}/functions/url-rewrite.js")
}

resource "aws_cloudfront_distribution" "portfolio" {
  enabled             = true
  is_ipv6_enabled     = true
  http_version        = "http2and3"
  price_class         = var.enable_cloudfront_free_plan ? "PriceClass_All" : var.cloudfront_price_class
  default_root_object = "index.html"
  comment             = "Static portfolio site (${var.project_name})"
  aliases             = local.domain_aliases
  web_acl_id          = var.enable_cloudfront_free_plan ? aws_wafv2_web_acl.portfolio[0].arn : null

  origin {
    domain_name              = aws_s3_bucket.site.bucket_regional_domain_name
    origin_id                = "s3-portfolio-origin"
    origin_access_control_id = aws_cloudfront_origin_access_control.site.id
  }

  default_cache_behavior {
    target_origin_id       = "s3-portfolio-origin"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true
    cache_policy_id        = data.aws_cloudfront_cache_policy.caching_optimized.id
    response_headers_policy_id = (
      var.enable_cloudfront_free_plan
      ? data.aws_cloudfront_response_headers_policy.managed_security_headers.id
      : aws_cloudfront_response_headers_policy.security_headers[0].id
    )

    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.url_rewrite.arn
    }
  }

  # S3 OAC without s3:ListBucket returns 403 for missing keys; serve custom TUI
  # 404.html with an HTTP 404 status so unknown paths never leak raw S3 XML.
  custom_error_response {
    error_code            = 403
    response_code         = 404
    response_page_path    = "/404.html"
    error_caching_min_ttl = 300
  }

  custom_error_response {
    error_code            = 404
    response_code         = 404
    response_page_path    = "/404.html"
    error_caching_min_ttl = 300
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = !local.has_custom_domain
    acm_certificate_arn            = local.has_custom_domain ? aws_acm_certificate_validation.portfolio[0].certificate_arn : null
    ssl_support_method             = local.has_custom_domain ? "sni-only" : null
    minimum_protocol_version       = local.has_custom_domain ? "TLSv1.2_2021" : "TLSv1"
  }

  lifecycle {
    prevent_destroy = true
  }
}

# CloudFront Flat-Rate FREE Plan ($0/month, no overage charges):
# Bundles 1M requests/mo, 100 GB transfer/mo, AWS WAF + DDoS protection,
# 5 GB S3 storage credits, and (when dns_provider = "route53") the Route 53 hosted zone.
resource "aws_pricingplanmanager_subscription" "cloudfront_free" {
  count    = var.enable_cloudfront_free_plan ? 1 : 0
  provider = aws.us_east_1

  plan_family = "CloudFront"
  plan_tier   = "FREE"

  resource_arns = compact([
    aws_cloudfront_distribution.portfolio.arn,
    aws_wafv2_web_acl.portfolio[0].arn,
    local.route53_zone_arn,
  ])
}
