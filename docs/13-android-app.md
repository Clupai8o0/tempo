# 13 - Native Android app (D39)

> **Frozen (D42, 4 Dec 2026):** iPhone comes first (`21-ios-app.md`). Android catches up after iOS.
> `apps/android` and `prototype/revamp` are not on `main` yet; they are on the `feat/android-app` branch.

**Goal:** rebuild the revamp prototype (`prototype/revamp/index.html`, 5.5k lines) as a native Android app in
Kotlin + Jetpack Compose, all in one build. **UI only:** the Python backend is not touched. The first build keeps
data on the phone, like the prototype; the backend's REST API is plugged in later behind the same `TempoStore`
interface.

The prototype is the spec. Match its screens, copy, numbers, themes and motion. When unsure, open it in a
browser (`python3 /tmp/tempo_serve.py 8765 127.0.0.1 prototype/revamp`) and copy what it does.
`flow.html` shows the 13 journeys. The 190 smoke checks (`prototype/revamp/smoke-*.js`) are the behaviour list.

## Stack
| | |
|---|---|
| Language | Kotlin 2.x, JDK from Android Studio (`/Applications/Android Studio.app/Contents/jbr/Contents/Home`) |
| UI | Jetpack Compose (BOM), Material 3 as a base only. All colours, type and shapes come from Tempo tokens |
| Navigation | A small custom back stack (`ui/Nav.kt`), mirroring the prototype's `go()`. Navigation Compose is not in the offline cache and isn't needed. Phone Back pops one screen or closes one sheet, never leaves mid-workout without the Leave sheet |
| State | One `AppState` (kotlinx.serialization) saved with DataStore. Same shape as the prototype's `tempo-revamp-v2` JSON |
| Logic | Pure Kotlin in `domain/` (no Android imports), JUnit tests |
| Fonts | Clash Display (Fontshare, free licence) and Geist (OFL), bundled in `res/font` |
| Images | the 13 line-art `webp` from `prototype/revamp/img`, tinted per theme (white on dark, black on light) |
| SDK | minSdk 26, target and compile the newest installed (37) |
| Path | `apps/android/` (Gradle wrapper, one `app` module) |

## Layout
```
apps/android/app/src/main/java/com/clupai/tempo/
  data/       AppState, Profile, Session, Plan... ; TempoStore (DataStore); demo household
  domain/     catalogue (EXERCISES), starterPlan, previewAlloc, records (recheckLiftPrs), weeksTrained,
              milestones, receipt, planner, hurt swaps, next-time hints. Ported 1:1 from index.html
  ui/theme/   7 themes (THEMES), type scale, shapes, motion specs (calm mode + system reduce-motion)
  ui/screens/ welcome, onboarding, who (picker), pin, home, library, progress, you, preview, workout,
              summary, lift, week, dayedit, adjusted
  ui/sheets/  every prototype sheet (exercise, swap, add, fix set, plan day, hurt, break, receipt...)
```

## Pieces and builders
Personal folder, so outside models build (global rules). Opus writes the scaffold and glue, reviews, fixes.

| # | Piece | Builder | Checked by |
|---|---|---|---|
| 0 | Scaffold: Gradle, theme tokens, nav shell, `TempoStore`, empty screens; installs and opens | Opus (glue) | build + emulator |
| 1 | `domain/` + `data/` port with JUnit tests copied from the smoke checks | `codex:gpt-6.1-sol` | `./gradlew test` |
| 2 | Welcome, onboarding, picker, PIN, add someone | `cursor:composer-2.5` | screenshots vs prototype |
| 3 | Home, preview, workout (sets, rest pill, holds, swap/add, finish confirm), summary | `cursor:composer-2.5` | Maestro flow |
| 4 | Library, progress, one-lift page, fix a set, add your own move | `agy:claude-opus-4-6-thinking` | Maestro flow |
| 5 | You, week planner, day editor, something hurts, break, larger text, export, delete | `cursor:composer-2.5` | Maestro flow |

Order: 0, then 1, then 2-5 in parallel worktrees (each owns only its `ui/screens` and `ui/sheets` files).
Reviews: Codex (both logins), plus Grok 4.7. DeepSeek was dropped on 4 Dec 2026.

## Done when
- Every prototype screen and sheet exists natively, on all 7 themes, at 320dp and 412dp wide.
- `./gradlew test` passes the ported logic checks; Maestro flows cover the 13 journeys that exist in the prototype.
- On the emulator: cold start under 1 s, taps paint in one frame, no jank in the motion strip, Back never exits mid-flow.
- Installed on the owner's phone through the shared queue (`phone:owner-android`, never over another app's test).
