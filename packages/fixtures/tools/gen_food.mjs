// Writes packages/fixtures/v2 (food rules, docs/23 F0).
// Usage: node --experimental-strip-types packages/fixtures/tools/gen_food.mjs <nomnom checkout>
// Seeded, so two runs give the same bytes.
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const root = process.argv[2];
if (!root) {
  throw new Error("Pass the path of the nomnom checkout");
}
const load = (name) => import(pathToFileURL(resolve(root, "lib/services", name)).href);
const { estimateBurn, allowedPaces, recommendTarget, FLOOR_KCAL } = await load("recommend.ts");
const { localDateOf, notAhead, addDays, daysBetween, eachDay } = await load("time.ts");

const out = join(dirname(fileURLToPath(import.meta.url)), "../v2");
const NOMNOM = "nomnom@062f2f3";

let state = 0x7e3b0;
function random()
{
  state = (state + 0x6d2b79f5) | 0;
  let t = Math.imul(state ^ (state >>> 15), 1 | state);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}
const int = (min, max) => min + Math.floor(random() * (max - min + 1));
const pick = (list) => list[int(0, list.length - 1)];
const upper = (value) => value === null ? null : value.toUpperCase();
const lower = (value) => value === null ? null : value.toLowerCase();

const SEXES = ["female", "male", "average"];
const GOALS = ["lose", "keep", "gain", "track"];
const PACES = [null, "gentle", "steady", "faster", "lean"];

// Error messages become codes: fixtures hold no display text.
const CODES = [
  [/^age must be/, "age_out_of_range"],
  [/^heightCm must be/, "height_out_of_range"],
  [/^weightKg must be/, "weight_out_of_range"],
  [/^activity must be/, "activity_out_of_range"],
  [/^The adult equations/, "under_19"],
  [/^Loss pace is not allowed/, "loss_pace_not_allowed"],
  [/^Unknown gain pace/, "unknown_gain_pace"],
];
function attempt(run)
{
  try {
    return run();
  } catch (error) {
    if (error.code) {
      return { error: error.code };
    }
    const match = CODES.find(([pattern]) => pattern.test(error.message));
    if (!match) {
      throw error;
    }
    return { error: match[1] };
  }
}
function fail(code)
{
  throw Object.assign(new Error(code), { code });
}

function file(fn, source)
{
  const cases = [];
  const names = new Set();
  return {
    fn, source, cases,
    add(name, input, output)
    {
      let unique = name;
      for (let n = 2; names.has(unique); n++) {
        unique = `${name}_${n}`;
      }
      names.add(unique);
      cases.push({ name: unique, in: input, out: output });
    },
  };
}

// ── recommend.ts, run for real ──────────────────────────────────────────────

const toProfile = (p) => ({
  sex: upper(p.sex), age: p.age, heightCm: p.height_cm, weightKg: p.weight_kg, activity: p.activity,
  goal: upper(p.goal), pace: upper(p.pace) ?? undefined, noAutoTarget: p.no_auto_target,
});

function recommendation(p)
{
  return attempt(() => {
    const r = recommendTarget(toProfile(p));
    if (r.kind === "NONE") {
      return { kind: "none", reason: lower(r.reason) };
    }
    return {
      kind: "target", burn_kcal: r.burnKcal, target_kcal: r.targetKcal, target_kj: r.targetKj,
      pace_kg_per_week: r.paceKgPerWeek, floor_applied: r.floorApplied, cap_applied: r.capApplied,
    };
  });
}

const body = (over = {}) => ({
  sex: "female", age: 30, height_cm: 165, weight_kg: 65, activity: 1, goal: "lose", pace: null,
  no_auto_target: false, ...over,
});

const targets = file("food_targets", NOMNOM);
const recommend = (name, p) => targets.add(name, { call: "recommend", ...p }, recommendation(p));

for (const sex of SEXES) {
  for (let activity = 1; activity <= 4; activity++) {
    for (const goal of GOALS) {
      for (const pace of PACES) {
        recommend(`matrix_${sex}_a${activity}_${goal}_${pace ?? "default"}`,
          body({ sex, activity, goal, pace, age: int(20, 64), height_cm: int(150, 195), weight_kg: int(55, 120) }));
      }
    }
  }
}
for (const age of [0, 18, 19, 64, 65, 120, 121, -1]) {
  for (const goal of GOALS) {
    recommend(`age_${age}_${goal}`, body({ age, goal, weight_kg: 90 }));
  }
  recommend(`age_${age}_screened`, body({ age, no_auto_target: true }));
}
// Height 200 makes BMI = weight / 4, so the 18.5 and 30 edges are exact.
for (const weight_kg of [73.9, 74, 74.1, 119.9, 120, 120.1]) {
  for (const age of [30, 65]) {
    for (const pace of [null, "gentle", "steady"]) {
      recommend(`bmi_${weight_kg}_age_${age}_${pace ?? "default"}`, body({ sex: "male", age, height_cm: 200, weight_kg, pace }));
    }
  }
}
// The floor reached and the cap applied, from the worked examples and around them.
recommend("floor_reached", body({ age: 62, height_cm: 150, weight_kg: 62 }));
recommend("cap_applied", body({ weight_kg: 52, pace: "faster" }));
recommend("burn_under_floor_lose", body({ sex: "male", age: 64, height_cm: 120, weight_kg: 36 }));
recommend("burn_under_floor_keep", body({ sex: "male", age: 64, height_cm: 120, weight_kg: 36, goal: "keep" }));
for (let weight_kg = 46; weight_kg <= 70; weight_kg += 2) {
  recommend(`cap_sweep_${weight_kg}`, body({ weight_kg, pace: "faster" }));
}
for (const [field, values] of [["height_cm", [99, 100, 250, 251, "NaN", "Infinity"]], ["weight_kg", [24, 25, 350, 351, "NaN", "-Infinity"]], ["activity", [0, 5]]]) {
  for (const value of values) {
    const p = body({ goal: "keep", [field]: value });
    const real = { ...p, [field]: typeof value === "string" ? Number(value) : value };
    targets.add(`range_${field}_${value}`, { call: "recommend", ...p }, recommendation(real));
  }
}
for (let i = 0; i < 60; i++) {
  recommend(`random_${i}`, body({
    sex: pick(SEXES), age: int(16, 90), height_cm: int(140, 205), weight_kg: int(40, 180) + pick([0, 0.5]),
    activity: int(1, 4), goal: pick(GOALS), pace: pick(PACES), no_auto_target: random() < 0.1,
  }));
}
for (const sex of SEXES) {
  for (let activity = 1; activity <= 4; activity++) {
    for (const age of [18, 19, 40]) {
      const p = body({ sex, activity, age, height_cm: 178, weight_kg: 80 });
      targets.add(`burn_${sex}_a${activity}_${age}`, { call: "estimate_burn", ...p },
        attempt(() => ({ burn_kcal: estimateBurn(toProfile(p)) })));
    }
  }
}

// Verbatim from lib/services/profile.ts lines 12-49 (buildOptions), with the zod
// AboutYou ranges from lib/contract.ts and messages turned into codes. proteinG is dropped.
function buildOptions(answers, todayYear, clinicianTarget = false)
{
  if (answers.birthYear < 1900 || answers.birthYear > 2100) {
    fail("birth_year_out_of_range");
  }
  if (answers.heightCm < 100 || answers.heightCm > 250) {
    fail("height_out_of_range");
  }
  if (answers.weightKg < 25 || answers.weightKg > 350) {
    fail("weight_out_of_range");
  }
  if (answers.activity < 1 || answers.activity > 4) {
    fail("activity_out_of_range");
  }
  const age = todayYear - answers.birthYear;
  if (age < 0 || age > 120) {
    fail("birth_year_out_of_range");
  }
  const none = age - 1 < 19 ? "UNDER_19" : answers.noAutoTarget || clinicianTarget ? "NO_AUTO_TARGET" : null;
  if (none) {
    return { none, burnKcal: null, options: [], defaultLosePace: null };
  }
  const about = { ...answers, age };
  const paces = allowedPaces({ ...about, goal: "KEEP" });
  const choices = [
    { goal: "KEEP", pace: null },
    ...paces.lose.map((pace) => ({ goal: "LOSE", pace })),
    ...paces.gain.map((pace) => ({ goal: "GAIN", pace })),
  ];
  const options = choices.map(({ goal, pace }) => {
    const result = recommendTarget({ ...about, goal, pace: pace ?? undefined });
    const { targetKcal, targetKj, floorApplied, capApplied, paceKgPerWeek } = result;
    return { goal, pace, targetKcal, targetKj, floorApplied, capApplied, kgPerWeek: paceKgPerWeek };
  });
  return { none: null, burnKcal: Math.round(estimateBurn(about)), options, defaultLosePace: paces.lose.length === 0 ? null : age >= 65 ? "GENTLE" : "STEADY" };
}

// Verbatim from lib/services/profile.ts lines 65-86 (resolvePace).
function resolvePace(goal, pace, options)
{
  if ((goal === "LOSE" && pace === "LEAN")
    || (goal === "GAIN" && pace !== null && pace !== "LEAN" && pace !== "FASTER")
    || ((goal === "KEEP" || goal === "TRACK") && pace !== null)) {
    fail("pace_does_not_match_goal");
  }
  const resolved = goal === "LOSE" ? (options.none === null ? pace ?? options.defaultLosePace : null)
    : goal === "GAIN" ? pace ?? "LEAN" : null;
  if (goal === "LOSE" && options.none === null) {
    const lose = options.options.filter((option) => option.goal === "LOSE");
    if (lose.length === 0) {
      fail("no_loss_for_body");
    }
    if (!lose.some((option) => option.pace === resolved)) {
      fail("loss_pace_not_suggested");
    }
  }
  return resolved;
}

// Verbatim from lib/services/profile.ts lines 88-92 (matchingSuggestion).
function matchingSuggestion(profile, options)
{
  const pace = profile.goal === "LOSE" ? profile.pace ?? options.defaultLosePace : profile.pace;
  return options.options.find((option) => option.goal === profile.goal && option.pace === pace) ?? null;
}

const answersOf = (p) => ({
  sex: upper(p.sex), birthYear: p.birth_year, heightCm: p.height_cm, weightKg: p.weight_kg,
  activity: p.activity, noAutoTarget: p.no_auto_target,
});
const yearOf = (day) => Number(day.slice(0, 4));
const person = (over = {}) => ({
  sex: "female", birth_year: 1996, height_cm: 165, weight_kg: 65, activity: 1, no_auto_target: false, ...over,
});

function options(name, p, today = "2026-12-24", clinician = false)
{
  const result = attempt(() => {
    const r = buildOptions(answersOf(p), yearOf(today), clinician);
    return {
      none: lower(r.none), burn_kcal: r.burnKcal, default_lose_pace: lower(r.defaultLosePace),
      options: r.options.map((o) => ({
        goal: lower(o.goal), pace: lower(o.pace), target_kcal: o.targetKcal, target_kj: o.targetKj,
        kg_per_week: o.kgPerWeek, floor_applied: o.floorApplied, cap_applied: o.capApplied,
      })),
    };
  });
  targets.add(name, { call: "options", ...p, today, clinician_target: clinician }, result);
}
for (const age of [-1, 0, 18, 19, 20, 64, 65, 120, 121]) {
  options(`options_year_age_${age}`, person({ birth_year: 2026 - age, weight_kg: 95 }));
  options(`options_year_age_${age}_screened`, person({ birth_year: 2026 - age, no_auto_target: true }));
  options(`options_year_age_${age}_clinician`, person({ birth_year: 2026 - age }), "2026-12-24", true);
}
options("options_new_year", person({ birth_year: 2006 }), "2027-01-01");
options("options_old_year", person({ birth_year: 2006 }), "2026-12-31");
options("options_birth_year_1899", person({ birth_year: 1899 }));
options("options_height_99", person({ height_cm: 99 }));
options("options_weight_351", person({ weight_kg: 351 }));
options("options_activity_5", person({ activity: 5 }));
for (let i = 0; i < 30; i++) {
  options(`options_random_${i}`, person({
    sex: pick(SEXES), birth_year: int(1940, 2010), height_cm: int(145, 200), weight_kg: int(42, 150),
    activity: int(1, 4), no_auto_target: random() < 0.1,
  }));
}
for (const birth_year of [2007, 2006, 1962, 1961]) {
  targets.add(`youngest_age_${birth_year}`, { call: "age", birth_year, today: "2026-12-24" }, { age: 2026 - birth_year - 1 });
}

const paces = file("food_paces", NOMNOM);
for (const sex of SEXES) {
  for (let activity = 1; activity <= 4; activity++) {
    for (const [label, over] of [
      ["adult", {}], ["under_19", { age: 18 }], ["underweight", { weight_kg: 45 }], ["older_lean", { age: 65 }],
      ["older_obese", { age: 65, weight_kg: 95 }], ["tiny", { age: 64, height_cm: 120, weight_kg: 36 }],
    ]) {
      const p = body({ sex, activity, ...over });
      paces.add(`allowed_${label}_${sex}_a${activity}`, { call: "allowed_paces", ...p }, attempt(() => {
        const r = allowedPaces(toProfile(p));
        return { lose: r.lose.map(lower), gain: r.gain.map(lower), can_lose: r.canLose };
      }));
    }
  }
}
for (const [label, over, clinician] of [
  ["adult", {}, false], ["hard_work", { activity: 4 }, false], ["underweight", { weight_kg: 45 }, false],
  ["older", { birth_year: 1956, weight_kg: 95 }, false], ["screened", { no_auto_target: true }, false],
  ["clinician", {}, true], ["teen", { birth_year: 2008 }, false],
]) {
  for (const goal of GOALS) {
    for (const pace of PACES) {
      const p = person(over);
      const input = { call: "resolve_pace", ...p, today: "2026-12-24", clinician_target: clinician, goal, pace };
      paces.add(`resolve_${label}_${goal}_${pace ?? "default"}`, input, attempt(() => {
        const built = buildOptions(answersOf(p), 2026, clinician);
        const resolved = resolvePace(upper(goal), upper(pace), built);
        const suggestion = matchingSuggestion({ goal: upper(goal), pace: resolved }, built);
        return { pace: lower(resolved), suggestion_kcal: suggestion?.targetKcal ?? null };
      }));
    }
  }
}

// ── manual target ───────────────────────────────────────────────────────────

const manual = file("food_manual_target", NOMNOM);

// Range: lib/contract.ts SetTargetRequest. Floor: verbatim from lib/services/targets.ts
// lines 18-24 (checkTargetFloor). Under 19: lines 33-38 (setTarget), age = year - birthYear - 1.
function checkManual(kcal, sex, age, setByClinician)
{
  if (kcal < 800 || kcal > 6000) {
    return "out_of_range";
  }
  const floor = FLOOR_KCAL[sex ?? "AVERAGE"];
  if (kcal < floor && !setByClinician) {
    return "below_floor";
  }
  if (age !== null && age < 19 && !setByClinician) {
    return "under_19";
  }
  return null;
}
for (const sex of [...SEXES, null]) {
  for (const kcal of [799, 800, 1199, 1200, 1349, 1350, 1499, 1500, 6000, 6001]) {
    for (const set_by_clinician of [false, true]) {
      manual.add(`check_${sex ?? "no_sex"}_${kcal}${set_by_clinician ? "_clinician" : ""}`,
        { call: "check_manual", kcal, sex, age: 30, set_by_clinician },
        { problem: checkManual(kcal, upper(sex), 30, set_by_clinician) });
    }
  }
}
for (const age of [null, 0, 17, 18, 19, 64, 65, 120]) {
  for (const kcal of [1100, 2000]) {
    for (const set_by_clinician of [false, true]) {
      manual.add(`check_age_${age}_${kcal}${set_by_clinician ? "_clinician" : ""}`,
        { call: "check_manual", kcal, sex: "female", age, set_by_clinician },
        { problem: checkManual(kcal, "FEMALE", age, set_by_clinician) });
    }
  }
}
// lib/services/targets.ts lines 8-16 (getTargetFor) and 60-69 (clinicianTargetLive):
// the newest row on or before the day. Lines 87-98 (applySuggestedTarget): no write over a clinician's.
const liveRow = (rows, day) => rows.filter((r) => r.effective_from <= day)
  .sort((a, b) => b.effective_from.localeCompare(a.effective_from))[0] ?? null;
for (let i = 0; i < 40; i++) {
  const offsets = new Set(Array.from({ length: int(0, 5) }, () => int(-30, 5)));
  const rows = [...offsets].map((offset) => ({
    effective_from: addDays("2026-12-24", offset), kcal: int(24, 60) * 50, set_by_clinician: random() < 0.35,
  }));
  const day = addDays("2026-12-24", pick([-10, 0, 0, 0, 3]));
  manual.add(`live_${i}`, { call: "live", rows, day }, { target: liveRow(rows, day) });
  const kcal = int(24, 60) * 50;
  manual.add(`apply_${i}`, { call: "apply_suggestion", rows, today: day, kcal },
    { row: liveRow(rows, day)?.set_by_clinician ? null : { effective_from: day, kcal, set_by_clinician: false } });
}
manual.add("apply_below_manual_floor", { call: "apply_suggestion", rows: [], today: "2026-12-24", kcal: 1000 },
  { row: { effective_from: "2026-12-24", kcal: 1000, set_by_clinician: false } });

// ── food day (time.ts, run for real) ────────────────────────────────────────

const day = file("food_day", NOMNOM);
const addDayCase = (name, iso, zone) => {
  const instant = Date.parse(iso);
  day.add(name, { call: "day", instant, zone }, { day: localDateOf(new Date(instant), zone, 4) });
};
// UTC instants of the local times on either side of midnight, the DST change and 04:00.
for (const [zone, label, date, offsets] of [
  ["Australia/Sydney", "plain_summer", "2026-12-24", [11]],
  ["Australia/Sydney", "dst_start", "2026-10-04", [10, 11]],
  ["Australia/Sydney", "dst_end", "2026-04-05", [11, 10]],
  ["America/New_York", "plain_winter", "2026-12-24", [-5]],
  ["America/New_York", "dst_start", "2026-03-08", [-5, -4]],
  ["America/New_York", "dst_end", "2026-11-01", [-4, -5]],
  ["Asia/Kathmandu", "plain", "2026-12-24", [5.75]],
  ["Europe/London", "plain_winter", "2026-12-24", [0]],
  ["Europe/London", "dst_start", "2026-03-29", [0, 1]],
  ["Europe/London", "dst_end", "2026-10-25", [1, 0]],
]) {
  for (const offset of offsets) {
    for (const clock of ["00:00", "00:30", "01:30", "02:30", "03:00", "03:59", "04:00", "04:01", "05:00", "12:00", "23:59"]) {
      const iso = new Date(Date.parse(`${date}T${clock}:00Z`) - offset * 3_600_000).toISOString();
      addDayCase(`${zone}_${label}_${clock}_utc${offset}`, iso, zone);
    }
  }
}
for (const [name, instant, now] of [["past", 1000, 5000], ["same", 5000, 5000], ["ahead", 9000, 5000]]) {
  day.add(`not_ahead_${name}`, { call: "not_ahead", instant, now }, { instant: notAhead(new Date(instant), new Date(now)).getTime() });
}

// ── meals ───────────────────────────────────────────────────────────────────

const meal = file("food_meal", NOMNOM);

// Verbatim from lib/services/meals.ts lines 11-14 (integer).
function integer(value, min, max)
{
  return Math.max(min, Math.min(max, Math.round(Number.isFinite(value) ? value : 0)));
}

// Verbatim from lib/services/meals.ts lines 16-44 (normalizeMealDraft).
function normalizeMealDraft(raw)
{
  if (!raw.isFood) {
    return { isFood: false, title: "", estimateKcal: 0, items: [], questions: [] };
  }
  let estimateKcal = raw.estimateKcal;
  const questions = raw.questions.filter((q) => q.options.length >= 2).slice(0, 3).map((q, index) => {
    const options = q.options.slice(0, 4).map((o) => ({ label: o.label.trim(), kcalDelta: integer(o.kcalDelta, -2000, 2000) }));
    let defaultIndex = options.findIndex((o) => o.kcalDelta === 0);
    if (defaultIndex === -1) {
      defaultIndex = options.reduce((best, o, i) => Math.abs(o.kcalDelta) < Math.abs(options[best].kcalDelta) ? i : best, 0);
      const base = options[defaultIndex].kcalDelta;
      estimateKcal += base;
      for (const option of options) {
        option.kcalDelta = integer(option.kcalDelta - base, -2000, 2000);
      }
    }
    return { id: `q${index + 1}`, text: q.text.trim(), options, defaultIndex };
  });
  return {
    isFood: true, title: raw.title.trim().slice(0, 60) || "Meal",
    estimateKcal: integer(estimateKcal, 0, 5000),
    items: raw.items.slice(0, 6)
      .map((i) => ({ name: i.name.trim(), kcal: integer(i.kcal, 0, 5000) }))
      .filter((i) => i.kcal > 0 && i.name !== ""),
    questions,
  };
}

// Verbatim from lib/services/meals.ts lines 54-72 (mealKcal).
function mealKcal(draft, choices, override)
{
  if (override !== null) {
    if (!Number.isInteger(override) || override < 0 || override > 10_000) {
      fail("kcal_out_of_range");
    }
    return override;
  }
  if (choices.length !== draft.questions.length || choices.some((choice, i) =>
    !Number.isInteger(choice) || choice < 0 || choice >= draft.questions[i].options.length)) {
    fail("answer_every_question");
  }
  if (!draft.isFood) {
    fail("no_food");
  }
  const total = draft.estimateKcal + draft.questions.reduce((sum, q, i) => sum + q.options[choices[i]].kcalDelta, 0);
  return Math.min(10_000, Math.max(0, total));
}

// Verbatim from lib/services/meals.ts lines 74-97 (itemsSum, loggedKcal, updatedKcal).
function itemsSum(items)
{
  return items.reduce((sum, item) => sum + item.kcal, 0);
}
function loggedKcal(req)
{
  const kcal = mealKcal(req.draft, req.choices, req.kcalOverride);
  if (req.kcalOverride !== null || req.items === undefined) {
    return kcal;
  }
  return integer(kcal + itemsSum(req.items) - itemsSum(req.draft.items), 0, 10_000);
}
function updatedKcal(stored, req)
{
  if (req.kcal !== undefined) {
    return req.kcal;
  }
  if (req.items === undefined) {
    return stored.kcal;
  }
  return integer(stored.kcal + itemsSum(req.items) - itemsSum(stored.items), 0, 10_000);
}

const draftOut = (d) => ({
  is_food: d.isFood, title: d.title, estimate_kcal: d.estimateKcal, items: d.items,
  questions: d.questions.map((q) => ({
    id: q.id, text: q.text, default_index: q.defaultIndex,
    options: q.options.map((o) => ({ label: o.label, kcal_delta: o.kcalDelta })),
  })),
});
const FOODS = ["Rice", "Dal", "Idli", "Toast", "Egg", "Chicken", "Apple", "Yoghurt"];
const rawMeal = () => ({
  is_food: random() > 0.08,
  title: pick([" Lunch bowl ", "Toast", "", "   ", "x".repeat(80)]),
  estimate_kcal: pick([0, 10, 320, 720.6, 4900, 6000, -100, int(50, 1500)]),
  items: Array.from({ length: int(0, 8) }, () => ({ name: pick([...FOODS, " Oil ", " "]), kcal: pick([0, -5, 0.4, 0.5, 9000, int(1, 600)]) })),
  questions: Array.from({ length: int(0, 5) }, (_, q) => ({
    text: ` Question ${q + 1}? `,
    options: Array.from({ length: int(1, 5) }, (_, o) => ({ label: ` Option ${o + 1} `, kcal_delta: pick([0, -30, 30, 80, -80, 9000, -9000, 12.5, int(-400, 400)]) })),
  })),
});
const normalized = (raw) => normalizeMealDraft({
  isFood: raw.is_food, title: raw.title, estimateKcal: raw.estimate_kcal, items: raw.items,
  questions: raw.questions.map((q) => ({ text: q.text, options: q.options.map((o) => ({ label: o.label, kcalDelta: o.kcal_delta })) })),
});
const lines = () => Array.from({ length: int(0, 5) }, () => ({ name: pick(FOODS), kcal: pick([0, 90, 180, 5000, int(1, 700)]) }));

for (let i = 0; i < 60; i++) {
  const raw = rawMeal();
  meal.add(`normalize_${i}`, { call: "normalize", ...raw }, draftOut(normalized(raw)));
}
for (let i = 0; i < 90; i++) {
  const d = normalized({ ...rawMeal(), is_food: i % 15 !== 0 });
  const draft = draftOut(d);
  let choices = d.questions.map((q) => int(0, q.options.length - 1));
  if (i % 11 === 3) {
    choices = pick([[...choices, 0], choices.map(() => 9), choices.map(() => -1)]);
  }
  const override = i % 7 === 0 ? pick([0, 450, 10_000, 10_001, -1]) : null;
  meal.add(`meal_kcal_${i}`, { call: "meal_kcal", draft, choices, kcal_override: override },
    attempt(() => ({ kcal: mealKcal(d, choices, override) })));
  const items = pick([null, d.items, [], lines(), lines()]);
  meal.add(`logged_kcal_${i}`, { call: "logged_kcal", draft, choices, kcal_override: override, items },
    attempt(() => ({ kcal: loggedKcal({ draft: d, choices, kcalOverride: override, items: items ?? undefined }) })));
}
for (let i = 0; i < 40; i++) {
  const stored = { kcal: pick([0, 50, 820, 9900, int(0, 3000)]), items: lines() };
  const kcal = i % 6 === 0 ? pick([0, 450, 10_000]) : null;
  const items = i % 5 === 0 ? null : pick([[], stored.items, lines()]);
  meal.add(`updated_kcal_${i}`, { call: "updated_kcal", stored_kcal: stored.kcal, stored_items: stored.items, kcal, items },
    { kcal: updatedKcal(stored, { kcal: kcal ?? undefined, items: items ?? undefined }) });
}
for (const kcal of [-1, 10_001]) {
  meal.add(`updated_kcal_range_${kcal}`, { call: "updated_kcal", stored_kcal: 500, stored_items: [], kcal, items: null }, { error: "kcal_out_of_range" });
}
// lib/contract.ts MealItem and the 12-line limit on LogMealRequest and UpdateMealRequest.
for (const [name, items] of [
  ["trimmed", [{ name: "  Water  ", kcal: 0 }, { name: "Cake", kcal: 5000 }]], ["empty_list", []],
  ["empty_name", [{ name: "", kcal: 1 }]], ["blank_name", [{ name: " \n\t ", kcal: 1 }]],
  ["name_60", [{ name: "a".repeat(60), kcal: 1 }]], ["name_61", [{ name: "a".repeat(61), kcal: 1 }]],
  ["over_5000", [{ name: "Cake", kcal: 5001 }]], ["negative", [{ name: "Cake", kcal: -1 }]],
  ["twelve", Array(12).fill({ name: "Rice", kcal: 100 })], ["thirteen", Array(13).fill({ name: "Rice", kcal: 100 })],
]) {
  const clean = items.map((i) => ({ name: i.name.trim(), kcal: i.kcal }));
  const error = items.length > 12 ? "too_many_items" : clean.some((i) => i.name.length < 1 || i.name.length > 60) ? "bad_name"
    : clean.some((i) => i.kcal < 0 || i.kcal > 5000) ? "kcal_out_of_range" : null;
  meal.add(`items_${name}`, { call: "clean_items", items }, error ? { error } : { items: clean });
}

// ── weigh-ins ───────────────────────────────────────────────────────────────

const weigh = file("food_weigh", NOMNOM);

// lib/services/today.ts line 29: order by measuredAt then id, newest first, deleted skipped.
const newestFirst = (rows) => rows.filter((r) => !r.deleted)
  .sort((a, b) => b.measured_at - a.measured_at || (a.id < b.id ? 1 : a.id > b.id ? -1 : 0));
// Verbatim from lib/services/today.ts lines 10-22 (nearestWeekBefore).
function nearestWeekBefore(latest, rows)
{
  let best = null;
  let bestGap = Infinity;
  for (const row of rows) {
    const gap = Math.abs(daysBetween(row.local_day, latest) - 7);
    if (gap < bestGap) {
      best = row;
      bestGap = gap;
    }
  }
  return best;
}
// lib/services/today.ts lines 36-48 (getToday).
function weekChange(rows, today)
{
  const sorted = newestFirst(rows);
  const latest = sorted.find((r) => r.local_day <= today);
  if (!latest) {
    return null;
  }
  const nearby = sorted.filter((r) => r.local_day >= addDays(latest.local_day, -9) && r.local_day <= addDays(latest.local_day, -5));
  const baseline = nearestWeekBefore(latest.local_day, nearby);
  return baseline ? Math.round((latest.weight_kg - baseline.weight_kg) * 10) / 10 : null;
}
function weighIns(count, span)
{
  return Array.from({ length: count }, (_, i) => {
    const offset = -int(0, span);
    const local_day = addDays("2026-12-24", offset);
    // A few shared hours, so two weigh-ins often tie on time and the id decides.
    return {
      id: `w${String(int(0, 999)).padStart(3, "0")}-${i}`, measured_at: Date.parse(`${local_day}T00:00:00Z`) + pick([7, 8, 21]) * 3_600_000,
      local_day, weight_kg: int(600, 900) / 10, deleted: random() < 0.2,
    };
  });
}
for (let i = 0; i < 45; i++) {
  const rows = weighIns(int(0, 12), pick([2, 10, 20]));
  const weights = {};
  for (const row of newestFirst(rows).reverse()) {
    weights[row.local_day] = row.weight_kg;
  }
  weigh.add(`day_weights_${i}`, { call: "day_weights", rows }, { days: Object.keys(weights).sort().map((d) => ({ day: d, kg: weights[d] })) });
  weigh.add(`week_change_${i}`, { call: "week_change", rows, today: "2026-12-24" }, { kg: weekChange(rows, "2026-12-24") });
}
const w = (id, local_day, hour, weight_kg, deleted = false) => ({
  id, measured_at: Date.parse(`${local_day}T00:00:00Z`) + hour * 3_600_000, local_day, weight_kg, deleted,
});
for (const [name, rows] of [
  ["same_time_higher_id_wins", [w("b", "2026-12-24", 8, 71), w("a", "2026-12-24", 8, 70)]],
  ["later_wins_over_id", [w("a", "2026-12-24", 9, 70), w("b", "2026-12-24", 8, 71)]],
  ["deleted_winner_skipped", [w("a", "2026-12-24", 8, 70), w("b", "2026-12-24", 9, 71, true)]],
  ["all_deleted", [w("a", "2026-12-24", 8, 70, true)]],
]) {
  const live = newestFirst(rows);
  weigh.add(name, { call: "day_weights", rows }, { days: live.length ? [{ day: "2026-12-24", kg: live[0].weight_kg }] : [] });
}
for (const [name, rows] of [
  ["six_and_eight_days", [w("a", "2026-12-24", 8, 70), w("b", "2026-12-18", 8, 71), w("c", "2026-12-16", 8, 73)]],
  ["five_days", [w("a", "2026-12-24", 8, 70), w("b", "2026-12-19", 8, 71)]],
  ["four_days_too_near", [w("a", "2026-12-24", 8, 70), w("b", "2026-12-20", 8, 71)]],
  ["ten_days_too_old", [w("a", "2026-12-24", 8, 70), w("b", "2026-12-14", 8, 71)]],
  ["future_ignored", [w("z", "2026-12-26", 8, 60), w("a", "2026-12-24", 8, 70), w("b", "2026-12-17", 8, 70.25)]],
]) {
  weigh.add(`week_change_${name}`, { call: "week_change", rows, today: "2026-12-24" }, { kg: weekChange(rows, "2026-12-24") });
}
// lib/contract.ts LogWeightRequest: 20 to 400 kg.
for (const kg of [0, 19.9, 20, 75.5, 400, 400.1]) {
  weigh.add(`check_weight_${kg}`, { call: "check_weight", kg }, { ok: kg >= 20 && kg <= 400 });
}

// ── averages and totals: nomnom has no code for these, so this file is the contract ─

const average = file("food_average", "contract");
for (let i = 0; i < 30; i++) {
  const weights = {};
  for (let n = int(0, 12); n > 0; n--) {
    weights[addDays("2026-12-24", -int(0, 20))] = int(600, 900) / 10;
  }
  const from = addDays("2026-12-24", -13);
  const days = Object.keys(weights).sort().map((d) => ({ day: d, kg: weights[d] }));
  // Trailing 7 calendar days: mean of the day weights present; a window with none has no point.
  const points = eachDay(from, "2026-12-24").flatMap((d) => {
    const window = days.filter((e) => e.day <= d && daysBetween(e.day, d) < 7);
    return window.length ? [{ day: d, kg: window.reduce((s, e) => s + e.kg, 0) / window.length }] : [];
  });
  average.add(`trend_${i}`, { call: "trend", days, from, to: "2026-12-24" }, { points });
}
for (let i = 0; i < 40; i++) {
  const meals = Array.from({ length: int(0, 14) }, () => ({
    local_day: addDays("2026-12-24", -int(0, 16)), kcal: pick([0, int(50, 1200)]), deleted: random() < 0.2,
  }));
  const totals = {};
  for (const m of meals.filter((m) => !m.deleted)) {
    totals[m.local_day] = (totals[m.local_day] ?? 0) + m.kcal;
  }
  const days = Object.keys(totals).sort().map((d) => ({ day: d, kcal: totals[d] }));
  average.add(`day_totals_${i}`, { call: "day_totals", meals }, { days });
  const from = addDays("2026-12-24", -13);
  const inside = days.filter((d) => d.day >= from && d.day <= "2026-12-24");
  average.add(`average_${i}`, { call: "average", meals, from, to: "2026-12-24" },
    { kcal: inside.length ? inside.reduce((s, d) => s + d.kcal, 0) / inside.length : null });
}
// Left today: target minus eaten, below zero when over. lib/services/today.ts line 51: none while just tracking.
for (const goal of [null, ...GOALS]) {
  for (const target of [null, 2000]) {
    for (const eaten of [0, 2000, 2600]) {
      average.add(`left_${goal}_${target}_${eaten}`, { call: "left_today", eaten, target, goal },
        { kcal: goal === "track" || target === null ? null : target - eaten });
    }
  }
}

// ── write ───────────────────────────────────────────────────────────────────

mkdirSync(out, { recursive: true });
const write = (name, value) => writeFileSync(join(out, name), `${JSON.stringify(value, null, 2)}\n`);
const files = [targets, paces, day, manual, meal, weigh, average];
const counts = {};
for (const { fn, source, cases } of files) {
  write(`${fn}.json`, { fn, version: 2, source, cases });
  counts[`${fn}.json`] = cases.length;
}
write("manifest.json", { version: 2, source: NOMNOM, files: counts });
console.log(counts, Object.values(counts).reduce((a, b) => a + b, 0));
