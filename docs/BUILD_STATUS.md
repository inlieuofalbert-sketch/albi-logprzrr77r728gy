# Build Status & Implementation Defaults

**Project folder:** `D:\MagicalGardener` · **Engine:** Godot 4.7.2 stable (`D:\Godot`) · **Updated:** 2026-11-30

This page keeps code and design consistent. It lists:
- which document is the authority for what,
- what is built,
- every number the code uses that the design docs didn't set (**[DEFAULT]**),
- every place the code knowingly differs from a doc.

---

## 1. Which document wins
| Topic | Authority (newest wins) | Notes |
|---|---|---|
| Plant systems, economy, Root Nursery, network, surges, loadout, garden UI | **Stage 4 Hand-off v1.3** | Supersedes Stage 3 drafts + Decisions v2.1 |
| Engine, camera, controls, sprites, layers, environment art pipeline | **Locked Game Spec v1** | §11 "Milestone 1" scope is outdated (see §5 below) |
| Story, cast, world | **Story Foundation v3 (DRAFT)** | Not locked. Plant parts superseded by Stage 4 (e.g. "five core plants") |
| Code-level numbers | `data/economy.tres` + `scripts/garden/plant_catalog.gd` | Must match Stage 4; [DEFAULT]s listed below |

## 2. What's built
| # | Stage 4 build step | Status | Main files |
|---|---|---|---|
| 0 | Project setup, test map, Will (click/hold/WASD, 8-dir logic), locked camera | ✅ (click pathing tested in-engine) | `project.godot`, `scenes/main/Main.tscn`, `scripts/actors/player.gd`, `scripts/camera/camera_controller.gd` |
| 1 | Economy config + GardenNetwork + Resource Bar | ✅ | `data/economy.tres`, `scripts/data/economy_config.gd`, `scripts/world/garden_network.gd`, `scripts/ui/resource_bar.gd` |
| 2 | Hearts, creep, Root Knots, roots, ivy, Garden Edit Mode (E) | ✅ | `scripts/world/garden_world.gd`, `garden_heart.gd`, `sun_shaft.gd`, `garden_edit_mode.gd` |
| 3 | Root Nursery: unlock → mandatory configuration → queue → refunds → output | ✅ (tested in-engine) · saved-line regrow built in step 5 | `scripts/garden/plant_lab.gd`, `plant_catalog.gd`, `data/*.gd`, `scripts/world/root_nursery.gd`, `garden_plant.gd`, `scripts/ui/root_nursery_window.gd` |
| 4 | Roster + loadout + HUD deploy + placement radii | ✅ built · game runs and the PLANTS bar shows; Roster/loadout/deploy still need a click test | `scripts/actors/player_progress.gd` (autoload), `scripts/ui/deploy_bar.gd`, Roster tab in `root_nursery_window.gd` |
| 5 | Surge loop: scheduler with holds, 90 s warning, waves from drains, plant + Will combat, root chewing, plant loss → saved lines → regrow, Ready in Storage, Surge Report | ✅ partly tested: timer, waves, Heart attacks, overrun → Surge Report → Hearts regrow all work. Plant combat untested | `scripts/surge/surge_director.gd`, `vermin.gd`, `surge_entrance.gd`, `scripts/ui/surge_hud.gd`, combat in `garden_plant.gd` |
| 6 | Will's F1–F9 skills + SP bar (target ring, walk-into-range, cooldowns, hotbar) | ✅ built · ⏳ needs in-engine test (hotbar shows correctly) | `scripts/skills/*.gd`, `scripts/ui/skill_bar.gd` |
| 7 | Graft, Evolve, Mutate, Codex tabs + plant battle XP + surge material drops + graft-part rewards | ✅ built · all 4 tabs open with 0 errors; buttons still need a click test | `scripts/ui/garden_dev_tabs.gd`, `scripts/garden/data/graft_part_data.gd`, `mutation_data.gd`, PlantLab (graft/evolve/mutate/effective_stats) |

**Controls in the build:**

| Key | Action |
|---|---|
| Left click / hold | Walk / follow the cursor |
| Left click a vermin | Walk up and auto-attack it |
| F1–F9 | Arm a skill, left click a target (right-click/Esc cancels) |
| Tab (in Garden window) | Next tab: Root Nursery → Roster → Graft → Evolve → Mutate → Codex |
| 1–8 | Deploy a ready unit from the PLANTS bar (right-click/Esc cancels) |
| Enter | Collect the Surge Report |
| WASD | Move |
| E | Garden Edit (tools 1–5) |
| L | Garden window |
| Esc | Close / leave |
| F10 | Root bite (debug) |
| Shift+F10 | +50 Biomass, +30 Nature, +2 of each surge material (debug) |
| Ctrl+F10 | Start a minor surge now (debug) |
| F11 | Hurt a Heart (debug); Shift+F11 revives; Ctrl+F11 skips the surge timer to the 90 s warning |
| F12 | Day/night (debug); Shift+F12 Will +1 level; Ctrl+F12 finish queues, mutations and cocoons; Alt+F12 +100 XP to every plant |

## 3. [DEFAULT] numbers chosen during implementation
Claude's placeholders. Change them in the file listed, then update this table.

| Value | Default | Where |
|---|---|---|
| Root Knot cost | 5 Biomass | `garden_world.gd` |
| Root Knot creep radius | 3 m | `garden_world.gd` |
| Max new root length (link distance) | 6 m | `garden_world.gd` |
| Min spacing between knots / Nursery / units | 1.0 m / 1.6 m / 0.9 m | `garden_world.gd` |
| Grow ivy on a sun shaft | 5 Biomass | `garden_world.gd` |
| Heart creep radius / HP | 4 m / 300 (100 died in ~15 s to the first wave) | `garden_heart.gd` |
| Vermin damage to Hearts | ×0.5 | `vermin.gd` |
| Root Nursery build cost | 30 Biomass + 15 Nature | `economy.tres` (Stage 4 [DEFAULT]) |
| Grow costs per form | Brute 25/10 · Spitter 22/9 · Flesh-Eater 24/10 · Blood-Drinker 26/11 · Acid Vat 28/12 | `plant_catalog.gd` (inside approved 20–30 / 8–12) |
| Grow time | 90 s play time, all forms | `plant_catalog.gd` |
| Plant upkeep | 1 Nature/min each | `plant_catalog.gd` |
| Trait effects & visual-tell wording | Placeholder text/mods | `plant_catalog.gd` |
| Placeholder unit colours | per form | `plant_catalog.gd` |
| Will XP to next level | 100 × level | `player_progress.gd` |
| Will HP / basic attack | 100 + 20×Lv HP · 8 + 2×Lv dmg every 0.9 s, 1.7 m reach | `player_progress.gd`, `player.gd` |
| Will knocked down | gets up after 5 s beside the nearest living Heart, full HP | `player_progress.gd`, `player.gd` |
| Plant combat (Seedling) | Brute 200 HP/8 dmg/1.6 m, taunts · Spitter 70/10/7 m, hits flying · Flesh-Eater 120/14/1.8 m, +4 Biomass per kill · Blood-Drinker 90/5/4 m, +1 Biomass per hit, heals plants 3 · Acid Vat 100/9/6 m, 2 m splash, ignores armor | `plant_catalog.gd` (`_build_combat`) |
| Stage multipliers | Seedling ×1 · Mature ×1.5 · Evolved ×2.2 | `garden_plant.gd` |
| "Greatly weakened" (backup) | ×0.5 damage; inactive plants don't fight | `garden_plant.gd` |
| Vermin | Rat 30 HP fast · Roach 60 HP, 50% armor (acid/Corrosive ignore) · Gnat 18 HP flying | `vermin.gd` |
| Root chewing | 2.5 s standing on a root severs it; Root Anchor within 3 m doubles it | `vermin.gd`, `garden_world.gd` |
| Minor surge shape | 3 waves; wave = (2+surge#+wave) rats, roaches from wave 3 of surge 1, gnats from surge 2; next wave when cleared or after 20 s; leftovers retreat 240 s after the last wave | `surge_director.gd`, `economy.tres` |
| Surge rewards (guaranteed) | 20 + 5×surge# Biomass · 10 Nature · 30 + 10×surge# Will XP · +5 XP per vermin Will finishes | `economy.tres`, `surge_director.gd` |
| After a surge | dead Hearts regrow at 25 %; Hearts +1 HP/s and Will +2 HP/s between surges | `economy.tres` |
| Will SP | 40 + 10×Lv, +1.5/s regen (always) | `player_progress.gd` |
| Skills (SP · cooldown · range · effect) | F1 Seed Shot 0 · 0.8 s · 8 m · 6+1.5×Lv dmg — F2 Root Lash 8 · 5 s · 6 m · 14+3×Lv dmg, 50% slow 3 s — F3 Creep Surge 15 · 20 s · free Root Knot — F4 Rapid Growth 10 · 12 s · ×1.5 attack speed 8 s — F5 Mend 10 · 6 s · heal 30+5×Lv — F6 Root Ward 12 · 15 s · shield 40+8×Lv for 10 s — F7 Sunflash 8 Nature · 10 s · 3 m area, 20+3×Lv dmg, 1.5 s stun — F8 Spore Cloud 14 · 14 s · 3.5 m cloud, 60% slow for 6 s — F9 Reconnect 10 · 8 s · free root repair | `scripts/skills/skill_book.gd` |
| Skill unlocks | all 9 available from Lv 1 | `skill_book.gd` |
| Plant battle XP | +10 per kill, +15 per surge spent in the garden | `plant_lab.gd` |
| Evolve XP | Mature 60 · Evolved 150 (XP is spent on evolving) | `plant_lab.gd` |
| Graft sockets | Brute stem/crown · Spitter crown/organ · Flesh-Eater stem/organ · Blood-Drinker stem/crown · Acid Vat organ/crown | `plant_catalog.gd` |
| Graft parts | Needle Crown (crown, +20% dmg) · Spore Pod (crown, hits flying, +1 m) · Vein Sac (stem, 1.5 HP/s) · Thorn Bark (stem, +30% HP) · Acid Gland (organ, ignores armor); each +0.5 upkeep (Gland +1) | `plant_catalog.gd` |
| Where parts come from | 1 per surge in a fixed rotation (+1 of each at start, debug) | `surge_director.gd`, `plant_lab.gd` |
| Mutations (2 per strain) | Cactus: Plated Spines (add, Chitin ×2), Iron Rind (upgrades Hardened Rind, Rat Tail ×3) · Flesh-Eater: Gnat Snapper (add, Gnat Wing ×2), Gaping Maw (upgrades Wide Maw, Rat Tail ×3) · Blood-Drinker: Thick Blood (add, Rat Tail ×2), Pale Pitcher (look, Gnat Wing ×1) · Acid Vat: Chitin Melt (add, Chitin ×2), Deluge Spray (upgrades Wide Spray, Gnat Wing ×2) | `plant_catalog.gd` |
| Mutation time | 2:00 play time | `plant_catalog.gd` |
| Surge materials | Rat Tail per 4 rats · Chitin Shard per roach · Gnat Wing per gnat (counted, never random) | `plant_catalog.gd` |
| Drain positions | NW (-16,-14), NE (16,-14), S (-2,17) | `Main.tscn` |

## 4. Implementation choices (consistent with docs, worth knowing)
- **Hearts are placed by the level** (not buildable by the player) for now.
- **Sun shafts** are level-placed spots where ivy can grow; they stand in for "ivy led to rooftops".
- **Creep model:** every Heart and Root Knot owns a creep disc. "Connected creep" = discs of live (connected/backup) nodes. Plants and Nurseries link to the nearest live Heart/Root Knot.
- **"Backup"** = the node can't reach its primary Heart but can reach another living Heart → amber, greatly weakened.
- **Plant content** lives in code (`PlantCatalog`) instead of `.tres` files, so there's one easy-to-edit place. The fields match Stage 4 §2 and can move to `.tres` later.
- **Debug start:** `PlantLab.DEBUG_START_MATERIALS` gives 1 of each unlock material until the market and wild drops exist.
- **UIState** (`scripts/ui/ui_state.gd`) tracks open menus, dialogue, cutscenes and encounters. Will can't walk while a menu is open, and the surge timer and warning hold on all of them. Once a surge is **active** it keeps going (the garden defends itself).
- **The Garden window** (L) has Root Nursery, Roster, Graft, Evolve, Mutate and Codex tabs (Hub not built).
- **Surge Report** counts as a menu, so the next timer holds until it's collected.
- **Mid-surge growth:** units that finish during a surge go to storage with a "Ready in Storage" feed alert, instead of popping out beside the Nursery.
- **Plant loss:** the plant is gone, its line (form + template traits) is saved. Regrow it from the Nursery queue column (flat 15/10 → Seedling).
- **Skills cast RO-style:** arm with F-key, click a target; if it's out of range Will walks in first. A new click or WASD cancels the pending cast. Creep Surge and Reconnect are the "free with SP" versions of Garden Edit's Root Knot and Repair.
- **Surge overrun:** if every Heart falls, the surge ends at once (vermin leave), you still get the guaranteed rewards, and Hearts regrow at 25 %.
- **One stats function:** `PlantLab.effective_stats()` (form × stage × traits × graft) drives both the plants in combat and the Graft/Evolve previews, so they can't disagree.
- **Evolve** pays now, wraps the plant in a cocoon (it keeps fighting), and the cocoon opens when the next surge ends ("after next surge"), at full HP.
- **Mutation is known** once its material has ever been in inventory; before that the Mutate tab and Codex show only the funny hint. Upgrades replace the old option in the trait pool; templates already saved keep their old traits.
- **Saved graft branch [DEFAULT]:** when a grafted plant dies, its part goes back to inventory (the regrown Seedling comes back without it).
- **Variant looks** (Pale Pitcher) only change new units' placeholder colour for now.
- **Event feed** (left side) shows roots severed, flesh absorbed, plant losses, level-ups and Ready in Storage alerts.

## 5. Known gaps / doc follow-ups
- **Locked Game Spec v1 §11 (Milestone 1)** lists NPC dialogue, map exits, projected paint and HUD. The build follows the Stage 4 build order instead. The spec's Milestone 1 should be re-scoped (or renamed "Milestone 2") when we reach it.
- **Combat is stat-only for now:** no projectiles, hit effects or animations until PixelLab sprites exist. Plants and vermin are coloured placeholder shapes with name/HP labels.
- Traits with abilities (Barbed Surface, Needle Volley, Blood Scent, Siphon Roots, Lingering Acid, Clinging Vines, Quick Digestion…) only carry their stat mods; their abilities are still TODO.
- **Testing blocker:** clicks in Godot's embedded Game view didn't reach the game on 2026-11-30 (keyboard did). Probably the Game view's toolbar is in a select mode, or run the game in its own window. Another window (likely Alienware Command Center) also covers the top-left of Godot.
- **Hub tab** (Stage 3's first Garden tab) isn't built; the Resource Bar and Roster cover its numbers for now.
- Graft/mutation content and the plant-XP curve are Claude placeholders (Stage 4 §5 open items 4–5).
- **F7/F8** are also Godot's editor "pause/stop" keys. They should go to the game while it has focus; check this when testing Sunflash and Spore Cloud.
- The **old file** `scripts/world/garden_debug_seed.gd` is unused and can be deleted.
- Will still uses the grey capsule placeholder. **PixelLab sprites** and **ChatGPT environment art** are the first art dependencies (see Stage 4 §3 asset list).
