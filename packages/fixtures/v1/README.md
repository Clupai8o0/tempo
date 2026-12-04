# Tempo fixtures v1

Portable rule answers from Android `c625a9b`; `replay` and `volume` use the contract in `docs/22-data-contract.md`.
Each file has `fn`, `version`, `source`, and `cases`; each case has a unique `name`, `in`, and `out`.
`manifest.json` lists every data filename and its case count.
JSON uses stable key order, 2-space indentation, UTF-8, and a trailing newline.
Decimals compare within 0.000001; integers, keys, types, nulls, arrays, and array order compare exactly.
Inputs use kg, ISO local days, UTC millisecond timestamps, and ISO weekdays (Monday = 1).
Non-finite test inputs use the strings `NaN`, `Infinity`, and `-Infinity`; answers remain valid JSON.
Moves specify slug, equipment, base kg, default reps, hold, and assisted flags.
Sets specify weight kg and reps, or hold seconds; optional RPE is omitted when unrated.
Session lists are chronological by local day then start timestamp; replay visits sets by `seq`.
`set_kinds` contains only record sets, with kinds in Kotlin enum order; a baseline is not a record.
Lift records use only non-quiet sets; `reps_at_weight` sorts by weight ascending.
`records` is Kotlin's `liftRecords` state: built from each set's weight and its one number (reps, or seconds for holds) for every move type; screens show only the fields that fit the move.
`heaviest` contains positive loaded bests only; quiet sessions still contribute to totals.
Totals count record sets once; reps exclude holds; volume excludes assistance and holds, including weighted holds.
Bodyweight added load contributes to contract volume.
`best_kg`, `next_bump_kg`, plan reps/weight, overrides, and break end may be null.
Prefill output omits RPE; Android currently clears added bodyweight load during prefill.
Shorthand failures use codes, never display copy:
`bad_input`, `need_weight`, `too_many`, `reps_too_high`, `reps_too_low`,
`hold_too_high`, `hold_too_low`, `weight_too_high`, `rpe_out_of_range`.
Seeded random inputs and named edge inputs live in `FixtureInputsV1.kt`; adapters live in `FixturesV1.kt`.
The generator and `apps/android` are not on `main` yet (Android is frozen, D42); they live on the Android branch.
From `apps/android`, regenerate explicitly:
`./gradlew :app:testDebugUnitTest -PwriteFixtures=true --tests 'com.clupai.tempo.fixtures.*'`
Then verify without the flag and run the full suite:
`./gradlew :app:testDebugUnitTest --tests 'com.clupai.tempo.fixtures.*'`
`./gradlew :app:testDebugUnitTest`
The generator is skipped unless enabled; normal tests only read files.
Rule changes require fixtures v2 and a decision log entry; review regenerated diffs before accepting them.
