<div align="center">

# `jurczak.live`

**Terminal-inspired personal portfolio & production-hardened `$0.00/mo` AWS Terraform stack**

[![Live Site](https://img.shields.io/badge/live-jurczak.live-7dcfff?style=flat-square&logo=amazonaws&logoColor=121316&labelColor=181a1f)](https://jurczak.live/)
[![Deploy Portfolio to AWS](https://img.shields.io/github/actions/workflow/status/marcinjurczak/jurczak.live/deploy.yml?branch=main&style=flat-square&label=deploy&labelColor=181a1f)](https://github.com/marcinjurczak/jurczak.live/actions/workflows/deploy.yml)
[![Terraform Validate](https://img.shields.io/github/actions/workflow/status/marcinjurczak/jurczak.live/terraform-validate.yml?branch=main&style=flat-square&label=tf%20validate%20%2B%20trivy&labelColor=181a1f)](https://github.com/marcinjurczak/jurczak.live/actions/workflows/terraform-validate.yml)
[![Terraform Plan & Drift Check](https://img.shields.io/github/actions/workflow/status/marcinjurczak/jurczak.live/terraform-plan.yml?branch=main&style=flat-square&label=tf%20drift%20check&labelColor=181a1f)](https://github.com/marcinjurczak/jurczak.live/actions/workflows/terraform-plan.yml)
[![Monthly AWS Cost](https://img.shields.io/badge/aws%20cost-%240.00%2Fmo-b4a7f5?style=flat-square&labelColor=181a1f)](./infra/README.md#000month-cost-breakdown)

[Live Site](https://jurczak.live/) · [AWS Infrastructure Guide](./infra/README.md) · [CV (PDF)](https://marcinjurczak.github.io/cv/)

</div>

---

Personal portfolio website for **Marcin Jurczak** (Site Reliability & DevOps Engineer) — built as a zero-bundler, dark-mode TUI static site and hosted on a hardened, `$0.00/month` AWS edge architecture managed with Terraform and keyless GitHub Actions OIDC.

## Highlights

| Layer | Design |
| --- | --- |
| **Frontend** | Single-file [`index.html`](./index.html) + custom SVG [`favicon.svg`](./favicon.svg) — zero build step, Tailwind CSS, HTMX 2.0.4 partial swaps, client-side XHR shim, JetBrains Mono |
| **Navigation** | Keyboard-first TUI layout with Vim bindings, scroll-synced active section borders, and a `/` Quick Jump command palette |
| **AWS Edge & Origin** | Private S3 origin (OAC SigV4, Block Public Access, SSE-S3, SSE-C blocked) behind CloudFront Flat-Rate **FREE** Plan + AWS WAFv2 + `Managed-SecurityHeadersPolicy` + `<meta>` CSP |
| **Keyless CI/CD** | Split IAM OIDC roles: ultra-scoped deploy role (`production` environment, `s3:PutObject` on 2 keys + CloudFront invalidation) + strictly read-only PR `terraform plan` & weekly drift check role |
| **FinOps Guardrails** | `$0.00/month` flat-rate no-overage CloudFront cap, `$1.00` AWS Budgets (`include_credit = false`), `$1.00` daily Cost Anomaly Detection, active Cost Allocation Tags, and Cost Optimization Hub |

## Architecture

```mermaid
flowchart LR
  Visitor["Visitor (HTTPS / HTTP3)"] --> CF_DNS["Cloudflare DNS"]
  CF_DNS --> WAF["AWS WAFv2<br/>Common Rules · IP Rep · Rate Limit"]
  WAF --> CF["Amazon CloudFront<br/>Flat-Rate FREE Plan · Managed Security Headers"]
  CF -- "SigV4 via OAC" --> S3["Private S3 Origin<br/>SSE-S3 · SSE-C Blocked · Versioned"]

  GHA["GitHub Actions (OIDC)"] -- "environment:production" --> DeployRole["Deploy Role<br/>PutObject (2 keys) + Invalidation"]
  DeployRole --> S3
  DeployRole --> CF

  GHA -- "same-repo PR / weekly drift" --> PlanRole["Read-Only Plan Role<br/>Zero AWS Writes"]
  PlanRole -. "terraform plan -lock=false" .-> State["S3 Remote State<br/>Native .tflock"]
```

> [!TIP]
> Full architecture details, cost breakdown, OIDC setup, and recovery runbooks live in **[`infra/README.md`](./infra/README.md)**.

## Keyboard Shortcuts

| Key | Action |
| --- | --- |
| <kbd>j</kbd> / <kbd>k</kbd> | Move to the next / previous section |
| <kbd>1</kbd> – <kbd>5</kbd> | Jump directly to sections `01`–`05` |
| <kbd>/</kbd> | Open **Quick Jump** command palette (<kbd>↑</kbd>/<kbd>↓</kbd> or <kbd>Ctrl</kbd>+<kbd>j</kbd>/<kbd>k</kbd>, <kbd>Enter</kbd>, <kbd>Esc</kbd>) |

<details>
<summary><strong>Portfolio Sections &amp; Interactive Features</strong></summary>

| # | Section | Contents |
| --- | --- | --- |
| `01` | **Overview** (`#overview`) | Summary bio, AWS Solutions Architect – Associate (`SAA-C03`), Gdańsk University of Technology CS degrees, and languages |
| `02` | **Experience** (`#experience`) | Career highlights across Hapag-Lloyd Knowledge Center and Intel Technology Poland |
| `03` | **Projects** (`#projects`) | Bare-metal GitOps [`homelab`](https://github.com/marcinjurczak/homelab) and AWS Terraform [`jurczak.live`](https://github.com/marcinjurczak/jurczak.live) (with interactive `[inspect]` HTMX drawers), [Seerr Helm chart PR #2979](https://github.com/seerr-team/seerr/pull/2979), Ansible workstation IaC, and Typst Markdown [CV](https://github.com/marcinjurczak/cv) |
| `04` | **Stack** (`#stack`) | HTMX-filterable technical stack across Cloud & IaC, Containers & Orchestration, CI/CD, Observability, Security & Testing, Networking, Programming, and Linux & Systems |
| `05` | **Links / Contact** (`#contact`) | GitHub, LinkedIn, compiled [CV PDF](https://marcinjurczak.github.io/cv/), homelab repository, and quick-jump trigger |

- **HTMX partial swaps**: Stack category filters (`/partials/stack?cat=...`) and project `[inspect]` drawers (`/partials/project/homelab`, `/partials/project/jurczak-live`) use genuine HTMX attributes (`hx-get`, `hx-target`, `hx-swap`).
- **Standalone XHR shim**: An inline `XMLHttpRequest` interceptor serves `/partials/*` locally so the page works as a pure static file with no backend.

</details>

## CI/CD Workflows

| Workflow | Trigger | Purpose |
| --- | --- | --- |
| [`deploy.yml`](./.github/workflows/deploy.yml) | Push to `main` (`index.html`, `favicon.svg`) / manual | Uploads static assets to S3 (`s-maxage=31536000`) and invalidates CloudFront (`/*`) via keyless OIDC |
| [`terraform-validate.yml`](./.github/workflows/terraform-validate.yml) | PR / push (`infra/**`) | Runs `terraform fmt -check`, `terraform validate` (`-lockfile=readonly`), and Trivy IaC scan (`HIGH,CRITICAL`) |
| [`terraform-plan.yml`](./.github/workflows/terraform-plan.yml) | Same-repo PR (`infra/**`), Mondays `08:00 UTC`, manual | Runs read-only `terraform plan -lock=false` (sanitized PR comments + drift alerts); `apply` stays manual via AWS SSO |

## Repository Layout

```text
.
├── index.html                        # Standalone TUI portfolio (Tailwind CDN, HTMX, inline XHR shim, <meta> CSP)
├── favicon.svg                       # Custom terminal SVG favicon
├── .github/workflows/
│   ├── deploy.yml                    # Keyless OIDC static deploy to S3 + CloudFront invalidation
│   ├── terraform-validate.yml        # Terraform fmt, validate, and Trivy IaC security scan
│   └── terraform-plan.yml            # Read-only PR plan comments & weekly drift detection
└── infra/                            # $0.00/mo AWS Terraform stack (see infra/README.md)
    ├── bootstrap/                    # Encrypted, versioned S3 remote state bucket (native .tflock)
    ├── cloudfront.tf                 # CloudFront distribution, OAC, Managed-SecurityHeadersPolicy, Flat-Rate FREE Plan
    ├── waf.tf                        # Bundled AWS WAFv2 (Common Rules, IP Reputation, 1k/5m Rate Limit)
    ├── s3.tf                         # Private site bucket (Block Public Access, SSE-S3, SSE-C blocked, lifecycle)
    ├── dns.tf                        # Optional Route 53 or external Cloudflare DNS + ACM TLS certificate
    ├── github_oidc.tf                # Split GitHub Actions OIDC roles (minimal deploy + read-only plan)
    ├── budgets.tf                    # $1 AWS Budgets, $1 Cost Anomaly Detection, Cost Allocation Tags
    └── .trivyignore.yaml             # Documented $0.00/mo IaC scan tradeoffs
```

## Running Locally

Open [`index.html`](./index.html) directly in a browser, or serve it locally:

```bash
python3 -m http.server 8000
```

Then visit `http://localhost:8000`.
