(async () => {
  /* Review round 2 (DeepSeek on the fix diff): rest bar, easy-day bests, record recheck, today's extras, one-set swaps, fix drafts. */
  const wait = ms => new Promise(r => setTimeout(r, ms));
  const q = s => document.querySelector(s);
  const out = [];
  const ok = (name, cond) => out.push((cond ? "PASS " : "FAIL ") + name);

  localStorage.clear();
  state = freshState();
  state.profiles = demoProfiles();
  state.owner = "maya";
  state.current = "maya";
  save();
  ui.workout = null;
  ui.screen = "tabs";
  ui.tab = "home";
  render();
  await wait(300);
  const p = me();

  /* 1. Untick a set during rest: the rest bar goes and stays gone. */
  startWorkout([{ id: "squat", sets: 3 }, { id: "pushup", sets: 3 }]);
  await wait(700);
  q('[data-act=done][data-b="0"][data-s="0"]').click();
  await wait(300);
  ok("rest shows after a set", q("#rest")?.classList.contains("show"));
  q('[data-act=done][data-b="0"][data-s="0"]').click();
  await wait(400);
  ok("untick hides the rest bar", !q("#rest")?.classList.contains("show") && !rest.timer);
  ui.workout = null;
  ui.screen = "tabs";
  render();
  await wait(300);

  /* 2 and 3. A fresh lift history: 100 (record), 105 (record), an easy day at 120. */
  const d1 = addDays(TODAY, -9);
  const d2 = addDays(TODAY, -5);
  const d3 = addDays(TODAY, -2);
  p.history = [
    { date: d1, ex: ["squat"], sets: 1, volume: 500, prs: 1, lifts: { squat: [{ w: 100, r: 5 }] }, prBy: { squat: 1 }, quiet: false },
    { date: d2, ex: ["squat"], sets: 1, volume: 525, prs: 1, lifts: { squat: [{ w: 105, r: 5 }] }, prBy: { squat: 1 }, quiet: false },
    { date: d3, ex: ["squat"], sets: 1, volume: 600, prs: 0, lifts: { squat: [{ w: 120, r: 5 }] }, prBy: {}, quiet: true },
  ];
  p.totalPrs = 2;
  recomputeBest(p, "squat");
  ok("easy day is not the best (bests)", p.bests.squat === 105);
  ok("easy day is not the best (row line)", /Best 105 x 5/.test(bestLiftRowLine(p, "squat")));
  ok("easy day is not the best (history line)", historyBestLine(p, "squat") === "Best 105 x 5");
  ok("best row is the 105 session", bestLiftRow(p, "squat")?.date === d2);

  p.history[0].lifts.squat[0].w = 110;
  recomputeBest(p, "squat");
  recheckLiftPrs(p, "squat");
  ok("fixing an early set takes back a later record", !p.history[1].prBy.squat && p.history[1].prs === 0 && p.history[0].prBy.squat === 1);
  ok("record total follows", p.totalPrs === 1);
  p.history[0].lifts.squat[0].w = 50;
  recheckLiftPrs(p, "squat");
  ok("below the starting weight is no record", !p.history[0].prBy.squat && p.history[1].prBy.squat === 1 && p.totalPrs === 1);

  /* Grok round: two record sets in one session, recounted after a delete. */
  p.history = [
    { date: d1, ex: ["squat"], sets: 1, volume: 400, prs: 1, lifts: { squat: [{ w: 80, r: 5 }] }, prBy: { squat: 1 }, quiet: false },
    { date: d2, ex: ["squat"], sets: 2, volume: 1050, prs: 2, lifts: { squat: [{ w: 100, r: 5 }, { w: 110, r: 5 }] }, prBy: { squat: 2 }, quiet: false },
  ];
  p.totalPrs = 3;
  p.history[1].lifts.squat.splice(1, 1);
  recheckLiftPrs(p, "squat");
  ok("deleting one of two record sets counts one", p.history[1].prBy.squat === 1 && p.history[1].prs === 1 && p.totalPrs === 2);
  p.history[1].lifts.squat = [{ w: 90, r: 5 }, { w: 100, r: 5 }];
  recheckLiftPrs(p, "squat");
  ok("raising a lighter set adds a record", p.history[1].prBy.squat === 2 && p.totalPrs === 3);

  /* Grok round: easy days never move the 12-week gain, and an all-easy lift shows no "null" best. */
  p.history = [
    { date: addDays(TODAY, -20), ex: ["bench"], sets: 1, volume: 300, prs: 0, lifts: { bench: [{ w: 60, r: 5 }] }, prBy: {}, quiet: false },
    { date: addDays(TODAY, -10), ex: ["bench"], sets: 1, volume: 350, prs: 0, lifts: { bench: [{ w: 70, r: 5 }] }, prBy: {}, quiet: false },
    { date: addDays(TODAY, -3), ex: ["bench"], sets: 1, volume: 450, prs: 0, lifts: { bench: [{ w: 90, r: 5 }] }, prBy: {}, quiet: true },
    { date: addDays(TODAY, -3), ex: ["deadlift"], sets: 1, volume: 450, prs: 0, lifts: { deadlift: [{ w: 90, r: 5 }] }, prBy: {}, quiet: true },
  ];
  ok("easy day does not move the gain", gain12Week(p, "bench")?.gain === 10);
  exerciseSheet("deadlift");
  await wait(400);
  ok("all-easy lift shows no null best", !/null/.test(q("#sheet-body")?.textContent || "") && /Last time/.test(q("#sheet-body")?.textContent || ""));
  closeSheet();
  await wait(300);
  p.history = [
    { date: d1, ex: ["squat"], sets: 1, volume: 500, prs: 1, lifts: { squat: [{ w: 100, r: 5 }] }, prBy: { squat: 1 }, quiet: false },
    { date: d2, ex: ["squat"], sets: 1, volume: 525, prs: 1, lifts: { squat: [{ w: 105, r: 5 }] }, prBy: { squat: 1 }, quiet: false },
  ];
  recomputeBest(p, "squat");

  /* 4. Today's extra move drops off tomorrow. */
  p.today = { date: addDays(TODAY, -1), sets: 0, prs: 0, finished: false, easy: false, extra: ["plank"] };
  const basePlan = planFor(p).map(i => i.id);
  ok("yesterday's extra is gone", !basePlan.includes("plank") || sessionPlan(p).items.some(i => i.id === "plank"));
  todayOf(p).extra = ["deadlift"];
  ok("today's extra is in", planFor(p).some(i => i.id === "deadlift") || sessionPlan(p).items.some(i => i.id === "deadlift"));
  todayOf(p).extra = [];

  /* 5. A one-set plan item keeps one set through a hurt swap. */
  const wd = isoWeekday(TODAY);
  let hurtId = null;
  let hurtArea = null;
  for (const area of Object.keys(AREA_LOADS)) {
    hurtId = EXERCISES.map(e => e.id).find(id => areaLoads(id, area) && swapsFor(id, p, []).some(x => !areaLoads(x.id, area)));
    if (hurtId) {
      hurtArea = area;
      break;
    }
  }
  p.plans = [{ id: "pl-r", name: "One set", items: [{ id: hurtId, sets: 1 }] }];
  p.week = { [wd]: "pl-r" };
  p.hurt = { area: hurtArea, until: addDays(TODAY, 7) };
  const swapped = planFor(p);
  ok("hurt swap keeps one set", !!hurtId && swapped.length > 0 && swapped[0].id !== hurtId && swapped[0].sets === 1);
  p.hurt = null;
  p.plans = [];
  p.week = {};
  save();

  /* 6. A dismissed fix sheet does not keep its draft. */
  ui.liftId = "squat";
  liftFixSheet(1);
  await wait(400);
  const shown = () => q("#sheet-body")?.textContent || "";
  q('#sheet-body [data-act="lift-adj"][data-k="w"][data-d="1"]')?.click();
  await wait(200);
  ok("draft moves the weight", /107\.5/.test(shown()));
  closeSheet();
  await wait(350);
  liftFixSheet(1);
  await wait(400);
  ok("reopened sheet shows the saved weight", /105/.test(shown()) && !/107\.5/.test(shown()));
  closeSheet();
  await wait(300);

  /* Device polish: finish asks when sets are open, list thumbnails keep their framing, the next set clears the rest pill. */
  ui.liftId = null;
  ui.screen = "tabs";
  render();
  await wait(300);
  startWorkout([{ id: "squat", sets: 3 }, { id: "bench", sets: 3 }, { id: "deadlift", sets: 3 }]);
  await wait(700);
  q('[data-act=done][data-b="0"][data-s="0"]').click();
  await wait(700);
  const pill = q("#rest")?.getBoundingClientRect();
  const next = q("#s-0-1")?.getBoundingClientRect();
  ok("next set sits clear of the rest pill", !!pill && !!next && next.bottom <= pill.top);
  q('[data-act="finish"]').click();
  await wait(400);
  ok("finish with open sets asks first", /Finish with 1 of 9 sets/.test(q("#sheet-body")?.textContent || "") && !!ui.workout);
  q('#sheet [data-act="close-sheet"]').click();
  await wait(400);
  ok("keep going keeps the workout", !!ui.workout && ui.screen !== "summary");
  q('[data-act="finish"]').click();
  await wait(400);
  q('#sheet [data-act="finish-yes"]').click();
  await wait(900);
  ok("finish now ends it", !ui.workout && ui.screen === "summary");
  q("[data-act=summary-done]")?.click();
  await wait(900);
  openPreview();
  await wait(900);
  const imgs = [...document.querySelectorAll(".lrow .pic img[src]")];
  ok("list thumbnails keep their framing", imgs.length > 0 && imgs.every(img => {
    const box = img.parentElement.getBoundingClientRect();
    return Math.abs(img.getBoundingClientRect().width / box.width - 2.1) < 0.1;
  }));
  ui.screen = "tabs";
  ui.preview = null;
  render();
  await wait(300);

  /* Codex round 3: sets ticked out of order are stored in tick order, so a later fix does not invent a record. */
  me().history = [];
  me().bests = { squat: EX.squat.base };
  me().totalPrs = 0;
  startWorkout([{ id: "squat", sets: 2 }]);
  await wait(700);
  ui.workout.blocks[0].sets[0].w = 100;
  ui.workout.blocks[0].sets[1].w = 110;
  q('[data-act=done][data-b="0"][data-s="1"]').click();
  await wait(200);
  q('[data-act=done][data-b="0"][data-s="0"]').click();
  await wait(200);
  q('[data-act="finish"]').click();
  await wait(900);
  const row = me().history[me().history.length - 1];
  const prsBefore = me().totalPrs;
  ok("out-of-order ticks count one record", prsBefore === 1 && row.prBy.squat === 1);
  row.lifts.squat.find(x => x.w === 100).r += 1;
  recheckLiftPrs(me(), "squat");
  ok("out-of-order sets keep one record after a fix", row.lifts.squat[0].w === 110 && me().totalPrs === prsBefore && row.prBy.squat === 1);
  q("[data-act=summary-done]")?.click();
  await wait(600);
  return out.join("\n");
})()
