# Plant sprites

- Source: ChatGPT sprite sheet 2026-11-30 (`source/plants_sheet_chatgpt_v1.png`, 3 rows × 4 frames, side view facing right).
- Cut with `tools/strip.py` (drawn 1:1 at 1080p): thorn_vine 92 px, seed_bulb 80 px, cactus 76 px (concept proportions next to the 92 px Will).
- Frames: vine & bulb = 1–2 idle, 3–4 attack (whip / seed spit); cactus = 4-frame idle wobble.
- Mapping in `scripts/world/garden_plant.gd` (PLANT_SPRITES): cactus_brute → cactus, needle_spitter → seed_bulb, flesh_eater → thorn_vine. Blood-drinker and acid vat come from the second sheet (see below).
- Second sheet (`source/plants2_sheet_chatgpt_v1.png`, 2 rows × 4): blood_drinker 92 px → `blood_drinker`, acid_vat 84 px → `acid_vat`. Frames 1–2 idle, 3–4 attack (slurp / acid spray).
- **Creep Bloom** (the plant that spreads the garden zone): ChatGPT sheet 2026-11-30 (`source/creep_bloom_sheet_v1.png`, 1 row × 4: breathing idle with a pulsing glow). Cut by alpha into a 4-frame strip, 62 px tall (`creep_bloom.png`).
