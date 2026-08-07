# HANDOVER: planning UI (docs/14), roughly half built

**Status: 6 commits on `main`, committed locally, NOT pushed.** Working tree is clean.

⚠️ **A push to `main` deploys both apps.** These commits are safe to ship (no migration, no backend
change), but pushing is a deploy decision, not a sync. See `.claude/skills/tempo-ship`.

Design and reasoning: [`14-planning-ui.md`](./14-planning-ui.md).
Task breakdown: [`14-planning-ui-plan.md`](./14-planning-ui-plan.md).
This file is the short version plus what you cannot read off the diff.

---

## 0. Where things stand

| SHA       | What                                                                  |
| --------- | --------------------------------------------------------------------- |
| `355e04d` | the `kg` overlap fix, plus `docs/14` (the design)                     |
| `437243c` | `docs/14-planning-ui-plan.md` (the task breakdown)                    |
| `3d2a20a` | dashboard: a planned session no longer counts as trained this week    |
| `003e617` | types, 3 server reads, 6 browser mutations                            |
| `21d32f4` | Upcoming section on `/log`                                            |
| `88cf114` | the plan builder and `/log/plan/new`                                  |

**Working today:** a plan written in Claude over MCP appears under Upcoming on `/log`, and you can
author one from scratch in the app and save it.

**Every gate is static.** `tsc --noEmit`, `eslint .` and `next build` are clean on all six commits.
**Nothing has been opened in a browser.** The builder in particular has real interaction surface
(reordering, add/remove line, the Reps/Hold toggle, the save path) that has never been watched run.
Treat "it compiles" as exactly that.

---

## 1. Getting it running

Local Postgres 16 runs as role `clupa`; there is no `postgres` role on this machine.

```bash
# API on :8000
cd apps/api && uv run uvicorn app.main:app --host 127.0.0.1 --port 8000

# web on :3000  (from the repo root)
pnpm --filter @tempo/web dev
```

Do **not** run `next build` while `next dev` is running: they share `.next` and the build kills the
dev server. This happened once already.

The authed surfaces need a signed-in session. `tempo_dev` is seeded (873 exercises, a user, some
sessions) and at migration head `0008`.

---

## 2. What is left

Tasks 7 to 13 in the plan doc. In dependency order:

1. **Task 8 — the prefill rule in `SetEntryPad`.** Add a `prescription` prop. Seed `weightKg` from
   `target_weight_kg`; leave `reps` **null** and show the range as hint text. Do this before Task 9,
   which needs it.
2. **Task 9 — execution.** `PlannedLine` ghost rows inside `ExerciseBlock`; a set logged against a
   line calls `completePlannedSet`, not `logSet`. Off-plan logging must stay untouched.
3. **Task 7 — the edit route** `/log/plan/[sessionId]`. The CTA and Upcoming both already link here,
   so **this is currently a 404** (see §5).
4. **Task 10 — `PlanProgress`.** Adherence, `next_up`, `off_plan_count`.
5. **Task 11 — loading/error states** for the plan routes.
6. **Task 12 — `scripts/verify-planning.mjs`**, the end-to-end assertion that a plan moves no
   numbers until it is trained.
7. **Task 13 — STATUS entry** and `docs/07` route table.

---

## 3. Three assumptions that were wrong

Recorded because each cost a cycle and none is obvious from reading the code:

- **`ExerciseOut` has no `measurement` field.** Hold-versus-reps cannot be inferred from an
  exercise. It is a per-movement toggle on `DraftBlock.holdMode`, mirroring the Reps/Hold buttons
  `SetEntryPad` already shows. Do not reintroduce inference.
- **`--radius-pill` and `--text-subtle` are not tokens.** The real names are `--radius-full` and
  there is no lighter neutral than `--text-muted`. A `var(--missing, var(--fallback))` reference
  compiles and renders fine, so this class of mistake is invisible until someone defines the token
  later and the design shifts. Check `design/tokens.css`.
- **React 19's purity rule rejects `crypto.randomUUID()`, `Date.now()` and `Math.random()` in a
  render path**, including inside `useMemo`. Mint ids in event handlers. `PlanBuilder` holds its
  `client_key` in a ref filled on first save, which is also what makes a double-click return the
  session already written rather than writing the workout twice.

---

## 4. The load-bearing ideas

- **A prescription is never training.** Planned rows live in their own table that no analytics or PR
  query joins, so the invariant holds by construction. The UI must not undo that.
- **The prefill rule is the place it could be undone.** Prescribed `5 x 8-10 @ 60 kg` opens the pad
  with weight prefilled and reps **empty**. The service refuses to infer results from targets,
  because a plan recording its own targets as results makes adherence agree with itself; prefilling
  both here would recreate exactly that one layer up while appearing to respect it. Weight is what
  you set on the bar and rarely deviates; reps are the variable the plan cannot know.
- **`order_index` is session-wide, `set_number` is per-movement.** They are different questions:
  `set_number` cannot order a superset, since A1, B1, A2, B2 are all "set 1" or "set 2" of their own
  exercise. `toPlannedSets` in `components/plan/types.ts` is the only place this is encoded.
- **The builder saves in one call; the editor will not.** `plan_session` validates every line before
  writing any, so one bad line aborts cleanly. An existing plan has server ids, so editing is
  per-line `PATCH`/`DELETE` plus `addPlannedSets`. That asymmetry is deliberate.
- **Upcoming and the Continue card read different sources and must stay that way.** A future-dated
  session is not "in progress"; `get_active_session` refuses to return it until its start passes
  (D36). `/log` also filters future sessions out of Recent, or a plan reads as training already done.

---

## 5. Open items

1. **`/log/plan/[sessionId]` does not exist yet, and two things link to it.** `UpcomingList` rows and
   the builder's post-save `router.push` both target it, so saving a plan currently lands on a 404.
   This is the single most important thing to fix next, and it is why these commits, while
   individually green, are **not a good place to stop and deploy**. Either build Task 7 or point
   both at `/log/[sessionId]` before pushing.
2. **Nothing is browser-verified.** See §0.
3. **Pre-existing prettier drift** in `components/log/`: `ExerciseBlock`, `PrCelebration`,
   `RestTimer`, `SyncStatus`. Confirmed via `git stash` to predate this work, so it was left alone
   rather than padding the diff. `ExerciseBlock` gets touched in Task 9, so it can be tidied there.
4. **The em-dash question is still open.** Repo voice uses them heavily; the recorded preference is
   against. New prose in this phase avoids them, which leaves it inconsistent with its neighbours.
5. **Editing a plan mid-session** is deferred, not decided. The API allows it, but it invites moving
   the goalposts to make adherence look better. See the open question in `docs/14`.

---

## 6. Reference

- **Design:** `docs/14-planning-ui.md`
- **Tasks:** `docs/14-planning-ui-plan.md`
- **API and MCP:** `docs/03` surface table, `docs/04` planning family, `docs/HANDOVER-planned-sets.md`
- **What a connected model is told:** `apps/api/app/mcp/guide.py`, "Planning a workout"
- **Shipping rules:** `.claude/skills/tempo-ship` (a push is a deploy; migrate before pushing)
