#!/usr/bin/env bash
# quality-check.sh — Deterministic quality gate (NOT LLM — shell metrics only)
# Fires on: Stop event (after every Claude response)
# Output: JSON metrics to quality-reports/quality-metrics.json
# Scope: Global — works in any git repo, exits cleanly in non-git dirs
set -euo pipefail

# Only run inside git repos
git rev-parse --is-inside-work-tree &>/dev/null || exit 0

REPO_ROOT=$(git rev-parse --show-toplevel)
METRICS_DIR="$REPO_ROOT/quality-reports"
METRICS_FILE="$METRICS_DIR/quality-metrics.json"
mkdir -p "$METRICS_DIR"

# Collect changed files from git (staged + unstaged)
CHANGED_FILES=$(git diff --name-only HEAD 2>/dev/null || echo "")
if [ -z "$CHANGED_FILES" ]; then
  exit 0
fi

TOTAL_FILES=0
LONG_FUNCTIONS=0
MISSING_DOCS=0
HARDCODED_SECRETS=0
TODO_COUNT=0
EMPTY_CATCHES=0
PASS=true

while IFS= read -r file; do
  full_path="$REPO_ROOT/$file"
  [ -f "$full_path" ] || continue
  TOTAL_FILES=$((TOTAL_FILES + 1))

  # Check function length (over 30 lines)
  if [[ "$file" =~ \.(py|js|ts|tsx|sh)$ ]]; then
    long=$(awk '/^[[:space:]]*(def |function |async function |const .* = |export )/{start=NR} start && /^[[:space:]]*$/{if(NR-start>30) count++; start=0} END{print count+0}' "$full_path" 2>/dev/null)
    LONG_FUNCTIONS=$((LONG_FUNCTIONS + long))
  fi

  # Check for missing docstrings (Python)
  if [[ "$file" =~ \.py$ ]]; then
    missing=$(grep -c '^\s*def ' "$full_path" 2>/dev/null || echo 0)
    documented=$(grep -c '"""' "$full_path" 2>/dev/null || echo 0)
    if [ "$missing" -gt "$documented" ]; then
      MISSING_DOCS=$((MISSING_DOCS + missing - documented))
    fi
  fi

  # Check for hardcoded secrets patterns
  secrets=$(grep -ciE '(api_key|secret|password|token)\s*=\s*["'"'"'][^"'"'"']{8,}' "$full_path" 2>/dev/null || echo 0)
  HARDCODED_SECRETS=$((HARDCODED_SECRETS + secrets))

  # Count TODOs/FIXMEs
  todos=$(grep -ciE '(TODO|FIXME|HACK|XXX):?' "$full_path" 2>/dev/null || echo 0)
  TODO_COUNT=$((TODO_COUNT + todos))

  # Check for empty catch/except blocks
  empties=$(grep -cE '(except:|catch\s*\(.*\)\s*\{\s*\})' "$full_path" 2>/dev/null || echo 0)
  EMPTY_CATCHES=$((EMPTY_CATCHES + empties))

done <<< "$CHANGED_FILES"

# Determine pass/fail
if [ "$HARDCODED_SECRETS" -gt 0 ] || [ "$LONG_FUNCTIONS" -gt 3 ] || [ "$EMPTY_CATCHES" -gt 0 ]; then
  PASS=false
fi

# Output JSON metrics
cat > "$METRICS_FILE" << EOF
{
  "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "pass": $PASS,
  "files_checked": $TOTAL_FILES,
  "metrics": {
    "long_functions": $LONG_FUNCTIONS,
    "missing_docs": $MISSING_DOCS,
    "hardcoded_secrets": $HARDCODED_SECRETS,
    "todo_count": $TODO_COUNT,
    "empty_catches": $EMPTY_CATCHES
  },
  "thresholds": {
    "max_function_lines": 30,
    "max_long_functions": 3,
    "max_hardcoded_secrets": 0,
    "max_empty_catches": 0
  }
}
EOF

# Report to Claude via stderr
if [ "$PASS" = "false" ]; then
  echo "QUALITY GATE FAILED" >&2
  echo "Secrets: $HARDCODED_SECRETS | Long functions: $LONG_FUNCTIONS | Empty catches: $EMPTY_CATCHES" >&2
  echo "Full metrics: $METRICS_FILE" >&2
else
  echo "Quality gate passed ($TOTAL_FILES files, $TODO_COUNT TODOs remaining)" >&2
fi

exit 0
