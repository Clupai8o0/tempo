(async () => {
  /* Cross-piece checks: where the workout (W), library and progress (L) and planner (P) pieces meet. */
  const wait = ms => new Promise(r => setTimeout(r, ms));
  const q = s => document.querySelector(s);
  const qa = s => [...document.querySelectorAll(s)];
  const out = [];
  const ok = (name, cond) => out.push((cond ? "PASS " : "FAIL ") + name);
  const home = async () => {
    if (sheetOpen) {
      closeSheet();
      await wait(250);
    }
    ui.workout = null;
    ui.screen = "tabs";
    ui.tab = "home";
    render();
    await wait(300);
  };

  localStorage.clear();
  state = freshState();
  state.profiles = demoProfiles();
  state.owner = "maya";
  state.current = "maya";
  save();
  await home();
  const p = me();
  const wd = isoWeekday(TODAY);

  /* P plan feeds W preview. */
  p.plans = [{ id: "pl-x", name: "Leg day", items: [{ id: "squat", sets: 3 }, { id: "rdl", sets: 3 }, { id: "plank", sets: 2 }] }];
  p.week = { [wd]: "pl-x" };
  save();
  await home();
  ok("home shows the planned day", (q(".today h2")?.textContent || "") === "Leg day");
  q("[data-act=start]").click();
  await wait(600);
  ok("preview title is the planned day", ui.screen === "preview" && /Leg day/.test(q("h1")?.textContent || ""));
  ok("preview lists the planned moves", previewRows(me()).rows.map(r => r.id).join() === "squat,rdl,plank");

  /* L sheet from the preview: no workout buttons. */
  const prow = q('#app [data-act="ex"], #app [data-act="wk-ex"], #app [data-act="pv-ex"]');
  prow?.click();
  await wait(450);
  ok("preview row opens the exercise sheet", sheetOpen && !!q("#sheet-body h2"));
  ok("preview sheet offers Add to today, not Swap", !!q('#sheet-body [data-act="add-today"]') && !q('#sheet-body [data-act="wk-swap"]'));
  closeSheet();
  await wait(300);

  /* W workout: name opens the L sheet with the swap button, which opens W's swap sheet. */
  q("[data-act=wk-go]").click();
  await wait(700);
  ok("workout started from the plan", ui.screen === "workout" && ui.workout.blocks.map(b => b.id).join() === "squat,rdl,plank");
  q('[data-act="wk-ex"][data-b="0"]')?.click();
  await wait(450);
  ok("workout sheet has Swap, not Add to today", !!q('#sheet-body [data-act="wk-swap"]') && !q('#sheet-body [data-act="add-today"]'));
  ok("workout sheet does not leave the workout", !q('#sheet-body [data-act="lift-open"]') && !q('#sheet-body [data-act="ex"]'));
  q('#sheet-body [data-act="wk-swap"]')?.click();
  await wait(450);
  ok("swap button opens the swap sheet", /^Swap/.test(q("#sheet-body h2")?.textContent || ""));
  const to = q('#sheet-body [data-act="wk-swap-to"]')?.dataset.id;
  q('#sheet-body [data-act="wk-swap-to"]')?.click();
  await wait(450);
  ok("swap from the sheet replaces the block", !!to && ui.workout.blocks[0].id === to);
  ok("still in the workout after swapping", ui.screen === "workout" && !sheetOpen);
  q("[data-act=leave]")?.click();
  await wait(300);
  q("[data-act=leave-yes]")?.click();
  await wait(700);
  ok("left the workout", ui.screen === "tabs");

  /* P hurt feeds W preview. */
  p.hurt = { area: "Knee", until: addDays(TODAY, 7) };
  save();
  await home();
  const hurtIds = planFor(me()).map(i => i.id);
  ok("knee: plan has no squat or rdl", !hurtIds.includes("squat") && !hurtIds.includes("rdl") && hurtIds.length > 0);
  q("[data-act=start]").click();
  await wait(600);
  ok("knee: preview follows the adjusted plan", previewRows(me()).rows.every(r => !["squat", "rdl"].includes(r.id)));
  ok("knee: preview says records stay quiet", /Easy day|quiet/i.test(q("#app")?.textContent || ""));
  p.hurt = null;
  save();
  await home();

  /* P easy day feeds W quiet workout. */
  todayOf(p).easy = true;
  save();
  await home();
  q("[data-act=start]").click();
  await wait(600);
  q("[data-act=wk-go]").click();
  await wait(700);
  ok("easy day: workout is quiet", ui.workout && ui.workout.quiet === true);
  ui.workout = null;
  todayOf(p).easy = false;
  save();
  await home();

  /* L custom exercise shows in W add and P picker. */
  ui.tab = "library";
  render();
  await wait(300);
  q('[data-act="lib-new"]')?.click();
  await wait(400);
  const nm = q("#lib-new-name");
  if (nm) {
    nm.value = "Landmine press";
    nm.dispatchEvent(new Event("input", { bubbles: true }));
  }
  q('[data-act="lib-new-muscle"][data-v="Shoulders"]')?.click();
  q('[data-act="lib-new-equip"][data-v="Barbell"]')?.click();
  await wait(100);
  q('[data-act="lib-new-save"]')?.click();
  await wait(500);
  const cx = (state.custom || []).find(e => e.name === "Landmine press");
  ok("custom exercise saved", !!cx);
  await home();
  startWorkout();
  await wait(600);
  q('[data-act="wk-add"]')?.click();
  await wait(450);
  ok("custom exercise in workout add sheet", !!cx && !!q(`#sheet-body [data-act="wk-add-to"][data-id="${cx.id}"]`));
  closeSheet();
  await wait(250);
  ui.workout = null;
  await home();
  ui.editPlan = null;
  q('[data-act="plan-open"]')?.click();
  await wait(500);
  q(`[data-act="plan-day"][data-d="${wd}"]`)?.click();
  await wait(350);
  q(`[data-act="plan-new"]`)?.click();
  await wait(500);
  q('[data-act="plan-add-ex"]')?.click();
  await wait(450);
  ok("custom exercise in day picker", !!cx && !!q(`#sheet-body [data-act="plan-pick-ex"][data-id="${cx.id}"]`));
  closeSheet();
  await wait(250);
  ui.editPlan = null;
  await home();

  /* W next-time hint shows on P home the next day. */
  p.nextHint = { text: "Next time: Same weights. Aim for one more rep.", date: addDays(TODAY, -1) };
  save();
  await home();
  ok("next-time hint on home", /Aim for one more rep/.test(q("#app")?.textContent || ""));

  /* Phone Back twice: a sheet opened by Back must not let the next Back leave the app. */
  await home();
  q("[data-act=start]").click();
  await wait(600);
  q("[data-act=wk-go]").click();
  await wait(800);
  const len0 = history.length;
  history.back();
  await wait(700);
  ok("back 1 in workout opens leave sheet", ui.screen === "workout" && sheetOpen && trapped);
  history.back();
  await wait(700);
  ok("back 2 closes the sheet and stays", ui.screen === "workout" && !sheetOpen && trapped);
  history.back();
  await wait(700);
  ok("back 3 asks again", ui.screen === "workout" && sheetOpen && trapped);
  ok("no extra history entries", history.length === len0);
  q("[data-act=leave-yes]")?.click();
  await wait(900);
  ok("leave drops the trap", ui.screen === "tabs" && trapped === false);
  q('[data-act="plan-open"]')?.click();
  await wait(600);
  q(`[data-act="plan-day"][data-d="${wd}"]`)?.click();
  await wait(350);
  q(`[data-act="plan-new"]`)?.click();
  await wait(600);
  q('[data-act="plan-add-ex"]')?.click();
  await wait(450);
  q('#sheet-body [data-act="plan-pick-ex"]:not([disabled])')?.click();
  await wait(200);
  q('[data-act="plan-picker-done"]')?.click();
  await wait(450);
  history.back();
  await wait(700);
  ok("dirty day: back asks to discard", ui.screen === "dayedit" && sheetOpen && trapped);
  history.back();
  await wait(700);
  ok("dirty day: back again keeps editing", ui.screen === "dayedit" && !sheetOpen && trapped);
  ui.editPlan.dirty = false;
  history.back();
  await wait(900);
  ok("clean day: back to the week", ui.screen === "week" && trapped);
  history.back();
  await wait(900);
  ok("week: back to tabs", ui.screen === "tabs" && trapped === false);
  ok("still no extra history entries", history.length === len0);
  ui.editPlan = null;

  /* P larger text keeps everything on screen. */
  state.bigText = true;
  save();
  for (const tab of ["home", "library", "progress", "you"]) {
    ui.screen = "tabs";
    ui.tab = tab;
    render();
    await wait(350);
    const dock = q(".dock")?.getBoundingClientRect();
    ok(`big text ${tab}: no sideways scroll`, document.documentElement.scrollWidth <= innerWidth + 1);
    ok(`big text ${tab}: dock fits`, !dock || (dock.left >= -1 && dock.right <= innerWidth + 1));
  }
  state.bigText = false;
  save();
  await home();
  return out.join("\n");
})()
