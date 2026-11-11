# Tempo revamp prototype

One-file mobile prototype of the revamped app. No build, no backend; data lives in `localStorage`.

Open: `python3 -m http.server 8765` in this folder, then `http://localhost:8765` on a phone or a narrow browser window.

| What | Where in `index.html` |
|---|---|
| 7 themes (5 dark, 2 light), open to everyone | `[data-theme=...]` blocks, `THEMES` |
| Onboarding: Welcome, About you, Goal and kit, Theme, optional PIN | `renderWelcome`, `renderOb`, `startOb` |
| Starter session picked from goal and kit | `starterPlan` |
| Profiles: picker (names and faces only), Add someone, PIN gate | `renderWho`, `renderPin` |
| Pronoun-aware copy and identity-matched hero art | `HERO_FOR` |
| Rewards: week goal, weeks trained (last 12), milestones, PR lines, Sunday receipt | `goalHtml`, `weeksTrained`, `MILESTONES`, `receiptSheet` |
| You tab: goal, milestones, last week, switch person, settings | `renderYou` |
| Motion: view transitions, circular theme reveal, sheets, confetti, haptics | `transition`, `confetti`, `haptic` |

No XP, levels, daily quests, leaderboards or resetting streaks (Decision Log D38 in `docs/01-architecture.md`).
The full flow, 13 journeys and 77 screens, is on the board: `flow.html` (`?s=1` full-size phones, `?j=<id>` one journey).
Smoke test: serve on 8793, run headless Chrome with `--remote-debugging-port=9446`, then `node cdp.mjs "$(cat smoke-test.js)" 300`.

Images in `img/` are GPT Image 2 line art (black ink, transparent), flipped to white on dark themes.
"Calm motion" in You turns off slides and confetti; `prefers-reduced-motion` does the same.
