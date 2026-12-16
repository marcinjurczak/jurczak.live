# Portfolio — Marcin Jurczak

Personal portfolio website for **Marcin Jurczak** (DevOps & Infrastructure Engineer), designed as a single-file, dark-mode, terminal/TUI-inspired static site with keyboard-first navigation and HTMX-powered interactions.

## Overview

The entire site lives in [`index.html`](./index.html) with no build step or bundler required. It uses an asymmetric two-column layout: a sticky left sidebar with identity, section navigation, and keyboard hints, paired with hairline-bordered TUI sections on the right.

### Sections

| # | Section | Description |
|---|---------|-------------|
| `01` | **Overview** (`#overview`) | Short bio focused on cloud infrastructure, Kubernetes platforms, GitOps, IaC, and observability. |
| `02` | **Projects** (`#projects`) | Featured projects including [`homelab`](https://github.com/marcinjurczak/homelab) (with an interactive `[inspect]` architecture drawer) and a `cloud-iac-modules` placeholder slot. |
| `03` | **Stack** (`#stack`) | Filterable technical stack covering Cloud & IaC, Containers & Orchestration, CI/CD, Observability, Security & Testing, and Networking. |
| `04` | **Links / Contact** (`#contact`) | Links to GitHub, the homelab repository, a click-to-copy email button, and the quick-jump trigger. |

## Features & Keyboard Shortcuts

- **Vim-style & numeric navigation**:
  - `j` / `k` — move to the next / previous section
  - `1`–`4` — jump directly to a section
  - `/` — open the **Quick Jump** command palette (`↑`/`↓` or `Ctrl+j`/`Ctrl+k` to navigate, `Enter` to execute, `Esc` to close)
- **Scroll-synced focus**: Uses `IntersectionObserver` to highlight the active section border and corresponding sidebar item as you scroll.
- **HTMX partial swaps**: Stack category filters (`/partials/stack?cat=...`) and the homelab `[inspect]` toggle (`/partials/project/homelab`) use genuine HTMX attributes (`hx-get`, `hx-target`, `hx-swap`).
- **Standalone client-side XHR shim**: An inline `XMLHttpRequest` interceptor serves `/partials/*` routes locally so the page works as a pure static file without a backend.
- **Click-to-copy email**: Copies the contact address to the clipboard with inline visual confirmation.

## Tech Stack

- **HTML5 & Vanilla JavaScript** — single self-contained file (`index.html`)
- **Tailwind CSS** (CDN) — dark theme palette (`#121316` background, `#181a1f` surface, `#7dcfff` cyan and `#b4a7f5` lavender accents)
- **HTMX 2.0.4** (CDN) — partial HTML swaps for project inspection and stack filtering
- **JetBrains Mono** (Google Fonts) — monospace typography

## Running Locally

Open `index.html` directly in a browser, or serve it with any static file server:

```bash
python3 -m http.server 8000
```

Then visit `http://localhost:8000`.

## Customization

- **Content & Links**: Edit the HTML sections, `STACK_DATA`, and `COMMANDS` inside `index.html` (including replacing the `marcin@example.com` placeholder email and the `cloud-iac-modules` placeholder project).
- **Connecting a Real Backend**: Implement HTML fragment endpoints for `/partials/stack?cat=<category>` and `/partials/project/homelab`, then remove the XHR interceptor block in the inline `<script>`.
