# 19. RPE and fast set input (Android)

Owner's ask, 4 Dec 2026: add RPE (how hard a set felt), and make set input fast, flexible and fun:
different input types per value (RPE as a rating, weight and reps by sliding), every interaction instant.
Builds on `docs/18`. Same rules: logic is pure Kotlin in `domain/` with JUnit tests; screens only call it;
new saved fields have defaults so old saved state still loads; map them when sync lands (the API already has
`exercise_sets.rpe`, numeric 1 to 10).

## RPE scale

RPE = rate of perceived exertion, 1 to 10, where 10 is "nothing left". Tempo offers **6 to 10 in half steps**
(6, 6.5 ... 10). Below 6 is rarely useful for strength sets; the API accepts 1 to 10, so the domain clamps to 1..10
and snaps to the nearest 0.5.

| RPE | Word | Reps left (copy) |
|---|---|---|
| 10 | Max | Nothing left |
| 9.5 | Max-ish | Maybe 1 more |
| 9 | Very hard | 1 more in the tank |
| 8.5 | Hard | 1 or 2 more |
| 8 | Hard | 2 more in the tank |
| 7.5 | Solid | 2 or 3 more |
| 7 | Solid | 3 more in the tank |
| 6.5 | Easy | 3 or 4 more |
| 6 | Easy | 4 or more left |
| below 6 | Easy | Lots left |

## Data

- `WorkoutSet.rpe: Double? = null` and `LiftSet.rpe: Double? = null`.
- `Profile.askRpe: Boolean = true`: show the rating strip after each ticked set. Rating stays possible when off
  (tap a done set's badge), it just never pops up on its own.
- Prefill never copies RPE (it describes a performance, not a target): `blockSetsFor`, "same as last set"
  propagation and sets appended by `logSets` all leave `rpe = null`.
- `finishWorkout` keeps each done set's `rpe` in `Session.lifts`. `fixSet` keeps the replacement's `rpe`.

## Domain (`domain/Rpe.kt` unless noted)

- `val RPE_CHOICES: List<Double>`: 6.0, 6.5 ... 10.0 (9 values).
- `fun snapRpe(v: Double): Double?`: null for NaN/infinite; else clamp to 1..10 and round to the nearest 0.5.
- `fun rpeWord(rpe: Double): String` and `fun rpeLeft(rpe: Double): String`: the table above (use the snapped value).
- `fun rpeText(rpe: Double): String`: number without a trailing `.0`, e.g. `8`, `8.5`.
- `fun setWorkoutRpe(state: AppState, bi: Int, si: Int, rpe: Double?): AppState` (in `Workout.kt`): sets or clears
  one set's RPE, snapped. Works on done **and** open sets (people rate right after ticking). Does not change
  `edited`, does not propagate, does not touch records or totals. Out-of-range indices return the state unchanged.
- Undoing a set (`completeSet` on a done set) keeps its `rpe`, so re-ticking does not lose the rating.
- `logSets` copies each `LiftSet.rpe` onto the set it fills.
- `fun lastRpe(p: Profile, id: String): Double?`: from the newest non-quiet session that has `lifts[id]`, the RPE of
  its heaviest set (the latest one on a tie); when that set has none, the highest rated RPE in those sets; else null.

### Shorthand (`Shorthand.kt`) and voice (`Voice.kt`)

- A group may end in an RPE: `@8`, `@ 8.5`, `@8,5`, `rpe8`, `rpe 9.5` (case-insensitive). It applies to every set in
  that group: `22.5 8-8-7 @9`, `70x3 @9.5; 60 3x5 @7`.
- RPE outside 1 to 10 is an `Error`: `RPE goes from 1 to 10.`; it is snapped to 0.5 otherwise.
- `shorthandPreview` appends ` @ RPE 9` when every set shares one RPE, or ` @ RPE 8, 9, 9` when they differ
  (sets without one shown as `-`). No suffix when none has an RPE.
- `voiceToShorthand`: "at RPE eight", "RPE eight and a half", "RPE 9" become `@8`, `@8.5`, `@9` at the end of the
  group they follow.

### Summary and next time

- `Summary.avgRpe: Double? = null`: mean RPE of rated done sets, rounded to one decimal; null when none rated.
- `Summary.ratedSets: Int = 0`.
- `fun rpeBumps(p: Profile, w: Workout, catalog): Map<String, Double>` (in `Records.kt`): for each loaded,
  unassisted, non-hold exercise in the workout, take its done sets at the heaviest weight done; when **all** of
  them are rated and the highest RPE among them is **7 or less**, bump that exercise by `weightStep(p, e)`.
- `completeSummary`: `nextBump` = `rpeBumps(...)` merged with the existing "Easy" bump (the Easy bump wins on the
  same id); null when empty.
- `nextTimeCopy` gains an `rpeBump` path, checked **before** the feel copy: when `rpeBumps` is non-empty, the copy is
  `<step> kg more on <exercise lowercase>, it moved at RPE <max>.` for the first bumped exercise in workout order,
  plus ` And <n> more.` when more than one. `summaryNextFromWorkout` and `completeSummary` pass the profile
  through (add a `p: Profile?` parameter with default null; null means no RPE path).

## UI (Opus)

- **Scrub to change** weight and reps: drag sideways on the number; each ~14dp is one step (weight step or 1 rep,
  5 s for holds), with a light haptic tick per step and a rolling number. Released value is committed once
  (`setWorkoutValue`), so later open sets follow as with the steppers. Tap still opens typing; the − and + stay.
- **RPE meter** under the newest done set while it is unrated (and `askRpe`): 5 rising bars for 6 to 10. Tap a bar,
  or slide across them for half steps; haptic tick per change; live word and reps-left copy. It folds into a small
  badge (`RPE 8 · Hard`) on the set; tapping the badge opens the meter again. Never blocks ticking the next set.
- Last-time line shows `· RPE 8` when `lastRpe` has one. Summary shows an "Effort" cell (`avg RPE 8.2`) when rated.
- You > settings: toggle "Rate how hard sets feel" (`askRpe`).
- Quick entry hint mentions `@8`.
