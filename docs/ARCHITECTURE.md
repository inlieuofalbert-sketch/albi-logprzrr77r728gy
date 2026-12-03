# Architecture

How the code fits together **as of 2026-12-01** (the Magical Gardener prototype after the scope freeze). The design target is *Albie Must Eat* (`docs/GAME_DESIGN.md`); the last section maps old pieces to the rework.

Godot 4.7.2, Forward+, GDScript, a 3D world drawn with painted 2D "plates" and billboard pixel sprites, and an orthographic camera tilted down 40°.

## Scene: `scenes/main/Main.tscn`
| Node | Script | Job |
|---|---|---|
| `NavigationRegion3D/PlateRoom` | `world/plate_room.gd` (**PlateRoom**) | Loads a floor from JSON (`assets/environment/plates/*.json`): painted plates, front layers, water, walkable polygons, nests, boss, exits, floor travel. Owns the A* walk grid (`find_path`, `closest_walkable`) |
| `NavigationRegion3D/SewerBlockout` | `world/sewer_blockout.gd` | Old grey-box level (kept for nav baking / reference) |
| `Actors/Player` | `actors/player.gd` (**Player**) | Will: click-to-walk / WASD along PlateRoom paths, auto Seed Shot (7 m), HP, knockout → wakes at the Heart |
| `CameraController` | `camera/camera_controller.gd` | Locked follow camera |
| `GardenWorld` | `world/garden_world.gd` (**GardenWorld**) | The garden in the world: Hearts, creep discs, Root Knots, Creep Blooms, root lines, "is this on connected creep?" |
| `GardenWorld/HeartA`, `HeartB` | `world/garden_heart.gd` (**GardenHeart**) | The Grove Heart(s): the thing to protect; creep radius 5.5 m |
| `GardenWorld/Grate*` | `surge/surge_entrance.gd` (**SurgeEntrance**) | Where surge vermin climb out (nests hang off these) |
| `SurgeDirector` | `surge/surge_director.gd` (**SurgeDirector**) | Surge timer (minor surges, waves, `start_surge`), report on end. Albie mode: `budget_factor()` sizes each wave as it starts (nests alive, overtime caps), one-time catch-up grant, clock stops when no nests are left |
| `SurgeHud` | `ui/surge_hud.gd` | Timer banner, boss bar, event feed, Surge Report |
| `DeployBar` | `ui/deploy_bar.gd` (**Planting**) | Tower-defense planting: seed selection (1–6/F1–F6), ghost + range ring, placement rules, plant / Bloom / Heart click menus |
| `SkillBar` | `ui/skill_bar.gd` | The hotbar UI (F1–F6 seeds; F7–F9 spells, currently off) |
| `WillSkills` | `skills/will_skills.gd` (**WillSkills**) | Spell activation and targeting (spells come from `skill_book.gd`) |
| `ResourceBar` | `ui/resource_bar.gd` | Biomass / Nature / Water counters, Heart count, floor label, minimap |
| `RootNurseryWindow` | `ui/root_nursery_window.gd` | Old nursery / roster / loadout / mutate / graft window (**off**: `scope.json`) |
| `GardenEditMode` | `world/garden_edit_mode.gd` | Old E-mode tools: knots, ivy, root repair, nursery (**off**) |
| `GardenDebugKeys` | `world/garden_debug_keys.gd` | Debug keys (Ctrl+H lists them) |
| `PaintCapture`, `ProjectedPaint` | `tools/paint_capture.gd`, `world/projected_paint.gd` | Old paint-over pipeline tools |

## Autoloads (global singletons)
| Name | Script | Holds |
|---|---|---|
| `GardenNetwork` | `world/garden_network.gd` | **Economy + network graph:** Biomass, Nature energy, Hearts' HP, nodes / edges (roots), connected / backup / inactive status, upkeep, `try_spend`, `log_event`. Signals `resources_changed`, `network_changed`, `event_logged` |
| `PlantLab` | `garden/plant_lab.gd` | **Every plant's data:** spawn / uproot / upgrade, stages, XP, strains, templates, materials, grafts, nursery queues, loadout. Signal `lab_changed` |
| `PlayerProgress` | `actors/player_progress.gd` | Will's level, XP, HP, SP |
| `PixelGrid` | `world/pixel_grid.gd` | Pixel-snapping helper for sprites |

## Data (edit these, not code)
| File | What |
|---|---|
| `data/scope.json` (read by `data/scope.gd`, **Scope**) | Which systems are on (`Scope.on("flag")`) |
| `data/economy.tres` (**EconomyConfig**) | Economy numbers (costs, rates) |
| `data/vermin.json` (read by `surge/vermin.gd`, **Vermin**) | Vermin types and stats, **enemy jobs**, ranges, nest bounty, Rat King numbers |
| `data/abilities.json` (read by `actors/albie_abilities.gd`, **AlbieAbilities**) | Big Bite and Tongue Grab: keys, reach, damage, cooldowns, pull / stun times; `nest_core` (Borrowed Tongue nest cores, see **NestCore** `world/nest_core.gd`: rolls to Albie, waits, Big Bite eats it and kills the nest with `take_damage(..., "core")`) |
| `data/seeds.json` (read by `run/run_seeds.gd`, **RunSeeds**) | Starting buds, the seed-offer pool, which surges offer a seed, moving only between surges |
| `data/mutations.json` (read by `mutations/mutations.gd`, **Mutations**) | The 6 demo mutations (text, System lines, numbers), paths, offer size, Albie's XP curve and XP per kill |
| `data/surges.json` (read by `surge/surge_director.gd`, **SurgeDirector**) | Albie-mode surge pacing: calm time before each surge, waves, warning, `budget` (wave size by nests alive / overtime), `catchup_biomass` |
| `data/buds.json` (read by **PlantCatalog** `_apply_bud_overrides`) | Per-bud stat overrides on top of the defaults in `plant_catalog.gd` (UnitFormData properties: max_hp, damage, attack_range..., plus `nest_first` / `nest_first_guard`, read by `GardenPlant._find_target`) |
| `data/layout.json` (read by **PlateRoom**) | Which B1F layout Albie mode loads: `b1f_chamber.json` (layout B, default) or `b1f_tunnel.json` (old long tunnel). Floors can set `boss.from_last_nest` so the boss climbs out of the last nest instead of a lair |
| `data/creep.json` (read by `world/garden_world.gd`) | Creep Bloom radius / cost / HP, claimed-nest creep radius |
| `scripts/data/data_file.gd` (**DataFile**) | Shared JSON reader: `DataFile.load_json(path)`, `DataFile.num(path, key, default)` |
| `scripts/data/look.gd` (**Look**) | Look B settings from `data/look.json`: the background grade (plate shaders, `PlateRoom.apply_look()`, Ctrl+L), the sprite outline (baked by `Art.outline_image` in `SideSprite` and `SpriteSheetLoader`), the light-shaft colour and size (`SunShaft`). See `docs/ART_BIBLE.md` |
| `scripts/ui/threat_alerts.gd` (**ThreatAlerts**) | Off-screen "under attack" arrows + feed lines; buds and blooms call `ThreatAlerts.report()` when hit. Created by Albie |
| `garden/plant_catalog.gd` (**PlantCatalog**) | Plant forms, strains, traits, mutations, graft parts. Code-built for now: **move to data in week 2** |
| `skills/skill_book.gd` (**SkillBook**) | Spell numbers (code-built) |
| `assets/environment/plates/*.json` | Floors: plates, walk polygons, nests, boss, exits |

## How the pieces talk
- **Placing a plant:** `Planting` checks `GardenWorld.is_on_connected_creep` → `GardenNetwork.try_spend` → `PlantLab.new_seedling` + `spawn_plant` → a **GardenPlant** node (`world/garden_plant.gd`) that fights by itself.
- **Kills:** `Vermin.died` → Biomass / XP (`GardenNetwork.add_biomass`, `PlayerProgress.add_xp`); plants "absorb flesh" for Biomass.
- **Movement:** Player and ground vermin ask `PlateRoom.find_path(from, to)` (A* on 0.5 m cells from the JSON walk polygons). Anything outside the polygons is unwalkable. That's why the B1F stairwell can only be passed along its front strip.
- **Floors:** each floor is its own PlateRoom placed far apart in the world; `PlateRoom.instance` = the active floor, `PlateRoom.home()` = the Heart's floor.
- **Messages:** everything player-facing goes through `GardenNetwork.log_event` → `SurgeHud` feed.

## Known structural debt
- `plate_room.gd` (1,000+ lines) and `plant_lab.gd` (~870) do too much. Don't grow them; split pieces out when touching them.
- Two "hero" concepts (Player = Will, GardenHeart = core) where the design has one (Albie).
- The network graph (nodes / edges / severing / backup) is heavier than the design needs.
- Balance numbers are still partly in code (`PlantCatalog`, `SkillBook`, constants at file tops). Vermin and creep numbers moved to `data/` on 12/1.
- 13 GDScript warnings (shadowed names, an unused parameter, an integer division).

## Rework map: old → Albie Must Eat (week 2+)
| Old | New | Notes |
|---|---|---|
| Player (Will, walks) + GardenHeart (core) | **Albie** (rooted hero **and** the core) | Done 12/1 (`albie` in `scope.json`): the Player node is drawn as Albie and stays on the Heart's spot; the Heart is hidden and its HP is Albie's HP |
| Seed Shot auto-attack | Albie's auto seed spit | Reuse `_update_auto_attack` / `Fx.projectile` |
| F7–F9 spells (WillSkills) | **Big Bite**, **Tongue Grab** | Done 12/1 as a small new script instead: **AlbieAbilities** (`actors/albie_abilities.gd`, child of Albie; Q / E, mouse aim, cooldown slots left of the hotbar). WillSkills stays off |
| Nature energy, upkeep, upgrades costing Nature | **Biomass only** | `GardenNetwork` / `EconomyConfig` |
| GardenPlant forms | Albie's **buds** | Same nodes; reskin later |
| Root severing / backup / inactive | Off (`scope.json`); likely removed later | |
| PlantLab mutations / grafts / nursery | **Mutation offers** on level-up (`Mutation_System_v1`) | Done 12/1: **Mutations** (`mutations/mutations.gd`, static run state, reset by RunState) + **MutationDirector** (`mutations/mutation_director.gd`, child of Albie: offer screen, Bramble Border). Effects live where they act: Big Bite / Tongue Grab in AlbieAbilities, Seeking Roots in GardenWorld, Shared Reflex via `GardenPlant.reflex_strike` |
| Surge timer (12 min first surge) | Pacing from the design (first pressure within ~2 min) | Done 12/1: `data/surges.json` (first surge at 1:00) |
| Knockout → walk back | **Regrow** → fresh run | Done 12/1: **RunState** (`run/run_state.gd`, under the tree root) watches Albie's HP, shows the regrow moment, resets `GardenNetwork` / `PlantLab` / `PlayerProgress` (`reset_run()`) and reloads the level |

## Builds
- Export preset "Windows Desktop" lives in `export_presets.cfg` (not in git; includes `*.json` so the data files ship). Release exports go to `builds/albie_windows/` (gitignored, `.gdignore`d) with `docs/build/HOW_TO_PLAY.txt` copied next to the exe.
- Test keys (GardenDebugKeys, GardenDebugSeed, PixelGrid) return early when `OS.is_debug_build()` is false, so players never get them.

## Hex test (12/2, separate from the tower-defense build)
- `scripts/hex/hex_rules.gd` (`HexRules`, RefCounted): the whole rule set and state (board, root heart, energy, roots, plants, packs, held pack, meals, turn order). Phase 1 alignment build since 12/2 late (`energy` is a computed property: `turn_income - upkeep_total() - spent`; `mastery()`, `cast_heal()`, `early_bonus_now()`, `_shed_load()`). Pipes version since 12/2 night (`pipes`, `tide`, `offer_of()`, `call_wave()`, `wave_preview()`, `meal_value()`, `count_of()`; seeded with `data.seed`). Hive version since 12/2 evening: `income()`, `coverage()`, `held()`, `held_ready()`, `plant_at()`, `pipe_hexes()`. `why_not(action, hex)` and `targets(action)` say what is legal, `act()` does it, `end_turn()` runs awake plants then vermin, `plan(pack)` is the pack's visible intent.
- `scripts/hex/hex_test.gd`: draws the board with `_draw()`, builds the side panel, turns keys and clicks into `HexRules.act()`. Optional tile art from `assets/hex/*.png`. `_build_backdrop()` puts the cistern painting on a `Sprite2D` behind the board with `shaders/hex_water.gdshader` and particle mist and dust; `_window()` draws Albie in his pot in the corner; `_face()` and `_heart_look()` pick the sprites.
- `data/hex_test.json`: every number (HP, costs, recipes, clone stats, spawns, wave turn).
- `scripts/hex/hex_rules_test.gd`: headless checks and four bots (passive, glutton, timid, gardener), ten seeds each.

## Windows build of the hex prototype
`builds/albie_hex_windows/` (not in git) holds `AlbieHex.pck` and a `.bat` that runs it with `builds/albie_windows/AlbieMustEat.exe --main-pack`. The pack is made from a temporary copy of the project that contains only `scripts/`, `data/`, `shaders/`, `scenes/hex/` and `assets/hex/*.png`, with `run/main_scene` set to `res://scenes/hex/HexTest.tscn`, using `godot --headless --export-pack`. The real `project.godot` keeps `Main.tscn` as its main scene, so the old game and its build are unchanged.

