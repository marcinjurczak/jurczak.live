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
      "${aws_s3_bucket.site.arn}/favicon.svg",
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
