# Training research: workout types, men and women, and goals

Status: research brief for the plan engine, 14 Nov 2026. It feeds the onboarding goals, kit options, identity choice and hurt mode in `apps/android`.
Evidence tags: **strong** (several good meta-analyses agree), **moderate** (one meta-analysis or a few trials), **weak** (expert opinion, a single small study, or extrapolation).

## 1. Answer first

- **One plan engine for everyone.** Men and women gain muscle and strength at the same relative rate, so identity should not change sets, reps, rest, frequency or exercises (strong) [33, 34].
- **Hard sets per muscle per week is the main dial.** About 10 to 20 for muscle growth; strength levels off at lower volume (strong) [1, 2, 6].
- **Load is flexible for muscle and not for strength.** Anything from 30% to 100% of your one-rep max (1RM, the most you can lift once) builds muscle if sets end near failure; 1RM strength needs some heavy sets at 80%+ (strong) [4, 6, 67].
- **Stop 1 to 3 reps short of failure.** Going all the way to failure adds little or nothing (moderate) [7, 8].
- **Pick the split from the days a user has.** With weekly volume equal, training a muscle once or several times a week grows it about the same; 2x a week stays the practical default (strong) [11].
- **Cardio does not kill gains.** Muscle size and max strength hold up; explosive power suffers most (moderate) [22, 23].
- **HIIT saves time but burns about the same fat as steady cardio** (strong) [16].
- **The real sex differences are starting points and life stages, not training response.** Upper-body starting strength, ACL injury risk, pregnancy, postpartum and menopause (moderate to strong) [35, 41, 47, 49].
- **Cycle-synced training is not supported.** Effects of menstrual phase are trivial and the studies are low quality (strong) [44, 45].
- **Quitting early is the biggest threat to results.** Most dropouts happen in the first 2 to 3 months, and "no time" is the top reason, so "Get back into it" must ramp gently (moderate) [59].
- **Hurt mode can keep people training.** Pain up to about 5/10 that settles by the next morning is acceptable (moderate) [83, 84].
- **Fat loss is mostly diet.** Tempo stays out of nutrition, but its copy should say this plainly and never promise "spot" fat loss (strong) [61, 63].

## 2. Training types at a glance

| Type | What it builds | Dose | Sessions/week | Evidence |
|---|---|---|---|---|
| Hypertrophy (muscle growth) | Muscle size | 10 to 20 hard sets per muscle per week; 30 to 100% 1RM (about 5 to 30+ reps); RIR 0 to 3; rest over 60 s | 2+ per muscle (practical default) | strong [1, 2, 4, 6, 9] |
| Maximal strength | 1RM on the trained lift | 80%+ 1RM, 1 to 6 reps, at least 2 to 3 sets per exercise, 2 to 5 min rest, multi-joint lifts | 2 to 3 per lift | strong [5, 6, 67] |
| Muscular endurance | Reps before tiring | Under about 50 to 70% 1RM, 15 to 25+ reps, 30 to 90 s rest; circuits fit | 2 to 3 | moderate [5] |
| Power | Speed and force together | 0 to 60% 1RM, 3 to 6 reps lifted as fast as possible, 1 to 3 sets, 2 to 3+ min rest, stop well short of failure | 1 to 3 | moderate [5, 68] |
| Plyometrics (jump training) | Jump height, reactive strength | Low to moderate foot contacts per session | 1 to 2 (3x for reactive strength is tentative) | moderate [14, 15] |
| Steady cardio (including "Zone 2", easy enough to talk) | Aerobic fitness, health minutes | 20 to 60 min at moderate intensity; 150 to 300 min a week in total | 3 to 5 | strong [20, 21] |
| HIIT (hard intervals with recovery) | VO2max (aerobic ceiling), fat loss in less time | Short hard efforts; about 40% less time for the same fat loss | 1 to 3 | moderate [16, 17] |
| Sprint intervals | VO2max on very little work | 4 to 6 x 30 s all-out, about 4 min recovery | 3 | moderate [18] |
| Circuit training | VO2max and bench-press strength at once | Strength moves with short rest | 2 to 3 | moderate [25] |
| Mobility and flexibility | Range of motion | Full-range lifting works about as well as stretching; static holds under 60 s | Daily or in warm-ups | moderate [26, 27] |
| Bodyweight and bands | Strength (and likely size) | Sets taken close to failure, harder variations over time | 2 to 3 | moderate for strength, weak for size [29] |
| Skill practice (handstand, muscle-up) | Motor skill | Short, low-fatigue blocks of 10 to 15 min | 3 to 6 | weak [30] |
| Balance (65+) | Fewer falls | Balance and functional work | 3+ | strong [20, 80] |

Notes that change how a plan is built:

- **Growth curve:** each extra weekly set adds about 0.37% growth; the 3 bands (under 5, 5 to 9, 10+ sets) gave about 5.4%, 6.6% and 9.8%, roughly 1.8x from lowest to highest, though the band split was only a trend (p = 0.074) [1].
- **Diminishing returns:** gains still rise slowly up to about 20 sets per muscle per week for size, and flatten much earlier for strength [2, 6].
- **Indirect sets** (for example, triceps on a bench press) count as about half a set [2].
- **Strength volume:** medium (5 to 9) and high (10+) weekly sets beat low volume; the low-to-medium gap was small (ES 0.15, from 9 studies) [3].
- **Frequency and strength:** with volume equal, frequency had no significant effect on strength (p = 0.42), and newer work suggests at most a modest benefit [13, 2].
- **The 2016 "twice a week beats once" result** came from only about 10 volume-matched studies, and the 2019 update with 25 studies superseded it [12, 11].
- **HIIT edge on VO2max:** about 1.2 ml/kg/min (plus or minus 0.9) over continuous training, a possibly small effect [17].
- **Zone 2 is not magic.** It is not uniquely good for mitochondria or fat burning; its value is low fatigue and easy weekly minutes (weak) [19].
- **Concurrent training (cardio plus lifting):** whole-muscle growth and max strength hold up; power drops, most when both are in the same session [22, 23].
- **Running vs cycling:** fibre growth dips slightly with any cardio (SMD -0.23), and the type I fibre cut (SMD -0.81) shows up with running but not cycling [24].
- **Whole-muscle interference was not changed by cardio type or frequency** in the newest meta-analysis; the older "more cardio, more interference" finding comes from Wilson 2012 [22, 23].
- **Stretching does not prevent injury** (RR 0.96), while strength training (RR 0.32) and balance and proprioception training (RR 0.55) cut injuries [28].
- **Band push-ups at a 6RM load matched bench-press strength gains over 5 weeks**, in trained students; muscle size was not measured [29].
- **Strength minimum for health:** about 30 to 60 min a week is linked to 10 to 20% lower all-cause mortality; the curve is J-shaped, and combined with cardio it is linked to about 40% lower mortality (moderate, observational) [32].

## 3. Men vs women: what really differs, what does not

| Topic | Finding | Evidence | Change the plan? |
|---|---|---|---|
| Relative muscle gain | Same (ES difference 0.07, not significant) | strong [33] | No |
| Absolute muscle gain | Men gain slightly more (SMD 0.19), mostly upper body; percentage gains differ by under 1% | strong [34] | No |
| Lower-body strength gain | Same relative rate | strong [33] | No |
| Upper-body strength gain | Untrained women gain more in relative terms (ES -0.60), likely because they start further from their ceiling | moderate [33] | No |
| Starting strength | Untrained women about 52% of men's upper-body and 66% of lower-body strength (8 per sex) | moderate [35] | Only more steps on upper-body skill ladders, set by tested level |
| Fibre types | Similar type I share by count in one study (about 41%), with men having larger fibres of every type; a 110-study meta-analysis finds a slightly higher type I share in women | moderate [36] | No |
| Fatigue within a set | Women usually tire more slowly, most clearly in held and slow efforts; the gap is task-specific and shrinks in fast, heavy work | strong [37] | No |
| Reps at a given %1RM | Barely affected by sex (269 studies, 7,289 people); the exercise matters far more | strong [38] | No, use one table per exercise |
| Recovery between sets | In trained bench pressers, women did about twice the reps and recovered faster between sets | moderate [40, 37] | Optional, per user, not per identity |
| Recovery between sessions | Mixed: trained women squatters recovered more slowly over 24 to 72 h, while trained women bench pressers recovered at the same rate as men | weak [39, 40] | No |
| RIR accuracy (guessing reps left) | No clear sex difference, thin data | weak [91] | No, calibrate each person |
| ACL tears | Female athletes 1.7x the male rate; about 3x in contact sports and 5.5x in gymnastics | strong [41], moderate [42] | Offer a prevention warm-up by sport |
| ACL prevention | Neuromuscular warm-ups (landing, balance, strength) cut ACL injuries about 50% (OR 0.51) | strong [43] | Yes, as an option |
| Low energy availability (REDs) | Affects both sexes; prevalence 15 to 80% by sport | strong [51] | Not a plan input (context only) |

### Menstrual cycle and the pill

- Strength and endurance are only trivially lower in the early follicular phase (ES -0.06), and the evidence is low quality (strong) [44].
- An umbrella review found no clear phase effect on strength or long-term gains, and most studies never confirmed the phase (moderate) [45].
- Cycle syncing (heavy in the follicular phase, deload in the luteal phase) is not supported [45].
- Any effect of the pill is most likely trivial, and only 17% of the studies were high quality (moderate) [46].
- **App rule:** no phase-based loads; offer a "feeling rough today" option to everyone.

### Pregnancy and postpartum

- With no complications, exercise in pregnancy is safe and recommended, with a target of 150 min a week of moderate activity (strong) [47].
- Women who were already active, including vigorous exercisers, can usually carry on [47].
- Exercise in pregnancy is linked to less gestational diabetes and fewer caesareans [47].
- Pelvic floor training in pregnancy cuts late-pregnancy urinary incontinence by about 22% (RR 0.78, 11 trials, 3,307 women) (moderate) [48].
- Returning to impact and heavy lifting postpartum by symptoms (leaking, heaviness, pain) rather than a fixed 6-week date is practice guidance, not trial-tested (weak).

### Perimenopause and menopause

- Spine bone loss peaks around the final period at about 2.5% a year (about 1.8% at the hip) (strong) [49].
- Over 10 years the spine loses 10.6%, and 7.4% of that falls between 1 year before and 2 years after the final period [49].
- Supervised heavy lifting (5x5 above 85% 1RM, twice a week) plus jumping raised spine bone density 2.9%, while controls on low-load home exercise lost 1.2% (moderate) [50].
- The same trial had one minor adverse event and no new vertebral fractures [50].
- "Avoid heavy loads after menopause" is a myth, as long as the lifting is supervised and technique is controlled [50].

### Older men

- Total testosterone falls about 0.8% a year across age groups and about 1.6% a year within the same men (strong) [52].
- Within the normal range, testosterone does not predict muscle or strength gains (moderate) [53, 54].
- **App rule:** program older men by training age, recovery and joint tolerance, and never ask about or market around testosterone.

## 4. Goals: what people say they want, and the program for each

### What the surveys say

| Finding | Number | Evidence |
|---|---|---|
| Health and fitness motives rank high for both sexes (PALMS motive scale, n = 1,360) | Top-scoring group of motives | moderate [55] |
| Sex differences in motives | Mostly from competition/ego, appearance, physical condition and mastery; women score higher on appearance, men on competition and mastery | moderate [55] |
| Age differences in motives | Mastery, psychological condition, affiliation, enjoyment and others' expectations differ most between ages 20 to 40 and 41 to 64; the direction was not verified | weak [55] |
| US adults meeting the 2-day strength guideline (2020) | Men 35.2%, women 26.9% | strong [56] |
| Same, adults 65+ | Men 22.0%, women 17.2% | strong [56] |
| Why women avoid free weights | Low confidence or know-how, crowding, unsolicited advice, a "male space" feel (college survey plus 25 interviews) | moderate [57, 58] |
| When people quit exercise trials | Mostly in the first 2 to 3 months | moderate [59] |
| Top reason given for quitting | Lack of time, about 40% of dropouts | moderate [59] |
| Why people cancel gym memberships | Cost 41%, time 23% (consumer survey) | weak [60] |
| Exercising for appearance vs for health or enjoyment | Appearance motives are linked to worse body image; health and enjoyment motives to better outcomes | moderate [55] |

Takeaway: ask for the goal and never infer it from identity.

### Program for each goal

| Goal | Program | Evidence |
|---|---|---|
| Build muscle ("look", "toned") | 10 to 20 hard sets per muscle per week, about 5 to 30+ reps near failure, 2+ sessions per muscle, 2 to 3 min rest on big lifts | strong [1, 2, 4, 6] |
| Maximal strength | 80%+ 1RM, 1 to 6 reps, several sets, 2 to 3 days a week; the top-ranked prescription was multiple sets 3x a week (178 studies, 45% women) | strong [67] |
| Lose fat | Diet drives it; 150 to 250 min a week of exercise alone gives about 2 to 3 kg, and more than 250 min is needed for meaningful loss | strong [63] |
| Lose fat: cardio vs lifting | Cardio cut more fat over 8 months; only lifting added lean mass, so combine both | moderate [64] |
| Lose fat: in a deficit | A deficit blunts lean-mass gains (ES -0.57) but not strength; deficits over about 500 kcal a day prevented lean-mass gains | moderate [66] |
| Recomposition (gaining muscle while losing fat) | Beginners and returners can do both; trained lifters do better picking one goal (practitioner guidance) | weak |
| Health and longevity | 150 to 300 min of moderate (or 75 to 150 vigorous) cardio plus strength on 2+ days; balance on 3+ days at 65+ | strong [20] |
| Athletic and power | Build strength first, then add explosive work at 0 to 60% 1RM, 3 to 6 reps | strong [5, 68] |
| Glutes | Hip thrust and back squat grew the glutes about equally, and the squat also grew the thighs; mix squat or lunge, hinge and hip thrust at 10 to 20 weekly glute sets | moderate [69] |
| Arms (beginners) | Adding curls and triceps extensions to pulldowns and bench press gave no extra elbow-flexor growth or strength over 10 weeks | moderate [70] |
| Older or returning adults | 2 to 3 days a week, 1 to 3 sets of 6 to 12 reps at 70 to 85% 1RM once tolerated, plus power and balance work | strong [71] |
| Mental health | Strength training cut depressive symptoms (SMD 0.66) whatever the volume, and anxiety (SMD 0.31) | strong [72, 73] |
| Mental health: which exercise | Walking or jogging, yoga and strength ranked best (218 studies, 14,170 people); certainty is low to very low because nearly all trials had high risk of bias | moderate [74] |
| Protein (context only, no app feature) | Benefit to lifting gains plateaus around 1.6 g/kg/day (upper bound about 2.2) | strong [65] |

## 5. Myths vs evidence

| Myth | Evidence | Strength |
|---|---|---|
| Women get bulky from lifting | Women gain at men's relative rate from a smaller base; big size changes take years of high volume and eating in a surplus | strong [33, 34] |
| "Toning" is its own training type | Muscle has no "tone" state; the look is more muscle plus less fat | strong [4] |
| Women should lift light for high reps | Light loads build the same muscle near failure, but heavy loads build more strength for everyone | strong [4, 67] |
| Crunches burn belly fat (spot reduction) | Pooled effect ES -0.03 (13 studies, 1,158 people); a 6-week abs trial changed no belly fat | strong [61, 62] |
| 8 to 12 reps is the "hypertrophy range" | About 5 to 30+ reps work near failure; 8 to 12 is just time-efficient | strong [4, 89] |
| Every set must go to failure | Momentary failure gave no clear growth edge (ES 0.12), and failure under any definition only a trivial one (ES 0.19) | moderate [8] |
| Failure builds more strength | Strength gains are similar across a wide range of reps in reserve | moderate [7] |
| A bro split is wrong | With weekly sets matched, splits grow muscle equally; the practical issue is cramming too many sets into one session | moderate [11] |
| More sets are always better | Returns shrink past about 20 sets per muscle for size, and much earlier for strength | strong [2, 6] |
| Cardio kills gains | Size and max strength hold up; power suffers, mostly with same-session cardio | moderate [22] |
| HIIT burns much more fat | Fat loss is similar; HIIT saves about 40% of the time | strong [16] |
| Zone 2 is a magic fat-burning zone | Not uniquely better; its value is easy volume and recovery | weak [19] |
| You must stretch to avoid injury | Stretching had no effect on injury (RR 0.96); strength training did (RR 0.32) | moderate [28] |
| Static stretching ruins lifting | Holds under 60 s inside a warm-up have negligible effect; longer holds cost about 4 to 5% | strong [27] |
| You need hip thrusts for glutes | The squat matched it and also grew the thighs | moderate [69] |
| Train by your cycle phase | Phase effects are trivial and the evidence is low quality | strong [44, 45] |
| No heavy lifting after menopause | Supervised 5x5 above 85% built spine bone density safely | moderate [50] |
| Pregnant women should stop exercising | ACOG encourages it when there are no complications | strong [47] |
| Low testosterone means older men cannot build muscle | Normal-range testosterone does not predict gains | moderate [53] |
| A week off wipes out your gains | Max strength is mostly kept for about 4 weeks | strong [77] |
| 21 days builds a habit | Median 66 days (range 18 to about 254) | moderate [87] |
| Missing a day breaks the habit | One missed day did not hurt habit formation | moderate [87] |
| Pain means stop | Pain up to about 5/10 that settles by morning gave equal or slightly better results | moderate [83, 84] |
| Seated workouts do not count | Chair programs improved chair stands (+2.25 reps), grip (+2.1 kg) and arm curls (+2.8 reps) | moderate [82] |
| Always add 2.5 kg | 2.5 kg is 25% of a 10 kg lateral raise but 2.5% of a 100 kg squat; scale jumps to the load | weak [5] |
| A full week off "resensitises" muscle | A week off cost lower-body strength and did not help growth | moderate [93] |
| Periodisation is essential | Small 1RM benefit (ES 0.31) and no clear size benefit (ES 0.13); ACSM 2026 judges it not significantly superior overall | moderate [92, 6] |

## 6. Stages and special cases

### Beginner

- In the first weeks to months, 1 set per exercise gives about the same strength gains as several (strong) [75].
- Multiple sets pull ahead as training goes on; they gave about 40% larger growth effects in 8 studies (2 to 3 sets vs 1 set was only a trend) (moderate) [76].
- A review suggests at least 4 weekly sets per muscle at a 6 to 15RM load as a practical minimum (moderate) [31].
- ACSM's novice default: 1 to 3 sets of 8 to 12 reps at 60 to 70% 1RM on 2 to 3 non-consecutive days (strong) [5].
- Beginners who start very light need progression to get a meaningful benefit (moderate) [6].
- Default to full body 2 to 3 days a week, one repeating template for 8+ weeks [5].

### Returning after a break

- Max strength is mostly kept for about 4 weeks off, then falls faster, especially in adults over 65 and people who were inactive before (strong) [77].
- After a 10-week break, adults regained their pre-break strength and size in about 5 weeks and ended level with people who never stopped (moderate) [78].
- Strength held up better than muscle size during that break [78].
- In older adults, muscle loss grows with break length and is clear after about 30+ weeks, so longer breaks need a slower restart (moderate) [79].
- Retraining faster than first-time training ("muscle memory") has human support; the mechanism is still debated (moderate) [78].

### Adults 60+

- Exercise cuts falls by 23%, balance and functional work by 24%, and programs that add resistance by about 34% (strong) [80].
- Older adults, including frail ones, should lift progressively: 2 to 3 days, 1 to 3 sets of 6 to 12 reps, plus power and balance (strong) [71].
- Lifting fast (power training) edged out slow lifting on 2 function tests (SMD 0.27 and 0.35), with low certainty (moderate) [81].
- Bone needs heavy or impact loading; light band work alone did not keep bone density (moderate) [50].

### Limited time

- With weekly volume equal, 2 sessions a week give about the same strength as more (strong) [13].
- Supersets, drop sets and rest-pause sets cut session time about in half, and probably suit muscle growth better than strength (moderate) [31].
- Trained lifters can keep or slowly gain strength on about 3 to 6 heavy sets per lift per week, though gains are smaller than with more volume (weak) [88].

### Seated

- Chair-based programs build measurable strength in adults 50+ (moderate) [82].
- A seated plan should be a full program with the same set, rep and progression logic, not a token one [82].

### Pain

- For chronic musculoskeletal pain, exercise allowed to hurt somewhat gave slightly better short-term relief (ES -0.27), with no difference later (moderate) [83].
- In Achilles tendon pain, people who kept loading with pain at or below 5/10 that settled by next morning did as well as those who rested (moderate, tendon-specific) [84].
- Lighter loads at higher reps keep the muscle-building stimulus while sore areas recover (strong) [4].

### Sticking with it (all stages)

- Motivation from within predicts long-term adherence better than outside pressure (strong) [85].
- People who find exercise enjoyable tend to be more active (r about 0.42), though the causal evidence is limited (moderate) [86].
- Habits took a median of 66 days to form, and very inconsistent practice stopped them forming (moderate) [87].

## 7. Progression rules an app can encode

Rules tagged **(heuristic)** are product choices built on the evidence but not trial-tested.

| # | Rule | Numbers | Basis |
|---|---|---|---|
| 1 | Plan in weekly hard sets per muscle | Count indirect sets as 0.5; warn under 10 for muscle goals; mark over 20 as diminishing returns | [1, 2, 6] |
| 2 | Per-session cap | 6 to 10 sets per muscle per session; spread the rest over more days | (heuristic) [11] |
| 3 | Volume ramp | Add 1 to 2 sets per muscle per week every 1 to 2 weeks until the goal target | (heuristic) |
| 4 | Split from days free | 2 days full body A/B; 3 days full body A/B/C; 4 days upper/lower x2; 5 days upper/lower plus push/pull/legs | [11, 5] |
| 5 | Double progression | Work up to the top of the rep range, then add load | moderate [90] |
| 6 | When to add load | All sets at the top of the range with RIR 1 or more, on 2 sessions in a row | [5] |
| 7 | Load jump size | 2 to 10% (smaller for small muscles); NSCA textbook split: 2 to 5% upper body, 5 to 10% lower body; round to the user's plates or dumbbells | weak [5] |
| 8 | Rep ranges by kit | Heavy compounds 4 to 8 (strength) or 6 to 10; accessories 10 to 15; bands and bodyweight 12 to 30 | [4, 89] |
| 9 | Bodyweight and band progression | Reps, then 3 s lowering, then pauses, then range, then band tension or a harder variation | (heuristic) [29] |
| 10 | Effort target | Default RIR 2 (range 1 to 3); compounds and hurt mode RIR 2 to 3; isolations may go to RIR 0 to 1 | [6, 7, 8] |
| 11 | RIR calibration | People underguess reps left by about 1 (0.95); errors grow when many reps remain, especially above 12; correct each user from logged reps; no sex offset | moderate [91] |
| 12 | Starting loads | No bodyweight formula; day 1 test set of 12 to 15 reps at RIR 3+, then adjust each session until reps land at RIR 1 to 3 | weak [5] |
| 13 | Rest timer | Heavy compounds 2 to 3 min (strength 3 to 5); moderate compounds 90 s; isolations and bands 60 to 90 s; circuits 30 to 60 s; power 2 to 3+ min | [9, 10, 5] |
| 14 | Exercise order | The goal lift goes first, multi-joint before single-joint; skills first when fresh | moderate [95] |
| 15 | Warm-up | 1 to 3 ramp-up sets of the first lift (about 40%, 60%, 80%); no long general warm-up required | weak [96] |
| 16 | Deload trigger | Reps stall on 2+ lifts for 2 sessions, RIR gap widens, or the user reports fatigue; fallback every 6 to 8 weeks | (heuristic) [94] |
| 17 | Deload shape | Halve the sets, add 1 to 2 RIR, keep the load; never a full week off | moderate [93], weak [94] |
| 18 | New users | No deload in the first 8 to 12 weeks | (heuristic) |
| 19 | Periodisation | Plain double progression for most; optional heavy, moderate and light days only for "Get stronger" users after about 6 months | moderate [92] |
| 20 | Return after a break | Under 4 weeks: about 90% of old loads, same sets | (heuristic) [77] |
| 21 | Return after 1 to 3 months | 70 to 80% of old loads and about half the old sets, then back to normal over 3 to 5 weeks | (heuristic) [78] |
| 22 | Return after 3+ months, or 60+ | Beginner ramp, progressed about twice as fast; tell users most of it comes back in about 5 weeks | (heuristic) [78, 79] |
| 23 | Session length | 45 to 60 min (12 to 20 working sets) by default; a 20 to 30 min "minimum dose" option on busy days | (heuristic) [31] |
| 24 | Streaks | Count sessions per week, not consecutive days | moderate [87] |

## 8. What this means for Tempo

### Default plan rules per onboarding goal

| | Get stronger | Move better and feel well | Learn a skill | Get back into it |
|---|---|---|---|---|
| Days/week | 3 (2 to 4) | 2 to 3 strength, plus cardio minutes | 3 to 4 | 2 to 3 |
| Split | Full body (2 to 3 days), upper/lower at 4 | Full body | Skill block, then full body | Full body |
| Exercises/session | 4 to 6 | 5 to 6 | 1 to 2 skills, plus 3 to 4 strength exercises | 4 to 6 |
| Sets | Main lifts 3 to 4; accessories 2 to 3 | 2 | Skill: 3 to 6 short efforts; strength: 2 to 3 | Weeks 1 to 4: 1 to 2; add 1 after weeks 4 and 8; cap at 3 |
| Reps | Main 3 to 6 at RPE 7 to 9; accessories 6 to 12 | 8 to 15 | Skill: 2 to 5 reps or 10 to 30 s holds, well short of failure; strength 6 to 12 | 8 to 12 at RPE 7 to 8 |
| Rest | Main 2 to 4 min (3 by default); accessories 90 s | 60 to 90 s | Skill 2 to 3 min; strength 90 s | 60 to 90 s |
| Weekly sets per muscle | Start at 10, grow to 12 to 16 | 6 to 10 | Skill sets count 0.5; 8 to 12 total | Start at 4 to 6 |
| Extras | Same main lifts for 4 to 8 weeks | 150+ min a week of moderate cardio tracked; 5 to 10 min of mobility; balance on 3+ days at 65+ | Skill first while fresh | 20 to 30 min sessions in weeks 1 to 4, then 30 to 45 |
| Progression | Double progression; heavy, moderate and light days after about 6 months | Double progression; more cardio minutes first | Next ladder step after 2 sessions at the top of the target | Rules 3, 6, 20 to 22; per-week streaks |
| Evidence | strong [5, 6, 67] | strong [20, 32] | weak [30] | moderate [5, 59, 75] |

- **Sub-goal for "Get stronger":** offer "build muscle" as a toggle that moves reps to 6 to 15 and volume to 12 to 20 [1, 2].
- **"Move better" success:** 2 days a week of any lifting counts as a win for stress-focused users [72].
- **Label fixed (14 Nov 2026):** `GOAL_SHORT` in `apps/android/.../domain/Catalog.kt` labelled "Get back into it" as "Mobility". It now reads "Consistency", because this goal is a gentle full-body ramp that is about showing up, not a mobility program. Saved profiles migrate on load.

### Kit options

| Kit | What works | Limits | Progress by |
|---|---|---|---|
| Full gym | Every goal, including heavy strength and bone loading | None | Rules 5 to 7 |
| Home dumbbells | Muscle goals fully; strength while loads are heavy enough | 1RM lags once dumbbells are light; use 1 to 2 kg steps | Reps up to 20, then tempo and harder variations [4] |
| Bands | Muscle with 12 to 30 reps near failure | Weak for maximal strength; not enough for bone [50] | Band tension, tempo, pauses |
| Seated setup | Full programs: seated press, rows, band pulldowns, leg extension, seated march, calf work, sit-to-stand if possible | No plyometrics | Same rules; track 30 s chair stands and arm curls [82] |
| No equipment | Strength and (likely) size near failure | Strength evidence only; size weak [29] | Harder variations (incline, then floor, then decline push-up), tempo, pauses |

- Tell home-kit users once that muscle grows fine at home and that 1RM strength grows more slowly than in a gym [4].

### Identity: recommendation

**Identity (Woman, Man, Non-binary, Prefer not to say) should not change the plan at all.**

- The evidence supports one engine for every identity [33, 34, 38], so nonbinary and "prefer not to say" users lose nothing by getting the defaults.
- **Life stage gets its own opt-in question,** open to every identity: pregnant (by trimester), postpartum (weeks since birth), perimenopause or menopause.
- Never gate the life-stage question on "Woman", because nonbinary people and trans men can be pregnant or menopausal.
- **Upper-body skill ladders start from a tested level**, not identity, with extra steps (negatives, band-assisted, incline) for everyone [35].
- **The ACL warm-up turns on for anyone who plays jumping or cutting sports,** which covers the higher female risk without using identity [41, 43].
- **Shorter rest is per user,** learned from logged rest and reps, never a default by identity (weak) [37, 40].
- **Stop inferring identity from the avatar.** `AVATAR_IDENTITY` maps "avatar-older" and "initials" to "unsaid", which mixes looks with identity.
- **The hero image is about who is pictured, not what to train.** `HERO_FOR` shows the illustrated figure that matches the user (each of the 4 figures is drawn doing one exercise), and "show all figures" already rotates them. It does not change the plan, so it stays. If more art is drawn, give every figure every hero lift, so no pairing reads as "women squat, men deadlift".
- **Copy rules:** never "tone", "bulky", "burn belly fat" or "light weights for women"; use "build muscle", "get stronger" and "lose fat" [4, 61].
- **Beginners new to free weights** get dumbbell moves with clear form cues, since the barriers are confidence and judgment, not ability [57, 58].

### Life-stage modules (opt-in, later phase)

| Module | Defaults | Evidence |
|---|---|---|
| Pregnancy | 150 min a week of moderate activity; keep training if already active; show ACOG warning signs; swap long lying-on-back moves for incline or side-lying versions from the second trimester; daily pelvic floor work; clinician clearance if complicated | strong [47], moderate [48] |
| Postpartum | Pelvic floor and deep core first; bring back impact and heavy loads by symptoms; reuse hurt-mode swaps | weak |
| Perimenopause and menopause | Heavy compound lifts first, building toward 5x5 at 80 to 85%+ twice a week after about 4 weeks of technique at lighter loads; jumping if bone health allows; recommend supervision or medical clearance | moderate [49, 50] |
| Osteoporosis | Never default to heavy loaded spinal flexion | (heuristic) |

### Hurt mode

| Pain during the exercise (0 to 10) | Action |
|---|---|
| 0 to 3 | Carry on |
| 4 to 5 | Allowed; reduce load or range |
| Over 5, or not back to baseline by next morning | Swap to a pain-free variation for that area; cut that exercise's volume 30 to 50% next session |
| Sharp pain, swelling, numbness | Stop and see a clinician; the app does not diagnose |

- Recheck after 1 to 2 sessions and bring the exercise back gradually (heuristic).
- In hurt mode, use RIR 2 to 3, lighter loads at higher reps, and machine or seated swaps [4].
- Skip plyometrics and add 3 to 5 min of easy movement before the session (heuristic).
- The 5/10 ceiling comes from trials [83, 84]; the 0 to 3 and 4 to 5 bands are product choices.

### Scope notes

- **No nutrition features.** Fat-loss copy may say "diet drives fat loss" as context only [63].
- **REDs** (too little food for the training load) is real in both sexes [51], but detecting it needs diet and weight data, so it stays out of scope; a gentle "feeling run down?" volume cut covers the training side.
- **Plyometrics and power** stay optional add-ons at 1 to 2 sessions a week, off in hurt mode and for seated kit [14].

## 9. Sources

1. Schoenfeld, Ogborn, Krieger 2017. Dose-response relationship between weekly resistance training volume and increases in muscle mass. https://pubmed.ncbi.nlm.nih.gov/27433992/
2. Pelland et al. 2025. The resistance training dose response: meta-regressions on weekly volume and frequency for hypertrophy and strength. https://doi.org/10.1007/s40279-025-02344-w
3. Ralston et al. 2017. The effect of weekly set volume on strength gain: a meta-analysis. https://pubmed.ncbi.nlm.nih.gov/28755103/
4. Schoenfeld, Grgic, Ogborn, Krieger 2017. Strength and hypertrophy adaptations between low- vs high-load resistance training. https://pubmed.ncbi.nlm.nih.gov/28834797/
5. Ratamess et al. (ACSM) 2009. Progression models in resistance training for healthy adults. https://pubmed.ncbi.nlm.nih.gov/19204579/
6. Currier et al. (ACSM) 2026. ACSM Position Stand on resistance training prescription. https://pmc.ncbi.nlm.nih.gov/articles/PMC12965823
7. Robinson et al. 2024. Dose-response between estimated proximity to failure, strength gain and hypertrophy. https://pubmed.ncbi.nlm.nih.gov/38970765/
8. Refalo et al. 2023. Influence of resistance training proximity-to-failure on skeletal muscle hypertrophy. https://pubmed.ncbi.nlm.nih.gov/36334240/
9. Singer et al. 2024. Bayesian meta-analysis of inter-set rest interval duration and muscle hypertrophy. https://www.frontiersin.org/journals/sports-and-active-living/articles/10.3389/fspor.2024.1429789
10. Schoenfeld et al. 2016. Longer interset rest periods enhance muscle strength and hypertrophy in resistance-trained men. https://pubmed.ncbi.nlm.nih.gov/26605807/
11. Schoenfeld, Grgic, Krieger 2019. How many times per week should a muscle be trained to maximize hypertrophy? https://pubmed.ncbi.nlm.nih.gov/30558493/
12. Schoenfeld, Ogborn, Krieger 2016. Effects of resistance training frequency on measures of muscle hypertrophy. https://pubmed.ncbi.nlm.nih.gov/27102172/
13. Grgic et al. 2018. Effect of resistance training frequency on gains in muscular strength. https://pubmed.ncbi.nlm.nih.gov/29470825/
14. Ramirez-Campillo et al. 2020. Plyometric jump training and jump performance in volleyball players. https://jssm.org/jssm-19-489.xml-abst
15. Ramirez-Campillo et al. 2023. Plyometric jump training and reactive strength index. https://doi.org/10.1007/s40279-023-01825-0
16. Wewege et al. 2017. HIIT vs moderate-intensity continuous training for body composition. https://pubmed.ncbi.nlm.nih.gov/28401638/
17. Milanovic, Sporis, Weston 2015. HIT vs continuous endurance training for VO2max improvements. https://pubmed.ncbi.nlm.nih.gov/26243014/
18. Gist et al. 2014. Sprint interval training effects on aerobic capacity. https://pubmed.ncbi.nlm.nih.gov/24743927/
19. Storoschuk et al. 2024. Much ado about Zone 2. https://pubmed.ncbi.nlm.nih.gov/?term=Storoschuk+zone+2+Sports+Medicine
20. Bull et al. 2020. WHO 2020 guidelines on physical activity and sedentary behaviour. https://pubmed.ncbi.nlm.nih.gov/33239350/
21. Garber et al. 2011. ACSM Position Stand on quantity and quality of exercise. https://pubmed.ncbi.nlm.nih.gov/21694556/
22. Schumann et al. 2022. Compatibility of concurrent aerobic and strength training for hypertrophy, strength and power. https://pubmed.ncbi.nlm.nih.gov/34757594/
23. Wilson et al. 2012. Concurrent training: a meta-analysis examining interference of aerobic and resistance exercise. https://pubmed.ncbi.nlm.nih.gov/22002517/
24. Lundberg, Feuerbacher, Sunkeler, Schumann 2022. Effects of concurrent training on muscle fibre hypertrophy. https://pubmed.ncbi.nlm.nih.gov/35476184/
25. Munoz-Martinez et al. 2017. Circuit resistance training, VO2max and strength: a meta-analysis. https://pubmed.ncbi.nlm.nih.gov/?term=Munoz-Martinez+circuit+training+VO2max+meta-analysis
26. Afonso et al. 2021. Strength training vs stretching for improving range of motion. https://estudogeral.sib.uc.pt/handle/10316/104612
27. Behm et al. 2016. Acute effects of muscle stretching on physical performance, range of motion and injury. https://pubmed.ncbi.nlm.nih.gov/26642915/
28. Lauersen, Bertelsen, Andersen 2014. Effectiveness of exercise interventions to prevent sports injuries. https://pubmed.ncbi.nlm.nih.gov/24100287/
29. Calatayud et al. 2015. Bench press and push-up at comparable levels of muscle activity: similar strength gains. https://pubmed.ncbi.nlm.nih.gov/24983847/
30. Lee and Genovese 1988. Distribution of practice in motor skill acquisition. https://pubmed.ncbi.nlm.nih.gov/?term=Lee+Genovese+1988+distribution+of+practice
31. Iversen, Norum, Schoenfeld, Fimland 2021. No time to lift? Time-efficient resistance training. https://pmc.ncbi.nlm.nih.gov/articles/PMC8449772
32. Momma et al. 2022. Muscle-strengthening activities and risk of mortality and non-communicable diseases. https://pubmed.ncbi.nlm.nih.gov/35228201/
33. Roberts, Nuckols, Krieger 2020. Sex differences in resistance training: a meta-analysis. https://pubmed.ncbi.nlm.nih.gov/32218059/
34. Refalo et al. 2025. Sex differences in absolute and relative changes in muscle size. https://peerj.com/articles/19042
35. Miller et al. 1993. Gender differences in strength and muscle fibre characteristics. https://pubmed.ncbi.nlm.nih.gov/8477683/
36. Staron et al. 2000. Fibre type composition of the vastus lateralis in young men and women (with a 110-study meta-analysis: https://searchworks.jioinstitute.edu.in/articles/cmedm__37424380). https://pubmed.ncbi.nlm.nih.gov/10769046/
37. Hunter 2014. Sex differences in human fatigability. https://pmc.ncbi.nlm.nih.gov/articles/PMC4600659
38. Nuzzo et al. 2024. Maximal number of repetitions at percentages of 1RM. https://pmc.ncbi.nlm.nih.gov/articles/PMC10933212
39. Davies et al. 2018. Sex differences in recovery after resistance exercise in trained lifters. https://pmc.ncbi.nlm.nih.gov/articles/PMC6206044
40. PeerJ 2026. Sex differences in between-set and between-session recovery in trained bench pressers. https://peerj.com/articles/20542
41. Montalvo et al. 2019. "What's my risk of sustaining an ACL injury while playing sports?" Br J Sports Med. https://pubmed.ncbi.nlm.nih.gov/29514822/
42. Montalvo et al. 2019. ACL injury risk by sex and sport type. J Athl Train. https://pmc.ncbi.nlm.nih.gov/articles/PMC6602364
43. Webster and Hewett 2018. Meta-analysis of neuromuscular training programs for ACL injury prevention. https://pubmed.ncbi.nlm.nih.gov/30001501/
44. McNulty et al. 2020. Effects of menstrual cycle phase on exercise performance in eumenorrheic women. https://link.springer.com/content/pdf/10.1007/s40279-020-01319-3.pdf
45. Colenso-Semple et al. 2023. Current evidence shows no influence of women's menstrual cycle phase on acute strength or hypertrophy. https://pmc.ncbi.nlm.nih.gov/articles/PMC10076834
46. Elliott-Sale et al. 2020. Effects of oral contraceptives on exercise performance in women. https://nrl.northumbria.ac.uk/id/eprint/43772
47. ACOG 2020. Committee Opinion 804: Physical activity and exercise during pregnancy and the postpartum period. https://pubmed.ncbi.nlm.nih.gov/33481513/
48. Woodley et al. 2020. Pelvic floor muscle training for preventing and treating urinary and faecal incontinence in antenatal and postnatal women. https://www.cochrane.org/evidence/CD007471
49. Greendale et al. 2012. Bone mineral density loss in relation to the final menstrual period (SWAN). https://pubmed.ncbi.nlm.nih.gov/21976317/
50. Watson et al. 2018. High-intensity resistance and impact training improves bone in postmenopausal women with low bone mass (LIFTMOR); safety follow-up https://pubmed.ncbi.nlm.nih.gov/30612163/. https://pubmed.ncbi.nlm.nih.gov/28975661/
51. Mountjoy et al. 2023. IOC consensus statement on Relative Energy Deficiency in Sport (REDs). https://pubmed.ncbi.nlm.nih.gov/37752011/
52. Feldman et al. 2002. Age trends in serum testosterone in men (Massachusetts Male Aging Study). https://pubmed.ncbi.nlm.nih.gov/11836290/
53. West and Phillips 2012. Associations of exercise-induced hormone profiles with gains in strength and hypertrophy. https://pubmed.ncbi.nlm.nih.gov/22105707/
54. Morton et al. 2018. Muscle androgen receptor content but not systemic hormones is associated with resistance training gains. https://pubmed.ncbi.nlm.nih.gov/29698113/
55. Molanorouzi, Khoo, Morris 2015. Motives for adult participation in physical activity by type of activity, age and gender. https://bmcpublichealth.biomedcentral.com/articles/10.1186/s12889-015-1429-7
56. CDC 2022. QuickStats: adults meeting the muscle-strengthening guideline, by sex and age (NHIS 2020). https://www.cdc.gov/mmwr/volumes/71/wr/mm7118a6.htm
57. Penn State (Wilson, Bopp et al.) 2020. Researchers study strength training gender gap and possible solutions. https://www.psu.edu/news/research/story/researchers-study-strength-training-gender-gap-possible-solutions
58. University of Winchester 2023 (via British Sociological Association). Women put off using the weights sections of gyms. https://es.britsoc.co.uk/women-put-off-using-the-weights-sections-of-gyms-by-intimidatory-atmosphere-among-men-says-research/
59. ACSM blog 2022. What makes an exercise program stick? The STRRIDE randomized trials. https://www.acsm.org/blog-detail/acsm-blog/2022/04/19/what-makes-an-exercise-program-stick-the-strride-randomized-trials
60. YouGov. Why do consumers turn their backs on gym memberships? https://business.yougov.com/content/49804-us-why-do-consumers-turn-their-backs-on-gym-memberships
61. Ramirez-Campillo et al. 2022. Effects of localised muscle training on localised fat loss (spot reduction). https://doi.org/10.5114/HM.2022.110373
62. Vispute et al. 2011. The effect of abdominal exercise on abdominal fat. https://pubmed.ncbi.nlm.nih.gov/21804427/
63. Donnelly et al. 2009. ACSM Position Stand: physical activity for weight loss and prevention of weight regain. https://pubmed.ncbi.nlm.nih.gov/19127177/
64. Willis et al. 2012. Effects of aerobic and/or resistance training on body mass and fat mass (STRRIDE AT/RT). https://pubmed.ncbi.nlm.nih.gov/23019316/
65. Morton et al. 2018. Protein supplementation and resistance training-induced gains in muscle mass and strength. https://pubmed.ncbi.nlm.nih.gov/28698222/
66. Murphy and Koehler 2022. Energy deficiency impairs resistance training gains in lean mass but not strength. https://pubmed.ncbi.nlm.nih.gov/34623696/
67. Currier et al. 2023. Resistance training prescription for muscle strength and hypertrophy: a network meta-analysis. https://pubmed.ncbi.nlm.nih.gov/37414459/
68. Suchomel, Nimphius, Stone 2016. The importance of muscular strength in athletic performance. https://pubmed.ncbi.nlm.nih.gov/26838985/
69. Plotkin et al. 2023. Hip thrust and back squat training elicit similar gluteus muscle hypertrophy. https://pubmed.ncbi.nlm.nih.gov/37877099/
70. Gentil et al. 2013. Effect of adding single-joint exercises to a multi-joint program in untrained men. https://pubmed.ncbi.nlm.nih.gov/23537028/
71. Fragala et al. 2019. NSCA position statement: resistance training for older adults. https://pubmed.ncbi.nlm.nih.gov/31343601/
72. Gordon et al. 2018. Resistance exercise training and depressive symptoms. https://pubmed.ncbi.nlm.nih.gov/29800984/
73. Gordon et al. 2017. Resistance exercise training and anxiety. https://pubmed.ncbi.nlm.nih.gov/28819746/
74. Noetel et al. 2024. Effect of exercise for depression: systematic review and network meta-analysis. https://www.bmj.com/content/384/bmj-2023-075847
75. Rhea et al. 2003. Single vs multiple sets for strength: a quantitative analysis. https://pubmed.ncbi.nlm.nih.gov/14971985/
76. Krieger 2010. Single vs multiple sets of resistance exercise for muscle hypertrophy. https://pubmed.ncbi.nlm.nih.gov/20300012/
77. Bosquet et al. 2013. Effect of training cessation on muscular performance (summary). https://www.strongerbyscience.com/detraining/
78. Halonen et al. 2024. Does taking a break matter? Interrupted vs continuous resistance training. https://pubmed.ncbi.nlm.nih.gov/39364857/
79. Grgic et al. 2022. Use it or lose it? Detraining and muscle size in older adults. https://pubmed.ncbi.nlm.nih.gov/36360927/
80. Sherrington et al. 2019. Exercise for preventing falls in older people living in the community. https://www.cochrane.org/news/new-cochrane-review-assesses-benefits-and-harms-exercise-preventing-falls-older-people-living
81. Morrison et al. 2023. Power training vs traditional resistance training for physical function in older adults. https://pubmed.ncbi.nlm.nih.gov/37328359/
82. Klempel et al. 2021. Chair-based exercise in older adults: systematic review and meta-analysis. https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7920319/
83. Smith et al. 2017. Should exercises be painful in the management of chronic musculoskeletal pain? https://eprints.nottingham.ac.uk/41764
84. Silbernagel et al. 2007. Continued sports activity using a pain-monitoring model in Achilles tendinopathy. https://physicaltherapyfirst.com/blog/continued-sports-activity-using-a-pain-monitoring-model-during-rehabilitation-in-patients-with-achilles-tendinopathy/
85. Teixeira et al. 2012. Exercise, physical activity and self-determination theory: a systematic review. https://ijbnpa.biomedcentral.com/track/pdf/10.1186/1479-5868-9-78
86. Rhodes, Fiala, Conner 2009. Affective judgments and physical activity in adults: a meta-analysis. https://pubmed.ncbi.nlm.nih.gov/20082164/
87. Lally et al. 2010. How are habits formed: modelling habit formation in the real world. https://www.ucl.ac.uk/news/2009/aug/how-long-does-it-take-form-habit
88. Androulakis-Korakakis et al. 2021. Minimum effective training dose for 1RM strength in powerlifters. https://www.frontiersin.org/journals/sports-and-active-living/articles/10.3389/fspor.2021.713655/full
89. Schoenfeld et al. 2021. Loading recommendations for muscle strength, hypertrophy and local endurance. https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7927075/
90. Plotkin et al. 2022. Progressive overload without progressing load? Adding reps vs adding load. https://peerj.com/articles/14142
91. Halperin et al. 2022. Accuracy in predicting repetitions to task failure in resistance exercise. https://sportrxiv.org/index.php/server/preprint/view/67
92. Moesgaard et al. 2022. Effects of periodisation on strength and muscle hypertrophy in volume-equated programs. https://pubmed.ncbi.nlm.nih.gov/35044672/
93. Coleman et al. 2024. Gaining more from doing less? Effects of a one-week deload period. https://peerj.com/articles/16777
94. Bell et al. 2023. Deloading practices in strength and physique sports: a Delphi consensus. https://pmc.ncbi.nlm.nih.gov/articles/PMC10511399
95. Nunes et al. 2021. Effect of resistance exercise order on muscle strength and hypertrophy. https://pubmed.ncbi.nlm.nih.gov/32077380/
96. Ribeiro et al. 2021. Warm-up and resistance training performance: a systematic review. https://revistas.rcaap.pt/motricidade/article/view/21143
