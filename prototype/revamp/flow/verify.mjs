// Checks journey files without a browser: they load, register, and follow the copy rules.
// usage: node flow/verify.mjs flow/j-01-first-run.js [more files]
import fs from "node:fs";
import vm from "node:vm";
const ctx = { console, document: { createElement: () => ({}), head: { appendChild() {} } }, window: {} };
vm.createContext(ctx);
vm.runInContext(fs.readFileSync(new URL("./kit.js", import.meta.url), "utf8") + "\n;globalThis.JOURNEYS = JOURNEYS; globalThis.T = T;", ctx);
let bad = 0;
for (const f of process.argv.slice(2)) {
  const src = fs.readFileSync(f, "utf8");
  const before = ctx.JOURNEYS.length;
  try {
    vm.runInContext(src, ctx, { filename: f });
  } catch (e) {
    console.log(`FAIL ${f}: ${e.message}`);
    bad++;
    continue;
  }
  const js = ctx.JOURNEYS.slice(before);
  const problems = [];
  if (js.length !== 1) problems.push(`registers ${js.length} journeys, expected 1`);
  if (/—/.test(src)) problems.push("contains an em dash");
  if (/\bXP\b|\blevel \d|\bLevel \d/.test(src)) problems.push("mentions XP or levels (cut from the design)");
  for (const j of js) {
    for (const k of ["id", "short", "title", "who", "theme", "steps"]) {
      if (!j[k]) problems.push(`missing ${k}`);
    }
    if (j.steps && (j.steps.length < 4 || j.steps.length > 8)) problems.push(`${j.steps.length} steps, want 4 to 8`);
    (j.steps || []).forEach((s, i) => {
      if (!s.label || !s.screen || !s.note) problems.push(`step ${i + 1} lacks label, screen or note`);
      if (s.note && s.note.length > 140) problems.push(`step ${i + 1} note is ${s.note.length} chars (max 140)`);
      if (s.screen && !s.screen.includes('class="app"')) problems.push(`step ${i + 1} screen is not wrapped in T.screen or T.bare`);
    });
  }
  console.log(problems.length ? `FAIL ${f}\n  - ${problems.join("\n  - ")}` : `PASS ${f}: "${js[0].title}", ${js[0].steps.length} steps`);
  bad += problems.length ? 1 : 0;
}
process.exit(bad ? 1 : 0);
