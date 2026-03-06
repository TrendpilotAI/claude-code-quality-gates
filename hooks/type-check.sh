#!/usr/bin/env bash
# type-check.sh — Post-edit type checking (NOT LLM — compiler only)
# Fires on: PostToolUse for Edit|Write operations
# Catches syntax/type errors immediately before they compound
set -euo pipefail

INPUT=$(cat)
FILE_PATH=$(echo "$INPUT" | jq -r '.tool_input.file_path // .tool_input.path // ""' 2>/dev/null)

if [ -z "$FILE_PATH" ] || [ ! -f "$FILE_PATH" ]; then
  echo "$INPUT"
  exit 0
fi

# Python: syntax check via py_compile
if [[ "$FILE_PATH" =~ \.py$ ]]; then
  ERRORS=$(python3 -m py_compile "$FILE_PATH" 2>&1) || true
  if [ -n "$ERRORS" ]; then
    echo "TYPE-CHECK: Python syntax error in $(basename "$FILE_PATH"):" >&2
    echo "$ERRORS" | head -5 >&2
  fi
fi

# TypeScript: type check if tsconfig exists nearby
if [[ "$FILE_PATH" =~ \.(ts|tsx)$ ]]; then
  DIR=$(dirname "$FILE_PATH")
  TSCONFIG=""
  # Walk up to find tsconfig.json (max 5 levels)
  CHECK_DIR="$DIR"
  for _ in 1 2 3 4 5; do
    if [ -f "$CHECK_DIR/tsconfig.json" ]; then
      TSCONFIG="$CHECK_DIR/tsconfig.json"
      break
    fi
    CHECK_DIR=$(dirname "$CHECK_DIR")
  done

  if [ -n "$TSCONFIG" ]; then
    ERRORS=$(cd "$(dirname "$TSCONFIG")" && npx --yes tsc --noEmit --pretty false "$FILE_PATH" 2>&1 | head -10) || true
    if [ -n "$ERRORS" ] && echo "$ERRORS" | grep -q "error TS"; then
      echo "TYPE-CHECK: TypeScript errors in $(basename "$FILE_PATH"):" >&2
      echo "$ERRORS" | grep "error TS" | head -5 >&2
    fi
  fi
fi

echo "$INPUT"
exit 0
