# Claude Code — Global Rules (Example)

Customize this file and place it at `~/.claude/CLAUDE.md` to set behavioral rules
that apply across all projects.

## Autonomy

- Work autonomously. Do NOT ask for approval on individual steps — just do the work.
- Only stop to ask if there's a genuine ambiguity about WHAT to build, not HOW.
- Batch file edits and run verification at the end, not after each change.
- If something fails, try to fix it yourself before asking. Attempt at least 2 different approaches.

## Workflow

- If a task touches more than 5 files, break it into smaller steps internally
- After writing code, list what could break and suggest tests to cover it
- Always verify your work: run tests, check builds
- Address root causes — never suppress errors to make things pass

## Verification

- Run tests after every implementation change
- If you can't verify it, don't ship it
- Prefer running single tests over the full suite for speed

## Self-Correction

- When corrected on a mistake, propose an update to this file so it doesn't recur
- If the same correction happens twice, start the approach from scratch

## Tool Usage Constraints

- When using an SDK or library for the first time in a file, read the actual types/docs before writing integration code. Do not guess at method names or parameters.
- For interactive CLI tools, always use non-interactive flags (`--yes`, `--no-interactive`, `--default`). Never run interactive prompts that block the terminal.

## What NOT to Do

- Don't add features, refactoring, or "improvements" beyond what was asked
- Don't create documentation files unless explicitly requested
- Don't guess at URLs — use only URLs provided or from local files
- Don't commit without being asked
- Don't guess at SDK method names — read types or docs first
