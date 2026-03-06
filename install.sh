#!/usr/bin/env bash
# install.sh — Copy hooks and agents to ~/.claude/
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CLAUDE_DIR="$HOME/.claude"

echo "Installing Claude Code Quality Gates..."

# Create directories
mkdir -p "$CLAUDE_DIR/hooks"
mkdir -p "$CLAUDE_DIR/agents"

# Copy hooks
echo "Copying hooks..."
for hook in "$SCRIPT_DIR/hooks/"*.sh; do
  name=$(basename "$hook")
  cp "$hook" "$CLAUDE_DIR/hooks/$name"
  chmod +x "$CLAUDE_DIR/hooks/$name"
  echo "  -> $name"
done

# Copy agents
echo "Copying agents..."
for agent in "$SCRIPT_DIR/agents/"*.md; do
  name=$(basename "$agent")
  cp "$agent" "$CLAUDE_DIR/agents/$name"
  echo "  -> $name"
done

# Copy status line (optional)
if [ ! -f "$CLAUDE_DIR/statusline-command.sh" ]; then
  cp "$SCRIPT_DIR/examples/statusline-command.sh" "$CLAUDE_DIR/statusline-command.sh"
  chmod +x "$CLAUDE_DIR/statusline-command.sh"
  echo "  -> statusline-command.sh"
fi

echo ""
echo "Done! Hooks and agents installed to $CLAUDE_DIR"
echo ""
echo "Next steps:"
echo "  1. Add hook wiring to ~/.claude/settings.json"
echo "     See examples/settings.json for the full config"
echo ""
echo "  2. (Optional) Copy the example CLAUDE.md:"
echo "     cp examples/CLAUDE.md ~/.claude/CLAUDE.md"
echo ""
echo "  3. (Optional) Add per-project context:"
echo "     cp examples/project-claude.md your-project/CLAUDE.md"
