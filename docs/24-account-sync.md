# Accounts and sync on the iPhone (D50)

The app works fully without an account. Signing in with Google backs up workouts and lets connected chats
(Claude, ChatGPT) read and log them. This file is the contract the server and the phone both follow.

## What syncs in this slice
| Syncs both ways | Stays on the phone for now |
|---|---|
| Finished workouts, their sets, moves the person made | Plans, goals, settings, rest and machine weights, "something hurts", breaks, food, weigh-ins, body details, pictures, the workout still going |

## Sign-in
- Tempo's own OAuth server (`docs/05`), code flow with PKCE S256, Google behind it. No new login system.
- One built-in public client, added by migration `0011`: `client_id` `tempo-ios`, name `Tempo for iPhone`,
  only redirect `com.clupai.tempo:/oauth/callback`, `is_dynamic` false. Open registration still refuses anything but https.
- The phone uses `ASWebAuthenticationSession` with a private browser session, so signing out is real. It checks `state`
  and sends `resource`. The consent page always shows.
- Tokens live in the Keychain (`AfterFirstUnlockThisDeviceOnly`), never in the database, a log or an export.
- Refresh is one at a time. `invalid_grant` means signed out: nothing local is removed, and the app asks to sign in again.
- `POST /oauth/revoke` (RFC 7009): form `token` (a refresh token) and `client_id`. Revokes that token's chain. Always 200 for
  an unknown token. Sign out calls it, then forgets the tokens even when offline.
- `DELETE /api/me` removes the account and everything in it. Allowed for the web session and for the `tempo-ios` client only;
  any other token gets 403, so a chat can never delete an account. It is not an MCP tool.

## Versions
- Every user has a counter in `user_sync (user_id primary key, rev bigint)`. Database triggers on `workout_sessions`,
  `exercise_sets` and `exercises` (own moves only) take the next number into the row's `rev` on each insert or real change.
  Every writer is covered: REST, MCP, corrections.
- A change to only `is_pr` or `pr_type` takes no number.
- The counter row is locked until the transaction commits, so a reader who has seen `rev` 40 can never miss a 39.

## Wire format
JSON. Times are UTC milliseconds as integers, days `YYYY-MM-DD`, ids lowercase UUID text. Rows a phone sends have
`base_rev` (the `rev` it last saw, null for new); rows it receives have `rev`.

```
Move    { id, rev|base_rev, deleted, name, muscle, equipment, base_kg, reps, hold, assisted, seated, cues: [text] }
Session { id, rev|base_rev, deleted, started_at, ended_at, time_zone?, local_day?, local_hour?, title?, quiet, feel?,
          source: live|backfill|import, legacy_sets?, legacy_volume_kg?, notes? }
Set     { id, rev|base_rev, deleted, exercise, block, seq, done_at, local_day?, weight_kg, reps?, hold_seconds?, rpe?,
          entered_weight?, entered_unit?, notes? }          pushed sets also carry set_number (1.. per exercise)
Workout { id, session: Session | null, sets: [Set] }        session is null in a push when only sets changed
```
- `exercise` is a catalogue slug, or `custom-<exercise id>` for a person's own move. The server keeps its own readable slug
  for those, so chats see `my-cable-thing`, not an id.
- `muscle` and `equipment` use the phone's words (`packages/catalog/v1/moves.json`).

### `GET /api/sync?after=<rev>&limit=<1..100, default 50>`
`{ moves: [Move], workouts: [Workout], next: int, more: bool }`
- A workout is changed when its session or any of its sets has `rev > after`. It is sent whole, deleted sets included.
  Its place in the order is the highest `rev` among its session and sets.
- Moves and workouts are one stream in `rev` order. `next` is the last number covered; with nothing new it is `after`.
- Every own move that a workout on the page uses is on the page too, deleted or not.
- The server fills what a chat leaves out: `ended_at` (else the last set's time, else the start), `done_at`, `block`, `seq`
  (sets without one follow those that have one, by time logged, then number), `weight_kg` 0 when empty.
  `time_zone`, `local_day` and `local_hour` stay null when unknown, except that a start at exactly 00:00:00 UTC is a date
  without a time: then `local_day` is that date and `local_hour` 12.
- A session with no sets ever and no legacy numbers is not sent, and neither is one more than 14 hours ahead. A chat that gives
  only today's date means midnight UTC, which is still ahead during a morning in Melbourne.

### `POST /api/sync`
Body `{ moves: [Move], workouts: [Workout] }`, at most 200 moves, 100 workouts and 2,000 sets. All in one transaction.
Answer `{ results: [{ kind: move|session|set, id, status: ok|conflict|rejected, rev?, reason? }] }`, one per row sent.
- No row with that id: insert it with that id, and the same id as `client_key`.
- `base_rev` equals the row's `rev`: apply. Different, but the stored values already equal the sent ones: `ok`.
  Different otherwise: `conflict`, nothing written.
- The id belongs to someone else, or to a set of another session: `rejected`, reason `id_taken`, and nothing about the other row.
- Unknown exercise: `rejected`, `unknown_exercise`. A set whose session was rejected or is missing: `rejected`, `no_session`.
- An existing session only takes `feel`, `notes`, `quiet` and `deleted`. An existing set takes weight, reps, hold, RPE, entered
  weight, notes and `deleted`. So a phone never moves or ends a workout a chat is still logging.
- A phone shows RPE in half steps and a hold without reps. When it sends those back as shown, the server keeps the finer values a chat logged.
- Text limits only stop nonsense (names 5,000 characters, notes 100,000), because a phone also sends back what a chat wrote. The phone
  holds back a row over them, since one bad row refuses the whole batch. A name without a Latin letter or digit is fine.
- The answer leaves after the save, never before it: the phone forgets a change once it hears `ok`.
- Records are worked out again once per touched exercise, through `services/sets.recompute`.

## The phone
- Triggers note every changed `session`, `set` and `custom_move` row in `sync_dirty`. `sync_row` keeps each row's last known `rev`
  and the values last sent. `sync_state` keeps the account, the place in the stream and the time of the last sync.
- A sync is: pull to the end, push what changed, pull again. It runs on opening the app, a few seconds after a change, and by hand.
  One at a time. The log screen never waits for it.
- **Conflict: the server's row wins**, because phone clocks can't decide. If the server's row equals what this phone last sent, the
  answer was only lost: the phone keeps its newer edit and sends it again. A push without an answer stops counting 10 minutes after
  a later push of that row was answered. For a workout only `feel`, `notes`, `quiet` and `deleted` are compared.
- A row can change without a new `rev` (the end of a workout a chat is still logging), so a pulled row with the `rev` the phone
  already has is still compared. If the phone has its own change to it, that stays and only the server's times and title come in.
- A row the server refuses waits until it is edited. Sets refused for a move they need go again once that move is in,
  whether the phone hears that from its push or from a pull.
  Own moves are sent even when deleted, because plans and old sets can still name them.
- Pulled rows never change the phone's `plan_id`. Unknown day and zone are filled from the phone's own zone.
- A workout with no live sets and no legacy numbers is removed on the phone, and comes back when a chat adds a set. One the person
  deleted stays deleted.
- `owner_id` stays the local person id in this slice. It never leaves the phone, so the rewrite in `docs/22` waits for sharing (I3).
- The first sign-in sends everything already logged. A profile's database belongs to one account from then on, even after signing out,
  so two people's workouts never mix.
- Sign out keeps the workouts on the phone. "Delete everything" signs out and then clears this profile; the account keeps its copy, and the
  screen says so. "Delete account" clears the server and keeps the phone.

Known limits, accepted:
- Deleting a workout, or its last set on the phone, also deletes sets a chat added since the last sync. `restore` brings them back.
- An imported Android backup has fixed ids, so the same file cannot go to a second account while the first still has it.

## Several people on one phone
Each person has their own account. A phone can hold several profiles; most have one, and then nothing about this shows.
- A profile is one folder: its own database, progress pictures and meal photos. The files from before are the first profile and
  don't move. Others live in `Application Support/Profiles/<profile id>/`.
- A small list (`profiles.json`) holds each profile's id, name, avatar, theme, last use and account. Tokens are one Keychain entry per profile.
  Theme, text size, motion and the AI consents are per profile too.
- The database itself remembers its account. If `profiles.json` is ever lost, another account is still refused.
- Signing in on a profile with no account adopts what is there. If that account already has a profile here, the app offers that one instead.
- Adding an account signs in first, then makes an empty profile and pulls into it.
- Switching closes one profile and opens the other. A workout still going stays saved in its own.
- This is not sharing (D41, `docs/20-sharing.md`): one profile never shows another's training.

## Before it can go live
1. Human security sign-off (`CLAUDE.md`, phase 3 rule): the built-in client, `/oauth/revoke`, `DELETE /api/me`, `/api/sync`.
2. Migrate production, then deploy the API. The migration locks the training tables for a moment, so run it while nobody is
   logging. If it stops on a lock or a deadlock it has changed nothing: run it again.
3. Sign in with Apple beside Google, for App Store review. Needs Apple Developer setup and a nullable `google_sub`.
4. The App Store privacy label and `docs/legal/privacy.md`.
5. "Delete account" leaves pictures the server drew for someone's own moves in Blob. Remove them too, or show there are none.
