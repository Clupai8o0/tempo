/* Journey 06: coming back after a long gap, without a broken-streak scene. */
"use strict";
(function ()
{
  T.css(`
    .j06-goal { margin-top: 32px; }
    .j06-large .set .step output { font-size: 25px; }
    .j06-large .set .step output small { font-size: 12px; }
    .j06-large .set .n { font-size: 16px; }
    .j06-large .lrow b { font-size: 17px; }
    .j06-large .lrow small { font-size: 15px; }
    .j06-large .hint { font-size: 15px; }
    .j06-hold { display: grid; justify-items: center; gap: 18px; padding: 20px 0 4px; }
    .j06-ring { position: relative; width: 190px; height: 190px; }
    .j06-ring svg { width: 100%; height: 100%; transform: rotate(-90deg); }
    .j06-ring circle { fill: none; stroke-width: 7; }
    .j06-ring .j06-hold-trk { stroke: var(--surface-2); }
    .j06-ring .j06-hold-arc { stroke: var(--accent); stroke-linecap: round; stroke-dasharray: 390; stroke-dashoffset: 105; }
    .j06-hold-num { position: absolute; inset: 0; display: grid; place-content: center; justify-items: center; gap: 8px; text-align: center; }
    .j06-hold-num b { font: 600 60px/0.9 var(--font-display); letter-spacing: -0.03em; font-variant-numeric: tabular-nums; }
    .j06-hold-num span { font-size: 14px; color: var(--muted); }
    .j06-hold-actions { display: flex; gap: 10px; }
    .j06-done { display: flex; align-items: center; gap: 8px; margin: 0 0 4px 26px; font-size: 14px; color: var(--muted); }
    .j06-done .icon { color: var(--success); }
    .j06-sum .big { margin-top: 44px; font-size: 96px; }
    .j06-fact { margin-top: 24px; font-size: 15px; line-height: 1.45; color: var(--muted); }
    .j06-fact b { font-weight: 600; color: var(--text); }
  `);

  const home = T.screen(`${T.top({ title: "Morning,<br>June", sub: "Wednesday 11 November", streak: null, avatar: "older" })}
    <section class="card">
      <span class="eyebrow-ic">${T.icon("sun")}Welcome back</span>
      <h3>Your last session was Monday 26 October.</h3>
      <p>Full body, gentle. 4 exercises, 35 minutes.</p>
      ${T.btn("Ease back in, lighter loads", { block: true })}
      ${T.btn("Copy last time's loads", { kind: "ghost", block: true })}
    </section>
    <div class="j06-goal">${T.goal(0, 2, "Your week goal stays at 2. No catching up.")}</div>`, { tab: "home" });

  const preview = T.screen(`${T.top({ title: "Ease back in", sub: "About 80% of last time. Reps the same. Change any line.", streak: null, avatar: null, back: true })}
    ${T.lrow("Kettlebell swing", "12 kg. Last time 16", { pic: "swing" })}
    ${T.lrow("Goblet squat", "8 kg. Last time 10", { pic: "squat" })}
    ${T.lrow("Seated press", "6 kg. Last time 8", { pic: "press" })}
    ${T.lrow("Hip stretch", "2 x 30 seconds each side", { pic: "stretch" })}
    <div style="margin-top:24px">${T.btn("Start, about 35 minutes", { block: true })}</div>`);

  const logging = T.bare(`${T.scroll(`${T.wkTop("Ease back in", "04:12", "")}
    <section class="wk-block"><div class="block-h"><span class="block-art"><img class="ink" src="${T.img("swing")}" alt=""></span>
      <div><h2>Kettlebell swing</h2><p class="target">Plan <b>3 x 10 at 12 kg</b></p><p class="hint">Lighter than last time, on purpose.</p></div></div>
      ${T.set(1, 12, 10, { kind: "done" })}${T.set(2, 12, 10, { kind: "next" })}${T.set(3, 12, null)}
    </section>
    <p class="hint">Records stay quiet today. This is a return session.</p>
    ${T.secH("Up next")}
    ${T.lrow("Goblet squat", "8 kg x 10", { pic: "squat" })}`, "wk-scroll j06-large")}
    ${T.rest("1:30", "12 x 10")}
    ${T.foot(`<button class="btn block">Finish, 1 set logged</button>`)}`);

  const hold = T.bare(`${T.scroll(`${T.wkTop("Ease back in", "09:40", "")}
    <section class="wk-block"><div class="block-h"><span class="block-art"><img class="ink" src="${T.img("stretch")}" alt=""></span>
      <div><h2>Hip stretch</h2><p class="target">Plan <b>2 x 30 seconds each side</b></p></div></div>
      <div class="j06-done">${T.icon("check", "sm")}Right side, 30 seconds</div>
      <div class="j06-hold"><div class="j06-ring">
        <svg viewBox="0 0 140 140" aria-hidden="true"><circle class="j06-hold-trk" cx="70" cy="70" r="62"/><circle class="j06-hold-arc" cx="70" cy="70" r="62"/></svg>
        <div class="j06-hold-num"><b>0:22</b><span>Left side, 30 seconds</span></div></div>
        <div class="j06-hold-actions">${T.btn("Pause", { kind: "sm" })}${T.btn("Done", { kind: "sm ghost" })}</div></div>
      <p class="hint">A sound plays at the end.</p>
    </section>`, "wk-scroll j06-large")}
    ${T.foot(`<button class="btn block">Finish, 1 hold logged</button>`)}`);

  const back = T.bare(T.scroll(`<div class="summary j06-sum">
    <img class="sum-art ink" src="${T.img("swing")}" alt="">
    <h1>Good to have you back, June.</h1>
    <div class="big">1</div>
    <p class="sum-unit">of 2 this week</p>
    <div class="unlock"><span class="medal">${T.icon("heart")}</span><div><b>Milestone: Back at it</b><small>For coming back after two weeks or more.</small></div></div>
    <p class="j06-fact">Trained in <b>9 of the last 12 weeks</b>. Breaks happen.</p>
    ${T.btn("Done", { block: true })}</div>`, "sum-scroll"));

  const cells = [
    "on lite", "", "", "on", "", "", "",
    "on", "", "", "on lite", "", "", "",
    "on", "", "", "", "", "", "",
    "", "", "", "", "", "", "",
    "", "", "on today-d", "future", "future", "future", "future",
  ];

  const week = T.screen(`${T.top({ title: "Progress", streak: null, avatar: "older" })}
    <p class="statement"><b>One session</b> this week, after a 16-day break. Breaks happen; the year is what counts.</p>
    ${T.secH("Training days", "October to November")}
    <div class="heat-h" aria-hidden="true">${["M", "T", "W", "T", "F", "S", "S"].map(d => `<span>${d}</span>`).join("")}</div>
    <div class="heat">${cells.map(c => `<i class="${c}"></i>`).join("")}</div>
    <div class="heat-key"><span><i class="lite"></i>Light day</span><span><i></i>Heavy day</span></div>`, { tab: "progress" });

  J({
    id: "coming-back", short: "Coming back", theme: "dawn",
    title: "Coming back after a gap",
    who: "June has not trained for 16 days. The app welcomes her back without a broken-streak scene.",
    steps: [
      { label: "Home after a gap", screen: home, note: "The gap is named plainly, with no lost-streak drama." },
      { label: "Ease back in", screen: preview, note: "The plan scales itself, and June can change any line." },
      { label: "Gentle logging", screen: logging, note: "Return sessions do not chase records, and June uses large text." },
      { label: "A timed hold", screen: hold, note: "Holds log seconds, with a big timer and a sound at the end." },
      { label: "Welcome back", screen: back, note: "Coming back is a milestone; the long-run record counts the gap." },
      { label: "Your week, plainly", screen: week, note: "Progress says what happened in one calm sentence." },
    ],
  });
})();
