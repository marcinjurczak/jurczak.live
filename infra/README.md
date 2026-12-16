# AWS Infrastructure (Terraform)

Zero-cost, production-hardened AWS static hosting stack for the portfolio site, managed with Terraform and deployed via keyless GitHub Actions OIDC.

## Architecture

```mermaid
flowchart LR
  User["Visitor (HTTPS / HTTP3)"] --> DNS["DNS (CloudFront default, Route 53, or Cloudflare)"]
  DNS --> WAF["AWS WAFv2 (Common Rules, IP Reputation, Rate Limit)"]
  WAF --> CF["Amazon CloudFront (Flat-Rate FREE Plan + Security Headers)"]
  CF -- "SigV4 via OAC" --> S3["Private Amazon S3 Bucket (Block Public Access + SSE-S3)"]
  GHA["GitHub Actions (OIDC)"] -- "AssumeRoleWithWebIdentity" --> IAM["Least-Privilege Deploy Role"]
  IAM -- "s3:PutObject" --> S3
  IAM -- "CreateInvalidation" --> CF
  Budgets["AWS Budgets ($1 Alert)"] -. "Email alert" .-> Owner["Owner"]
```

### Security & Well-Architected Defaults

- **Private S3 origin**: Block Public Access enabled, `BucketOwnerEnforced` (ACLs disabled), SSE-S3 (`AES256`) + Bucket Keys, versioning + lifecycle expiration, HTTPS-only bucket policy (`DenyInsecureTransport`).
- **CloudFront OAC**: Modern Origin Access Control (`sigv4`, always sign) scoped with both `AWS:SourceArn` and `AWS:SourceAccount` in the S3 bucket policy.
- **Edge protection**: AWS WAFv2 (`AWSManagedRulesCommonRuleSet`, `AWSManagedRulesAmazonIpReputationList`, and a 1,000 req/5-min IP rate limit) + strict browser security headers (HSTS, CSP, `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, `Referrer-Policy`).
- **Keyless CI/CD**: GitHub Actions authenticates to AWS via IAM OIDC (`sts:AssumeRoleWithWebIdentity`) restricted strictly to the `production` GitHub environment (`repo:marcinjurczak@<owner_id>/jurczak.live@<repo_id>:environment:production`, branch policy locked to `main`).
- **Remote state with native S3 locking**: Uses Terraform 1.10+ `use_lockfile = true` on a dedicated encrypted/versioned S3 bucket (no DynamoDB table required).
- **Cost guardrail**: Free AWS Budgets email alert at 50% actual ($0.50), 100% actual ($1.00), and 100% forecasted ($1.00).

## $0.00/month Cost Breakdown

| Component | Monthly Cost | Notes |
| --- | --- | --- |
| CloudFront Flat-Rate **FREE** Plan | **$0.00** | 1M requests + 100 GB transfer/mo, **no overage fees**, includes WAF + DDoS protection |
| Amazon S3 (site + state buckets) | **$0.00** | Free Plan includes **5 GB S3 storage credits/mo** (site is ~56 KB) |
| AWS Certificate Manager (ACM) | **$0.00** | Public TLS certificates for CloudFront are always free |
| DNS (Route 53 *or* Cloudflare) | **$0.00** | Route 53 hosted zone is bundled at **$0/mo** when attached to the Free Plan; Cloudflare DNS is also **$0/mo** |
| CloudFront invalidations | **$0.00** | First 1,000 invalidation paths/mo are free (`/*` = 1 path per deploy) |
| AWS Budgets | **$0.00** | First 2 budgets per account are free |

> **Important account note**: CloudFront Flat-Rate Plans require a standard paid-plan AWS account (they are not available on the 6-month Free Account Plan). If your account is on the 6-month Free Account Plan or you already used your 3 Free Flat-Rate Plans, set `enable_cloudfront_free_plan = false` in `terraform.tfvars` to use CloudFront's permanent Pay-As-You-Go Always Free tier (1 TB transfer + 10M requests/mo) and keep `dns_provider = "none"` or `"external"` (Cloudflare) so Route 53 doesn't add $0.50/mo.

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
  --cache-control "public, max-age=300, s-maxage=86400, must-revalidate"

aws s3 cp ../favicon.svg "s3://${BUCKET}/favicon.svg" \
  --content-type "image/svg+xml" \
  --cache-control "public, max-age=604800"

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

`aws_s3_bucket.tfstate`, `aws_s3_bucket.site`, and `aws_route53_zone.portfolio` set `lifecycle { prevent_destroy = true }` to guard against accidental deletion. For an intentional `terraform destroy`, temporarily set `prevent_destroy = false` (or remove the lifecycle block), empty all object versions from the S3 site bucket first, and then run `terraform destroy` — Terraform will cancel `aws_pricingplanmanager_subscription` first (free-tier subscriptions cancel immediately) before deleting CloudFront, WAF, and the optional Route 53 zone.
