# Albi Must Eat: real-time prototype v1 (2026-12-04)

Built from the catalog section "Active Claude handoff | Real-time rebuild" (Will, Dec 4). That brief governs; the hex builds (V2, V3.4, V3.5) are archived and untouched.

## Files

| What | Where |
|---|---|
| Rules (no drawing, headless-testable) | `scripts/rt/rt_sim.gd` (`RtSim`) |
| Floor view, HUD, input, lineage save | `scripts/rt/rt_game.gd`, `scenes/rt/RtGame.tscn` |
| Title | `scripts/rt/rt_title.gd`, `scenes/rt/RtTitle.tscn` |
| Tunable numbers | `data/rt_balance_v1.json` |
| Four play checks | `scripts/rt/rt_play_checks.gd` (26 checks) |
| Panel C wall band (cropped from the approved audition) | `assets/rt/b1f_wall_band_panel_c_v1.png` |
| Panel C reference copy | `docs/art/reference/albi_b1f_palette_audition_v1_selected_C.png` |
| Windows build | `builds/albi_realtime_v1_windows/` |
| Save location | `user://rt_v1/lineage.json` in its own user folder (`AlbiMustEat_RealTime_v1`, set in the export) |

## Retired (turn or hex dependent)

Action points, end turn, turn phases, enemy queues and forecasts, per-turn economy, hex occupancy and selection, root adjacency paths, pipe opening, manual bite/grab/absorb, hex board art geometry.

## Carried forward

Albi (cute clone sprite, brown eyes, pink flower), the hive mind framing, the deadpan System voice, hunger as the food economy, the Leyline Pot (rooted clone sprite), the Needle Spitter, swallowing (now Albi's and the Gulper's), rats and roaches, root and creep territory (now continuous discs), cultivation (offspring), mutations (one visible trait per plant).

## Starting values chosen (all provisional, all in the data file)

- Food: start 8. Rat body: 3 swallowed, 1 by creep digestion (14 s), rots after 25 s outside creep. Big rat 4/1, roach 2/1.
- Albi: 20 HP, bite 1 every 0.9 s, reach 120 px, swallows a body in reach in 1.2 s. Sharpen bite +1 damage, Thicken rind +8 max HP and heal 8; each costs 5, then +3 per level.
- Needle Spitter: 8 food (+2 per extra), 10 HP, grows in 6 s, range 360 px, 1 damage per second. Traits: Long Needle (range x1.3) or Quick Needle (25% faster).
- Gulper: 6 food (+2 per extra), 12 HP, grows in 5 s, reach 140 px, swallows a body in 1.4 s, finishes and swallows prey at 1.5 HP or less, else bites for 1. Traits: Deep Gullet (+1 per swallow) or Wide Maw (reach x1.35).
- Creep: 300 px around Albi, 220 px around each grown plant end. Footprint 34 px, 72 px spacing.
- Graft: 4 food once, 8 s. Old end strength (1 - p) x 0.6, new end p x 0.6; an end fires only at 0.25 or more, so both fire roughly from 40% to 60% of the graft.
- Waves (B1F): 1 big rat; 3 rats; 4 rats and a roach; 6 rats and 2 roaches; then 10 + 2 per wave, 30% roaches. 1.3 s between spawns, 7 s calm.
- Trial: unlocks after 3 waves. 12 prey, 1 s apart. Stable = no command during it, Albi at 50%+ HP at the end, no plant lost.
- Garden: (trial harvest / trial duration) x 0.6 + 0.05 food/s. A golden root knot every 40 s (+6 max HP when Albi eats one).
- B2F Rust Drain: drain rats (5 HP, bite 2) and drain beetles (6 HP); 3 waves to clear its first encounter, then endless.
- Inherited seed: free, grows in 40% of the normal time, keeps its trait.

## Known gaps

- The Gulper is drawn with the old Vat sprite. Bodies are the prey frames turned over. B2F is a rust recolour of the B1F floor. No audio.
- No offline growth; the garden produces only while the game runs (per "keep the existing in-game growth clock").
- Mobile plant monsters, breeding and multiple traits per seed are out of scope for v1.

## Camera pass (closed 2026-12-04)

- B1F gameplay camera: 50 deg above the floor, floor kit v1. 35 deg is developer-only (`RT_CAMERA=35` or `-- --camera=35`).
- Sizes unchanged: Albi 0.52 x clone sprite, prey 1.8 x vermin frames.
- Occlusion: a rat directly behind Albi stays at least about 9% visible at contact distance; Will accepted this. Hidden parts of living vermin get a thin bone outline.
- Ordinary wave check (seed 2, wave 3, 1x, normal prey health and movement, Spitter graft aimed and growing): a rat was behind Albi in 116 frames, 93 of them while the graft grew; the least visible it got was 63%. The graft landed exactly where it was clicked.
- Rear creep edge: a point 6 units inside places a sprout and a point 6 units outside is refused, at 1080p and 720p.
