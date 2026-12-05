# Albi Must Eat: upgrade grid v3 (catalog 77.34)

- **Branch:** `upgrade-grid-v1`, built from the 77.33 baseline `redesign-continuous-v1` @ `3bccee2`. Continuous encounters, floors, Heartbud and the Mage replant carry over unchanged.
- **Windows build:** `D:\MagicalGardener\builds\albi_upgrade_grid_v3_windows\Play_UpgradeGrid_v3.bat`.
- **Test save:** `%APPDATA%\AlbiMustEat_UpgradeGrid_v3\rt_v3_test\`.

## What runs

| Piece | File |
|---|---|
| Rules | `scripts/rt/v3/rt_sim3.gd` (RtSim3 extends RtSim2) |
| Balance | `data/rt_balance_v3.json` (feed phases, interim Mage) |
| Live ranks, costs and effects | `data/rt_upgrades_v1.json` |
| Grid layout | `ui/upgrade_grid/grid_data.json` (approved pack, unchanged) |
| Grid panel | `scripts/rt/v3/upgrade_grid_panel.gd`, mounted on the right of the botanical HUD; Albi stays visible on the left |
| HUD | `scripts/rt/v3/redesign_hud3.gd` |
| Game | `scripts/rt/v3/redesign_game3.gd`, scene `scenes/rt/v3/RedesignGame_v3.tscn` |
| Feed bridge | `scripts/rt/v3/feed_v3_bridge.gd` |
| Pack assets | `ui/upgrade_grid/`: 47 icons, atlas plus `atlas_regions.json`, 11 frames with 4 px nine-slice, nearest filtering. Zips and the approved mockup are in `docs/art/reference/ui` and `docs/art/reference/chew`. |

## Grid behaviour

- **Opening:** U or the UPGRADES cell opens the grid; U or Esc closes it. Combat keeps running and the game does not pause.
- **Tabs:** Hunt, Hold and Grow. Switching is free.
- **Tiles:** each shows its icon, name, Morsel cost or rank, and a state: normal, selected, owned, locked, unaffordable or "SOON".
- **Selecting a tile** only inspects it. The card shows rank x/y, the current → next effect, and why the tile can't be bought.
- **Buy** spends once. It is disabled for locked, unaffordable, maxed and not-yet-built tiles, and the simulation refuses those too.
- **Specialist gates read live unlocks:**
  - Sap Channels needs a Suncabbage.
  - Cupped Leaves needs a Dew Cup.
  - Quick Nursery needs a planted Nursery Bulb.
- **Morsels** are the existing prey income, relabelled.
- **v2 cells:** Bite, Rind and Aggro left the action strip. They are now Sharpen Bite, Deep Core and Heart Scent in the grid. The strip is SPROUT, BULB, UPGRADES (U) and NATURE HEAL (H).

## Tiles with real gameplay (21)

**Hunt**

| Tile | Effect per rank | Max ranks |
|---|---|---|
| Long Vine | corpse-grab reach 120 → +60 (bite reach unchanged) | 3 |
| Quick Chew | chew 2 cycles → 1 (64 → 32 ticks) | 1 |
| Quick Pull | pull 65 ticks × 0.75 | 2 |
| Sharpen Bite | +1 damage | 5 |
| Quick Jaws | bite cooldown −12 % | 3 |
| Serrated Teeth | crit chance +10 % | 3 |
| Crushing Bite | crit ×2 → +0.5 | 2 |

**Hold**

| Tile | Effect per rank | Max ranks |
|---|---|---|
| Thicken Rind | hits of 2 or less lose 0.25, minimum 0.5 | 3 |
| Heart Scent | shared Albi/Heartbud aggro level | 4 |
| Seal Wounds | +0.15 HP/s regeneration | 3 |
| Deep Core | +8 max HP | 4 |
| Bristle Rind | biting pest takes 0.5 | 3 |
| Tough Petals | Heartbud's first hit after 5 s of quiet −50 % | 2 |

**Grow**

| Tile | Effect per rank | Max ranks |
|---|---|---|
| Fast Germination | seedling grow −15 % | 3 |
| Spore Attractor | arrival interval × 0.85, cap unchanged | 3 |
| Root Reach | creep +15 % | 3 |
| Feeder Roots | passive digest yield +25 % | 3 |
| Deep Graft | graft −20 % | 2 |
| Sap Channels | Suncabbage +25 % | 3 |
| Cupped Leaves | scoop interval × 0.75 | 2 |
| Quick Nursery | bulb grow −25 % | 2 |

**No gameplay yet (4; shown as SOON / LOCKED, never spend):**
- Split Husk: no armored prey yet.
- Second Snap: candidate mechanic.
- Flexible Stalk: Albi has no hurt recovery to shorten.
- Storage Bulb: no storage caps exist.

**Costs:** a base cost, plus a step for each rank already owned. The base cost is the pack's preview price; v2's Bite, Rind and Aggro prices are kept for Sharpen Bite, Deep Core and Heart Scent. All costs are provisional.

**Mage replant:** keeps every rank and resets Morsels.

## Feeding

The meal is now a sequence of simulation phases:

1. **Pull:** 65 ticks. Quick Pull shortens it.
2. **Mouth entry:** 4 ticks, feed frames 48–51.
3. **Chew:** 2 cycles of 32 ticks. Quick Chew makes it 1 cycle.
4. **Gulp:** 3 ticks, frames 52–54.
5. **Confirmed swallow:** on the next tick. The feed shows frame 55, which is gulp-local frame 3. **The single Morsel payout happens here.** That is the same point as before: the old build also paid at the swallow (`_pay_swallow`), and per the open payout decision it is kept there.
6. **Digestion cooldown:** 2.5 s on the simulation timer. No corpse can be claimed until it ends. The HUD shows it with the digestion-cooldown icon. Nothing pays when it ends.

**Interruptions:** a bite on a pest in reach holds the meal; it then resumes. Each corpse pays once (paid_ids guard), across interruption and save/load mid-chew.

**Chew art:** the modular chew candidate (77.25) is still marked *not approved*, so its art is **not** drawn. During the chew phase the existing mouth-entry pose (frame 51) holds, with a "chew" world label. The chew timing is already in the simulation, so approved art can be added without changing gameplay.

## Mage Mana / Nature Heal: interim

The live v2 build had neither, so v3 adds interim versions, labelled interim in their tooltips:
- **Mage Mana:** max 10, starts at 8, regenerates 0.2/s. It has its own island with the pack's mage_mana icon.
- **Nature Heal (H):** costs 4 Mage Mana and heals Albi 6. It never spends Morsels and is a command, so it voids a running stability check.

The pack doesn't include the full Mage Mana bar or Nature Heal button art.

## Tests

- **`tools/rt/v3/v3_checks.gd`:** 53 ok, 0 failed. Results in `v3_checks_result.txt`.
- **Regressions:**
  - v2_checks: 84/84, covering continuous arrivals, meals pay once and the rest of v2.
  - feed_v2_checks: 27/27.
  - Integration builds: they use RtSim, which v3 didn't touch; v3 only adds two damage hooks to RtSim2.
- **Recording:** `albi_upgrade_grid_v3_flow.mp4` and `captures/` show the normal scene with key and handler input: a meal and digestion, then the purchases and checks below.
  - Long Vine bought mid-fight.
  - Hold and Grow tabs.
  - Split Husk spending nothing.
  - Quick Chew.
  - Nature Heal.
  - F8, 6 s of play, then F9 restoring Morsels and ranks (match=true).
- **Packaged file:** the Windows pck passes the built-in self-test on Linux. It was **not launched on the Windows PC**; File Explorer is masked to computer use.

## Provisional values and art

- **Provisional values:** every cost, rank count and per-rank effect above; the feed phase ticks (taken from the 77.25 candidate timing); the 2.5 s digestion; and the interim Mage numbers.
- **Art not approved yet:** chew art (candidate, not drawn), and the v2 stand-ins (Tank forms, Needle, Dew Cup, Mana Wick, Bulb, Heartbud).
- **Approved pack used as supplied:** grid icons and frames.
