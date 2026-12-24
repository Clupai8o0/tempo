# Tempo roadmap

iPhone first (D42), then sync, sharing and Android. nomnom joins as the food module (D44, `docs/23-nomnom-merge.md`), phases F0 to F5. Detail: `docs/21-ios-app.md` (steps 0 and A to J),
`docs/22-data-contract.md`, `docs/20-sharing.md`. The server and web app are live; Android is frozen until phase 13.

| Phase | What | Done when | Status |
|---|---|---|---|
| 0 Owner setup | Step 0. Two test iPhones (the slowest supported and a 120 Hz one), app name and bundle id, privacy page | Two test iPhones in hand; app name and bundle id reserved; privacy page live | In progress (Phase 0 chat, 4 Dec) |
| 1 Data contract | Step A. Tables, ids, units and canonical rules (D43), plus fixtures v1 made from the frozen Kotlin | ✓ docs/22 and D43 committed; ✓ fixtures v1 committed (1225 cases); ✓ Codex high-effort review folded in; ✓ owner has read docs/22; ✓ merged to main | Done (Phase 1 chat, 4 Dec) |
| 2 Scaffold | Step B. Xcode project, `TempoCore` package, GRDB, perf harness, privacy manifest, encryption flag | Empty app on internal TestFlight; ✓ launch within budget on a real iPhone | In progress (Phase 2 chat, 5 Dec) |
| 3 Catalogue | Step C. Map all 873 moves to Tempo's fields; plans and swaps chosen by attribute. Script by Cursor Composer, checked by Opus | ✓ Every move has every field; ✓ plans and swaps pick by attribute | Done (Phase 3 chat, 5 Dec) |
| 4 Images | Step D. One tintable line-art style, generated offline with GPT Image 2 (costs money), one small thumbnail per move | ✓ Owner approves 8 samples (silhouette style); ✓ all 873 moves redrawn as one consistent pictogram, each checked by Gemini and the flagged ones by Opus (~$17 total); ✓ thumbnails bundled within the size budget (2.5 of 6 MB); ✓ Codex review clean; ✓ merged to main | Done (Phase 4 chat, 8 Dec) |
| 5 Logic port | Step E. Port the rules to `TempoCore` in Swift. Built by Sol, reviewed by Opus and Grok | Fixtures v1 pass in Swift; reviews folded in | Not started (4 Dec) |
| 6 Storage | Step F. SQLite schema from the contract, import an Android export, export, delete my data | Big-history test meets the budgets; cache equals rebuild; fixtures v1.1 pass | Not started (4 Dec) |
| 7 Design system | Step G. Tokens, components, 7 themes, type, motion, haptics, gallery screen. Opus sets it, Gemini Neon builds | One dark and one light theme signed off on device; all 7 themes signed off; contrast test passes per theme; tokens frozen | Not started (4 Dec) |
| 8 Screens | Step H. Three pieces: onboarding and Home; Workout and Summary; Library, Progress and You. Built by Cursor and Antigravity | Prototype journeys work; docs/18 features work; Maestro journeys pass; each piece within budget | Not started (4 Dec) |
| 9 Device pass | Step I. Final check on both phones with Instruments | Every budget met on both phones; VoiceOver and Dynamic Type pass | Not started (4 Dec) |
| 10 App Store | Step J. Listing, screenshots, icons, age rating, "Data not collected" label. Owner approves each upload | Owner approves the listing; Apple review passed; live on the App Store | Not started (4 Dec) |
| 11 Sync and Pro | I2 (iOS 1.1). Sign in with Apple and Google, row-level sync, Pro through RevenueCat, chat connection | Two phones stay in sync; Pro works in the sandbox; the server passes the same fixtures; human security sign-off on auth | Not started (4 Dec) |
| 12 Sharing | I3 (iOS 1.2). Friends and family sharing at four levels (docs/20) | Invite and view and edit and revoke work end to end; human security sign-off on sharing | Not started (4 Dec) |
| 13 Android catch-up | I4. Update the Kotlin app to the iOS design and rules | Android passes fixtures v2; Android matches the iOS screens | Not started (4 Dec) |
| F0 Food contract | Food rows and rules in `docs/22` (contract v2), fixtures for the 4 am day, breakdown edits and target maths | Committed with fixtures; Codex high review folded in; owner has read it | Not started (21 Dec) |
| F1 Food tables | Food tables on the phone, in the first build (24 Dec: nomnom is gone, so food no longer waits for 1.1) | Big-history test still in budget with a year of meals; training fixtures unchanged | Not started (21 Dec) |
| F2 Food server | Meal read, scale read, targets, usage cap in Python `services/`; REST and MCP in lockstep. Ships with phase 11 | nomnom's service cases pass in pytest; contract test green | Not started (21 Dec) |
| F3 Food screens | iPhone Home food card, Snap, describe, breakdown edit, weigh-in, Progress food, You settings. Typed food, weigh-ins and targets work offline in the first build; photo reads need sign-in | Journeys pass on device inside the speed budgets | Not started (21 Dec) |
| F4 nomnom import | Dropped to optional: nomnom shut on 21 Dec with 3 accounts and 13 meals. Only the owner's own meals could be imported, from the private backup | Owner says yes or no | Optional (24 Dec) |
| F5 Android food | Food screens in the Kotlin app with phase 13. No cutover needed: nomnom is already shut | Matches iOS; fixtures pass | Not started (21 Dec) |
