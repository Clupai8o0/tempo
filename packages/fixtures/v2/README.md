# Tempo fixtures v2: food

Food rules (docs/23 F0). Same format as v1: `fn`, `version`, `source`, `cases` of `name`, `in`, `out`.
`in.call` names the function a case exercises. `manifest.json` lists each file's case count.

- `nomnom@062f2f3`: answers from nomnom's code. `food_average` is `contract`: nomnom has no such code.
- Calories only. Days are `YYYY-MM-DD`, instants UTC milliseconds, weights kg. Errors are codes.
- `age` in `recommend` and `estimate_burn` is year minus birth year, the age nomnom's maths uses.
  `age` in `check_manual` is the youngest possible age (one less). `options` handles both itself.
- `today` for ages is the calendar day, not the 4 am food day.
- Trend: each day's mean of the day weights in the 7 days ending on it; empty windows have no point.
- Average: mean daily total over days with at least one live meal.

Regenerate (seeded, same bytes each run):
`node --experimental-strip-types packages/fixtures/tools/gen_food.mjs <nomnom checkout>`
