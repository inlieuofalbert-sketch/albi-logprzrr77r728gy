# Progression pilot v1 (build 77.67, branch progression-pilot-v1)

This build is isolated: the pilot is off unless `RT_PILOT=1` or the project setting `albi/progression_pilot` is true.
All numbers live in `data/rt_pilot_v10.json`. They are pilot settings, not locks.
Brief: the Director tabs in the balance sheet (gid 776721).

## What's in it
- **A. Opening and growth**
  - Sharpen Bite and Deep Core keep their live R1–3 breakpoints, then run long curves to rank 100.
  - Sproutling growth: Seed, Sprout at 37.5 s, Young at 90 s (half damage), Mature at 150 s. Upkeep, evolution and production start at maturity.
  - Fast Germination floors at 120 s and is snapshotted at planting.
  - On B1F the enemy cap is 2 until first maturity or 165 active s, then +1 per 30 s. There's no catch-up.
  - Digestion ranks are untouched.
- **B. Dodge and accuracy**
  - Dodge per enemy, from Director: playtest. Hit floor 50%.
  - One roll per bite, strike or shot at release. Shots that miss are physical misses. Crits only roll after a hit, and corpse drag skips the roll.
  - Cheap accuracy: A = 0.8 × (1 − e^(−r/9)).
- **C. Crosspaths**
  - Pilot units:
    - Common Sprout: Briar Scout / Anchor Stem
    - Needle: Deadeye / Pin Cushion
  - These are per unit, in the click pop-up. Cap 8, choose at 9, specialize at 15.
  - Albi: Hunter's Focus / Root Network in the notebook. Cap 12, choose at 13, specialize at 25.
  - Bulk ×1/×5/×10/MAX stops before any confirmation.
  - Ranks are parked on evolution into a form without the path, and come back on return. Graft keeps them. Per-family commitment means no free reroll.

## Checks
- `tools/rt/v10/pilot_checks.gd`: 51/51.
- `pilot_ui_checks.gd`: 19/19.
- Regressions:
  - micro 49/49, field 47/47, variant 76/76, sprout_team 24/24, plant8d 46/46, move_species 9/9, floors 12/12.
  - garden_cmd 23/23. It has an existing timing flake, which also fails 1 in 3 on the base commit.
  - touch 16/22, with the same 6 failures on the base commit (needs touch mode).

## Comparison
- Profiles: no-purchase, mixed, damage-first, accuracy-first.
- Seeds 11/22/33 plus the unseen 101/202/303.
- Runs go from natural descent into 5 min of B2F, using the same bot for both builds.
- Data: `compare_*.json` and `compare_summary.json`.

| Build · profile | B1F clears | median clear | first maturity (med) | plants lost (med) | gross @5 min | net @5 min | rat / roach TTK (med s) | worst miss streak |
|---|---|---|---|---|---|---|---|---|
| Live · no purchase | 0/6 (Albi dies ~164 s) | – | – | 0 | – | – | 1.8 / 1.8 | – |
| Pilot · no purchase | 0/6 (dies ~208 s) | – | – | 0 | – | – | 1.8 / 2.7 | 3 |
| Live · mixed | 6/6 | 94 s | 9 s | 10 | 116 | 5 | 1.8 / 2.27 | – |
| **Pilot · mixed** | 5/6 | 548 s | 472 s | 31.5 | 67 | −1 | 0.9 / 1.21 | 4 |
| Live · damage-first | 6/6 | 268 s | 223 s | 8 | 100 | 2 | 0.82 / 4.4 | – |
| **Pilot · damage-first** | 0/6 | – | never | 24.5 | 75 | 3 | 0.82 / 0.82 | 4 |
| **Pilot · accuracy-first** | 0/6 (3 deaths) | – | never | 10.5 | 64 | 2 | 1.8 / 1.8 | 2 |
| *Diag: seeds untargetable until Young* · mixed | 6/6 | 419 s | 349 s | 9 | 71 | 2 | 1.02 / 1.65 | 3 |
| *Diag: 90 s growth* · mixed | 6/6 | 141 s | 91 s | 13 | 90 | 0 | 1.55 / 1.33 | 4 |

- **B2F income** (Morsels/min, cleared runs): live 33.5–36, pilot 35.4, shelter 38.8, grow90 33.0.
- **First fork:**
  - pilot mixed 1/6, at 897 s;
  - accuracy-first 3/6, median 426 s;
  - no specializations anywhere within B1F + 5 min of B2F.
- **Dodge rate:** 6–15% of rolls, depending on mix. Measured miss streaks never went past 4.

### Equal spend (`equal_spend.json`)
- **Needle, Pin Cushion vs Deadeye (time to kill, s):**
  - R10: rat 2.37 vs 3.65, roach 3.01 vs 3.95.
  - R15 (spec): roach 2.78 vs **2.66**; 35% fixture 3.62 vs **2.85** (worst streak 9 vs 4).
  - R25: roach **1.63** vs 2.69.
- **Albi at 57 Morsels, Sharpen Bite vs Hunter's Focus:** rat 0.06 vs 1.84, roach 0.25 vs 2.09.

## Worked
- **Anchored opening:** R1–3 behave like live, and the rank-100 fixture holds (Sharpen Bite costs 17,388 Morsels in total, bite 9.4).
- **Opening cap:** it releases at exactly 165 s, or at first maturity, then ramps with no burst. Pilot no-purchase Albi lives about 45 s longer.
- **Roll mechanics:** exactly one roll per attack (counted). Fizzled shots don't double-roll, crits only after hits, and the floor holds.
- **Crosspath UX:**
  - The arm-then-confirm flow works, with locked reasons and parked counts.
  - Bulk stops before any confirmation.
  - Saves round-trip, and two sprouts can diverge.
- **Migration dry run:** non-destructive and idempotent. Old saves still load live. See the flags below.

## Needs tuning (and why)
1. **150 s growth + roach plant-targeting = dead seeds.**
   - In the pilot, mixed lost a median 31.5 plants, and almost all died before reaching grow 1. Once the cap releases at 165 s, roaches eat what's growing.
   - Damage-first plants around 280 s and never gets one to maturity, so it can't start the stability check (that needs a grown plant). The result is 0/6 clears.
   - Both diagnostics fix clear rate, but in different ways:
     - shelter until Young keeps the long timer (419 s clear, losses back to 9);
     - 90 s growth makes clears nearly live-fast again (141 s).
   - Pick one, or a middle ground (e.g. seeds untargetable until Sprout, Mature at 120 s). Neither is built as a rule.
2. **Clear pacing.**
   - Live B1F clears in 1.5–4.5 min, well short of the 7–10 min layer target.
   - The pilot's 548 s median is in range but very spread (197–753 s), and it got there by losing plants, not through pressure the player can read.
3. **Hunter's Focus vs anchors.**
   - At equal spend, raw bite damage wins on every target, Evasive roach included, because B1F mobs die in 1–2 bites.
   - Accuracy only matters once damage stops one-shotting. Price it so it's the better buy after Sharpen Bite's milestone ranks, or show its value as streak protection.
4. **Deadeye at R25.**
   - It only wins at its R15 specialization against Evasive targets.
   - By R25, Pin Cushion's damage and fire rate cross kill thresholds and beat it even on roaches. Deadeye's R25 bonus needs to grow, or Pin Cushion's damage curve needs to flatten.
5. **Forks arrive late.**
   - First unit fork comes at 7–15 min, and there are no specializations at all on B1F.
   - The rank-9 and rank-15 gates are fine. The Cheap curve plus pilot income (about 67 Morsels by minute 5) puts them past the floor. Consider choosing at 5 and specializing at 10 for the pilot pair, or a cheaper path curve.
6. **Albi's macro fork is effectively unreachable early.** Rank 13 on two Cheap tracks is about 70+ Morsels each, which competes with plants.

## Migration flags needing your approval
- **Fast Germination:** live rank 2 (6 s timer) has no matching pilot effect. The proposal maps it to rank 2 by spend, not by effect.
- **Form-wide credit:** a 16-Morsel credit for legacy form-wide upgrades.
- **Rows converted to path ranks:**
  - Sprout rows become Briar Scout R3, with a 22-Morsel credit.
  - Needle rows become Pin Cushion R2, with a 12-Morsel credit.
  - No branch is auto-selected.
- **Seeds already planted on the live 6 s timer** keep that timer.
- **Status:** the migration is **not enabled**. It ran twice on light and heavy fixtures, with a backup kept.

## Branches waiting on missing mechanics
See `CREATIVE_DIRECTOR_PROMPT_pilot_branches.md`.
