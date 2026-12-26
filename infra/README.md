<div align="center">

# AWS Infrastructure (`infra/`)

**Zero-cost, production-hardened AWS static hosting stack managed with Terraform & keyless GitHub Actions OIDC**

[![Terraform](https://img.shields.io/badge/terraform-%3E%3D1.10%20%7C%201.15.9-7dcfff?style=flat-square&logo=terraform&logoColor=121316&labelColor=181a1f)](./versions.tf)
[![AWS Provider](https://img.shields.io/badge/aws%20provider-~%3E%206.69-b4a7f5?style=flat-square&logo=amazonaws&logoColor=121316&labelColor=181a1f)](./versions.tf)
[![Terraform Validate](https://img.shields.io/github/actions/workflow/status/marcinjurczak/jurczak.live/terraform-validate.yml?branch=main&style=flat-square&label=validate%20%2B%20trivy&labelColor=181a1f)](../.github/workflows/terraform-validate.yml)
[![Terraform Plan & Drift Check](https://img.shields.io/github/actions/workflow/status/marcinjurczak/jurczak.live/terraform-plan.yml?branch=main&style=flat-square&label=drift%20check&labelColor=181a1f)](../.github/workflows/terraform-plan.yml)
[![AWS Cost](https://img.shields.io/badge/cost-%240.00%2Fmo-a6e3a1?style=flat-square&labelColor=181a1f)](#000month-cost-breakdown)

[Architecture](#architecture) · [Security Controls](#security--well-architected-controls) · [Cost Breakdown](#000month-cost-breakdown) · [Deployment Guide](#deployment-guide) · [CI/CD & OIDC](#github-actions-oidc-cicd)

</div>

---

## Architecture

```mermaid
flowchart LR
  subgraph Edge["Edge & TLS (Global / us-east-1)"]
    Visitor["Visitor (HTTPS / HTTP3)"] --> DNS["DNS<br/>Cloudflare · Route 53 · CloudFront"]
    DNS --> WAF["AWS WAFv2<br/>Common Rules · IP Reputation · 1k/5m Rate Limit"]
    WAF --> CF["Amazon CloudFront<br/>Flat-Rate FREE Plan · Managed-SecurityHeadersPolicy<br/>300s 403/404 Error Cache · ACM TLSv1.2_2021"]
  end

  subgraph Origin["Private Origin & State (eu-north-1)"]
    CF -- "SigV4 via OAC" --> S3["Private S3 Site Bucket<br/>Block Public Access · SSE-S3 · SSE-C Blocked<br/>Versioned + Delete-Marker Cleanup"]
    State["S3 Remote State Bucket<br/>Native .tflock · Encrypted · Versioned"]
  end

  subgraph CICD["Keyless GitHub Actions CI/CD (OIDC)"]
    GHA["GitHub Actions<br/>Immutable owner_id + repo_id"] -- "environment:production" --> DeployRole["Deploy Role<br/>s3:PutObject (site + blog/*) + CreateInvalidation"]
    DeployRole --> S3
    DeployRole --> CF
    GHA -- "same-repo PR / weekly drift" --> PlanRole["Read-Only Plan Role<br/>Zero AWS Writes · No Paid CE APIs"]
    PlanRole -. "terraform plan -lock=false" .-> State
  end

  subgraph FinOps["FinOps Guardrails ($0/mo)"]
    Budgets["AWS Budgets ($1)<br/>include_credit = false"] -. "Email" .-> Owner["Owner"]
    Anomaly["Cost Anomaly Detection<br/>$1 Daily Threshold"] -. "Email" .-> Owner
    Tags["Cost Allocation Tags + COH"]
  end
```

## Security & Well-Architected Controls

| Domain | Implementation | Guardrail |
| --- | --- | --- |
| **Private S3 Origin** | `BucketOwnerEnforced`, Block Public Access (all 4 flags), SSE-S3 (`AES256`) with `blocked_encryption_types = ["SSE-C"]`, HTTPS-only bucket policy | `prevent_destroy = true`, 30d/90d noncurrent expiration, expired delete-marker cleanup |
| **CloudFront & Edge** | SigV4 OAC scoped by `AWS:SourceArn` + `AWS:SourceAccount`, AWS WAFv2 (Common Rules, IP Reputation, 1,000 req/5m IP limit), free `cloudfront-js-2.0` URL rewrite Function (`/blog/*`, `/cv` -> `cv.jurczak.site`), strict CSP (zero `'unsafe-inline'`) | `prevent_destroy = true` on distribution, `TLSv1.2_2021` on custom domains, custom `/404.html` (`300s` 403/404 cache) |
| **Keyless Deploy OIDC** | `portfolio-github-actions-deploy` locked to `environment:production` (`main` branch, immutable GitHub numeric `owner_id` & `repo_id`) | Only `s3:PutObject` on explicit paths (`index.html`, `404.html`, `favicon.svg`, `og-image.png`, `robots.txt`, `sitemap.xml`, `assets/*`, `blog/*`) and `cloudfront:CreateInvalidation` |
| **Read-Only Plan OIDC** | `portfolio-github-actions-tf-plan` locked to same-repo PRs (`:pull_request`) and `main` drift checks (`:ref:refs/heads/main`) | Strictly read-only, never trusted by forks, excludes paid `ce:GetCostAndUsage`; `apply` stays manual via AWS SSO |
| **Remote State & Locking** | Terraform 1.10+ native S3 lockfiles (`use_lockfile = true`, `encrypt = true`), no DynamoDB table required | `prevent_destroy = true`, 90d version history, automated `.tflock` expired delete-marker cleanup |
| **CI Policy Gates** | `terraform fmt -check`, `terraform validate` (`-lockfile=readonly`), Trivy IaC config scan (`HIGH,CRITICAL`) pinned by commit SHA | `budget_alert_email` marked `sensitive = true`; 12-digit AWS account IDs redacted in PR plan comments |
| **FinOps Guardrails** | AWS Budgets (`$1.00`, 50%/100% actual & 100% forecasted, `include_credit = false`), Cost Anomaly Detection (`$1.00` daily), Cost Allocation Tags, Cost Optimization Hub | CloudFront Flat-Rate **FREE** Plan hard `$0` overage cap |

## $0.00/month Cost Breakdown

| Component | Monthly Cost | Notes |
| --- | --- | --- |
| **Amazon CloudFront** | **`$0.00`** | Flat-Rate **FREE** Plan (`100 GB` transfer + `1M` reqs/mo, **no overage fees**, includes AWS WAFv2 + DDoS + `5 GB` S3 storage credits, `PriceClass_All`), or fallback to Always Free PAYG (`1 TB` + `10M` reqs/mo, `PriceClass_100`) |
| **Amazon S3 (site + state)** | **`$0.00`** | `~766 KiB` total (covered by `5 GB` S3 storage credits); on legacy accounts past the 12-month S3 Free Tier, steady-state S3 API requests cost `~$0.0004/mo` (rounds to **`$0.00`** on invoices) |
| **AWS Certificate Manager** | **`$0.00`** | Public TLS certificates for CloudFront are always free |
| **DNS (Cloudflare *or* Route 53)** | **`$0.00`** | Cloudflare Free DNS is `$0/mo`; Route 53 hosted zone is bundled at `$0/mo` when attached to the CloudFront Flat-Rate FREE Plan |
| **CloudFront Invalidations** | **`$0.00`** | First `1,000` invalidation paths/month are free (`/*` = 1 path per deploy) |
| **Budgets, Anomaly & COH** | **`$0.00`** | Monitoring-only budgets (no actions), Cost Anomaly Detection, Cost Allocation Tags, and Cost Optimization Hub are all free |

> [!IMPORTANT]
> **CloudFront Flat-Rate FREE Plan requirements**: Requires a valid payment method on a standard paid-plan AWS account and uses AWS `Managed-SecurityHeadersPolicy` (custom response headers policies are disallowed on the Flat-Rate FREE tier; Terraform switches automatically when `enable_cloudfront_free_plan = true` and reserves the custom policy for PAYG mode). If your account already used its 3 Free Flat-Rate Plans, set `enable_cloudfront_free_plan = false` with `cloudfront_price_class = "PriceClass_100"` and `dns_provider = "external"`.

> [!WARNING]
> **Avoid programmatic Cost Explorer query APIs**: `aws ce get-cost-and-usage` and `aws ce get-cost-forecast` cost **`$0.01` per request**. Use the free AWS Billing web console, `aws budgets describe-budgets`, or `aws freetier get-free-tier-usage` instead.

## Deployment Guide

### Prerequisites

- **Terraform `>= 1.10`** (CI pinned to `1.15.9`)
- **AWS CLI v2** authenticated via AWS SSO (`aws sts get-caller-identity`)

### Step 1: Bootstrap Terraform Remote State

Run once to create the encrypted, versioned S3 bucket for Terraform state and generate `infra/backend.hcl`:

```bash
cd infra/bootstrap
terraform init
terraform apply
terraform output -raw backend_hcl > ../backend.hcl
```

### Step 2: Configure Variables

```bash
cd ../
cp terraform.tfvars.example terraform.tfvars
```

Edit `infra/terraform.tfvars` for your DNS mode:

<details>
<summary><strong>DNS Modes (CloudFront Default · Route 53 · Cloudflare External)</strong></summary>

- **No custom domain (`*.cloudfront.net`)**: keep `domain_name = ""` and `dns_provider = "none"`.
- **Custom domain with Route 53 (`$0/mo` bundled in CloudFront Free Plan)**: set `domain_name = "yourdomain.com"` and `dns_provider = "route53"`.
  - *New hosted zone* (2-step apply so registrar NS delegation propagates before ACM validation):
    1. `terraform init -backend-config=backend.hcl`
    2. `terraform apply -target=aws_route53_zone.portfolio`
    3. Configure `terraform output route53_name_servers` at your registrar and wait for `dig +short NS yourdomain.com`.
    4. Run `terraform apply` to validate ACM, create CloudFront + WAF, and bundle the Route 53 zone into the Free Flat-Rate Plan.
  - *Existing hosted zone*: also set `existing_route53_zone_id = "Z..."` and run a single `terraform apply`.
- **Custom domain with Cloudflare DNS (`$0/mo`)**: set `domain_name = "yourdomain.com"` and `dns_provider = "external"`.
  1. `terraform init -backend-config=backend.hcl`
  2. `terraform apply -target=aws_acm_certificate.portfolio`
  3. Add `terraform output acm_validation_records` CNAMEs in Cloudflare (**DNS only / gray cloud**).
  4. Run `terraform apply` to finish validation and create CloudFront.
  5. Point `@` CNAME (CNAME flattening, **DNS only / gray cloud**) to `terraform output -raw cloudfront_domain_name`.

</details>

### Step 3: Deploy the Main Stack

```bash
terraform init -backend-config=backend.hcl
terraform plan
terraform apply
```

Upload initial site assets (or trigger `.github/workflows/deploy.yml` after configuring OIDC below):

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

## GitHub Actions OIDC CI/CD

Configure these entries under **Settings → Secrets and variables → Actions**:

| Kind | Name | Value | Used by |
| --- | --- | --- | --- |
| **Secret** | `AWS_DEPLOY_ROLE_ARN` | `terraform output -raw github_deploy_role_arn` | `deploy.yml` |
| **Secret** | `S3_BUCKET_NAME` | `terraform output -raw s3_bucket_name` | `deploy.yml` |
| **Secret** | `CLOUDFRONT_DISTRIBUTION_ID` | `terraform output -raw cloudfront_distribution_id` | `deploy.yml` |
| **Secret** | `AWS_TERRAFORM_PLAN_ROLE_ARN` | `terraform output -raw github_terraform_plan_role_arn` | `terraform-plan.yml` |
| **Secret** | `TF_STATE_BUCKET` | `terraform -chdir=bootstrap output -raw state_bucket_name` | `terraform-plan.yml` |
| **Secret** | `BUDGET_ALERT_EMAIL` | Your `budget_alert_email` (`sensitive = true`) | `terraform-plan.yml` |
| **Variable** | `AWS_REGION` | `eu-north-1` (or your `var.aws_region`) | `deploy.yml`, `terraform-plan.yml` |

Optional variables for `terraform-plan.yml` (defaults match `jurczak.live`): `TF_DOMAIN_NAME`, `TF_DNS_PROVIDER`, `TF_ENABLE_CLOUDFRONT_FREE_PLAN`.

> [!NOTE]
> **Why `terraform apply` is not in CI**: Keeping `terraform apply` local via AWS SSO ensures GitHub Actions never holds write permissions over IAM, S3 bucket policies, CloudFront, WAF, or Budgets, while same-repo PRs still get automated `fmt`, `validate`, Trivy IaC scans, sanitized `terraform plan -lock=false` comments, and weekly Monday drift checks.

## Operations & Recovery

<details>
<summary><strong>Bootstrap State Recovery (<code>infra/bootstrap/</code>)</strong></summary>

`infra/bootstrap/` intentionally uses local state (`*.tfstate*` is gitignored) so a fresh AWS account can bootstrap without a pre-existing backend. If you switch machines or lose `infra/bootstrap/terraform.tfstate`, recover cleanly without touching the live bucket:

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

*(Optional, `$0/month`)*: After Step 1 succeeds, you may also store bootstrap's own state in the same bucket under `key = "bootstrap/terraform.tfstate"` using `terraform init -migrate-state`.

</details>

<details>
<summary><strong>Intentional Teardown Procedure</strong></summary>

`aws_s3_bucket.tfstate`, `aws_s3_bucket.site`, `aws_cloudfront_distribution.portfolio`, and `aws_route53_zone.portfolio` set `lifecycle { prevent_destroy = true }` to guard against accidental deletion.

For an intentional `terraform destroy`:
1. Temporarily set `prevent_destroy = false` (or remove the `lifecycle` block) on the guarded resources.
2. Empty all object versions and delete markers from the S3 site bucket first.
3. Run `terraform destroy`. Terraform cancels `aws_pricingplanmanager_subscription` first (free-tier subscriptions cancel immediately) before deleting CloudFront, WAF, and any optional Route 53 zone.

</details>
