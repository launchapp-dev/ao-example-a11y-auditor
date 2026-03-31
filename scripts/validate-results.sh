#!/usr/bin/env bash
# validate-results.sh — Debugging tool
# Checks that all pages in data/crawl/page-list.json have corresponding audit files.
# Prints a summary and exits non-zero if any pages are missing results.

set -euo pipefail

PAGE_LIST="data/crawl/page-list.json"
RAW_DIR="data/audits/raw"
MANIFEST="$RAW_DIR/audit-manifest.json"

if [ ! -f "$PAGE_LIST" ]; then
  echo "ERROR: $PAGE_LIST not found." >&2
  exit 1
fi

if [ ! -f "$MANIFEST" ]; then
  echo "ERROR: $MANIFEST not found. Run scripts/run-audits.sh first." >&2
  exit 1
fi

echo "=== Accessibility Audit Validation Report ==="
echo ""

python3 - <<'EOF'
import json, os, sys

with open("data/crawl/page-list.json") as f:
    pages = json.load(f)

with open("data/audits/raw/audit-manifest.json") as f:
    manifest = json.load(f)

manifest_urls = {p["url"] for p in manifest.get("pages", [])}
manifest_by_url = {p["url"]: p for p in manifest.get("pages", [])}

missing = []
incomplete = []
ok = []

for page in pages:
    url = page["url"]
    if url not in manifest_urls:
        missing.append(url)
    else:
        entry = manifest_by_url[url]
        filepath = f"data/audits/raw/{entry['file']}"
        if not os.path.exists(filepath) or os.path.getsize(filepath) == 0:
            incomplete.append(url)
        elif entry.get("status") not in ("complete",):
            incomplete.append(f"{url} (status: {entry.get('status')})")
        else:
            ok.append(url)

print(f"Total pages in sitemap:  {len(pages)}")
print(f"Pages with valid results: {len(ok)}")
print(f"Pages with errors/timeout: {len(incomplete)}")
print(f"Pages missing from audit: {len(missing)}")
print("")

if missing:
    print("MISSING (never attempted):")
    for url in missing:
        print(f"  - {url}")
    print("")

if incomplete:
    print("INCOMPLETE (errors or empty):")
    for url in incomplete:
        print(f"  - {url}")
    print("")

if not missing and not incomplete:
    print("✅ All pages have complete audit results.")
    sys.exit(0)
else:
    print("❌ Audit results are incomplete. Re-run scripts/run-audits.sh to retry.")
    sys.exit(1)
EOF
