# Claude Code Quality Gates

A battle-tested set of hooks, agents, and configuration for automating quality enforcement in [Claude Code](https://docs.anthropic.com/en/docs/claude-code). Built from real-world failure modes across 48+ development sessions.

**Zero LLM overhead.** Every check is deterministic — grep, awk, compilers, and shell scripts. Fast, cheap, and impossible to hallucinate past.

## Architecture

```
Edit/Write happens
  -> auto-review.sh   (catch secrets, bad patterns)
  -> type-check.sh    (catch syntax/type errors immediately)
  -> sdk-guard.sh     (flag new imports, nudge to read docs)

Claude finishes responding
  -> quality-check.sh  (score all changes, write metrics JSON)
  -> test-on-stop.sh   (run tests, write test metrics)
       |
       +-- failures? -> fed back to Claude -> self-healing loop

PR creation attempted
  -> agent-pr.sh checks quality-metrics.json (pass: true?)
  -> agent-pr.sh re-runs test suite (double-check)
  -> BLOCKED if either fails
```

## What's Included

### Hooks (7 scripts)

| Hook | Lifecycle | Enforcement | What it catches |
|---|---|---|---|
| `pre-bash-safety.sh` | PreToolUse (Bash) | Hard block | `rm -rf /`, `git push --force`, direct push to main, credential exposure |
| `agent-pr.sh` | PreToolUse (PR creation) | Hard block | PRs without passing quality gate + tests |
| `auto-review.sh` | PostToolUse (Edit/Write) | Soft warning | Hardcoded secrets, empty catches, `console.log`, bare `except:`, TODO markers |
| `type-check.sh` | PostToolUse (Edit/Write) | Soft warning | Python syntax errors, TypeScript type errors (runs compiler after every edit) |
| `sdk-guard.sh` | PostToolUse (Edit/Write) | Soft warning | New package imports without reading docs first |
| `quality-check.sh` | Stop | Metrics | Long functions, secrets, empty catches, TODOs — writes `quality-metrics.json` |
| `test-on-stop.sh` | Stop | Metrics | Auto-runs test suite, writes `test-metrics.json`, enables self-healing loop |

### Agents (3 specialists)

| Agent | Model | Purpose |
|---|---|---|
| `frontend-developer.md` | sonnet | React components, responsive CSS, accessibility — for parallel UI delegation |
| `project-completion-specialist.md` | sonnet | Todo completion, UI/UX review, testing, git workflow — the "wrap up" agent |
| `security-reviewer.md` | (default) | 8-point security checklist with severity ratings and file:line references |

### Configuration Examples

- `settings.json` — Hook wiring, permission allow-list, plugin config
- `CLAUDE.md` — Global behavioral rules and workflow preferences
- `project-claude.md` — Per-project context template
- `statusline-command.sh` — Status bar showing git branch, model, context usage

## Quick Start

### 1. Copy hooks

```bash
cp hooks/*.sh ~/.claude/hooks/
chmod +x ~/.claude/hooks/*.sh
```

### 2. Copy agents

```bash
cp agents/*.md ~/.claude/agents/
```

### 3. Wire hooks in settings

Add the hook configuration to `~/.claude/settings.json`. See `examples/settings.json` for the full config, or add manually:

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash",
        "hooks": [{ "type": "command", "command": "~/.claude/hooks/pre-bash-safety.sh" }]
      },
      {
        "matcher": "mcp__github__create_pull_request",
        "hooks": [{ "type": "command", "command": "~/.claude/hooks/agent-pr.sh" }]
      }
    ],
    "PostToolUse": [
      {
        "matcher": "Edit|Write",
        "hooks": [
          { "type": "command", "command": "~/.claude/hooks/auto-review.sh" },
          { "type": "command", "command": "~/.claude/hooks/type-check.sh" },
          { "type": "command", "command": "~/.claude/hooks/sdk-guard.sh" }
        ]
      }
    ],
    "Stop": [
      {
        "matcher": "",
        "hooks": [
          { "type": "command", "command": "~/.claude/hooks/quality-check.sh" },
          { "type": "command", "command": "~/.claude/hooks/test-on-stop.sh" }
        ]
      }
    ]
  }
}
```

### 4. (Optional) Add the status line

```json
{
  "statusLine": {
    "type": "command",
    "command": "bash ~/.claude/statusline-command.sh"
  }
}
```

## How the Quality Gate Works

The system creates a **feedback loop** with a hard enforcement point:

1. **Every edit** — `auto-review`, `type-check`, and `sdk-guard` fire immediately, surfacing issues as soft warnings before they compound.

2. **Every response** — `quality-check` scans all changed files and writes structured metrics to `quality-reports/quality-metrics.json`. `test-on-stop` runs the test suite and writes results. Failures are fed back to Claude, creating a **self-healing loop** where Claude sees test failures and fixes them automatically.

3. **PR creation** — `agent-pr` checks that `quality-metrics.json` has `"pass": true` and re-runs the test suite. If either fails, the PR is hard-blocked (exit code 2). This makes it **structurally impossible** to ship broken code.

### Quality Metrics Thresholds

| Metric | Threshold | Rationale |
|---|---|---|
| Hardcoded secrets | 0 (zero tolerance) | Security — no exceptions |
| Empty catch/except blocks | 0 (zero tolerance) | Swallowed errors cause silent failures |
| Long functions (>30 lines) | Max 3 per session | Complexity signal — not always wrong, but worth flagging |
| TODOs/FIXMEs | Tracked, not blocking | Informational — helps track debt |
| Missing docstrings (Python) | Tracked, not blocking | Informational |

### Test Runner Auto-Detection

`test-on-stop.sh` and `agent-pr.sh` auto-detect your test framework:

| Detected file | Test command |
|---|---|
| `bun.lockb` / `bun.lock` | `bun test` |
| `package.json` | `bun test` |
| `pyproject.toml` / `pytest.ini` | `python3 -m pytest` |
| `Cargo.toml` | `cargo test` |

## Design Principles

- **Deterministic over heuristic** — grep and compilers, never LLM judgment for quality checks
- **Catch early, enforce late** — soft warnings on every edit, hard blocks only at shipping time
- **Self-healing over manual fixing** — test failures feed back to Claude automatically
- **Zero config per project** — hooks detect your stack and adapt
- **Additive, not blocking** — most checks warn without interrupting flow; only dangerous operations and PR creation are hard-blocked

## Failure Modes This System Was Built to Prevent

These are real problems encountered across 48+ development sessions:

| Problem | Hook that prevents it |
|---|---|
| Guessing at SDK method names (12 buggy-code events) | `sdk-guard.sh` nudges to read docs on new imports |
| Hardcoded API keys committed | `auto-review.sh` + `quality-check.sh` (zero tolerance) |
| Type errors compounding across a multi-file change | `type-check.sh` catches errors after every single edit |
| Empty catch blocks swallowing real errors | `auto-review.sh` + `quality-check.sh` |
| `git push --force` destroying remote history | `pre-bash-safety.sh` hard block |
| Direct push to main bypassing review | `pre-bash-safety.sh` hard block |
| PRs shipped with failing tests | `agent-pr.sh` runs tests before allowing PR creation |
| `rm -rf` on wrong directory | `pre-bash-safety.sh` blocks `rm -rf /`, `~`, `..` |
| Debug `console.log` left in production code | `auto-review.sh` counts and flags them |

## Customization

### Adding new checks to auto-review

Edit `hooks/auto-review.sh` and add a new grep pattern block:

```bash
# Your custom check
if grep -qE 'your_pattern' "$FILE_PATH" 2>/dev/null; then
  ISSUES="$ISSUES\n  YOUR_CHECK: Description of the issue"
fi
```

### Changing quality thresholds

Edit `hooks/quality-check.sh` line 65:

```bash
if [ "$HARDCODED_SECRETS" -gt 0 ] || [ "$LONG_FUNCTIONS" -gt 3 ] || [ "$EMPTY_CATCHES" -gt 0 ]; then
  PASS=false
fi
```

### Adding a new agent

Create a markdown file in `agents/` with YAML frontmatter:

```markdown
---
name: your-agent-name
description: When to use this agent
model: sonnet
---

Your agent's system prompt here.
```

## Requirements

- [Claude Code](https://docs.anthropic.com/en/docs/claude-code) CLI
- `jq` (for JSON parsing in hooks)
- `git` (hooks are git-aware)
- Language-specific: `python3` (for py_compile), `npx tsc` (for TypeScript checks)

## License

MIT
