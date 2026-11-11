/* Journey 05: a short session in a busy gym. The plan bends instead of breaking. */
"use strict";
(function ()
{
  T.css(`
    .j05-hist { display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; margin: 4px 0 8px; }
    .j05-hist > div { display: grid; grid-template-rows: 54px auto auto; gap: 4px; justify-items: center; }
    .j05-hist i { align-self: end; width: 100%; max-width: 34px; height: var(--h); border-radius: 6px 6px 2px 2px; background: var(--surface-2); }
    .j05-hist .best i { background: var(--accent); }
    .j05-hist b { font: 600 14px/1 var(--font-display); font-variant-numeric: tabular-nums; }
    .j05-hist b small { font: 500 12px var(--font-sans); color: var(--muted); }
    .j05-hist span { font-size: 12px; color: var(--muted); }
    .j05-hist .best b { color: var(--accent); }
    .j05-suggest { margin-top: 16px; padding: 14px 16px; border-radius: var(--r-lg); background: var(--surface); }
    .j05-suggest p { font-size: 14px; line-height: 1.4; color: var(--text-2); }
    .j05-suggest-actions { display: flex; gap: 8px; margin-top: 12px; }
    .j05-superset { padding-top: 22px; }
    .j05-sup-head { margin-bottom: 22px; }
    .j05-sup-head .eyebrow-ic { margin-bottom: 4px; }
    .j05-ex { margin-bottom: 26px; }
    .j05-exhead { display: grid; grid-template-columns: 38px 1fr; gap: 12px; align-items: center; min-height: 56px; margin-bottom: 12px; }
    .j05-exhead h2 { font-size: 25px; }
    .j05-tag { width: 38px; height: 38px; border-radius: 50%; display: grid; place-items: center; background: var(--surface-2); font: 600 13px/1 var(--font-display); color: var(--text-2); }
    .j05-superset .hint { margin-top: 2px; }
    .j05-sync { display: inline-flex; align-items: center; gap: 6px; min-height: 34px; padding: 0 12px; border-radius: var(--r-pill); background: var(--surface-2); font-size: 13px; font-weight: 600; color: var(--text-2); white-space: nowrap; }
    .j05-sync .icon { color: var(--muted); }
    .j05-offline .wk-top { grid-template-columns: 44px 1fr auto; }
    .j05-swap .rest { top: 470px; bottom: auto; z-index: 45; }
    .j05-drop { display: flex; flex-wrap: wrap; align-items: center; gap: 4px 10px; margin-top: 20px; font-size: 15px; line-height: 1.4; color: var(--text-2); }
    .j05-drop button { min-width: 44px; min-height: 44px; font-size: 15px; font-weight: 600; color: var(--text); text-decoration: underline; text-decoration-color: var(--muted); text-underline-offset: 4px; }
  `);

  const top = T.top({ title: "Afternoon,<br>Theo", sub: "Wednesday 11 November", streak: null, avatar: "man" });

  const time = T.screen(`${top}
    <section class="field today">
      <h2>Push A</h2>
      <p class="today-meta">From your plan. 4 lifts, about 60 minutes</p>
      <div class="today-art"><img class="ink" src="${T.img("pushup")}" alt=""></div>
      ${T.btn("Start workout", { kind: "onfield", ic: "arrow" })}
    </section>
    <p class="today-list">Bench press, Incline press, Overhead press, Pull-up</p>`, {
    tab: "home",
    overlay: T.sheet(`<h2>Start Push A</h2>
      <span class="label">How long have you got?</span>
      <div class="opt-row">${T.opt("Full, 60 min")}${T.opt("45 min")}${T.opt("25 min", true)}</div>
      <p class="sheet-meta">25 minutes keeps the three lifts that matter.</p>
      <span class="label">What changes</span>
      ${T.lrow("Bench press", "3 sets of 4, kept", { right: T.icon("check", "sm"), chev: false })}
      ${T.lrow("<span class='muted'><s>Incline press</s></span>", "Cut, it moves to Friday", { right: '<span class="muted">Cut</span>', chev: false })}
      ${T.lrow("Overhead press and pull-up", "Superset, 3 sets each, kept", { right: T.icon("check", "sm"), chev: false })}
      <div style="margin-top:20px">${T.btn("Start, 25 minutes", { block: true, ic: "arrow" })}</div>`),
  });

  const superset = T.bare(`${T.scroll(`${T.wkTop("Push A, 25 min", "13:30", "")}
    <section class="wk-block j05-superset">
      <div class="j05-sup-head"><span class="eyebrow-ic">${T.icon("swap")}Superset, alternate</span>
        <p class="hint">Two moves back to back. Rest 1:40 after both.</p></div>
      <div class="j05-ex">
        <div class="j05-exhead"><span class="j05-tag">A1</span><div><h2>Overhead press</h2><p class="target">Plan <b>3 x 6 at 50 kg</b></p></div></div>
        ${T.set(1, 50, 6, { kind: "done" })}${T.set(2, 50, 6, { kind: "next" })}${T.set(3, 50, 6)}
      </div>
      <div class="j05-ex">
        <div class="j05-exhead"><span class="j05-tag">A2</span><div><h2>Pull-up</h2><p class="target">Plan <b>3 x 8, bodyweight</b></p></div></div>
        ${T.set(1, 0, 8, { bw: true })}${T.set(2, 0, 8, { bw: true })}${T.set(3, 0, 8, { bw: true })}
      </div>
    </section>`, "wk-scroll")}
    ${T.foot(`<button class="btn block">Finish, 4 sets logged</button>`)}`);

  const swap = T.bare(`${T.scroll(`${T.wkTop("Push A, 25 min", "04:06", "")}
    <section class="wk-block"><div class="block-h"><div><h2>Bench press</h2>
      <p class="target">Plan <b>3 x 4 at 100 kg</b></p><p class="hint">Set 1 done. Swap if the bench stays busy.</p></div></div>
      ${T.set(1, 100, 4, { kind: "done" })}${T.set(2, 100, 4, { kind: "next" })}${T.set(3, 100, 4)}</section>`, "wk-scroll")}
    <div class="j05-swap">${T.rest("1:40", "Bench 100 x 4")}${T.sheet(`<h2>Bench is taken</h2>
      <p class="sheet-meta">Keep the pattern. Same effort.</p>
      ${T.lrow("Dumbbell bench, 2 x 38 kg", "Matched to 100 kg barbell", { ic: "dumbbell" })}
      ${T.lrow("Machine chest press", "Free now?", { ic: "weight" })}
      ${T.lrow("Push-up, weighted", "Anywhere", { pic: "pushup" })}`)}</div>`);

  const numbers = T.bare(`${T.scroll(`${T.wkTop("Push A, 25 min", "04:40", "")}
    <section class="wk-block"><div class="block-h"><span class="block-art"><img class="ink" src="${T.img("pushup")}" alt=""></span>
      <div><h2>Bench press</h2><p class="target">Plan <b>3 x 4 at 100 kg</b></p></div></div>
      <div class="j05-hist" aria-label="Last four bench sessions">
        <div><i style="--h:70%"></i><b>95<small> x 5</small></b><span>14 Oct</span></div>
        <div><i style="--h:78%"></i><b>97.5<small> x 5</small></b><span>21 Oct</span></div>
        <div class="best"><i style="--h:86%"></i><b>100<small> x 4</small></b><span>28 Oct</span></div>
        <div><i style="--h:78%"></i><b>97.5<small> x 5</small></b><span>4 Nov</span></div>
      </div>
      ${T.prline("Best 100 x 4, 2 weeks ago")}
      ${T.set(1, 100, 4, { kind: "done" })}${T.set(2, 100, 4, { kind: "next" })}${T.set(3, 100, 4)}
      <div class="j05-suggest"><p>Felt easy last time. Try 102.5 for set 3?</p>
        <div class="j05-suggest-actions">${T.btn("Use 102.5", { kind: "sm" })}${T.btn("Keep", { kind: "sm ghost" })}</div></div>
    </section>`, "wk-scroll")}
    ${T.foot(`<button class="btn block">Finish, 1 set logged</button>`)}`);

  const offline = T.bare(`${T.scroll(`${T.wkTop("Push A, 25 min", "12:18", `<span class="j05-sync">${T.icon("wifi", "sm")}3 sets waiting to sync</span>`)}
    <section class="wk-block"><div class="block-h"><div><h2>Bench press</h2>
      <p class="target">Plan <b>3 x 4 at 100 kg</b></p></div></div>
      ${T.set(1, 100, 4, { kind: "done" })}${T.set(2, 100, 4, { kind: "done" })}${T.set(3, 100, 4, { kind: "done" })}</section>
    <p class="hint">Saved on this phone. It will sync when signal returns.</p>
    <section class="wk-block"><div class="block-h"><div><h2>Overhead press</h2>
      <p class="target">Plan <b>3 x 6 at 50 kg</b></p></div></div>
      ${T.set(1, 50, 6, { kind: "next" })}${T.set(2, 50, 6)}</section>`, "wk-scroll j05-offline")}
    ${T.foot(`<button class="btn block">Finish, 3 sets logged</button>`)}`);

  const finish = T.bare(T.scroll(`<div class="summary">
    <img class="sum-art ink" src="${T.img("pushup")}" alt="">
    <h1>Push A,<br>short.</h1>
    <div class="big">25</div>
    <p class="sum-unit">minutes, the 3 lifts that matter done</p>
    <dl class="sum-stats"><div><dt>Sets</dt><dd>9</dd></div><div><dt>Volume</dt><dd>3.1k<small>kg</small></dd></div></dl>
    <div class="j05-drop"><span>Dropped: incline press. It moves to Friday.</span><button>Undo</button></div>
    ${T.btn("Done", { block: true })}</div>`, "sum-scroll"));

  J({
    id: "busy-gym", short: "Busy gym", theme: "bloom",
    title: "Short on time, machine taken",
    who: "Theo has 25 minutes and the bench is busy. The plan bends instead of breaking.",
    steps: [
      { label: "How long have you got?", screen: time, note: "A time budget trims the plan and says exactly what it dropped." },
      { label: "Supersets, alternate", screen: superset, note: "Supersets alternate, and rest starts after the pair, not each set." },
      { label: "Swap during rest", screen: swap, note: "A swap during rest keeps the slot and suggests a matched load." },
      { label: "Your numbers inline", screen: numbers, note: "Last sessions and a suggested next load sit on the exercise, no trip to Progress." },
      { label: "Offline, still logging", screen: offline, note: "No signal never loses a set; the queue is visible, never silent." },
      { label: "Finish, trimmed", screen: finish, note: "What was cut is carried forward, not lost." },
    ],
  });
})();
