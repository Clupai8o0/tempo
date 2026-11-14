(async () => {
  const wait = ms => new Promise(r => setTimeout(r, ms));
  const q = s => document.querySelector(s);
  const qa = s => document.querySelectorAll(s);
  const out = [];
  const ok = (name, cond) => out.push((cond ? "PASS " : "FAIL ") + name);

  localStorage.clear();
  state = freshState();
  state.profiles = demoProfiles();
  state.owner = "maya";
  state.current = "maya";
  save();
  ui = { screen: "tabs", tab: "home", filter: "All", query: "", workout: null, summary: null, pinTarget: null, pinBuf: "" };
  render();
  await wait(400);

  q('[data-act="tab"][data-tab="library"]')?.click();
  await wait(450);
  ok("maya: no fits my kit chip", !q('[data-act="lib-kit"]'));
  ok("maya: squat visible in library", !!q('[data-act="ex"][data-id="squat"]'));

  const p = me();
  p.kit = ["Bands"];
  save();
  swapView(renderLibrary());
  afterRender();
  await wait(200);
  ok("bands kit: chip shows", !!q('[data-act="lib-kit"]'));
  ok("bands kit: squat hidden", !q('[data-act="ex"][data-id="squat"]'));
  q('[data-act="lib-kit"]')?.click();
  await wait(200);
  ok("bands kit: toggle off shows squat", !!q('[data-act="ex"][data-id="squat"]'));

  me().kit = ["Full gym"];
  save();
  swapView(renderLibrary());
  afterRender();
  await wait(200);
  q('[data-act="ex"][data-id="squat"]')?.click();
  await wait(450);
  ok("squat sheet: your numbers", /Best/.test(document.getElementById("sheet-body")?.textContent || ""));
  const swapBtns = qa('#sheet-body [data-act="ex"]');
  ok("squat sheet: up to 3 swaps", swapBtns.length > 0 && swapBtns.length <= 3);
  if (swapBtns[0]) {
    swapBtns[0].click();
    await wait(450);
    ok("swap opens other exercise", q("#sheet-body h2")?.textContent !== "Back squat");
  }

  q('[data-act="close-sheet"]')?.click();
  await wait(300);
  q('[data-act="lib-new"]')?.click();
  await wait(450);
  ok("add own: save disabled empty", q('[data-act="lib-new-save"]')?.disabled);
  const nm = q("#lib-new-name");
  if (nm) {
    nm.value = "Landmine press";
    nm.dispatchEvent(new Event("input"));
  }
  await wait(50);
  ok("add own: still disabled without muscle", q('[data-act="lib-new-save"]')?.disabled);
  q('[data-act="lib-new-muscle"][data-v="Chest"]')?.click();
  await wait(50);
  ok("add own: enabled with name and muscle", !q('[data-act="lib-new-save"]')?.disabled);
  q('[data-act="lib-new-save"]')?.click();
  await wait(500);
  const customId = state.custom?.[state.custom.length - 1]?.id;
  ok("add own: in state.custom", state.custom?.some(x => x.name === "Landmine press"));
  ok("add own: waiting for drawing list", /Waiting for a drawing/.test(document.body.textContent) && !!q(`[data-act="ex"][data-id="${customId}"]`));
  render();
  await wait(300);
  ok("add own: survives render", !!q(`[data-act="ex"][data-id="${customId}"]`));

  q('[data-act="tab"][data-tab="progress"]')?.click();
  await wait(450);
  ok("progress: your lifts heading", /Your lifts/.test(document.body.textContent));
  ok("progress: your lifts rows", qa('[data-act="lift-open"]').length > 0);
  ok("progress: 7 muscle rows", qa(".mus-row").length === 7);

  qa('[data-act="lift-open"][data-id="squat"]')[0]?.click();
  await wait(450);
  ok("lift page: polyline chart", !!q(".lift-line polyline"));
  history.back();
  await wait(700);
  ok("lift back: on tabs", ui.screen === "tabs");
  ok("lift back: trapped false", trapped === false);

  ui.liftId = "squat";
  go("lift", "fwd");
  await wait(450);
  let sessBtn = q('[data-act="lift-fix"]');
  ok("lift page: session row", !!sessBtn);
  const fixHi = sessBtn?.dataset.hi;
  const entry = me().history[Number(fixHi)];
  const beforeBest = me().bests.squat;
  if (entry) {
    entry.lifts.squat = [{ w: beforeBest, r: 5 }, { w: beforeBest - 10, r: 5 }];
    save();
    go("lift", "fwd");
    await wait(450);
    sessBtn = q(`[data-act="lift-fix"][data-hi="${fixHi}"]`);
  }
  sessBtn?.click();
  await wait(450);
  for (let i = 0; i < 8; i++) {
    q('[data-act="lift-adj"][data-k="w"][data-d="-1"]')?.click();
    await wait(80);
  }
  const warnText = q(".lift-fix-warn")?.textContent || "";
  q('[data-act="lift-save"]')?.click();
  await wait(500);
  ok("fix set: warning names the real next best", warnText.includes(`back to ${me().bests.squat} x`));
  const nextBest = Math.max(...liftHistory(me(), "squat").map(x => topSet(x.sets).w));
  ok("fix set: bests dropped to next best", me().bests.squat < beforeBest && me().bests.squat === nextBest);

  q(`[data-act="lift-fix"][data-hi="${fixHi}"]`)?.click();
  await wait(450);
  const pick = () => me().history[Number(fixHi)]?.lifts.squat.length;
  const beforeSets = pick();
  q('[data-act="lift-del"]')?.click();
  await wait(500);
  const afterSets = pick();
  ok("delete set: count lowered", afterSets < beforeSets);

  return out.join("\n");
})()
