<div align="center">

# `jurczak.live`

**Terminal-inspired static site & `$0.00/mo` AWS Terraform stack**

[![Live Site](https://img.shields.io/badge/live-jurczak.live-7dcfff?style=flat-square&logo=amazonaws&logoColor=121316&labelColor=181a1f)](https://jurczak.live/)
[![Deploy Portfolio to AWS](https://img.shields.io/github/actions/workflow/status/marcinjurczak/jurczak.live/deploy.yml?branch=main&style=flat-square&label=deploy&labelColor=181a1f)](https://github.com/marcinjurczak/jurczak.live/actions/workflows/deploy.yml)
[![Terraform Validate](https://img.shields.io/github/actions/workflow/status/marcinjurczak/jurczak.live/terraform-validate.yml?branch=main&style=flat-square&label=tf%20validate%20%2B%20trivy&labelColor=181a1f)](https://github.com/marcinjurczak/jurczak.live/actions/workflows/terraform-validate.yml)
[![Terraform Plan & Drift Check](https://img.shields.io/github/actions/workflow/status/marcinjurczak/jurczak.live/terraform-plan.yml?branch=main&style=flat-square&label=tf%20drift%20check&labelColor=181a1f)](https://github.com/marcinjurczak/jurczak.live/actions/workflows/terraform-plan.yml)
[![Monthly AWS Cost](https://img.shields.io/badge/aws%20cost-%240.00%2Fmo-b4a7f5?style=flat-square&labelColor=181a1f)](./infra/README.md#000month-cost-breakdown)

[Live Site](https://jurczak.live/) · [AWS Infrastructure Guide](./infra/README.md)

</div>

---

Minimal, dark-mode TUI static site built as a single zero-bundler HTML file and hosted on a `$0.00/month` AWS edge architecture managed with Terraform and keyless GitHub Actions OIDC.

## Highlights

| Layer | Design |
| --- | --- |
| **Frontend** | Single-file [`index.html`](./index.html) + custom SVG [`favicon.svg`](./favicon.svg): zero build step, Tailwind CSS, HTMX 2.0.4 partial swaps, client-side XHR shim, JetBrains Mono |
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
<summary><strong>Frontend Implementation Details</strong></summary>

- **Precompiled static CSS & zero 3rd-party JS**: Minified [`assets/styles.css`](./assets/styles.css) compiled with the standalone Tailwind CSS CLI (no runtime Play CDN) and zero-dependency [`assets/app.js`](./assets/app.js) (no HTMX CDN), enabling a strict CSP (`script-src 'self'`, zero `'unsafe-inline'`).
- **Scroll-synced focus**: Tracks scroll position across the viewport to highlight the active section border and sidebar entry.
- **Delegated client partials**: Category filters (`data-partial="/partials/stack?cat=..."`) and expandable `[inspect]` drawers (`data-partial="/partials/project/*"`) swap in-browser cleanly without external libraries.
- **SEO, social cards & error UX**: OpenGraph / Twitter Card meta tags with a 1200x630 TUI [`og-image.png`](./og-image.png), `Person` JSON-LD, [`robots.txt`](./robots.txt), [`sitemap.xml`](./sitemap.xml), and a custom TUI [`404.html`](./404.html).

</details>

## CI/CD Workflows

All GitHub Actions are pinned by full commit SHA.

| Workflow | Trigger | Purpose |
| --- | --- | --- |
| [`deploy.yml`](./.github/workflows/deploy.yml) | Push to `main` (static assets) / manual | Uploads static assets (`index.html`, `404.html`, `og-image.png`, `robots.txt`, `sitemap.xml`, `assets/*`, `blog/*`) to S3 and invalidates CloudFront (`/*`) via keyless OIDC |
| [`site-check.yml`](./.github/workflows/site-check.yml) | PR / push (site assets & CF Function) | Verifies JS syntax (`node --check`), `url-rewrite.js` unit tests, compiled CSS, `sitemap.xml`, JSON-LD, strict CSP hygiene (incl. `blog/*.html`), and links (`lychee`) |
| [`terraform-validate.yml`](./.github/workflows/terraform-validate.yml) | PR / push (`infra/**`) | Runs `terraform fmt -check`, `terraform validate` (`-lockfile=readonly`), and Trivy IaC scan (`HIGH,CRITICAL`) |
| [`terraform-plan.yml`](./.github/workflows/terraform-plan.yml) | Same-repo PR (`infra/**`), Mondays `08:00 UTC`, manual | Runs read-only `terraform plan -lock=false` (sanitized PR comments + drift alerts); `apply` stays manual via AWS SSO |

## Repository Layout

```text
.
├── index.html                        # TUI static site (strict CSP, OpenGraph/JSON-LD, zero 3rd-party JS)
├── 404.html                          # Custom TUI 404 error page (served by CloudFront for 403/404)
├── favicon.svg                       # Custom terminal SVG favicon
├── og-image.png                      # 1200x630 TUI OpenGraph / LinkedIn preview card
├── robots.txt                        # Crawler directives + sitemap pointer
├── sitemap.xml                       # XML sitemap for search engines
├── tailwind.config.js                # Tailwind CSS v3 theme tokens
├── assets/
│   ├── input.css                     # Tailwind CSS source + TUI component rules
│   ├── styles.css                    # Precompiled minified CSS (~16 KB)
│   └── app.js                        # Vanilla JS partial swaps, scroll sync, keyboard nav & Quick Jump
├── .github/workflows/
│   ├── deploy.yml                    # Keyless OIDC static deploy to S3 + CloudFront invalidation
│   ├── site-check.yml                # JS syntax, strict CSP hygiene, XML & lychee broken-link check
│   ├── terraform-validate.yml        # Terraform fmt, validate, and Trivy IaC security scan
│   └── terraform-plan.yml            # Read-only PR plan comments & weekly drift detection
└── infra/                            # $0.00/mo AWS Terraform stack (see infra/README.md)
    ├── bootstrap/                    # Encrypted, versioned S3 remote state bucket (native .tflock)
    ├── functions/url-rewrite.js      # Free CloudFront Function (clean URLs + /cv -> cv.jurczak.site)
    ├── cloudfront.tf                 # CloudFront distribution, OAC, strict CSP, CF Function, custom /404.html
    ├── waf.tf                        # Bundled AWS WAFv2 (Common Rules, IP Reputation, 1k/5m Rate Limit)
    ├── s3.tf                         # Private site bucket (Block Public Access, SSE-S3, SSE-C blocked, lifecycle)
    ├── dns.tf                        # Optional Route 53 or external Cloudflare DNS + ACM TLS certificate
    ├── github_oidc.tf                # Split GitHub Actions OIDC roles (minimal deploy + read-only plan)
    ├── budgets.tf                    # $1 AWS Budgets, $1 Cost Anomaly Detection, Cost Allocation Tags
    └── .trivyignore.yaml             # Documented $0.00/mo IaC scan tradeoffs
```

## Running Locally

Serve the repository locally (required so root-relative `/assets/*` paths resolve cleanly):

```bash
python3 -m http.server 8000
```

To rebuild `assets/styles.css` after changing Tailwind classes:

```bash
tailwindcss -i assets/input.css -o assets/styles.css --minify
```

Then visit `http://localhost:8000`.
