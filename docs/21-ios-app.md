# 21 - iPhone app roadmap (D42)

**Answer:** build a native SwiftUI iPhone app for one person first, make it fast and polished, ship it
free on the App Store with no account needed, then add accounts and sync, then family sharing, then
bring Android up to match.

## Order
| # | Release | What it is | Needs an account |
|---|---|---|---|
| I1 | iOS 1.0 | One person, everything on the phone, every screen and theme perfected | No |
| I2 | iOS 1.1 | Sign in, backup and sync, Pro, connect Claude or ChatGPT | Yes |
| I3 | iOS 1.2 | Family and friends sharing (`docs/20-sharing.md`) | Yes |
| I4 | Android catch-up | Android gets the perfected design and features | Yes |

Android is frozen at its current state until I4. The Python API needs no changes until I2.

## Speed budgets (hard requirements)
Measured on the slowest supported iPhone. A build that misses one doesn't ship.
| What | Budget |
|---|---|
| Cold start to a usable Home | Under 400 ms |
| Tap to visible response | Same frame (8 ms at 120 Hz) |
| Log a set: saved and on screen | Under 16 ms, never a spinner |
| Scroll the full library | No dropped frames |
| Memory in use | Under 150 MB |
| Download size | Under 30 MB |
| Network on the critical path | None in 1.0 |

Launch time and key actions get XCTest performance tests that fail the build. Instruments pass
(Time Profiler, Hitches, Allocations) before every TestFlight build.

## Tech
| | Choice | Why |
|---|---|---|
| UI | SwiftUI, `@Observable`, Swift 6 strict concurrency | Native feel, fewest redraws |
| Minimum | iOS 18 | Reaches iPhones back to 2018 (XS, XR) |
| Storage | SQLite through GRDB | Fast and predictable. A whole-file JSON save gets slower as history grows |
| Logic | Swift package `TempoCore`, no UI imports | Ported from Android `domain/` with its 314 tests |
| Same answers on both platforms | Shared JSON fixtures in `packages/fixtures/`, read by Swift and Kotlin tests | Android catch-up can prove it matches |
| Dependencies | GRDB only in 1.0 | Less code to load at launch |
| Fonts and art | Clash Display, Geist, line-art images tinted per theme | As in the prototype |
| Path | `apps/ios/` | Beside `apps/android/` |

## I1: iOS 1.0, one person (the main work)
| Step | What | Built by | Checked by | Done when |
|---|---|---|---|---|
| A | Scaffold: Xcode project, `TempoCore` package, GRDB, nav shell, CI builds and tests on the simulator, perf test harness | Opus | Build on the shared simulator | App opens in budget with empty screens |
| B | Port logic: catalogue, plans, records and PRs, shorthand, rest timer, streak, weeks, summary copy. Shared fixtures | `codex:gpt-6.1-sol` | Ported tests plus fixtures | All tests pass in Swift and Kotlin against the same fixtures |
| C | Storage: schema, migrations, one profile, export and delete my data | Sol | Opus (high), Grok | A set saves under 16 ms with 5 years of fake history |
| D | Design system: 7 themes, type, spacing, shapes, motion, haptics, a component gallery screen | Opus sets it, `agy:gemini-4-neon-high` builds | Owner on a real iPhone, Antigravity design gate (`docs/08`) | Owner signs off every theme on device |
| E | Screens, in 3 parallel pieces: (1) welcome, onboarding, Home, Preview; (2) Workout, sheets, Summary; (3) Library, Progress, lift page, You, week planner, hurt, break | `cursor:composer-2.5`, `agy:gemini-4-neon-high`, `agy:claude-opus-5-5-high` | Codex, Grok, DeepSeek; Maestro flows | Every prototype journey works, minus the shared-phone flow |
| F | Library content: full catalogue data bundled; images bundled if under the size budget, otherwise fetched once and cached, never waited on | Sol | Opus | Library works in airplane mode |
| G | Speed and polish: hit every budget, 120 Hz motion, VoiceOver, Dynamic Type, smallest and largest iPhone, all themes | Opus with builders | Instruments, Codex | Every budget met on device |
| H | TestFlight, then App Store: privacy policy URL, "Data not collected" label, 6.9 inch screenshots | Claude prepares, owner approves each upload | Apple review | Live on the App Store |

Not in 1.0: accounts, sync, Pro, chat, AI waitlist, sharing, the profile picker and PINs.

## I2 to I4, in short
- **I2:** sign in through Tempo's own OAuth server with Sign in with Apple and Google, row-level sync
  to the API, Pro through RevenueCat, chat connection. Needs the human security sign-off on auth (`docs/05`).
- **I3:** sharing as planned in `docs/20-sharing.md`, with iOS screens instead of Android ones.
- **I4:** pick the Android route with a 2-day trial of each: update the existing Kotlin app to the
  iOS design (it already has the logic and every screen; recommended), or generate it from the
  SwiftUI code with Skip. The shared fixtures prove both platforms give the same answers.

## Risks
| Risk | Mitigation |
|---|---|
| No real iPhone to test on | Speed, haptics and 120 Hz can't be judged in the simulator. A real device is needed before step D sign-off |
| Two copies of the logic drift apart | Shared fixtures run on both platforms in CI |
| Swift code from outside models compiles but feels off | Opus owns the design system and reviews every screen on device |
| "Perfect" never ends | Each step has a done-when; polish beyond it goes on a list for 1.0.x |
