/* Journey 11: one phone, a few people. */
"use strict";
(function ()
{
  T.css(`
    .j11-pin { padding: calc(var(--safe-t) + 48px) var(--gutter) calc(var(--safe-b) + 28px); display: flex; flex-direction: column; align-items: center; text-align: center; min-height: 100%; }
    .j11-pin .avatar { width: 88px; height: 88px; margin-bottom: 18px; }
    .j11-pin h2 { font: 600 32px/1 var(--font-display); letter-spacing: -0.02em; }
    .j11-dots { display: flex; gap: 14px; margin: 28px 0 32px; }
    .j11-dots i { width: 14px; height: 14px; border-radius: 50%; background: var(--surface-3); }
    .j11-dots i.on { background: var(--text); }
    .j11-pad { display: grid; grid-template-columns: repeat(3, 1fr); gap: 14px; width: min(100%, 280px); }
    .j11-pad button { min-height: 64px; min-width: 64px; border-radius: 50%; background: var(--surface-2); font: 600 26px/1 var(--font-display); color: var(--text); }
    .j11-pad .blank { visibility: hidden; pointer-events: none; }
    .j11-pad .back { color: var(--muted); }
    .j11-share .lrow.ic { grid-template-columns: 44px 1fr auto; }
    .j11-share .lrow .pic .avatar { width: 44px; height: 44px; }
    .poster.j11-plain .poster-name { font-size: 44px; }
  `);

  const picker = T.bare(`<section class="who">
    <h1>Who's<br>training?</h1>
    <div class="stage">
      <button type="button" class="poster j11-plain" data-theme="dawn" style="--pa:var(--accent);--po:var(--on-accent);--pf:var(--ink-on)">
        <span class="poster-name">June</span>
        <span class="poster-art"><img class="ink" src="${T.img("older")}" alt=""></span>
      </button>
      <button type="button" class="poster j11-plain" data-theme="aurora" style="--pa:var(--accent);--po:var(--on-accent);--pf:var(--ink-on)">
        <span class="poster-name">Sam</span>
        <span class="poster-art"><img class="ink" src="${T.img("nb")}" alt=""></span>
      </button>
      <button type="button" class="poster add j11-plain">
        ${T.icon("plus")}
        <span class="poster-name">Add<br>someone</span>
      </button>
    </div>
    <button type="button" class="link">Manage people</button>
  </section>`);

  const addPerson = T.bare(T.scroll(`${T.top({ title: "", streak: null, avatar: null, back: true })}
    <h1 style="font-size:42px;line-height:0.95;letter-spacing:-0.02em;margin-top:8px">Add someone</h1>
    <label class="label" for="j11-name">Name</label>
    <input class="input" id="j11-name" value="Sam" aria-label="Name" autocomplete="off">
    <span class="label">Pronouns</span>
    <div class="opt-row">${T.opt("She/her")}${T.opt("He/him")}${T.opt("They/them", true)}${T.opt("Just my name")}</div>
    <span class="label">Figure</span>
    <div class="avatars">
      <button type="button" aria-label="Woman portrait" aria-pressed="false">${T.avatar("woman")}</button>
      <button type="button" aria-label="Man portrait" aria-pressed="false">${T.avatar("man")}</button>
      <button type="button" aria-label="Non-binary portrait" aria-pressed="true">${T.avatar("nb")}</button>
      <button type="button" aria-label="Older portrait" aria-pressed="false">${T.avatar("older")}</button>
    </div>
    ${T.toggle("Lock with a PIN", "", true)}
    <p style="margin-top:18px;font-size:14px;color:var(--muted)">Sam can claim this profile with their own Google sign-in later.</p>`, "ob-scroll")
    + T.foot(T.btn("Add Sam", { block: true })));

  const pinSwitch = T.bare(`<div class="j11-pin">
    ${T.avatar("nb")}
    <h2>Sam</h2>
    <div class="j11-dots" role="img" aria-label="PIN entry, 2 of 4 digits"><i class="on"></i><i class="on"></i><i></i><i></i></div>
    <div class="j11-pad">
      <button type="button" aria-label="1">1</button><button type="button" aria-label="2">2</button><button type="button" aria-label="3">3</button>
      <button type="button" aria-label="4">4</button><button type="button" aria-label="5">5</button><button type="button" aria-label="6">6</button>
      <button type="button" aria-label="7">7</button><button type="button" aria-label="8">8</button><button type="button" aria-label="9">9</button>
      <span class="blank" aria-hidden="true"></span><button type="button" aria-label="0">0</button>
      <button type="button" class="back" aria-label="Delete digit">${T.icon("back")}</button>
    </div>
    <button type="button" class="link" style="margin-top:28px">Forgot PIN? Ask June</button>
  </div>`);

  const claimProfile = T.screen(`${T.top({ title: "You", streak: null, avatar: "nb" })}
    <section class="card">
      <span class="eyebrow-ic">${T.icon("link")}On June's tablet</span>
      <h3>Take Tempo with you</h3>
      <p>Sign in with Google to use your profile on your own phone. Your history comes with you.</p>
      ${T.btn("Continue with Google", { ic: "google" })}
      <p style="margin-top:14px;font-size:14px;color:var(--muted)">June will no longer manage this profile.</p>
    </section>
    ${T.secH("This week")}
    ${T.goal(1, 3, "One done this week.")}`, { tab: "you" });

  const sharing = T.bare(T.scroll(`${T.top({ title: "", streak: null, avatar: "older", back: true })}
    <h1 style="font-size:42px;line-height:0.95;letter-spacing:-0.02em;margin-top:8px">Sharing</h1>
    <p style="margin-top:10px;font-size:15px;color:var(--muted)">Who can see your training</p>
    <div class="j11-share" style="margin-top:22px">
      <div class="lrow ic"><span class="pic">${T.avatar("P")}</span><span><b>Priya, physio</b><small>Sees your plan and history. Cannot edit.</small></span>
        <button class="toggle" type="button" role="switch" aria-checked="true" aria-label="Share with Priya"></button></div>
      <div class="lrow ic"><span class="pic">${T.avatar("D")}</span><span><b>Dan, your son</b><small>Sees this week's sessions</small></span>
        <button class="toggle" type="button" role="switch" aria-checked="true" aria-label="Share with Dan"></button></div>
      <div class="lrow ic"><span class="pic">${T.avatar("nb")}</span><span><b>Sam</b><small>Nothing shared</small></span>
        <button class="toggle" type="button" role="switch" aria-checked="false" aria-label="Share with Sam"></button></div>
    </div>
    ${T.btn("Invite someone", { kind: "ghost", ic: "plus" })}
    <p style="margin-top:18px;font-size:14px;color:var(--muted)">They see only what you allow. Stop any time.</p>`));

  const backJune = T.screen(`${T.top({ title: "Morning,<br>June", streak: null, avatar: "older" })}
    <section class="field today">
      <h2>Full body, gentle</h2>
      <p class="today-meta">4 moves, about 35 minutes</p>
      <div class="today-art"><img class="ink" src="${T.img("swing")}" alt=""></div>
      ${T.btn("Start", { kind: "onfield", ic: "arrow" })}
    </section>
    ${T.secH("This week")}
    ${T.goal(1, 2, "Trained in 9 of the last 12 weeks.")}
    ${T.toast("check", "Switched to June", "Sam's profile is locked again")}`, { tab: "home" });

  J({
    id: "people", short: "People", theme: "dawn",
    title: "One phone, a few people",
    who: "June shares a tablet with her grandchild Sam. Each has a private profile, and nobody sees anyone else's numbers.",
    steps: [
      { label: "Who's training?", screen: picker, note: "The picker shows names and faces only. No stats, no rankings." },
      { label: "Add someone", screen: addPerson, note: "Anyone can be set up in seconds; a PIN keeps a profile private on a shared phone." },
      { label: "PIN to switch", screen: pinSwitch, theme: "aurora", note: "Switching person takes a PIN, so a shared phone stays private." },
      { label: "Make it yours", screen: claimProfile, theme: "aurora", note: "A profile made by someone else can be claimed later, history and all." },
      { label: "Choose who sees", screen: sharing, note: "Sharing is opt-in per person, read-only, and can be stopped any time." },
      { label: "Back to June", screen: backJune, note: "Each person gets their own home, theme and goal; switching back locks the last one." },
    ],
  });
})();
