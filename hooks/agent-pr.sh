#!/usr/bin/env bash
# agent-pr.sh — PR creation gate (requires passing tests + quality metrics)
# Fires on: PreToolUse for mcp__github__create_pull_request
# Scope: Global — adapts test runner to project stack
set -euo pipefail

# Find repo root
REPO_ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
METRICS_FILE="$REPO_ROOT/quality-reports/quality-metrics.json"

# Check if quality metrics exist and pass
if [ -f "$METRICS_FILE" ]; then
  PASS=$(jq -r '.pass' "$METRICS_FILE" 2>/dev/null || echo "false")
  if [ "$PASS" != "true" ]; then
    echo "PR blocked: Quality gate has not passed. Run quality checks first." >&2
    echo "Metrics: $(cat "$METRICS_FILE")" >&2
    exit 2
  fi
else
  echo "PR blocked: No quality metrics found. Quality gate has not been run." >&2
  exit 2
fi

# Check if tests pass — detect stack and use appropriate runner
if [ -f "$REPO_ROOT/bun.lockb" ] || [ -f "$REPO_ROOT/bun.lock" ]; then
  if ! bun test --silent 2>/dev/null; then
    echo "PR blocked: Tests are failing (bun test). Fix tests before creating a PR." >&2
    exit 2
  fi
elif [ -f "$REPO_ROOT/package.json" ]; then
  if ! bun test --silent 2>/dev/null; then
    echo "PR blocked: Tests are failing. Fix tests before creating a PR." >&2
    exit 2
  fi
elif [ -f "$REPO_ROOT/pytest.ini" ] || [ -f "$REPO_ROOT/pyproject.toml" ] || [ -f "$REPO_ROOT/setup.py" ]; then
  if ! python3 -m pytest --quiet 2>/dev/null; then
    echo "PR blocked: Tests are failing (pytest). Fix tests before creating a PR." >&2
    exit 2
  fi
elif [ -f "$REPO_ROOT/Cargo.toml" ]; then
  if ! cargo test --quiet 2>/dev/null; then
    echo "PR blocked: Tests are failing (cargo test). Fix tests before creating a PR." >&2
    exit 2
  fi
fi

echo "PR gate passed — quality metrics clean, tests passing" >&2
exit 0
