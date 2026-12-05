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

Rank values, max ranks (3; Quick Chew 1) and Morsel costs per rank come from Will's **Upgrade catalog** sheet (77.35), stored in `data/rt_upgrades_v1.json`. They are playtest proposals, not approvals. Where the sheet uses a different combat scale, the step is mapped onto the live base (noted).

**Hunt**

| Tile | Live effect, ranks 0 → 3 | Costs R1 / R2 / R3 |
|---|---|---|
| Long Vine | corpse-grab reach 120 → 184 → 216 → 248 (sheet 32/48/56/64 native px, mapped as +4 per px onto the live 120). Bite reach unchanged. | 4 / 7 / 11 |
| Quick Chew | chew 1.067 → 0.533 s; max rank 1 | 4 |
| Quick Pull | reel 72 → 90 → 108 → 126 px/s, so pull 65 → 52 → 43 → 37 ticks | 5 / 8 / 12 |
| Sharpen Bite | +1 damage per rank (sheet 3→6, applied as steps on the live base of 1) | 5 / 8 / 12 |
| Quick Jaws | recovery × 1 / 0.9 / 0.8 / 0.7 | 6 / 9 / 13 |
| Serrated Teeth | crit 0 / 8 / 16 / 24 % | 7 / 11 / 16 |
| Crushing Bite | crit × 1.5 / 1.75 / 2 / 2.25 | 7 / 12 / 18 |

**Hold**

| Tile | Live effect, ranks 0 → 3 | Costs R1 / R2 / R3 |
|---|---|---|
| Thicken Rind | blocks 0 / 1 / 2 / 3 per hit, clamped to at least 1. The 1-damage B1F rat hits are therefore unchanged; drain-rat hits drop. | 4 / 7 / 11 |
| Heart Scent | aggro rating 1 → 4; the live shared aggro level = rank | 4 / 8 / 13 |
| Seal Wounds | regen 0 / 0.2 / 0.3 / 0.4 HP/s | 12 / 19 / 28 |
| Deep Core | max HP 100 / 110 / 120 / 130 % of 20; current HP kept at purchase | 5 / 9 / 15 |
| Bristle Rind | 0 / 1 / 2 / 3 damage back per landed hit | 6 / 10 / 15 |
| Tough Petals | Heartbud's first hit after 8 s of quiet blocked 0 / 1 / 2 / 3 | 7 / 11 / 17 |

**Grow**

| Tile | Live effect, ranks 0 → 3 | Costs R1 / R2 / R3 |
|---|---|---|
| Fast Germination | seedling 8 / 7 / 6 / 5 s (new seedlings) | 4 / 7 / 11 |
| Spore Attractor | arrivals 100 / 115 / 130 / 145 % (interval ÷ rate, cap unchanged) | 4 / 8 / 14 |
| Root Reach | creep 100 / 110 / 120 / 130 % | 5 / 8 / 12 |
| Feeder Roots | passive digest yield 100 / 110 / 120 / 130 %; whole meals still pay more | 5 / 8 / 12 |
| Deep Graft | graft 100 / 90 / 80 / 70 % | 6 / 10 / 15 |
| Sap Channels | Suncabbage 100 / 110 / 120 / 130 % | 6 / 10 / 16 |
| Cupped Leaves | puddle draw 100 / 115 / 130 / 145 % | 7 / 11 / 17 |
| Quick Nursery | bulb maturation 100 / 90 / 80 / 70 % | 8 / 12 / 18 |

**No gameplay yet (4; shown as SOON / LOCKED, never spend):**
- Split Husk: no armored prey yet.
- Second Snap: candidate mechanic.
- Flexible Stalk: Albi has no hurt recovery to shorten.
- Storage Bulb: no storage caps exist.

The sheet's Digestion-tree proposals (Fast Digestion, Deep Stomach, Rich Breakdown) and a Digestion tab are not built; 77.35 calls them playtest decisions.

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
- **Mage Mana:** max 10, starts at 8, regenerates 0.2/s. These pool numbers are interim placeholders. It has its own island with the pack's mage_mana icon.
- **Nature Heal (H):** uses the 77.35 sheet proposal: 3 Mage Mana, heals Albi 3 (clamped to missing HP), 6 s cooldown. It never spends Morsels and is a command, so it voids a running stability check.

The pack doesn't include the full Mage Mana bar or Nature Heal button art.

## Tests

- **`tools/rt/v3/v3_checks.gd`:** 54 ok, 0 failed. Results in `v3_checks_result.txt`.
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

- **Provisional values:**
  - every sheet value, plus my mapping of Long Vine and Sharpen Bite onto the live scale;
  - the feed phase ticks (from the 77.25 candidate timing);
  - the 2.5 s digestion;
  - the Mage pool numbers.
- **Art not approved yet:** chew art (candidate, not drawn), and the v2 stand-ins (Tank forms, Needle, Dew Cup, Mana Wick, Bulb, Heartbud).
- **Approved pack used as supplied:** grid icons and frames.
