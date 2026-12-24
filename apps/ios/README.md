# Tempo for iPhone (`apps/ios`)

Native SwiftUI app, iPhone only, iOS 26 and up (D42, `docs/21-ios-app.md`). Right now it is the
step B scaffold: an empty screen that shows its own launch time and opens the database.

| Part | Where |
|---|---|
| Xcode project (generated, not committed) | `project.yml`, made with `scripts/gen.sh` (XcodeGen) |
| App | `Tempo/App` |
| Rules and storage | `TempoCore/` Swift package; GRDB is the only dependency |
| Speed budgets | `TempoCore/Sources/TempoCore/SpeedBudget.swift` (same numbers as docs/21) |
| Privacy manifest | `Tempo/Resources/PrivacyInfo.xcprivacy` (no tracking, no data collected) |
| Encryption flag | `ITSAppUsesNonExemptEncryption = NO` in `project.yml` |
| Shared fixtures | `packages/fixtures/v1`, read by `TempoCoreTests` |

## Commands
| What | Command |
|---|---|
| Make the Xcode project | `scripts/gen.sh` |
| CI check: TempoCore tests and benchmarks, simulator build | `scripts/test.sh` |
| Launch check, simulator (numbers not judged) | `scripts/perf.sh` |
| Launch check, real iPhone (gates every TestFlight build) | `TEMPO_IOS_TEAM=… scripts/perf.sh <udid>` |
| Upload to internal TestFlight (owner OKs each upload) | `TEMPO_IOS_TEAM=… scripts/testflight.sh --yes` |

`TEMPO_IOS_BUNDLE_ID` defaults to `com.clupai.tempo`; set it if Phase 0 reserved another id.

## Launch time
- The app logs `first frame N ms, budget B ms` (subsystem `com.clupai.tempo`, category `launch`) and
  emits a `first-frame` signpost for Instruments.
- The budget follows the screen: 400 ms on a 120 Hz iPhone, 700 ms otherwise.
- The database opens after the first frame, off the main thread, so it never delays launch.
- `LaunchPerfTests` fails on a device over budget and records Apple's launch metric (5 runs).
- The simulator is not a phone. On a loaded Mac it read 488 to 1,577 ms; judge only device runs.

## Benchmarks
`Bench.median` in `TempoCoreTests/PerfBudgetTests.swift` times a block and the test fails over its
budget. Later steps add theirs there: save a set (50 ms), rebuild bests, the big-history test.
