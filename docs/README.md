# Magical Gardener

**Start here:** `docs/BUILD_STATUS.md`: what's built, which design doc wins, every placeholder number.


Godot **4.7 stable**, Forward+, GDScript. Source of truth for the design: *Locked Game Spec v1* and *Stage 4 Hand-off v1.3* (in the Claude project).

## Open & run
1. Open Godot 4.7 → **Import** → select this folder's `project.godot`.
2. Let the first import finish. Godot builds its class cache and `.uid` files; that's normal.
3. Press **F5** (runs `scenes/main/Main.tscn`).

## What's in this build
| Piece | File | Status |
|---|---|---|
| Project settings (1080p, scaling, Forward+, layer names, AA off) | `project.godot` | ✓ |
| Economy numbers (single source) | `data/economy.tres` + `scripts/data/economy_config.gd` | ✓ |
| Garden network + shared resources (autoload) | `scripts/world/garden_network.gd` | ✓ connectivity, backup/inactive, sunlight day/night, upkeep, spending, root repair |
| Resource Bar (top-right; hover = per-endpoint × endpoints = total) | `scripts/ui/resource_bar.gd` | ✓ |
| Will: click-to-walk with pathfinding, hold-to-walk, WASD, 8-direction sprite logic | `scenes/actors/Player.tscn`, `scripts/actors/player.gd` | ✓ (grey capsule until PixelLab art is added) |
| Locked FF9-style camera: follow, look-ahead, bounds, occluder fade, DoF auto-focus | `scripts/camera/camera_controller.gd` | ✓ |
| Test map (floor, 2 pillars, wall; navmesh baked at start) | `scenes/main/Main.tscn` | ✓ placeholder blockout |
| Garden World (Hearts, creep, Root Knots, roots, ivy visuals + rules) | `scripts/world/garden_world.gd`, `garden_heart.gd`, `sun_shaft.gd` | ✓ |
| Garden Edit Mode (E) | `scripts/world/garden_edit_mode.gd` | ✓ |
| Temporary debug keys | `scripts/world/garden_debug_keys.gd` | remove once vermin/surges exist |

## Controls
- **Left click:** walk there. **Hold left click:** follow the cursor. **WASD / arrows:** move.
- **E:** Garden Edit Mode on/off (also Esc / right-click to leave). While editing, left click uses the tool:
  - **1 Root Knot** (5 Biomass): extends creep (3 m disc); auto-links to the nearest connected root ≤ 6 m away.
  - **2 Grow Ivy** (5 Biomass): on a sun shaft (yellow beam); connected ivy = +2 Nature/min (day), +1 (night).
  - **3 Repair Root** (5 Biomass): fixes a red (severed) root.
  - **4 Remove Root Knot** (no refund).
  - Range rule: within 12 m of Will (blue ring) **or** 24 m of a living Heart.
  - **5 Root Nursery** (30 Biomass + 15 Nature): must sit on connected creep.
- **L:** Root Nursery window: unlock strains, configure templates (mandatory panel, 1–4 traits), queue units, cancel with refund.
- **Debug:** F10 "vermin bite" (severs a random root) · **Shift+F10 +50 Biomass +30 Nature** · F11 hurt a Heart (Shift+F11 revive) · F12 day/night.

**Colours:** green = connected · amber = backup (weakened) · grey = inactive · red = severed.

**[DEFAULT] numbers** (Root Knot cost/creep/link distance, ivy cost, Heart creep 4 m) live at the top of
`scripts/world/garden_world.gd` and `garden_heart.gd`; they're Claude placeholders, not yet in the design docs.

`scripts/world/garden_debug_seed.gd` is no longer used and can be deleted.

## Adding Will's PixelLab sprites
1. Import each sheet with **Compress: Lossless**, **Mipmaps: On**, and **Detect 3D → Compress To: Disabled**.
2. Create a `SpriteFrames` resource with animations `idle_s, idle_sw, … walk_ne, walk_e, walk_se` (8 directions each).
3. Assign it to `Player/AnimatedSprite3D`. The grey capsule hides automatically.
4. Adjust `pixel_size` (default 0.009 for 256 px) and the sprite's height so the feet touch the ground.

## Next steps (Stage 4 build order)
1. ✓ Economy + GardenNetwork + Resource Bar
2. ✓ Creep / Heart / root placement in Garden Edit Mode
3. ✓ Root Nursery: unlock → mandatory strain configuration → queue → refunds (regrow comes with combat losses)
4. Roster + loadout + HUD deploy + placement radii (12 m Will / 24 m Heart, OR)
5. Surge loop (warning holds in menus/dialogue/cutscenes) + Surge Report
6. Will's F1–F9 skills
7. Graft, Evolve, Mutate, Codex
