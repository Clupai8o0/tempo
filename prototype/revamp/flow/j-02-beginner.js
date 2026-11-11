/* Journey 02: Sam's first workout in the gym. */
"use strict";
(function ()
{
  T.css(`
.j02-cues { counter-reset: cue; margin: 22px 0 24px; gap: 18px; }
.j02-cues li::before { font: 600 44px/1 var(--font-display); color: var(--text); letter-spacing: -0.03em; }
.j02-start .hint { margin-top: 16px; font-size: 15px; }
.j02-note { margin: -2px 0 10px 26px; font-size: 14px; font-weight: 600; color: var(--muted); }
.j02-swap-tag { display: inline-block; margin-top: 4px; font-size: 13px; font-weight: 600; color: var(--accent); }
`);

  const preview = T.bare(`${T.scroll(`<header style="display:flex;align-items:center;min-height:48px;margin-bottom:8px">
    <button class="icon-btn" aria-label="Back">${T.icon("back")}</button></header>
    <h1>Full body, easy</h1>
    <p class="j02-start hint">4 moves, about 30 minutes. Light weights, learn the shapes.</p>
    ${T.lrow("Goblet squat", "3 x 8, light. Why: strong legs and balance.", { pic: "squat" })}
    ${T.lrow("Push-up", "3 x as many as feel good. Why: chest and core.", { pic: "pushup" })}
    ${T.lrow("Kettlebell swing", "2 x 10. Why: hips and posture.", { pic: "swing" })}
    ${T.lrow("Band row", "3 x 12. Why: back and arms.", { pic: "bandrow" })}`, "")}
    ${T.foot(T.btn("Start", { block: true }))}`);

  const how = T.bare(`${T.scroll(`${T.wkTop("Full body, easy", "00:00", "")}
    <section class="wk-block"><div class="block-h"><div><h2>Goblet squat</h2><p class="target">3 x 8, light</p></div></div>
    ${T.set(1, 8, null, { kind: "next" })}</section>`, "wk-scroll")}
    ${T.sheet(`<div class="sheet-art"><img class="ink" src="${T.img("squat")}" alt=""></div>
    <h2>Goblet squat</h2><p class="sheet-meta">Legs and glutes. One dumbbell or kettlebell.</p>
    <ol class="cues j02-cues"><li>Feet shoulder width, weight at your chest.</li>
    <li>Sit hips back and down, chest tall.</li>
    <li>Knees follow toes, heels stay down.</li>
    <li>Stand up and squeeze glutes at the top.</li></ol>
    <button class="btn block ghost">Swap for something else</button>`)}`);

  const firstSet = T.bare(`${T.scroll(`${T.wkTop("Full body, easy", "02:10", "")}
    <section class="wk-block"><div class="block-h"><span class="block-art"><img class="ink" src="${T.img("squat")}" alt=""></span>
      <div><h2>Goblet squat</h2><p class="target">3 x 8, light</p><p class="hint">Pick a weight you could lift 12 times.</p></div></div>
      ${T.set(1, 8, 8, { kind: "done" })}${T.set(2, 8, 8, { kind: "next" })}${T.set(3, 8, null)}
      <p class="j02-note">First time logged. This becomes your starting point.</p></section>`, "wk-scroll")}
    ${T.rest("0:48", "8 x 8")}
    ${T.foot(`<button class="btn block">Finish, 1 set logged</button>`)}`);

  const swap = T.bare(`${T.scroll(`${T.wkTop("Full body, easy", "18:22", "")}
    <section class="wk-block"><div class="block-h"><span class="block-art"><img class="ink" src="${T.img("bandrow")}" alt=""></span>
      <div><h2>Band row</h2><p class="target">3 x 12</p></div></div></section>`, "wk-scroll")}
    ${T.sheet(`<h2>Swap Band row</h2><p class="sheet-meta">Same muscles, what you have nearby.</p>
    ${T.lrow("Cable row", "Cable", { ic: "dumbbell" })}
    ${T.lrow("Dumbbell row", "One dumbbell", { ic: "dumbbell" })}
    <div>${T.lrow("Seated band row", "Seated friendly", { pic: "bandrow" })}<span class="j02-swap-tag">Keeps your plan</span></div>`)}`);

  const finish = T.bare(T.scroll(`<div class="summary">
    <img class="sum-art ink" src="${T.img("pushup")}" alt="">
    <h1>First one, done.</h1>
    <div class="big" style="font-size:92px">4</div>
    <p class="sum-unit">exercises learned today</p>
    <dl class="sum-stats"><div><dt>Time</dt><dd>31<small>min</small></dd></div><div><dt>Sets</dt><dd>11</dd></div></dl>
    <div class="unlock"><span class="medal" style="background:var(--accent);color:var(--on-accent)">${T.icon("star")}</span><div><b>Milestone: First session</b><small>The first of many. It is on your shelf in You.</small></div></div>
    <label class="label">How did it feel?</label>
    <div class="opt-row">${T.opt("Easy")}${T.opt("Good", true)}${T.opt("Hard")}</div>
    ${T.btn("Done", { block: true })}</div>`, "sum-scroll"));

  const next = T.screen(`${T.top({ title: "Nice start, Sam", sub: "Wednesday 11 November", streak: null, avatar: "nb" })}
    <section class="card"><span class="eyebrow-ic">${T.icon("check")}Done today</span><h3>Full body, easy</h3><p>Next time: same moves, a little more on the squat.</p></section>
    ${T.goal(1, 3, "Two more this week. Any days you like.")}
    ${T.secH("Suggested next")}
    ${T.lrow("Thursday, Full body, easy", "Goblet squat goes to 10 kg", { pic: "squat" })}`, { tab: "home" });

  J({
    id: "beginner", short: "First workout", theme: "aurora",
    title: "A beginner's first workout",
    who: "Sam has never trained in a gym. The app has to teach without lecturing, and make one easy session feel like a win.",
    steps: [
      { label: "Session preview", screen: preview, note: "The preview shows what and why before anything starts." },
      { label: "How it's done", screen: how, note: "Cues are four short lines, readable mid-set." },
      { label: "First set", screen: firstSet, note: "On a first-ever exercise there is no PR, just a starting point." },
      { label: "Machine taken? Swap", screen: swap, note: "A swap keeps the pattern and suggests the same effort." },
      { label: "Finish", screen: finish, note: "The first milestone rewards showing up, not a number." },
      { label: "What's next", screen: next, note: "The app proposes the next step from how it felt." },
    ],
  });
})();
