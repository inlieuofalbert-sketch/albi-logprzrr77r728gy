# Live map rebuild: the test game on the big B1 sewer map (catalog 77.106+)

Will, 2026-12-08:
- **Look:** the revised B1F screens (dark green and ivy). These are Plant / Heal / Feeding, the Pinwheel with its side panel, the ivy evolution boards and Feeding Routes.
- **Logic:** rebuild the big map on the test game's own simulation, not on the simplified big-map logic.
- **Upgrades:** restore from both the 77.85 test game and the B1F prototype combined.

## Why

`scenes/rt/v12/sewer_live*.gd` (77.97–77.105) is a separate, simplified sim. Features keep going missing from it: Mukbang, Mender (mage healer), Heartblooms, Root Node → Lantern Trees, ants and Feeding Routes, root roads, the full upgrade set, Heal and the Albi clone.

The B1F prototype (`scenes/rt/v12/b1f_proto.gd` on `RtSimLantern`, which inherits Forms → Meals → Garden → B1F → Roots → Ants → Lantern) already has all of these, plus the revised UI. So the big map should **host B1F** instead of copying features one by one.

## How (offset approach)

**1. Sim coordinates stay the B1F arena's.**
- Albi sits at arena native (240, 166), and every native constant in data and draw code stays valid.
- The sewer map is placed under it with one offset: `off = sewer heart (world px) - (240, 166)`. A sewer world pixel `w` is native `w - off`, at a scale of 1 native px = 1 sewer world px; the art matches, since Albi's cell is 80×56 in both.

**2. Renderer: `scenes/rt/v12/sewer_b1f.gd` extends `b1f_proto.gd`.**
- The 480×270 SubViewport becomes a camera window: `vp.canvas_transform = translate(-cam)`. WASD, drag and Space pan it.
- `S()` / `N()` include `cam`.
- The `over` CanvasLayer uses `follow_viewport`.
- A backdrop node (`sewer_map.gd` subclass, visuals only) supplies ground, water, walls, lights, dressing and creep. It has no camera, HUD, mobs or walking, and sits inside `vp` at `-off`.
- The arena plates (`00_architecture`, `01_floor`, `02_foreground`) are replaced by empty textures.
- B1F's CanvasModulate is dropped (the sewer light rig owns the ambient). The B1F point lights (lantern roaches, trees, nodes) stay.

**3. Sim geometry: `RtSimSewer extends RtSimLantern`.**
- Bounds become the whole map. `why_not_spot` also needs walkable floor.
- Enemy movement uses a grid flow field on the sewer cells, not straight lines.
- Lairs go to the far east and far west rooms (`pos_native = room - off`). The 77.98 Dota-style lanes, pushes, boss mana (summon or Frenzy) and neutral respawns are layered on `RtSimB1F` lairs and war. The war loop needs a spatial filter, since there are hundreds of mobs.
- Room garrisons are sim enemies with `wander` / `aware = false` in their room's box. A room is taken when its garrison (and lair) is dead.
- Fog (`RootFog`) is resized to the map, or kept off until then.
- RtSim waves stay off (`next_arrival` = 1e9).

**4. What stays from the live build:** the Rat King / Roach Queen war rules, room conquest and win, graft-only-in-sunlight, the creep-shader creep, more vermin, and pause and speed (x1 / x2 / x4).

**5. Upgrades:** the sim already carries every 77.85 track, plus the 77.88 Pinwheel micro ranks and the B1F tracks.
- Ranks and IDs are unchanged, so saves stay compatible.
- Each plant's Pinwheel shows its six micro petals plus a "More" entry that opens the full list.
- Albie, Hive and Gardens tracks get a top-level entry, the Upgrades book.

## Stages (each published only when playable; the root link keeps the last good build until then)

1. **Map shell:** the B1F scene with the sewer backdrop and camera, Albi at the hub, B1F UI working, plants placeable on creep. Published at `/next/`.
2. **Enemies:** flow-field movement, garrisons, lairs at the map ends, war with a spatial filter, room taking, win and lose.
3. **Systems check on the big map:** Mukbang, Mender, Heartblooms, Root Nodes → Lesser → Greater Lantern Tree (pivot and roads kept), ants and Feeding Routes, root roads, fog.
4. **UI pass:** Pinwheel "More", top-level upgrades entry, the evolution boards showing only the selected unit's branches, and Lantern tiers with their real requirements.
5. **Verification:** load a save with ranks; buy one colony-wide and one plant upgrade; evolve a Root Node through both tiers (connections intact, reveal radius grows); report restored upgrades. Then promote `/next/` to the root link.

## Open questions for Will (asset placement)
- Where Drive art from "Revised UI screens", the "Pinwheel asset kit" and "Lesser / Greater Lantern Tree" differs from what is already imported (`art/ui_pinwheel_v1`, `art/ui_ivy_v1`, `art/lantern_tree_v1`), ask which wins.
- Roach Queen art: still a stand-in.
- Base Root Node art: still a stand-in.

## Decisions (Will, 2026-12-08 ~01:25)
- Saves: add one autosave slot (ranks, plants, roots, fog, Morsels; stable upgrade IDs) and verify save/reload in the integration test.
- Rooms: a room is taken when its garrison is dead AND a Root Node or creep covers its centre; then it stops respawning and adds creep. Floor mastery is unchanged.
- Evolve view: pinwheel evolve petals for quick picks; "More" opens the ivy boards with every option.
- Ice plant: add it as a new branch. It slows living enemies, builds to a brief freeze, and slows corpse decay in its cold area, keeping elapsed decay.
- A grown Sprout can evolve into anything (done in 77.107). Albi starts with three rootvines (done).
- Will, 01:41: Albi can graft/move, but only into sunlight (a lit grate pool) or back to his original spot. Other plants graft anywhere on creep, with no sunlight limit. (The 77.100 "sunlight only" rule from the old live build applied to all plants; it now applies to Albi alone.)

## Will's rules, 2026-12-08 11:55 (answers to my questions)
- **Albi grafts (moves) only onto a connected surface root** — an exposed (not buried) stretch of root road joined to his network. Sunlight is no longer required to move; it matters because Albi makes sun energy there.
- **Feeding vines grow from Albi's leaves.** He starts with the vine from underneath him; the left- and right-leaf vines unlock as upgrades.
- **Albi is a bit of every plant:** he starts with 3 ants. Ants drag monsters into vine range and harvest leaves that grow on the root roads. "The ants are the secret MVP."
- **Root roads are generated, not built** (like a creep colony). A Root Node spreads creep and roads on its own, and evolves into a Lantern tower (Lesser → Greater) that gives permanent light.
- **Lantern towers need sun energy.** Energy comes from Albi standing in a sunbeam (sent along the roots) and from specialised sun-absorbing plants. An unpowered tower loses its light but keeps spreading creep.
- **Fog = StarCraft three states:** unexplored is black; explored shows the map dim and grey with no units; anything in light or sight is clear. Light from any source pierces the shadow. Soft edges, no pixels.
- **UI always draws above the fog.**
- **Bring back from the test game:** Ant Nursery + leaf harvest, Mage Healer + root roads, Wide Maw / clones, Heartblooms + Lantern tiers.

## 2026-12-08 13:08 — reverted to 77.105 (Will)
The game is back on the 77.105 live map (SewerLive + Field Notes HUD). The 77.106–77.119 rebuild is archived (source 6617ce8, web /v119/).
Carry over into 77.105 (Will's picks):
- Albi: his own pinwheel upgrades (Threat, Sight, Rootvine Pierce, Rootvines, Quick Pull, Digestion as petals); six cute idles + defensive bite; Split Maw transform (Morsel upkeep, revert any time).
- Plants: Sprout = Root Node (PixelLab seedling stages; small light + creep; auto surface root with leaves; evolves into anything); full evolve list (forms, Mender, Wide Maw, Ant Nursery, Suncabbage, Lantern Tower, Heartblooms); right sprites (Needle idle loop, PixelLab Sprout + Suncabbage); sun-powered Lantern towers (Albi in sunbeams + Suncabbages).
- World: Albi starts with 3 ants (porters + leaf harvester); more mobs from every direction (vents + Rat King / Roach Queen waves); no mob stacking.
Not picked: rootvine pierce as a standalone attack + Albi's Threat ring, lightbugs hunting Albi, fog of war.
