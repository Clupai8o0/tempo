/* Journey 12: skill path. Rae works towards a freestanding handstand. */
"use strict";
(function ()
{
  T.css(`
.j12-path{position:relative;display:grid;gap:26px;margin-top:6px}
.j12-path::before{content:"";position:absolute;left:21px;top:22px;bottom:22px;width:2px;background:var(--surface-3)}
.j12-node{position:relative;display:grid;grid-template-columns:44px 1fr auto;gap:16px;align-items:center;min-height:52px}
.j12-dot{width:44px;height:44px;border-radius:var(--r-pill);display:grid;place-items:center;background:var(--surface);color:var(--muted)}
.j12-dot .icon{width:20px;height:20px}
.j12-dot-done{background:var(--surface-3);color:var(--text)}
.j12-dot-current{background:var(--accent);color:var(--on-accent)}
.j12-node b{display:block;font-weight:600}
.j12-node small{display:block;margin-top:2px;font-size:14px;color:var(--muted)}
.j12-node-locked b{color:var(--muted)}
.j12-node-art{width:64px;height:64px}
.j12-node-art img{width:100%;height:100%;object-fit:contain;transform:scale(1.3)}
.j12-target{font:600 21px/1.2 var(--font-display);margin-top:4px}
.j12-cues{list-style:none;counter-reset:cue;margin:26px 0 28px;padding:0;display:grid;gap:14px}
.j12-cues li{counter-increment:cue;display:grid;grid-template-columns:26px 1fr;gap:8px;align-items:baseline}
.j12-cues li::before{content:counter(cue);font:600 18px/1 var(--font-display);color:var(--muted)}
.j12-hold{display:grid;justify-items:center;gap:8px;margin-top:40px;text-align:center}
.j12-hold-time{font:600 84px/0.95 var(--font-display);letter-spacing:-0.03em;color:var(--accent)}
.j12-hold .btn{margin-top:16px;min-width:180px}
.j12-bars{display:flex;align-items:flex-end;gap:10px;height:190px;margin-top:32px}
.j12-col{flex:1;display:flex;flex-direction:column;justify-content:flex-end;align-items:center;gap:8px;height:100%}
.j12-bar{width:100%;background:var(--surface-3);border-radius:var(--r-sm)}
.j12-bar-now{background:var(--accent)}
.j12-val{font:500 12px var(--font-mono);color:var(--muted)}
.j12-val-now{color:var(--text);font-weight:600}
`);

  const top = (t, s) => T.top({ title: t, sub: s, streak: null, avatar: "nb" });
  const node = (label, sub, kind, art) => `<div class="j12-node ${kind === "locked" ? "j12-node-locked" : ""}"><span class="j12-dot ${kind === "done" ? "j12-dot-done" : kind === "current" ? "j12-dot-current" : ""}">${T.icon(kind === "done" ? "check" : kind === "current" ? "target" : "lock")}</span><div><b>${label}</b><small>${sub}</small></div>${art ? `<span class="j12-node-art"><img class="ink" src="${T.img("handstand")}" alt=""></span>` : `<span></span>`}</div>`;

  const pathHome = `${top("Skills", "Handstand")}
    <div class="j12-path">
      ${node("Wall plank, 60 s", "Passed", "done", false)}
      ${node("Chest to wall, 30 s", "Passed", "done", false)}
      ${node("Wall shoulder taps, 3 x 6", "Passed", "done", false)}
      ${node("Heel pulls", "2 of 3 days passed", "current", true)}
      ${node("Kick-ups, freestanding", "Not yet", "locked", false)}
      ${node("Freestanding, 10 s", "Not yet", "locked", false)}
    </div>`;

  const path = T.screen(pathHome, { tab: "progress" });

  const current = T.screen(pathHome, {
    tab: "progress",
    overlay: T.sheet(`<div class="sheet-art"><img class="ink" src="${T.img("handstand")}" alt=""></div>
      <h2>Heel pulls</h2>
      <p class="sheet-meta">Belly to the wall. Ease your heels off and find the balance.</p>
      <span class="label">To pass</span>
      <p class="j12-target">Hold 5 seconds, 3 times, on 3 different days</p>
      <div style="margin-top:20px">${T.goal(2, 3, "One more day to pass.").replace("2 of 3 this week", "2 of 3 days")}</div>
      <ol class="j12-cues">
        <li>Walk your feet up the wall, belly facing it.</li>
        <li>Shift your weight into your fingertips.</li>
        <li>Ease one heel off, then the other, for a breath.</li>
      </ol>
      ${T.btn("Practise now", { block: true })}`),
  });

  const timed = T.bare(T.scroll(`${T.wkTop("Handstand practice", "04:12", "")}
    <section class="wk-block"><div class="block-h"><span class="block-art"><img class="ink" src="${T.img("handstand")}" alt=""></span>
      <div><h2>Heel pulls</h2><p class="target">Target <b>3 holds of 5 s</b></p></div></div>
      ${T.set(1, 6, null, { kind: "done", hold: true })}
      ${T.set(2, 5, null, { kind: "done", hold: true })}
      ${T.set(3, null, null, { kind: "next", hold: true })}
    </section>
    <div class="j12-hold"><div class="j12-hold-time">0:03</div><p class="muted">Hold</p>${T.btn("Stop", { block: true })}</div>`, "wk-scroll"));

  const passed = T.bare(T.scroll(`<div class="summary">
    <img class="sum-art ink" src="${T.img("handstand")}" alt="">
    <h1>Heel pulls,<br>passed.</h1>
    <div class="big" style="font-size:92px">3</div>
    <p class="sum-unit">clean holds, on 3 days</p>
    <div class="unlock"><span class="medal" style="background:var(--accent);color:var(--on-accent)">${T.icon("trophy")}</span><div><b>Milestone: Off the wall</b><small>Your first balance away from the wall.</small></div></div>
    ${T.secH("Next")}
    ${T.lrow("Kick-ups, freestanding", "Test: 5 kick-ups that touch balance", { pic: "handstand" })}
    ${T.btn("Done", { block: true })}</div>`, "sum-scroll"));

  function holdBars()
  {
    const vals = [0, 2, 2, 3, 4, 5, 5, 6];
    const cols = vals.map((v, i) => {
      const now = i === vals.length - 1;
      const h = v ? v * 16 : 4;
      return `<div class="j12-col"><span class="j12-val ${now ? "j12-val-now" : ""}">${v}s</span><span class="j12-bar ${now ? "j12-bar-now" : ""}" style="height:${h}px"></span></div>`;
    }).join("");
    return `<div class="j12-bars" role="img" aria-label="Best handstand hold per week, rising to 6 seconds">${cols}</div>`;
  }

  const charted = T.bare(T.scroll(`<button class="icon-btn" aria-label="Back">${T.icon("back")}</button>
    <h1 style="margin-top:20px">Handstand</h1>
    <p class="statement" style="margin-top:18px"><b>Best hold 6 seconds,</b> up from 2 in September.</p>
    ${holdBars()}
    ${T.secH("Practice")}
    ${T.lrow("Wed 11 Nov", "Heel pulls, 6, 5, 5 s")}
    ${T.lrow("Sun 8 Nov", "Heel pulls, 5, 6, 5 s")}`));

  const homeHtml = `${top("Morning,<br>Rae", "Wednesday 11 November")}
    <section class="field today">
      <h2>Pull day</h2>
      <p class="today-meta">From your plan. 4 exercises, about 50 minutes</p>
      <div class="today-art"><img class="ink" src="${T.img("pullup")}" alt=""></div>
      ${T.btn("Start workout", { kind: "onfield", ic: "arrow" })}
    </section>
    <p class="today-list">Pull-up, Ring row, Dead hang, Hollow hold</p>
    ${T.secH("This week")}
    ${T.goal(1, 3, "Trained in 10 of the last 12 weeks.")}`;

  const fit = T.screen(homeHtml, {
    tab: "home",
    overlay: T.sheet(`<h2>Practise when?</h2>
      <p class="sheet-meta">Ten minutes of drills. No extra session needed.</p>
      <span class="label">When</span>
      <div class="opt-row">${T.opt("Start of every session", true)}${T.opt("Twice a week")}${T.opt("Rest days")}</div>
      <div style="margin-top:22px">${T.lrow("Pull day", "Starts with 10 min handstand drills", { pic: "handstand", chev: false })}</div>
      <div style="margin-top:24px">${T.btn("Add to my plan", { block: true })}</div>`),
  });

  J({
    id: "skill", short: "Skill path", theme: "sunset",
    title: "Chasing a skill",
    who: "Rae wants a freestanding handstand. The skill path breaks it into drills, each with a clear test.",
    steps: [
      { label: "The path", screen: path, note: "A skill is a short path of drills, and the current step is obvious." },
      { label: "The current step", screen: current, note: "Each step has a clear test, spread over different days so it sticks." },
      { label: "Timed holds", screen: timed, note: "Holds log seconds, and the timer keeps counting with the phone locked." },
      { label: "Step passed", screen: passed, note: "Passing a step is a milestone, and the next one opens with its own test." },
      { label: "Hold time, charted", screen: charted, note: "Skill progress is time held, charted like any lift." },
      { label: "Fit it into the week", screen: fit, note: "Skill work slots into existing days instead of needing its own session." },
    ],
  });
})();
