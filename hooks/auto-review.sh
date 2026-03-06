#!/usr/bin/env bash
# auto-review.sh — Heuristic code review (NOT LLM — just grep)
# Fires on: PostToolUse for Edit|Write operations
# Scope: Global — works on any file path
set -euo pipefail

INPUT=$(cat)
FILE_PATH=$(echo "$INPUT" | jq -r '.tool_input.file_path // .tool_input.path // ""' 2>/dev/null)

if [ -z "$FILE_PATH" ] || [ ! -f "$FILE_PATH" ]; then
  echo "$INPUT"
  exit 0
fi

ISSUES=""

# Secret detection patterns
if grep -qEi '(api_key|secret_key|password|private_key|aws_access)\s*=\s*["'"'"'][A-Za-z0-9+/=]{16,}' "$FILE_PATH" 2>/dev/null; then
  ISSUES="$ISSUES\n  SECRETS: Possible hardcoded credential detected"
fi

# Environment variable leaks (direct access without config wrapper)
if grep -qE 'os\.environ\[|process\.env\.' "$FILE_PATH" 2>/dev/null; then
  if ! grep -qE '\.env\.example|config\.' "$FILE_PATH" 2>/dev/null; then
    ISSUES="$ISSUES\n  ENV: Direct environment access without config wrapper"
  fi
fi

# TODO/FIXME markers
if grep -qEi '(TODO|FIXME|HACK|XXX):?' "$FILE_PATH" 2>/dev/null; then
  count=$(grep -ciE '(TODO|FIXME|HACK|XXX):?' "$FILE_PATH" 2>/dev/null || echo 0)
  ISSUES="$ISSUES\n  TODOS: $count TODO/FIXME markers in $FILE_PATH"
fi

# Python error handling
if [[ "$FILE_PATH" =~ \.py$ ]]; then
  if grep -q 'except:' "$FILE_PATH" 2>/dev/null; then
    ISSUES="$ISSUES\n  ERROR_HANDLING: Bare except clause — catch specific exceptions"
  fi
  if grep -qP 'except .+:\s*$' "$FILE_PATH" 2>/dev/null; then
    next_line=$(grep -A1 -P 'except .+:' "$FILE_PATH" | grep -c 'pass' 2>/dev/null || echo 0)
    if [ "$next_line" -gt 0 ]; then
      ISSUES="$ISSUES\n  ERROR_HANDLING: except/pass detected — handle or log the error"
    fi
  fi
fi

# JS/TS error handling
if [[ "$FILE_PATH" =~ \.(js|ts|tsx|jsx)$ ]]; then
  if grep -qE 'catch\s*\(.*\)\s*\{\s*\}' "$FILE_PATH" 2>/dev/null; then
    ISSUES="$ISSUES\n  ERROR_HANDLING: Empty catch block — handle or log the error"
  fi
fi

# Console.log / print debug statements
if [[ "$FILE_PATH" =~ \.(js|ts|tsx|jsx)$ ]] && grep -qE 'console\.(log|debug)\(' "$FILE_PATH" 2>/dev/null; then
  count=$(grep -cE 'console\.(log|debug)\(' "$FILE_PATH" 2>/dev/null || echo 0)
  ISSUES="$ISSUES\n  DEBUG: $count console.log/debug statements — use proper logging"
fi

if [ -n "$ISSUES" ]; then
  echo -e "AUTO-REVIEW for $(basename "$FILE_PATH") (heuristic grep, not LLM):$ISSUES" >&2
fi

echo "$INPUT"
exit 0
