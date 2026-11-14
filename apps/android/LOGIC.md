# Android logic port

The prototype's data and non-UI logic are in `data/` and `domain/`; domain code has no Android imports.

- Persist `AppState` with `encodeState`/`decodeState`; `TempoStore.load` also runs `prepareState` for prototype startup migrations.
- Pass `today: LocalDate`, timestamps and the local hour explicitly; JSON dates remain `yyyy-MM-dd` strings.
- Profile helpers return a new `Profile`; workout helpers take and return `AppState`. `completeSet` and hold completion return `WorkoutResult` with the new state, records, milestones, rest seconds and next open set.
- `state.workout` and `state.summary` are optional persisted additions, copied from the prototype's transient objects. A hold stores its start time and target; call `advanceHold` with the current time. No timer handles are serialized.
- State-based workout helpers include custom exercises automatically. Profile-based helpers accept `catalog = exerciseMap(state.custom)` when they use exercise metadata.
- `Progress.kt` returns chart data, calendar flags, lift statistics and receipt copy. `Copy.kt` returns plain text or small values for text with separate parts.
- `exportProfileData` returns the JSON string; `exportProfileFilename` returns the prototype's download name.

The observed larger-text field is the household setting `bigText`; the prototype has no `textSize` profile field. All other saved fields were taken from prototype assignments, without an inferred JSON shape.

Validation: 105 JUnit tests pass, including the complete demo household compared against a fixture generated from the original JavaScript, record tick replay, planner, hurt swaps, milestones and serialization. `test assembleDebug -q` passes with writable Gradle/Android homes; the sandbox blocks the default shared homes. No dependency changes or UI edits were needed.

Independent Astra review is complete with no remaining substantive findings. The Opus review attempt returned no result; the routing script disallowed Grok, DeepSeek and Muse for this worktree's configured policy.
