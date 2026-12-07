# 77.70 Floor progression changes, adaptive bots, and the 8 s vs 45 s growth A/B

Branch `floors-b34-dodge-v1`. Live Sproutling growth stays at 8 s. All numbers are test values in data.

## What changed (each behind a data switch, so the sims can run old and new rules on the same seeds)

### 1. Upkeep per floor (`upkeep.per_floor`, `quiet_mult` 0.5)
- Each floor prices its own awake, grown plants: the n-th plant on that floor costs n, times Lean Roots, rounded up per plant.
- The current floor and the newest held garden pay their full local bill.
- An older quiet garden pays half of its own total, rounded up once per garden. The leftover 1s go to its oldest plants.
- Payment and dormancy still go oldest plant first, across all floors. So when Morsels run short, the newest plant (usually on the current floor) is the first to fall asleep.
- Example: 3 plants on B1F (quiet), 3 on B2F (live garden) and 1 on B3F used to cost 1 + 2 + … + 7 = 28 per 30 s. Now it costs 3 + 6 + 1 = 10.

### 2. Starter seed (`starter_seed`)
- One free Common Sprout on first entry to B2F, B3F and B4F.
- The dock reads PLANT FREE.
- Normal placement and slot rules apply; a full floor keeps the seed for later.
- It pays upkeep from maturity like any Sprout.
- Its planting-cost basis is 0, so composting it before any upkeep is paid returns 0.
- Floors are created once, so a revisit grants nothing.

### 3. Named stability failures
- The 40 s check and its pass rules are unchanged.
- A failure now says which plant died, for example "Fern Sprout the Common sprout died." A plant lost on a held floor reads "… (B1F garden) died."
- An HP failure says "Albi ended at 6/20 HP (needs 10)."
- Inspecting and selecting plants still don't cancel the check.

### 4. B4F Rivet Runners from 120 active seconds
- The Rivet Runner mix row now starts at −0.14 and gains 0.07 per minute, so its weight stays at 0 until minute 2, then ramps as before.
- B3F's mix is unchanged.

### Gardens page in the Field Notebook (third chip, next to Albie and Hive)
- One row per held floor, showing its status: LIVE, QUIET, or CUT once its Heartbud is lost.
- The right page shows the floor's upkeep per 30 s, Heartbud HP, plant count, and Morsels per minute since it was held. Nothing on this page can be bought.

### A/B knob (`growth_stages`, off in live)
- `grow_mult` scales Sproutling growth: 5.625 gives 45 s.
- `young_at` > 0 makes a growing Sproutling fight from that share of its growth at `young_damage_mult` (0.5).
- A Young plant pays no upkeep and produces nothing until it matures.

## Checks
- `progression_checks.gd`: 25/25.
- `progression_ui_checks.gd`: 10/10. Shots are in `progression_captures/`.
- Updated older checks:
  - field / micro: 3 notebook chips.
  - garden_cmd: a starter seed composts for 0.
  - pilot: no double Young halving.
- Regressions all pass except v7_checks 51/52, which fails the same way on the base commit.

## Adaptive bots (`run_bot.gd`, `summarize_runs.py` → `run_summary.json`)
**Setup**
- 12 matched seeds: 11, 22, 33, 44, 55, 66, 101, 202, 303, 404, 505, 606.
- Full runs from B1F to B4F by the real rules, capped at 12 min per floor.
- Two openings:
  - **plant_first:** a Sprout is the first buy on each floor.
  - **damage_first:** Sharpen Bite 3 comes first.
- After the opening, both bots play the same way:
  - keep Sharpen Bite at 2 + floor depth;
  - fill plant slots and replace losses;
  - then buy unit ranks, then other Albi ranks;
  - use Nature Heal under 70% HP;
  - start a check when allowed at ≥ 65% HP, at most every 15 s.
- The bots never evolve plants, because evolution is paid in Sun and Dungeon energy, so every plant is a Common Sprout.

### 77.69 rules vs 77.70 rules (8 s growth)

| | plant_first 77.69 | plant_first 77.70 | damage_first 77.69 | damage_first 77.70 |
|---|---|---|---|---|
| Albi deaths | 5 | 6 | 1 | 3 |
| B1F cleared (median) | 12/12 (95 s) | 12/12 (95 s) | 12/12 (210 s) | 12/12 (210 s) |
| B2F | 10/12 (83 s) | 10/12 (146 s) | 12/12 (68 s) | 12/12 (68 s) |
| B3F | 10/10 (179 s) | 9/10 (119 s) | 11/12 (148 s) | 11/12 (109 s) |
| B4F | 2/10 (100 s) | 3/9 (115 s) | 5/11 (115 s) | 2/11 (87 s) |

**Failure causes**
- Almost all failed checks are a Common Sprout dying on the current floor.
- 8–15 failures per floor in every configuration were a **garden plant dying upstairs**. The current rule counts every plant lost anywhere, which the new failure messages exposed.
- Albi's HP caused 0–4 failures.

**Starter seed**
- It was always planted and always matured (8 s).
- Still alive when the floor's check passed:

| floor | plant_first | damage_first |
|---|---|---|
| B2F | 6 / 10 | 9 / 12 |
| B3F | 3 / 9 | 5 / 11 |
| B4F | 1 / 3 | 0 / 2 |

**Morsels in the first 3 min after arriving**
- Gross income: 36–48 on B1F, 64–80 below.
- Upkeep paid: 8–22 in both rule sets.
- Net (income − all spending): about −2 to −21, because the bots spend everything.
- The bots' held gardens stay thin (their plants keep dying), so per-floor upkeep saved little in these runs. Where gardens are full, it saves a lot: the example above goes from 28 to 10.

**Sluiceback met before any Rivet Runner on B4F**
- 77.69 rules: 9/10 and 9/11.
- 77.70 rules: 9/9 and 11/11.
- A Sluiceback showed up before 120 s in 10–11 of 11 runs either way.

**Fixed teams** (`floor_sim_7770.json`) are unchanged from 77.69 on B2F and B3F. On B4F, deaths are the same (9/9, median 347 s), and Sluicebacks took 12% of plant hits instead of 21%.

### A/B: 8 s vs 45 s to Mature (Young at 27 s, half damage), 77.70 rules otherwise identical

| | plant_first 8 s | plant_first 45 s | damage_first 8 s | damage_first 45 s |
|---|---|---|---|---|
| Albi deaths | 6 | 4 | 3 | 0 |
| B1F cleared (median) | 12/12 (95 s) | 12/12 (94 s) | 12/12 (210 s) | 12/12 (360 s) |
| B2F | 10/12 (146 s) | 9/12 (111 s) | 12/12 (68 s) | 12/12 (115 s) |
| B3F | 9/10 (119 s) | 8/9 (128 s) | 11/12 (109 s) | 11/12 (168 s) |
| B4F | 3/9 | **0/8** | 2/11 | 4/11 |

**Plants lost before maturing** (B1F / B2F / B3F / B4F):

| profile | 8 s | 45 s |
|---|---|---|
| plant_first | 0 / 11 / 11 / 85 | 0 / 73 / 102 / 406 |
| damage_first | 0 / 0 / 20 / 212 | 91 / 2 / 146 / 470 |

**First plant hit something before the first check started**
- 8 s: 0 of the runs below B1F. The bot starts the check the moment a plant is grown, before it has bitten anything. On B1F, plant_first managed it in 11 of 12 runs.
- 45 s: 7 to 11 runs on every floor, because the check can't start before maturity, and a Young plant is already fighting.

**Starter seed lost before maturing at 45 s** (B2F / B3F / B4F):
- plant_first: 1 / 4 / 3.
- damage_first: 0 / 4 / 9.

**Recommendation: keep 8 s for now; don't adopt 45 s yet.**
- Planting earlier does create a real advantage at 45 s: plant_first clears B1F in 94 s against 360 s for damage_first.
- But the plant-first route isn't viable deeper. It cleared 0 of 8 B4F attempts, and pre-maturity losses multiply on B3F and B4F because replacement Sprouts are eaten while they grow.
- Damage-first stays viable at 45 s: no deaths, and 4 of 11 B4F clears.
- That fails the "both routes stay viable" condition.

## What the results point at (not changed in this build)
- **A plant lost on a held floor fails the check on the current floor.** That's 8–15 failures per floor here. Counting only plants on the current floor would match how players read the check.
- **B4F is where everything breaks**: at most 5 of 11 clears in any configuration, and hundreds of Sprout losses. Common Sprouts alone can't hold it. A bot that evolves plants is needed before B4F can be tuned.
- **When Morsels run short**, payment goes oldest first, so the current floor's newest plant falls asleep before an old garden plant does.
