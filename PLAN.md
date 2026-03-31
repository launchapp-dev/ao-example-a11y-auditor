# Accessibility Compliance Auditor — Build Plan

## Overview

WCAG accessibility compliance pipeline — crawl target website pages using Playwright,
run axe-core accessibility audits against WCAG 2.1 AA criteria, categorize violations
by severity and impact, generate remediation code suggestions with before/after examples,
produce per-page audit reports with screenshots, create a prioritized remediation backlog,
and generate executive compliance dashboards.

Uses Playwright MCP for browser crawling/screenshots, `npx @axe-core/cli` for WCAG testing
(real npm package), and filesystem MCP for all file I/O. No custom MCP servers needed.

---

## Agents (4)

| Agent | Model | Role |
|---|---|---|
| **crawler** | claude-haiku-4-5 | Discovers pages on target site using Playwright MCP, builds sitemap for auditing |
| **auditor** | claude-sonnet-4-6 | Analyzes axe-core results, categorizes violations, assesses WCAG criteria coverage |
| **remediator** | claude-sonnet-4-6 | Generates remediation code suggestions with before/after examples per violation |
| **reporter** | claude-sonnet-4-6 | Produces per-page audit reports, compliance dashboards, and prioritized backlog |

### MCP Servers Used by Agents

- **filesystem** — all agents read/write JSON/markdown data files
- **playwright** (@playwright/mcp --headless) — crawler uses for page discovery and screenshots
- **sequential-thinking** — auditor uses for complex WCAG categorization reasoning

---

## Workflows (2)

### 1. `audit-site` (primary — triggered per audit run)

Full accessibility audit: target URL in -> compliance reports + remediation guide + dashboard out.

**Phases:**

1. **discover-pages** (agent: crawler)
   - Reads target site URL from `config/site-config.yaml`
   - Uses Playwright MCP to navigate the site, follow internal links
   - Collects page URLs up to `max_pages` limit (default: 50)
   - Captures page titles and basic metadata
   - Writes `data/crawl/page-list.json` — array of `{url, title, depth}`
   - Takes a screenshot of the homepage -> `data/screenshots/homepage.png`

2. **run-axe-audits** (command)
   - Script: `scripts/run-audits.sh`
   - For each URL in `data/crawl/page-list.json`, runs:
     `npx @axe-core/cli {url} --tags wcag2a,wcag2aa,best-practice --reporter json --stdout`
   - Writes raw axe output per page to `data/audits/raw/{page-slug}.json`
   - Captures exit codes (non-zero = violations found, but script continues)
   - Writes `data/audits/raw/audit-manifest.json` with per-page status

3. **categorize-violations** (agent: auditor)
   - Reads all raw axe files from `data/audits/raw/`
   - Categorizes each violation:
     - **Severity**: critical / serious / moderate / minor (from axe impact field)
     - **WCAG criterion**: maps to specific WCAG 2.1 AA success criteria (1.1.1, 1.3.1, etc.)
     - **Category**: perceivable / operable / understandable / robust (POUR model)
     - **Element count**: how many DOM elements affected per violation type
   - Aggregates violations across all pages (finds patterns)
   - Output: `data/findings/{page-slug}.json` per page + `data/findings/summary.json`
   - Summary includes: total violations by severity, most common violations, worst pages

4. **review-findings** (agent: auditor — decision phase)
   - Sanity-checks the categorization:
     - Are >90% of pages flagged critical? (likely a site-wide issue, not per-page)
     - Are there violations that don't map to real WCAG criteria?
     - Does the severity distribution look reasonable?
   - Decision contract:
     - `approve` — findings look correct, proceed to remediation
     - `rework` — categorization needs adjustment, return to categorize-violations

5. **generate-remediation** (agent: remediator)
   - Reads findings from `data/findings/`
   - For each unique violation type, generates:
     - Plain-language explanation of the issue
     - Which WCAG criterion it violates and why it matters
     - Before code snippet (the problematic pattern)
     - After code snippet (the fixed pattern)
     - Estimated effort: Quick Fix / Medium / Large
     - Priority score: severity x frequency x page-count
   - Groups remediations by component/pattern (e.g., all missing alt-text issues together)
   - Writes `data/remediation/{violation-id}.json` per violation type
   - Writes `data/remediation/backlog.json` — prioritized remediation backlog

6. **generate-reports** (agent: reporter)
   - **Per-page audit reports** (`output/reports/{page-slug}.md`):
     - Page URL, title, audit timestamp
     - Compliance status badge (Pass / Conditional Pass / Fail)
     - Violation summary table: impact, WCAG criterion, element, description
     - Screenshot reference (if available)
     - Links to relevant remediation guides
   - **Compliance dashboard** (`output/dashboard.md`):
     - Site-wide compliance score (% of pages passing)
     - Violation breakdown by severity (bar chart in markdown)
     - Most common violations (top 10 with frequency)
     - Worst 5 pages by violation count
     - Best 5 pages (cleanest)
     - WCAG criterion coverage matrix
     - Trend comparison vs previous run (from `data/history/`)
   - **Remediation backlog** (`output/backlog.md`):
     - Prioritized list of all violations
     - Each with: severity, affected pages count, effort estimate, before/after code
     - Grouped by POUR category
   - **Executive summary** (`output/executive-summary.md`):
     - One-page overview for non-technical stakeholders
     - Compliance percentage, risk level, top 3 actions needed
     - Legal compliance status (ADA Section 508, EAA)
   - Saves snapshot to `data/history/{YYYY-MM-DD}-audit.json`

### 2. `audit-page` (quick single-page check)

On-demand audit of a single page URL.

**Phases:**

1. **audit-single-page** (command)
   - Runs axe-core against the single URL from `{{subject_title}}`
   - `npx @axe-core/cli {{subject_title}} --tags wcag2a,wcag2aa,best-practice --reporter json --stdout > data/audits/raw/single-page.json`

2. **analyze-single** (agent: auditor)
   - Reads `data/audits/raw/single-page.json`
   - Categorizes violations inline
   - Generates a single-page report to `output/reports/single-page.md`
   - Includes remediation suggestions for each violation found
   - Output: clear summary with compliance status, violation count, and top 3 fixes

---

## Phase Pipeline Diagram

```
audit-site workflow:
  discover-pages (crawler agent)
       |
  run-axe-audits (command: npx @axe-core/cli)
       |
  categorize-violations (auditor agent)
       |
  review-findings (auditor decision) --rework--> categorize-violations
       |  approve
  generate-remediation (remediator agent)
       |
  generate-reports (reporter agent)
```

---

## MCP Server Configuration

| Server | Package | Used By | Purpose |
|---|---|---|---|
| filesystem | `@modelcontextprotocol/server-filesystem` | all agents | Read/write audit data, reports, config |
| playwright | `@playwright/mcp` | crawler | Navigate site, discover pages, screenshots |
| sequential-thinking | `@modelcontextprotocol/server-sequential-thinking` | auditor | Reason through WCAG categorization |

---

## Supporting Files

### Config Files

- **`config/site-config.yaml`** — target site URL, max pages to crawl, URL patterns to include/exclude, crawl depth limit
- **`config/wcag-criteria.yaml`** — WCAG 2.1 AA success criteria reference with descriptions and severity weights
- **`config/report-templates.yaml`** — templates for compliance badges, report sections, executive summary

### Scripts

- **`scripts/run-audits.sh`** — batch axe-core runner: reads page-list.json, runs `npx @axe-core/cli` per URL, writes raw results, handles timeouts and errors gracefully (always exits 0)
- **`scripts/validate-results.sh`** — debugging tool: checks that all pages in page-list.json have corresponding audit files

### Sample Data

- **`data/crawl/.gitkeep`** — crawl results directory
- **`data/audits/raw/.gitkeep`** — raw axe-core output directory
- **`data/findings/.gitkeep`** — categorized findings directory
- **`data/remediation/.gitkeep`** — remediation guides directory
- **`data/history/.gitkeep`** — historical audit snapshots
- **`output/reports/.gitkeep`** — per-page reports
- **`data/sample/axe-output-example.json`** — example axe-core output for reference

---

## Directory Layout

```
examples/a11y-auditor/
├── .ao/workflows/
│   ├── agents.yaml
│   ├── phases.yaml
│   ├── workflows.yaml
│   ├── mcp-servers.yaml
│   └── schedules.yaml
├── config/
│   ├── site-config.yaml
│   ├── wcag-criteria.yaml
│   └── report-templates.yaml
├── scripts/
│   ├── run-audits.sh
│   └── validate-results.sh
├── data/
│   ├── crawl/.gitkeep
│   ├── audits/raw/.gitkeep
│   ├── findings/.gitkeep
│   ├── remediation/.gitkeep
│   ├── history/.gitkeep
│   └── sample/axe-output-example.json
├── output/
│   └── reports/.gitkeep
├── README.md
├── CLAUDE.md
├── .env.example
└── .gitignore
```

---

## README Outline

1. **Title + badges**: Accessibility Compliance Auditor
2. **What it does**: One-paragraph summary of the full pipeline
3. **How it works**: Phase pipeline diagram with agent roles
4. **Quick start**: Clone, configure site URL, `ao daemon start`
5. **Configuration**: site-config.yaml options explained
6. **Outputs**: What gets generated (dashboard, reports, backlog)
7. **Workflows**: audit-site (full) vs audit-page (single page)
8. **WCAG coverage**: Which criteria are tested
9. **Scheduling**: Weekly audits, trend tracking
10. **Prerequisites**: Node.js, ao CLI, Playwright, @axe-core/cli

---

## Key Design Decisions

1. **axe-core as command phase, not agent**: `npx @axe-core/cli` is the industry-standard WCAG testing tool. Running it as a command phase is faster and more reliable than having an agent try to assess accessibility manually.

2. **Playwright for crawling, not auditing**: Playwright MCP discovers pages and takes screenshots. The actual WCAG testing is done by axe-core (purpose-built for this). This separation means the crawler can be fast while axe-core does the heavy lifting.

3. **Separate remediator agent**: Generating good before/after code examples requires strong code generation capabilities. Using claude-sonnet-4-6 for this ensures high-quality remediation suggestions.

4. **Decision gate after categorization**: The review-findings phase catches systematic categorization errors before they propagate to remediation and reports.

5. **Trend tracking via history/**: Each audit run saves a snapshot, enabling week-over-week compliance tracking in the dashboard.
