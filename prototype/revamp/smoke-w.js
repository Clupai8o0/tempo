(async () => {
  const wait = ms => new Promise(r => setTimeout(r, ms));
  const q = s => document.querySelector(s);
  const qa = s => [...document.querySelectorAll(s)];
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

  q('[data-act="start"]')?.click();
  await wait(450);
  ok("preview opens from home start", ui.screen === "preview");

  q('[data-act="wk-back"]')?.click();
  await wait(450);
  ok("preview in-app back to tabs", ui.screen === "tabs" && trapped === false);

  q('[data-act="start"]')?.click();
  await wait(450);
  history.back();
  await wait(700);
  ok("phone back from preview", ui.screen === "tabs" && trapped === false);

  q('[data-act="start"]')?.click();
  await wait(450);
  const fullMins = q('[data-act="wk-go"]')?.textContent?.match(/about (\d+)/)?.[1];
  const chip30 = qa('[data-act="wk-time"]').find(b => b.dataset.v === "30");
  chip30?.click();
  await wait(450);
  ok("time chip strikes rows", !!q(".wk-prev-row.cut s"));
  const shortMins = q('[data-act="wk-go"]')?.textContent?.match(/about (\d+)/)?.[1];
  ok("start minutes drop", fullMins && shortMins && Number(shortMins) < Number(fullMins));
  ok("maya squat last time line", !!lastLift(me(), "squat") && /Last time/.test(document.body.textContent));

  q('[data-act="wk-go"]')?.click();
  await wait(450);
  const planLen = previewKeptItems(previewRows(me()).rows).length;
  ok("start builds kept blocks only", ui.workout && ui.workout.blocks.length === planLen);

  q('[data-act="leave"]')?.click();
  await wait(200);
  q('[data-act="leave-yes"]')?.click();
  await wait(450);

  q('[data-act="start"]')?.click();
  await wait(450);
  q('[data-act="wk-go"]')?.click();
  await wait(450);

  let squatBi = ui.workout.blocks.findIndex(b => b.id === "squat");
  ok("squat block for swap", squatBi >= 0);
  if (squatBi >= 0) {
    q(`[data-act="wk-swap"][data-b="${squatBi}"]`)?.click();
    await wait(450);
    const swapTo = q('[data-act="wk-swap-to"]');
    const newId = swapTo?.dataset.id;
    swapTo?.click();
    await wait(450);
    ok("swap no done sets replaces", newId && ui.workout.blocks[squatBi].id === newId);
  } else {
    ok("swap no done sets replaces", false);
  }

  q('[data-act="leave"]')?.click();
  await wait(200);
  q('[data-act="leave-yes"]')?.click();
  await wait(450);
  q('[data-act="start"]')?.click();
  await wait(450);
  q('[data-act="wk-go"]')?.click();
  await wait(450);

  squatBi = ui.workout.blocks.findIndex(b => b.id === "squat");
  if (squatBi >= 0) {
    q(`[data-act="done"][data-b="${squatBi}"][data-s="0"]`)?.click();
    await wait(400);
    const before = ui.workout.blocks.length;
    q(`[data-act="wk-swap"][data-b="${squatBi}"]`)?.click();
    await wait(450);
    q('[data-act="wk-swap-to"]')?.click();
    await wait(450);
    ok("swap after one done splits", ui.workout.blocks.length > before && ui.workout.blocks[squatBi].id === "squat");
  } else {
    ok("swap after one done splits", false);
  }

  q('[data-act="wk-add"]')?.click();
  await wait(450);
  q('[data-act="wk-add-to"][data-id="plank"]')?.click();
  await wait(450);
  ok("add exercise plank", ui.workout.blocks.some(b => b.id === "plank"));

  const pBi = ui.workout.blocks.findIndex(b => b.id === "plank");
  if (pBi >= 0) {
    q(`[data-act="wk-hold-start"][data-b="${pBi}"][data-s="0"]`)?.click();
    await wait(1300);
    q(`[data-act="wk-hold-stop"][data-b="${pBi}"][data-s="0"]`)?.click();
    await wait(450);
    const set = ui.workout.blocks[pBi].sets[0];
    ok("plank hold done r >= 1", set && set.done && set.r >= 1);
  } else {
    ok("plank hold done r >= 1", false);
  }

  if (q('[data-act="finish"]')?.disabled) {
    ui.workout.blocks.forEach((b, bi) => {
      b.sets.forEach((s, si) => {
        if (!s.done && !EX[b.id].hold) {
          q(`[data-act="done"][data-b="${bi}"][data-s="${si}"]`)?.click();
        }
      });
    });
    await wait(400);
  }
  q('[data-act="finish"]')?.click();
  await wait(350);
  q('#sheet [data-act="finish-yes"]')?.click();
  await wait(450);
  q('[data-act="feel"][data-v="Easy"]')?.click();
  await wait(100);
  ok("feel easy next time", /2\.5 kg more|One more rep|A little more/.test(q("#wk-next-text")?.textContent || ""));
  q('[data-act="summary-done"]')?.click();
  await wait(450);
  ok("summary-done next bump", me().nextBump && Object.values(me().nextBump).includes(2.5));

  const p = me();
  todayOf(p).easy = true;
  save();
  startWorkout(planFor(p).slice(0, 2).map(i => ({ id: i.id, sets: 1 })));
  await wait(450);
  const bi = ui.workout.blocks.findIndex(b => EX[b.id].base > 0);
  if (bi >= 0) {
    const id = ui.workout.blocks[bi].id;
    const best = p.bests[id];
    const btn = q(`[data-act="done"][data-b="${bi}"][data-s="0"]`);
    if (btn) {
      ui.workout.blocks[bi].sets[0].w = best + 15;
      completeSet(bi, 0, btn);
      await wait(300);
      ok("quiet day no pr", ui.workout.quiet && p.bests[id] === best && !ui.workout.blocks[bi].sets[0].pr);
    } else {
      ok("quiet day no pr", ui.workout.quiet);
    }
  } else {
    ok("quiet day no pr", isQuietDay(p));
  }

  if (sheetOpen) {
    closeSheet();
    await wait(300);
  }
  history.back();
  await wait(700);
  ok("phone back in workout leave sheet", sheetOpen === true);
  q('[data-act="close-sheet"]')?.click();
  await wait(300);

  return out.join("\n");
})()
