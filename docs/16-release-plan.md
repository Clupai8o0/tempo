# 16 - Release plan: Play Store and App Store (D40)

> **Superseded order (D42, 4 Dec 2026):** iPhone first as a native SwiftUI app, then accounts and sync,
> then sharing, then Android. See `21-ios-app.md`. Payments, admin and store items below still apply.

**Answer:** Tempo is not store-ready yet. The code blockers for an offline Android 1.0 are fixed in local
branches (not yet live); what is left is mostly store setup you do, plus phone sign-in, sync and iOS. The
fastest safe path is four releases, starting the Play closed test this week because Google makes new
personal accounts wait 14 days.

Production checklist status: see "Checklist" below (filled from the Codex and Gemini Neon audits, 26 Nov 2026).

## Where each part stands (26 Nov 2026)
| Part | State | Blocks the store? |
|---|---|---|
| Android app | Every prototype screen built plus faster logging and rewards (docs/18), 314 unit tests pass, 0 lint errors, data stays on the phone. Only network call: joining the AI waitlist (branch) | Release signing, hashed PINs and safe data recovery done in a branch; no accounts yet |
| Fake data in Android | Removed in a branch: fake Google button, demo household, invented sets and bests, fake "draw" and "save as image" buttons | No, once merged |
| iOS app | Does not exist | Yes for the App Store |
| API (`api.tempo.clupai.com`) | Live and healthy. Branches: 738 tests pass, account deletion, security fixes, Pro billing, admin API, rate limits, daily cleanup, optional Sentry | Phase 3 security sign-off never recorded |
| Web app | Frozen since D39 for users. Privacy, terms and account deletion pages built (branch), hidden in production until 4 placeholders are filled | Both stores need a privacy policy URL |
| Payments | Built in a branch: Pro plan, RevenueCat webhook, free passes. RevenueCat account and store products not set up | Needed before sync and chat connections are paid |
| Admin dashboard | Built in a branch: overview, people, free passes, waitlist, payments | No |
| AI features | Roadmap in `17`; waitlist screens built on Android (branch) from `prototype/revamp/ai-board.html`; waitlist API built | No |

## Releases
| # | Release | What ships | Gate |
|---|---|---|---|
| R0 | This week | Fakes removed, release signing, lint fixed, privacy policy and terms pages, account deletion API, Play closed test started with 12 testers | 12 testers opted in for 14 days (Google rule for new personal accounts) |
| R1 | Android 1.0, free | Offline app plus the AI waitlist. No account needed | Play production access after the 14-day test |
| R2 | Accounts, sync, Pro | Sign in on the phone, sync the signed-in person, Pro by RevenueCat, admin dashboard, free passes, `BILLING_ENFORCED=true` | Human security sign-off on auth (docs/05); store subscription review |
| R2.1 | Sharing (D41) | Friends and family see or help with each other's training, at a level each owner picks (`docs/20-sharing.md`) | Human security sign-off on sharing |
| R3 | iOS 1.0 | iOS app (see "iOS" below), Sign in with Apple, TestFlight then App Store | Apple review |
| R4 | AI | Features from `17`, one at a time, from the waitlist | Evals pass |

## Payments design
- One plan, **Pro**: backup and sync, plus connecting Claude or ChatGPT through `/mcp`. Everything else stays free.
- Phones must use store billing for digital subscriptions (Apple 3.1.1, Google Play Billing). **RevenueCat** wraps both stores and calls our webhook, so the API keeps one entitlement per user. Free until $2.5k a month in revenue, then 1%.
- Web checkout (Stripe through RevenueCat) can come later for people who only use the chat connector.
- Free passes: an admin gives Pro to a user or to an email that has not signed up yet (claimed on first sign-in), forever or until a date. Admins always have Pro, so the owner never pays.
- `BILLING_ENFORCED` (default off) turns the gates on. It stays off until R2, so today's chat connections keep working.

## Admin dashboard
- Where: `tempo.clupai.com/admin` in the web app (reuses Google sign-in and the session cookie). The D39 freeze covers the user app, not internal tools.
- Who: emails in `ADMIN_EMAILS`. Session cookie only, never an OAuth token. Non-admins get a 404.
- Screens: overview (users, new and active, Pro by source, chat connections, waitlist per feature); users (search, detail, give or remove a free pass); free-pass invites by email; waitlist with CSV export; billing events. Every admin change is written to an audit log.

## Accounts and sync on the phone (R2)
- The phone signs in through Tempo's own OAuth server (PKCE, a browser tab, app-link redirect), which hands off to Google, or Apple on iOS. Same code path that chat apps use, so no second login system.
- Sync v1 covers the signed-in person. One person per phone: the shared-phone profiles and PINs are removed (D41); friends and family share between accounts instead (`docs/20-sharing.md`).
- Workouts sync into the existing sessions and sets tables, so Claude and ChatGPT see what was logged on the phone.

## iOS
| Option | Reuse | Time | Trade-off |
|---|---|---|---|
| **Compose Multiplatform (recommended)** | About 90% of the Android code (logic and screens) | 1 to 2 weeks | One codebase; scrolling and text fields feel close to native, not identical |
| SwiftUI rewrite | Logic only, as a reference | 3 to 4 weeks | Most native feel; every future feature built twice |
The app draws its own design system on every screen, which is the case where shared Compose works best.

## Store requirements still open
| Store | Item | State |
|---|---|---|
| Both | Privacy policy and terms URLs | Pages built (branch); live once you fill the placeholders in `apps/web/lib/legal.ts` |
| Both | In-app account deletion, plus a web deletion page (Google) | API and web page `/account/delete` done in branches. App screen comes with sign-in (R2); 1.0 has no accounts |
| Both | Subscription screen shows price, period, auto-renew text, Terms and Privacy links, Restore | Designed (`prototype/revamp/ai-board.html`), not built |
| Google | Closed test, 12 testers, 14 days | Not started |
| Google | Release keystore and Play App Signing, AAB upload | Build reads the key from env vars (branch); keystore not created yet |
| Google | Data safety form, Health apps declaration, content rating, target audience | Draft answers in `docs/legal/play-data-safety.md`; not entered in Play Console |
| Google | Store listing: 512 px icon, 1024x500 feature graphic, phone screenshots | Not started |
| Apple | Sign in with Apple wherever Google sign-in is offered (4.8) | Missing in the auth server |
| Apple | Privacy labels and `PrivacyInfo.xcprivacy` | With the iOS app |
| Apple | Screenshots 6.9 inch (and iPad only if iPad is supported) | With the iOS app |

## Checklist
**Score: 21 of 114 items done on main** (Gemini Neon audit; Codex security audit agreed and added 3). About 45 once the branches below are merged and shipped.

### Fixed in local branches, not live yet (26 Nov 2026)
Each was built by an outside model, checked by me, and reviewed by Codex, Gemini Neon and Grok (server also by Opus).

| Item | Found by |
|---|---|
| Read-only chat tokens can write, purge and revoke through REST | Both |
| Server starts in production with the public dev signing key | Both |
| A custom move can overwrite another person's or the catalog's picture | Both |
| Picture generation has no per-person limit (spends the OpenAI budget) | Both |
| Consent page can be framed by any site (clickjacking), no security headers | Neon |
| Logout leaves the session usable; logout has no CSRF check | Both |
| Refresh token race skips revoking the chain | Codex |
| `purge_deleted` deletes for good with no confirm step | Both |
| MCP lists and batches have no size caps | Both |
| Missing `email_verified` claim passes; non-ASCII cookie or verifier returns 500 | Neon |
| Sets can be added to deleted sessions and moves | Neon |
| No account deletion endpoint | Neon |
| Android: fake data, debug release key, lint errors, silent data wipe | Neon |
| Android: PINs in plain text, in exports and backups, no lockout, no relock | Both |
| Billing: sandbox and refunded purchases kept Pro; transfers could leave two Pro accounts or drop the payer's Pro | Opus, Neon, Grok |
| OAuth: a crafted redirect URI could inject rules into the consent page's security policy | Neon |
| Account deletion: could erase another person's data through an unverified email; deadlocked with token refresh | Opus, Neon |

Also done in these branches: Android build, tests and lint run in CI; AI waitlist screens on Android; faster logging on Android (smart prefill, typed and spoken quick entry, rest alerts in the background, PR kinds, never-miss-twice streak); privacy, terms and web account deletion pages; API rate limits on `/oauth/token`, login and `/mcp`; a daily job that deletes expired tokens and data deleted over 30 days ago; optional Sentry error reports.

### Still open, blocks R1 (Android 1.0)
| Item | Owner |
|---|---|
| Privacy policy and terms: fill name, place, date and contact email in `apps/web/lib/legal.ts` (not on `main` yet: drafted, uncommitted, in the `mc/web-legal` worktree), then ship | You fill, Claude ships |
| Play Console: closed test, Data safety, Health declaration, listing art | You |
| Crash reports for 1.0: use Play Console's Android vitals (no SDK; the app's only network call is the AI waitlist). An SDK such as Sentry comes in R2 with sign-in | You read them in Play Console |

### Still open, blocks R2 (accounts, sync, Pro)
| Item | Owner |
|---|---|
| Human security sign-off on the OAuth server (docs/05) | You or a reviewer you pick |
| Phone sign-in and sync | Claude |
| RevenueCat project, store products, webhook secret | You set up, Claude wires |
| API error alerts and an uptime check (Sentry is built on branch `mc/api-ops`, not on `main` yet; merge it, then set `SENTRY_DSN`) | Claude, you set the key |
| Set `CRON_SECRET` in Vercel so the daily cleanup runs (the cleanup job is not on `main` or any branch yet; build it first) | You |
| Neon backups: confirm point-in-time restore, run one restore drill | You (dashboard) |

### Later (not blocking a store)
Feature flags, IaC, preview deploys check, product analytics, cursor pagination, image CDN caching, E2E tests, eval set for AI (needed before R4).
