#!/usr/bin/env bash
# pre-bash-safety.sh — Command safety gate
# Fires on: PreToolUse for Bash commands
# Scope: Global — blocks dangerous operations everywhere
set -euo pipefail

INPUT=$(cat)
CMD=$(echo "$INPUT" | jq -r '.tool_input.command // ""' 2>/dev/null)

if [ -z "$CMD" ]; then
  exit 0
fi

# Block destructive rm operations on sensitive paths
if echo "$CMD" | grep -qE 'rm\s+-(rf|fr)\s+(/|~|\$HOME|\.\.)'; then
  echo "Blocked: rm -rf on sensitive path. Use targeted deletes." >&2
  exit 2
fi

# Block destructive git operations
if echo "$CMD" | grep -qE 'git\s+(reset\s+--hard|clean\s+-fd|push\s+.*--force)'; then
  echo "Blocked: Destructive git operation. Use safer alternatives." >&2
  exit 2
fi

# Block direct push to main/master
if echo "$CMD" | grep -qE 'git\s+push\s+.*\s+(main|master)'; then
  echo "Blocked: Direct push to main/master. Use feature branches and PRs." >&2
  exit 2
fi

# Block credential exposure via echo
if echo "$CMD" | grep -qEi 'echo\s+.*\$(.*TOKEN|.*SECRET|.*KEY|.*PASSWORD)'; then
  echo "Blocked: Potential credential exposure via echo. Use secret managers." >&2
  exit 2
fi

exit 0
