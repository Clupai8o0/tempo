# Handoff: the iPhone app, with food from nomnom (25 Dec 2026)

Branch `mc/build-mobile-version-nomnom`, worktree `tempo-worktrees/mc-4e9751c9`. All local: nothing pushed, deployed,
migrated or uploaded.

## Done
- The whole iPhone app from the approved prototype: welcome, Home, live workout, library, plan, progress, You, 7 themes.
- Food in the first build (D45): typed calories, repeat meals, weigh-ins, daily number, trends. No account, no network.
- Photo, "describe it" and scale reads: built, in Debug builds only (`FOOD_AI`). Server half in `apps/api`, 60 reads a day.
- Defaults taken without the owner are in D45 (`docs/01-architecture.md`). They can overrule any of them.
- Checks on the last code (25 Dec): 193 core tests, 11 Maestro journeys, 422 API tests, `check-release.sh` (no network,
  camera or photo library in a Release build). `apps/ios/README.md` lists the commands.
- Outside reviews so far: Grok and Gemini over the whole app, then Gemini over the fixes. Finds are folded in.
- Claude wrote nearly all the code, because Codex, DeepSeek (paused) and Antigravity were out of quota on 24 Dec.

## Left, in order
1. Codex review, owed on the whole branch. Main login is back 27 Dec 11:00; `codex-plus` refuses the GPT-6 coding models
   (its plan seems to have changed). Review by folder with inline packets, not the whole 113,000-line diff in one go.
2. Owner: the two test iPhones, the app icon (a plain "T" now), the App Store record, the privacy page.
3. `scripts/perf.sh <udid>` on a real iPhone, then TestFlight with the owner's OK (`scripts/testflight.sh --yes`).
4. Merge to `main`. A push to `main` deploys web and api, so read the `tempo-ship` skill first. Migration
   `0009_ai_calls` runs on production before the push. Photo reads also need `ANTHROPIC_API_KEY` there.
5. Then phase 11 (sign-in and sync). It turns photo reads on, and needs a human security sign-off.

## Open risks
- Never tried against the live Claude API: the meal and scale reads are tested with a stand-in client only.
- Never run on a real phone: launch time, haptics, camera and rest notifications are simulator-checked at best.
- Catalogue names read clumsily on screen ("Barbell Bench Press - Medium Grip"). A display name per move would fix it.
- A sore shoulder takes 4 of the 5 moves out of a typical upper day. The rule is shared and fixture-tested, so changing
  it means new fixtures for every platform.
- `mc/api-billing-admin` has its own `0009` and `0010` on top of `0008`. Whichever branch merges second must renumber its
  migrations and point them at the first, or Alembic finds two heads and stops.
- The local `main` is stale and holds half-built web planning screens. Do not push it.

## Guardrails that apply
`guardrails.py list --dir .` before pushing. g94 (`< /dev/null` on `second_opinion.py`), g146 (Maestro repeat loops),
and never a bare `git stash` (shared with other worktrees).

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
