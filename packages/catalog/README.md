# Tempo catalogue v1 (step C, docs/21)

**Answer:** all 873 free-exercise-db moves, each with every Tempo field, plus three selection rules
(starter plan, swaps, hurt) that pick moves by their attributes, never by fixed id lists.
The iPhone app bundles `v1/moves.json`; `TempoCore` ports the rules and must pass the `v1/*.json`
selection fixtures (step E).

## Files
| File | What |
|---|---|
| `v1/moves.json` | `{version, source, count, moves}`; moves sorted by slug |
| `v1/android_ids.json` | Android's 12 short ids to catalogue slugs (docs/22 import) |
| `v1/starter_plan.json`, `v1/swaps.json`, `v1/hurt.json` | Selection fixtures, same shape as `packages/fixtures/v1` (`fn`, `version`, `source`, `cases[{name,in,out}]`) |
| `v1/manifest.json` | Each data file and its count |
| `tools/rules.py` | Raw record to move (pure) |
| `tools/selection.py` | Reference selection rules (pure) |
| `tools/build.py` | CLI that writes `v1/` |
| `tools/short_names.json`, `tools/test_short_names.py` | The short names and their rules |
| `tools/test_catalog.py` | Checks every move and every rule |

Rebuild (offline, deterministic; the same input gives byte-identical files):
```
uv run --project scripts python packages/catalog/tools/build.py            # fetch the pinned dataset
uv run --project scripts python packages/catalog/tools/build.py --source exercises.json
uv run --project scripts --with pytest pytest packages/catalog/tools -q
```
Slugs come from `apps/api/app/catalog/dataset.py` `parse_dataset`, so they equal the server's slugs.

## Move fields
| Field | Values | Rule |
|---|---|---|
| `slug`, `name`, `source_id` | strings | From `parse_dataset` |
| `short` | string at most 26 chars, or null | The name on screen when `name` is too long for a phone row, from `tools/short_names.json`. Written by hand; search still finds the long one |
| `muscle` | Legs, Back, Chest, Shoulders, Glutes, Core, Arms | From the first primary muscle (table below) |
| `primary`, `secondary` | dataset muscle names | Copied |
| `equipment` | Barbell, Dumbbell, Kettlebell, Cable, Machine, Bands, Bodyweight, Other | Table below |
| `kind` | strength, stretch, plyo, cardio | stretching to stretch, plyometrics to plyo (strength when force is static), cardio to cardio, everything else strength |
| `pattern` | see "Patterns" | First matching rule |
| `level` | beginner, intermediate, expert | Copied (null becomes beginner) |
| `mechanic`, `force` | as dataset, or null | Copied |
| `hold` | bool | Timed move: kind stretch or cardio, pattern carry, force static, or name has plank, wall sit, isometric, l-sit, hollow hold, dead hang. A name with push-up is never a hold |
| `reps` | int | Default reps, or seconds when `hold` (1 to 100 reps, 1 to 300 s) |
| `base_kg` | number | Start weight. 0 means a bodyweight-style move (contract record rules) |
| `assisted` | bool | Machine and name has "assisted". None in v1; the field exists for custom moves |
| `cues` | 2 to 4 strings, each at most 120 chars | See "Cues" |
| `loads` | subset of Knee, Back, Shoulder, Elbow, Wrist, Hip, Ankle, Neck | Joints the move loads, for "Something hurts" |
| `seated` | bool | Can be done from a seat |
| `kit` | subset of Full gym, Home dumbbells, Bands, No equipment, Seated setup | Onboarding kits it fits |
| `staple` | bool | A well-known move that plans prefer |

**Muscle:** quadriceps, hamstrings, calves, adductors to Legs; glutes, abductors to Glutes; lats,
middle back, lower back, traps, neck to Back; chest to Chest; shoulders to Shoulders; abdominals to
Core; biceps, triceps, forearms to Arms.

**Equipment:** barbell, e-z curl bar to Barbell; dumbbell to Dumbbell; kettlebells to Kettlebell;
cable; machine; bands; body only and missing to Bodyweight; medicine ball, exercise ball, foam roll,
other to Other.

### Patterns (first match wins; `n` = lowercase name)
"`n` has X" means X starts a word in `n` ("row" matches "rows", not "prowler"; "ring" does not match "hamstring"). This holds for every name rule below.

1. kind stretch: `stretch`. kind cardio: `cardio`.
2. category olympic weightlifting, or `n` has clean, snatch, jerk: `power`. kind plyo: `push_h` if `n` has push-up or pushup, else `power`.
3. `n` has farmer, carry, yoke: `carry`.
4. primary calves: `calf`.
5. primary abdominals: `core`.
6. `n` has hip thrust, glute bridge, butt lift, or (bridge and primary glutes or hamstrings): `bridge`.
7. `n` has lunge, split squat, step-up, step up: `lunge`.
8. `n` has squat, leg press, hack: `squat`.
9. `n` has deadlift, good morning, swing, hyperextension, back extension, pull through, glute ham, rdl: `hinge`.
10. `n` has leg extension, leg curl, adduct, abduct; or primary quadriceps, hamstrings, adductors, abductors, glutes with mechanic isolation: `leg_iso`. Other leg primaries: `squat`.
11. primary biceps or forearms: `curl`. primary triceps: `push_h` if mechanic compound and `n` has press, dip, push; else `extend`.
12. primary chest: `fly` if `n` has fly, flye, crossover, cross over, pec deck, butterfly, squeeze; else `push_h`.
13. primary shoulders: `push_v` if `n` has press, handstand, push; `raise` otherwise.
14. primary lats: `pull_h` if `n` has row; else `pull_v`.
15. primary middle back or traps: `raise` if `n` has shrug or upright; else `pull_h`. primary lower back: `hinge`.
16. otherwise `other`.

### Start weight and reps (unless overridden)
Start weights are for someone new to the move (D48). They only fill the first session; after that
the app uses what was lifted. They never go to 0 for a loaded move, because `base_kg` 0 means bodyweight.

| Case | `base_kg` | `reps` |
|---|---|---|
| hold, not carry | stretch and cardio 0; Other uses the Other weight row; else 0 | stretch 30, cardio 300, core 45, else 30 |
| carry | Dumbbell, Kettlebell 12; Barbell, Other 20; else 0 | 40 |
| Bodyweight, Bands | 0 | pull_v 6, core 15, calf 15, plyo 8, else 10 |
| Barbell | hinge with deadlift in `n` 40 (not one-arm); bridge, pull_h 30; else 20, the empty bar | power 3; squat, hinge, push_h, push_v, pull_h 5; isolation patterns 12; else 8 |
| Dumbbell (per hand) | squat, lunge, hinge, bridge, push_h, push_v, pull_h, pull_v, power 8; else 4 | compound patterns 8; isolation patterns 12; calf 15 |
| Kettlebell | hinge 12; else 8 | hinge 15; power 5; else 8 |
| Cable | compound patterns 20; else 10 | compound 10; else 12 |
| Machine | leg press, hack squat 40; other compound patterns 20; else 10 | compound 10; else 12 |
| Other | `n` has medicine ball or equipment medicine ball 4; plate, svend, crucifix 5; deadlift 40; sled, prowler, sandbag, circus bell, drag, chain, stone, log, tire, keg, axle, trap bar, rickshaw, power stairs 20; else 0 (so a "weighted" pull-up or dip stays a bodyweight move with added load, per the contract). The medicine ball check uses the raw dataset equipment | 8, or 10 when 0 |

Compound patterns: squat, lunge, hinge, bridge, push_h, push_v, pull_h, pull_v, power, carry.
Isolation patterns: curl, extend, raise, fly, leg_iso, calf, core, other. kind plyo always gets
`base_kg` 0 and 8 reps unless loaded by Barbell, Dumbbell or Kettlebell.

**Overrides:** the 12 moves in `v1/android_ids.json` keep Android's `muscle`, `base_kg`, `reps`,
`hold` and `cues`, and are staples.

### Cues
1. Overrides first (above).
2. Otherwise the hand-written cues in `tools/cues.json` (slug to 2 to 4 cues). Written by Opus from
   each move's instructions: short coaching cues, at most 50 chars each, no trailing period, no
   dashes, ordered setup, move, finish. Every slug in the catalogue has an entry.
3. Fallback, for a slug missing from `cues.json` (a new dataset pin): from the dataset
   instructions, in order: take each step's first sentence, trim, drop the trailing period, skip it if under 12 chars or if it mentions "starting position", "repeat",
   "recommended", "desired amount" or "number of repetitions". Over 120 chars: cut at the last comma
   or semicolon before 120 if that keeps at least 30 chars, else at the last space before 117 and add
   "...". Drop duplicates. Keep the first 4.
4. Fewer than 2: add the pattern's fallback cues (in `tools/rules.py`) until there are 2.

### Loads
| Pattern | Loads |
|---|---|
| squat | Knee, Hip, Ankle (+Back with Barbell) |
| lunge | Knee, Hip, Ankle |
| hinge | Back, Hip, Knee |
| bridge | Hip, Knee |
| push_h | Shoulder, Elbow, Wrist |
| push_v | Shoulder, Elbow, Wrist, Neck |
| pull_h | Back, Shoulder, Elbow |
| pull_v | Shoulder, Elbow |
| carry | Back, Wrist, Hip |
| core | Back (+Shoulder, Wrist if `n` has plank, side bridge, mountain climber, ab roller, push, bear crawl, spider) |
| curl, extend | Elbow, Wrist |
| raise | Shoulder (+Neck if `n` has shrug) |
| fly | Shoulder, Elbow |
| leg_iso | Knee (Hip instead if `n` has adduct or abduct) |
| calf | Ankle |
| power | Knee, Hip, Ankle (+Back, Shoulder, Wrist unless kind plyo) |
| cardio | Knee, Ankle (Back, Knee if `n` has row) |
| stretch, other | none |
Primary neck adds Neck. `n` with overhead, get-up, windmill, snatch or jerk adds Shoulder and Wrist. Order follows the list Knee, Back, Shoulder, Elbow, Wrist, Hip, Ankle, Neck.

### Seated and kit
- `seated`: kind strength, not hold, and either `n` has seated, sitting, preacher; or pattern is
  curl, extend, raise, fly or push_v with Dumbbell, Cable or Bands and `n` has none of standing,
  lying, bent, prone, supine, kneeling, incline, decline, ball, squat, lunge, floor, flat, bench,
  skull, kickback, tate, fly, flye, flyes; or Machine and `n` has chest press or shoulder press. Override moves
  `press`, `row`, `curl` are seated.
- `No equipment`: Bodyweight and `n` has none of pull-up, pullup, chin-up, chin up, chinup, dip,
  bar, bench, box, ring, hanging, step, inverted, rack, rope, suspension, glute ham, glute-ham, sled,
  dumbbell, ball, decline crunch, decline oblique, decline reverse, gorilla, wind sprint, body tricep
  press, manual, towel, partner (each needs gear or a partner).
- `Home dumbbells`: No equipment or Dumbbell. `Bands`: No equipment or Bands.
  `Seated setup`: `seated`. `Full gym`: every move.
- A person fits a move as in Android `kitAllows`: with Seated setup, only seated moves; else with
  Full gym, every move; else any of their kits.

## Selection rules (`tools/selection.py`)
Ranks sort ascending on a tuple; slug is always the last key, so answers are deterministic.
Level rank: beginner 0, intermediate 1, expert 2.

**Starter plan** `starter_plan(goal, kit)`, goal one of stronger, well, skill, back (else back):
- Slots: stronger squat, push_h, hinge, pull_h. well core, hinge, push_h, pull_h.
  skill pull_v, hinge, push_v, push_h. back push_h, core, hinge, push_v. Seated setup in kit:
  push_v, pull_h, curl, push_h.
- Each slot: moves that fit the kit, kind strength, not expert, not already picked, pattern equal to
  the slot (core slot: holds allowed; other slots: holds excluded). Rank (not staple, muscle differs
  from the slot's muscle, equipment preference index, level rank, slug). Slot muscle: squat and lunge
  Legs, bridge Glutes, push_h Chest, push_v Shoulders, pull_h and pull_v Back, core Core, curl and
  extend Arms, hinge any. Equipment preference: stronger Barbell, Dumbbell, Machine, Cable,
  Kettlebell, Bodyweight, Bands, Other; well Kettlebell, Bodyweight, Dumbbell, Cable, Bands,
  Machine, Barbell, Other; skill Bodyweight, Kettlebell, Dumbbell, Barbell, Bands, Cable, Machine,
  Other; back Bodyweight, Dumbbell, Kettlebell, Bands, Cable, Machine, Barbell, Other.
- No match: try the sibling pattern (squat and lunge, hinge and bridge, push_h and push_v,
  pull_h and pull_v, curl and extend); still none, skip the slot.
- Fewer than 4: fill from all fitting kind-strength, non-expert moves by the same rank (no slot muscle).
- Name "Full body, easy" for back, else "Full body". Each item `{slug, sets: 3}`.

**Swaps** `swaps(slug, kit, exclude=[], area=None, limit=8)`:
- Pool: fits the kit, same kind as the move, not the move, not in `exclude`, and `area` not in
  `loads` when an area is given.
- Bucket: 0 same pattern and muscle; 1 same pattern; then, only for a candidate whose pattern is not
  other or stretch, and which is not a hold unless the move is: 2 sibling pattern (as in starter plan);
  3 same muscle; 4 muscle near (Legs: Glutes; Glutes: Legs; Back: Arms; Chest: Shoulders, Arms;
  Shoulders: Chest; Arms: Back, Chest; Core: Glutes). Anything else is not a swap.
- Muscle match treats Legs, Back and Glutes as one group for hinge and bridge moves (deadlift and RDL match).
- With an area, only buckets 0 to 3 (no near-muscle stand-ins for a hurt joint).
- Rank (bucket, not staple, abs level difference, equipment differs, slug). First `limit` slugs.

**Hurt** `hurt_apply(items, area, kit)`, items `[{slug, sets}]`:
- Item whose `loads` lacks `area`: kept (change `kept`, to = from). Else the first
  `swaps(slug, kit, used, area)` replaces it with the same sets (change `swap`); none: change
  `removed`. `used` starts as every slug in `items` and collects every swap, so no move appears twice.
  An unknown slug is `removed`.
- Nothing left: add the first fitting staple core move without `area` in `loads`, holds first, then by
  slug, 3 sets.
- Returns `{items, changes:[{from, to, kind}]}` like Android `hurtApplyItems`.

## Thumbnails (step D)
**Answer:** one small alpha-only PNG per move in `v1/thumbs/<slug>.png` (192 px, 64 pt at @3x), plus
`v1/thumbs/manifest.json` (count, bytes, sha256 per file). iOS draws each as a template image tinted
with the theme colour: lines are solid, the working muscle is a lighter fill (`MUSCLE_ALPHA`).

| | |
|---|---|
| Script | `scripts/ios_thumbnails.py` (offline only) |
| Sources | `server`: the live server art, converted (free). `gpt`: GPT Image 2 draws black on white (costs money, about $0.011 a move at low) |
| Masters | `art/masters/<source>/` (git-ignored, 1024 px, with a `.json` of model and prompt). Remaking `gpt` masters costs money again |
| Budget | All thumbnails under 6 MB (the app must download under 30 MB). A full run fails if over budget or a move is missing |
| Samples | `--samples` (the 8 approval moves) or `--only` write to `art/samples/<source>/`, never to `v1/thumbs` |

```
uv run --project scripts python scripts/ios_thumbnails.py --source gpt --samples          # 8 samples
uv run --project scripts python scripts/ios_thumbnails.py --source gpt --dry-run          # price a run
OPENAI_API_KEY=... uv run --project scripts python scripts/ios_thumbnails.py --source gpt # all moves
uv run --project scripts python scripts/ios_thumbnails.py --source gpt --thumbs-only      # rebuild thumbs
uv run --project scripts --with pytest pytest scripts/test_ios_thumbnails.py -q
```
A full run resumes: masters that exist are skipped, failures are listed and a rerun retries them.

### One-colour pictures (D46)
276 of the 873 moves (26 Dec), the 78 staples among them, have a realistic figure instead of the pictogram: `v1/thumbs/<slug>.solid.png` is the whole
person (black on light themes, near-white on dark ones), `<slug>.kit.png` the equipment (muted colour) and
`<slug>.muscle.png` the main working muscle, drawn on top in the theme's accent (white in Chalk, whose accent is black).
They replace `<slug>.png`. The app colours the masks live, so a new theme or colour needs no new files.

| | |
|---|---|
| Script | `scripts/ios_solid_pictures.py` (offline only, `--draw`, `--muscles`, `--redo a,b`, `--install`) |
| Poses | `scripts/ios_solid_poses.json`, one written pose and camera view per move. Add a line to give a move the new look |
| Muscles | `scripts/ios_solid_muscles.json`, where the muscle is in that picture. `--muscles` paints it blue on a copy of the master |
| Cost | about $0.011 a picture, $0.041 a muscle |
| Page | `packages/catalog/tools/solid_page.py` builds `docs/previews/exercise-solid.html` |

A full `ios_thumbnails.py` run rebuilds the folder from pictograms only, so run `--install` again after it, then `ios_pictogram_muscles.py`.

The other 597 moves keep the pictogram `<slug>.png` until their muscle is drawn. Its muscle is a grey fill, and `scripts/ios_pictogram_muscles.py`
(offline, free) cuts that fill out as `<slug>.muscle.png`, so every move shows its muscle in the theme's colour.
Where a picture has equipment or a gap in the same grey, `scripts/ios_pictogram_equipment.json` boxes it out.
