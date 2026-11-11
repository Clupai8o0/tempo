/* Journey 04: Maya plans her training week. */
"use strict";
(function ()
{
  T.css(`
.j04-days { display: grid; gap: 6px; margin-top: 8px; }
.j04-day { display: grid; grid-template-columns: 52px 1fr auto; gap: 14px; align-items: center; min-height: 52px; }
.j04-day .d { font: 600 28px/1 var(--font-display); letter-spacing: -0.02em; }
.j04-day .d small { display: block; font: 500 12px/1 var(--font-sans); color: var(--muted); margin-top: 2px; }
.j04-day .plan { font-weight: 600; }
.j04-day .plan.off { color: var(--muted); font-weight: 500; }
.j04-day.is-today .plan { color: var(--accent); }
.j04-day.is-today .d { color: var(--accent); }
.j04-day .done { color: var(--accent); }
.j04-ex { display: grid; grid-template-columns: 44px 1fr; gap: 14px; align-items: start; margin-top: 22px; }
.j04-ex .pic { width: 44px; height: 44px; border-radius: 12px; background: var(--surface); display: grid; place-items: center; overflow: hidden; }
.j04-ex .pic img { width: 120%; height: 120%; object-fit: contain; }
.j04-ex b { display: block; font-size: 17px; }
.j04-tags { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 8px; }
.j04-tags span { min-height: 32px; padding: 0 12px; border-radius: var(--r-pill); background: var(--surface-2); font-size: 13px; font-weight: 600; color: var(--text-2); display: inline-flex; align-items: center; }
.j04-added { position: relative; }
.j04-added::after { content: "Added"; position: absolute; inset: 0; display: grid; place-items: center; background: color-mix(in srgb, var(--bg) 72%, transparent); font-size: 15px; font-weight: 600; color: var(--text); border-radius: var(--r-md); }
.j04-stepper { display: grid; grid-template-columns: repeat(3, 1fr); gap: 10px; margin: 22px 0; }
.j04-stepper .step { height: 72px; }
.j04-stepper output { font-size: 24px; }
.j04-upcoming { display: grid; gap: 20px; margin-top: 8px; }
.j04-up-item small { display: block; margin-top: 6px; }
`);

  const top = (t, s) => T.top({ title: t, sub: s, streak: null, avatar: "woman" });

  const day = (letter, num, plan, { done = false, today = false, rest = false } = {}) =>
    `<div class="j04-day${today ? " is-today" : ""}"><span class="d">${letter}<small>${num}</small></span>
    <span class="plan${rest ? " off" : ""}">${plan}</span>
    ${done ? `<span class="done" aria-label="Done">${T.icon("check", "sm")}</span>` : "<span></span>"}</div>`;

  const exRow = (name, pic, tags) =>
    `<div class="j04-ex"><span class="pic"><img class="ink" src="${T.img(pic)}" alt=""></span><div><b>${name}</b><div class="j04-tags">${tags.map((t) => `<span>${t}</span>`).join("")}</div></div></div>`;

  const theWeek = T.screen(`${top("This week", "9 to 15 November")}
    <div class="j04-days">
    ${day("M", "9", "Lower A", { done: true })}
    ${day("T", "10", "Rest", { rest: true })}
    ${day("W", "11", "Upper A", { today: true })}
    ${day("T", "12", "Rest", { rest: true })}
    ${day("F", "13", "Lower B")}
    ${day("S", "14", "Rest", { rest: true })}
    ${day("S", "15", "Rest", { rest: true })}
    </div>
    <div style="margin-top:22px">${T.btn("Plan next week", { block: true })}</div>`, { tab: "home" });

  const buildDay = T.bare(T.scroll(`${T.top({ back: true, streak: null, right: T.btn("Save", { kind: "sm" }) })}
    <h1>Friday</h1>
    <label class="label" for="j04-plan">Plan name</label>
    <input class="input" id="j04-plan" value="Lower B" aria-label="Plan name">
    ${exRow("Back squat", "squat", ["3 x 5", "100 kg"])}
    ${exRow("Romanian deadlift", "deadlift", ["3 x 8", "70 kg"])}
    ${exRow("Hip thrust", "squat", ["3 x 10", "90 kg"])}
    <button class="btn block ghost" style="margin-top:28px">${T.icon("plus")}Add exercise</button>`));

  const library = T.bare(T.scroll(`${T.wkTop("Lower B", "", "")}`, "wk-scroll") + T.sheet(`
    <label class="search">${T.icon("search")}<input placeholder="Search exercises" aria-label="Search exercises"></label>
    <div class="chips">${T.chip("All")}${T.chip("Legs", true)}${T.chip("Back")}${T.chip("Chest")}${T.chip("Arms")}</div>
    <div class="grid">
    <button class="ex"><span class="pic"><img class="ink" src="${T.img("squat")}" alt=""></span><b>Back squat</b><small>Legs, barbell</small></button>
    <button class="ex j04-added"><span class="pic"><img class="ink" src="${T.img("deadlift")}" alt=""></span><b>Romanian deadlift</b><small>Legs, barbell</small></button>
    <button class="ex"><span class="pic"><img class="ink" src="${T.img("squat")}" alt=""></span><b>Hip thrust</b><small>Legs, barbell</small></button>
    <button class="ex"><span class="pic"><img class="ink" src="${T.img("squat")}" alt=""></span><b>Leg press</b><small>Legs, machine</small></button>
    </div>`));

  const targets = T.bare(T.scroll(`${T.wkTop("Lower B", "", "")}`, "wk-scroll") + T.sheet(`
    <h2>Back squat</h2>
    <div class="j04-stepper">
    <div class="step"><button aria-label="Fewer sets">${T.icon("minus", "sm")}</button><output>3<small>sets</small></output><button aria-label="More sets">${T.icon("plus", "sm")}</button></div>
    <div class="step"><button aria-label="Fewer reps">${T.icon("minus", "sm")}</button><output>5<small>reps</small></output><button aria-label="More reps">${T.icon("plus", "sm")}</button></div>
    <div class="step"><button aria-label="Less weight">${T.icon("minus", "sm")}</button><output>100<small>kg</small></output><button aria-label="More weight">${T.icon("plus", "sm")}</button></div>
    </div>
    <p class="hint" style="margin-bottom:20px">Last time 97.5 x 5. Best 100.</p>
    <span class="label">Loading</span>
    <div class="opt-row">${T.opt("Same each set", true)}${T.opt("Ramp up")}</div>
    ${T.btn("Save", { block: true })}`));

  const upcoming = T.screen(`${top("Up next", "")}
    <div class="j04-upcoming">
    ${T.lrow("Friday, Lower B", "Back squat, Romanian deadlift, Hip thrust", { pic: "squat" })}
    <div>${T.lrow("Saturday, Mobility", "20 minutes, planned in chat yesterday", { pic: "stretch" })}<div style="margin:6px 0 0 58px">${T.via("Claude")}</div></div>
    ${T.lrow("Monday, Lower A", "From your plan", { pic: "deadlift" })}
    </div>`, { tab: "home" });

  const repeat = T.screen(`${top("Morning,<br>Maya", "Wednesday 11 November")}
    <section class="field today">
      <h2>Upper A</h2>
      <p class="today-meta">From your plan. 4 exercises, about 45 minutes</p>
      <div class="today-art"><img class="ink" src="${T.img("pullup")}" alt=""></div>
      ${T.btn("Start workout", { kind: "onfield", ic: "arrow" })}
    </section>`, {
    tab: "home",
    overlay: T.sheet(`<h2>Repeat last week?</h2>
    <p class="sheet-meta" style="margin-top:10px">Copy Lower A, Upper A and Lower B to 16 to 22 November. Loads move up where you hit every rep.</p>
    ${T.lrow("Romanian deadlift", "70 kg to 72.5 kg", { pic: "deadlift", chev: false })}
    ${T.lrow("Bench press", "82.5 kg stays", { pic: "press", chev: false })}
    <div style="display:grid;gap:10px;margin-top:24px">${T.btn("Repeat week", { block: true })}${T.btn("Not now", { block: true, kind: "ghost" })}</div>`),
  });

  J({
    id: "plan-week", short: "Plan a week", theme: "tide",
    title: "Planning a week",
    who: "Maya plans Monday, Wednesday and Friday on her phone. Plans written in Claude land in the same place.",
    steps: [
      { label: "The week", screen: theWeek, note: "One list of days. Rest is a plan too." },
      { label: "Build a day", screen: buildDay, note: "Targets are optional. A plan can be just names." },
      { label: "Pick from the library", screen: library, note: "The same library, with what you have already added marked." },
      { label: "Targets", screen: targets, note: "Last time and best sit next to the target so plans stay honest." },
      { label: "Upcoming", screen: upcoming, note: "Plans written in chat appear here, marked, and edit the same way." },
      { label: "Repeat or save", screen: repeat, note: "Most weeks are last week plus a little. One tap does it." },
    ],
  });
})();
