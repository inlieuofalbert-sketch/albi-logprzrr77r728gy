# Feed runtime v2: mouth entry, animated holds, body bite, phase-continuous resume

Branch `feed-runtime-v2`, December 5, 2026. Implements the presentation work in catalog section
"77 HANDOFF — December 5, 2026 — Feeding animation implementation" (77.1-77.6). Isolated: no rule,
balance, food-timing or existing-file change. V2, V3.4, the v1 junction kit and its test are untouched.

## What was installed

Seven packages from Drive `04_inbox_from_chatgpt`, originals kept as zips in `docs/art/reference/feed_v2/`
(SHA-256 in the table below). Atlases, SpriteFrames, manifests and validation files are installed unchanged
at the `res://art/<name>/` paths the supplied `.tres` files expect; per-frame PNG folders, contact sheets and
preview videos stay in the zips.

| Package | Installed at | Zip SHA-256 |
|---|---|---|
| albi_continuous_feeds_v1 (PRIMARY) | `art/albi_continuous_feed_v1/` | `b85e63ab67f3ae2db21325561e8fd124e1512d0740816fa326f779ac8c5f133c` |
| albi_binding_vine_feeds_v1 | `art/albi_vine_feed_v1/` | `531388dec658bc91facf2c412441e12c563f538050fe7280332df5bf97ad4eb8` |
| albi_vine_holds_v1 | `art/albi_vine_hold_v1/` | `a2fdda488bd451d595801661de02b6ad97d160f3f190f3a71439de8933204a03` |
| albi_defensive_bite_v1 | `art/albi_defensive_bite_v1/` | `3b987a73e49700d5ccf699dcb43de865b051ccc27ee395685e3219ee9fc1819d` |
| albi_mouth_entry_v2 | `art/albi_mouth_entry_v2/` | `10399fddca87b7591ea4ff7def9a9a0ed190926328fc821d30e5e5e3624eb3ee` |
| albi_rat_approach_v1 | `art/albi_rat_approach_v1/` | `738595125330ba97fbb5cb7fdf6ac763b031a102315abc6a99bac76f817dd660` |
| albi_roach_v1 | `art/albi_roach_v1/` | `ff601b72caac5ceaaa08d944be0c7c0c15468a9ea2c5ec3868c69b6c2b018c6e` |

Import: lossless (compress mode 0), no mipmaps; every sprite forces nearest filtering; native 480 x 270 at
x2 in the 960 x 540 viewport (x4 at 1080p).

Derived (recomposed from supplied pixels only, `tools/rt/feed_v2/build_feed_v2_assets.py`):
`art/albi_feed_runtime_v2/` holds the 24 prey poses per species (from the hold atlas), the prey offset per
feed frame and phase (verified pixel-exact against all 51 authored prey frames 0-50, both species), and
four corpse mouth-entry frames per species (fixed corpse pose clipped to the authored entry frame's visible
prey pixels).

## How it runs

`FeedV2Runtime` (presentation only) keeps the three things 77.4 separates:

1. simulation state: read by `FeedV2Bridge` from RtSim (swallow progress, paused swallow, `albi_bite`
   events, payment). The bridge never writes to the simulation.
2. feed position `f`: follows the simulation's swallow progress; frame 55 appears on the pay tick only.
3. phases: prey phase (mod 24) and vine phase (mod 32), never reset.

Draw order back to front: body / rear / prey / front / mouth_front, then the existing stone lip. One body
sprite; the 24-frame defensive bite replaces the body track. A sixth slot, `prey_back`, sits behind the body
and is used only while a corpse that lay behind Albi slides out from behind him.

Holds (the simulation pauses the swallow while Albi bites an enemy in reach):

| Where the meal is when the hold starts | What is shown |
|---|---|
| lead-in (before frame 0) | corpse waits where it is; body bite plays |
| capture, frames 0-25 | capture continues to the grip (26), then the animated hold loop |
| grip, frame 26 | animated hold loop (vine phase continues, live prey keeps struggling) |
| pull, frames 27-39 (body still idle) | eases back along the authored pull, one frame per tick, to the grip, then the loop |
| mouth open, frames 40-54 | **uncovered**: frame held, vine frozen, no bite shown (live prey still struggles) |

Resume: if the presentation is ahead (it finished the grip), the loop keeps playing until the simulation
catches up, then the pull runs 1:1. If it is behind (after an ease-back), it catches up linearly and reaches
frame 54 exactly when the simulation does (at most two feed frames per tick). The pull continues on the
authored vine branch whose phase is nearest the running vine phase: the unbroken feed (phase f+24) or the
continuous demo's resume path (phase f+8). The prey and grip stay exact; the vine phase can step by up to
8 of 32 phases once at the resume.

Corpses: the current rules only swallow bodies, so gameplay always uses a fixed corpse pose (no live
struggle). Live struggle is available in the replay as an illustrative demo only.

Real-position capture: the composed prey starts at the real body's position and slides to the grip start by
feed frame 8 (at most 4 native px per tick). Bodies right of the lane pass in front of Albi's base below his
face; bodies behind him move left behind his body (drawn on `prey_back`) before coming round.

Chained meals: when the next meal is claimed during the recovery, the recovery (gulp, vine retraction) is
compressed into the next meal's lead-in (at most 1.31x) so the old vine is gone before the new one emerges;
11-14 of the 14 gulp frames stay on screen. Full idle after the last meal.

Approach handoffs (replay, live demo): the Dec 4 rat settle ends on the old feed's frame 0, which is 2 px
left and 1 px down from the Dec 5 feeds' frame 0 (204 px differ). Drawing the approach shifted by (2,-1)
makes the last settle frame pixel-identical to the new frame 0 (vine, root v2 and continuous). Roach: walk
phase 0 shifted by (-10,1) is pixel-identical to the roach feeds' frame 0. Walk phase is driven by distance
so the cycle lands on the handoff pose on arrival.

## Files

- `scripts/rt/feed_v2/feed_v2_runtime.gd`, `feed_v2_view.gd`, `feed_v2_bridge.gd`, `feed_v2_approach.gd`
- `scripts/rt/feed_v2/feed_v2_replay.gd` + `scenes/rt/feed_v2/FeedV2Replay.tscn` (keys 1-9 scenarios, L live,
  T species, V vine/root, C close-up, S slow, P pause, Right step, A anchors)
- `scripts/rt/feed_v2/feed_v2_test.gd` + `scenes/rt/feed_v2/FeedV2Test.tscn` (copy of the v1 junction test,
  fixed 60 Hz, only the feed presentation swapped)
- `tools/rt/feed_v2/feed_v2_checks.gd` (headless acceptance checks), `build_feed_v2_assets.py`,
  `find_feed_moments.gd`, `record_feed_v2_wave.gd`, `record_feed_v2_replay.gd`, `render_mouth_entry_sheet.gd`

## Evidence

Headless (Godot 4.7.2, Linux, no rendering; images composed in software from the imported textures):
`feed_v2_checks.gd` 27 ok, FAILS 0. Highlights: all 45 SpriteFrames parse; the runtime reproduces the 96
unbroken vine-feed frames and the 144-frame continuous demo pixel-for-pixel for rat and roach (hold of 48
ticks with one bite, pay on demo frame 103 = feed frame 55); holds at every position -17..54 x 4 lengths x
2 species x corpse/live pay once on the sim tick; simulation outcomes identical with visuals on and off
(seeds 3, 6, 11, 150 s). The v1 junction checks and `rt_play_checks` still report FAILS 0.

Visual (engine render, Linux xvfb, OpenGL3 software renderer, movie maker at fixed 60 fps): replay of all
scenarios at 1x and close-up, seed 9 gameplay window 44-60 s at 1x plus an enlarged crop, and an
engine-rendered mouth-entry sheet (frames 47-56, rat/roach, vine/root, corpse/live) at gameplay size and
enlarged. Not done: Windows render, hands-on play.

## Open and uncovered

- Holds with Albi's mouth open (feed frames 40-54): frozen frame, no bite. Needs position-specific hold art
  or a mouth-busy rule decision. In 12 seeds x 240 s this happened twice (seeds 9 and 12).
- A defensive bite already playing is cut when the meal needs the mouth (frame 40+ or payment).
- Catch-up after an ease-back can skip a feed frame per tick (largest prey move 5.1 native px in one tick).
- Vine phase steps up to 8 of 32 phases once when a pull resumes; ease-back plays the vine backwards.
- Corpse pose is the gripped pose held still: there is no limp-corpse art. The gameplay corpse sprite swaps
  to the feed pose at the claim.
- Live capture rules, the roach stride (16 px per cycle is provisional) and the root style's hold (no art:
  root frozen while held) remain open. Piercing roots are not integrated.
