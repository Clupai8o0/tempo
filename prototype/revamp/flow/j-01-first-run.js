/* Journey 01: first run from install to first session. */
"use strict";
(function ()
{
  T.css(`
.j01-welcome .view { display: flex; flex-direction: column; min-height: 100%; padding-top: 0; }
.j01-welcome .field.hero { flex: 1; min-height: 548px; margin: 0 calc(var(--gutter) * -1); padding: calc(var(--safe-t) + 12px) var(--gutter) 32px; border-radius: 0 0 var(--r-xl) var(--r-xl); display: flex; flex-direction: column; }
.j01-welcome .field.hero h1 { margin-top: auto; font-size: 52px; line-height: 0.92; letter-spacing: -0.02em; max-width: 90%; }
.j01-welcome .field.hero p { margin-top: 14px; max-width: 34ch; font-size: 16px; font-weight: 500; line-height: 1.35; opacity: 0.92; }
.j01-welcome .field.hero { position: relative; overflow: hidden; }
.j01-welcome .hero-art { position: absolute; z-index: 0; right: -120px; top: 20px; height: 520px; width: 390px; pointer-events: none; }
.j01-welcome .field.hero > :not(.hero-art) { position: relative; z-index: 1; }
.j01-welcome .hero-art img { width: 100%; height: 100%; object-fit: contain; object-position: right top; filter: var(--ink-on); }
.j01-welcome .field .brand { color: var(--on-accent); }
.j01-welcome .field .brand svg { color: var(--on-accent); }
.j01-welcome .field .btn { margin-top: 28px; }
.j01-welcome .fine { margin-top: 18px; font-size: 13px; color: var(--muted); max-width: 30ch; line-height: 1.4; }
.j01-pick { display: block; width: 100%; text-align: left; padding: 4px 0; border-radius: var(--r-md); }
.j01-pick .lrow { padding: 6px 12px; margin: 0 -12px; border-radius: var(--r-md); }
.j01-pick[aria-pressed="true"] .lrow { background: var(--surface-2); }
.j01-pick[aria-pressed="true"] .lrow .pic { background: var(--accent); color: var(--on-accent); }
.j01-days { display: flex; gap: 6px; flex-wrap: wrap; }
.j01-days .opt { flex: 1; min-width: 40px; padding: 0 8px; justify-content: center; display: inline-flex; align-items: center; }
.j01-preview { position: relative; overflow: hidden; margin-top: 28px; padding: 24px; border-radius: var(--r-xl); background: var(--accent); color: var(--on-accent); min-height: 260px; }
.j01-preview img { position: absolute; right: -18%; bottom: -6%; width: 78%; filter: var(--ink-on); }
.j01-preview h2 { font-size: 34px; line-height: 0.95; letter-spacing: -0.02em; }
.j01-preview p { margin-top: 10px; font-size: 14px; font-weight: 500; opacity: 0.9; }
.j01-empty { display: flex; align-items: flex-end; gap: 10px; height: 150px; margin-top: 18px; }
.j01-empty i { flex: 1; height: 8px; border-radius: 4px 4px 0 0; background: var(--surface); }
`);

  const themeTiles = (sel) =>
  {
    const items = [
      ["sunset", "Sunset", "Tempo classic", "#0c0b0a", "#f6f2ec", "#ff7a17"],
      ["bloom", "Bloom", "Hot coral", "#100a0c", "#f9f1f3", "#ff6d94"],
      ["tide", "Tide", "Deep water", "#080c12", "#f0f4fa", "#4db8ff"],
      ["grove", "Grove", "Moss and lime", "#0a0c09", "#f3f6ee", "#b4ee5a"],
      ["aurora", "Aurora", "Violet night", "#0b0a12", "#f4f2fb", "#ab94ff"],
      ["dawn", "Dawn", "Warm paper", "#f6f0e8", "#1d1612", "#c43d1a"],
      ["chalk", "Chalk", "Ink on paper", "#f2f1ed", "#141413", "#141413"],
    ];
    return `<div class="themes">${items.map(([id, name, note, tb, tt, ta]) =>
      `<button class="theme-tile" aria-pressed="${id === sel}" style="--tb:${tb};--tt:${tt};--ta:${ta}"><span class="sw"></span><span><b>${name}</b><small>${note}</small></span></button>`).join("")}</div>`;
  };

  const top = (t, s) => T.top({ title: t, sub: s, streak: null, avatar: "nb" });

  const welcome = T.bare(`<div class="j01-welcome">${T.scroll(`<section class="field hero">
    <span class="brand" aria-label="Tempo">${T.LOGO}Tempo</span>
    <div class="hero-art"><img src="${T.img("squat")}" alt=""></div>
    <h1>Train like yourself.</h1>
    <p>An illustrated gym log for everyone in the house.</p>
    ${T.btn("Continue with Google", { kind: "onfield", ic: "google" })}
  </section>
  <p class="fine">Your training stays private unless you share it.</p>`, "")}</div>`);

  const about = T.bare(T.scroll(`<div class="dots" role="img" aria-label="Step 1 of 3"><i class="on"></i><i></i><i></i></div>
    <div class="step-pane"><h2>What should we call you?</h2>
    <label class="label" for="j01-name">Name</label>
    <input class="input" id="j01-name" value="Sam" aria-label="Your name" autocomplete="off">
    <span class="label">Pronouns</span>
    <div class="opt-row">${T.opt("She/her")}${T.opt("He/him")}${T.opt("They/them", true)}${T.opt("Just my name")}</div>
    <span class="label">Figures in the app</span>
    <div class="opt-row">${T.opt("Like me")}${T.opt("Everyone mixed", true)}</div>
    </div>
    <div class="ob-nav"><span></span>${T.btn("Continue", { ic: "arrow" })}</div>`));

  const goalKit = T.bare(T.scroll(`<div class="dots" role="img" aria-label="Step 2 of 3"><i class="on"></i><i class="on"></i><i></i></div>
    <div class="step-pane"><h2>What are you training for?</h2>
    <button class="j01-pick" aria-pressed="true">${T.lrow("Get stronger", "", { ic: "target", chev: false })}</button>
    <button class="j01-pick" aria-pressed="false">${T.lrow("Move better and feel well", "", { ic: "heart", chev: false })}</button>
    <button class="j01-pick" aria-pressed="false">${T.lrow("Learn a skill", "", { ic: "compass", chev: false })}</button>
    <button class="j01-pick" aria-pressed="false">${T.lrow("Get back into it", "", { ic: "sparkle", chev: false })}</button>
    <span class="label">Where do you train?</span>
    <div class="chips" style="flex-wrap:wrap;margin-left:0;padding:0">${T.chip("Full gym", true)}${T.chip("Home dumbbells")}${T.chip("Bands")}${T.chip("Seated setup")}${T.chip("No equipment")}</div>
    <span class="label">Days a week</span>
    <div class="j01-days opt-row" style="display:flex">${[1, 2, 3, 4, 5, 6, 7].map((d) => T.opt(String(d), d === 3)).join("")}</div>
    </div>
    <div class="ob-nav"><span></span>${T.btn("Continue", { ic: "arrow" })}</div>`));

  const pickTheme = T.bare(T.scroll(`<div class="dots" role="img" aria-label="Step 3 of 3"><i class="on"></i><i class="on"></i><i class="on"></i></div>
    <div class="step-pane"><h2>Make it yours.</h2>
    ${themeTiles("aurora")}
    <div class="j01-preview" aria-hidden="true"><h2>Start<br>here</h2><p>Full body, easy.<br>4 moves, 30 minutes.</p><img src="${T.img("squat")}" alt=""></div>
    </div>
    <div class="ob-nav"><span></span>${T.btn("Continue", { ic: "arrow" })}</div>`));

  const home = T.screen(`${top("Hi, Sam", "Wednesday 11 November")}
    <section class="field today">
      <p style="font-size:14px;font-weight:600;opacity:0.85;margin:0">Start here</p>
      <h2>Full body</h2>
      <p class="today-meta">Easy. 4 moves, 30 minutes, picked for a full gym</p>
      <div class="today-art"><img class="ink" src="${T.img("pushup")}" alt=""></div>
      ${T.btn("See the session", { kind: "onfield", ic: "arrow" })}
    </section>
    ${T.secH("This week")}
    ${T.goal(0, 3, "Your goal: 3 days a week. Change it anytime.")}
    <section class="card" style="margin-top:28px"><p>Have Claude or ChatGPT? Connect it later in You.</p>
    <button class="link">Connect a chat</button></section>`, { tab: "home" });

  const progress = T.screen(`${top("Progress", "")}
    <p class="statement">Your first session starts this page.</p>
    ${T.secH("Weekly volume", "Last 8 weeks")}
    <div class="j01-empty" role="img" aria-label="Empty volume chart">${Array.from({ length: 8 }, () => "<i></i>").join("")}</div>
    <p style="margin-top:20px;font-size:15px;color:var(--muted);max-width:32ch">Bests, weeks and skills fill in as you log.</p>`, { tab: "progress" });

  J({
    id: "first-run", short: "First run", theme: "aurora",
    title: "First run: from nothing to a first session",
    who: "Sam opens Tempo for the first time. Two minutes from install to a session that fits them.",
    steps: [
      { label: "Welcome", theme: "sunset", screen: welcome, note: "Google is the only sign-in. No passwords." },
      { label: "About you", screen: about, note: "Name and pronouns set how Tempo talks to Sam in the house." },
      { label: "Goal and kit", screen: goalKit, note: "Equipment filters every suggestion. Swap and plan later." },
      { label: "Pick a theme", screen: pickTheme, note: "Every theme is open to everyone. It is per person." },
      { label: "Home, day one", screen: home, note: "The first screen after setup always offers one ready session." },
      { label: "Nothing to compare yet", screen: progress, note: "Empty states explain what will appear, never show zeros as failure." },
    ],
  });
})();
