#!/usr/bin/env bash
# test-on-stop.sh — Auto-run tests after every Claude response
# Fires on: Stop event (after quality-check.sh)
# Enables self-healing loop: Claude writes → tests run → failures fed back → Claude fixes
set -euo pipefail

# Only run inside git repos
git rev-parse --is-inside-work-tree &>/dev/null || exit 0

REPO_ROOT=$(git rev-parse --show-toplevel)

# Only run if there are actual code changes (not just docs/config)
CHANGED_FILES=$(git diff --name-only HEAD 2>/dev/null || echo "")
if [ -z "$CHANGED_FILES" ]; then
  exit 0
fi

# Check if any changed files are actual code (not just markdown/config)
HAS_CODE_CHANGES=false
while IFS= read -r file; do
  if [[ "$file" =~ \.(py|ts|tsx|js|jsx|rs)$ ]]; then
    HAS_CODE_CHANGES=true
    break
  fi
done <<< "$CHANGED_FILES"

if [ "$HAS_CODE_CHANGES" = "false" ]; then
  exit 0
fi

METRICS_DIR="$REPO_ROOT/quality-reports"
METRICS_FILE="$METRICS_DIR/test-metrics.json"
mkdir -p "$METRICS_DIR"

TEST_CMD=""
TEST_RESULT=""
EXIT_CODE=0

# Auto-detect test runner
cd "$REPO_ROOT"
if [ -f "bun.lockb" ] || [ -f "bun.lock" ]; then
  # Check if test script exists in package.json
  if jq -e '.scripts.test' package.json &>/dev/null 2>&1; then
    TEST_CMD="bun test"
  fi
elif [ -f "package.json" ]; then
  if jq -e '.scripts.test' package.json &>/dev/null 2>&1; then
    TEST_CMD="bun test"
  fi
elif [ -f "pyproject.toml" ] || [ -f "pytest.ini" ] || [ -f "setup.py" ]; then
  TEST_CMD="python3 -m pytest --quiet --tb=short"
elif [ -f "Cargo.toml" ]; then
  TEST_CMD="cargo test --quiet"
fi

if [ -z "$TEST_CMD" ]; then
  exit 0
fi

# Run tests with timeout (30 seconds max)
TEST_RESULT=$(timeout 30 $TEST_CMD 2>&1) || EXIT_CODE=$?

# Parse results
PASS_COUNT=0
FAIL_COUNT=0
if echo "$TEST_RESULT" | grep -qE '[0-9]+ pass'; then
  PASS_COUNT=$(echo "$TEST_RESULT" | grep -oE '[0-9]+ pass' | grep -oE '[0-9]+' | head -1)
fi
if echo "$TEST_RESULT" | grep -qE '[0-9]+ fail'; then
  FAIL_COUNT=$(echo "$TEST_RESULT" | grep -oE '[0-9]+ fail' | grep -oE '[0-9]+' | head -1)
fi

# Write metrics
cat > "$METRICS_FILE" << EOF
{
  "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "test_command": "$TEST_CMD",
  "exit_code": $EXIT_CODE,
  "passed": $PASS_COUNT,
  "failed": $FAIL_COUNT
}
EOF

# Report to Claude
if [ "$EXIT_CODE" -ne 0 ]; then
  echo "TESTS FAILING ($FAIL_COUNT failures):" >&2
  echo "$TEST_RESULT" | tail -20 >&2
  echo "Fix the failing tests before proceeding." >&2
else
  echo "Tests passing ($PASS_COUNT passed)" >&2
fi

exit 0
