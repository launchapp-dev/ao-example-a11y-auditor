# Accessibility Compliance Auditor — Agent Context

## What This Project Does

This is an AO workflow that automates WCAG 2.1 AA accessibility auditing for websites.
It crawls pages with Playwright, runs axe-core for WCAG testing, categorizes violations,
generates remediation code guides, and produces compliance reports.

## Project Layout

```
examples/a11y-auditor/
├── .ao/workflows/          # AO workflow definitions
│   ├── agents.yaml         # crawler, auditor, remediator, reporter
│   ├── phases.yaml         # All phase definitions
│   ├── workflows.yaml      # audit-site, audit-page
│   ├── mcp-servers.yaml    # filesystem, playwright, sequential-thinking
│   └── schedules.yaml      # Weekly Monday audit
├── config/
│   ├── site-config.yaml    # TARGET SITE URL — edit this first
│   ├── wcag-criteria.yaml  # WCAG 2.1 criterion reference + axe rule mapping
│   └── report-templates.yaml  # Badge templates, risk thresholds, legal frameworks
├── scripts/
│   ├── run-audits.sh       # Batch axe-core runner (called by run-axe-audits phase)
│   └── validate-results.sh # Debugging tool to check audit completeness
├── data/
│   ├── crawl/              # page-list.json, crawl-summary.json
│   ├── audits/raw/         # Per-page axe-core JSON output + audit-manifest.json
│   ├── findings/           # Categorized violations: {page-slug}.json + summary.json
│   ├── remediation/        # {violation-id}.json + backlog.json
│   ├── history/            # {YYYY-MM-DD}-audit.json snapshots
│   ├── screenshots/        # homepage.png (captured by crawler)
│   └── sample/             # axe-output-example.json for reference
└── output/
    ├── dashboard.md        # Main compliance dashboard
    ├── executive-summary.md
    ├── backlog.md
    └── reports/            # Per-page audit reports
```

## Key Data Flows

1. **Crawler** reads `config/site-config.yaml` → writes `data/crawl/page-list.json`
2. **run-axe-audits** reads `data/crawl/page-list.json` → writes `data/audits/raw/*.json`
3. **Auditor** reads `data/audits/raw/` + `config/wcag-criteria.yaml` → writes `data/findings/`
4. **Remediator** reads `data/findings/` → writes `data/remediation/`
5. **Reporter** reads `data/findings/` + `data/remediation/` → writes `output/`

## axe-core Output Format

Raw axe output is an array of page result objects. Each has:
- `violations[]` — array of violations (each with `id`, `impact`, `nodes[]`, `tags[]`)
- `passes[]` — passing rules
- `url` — the audited URL
- `timestamp` — ISO8601

The `impact` field matches WCAG severity: `critical` > `serious` > `moderate` > `minor`.

Use `config/wcag-criteria.yaml` to map axe rule IDs (e.g., `image-alt`) to WCAG criteria (e.g., `1.1.1`).

## WCAG 2.1 POUR Model

- **P**erceivable — users can perceive all information (alt text, captions, contrast)
- **O**perable — users can operate all UI (keyboard, focus, timing)
- **U**nderstandable — users can understand content (language, labels, error messages)
- **R**obust — content works with assistive technologies (valid HTML, ARIA)

## Compliance Status Logic

- **PASS**: no critical or serious violations
- **CONDITIONAL PASS**: only moderate/minor violations
- **FAIL**: any critical or serious violations present

Site-wide compliance % = (pages_passing / total_pages) × 100

## Decision Phase: review-findings

The auditor reviews findings quality before proceeding:
- Returns `approve` if categorization looks correct
- Returns `rework` if there are systematic errors (wrong WCAG mapping, suspicious distribution)
- Can loop back to `categorize-violations` up to 2 times

## Legal Compliance Context

- **ADA Title III** (US): WCAG 2.1 AA required for commercial websites
- **Section 508** (US Federal): WCAG 2.1 AA required for federal agencies
- **EAA** (EU): European Accessibility Act, effective June 2025

## Running the Pipeline

```bash
# Full site audit
ao queue enqueue --title "audit-site" --description "Full audit" --workflow-ref audit-site

# Single page check (URL goes in description)
ao queue enqueue --title "audit-page" --description "https://example.com/about" --workflow-ref audit-page

# Monitor
ao daemon stream --pretty
```

## Debugging

If audits seem incomplete, run:
```bash
bash scripts/validate-results.sh
```

Check `data/audits/raw/audit-manifest.json` for per-page status (complete/timeout/error).
