# Tempo for iPhone (`apps/ios`)

Native SwiftUI app, iPhone only, iOS 26 and up (D42, `docs/21-ios-app.md`): training, library, plan,
progress and food (D44, D45) for one person, all on the phone. `ARCHITECTURE.md` fixes the names.

| Part | Where |
|---|---|
| Xcode project (generated, not committed) | `project.yml`, made with `scripts/gen.sh` (XcodeGen) |
| App state and the live workout | `Tempo/App` (`AppModel`, `WorkoutModel`) |
| Design system: 7 themes, type, motion, controls | `Tempo/Design` |
| Screens | `Tempo/Screens/<area>` |
| Progress pictures (files on the phone, D46) | `Tempo/App/PictureBook.swift`, `Tempo/Screens/Pictures`, `TempoCore/Photos` |
| Medals (worked out, never stored, D46) | `TempoCore/Rules/Medals.swift`, `Tempo/App/MedalWords.swift`, `Tempo/Screens/You/Medals.swift` |
| Weights on a machine, by hand or from a photo (D49) | `Tempo/Screens/Train/Machine`, `TempoCore/Workout/Machine.swift`; the photo part only with `FOOD_AI` |
| Reading food from a photo or words | `Tempo/Screens/Food/Reading`, only in builds with `FOOD_AI` (below) |
| Journeys on the simulator | `maestro/` |
| Rules and storage | `TempoCore/` Swift package; GRDB is the only dependency |
| Speed budgets | `TempoCore/Sources/TempoCore/SpeedBudget.swift` (same numbers as docs/21) |
| Privacy manifest | `Tempo/Resources/PrivacyInfo.xcprivacy` (no tracking, no data collected) |
| Encryption flag | `ITSAppUsesNonExemptEncryption = NO` in `project.yml` |
| Shared fixtures | `packages/fixtures/v1` (training) and `v2` (food), read by `TempoCoreTests` |

## Commands
| What | Command |
|---|---|
| Make the Xcode project | `scripts/gen.sh` |
| CI check: TempoCore tests and benchmarks, simulator build | `scripts/test.sh` |
| Every journey on a booted simulator with a Debug build | `scripts/journeys.sh <udid>` |
| Release build knows only Tempo's server, asks only for the camera, and cannot read the photo library | `scripts/check-release.sh` |
| Launch check, simulator (numbers not judged) | `scripts/perf.sh` |
| Launch check, real iPhone (gates every TestFlight build) | `TEMPO_IOS_TEAM=… scripts/perf.sh <udid>` |
| Upload to internal TestFlight (owner OKs each upload) | `TEMPO_IOS_TEAM=… scripts/testflight.sh --yes` |

`TEMPO_IOS_BUNDLE_ID` defaults to `com.clupai.tempo`; set it if Phase 0 reserved another id.

## Photo reads are off in builds people get (`FOOD_AI`)
Reading a meal, a scale or a gym machine sends a photo to the server, which needs an account. The code compiles only in
Debug (`project.yml`). To ship it: migrations `0009_ai_calls` and `0010_ai_calls_machine`, and `ANTHROPIC_API_KEY` in production, new
camera text (today's says the picture stays on the phone), and a new privacy label.

## Accounts, sync and several people (D50, `docs/24-account-sync.md`)
- `Profiles` owns the list of people and the open one's `AppModel`. A switch makes a new `AppModel`; nothing is carried over.
- `AccountSession` (TempoCore) holds one person's tokens; `Keychain` keeps them. Screens never see a token.
- `SyncModel` runs `SyncEngine` when the app opens, a few seconds after a change, and by hand.
- To try a server on this Mac: a Debug build with `-server http://localhost:8000`. iOS blocks plain http, so the test build
  needs `NSAllowsLocalNetworking` in its Info.plist; `check-release.sh` fails if that ever reaches a Release build.

## Progress pictures
The camera and Apple's photo picker are in every build, for progress pictures only. The picker hands over the one
picture chosen, so the app never asks for the photo library. Pictures are shrunk, stripped of place and camera
details, and kept as locked files in the app's folder. They are in the phone's own backup, not in Tempo's export.

## Demo data (Debug only)
Launch with `-demo new|fresh|maya|big`, plus any of `-people 3`, `-account YES`, `-demo-server offline`, `-demo-theme <id>`, `-demo-unit kg|lb`,
`-tab home|library|progress|you`, `-route week|settings|account|medals|pictures|foodDay|...`, `-sheet logMeal|weighIn|...`,
`-train preview|workout`. `Demo.swift` has the full lists. The demo lives in memory and never touches the real database.

## Launch time
- The app logs `first frame N ms, budget B ms` (subsystem `com.clupai.tempo`, category `launch`) and
  emits a `first-frame` signpost for Instruments.
- The budget follows the screen: 400 ms on a 120 Hz iPhone, 700 ms otherwise.
- The database opens after the first frame, off the main thread, so it never delays launch.
- `LaunchPerfTests` fails on a device over budget and records Apple's launch metric (5 runs).
- The simulator is not a phone, so judge only device runs. On 25 Dec 2026 a Release build opened there in about
  320 ms with a plain launch, and 1,900 ms under the UI test, which adds its own start-up time.

## Benchmarks
`Bench.median` in `TempoCoreTests/PerfBudgetTests.swift` times a block and the test fails over its
budget. Later steps add theirs there: save a set (50 ms), rebuild bests, the big-history test.
