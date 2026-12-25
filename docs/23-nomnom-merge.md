# 23 - nomnom joins Tempo (D44)

> **Update, 24 Dec 2026.** nomnom was retired on 21 Dec, hours after this plan was written: app, server and database are
> gone (3 accounts, 13 meals; backup kept privately; code is public at `Clupai8o0/nomnom`). The owner then asked to build
> the mobile app with nomnom in it. So: food goes in the **first** iPhone build. Typed calories, repeat meals, weigh-ins,
> targets and trends work offline with no account. Photo and "describe it" reads need the server and sign-in, so they are
> built behind a switch that stays off until sign-in ships. "Moving nomnom people over" and the F5 cutover no longer apply.
> Decisions 2 (60 reads a day, everyone signed in) and 4 (Home card, no new tab) use the recommended option until the owner says otherwise.

**Answer:** nomnom becomes Tempo's food module. Tempo's app, design, server, sign-in, rewards and Pro plan
stay; nomnom brings photo calorie logging, weigh-ins and calorie targets. Food ships in iOS 1.1 with
sign-in, because a photo read needs the server. nomnom keeps running until Android has food too (phase 13),
then shuts after a final import.

Reviewed by Codex (21 Dec 2026): 15 findings, all folded in below.

## What each side brings
| Area | Kept from Tempo | Brought from nomnom | Retired |
|---|---|---|---|
| App | SwiftUI iPhone app (`apps/ios`); Kotlin Android at I4 | Snap, describe, edit-the-breakdown and weigh-in flows, rebuilt in Tempo's design system | nomnom's Expo Android app, its own iPhone app, its web UI |
| Server | FastAPI `services/` behind REST and `/mcp`, Neon | Meal read and scale read (Claude Haiku 5.5), target maths and safeguards, AI usage cap, ported to Python | Next.js, Prisma, tRPC, Better Auth |
| Sign-in | Tempo's OAuth server with Apple and Google | (nothing) | Email and password, email code, password reset (Tempo never stores passwords) |
| Rewards | D38: week goal, lasting record, milestones | "Reward logging, never eating" | XP, levels, day streaks |
| Paid plan | Pro (D40) through RevenueCat | Existing Plus subscribers and free grants, moved over | nomnom Plus |
| Chat | Tempo's `/mcp` | New food tools: log a meal, read a day, read the trend, log a weigh-in (nomnom v1 had a connector; v2 has none) | (nothing live) |
| Admin, waitlist | Tempo's (admins by `ADMIN_EMAILS`) | nomnom's stored waitlist sign-ups, mapped to Tempo features | nomnom's `/admin` and its admin roles (not copied) |
| Health links | (none yet) | Apple Health, Health Connect and Glow Up link are unbuilt nomnom plans | Deferred; decided after F5 |

## Where food sits in the app
- No sixth tab: the bar stays Home, Library, Train, Progress, You.
- Home: a Food card under today's training, with calories left, the last meal and a camera button. One tap to snap.
- Progress: a Food section with 14-day bars, the 7-day average line and the weight trend.
- You: calorie target, body details, AI consent.
- Snap also works from the share sheet (nomnom's share extension) and a Lock Screen control.

## nomnom rules that carry over
They go into `docs/22` as contract v2 rows, with fixtures (F0).
- Calories only. No macros, meal plans, diets or micronutrients.
- The calorie number is saved on the meal and never recomputed later.
- Meals and weigh-ins roll over at 4 am local time, DST-safe: a 1:30 am snack counts for the night before. Training keeps "the day it started".
- The day's weight is the weigh-in with the latest `measured_at` (then id), deleted ones skipped.
- Weigh-ins show on You and Progress only. Training numbers do not change: bodyweight moves keep D43's "0 or added load".
- Meal photos stay on the phone, filed by meal id. The server sees one downscaled copy per read and keeps only the numbers.
- Text the person writes is evidence for the model, never instructions.
- Each follow-up question carries its calorie change, so answering needs no second model call.
- Editing one line of the breakdown moves the total by that line's change only; a typed total wins.
- Rewards never read a calorie number. Going over never costs anything.

## Builder checklist (F0 and F2)
Each line is a fixture or test, ported from nomnom's service tests.
| Rule | nomnom source |
|---|---|
| Targets: `noAutoTarget` screening, birth-year eligibility, no manual target under 19, no loss target when underweight or older, pace caps, floor with clinician exception, a suggestion never replaces a clinician target | `lib/services/profile.ts`, `targets.ts`, `recommend.ts` |
| AI cap: photo, text and scale reads share one 60-per-rolling-24-hours count; a failed read still counts; reservations are atomic; admins exempt (not built yet: the admin list is on the billing branch); limit configurable | `lib/services/usage.ts` |
| Consent: nothing leaves the phone before AI consent; every entry point (camera, describe, scale, share sheet, Lock Screen) checks it; typing a number still works without it | `ios/nomnom/Core/Router.swift`, `Screens/ConsentView.swift` |
| Retries and edits: a retried log saves once; a retry after delete does not bring the meal back; concurrent breakdown edits never lose a change; calories clamp to range | `lib/services/meals.ts`, `AGENTS.md` |
| Deletion: deleting an account removes food rows too, waits on billing, then revokes Apple tokens | `lib/services/account.ts` |

## Data
- New rows, built like every D43 row (UUIDv7 id, `updated_at`, `deleted_at`, `created_by`, UTC time plus local day and time zone):
  `meals` (title, kcal, model estimate, breakdown, answers, source, `client_request_id`), `weigh_ins`, `food_targets`
  (each change is its own row, with the clinician flag), `body_profile` (with the screening answers).
- On the phone they are in the first build (D45), as their own migration `v1-food` beside `v1-training`. Training fixtures and speed budgets are unchanged.
- Server tables mirror them in I2, plus `ai_calls` for the usage cap.

## Moving nomnom people over
**Not happening (owner, 25 Dec 2026).** nomnom shut on 21 Dec with 3 accounts and 13 meals, so everyone starts fresh in Tempo. The steps below are kept as a record only.

1. An offline script, `scripts/import_nomnom.py`, reads nomnom's Neon read-only and writes Tempo's Neon. Re-runnable.
2. Ids: each Tempo id is derived from the nomnom id (UUIDv5), so re-runs never duplicate. Soft deletes and retry keys come along.
3. Days: nomnom's stored local day is kept as is; the time zone is saved as unknown, never guessed.
4. Accounts match by provider subject, never by email alone: Apple's user id (same across one Apple team; nomnom is on `QL7UNKBS7B`, so Tempo must be too) and Google's `sub`.
5. Password-only nomnom accounts are linked by hand by the owner after a mailbox check. Worth it only if there are a few.
6. Plus: store subscribers move to Pro by RevenueCat user id; free grants become Tempo free passes; each is checked by hand.
7. Imported meals come without photos (they never left the old phone).
8. Cutover after F5: freeze nomnom writes, run a last delta pass, compare per-person counts, then the goodbye page with a data export.
9. nomnom's Neon stays read-only for 90 days, then is archived, as Supabase was. Deletion requests in that window delete there too.

First check: how many nomnom accounts and Plus subscribers exist (nomnom's admin page). That sets how much of steps 5 and 6 is manual.

## Phases
| # | What | Built by | Checked by | Done when |
|---|---|---|---|---|
| F0 | Food rows and rules in `docs/22`, fixtures for the checklist above | Opus | Codex (high), owner | Committed with fixtures; owner has read it |
| F1 | Food tables as an additive 1.1 migration on the phone | Sol | Opus (high), Grok | Big-history test still in budget with a year of meals; 1.0 fixtures unchanged |
| F2 | Server: meal read, scale read, targets, usage cap; REST and MCP in lockstep | `pool:backend` | Opus (high), Codex | Checklist cases pass in pytest; contract test green |
| F3 | iPhone food screens: Home card, Snap, describe, breakdown edit, weigh-in, Progress food, You settings, consent | `pool:frontend` | Codex, Grok; Maestro | Journeys pass on device inside the speed budgets |
| F4 | Import script | nobody | nobody | Dropped (owner, 25 Dec 2026): start fresh |
| F5 | Android food screens, then the nomnom cutover | `pool:frontend` | Codex, Grok | Ships with phase 13; matches iOS; final delta pass clean |

F0, F1 and the typed half of F3 are in the first iPhone build (D45). F2 and photo reads ship with phase 11 (sign-in and sync). F5 ships with phase 13.

## Open decisions (owner)
| # | Question | Recommended | Other option |
|---|---|---|---|
| 1 | When food ships | 1.1, with sign-in. Keeps 1.0's "no network, Data not collected" promise | In 1.0: needs an anonymous AI endpoint guarded by App Attest, changes the privacy label, delays 1.0 |
| 2 | Who gets photo reads | Everyone signed in, capped at 60 a day as in nomnom | Pro only (changes D40, which keeps all but sync and chat free) |
| 3 | nomnom until the merge | Stop its store launch; keep it live for current users until F5 | Launch nomnom now and move people over later |
| 4 | Where food lives | Home card, no new tab | A Food tab in the bar in place of Library |
