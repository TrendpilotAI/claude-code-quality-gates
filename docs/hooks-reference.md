# Hooks Reference

## Hook Lifecycle Events

Claude Code exposes three lifecycle events for hooks:

| Event | When it fires | Use case |
|---|---|---|
| `PreToolUse` | Before a tool executes | Block dangerous operations |
| `PostToolUse` | After a tool executes | Validate output, run checks |
| `Stop` | After Claude finishes responding | Run quality gates, tests |

### Exit Codes

| Code | Meaning |
|---|---|
| `0` | Allow — hook passes, operation continues |
| `2` | Block — operation is prevented from executing |

Hooks receive JSON on stdin with the tool input and can emit warnings on stderr.

---

## pre-bash-safety.sh

**Event:** PreToolUse (Bash)
**Enforcement:** Hard block (exit 2)

Prevents destructive shell operations before they execute.

### What it blocks

| Pattern | Why |
|---|---|
| `rm -rf /`, `rm -rf ~`, `rm -rf ..` | Catastrophic file deletion |
| `git reset --hard` | Destroys uncommitted work |
| `git clean -fd` | Deletes untracked files permanently |
| `git push --force` | Overwrites remote history |
| `git push ... main/master` | Bypasses branch-based review workflow |
| `echo $TOKEN`, `echo $SECRET`, etc. | Credential exposure in terminal output |

### Customization

Add new patterns by adding `if` blocks with `grep -qE`:

```bash
# Block dropping database tables
if echo "$CMD" | grep -qEi 'drop\s+table'; then
  echo "Blocked: DROP TABLE detected." >&2
  exit 2
fi
```

---

## auto-review.sh

**Event:** PostToolUse (Edit|Write)
**Enforcement:** Soft warning (stderr)

Grep-based heuristic code review. Runs after every file edit.

### Checks performed

| Check | Languages | Pattern |
|---|---|---|
| Hardcoded secrets | All | `api_key=`, `secret_key=`, `password=` with 16+ char values |
| Direct env access | All | `process.env.` or `os.environ[` without config wrapper |
| TODO/FIXME markers | All | `TODO`, `FIXME`, `HACK`, `XXX` with count |
| Bare except | Python | `except:` without specific exception |
| except/pass | Python | `except SomeError: pass` (swallowed error) |
| Empty catch | JS/TS | `catch(e) {}` (empty block) |
| Debug statements | JS/TS | `console.log()`, `console.debug()` with count |

---

## type-check.sh

**Event:** PostToolUse (Edit|Write)
**Enforcement:** Soft warning (stderr)

Runs the appropriate compiler/syntax checker after every file edit.

### Language support

| Language | Check | Tool |
|---|---|---|
| Python (`.py`) | Syntax validation | `python3 -m py_compile` |
| TypeScript (`.ts`, `.tsx`) | Full type checking | `npx tsc --noEmit` (finds `tsconfig.json` up to 5 dirs) |

---

## sdk-guard.sh

**Event:** PostToolUse (Edit|Write)
**Enforcement:** Soft warning (stderr, always exit 0)

Detects newly added `import`/`require` statements by checking the git diff.
Reminds Claude to read docs/types before writing integration code.

### Why this exists

In real-world usage, "guessing at SDK method names" was the #1 source of buggy code
(12 events across 48 sessions). This hook creates a friction point that nudges toward
reading documentation.

---

## quality-check.sh

**Event:** Stop
**Enforcement:** Metrics (writes JSON, reports pass/fail on stderr)

Scans all changed files and produces structured quality metrics.

### Output: `quality-reports/quality-metrics.json`

```json
{
  "timestamp": "2025-01-15T10:30:00Z",
  "pass": true,
  "files_checked": 5,
  "metrics": {
    "long_functions": 1,
    "missing_docs": 2,
    "hardcoded_secrets": 0,
    "todo_count": 3,
    "empty_catches": 0
  },
  "thresholds": {
    "max_function_lines": 30,
    "max_long_functions": 3,
    "max_hardcoded_secrets": 0,
    "max_empty_catches": 0
  }
}
```

### Pass/fail criteria

- `hardcoded_secrets > 0` -> FAIL
- `empty_catches > 0` -> FAIL
- `long_functions > 3` -> FAIL
- Everything else is tracked but not blocking

---

## test-on-stop.sh

**Event:** Stop
**Enforcement:** Metrics + self-healing feedback

Auto-detects the test framework and runs the test suite after every response
where code files changed.

### Test runner detection

| File present | Command |
|---|---|
| `bun.lockb` / `bun.lock` | `bun test` |
| `package.json` (with test script) | `bun test` |
| `pyproject.toml` / `pytest.ini` / `setup.py` | `python3 -m pytest --quiet --tb=short` |
| `Cargo.toml` | `cargo test --quiet` |

### Self-healing loop

When tests fail, the output (last 20 lines) is written to stderr. Claude sees this
in its next response and can fix the failures automatically. This creates a tight
feedback loop where test failures are resolved without manual intervention.

### Output: `quality-reports/test-metrics.json`

```json
{
  "timestamp": "2025-01-15T10:30:05Z",
  "test_command": "bun test",
  "exit_code": 0,
  "passed": 12,
  "failed": 0
}
```

---

## agent-pr.sh

**Event:** PreToolUse (mcp__github__create_pull_request)
**Enforcement:** Hard block (exit 2)

The final gate before code ships. Checks two conditions:

1. `quality-reports/quality-metrics.json` exists and has `"pass": true`
2. The full test suite passes (re-runs as a double-check)

If either condition fails, the PR creation is blocked.
