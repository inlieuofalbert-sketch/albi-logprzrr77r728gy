# Albi Must Eat: redesign v2 (continuous encounters)

Branch `redesign-continuous-v1`. The catalog sections it implements: 77.31 (continuous encounters, which supersede the wave instructions), 77.29 (evolution energy, vines, Heartbud, water), 77.30 (aggro and capacity), 77.14–77.17 (floor progression), and 77.21–77.28 (approved assets).

Earlier builds and branches are untouched: `main`, `feed-runtime-v2`, `sunlight-specialist-test`, `integration-assets-v1`, `integration-sprout-combat-v1`, and every `builds\albi_integration_*` folder. Game 0 is a separate project and was not touched.

## What runs

| Piece | File |
|---|---|
| Rules (headless) | `scripts/rt/v2/rt_sim2.gd`. `RtSim2` extends `RtSim`, so the existing view, the feed runtime and the HUD keep working on top of it. |
| Numbers | `data/rt_balance_v2.json`. All values are provisional test values, and the file says so. It has no `waves`, `trial`, `garden` or `inherited_seed` sections, so any leftover wave code path would crash rather than run silently. |
| Game scene | `scenes/rt/v2/RedesignGame_v2.tscn`, using `scripts/rt/v2/redesign_game.gd` (which extends the integration game). |
| HUD | `scripts/rt/v2/redesign_hud.gd` (which extends `BotanicalHud`). |
| Vines | `scripts/rt/v2/vine_net.gd` |
| Checks | `tools/rt/v2/v2_checks.gd`. Result in `docs/rt/v2/v2_checks_result.txt`. |
| Recording / stills | `tools/rt/v2/record_v2.gd`. Log in `record_v2_log.txt`, stills in `captures/`. |

Test save and test hive: the Windows build uses its own user folder, `%APPDATA%\AlbiMustEat_Redesign_v2\`. Inside it are `rt_v2_test\run_save.txt` (F8 / F9) and `rt_v2_test\hive.json` (written when the Mage replants; F10 deletes it).

## Rules, as built

**Continuous encounters.** Vermin arrive one at a time from off-screen, while others are still alive, up to an active-enemy cap. Arrival interval, cap and enemy mix are set per floor and ease up with *active* time on that floor. There are no wave numbers, countdowns, payouts, unlocks or clear-all gates. B1F opens with one readable rat at 2.5 s, and the next arrival waits for that meal (or 16 s). B2F has an 8 s settling window, then pairs that come from opposite sides.

**Food** comes only from prey. It plants things and buys immediate upgrades (bite, rind, aggro).

**The common sprout is a real unit.** It is a sleeping seedling, then wakes after 8 s, then fights with weak melee (0.6 dmg against Albi's 1.0). It has its own `plant_bite`, `hit_plant` and `plant_dead` events, and those drive the approved sprout combat clips. A grown sprout picks one first branch:
- Cactus Tank: combat; taunts.
- Suncabbage: needs a lit patch.
- Mana Wick: needs a deposit.
- Dew Cup: needs the pipe or the puddle; unlocks after the first Suncabbage.
- Needle Cactus: ranged; earned after the first Tank.

The Tank evolves again, and its energy mix decides the form:
- ≥75 % sunlight gives a Padwall (hits 3).
- 26–74 % gives a Hookrib (pins one, screens one).
- ≤25 % gives a Thornjaw (one heavy hit; small pests slip past).

**Evolution energy.**
- *Sunlight.* Only B1F's two grate patches are lit, and Albi's seam stays shaded. A sprout in a lit patch absorbs its own light, so the first Suncabbage needs nothing banked. A grown Suncabbage banks 0.25/s, but only while it is lit, linked to the heart, and its floor is supplied.
- *Dungeon energy.* A Mana Wick on the B2F deposit banks it. It can pay for a whole evolution on its own.
- Darkness or a cut link never touches Albi.

**Water** has one budget, shared by the B1F pipe and puddle:
- A drop caught by a pipe Dew Cup enters the plant once.
- An uncaught drop refills the puddle.
- A puddle Dew Cup scoops from it.

Water's provisional job is to tend the colony: 2 water heals every plant on the floor by 6.

**Capacity.** Each floor holds 3 plants. A graft (both ends) counts as one plant. A Nursery Bulb uses no slot, can be planted at the cap, and adds 2 slots when mature (3→5). If the bulb is lost, the existing plants stay but planting is blocked until there is room.

**Aggro.** Each enemy picks a target by distance minus a bonus:
- Albi on the expedition floor, or the Heartbud on its garden floor, gets a heart bonus per prey kind, plus 140 per aggro level.
- Plants get a plant bonus per kind, plus 320 for a grown Tank.

Enemies re-pick on arrival, every 1.5 s while walking, and after each bite. The aggro upgrade is one shared level for Albi and every Heartbud. Any enemy that chooses a plant shows a red tether and a "!".

**Stability → descent.** The hands-off check unlocks after 2 meals and 1 grown plant. Counting starts at first contact. It lasts 40 s, Albi must stay at ≥50 % HP, and no plant may be lost. Any command voids the attempt. Albi may take hits and enemies may still be alive. When you descend, a 10 HP Heartbud opens at Albi's seam and B1F keeps its plants and vines. The garden keeps running every tick, at the pressure it was held at, with 2.2× arrival spacing and half the cap.

**Heartbud loss.** That floor's sunlight and digestion stop paying, and its vines show the break. The expedition continues and banked energy stays.

**Full wipe (Albi falls).** The Mage replants. These persist in `hive.json`: bite, rind and aggro levels; banked sunlight, dungeon energy and water. Food, plants, grafts and floors reset. The v1 cuttings, golden knots and preserved seeds are not part of v2.

**Save / load.** F8 saves the full state, including the RNG state, and F9 restores it. Time away earns nothing.

## Controls

| Key | Action |
|---|---|
| 1 / 2 | Sprout / Nursery Bulb, then left-click on lit creep (the ghost says "sunlit", "deposit" or "near water") |
| 3 / 4 / 5 | Sharpen bite / Thicken rind / Heart aggro |
| 6–9 | The floor actions that are currently shown: Stability check, Descend, View B1F garden / Back, Water colony |
| Left-click plant | Select it. The inspector lists its branches or Tank evolutions with real costs and why each is locked; click one to evolve. |
| G | Graft the selected plant (then click the new spot) |
| Right-click / Esc | Cancel |
| Space / S / Tab | Pause / speed x1–x2 / hide inspector |
| F8 / F9 / F10 | Save test save / load it / reset the test hive |

## Art status

| Item | Status |
|---|---|
| Albi feed layer (rat and roach enter the mouth, stay visible through frame 54, vanish on 55), B1F v6, B2F plates, Palette C, botanical HUD, Jersey 15 | Approved, unchanged |
| Common sprout seedling stages, wake, combat set (idle / attack v1 / hurt / death) | Review candidates (77.25 / 77.28) |
| Suncabbage idle, absorb (plays on each real sunlight transfer), hurt, death | Reference approved; the animations are review candidates |
| Tank forms, Needle, Dew Cup, Mana Wick, Nursery Bulb | **Labelled stand-ins**: sprout clips tinted and scaled, with procedural marks, captioned "(stand-in)" |
| Heartbud | **Procedural stand-in**: a 32 px pixel flower with a heart centre, captioned |
| Supply vines, pipe drip, puddle level, deposit glow, threat tether | Procedural placeholders on the native grid |

## Values that need playtesting

- Arrival curves: B1F interval 7→2.8 s and cap 2→6; B2F interval 6.5→2.4 s and cap 2→7, with a 0.4 chance of pairs.
- Garden pressure multipliers: 2.2× spacing, 0.5× cap.
- Heartbud at 10 HP. In the recorded run it went 10→7 in about 30 s.
- Sprout: 8 HP, 0.6 dmg, reach 95.
- Tank: 22 HP, taunt 320.
- Branch costs: 4 / 6 / 3 / 6 / 6. Tank evolution: 10.
- Sun rate 0.25/s, mana rate 0.2/s.
- Self-charge rates: 0.3/s sunlight and 0.2/s dungeon energy.
- Water: drip every 2.5 s, puddle cap 12; heal 2 water → 6 HP.
- Stability: 40 s, ≥50 % HP, 0 plants lost.
- Bulb 3→5.
- Aggro: 140 per level.

The first recorded run lost the lone lit seedling once and needed a Tank guard on the Suncabbage, so B1F with only 3 slots is tight.
