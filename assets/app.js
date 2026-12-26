(function () {
  'use strict';

  /* =========================================================================
   * 1. DATA & PARTIAL TEMPLATES (zero-dependency vanilla JS client partials)
   * ========================================================================= */
  const STACK_DATA = [
    {
      key: 'cloud',
      label: 'Cloud & IaC',
      summary: 'AWS, Terraform, Ansible',
      details: [
        { area: 'AWS Compute & Scale', items: 'EC2, Auto Scaling, ephemeral Spot Instances, ECS Fargate' },
        { area: 'AWS Core & Edge', items: 'VPC, IAM (OIDC), S3, CloudFront (OAC), ACM, Route 53, Budgets' },
        { area: 'Provisioning', items: 'Terraform (autoscaling runner fleets, ECS Fargate pipelines, S3/CloudFront stacks, native S3 lockfiles, Trivy MR gates)' },
        { area: 'Configuration Mgmt', items: 'Ansible (idempotent roles, sysctl tuning, repeatable workstation setups)' },
        { area: 'Certification', items: 'AWS Certified Solutions Architect – Associate (SAA-C03)' },
      ],
    },
    {
      key: 'containers',
      label: 'Containers & Orch.',
      summary: 'Kubernetes, Helm, Docker',
      details: [
        { area: 'Orchestration', items: 'Kubernetes, bare-metal multi-arch k3s (7 nodes, 180+ pods), kind (CI smoke tests)' },
        { area: 'Packaging & GitOps', items: 'Helm (chart authoring & OSS PRs), FluxCD reconciliation' },
        { area: 'Stateful & Storage', items: 'CloudNativePG (PostgreSQL clusters), Longhorn (replicated NVMe storage)' },
        { area: 'Container Runtime', items: 'Docker (cross-compilation toolchains, isolated CI executors)' },
      ],
    },
    {
      key: 'cicd',
      label: 'CI/CD',
      summary: 'GitHub Actions, GitLab CI/CD, FluxCD, Jenkins',
      details: [
        { area: 'Platforms', items: 'Git, GitHub Actions, GitLab CI/CD, GitLab Runner, Jenkins' },
        { area: 'Runner Fleets', items: 'Self-hosted GitHub Actions (~64 Linux/Windows executors), Kubernetes ARC, EC2 Auto Scaling GitLab Runners' },
        { area: 'GitOps & Automation', items: 'FluxCD, Renovate, ephemeral kind reconciliation smoke tests' },
        { area: 'Release Pipelines', items: 'Keyless AWS OIDC deploys, in-place WAR deployments, LLM-assisted MR risk analysis, job timeouts & health checks' },
      ],
    },
    {
      key: 'observability',
      label: 'Observability',
      summary: 'Datadog, Prometheus, Grafana, Loki, Alertmanager',
      details: [
        { area: 'Enterprise APM', items: 'Datadog APM, version-controlled JSON dashboards & monitors (72 WebSphere servers, ~50k queries/s DB2)' },
        { area: 'Metrics & Alerting', items: 'Prometheus, Alertmanager, Grafana' },
        { area: 'Logging & Collection', items: 'Loki, Grafana Alloy' },
        { area: 'Synthetic & RCA', items: 'Gatus endpoint monitoring, cross-repo incident correlation & postmortems' },
      ],
    },
    {
      key: 'security',
      label: 'Security & Testing',
      summary: 'Trivy, Coverity, SOPS, k6',
      details: [
        { area: 'Static & IaC Scanning', items: 'Trivy (Terraform security gates), Coverity (C/C++ SAST & PR triage), gitleaks, kube-linter' },
        { area: 'Secrets & Identity', items: 'SOPS + Age encryption, Authentik SSO, keyless GitHub IAM OIDC' },
        { area: 'Edge & Cloud Security', items: 'AWS WAFv2 (Common, IP Reputation, rate limits), CloudFront OAC, HSTS/CSP headers' },
        { area: 'Cluster Hardening', items: 'Pod Security Admission (restricted), NetworkPolicy isolation' },
        { area: 'Load & Stress Testing', items: 'k6, k6-operator' },
      ],
    },
    {
      key: 'networking',
      label: 'Networking',
      summary: 'Traefik, MetalLB, Tailscale, DNS, HTTPS/TLS',
      details: [
        { area: 'Ingress & Load Balancing', items: 'Traefik reverse proxy, MetalLB bare-metal LoadBalancer' },
        { area: 'Mesh & Private Access', items: 'Tailscale Split DNS, Tailscale Kubernetes operator' },
        { area: 'Core Protocols', items: 'DNS, HTTPS/TLS, reverse proxies, load balancing' },
      ],
    },
    {
      key: 'programming',
      label: 'Programming',
      summary: 'Python, Bash, C, C++, Make',
      details: [
        { area: 'Automation & Tooling', items: 'Python (MR parsing & LLM release workflows), Bash (deploy & repo migration toolkits)' },
        { area: 'Systems & Build', items: 'C, C++, Make (multi-platform SDK & toolchain builds)' },
        { area: 'Templates & IaC', items: 'Terraform HCL, Helm Go templates, YAML, Markdown, Typst' },
      ],
    },
    {
      key: 'linux',
      label: 'Linux & Systems',
      summary: 'Linux, Performance Tuning, Cross-compilation',
      details: [
        { area: 'Distributions', items: 'Debian, Ubuntu, RHEL, Arch Linux' },
        { area: 'Tuning & Operations', items: 'sysctl kernel/network tuning via Ansible, performance tuning, production troubleshooting' },
        { area: 'Cross-compilation', items: 'Multi-target builds for Linux, Windows, ESXi (6.3 → 9.0), EFI (UDK2010 → EDK2), FreeBSD, Solaris' },
      ],
    },
  ];

  let homelabExpanded = false;
  let portfolioInfraExpanded = false;

  function renderStackPartial(category) {
    if (!category || category === 'all') {
      const rows = STACK_DATA.map(
        (row) => `
      <div class="htmx-fade grid grid-cols-1 sm:grid-cols-[190px_1fr] gap-1 sm:gap-4 items-baseline">
        <button
          type="button"
          data-partial="/partials/stack?cat=${row.key}"
          data-target="#stack-content"
          class="text-left text-xs text-cyan/90 hover:text-cyan transition-colors cursor-pointer"
        >${row.label}</button>
        <span class="text-ink/90 leading-relaxed">${row.summary}</span>
      </div>`
      ).join('');

      return `${rows}
      <p class="htmx-fade pt-3 text-xs text-subtle">
        select a category to inspect granular details
      </p>`;
    }

    const cat = STACK_DATA.find((row) => row.key === category);
    if (!cat) {
      return '<p class="text-xs text-muted">Category not found.</p>';
    }

    const detailRows = cat.details
      .map(
        (detail) => `
      <div class="grid grid-cols-1 sm:grid-cols-[190px_1fr] gap-1 sm:gap-4 items-baseline">
        <span class="text-xs text-lavender/90">${detail.area}</span>
        <span class="text-ink/90 leading-relaxed">${detail.items}</span>
      </div>`
      )
      .join('');

    return `
      <div class="htmx-fade space-y-3.5">
        <div class="flex items-baseline justify-between gap-4 pb-3 border-b border-hairline/70">
          <span class="text-xs text-cyan font-medium">${cat.label}</span>
          <button
            type="button"
            data-partial="/partials/stack?cat=all"
            data-target="#stack-content"
            class="text-xs text-subtle hover:text-ink transition-colors cursor-pointer"
          >[← all]</button>
        </div>
        ${detailRows}
      </div>`;
  }

  function renderHomelabInspectPartial() {
    homelabExpanded = !homelabExpanded;
    const btn = document.getElementById('homelab-inspect-btn');
    if (btn) {
      btn.textContent = homelabExpanded ? '[close]' : '[inspect]';
      btn.setAttribute('aria-expanded', String(homelabExpanded));
    }
    if (!homelabExpanded) {
      return '';
    }
    return `
      <div class="htmx-fade mt-4 p-4 bg-surface/70 border border-hairline rounded-[2px] text-xs space-y-2.5 text-muted">
        <div class="grid grid-cols-1 sm:grid-cols-2 gap-x-6 gap-y-1.5 text-ink/90">
          <span><span class="text-cyan">cluster:</span> 7-node multi-arch bare-metal k3s (180+ pods)</span>
          <span><span class="text-lavender">storage:</span> 8× CloudNativePG on Longhorn NVMe</span>
          <span><span class="text-cyan">ci/cd:</span> GitHub Actions + ARC runners, kind Flux tests</span>
          <span><span class="text-lavender">security:</span> SOPS+Age, PSA restricted, Authentik SSO</span>
          <span><span class="text-cyan">observability:</span> Prometheus, Grafana, Loki, Alloy, Gatus</span>
          <span><span class="text-lavender">network/os:</span> Traefik, MetalLB, Tailscale, Ansible sysctl</span>
        </div>
        <p class="leading-relaxed pt-1 border-t border-hairline/70">
          GitOps-driven bare-metal infrastructure validated on every PR with Trivy, gitleaks,
          kube-linter, Renovate, and ephemeral kind reconciliation smoke tests, plus automated
          k6 load testing via k6-operator.
        </p>
      </div>`;
  }

  function renderPortfolioInfraInspectPartial() {
    portfolioInfraExpanded = !portfolioInfraExpanded;
    const btn = document.getElementById('portfolio-infra-inspect-btn');
    if (btn) {
      btn.textContent = portfolioInfraExpanded ? '[close]' : '[inspect]';
      btn.setAttribute('aria-expanded', String(portfolioInfraExpanded));
    }
    if (!portfolioInfraExpanded) {
      return '';
    }
    return `
      <div class="htmx-fade mt-4 p-4 bg-surface/70 border border-hairline rounded-[2px] text-xs space-y-2.5 text-muted">
        <div class="grid grid-cols-1 sm:grid-cols-2 gap-x-6 gap-y-1.5 text-ink/90">
          <span><span class="text-cyan">origin:</span> Private S3 (Block Public Access, SSE-S3, OAC SigV4)</span>
          <span><span class="text-lavender">edge / waf:</span> CloudFront Free Plan + WAFv2 (Common, IP Rep, rate limit)</span>
          <span><span class="text-cyan">headers / tls:</span> ACM TLS, HSTS, strict CSP (no unsafe-inline), CloudFront Function clean URLs</span>
          <span><span class="text-lavender">ci / cd:</span> Keyless GitHub Actions IAM OIDC (production env locked)</span>
          <span><span class="text-cyan">state:</span> Remote S3 backend + native Terraform 1.10+ S3 lockfiles</span>
          <span><span class="text-lavender">cost:</span> $0.00/mo flat-rate Free Plan + $1.00 AWS Budgets alert</span>
        </div>
        <p class="leading-relaxed pt-1 border-t border-hairline/70">
          Managed with Terraform under <span class="text-ink/90">infra/</span> and validated in CI.
          Every push to <span class="text-ink/90">main</span> syncs static assets to S3 and
          invalidates CloudFront with zero stored AWS credentials.
        </p>
      </div>`;
  }

  /**
   * Zero-dependency delegated click handler for client-side partial swaps
   * (stack category filters + project inspect drawers) and Quick Jump triggers.
   */
  function handlePartialRequest(url, targetSelector) {
    const target = document.querySelector(targetSelector);
    if (!target) return;

    let html = '';
    try {
      const parsed = new URL(url, window.location.origin);
      if (parsed.pathname === '/partials/stack') {
        const cat = parsed.searchParams.get('cat') || 'all';
        html = renderStackPartial(cat);
        updateActiveStackFilterUI(cat);
      } else if (parsed.pathname === '/partials/project/homelab') {
        html = renderHomelabInspectPartial();
      } else if (parsed.pathname === '/partials/project/jurczak-live') {
        html = renderPortfolioInfraInspectPartial();
      }
    } catch (_err) {
      html = '<p class="text-xs text-muted">Unable to load partial.</p>';
    }
    target.innerHTML = html;
  }

  document.addEventListener('click', (e) => {
    const partialBtn = e.target.closest('[data-partial]');
    if (partialBtn) {
      e.preventDefault();
      handlePartialRequest(partialBtn.dataset.partial, partialBtn.dataset.target);
      return;
    }
    const actionBtn = e.target.closest('[data-action="open-quick-jump"]');
    if (actionBtn) {
      e.preventDefault();
      openQuickJump();
    }
  });

  function updateActiveStackFilterUI(activeCat) {
    document.querySelectorAll('.stack-filter').forEach((btn) => {
      const isMatch = btn.dataset.cat === activeCat;
      btn.classList.toggle('text-cyan', isMatch);
      btn.classList.toggle('text-muted', !isMatch);
      btn.setAttribute('aria-pressed', String(isMatch));
    });
  }

  /* =========================================================================
   * 2. SECTION FOCUS, SCROLL SYNC & KEYBOARD NAVIGATION (j/k, 1-5)
   * ========================================================================= */
  const sections = Array.from(document.querySelectorAll('main > section[id]'));
  const navItems = Array.from(document.querySelectorAll('.nav-item'));
  let activeIndex = 0;
  let isProgrammaticScroll = false;
  let programmaticScrollTimer = null;

  function unlockProgrammaticScroll() {
    isProgrammaticScroll = false;
    if (programmaticScrollTimer) {
      clearTimeout(programmaticScrollTimer);
      programmaticScrollTimer = null;
    }
  }

  function setActiveSection(index, shouldScroll = false) {
    if (index < 0 || index >= sections.length) return;
    activeIndex = index;
    const targetId = sections[index].id;

    sections.forEach((sec, i) => {
      sec.classList.toggle('is-focused', i === index);
    });

    navItems.forEach((link) => {
      const isMatch = link.dataset.navTarget === targetId;
      const idxSpan = link.querySelector('.nav-idx');
      link.classList.toggle('text-ink', isMatch);
      link.classList.toggle('text-muted', !isMatch);
      if (idxSpan) {
        idxSpan.classList.toggle('text-cyan', isMatch);
        idxSpan.classList.toggle('text-subtle', !isMatch);
      }
    });

    if (shouldScroll) {
      isProgrammaticScroll = true;
      clearTimeout(programmaticScrollTimer);
      programmaticScrollTimer = setTimeout(unlockProgrammaticScroll, 800);
      sections[index].scrollIntoView({ behavior: 'smooth', block: 'start' });
    }
  }

  // Sync active section smoothly across the full page height, including tall
  // sections and short bottom sections that cannot scroll to the top edge.
  let scrollRafId = null;

  function syncActiveSectionFromScroll() {
    scrollRafId = null;
    if (isProgrammaticScroll || sections.length === 0) return;

    const scrollY = window.scrollY;
    const viewportHeight = window.innerHeight;
    const docHeight = document.documentElement.scrollHeight;
    const maxScroll = docHeight - viewportHeight;
    if (maxScroll <= 0) return;

    const progress = Math.min(Math.max(scrollY / maxScroll, 0), 1);
    const firstRect = sections[0].getBoundingClientRect();
    const lastRect = sections[sections.length - 1].getBoundingClientRect();
    const firstTop = firstRect.top + scrollY;
    const firstMid = firstTop + firstRect.height / 2;
    const lastMid = lastRect.top + scrollY + lastRect.height / 2;

    // Keep reading anchor in the upper viewport for top/middle sections (clamped
    // inside section 1 at scrollY=0), then glide smoothly to the final section
    // midpoint as we reach the bottom.
    const topAnchor = Math.max(firstTop + 1, Math.min(viewportHeight * 0.22, firstMid));
    const bottomAnchor = Math.max(topAnchor, lastMid - maxScroll);
    const viewportAnchor = topAnchor + Math.pow(progress, 1.5) * (bottomAnchor - topAnchor);
    const docAnchor = scrollY + viewportAnchor;

    let nextIndex = 0;
    for (let i = 0; i < sections.length; i++) {
      const secTop = sections[i].getBoundingClientRect().top + scrollY;
      if (secTop <= docAnchor) {
        nextIndex = i;
      }
    }

    if (nextIndex !== activeIndex) {
      setActiveSection(nextIndex, false);
    }
  }

  window.addEventListener(
    'scroll',
    () => {
      if (scrollRafId === null) {
        scrollRafId = window.requestAnimationFrame(syncActiveSectionFromScroll);
      }
    },
    { passive: true }
  );
  window.addEventListener('scrollend', unlockProgrammaticScroll, { passive: true });
  window.addEventListener('wheel', unlockProgrammaticScroll, { passive: true });
  window.addEventListener('touchstart', unlockProgrammaticScroll, { passive: true });
  window.addEventListener('resize', () => {
    if (scrollRafId === null) {
      scrollRafId = window.requestAnimationFrame(syncActiveSectionFromScroll);
    }
  }, { passive: true });

  // Sidebar click smooth sync
  navItems.forEach((link, idx) => {
    link.addEventListener('click', (e) => {
      e.preventDefault();
      setActiveSection(idx, true);
    });
  });

  /* =========================================================================
   * 3. QUICK JUMP MODAL (`/`)
   * ========================================================================= */
  const modal = document.getElementById('quick-jump-modal');
  const modalInput = document.getElementById('quick-jump-input');
  const modalList = document.getElementById('quick-jump-list');

  const COMMANDS = [
    { label: 'Jump to Overview', hint: '01', action: () => setActiveSection(0, true) },
    { label: 'Jump to Experience', hint: '02', action: () => setActiveSection(1, true) },
    { label: 'Jump to Projects', hint: '03', action: () => setActiveSection(2, true) },
    { label: 'Jump to Stack', hint: '04', action: () => setActiveSection(3, true) },
    { label: 'Jump to Contact / Links', hint: '05', action: () => setActiveSection(4, true) },
    {
      label: 'Open CV (PDF)',
      hint: '↗',
      action: () => window.open('https://cv.jurczak.site/', '_blank', 'noopener'),
    },
    {
      label: 'Open GitHub Profile',
      hint: '↗',
      action: () => window.open('https://github.com/marcinjurczak', '_blank', 'noopener'),
    },
    {
      label: 'Open LinkedIn Profile',
      hint: '↗',
      action: () => window.open('https://linkedin.com/in/marcin-jurczak', '_blank', 'noopener'),
    },
    {
      label: 'Open homelab on GitHub',
      hint: '↗',
      action: () => window.open('https://github.com/marcinjurczak/homelab', '_blank', 'noopener'),
    },
    {
      label: 'Open jurczak.live on GitHub',
      hint: '↗',
      action: () => window.open('https://github.com/marcinjurczak/jurczak.live', '_blank', 'noopener'),
    },
    {
      label: 'Inspect AWS Infra (jurczak.live)',
      hint: 'infra',
      action: () => {
        setActiveSection(2, true);
        const btn = document.getElementById('portfolio-infra-inspect-btn');
        if (btn && !portfolioInfraExpanded) btn.click();
      },
    },
    {
      label: 'Open AWS SAA-C03 Credly Badge',
      hint: '↗',
      action: () =>
        window.open(
          'https://www.credly.com/badges/2c85200c-bd9f-405f-98a4-2fa6fd13abca/public_url',
          '_blank',
          'noopener'
        ),
    },
    {
      label: 'Filter Stack: All',
      hint: 'stack',
      action: () => triggerStackFilter('all'),
    },
    {
      label: 'Filter Stack: Cloud & IaC',
      hint: 'stack',
      action: () => triggerStackFilter('cloud'),
    },
    {
      label: 'Filter Stack: Containers & Orchestration',
      hint: 'stack',
      action: () => triggerStackFilter('containers'),
    },
    {
      label: 'Filter Stack: CI/CD',
      hint: 'stack',
      action: () => triggerStackFilter('cicd'),
    },
    {
      label: 'Filter Stack: Observability',
      hint: 'stack',
      action: () => triggerStackFilter('observability'),
    },
    {
      label: 'Filter Stack: Security & Testing',
      hint: 'stack',
      action: () => triggerStackFilter('security'),
    },
    {
      label: 'Filter Stack: Networking',
      hint: 'stack',
      action: () => triggerStackFilter('networking'),
    },
    {
      label: 'Filter Stack: Programming',
      hint: 'stack',
      action: () => triggerStackFilter('programming'),
    },
    {
      label: 'Filter Stack: Linux & Systems',
      hint: 'stack',
      action: () => triggerStackFilter('linux'),
    },
  ];

  function triggerStackFilter(cat) {
    setActiveSection(3, true);
    const btn = document.querySelector(`.stack-filter[data-cat="${cat}"]`);
    if (btn) btn.click();
  }

  let filteredCommands = [...COMMANDS];
  let selectedCmdIndex = 0;

  function renderQuickJumpList() {
    if (filteredCommands.length === 0) {
      modalList.innerHTML =
        '<li class="px-4 py-3 text-xs text-subtle">No matching commands.</li>';
      return;
    }

    modalList.innerHTML = filteredCommands
      .map((cmd, idx) => {
        const isSelected = idx === selectedCmdIndex;
        return `
          <li>
            <button
              type="button"
              data-cmd-idx="${idx}"
              class="w-full px-4 py-2.5 flex items-center justify-between text-left transition-colors cursor-pointer ${
                isSelected ? 'bg-hairline/70 text-ink' : 'text-muted hover:text-ink hover:bg-hairline/30'
              }"
            >
              <span class="flex items-center gap-2.5">
                <span class="text-xs ${isSelected ? 'text-cyan' : 'text-transparent'}">›</span>
                <span>${cmd.label}</span>
              </span>
              <span class="text-xs text-subtle">${cmd.hint}</span>
            </button>
          </li>`;
      })
      .join('');

    // Bind click handlers
    modalList.querySelectorAll('button[data-cmd-idx]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const idx = Number(btn.dataset.cmdIdx);
        executeCommand(idx);
      });
    });
  }

  function executeCommand(idx) {
    const cmd = filteredCommands[idx];
    closeQuickJump();
    if (cmd && typeof cmd.action === 'function') {
      cmd.action();
    }
  }

  function openQuickJump() {
    modal.classList.remove('hidden');
    modal.classList.add('flex');
    modalInput.value = '';
    filteredCommands = [...COMMANDS];
    selectedCmdIndex = 0;
    renderQuickJumpList();
    setTimeout(() => modalInput.focus(), 10);
  }

  function closeQuickJump() {
    modal.classList.add('hidden');
    modal.classList.remove('flex');
    modalInput.blur();
  }

  modalInput.addEventListener('input', (e) => {
    const q = e.target.value.trim().toLowerCase();
    filteredCommands = COMMANDS.filter(
      (cmd) =>
        cmd.label.toLowerCase().includes(q) || cmd.hint.toLowerCase().includes(q)
    );
    selectedCmdIndex = 0;
    renderQuickJumpList();
  });

  // Close on backdrop click
  modal.addEventListener('click', (e) => {
    if (e.target === modal) closeQuickJump();
  });

  /* =========================================================================
   * 4. GLOBAL KEYBOARD SHORTCUT HANDLER
   * ========================================================================= */
  document.addEventListener('keydown', (e) => {
    const isModalOpen = !modal.classList.contains('hidden');
    const activeTag = document.activeElement?.tagName;
    const isTyping =
      activeTag === 'INPUT' ||
      activeTag === 'TEXTAREA' ||
      document.activeElement?.isContentEditable;

    // Handle Quick Jump modal navigation
    if (isModalOpen) {
      if (e.key === 'Escape') {
        e.preventDefault();
        closeQuickJump();
      } else if (e.key === 'ArrowDown' || (e.ctrlKey && e.key === 'j')) {
        e.preventDefault();
        if (filteredCommands.length > 0) {
          selectedCmdIndex = (selectedCmdIndex + 1) % filteredCommands.length;
          renderQuickJumpList();
        }
      } else if (e.key === 'ArrowUp' || (e.ctrlKey && e.key === 'k')) {
        e.preventDefault();
        if (filteredCommands.length > 0) {
          selectedCmdIndex =
            (selectedCmdIndex - 1 + filteredCommands.length) % filteredCommands.length;
          renderQuickJumpList();
        }
      } else if (e.key === 'Enter') {
        e.preventDefault();
        executeCommand(selectedCmdIndex);
      }
      return;
    }

    // Ignore global shortcuts when typing in an input
    if (isTyping || e.metaKey || e.ctrlKey || e.altKey) return;

    if (e.key === '/') {
      e.preventDefault();
      openQuickJump();
    } else if (e.key === 'j') {
      e.preventDefault();
      setActiveSection(Math.min(activeIndex + 1, sections.length - 1), true);
    } else if (e.key === 'k') {
      e.preventDefault();
      setActiveSection(Math.max(activeIndex - 1, 0), true);
    } else if (e.key >= '1' && e.key <= '5') {
      e.preventDefault();
      setActiveSection(Number(e.key) - 1, true);
    }
  });
})();
