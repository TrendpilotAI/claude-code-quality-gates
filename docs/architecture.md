# Architecture

## Layered Defense-in-Depth

The system operates at three levels, catching problems as early as possible and making
them progressively harder to ignore.

### Layer 1: Real-Time Guards (PostToolUse)

Fire instantly after every file edit. Catches problems before they compound.

```
Claude edits a file
  |
  +-> auto-review.sh   Grep-based pattern matching for secrets,
  |                     bad error handling, debug statements
  |
  +-> type-check.sh    Runs py_compile (Python) or tsc --noEmit (TypeScript)
  |                     after every single edit — not at the end
  |
  +-> sdk-guard.sh     Detects new import/require statements in git diff,
                        nudges to read docs before writing integration code
```

**Why after every edit?** A type error introduced early in a multi-file change will
compound. By catching it immediately, Claude can fix it before building 47 more lines
on a broken foundation.

### Layer 2: Pre-Execution Safety (PreToolUse)

Hard blockers that prevent dangerous operations from executing at all.

```
Claude runs a Bash command
  |
  +-> pre-bash-safety.sh
        |
        +-- rm -rf on /, ~, $HOME, ..  -> BLOCKED (exit 2)
        +-- git reset --hard           -> BLOCKED
        +-- git push --force           -> BLOCKED
        +-- git push to main/master    -> BLOCKED
        +-- echo $TOKEN / $SECRET      -> BLOCKED
```

Exit code 2 means the command never executes. No override, no prompt.

### Layer 3: Session Quality Gate (Stop)

Fires after every Claude response when code has changed.

```
Claude finishes a response
  |
  +-> quality-check.sh
  |     |
  |     +-- Scans all changed files (git diff)
  |     +-- Measures: long functions, secrets, empty catches, TODOs
  |     +-- Writes quality-reports/quality-metrics.json
  |     +-- Reports pass/fail to stderr
  |
  +-> test-on-stop.sh
        |
        +-- Auto-detects test runner (bun/pytest/cargo)
        +-- Runs suite with 30-second timeout
        +-- Writes quality-reports/test-metrics.json
        +-- Failures fed back to Claude via stderr
        +-- Creates SELF-HEALING LOOP:
              Claude writes -> tests run -> failures appear -> Claude fixes
```

### Layer 4: Shipping Gate (PreToolUse on PR creation)

The enforcement point that ties everything together.

```
Claude attempts to create a PR
  |
  +-> agent-pr.sh
        |
        +-- Reads quality-reports/quality-metrics.json
        |     +-- "pass": true?  -> continue
        |     +-- "pass": false? -> BLOCKED (exit 2)
        |     +-- file missing?  -> BLOCKED (exit 2)
        |
        +-- Re-runs test suite as double-check
              +-- tests pass?  -> PR created
              +-- tests fail?  -> BLOCKED (exit 2)
```

## Data Flow

```
quality-check.sh (Stop)
  |
  +-> writes quality-reports/quality-metrics.json
        |
        +-> read by agent-pr.sh (PreToolUse)
              |
              +-> pass: true  -> PR ships
              +-> pass: false -> PR blocked

test-on-stop.sh (Stop)
  |
  +-> writes quality-reports/test-metrics.json
  +-> failures appear in stderr -> Claude sees them -> self-healing loop
```

## Agents

Agents are specialized system prompts delegated via the Task tool for parallel work.

```
Main Claude session
  |
  +-> Task(frontend-developer)     Parallel UI component work
  +-> Task(project-completion)     End-of-session wrap-up
  +-> Task(security-reviewer)      Security-focused code review
```

Agents run on cheaper/faster models (sonnet) to preserve context in the main session
and enable parallel execution of independent tasks.
