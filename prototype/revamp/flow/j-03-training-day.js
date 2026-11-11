/* Journey 03: a normal training day. Reference journey: other files follow its shape. */
"use strict";
(function ()
{
  const top = (t, s) => T.top({ title: t, sub: s, streak: null, avatar: "woman" });

  const home = T.screen(`${top("Morning,<br>Maya", "Wednesday 11 November")}
    <section class="field today">
      <h2>Upper A</h2>
      <p class="today-meta">From your plan. 4 exercises, about 45 minutes</p>
      <div class="today-art"><img class="ink" src="${T.img("pullup")}" alt=""></div>
      ${T.btn("Start workout", { kind: "onfield", ic: "arrow" })}
    </section>
    <p class="today-list">Bench press, Pull-up, Seated dumbbell press, Cable row</p>
    ${T.secH("This week")}
    ${T.goal(1, 3, "Trained in 11 of the last 12 weeks.")}
    ${T.secH("Up next")}
    ${T.lrow("Friday, Lower B", "Back squat, Romanian deadlift, Hip thrust", { pic: "squat" })}`, { tab: "home" });

  const start = T.bare(`${T.scroll(`${T.wkTop("Upper A", "00:04", "")}
    <section class="wk-block"><div class="block-h"><div><h2>Bench press</h2>
      <p class="target">Plan <b>3 x 5 at 82.5 kg</b></p><p class="hint">Last time 80 x 5, 5, 4</p></div></div>
      ${T.set(1, 82.5, null, { kind: "next" })}${T.set(2, 82.5, null)}${T.set(3, 82.5, null)}
      <button class="link" style="margin:6px 0 0 26px">Add a warm-up set</button></section>
    <section class="wk-block"><div class="block-h"><span class="block-art"><img class="ink" src="${T.img("pullup")}" alt=""></span>
      <div><h2>Pull-up</h2><p class="target">Plan <b>3 x 6</b></p></div></div>
      ${T.set(1, 0, null, { bw: true })}${T.set(2, 0, null, { bw: true })}${T.set(3, 0, null, { bw: true })}</section>`, "wk-scroll")}
    ${T.foot(`<button class="btn block" disabled>Tick a set to finish</button>`)}`);

  const pr = T.bare(`${T.scroll(`${T.wkTop("Upper A", "08:41", "")}
    <section class="wk-block"><div class="block-h"><div><h2>Bench press</h2>
      <p class="target">Plan <b>3 x 5 at 82.5 kg</b></p></div></div>
      ${T.set(1, 82.5, 5, { kind: "pr" })}${T.prline("82.5 kg x 5, a new best.", "Previous 80, in March.")}
      ${T.set(2, 82.5, null, { kind: "next" })}${T.set(3, 82.5, null)}</section>
    <section class="wk-block"><div class="block-h"><span class="block-art"><img class="ink" src="${T.img("pullup")}" alt=""></span>
      <div><h2>Pull-up</h2><p class="target">Plan <b>3 x 6</b></p></div></div></section>`, "wk-scroll")}
    ${T.rest("2:14", "82.5 x 5")}
    ${T.foot(`<button class="btn block">Finish, 1 set logged</button>`)}`);

  const add = T.bare(`${T.scroll(`${T.wkTop("Upper A", "31:02", "")}
    <section class="wk-block"><div class="block-h"><div><h2>Cable row</h2><p class="target">Plan <b>3 x 10 at 45 kg</b></p></div></div>
      ${T.set(1, 45, 10, { kind: "done" })}${T.set(2, 45, 10, { kind: "done" })}${T.set(3, 45, 10, { kind: "done" })}</section>`, "wk-scroll")}
    ${T.sheet(`<h2>Add an exercise</h2><p class="sheet-meta">Off plan is fine. It logs like any other.</p>
      <label class="search" style="margin-top:18px">${T.icon("search")}<input placeholder="Search 812 exercises" aria-label="Search"></label>
      ${T.secH("Done with this plan before")}
      ${T.lrow("Dumbbell curl", "Last time 12 kg x 12", { ic: "dumbbell", right: T.icon("plus") })}
      ${T.lrow("Face pull", "Last time 20 kg x 15", { ic: "dumbbell", right: T.icon("plus") })}
      ${T.lrow("Seated dumbbell press", "Seated friendly", { pic: "press", right: T.icon("plus") })}`)}`);

  const finish = T.bare(T.scroll(`<div class="summary">
    <img class="sum-art ink" src="${T.img("squat")}" alt="">
    <h1>Upper A,<br>done.</h1>
    <div class="big" style="font-size:92px">82.5</div>
    <p class="sum-unit">kg bench, your best. Up 2.5 since March.</p>
    <dl class="sum-stats"><div><dt>Time</dt><dd>48<small>min</small></dd></div><div><dt>Sets</dt><dd>14</dd></div><div><dt>Volume</dt><dd>6.2k<small>kg</small></dd></div></dl>
    <div class="unlock"><span class="medal" style="background:var(--accent);color:var(--on-accent)">${T.icon("calendar")}</span><div><b>2 of 3 this week</b><small>One more by Sunday meets your week goal.</small></div></div>
    <label class="label">How did it feel?</label>
    <div class="opt-row">${T.opt("Easy")}${T.opt("Good", true)}${T.opt("Hard")}${T.opt("Add a note")}</div>
    ${T.btn("Done", { block: true })}</div>`, "sum-scroll"));

  const after = T.screen(`${top("Nice work,<br>Maya", "Wednesday 11 November")}
    <section class="card" style="display:grid;grid-template-columns:1fr auto;gap:16px;align-items:center">
      <div><span class="eyebrow-ic">${T.icon("check")}Done today</span><h3>Upper A, 48 min</h3><p>Bench 82.5 kg x 5, a new best</p></div>
      ${T.icon("chevron")}</section>
    ${T.secH("This week")}
    ${T.goal(2, 3, "One more by Sunday. Friday is planned.")}
    <div class="week" style="margin-top:22px">${["M", "T", "W", "T", "F", "S", "S"].map((d, i) => `<span class="${i === 0 || i === 2 ? "on" : ""} ${i === 2 ? "today-d" : ""}"><i></i>${d}</span>`).join("")}</div>
    ${T.secH("Up next")}
    ${T.lrow("Friday, Lower B", "Back squat, Romanian deadlift, Hip thrust", { pic: "squat" })}`, { tab: "home" });

  J({
    id: "training-day", short: "Training day", theme: "tide",
    title: "A normal training day",
    who: "Maya, three sessions a week from a plan. The loop that has to take seconds: open, start, tick, rest, finish.",
    steps: [
      { label: "Home shows today's plan", screen: home, note: "A week goal that resets each Monday. Rest days never count against it." },
      { label: "Prescribed rows", screen: start, note: "Load is filled from the plan, reps stay empty until done. Last time sits under the name." },
      { label: "A new best, named", screen: pr, note: "The PR line names the old number. Rest starts by itself and shows the next set's target." },
      { label: "Off plan is fine", screen: add, note: "Add any exercise mid-session. Recent ones first, one tap to add." },
      { label: "Finish card", screen: finish, note: "One number worth keeping, the week goal, and a one-tap feel rating." },
      { label: "Home, updated", screen: after, note: "Today is done, the goal moved, Friday is next." },
    ],
  });
})();
