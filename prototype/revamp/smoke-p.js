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

  q('[data-act="plan-open"]')?.click();
  await wait(450);
  ok("plan opens week screen", ui.screen === "week");
  ok("week has 7 day rows", qa("[data-act=plan-day]").length === 7);

  history.back();
  await wait(700);
  ok("week phone back to tabs", ui.screen === "tabs");
  ok("week back trapped false", trapped === false);

  q('[data-act="plan-open"]')?.click();
  await wait(450);
  const p = me();
  seedPlansIfNeeded(p);
  const planId = p.plans[0].id;
  const todayWd = isoWeekday(TODAY);
  q(`[data-act="plan-day"][data-d="${todayWd}"]`)?.click();
  await wait(300);
  q(`[data-act="plan-pick"][data-d="${todayWd}"][data-id="${planId}"]`)?.click();
  await wait(450);
  ui.screen = "tabs";
  ui.tab = "home";
  render();
  await wait(200);
  const homeName = q(".today h2")?.textContent || "";
  ok("home today uses planned name", homeName === p.plans[0].name);

  q('[data-act="plan-open"]')?.click();
  await wait(450);
  const fri = 5;
  q(`[data-act="plan-day"][data-d="${fri}"]`)?.click();
  await wait(300);
  q('[data-act="plan-new"]')?.click();
  await wait(450);
  ok("day builder opens", ui.screen === "dayedit");
  q('[data-act="plan-add-ex"]')?.click();
  await wait(300);
  q('[data-act="plan-pick-ex"][data-id="pushup"]')?.click();
  await wait(200);
  q('[data-act="plan-pick-ex"][data-id="curl"]')?.click();
  await wait(200);
  q('[data-act="plan-picker-done"]')?.click();
  await wait(300);
  q('[data-act="plan-target"][data-i="0"]')?.click();
  await wait(300);
  q('[data-act="plan-step"][data-k="sets"][data-d="1"]')?.click();
  await wait(100);
  q('[data-act="plan-target-save"]')?.click();
  await wait(300);
  q('[data-act="plan-save"]')?.click();
  await wait(450);
  ok("save returns to week", ui.screen === "week");
  const friRow = q(`[data-act="plan-day"][data-d="${fri}"] .plan-name`)?.textContent || "";
  ok("friday shows new plan", friRow !== "Rest" && friRow.length > 0);

  ui.editPlan = { day: 6, plan: { id: null, name: "Scratch", items: [{ id: "plank", sets: 3, reps: 45, w: 0 }] }, dirty: true };
  go("dayedit", "fwd");
  await wait(450);
  q('[data-act="plan-day-back"]')?.click();
  await wait(300);
  ok("dirty back asks discard", /Discard this day/.test($("#sheet-body")?.textContent || ""));
  q('[data-act="plan-discard-no"]')?.click();
  await wait(200);
  q('[data-act="plan-day-back"]')?.click();
  await wait(300);
  q('[data-act="plan-discard-yes"]')?.click();
  await wait(450);
  ok("discard lands on week", ui.screen === "week");

  const pm = me();
  if (!pm.week) {
    pm.week = {};
  }
  pm.week[String(todayWd)] = null;
  delete pm.week[String(todayWd)];
  pm.week[String(1)] = planId;
  pm.week[String(3)] = planId;
  save();
  go("tabs", "back");
  await wait(450);
  swapView(renderHome());
  afterRender();
  await wait(200);
  ok("planned rest shows Rest day", q(".today h2")?.textContent === "Rest day");
  ok("planned rest train anyway", (q('[data-act="start"]')?.textContent || "").includes("Train anyway"));

  go("tabs", "back");
  ui.tab = "you";
  swapView(renderYou());
  afterRender();
  await wait(200);
  q('[data-act="you-easy"]')?.click();
  await wait(200);
  ok("easy day on in you", todayOf(me()).easy === true);
  ui.tab = "home";
  swapView(renderHome());
  afterRender();
  await wait(200);
  ok("easy line on home", /Easy day/.test(document.body.textContent));
  ok("easy makes quiet day", isQuietDay(me()) === true);

  ui.tab = "you";
  swapView(renderYou());
  afterRender();
  await wait(200);
  q('[data-act="you-hurt"]')?.click();
  await wait(300);
  q('[data-act="you-hurt-area"][data-v="Knee"]')?.click();
  await wait(200);
  q('[data-act="you-hurt-go"]')?.click();
  await wait(450);
  ok("hurt removes squat from plan", !planFor(me()).some(i => i.id === "squat"));
  ok("adjusted screen open", ui.screen === "adjusted");
  ok("adjusted lists squat change", /squat/i.test(document.body.textContent));

  q('[data-act="plan-adjusted-done"]')?.click();
  await wait(450);
  q('[data-act="you-break"]')?.click();
  await wait(300);
  q('[data-act="you-break-start"]')?.click();
  await wait(450);
  ui.tab = "home";
  swapView(renderHome());
  afterRender();
  await wait(200);
  ok("break card visible", /week goal is paused/i.test(document.body.textContent));
  ok("break goal line", /Week goal paused/.test(document.body.textContent));
  q('[data-act="day-break-end"]')?.click();
  await wait(200);
  ok("end break restores today card", !!q(".today"));

  ui.tab = "you";
  swapView(renderYou());
  afterRender();
  await wait(200);
  const rs = q('[data-act="tog"][data-k="restSound"]');
  const bt = q('[data-act="tog"][data-k="bigText"]');
  const rs0 = !!state.restSound;
  rs?.click();
  await wait(100);
  ok("rest sound toggles", state.restSound !== rs0);
  q('[data-act="tog"][data-k="bigText"]')?.click();
  await wait(100);
  ok("big text toggles state", !!state.bigText);
  ok("big text html class", document.documentElement.classList.contains("big-text"));

  let blobCalled = false;
  const origCreate = URL.createObjectURL;
  URL.createObjectURL = () => { blobCalled = true; return "blob:stub"; };
  q('[data-act="you-export"]')?.click();
  await wait(200);
  URL.createObjectURL = origCreate;
  ok("export triggers download", blobCalled);

  q('[data-tab="you"]')?.click();
  await wait(300);
  q('[data-act="switch"]')?.click();
  await wait(450);
  q('[data-act="pick"][data-id="theo"]')?.click();
  await wait(500);
  ui.tab = "you";
  render();
  await wait(400);
  q('[data-act="you-delete"]')?.click();
  await wait(300);
  q('[data-act="you-delete-yes"]')?.click();
  await wait(700);
  ok("delete non-owner removes profile", !state.profiles.some(x => x.id === "theo"));
  ok("delete lands on who", ui.screen === "who");

  return out.join("\n");
})()
