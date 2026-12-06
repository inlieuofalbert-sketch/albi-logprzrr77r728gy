# 77.66 Macro vs micro upgrades

**Macro (Field Notebook, `U`).** The book now has two groups only:
- **Albie:** Hunt, Hold and Feed.
- **Hive:** the old Grow and Tend hive-wide items.

`U` always opens the book on the last macro page, whether or not a plant is selected. Each upgrade's right page shows **"Affects: …"**, taken from `data/rt_upgrade_groups_v8.json → scope`. The scopes are:
- Albi only
- Albi + Heartbud
- Heartbud
- Whole floor
- Whole hive (…)

Evolve and `E` are unchanged.

**Micro (click the plant).** Selecting any Sprout-born unit opens a Sprout Care paper pop-up directly above its care card. The pop-up shows:
- the unit's name and form;
- one row per unit upgrade, with its rank, what the next rank changes, and its Morsel cost or the reason it's locked.

Buying takes two taps: the first arms the row (**CONFIRM n**) and the second buys. `RtSim7.buy_micro(plant_id, id)` checks everything again at that moment and charges once. It refuses the purchase if:
- the unit is gone;
- its current form doesn't offer the upgrade;
- the unit is still growing, evolving, moving or asleep;
- the unit is at max rank;
- the Morsels are short;
- the upgrade is a placeholder and placeholders are switched off.

Other pop-up behaviour:
- Ranks live on the unit (`c["micro"] = {id: rank}`), keyed by its stable id, and are saved with the run.
- A replacement unit always starts at zero.
- Combat and production read `unit_pc(c)`, which is the species row plus that unit's own ranks.
- HP ranks raise that unit's `max_hp` once, at purchase.
- Move and Compost stay on the care card.
- The pop-up never leaves the 480×270 frame and blocks clicks to the arena.
- Selecting another plant switches the pop-up to it. `Esc` closes the pop-up and a second `Esc` deselects.

## Placeholder content (needs Creative Director / Will)
- `data/rt_micro_upgrades_v9.json` reuses Claude's 77.57 form-track numbers **per unit**. Every row has `"status": "placeholder"` and shows **"· provisional"** in the pop-up.
- To hide them as unbuyable, set `"placeholders_buyable": false`.
- **Wide Maw** has no rows. Its pop-up says that nothing is approved yet.

## Migration decisions needed
1. **Old form-wide tracks** (`legacy_form_wide`: sprout_thorns … grower_hardy, 12 ids):
   - They are removed from the book and locked ("Now a unit upgrade").
   - Ranks already in a save **still apply hive-wide** (`_apply_plant_tracks`).
   - Options: keep them, refund them, or convert them onto the existing units.
2. **Evolution:**
   - Current behaviour: ranks stay on the unit, but only the rows its new form lists apply.
   - A Sprout's Hardy Stems rank sits idle on a Tank.
   - Options: carry over, convert, refund, or wipe.
3. **Compost:** Morsels spent on unit ranks count toward `invested`, so Compost returns part of them, in the same way as evolve costs. Is that intended?
4. **Move:** ranks travel with the plant, because the graft keeps the id.

## Tests
- `tools/rt/v8/micro_checks.gd`: 49 checks, all passing (`micro_checks_result.txt`, `micro_captures/`).
- `field_checks` was updated for the macro-only book: 47 passing.
- These passed unchanged:
  - touch: 22
  - variants: 76
  - sprout_team: 24
  - move_species: 9
  - garden_cmd: 23
  - floors: 12
- v7_checks has one failure, which also fails on the 77.65 baseline: "over-plants 5 sprouts … 0 went dormant".
