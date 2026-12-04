# 20 - Sharing between accounts (D41)

> **Order changed by D42:** sharing comes after the iPhone app and its sync (I3 in `21-ios-app.md`).
> The rules and data below stand; read "Android" steps as iOS screens, and "R2" as I2.

**Answer:** each person has their own account, and can let friends or family see or help with their
training, one person at a time, at a level they pick. Nothing is shared by default. It ships as
R2.1, right after R2: the API side is built alongside R2, the phone screens after it, because shared
data has to live on the server.

## How people use it
1. Alex opens People, taps Invite, picks a level, and sends the link.
2. Sam opens the link and signs in with their own account. Alex gets a notice. For levels 3 and 4,
   Alex approves Sam before access starts. Sam now sees Alex under "People".
3. Sam opens Alex's page and sees what the level allows. If it allows edits, anything Sam adds is
   labelled "Added by Sam" in Alex's log, and Alex can undo it.
4. Alex can change Sam's level or stop sharing at any time. Sam can also leave.
5. Sharing is one-way. If Sam wants Alex to see Sam's training too, Sam sends Alex an invite.

## Levels (each one includes the ones above it)
| Level | The other person can |
|---|---|
| 1. Progress | See bests, weeks trained, milestones, skill progress, volume and frequency charts |
| 2. Logs | Also see every session and set, and the custom moves used in them. Notes stay hidden (open question) |
| 3. Plan | Also edit planned sessions and the week plan |
| 4. Log for you | Also add sets and sessions for you, and fix or delete what they added |

Weeks trained, milestones and the week plan live only on the phone today. R2 sync must put them on
the server, or levels 1 and 3 can't show them.

## Rules
| Rule | Why |
|---|---|
| Nothing is shared until the owner invites someone | Private by default |
| Only the owner can invite, change a level or revoke. Someone you shared with cannot share you onward | The owner stays in control |
| Owner only, at every level: account, billing, connected apps, sharing settings, "something hurts" and break notes, making custom moves, hand-entered bests, restore and purge | Account control, health details stay private, records stay the owner's |
| A shared person can only change or delete what they added. They can't delete a session that holds the owner's sets, or restore what the owner deleted. The owner can undo anything | Nobody loses their own history to someone else |
| Revoking or lowering a level works on the very next request. The level is read from the database on every call | Stopping must really stop it |
| What a token can do is the lower of its own scope and the share level | A read-only chat connection stays read-only on shared data |
| Reading someone's data never changes it (for example, it doesn't close their open session) | Viewing is side-effect free |
| The phone never stores another person's data. Person pages read the server live, and there are no offline writes to someone else's log | Revoke can't be outlived by a cached copy |
| Deleting an account removes every share it gave or received. Entries it added for others stay, labelled "a former member" | No dangling access, no history rewritten |
| No leaderboards, rankings or side-by-side scores (D38 stays) | Seeing a friend's progress, not competing |
| Not a feed: no public profiles, no search for people, no likes or comments | The social non-goal stands |

## Chat (Claude, ChatGPT)
- Chat acts as the signed-in person, with that person's grants and nothing more.
- Chat can only **read** shared data in v1, and only if the owner allows chat for that person (off by
  default). Chat can't write to someone else's log. This stops text in a note or message from steering
  chat into someone else's data.
- Chat on shared data needs the caller's own Pro, like any chat connection.
- A read-only `list_people` tool shows who shares with you and at what level.
- Data tools take an optional `person`. Left out, they act on your own data.
- Chat can't invite, change levels or revoke. The share routes refuse chat tokens, as `/api/connections`
  does today, so a chat prompt can't give access away.

## Data
- New `shares` table: `owner_id`, `grantee_id` (empty until accepted), `level`, `invite_token_hash`,
  `invite_expires_at`, `accepted_at`, `revoked_at`. At most one live share per owner and grantee.
- New `share_events` table logs each invite, accept, level change, revoke and leave.
- New `created_by` on `workout_sessions`, `exercise_sets` and `planned_sets`. Existing rows get the
  owner's id. Empty means the writer deleted their account ("a former member").
- `client_key` becomes unique per writer, not per owner, so a helper's retry never returns the owner's row.
- Shared calls resolve exercises and records as the owner, so PRs land on the owner's bests.
- Invite links are single-use, expire after 7 days, and are rate limited. Hashed with the pepper like
  every token (D14). Opening the link only shows a preview; accepting is a separate signed-in step, so
  link previews in chat apps can't accept it.
- `shares` gets `allow_chat` (default off) and `approved_at` (needed for levels 3 and 4).
- Record recalculation takes a per-person, per-exercise lock, so the owner and a helper logging at the
  same moment can't drop a best.
- Services keep `user_id` as the data owner and also take the caller. They check the level themselves.
  No access answers "not found", so it doesn't reveal whether the data exists.

## Roadmap
**Before R1**
| Step | What | Built by | Checked by | Done when |
|---|---|---|---|---|
| S0 | Android: remove picker, PINs, "add someone" and the demo household. Saved state keeps the owner's profile | `cursor:composer-2.5`, tests `dsh:deepseek-flash` | Opus, Codex, Grok, Maestro | No profile or PIN code left; an old install opens with the owner's data |
| S1 | Contract: one access function, a minimum level for every service function and MCP tool, REST and MCP shapes | Opus | Owner, Codex (high effort) | Every function classified; open questions answered |

**Alongside R2 (API only)**
| Step | What | Built by | Checked by | Done when |
|---|---|---|---|---|
| S2 | Migration 0011: `shares`, `share_events`, `created_by`, `client_key` per writer | `codex:gpt-6.1-sol` | Opus (high), Grok | Up and down run clean; old rows read as the owner's |
| S3 | Authorization layer: `services/access.py` and `services/shares.py` (invite, accept, approve, change, revoke, leave) | Sol | Opus (high), Grok, DeepSeek | Each level, expired or reused invite, revoke and self-invite tested |
| S4 | Test matrix: every function as owner, each level, revoked and stranger, read-only and write tokens. A guard test fails on any unlisted function | `dsh:deepseek-flash` | Opus against S1 | Fails only where S5 is not done yet |
| S5a | Reads go through the check (levels 1 and 2); reads by others never write | Sol | Opus (high), Grok, DeepSeek | Read rows of the matrix pass |
| S5b | Writes (levels 3 and 4): stamp `created_by`, helpers edit only their own rows, owner undo, record lock | Sol | Same | A helper logs a best, the owner undoes it, the record goes back |
| S6 | REST share routes (chat tokens refused), a person on data routes, account deletion removes shares | Sol | Opus (high), Grok | Phone token works, chat token refused |
| S7 | MCP: `list_people`, optional `person` on read tools only. Update the consent page and scopes in `docs/05` | Sol | Opus (high), Grok | Lockstep tests pass; chat writes to another person refused |

**After R2**
| Step | What | Built by | Checked by | Done when |
|---|---|---|---|---|
| S8 | Android: People, Invite, accept link, person page, "Added by" with undo | Opus design, `cursor:composer-2.5` | Codex, Grok, Maestro with two accounts | Invite, view, edit and revoke work end to end |
| S9 | Human security sign-off on sharing. Separate from R2's, so R2 isn't held up | Owner or a reviewer | Sharing checklist in `docs/05` | Recorded; sharing stays off in production until then (R2.1) |

## Risks
| Risk | What breaks | Mitigation |
|---|---|---|
| Passing the caller through about 50 service functions and 40 MCP tools | One miss leaks someone's data | Guard test in S4 fails on any function without a level |
| PR recompute runs for the `user_id` it's given | A helper's set updates the helper's bests, not the owner's | Resolve as the owner; S5b undo test |
| Phone and chat tokens look the same today | The phone can't manage shares, or chat can | R2 marks the phone as a first-party client; share routes require it |
| Sync | A helper's server write is overwritten by the owner's phone | Row-level sync with server ids; person pages read the server only |
| Invite link forwarded to the wrong person | A stranger gets edit access | Owner approval for levels 3 and 4; notice on every accept |

## Open questions for the owner
| Question | Default until answered |
|---|---|
| Does sharing need Pro? | The person sharing needs sync (Pro); viewing in the app is free. If Pro lapses, shares pause and come back with it |
| Share notes on sets and sessions? People write pain and injury notes there | No in v1 |
| The invite link needs a small web page for people without the app. Allow a second exception to the D39 web freeze? | Yes: one page that opens the app or the store |
| Should someone be able to ask to see your training, or only accept invites? | Invites only in v1 |
