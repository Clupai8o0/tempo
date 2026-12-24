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
