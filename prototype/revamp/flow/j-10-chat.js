/* Journey 10: training through connected chat. */
"use strict";
(function ()
{
  T.css(`
    .j10-addr { display: flex; align-items: center; gap: 10px; margin-top: 14px; padding: 12px 14px; border-radius: var(--r-md); background: var(--surface-2); }
    .j10-addr code { flex: 1; min-width: 0; font: 500 13px/1.35 var(--font-mono); color: var(--text); word-break: break-all; }
    .j10-consent { padding: 72px var(--gutter) 40px; display: flex; flex-direction: column; min-height: 100%; }
    .j10-consent .brand { margin-bottom: 36px; }
    .j10-consent h1 { font-size: 34px; line-height: 1.05; letter-spacing: -0.02em; margin-top: 8px; }
    .j10-who { display: flex; align-items: center; gap: 12px; margin-top: 22px; font-size: 15px; color: var(--text-2); }
    .j10-perm { display: grid; grid-template-columns: 44px 1fr; gap: 14px; align-items: start; margin-top: 22px; min-height: 52px; }
    .j10-perm .pic { width: 44px; height: 44px; border-radius: 12px; background: var(--surface-2); display: grid; place-items: center; color: var(--accent); }
    .j10-perm b { display: block; font-weight: 600; }
    .j10-perm.muted-row b { color: var(--muted); font-weight: 500; }
    .j10-actions { margin-top: auto; padding-top: 32px; display: grid; gap: 10px; }
    .j10-foot { margin-top: 16px; font-size: 14px; color: var(--muted); text-align: center; }
    .j10-chat { display: flex; flex-direction: column; height: 100%; padding-top: 48px; background: var(--bg); }
    .j10-chat-head { display: flex; align-items: center; gap: 10px; min-height: 52px; padding: 0 var(--gutter); font-weight: 600; }
    .j10-chat-body { flex: 1; overflow: hidden; padding: 8px var(--gutter) 16px; display: flex; flex-direction: column; gap: 14px; }
    .j10-user { align-self: flex-end; max-width: 88%; padding: 12px 16px; border-radius: var(--r-lg); background: var(--surface-3); font-size: 15px; line-height: 1.4; }
    .j10-asst { max-width: 94%; font-size: 15px; line-height: 1.45; color: var(--text-2); }
    .j10-tool { margin-top: 10px; padding: 16px; border-radius: var(--r-lg); background: var(--surface); }
    .j10-tool-head { display: flex; align-items: center; gap: 8px; margin-bottom: 10px; font-size: 14px; font-weight: 600; color: var(--text-2); }
    .j10-tool-head svg { width: 22px; height: 22px; color: var(--accent); }
    .j10-tool b { display: block; font: 600 17px/1.2 var(--font-display); }
    .j10-tool p { margin-top: 6px; font-size: 14px; color: var(--text-2); }
    .j10-tool .meta { margin-top: 12px; display: grid; gap: 8px; font-size: 14px; color: var(--muted); }
    .j10-tool .acts { margin-top: 16px; display: flex; gap: 10px; flex-wrap: wrap; }
    .j10-chat-bar { display: flex; align-items: center; min-height: 52px; margin: 0 var(--gutter) calc(var(--safe-b) + 12px); padding: 0 16px; border-radius: var(--r-pill); background: var(--surface-2); color: var(--muted); font-size: 16px; }
  `);

  const youTop = T.top({ title: "You", streak: null, avatar: "man" });

  const connect = T.screen(`${youTop}
    ${T.secH("This week")}
    ${T.goal(2, 4, "Push, pull, legs on schedule.")}
    ${T.secH("Milestones")}
    ${T.lrow("50 sessions", "6 to go", { ic: "trophy" })}
    ${T.secH("Connected chat")}
    <section class="card">
      <span class="eyebrow-ic">${T.icon("link")}Connect</span>
      <h3>Use Tempo from Claude or ChatGPT</h3>
      <p>Add this address as a connector in your chat app.</p>
      <div class="j10-addr"><code>api.tempo.clupai.com/mcp</code><button class="btn sm" type="button">Copy</button></div>
    </section>
    ${T.lrow("Claude", "Not connected", { ic: "chat" })}
    ${T.lrow("ChatGPT", "Not connected", { ic: "chat" })}`, { tab: "you" });

  const consent = T.bare(`<div class="j10-consent">
    <span class="brand">${T.LOGO}Tempo</span>
    <h1>Claude wants to use your Tempo</h1>
    <div class="j10-who">${T.avatar("man")}<span>Theo, signed in with Google</span></div>
    <div class="j10-perm"><span class="pic">${T.icon("chart")}</span><div><b>See your workouts, plans and bests</b></div></div>
    <div class="j10-perm"><span class="pic">${T.icon("edit")}</span><div><b>Log sets and plan sessions</b></div></div>
    <div class="j10-perm muted-row"><span class="pic">${T.icon("lock")}</span><div><b>Never: delete your account, or see anyone else on your phone</b></div></div>
    <div class="j10-actions">
      ${T.btn("Allow", { block: true })}
      ${T.btn("Cancel", { kind: "ghost", block: true })}
      <p class="j10-foot">Disconnect any time in You.</p>
    </div>
  </div>`);

  const logChat = T.bare(`<div class="j10-chat">
    <header class="j10-chat-head">${T.icon("chat")}Chat</header>
    <div class="j10-chat-body">
      <p class="j10-user">bench 100x4, 100x4, 97.5x5</p>
      <p class="j10-asst">Logged 3 sets of bench press to Push A in Tempo.</p>
      <div class="j10-tool">
        <div class="j10-tool-head">${T.LOGO}<span>Bench press, 3 sets</span></div>
        <p>Top set 100 x 4</p>
        <button class="link" type="button">Undo</button>
      </div>
    </div>
    <div class="j10-chat-bar" aria-hidden="true">Message</div>
  </div>`);

  const draftChat = T.bare(`<div class="j10-chat">
    <header class="j10-chat-head">${T.icon("chat")}Chat</header>
    <div class="j10-chat-body">
      <p class="j10-user">plan my next 4 weeks, push pull legs, go easy on my knee</p>
      <p class="j10-asst">Here is a draft. Nothing is saved yet.</p>
      <div class="j10-tool">
        <b>Push, pull, legs, 4 weeks</b>
        <div class="meta">
          <span>12 sessions, 16 Nov to 13 Dec</span>
          <span>Back squat swapped for box squat (knee)</span>
          <span>Lunges removed (knee)</span>
        </div>
        <div class="acts">
          <button class="btn sm" type="button">Save to Tempo</button>
          <button class="btn sm ghost" type="button">Change something</button>
        </div>
      </div>
    </div>
    <div class="j10-chat-bar" aria-hidden="true">Message</div>
  </div>`);

  const homeMarked = T.screen(`${T.top({ title: "Hi,<br>Theo", streak: null, avatar: "man" })}
    <section class="card">
      <span class="eyebrow-ic">${T.icon("check")}Done today</span>
      <h3>Push A, 41 min</h3>
      <p>3 sets logged from chat</p>
      ${T.via("Claude", true)}
    </section>
    ${T.secH("Up next")}
    ${T.lrow("Monday, Pull A", "Planned in chat on Sunday", { chev: true })}
    <p style="margin:-6px 0 16px 0">${T.via("Claude", false)}</p>
    ${T.lrow("Wednesday, Legs, knee-friendly", "Box squat instead of back squat", { chev: true })}
    <p style="margin:-6px 0 0 0">${T.via("Claude", false)}</p>`, { tab: "home" });

  const conflict = T.bare(`${T.scroll(`${T.wkTop("Push A", "22:40", "")}
    <section class="wk-block"><div class="block-h"><div><h2>Bench press</h2>
      <p class="target">Plan <b>3 x 4 at 100 kg</b></p></div></div>
      ${T.set(1, 100, 4, { kind: "done" })}
      ${T.set(2, 100, 4, { kind: "done" })}
      ${T.set(3, 100, null, { kind: "next" })}</section>`, "wk-scroll")}
    ${T.sheet(`<h2>Two versions of set 2</h2>
      <p class="sheet-meta">You logged 100 x 4 here. Claude logged 100 x 5 a minute later.</p>
      ${T.lrow("Keep 100 x 4", "From this phone", { right: T.icon("check"), chev: false })}
      ${T.lrow("Keep 100 x 5", "From Claude", { chev: false })}
      ${T.lrow("Keep both as two sets", "", { chev: false })}
      ${T.btn("Save", { block: true })}`)}`);

  J({
    id: "chat", short: "Chat", theme: "bloom",
    title: "Training through Claude",
    who: "Theo logs from chat while he trains. What chat writes lands in Tempo, marked, and nothing big happens without his yes.",
    steps: [
      { label: "Connect a chat app", screen: connect, scroll: 330, note: "One address works in any chat app that supports connectors." },
      { label: "Say what it can do", screen: consent, note: "The consent page lists what chat can and cannot do, in plain words." },
      { label: "Log from chat", screen: logChat, note: "Chat confirms what it wrote in one line, with undo right there." },
      { label: "Big changes wait", screen: draftChat, note: "Anything bigger than a few sets is shown as a draft and saved only after a yes." },
      { label: "Marked where it lands", screen: homeMarked, note: "Everything chat wrote is labelled where it lands, and can be undone." },
      { label: "When they disagree", screen: conflict, note: "When the phone and chat disagree, Tempo asks instead of guessing." },
    ],
  });
})();
