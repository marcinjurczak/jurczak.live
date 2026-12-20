output "site_url" {
  description = "Primary HTTPS URL where the portfolio is served."
  value       = local.has_custom_domain ? "https://${var.domain_name}" : "https://${aws_cloudfront_distribution.portfolio.domain_name}"
}

output "cloudfront_domain_name" {
  description = "Default CloudFront domain name (also used as CNAME target when using external DNS like Cloudflare)."
  value       = aws_cloudfront_distribution.portfolio.domain_name
}

output "cloudfront_distribution_id" {
  description = "CloudFront distribution ID (set as GitHub Actions secret CLOUDFRONT_DISTRIBUTION_ID)."
  value       = aws_cloudfront_distribution.portfolio.id
}

output "s3_bucket_name" {
  description = "Private S3 origin bucket name (set as GitHub Actions secret S3_BUCKET_NAME)."
  value       = aws_s3_bucket.site.bucket
}

output "github_deploy_role_arn" {
  description = "IAM role ARN assumed by GitHub Actions via OIDC (set as GitHub Actions secret AWS_DEPLOY_ROLE_ARN)."
  value       = aws_iam_role.github_deploy.arn
}

output "github_terraform_plan_role_arn" {
  description = "Read-only IAM role ARN assumed by GitHub Actions for PR Terraform plans and drift checks (set as GitHub Actions secret AWS_TERRAFORM_PLAN_ROLE_ARN)."
  value       = aws_iam_role.github_terraform_plan.arn
}

output "pricing_plan_status" {
  description = "Status of the CloudFront Flat-Rate FREE plan subscription (null when PAYG mode is used)."
  value       = var.enable_cloudfront_free_plan ? aws_pricingplanmanager_subscription.cloudfront_free[0].status : null
}

output "route53_name_servers" {
  description = "Route 53 authoritative nameservers to configure at your domain registrar (only populated when Terraform creates a new Route 53 hosted zone)."
  value       = local.create_route53_zone ? aws_route53_zone.portfolio[0].name_servers : []
}

output "acm_validation_records" {
  description = "DNS CNAME records to add in external DNS (e.g. Cloudflare, DNS-only / gray cloud) when dns_provider = 'external'."
  value = local.use_external_dns ? [
    for dvo in aws_acm_certificate.portfolio[0].domain_validation_options : {
      domain = dvo.domain_name
      name   = dvo.resource_record_name
      type   = dvo.resource_record_type
      value  = dvo.resource_record_value
    }
  ] : []
}
