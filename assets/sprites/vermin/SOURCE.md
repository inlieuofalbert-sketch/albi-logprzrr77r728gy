# Vermin sprites

- Source: ChatGPT sprite sheet 2026-11-30 (`source/vermin_sheet_chatgpt_v1.png`, 3 rows × 4 frames: rat, roach, gnat swarm; side view facing right).
- Cut with `tools/strip.py` into 4-frame strips drawn 1:1 at 1080p: rat 36 px tall, roach 44 px, gnat swarm 46 px.
- Loaded by `scripts/actors/side_sprite.gd` from `scripts/surge/vermin.gd` (flips to face left when moving left).
- **The Rat King** (B1F boss): ChatGPT sheet 2026-11-30 (`source/rat_king_sheet_v1.png`, 2 rows × 4: stomp walk, bite/claw attack). Cut with `tools/boss_strip.py` into one 8-frame strip, 184 px tall (about 2× Will), frames 0–3 walk, 4–7 attack.
