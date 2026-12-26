# Keyless GitHub Actions authentication via AWS IAM OIDC (zero static AWS keys).
resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_github_oidc_provider ? 1 : 0

  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_openid_connect_provider" "github" {
  count = var.create_github_oidc_provider ? 0 : 1

  url = "https://token.actions.githubusercontent.com"
}

locals {
  github_oidc_provider_arn = (
    var.create_github_oidc_provider
    ? aws_iam_openid_connect_provider.github[0].arn
    : data.aws_iam_openid_connect_provider.github[0].arn
  )
  github_repo_parts = split("/", var.github_repository)
  github_repo_prefix = (
    var.github_repository_owner_id != "" && var.github_repository_id != ""
    ? "repo:${local.github_repo_parts[0]}@${var.github_repository_owner_id}/${local.github_repo_parts[1]}@${var.github_repository_id}"
    : "repo:${var.github_repository}"
  )
  github_oidc_sub = (
    var.github_environment != ""
    ? "${local.github_repo_prefix}:environment:${var.github_environment}"
    : "${local.github_repo_prefix}:ref:refs/heads/${var.github_branch}"
  )
}

data "aws_iam_policy_document" "github_deploy_assume_role" {
  statement {
    sid     = "AllowGitHubActionsOIDC"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.github_oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [local.github_oidc_sub]
    }
  }
}

resource "aws_iam_role" "github_deploy" {
  name               = "${var.project_name}-github-actions-deploy"
  description        = "Least-privilege OIDC role for GitHub Actions to deploy static assets to S3 and invalidate CloudFront."
  assume_role_policy = data.aws_iam_policy_document.github_deploy_assume_role.json
}

data "aws_iam_policy_document" "github_deploy_permissions" {
  statement {
    sid     = "UploadPortfolioAssets"
    effect  = "Allow"
    actions = ["s3:PutObject"]

    resources = [
      "${aws_s3_bucket.site.arn}/index.html",
      "${aws_s3_bucket.site.arn}/404.html",
      "${aws_s3_bucket.site.arn}/favicon.svg",
      "${aws_s3_bucket.site.arn}/og-image.png",
      "${aws_s3_bucket.site.arn}/robots.txt",
      "${aws_s3_bucket.site.arn}/sitemap.xml",
      "${aws_s3_bucket.site.arn}/assets/*",
      "${aws_s3_bucket.site.arn}/blog/*",
    ]
  }

  statement {
    sid       = "InvalidateCloudFrontCache"
    effect    = "Allow"
    actions   = ["cloudfront:CreateInvalidation"]
    resources = [aws_cloudfront_distribution.portfolio.arn]
  }
}

resource "aws_iam_role_policy" "github_deploy" {
  name   = "${var.project_name}-site-deploy"
  role   = aws_iam_role.github_deploy.id
  policy = data.aws_iam_policy_document.github_deploy_permissions.json
}

# ------------------------------------------------------------------------------
# Read-only IAM OIDC role for PR `terraform plan -lock=false` and scheduled
# drift checks (zero AWS write/delete permissions; never trusted by forks).
# ------------------------------------------------------------------------------
locals {
  tfstate_bucket_name = (
    var.tfstate_bucket_name != ""
    ? var.tfstate_bucket_name
    : "${var.project_name}-tfstate-${data.aws_caller_identity.current.account_id}-${var.aws_region}"
  )
  tfstate_bucket_arn  = "arn:aws:s3:::${local.tfstate_bucket_name}"
  github_tf_plan_role = "${var.project_name}-github-actions-tf-plan"
}

data "aws_iam_policy_document" "github_terraform_plan_assume_role" {
  statement {
    sid     = "AllowGitHubActionsReadOnlyPlan"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.github_oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "${local.github_repo_prefix}:pull_request",
        "${local.github_repo_prefix}:ref:refs/heads/${var.github_branch}",
      ]
    }
  }
}

resource "aws_iam_role" "github_terraform_plan" {
  name               = local.github_tf_plan_role
  description        = "Strictly read-only OIDC role for GitHub Actions Terraform PR plans and drift checks."
  assume_role_policy = data.aws_iam_policy_document.github_terraform_plan_assume_role.json
}

data "aws_iam_policy_document" "github_terraform_plan_permissions" {
  statement {
    sid       = "ReadTerraformStateBucket"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [local.tfstate_bucket_arn]
  }

  statement {
    sid       = "ReadTerraformStateObject"
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["${local.tfstate_bucket_arn}/${var.project_name}/terraform.tfstate"]
  }

  statement {
    sid    = "ReadSiteBucketConfiguration"
    effect = "Allow"
    actions = [
      "s3:GetAccelerateConfiguration",
      "s3:GetBucketAcl",
      "s3:GetBucketCORS",
      "s3:GetBucketLocation",
      "s3:GetBucketLogging",
      "s3:GetBucketObjectLockConfiguration",
      "s3:GetBucketOwnershipControls",
      "s3:GetBucketPolicy",
      "s3:GetBucketPublicAccessBlock",
      "s3:GetBucketRequestPayment",
      "s3:GetBucketTagging",
      "s3:GetBucketVersioning",
      "s3:GetBucketWebsite",
      "s3:GetEncryptionConfiguration",
      "s3:GetLifecycleConfiguration",
      "s3:GetReplicationConfiguration",
      "s3:ListBucket",
    ]
    resources = [aws_s3_bucket.site.arn]
  }

  statement {
    sid    = "ReadCloudFrontDistribution"
    effect = "Allow"
    actions = [
      "cloudfront:GetDistribution",
      "cloudfront:GetDistributionConfig",
      "cloudfront:ListTagsForResource",
    ]
    resources = [aws_cloudfront_distribution.portfolio.arn]
  }

  statement {
    sid    = "ReadCloudFrontFunctions"
    effect = "Allow"
    actions = [
      "cloudfront:DescribeFunction",
      "cloudfront:GetFunction",
    ]
    resources = [
      "arn:aws:cloudfront::${data.aws_caller_identity.current.account_id}:function/${var.project_name}-*",
    ]
  }

  statement {
    sid    = "ReadCloudFrontOAC"
    effect = "Allow"
    actions = [
      "cloudfront:GetOriginAccessControl",
      "cloudfront:GetOriginAccessControlConfig",
    ]
    resources = [
      "arn:aws:cloudfront::${data.aws_caller_identity.current.account_id}:origin-access-control/*",
    ]
  }

  statement {
    sid    = "ReadCloudFrontPolicies"
    effect = "Allow"
    actions = [
      "cloudfront:GetCachePolicy",
      "cloudfront:GetResponseHeadersPolicy",
      "cloudfront:ListCachePolicies",
      "cloudfront:ListResponseHeadersPolicies",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "ReadWAFv2AndPricingPlan"
    effect = "Allow"
    actions = [
      "wafv2:GetWebACL",
      "wafv2:ListTagsForResource",
    ]
    resources = [
      "arn:aws:wafv2:us-east-1:${data.aws_caller_identity.current.account_id}:global/webacl/*",
    ]
  }

  statement {
    sid    = "ReadPricingPlanSubscription"
    effect = "Allow"
    actions = [
      "pricingplanmanager:GetSubscription",
      "pricingplanmanager:ListTagsForResource",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "ReadACMCertificates"
    effect = "Allow"
    actions = [
      "acm:DescribeCertificate",
      "acm:ListTagsForCertificate",
    ]
    resources = [
      "arn:aws:acm:us-east-1:${data.aws_caller_identity.current.account_id}:certificate/*",
    ]
  }

  statement {
    sid    = "ReadRoute53Zones"
    effect = "Allow"
    actions = [
      "route53:GetHostedZone",
      "route53:ListResourceRecordSets",
      "route53:ListTagsForResource",
    ]
    resources = ["arn:aws:route53:::hostedzone/*"]
  }

  statement {
    sid    = "ReadPortfolioIAMResources"
    effect = "Allow"
    actions = [
      "iam:GetOpenIDConnectProvider",
      "iam:GetRole",
      "iam:GetRolePolicy",
      "iam:ListAttachedRolePolicies",
      "iam:ListInstanceProfilesForRole",
      "iam:ListRolePolicies",
      "iam:ListRoleTags",
    ]
    resources = [
      local.github_oidc_provider_arn,
      aws_iam_role.github_deploy.arn,
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${local.github_tf_plan_role}",
    ]
  }

  statement {
    sid    = "ReadBudgetsGuardrail"
    effect = "Allow"
    actions = [
      "budgets:DescribeBudget",
      "budgets:DescribeNotificationsForBudget",
      "budgets:DescribeSubscribersForNotification",
      "budgets:ListTagsForResource",
      "budgets:ViewBudget",
    ]
    resources = [
      "arn:aws:budgets::${data.aws_caller_identity.current.account_id}:budget/*",
    ]
  }

  # Strictly excludes ce:GetCostAndUsage / ce:GetCostForecast ($0.01/request).
  statement {
    sid    = "ReadAnomalyDetectionAndCostTags"
    effect = "Allow"
    actions = [
      "ce:GetAnomalyMonitors",
      "ce:GetAnomalySubscriptions",
      "ce:ListCostAllocationTags",
      "ce:ListTagsForResource",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "github_terraform_plan" {
  name   = "${var.project_name}-terraform-readonly-plan"
  role   = aws_iam_role.github_terraform_plan.id
  policy = data.aws_iam_policy_document.github_terraform_plan_permissions.json
}
