# Accessibility Compliance Auditor

Automated WCAG 2.1 AA compliance pipeline — crawl your website with Playwright, audit every page with axe-core, categorize violations by severity and WCAG criterion, generate developer-ready remediation guides with before/after code, and produce executive compliance dashboards with week-over-week trend tracking.

## How It Works

```
┌─────────────────────────────────────────────────────────────────┐
│                        audit-site workflow                       │
└─────────────────────────────────────────────────────────────────┘

  [crawler agent]          [command phase]         [auditor agent]
  discover-pages    →    run-axe-audits     →   categorize-violations
  • Playwright MCP        • npx @axe-core/cli      • Maps to WCAG criteria
  • Build sitemap         • Per-page JSON output   • POUR categorization
  • Screenshots           • Batch all pages        • Severity analysis
                                                          │
                                              ┌───────────┴───────────┐
                                              │   review-findings     │
                                              │   [auditor decision]  │
                                              │   approve / rework ───┘
                                              └───────────┬───────────┘
                                                          │ approve
                                                          ▼
  [remediator agent]                            [reporter agent]
  generate-remediation    →                   generate-reports
  • Before/after code                         • Per-page reports
  • Priority scoring                          • Dashboard (output/dashboard.md)
  • Effort estimates                          • Remediation backlog
  • POUR grouping                             • Executive summary
                                              • History snapshot
```

## Quick Start

```bash
# 1. Configure your target site
vi config/site-config.yaml   # Set base_url to your site

# 2. Start the daemon
cd examples/a11y-auditor
ao daemon start

# 3. Run a full site audit
ao queue enqueue \
  --title "audit-site" \
  --description "Full WCAG 2.1 AA audit" \
  --workflow-ref audit-site

# 4. Watch progress
ao daemon stream --pretty

# 5. View results
open output/dashboard.md
open output/executive-summary.md
```

### Quick single-page check

```bash
# Audit one URL (pass the URL as dispatch_input)
ao queue enqueue \
  --title "audit-page" \
  --description "https://example.com/contact" \
  --workflow-ref audit-page

# Result → output/reports/single-page.md
```

## Agents

| Agent | Model | Role |
|---|---|---|
| **crawler** | claude-haiku-4-5 | Navigates site with Playwright, discovers all pages, builds sitemap, captures screenshots |
| **auditor** | claude-sonnet-4-6 | Analyzes axe-core results, maps violations to WCAG 2.1 criteria, POUR categorization, sanity-checks findings |
| **remediator** | claude-sonnet-4-6 | Generates before/after code examples, effort estimates, and prioritized remediation backlog |
| **reporter** | claude-sonnet-4-6 | Produces per-page reports, compliance dashboard, executive summary, and trend snapshots |

## Outputs

```
output/
├── dashboard.md            ← Main compliance dashboard (start here)
├── executive-summary.md    ← One-pager for stakeholders
├── backlog.md              ← Prioritized remediation list
└── reports/
    ├── example-com.md      ← Per-page audit report
    ├── example-com-about.md
    └── ...

data/
├── remediation/
│   ├── image-alt.json      ← Remediation guide per violation type
│   ├── color-contrast.json
│   └── backlog.json        ← Prioritized backlog (machine-readable)
└── history/
    └── 2026-03-31-audit.json  ← Historical snapshots for trending
```

## AO Features Demonstrated

| Feature | Where Used |
|---|---|
| **Multi-agent pipeline** | 4 specialized agents with distinct models and MCP toolsets |
| **Command phases** | `npx @axe-core/cli` batch runner for all pages |
| **Decision contracts** | `review-findings` phase approves/reworks categorization |
| **Rework loops** | Auditor can send back to `categorize-violations` if data quality issues found |
| **Playwright MCP** | Browser-based page discovery and screenshot capture |
| **Sequential thinking MCP** | Complex WCAG criterion mapping reasoning |
| **Scheduled workflows** | Weekly full audit, optional daily monitoring |
| **Output contracts** | Structured JSON findings feed downstream agents |
| **Trend tracking** | History snapshots enable week-over-week compliance comparison |

## WCAG Coverage

This pipeline tests against **WCAG 2.1 Level A and AA** criteria via axe-core:

- **Perceivable**: Alt text (1.1.1), Color contrast (1.4.3/1.4.4), Captions (1.2.2), Form labels (1.3.1)
- **Operable**: Keyboard access (2.1.1), Focus order (2.4.3), Link purpose (2.4.4), Skip links (2.4.1)
- **Understandable**: Page language (3.1.1), Label in name (2.5.3), Input purpose (1.3.5)
- **Robust**: Valid HTML (4.1.1), ARIA name/role/value (4.1.2)

## Scheduling

The `schedules.yaml` includes:
- **Weekly full audit** — every Monday at 6am (`0 6 * * 1`)
- **Daily monitoring** — disabled by default; enable for high-traffic sites

Each scheduled run saves a history snapshot, enabling trend charts in the dashboard.

## Requirements

### Prerequisites
- **Node.js 18+** — for `npx @axe-core/cli` and Playwright
- **ao CLI** — for running workflows
- **Playwright** — installed automatically via `@playwright/mcp`

### MCP Servers (auto-installed via npx)
- `@modelcontextprotocol/server-filesystem` — file I/O
- `@playwright/mcp` — browser automation
- `@modelcontextprotocol/server-sequential-thinking` — WCAG reasoning

### No API keys required
This pipeline uses only open-source tools. No external service accounts needed.

### Install Playwright browsers (one-time)
```bash
npx playwright install chromium
```

## Configuration

Edit `config/site-config.yaml` to customize:
- `target.base_url` — your site's root URL
- `crawl.max_pages` — how many pages to audit (default: 50)
- `crawl.exclude_patterns` — URL patterns to skip
- `audit.wcag_tags` — which WCAG levels to test
- `reports.compliance_threshold` — passing percentage threshold

## Understanding the Dashboard

The compliance dashboard (`output/dashboard.md`) shows:

```
Site Compliance Score: 73% (36/50 pages passing WCAG 2.1 AA)
Risk Level: 🔴 High Risk

Violations by Severity:
Critical  ████████████████ 47
Serious   ████████████ 38
Moderate  ████████ 24
Minor     ████ 12

Top Violations:
1. image-alt (1.1.1)     — 23 pages, 89 elements
2. color-contrast (1.4.3) — 18 pages, 156 elements
3. label (1.3.1)          — 12 pages, 34 elements
...
```
