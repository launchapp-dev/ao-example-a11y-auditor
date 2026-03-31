#!/usr/bin/env bash
# run-audits.sh — Batch axe-core accessibility auditor
# Reads data/crawl/page-list.json, runs npx @axe-core/cli per URL,
# writes raw JSON results to data/audits/raw/{page-slug}.json
# Always exits 0 (violations are expected; handled downstream).

set -euo pipefail

PAGE_LIST="data/crawl/page-list.json"
RAW_DIR="data/audits/raw"
MANIFEST="$RAW_DIR/audit-manifest.json"
TIMEOUT=30  # seconds per page

# Validate inputs
if [ ! -f "$PAGE_LIST" ]; then
  echo "ERROR: $PAGE_LIST not found. Run the discover-pages phase first." >&2
  exit 1
fi

mkdir -p "$RAW_DIR"

# Parse page list using python3 (available everywhere, no jq dependency)
PAGE_URLS=$(python3 -c "
import json, sys
with open('$PAGE_LIST') as f:
    pages = json.load(f)
for p in pages:
    print(p['url'])
")

TOTAL=$(echo "$PAGE_URLS" | wc -l | tr -d ' ')
echo "Starting axe-core audits for $TOTAL pages..."
echo ""

# Initialize manifest
echo '{"pages": [], "started_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'"}' > "$MANIFEST"

SUCCESS=0
FAILED=0
SKIPPED=0

# Process each URL
while IFS= read -r URL; do
  [ -z "$URL" ] && continue

  # Generate a safe filename slug from the URL
  SLUG=$(echo "$URL" | python3 -c "
import sys, re, urllib.parse
url = sys.stdin.read().strip()
parsed = urllib.parse.urlparse(url)
path = parsed.netloc + parsed.path
slug = re.sub(r'[^a-zA-Z0-9]+', '-', path).strip('-')
slug = slug[:80]  # max 80 chars
print(slug or 'index')
")

  OUTPUT_FILE="$RAW_DIR/${SLUG}.json"
  echo -n "Auditing: $URL ... "

  # Run axe-core with timeout, capture both stdout and exit code
  # --exit: exit with non-zero if violations found (we capture and ignore)
  # --reporter json: machine-readable output
  # Always capture output; non-zero exit means violations found (not an error)
  set +e
  timeout "$TIMEOUT" npx --yes @axe-core/cli "$URL" \
    --tags wcag2a,wcag2aa,best-practice \
    --reporter json \
    --stdout \
    > "$OUTPUT_FILE" 2>/dev/null
  AXE_EXIT=$?
  set -e

  if [ $AXE_EXIT -eq 124 ]; then
    echo "TIMEOUT"
    STATUS="timeout"
    SKIPPED=$((SKIPPED + 1))
    echo '{"url": "'"$URL"'", "error": "timeout", "violations": []}' > "$OUTPUT_FILE"
  elif [ $AXE_EXIT -ne 0 ] && [ ! -s "$OUTPUT_FILE" ]; then
    echo "ERROR (exit $AXE_EXIT)"
    STATUS="error"
    FAILED=$((FAILED + 1))
    echo '{"url": "'"$URL"'", "error": "axe-exit-'$AXE_EXIT'", "violations": []}' > "$OUTPUT_FILE"
  else
    # Non-zero exit with output = violations found (normal)
    VIOLATION_COUNT=$(python3 -c "
import json, sys
try:
    data = json.load(open('$OUTPUT_FILE'))
    if isinstance(data, list):
        print(sum(len(r.get('violations', [])) for r in data))
    else:
        print(len(data.get('violations', [])))
except:
    print(0)
" 2>/dev/null || echo 0)
    echo "OK ($VIOLATION_COUNT violations)"
    STATUS="complete"
    SUCCESS=$((SUCCESS + 1))
  fi

  # Append to manifest using python3
  python3 -c "
import json
with open('$MANIFEST') as f:
    m = json.load(f)
m['pages'].append({
    'url': '$URL',
    'slug': '$SLUG',
    'file': '${SLUG}.json',
    'status': '$STATUS'
})
with open('$MANIFEST', 'w') as f:
    json.dump(m, f, indent=2)
"

done <<< "$PAGE_URLS"

# Finalize manifest
python3 -c "
import json
from datetime import datetime, timezone
with open('$MANIFEST') as f:
    m = json.load(f)
m['completed_at'] = datetime.now(timezone.utc).isoformat()
m['summary'] = {
    'total': $TOTAL,
    'success': $SUCCESS,
    'failed': $FAILED,
    'skipped': $SKIPPED
}
with open('$MANIFEST', 'w') as f:
    json.dump(m, f, indent=2)
"

echo ""
echo "Audit complete: $SUCCESS succeeded, $FAILED failed, $SKIPPED skipped out of $TOTAL pages"
echo "Results written to $RAW_DIR/"
echo "Manifest: $MANIFEST"

# Always exit 0 — violations are expected and handled by the auditor agent
exit 0
