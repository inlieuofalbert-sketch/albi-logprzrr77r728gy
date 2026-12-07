# 77.69 Live dodge and accuracy, B3F / B4F, walk sync

Branch `floors-b34-dodge-v1`, built on `vine-pixel-v1` (77.68). The pilot is off by default, and this build is the live game. All numbers are test values in data.

## Dodge (live) and its floor effects
- **Where it lives:** `rt_balance_v7.json` → `dodge`.
- **One roll per attack:** every eligible attack rolls exactly once at release: Albi's bite, a plant's melee hit, a Needle shot and committed strikes.
  - Hit chance = max(50%, 1 − dodge × (1 − accuracy)).
  - A miss deals no damage, skips crits and on-hit effects, and floats "Dodged".
  - Corpse drags and Heartbud are never rolled.
- **Base dodge:**

| mob | dodge |
|---|---|
| rat | 5% |
| roach | 20% (Evasive) |
| drain rat | 12% |
| drain beetle | 3% |
| soot rat | 12% |
| root roach | 28% (Evasive) |
| sluiceback | 3% |
| rivet runner | 30% (Evasive) |

- **Floor effects:**
  - **B1F grate light:** a mob standing in a lit patch dodges half as often.
  - **B2F dim vault:** +2%.
  - **B3F root-choked dark:** +5%.
  - **B4F foundry haze:** +3%.
  - Dodge is capped at 60% before accuracy.
- **Evasive** is a label only: no live rule reads it yet.

## Accuracy upgrades (Field Notebook)
- Each removes a share of dodge: 0.8 × (1 − e^(−rank/9)), so rank 10 removes 54%.
- **Keen Eye** (Albi only, Hunt page): 10 ranks, Cheap curve, 57 Morsels in all.
- **Steady Aim** (every plant, Hive page): 10 ranks, Standard curve, 79 Morsels in all.
- The notebook shows each track's effect on a roach, e.g. "23% · roach hit 85%".
- Icons are placeholders reused from existing upgrades (`scent_study`, `seed_study`).

## B3F Rootchoked Culvert and B4F Sluice Foundry
This is ChatGPT's design, with option A: the slip-past mobs have 3 HP so Thornjaw passes over them.

| mob | HP | speed | dmg | cd | goes for | Morsels | stand-in look |
|---|---|---|---|---|---|---|---|
| Soot Rat | 6 | 76 | 2 | 1.2 | Albi | 4 | rat pack, soot grey |
| Root Roach | 3 | 54 | 2 | 1.7 | plants | 3 | roach pack, olive brown |
| Sluiceback | 16 | 36 | 3 | 1.8 | Albi | 7 | roach pack, slate, 1.42 × 1.55 |
| Rivet Runner | 3 | 82 | 1 | 0.9 | plants | 3 | roach pack, rust orange, slim |

Kind ids are `soot_rat`, `root_roach`, `sluice_beetle` and `rivet_roach`. The names keep the existing rat / roach mapping for entrances, feeding and close-ups. Stand-in looks are in `anim_v7.json` → `vermin_standins`.

**Arrivals.** Mix rows ramp per active minute and stop at a limit (new optional 4th value).

| floor | mix at minute 0 | mix by minute 5+ | interval | cap |
|---|---|---|---|---|
| B3F | 55 / 25 / 20 / 0 (drain rat, drain beetle, Soot Rat, Root Roach) | 20 / 20 / 30 / 30 | 6.0 → 3.4 s | 3 → 5 |
| B4F | 45 / 35 / 20 / 0 (drain beetle, Soot Rat, Sluiceback, Rivet Runner) | 15 / 20 / 30 / 35 | 6.0 → 3.6 s | 3 → 5 |

**Descent.**
- B1F → B2F → B3F → B4F, each by the hands-off stability check, then descend.
- The floor you leave becomes a held garden with its own Heartbud.
- Only the newest held floor keeps getting (reduced) arrivals (`gardens.max_live` = 1). Older held floors go quiet, but their plants keep working and keep costing upkeep.
- B4F is the deepest floor. Its layers are a recolour of B2F (`tools/art/recolor_floor.py`, recipe `foundry`: charcoal stone, oxidized orange rust, dead rust-brown ivy) until it gets its own pack.
- Shift+4 opens B4F with the debug selector.
- The garden view still shows only B1F.

## Walk animation sync
- **The problem:** walk cycles were time-driven, so a mob's feet skated whenever its speed didn't match the art.
- **Rat:** measured on its E row, the planted foot moves back about 2.2 native px per frame, which matches about 35 px/s. A hunting rat moves 15.5 px/s, so its feet slid backward the whole time.
- **The fix:** walk frames now advance by on-screen distance covered over the pack's stride (`anim_v7.json` → `walk_sync`). The stride is rat 17.6 px and roach 5.0 px, scaled by each look's length stretch. This holds for every speed: wander, entrance step, variants, and the B3F/B4F mobs.
- **Effect on cadence:**
  - A hunting rat now walks a 1.1 s cycle, where it used to take 0.52 s.
  - The roach keeps its authored 0.40 s.
  - The Sluiceback plods (0.79 s) and the Rivet Runner skitters (0.26 s).
- **Facing:** the drawn facing row is within one row of the actual movement on 100% of moving frames, for all 8 kinds.

## Checks
- `tools/rt/v11/floors_dodge_checks.gd`: 29/29.
- `floors_ui_checks.gd`: 7/7, with shots in `floor_captures/`.
- `walk_sync_checks.gd`: 16/16.
- Regressions:
  - variant 76, vermin size 18, cue 48, vine 15, field 47, micro 49, sprout team 24, plant8d 46, garden cmd 23, move species 9, floors 12, v6a 25, pilot 51, pilot UI 19.
  - v7_checks is 51/52, with the same over-plant / dormancy failure on the base commit.

## Colony sim (`floor_sim.gd`, `floor_sim.json` / `floor_sim_replant.json`)
**Setup.**
- Three carried colonies, from ChatGPT's playtest plan:
  - A: Hookrib + Needle, with Steady Aim 6 and Keen Eye 3.
  - B: Padwall + 2 Needles, with Sharpen Bite 4.
  - C: Thornjaw + Wide Maw + Sprout.
- Shared ranks: Sharpen Bite 3, Deep Core 3, Thicken Rind 1, 2 vines.
- 10 active minutes per run, on seeds 11 / 22 / 33.
- The only play is Nature Heal under 60% HP and an automatic stability attempt each minute from minute 4. The replant variant also replants Sprouts up to 3.
- B2F is the baseline.

**Results.**
- **No colony passes the stability check on any floor without growing, B2F included (1 pass in 9).**
  - Every carried plant is lost within about 1–2 min.
  - The zero-plants-lost rule is the wall: absolute difficulty depends on the player growing the colony, which this fixture doesn't do.
- **B3F is about as hard as B2F.**
  - The Hookrib colony never died (0/3); the others died at 7–8 min.
  - Split pressure shows: Soot Rats deal 47–57% of the hits on Albi.
  - Root Roaches barely reach a carried colony (2–8% of plant hits), but they deal 23–25% once fresh Sprouts are planted.
- **B4F is clearly harder.**
  - The static colonies all died at 4.5–6.5 min; with replants, 5 of 9 died.
  - The Sluiceback is the top threat to Albi (33–69% of his hits).
  - Rivet Runners deal 25–31% of the plant hits when Sprouts are around.
- **Colony differences are small.**
  - Hookrib is best on B3F.
  - Thornjaw did not cut Sluiceback leaks to Albi (43% vs 33–39%). Thornjaw only bites heavies that come into its reach, and Sluicebacks walk past it to Albi.
- **Dodge:** 7–17% of rolls missed, and the worst miss streak was 6.
