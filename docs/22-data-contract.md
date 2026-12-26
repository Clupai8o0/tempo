# 22 - Data contract (D43)

**Answer:** the iPhone app stores only what happened (sessions, sets, plans, a few settings) in
tables that sync and sharing can reuse unchanged. Records, weeks, streaks and totals are rebuilt from
those facts. Shared test files ("fixtures") pin every rule, so the iPhone, Android, the server and
chat always get the same answers.

Step A of `21-ios-app.md`. Minimum iOS is 26. Reviewed by Codex at high effort (4 Dec 2026, 17
findings folded in).

## What it means for you
| Choice | Why it matters |
|---|---|
| The phone makes every id | Works offline. Sync in I2 just uploads, nothing is renumbered |
| Store what happened, rebuild the rest | Totals can't drift. A helper's edit in I3 can't leave a stale best |
| Time kept in UTC plus the local day | A session after midnight, or abroad, still lands on the right day |
| Weight stored in kg plus what you typed | Switching kg and lb never turns 135 lb into 134.99 |
| The phone's record and week rules win | The server copies them in I2, so chat and the app agree |
| A few Android quirks are fixed, not copied | Volume had three rules; a goal change rewrote old sessions |

## Tables
SQLite on the phone (GRDB). The same names and meanings go to the server in I2.

**Every synced row has:** `id` (UUIDv7, lowercase text, made on the phone), `owner_id` (whose data
it is), `created_by` (who wrote it), `created_at`, `updated_at`, `deleted_at` (UTC milliseconds;
`deleted_at` set means deleted). In I1 `owner_id` and `created_by` are the phone's one person.

| Table | Key columns | Notes |
|---|---|---|
| `person` | `display_name`, `pronouns`, `figures` (`mixed` or `like-me`), `avatar`, `train_goal`, `kit` (JSON list), `unit` (`kg` or `lb`), `theme`, `ask_rpe`, `default_plan_id` | One row in I1. Becomes the account in I2 |
| `goal_change` | `local_day`, `week_goal` (1 to 7) | One row per change. The current goal is the newest row |
| `custom_move` | `slug` (`custom-` + the id, never renamed), `name`, `muscle`, `equipment`, `base_kg`, `reps`, `hold`, `assisted`, `seated`, `cues` | Owner only (D41). Fits every kit, since its owner has what it needs; the seated setup only when `seated`. A deleted one leaves the library and search; plans and logged sets that use it keep it, with its name (25 Dec) |
| `move_pref` | `exercise` (slug), `weight_step_kg`, `rest_seconds`, `machine` (JSON: `unit`, `weights` as printed, `addOn`) | Unique per owner and move. `machine` is the weights the machine can be set to (D49), or null; when set it is used in place of `weight_step_kg` |
| `session` | `started_at`, `ended_at`, `time_zone` (IANA), `local_day`, `local_hour`, `plan_id`, `plan_name`, `quiet`, `feel`, `source` (`live`, `backfill`, `import`), `legacy_sets`, `legacy_volume_kg`, `notes` | `plan_name` = what the plan was called then (renaming a plan leaves history alone; a ready-made session has a name and no `plan_id`). `quiet` = an easy or hurt day: sets count, records are not judged. `legacy_*` only for imported sessions that have no sets |
| `set` | `session_id`, `exercise` (slug), `block` (move order in the session), `seq` (tick order), `done_at`, `local_day`, `weight_kg`, `reps`, `hold_seconds`, `rpe`, `entered_weight`, `entered_unit`, `notes` | One row per **ticked** set. Unticking deletes the row |
| `plan` | `name` | |
| `plan_item` | `plan_id`, `position`, `exercise`, `sets`, `reps`, `weight_kg`, `entered_weight`, `entered_unit` | Empty reps or weight = prefill from last time |
| `week_slot` | `weekday` (ISO, 1 = Monday), `plan_id` | Unique per owner and weekday. No row = rest day |
| `day_flag` | `local_day`, `easy`, `extra_moves` (JSON list) | Unique per owner and day. "Easy day" and moves added to today |
| `hurt` | `area`, `until_day`, `cleared_at` | Owner only, never shared (D41) |
| `break` | `until_day`, `cleared_at` | Owner only |

**One per key:** `person`, `move_pref`, `week_slot` and `day_flag` have a unique key (above). Sync
merges them by that key, not by id, so two phones can't each make their own Monday.

**Sessions:** one open session per person at a time. Only finished sessions (`ended_at` set) count
for anything. "Leave workout" deletes the open session and its sets, as Android does. Open sessions
stay on the phone until finished.

**Not synced:** the open workout's draft (prefilled and typed but unticked sets, the hold timer) is
one local JSON blob per open session, written off the main thread. Device settings (haptics, rest
sound, reduced motion, text size) live in `UserDefaults`.

**Cache (rebuildable, never synced):** `set_pr` (set id, record kinds), `lift_record` (per move:
count, heaviest, best e1RM, most reps, most reps with no load, longest hold, best reps at each
weight), `session_total`, `milestone` (id, day first met in replay), `next_bump`.
Person totals are summed when read (fast enough at 800 sessions, so no table). Updated on each tick; `rebuild()` recomputes all of it from facts. A test runs random edits and
checks incremental equals rebuild. Deleting the facts behind a milestone removes it.

## Field rules
| Field | Rule |
|---|---|
| Ids | UUIDv7 text, never changed. The phone's id becomes the server row id in I2. The server keeps `client_key` and fills it with the same id, unique per writer (D41) |
| Exercises | Referenced by slug everywhere. Catalogue slugs come from the API (`barbell-bench-press`). Custom moves use `custom-<uuid>` |
| Times | UTC milliseconds. `local_day` (`YYYY-MM-DD`) and `time_zone` are saved when the row is written and never recomputed, so travel and clock changes don't move old sessions |
| Session day | The day it **started** (Android uses the day it finished; see differences). Each set keeps its own tick day |
| Weight input | Numbers are typed in the display unit, including quick entry (`135x5` in lb mode is 135 lb). Round the typed number to the nearest 0.25 of that unit, store it as `entered_weight` and `entered_unit`, then `weight_kg` = typed × 0.45359237 for lb, kept to 3 decimals. Every rule uses `weight_kg` |
| Assisted moves | `weight_kg` is help (machine assistance), not load. Less help is the harder set |
| Holds | `hold_seconds` set, `reps` empty |
| RPE | 1 to 10 in half steps, empty when not rated. The app offers 6 to 10 (`docs/19`) |
| Bodyweight moves | `weight_kg` is 0, or the added load (a +10 kg pull-up is 10) |

## Rules (canonical)
The rows below summarise. **The fixtures are the full rule**; where a row and a Kotlin-sourced
fixture differ, the fixture wins.

Order for every replay: finished sessions by `local_day`, then `started_at`; sets by `seq`. Quiet
sessions are skipped when judging records, but their sets count toward totals.

| Rule | Definition | Source |
|---|---|---|
| Estimated 1RM | `w` if 1 rep; `w * (1 + r/30)` for 2 to 12 reps; none above 12 | `Prs.kt` `e1rm` |
| New best (5 kinds) | In order: the first set of a move is a baseline. Holds: `HOLD` if longer. Assisted: `REPS` if more reps than every earlier set with the same or less help; a new lowest help is a baseline. A loaded move's first set at 0 kg is a baseline. Bodyweight moves (start weight 0, even with added load) and 0 kg sets: `REPS` against most reps. Heavier than ever: `WEIGHT` alone. Otherwise `E1RM` (needs an earlier e1RM, beat by more than 0.01) and `REPS_AT_WEIGHT` (more reps than any earlier set at this weight or heavier) | `Prs.kt` `judgeSet` |
| Which sets are bests | Replay every set, in order, against all earlier non-quiet sets of that move. A set with two kinds is one best | Contract (Android does this live; same answer on one phone) |
| Heaviest (bests) | Max `weight_kg` over non-quiet sets of loaded moves (start weight above 0, not assisted, not a hold) | `Records.kt` `recomputeBest` |
| Volume | Sum of `weight_kg * reps` over sets that are not assisted and not holds. Bodyweight sets add their added load | **Contract** (see differences) |
| Week goal of a week | This week: the current goal. Earlier weeks: the newest `goal_change` on or before that week's Sunday | Contract form of `Weeks.kt` `goalForWeek` plus `setWeekGoal` |
| Weeks | Monday start, on `local_day`. A week's goal is met when its distinct training days reach its goal | `Weeks.kt` |
| Weeks trained | Weeks with a session among the last 12, this week included | `Weeks.kt` |
| Back at it | Any gap of 14 or more days between two sessions | `Weeks.kt` |
| Streak | Slots from the week plan's days (or the default pattern for the week goal); a slot is kept by any session in it; two missed slots in a row reset the count. The newest uncleared break excuses only empty slots, from the day after the latest session on or before its last day, through its last day. A cleared break excuses nothing (Android `endBreak` drops it) | `Streak.kt` |
| Milestones | The 8 in `Catalog.kt` `MILESTONES`, met as in `milestoneMet`. For the week goal, each session counts the lower of the goal on its day and its week's goal, so raising a goal takes nothing back (25 Dec 2026) | `Workout.kt` |
| Medals (D46, 25 Dec 2026) | Seven ladders, worked out from the facts and never stored: squat, bench, deadlift and press (heaviest set of the named barbell moves in a finished, non-quiet session), total lifted (sum of session volume), new bests, and weeks with a weigh-in. Steps are in the person's own unit, kg and lb each with their own, so changing the unit can change which are earned. A step's day is the first that reached it. Weigh-in weeks are left out for anyone with no suggested number (below), a BMI under 18.5 or a clinician's target. Steps and moves: `Rules/Medals.swift` | **Contract** |
| Prefill | Per planned set: weight = plan weight, else that set of the latest non-quiet session of the move (or its last set when there are more sets now), else the best, else the start weight; reps the same way, else the move's default reps. Bodyweight moves prefill 0 kg. Add the next bump. Quiet days: weight × 0.9 rounded to 2.5 (assisted: ÷ 0.9, more help), and left as it was when that rounding would make a light weight heavier or nothing (24 Dec 2026) | `Plans.kt` `blockSetsFor`, `previewWeight` |
| Next bump | Per move: from the newest finished non-quiet session **that has the move**, so a push day does not wipe the bump a leg day earned (24 Dec 2026; was "the latest finished session only"). A loaded move whose heaviest sets were all rated RPE 7 or lower gets one weight step; "Easy" feel gives the heaviest move 2.5 kg instead. A bump is used up once that move has a ticked set in the open session, and an easy day that had the move uses it up too without earning a new one | `Records.kt` `rpeBumps`, `completeSummary`, `consumeNextBump` |
| Weight step and rest | Per-move override, else by equipment (dumbbell 2, kettlebell 4, machine 5, other 2.5 kg; rest 45 s holds, 60 bodyweight and kettlebell, 150 heavy barbell, 120 barbell, 90 other) | `Plans.kt` |
| Quick entry | `parseShorthand` (`22.5 8-8-7 @9`), including RPE, in the display unit | `Shorthand.kt` |
| Catalogue and picks | 873 moves, each with every field (name, `short` name to show when there is one, muscle, equipment, pattern, start weight, reps, hold, assisted, cues, loads, seated, kit). Starter plans, swaps and "Something hurts" pick by those attributes, not fixed id lists | **Contract** (`packages/catalog`, step C) |

**Android differences the contract fixes (Android adopts them in I4)**
| Android today | Contract |
|---|---|
| Finished sessions count holds as `weight * seconds` in volume | Holds add no volume |
| Fixing a set recounts volume without bodyweight added load | Added load always counts |
| Lift detail counts reps as "volume" for bodyweight moves | Volume is kg only; reps are their own number |
| A session is dated the day it finished | The day it started |
| Changing the goal rewrites this week's stored sessions | Goal changes are their own rows |
| Bests, totals, milestones and bumps are stored and patched | Rebuilt from facts |
| 12 moves; starter plans, swaps and hurt areas are fixed id lists (`GOAL_ORDER`, `SEATED_IDS`, `AREA_LOADS`) | 873 moves; picks by attribute (`packages/catalog/README.md`) |

## Food rows (contract v2, D44)
Added 24 Dec 2026 with the first iPhone build. Same row rules as above. Food never changes a training
number, and no reward reads a calorie.

| Table | Key columns | Notes |
|---|---|---|
| `meal` | `occurred_at`, `time_zone`, `local_day` (food day), `title`, `kcal` (0 to 10,000), `estimate_kcal`, `items`, `questions`, `answers` (JSON), `source` (`typed`, `repeat`, `photo`, `described`), `client_request_id`, `has_photo` | `kcal` is saved once and never worked out again later. `client_request_id` is unique per owner, deleted rows included, so a retry neither doubles a meal nor brings a deleted one back |
| `weigh_in` | `measured_at`, `time_zone`, `local_day` (food day), `weight_kg` (20 to 400), `entered_weight`, `entered_unit`, `source` | |
| `food_target` | `effective_from`, `kcal`, `set_by_clinician` | One row per change; the newest row on or before a day counts. Empty `kcal` = target removed |
| `body_profile` | `sex` (`female`, `male`, `average`), `birth_year`, `height_cm`, `weight_kg`, `activity` (1 to 4), `goal`, `pace`, `no_auto_target` | One per person. Never shared (D41) |

| Rule | Definition |
|---|---|
| Food day | Starts at 4 am on the local clock: a 1:30 am snack belongs to the night before. Training keeps "the day it started" |
| A meal's total | Changing one line moves the total by that line's change only. A typed total wins. Each follow-up answer carries its own calorie change |
| Average | Mean of the days that have a meal; empty days are skipped |
| Day's weight | The weigh-in with the latest `measured_at`, then id. Trend = mean of the day weights in the 7 days ending that day |
| Body weight precision | To the tenth of the unit typed (72.4 kg, 159.6 lb). Lifted weights stay at the nearest 0.25 |
| No suggested number | Under 19 (birth year alone leaves the age unsure by one, so the younger age counts), any screening answer but "none", "just track", or a live clinician target |
| No loss offered | BMI under 18.5; 65 or older with BMI under 30; or a body that already burns no more than the floor |
| Lowest target | 1,200 (female), 1,500 (male), 1,350 (average) kcal. A typed target may go lower (down to 800), or be set at all under 19, only when a clinician gave it |
| Meal photos | Stay on the phone, filed by meal id, never in a row or an export |
| Progress pictures (D46) | Files on the phone are the only record: `<day>_<pose>_<id>.jpg`, pose `front`, `side` or `back`, day by the food day. No table, never in an export, a sync or a share. Removed by "Delete everything" |

## Import from Android (step F)
- Ids: UUIDv5 from the export's profile id and the session's position, so importing twice changes nothing.
- Time: Android keeps only the day and hour. `started_at` = that day and hour in the phone's current
  time zone; `ended_at` = start plus `mins`; `source` = `import`.
- Moves: Android's 12 short ids map to catalogue slugs (`packages/catalog/v1/android_ids.json`). Custom moves are not in
  a profile export, so unknown ids become custom moves named after the id, marked loaded.
- Holds: Android keeps seconds in reps; they move to `hold_seconds`.
- Sessions with no sets (old Android history) keep their totals in `legacy_sets` and
  `legacy_volume_kg`, which count toward totals and weeks but never toward records.
- The goal: one `goal_change` per distinct stored session goal, dated that session's week start.

## Sync and sharing (I2, I3): what the contract leaves room for
| Topic | Plan |
|---|---|
| Account binding | At first sign-in, `owner_id` and `created_by` are rewritten once from the local person id to the account id, in one transaction. Row ids never change |
| Conflicts | The server orders writes with a per-row version it increments; phone clocks never decide. Writes carry the version they were based on |
| Undo of helper writes (D41) | I3 adds a server edit history (row, editor, before, after) |
| Record kinds | The server's single `pr_type` becomes a list of kinds; a set with two kinds counts once. `first_log` is a baseline, not a best |
| Exercises | The server gains `base_kg`, `hold`, `assisted`, default reps (from step C) so every client classifies moves the same. Phones send slugs; the server resolves them to its uuids |
| Server-only inputs | Hand-entered bests, `is_backfill` and per-session planned lines (`docs/02`) need a phone home before I2: decide then whether they become facts here |

## Fixtures v1
Folder `packages/fixtures/v1/`. Generated by a test-only Kotlin program from the Android code at the
RPE commit (`c625a9b`), except files marked `contract`, which follow the table above. Swift (step E)
and Kotlin read them now; pytest reads them in I2. Fixture inputs use Kotlin's shapes where that is
simpler (for example each session carries its week goal); the Swift side converts from the tables.

| File | Covers | Source |
|---|---|---|
| `e1rm.json` | Estimated 1RM | Kotlin |
| `judge_set.json` | Record kinds for one set against earlier sets | Kotlin |
| `replay.json` | Which sets are bests, lift records, heaviest, totals across sessions | Contract (judging from Kotlin) |
| `volume.json` | Volume per set list | Contract |
| `weeks.json` | Week start, days this week, weeks trained, back at it, week goal met | Kotlin |
| `streak.json` | Count, missed last, keep by | Kotlin |
| `milestones.json` | Which milestones are met | Kotlin |
| `prefill.json` | Planned set weights and reps | Kotlin |
| `bump.json` | Next bump | Kotlin |
| `defaults.json` | Weight step, rest seconds | Kotlin |
| `shorthand.json` | Quick entry parsing, with RPE | Kotlin |
| `rpe.json` | RPE snapping | Kotlin |

**Format:** `{"fn": "...", "version": 1, "source": "kotlin@c625a9b" or "contract", "cases": [{"name", "in", "out"}]}`.
Field names are `snake_case`, matching the tables. Days are `YYYY-MM-DD`, weights kg, numbers
compared within 0.000001; whole numbers stay whole and match exactly. No display text: a parse error
is an error code. Inputs that are not finite numbers are written as the strings `"NaN"`, `"Infinity"`
and `"-Infinity"`. Each file has hand-picked edge cases plus seeded random cases. Changing any rule
means new fixtures and a decision log row.

**`records` in fixtures** is Kotlin's internal lift record state: built from each set's weight and its
one number (reps, or seconds for holds) for every move type. Screens show only the fields that fit
the move (for example no e1RM on a hold).

**Fixtures v2** (`packages/fixtures/v2/`, food, 1,631 cases): `food_day`, `food_meal`, `food_targets`,
`food_paces`, `food_manual_target` and `food_weigh` are answers from nomnom's own code (`nomnom@062f2f3`);
`food_average` is `contract`. Same format as v1; `README.md` there says how to regenerate them.

**Training rules to pin next** (pinned as Android does today; decide before I4):
| Case | Today |
|---|---|
| Bodyweight prefill | 0 kg, even when the person logged added load last time |
| "Easy" bump after a 0 kg set | The heaviest move gets 2.5 kg even if it was done with no load |
| Bump reason | Not pinned. Add `why` (`rpe` or `easy`) once the RPE branch (a403252) is on main |

**Fixtures v1.1 (with step F):** sequences run through the real storage path: finish, leave, untick,
fix a set, goal change, break cleared, bump used, import, and incremental equals rebuild. I2 adds
sync sequences (two phones, a helper, conflicting writes). Every platform's CI runs all of them.
