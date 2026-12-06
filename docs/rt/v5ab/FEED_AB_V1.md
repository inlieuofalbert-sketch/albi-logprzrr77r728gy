# Feed A/B v1: v5 feed vs Polite Little Diner (77.41)

Branch `feed-ab-pld-v1`, built from `rootvine-retrieval-v1` (d96572e, the §77.39 baseline). This is an isolated build.

- Windows launch: `D:\MagicalGardener\builds\albi_feed_ab_v1_windows\Play_FeedAB_v1.bat`.
- Test save: `%APPDATA%\AlbiMustEat_FeedAB_v1` (repo test paths are under `user://rt_v5ab_test/`).

## What it is
- **One simulation, two presentations.** RtSim5 gets a feed profile: `v5` (the default and unchanged) or `pld`. A meal keeps the profile it was claimed with. F7 switches the profile for the next grab, and a label under the HUD shows which one is active.
- **What both profiles share:** claim, routing, map-wide reach, bite holds, release, cancel, digestion (2.5 s from the payout), the single payout and save/load.
- **The only per-profile values:** close-up clip length, handoff tick, the art's prey-clear tick (= the payout), and the chew/gulp beat lengths.
- **Profile `pld`** follows the pack's score exactly (`scripts/rt/v5/pld_score.gd`, checked frame for frame against `timing.json`):
  - Ticks 0–17: the rootvine wraps the corpse (route frames 0–28). A dragged corpse is handed off at tick 17 (frame 28), the same staged pose as v5. A corpse already on the staging point plays from tick 0.
  - Ticks 18–65: the slow, limp pull. Ticks 66–71: a pause. Ticks 72–89: open, hold and snap with the mouth track on.
  - Tick 81 (route frame 55): the prey is clear, and the payout happens once.
  - Then the pack's own cheek bump (7 normal_chew poses) and gulp (6 poses), each played once. There's no v5 chew, gulp or settle after them.
  - Quick Chew shortens the cheek bump to 4 poses (v5: chew 64 → 32 ticks).
- **The art is identical to the v5 pack** (byte-identical files), so the difference is purely timing.
- **Rat-left is the authored route.** Roach and the other sockets reuse the same score on their own atlases, for review only.

## Verified (headless xvfb, Linux/llvmpipe; nothing run on Windows)
`tools/rt/v5/v5ab_checks.gd`: 33/33. Each item below was checked under both profiles:
- **Local pickup**, rat-left and roach-left:
  - one payout, at the profile's prey-clear tick (55 / 81);
  - the prey is drawn overlapping the open mouth while the mouth track is on, and never after the payout;
  - each beat plays exactly once.
- **Map-wide pull around an obstacle:** a rat-left pull around the front rubble wall. The route and the dragged corpse stay clear of the wall, the corpse still visibly enters the mouth, and it pays once.
- **Interrupted grab:**
  - a bite holds the drag, which then resumes;
  - releasing pays zero and leaves the corpse where the vine dropped it;
  - when it's grabbed again, it pays exactly once.
- **Save/reload mid-grab:** restores the drag, the corpse position and the meal's profile (even when the other profile was active before loading), then pays once.
- **Other checks:**
  - Quick Chew lengths are correct, and digestion is unchanged.
  - F7 only affects the next claim.
  - 2.5 min of continuous B1F at normal speed with plants attacking: 51 plant bites, 18 meals per profile, no double payment.
- **Regression:** `v5_checks` still pass 43/43 with the profile refactor (the default profile is v5).
- **Recording:** `docs/rt/v5ab/albi_feed_ab_side_by_side.mp4` (A left, B right). Both takes use the same seed and script, at x1 with three Sprouts attacking. Stills and logs are in `captures/`.
- **Readability numbers** (`readability_numbers.txt`, 3 seeds × 2 min): the same meals and the same bites in both profiles.
  - Albi's body is in a feeding pose 40–45% of the time in v5 vs 17–19% in PLD.
  - Bites that land while a feeding pose hides the bite art: 3–37% in v5 vs 0–17% in PLD.

## Notes and open questions
- **Payout timing differs per profile:** PLD pays later after the handoff (64 ticks vs 27), because of its slow pull.
- **Released corpses can rot:** in the recordings Albi kept eating closer corpses, so a released far corpse lay on the floor; in one earlier run it rotted, unpaid. The rule is unchanged from v5.
- **Bite holds freeze the frame** during the close-up clip in both profiles.
- **Roach and non-left routes under PLD** are retimed reuse, not authored.
