# AWS Infrastructure (Terraform)

Zero-cost, production-hardened AWS static hosting stack for the portfolio site, managed with Terraform and deployed via keyless GitHub Actions OIDC.

## Architecture

```mermaid
flowchart LR
  User["Visitor (HTTPS / HTTP3)"] --> DNS["DNS (Cloudflare, Route 53, or CloudFront default)"]
  DNS --> WAF["AWS WAFv2 (Common Rules, IP Reputation, Rate Limit)"]
  WAF --> CF["Amazon CloudFront (Flat-Rate FREE Plan + Managed Security Headers)"]
  CF -- "SigV4 via OAC" --> S3["Private Amazon S3 Bucket (Block Public Access + SSE-S3)"]
  GHA["GitHub Actions (OIDC)"] -- "environment:production" --> DeployRole["Deploy Role (PutObject 2 files + Invalidation)"]
  DeployRole --> S3
  DeployRole --> CF
  GHA -- "same-repo PR / main drift" --> PlanRole["Read-Only Plan Role (zero AWS writes)"]
  PlanRole -. "terraform plan -lock=false" .-> State["S3 Remote State (tfstate)"]
  Budgets["AWS Budgets ($1) + Cost Anomaly Detection ($1)"] -. "Email alert" .-> Owner["Owner"]
```

### Security & Well-Architected Defaults

- **Private S3 origin**: Block Public Access enabled, `BucketOwnerEnforced` (ACLs disabled), SSE-S3 (`AES256`) with SSE-C uploads blocked (`blocked_encryption_types = ["SSE-C"]`), versioning + lifecycle expiration (including expired delete-marker cleanup), HTTPS-only bucket policy (`DenyInsecureTransport`).
- **CloudFront OAC**: Modern Origin Access Control (`sigv4`, always sign) scoped with both `AWS:SourceArn` and `AWS:SourceAccount` in the S3 bucket policy.
- **Edge protection**: AWS WAFv2 (`AWSManagedRulesCommonRuleSet`, `AWSManagedRulesAmazonIpReputationList`, and a 1,000 req/5-min IP rate limit) + AWS `Managed-SecurityHeadersPolicy` (HSTS, `X-Frame-Options: SAMEORIGIN`, `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `X-XSS-Protection`) paired with a `<meta http-equiv="Content-Security-Policy">` tag in `index.html`.
- **Keyless CI/CD with split OIDC roles**:
  - **Deploy role** (`portfolio-github-actions-deploy`): Restricted strictly to the `production` GitHub environment (`repo:marcinjurczak@<owner_id>/jurczak.live@<repo_id>:environment:production`, branch policy locked to `main`), allowed only `s3:PutObject` on `index.html` and `favicon.svg` plus `cloudfront:CreateInvalidation`.
  - **Read-only Terraform plan/drift role** (`portfolio-github-actions-tf-plan`): Restricted to same-repo PRs (`:pull_request`) and `main` scheduled/manual drift checks (`:ref:refs/heads/main`) — never trusted by forks, zero AWS write/delete permissions, and explicitly excludes paid Cost Explorer query APIs (`ce:GetCostAndUsage`). `terraform apply` intentionally remains manual via local AWS SSO to keep CI blast radius minimal.
- **Automated CI checks**:
  - `.github/workflows/terraform-validate.yml` runs `terraform fmt -check`, `terraform validate` (`-lockfile=readonly`), and Trivy IaC config scanning (`HIGH,CRITICAL`) pinned by commit SHA.
  - `.github/workflows/terraform-plan.yml` posts sanitized read-only `terraform plan -lock=false` diffs on PRs (with `budget_alert_email` marked `sensitive = true`) and runs weekly Monday drift detection.
- **Remote state with native S3 locking**: Uses Terraform 1.10+ `use_lockfile = true` on a dedicated encrypted/versioned S3 bucket (no DynamoDB table required).
- **Cost guardrails**: Free AWS Budgets email alert at 50% actual ($0.50), 100% actual ($1.00), and 100% forecasted ($1.00) with `include_credit = false`, plus free AWS Cost Anomaly Detection (`$1.00` daily threshold) and active Cost Allocation Tags.

## $0.00/month Cost Breakdown

| Component | Monthly Cost | Notes |
| --- | --- | --- |
| Amazon CloudFront | **$0.00** | Flat-Rate **FREE** Plan (100 GB transfer + 1M reqs/mo, **no overage fees**, includes AWS WAFv2 + DDoS protection + 5 GB S3 storage credits, `PriceClass_All`) — or fallback to Always Free PAYG (`1 TB` + `10M` reqs/mo, `PriceClass_100`) |
| Amazon S3 (site + state buckets) | **$0.00** | ~766 KiB total (covered by 5 GB S3 storage credits); on legacy accounts past the 12-month S3 Free Tier, steady-state S3 API requests cost `~$0.0004/mo` (rounds to **$0.00** on invoices) |
| AWS Certificate Manager (ACM) | **$0.00** | Public TLS certificates for CloudFront are always free |
| DNS (Cloudflare *or* Route 53) | **$0.00** | Cloudflare Free DNS is **$0/mo**; Route 53 hosted zone is bundled at **$0/mo** when attached to the CloudFront Flat-Rate FREE Plan |
| CloudFront invalidations | **$0.00** | First 1,000 invalidation paths/mo are free (`/*` = 1 path per deploy) |
| AWS Budgets & Cost Anomaly Detection | **$0.00** | Monitoring-only budgets (no actions) and Cost Anomaly Detection are unlimited and free (first 2 action-enabled budgets are also free) |

> **Important billing & tier notes**:
> - **CloudFront Flat-Rate FREE Plan requirements**: Requires a valid payment method on a standard paid-plan AWS account and uses AWS `Managed-SecurityHeadersPolicy` (custom response headers policies are not supported on the Flat-Rate FREE tier; Terraform automatically switches to `Managed-SecurityHeadersPolicy` when `enable_cloudfront_free_plan = true` and reserves the custom policy for PAYG mode). If your account already used its 3 Free Flat-Rate Plans, set `enable_cloudfront_free_plan = false` with `cloudfront_price_class = "PriceClass_100"` and external Cloudflare DNS (`dns_provider = "external"`).
> - **Avoid programmatic Cost Explorer API calls**: `aws ce get-cost-and-usage` and `aws ce get-cost-forecast` cost **$0.01 per request**. Use the free AWS Billing web console, `aws budgets describe-budgets`, or `aws freetier get-free-tier-usage` instead.

## Prerequisites

1. **Terraform >= 1.10** (or OpenTofu >= 1.10)
2. **AWS CLI v2** authenticated to your AWS account (`aws sts get-caller-identity`)

## Step 1: Bootstrap Terraform Remote State

Run once to create the encrypted, versioned S3 bucket for Terraform state:

```bash
cd infra/bootstrap
terraform init
terraform apply
```

Generate `infra/backend.hcl` from the bootstrap output:

```bash
terraform output -raw backend_hcl > ../backend.hcl
```

## Step 2: Configure Variables

```bash
cd ../
cp terraform.tfvars.example terraform.tfvars
```

Edit `infra/terraform.tfvars` for your chosen DNS mode:

- **No custom domain (`*.cloudfront.net`)**: keep `domain_name = ""` and `dns_provider = "none"`.
- **Custom domain with Route 53 ($0/mo bundled in CloudFront Free Plan)**: set `domain_name = "yourdomain.com"` and `dns_provider = "route53"`.
  - **New Route 53 hosted zone** (2-step apply so registrar NS delegation propagates before ACM validation):
    1. `terraform init -backend-config=backend.hcl`
    2. `terraform apply -target=aws_route53_zone.portfolio`
    3. Run `terraform output route53_name_servers` and configure those 4 nameservers at your domain registrar.
    4. Wait until `dig +short NS yourdomain.com` returns the AWS nameservers.
    5. Run `terraform apply` to validate ACM, create CloudFront + WAF, and bundle the Route 53 zone into the Free Flat-Rate Plan.
  - **Existing Route 53 hosted zone** (already delegated in the same AWS account): also set `existing_route53_zone_id = "Z..."` and run a single `terraform apply`.
- **Custom domain with Cloudflare DNS ($0/mo)**: set `domain_name = "yourdomain.com"` and `dns_provider = "external"`. Run a 2-step apply:
  1. `terraform init -backend-config=backend.hcl`
  2. `terraform apply -target=aws_acm_certificate.portfolio`
  3. Run `terraform output acm_validation_records` and add the CNAME record(s) in Cloudflare (**DNS only / gray cloud**).
  4. Run `terraform apply` to finish validation and create CloudFront.
  5. Add a CNAME record in Cloudflare pointing `@` (CNAME flattening, **DNS only / gray cloud**) to the `cloudfront_domain_name` output.

## Step 3: Deploy the Main Stack

```bash
terraform init -backend-config=backend.hcl
terraform plan
terraform apply
```

Upload the initial site files right away (or trigger the GitHub Actions workflow in Step 4):

```bash
BUCKET=$(terraform output -raw s3_bucket_name)
DIST_ID=$(terraform output -raw cloudfront_distribution_id)

aws s3 cp ../index.html "s3://${BUCKET}/index.html" \
  --content-type "text/html; charset=utf-8" \
  --cache-control "public, max-age=300, s-maxage=31536000, must-revalidate"

aws s3 cp ../favicon.svg "s3://${BUCKET}/favicon.svg" \
  --content-type "image/svg+xml" \
  --cache-control "public, max-age=604800, s-maxage=31536000"

aws cloudfront create-invalidation --distribution-id "${DIST_ID}" --paths "/*"
```

## Step 4: Configure GitHub Actions OIDC Auto-Deploy

In your GitHub repository go to **Settings -> Secrets and variables -> Actions**:

- Under **Secrets** (masked in public Actions logs):

| Secret | Value from `terraform output` |
| --- | --- |
| `AWS_DEPLOY_ROLE_ARN` | `terraform output -raw github_deploy_role_arn` |
| `S3_BUCKET_NAME` | `terraform output -raw s3_bucket_name` |
| `CLOUDFRONT_DISTRIBUTION_ID` | `terraform output -raw cloudfront_distribution_id` |

- Under **Variables**:

| Variable | Value |
| --- | --- |
| `AWS_REGION` | `eu-north-1` (or your `var.aws_region`) |

Every push to `main` touching `index.html` or `favicon.svg` will automatically sync the site to S3 and invalidate CloudFront without storing any static AWS keys in GitHub.

## Step 5: Configure Read-Only Terraform Plan & Drift Detection CI

To enable automated PR plans and weekly Monday drift checks (`.github/workflows/terraform-plan.yml`), add these additional repository secrets under **Settings -> Secrets and variables -> Actions -> Secrets**:

| Secret | Value |
| --- | --- |
| `AWS_TERRAFORM_PLAN_ROLE_ARN` | `terraform output -raw github_terraform_plan_role_arn` |
| `TF_STATE_BUCKET` | `terraform -chdir=infra/bootstrap output -raw state_bucket_name` |
| `BUDGET_ALERT_EMAIL` | Your `budget_alert_email` (redacted via `sensitive = true` in Terraform) |

Optional repository **Variables** (defaults match `jurczak.live`): `TF_DOMAIN_NAME`, `TF_DNS_PROVIDER`, `TF_ENABLE_CLOUDFRONT_FREE_PLAN`.

- Same-repo PRs touching `infra/` automatically receive a sanitized `terraform plan -lock=false` comment; forked PRs never assume any AWS role.
- Every Monday at `08:00 UTC` (or on manual `workflow_dispatch`), the workflow checks for live AWS drift against `main` and fails if drift is detected.
- `terraform apply` intentionally stays local via AWS SSO so CI never holds write permissions over IAM, S3 policies, CloudFront, or WAF.

## Bootstrap State Recovery

`infra/bootstrap/` intentionally uses local state (`*.tfstate*` is gitignored) so a fresh AWS account can bootstrap without a pre-existing backend. If you switch machines or lose `infra/bootstrap/terraform.tfstate`, recover state cleanly without touching the live bucket:

```bash
cd infra/bootstrap
BUCKET="portfolio-tfstate-<ACCOUNT_ID>-<REGION>"

terraform init
terraform import aws_s3_bucket.tfstate "${BUCKET}"
terraform import aws_s3_bucket_ownership_controls.tfstate "${BUCKET}"
terraform import aws_s3_bucket_public_access_block.tfstate "${BUCKET}"
terraform import aws_s3_bucket_versioning.tfstate "${BUCKET}"
terraform import aws_s3_bucket_server_side_encryption_configuration.tfstate "${BUCKET}"
terraform import aws_s3_bucket_lifecycle_configuration.tfstate "${BUCKET}"
terraform import aws_s3_bucket_policy.tfstate "${BUCKET}"

# Confirm zero drift and zero destroys:
terraform plan -lock=false
```

*(Optional, $0/month)*: After Step 1 succeeds, you may also store bootstrap's own state in the same bucket under `key = "bootstrap/terraform.tfstate"` using `terraform init -migrate-state`.

## Teardown Note

`aws_s3_bucket.tfstate`, `aws_s3_bucket.site`, `aws_cloudfront_distribution.portfolio`, and `aws_route53_zone.portfolio` set `lifecycle { prevent_destroy = true }` to guard against accidental deletion. For an intentional `terraform destroy`, temporarily set `prevent_destroy = false` (or remove the lifecycle block), empty all object versions from the S3 site bucket first, and then run `terraform destroy` — Terraform will cancel `aws_pricingplanmanager_subscription` first (free-tier subscriptions cancel immediately) before deleting CloudFront, WAF, and the optional Route 53 zone.
