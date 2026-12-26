# Handoff: accounts and sync in the iPhone app (26 Dec 2026, evening)

Branch `mc/ios-accounts-sync`, worktree `tempo-worktrees/mc-00ef03f6`. All local: nothing pushed, deployed, migrated or
installed. Contract: `docs/24-account-sync.md` (D50). The older handoff for the rest of the app is below.

## Done
- Optional sign-in with Google through Tempo's own server. Without an account the app works as before.
- Finished workouts and own moves sync both ways, so Claude sees what the app logs and the app shows what Claude logs.
- Several people on one phone, each with their own account (asked for by the owner in another session; replaces D41's
  "one signed-in person per phone").
- Account page: sync state, Claude's connector address, sign out, delete account.
- Built by: Codex Sol (server), Codex Astra (phone engine), Claude (sign-in, account screens, people, fixes after review).

## Checks
- 559 API tests, 343 core tests, release check (only Tempo's server, 26 MB).
- Final code, against a real local server with Google faked: sign in, 43 workouts and 561 sets sent, a second phone received
  them all, Claude's stand-in logged one more over MCP and it reached the phone. Nothing refused, nothing left waiting.
- The other session ran first-run, people, medals, train, you and gestures on this code joined with its branch: all pass.
- Last Codex review (high) on the final code: no defects. Earlier rounds by Codex, Astra and Opus are all handled.
- All 873 moves on the phone exist in the server's catalogue. Not checked against the production database.
- Not tried: a real Google sign-in, a real iPhone, Claude itself.

## Left, in order
1. Join with `mc/ios-onboarding-performance-animation` (worktree `mc-9aa5ad44`). Take its side for `YouScreen.swift`,
   `RootView.swift` and `Screens/People/PeopleLayer.swift`. In `TempoApp.swift` add `@State private var people = PeopleStage()`
   after `launch`, and `.environment(people)` right after `.environment(profiles)`.
2. Owner's security sign-off (phase 3 rule): the built-in client, `/oauth/revoke`, `DELETE /api/me`, `/api/sync`.
3. Going live, only with the owner's OK: migrate production (0009, 0010, 0011), then push the API to `main`, which deploys
   it. Follow `tempo-ship`. Until then the app on a phone cannot sign in. `mc/api-billing-admin` and `mc/api-ops` have their
   own 0009 and 0010: whichever goes second needs new numbers.
4. Sign in with Apple, before the App Store: needs Apple Developer setup and a nullable `google_sub`.
5. App Store privacy label: "Data not collected" is no longer true once someone signs in.
6. "Delete account" leaves server-drawn pictures of own moves in Blob.

## Guardrails that apply
g146 (shared simulator, take a `sim:ios` turn), g148 (owner's iPhone, queue `iphone:sam`), g158 (outside builders in a worktree).

---

# Handoff: the iPhone app, with food, medals and pictures (25 Dec 2026, evening)

Branch `mc/build-mobile-version-nomnom`, worktree `tempo-worktrees/mc-4e9751c9`. All local: nothing pushed, deployed,
migrated or uploaded.

## Done
- The whole iPhone app from the approved prototype, with food in the first build (D45). No account, no network.
- Owner's answers of 25 Dec (D46): food stays in, short names before release, the sore-shoulder rule stays cautious,
  no nomnom import (F4 closed).
- Medals (lifting and habit, never body weight or calories), progress pictures (files on the phone, never exported),
  a picture beside a weigh-in, a Status list on Progress, 242 short exercise names.
- 12 sample exercise pictures in three looks: `docs/previews/exercise-looks.html`. $0.99 spent.
- Built by: Gemini 4 Neon (medal rules, short names), Gemini 4 Carbon (picture storage), Claude (screens and wiring).
- Checks: on the final code (`b1d1cbe`): 225 core tests, release check (no network, no photo library, 19 MB), and the
  pictures, you and medals journeys. All 13 journeys passed on the build two fix rounds earlier (`6fbf73e`); body, library and train
  again on `34bfde5`. 22 catalogue tests.
- Outside reviews: Grok 4.7 (5 findings), Gemini 4 Carbon (5) and Neon (8, then 4 on the fixes), all handled. The last
  Neon pass on `b1d1cbe` found nothing. Codex was out then; reviewed 26 Dec (item 2).
- 26 Dec, gesture logging (D47, `docs/18-logging.md` "Sliding"): slide to log, dials for weight and reps, a rest clock you slide.
  Built by Claude (Codex and Antigravity were out, Cursor and Grok paused). 236 core tests, release check (24 MB), and the
  gestures, train, medals, workout-sheets, change-of-mind, library and plan journeys pass on the simulator (plan ran before the
  review fixes). Opus (high) reviewed it in rounds; all findings fixed. Codex reviewed it on 26 Dec (item 2).
  Not tried: a real finger on a real phone, and VoiceOver focus moving to the dials.
- 26 Dec, machine photos (D49): "Scan the machine" under a move's sets. Take or pick a photo, keep logging while Claude
  reads the weights, press "Use these". The dial and the plus and minus then stop only on that machine's weights. The same
  sheet works by hand (lowest, highest, gap, add-on, kg or lb). Photos are read in Debug builds only until sign-in; by hand
  works in every build. Codex Sol built the server and the weight rules, Claude the screens.
- Owner's calls, 26 Dec: "Finish" stays at the end of the list. Asked for Claude instead of OpenAI: everything that reads
  (meals, scale, machines) already is Claude (`claude-haiku-5-5`); OpenAI only draws pictures, which Claude cannot do.

## Left, in order
1. Exercise pictures: the owner OK'd redrawing the other 795 like the 78 staples ("about $42 plus some redos", 26 Dec).
   - Done: all 873 poses and muscle texts written, all 873 people drawn and looked at, 276 muscles drawn, looked at and in the app.
   - Left: 597 muscles, about $24.80. All sessions share a $20 daily image limit that resets at midnight, and the owner has
     not asked to raise it, so about 450 on 27 Dec and the rest on 28 Dec. Spent on this request so far: about $18.20.
   - Each portion, from the worktree root, with `P="uv run -q --project scripts --with numpy python scripts/ios_solid_pictures.py"`:
     `$P --muscles --limit 450`; look at every new one (wrong side, thin strip, or refused for a different outline); reword the bad
     ones in `scripts/ios_solid_muscles.json` with body landmarks; `$P --muscles --redo a,b`; `$P --install`; picture tests; commit.
     Leave about $1 of the day's limit for redos (`media-gen doctor` shows the spend).
   - When all are in: make `test_ios_solid_pictures.py` require `.solid.png` for every move and no `.png`, retire the
     pictogram scripts, update `packages/catalog/README.md` and `docs/plan.md` row 4, rebuild the preview page
     (each picture is embedded twice, so 873 needs that fixed), then build, release check, library and train journeys, review.
   - Wrong muscle in the source data for 8 moves (picture is right, catalogue is not): `anterior-tibialis-smr`, `foot-smr`,
     `intermediate-groin-stretch`, `lower-back-curl`, `rear-leg-raises`, `upper-back-leg-grab`,
     `smith-machine-reverse-calf-raises`, `cable-hip-adduction`.
   - Masters are git-ignored, so keep this worktree until they are copied.
   - Not quite right: `seated-leg-curl` (the ankle roller is in front of the shin; it belongs behind).
   - Muscles: done on all 78 (owner's pick, 25 Dec: black body on light themes, white on dark, main working muscle in the
     theme's primary colour). About $3.58. Small patches: `pushups`, `barbell-curl`, `ez-bar-curl`, `arnold-dumbbell-press`,
     `triceps-pushdown`, `single-leg-glute-bridge` (2 to 3% of the person). Grove's lime is faint on the near-white body.
     To redo some: `scripts/ios_solid_pictures.py --muscles --redo a,b`, look, `--install`, tests, `solid_page.py`.
     Moves not redrawn yet keep the old pictogram and show their muscle in the theme's colour too: the grey fill is cut out by
     `scripts/ios_pictogram_muscles.py` (free).
     Grey equipment is boxed out in `scripts/ios_pictogram_equipment.json`; a few thin muscle tails stay grey
     (`side-to-side-chins`, `svend-press`). Run the script again after any new pictogram.
     Review: Codex and Gemini were out on 26 Dec, so Opus (high) reviewed these commits twice; all findings fixed.
   - Keys: the OpenAI key was replaced on 25 Dec and works. The Gemini image key ("not valid") and OpenRouter (no credits)
     were still broken that evening.
2. Done 26 Dec: the Codex review owed on the older iPhone code. 14 findings in four parts: 12 fixed (export, import, plan
   names kept in history, one hold at a time, launch without the open workout, day change, late sheets, machine steps),
   2 were already right (a hold that ends while away gets the day it ended; quick entry on a held set ends the hold, on
   purpose). New column `session.plan_name`, migration `v3-session-plan-name` on the phone.
   **Then, only once all 873 pictures are in (owner's OK, 26 Dec): remove the server's OpenAI drawing.** The live app then
   uses only Claude. Nothing calls the endpoint today (checked web, Swift and Kotlin code).
   - Delete `POST /api/exercises/{id}/illustration`, `services/images.ensure` and their tests.
   - Move the rest of the drawing code out of the server for offline use on this Mac: `app/images/*` and
     `generate_and_store` go beside `scripts/generate_illustrations.py`, with their tests. `scripts/ios_thumbnails.py`
     uses `chroma`, unless it is already retired. No `openai` setting stays in `app/core/config.py`.
   - Keep every `illustration_*` column and field: the web still shows the saved pictures. No migration.
   - Regenerate `apps/web/openapi.json` and `lib/api-types.ts`. Update `.env.example`, docs 03, 06, 09, 16, the "Images"
     line in `CLAUDE.md`, a new row in the `docs/01` decision log, and OpenAI's row in `docs/legal/privacy.md`
     (the page on `mc/web-legal` too).
   - Checks: API tests, web types and build, `grep -ri openai apps/api/app` empty, Codex review. Commit locally only.
   - After it is live: `OPENAI_API_KEY` can go from the server's settings on Vercel. Ask the owner first.
3. Owner: two test iPhones, the app icon (a plain "T" now), the App Store record, the privacy page.
4. `scripts/perf.sh <udid>` on a real iPhone, then TestFlight with the owner's OK (`scripts/testflight.sh --yes`).
5. Merge to `main`. A push to `main` deploys web and api, so read the `tempo-ship` skill first. Migrations
   `0009_ai_calls` and `0010_ai_calls_machine` run on production before the push. Photo reads also need `ANTHROPIC_API_KEY` there.
6. Then phase 11 (sign-in and sync). It turns photo reads on, and needs a human security sign-off.

## Open risks
- Never tried against the live Claude API: the meal, scale and machine reads are tested with a stand-in client only.
- Never run on a real phone: launch time, haptics, camera and rest notifications are simulator-checked at best.
- Progress pictures are in the phone's own backup (so a new phone keeps them) but not in an export, and there is no way
  to share or save one out of the app yet.
- A sore shoulder takes 4 of the 5 moves out of a typical upper day. The owner chose to keep it that way for now.
- The speed test "Search stays under 4 ms" (`CatalogueTests.swift`) can fail while a build runs on the same Mac. It passes
  alone, so run the core tests on their own.
- `mc/api-billing-admin` has its own `0009` and `0010` on top of `0008`. Whichever branch merges second must renumber its
  migrations and point them at the first, or Alembic finds two heads and stops.
- The local `main` is stale and holds half-built web planning screens. Do not push it.

## Guardrails that apply
`guardrails.py list --dir .` before pushing. g94 (`< /dev/null` on `second_opinion.py`), g146 (Maestro repeat loops),
and never a bare `git stash` (shared with other worktrees). Simulator runs take a turn on the `sim:ios` queue.

---

# Handoff: nomnom joins Tempo (21 Dec 2026)

Branch `mc/combine-tempo-nomnom-app-589e84`, reset onto `origin/main` (35aa488) because the worktree started
on the older `feat/android-app`. Nothing committed or pushed (a push to main deploys; see tempo-ship skill).

## Done
- Plan: `docs/23-nomnom-merge.md`. Tempo is the main app; nomnom becomes its food module (owner, 21 Dec).
- D44 row in `docs/01-architecture.md`; F0 to F5 rows in `docs/plan.md`; index line in `docs/README.md`.
- Non-goal lines updated (food allowed only as D44's calorie module): `CLAUDE.md`, `CONTRIBUTING.md`,
  `docs/00-overview.md`, `docs/11-agent-workflow.md`.
- Codex reviewed the plan against both repos: 15 findings, all folded in (account matching by provider subject,
  nomnom stays live until Android has food, Plus migration, target safeguards, AI cap semantics, consent gate,
  deletion and Apple revoke, photos stay on phone, import id/day mapping, retries, bodyweight boundary,
  food tables as a 1.1 migration not in 1.0, D40 free boundary).

## Left, in order
1. Owner answers the 4 open decisions at the bottom of `docs/23` and checks nomnom's account and Plus counts.
2. On "go": commit the docs on this branch (Conventional Commit, `docs:`), merge path per the tempo-ship skill.
3. F0: food rows and rules into `docs/22` as contract v2, with fixtures for the builder checklist in `docs/23`.

## Notes
- nomnom source of truth: its `origin/main` (= worktree `nomnom-worktrees/mc-in-the-app-can-u-allow-showing-calorie-b-829f86`).
  nomnom's own main checkout is 36 commits behind and has another session's uncommitted edits; don't touch it.
- Tempo's live roadmap chat is on branch `mc/tempo-in-one-line-...-de587f`; its `docs/plan.md` differs from main in
  the phase 2 status rows only, so the F-rows appended here merge cleanly.
