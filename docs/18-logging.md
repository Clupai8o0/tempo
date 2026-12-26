# 18. Faster logging and rewards (Android)

Owner's list, 28 Nov 2026. This file is the contract the builders work to. All logic lives in
`app/src/main/java/com/clupai/tempo/domain/` as pure functions with unit tests; screens only call them.
The app is still local-only, so new fields go on the local `AppState` with defaults (old saved state
must still load). When sync lands, map these fields too.

## What already exists

| Owner asked for | Before this work |
|---|---|
| Prefill | Plan weight, else best weight, else catalogue base. Never last session. Sets 2+ don't follow set 1 |
| One-tap confirm | Yes |
| Steppers | Fixed 2.5 kg and 1 rep (5 s holds) |
| Rest timer | Starts on confirm, always 60 s, beep + haptic + toast in the foreground only |
| PRs | Heavier weight only, toast + haptic. Bodyweight, reps and holds never count |
| Summary | Volume, time, sets, reps, PR count, week goal, next-time hint. No PR list, no comparison |
| Streak | None (weeks trained only) |

## 1. Smart prefill

`blockSetsFor` keeps its signature and builds each set from, in order:

1. **Plan:** `PlanItem.w` and `PlanItem.reps` when not null.
2. **Last session:** the most recent non-quiet `Session` with `lifts[id]`; set `i` copies that session's
   set `i`, or its last set when it had fewer.
3. **Default:** best weight, else catalogue base (today's rule); reps from the catalogue.

Weight and reps fall back independently. The quiet-day 90% rule and `nextBump` apply on top of whichever
source gave the weight, as they do now.

**Same as last set:** `WorkoutSet.edited: Boolean = false` turns true when the person changes that
set's weight or reps (stepper, typing, quick entry). When an open set's weight or reps change, or an
edited set is completed, every later open set in the same block with `edited == false` copies its weight
and reps. Ticking an untouched prefill copies nothing, so last session's set 2, 3 ... survive (review fix).
A set appended to a block (by quick entry) copies the block's last set.

Plan items made by seeding or "add exercise" leave `w` and `reps` empty, so they only count as a plan
source once the person sets them in the plan editor (review fix: frozen seed values hid last session).

**Steppers:** weight step per exercise. `Profile.weightSteps: Map<String, Double>` holds overrides.
Defaults by `Exercise.equip`: Barbell 2.5, Dumbbell 2, Kettlebell 4, Cable 2.5, Machine 5, anything
else 2.5. Choices offered in the UI: 0.5, 1, 1.25, 2, 2.5, 4, 5, 10. `adjustWorkoutValue` uses it.
Typed weights round to the nearest 0.25 (was 0.5). Reps step stays 1 (5 s for holds).

**Sliding (iPhone, D47):** every slide has a tap that does the same.

| Slide | What it does | Without sliding |
|---|---|---|
| The bar at the bottom | Logs the next set, or starts a hold. Counts past 60% of the way, or for a firm flick | The set's check |
| Dials: tap a set's number to open | One stop is one step of that move. Reps have wide stops, weights reach far | Tap the big number to type; plus and minus on the row |
| Along a number on the row | One step per 14 points | Plus and minus, or hold them |
| Along the rest clock | 5 seconds per 12 points, up to 10 minutes left. All the way left skips | +15s and Skip |
| Along "How hard was that?" | Picks the effort | Tap a bar |

**Machine weights (iPhone, D49):** an exercise can carry the weights its machine really has (`move_pref.machine`),
read off a photo or filled in by hand. Then the dial and plus and minus stop on those weights only, the next step up
is the machine's next weight, and sets still to do start on one of them. A weight typed during the workout always
wins; one fixed in a plan moves to the nearest the machine has. An easier day takes about 10% off and never rounds back to the harder side. With no machine set, the step rules above apply.

"Finish" takes the bar's place once every set is in. Before that it is at the end of the list.

## 2. Shorthand quick entry

`parseShorthand(text: String, weighted: Boolean, hold: Boolean): ShorthandResult` in `Shorthand.kt`.
`ShorthandResult` is `Ok(sets: List<LiftSet>)` or `Error(message: String)`. Bodyweight sets have `w = 0.0`.

| Input | Meaning |
|---|---|
| `22.5 8-8-7` | 3 sets at 22.5 kg: 8, 8, 7 reps (`-`, `,` or `/` between reps) |
| `70x3` | 1 set, 70 kg x 3 |
| `70x5x3` | 3 sets of 5 at 70 kg (weight x reps x sets) |
| `60 3x5` | 3 sets of 5 at 60 kg (sets x reps after a weight) |
| `bw 6-5-5`, `bw 3x10`, `bwx8` | bodyweight sets |
| `3x10` on a move without load | 3 sets of 10 (on a loaded lift it is 3 kg x 10) |
| `6-5-5` | reps only: allowed when `weighted == false`, else an error asking for a weight |

- Case-insensitive; `x`, `X`, `×` and `*` all mean "x"; extra spaces are fine; `kg` after a weight is fine.
- A weight may use a decimal comma (`22,5 8-8-7`, `22,5x8`).
- Several groups join with `;` or a new line: `60 3x5; 70x3`.
- Limits: weight 0 to 500, reps 1 to 100 (hold seconds 1 to 300 when `hold`), at most 20 sets.
  Anything outside gives an `Error` in plain words ("Reps go up to 100.").
- `shorthandPreview(sets: List<LiftSet>, weighted: Boolean, hold: Boolean): String`, for example
  `3 sets: 22.5 kg x 8, 8, 7`, `1 set: 70 kg x 3`, `3 sets: 6, 5, 5 reps`, `2 sets: 45 s, 40 s`.

Saving: `logSets(state, bi, sets: List<LiftSet>, today): WorkoutResult` in `Workout.kt` fills the block's
open sets in order (appending sets when it runs out), marks each `edited`, and completes each through
`completeSet`. It merges `newPrs` and milestones, and returns one rest time and next set for the last one.

## 3. Auto rest timer

`restSeconds(p: Profile, e: Exercise): Int`. Override in `Profile.restSecs: Map<String, Int>` (30 to 300,
step 15 in the UI). Defaults: hold 45; Bodyweight or Kettlebell 60; Barbell with catalogue reps 6 or
fewer 150; Barbell 120; Dumbbell, Cable, Machine 90; anything else 90. `completeSet` returns it in place
of the fixed 60.

UI: when rest ends, beep (if on), haptic, scroll to the next open set and pulse it.

Background (`RestAlerts.kt`): when the app stops during rest, a silent countdown notification shows the
time left, and an alarm posts "Rest done" with sound and vibration. `setWindow` was dropped: Android 12+
stretches its window to at least 10 minutes. The alarm is exact when the person allows "Alarms and
reminders" (`SCHEDULE_EXACT_ALARM`, asked from You > "Rest alerts on time"), else `setAndAllowWhileIdle`,
which can ring a minute or two late. `USE_EXACT_ALARM` is not used (Play allows it only for alarm apps).
Everything is cancelled when the app comes back to the front. Notification permission is asked the first
time rest starts on Android 13+.

## 4. Rewards

### PR rules (`Prs.kt`)

`enum class PrKind { WEIGHT, E1RM, REPS_AT_WEIGHT, REPS, HOLD }`, listed in headline order.

- `e1rm(w, r)`: Epley, `w * (1 + r / 30.0)`; `w` when `r == 1`; null when `r > 12`.
- `LiftRecords` is built from earlier sets of one exercise: heaviest weight, best e1RM, most reps at
  each weight, most reps with no load, longest hold. `liftRecords(sets: List<LiftSet>)`.
- `judgeSet(records: LiftRecords, e: Exercise, set: LiftSet): List<PrKind>`, headline first:
  - No earlier sets for the exercise: none. The first log is a baseline, not a PR (as today).
  - Hold exercise: `HOLD` when longer than ever.
  - Assisted exercise (`Exercise.assisted == true`, weight = assistance kg): `REPS` only, when the reps
    beat the most reps ever done with this much assistance or less. More assistance is never a PR.
    A level below anything tried before is a baseline. Copy: `8 reps with 20 kg help, your most`.
    Assisted moves add no volume, and a quiet day gives more help, not less.
  - No load (`e.base <= 0` or `w == 0`): `REPS` when more than ever.
  - Loaded: `WEIGHT` when heavier than ever. Otherwise `E1RM` when the e1RM beats the best by more than
    0.01 (never when no earlier set had an e1RM), and `REPS_AT_WEIGHT` when the reps beat the most ever
    done at this weight or heavier. The first 0 kg set of a loaded lift is a baseline.
- Records come from non-quiet history plus this workout's earlier done sets, in tick order. Quiet
  sessions never set or count toward records (as today).
- One rule everywhere: `completeSet`, `reapplyDoneSetsQuiet`, `recheckLiftPrs` and `finishWorkout`.
- `bests` stays "heaviest weight" for loaded, unassisted lifts, since prefill and charts read it.
- `WorkoutSet.prKind: String? = null` keeps the headline kind. `PersonalRecord` gains `kind: PrKind`.
- Catalogue gains two assisted moves: `apullup` "Assisted pull-up" (Back, Machine, base 30, reps 8)
  and `adip` "Assisted dip" (Arms, Machine, base 20, reps 8), both `assisted = true`.

Toast copy (title "New best: <exercise>"): WEIGHT `62.5 kg, your heaviest`; E1RM `Estimated max 75 kg`;
REPS_AT_WEIGHT `8 reps at 60 kg, your most`; REPS `12 reps, your most`; HOLD `60 s, your longest`.
Celebration: haptic plus a short burst on the set's tick (skipped when calm mode is on).

### Summary

- `Summary.prList: List<SummaryPr>` with exercise id, kind and the toast copy.
- `Workout.plan: String? = null` and `Session.plan: String? = null` hold the plan name the workout
  started from.
- `Summary.vsLast: SessionCompare?`: the most recent earlier session with the same `plan`; when there is
  none, the most recent one sharing at least half its exercises. Holds that session's date and plan name
  and the volume, sets and reps differences. Copy: `vs last Full body, 12 Nov: +240 kg, +2 sets`.

### Never miss twice (`Streak.kt`)

`consistencyStreak(p: Profile, today: LocalDate): Streak` with `count`, `missedLast`, `keepBy: LocalDate?`.

- Planned days come from `p.week` (ISO weekday keys with a plan). With none, they are spread by
  `weekGoal`: 1 Mon; 2 Mon, Thu; 3 Mon, Wed, Fri; 4 Mon, Tue, Thu, Fri; 5 Mon to Fri; 6 Mon to Sat; 7 all.
- Each planned day opens a slot that lasts until the day before the next planned day. A slot is **kept**
  when any session falls inside it, **missed** when it closed with none, and **open** while it includes today.
- Slots start at the first session ever. Slots that overlap an active or past break
  (`p.brk.until`, from the day after the last session before it) neither count nor break.
- `count` is the number of kept slots since the last time two slots in a row were missed.
  A single miss does not reset it. `missedLast` is true when the newest closed slot was missed;
  `keepBy` is then the last day of the open slot.
- Copy: `5 in a row` with `Never miss twice.`; after a miss, `Missed one. Train by Thu to keep your 5.`

### Voice entry

The mic in quick entry runs Android's speech recognizer and `voiceToShorthand` (`Voice.kt`) turns the text
into shorthand for the same parser: number words ("twenty two", "one hundred and twenty"), "point" and
"and a half", plate fractions said digit by digit ("22 point 7 5" is 22.75), "N sets of M", "by"/"times".

## Who builds what

| Piece | Files | Builder | Check |
|---|---|---|---|
| A | `Shorthand.kt`, `Streak.kt` + tests | `cursor:composer-2.5` | unit tests |
| B | `Prs.kt`, prefill, steps, rest, model fields, `logSets`, catalogue + tests | `codex:gpt-6.1-sol` | unit tests |
| C | Quick-entry sheet, exercise settings sheet, rest alert, PR burst, summary, streak card | Opus | device screenshots |

Reviews: Codex plus Grok on every piece; Opus at high effort on B since Sol wrote it.
