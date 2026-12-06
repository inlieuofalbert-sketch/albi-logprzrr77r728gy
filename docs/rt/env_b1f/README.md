# B1F environment update: single grate + fast overhead shadow (catalog 77.45)

Branch `env-b1f-shadow-v1` (from `anim-8d-idles-v1` = Feed A/B v2 + Anim v6a). Presentation only.

- Source pack: `docs/art/reference/env_b1f/Albie_B1F_Fast_Overhead_Shadow_Godot.zip` (preview GIF alongside).
- Replaced: `art/env_b1f_v6/floors/b1/00_architecture.png`, `01_floor.png`, `02_foreground.png`, `scripts/rt/integration/env_b1f_v6.gd`.
- Merge: the repo's env_b1f_v6.gd had no edits since c0a774a (asset integration v1); the pack's version differs only in the
  sunlight section (one grate, 0.24 s overhead silhouette, shared grate/floor UV projection). Reactions code is identical.
- Gameplay data untouched: `cfg.sun.patches_native` still lists two lit patches (left + old east). See open question.

Checks: `tools/rt/v6/env_b1f_checks.gd` (12/12 in both the v6a and v5ab scenes), v5 43/43, v5ab 33/33, v5ab2 35/35,
v6a 25/25, feed_v2 27/27. Capture: `B1F_overhead_shadow_gameplay.mp4` (`tools/rt/v6/record_env_b1f.gd`).
