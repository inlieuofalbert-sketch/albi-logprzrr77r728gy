# 77.60 Needle Cactus + Wide Maw (8-direction packs) and garden commands

## Packs (Drive, Will's art folder)
| Pack | File | Used for |
|---|---|---|
| Needle idle + firing | `Albi_Needle_Cactus_8D_Godot.zip` (the brief's link was a placeholder `1wzX_PLACEHOLDER`; this is the only 8D firing pack in the folder) | `art/needle_cactus_8d_v1/` idle_/shoot_<dir>, muzzles |
| Needle hurt + defeat | `Albi_Needle_Cactus_Reactions_Godot.zip` (1l8Cft…) | `art/needle_cactus_reactions_v1/` |
| Needle evolution | `Albi_Needle_Cactus_Evolution_8D_Godot.zip` (1lubZW…) | `art/needle_cactus_evolve_8d_v1/` 28 f @ 20 fps |
| Wide Maw idle + bite | `Albi_Wide_Maw_8D_Godot.zip` (1wzW50…) | `art/wide_maw_8d_v1/` idle_/bite_<dir>, root anchors, bite contacts |
| Wide Maw hurt + defeat | `Albi_Wide_Maw_Reactions_8D_Godot.zip` (1TPGE…) | `art/wide_maw_reactions_8d_v1/` |
| Wide Maw evolution | `Albi_Wide_Maw_Evolution_8D_Godot.zip` (1fUXc…) | `art/wide_maw_evolve_8d_v1/` 32 f @ 20 fps |

The packs' B1F review scripts are under `tools/rt/v5/*_review/` (visual references only).

## Wide Maw is new
Eco v1–v7 had no Wide Maw (only a v1 trait name). It's added as a **first branch of a grown Common Sprout**, listed after the Cactus Tank (no unlock). Its numbers are **provisional**: 5 energy, 12 HP, reach 105, 1.2 damage every 1.3 s, melee (`data/rt_balance_v7.json` plants.wide_maw / branches.wide_maw, flagged in `_note`). Nothing existing changed: costs, stats, cooldowns, unlocks and enemy behaviour are the same. The Needle keeps its Tank unlock.

## Committed strikes (sim, `RtSim7`)
- When the cooldown is ready and a valid target exists, the plant **commits one strike**: the facing locks toward the target (8 directions on the 50° camera, 0 = east … 7 = south_east), and a `strike_start` event fires.
- **Release:** the effect resolves exactly once at `strike8d.<sp>.release`. Both timings come from the SpriteFrames via `tools/rt/v8/make_plant8d_data.py`.
  - **Needle**, shoot frame 1 = 0.14 s of 0.37 s: a projectile from the facing's muzzle. The existing shot logic flies and lands it.
  - **Wide Maw**, bite frame 6 = 0.30 s of 0.65 s: the existing melee rules for target validity, reach and damage.
  - If the committed target left, the nearest valid target is used instead. If there is none, the strike misses.
- **No duplicates:** the strike latches `done` before resolving. A repeated step, a reload or an interrupted animation can't apply it twice.
- **Dropped unresolved:** a strike is cancelled with no effect when the plant dies, starts a Move, evolves or is composted.
- **Hits don't interrupt a strike**, matching the current combat rules.
- **Evolution:** after evolving into either plant, it doesn't attack until its evolution clip has played (1.4 s / 1.6 s). The evolution facing comes from the Sprout's current target, otherwise east (the Common Sprout's own facing).
- **Saves:** `facing`, `strike` and `evolve_left` are saved with the plant. Old saves default to east, no strike.

## Presentation (`scripts/rt/v8/plant8d_view.gd`, hooked in `eco_game7.gd`)
- Clips play from the SpriteFrames resources themselves: frames, per-frame durations and speeds.
- Offsets are each clip's own root anchor (per facing where the pack gives one), so the root stays fixed.
- Priority: defeat > evolve > strike > hurt > idle.
- A hit during a strike or evolution is absorbed (the facing stays locked). Hurt returns to idle in the same facing.
- Defeat plays once, then holds its final pose until the existing plant-death cleanup removes it (8 s, last second fading).
- The needle trail starts at the facing's muzzle. The Wide Maw bite cue sits on the facing's contact point.
- The stand-in marks and "(stand-in)" captions are gone for these two.
- The Field Notebook's Evolve page is now a 2×4 grid, because a Sprout can offer 7 forms.

## Gardens
While a garden is on screen (the Heartbud floor Albi left), Plant, Move and Compost act on that garden. Before 77.60 the input and the HUD refused while a garden was shown. Input handling, the HUD refresh and the Move preview run with the sim's command floor pointed at the garden (`eco_game7.on_shown`). The sim's own ticking stays on Albi's floor.

## Checks (Linux, Godot 4.7.2, xvfb, 960×540)
- `plant8d_checks` **46/46**, 0 script errors.
  - Both evolutions through the notebook: every frame, facing from target or default, no attacks during it, root fixed.
  - Both plants in all 8 facings: locked facing, the effect on frame 1 / frame 6 within one tick, muzzle error 0.00 px, hits land.
  - Effect once per strike: repeated step, Move, death and compost before release, and save/load mid-windup.
  - Hurt and defeat in real combat, including a hit absorbed during a strike, defeat holding until cleanup.
  - The art's floor line stays put across clips in every facing (≤ 1 px).
- `garden_cmd_checks` **23/23** on FieldHud and PaperHud. Plant / Move / Compost were checked on B1F, B2F after descending, the viewed B1F garden (Albi's floor untouched), back on B2F, B3F via Shift+3 and B2F via Shift+2.
- Captures in `docs/rt/v8/plant8d_captures/`:
  - Needle and Wide Maw, north_east (diagonal) and north (rear) strikes at release
  - Both evolutions mid-clip
  - The Evolve page with 6 and with 7 forms

Nothing was run on Windows.
