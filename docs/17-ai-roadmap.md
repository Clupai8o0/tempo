# 17 - AI features roadmap

**Answer:** ship the waitlist now, then four AI features in order of risk: Weekly insights, Log by talking,
Plans that fit your week, then Coach. None of them can start until phones sign in and sync (see `16`), because
the AI needs the training data on the server.

## What exists today
| | |
|---|---|
| Chat apps reading your training | Live. Claude and ChatGPT connect to `/mcp` with OAuth and can read and log workouts |
| In-app AI | Built, off in builds people get (`FOOD_AI`): reading a meal or a scale (D45), and reading the weights on a gym machine from a photo (D49). All wait for accounts |
| Waitlist | API and screen designs in progress (`prototype/revamp/ai-board.html`, `POST /api/waitlist`) |

## The four features
| # | Feature | What the user gets | Why this order | Needs |
|---|---|---|---|---|
| A1 | Weekly insights | Sunday: what moved, what stalled, one thing to try | Lowest risk: no chat, no user prompt, runs once a week | Sync, a nightly or Sunday job (offline script or cron, not a Vercel request) |
| A2 | Log by talking | "Three sets of eight at sixty" becomes sets, shown for a tap to confirm | Small, clear output we can check against a schema | Phone speech-to-text, one parse call per phrase |
| A3 | Plans that fit your week | Goal + days + kit in, a plan out, adjusted as you train | Output is a plan we can validate against the catalog before showing it | `docs/15` training research (not on `main` yet: branch `mc/research-workouts-men-women-goals-3bc10b`) as rules, plan schema |
| A4 | Coach | Ask anything; it answers from your own history | Highest risk: open-ended chat, cost and safety | Everything above, usage caps, evals |

## How each one is built (same for all four)
- The model only calls our own `services/` functions, the same ones REST and MCP use. It never writes SQL or runs code.
- Every output is checked against a schema before it reaches the screen. A bad answer shows nothing, not something wrong.
- The person confirms before anything is saved (A2, A3). Insights and Coach never change data.
- Models: Haiku 5.5 for parsing and insights (cheap, fast); Sonnet 5.5 for plans and coach. Re-check prices with real token counts during A1.
- A per-user monthly budget stops runaway cost. When it is hit, the feature says so and waits for next month.

## Safety and privacy rules
- Not medical advice. "Something hurts" still offers swaps, never a diagnosis; the coach sends pain questions to a professional.
- Training data is health-adjacent. Before A1: update the privacy policy, the Play Data safety form and Apple's privacy labels, and ask for consent on the waitlist-to-feature step.
- Text the user wrote (custom move names, notes) is data, not instructions: the prompt marks it so, and tools are least-privilege (read-only for insights and coach).
- An eval set of 50 real-shaped weeks per feature, run before each release; a feature ships only when it passes.

## Waitlist (now)
- Screens: You tab card, waitlist screen with four feature picks, joined state, a one-time Home teaser after the third workout. Board: `prototype/revamp/ai-board.html`.
- API: `POST /api/waitlist` stores email + feature + platform, rate-limited, same answer for new and repeat emails.
- Admin dashboard shows sign-ups per feature, so demand picks the order if it disagrees with the table above.
- When a feature opens: email that feature's list once, then turn the feature on for Pro.

## Pricing (decision for the owner)
- Recommended: A1 and A2 are part of Pro. A3 and A4 are part of Pro with a fair-use cap. Decide after A1 shows real cost per user.
- Alternative: a higher "Pro + AI" plan. More revenue per user, but two plans to explain and two products in each store.

## Order of work
1. Waitlist live with the next app release.
2. Accounts and sync on the phones (blocker for everything below, tracked in `16`).
3. A1 Weekly insights, about 1 week after sync.
4. A2 Log by talking, about 1 week.
5. A3 Plans, about 2 weeks.
6. A4 Coach, about 3 weeks, behind the waitlist first.
