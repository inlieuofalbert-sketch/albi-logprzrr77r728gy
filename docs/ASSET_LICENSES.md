# Asset register

Every asset in the game, where it came from, and the terms it's used under. **Required** for the Steam AI disclosure and before release.
Add a row whenever an asset is added or replaced. "AI" = generated with an AI tool.

> **Terms check (do before release, and whenever a tool's terms change).** The notes below record what each tool's own pages said when checked. They are not legal advice.
> - **ChatGPT (OpenAI):** check OpenAI's current Terms of Use for ownership of outputs.
> - **PixelLab:** its site says commercial use rights on all tiers, and that you keep ownership of what you create; it also requires following the Open RAIL-M licence (checked 2026-12-01).
> - **AI audio tool:** to be chosen; record its commercial terms here before using any sound.

## Sound in the game
| Asset | Source | Tool | Date | AI | Terms |
|---|---|---|---|---|---|
| `assets/audio/sfx_valve.wav`, `sfx_gulp`, `sfx_root`, `sfx_wave`, `sfx_tick`, `sfx_chime`, `sfx_hurt` | Synthesized from sine/noise waveforms by a Python script written by Claude | Python (numpy/wave) | 2026-12-02 | Code-generated, no samples | No third-party material; owned by the project |

## Music
None in the game. `data/music.json` is the register (decision 102): a track plays only when its rights record is cleared, with commercial use, a licence and a source. AI-generated experiments must name the tool, the plan that grants commercial use, and the date checked; check the platform's AI disclosure rules before release.

## Art in the game
| Asset (game file) | Source / original | Tool | Date | AI | Edits | Terms |
|---|---|---|---|---|---|---|
| `assets/environment/plates/plate_b1f_*`, `plate_b2f_*` (+ `_front`) | `plates/source/*_chatgpt_v1.png`, `*_floorfix_chatgpt_v1.png` | ChatGPT | 2026-11-30 | Yes | Seam fitting / floor fixes with `tools/seam_fit.py`; front layers cut | ChatGPT terms |
| `assets/sprites/vermin/rat.png`, `roach.png`, `gnat.png` | `vermin/source/vermin_sheet_chatgpt_v1.png` | ChatGPT | 2026-11-30 | Yes | Cut with `tools/strip.py` | ChatGPT terms |
| `assets/sprites/vermin/rat_king.png` | `vermin/source/rat_king_sheet_v1.png` | ChatGPT | 2026-11-30 | Yes | Cut with `tools/boss_strip.py` | ChatGPT terms |
| `assets/sprites/plants/cactus.png`, `seed_bulb.png`, `thorn_vine.png` | `plants/source/plants_sheet_chatgpt_v1.png` | ChatGPT | 2026-11-30 | Yes | Cut with `tools/strip.py` | ChatGPT terms |
| `assets/sprites/plants/blood_drinker.png`, `acid_vat.png` | `plants/source/plants2_sheet_chatgpt_v1.png` | ChatGPT | 2026-11-30 | Yes | Cut with `tools/strip.py` | ChatGPT terms |
| `assets/sprites/plants/creep_bloom.png` | `plants/source/creep_bloom_sheet_v1.png` | ChatGPT (image supplied by Will) | 2026-11-30 | Yes | Cut by alpha into a 4-frame strip | ChatGPT terms |
| `assets/sprites/garden/grove_heart.png`, `creep_patch.png` | `garden/source/*_chatgpt_v1.png` | ChatGPT | 2026-11-30 | Yes | Shrunk with `tools/sprite_native.py` | ChatGPT terms |
| `assets/sprites/fx/*.png` | `fx/source/fx_sheet_chatgpt_v1.png` | ChatGPT | 2026-11-30 | Yes | Cut with `tools/strip.py` (glow mode) | ChatGPT terms |
| `assets/ui/kit/*.png` | `ui/kit/source/ui_kit_chatgpt_v1.png` | ChatGPT | 2026-11-30 | Yes | Cut into pieces | ChatGPT terms |
| `assets/ui/icons/skill_f1..f9.png`, `assets/ui/portrait_will.png` | Cut from `environment/concept/concept_surge_32bit_labyrinth.png` | ChatGPT | 2026-11-30 | Yes | Cropped | ChatGPT terms |
| `assets/ui/icons/res_*.png`, `icon_heart.png` | ChatGPT UI art (see `assets/ui/SOURCE.md`) | ChatGPT | 2026-11-30 | Yes | Cropped | ChatGPT terms |
| `assets/characters/will_v2/*` | `will_v2/source/will_sheet_chatgpt_v1.png` | ChatGPT | 2026-11-30 | Yes | `tools/side_sheet.py` | ChatGPT terms (old hero; to be replaced by Albie) |
| `assets/hex/block_floor_a.png`, `block_floor_b.png`, `block_pipe.png`, `block_puddle.png`, `block_grate.png`, `block_wall.png` | `assets/hex/source/floating_blocks_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Cut from the sheet, magenta removed, lined up on one canvas size | ChatGPT terms (placeholder until PixelLab) |
| `assets/hex/backdrop.png` | `assets/hex/source/backdrop_cistern_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | None | ChatGPT terms (placeholder until PixelLab) |
| `assets/hex/unit_blank.png`, `unit_brute.png`, `unit_spitter.png`, `unit_vat.png` | `assets/hex/source/units_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Cut from the sheet, magenta removed | ChatGPT terms (placeholder until PixelLab) |
| `assets/hex/unit_albie_idle.png`, `_bite`, `_tongue`, `_swallow`, `_hurt` | `assets/hex/source/albie_poses_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Cut, magenta removed, placed on one canvas with the roots lined up | ChatGPT terms (placeholder until PixelLab) |
| `assets/hex/unit_rat_s/m/l.png`, `unit_roach_s/m/l.png` | `assets/hex/source/pack_sizes_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Cut, magenta removed | ChatGPT terms (placeholder until PixelLab) |
| `assets/hex/root_hub.png`, `root_lr.png`, `root_diag.png`, `root_stump.png` | `assets/hex/source/roots_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Cut, magenta removed | ChatGPT terms (placeholder until PixelLab) |
| `assets/hex/icon_*.png` (9 icons) | `assets/hex/source/icons_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Cut, resized to 96×96 | ChatGPT terms (placeholder until PixelLab) |
| `assets/hex/fx_*.png` (8 effects) | `assets/hex/source/effects_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Cut, magenta removed | ChatGPT terms (placeholder until PixelLab) |
| `assets/characters/will/*` | Will's own project *The Mage's Journey* (character "Aren") | Will's own asset | n/a | Unknown: Will to confirm how Aren was made | Unchanged | Will's own |
| `art/vermin_variants_v1/vermin_appearance.gd`, `tools/rt/v5/vermin_variants_review/*` (rat / roach variant pack of 2026-12-06; original zip + preview GIF in `art/vermin_variants_v1/source/`) | ChatGPT art-production session: tint + length / girth profiles over the existing Rat 8D / Roach 8D art; review strips are copies of the existing 8D walk atlases | ChatGPT | 2026-12-06 | Yes | Installed unchanged; the game applies the profiles at draw time (no new pixels) | ChatGPT terms (prototype placeholders) |

## Concepts and references (not shipped in the game)
| File | Tool | Date | AI | Notes |
|---|---|---|---|---|
| `assets/hex/source/sewer_hex_blocks_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | First 2.5D block sheet; replaced the same day by the floating blocks |
| `assets/hex/source/mage_and_spells_sheet_chatgpt_v1.png`, `leyline_blocks_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Mage portrait with four spell icons, and leyline tiles; saved for later, not in the game yet |
| `assets/hex/source/albie_forms_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Albie's passive, battle and starved forms; saved for the parked modes idea, not in the game |
| `assets/hex/source/hive_plants_rest_action_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Six hive plants (Ripper, Melter, Bloodthorn, Crusher, Choker, Spore Puffer), resting and action poses; concept only, not in the game |
| `assets/hex/source/albie_cactus_cuteness_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Cute cactus Albie at five levels of cuteness; concept only, not in the game |
| `assets/hex/source/albie_cactus_expressions_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Cute cactus Albie, eight expressions; concept only, not in the game |
| `assets/hex/source/albie_cactus_six_kinds_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Cute cactus Albie, six kinds of cute (baby, sleepy, grumpy, chubby, shy, gremlin); concept only, not in the game |
| `assets/hex/heart_*.png` (4), `assets/hex/pot_*.png` (6), `assets/hex/clone_*.png` (6, the top of the pot sprites) | ChatGPT | 2026-12-02 | Yes | Cut from the Leyline Pot sheet (hearts) and the potted root-mat sheet (pots); in the hex test |
| `assets/hex/backdrop_mask.png` | Claude (made from `backdrop.png`) | 2026-12-02 | Yes | Mask for the water shader: red water, green waterfalls, blue light shafts |
| `assets/hex/source/leyline_pot_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Leyline Pot in four states (healthy, feeding, hurt, dormant); the board piece in the hex test |
| `assets/hex/source/root_heart_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Root heart board piece in four states; replaced by the Leyline Pot, not in the game |
| `assets/hex/source/albie_potted_expressions_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Cute cactus Albie in his pot, six expressions (content, hungry, fed, alarmed, asleep, smug) for the corner window; not in the game yet |
| `assets/hex/source/albie_potted_rootmat_expressions_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Potted Albie on a round root mat, six expressions; replaces the hanging-root version for the corner window; not in the game yet |
| `assets/characters/albie/concept/albie_root_quilt_design_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Round root-pattern quilt design to go with the plush; merchandise concept only |
| `assets/hex/source/albie_cactus_growth_stages_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Cute cactus Albie, five growth stages (seedling, bud, bloom, crown, elder); concept only, not in the game |
| `assets/characters/albie/concept/albie_cactus_plush_mockup_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | Plush toy mock-up of cute cactus Albie (Bloom stage), front, side and back; merchandise concept only |
| `assets/hex/source/sewer_hex_sheet_chatgpt_v1.png` | ChatGPT | 2026-12-02 | Yes | First, top-down hex tile sheet; replaced the same day by the 2.5D blocks |
| `assets/characters/albie/concept/albie_master_v1.png` | ChatGPT | 2026-12-01 | Yes | Albie's master sheet; reference for PixelLab |
| `assets/characters/albie/concept/albie_eye_options_v1.png` | ChatGPT | 2026-12-01 | Yes | Eye study |
| `assets/environment/concept/art_direction_B_light_from_above_v1.png` | ChatGPT | 2026-12-01 | Yes | Chosen art direction |
| `assets/environment/concept/style_test_A_*`, `style_test_C_*` | ChatGPT | 2026-12-01 | Yes | Rejected lighting tests |
| `docs/art/style_anchor_v1.png`, `style_anchor_v1_raw.png` | Engine screenshots (of the AI-made plates and sprites) | 2026-12-01 | Yes (contents) | Style anchor for `docs/ART_BIBLE.md` |
| `assets/environment/concept/concept_*`, `assets/environment/style_tests/*`, `assets/environment/sewer_f1_s1/captures/*` | ChatGPT (+ engine captures) | 2026-11-30 | Yes | Old Magical Gardener concepts and tests |

## Audio
| Asset | Tool | Date | AI | Edits | Terms |
|---|---|---|---|---|---|
| (none yet) | | | | | |

## Code and tools
| What | Source | Licence |
|---|---|---|
| Godot Engine 4.7.2 | godotengine.org | MIT (include Godot's licence text in the credits / about screen) |
| `scripts/`, `shaders/`, `tools/` | Written for this project (Will + Claude) | Project-owned |
| `assets/hex/icon_mage_heal.png` | `mage_and_spells_sheet_chatgpt_v1.png`, crop (690,190,1032,535) | ChatGPT | 2026-12-02 | Yes | Cropped, magenta removed | ChatGPT terms (placeholder) |
| `assets/render_test/*_pre.png` | Shrunk copies of `assets/hex/` sprites | Python (Pillow) | 2026-12-02 | Derived | Lanczos resize, hard alpha | Same as the source sprite |
| `assets/render_test/albie_pot_pre.png`, `albie_pot_v2size_pre.png`, `backdrop_960.png` | Composited and shrunk from `heart_healthy`, `clone_content`, `backdrop` | Python (Pillow) | 2026-12-02 | Derived | Composite, Lanczos resize, hard alpha | Same as the sources |
| `assets/hex/v3/*` | ChatGPT deliveries of 2026-12-03 (originals in `assets/hex/source/inbox_2026-12-03/`) | ChatGPT; Python (Pillow) | 2026-12-03 | Yes | Magenta removed, idle loop's pot stabilised, Sprout and tiles scaled down, portraits reframed | ChatGPT terms (prototype placeholders) |
| `assets/hex/v3_2/*` | ChatGPT deliveries of 2026-12-03 afternoon (originals in `assets/hex/source/inbox_2026-12-03b/`) | ChatGPT; Python (Pillow, SciPy) | 2026-12-03 | Yes | Magenta removed or recoloured, specks removed, pot locked across moods, scaled to internal size | ChatGPT terms (prototype placeholders) |
| `assets/hex/v3_4/*` | ChatGPT B1F integration batch of 2026-12-03 evening (originals in `assets/hex/source/inbox_2026-12-03c/`); per the specs, procedurally drawn or derived from earlier accepted sprites, no paid generation | ChatGPT; Python (Pillow, SciPy) | 2026-12-03 | Yes | Native atlases copied unchanged; character strips magenta-cleaned, scaled to accepted sizes, pots locked, icons split | ChatGPT terms (prototype placeholders) |
| `assets/hex/v3/title_study_backdrop_v1.png`, `title_study_masks_v1.png`, `upstairs_albie_idle_nomat_v1.png` | `title_study_concept_simple_v3.png` (ChatGPT, approved by Will 12/3) and the approved idle loop | ChatGPT; OpenCV inpaint; Python | 2026-12-03 | Yes | Painted Albie inpainted out; masks derived; root mat masked out of the idle loop | ChatGPT terms (prototype) |
| `art/albi_*_v1`, `art/albi_mouth_entry_v2` (feeding packages of 2026-12-05; originals in `docs/art/reference/feed_v2/`) | ChatGPT art-production session: PixelLab motion (rat/roach struggle 962aad88, binding vine 7677d150, rat walk 0a155064 and settle 36e1a301, roach walk/struggle) reused and locally assembled (paths, masks, holds, bite retiming) | PixelLab; ChatGPT; Python | 2026-12-05 | Yes | Installed unchanged | PixelLab and ChatGPT terms (prototype, review candidates) |
| `art/albi_feed_runtime_v2/*` | Derived from the packages above: 24-pose prey libraries, offset tables, corpse mouth-entry frames | Python (Pillow, NumPy) | 2026-12-05 | Derived | Recomposed from supplied pixels, no drawing | Same as the sources |

## Fonts
| What | Source | Licence |
|---|---|---|
| `albi_photo_hud/fonts/RobotoCondensed-Variable.ttf` | Google Fonts (Roboto Condensed) | SIL OFL 1.1 (`RobotoCondensed-OFL.txt`) |
| `albi_photo_hud/fonts/DejaVuSansCondensed-Bold-arrows.ttf` | Subset of DejaVu Sans Condensed Bold (arrows U+2190–2199, triangles U+25B2–25C5, ✓✕ U+2713–2717), made with fontTools `pyftsubset` on 2026-12-06 as the HUD's fallback for symbols Roboto lacks (the web build has no system fonts) | Bitstream Vera / DejaVu free licence (`DejaVu-LICENSE.txt`) |
| `albi_photo_hud/art/unit_upgrade_panel.png` | 77.66: the unit-upgrade pop-up's paper. Built in code (PIL, 2026-12-06) by tiling the Sprout Care card's own border, corners and paper fill from `Selected_HUD_Art_480.png`; no new art was generated | Same as the source HUD art (ChatGPT-made `albi_photo_hud` pack, see its row) |
| `art/env_three_floors_v1/floors/b4/*` (B4F Sluice Foundry stand-in) | 77.69b: a per-colour recolour of the B2F Old Stone Vault layers (`floors/b2`), made on 2026-12-06 with `tools/art/recolor_floor.py` recipe `foundry` (charcoal stone a step darker, rust pushed to oxidized orange, ivy to dead rust-brown leaves, teal glints to embers). Every source colour maps to one output colour; no pixels added, no new art generated. Parameters in `floors/b4/SOURCE.json` | Same as the B2F pack it is derived from (see the env_floors row) |
| `assets/ui/loading/albi_loading_screen_v1.png` (boot splash / loading screen, 1672×941) | 77.71: made by Will with ChatGPT image generation from the loading-screen prompt (2026-12-06), supplied in chat; used unedited. Original kept at `assets/ui/loading/source/albi_loading_screen_chatgpt_v1.png`. Shown by Godot's boot splash (stretch Keep, filtered, dark #05080a background) and as the web build's `index.png` | OpenAI terms for generated images (user owns the output); AI-generated, include in the Steam AI disclosure |
| `art/goddot2_kit_v1/source/*` (Goddot2 Sewer Kit part 1: structure, props, flames, light/shadow masks) | 77.72: made by Will with ChatGPT image generation, Drive `/goddot2/Goddot2_Sewer_Kit.zip` (2026-12-07). Game-ready copies in `native/` by `tools/art/goddot2_prep.py`: crop, box-downscale ÷3.83 (one flagstone = 64 px), hard alpha, canal water cut out (water is a shader); no pixels drawn | OpenAI terms for generated images (user owns the output); AI-generated, include in the Steam AI disclosure |
| `art/goddot2_kit_v1/source_part2/*` (Goddot2 Sewer Kit part 2: cracked / damp / patched masonry, canal variants, drain / lantern / brazier / crate variants) | 77.72: Will, ChatGPT, Drive `/goddot2/Goddot2_Sewer_Kit_Part_2.zip` (2026-12-07). Same processing as part 1 | Same as part 1 |
| `art/goddot2_kit_v1/source_part3/*` (Goddot2 module sheets: floor tiles / variation / patches, seamless ground textures, north wall modules + props, west-east wall runs, south cut-aways, canal channel modules, checkpoint gates, narrow corridors, floor drains / grates / hatches, bridges + catwalks, floor decals 1-2, wall decals, soft floor overlays) | 77.72-77.73: Will, ChatGPT from the prompts in `docs/reference/map/goddot2_chatgpt_prompts.md`, Drive `/goddot2/*.png` (2026-12-07). Sliced losslessly (exact 4 px grid → every 4th pixel) by `tools/art/goddot2_slice.py` into `native3/`; magenta water areas become `__water` masks; soft overlays box-downscaled with premultiplied alpha by `tools/art/goddot2_soft_overlays.py`; no pixels drawn | Same as part 1 |
| `art/map_b1/*` (grid / flow / zone data textures, overview) | 77.73: generated data, not art: `tools/map/build_sewer_b1.py` traces Will's locked map `docs/reference/map/sewer_city_map_locked_v1.png` (Will, ChatGPT) into cells, water flow, ground zones and tiers | Data derived from Will's map |
| `art/goddot2_kit_v1/source_part3/sewer_dressing.png`, `sewer_life.png`, `sewer_life_emission.png` (pipes, storage, trash; glowing mushrooms + luminous moss with emission sheet, ivy, snail / beetle / moth / slugs) | 77.75: Will, ChatGPT, Drive `/goddot2` (2026-12-07; mushrooms redrawn on request). Sliced losslessly by `tools/art/goddot2_slice.py`; the emission sheet is cropped with the life sheet's boxes into `<name>__emit.png`; no pixels drawn | Same as the Goddot2 kit rows |
| `art/goddot2_kit_v1/source_glow/*` (Goddot2 Sewer Glow: Plants / Emission / Halo atlases + Will's 6 s pulse script) | 77.76: Will, ChatGPT + its Godot sample, Drive `/goddot2/Goddot2_Sewer_Glow.zip` (2026-12-07). Emission cells sliced to `<plant>__emit.png`, halo cells box-downscaled (premultiplied) to `<plant>__halo.png`; the map uses the same 6 s cosine pulse with 0.63 rad stagger | Same as the Goddot2 kit rows |
| `assets/ui/loading/albi_loading_screen_v2.png` (boot splash / loading screen, 1672×941: Albi in the grate light with rats and roaches, title + loading bar) | 77.80: made by Will with ChatGPT image generation (2026-12-07), supplied in chat; used unedited. Original at `assets/ui/loading/source/albi_loading_screen_chatgpt_v2.png`. Replaces v1 as the boot splash and the web `index.png` | OpenAI terms for generated images (user owns the output); AI-generated, include in the Steam AI disclosure |
| `art/ant_worker_v1/*` (ant worker 8-direction walk, 16×16 frames, pivot 8,10) | 77.80: Will, ChatGPT, Drive `Albi_Ant_Walk_8D.zip` (2026-12-07); native atlas used unedited, magenta 4× sheet + preview kept in `source/` | Same as the Goddot2 kit rows |
| `assets/ui/loading/albi_loading_screen_v2_clean.png` | 77.80: the v2 loading art with its painted LOADING text + bar removed (OpenCV inpaint of that corner only), because the game now draws a real progress bar there (`scenes/rt/v12/LoadingScreen.tscn`) | Same as v2 |
| `art/plant_concepts_v1/*` | 77.79: Will's plant-forms concept sheet (ChatGPT) cut into six figures + box-downscaled gameplay-size TEST sprites; the Ant Nursery test sprite stands in for the nursery until its animation set exists | Same as the concept sheet |
| `art/sprout_forms_v1/*` (grown-sprout evolutions: Needle / Thorn / Seed, Fan Needle / Sap Lobber / Piercing Burr, Bristle / Shield / Anchor, Mender Bloom ready / casting / recharging) | 77.81: Will, ChatGPT canvases in Drive (Albi_Shooters_Core_Dual_Hand_Cannons, Albi_Shooters_Specialist_Dual_Hand_Cannons, Albi_Tank_Evolutions, Albi_Healer_Plant; 2026-12-07), originals in `source/`. Cut by `tools/art/sprout_forms_cut.py`: magenta keyed + despilled, box-downscaled 1/14 with hard alpha. Single front-view stand-ins for the playtest, not animation sets | OpenAI terms for generated images (user owns the output); AI-generated, include in the Steam AI disclosure |
| `art/albi_split_maw_v4/*` (Mukbang Mode: Albi Split Maw, green rim v4 — foundation, inner mouth, lower jaw, upper jaw, 144 frames) | 77.83: Will, Drive `Albi_Split_Maw_Green_Rim_v4.zip` (2026-12-07), used unedited; composite + preview GIF in `source/` | Same as the Albi feeding packs (see their rows); AI-assisted, include in the Steam AI disclosure |
| `art/goddot2_kit_v1/source_fx/*` → `fx/` (Goddot2 Magic Lanterns: wall / pedestal / hanging lantern lit + unlit with emission, street grate; Goddot2 Effects Kit: sewer particles, blood hit / droplets / splats / drag smear, water ripple + blood diffusion + daylight + falloff maps) | 77.84: Will, ChatGPT, Drive `/goddot2` (2026-12-07). Sliced losslessly (every 4th pixel) by `tools/art/goddot2_fx_slice.py`; maps used as-is | Same as the Goddot2 kit rows |
| `art/meal_flow_v1/*` (ant meal delivery: pickup / loaded backward walk / set-down × 8 directions; prey state overlays: fresh / frozen / 3 thaw / 3 spoiled for rat + roach left / right / front floor poses; meal sorting icons: Feed Albi / Alternate Digestion / Spoiled; root link sever + reconnect splice, golden supply pulse, backup flower-maw 16-pose meal; Albi Mukbang reactions: cheek-puff chew, bad-meal side-eye, seconds peek, "Crunch!" / "Seconds?" pop-ups) | 77.86: Will, Drive folder `1_LZIeiuIVviTfXxP24UCZr92KSQ0Tkrz` (`Albi_Ant_Meal_Delivery.zip`, `Albi_Prey_State_Overlays.zip`, `Albi_Meal_Sorting_Icons.zip`, `Albi_Root_Link_and_Backup_Mouth.zip`, `Albi_Mukbang_Reactions.zip`, 2026-12-08); native atlases, READMEs and atlas_regions.json used unedited | Same as the Albi feeding packs; AI-assisted, include in the Steam AI disclosure |
| `art/ui_pinwheel_v1/*` (Unit Pinwheel kit: five petal states, arc track / fill, level badge, round buttons, tooltip frame, floor ring, 14 icons) | 77.88: Will, Drive `Albi_Unit_Pinwheel_UI_Kit.png` (2026-12-08), 1536×868 source in `source/`; #FF00FF keyed and reduced 4:1 nearest to the 384×217 native atlas (every 4×4 block verified uniform); regions in `pinwheel_regions.json` | Same as the Goddot2 kit rows (ChatGPT, user owns the output); AI-generated, include in the Steam AI disclosure |
| `art/ui_ivy_v1/*` (ivy board corners) | 77.89: cut from Will's B1F UI mockup (Drive `Albi_UI_Ivy_Preview.html` / `Albi_UI_Ivy_Screens.png`, 2026-12-08), board-fill pixels keyed out; the mockup screens kept in `source/` as reference only | Same as the pinwheel kit |
