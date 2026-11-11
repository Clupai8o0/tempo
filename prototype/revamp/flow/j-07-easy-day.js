/* Journey 07: an injury, easy days and break mode. Nothing punishes the pause. */
"use strict";
(function ()
{
  T.css(`
    .j07-on { color: var(--accent); }
    .j07-now { font-size: 13px; font-weight: 600; color: var(--accent); }
    .j07-body { display: grid; grid-template-columns: 74px 1fr; gap: 16px; align-items: center; margin: 8px 0 6px; }
    .j07-fig { width: 74px; height: 168px; color: var(--surface-3); }
    .j07-knee { fill: var(--accent); stroke: none; }
    .j07-areas { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }
    .j07-areas .opt { justify-content: center; padding: 0 10px; }
    .j07-note { font-size: 13px; line-height: 1.4; }
    .j07-break .sec-h h3 { color: var(--muted); }
    .j07-chart { margin-top: 4px; }
    .j07-plot { position: relative; height: 170px; }
    .j07-band { position: absolute; top: 0; bottom: 0; left: calc(62.5% + 5px); width: calc(25% - 6px); overflow: hidden; border-radius: var(--r-md); background: var(--surface-2); color: var(--surface-3); }
    .j07-band svg { position: absolute; inset: 0; width: 100%; height: 100%; }
    .j07-band span { position: absolute; top: 8px; left: 0; right: 0; text-align: center; font-size: 12px; line-height: 1.15; font-weight: 600; color: var(--muted); }
    .j07-bars { position: absolute; inset: 0; display: grid; grid-template-columns: repeat(8, 1fr); gap: 8px; }
    .j07-bar { position: relative; display: flex; align-items: flex-end; height: 100%; }
    .j07-bar i { display: block; width: 100%; height: var(--h, 0%); border-radius: 6px 6px 2px 2px; background: var(--surface-3); }
    .j07-bar b { position: absolute; left: 0; right: 0; bottom: calc(var(--h, 0%) + 6px); text-align: center; font-size: 12px; font-weight: 600; color: var(--text-2); font-variant-numeric: tabular-nums; }
    .j07-x { display: grid; grid-template-columns: repeat(8, 1fr); gap: 8px; margin-top: 8px; font-size: 12px; color: var(--muted); text-align: center; }
    .j07-x .now { color: var(--text); font-weight: 600; }
  `);

  const youBody = `${T.top({ title: "You", sub: "Wednesday 11 November", streak: null, avatar: null })}
    <div class="me-head">${T.avatar("man", "lg")}<div><h3>Theo</h3><p>Advanced, 4 sessions a week</p></div>
      <button class="icon-btn" aria-label="Profile settings">${T.icon("edit")}</button></div>
    ${T.secH("Training")}
    ${T.lrow("Easy day", "Lighter today, records stay quiet", { ic: "sun" })}
    ${T.lrow('<span class="j07-on">Something hurts</span>', "Train around it", { ic: "body", right: '<span class="j07-now">Now</span>', chev: false })}
    ${T.lrow("Take a break", "Pause your week goal for a while", { ic: "pause" })}`;

  const mark = T.screen(youBody, { tab: "you" });

  const where = T.screen(youBody, {
    tab: "you",
    overlay: T.sheet(`<h2>What hurts?</h2>
      <div class="j07-body">
        <svg class="j07-fig" viewBox="0 0 80 180" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" aria-hidden="true">
          <circle cx="40" cy="16" r="10"/>
          <path d="M40 26v60M40 42 18 62M40 42l22 20M40 86 24 164M40 86l16 78"/>
          <circle class="j07-knee" cx="30" cy="126" r="5"/>
        </svg>
        <div class="j07-areas">${T.opt("Neck")}${T.opt("Shoulder")}${T.opt("Elbow")}${T.opt("Wrist")}${T.opt("Back")}${T.opt("Hip")}${T.opt("Knee", true)}${T.opt("Ankle")}</div>
      </div>
      <span class="label">For how long?</span>
      <div class="opt-row">${T.opt("Today")}${T.opt("This week")}${T.opt("2 weeks", true)}${T.opt("Not sure")}</div>
      <p class="muted j07-note">Tempo is not medical advice. If it is sharp or getting worse, see a professional.</p>
      <div style="margin-top:20px">${T.btn("Adjust my plan", { block: true })}</div>`),
  });

  const plan = T.bare(T.scroll(`${T.top({ title: "Lower B,<br>adjusted", sub: "Knee-friendly for 2 weeks.", streak: null, avatar: null, back: true })}
    ${T.lrow("Back squat to Box squat", "Less knee bend, 60 kg", { pic: "squat", right: T.icon("edit"), chev: false })}
    ${T.lrow("Romanian deadlift", "Kept, no change", { pic: "deadlift", right: T.icon("edit"), chev: false })}
    ${T.lrow('<span class="muted"><s>Lunges</s></span>', "Removed for now", { ic: "x", right: T.icon("edit"), chev: false })}
    ${T.lrow("Hip thrust", "Kept, no change", { ic: "weight", right: T.icon("edit"), chev: false })}
    <p class="hint">Every change can be undone. Your knee sets the pace for two weeks.</p>
    <div style="margin-top:24px">${T.btn("Start, about 40 minutes", { block: true })}</div>`));

  const feel = T.bare(`${T.scroll(`${T.wkTop("Lower B, adjusted", "18:20", "")}
    <section class="wk-block"><div class="block-h"><span class="block-art"><img class="ink" src="${T.img("squat")}" alt=""></span>
      <div><h2>Box squat</h2><p class="target">Plan <b>3 x 5 at 60 kg</b></p><p class="hint">Sit back to the box. No bounce.</p></div></div>
      ${T.set(1, 60, 5, { kind: "done" })}${T.set(2, 60, 5, { kind: "done" })}${T.set(3, 60, 5, { kind: "next" })}
      <span class="label">How did that feel?</span>
      <div class="opt-row">${T.opt("Easy")}${T.opt("OK", true)}${T.opt("Hard")}${T.opt("Hurt")}</div>
      <p class="hint">Records stay quiet while your knee recovers.</p>
    </section>
    ${T.secH("Next")}
    ${T.lrow("Hip thrust", "Kept, 70 kg x 10", { ic: "weight" })}`, "wk-scroll")}
    ${T.foot(`<button class="btn block">Finish, 2 sets logged</button>`)}`);

  const rest = T.screen(`<div class="j07-break">${T.top({ title: "Hi,<br>Theo", sub: "Wednesday 11 November", streak: null, avatar: "man" })}
    <section class="card">
      <span class="eyebrow-ic">${T.icon("pause")}On a break until 25 November</span>
      <h3>Your week goal is paused.</h3>
      <p>Rest is training too. Come back whenever you are ready.</p>
      ${T.btn("End break early", { kind: "ghost", block: true })}
    </section>
    ${T.secH("This week")}
    ${T.goal(0, 4, "Nothing is counting against you.").replace("0 of 4 this week", "Week goal paused")}</div>`, { tab: "home" });

  const bars = [
    ["7w", "7.4k", 74], ["6w", "8.2k", 82], ["5w", "7.9k", 79], ["4w", "8.6k", 86],
    ["3w", "7.1k", 71], ["2w", "4.8k", 48], ["1w", "3.6k", 36], ["Now", "", 0],
  ];

  const trend = T.screen(`${T.top({ title: "Progress", streak: null, avatar: "man" })}
    <p class="statement"><b>Two lighter weeks</b> for your knee. They are not counted against your trends.</p>
    ${T.secH("Weekly volume", "kg, last 8 weeks")}
    <div class="j07-chart" role="img" aria-label="Weekly volume for the last eight weeks. The two easy weeks for Theo's knee are marked and left out of comparisons.">
      <div class="j07-plot">
        <div class="j07-band" aria-hidden="true">
          <svg viewBox="0 0 100 100" preserveAspectRatio="none"><defs><pattern id="j07-hatch" width="8" height="8" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><line x1="0" y1="0" x2="0" y2="8" stroke="currentColor" stroke-width="1.5"/></pattern></defs><rect width="100" height="100" fill="url(#j07-hatch)"/></svg>
          <span>Knee,<br>easy weeks</span>
        </div>
        <div class="j07-bars">${bars.map(([, value, h]) => `<div class="j07-bar" style="--h:${h}%">${value ? `<b>${value}</b>` : ""}<i></i></div>`).join("")}</div>
      </div>
      <div class="j07-x">${bars.map(([label], i) => `<span class="${i === bars.length - 1 ? "now" : ""}">${label}</span>`).join("")}</div>
    </div>
    <p class="hint">Easy weeks stay out of your averages. The work still counts.</p>`, { tab: "progress" });

  J({
    id: "easy-day", short: "Easy day, injury", theme: "bloom",
    title: "Injury, easy days and break mode",
    who: "Theo's knee is sore. He trains around it for two weeks, and nothing in the app punishes him for it.",
    steps: [
      { label: "Mark it", screen: mark, note: "Three plain levels: easy day, train around it, take a break." },
      { label: "Where it hurts", screen: where, note: "The area and length shape the plan; the app is clear it is not a doctor." },
      { label: "Plan adjusted", screen: plan, note: "Painful moves are swapped or removed, and every change can be undone." },
      { label: "Training around it", screen: feel, note: "A feel tap per exercise feeds next week's suggestions." },
      { label: "Break mode", screen: rest, note: "A break pauses the week goal; Home says so in one line." },
      { label: "In progress", screen: trend, note: "Easy and break weeks are marked, and left out of comparisons." },
    ],
  });
})();
