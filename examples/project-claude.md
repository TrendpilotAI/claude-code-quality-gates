# Project Name — Claude Code Context

Place this file at the root of your project as `CLAUDE.md` to give Claude
project-specific context that loads automatically.

## Project Overview
Brief description of what this project does.

## Tech Stack
- **Language**: TypeScript / Python / Rust
- **Framework**: Next.js / FastAPI / Axum
- **Database**: Supabase / PostgreSQL / SQLite
- **Deploy target**: Vercel / Railway / AWS

## Commands
- **Test**: `bun test`
- **Lint**: `bunx biome check .`
- **Dev server**: `bun dev`
- **Build**: `bun run build`

## Environment Variables
| Variable | Format | Notes |
|---|---|---|
| `DATABASE_URL` | `postgres://...` | |
| `API_KEY` | string | Server-only |

## Known Gotchas
- List quirks, edge cases, or non-obvious behavior here
- e.g., "RLS is enabled on all tables — test with both auth states"
- e.g., "Feature flags control rollout — check flag state before assuming a feature is live"

## Key Files
- `app/` — Application entry points
- `lib/` — Shared utilities
- `types/` — Type definitions
