/* Journey 13: the You tab. */
"use strict";
(function ()
{
  T.css(`
.j13-data { display: grid; gap: 18px; margin-top: 28px; }
    .j13-ms { display: grid; grid-template-columns: 1fr 1fr; gap: 22px 14px; margin-top: 22px; }
    .j13-ms .tile { display: grid; justify-items: center; text-align: center; gap: 10px; }
    .j13-ms .tile b { display: block; font-weight: 600; font-size: 14px; line-height: 1.25; }
    .j13-ms .tile small { display: block; font-size: 13px; color: var(--muted); line-height: 1.3; }
    .j13-ms .upcoming .medal { background: var(--surface); color: var(--muted); }
    .j13-ms .upcoming small:last-child { margin-top: 2px; }
  `);

  const badge = (name, ic, on = true) => `<button type="button" class="badge ${on ? "got" : ""}"><span class="medal">${T.icon(ic)}</span><small>${name}</small></button>`;

  const youTab = T.screen(`${T.top({ title: "Maya", sub: "Training since March", streak: null, avatar: "woman" })}
    ${T.secH("This week")}
    ${T.goal(2, 3, "Trained in 11 of the last 12 weeks.")}
    ${T.secH("Milestones", "See all")}
    <div class="badges">
      ${badge("First session", "star")}
      ${badge("10 sessions", "check")}
      ${badge("A full plan week", "calendar")}
    </div>
    ${T.lrow("Weekly receipts", "Every Sunday since March", { ic: "calendar" })}
    ${T.lrow("People and sharing", "1 person can see your plan", { ic: "heart" })}
    ${T.lrow("Connected chat", "Claude", { ic: "chat" })}
    ${T.lrow("Settings", "Units, text size, motion, theme", { ic: "edit" })}`, { tab: "you" });

  const milestones = T.bare(T.scroll(`${T.top({ title: "", streak: null, avatar: null, back: true })}
    <h1 style="font-size:42px;line-height:0.95;letter-spacing:-0.02em;margin-top:8px">Milestones</h1>
    <p style="margin-top:10px;font-size:15px;color:var(--muted)">Firsts and keeping at it. No points.</p>
    <div class="j13-ms">
      <div class="tile got"><span class="medal">${T.icon("star")}</span><b>First session</b><small>14 Mar</small></div>
      <div class="tile got"><span class="medal">${T.icon("check")}</span><b>10 sessions</b><small>9 Apr</small></div>
      <div class="tile got"><span class="medal">${T.icon("calendar")}</span><b>A full plan week</b><small>2 Jun</small></div>
      <div class="tile got"><span class="medal">${T.icon("bolt")}</span><b>First pull-up</b><small>21 Jul</small></div>
      <div class="tile got"><span class="medal">${T.icon("heart")}</span><b>Back at it</b><small>1 Sep</small></div>
      <div class="tile got"><span class="medal">${T.icon("trophy")}</span><b>50 sessions</b><small>20 Oct</small></div>
      <div class="tile upcoming"><span class="medal">${T.icon("trophy")}</span><b>100 sessions</b><small>38 to go</small></div>
      <div class="tile upcoming"><span class="medal">${T.icon("calendar")}</span><b>A year of Tempo</b><small>In March</small></div>
    </div>`));

  const goalSheet = T.screen(`${T.top({ title: "Maya", sub: "Training since March", streak: null, avatar: "woman" })}
    ${T.goal(2, 3, "Trained in 11 of the last 12 weeks.")}`, {
    tab: "you",
    overlay: T.sheet(`<h2>Your week goal</h2>
      <p class="sheet-meta">Resets every Monday. A missed week never wipes your record.</p>
      <span class="label">Sessions per week</span>
      <div class="opt-row">${T.opt("1")}${T.opt("2")}${T.opt("3", true)}${T.opt("4")}${T.opt("5")}${T.opt("6")}${T.opt("7")}</div>
      <span class="label">What counts</span>
      <div class="opt-row">${T.opt("Any workout", true)}${T.opt("Planned sessions only")}</div>
      ${T.toggle("Sunday receipt", "", true)}
      ${T.btn("Save", { block: true })}`),
  });

  const settings = T.bare(T.scroll(`${T.top({ title: "", streak: null, avatar: null, back: true })}
    <h1 style="font-size:42px;line-height:0.95;letter-spacing:-0.02em;margin-top:8px">Settings</h1>
    <span class="label">Units</span>
    <div class="opt-row">${T.opt("kg", true)}${T.opt("lb")}</div>
    ${T.toggle("Large text", "", false)}
    ${T.toggle("Calm motion", "Fewer animations", false)}
    ${T.toggle("Rest timer sound", "", true)}
    ${T.toggle("Timers on the lock screen", "", true)}
    <span class="label">Theme</span>
    <div class="themes">
      <button type="button" class="theme-tile" aria-pressed="true" style="--tb:#080c12;--tt:#f0f4fa;--ta:#4db8ff"><span class="sw"></span><span><b>Tide</b><small>Deep water</small></span></button>
      <button type="button" class="theme-tile" aria-pressed="false" style="--tb:#100a0c;--tt:#f9f1f3;--ta:#ff6d94"><span class="sw"></span><span><b>Bloom</b><small>Hot coral</small></span></button>
      <button type="button" class="theme-tile" aria-pressed="false" style="--tb:#0b0a12;--tt:#f4f2fb;--ta:#ab94ff"><span class="sw"></span><span><b>Aurora</b><small>Violet night</small></span></button>
      <button type="button" class="theme-tile" aria-pressed="false" style="--tb:#f6f0e8;--tt:#1d1612;--ta:#c43d1a"><span class="sw"></span><span><b>Dawn</b><small>Warm paper</small></span></button>
    </div>`));

  const syncSheet = T.bare(`${T.scroll(`${T.wkTop("Upper A", "12:20", "")}
    <section class="wk-block"><div class="block-h"><span class="block-art"><img class="ink" src="${T.img("pullup")}" alt=""></span>
      <div><h2>Pull-up</h2><p class="target">Plan <b>3 x 6</b></p></div></div>
      ${T.set(1, 0, 7, { bw: true, kind: "done" })}${T.set(2, 0, 6, { bw: true, kind: "done" })}${T.set(3, 0, null, { bw: true, kind: "next" })}</section>`, "wk-scroll")}
    ${T.sheet(`<h2>3 sets waiting</h2>
      <p class="sheet-meta">No signal here. They save the moment you are back online.</p>
      ${T.lrow("Bench press, set 3", "82.5 x 4, 2 min ago", { ic: "wifi" })}
      ${T.lrow("Pull-up, set 1", "BW x 7, 1 min ago", { ic: "wifi" })}
      ${T.lrow("Pull-up, set 2", "BW x 6, just now", { ic: "wifi" })}
      <p style="margin-top:14px;font-size:14px;color:var(--muted)">Last synced 18:02</p>
      ${T.btn("Try now", { kind: "ghost" })}`)}`);

  const yourData = T.bare(T.scroll(`${T.top({ title: "", streak: null, avatar: null, back: true })}
    <h1 style="font-size:42px;line-height:0.95;letter-spacing:-0.02em;margin-top:8px">Your data</h1>
    <div class="j13-data">
    ${T.lrow("Export everything", "CSV or JSON, every set since March", { ic: "note", right: T.icon("arrow"), chev: false })}
    ${T.lrow("Claude", "Can log and plan. Connected 2 Nov.", { ic: "chat", right: '<button type="button" class="link">Disconnect</button>', chev: false })}
    ${T.lrow('<span style="color:var(--danger)">Delete account</span>', "Deletes everything after 7 days. You can cancel until then.", { ic: "x", chev: false })}
    </div>
    <p style="margin-top:32px;font-size:14px;color:var(--muted)">Tempo never sells or shares your training.</p>`));

  J({
    id: "you", short: "You", theme: "tide",
    title: "You: milestones, settings and your data",
    who: "Everything about Maya rather than today's session lives in one tab.",
    steps: [
      { label: "The You tab", screen: youTab, note: "One tab for the person: goal, milestones, receipts, people, chat and settings." },
      { label: "Milestones", screen: milestones, note: "Milestones mark firsts and consistency; upcoming ones say plainly how to earn them." },
      { label: "Your week goal", screen: goalSheet, note: "The goal is Maya's number; changing it never resets the record." },
      { label: "Settings", screen: settings, note: "Units, text size, motion and theme are per person and apply at once." },
      { label: "Waiting to sync", screen: syncSheet, note: "Offline sets are listed, never hidden, until the server has them." },
      { label: "Your data", screen: yourData, note: "Export, disconnect and delete are one screen away, in plain words." },
    ],
  });
})();
