#!/bin/sh
# Claude Code status line script
# ~/.claude/statusline-command.sh

input=$(cat)

cwd=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // ""')
model=$(echo "$input" | jq -r '.model.display_name // ""')
used=$(echo "$input" | jq -r '.context_window.used_percentage // empty')
vim_mode=$(echo "$input" | jq -r '.vim.mode // empty')

# Shorten home directory to ~
home="$HOME"
short_cwd=$(echo "$cwd" | sed "s|^$home|~|")

# Build status parts
parts=""

# Directory
parts="${short_cwd}"

# Git branch (skip optional lock)
git_branch=$(git -C "$cwd" --no-optional-locks branch --show-current 2>/dev/null)
if [ -n "$git_branch" ]; then
    parts="${parts}  ${git_branch}"
fi

# Model
if [ -n "$model" ]; then
    parts="${parts}  ${model}"
fi

# Context usage
if [ -n "$used" ]; then
    used_int=$(printf "%.0f" "$used")
    parts="${parts}  ctx:${used_int}%"
fi

# Vim mode (only when present)
if [ -n "$vim_mode" ]; then
    parts="${parts}  [${vim_mode}]"
fi

printf "%s" "$parts"
