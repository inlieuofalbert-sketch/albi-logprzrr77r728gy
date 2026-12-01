# Effect sprites

- Source: ChatGPT effects sheet 2026-11-30 (`source/fx_sheet_chatgpt_v1.png`, 4 rows × 6 frames).
- Cut with `tools/strip.py ... soft` (glow mode: dark halo removed, alpha = brightness; only blobs centred in each cell kept), drawn 1:1 at 1080p:
  hit_spark 64 px, spell_burst 96 px (scaled by spell radius), seed 40 px (projectile, faces right), leaf_heal 84 px.
- Played by `scripts/fx/fx.gd` (Fx.play / Fx.projectile); damage numbers are Label3D, also in Fx.
