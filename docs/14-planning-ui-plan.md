# Planning UI Implementation Plan

> **For agentic workers:** implement task-by-task, in order. Steps use checkbox (`- [ ]`) syntax.
> The design and its reasoning are in [`14-planning-ui.md`](./14-planning-ui.md) — read it first.

**Goal:** Give the web app the planning surface Phase 11N shipped only as API and MCP: author a
plan, see it coming, and work through it during the session.

**Architecture:** Server components read (`lib/api.ts`), client components mutate
(`lib/client.ts`), exactly as Phases 7 and 8 do. The builder holds a local draft and saves in one
`plan_session` call; execution reuses `SetEntryPad` with a new `prescription` prop. No backend
change: `apps/web/lib/api-types.ts` already carries every planning schema, regenerated in 11N.

**Tech Stack:** Next 16 App Router, React 19, CSS Modules over `design/tokens.css`, `motion` only
where a primitive already exists.

## Progress (2026-08-07)

**Done:** Task 1 (`3d2a20a`), Task 2 (`003e617`), Task 3 (`21d32f4`), Tasks 4-6 (`88cf114`).
**Next:** Task 8, then 9, then 7 — the order below is written by dependency, but **Task 7 is
urgent**: `/log/plan/[sessionId]` does not exist and both the Upcoming rows and the builder's
post-save redirect already point at it.

Full state, gotchas and the three wrong assumptions: [`HANDOVER-planning-ui.md`](./HANDOVER-planning-ui.md).

## Testing reality (read before Task 1)

`apps/web` has no test runner. Its gates are:

```bash
pnpm --filter @tempo/web run typecheck   # tsc --noEmit
pnpm --filter @tempo/web run lint        # eslint .
pnpm --filter @tempo/web run build       # next build
```

Every task ends with those three plus a commit. Two additional gates carry the real risk:

- **Task 12** adds `scripts/verify-planning.mjs`, which drives the whole loop over HTTP against a
  local API and asserts the invariant a plan must never break: prescriptions move no numbers.
- Tasks that render mark an explicit **browser check** — the thing `tsc` cannot see.

This is thinner than the API's 353 tests. It is the repo's actual standard, not an excuse; adding a
component-test runner is a worthwhile separate phase and is deliberately not bundled here.

## File structure

| File                                                  | Responsibility                                  |
| ----------------------------------------------------- | ----------------------------------------------- |
| `lib/types.ts`                                         | +7 planning aliases over generated schemas      |
| `lib/api.ts`                                           | +3 server reads                                 |
| `lib/client.ts`                                        | +6 browser mutations                            |
| `components/plan/types.ts`                             | builder draft view model                        |
| `components/plan/PlanBuilder.tsx`                      | draft state, save, the only stateful piece      |
| `components/plan/PlanLineRow.tsx`                      | one prescribed line                             |
| `components/plan/TargetFields.tsx`                     | reps/weight/RPE/hold inputs                     |
| `components/plan/UpcomingList.tsx`                     | `/log` section                                  |
| `components/plan/PlanProgress.tsx`                     | adherence + `next_up`                           |
| `components/plan/PlannedLine.tsx`                      | ghost row inside `ExerciseBlock`                |
| `app/(app)/log/plan/new/page.tsx`                      | build route                                     |
| `app/(app)/log/plan/[sessionId]/page.tsx`              | edit route                                      |
| `app/(app)/log/page.tsx`                               | + Upcoming section                              |
| `app/(app)/dashboard/page.tsx:144`                     | upper-bound fix                                 |
| `components/log/SetEntryPad.tsx`                       | + `prescription` prop                           |
| `components/log/ExerciseBlock.tsx`                     | render ghost rows                               |
| `components/log/SessionLogger.tsx`                     | route completion through `complete_planned_set` |

---

### Task 1: The dashboard upper bound

Independent of everything else and fixes a live wrong number, so it goes first.

**Files:** Modify `app/(app)/dashboard/page.tsx:144`

- [ ] **Step 1: Read the current filter**

```bash
sed -n '138,150p' 'apps/web/app/(app)/dashboard/page.tsx'
```

- [ ] **Step 2: Add the upper bound**

The filter reads `performed_at >= weekFrom` with no ceiling, so a session planned for Thursday
counts as trained today. Bound it at now, because "sessions this week" means sessions that have
happened:

```ts
// Upper-bounded at `now`: a session planned for later this week has not been trained yet, and
// counting it here would credit work nobody has done. `analytics.frequency` applies the same
// rule server-side (D37); this filter is client-side over /api/sessions and had drifted from it.
const nowIso = new Date().toISOString();
const thisWeek = items.filter((s) => s.performed_at >= weekFrom && s.performed_at <= nowIso);
```

- [ ] **Step 3: Gates**

```bash
pnpm --filter @tempo/web run typecheck && pnpm --filter @tempo/web run lint
```

- [ ] **Step 4: Commit**

```bash
git add 'apps/web/app/(app)/dashboard/page.tsx'
git commit -m "fix(web): stop a planned session counting as trained this week"
```

---

### Task 2: Types and the client layer

No UI. Everything later depends on these names, so they land first and are never renamed.

**Files:** Modify `lib/types.ts`, `lib/api.ts`, `lib/client.ts`

- [ ] **Step 1: Add the type aliases**

Append to the contracts section of `lib/types.ts`:

```ts
/** Planning contracts (Phase 11N API, Phase 14 UI). */
export type PlannedSession = components["schemas"]["PlannedSessionOut"];
export type PlannedItem = components["schemas"]["PlannedItemOut"];
export type PlannedSet = components["schemas"]["PlannedSetOut"];
export type PlannedSetCreate = components["schemas"]["PlannedSetCreate"];
export type PlannedSetUpdate = components["schemas"]["PlannedSetUpdate"];
export type PlannedSessionCreate = components["schemas"]["PlannedSessionCreate"];
export type PlannedSetComplete = components["schemas"]["PlannedSetComplete"];
export type SessionProgress = components["schemas"]["SessionProgressOut"];
export type Adherence = components["schemas"]["AdherenceOut"];
```

- [ ] **Step 2: Add the server reads to `lib/api.ts`**

```ts
/**
 * Sessions dated ahead of now — the plans not yet trained.
 *
 * Reversed because the service orders `performed_at DESC` (services/sessions.py:225), which is
 * right for history and backwards for a schedule: the next workout belongs at the top.
 */
export async function listUpcomingSessions(limit = 10): Promise<Session[]> {
  const { items } = await listSessions({ from: new Date().toISOString(), limit });
  return [...items].reverse();
}

/** A plan with its lines and their completion state, or `null` if not found / not the user's. */
export const getPlannedSession = cache(async (sessionId: string): Promise<PlannedSession | null> => {
  const response = await apiFetch(`/api/sessions/${encodeURIComponent(sessionId)}/planned`);
  if (response.status === 404) return null;
  if (!response.ok) throw new ApiError(response.status, `GET planned → ${response.status}`);
  return (await response.json()) as PlannedSession;
});

/** Planned vs done for one session: adherence, per-exercise remainder, and what is next. */
export const getSessionProgress = cache(async (sessionId: string): Promise<SessionProgress | null> => {
  const response = await apiFetch(`/api/sessions/${encodeURIComponent(sessionId)}/progress`);
  if (response.status === 404) return null;
  if (!response.ok) throw new ApiError(response.status, `GET progress → ${response.status}`);
  return (await response.json()) as SessionProgress;
});
```

Import the new types at the top of the file alongside the existing ones.

- [ ] **Step 3: Add the browser mutations to `lib/client.ts`**

```ts
// ── Planning (Phase 11N API) ──────────────────────────────────────────────────────────────────

/** Create a future-dated session and its prescription in one transactional call. */
export async function planSession(payload: PlannedSessionCreate): Promise<PlannedSession> {
  return request<PlannedSession>("/api/sessions/planned", { method: "POST", body: payload });
}

/** Append lines to an existing plan. All or nothing: one bad line aborts the call. */
export async function addPlannedSets(
  sessionId: string,
  plannedSets: PlannedSetCreate[],
): Promise<PlannedSession> {
  return request<PlannedSession>(`/api/sessions/${encodeURIComponent(sessionId)}/planned`, {
    method: "POST",
    body: { planned_sets: plannedSets },
  });
}

export async function updatePlannedSet(
  plannedSetId: string,
  changes: PlannedSetUpdate,
): Promise<PlannedSet> {
  return request<PlannedSet>(`/api/planned-sets/${encodeURIComponent(plannedSetId)}`, {
    method: "PATCH",
    body: changes,
  });
}

export async function deletePlannedSet(plannedSetId: string): Promise<void> {
  await request<void>(`/api/planned-sets/${encodeURIComponent(plannedSetId)}`, { method: "DELETE" });
}

/**
 * Log a real set against a prescribed line. This is the single door from prescription to
 * training — it runs the same PR detection `logSet` does and links the result back to the line.
 */
export async function completePlannedSet(
  plannedSetId: string,
  payload: PlannedSetComplete,
): Promise<LoggedSet> {
  return request<LoggedSet>(`/api/planned-sets/${encodeURIComponent(plannedSetId)}/complete`, {
    method: "POST",
    body: payload,
  });
}
```

- [ ] **Step 4: Gates and commit**

```bash
pnpm --filter @tempo/web run typecheck && pnpm --filter @tempo/web run lint
git add apps/web/lib
git commit -m "feat(web): type and wire the planning endpoints"
```

---

### Task 3: Upcoming on /log

**Files:** Create `components/plan/UpcomingList.tsx` + `.module.css`; modify `app/(app)/log/page.tsx`

- [ ] **Step 1: Write `UpcomingList`**

A server component. It renders nothing when there are no plans, because an empty "Upcoming" heading
on a page that already has an empty state is noise:

```tsx
import Link from "next/link";
import { Card, LocalTime } from "@/components/ui";
import type { Session } from "@/lib/types";
import styles from "./UpcomingList.module.css";

/**
 * Plans not yet trained. Deliberately separate from the Continue card: a future-dated session is
 * not "in progress" and `get_active_session` will not return it until its start passes (D36), so
 * the two sections read different sources and cannot both claim the same workout.
 */
export function UpcomingList({ sessions }: { sessions: Session[] }) {
  if (sessions.length === 0) return null;
  return (
    <section className={styles.section} aria-labelledby="upcoming-heading">
      <h2 id="upcoming-heading" className="eyebrow">
        Upcoming
      </h2>
      <ul className={styles.list}>
        {sessions.map((session) => (
          <li key={session.id}>
            <Link href={`/log/plan/${session.id}`} className={styles.link}>
              <Card interactive padded className={styles.card}>
                <span className={styles.when}>
                  <LocalTime iso={session.performed_at} format="date" />
                </span>
                <span className={styles.title}>{session.title ?? "Planned workout"}</span>
              </Card>
            </Link>
          </li>
        ))}
      </ul>
    </section>
  );
}
```

- [ ] **Step 2: Wire it into `/log`**

Add `listUpcomingSessions` to the existing `Promise.all`, and exclude future sessions from `recent`
so one workout never appears in both lists:

```ts
const [{ items }, { session: active }, upcoming] = await Promise.all([
  listSessions(20),
  getActiveSession(),
  listUpcomingSessions(),
]);
const upcomingIds = new Set(upcoming.map((s) => s.id));
const recent = items.filter((s) => s.id !== active?.id && !upcomingIds.has(s.id));
```

Render `<UpcomingList sessions={upcoming} />` between the active area and Recent, and add a
"Plan a workout" link to `/log/plan/new`.

- [ ] **Step 3: Browser check**

Start the API and web, sign in, and confirm: with no plans the section is absent; with a plan
dated tomorrow it appears under Upcoming and **not** under Recent, and the Continue card does not
claim it.

- [ ] **Step 4: Gates and commit**

```bash
pnpm --filter @tempo/web run typecheck && pnpm --filter @tempo/web run lint && pnpm --filter @tempo/web run build
git add apps/web/components/plan 'apps/web/app/(app)/log/page.tsx'
git commit -m "feat(web): show upcoming plans on the log home"
```

---

### Task 4: The builder draft model

**Files:** Create `components/plan/types.ts`

- [ ] **Step 1: Define the draft**

The draft is not `PlannedSetCreate[]`. It groups by exercise so the UI can render "Back squat, 5
sets" rather than five identical rows, and it carries a client id so React keys survive reordering:

```ts
import type { Exercise } from "@/lib/types";

/** One prescribed set while it is still a draft (no server id yet). */
export interface DraftLine {
  clientId: string;
  targetRepsMin: number | null;
  targetRepsMax: number | null;
  targetWeightKg: number | null;
  targetRpe: number | null;
  targetHoldSeconds: number | null;
  notes: string | null;
}

/** One movement in the draft, with its lines in prescribed order. */
export interface DraftBlock {
  clientId: string;
  exercise: Exercise;
  lines: DraftLine[];
}

export function emptyLine(clientId: string): DraftLine {
  return {
    clientId,
    targetRepsMin: null,
    targetRepsMax: null,
    targetWeightKg: null,
    targetRpe: null,
    targetHoldSeconds: null,
    notes: null,
  };
}
```

- [ ] **Step 2: Write the flattener**

`order_index` comes from position across the whole session, not within a block, which is what lets
a superset read A1, B1, A2, B2. `set_number` counts within its own exercise:

```ts
import type { PlannedSetCreate } from "@/lib/types";

/**
 * Flatten blocks into the wire format. `order_index` is the session-wide position and
 * `set_number` is the index within that movement — they are different questions, which is why
 * the API carries both (`set_number` cannot order a superset).
 */
export function toPlannedSets(blocks: DraftBlock[]): PlannedSetCreate[] {
  const out: PlannedSetCreate[] = [];
  let order = 0;
  for (const block of blocks) {
    block.lines.forEach((line, index) => {
      out.push({
        exercise_id: block.exercise.id,
        set_number: index + 1,
        order_index: order++,
        target_reps_min: line.targetRepsMin,
        target_reps_max: line.targetRepsMax,
        target_weight_kg: line.targetWeightKg,
        target_rpe: line.targetRpe,
        target_hold_seconds: line.targetHoldSeconds,
        notes: line.notes,
      });
    });
  }
  return out;
}
```

- [ ] **Step 3: Gates and commit**

```bash
pnpm --filter @tempo/web run typecheck && pnpm --filter @tempo/web run lint
git add apps/web/components/plan/types.ts
git commit -m "feat(web): plan draft view model"
```

---

### Task 5: TargetFields and PlanLineRow

**Files:** Create `components/plan/TargetFields.tsx`, `PlanLineRow.tsx` (+ `.module.css` each)

- [ ] **Step 1: `TargetFields`**

Every target is optional, so every field starts empty and `null` means "not prescribed" rather than
zero. Reuse `NumberField` (now unit-in-label, so `kg` no longer collides with a wide value):

```tsx
"use client";

import { NumberField } from "@/components/log/NumberField";
import type { DraftLine } from "./types";
import styles from "./TargetFields.module.css";

/**
 * A line may carry no target at all: "bench press, three sets, work up to something heavy" is a
 * real instruction, and inventing a number would be worse than carrying none. Only a
 * self-contradicting target is refused, and the service refuses it too.
 */
export function TargetFields({
  line,
  unitPref,
  onChange,
}: {
  line: DraftLine;
  unitPref: string;
  onChange: (changes: Partial<DraftLine>) => void;
}) {
  return (
    <div className={styles.grid}>
      <NumberField
        label="Reps from"
        value={line.targetRepsMin}
        onChange={(v) => onChange({ targetRepsMin: v })}
      />
      <NumberField
        label="to"
        value={line.targetRepsMax}
        onChange={(v) => onChange({ targetRepsMax: v })}
      />
      <NumberField
        label="Weight"
        unit={unitPref}
        decimal
        step={2.5}
        value={line.targetWeightKg}
        onChange={(v) => onChange({ targetWeightKg: v })}
      />
      <NumberField
        label="RPE"
        decimal
        step={0.5}
        min={1}
        max={10}
        value={line.targetRpe}
        onChange={(v) => onChange({ targetRpe: v })}
      />
    </div>
  );
}
```

- [ ] **Step 2: `PlanLineRow`**

Renders one line with its set number and a remove control. Validate the one thing the service
refuses, so the user learns it here rather than from a 422 after saving:

```tsx
const repsInverted =
  line.targetRepsMin != null && line.targetRepsMax != null && line.targetRepsMax < line.targetRepsMin;
```

Show that as inline text on the row (`Reps range counts down`) and let Task 6 block the save.

- [ ] **Step 3: Gates and commit**

```bash
pnpm --filter @tempo/web run typecheck && pnpm --filter @tempo/web run lint
git add apps/web/components/plan
git commit -m "feat(web): prescribed-line editor"
```

---

### Task 6: PlanBuilder and the /log/plan/new route

**Files:** Create `components/plan/PlanBuilder.tsx` + `.module.css`, `app/(app)/log/plan/new/page.tsx`

- [ ] **Step 1: The route**

Server component: read the unit preference, render the client builder.

- [ ] **Step 2: The builder**

Owns `blocks`, the date, title and type. `ExercisePicker` is reused unchanged for adding a
movement; adding appends a block with a set-count stepper (default 3).

- [ ] **Step 3: Save**

One call, because the service validates every line before writing any:

```ts
const plan = await planSession({
  performed_at: performedAt,
  title: title || null,
  type: type || null,
  planned_sets: toPlannedSets(blocks),
  client_key: clientKey, // stable per mount: a retry must not write the workout twice
});
router.push(`/log/plan/${plan.session_id}`);
```

Block the save while any line has an inverted rep range, and surface a failed call as an inline
error rather than a toast that disappears before it is read.

- [ ] **Step 4: Browser check**

Build a 3-movement plan for tomorrow, save, confirm it lands under Upcoming on `/log`, and confirm
double-clicking Save produces **one** session (the `client_key` guard).

- [ ] **Step 5: Gates and commit**

```bash
pnpm --filter @tempo/web run typecheck && pnpm --filter @tempo/web run lint && pnpm --filter @tempo/web run build
git add apps/web/components/plan 'apps/web/app/(app)/log/plan'
git commit -m "feat(web): plan builder"
```

---

### Task 7: The edit route

**Files:** Create `app/(app)/log/plan/[sessionId]/page.tsx`, `loading.tsx`, `not-found.tsx`

- [ ] **Step 1: The route**

Server component reading `getPlannedSession(sessionId)`; `notFound()` when null so a plan belonging
to someone else is indistinguishable from one that never existed.

- [ ] **Step 2: Editing**

The session exists, so lines change individually: `updatePlannedSet` on edit, `deletePlannedSet` on
remove, `addPlannedSets` for new ones. This is the one place the builder's single-call model does
not apply, and the difference is deliberate.

- [ ] **Step 3: Start it now**

A plan whose time has passed is just the active session, so link through to `/log/[sessionId]`
rather than duplicating the logger.

- [ ] **Step 4: Gates, browser check, commit**

```bash
pnpm --filter @tempo/web run typecheck && pnpm --filter @tempo/web run lint && pnpm --filter @tempo/web run build
git add 'apps/web/app/(app)/log/plan'
git commit -m "feat(web): edit an existing plan"
```

---

### Task 8: The prefill rule in SetEntryPad

**Files:** Modify `components/log/SetEntryPad.tsx`

- [ ] **Step 1: Add the prop**

```ts
export interface Prescription {
  targetRepsMin: number | null;
  targetRepsMax: number | null;
  targetWeightKg: number | null;
  targetHoldSeconds: number | null;
}
```

- [ ] **Step 2: Seed the draft**

```ts
// Load is prefilled; reps never are. The service refuses to infer results from targets, because a
// plan recording its own targets as results makes adherence agree with itself by construction.
// Prefilling everything here would recreate exactly that one layer up, while appearing to respect
// it. Weight is what you actually set on the bar and rarely deviates, so it costs nothing; reps
// are the variable the plan cannot know, so they stay the user's.
const seeded: SetDraft = {
  weightKg: prescription?.targetWeightKg ?? null,
  reps: null,
  holdSeconds: null,
  rpe: null,
};
```

- [ ] **Step 3: Show the range as a hint**

Render `8-10` as placeholder/hint text on the reps field, never as a value.

- [ ] **Step 4: Gates and commit**

```bash
pnpm --filter @tempo/web run typecheck && pnpm --filter @tempo/web run lint
git add apps/web/components/log/SetEntryPad.tsx
git commit -m "feat(web): seed the entry pad from a prescription, load only"
```

---

### Task 9: Ghost rows and completion

**Files:** Create `components/plan/PlannedLine.tsx`; modify `components/log/ExerciseBlock.tsx`,
`SessionLogger.tsx`

- [ ] **Step 1: `PlannedLine`**

An outlined row showing the prescription. Once completed, it shows what was **done** beside what was
**asked** when they differ — that difference is the only honest content adherence has.

- [ ] **Step 2: Route completion through the right call**

In `SessionLogger`, a set saved against a prescribed line calls `completePlannedSet`, not `logSet`.
Everything else is unchanged, including the offline queue, which keys on the optimistic row's client
id either way.

- [ ] **Step 3: Off-plan stays unblocked**

Confirm "+ Add exercise" still calls `logSet`. Nothing gates it, by design.

- [ ] **Step 4: Browser check**

With an active planned session: ghost rows render, tapping one prefills load and not reps,
completing it marks the line done, and deleting that set reopens the line.

- [ ] **Step 5: Gates and commit**

```bash
pnpm --filter @tempo/web run typecheck && pnpm --filter @tempo/web run lint && pnpm --filter @tempo/web run build
git add apps/web/components
git commit -m "feat(web): work through a plan inside the session logger"
```

---

### Task 10: PlanProgress

**Files:** Create `components/plan/PlanProgress.tsx` + `.module.css`

- [ ] **Step 1: Render adherence**

`percent` is `null` when nothing was prescribed — render "no plan" rather than 0%, because both 0%
and 100% would be claims about a plan that never existed.

- [ ] **Step 2: `next_up`**

Surface it as "next: Back squat, set 3".

- [ ] **Step 3: `off_plan_count`**

Show it neutrally ("2 extra sets"), never as a failure.

- [ ] **Step 4: Gates and commit**

```bash
pnpm --filter @tempo/web run typecheck && pnpm --filter @tempo/web run lint
git add apps/web/components/plan
git commit -m "feat(web): adherence and what is next"
```

---

### Task 11: Empty, loading and error states

**Files:** `loading.tsx` for both plan routes; `EmptyState` usage in the builder

The Phase 9 rubric requires every surface to have all four. A builder with no movements yet, a plan
route that is loading, and a failed save each need a real state.

- [ ] **Step 1..3:** add them, gate, commit.

---

### Task 12: End-to-end verification

**Files:** Create `apps/web/scripts/verify-planning.mjs`

- [ ] **Step 1: Write the script**

Drive the loop over HTTP against a local API and assert the invariant. This is the one thing worth
automating, because it is the property the whole feature is built to protect:

1. plan 5 sets at 300 kg for a future date
2. assert `/api/analytics/volume` is `[]` and `/api/prs` is empty
3. assert `/api/sessions/active` does **not** return it
4. complete one line at 100 kg x 5
5. assert tonnage is exactly 500 kg, not 7500

- [ ] **Step 2: Run it**

```bash
node apps/web/scripts/verify-planning.mjs
```

Expected: every assertion passes, and the script exits 0.

- [ ] **Step 3: Full gates and commit**

```bash
TEST_DATABASE_URL=postgresql://clupa@localhost:5432/postgres pnpm exec turbo run build lint typecheck test
git add apps/web/scripts/verify-planning.mjs
git commit -m "test(web): prove a plan moves no numbers until it is trained"
```

---

### Task 13: Documentation

- [ ] Update `docs/STATUS.md` with a Phase 14 entry: what shipped, DoD evidence, decisions.
- [ ] Update `docs/07-frontend-nextjs.md` with the new routes.
- [ ] Note in `docs/14-planning-ui.md` that the open question (editing a plan mid-session) remains
      deferred, or record the decision if it was made during implementation.

**Before pushing:** a push to `main` deploys both apps (`.claude/skills/tempo-ship`). This phase has
no migration, so pushing is safe — but it ships. Deploy deliberately.
