/* Journey 08: progress. Maya checks whether the plan is paying off. */
"use strict";
(function ()
{
  T.css(`
.j08-line{margin-top:28px}
.j08-line svg{display:block;width:100%;height:auto;overflow:visible}
.j08-line polyline{fill:none;stroke:var(--accent);stroke-width:3;stroke-linecap:round;stroke-linejoin:round}
.j08-line circle{fill:var(--accent)}
.j08-line text{font:500 12px var(--font-mono);fill:var(--muted)}
.j08-line .j08-end{font:600 15px var(--font-mono);fill:var(--text)}
.j08-fix{display:grid;grid-template-columns:1fr 1fr;gap:12px;margin-top:22px}
.j08-warn{display:grid;grid-template-columns:24px 1fr;gap:12px;margin-top:20px;background:var(--surface-2)}
.j08-warn .icon{color:var(--accent);margin-top:2px}
.j08-warn p{margin:0;font-size:15px;color:var(--text-2)}
.j08-mus{display:grid;grid-template-columns:96px 1fr 36px;gap:14px;align-items:center;min-height:48px}
.j08-mus span{font-weight:500}
.j08-mus b{font:500 15px var(--font-mono);text-align:right;color:var(--text-2)}
.j08-receipt{background:var(--surface);border-radius:var(--r-xl);padding:28px 24px 24px}
.j08-eyebrow{font-size:14px;font-weight:600;color:var(--muted)}
.j08-receipt h1{margin-top:10px}
.j08-rrows{margin-top:28px;display:grid;gap:18px}
.j08-rrow{display:flex;justify-content:space-between;gap:16px;align-items:baseline}
.j08-rrow span{color:var(--muted);font-size:15px}
.j08-rrow b{font:500 16px var(--font-mono);text-align:right}
.j08-goal-line{margin-top:22px;font-size:16px;color:var(--text-2)}
`);

  const top = (t, s) => T.top({ title: t, sub: s, streak: null, avatar: "woman" });
  const mus = (name, count) => `<div class="j08-mus"><span>${name}</span>${T.bar(count / 51)}<b>${count}</b></div>`;
  const rrow = (k, v) => `<div class="j08-rrow"><span>${k}</span><b>${v}</b></div>`;
  const stepper = (val, unit, lab) => `<div><span class="label" style="margin-top:0">${lab}</span><div class="step"><button aria-label="Less ${lab}">${T.icon("minus", "sm")}</button><output>${val}<small>${unit}</small></output><button aria-label="More ${lab}">${T.icon("plus", "sm")}</button></div></div>`;

  function weekChart()
  {
    const vols = [12.4, 14.1, 13.2, 15.6, 0, 16.2, 14.8, 17.1, 16.4, 18.2, 17.6, 19.3];
    const labels = ["11w", "10w", "9w", "8w", "7w", "6w", "5w", "4w", "3w", "2w", "1w", "Now"];
    const W = 332;
    const H = 150;
    const bw = 18;
    const gap = (W - bw * vols.length) / (vols.length - 1);
    const max = Math.max(...vols);
    const bars = vols.map((v, i) => {
      const h = v ? Math.max(5, (v / max) * (H - 26)) : 0;
      const x = i * (bw + gap);
      const y = H - h;
      const now = i === vols.length - 1;
      return `${h ? `<path class="b ${now ? "now" : ""}" style="--i:${i}" d="M${x} ${H}V${y + 4}a4 4 0 0 1 4-4h${bw - 8}a4 4 0 0 1 4 4V${H}z"></path>` : ""}
        ${now && h ? `<text class="val" x="${x + bw / 2}" y="${y - 8}" text-anchor="middle">${v}k</text>` : ""}
        <text x="${x + bw / 2}" y="${H + 18}" text-anchor="middle">${labels[i]}</text>`;
    }).join("");
    return `<div class="chart"><svg viewBox="0 0 ${W} ${H + 22}" role="img" aria-label="Weekly volume for the last 12 weeks"><line class="base" x1="0" x2="${W}" y1="${H + 0.5}" y2="${H + 0.5}"/>${bars}</svg></div>`;
  }

  const lift = (name, sub, gain) => T.lrow(name, sub, { right: `<span style="font:600 16px/1 var(--font-display);color:var(--accent)">${gain}</span>` });

  const home = T.screen(`${top("Progress", "Last 12 weeks")}
    <p class="statement"><b>Bench is up 5 kg</b> since August. You trained in <b>11 of the last 12 weeks.</b></p>
    ${T.secH("Weekly volume", "kg, last 12 weeks")}
    ${weekChart()}
    ${T.secH("Your lifts")}
    ${lift("Bench press", "Best 82.5 x 5, 11 Nov", "+5 kg")}
    ${lift("Back squat", "Best 100 x 5", "+7.5 kg")}
    ${lift("Romanian deadlift", "Best 72.5 x 8", "+2.5 kg")}`, { tab: "progress" });

  const benchPage = `<button class="icon-btn" aria-label="Back">${T.icon("back")}</button>
    <h1 style="margin-top:20px">Bench press</h1>
    <p class="muted" style="margin-top:10px">Best set each session, 12 weeks</p>
    <div class="j08-line"><svg viewBox="0 0 332 184" role="img" aria-label="Bench press best set rising from 77.5 in August to 82.5 in November">
      <polyline points="8,142 38,136 68,130 98,132 128,120 158,114 188,106 218,98 248,94 278,80 308,64 324,52"/>
      <circle cx="324" cy="52" r="5"/>
      <text class="j08-end" x="324" y="36" text-anchor="end">82.5</text>
      <text x="8" y="176">Aug</text><text x="324" y="176" text-anchor="end">Nov</text></svg></div>
    <div class="prs" style="margin-top:24px">
      <div class="pr-row"><span>Best 5 reps</span><b>82.5<small>kg, 11 Nov</small></b></div>
      <div class="pr-row"><span>Best single</span><b>90<small>kg, 28 Oct</small></b></div>
      <div class="pr-row"><span>Most volume</span><b>1.2k<small>kg, 11 Nov</small></b></div>
    </div>
    ${T.secH("Sessions")}
    ${T.lrow("Wed 11 Nov", "82.5 x 5, 5, 4")}
    ${T.lrow("Wed 4 Nov", "80 x 5, 5, 4")}
    ${T.lrow("Wed 28 Oct", "80 x 5, 4, 4")}`;

  const bench = T.bare(T.scroll(benchPage));
  /* Before the fix: the typo shows as a best and in the session. */
  const typoPage = benchPage.replace("82.5<small>kg, 11 Nov", "92.5<small>kg, 11 Nov").replace("82.5 x 5, 5, 4", "82.5 x 5, 92.5 x 5, 82.5 x 4").replace(">82.5</text>", ">92.5</text>");

  const fix = T.bare(`${T.scroll(typoPage)}
    ${T.sheet(`<h2>Fix this set</h2>
      <p class="sheet-meta">Today, bench press, set 2. Logged as 92.5 x 5.</p>
      <div class="j08-fix">${stepper(82.5, "kg", "Weight")}${stepper(5, "reps", "Reps")}</div>
      <div class="card j08-warn">${T.icon("bolt")}<p>92.5 x 5 was marked as a best. Fixing it puts your best back to 82.5 x 5, from set 1.</p></div>
      <div style="margin-top:24px">${T.btn("Save fix", { block: true })}</div>
      <button class="btn ghost block" style="color:var(--danger);margin-top:10px">Delete set</button>`)}`);

  const muscle = T.screen(`${top("Progress", "Last 12 weeks")}
    <p class="statement"><b>Bench is up 5 kg</b> since August. You trained in <b>11 of the last 12 weeks.</b></p>
    ${T.secH("This month, sets per muscle")}
    ${mus("Back", 46)}${mus("Chest", 42)}${mus("Legs", 51)}${mus("Shoulders", 18)}${mus("Arms", 24)}
    <p class="statement" style="margin-top:40px"><b>Chest and back are even.</b> Shoulders are light this month.</p>`, { tab: "progress" });

  const receipt = T.bare(T.scroll(`<div class="j08-receipt">
      <span class="j08-eyebrow">Week of 2 to 8 November</span>
      <h1>Your week</h1>
      <div class="j08-rrows">
        ${rrow("Sessions", "3 of 3")}${rrow("Sets", "41")}${rrow("Volume", "17.6k kg")}${rrow("Time", "2 h 21")}${rrow("Biggest jump", "Romanian deadlift +5 kg")}
      </div>
    </div>
    <p class="j08-goal-line">Goal met. Trained in 11 of the last 12 weeks.</p>
    <div class="sheet-actions">${T.btn("Save as image", { kind: "ghost", block: true })}${T.btn("Done", { block: true })}</div>`));

  J({
    id: "progress", short: "Progress", theme: "tide",
    title: "Is it working?",
    who: "Maya wants to know if the plan is paying off. Progress answers in a sentence first, then the numbers.",
    steps: [
      { label: "A sentence first", screen: home, note: "The first line answers is it working before any chart." },
      { label: "One lift, one page", screen: bench, note: "Each lift has one page: the trend, the bests, every session." },
      { label: "Fix a wrong set", screen: fix, note: "Fixing a typo also fixes the records it made, and says so before saving." },
      { label: "Sets per muscle", screen: muscle, scroll: 260, note: "A plain sets-per-muscle list flags imbalance without a body map." },
      { label: "Sunday receipt", screen: receipt, note: "Sunday evening brings one calm summary that can be saved as an image, posted nowhere." },
    ],
  });
})();
