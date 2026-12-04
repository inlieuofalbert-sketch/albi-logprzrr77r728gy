# Central sewer junction feed: integration v1 (2026-12-04)

Source: "Albi Must Eat — Approved Junction Baseline and Claude Integration Handoff" (Dec 4), kits
`albi_junction_feed_v1.zip` and `albi_junction_v1.zip` (originals kept unmodified in
`docs/art/reference/junction_v1/`). Engine: Godot 4.7.2 stable. No new art generated, no PixelLab credits used.

## What was built

| Piece | File |
|---|---|
| Native kit (atlases + SpriteFrames, unchanged) | `assets/rt/junction_v1/feed_v1/{rear,prey,front,body}_native_atlas.png`, `*_native.tres`, `manifest.json` |
| Environment (unchanged) | `assets/rt/junction_v1/junction_background_480.png`, `socket_foreground_480.png`, `placement.json` |
| Grip-drift fix (isolated copy) | `assets/rt/junction_v1/feed_v1/prey_native_atlas_gripfix_v1.png`, `prey_native_gripfix_v1.tres`, `prey_gripfix_v1_report.json`; generator `tools/rt/junction/make_prey_gripfix.py` |
| Four tracks on one clock | `scripts/rt/junction/junction_feed_clip.gd` (`JunctionFeedClip`) |
| Standalone replay | `scenes/rt/junction/JunctionFeedReplay_v1.tscn`, `scripts/rt/junction/junction_replay.gd` |
| Event bridge (read-only toward the sim) | `scripts/rt/junction/junction_feed_bridge.gd` (`JunctionFeedBridge`) |
| Isolated playable test | `scenes/rt/junction/JunctionFeedTest_v1.tscn`, `scripts/rt/junction/junction_feed_test.gd` |
| Checks and recorders | `tools/rt/junction/junction_feed_checks.gd`, `record_replay.gd`, `record_junction_wave.gd` |

Nothing outside these new paths changed. RtSim rules and `data/rt_balance_v1.json` are untouched; the v1
prototype build and every hex build are untouched.

## Import and placement

- Native map only: four 640 x 672 atlases, 8 x 12 cells of 80 x 56, frames 0-95 row-major, 60 fps, 1.6 s, no loop. The 320 x 224 working frames are not imported (kept inside the reference zip).
- Import: lossless, no mipmaps; nearest filtering on every node. The 960 x 540 art viewport is drawn at x2 into the project's 1920 x 1080 canvas (x4 native at 1080p). The close-up is x8 (x4 native at 960).
- Centered AnimatedSprite2D tracks at Albi's anchor (480,332), offset (-21,-10), scale 2. Order: background, rear, prey, front, body, foreground lip. The tracks never self-advance (speed_scale 0); one frame index drives all four.

## The existing feed action and the bridge

The current prototype's confirmed feed is Albi's swallow in RtSim: with nothing to bite, he claims a body within reach (reserved: no digestion, no other swallower), waits `swallow_time` 1.2 s and pays once in `_pay_swallow`. It is a swallow of a body Albi or a plant has killed; there is no live capture by Albi in the current rules.

Bridge: while the sim swallows, the clip frame is derived from the sim's own swallow progress with a 283.3 ms lead-in hold on frame 0, so frame 55 (the art's swallow) appears on exactly the tick the sim pays. Frames 56-95 play on sim time after payment, then exact idle. The reserved body is hidden from the normal drawing while the animated prey stands in. If the swallow ends without payment (Albi dies, body removed, reload), the clip cancels to idle immediately and nothing stays hidden.

## Stalled meals

In the existing rules, a prey entering Albi's reach pauses his swallow while he bites; the claimed body waits. Before this fix the clip then sat on frame 0 (a frozen extra rat in the left lane) for as long as the fight lasted (8 s in one seed-6 recording). The bridge now shows Albi idle and draws the real body normally while a swallow is stalled before the root has gripped (frame < 20). After the grip it holds the frame until the sim resumes. Presentation only; the sim is unchanged.

## Grip drift fix

The native prey frames are exact nearest /4 samples of the working frames. In the grip (frames 20-49) the struggle poses swing the rat's torso axis inside the coil. The fix rotates each working frame about the measured root/prey contact point so the torso axis follows a smooth linear path, then resamples exactly as the kit did. Torso-axis wobble about that path: 15.9 deg before, 5.7 deg after (measured on the final native frames). Contact offset stays within about 2 native px (native quantization). Frames 0-19 and 50-95 are unchanged. The clip uses the grip-fix copy by default and can switch to the approved baseline at any time (`use_prey_variant("")`, or G in the replay); the baseline files are unchanged.

## Open issues

- Root base and lip: in 68 of 76 frames the root base is flush with or tucked under the lip, but the lip overlaps only 23 root pixels in total and, during retraction frames 63-70, the root base floats 1 native px (2 viewport px) above it. Approved root art, not edited.
- Hold after grip: if Albi has to bite while the root already holds the prey (frames 20-54), the clip holds that frame (Albi frozen in a feeding pose) until the swallow resumes. Not seen in the recorded windows, but possible. Needs an art or rule decision (for example a bite overlay, or letting the root keep pulling).
- Back-to-back meals cut the previous meal's 0.68 s tail (frames 56-95) when the sim starts the next swallow immediately.
- Body swallow versus live struggle: the prey track shows a live, struggling rat, but in the current rules Albi swallows a body. A live binding-root capture would be a rule change (needs approval).
- Position jump: the animated prey always plays in the fixed left-socket lane; the body it stands in for can lie anywhere within Albi's reach (120 ground units), so the rat visibly jumps to the lane when the feed starts. The planned entrance-and-approach art (left pipe to feeding range) is the natural fix.
- Other prey and plants in the isolated test use existing project sprites at a temporary non-integer scale; only the kit tracks are on the native grid. 1280 x 720 windows scale the 960 x 540 art by 1.333 (fractional); 1920 x 1080 is exact.
- No roach version yet; the kit's prey track is a rat.
