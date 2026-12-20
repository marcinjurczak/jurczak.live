variable "project_name" {
  description = "Short project prefix used for naming AWS resources."
  type        = string
  default     = "portfolio"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,28}[a-z0-9]$", var.project_name))
    error_message = "project_name must be 2-30 lowercase alphanumeric characters or hyphens, starting and ending with an alphanumeric character."
  }
}

variable "aws_region" {
  description = "Primary AWS region for the S3 origin bucket."
  type        = string
  default     = "eu-north-1"

  validation {
    condition     = can(regex("^[a-z]{2}-[a-z-]+-[0-9]$", var.aws_region))
    error_message = "aws_region must be a valid AWS region identifier (e.g. eu-central-1, eu-north-1)."
  }
}

variable "domain_name" {
  description = "Optional custom apex domain (e.g. marcinjurczak.dev). Leave empty to serve on the free *.cloudfront.net URL."
  type        = string
  default     = ""

  validation {
    condition     = var.domain_name == "" || can(regex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?(\\.[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?)+$", var.domain_name))
    error_message = "domain_name must be empty or a valid lowercase FQDN without scheme or trailing slash (e.g. jurczak.live)."
  }
}

variable "include_www" {
  description = "Also serve www.<domain_name> when domain_name is set."
  type        = bool
  default     = false
}

variable "dns_provider" {
  description = "DNS mode: 'none' (use *.cloudfront.net), 'route53' (create Route 53 zone bundled into the CloudFront Free flat-rate plan), or 'external' (e.g. Cloudflare free DNS)."
  type        = string
  default     = "none"

  validation {
    condition     = contains(["none", "route53", "external"], var.dns_provider)
    error_message = "dns_provider must be one of: none, route53, external."
  }
}

variable "existing_route53_zone_id" {
  description = "Optional existing Route 53 hosted zone ID in the same AWS account when dns_provider = 'route53'. Leave empty to let Terraform create a new hosted zone."
  type        = string
  default     = ""

  validation {
    condition     = var.existing_route53_zone_id == "" || can(regex("^Z[A-Z0-9]+$", var.existing_route53_zone_id))
    error_message = "existing_route53_zone_id must be empty or a valid Route 53 hosted zone ID (e.g. Z1234567890ABC)."
  }
}

variable "enable_cloudfront_free_plan" {
  description = "Subscribe the distribution + WAF (+ optional Route 53 zone) to the CloudFront Flat-Rate FREE plan ($0/month, no overage fees, includes WAF + 5 GB S3 storage credits). Requires a standard paid-plan AWS account."
  type        = bool
  default     = true
}

variable "cloudfront_price_class" {
  description = "CloudFront edge price class used when enable_cloudfront_free_plan = false (PAYG mode). Ignored when Flat-Rate FREE Plan is enabled (AWS requires PriceClass_All)."
  type        = string
  default     = "PriceClass_100"

  validation {
    condition     = contains(["PriceClass_100", "PriceClass_200", "PriceClass_All"], var.cloudfront_price_class)
    error_message = "cloudfront_price_class must be one of: PriceClass_100, PriceClass_200, PriceClass_All."
  }
}

variable "github_repository" {
  description = "GitHub repository in 'owner/repo' format allowed to assume the deploy role via OIDC."
  type        = string
  default     = "marcinjurczak/jurczak.live"

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", var.github_repository))
    error_message = "github_repository must be an exact 'owner/repo' string with no wildcards."
  }
}

variable "github_branch" {
  description = "Git branch allowed to trigger production deploys via GitHub Actions OIDC (used when github_environment is empty)."
  type        = string
  default     = "main"

  validation {
    condition     = can(regex("^[A-Za-z0-9._/-]+$", var.github_branch)) && !strcontains(var.github_branch, "*")
    error_message = "github_branch must be an exact branch name with no wildcards."
  }
}

variable "github_environment" {
  description = "Optional GitHub Actions environment name (e.g. 'production'). When set, OIDC sub matches :environment:<name> instead of :ref:refs/heads/<branch>."
  type        = string
  default     = "production"

  validation {
    condition     = var.github_environment == "" || (can(regex("^[A-Za-z0-9._-]+$", var.github_environment)) && !strcontains(var.github_environment, "*"))
    error_message = "github_environment must be empty or an exact environment name with no wildcards."
  }
}

variable "github_repository_owner_id" {
  description = "Optional immutable numeric GitHub owner ID when GitHub OIDC embeds @<owner_id> in the sub claim."
  type        = string
  default     = ""

  validation {
    condition     = var.github_repository_owner_id == "" || can(regex("^[0-9]+$", var.github_repository_owner_id))
    error_message = "github_repository_owner_id must be empty or a numeric GitHub owner ID."
  }
}

variable "github_repository_id" {
  description = "Optional immutable numeric GitHub repository ID when GitHub OIDC embeds @<repo_id> in the sub claim."
  type        = string
  default     = ""

  validation {
    condition     = var.github_repository_id == "" || can(regex("^[0-9]+$", var.github_repository_id))
    error_message = "github_repository_id must be empty or a numeric GitHub repository ID."
  }
}

variable "create_github_oidc_provider" {
  description = "Create the GitHub Actions IAM OIDC provider. Set to false if token.actions.githubusercontent.com already exists in your AWS account."
  type        = bool
  default     = true
}

variable "tfstate_bucket_name" {
  description = "Optional Terraform remote state S3 bucket name for scoping the read-only CI plan role. Leave empty to use the bootstrap naming convention (<project_name>-tfstate-<account_id>-<aws_region>)."
  type        = string
  default     = ""

  validation {
    condition     = var.tfstate_bucket_name == "" || can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.tfstate_bucket_name))
    error_message = "tfstate_bucket_name must be empty or a valid S3 bucket name."
  }
}

variable "budget_alert_email" {
  description = "Email address for the AWS Budgets cost guardrail alert. Leave empty to skip creating the budget."
  type        = string
  default     = ""
  sensitive   = true

  validation {
    condition     = var.budget_alert_email == "" || can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.budget_alert_email))
    error_message = "budget_alert_email must be empty or a valid email address."
  }
}

variable "budget_limit_usd" {
  description = "Monthly USD threshold for the AWS Budgets cost guardrail."
  type        = string
  default     = "1"

  validation {
    condition     = can(regex("^[0-9]+(\\.[0-9]{1,2})?$", var.budget_limit_usd)) && tonumber(var.budget_limit_usd) > 0
    error_message = "budget_limit_usd must be a positive numeric USD amount (e.g. '1' or '0.50')."
  }
}

variable "anomaly_threshold_usd" {
  description = "Absolute USD daily impact threshold for AWS Cost Anomaly Detection alerts."
  type        = string
  default     = "1"

  validation {
    condition     = can(regex("^[0-9]+(\\.[0-9]{1,2})?$", var.anomaly_threshold_usd)) && tonumber(var.anomaly_threshold_usd) > 0
    error_message = "anomaly_threshold_usd must be a positive numeric USD amount (e.g. '1' or '2')."
  }
}

check "dns_and_domain_alignment" {
  assert {
    condition     = (var.domain_name == "" && var.dns_provider == "none") || (var.domain_name != "" && var.dns_provider != "none")
    error_message = "Set dns_provider to 'none' when domain_name is empty, or set dns_provider to 'route53' or 'external' when domain_name is provided."
  }
}

check "route53_zero_cost_guardrail" {
  assert {
    condition     = var.dns_provider != "route53" || var.enable_cloudfront_free_plan
    error_message = "Warning: Route 53 hosted zones cost $0.50/month on Pay-As-You-Go unless bundled into the CloudFront Free flat-rate plan (enable_cloudfront_free_plan = true) or replaced with external DNS (e.g. Cloudflare)."
  }
}

check "existing_route53_zone_alignment" {
  assert {
    condition     = var.existing_route53_zone_id == "" || var.dns_provider == "route53"
    error_message = "existing_route53_zone_id can only be set when dns_provider = 'route53'."
  }
}

check "github_oidc_id_pairing" {
  assert {
    condition     = (var.github_repository_owner_id == "") == (var.github_repository_id == "")
    error_message = "Set both github_repository_owner_id and github_repository_id together, or leave both empty; setting only one silently falls back to mutable owner/repo OIDC matching."
  }
}
