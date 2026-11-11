/* Journey 09: library. Ada finds seated work and adds what is missing. */
"use strict";
(function ()
{
  T.css(`
.j09-chips .chip{display:inline-flex;align-items:center;gap:6px}
.j09-chips .chip .icon{width:16px;height:16px}
.j09-pic-ic{position:absolute;inset:0;display:grid;place-items:center;color:var(--muted)}
.j09-pic-ic .icon{width:40px;height:40px}
.j09-cues{list-style:none;counter-reset:cue;margin:26px 0 28px;padding:0;display:grid;gap:14px}
.j09-cues li{counter-increment:cue;display:grid;grid-template-columns:26px 1fr;gap:8px;align-items:baseline}
.j09-cues li::before{content:counter(cue);font:600 18px/1 var(--font-display);color:var(--muted)}
.j09-best{font:500 15px var(--font-mono);color:var(--text-2);margin-top:4px}
.j09-figure{background:var(--surface);border-radius:var(--r-xl);height:340px;overflow:hidden;display:grid;place-items:center}
.j09-figure img{width:100%;height:100%;object-fit:contain;transform:scale(1.15)}
.j09-yours{position:absolute;z-index:1;top:10px;left:10px;padding:5px 11px;border-radius:var(--r-pill);background:var(--accent);color:var(--on-accent);font-size:12px}
.j09-photo{margin-top:14px;font-size:14px;color:var(--muted)}
`);

  const top = (t, s) => T.top({ title: t, sub: s, streak: null, avatar: "A" });
  const cardPic = (name, sub, key) => `<button class="ex"><span class="pic"><img class="ink" src="${T.img(key)}" alt=""></span><b>${name}</b><small>${sub}</small></button>`;
  const cardIcon = (name, sub) => `<button class="ex"><span class="pic"><span class="j09-pic-ic">${T.icon("dumbbell")}</span></span><b>${name}</b><small>${sub}</small></button>`;

  const libHome = `${top("Library", "812 exercises, 214 seated friendly")}
    <label class="search">${T.icon("search")}<input placeholder="Search exercises" aria-label="Search exercises"></label>
    <div class="chips j09-chips">${T.chip(`${T.icon("check", "sm")}Seated friendly`, true)}${T.chip("Upper body")}${T.chip("Push")}${T.chip("Pull")}${T.chip("Bands")}</div>
    <div class="grid">
      ${cardPic("Seated dumbbell press", "Shoulders, dumbbells", "press")}
      ${cardPic("Seated band row", "Back, band", "bandrow")}
      ${cardIcon("Seated cable chest press", "Chest, cable")}
      ${cardIcon("Seated lateral raise", "Shoulders, dumbbells")}
    </div>`;

  const filtered = T.screen(libHome, { tab: "library" });

  const detail = T.screen(libHome, {
    tab: "library",
    overlay: T.sheet(`<div class="sheet-art"><img class="ink" src="${T.img("press")}" alt=""></div>
      <h2>Seated dumbbell press</h2>
      <p class="sheet-meta">Shoulders and triceps. Two dumbbells. Seated friendly.</p>
      <ol class="j09-cues">
        <li>Sit tall with your back supported and brakes on.</li>
        <li>Start with dumbbells at shoulder height, palms forward.</li>
        <li>Press up until your arms are nearly straight.</li>
        <li>Lower slowly to your shoulders and repeat.</li>
      </ol>
      <p class="j09-best">Your best: 14 kg x 10, 3 Nov</p>
      <div class="sheet-actions">${T.btn("Add to today", { block: true })}${T.btn("Swaps", { kind: "ghost", block: true })}</div>`),
  });

  const swaps = T.screen(libHome, {
    tab: "library",
    overlay: T.sheet(`<h2>Swaps for seated dumbbell press</h2>
      <p class="sheet-meta">Seated, same muscles, what you own.</p>
      <div style="margin-top:18px">
        ${T.lrow("Seated band press", "Band and door anchor", { pic: "bandrow" })}
        ${T.lrow("Seated machine shoulder press", "Machine", { ic: "dumbbell" })}
        ${T.lrow("Seated single-arm press", "One dumbbell", { pic: "press" })}
      </div>
      <p class="muted" style="margin-top:20px;font-size:15px">3 standing options hidden. <button class="link" style="margin:0">Show</button></p>`),
  });

  const addOwn = T.bare(`${T.scroll(`<button class="icon-btn" aria-label="Back">${T.icon("back")}</button>
    <h1 style="margin-top:20px">New exercise</h1>
    <span class="label">Name</span>
    <input class="input" value="Seated band face pull" aria-label="Exercise name">
    <span class="label">Logs as</span>
    <div class="opt-row">${T.opt("Reps", true)}${T.opt("Time")}${T.opt("Distance")}</div>
    <span class="label">Muscles</span>
    <div class="opt-row">${T.chip("Rear shoulders", true)}${T.chip("Upper back", true)}${T.chip("Arms")}</div>
    <span class="label">Equipment</span>
    <div class="opt-row">${T.chip("Band", true)}${T.chip("Cable")}${T.chip("Dumbbell")}</div>
    <div style="margin-top:14px">${T.toggle("Seated friendly", "", true)}</div>
    <span class="label">Picture</span>
    <section class="card"><h3>Draw it in the Tempo style</h3><p>A line figure to sit beside the catalog.</p>
      ${T.btn("Draw figure", { kind: "soft", ic: "edit" })}
      <p class="j09-photo">Or add a photo</p></section>`)}
    ${T.foot(T.btn("Save", { block: true }))}`);

  const drawn = T.bare(T.scroll(`<div class="j09-figure"><img class="ink" src="${T.img("bandrow")}" alt=""></div>
    <h2 style="margin-top:26px">Seated band face pull</h2>
    <p style="margin-top:10px;color:var(--text-2)">Drawn in the library style. Only you see it.</p>
    <div class="sheet-actions">${T.btn("Use this", { block: true })}${T.btn("Draw again", { kind: "ghost", block: true })}</div>
    <span class="label">Not quite right? Describe the change.</span>
    <input class="input" placeholder="Describe the change" aria-label="Describe the change">`));

  const yoursCard = `<button class="ex"><span class="pic"><span class="tag j09-yours">Yours</span><img class="ink" src="${T.img("bandrow")}" alt=""></span><b>Seated band face pull</b><small>Rear shoulders, band</small></button>`;

  const mine = T.screen(`${top("Library", "812 exercises, 214 seated friendly")}
    <label class="search">${T.icon("search")}<input placeholder="Search exercises" aria-label="Search exercises"></label>
    <div class="chips j09-chips">${T.chip("All")}${T.chip("Mine", true)}${T.chip("Seated friendly")}${T.chip("Upper body")}</div>
    <div class="grid">
      ${yoursCard}
      ${cardIcon("Seated chest fly", "Chest, dumbbells")}
      ${cardPic("Seated overhead reach", "Shoulders, band", "press")}
    </div>`, { tab: "library", overlay: T.toast("check", "Added to your library", "It shows up in swaps and plans too") });

  J({
    id: "library", short: "Library", theme: "grove",
    title: "Finding the right exercise",
    who: "Ada trains seated. The library shows what fits her first, and lets her add what it is missing.",
    steps: [
      { label: "Filtered for her", screen: filtered, note: "Her saved setup filters the library by default, and one chip shows it is on." },
      { label: "How it's done", screen: detail, note: "Every exercise shows how, what it needs, and your own best." },
      { label: "Swaps that fit", screen: swaps, note: "Swaps respect her profile: seated, and the kit she has." },
      { label: "Add your own", screen: addOwn, note: "A missing move takes a minute to add and logs like any other." },
      { label: "Drawn for you", screen: drawn, note: "Custom moves get a line drawing in the same style, made on demand." },
      { label: "In your library", screen: mine, note: "Your own moves sit beside the catalog and show up in swaps and plans." },
    ],
  });
})();
