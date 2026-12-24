# Tempo — project context (read first)

**Tempo** is a personal-first, share-ready workout app: an illustrated full-gym **exercise
library**, fast **workout logging**, and a **progress dashboard**, all backed by one Python
service that is *also* exposed as an **MCP server** so a chat client (Claude/ChatGPT) can read
and update training over an OAuth connection.

## Status: planning complete, rebuild not yet started
- **The full plan lives in [`docs/`](./docs/) and is the source of truth.** Start with
  [`docs/README.md`](./docs/README.md), then [`docs/10-execution-plan.md`](./docs/10-execution-plan.md)
  (the phased roadmap) and [`docs/11-agent-workflow.md`](./docs/11-agent-workflow.md) (how to execute).
- Once Phase 0 runs, **`docs/STATUS.md` is the live state tracker** — read it to see where we are.
- ⚠️ The root `README.md` and the `api/`, `lib/`, `supabase/` dirs are the **OLD** TypeScript
  MCP app on Supabase. It is being **replaced** by a monorepo rescaffold (greenfield Neon; old
  Supabase archived read-only). Don't extend the old code — follow the docs.

## Locked decisions (don't silently re-litigate; changes go in the `01` Decision Log)
| | |
|---|---|
| Scope | Personal-first, **share-ready** (real accounts + OAuth); one **Pro** subscription through the app stores for sync + chat connections, admin dashboard, free passes (D40, 26 Nov 2026). People share their training between accounts at a level they pick (D41, `docs/20-sharing.md`); one signed-in person per phone. No teams |
| UI | One unified app: **library + logging + dashboard**. **iPhone first as a native SwiftUI app** (D42, 4 Dec 2026; plan `docs/21-ios-app.md`), single person, extremely fast; Android (Kotlin + Compose, D39) is frozen until it catches up after iOS |
| Catalog | **General gym**, ~800+ exercises from **free-exercise-db** (Unlicense) |
| Backend | **"One Python brain"** — FastAPI `services/` shared by REST **and** the MCP server |
| Images | Batch seed + on-demand fallback; **minimal monochrome line-art**; model **GPT Image 2** |
| Auth | **Hand-rolled OAuth 2.1 AS** in FastAPI; end-user login **delegated to Google OIDC** |
| Data | **Greenfield Neon**; Supabase archived read-only |
| Design | **Flagship polish** — x.ai design system (`npx getdesign@latest add x.ai`), motion as first-class |
| Sequencing | **Hybrid** — foundation phases (0–5) then vertical slices (6–8), polish (9), launch (10) |
| Skills | Calisthenics skill-tree kept as a **secondary module** |

## Stack & domains
- **Monorepo:** pnpm + Turborepo; Python via **uv**.
- **ios** (SwiftUI, `apps/ios`, not started) is next (D42). Plan: [`docs/21-ios-app.md`](./docs/21-ios-app.md); data contract: [`docs/22-data-contract.md`](./docs/22-data-contract.md).
- **android** (Kotlin + Jetpack Compose, `apps/android`, not on `main` yet) is frozen until iOS is done (D39, D42). Plan: [`docs/13-android-app.md`](./docs/13-android-app.md). Store release plan: [`docs/16-release-plan.md`](./docs/16-release-plan.md); AI roadmap: [`docs/17-ai-roadmap.md`](./docs/17-ai-roadmap.md).
- **web** (Next.js App Router) → **`tempo.clupai.com`**
- **api** (FastAPI, Python 3.13, Vercel Fluid Compute) → **`api.tempo.clupai.com`** — serves
  REST + `/mcp` + `/oauth/*` + `/.well-known/*`. OAuth issuer = `https://api.tempo.clupai.com`.
- **DB:** Neon (SQLAlchemy 2.0 async + Alembic). **Blob:** Vercel Blob (illustrations).
- Two subdomains share `clupai.com` → **same-site**: session cookie `Domain=tempo.clupai.com`
  reaches both; browser→api calls use CORS + credentials + an `X-Tempo-Client` CSRF header.

## Execution model
- **Orchestrator:** Claude Opus (owns the plan, assigns phases, enforces gates).
- **Executor:** Codex + subagents (one phase = one branch = one PR, with acceptance criteria).
- **Frontend review gate:** Antigravity CLI on UI phases (6–9), against `docs/08` rubric.
- **Security review gate:** a **human** must sign off **Phase 3 (OAuth)** — no automated substitute.

## Hard guardrails (apply to every change)
- **Keep REST and MCP in lockstep** — both call the same `services/` function; a contract test enforces it.
- **No business logic outside `services/`.** Routers and MCP tools are thin adapters.
- **Security is non-negotiable in Phase 3:** PKCE S256, hashed tokens at rest, refresh rotation
  with reuse detection, exact redirect-URI match, resource/audience binding. See `docs/05`.
- **Never hand-roll password auth** — user identity is Google OIDC.
- **No batch image/seed jobs on Vercel** (300s limit) — they are offline scripts in `scripts/`.
- **Idempotent** seeds/migrations; correct **pooled vs unpooled** Neon URLs (app vs migrations).
- **Tokens-only styling** + the motion rulebook on UI (`docs/08`).
- **No non-goals** (teams, social feeds). Food is in scope only as D44's module (calories and weigh-ins; no macros, meal plans or diets; `docs/23`). Invite-only sharing between accounts (D41) is in scope; public profiles, people search, likes, comments and leaderboards are not. Billing is limited to the one Pro plan in D40 / `docs/16`. Flag scope creep and stop.
- **No secrets in the repo**; keep `.env.example` current.

## Conventions
Python: ruff + black + mypy, async everywhere. TS: eslint + prettier, strict, no `any` at the
API boundary (generate types from OpenAPI). Conventional Commits; one PR per phase with the
acceptance checklist ticked. Full detail in [`docs/12-conventions.md`](./docs/12-conventions.md).
