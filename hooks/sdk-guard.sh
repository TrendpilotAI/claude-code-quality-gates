#!/usr/bin/env bash
# sdk-guard.sh — Nudge to read docs before writing new SDK integration code
# Fires on: PostToolUse for Edit|Write operations
# Soft reminder (always exits 0) — not a blocker
set -euo pipefail

INPUT=$(cat)
FILE_PATH=$(echo "$INPUT" | jq -r '.tool_input.file_path // .tool_input.path // ""' 2>/dev/null)

if [ -z "$FILE_PATH" ] || [ ! -f "$FILE_PATH" ]; then
  echo "$INPUT"
  exit 0
fi

# Only check code files
if ! [[ "$FILE_PATH" =~ \.(py|ts|tsx|js|jsx)$ ]]; then
  echo "$INPUT"
  exit 0
fi

# Detect new package imports that weren't there before
# Check git diff for added import lines
if git rev-parse --is-inside-work-tree &>/dev/null; then
  NEW_IMPORTS=$(git diff -- "$FILE_PATH" 2>/dev/null | grep '^+' | grep -v '^+++' | grep -iE '(^import |^from .+ import |require\(|from ["\x27])' 2>/dev/null || true)

  if [ -n "$NEW_IMPORTS" ]; then
    # Count truly new packages (not just rearranging existing imports)
    NEW_PKGS=$(echo "$NEW_IMPORTS" | grep -oE '(from ["\x27][^"\x27]+|require\(["\x27][^"\x27]+|from \S+)' | sort -u | head -3 2>/dev/null || true)
    if [ -n "$NEW_PKGS" ]; then
      echo "SDK-GUARD: New package imports detected. Verify API surface against docs/types before writing integration code." >&2
      echo "$NEW_PKGS" | head -3 | while read -r pkg; do
        echo "  -> $pkg" >&2
      done
    fi
  fi
fi

echo "$INPUT"
exit 0
