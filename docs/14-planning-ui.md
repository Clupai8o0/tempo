# 14 — Planning UI (the web half of Phase 11N)

**Status:** design agreed 2026-08-07, not yet implemented.
**Depends on:** Phase 11N (API + MCP, live in production since 2026-08-07). No backend change.

## The gap

11N shipped prescriptions as 7 REST endpoints and 7 MCP tools, so a plan can be written and worked
through from a chat client today. Nothing in `apps/web` renders one. A user who plans in Claude
cannot see that plan in the app they train with, and a user who does not use Claude cannot plan at
all.

## Decisions

Three questions were settled before design; each closes off a different shape of the feature.

**1. The app authors plans, it does not only display them.** A full builder, not a read-only view of
something chat produced. This is the larger surface, and it is chosen deliberately: the app has to
stand on its own for someone who never connects a chat client, and the product is personal-first
before it is MCP-first.

**2. Planning lives under Log, not as a fifth tab.** `TabBar.tsx` carries an argument against a
fifth glyph ("four unlabelled glyphs would be a memory test") and Log already owns the training
surface. `/log` is where "what am I doing today" is asked, which is the question a plan answers.
This mirrors Home owning `/progress`.

**3. Completing a line prefills the load and leaves the reps empty.** See "The prefill rule" below.
This is the decision most likely to be undone by accident later, so it is written down with its
reasoning rather than left in the code.

## Routes

| Route                  | Rendering | Purpose                                             |
| ---------------------- | --------- | --------------------------------------------------- |
| `/log`                 | server    | gains an **Upcoming** section above Recent          |
| `/log/plan/new`        | client    | build a plan                                        |
| `/log/plan/[sessionId]`| client    | edit an existing plan                               |
| `/log/[sessionId]`     | client    | existing logger, renders prescribed lines when present |

`/log/plan/*` is a subpath of `/log`, so `TabBar`'s active-state logic needs no change.

## Listing upcoming plans needs no new endpoint

`GET /api/sessions` already accepts `from` and `to`. Upcoming is `from = now`. The service orders
`performed_at DESC` (`services/sessions.py:225`), so the list is reversed client-side to put the
soonest first — the list is bounded and small, so this is not worth an API parameter.

A future-dated session is deliberately **not** returned by `get_active_session` until its start time
passes (D36, `SCHEDULING_SKEW`). The Upcoming section and the Continue card therefore read from
different sources and cannot both claim the same session.

## Components

New, under `components/plan/`:

- **`PlanBuilder`** (client) — owns the draft, saves once via `plan_session`.
- **`PlanLineRow`** — one prescribed line: movement, set number, targets, notes, reorder, remove.
- **`TargetFields`** — reps min/max, weight, RPE, hold. Every field optional.
- **`UpcomingList`** / **`UpcomingCard`** — the `/log` section.
- **`PlanProgress`** — adherence from `session_progress`, with `next_up`.

Extended, not rebuilt:

- **`ExercisePicker`** is reused as-is for adding movements to a plan (already a Sheet with
  debounced catalog search).
- **`SetEntryPad`** gains a `prescription` prop that drives the prefill rule.
- **`ExerciseBlock`** renders prescribed lines as outlined rows above logged sets.

## The builder

Date and time, optional title and type, then lines. Adding a movement appends N lines via a
set-count stepper; each line's targets are individually optional, because "work up to something
heavy" is a real instruction the service accepts and inventing a number would be worse than
carrying none.

The draft is local and saved in **one** `plan_session` call. That matches the service, which
validates every line before writing any — so one bad line aborts the call instead of leaving half a
workout behind for the next read to autoflush.

Editing an existing plan is different: the session exists, so lines are changed with per-line
`PATCH`/`DELETE` and new lines go through `add_planned_sets`.

Reordering uses up/down controls rather than drag. `order_index` exists precisely so a superset
reads A1, B1, A2, B2, and that ordering is the thing a keyboard user most needs to be able to fix.
Drag-and-drop would make the one accessibility-critical control the least accessible one.

## Execution

An active session holding prescribed lines shows them as outlined "ghost" rows above its logged
sets. Tapping one opens `SetEntryPad`; saving calls `complete_planned_set` rather than `log_set`,
which is what links the result back to the line.

Off-plan work is untouched. "+ Add exercise" still calls `log_set`, and `session_progress` reports
it as `off_plan_count` rather than refusing it. A tool that blocks training because nobody wrote it
down first is worse than no plan at all.

A completed line displays what was **done** beside what was **asked** when the two differ. That
difference is the only honest content adherence has.

### The prefill rule

Prescribed `5 x 8-10 @ 60 kg` opens the pad with **weight prefilled at 60 and reps empty**, the
range shown as hint text.

The service refuses to infer results from targets, because a plan recording its own targets as
results makes adherence a number that agrees with the plan by construction. A UI that prefilled
everything would recreate exactly that, one layer up, while appearing to respect it. Splitting the
two fields keeps the guarantee where it matters: weight is what you actually set on the bar and
rarely deviates, so prefilling it costs nothing; reps are the variable the plan cannot know, so
they are always typed. **The number that varies is always the user's.**

## Also in scope

`app/(app)/dashboard/page.tsx:144` filters recent sessions with `performed_at >= weekFrom` and no
upper bound, so a session planned for later this week counts toward the "sessions this week" tile
and appears in the `DayStrip`. 11N flagged it and deliberately left it for this phase. It is a
client-side filter over `/api/sessions`; `analytics.frequency` is already correct.

## Out of scope

Templates and repeating programs, a month-calendar view, drag-and-drop reordering, and anything
coach/athlete-shared. Each is its own phase, and none is needed to write and execute a plan.

## Verification

The web app has no runtime test suite; `next build`, `eslint .` and `tsc --noEmit` are its only
gates (Phase 9). That is thin for a feature this stateful, so the loop is also driven manually
against a local API with a seeded plan: create a plan for tomorrow, confirm it appears under
Upcoming and **not** as the active session, confirm `analytics.volume` stays empty while it holds
only prescriptions, let its start time pass, complete a line and watch tonnage move by exactly that
set, then log something off-plan and confirm it counts as `off_plan_count` rather than failure.

The backend is untouched, so its 353 tests remain the parity evidence and the MCP↔REST contract
suite still guarantees a plan written in chat and a plan written in the app are the same object.

## Open question

Whether an in-app plan should be editable **while its session is active**. The API allows it
(`update_planned_set` corrects the plan and never rewrites the log), but mid-workout editing invites
moving the goalposts to make adherence look better. Deferred: the builder is reachable from the
session, so the capability exists without the UI encouraging it.
