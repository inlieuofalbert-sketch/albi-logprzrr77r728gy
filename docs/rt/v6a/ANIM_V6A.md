# Anim v6a: Albie idles + eight-direction rat and roach (presentation only)

This is an isolated build. Branch `anim-8d-idles-v1`, built from `feed-ab-pld-v2` (a7b337f, the latest game branch: v5 rootvine + Feed A/B v2).
- Windows launch: `D:\MagicalGardener\builds\albi_anim_v6a_windows\Play_AnimV6a.bat`.
- Test save: `%APPDATA%\AlbiMustEat_AnimV6a` (repo test paths: `user://rt_v6a_test/`).
- The commit only adds files. No existing script was changed.

## Routing before this update
- **Albi:** feed runtime v2 draws his body (idle pose + the original bite). The rootvine close-up, chew, gulp and settle come from the v5 / v5ab game layers. The defensive bite (v5ab2) draws over a held close-up.
- **Rat / roach:** one sideways walk atlas each (80×56 cells, flipped by the simulation's left/right `facing`). There was no attack, hurt or death art. A kill showed the feeding corpse at once.

## What v6a adds (`scripts/rt/v6/`)
- **AlbiIdles.** Six clips from Cute Idles v1 + v2, with unique IDs: `cute_idles_v1/curious_peek|sleepy_nod|flower_wiggle` and `cute_idles_v2/shy_blush|tiny_sneeze|proud_grin`.
  - **When they play:** only while Albi is neutral, meaning no grab or meal, no bite target, no feed/settle/bite clip, and no hit in the last 0.35 s.
  - **How they're picked:** at random, never the same clip twice in a row. The first comes after 2.5–5 s; later ones come after 4–9 s of plain idle, or 2–4.5 s after an interruption.
  - **Interruptions:** a bite, a grab or meal, a hit and death all cut the clip at once.
  - **Placement:** the frames draw in the feed body's own 80×56 cell at its origin (anchor 61,38), so the planted contact point doesn't move.
  - **RNG:** the scheduler has its own random stream; the simulation's is untouched.
- **Vermin8D.** Rat 8D and Roach 8D: 64×64 cells, pivot (32,39), nearest filtering, rows S, SW, W, NW, N, NE, E, SE.
  - **Facing:** the screen-space direction of travel, smoothed so it doesn't flicker. A standing enemy faces its current target.
  - **Walk:** loops while the enemy moves; a standing enemy shows its facing pose.
  - **Attack:** plays when the simulation commits a bite (the enemy's bite timer resets to its cooldown).
  - **Hurt:** plays on the simulation's `hit` event at the enemy's position.
  - **Roach death:** plays on the `kill` event, in the last facing, drawn instead of the corpse. It then crossfades over 8 ticks into the existing feeding corpse art. If Albi's rootvine grips the corpse first, the crossfade starts at the grip and finishes inside the 0.25 s grip, before the drag.
  - **Rat death:** neither the rat pack nor the project has a rat death clip, so a rat kill shows the existing corpse at once, unchanged.
  - **Dodge:** loaded for both, but the simulation has no dodge or miss event, so nothing plays it.
- **Randomised variations.** Wherever one trigger has several clips, one is picked at random: Albi's six idles, and the common Sprout's two attack clips (F6 cycles random / v1 / v2). Every other trigger has one clip today, and the feed style still follows AUTO (77.43).

## Verified (Linux, xvfb/llvmpipe; nothing was run on Windows)
`tools/rt/v6/v6a_checks.gd`: 25/25.
- **Idle art:**
  - six unique IDs;
  - an idle frame draws in exactly Albi's body rect;
  - all loops start and end on the master pose, with the basal leaves (rows 34+) pinned on every frame.
- **Idle playback and scheduling:**
  - each idle plays every frame at its manifest timing in the game scene;
  - over 2 min of quiet B1F there were 16 random variations, all six appeared, with no repeats and 4.1–7.4 s gaps;
  - an enemy in reach, a meal, a hit on Albi and Albi's death each cut a clip.
- **Vermin:**
  - the direction-to-row mapping is correct;
  - a rat walking right shows walk_e;
  - 8D cells draw at the pivot on the enemy's ground point;
  - a roach walking toward the camera uses the S row;
  - a roach biting Albi shows attack_w, and Albi's bite plays the roach's hurt clip, while the simulation still decides the damage.
- **Roach death to rootvine:**
  - the collapse plays in its facing;
  - only the collapse draws while it plays, then an 8-tick crossfade into the corpse, never blank;
  - no collapsing roach is ever dragged;
  - the corpse is eaten and pays once.
- **Rat kill:** the existing corpse shows at once.
- **Sprout attacks:** both clips get picked at random.
- **Simulation unchanged:** with the same seed, 90 s with plants and arrivals through the v6a scene and the Feed A/B v2 scene gave identical kills, food, payouts, hits, Albi HP and every enemy position each second.

Recording: `docs/rt/v6a/albi_anim_v6a_b1f.mp4`, B1F at x1 at the 960×540 window size, with stills and a log in `captures/`. The recording uses two harness steps, listed in the log:
1. It nudged each stalled enemy 0.5 px into contact (see the first item under "Needs review").
2. It played the idles the random schedule hadn't reached yet at the end, so all six appear.

## Needs review
- **Pre-existing simulation stall (not changed here; presentation only).** An enemy that walks up to exactly its stop distance can stay a hair outside "contact" because of float precision. It never bites and just stands there. In the recording both the rat and the roach stalled until nudged. The same stall happens in the Feed A/B v2 build, since the simulations are identical. It makes the fights easier than intended.
- **Roach collapse vs corpse art.** The new 8D roach is smaller and browner than the older feeding corpse art (ground.png), so the crossfade reads as a swap. The pack leaves this choice to integration. Options: keep the crossfade, hold the collapse pose as the corpse until the grip, or get corpse art that matches the 8D roach.
- **Idle palette.** The idle master pose (Palette C hero) is shaded differently from the runtime feed body's idle frame (375 differing pixels, same silhouette and anchor). Starting and ending a variation is a small colour pop.
- **Attack timing.** The sim's bite lands when the attack clip starts. The clip's lunge peaks at frame 4 (about 0.25 s later).
- **Dodge is unused:** the simulation has no dodge event.
- **The new art is review art:** 8D sets and idles are review candidates, and the Sprout attack_v2 was a review candidate before (now picked at random).
