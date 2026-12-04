# 21 - iPhone app roadmap (D42)

**Answer:** build a native SwiftUI iPhone app for one person first, make it fast and polished, ship it
free on the App Store with no account needed, then add accounts and sync, then family sharing, then
bring Android up to match. The first step is a data contract built for sync and sharing, so later
releases add features instead of rewriting storage.

Reviewed by Fable and Gemini Neon (4 Dec 2026). Both agreed the order is right only if the data
contract comes first.

## Order
| # | Release | What it is | Needs an account |
|---|---|---|---|
| I1 | iOS 1.0 | One person, everything on the phone, every screen and theme polished | No |
| I2 | iOS 1.1 | Sign in, backup and sync, Pro, connect Claude or ChatGPT | Yes |
| I3 | iOS 1.2 | Family and friends sharing (`docs/20-sharing.md`) | Yes |
| I4 | Android catch-up | The existing Kotlin app is updated to the iOS design and rules | Yes |

Android is frozen until I4. The Python API needs no changes until I2. In I2 it adopts the phone's
record and week rules (see "Data contract").

## Speed budgets (hard requirements)
Measured on two named phones: the slowest supported iPhone, and a 120 Hz one.
| What | Budget |
|---|---|
| Launch to first frame | Under 400 ms on the 120 Hz phone, under 700 ms on the slowest |
| Work on the main thread per tap | Under 4 ms |
| Log a set | On screen the next frame. Saved to disk off the main thread in under 50 ms |
| Scrolling (library, history) | Hitches under 5 ms per second (Apple's "good" level) |
| Big-history test | 800 sessions, 20,000 sets: every budget above still holds |
| Memory in use | Under 150 MB |
| Download size | Under 30 MB |
| Network | None anywhere in 1.0 |

CI runs micro-benchmarks for the logic and the database and fails on a regression. A run on both
real phones gates every TestFlight build (launch metric, Instruments hitches and allocations).

## Tech
| | Choice | Why |
|---|---|---|
| UI | SwiftUI, `@Observable` view models scoped per screen, Swift 6 | Small redraws |
| Devices | iPhone only, iOS 26 and up | No iPad layouts to review. Drops the slowest phones (XS, XR) |
| Storage | SQLite through GRDB, with narrow indexed queries | Fast and predictable as history grows |
| Logic | Swift package `TempoCore`: small functions that take only the rows they need | Android's whole-state functions would blow the save budget |
| Same answers everywhere | Fixtures (pure inputs and outputs, ISO dates, no locale text) made from the frozen Kotlin code. Swift, Kotlin and pytest all read them | Phone, chat and Android can't disagree |
| Dependencies | GRDB only | Less to load at launch |
| Path | `apps/ios/` | Beside `apps/android/` |

## Data contract (step A, before any code)
- Every session, set and plan row gets a UUID made on the phone, plus `updated_at` and `deleted_at`.
- Exercises use the API's slug as their id (not Android's short ids like `squat`).
- Times are stored in UTC, with the local day and the time zone kept beside them.
- Weights are stored in kg, together with the unit the person typed. A kg/lb display setting ships in 1.0.
- Only facts are stored. Bests, weeks trained, streaks and totals are a cache rebuilt from the facts,
  and a test checks that rebuild equals cache. This keeps I3 helper writes from leaving stale totals.
- The phone's record rules (5 kinds, including estimated 1RM) and local-day weeks are the rules.
  The server adopts them in I2.
- Columns that I2 and I3 need (`created_by`, a per-writer `client_key`) exist from day one.

## I1: iOS 1.0, one person
C, D and E start after B. F follows E. G starts after B. H runs on fake data until F lands.
| Step | What | Built by | Checked by | Done when |
|---|---|---|---|---|
| 0 | Two test iPhones, app name and bundle id reserved, privacy page live | Owner | Opus | Phones in hand, name reserved |
| A | Data contract, budgets, record and week rules, fixtures v1 from frozen Kotlin | Opus | Owner, Codex (high) | Committed with a decision log row |
| B | Scaffold: Xcode project, `TempoCore`, GRDB, perf harness, `PrivacyInfo.xcprivacy`, encryption flag, internal TestFlight | Opus | Device run | Empty app on TestFlight, launch in budget |
| C | Catalogue: map all 873 moves to Tempo's fields (start weight, reps, hold, muscle group, cues). Plans and swaps chosen by attribute, not fixed lists | `dsh:deepseek-flash` script | Opus | Every move has every field |
| D | Images: count what exists, owner approves 8 samples in one tintable line-art style, generate the rest offline, bundle one small thumbnail each | Offline script (GPT Image 2, costs money) | Owner on samples, Opus | All bundled inside the size budget |
| E | Logic port to `TempoCore` (skipping PINs, profiles, waitlist, Android storage) | `codex:gpt-6.1-sol` | Opus (high), Grok | Fixtures v1 pass in Swift |
| F | Storage: schema from the contract, import an Android export file, export, delete my data | Sol | Opus (high), Grok | Big-history test meets the budgets; cache equals rebuild |
| G | Design system: fixed token and component lists, 7 themes, type, motion, haptics, gallery screen, contrast test per theme, snapshots at the largest text size | Opus sets it, `agy:gemini-4-neon-high` builds | Owner on device, design gate (`docs/08`) | 1 dark and 1 light signed off, then all 7. Two review rounds, then tokens freeze |
| H | Screens in 3 pieces: (1) welcome, onboarding, Home, Preview; (2) Workout, sheets, Summary; (3) Library, Progress, lift page, You, week planner, hurt, break | `cursor:composer-2.5`, `agy:gemini-4-neon-high`, `agy:claude-opus-5-5-high` | Codex, Grok, DeepSeek; Maestro | Prototype journeys and `docs/18` features work, each piece in budget |
| I | Final device pass: budgets, VoiceOver, Dynamic Type, smallest and largest iPhone | Opus | Instruments, Codex | Every budget met on both phones |
| J | App Store: listing, screenshots, icons (light, dark, tinted), support URL, age rating, "Data not collected" label, crash reports through MetricKit | Claude prepares, owner approves each upload | Apple review | Live |

**Gym details that 1.0 must get right**
- The rest timer keeps working with the screen locked (a local notification, plus an optional Live Activity).
- Rest sounds mix with the person's music instead of pausing it.
- "Something hurts" offers neutral exercise swaps and says it is not medical advice.

**Not in 1.0:** accounts, sync, Pro, chat, AI waitlist, sharing, the profile picker and PINs, voice entry
(it needs microphone permissions; it comes later with on-device recognition).

## I2 to I4, in short
- **I2:** sign in through Tempo's own OAuth server with Sign in with Apple and Google, row-level sync
  to the API, Pro through RevenueCat, chat connection. The server adopts the phone's record and week
  rules. Needs the human security sign-off on auth (`docs/05`).
- **I3:** sharing as planned in `docs/20-sharing.md`, with iOS screens.
- **I4:** update the existing Kotlin app (it has every screen and 314 tests) to the iOS design and to
  fixtures v2. Generating Android from Swift (Skip) was dropped: GRDB, the custom themes, motion and
  haptics would not carry over cleanly.

## Risks
| Risk | Mitigation |
|---|---|
| No real iPhones yet | Step 0. Budgets and theme sign-off can't be judged in the simulator |
| Images may not exist, and the server art (amber accent, 1024 px) isn't tintable | Step D starts on day one with a count and 8 samples |
| Server and phone count records differently today | The contract makes the phone's rules canonical, and pytest reads the same fixtures |
| "Perfect" never ends | Fixed token lists, two review rounds, then freeze. Extra polish goes to 1.0.x |
| The name "Tempo" may be taken on the App Store | Reserve it in step 0, with a fallback name ready |
