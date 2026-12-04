# 22 - Data contract (D43)

**Answer:** the iPhone app stores only what happened (sessions, sets, plans, a few settings) in
tables that sync and sharing can reuse unchanged. Records, weeks, streaks and totals are rebuilt from
those facts. Shared test files ("fixtures") pin every rule, so the iPhone, Android, the server and
chat always get the same answers.

Step A of `21-ios-app.md`. Minimum iOS is 26.

## What it means for you
| Choice | Why it matters |
|---|---|
| The phone makes every id | Works offline. Sync in I2 just uploads, nothing is renumbered |
| Store what happened, rebuild the rest | Totals can't drift. A helper's edit in I3 can't leave a stale best |
| Time kept in UTC plus the local day | A session after midnight, or abroad, still lands on the right day |
| Weight stored in kg plus what you typed | Switching kg and lb never turns 135 lb into 134.99 |
| The phone's record and week rules win | The server copies them in I2, so chat and the app agree |
| Two Android quirks are fixed, not copied | Volume and bests had three slightly different rules; now one each |

## Tables
SQLite on the phone (GRDB). The same names and meanings go to the server in I2.

**Every synced row has:** `id` (UUIDv7, lowercase text, made on the phone), `created_at`,
`updated_at`, `deleted_at` (UTC milliseconds; `deleted_at` set means deleted), `created_by` (the
person who wrote it; in I1 always the phone's one person).

| Table | Key columns | Notes |
|---|---|---|
| `person` | `display_name`, `week_goal` (1 to 7), `train_goal`, `kit` (JSON list), `unit` (`kg` or `lb`), `theme`, `ask_rpe`, `default_plan_id` | One row in I1. Becomes the account in I2 |
| `custom_move` | `slug` (`custom-` + the id), `name`, `muscle`, `equipment`, `base_kg`, `reps`, `hold`, `assisted`, `cues` | Owner only (D41) |
| `move_pref` | `exercise` (slug), `weight_step_kg`, `rest_seconds`, `next_bump_kg` | Per move. `next_bump_kg`: set when a session finishes, cleared once used or when the next session finishes |
| `session` | `started_at`, `ended_at` (empty while open), `time_zone` (IANA), `local_day`, `local_hour`, `plan_id`, `quiet`, `feel`, `week_goal_then`, `notes` | `local_day` is the day it started. `quiet` = an easy or hurt day: sets count, records are not judged |
| `set` | `session_id`, `exercise` (slug), `block` (move order in the session), `seq` (tick order), `done_at`, `local_day`, `weight_kg`, `reps`, `hold_seconds`, `rpe`, `entered_weight`, `entered_unit`, `notes` | One row per **ticked** set. Unticking deletes the row (soft) |
| `plan` | `name` | |
| `plan_item` | `plan_id`, `position`, `exercise`, `sets`, `reps`, `weight_kg`, `entered_unit` | Empty reps or weight = prefill from last time |
| `week_slot` | `weekday` (ISO, 1 = Monday), `plan_id` | No row = rest day |
| `day_flag` | `local_day`, `easy`, `extra_moves` (JSON list) | "Easy day" and moves added to today |
| `hurt` | `area`, `until_day`, `cleared_at` | Owner only, never shared (D41) |
| `break` | `until_day`, `cleared_at` | Owner only |

**Not synced:** the open workout's draft (prefilled and typed but unticked sets, the hold timer) is
one local JSON blob per open session, written off the main thread. Device settings (haptics, rest
sound, reduced motion, text size) live in `UserDefaults`.

**Cache (rebuildable, never synced):** `set_pr` (set id, record kinds), `lift_record` (per move:
count, heaviest, best e1RM, most reps, most reps with no load, longest hold, best reps at each
weight), `session_total` (sets, reps, volume, records, minutes), `person_total` (sessions, sets,
records, volume), `milestone` (id, day earned). Updated on each tick; `rebuild()` recomputes all of it
from facts. A test runs random edits and checks incremental equals rebuild.

## Field rules
| Field | Rule |
|---|---|
| Ids | UUIDv7 text. The phone's id becomes the server row id in I2. The server keeps `client_key` and fills it with the same id, unique per writer (D41) |
| Exercises | Referenced by slug everywhere. Catalogue slugs come from the API (`barbell-bench-press`). Custom moves use `custom-<uuid>` |
| Times | UTC milliseconds. `local_day` (`YYYY-MM-DD`) and `time_zone` are saved when the row is written and never recomputed, so travel doesn't move old sessions |
| Weight | `weight_kg` is the truth for every rule. `entered_weight` and `entered_unit` keep what was typed, for display. lb to kg uses 0.45359237 exactly |
| Assisted moves | `weight_kg` is help (machine assistance), not load. Less help is the harder set |
| Holds | `hold_seconds` set, `reps` empty. (Android stores seconds in reps; the import converts) |
| RPE | 1 to 10 in half steps, empty when not rated. The app offers 6 to 10 (`docs/19`) |
| Bodyweight moves | `weight_kg` is 0, or the added load (a +10 kg pull-up is 10) |

## Rules (canonical)
Order for every replay: sessions by `local_day`, then `started_at`; sets by `seq`. Quiet sessions are
skipped when judging records but their sets still count toward totals.

| Rule | Definition | Source |
|---|---|---|
| Estimated 1RM | `w` if 1 rep; `w * (1 + r/30)` for 2 to 12 reps; none above 12 | `Prs.kt` `e1rm` |
| New best (5 kinds) | `judgeSet` exactly: the first set of a move is a baseline, not a best; holds judge seconds; assisted sets must beat the reps of every earlier set done with the same or less help (a new lowest help level is a baseline); zero-load sets judge reps; a heavier weight wins `WEIGHT` alone; otherwise `E1RM` (beats by more than 0.01) and `REPS_AT_WEIGHT` | `Prs.kt` |
| Which sets are bests | Replay every set, in order, against all earlier non-quiet sets of that move | Contract (Android does this live; same answer) |
| Heaviest (bests) | Max `weight_kg` over non-quiet sets of loaded moves (start weight above 0, not assisted, not a hold) | `Records.kt` `recomputeBest` |
| Volume | Sum of `weight_kg * reps` over sets that are not assisted and not holds. Bodyweight sets add their added load | **Contract.** Android has three versions (see below) |
| Weeks | Monday start, on `local_day`. A week counts if it has a session. Week goal met = distinct training days in the week reach that week's goal (this week: the current goal; earlier weeks: `week_goal_then` of its last session) | `Weeks.kt` |
| Weeks trained | Weeks with a session among the last 12, this week included | `Weeks.kt` |
| Back at it | Any gap of 14 or more days between two sessions | `Weeks.kt` |
| Streak | Slots from the week plan's days (or the default pattern for the week goal); a slot is kept by any session in it; two missed slots in a row reset the count; a break excuses only empty slots, from the day after the last session before it until it ends | `Streak.kt` |
| Milestones | The 8 in `Catalog.kt` `MILESTONES`, met as in `milestoneMet`. Earned on the day the replay first meets them | `Workout.kt` |
| Prefill | Each planned set takes the plan's weight, else the same set of the last non-quiet session of that move, else the best, else the start weight; plus `next_bump_kg`; quiet days take 90%, rounded to 2.5 (assisted: more help) | `Plans.kt` `blockSetsFor`, `previewWeight` |
| Next time bump | When a session is finished, bumps are replaced: a loaded move whose heaviest sets were all rated RPE 7 or lower gets one weight step; "Easy" feel gives the heaviest move 2.5 kg instead | `Records.kt` `rpeBumps`, `completeSummary` |
| Weight step and rest | Per-move override, else by equipment (dumbbell 2, kettlebell 4, machine 5, other 2.5 kg; rest 45 s holds, 60 bodyweight and kettlebell, 150 heavy barbell, 120 barbell, 90 other) | `Plans.kt` |
| Quick entry | `parseShorthand` (`22.5 8-8-7 @9`), including RPE | `Shorthand.kt` |

**Android differences the contract fixes (Android adopts them in I4)**
| Android today | Contract |
|---|---|
| Finished sessions count holds as `weight * seconds` in volume | Holds add no volume |
| Fixing a set recounts volume without bodyweight added load | Added load always counts |
| Lift detail counts reps as "volume" for bodyweight moves | Volume is kg only; reps are their own number |
| Bests, totals and milestones are stored and patched | Rebuilt from facts |

## Sync and sharing hooks (I2, I3)
- Last write wins per row by `updated_at`; a delete wins over older edits. Sets are their own rows, so
  two phones editing different sets never clash.
- The server adds its own change counter for "give me everything since"; the phone never trusts its
  clock for that.
- `created_by` lets sharing label helper writes and let the owner undo them (D41).
- The server's PR types (`weight`, `reps`, `hold_time`, `first_log`) become the five kinds above in I2;
  `first_log` maps to "baseline" and is not a record.

## Fixtures v1
Folder `packages/fixtures/v1/`. Generated by a test-only Kotlin program from the Android code at the
RPE commit (`c625a9b`), except files marked `contract`, which follow the table above. Swift (step E)
and Kotlin read them now; pytest reads them in I2.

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
| `bump.json` | Next time bump | Kotlin |
| `defaults.json` | Weight step, rest seconds | Kotlin |
| `shorthand.json` | Quick entry parsing, with RPE | Kotlin |
| `rpe.json` | RPE snapping | Kotlin |

**Format:** `{"fn": "...", "version": 1, "source": "kotlin@c625a9b" or "contract", "cases": [{"name", "in", "out"}]}`.
Field names are `snake_case`, matching the tables. Days are `YYYY-MM-DD`, weights kg, numbers
compared within 0.000001. No display text: a parse error is `{"error": true}`. Each file has
hand-picked edge cases plus seeded random cases. Changing any rule means fixtures v2 and a decision
log row.
