# Asset integration build v1 — report
December 5, 2026 · branch `integration-assets-v1` · scene `res://scenes/rt/integration/IntegrationGame_v1.tscn`
Manifest, hashes, conflicts and change log: `docs/rt/ASSET_MANIFEST_INTEGRATION_V1.md`.

## What changed on screen
- **B1F**: environment v6 as the lighting reference: v6 plates and crack patch, two overhead grate pools with decorative footstep shadows (B1F only), pinned ivy, oval puddles, dry rubble, crack greens, optional surface roots (F3). Albi's cell is fully shaded.
- **B2F**: Three Floors "Old Stone Vault" plates, no sun.
- **Albi**: the approved feed body with feed runtime v2 driving all five tracks in the real game: mouth entry, animated hold, defensive bite on every `albi_bite`, phase-continuous resume, chained meals.
- **Rats and roaches**: approved walk cycles; corpses use the feed's corpse pose, so the claim causes no sprite swap.
- **Kept legacy** (no approved replacement): plants and sprouts, needles and plant effects, big/drain rats and drain beetles, the garden clone, Albi idle.
- **Keys**: F2 switches to the main-branch look (before/after), F3 surface roots, F4 junction background + approved stone lip.

## Test results
**Automated, run in this session**
| Suite | Result | Output |
|---|---|---|
| `scripts/rt/rt_play_checks.gd` (gameplay regression) | 0 fails | `integration_v1/regress_rt_play_checks.txt` |
| `tools/rt/feed_v2/feed_v2_checks.gd` (77.5 acceptance) | 27 ok, 0 fails | `integration_v1/regress_feed_v2_checks.txt` |
| `tools/rt/junction/junction_feed_checks.gd` | 0 fails | `integration_v1/regress_junction_feed_checks.txt` |
| `tools/rt/integration/integration_checks.gd` (new, rendered under xvfb) | 30 ok, 0 fails | `integration_v1/integration_checks_output.txt` |

The integration checks cover: every texture loads at the expected size; Albi's cell never touches a sun pool (static, plus every frame of three 90-second runs); water and rubble never overlap and each stays inside its v6 placement mask; reactions are delayed by distance, stay local (150 px), and return to rest within 2 s; three seeds give the same food, payments, kills, waves and HP as the main-branch scene (one seed's run was one 1/60 s step shorter on its first frame, which is allowed); every body is paid exactly once; and shifting the environment clock (footstep shadows, ivy, puddles) does not change the simulation.

**Engine-rendered inspection** (Godot 4.7.2 movie maker, 1920×1080 canvas, so native ×4; `_2x` files are an exact nearest ×2 of native, `_native` files are 480×270):
- Rat and roach meals, including three interrupted feeds. A test harness drops a live roach or rat beside Albi at feed frame 8, so he holds, bites and resumes: `feed_*` stills and `feed_rat_roach_interrupted_90s_2x.mp4`. The feed log is in `feed_recording_log.txt`.
- A wave-6 swarm (12 prey) with projectiles: `busy_wave6_*`.
- Sun and footstep shadows, plus ivy, puddle and rubble reactions. The impacts are scripted (presentation only): `b1f_*` stills and the 15 s clip.
- B2F with no sun. The harness marked B1F cleared to skip the trial: `b2f_*`.
- Before/after against the main-branch look at the same frames, plus the junction background + lip A/B: `before_*`, `junction_*`, `before_after_albi_crops.png`.
- The exported pack ran its self-test on Linux (`ok: true`, nearest filtering, 960×540).

**Not done:** human playtesting. The Windows build was not launched on Windows in this session.

## Build
`builds/albi_integration_v1_windows/` on the PC: `AlbiMustEat_Integration_v1.pck` (4.9 MB, exported by Godot 4.7.2) plus `Play_Integration_v1.bat`. The bat reuses the stock Godot 4.7.2 Windows exe already shipped in `builds/albi_realtime_v1_windows/`, copying it once to the matching name. Run the bat. The window opens at 960×540 (exact 2×) and can be resized or maximised.
Add `-- --rt-selftest` to the exe for the unattended self-test, which writes `selftest_*` beside the exe.

## Blockers and open items
1. **Stone lip vs crack patch**: needs a revised lip/fissure occlusion layer. v6 mode runs without a lip; F4 shows the approved lip on its own background.
2. **Sun pools vs the sunlight test's 3 placeholder patches**: open gameplay question. The sunlight test is not merged.
3. **Still open, not resolved here**: mouth arbitration (Albi vs Gulper), live vs corpse capture, the wave-stall rule.
4. **Art pending**: irregular puddles; side walls and pipes; scale review; B2F water, foliage and lamps engine effects; Albi idle; plant, projectile and other vermin art; a revised lip.
5. **Readability notes**:
   - The HUD top bar covers both grate openings at y 3..16.
   - drain_beetle is swallowed with the rat feed kit.
   - Nearest filtering roughens HUD text slightly at 960×540.
   - Big rats feed at the standard rat size.
