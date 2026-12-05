# Rootvine corpse retrieval v5 (prototype)

Branch `rootvine-retrieval-v1`, built from `sprout-dock-v1` (e7e707d). This is a separate integration build. It has its own build folder and test save (`%APPDATA%\AlbiMustEat_Rootvine_v5`, `user://rt_v5_test/`).

Windows: `D:\MagicalGardener\builds\albi_rootvine_v5_windows\Play_Rootvine_v5.bat`

## What changed

- **Simulation (`scripts/rt/v5/rt_sim5.gd`, RtSim5 extends RtSim4).** The routed rootvine replaces RtSim3's radial grab and timed pull.
  - **Navigation.** An AStarGrid2D on the native 480×270 grid, with 8 px cells and no diagonals (the same setup as the range demo). Floor bounds and walls live in `data/rt_balance_v5.json → rootvine.nav`.
  - **Routes.** A route runs socket → that socket's staging grip → grid corners → corpse. The sim tries all three sockets (left, right, front) and keeps the shortest valid route.
  - **Range.** Reach is the routed length. Long Vine rank 0–3 gives 40 / 65 / 140 px; rank 3 is map-wide, so any corpse with a valid route can be reached.
  - **Corpse flags.** Corpses are flagged `ok`, `far` or `noroute` when they are killed and every 0.25 s after that.
  - **Meal phases.** extend (125 px/s) → grip (0.25 s) → drag → local → chew → gulp.
    - The drag runs at 32 px/s × the Quick Pull reel ratio, whatever the range, so a farther corpse takes longer to come back. The corpse's real position moves with the grip.
    - The local clip starts at frame 28 after a drag, or at frame 0 for a corpse already on a staging grip.
  - **Payout.** At local frame 55 (prey clear), `_pay_swallow` pays once and digestion starts. The rest of the clip, the chew (64 ticks, or 32 with Quick Chew) and the gulp (27 ticks) are visual.
  - **Interruptions.**
    - An enemy in bite reach holds the meal in any phase, as before.
    - If the corpse disappears, the meal is cancelled and nothing is paid.
    - `release_meal()` drops the claim before the swallow and leaves the corpse where the vine left it, so it can be claimed again and still pays once. Descending also releases the claim.
  - **Save/load.** The meal's route and progress, plus the corpse position, are saved.
- **View (`scripts/rt/v5/redesign_game5.gd`).**
  - **Long vine.** Drawn at runtime as one polyline (#25301b / #637a33 / #a0a247 highlight), so the same art works at every range.
  - **Corpse sprite.** Every routable corpse is drawn with its predicted socket's `ground.png`, so claiming it does not swap the art. That sprite moves with the grip.
  - **Handoff.** At the staging grip, the route's rear/prey/front atlases and the shared body/mouth take over at frame 28. The prey layer at frames 0–28 is pixel-identical to `ground.png`, so the corpse does not jump and is not drawn twice.
  - **After the clip.** The closed-mouth chew with the cheek bulge (normal or quick), then the gulp poses, then settle (presentation only; a bite cuts it short). The original bite on feed runtime v2 is kept whenever Albi is not in the clip.
  - **Walls.** Two stand-in rubble walls on B1F (the range demo's blocks) give the vine something to route around.
- **Small v3 change.** `_chew_label()` hook, so v5 can turn off the old "chew" label now that chew art exists. v3 checks still pass (54/54).
- **Test keys (review build only).**
  - V: cycle the Long Vine rank for free.
  - C: drop a test corpse (rat/roach alternately) at the mouse.
  - X: release the current claim.

## Checks

`tools/rt/v5/v5_checks.gd`: 43/43 (headless xvfb, opengl3 on llvmpipe). Regressions: v4 44/44, v3 54/54, v2 84/84, feed_v2 all pass.

## Provisional / open

- **Values.** Range values (40/65/140/map-wide), grow speed 125, drag speed 32, grip hold 0.25 s and the base rank-0 reach are all provisional, taken from the demo.
- **Collision.** Nav floor bounds and the two rubble walls are hand-placed stand-ins until floors ship real collision data. Enemies walk through the walls. B2F has floor bounds only.
- **Art status.** Rat-left is approved. Rat-right, rat-front and the three roach routes are review candidates.
- **Holds look frozen.** A bite hold during the close-up clip or chew freezes Albi on that frame. There is no bite art during the clip.
- **Payout timing.** Payout moved earlier than in v3: frame 55 now comes before the chew, because of the art order.
- **Corpses with no route.** A corpse with no route keeps the v2 corpse pose and a "no route" label.

## Capture

`docs/rt/v5/albi_rootvine_v5_flow.mp4` (86 s, engine-rendered through the normal game scene at 60 fps, `tools/rt/v5/record_v5.gd`). It shows, in order:

- a local pickup;
- a far corpse rejected at rank 0 and rank 2, then retrieved map-wide around the rubble wall;
- two unreachable corpses;
- a drag held by a bite, then released mid-floor and re-claimed;
- all six close-up routes (rat and roach × left, right and front).

Stills are in `docs/rt/v5/captures/`, and the scenario log is `captures/record_log.txt`. The video is two takes joined: the route tour was recorded again after a front-route test corpse landed inside the wall padding.

The packed build's self-test (`--rt-selftest`) passed on Linux/llvmpipe. Nothing has been run on Windows yet.
