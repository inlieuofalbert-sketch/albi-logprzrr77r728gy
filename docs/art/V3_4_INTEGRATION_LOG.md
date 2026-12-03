# V3.4 visual integration test: asset acceptance and revision log

Date: 2026-12-03 evening. Written by Claude. Brief: "Consolidated Art Direction, Integration and Playtest Handoff" (18:11). Catalog section: "B1F art production consolidation and integration gate".

**Scope.** A separate scene draws the unchanged B1F game on the 35-degree environment plate V4, with the 12/3 integration art.
- Scene: `scenes/hex/HexFloor35.tscn`, script `scripts/hex/hex_floor_35.gd`. The script extends `hex_floor.gd` and only overrides drawing.
- **V2 is still the playtest baseline.** `hex_floor.gd` (the V2 board) is untouched. The playable board is **not migrated**.
- Build: `builds/albie_hex_v3_4_visual_test_windows`. The title's Play button opens the 35-degree scene in this build only, set by the project setting `albie/hex/play_scene`. The default is still `HexFloor.tscn`.

## Rules: presentation metadata only, outcomes unchanged
`scripts/hex/hex_rules.gd` now reports four things it already did silently, so the screen can show them:
- `bud`: a seedling was planted.
- `fed`: a seedling took a nutrient without growing yet.
- `block`: a plant's hit was fully absorbed by armour. This already happened before, with no visible effect.
- `defeat`: a pack was finished off. This is followed by the existing `meal` event.

`bite` and `acid` events now also carry the attacker type, its hex and the number lost. No value, order, target or outcome changed:
- All 66 rule checks and the three 10-run bot summaries are **byte-identical** before and after the change (diffed).
- The legacy v1 test: FAILS 0.

## Imported (34 files). Originals unchanged in `assets/hex/source/inbox_2026-12-03c/`; runtime copies in `assets/hex/v3_4/`
| Delivery | Status | Notes |
|---|---|---|
| `b1f_environment_plate_v4.png` | ACCEPTED for the visual test | **Registration:** the JSON hex outlines overlaid on V4 match exactly; the water mask agrees with the ledge outline 99.8% below y 96. Drawn 2x nearest. No grid, units or UI baked in. |
| `b1f_environment_water_mask_v1.png`, `b1f_water_edge_masks_proto_v1.png`, `b1f_lighting_masks_proto_v1.png` | ACCEPTED (data textures) | **Shader:** `shaders/b1f_plate.gdshader`. Only water pixels move, by whole internal pixels. The waterline never rises onto the board. **Tide:** brightens and livens the water (0-12 live), and the hovered pipe's forecast pulses. **Edge masks:** G is the ripple band, R a light contact shadow. **Lighting masks:** R is the leyline glow, after a real feed or heal only. G and B are already baked into V4 and not re-applied. |
| `b1f_root_links_proto_v1.png`, `b1f_root_territory_proto_v1.png` | ACCEPTED (proto) | **Links:** one per real root edge, at its midpoint, ordered by y then x. The connected or isolated row comes from `connected()`. **Severed row:** never drawn as a lasting state, because a cut root no longer exists in the rules. **Territory:** connected or isolated per rooted hex. |
| `b1f_root_growth_proto_v1.png` | ACCEPTED (proto) | Plays on `grow`, for each new edge, growing from the existing root. 0.28 s, then the normal link. |
| `b1f_root_sever_proto_v1.png` | ACCEPTED (proto) | Plays on `chew`, on the edges that really existed. 0.32 s, then the link is gone. Dimmed if the edge was already isolated. |
| `b1f_nutrient_pulse_proto_v1.png` | ACCEPTED (proto) | Replaces the old dots on the existing `meal` route (`_root_path` over live roots). No pulse without a route. |
| `b1f_clone_feed_proto_v1.png` | ACCEPTED (proto), re-cut | Scaled to the accepted clone size (0.2852) and shifted (2,2) px to match. **Pot rows are the accepted idle pot**, so the pot never jumps. Plays on swallow (`gulp` at the pot) with 60/60/60/60/80/80/90/90 ms timing. |
| `b1f_gulp_contact_proto_v1.png` | ACCEPTED (proto) | At Albie's mouth (source locator 140,130) on swallow, or on a plant eating live prey. |
| `b1f_seedling_emerge_proto_v1.png`, `b1f_seedling_feed_react_proto_v1.png` | ACCEPTED (proto) | At the accepted seedling scale; end frames are the accepted seedling pixels. **Emerge** plays on `bud`. **Feed react** plays on `fed`, and is skipped when the same feed transforms the seedling. |
| `b1f_offspring_transform_proto_v1.png` | ACCEPTED (proto) | The row is the species the rules produced (`burst`). Frames 0-3 use the seedling scale, 4-7 the species scale. The end frame is the accepted species sprite, so there is no pop. |
| `b1f_brute_guard_fx_proto_v1.png` | ACCEPTED (proto) | Brute's real hit on a pack, at contact. |
| `b1f_spitter_needle_fx_proto_v1.png` | ACCEPTED (proto) | From the real attacking plant to the real target pack, using the nearest of 6 headings. 0.12-0.22 s, then a hit. |
| `b1f_vat_acid_fx_proto_v1.png` | ACCEPTED (proto), splash row only | The Vat has no projectile in the rules (range 1), so only the splash row is used, on each pack it really hits. The glob row is unused. No puddle. |
| `b1f_enemy_hit_block_fx_proto_v1.png` | ACCEPTED (proto) | **Hit row:** real damage (partial pack loss, plant bitten, Albie bitten). **Block row:** the new `block` event (armour absorbed everything). It is rare in normal play and did not occur in the bot runs captured here. |
| `b1f_enemy_defeat_fx_proto_v1.png` | ACCEPTED (proto) | On `defeat` (a pack finished off by a plant). The last drawn pack sprite shrinks and fades for 0.32 s. Swallow uses the feed clip instead. |
| `b1f_nutrition_credit_fx_proto_v1.png` | ACCEPTED (proto) | At the pot when a plant-kill or live-feed meal's pulse arrives; capped at 0.9 s. Skipped for a swallow, which already has its own cue. |
| `b1f_tactical_hex_markers_proto_v1.png` | ACCEPTED (proto) | One marker per cell: 0 selection, 1 grab target, 2 threatened (a pack's actual plan attacks or chews here, or the cell is `gnawed`), 4 can grow a root (dimmed unless hovered), 5 invalid hover in grab mode. Index 3 (elevated warning) is unused: the rules have no such tier. |
| `b1f_tactical_intent_icons_proto_v1.png` | ACCEPTED (proto) | From `plan()`: move = arrow, attack Albie = tooth, attack plant = leaf/tooth, chew = broken root, plus the live damage number. Icons 4-7 are unused because markers cover them. |
| `b1f_hud_panel_proto_v1.png`, `b1f_hud_button_states_proto_v1.png` | ACCEPTED (proto) | 9-slice StyleBoxTextures (12 px) for every panel, button and the pipe ticket. **Button states:** normal, hover, pressed and disabled are used; selected is unused because buttons are not toggles. Text stays live. |
| `b1f_hud_resource_icons_proto_v1.png` | ACCEPTED (proto) | Split offline into `v3_4/icons/`. Used for nutrition, rat, roach, hive mana and mage mana. HP, tide and roots icons are unused. |
| `b1f_tide_segments_proto_v1.png` | ACCEPTED (proto) | 12 live segments. **Committed** fill shows the current tide; **preview** shows the hovered pipe; **threshold preview** shows when the pipe would fill the tide; **committed threshold** is the last cell during a wave. |
| `b1f_pipe_risk_icons_proto_v1.png` | ACCEPTED (proto) | In the pipe ticket beside the live risk label. Unknown is used if a pipe ever has no category. |
| `b1f_wave_water_ripple_proto_v1.png`, `b1f_wave_event_icons_proto_v1.png` | ACCEPTED (proto) | **Ripples:** 4, once on the real `wave` event, only at spots where the whole ripple is open water. **Icons:** forecast (the pipe would trigger the wave), active (wave phase), clear (0.8 s after `waves_beaten` rises). |
| `b1f_mastery_root_pulse_proto_v1.png`, `b1f_mastery_icons_proto_v1.png`, `b1f_descent_ready_marker_proto_v1.png` | ACCEPTED (proto) | **Pulse:** once on `mastered`, over the live roots, staggered by up to 0.3 s. **Icons:** mastery checklist ticks and the "B1F MASTERED" header. **Marker:** at the exit while mastered and the exit is rooted. |
| `b1f_clone_wilt_proto_v1.png`, `b1f_clone_rebirth_proto_v1.png` | ACCEPTED (proto), re-cut | Endpoints are the accepted idle frame, and **pot rows are the accepted pot**, dimmed per frame. Inspected at 2x: no seam on the rim. **Wilt** plays on the real loss and holds on the dim pot. **Rebirth** plays after "Grow again" has already reset the run (non-blocking). The result card moved up so the pot stays visible. |

## Not imported
- **Not re-applied (already in V4):** `b1f_cistern_architecture_overlay_proto_v1.png`, `b1f_material_detail_overlay_v1.png`.
- **Superseded, kept in Drive:** `b1f_environment_plate_v1/v2/v3.png`.
- **Previews, reviews and comparisons (never runtime textures):**
  - `b1f_environment_plate_registration_v1`, `b1f_gameplay_preview_*` (6), `b1f_material_comparison_v4`, `b1f_lighting_preview_proto_v1`, `b1f_root_network_preview_v1`
  - `*_preview_v1.png/.gif` for feeding, cultivation, root effects, attack effects, enemy feedback and defeat/rebirth
  - `b1f_hud_concept_preview_v1`, `b1f_hud_components_review_v1`, `b1f_tactical_indicators_preview_v1`, `b1f_tactical_atlas_review_v1`
  - `b1f_pipe_ticket_comparison_v1`, `b1f_pipe_ticket_threshold_preview_v1`, `b1f_major_wave_hud_preview_v1`, `b1f_major_wave_sequence_preview_v1`
  - `b1f_mastery_hud_preview_v1`, `b1f_mastery_components_review_v1`, `b1f_defeat_hud_preview_v1`, `albie_tactical_ui_lab_preview_v1`, `albie_tactical_ui_wave_preview_v1`
- **Deferred:** `albie_tactical_ui_lab_v1.html` (the interactive UI lab). Read only as reference; its layout already matches the HUD zones in use.
- **Specs:** all 14 Markdown specs were read and followed.

## Revisions requested
None. Art production stays frozen. The proto art is good enough to judge the direction; the remaining issues below are code or layout items.

## Known issues (visual or technical)
- **Crowded boards:** labels can overlap. Adjacent plant names, and the FEED/SWALLOW previews when a pack is held, collide.
- **Valve wheels:** the accepted valve sprite sits on top of V4's painted pipe mouths and hides them.
- **Held pack:** drawn up-left of the pot; it can overlap a plant on (-1,0).
- **Upstairs portrait:** still the cream/blue v3 box, not yet in the new panel style.
- **No new art yet** for the grabbing root (legacy cue, small) or for plant heal, which shows only as leyline glow.
- **Text size:** at 720p the HUD text is small, though readable. "Integer" display mode (F2) shows a 1:1 board with black borders at 1440p; it is sharp but smaller.
- **Keyboard focus:** buttons have no focus outline. Keyboard play uses the existing hotkeys (1-4, Space, W, H, Tab, Esc, F1), as in V2.
- **No undo** exists in the game. Cancel (right-click, Esc) clears previews, and opening a pipe stays final, as in V2.
