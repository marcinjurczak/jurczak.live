# Portfolio - Marcin Jurczak

Personal portfolio website for **Marcin Jurczak** (Site Reliability & DevOps Engineer), hosted on AWS (S3 + CloudFront) at **[jurczak.live](https://jurczak.live/)**.

Designed as a lightweight, dark-mode, terminal/TUI-inspired static site with keyboard-first navigation and HTMX-powered interactions.

## Overview

The site consists of [`index.html`](./index.html) and a custom terminal SVG favicon ([`favicon.svg`](./favicon.svg)), with no build step or bundler required. It uses an asymmetric two-column layout: a sticky left sidebar with identity, section navigation, and keyboard hints, paired with hairline-bordered TUI sections on the right.

### Sections

| # | Section | Description |
|---|---------|-------------|
| `01` | **Overview** (`#overview`) | Summary bio, AWS Solutions Architect – Associate (SAA-C03) certification, Gdańsk University of Technology CS degrees, and languages. |
| `02` | **Experience** (`#experience`) | Career highlights across Hapag-Lloyd Knowledge Center and Intel Technology Poland. |
| `03` | **Projects** (`#projects`) | Bare-metal GitOps [`homelab`](https://github.com/marcinjurczak/homelab) and AWS Terraform [`jurczak.live`](https://github.com/marcinjurczak/jurczak.live) (both with interactive `[inspect]` drawers), [Seerr Helm chart PR #2979](https://github.com/seerr-team/seerr/pull/2979), Ansible workstation IaC, and the Typst Markdown [CV](https://github.com/marcinjurczak/cv). |
| `04` | **Stack** (`#stack`) | Filterable technical stack covering Cloud & IaC, Containers & Orchestration, CI/CD, Observability, Security & Testing, Networking, Programming, and Linux & Systems. |
| `05` | **Links / Contact** (`#contact`) | Links to GitHub, LinkedIn, compiled [CV PDF](https://marcinjurczak.github.io/cv/), homelab repository, and the quick-jump trigger. |

## Features & Keyboard Shortcuts

- **Vim-style & numeric navigation**:
  - `j` / `k` - move to the next / previous section
  - `1`–`5` - jump directly to a section
  - `/` - open the **Quick Jump** command palette (`↑`/`↓` or `Ctrl+j`/`Ctrl+k` to navigate, `Enter` to execute, `Esc` to close)
- **Scroll-synced focus**: Tracks scroll position smoothly across the full page height to highlight the active section border and corresponding sidebar item as you scroll.
- **HTMX partial swaps**: Stack category filters (`/partials/stack?cat=...`) and the project `[inspect]` drawers (`/partials/project/homelab`, `/partials/project/jurczak-live`) use genuine HTMX attributes (`hx-get`, `hx-target`, `hx-swap`).
- **Standalone client-side XHR shim**: An inline `XMLHttpRequest` interceptor serves `/partials/*` routes locally so the page works as a pure static file without a backend.

## Tech Stack

- **HTML5, SVG & Vanilla JavaScript** - static `index.html` + terminal `favicon.svg`
- **Tailwind CSS** (CDN) - dark theme palette (`#121316` background, `#181a1f` surface, `#7dcfff` cyan and `#b4a7f5` lavender accents)
- **HTMX 2.0.4** (CDN) - partial HTML swaps for project inspection and stack filtering
- **JetBrains Mono** (Google Fonts) - monospace typography

## Running Locally

Open `index.html` directly in a browser, or serve it with any static file server:

```bash
python3 -m http.server 8000
```

Then visit `http://localhost:8000`.

## AWS Deployment (Terraform)

This repository also includes a $0/month AWS infrastructure stack under [`infra/`](./infra/README.md):

- **Private S3 + CloudFront (OAC)** with HTTPS redirect, HTTP/2+3, AWS `Managed-SecurityHeadersPolicy` + `<meta>` CSP, and long-lived edge caching (`s-maxage=31536000`, 24h error cache)
- **CloudFront Flat-Rate FREE Plan** ($0/month, no overage fees, bundling AWS WAFv2, DDoS protection, 5 GB S3 storage credits, and external Cloudflare DNS)
- **Remote Terraform state** in S3 with native S3 lockfiles (`infra/bootstrap/`) and automated expired delete-marker cleanup
- **Keyless GitHub Actions CI/CD (OIDC)**:
  - [`.github/workflows/deploy.yml`](./.github/workflows/deploy.yml) — deploys `index.html` & `favicon.svg` to S3 and invalidates CloudFront via a minimal deploy role scoped to the `production` environment
  - [`.github/workflows/terraform-validate.yml`](./.github/workflows/terraform-validate.yml) — runs `terraform fmt -check`, `terraform validate`, and Trivy IaC security scanning on PRs/pushes touching `infra/`
  - [`.github/workflows/terraform-plan.yml`](./.github/workflows/terraform-plan.yml) — runs read-only `terraform plan -lock=false` on same-repo PRs (posting sanitized diffs) and weekly Monday drift detection via a separate read-only OIDC role (`terraform apply` intentionally remains manual via AWS SSO)
- **Cost guardrails ($0/month)** — AWS Budgets (`$1.00` monthly alert with `include_credit = false`), AWS Cost Anomaly Detection (`$1.00` daily threshold), active Cost Allocation Tags (`Project`, `ManagedBy`, `Repo`, `Component`), and Cost Optimization Hub

See [`infra/README.md`](./infra/README.md) for the step-by-step bootstrap and deployment guide.
