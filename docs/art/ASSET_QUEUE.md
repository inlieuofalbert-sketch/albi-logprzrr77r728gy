# ASSET_QUEUE: Albie Must Eat, hex prototype (B1F)

Maintained by Claude. Queue file version 6, last update: 2026-12-03 evening ET. Earlier versions stay in Drive as ASSET_QUEUE_v1/v2/v3/v4/v5_superseded.md.

**STATUS: ART PRODUCTION FROZEN; MENU POLISH FROZEN (Will, 12/3 evening).** The B1F integration batch (84 b1f_ files + UI lab) is reviewed: 34 functional files accepted into the separate V3.4 visual test, the rest are previews or superseded. Full log: `docs/art/V3_4_INTEGRATION_LOG.md`. No new art requested. V2 is still the human-playtest baseline; the board is not migrated.

**STATUS (12/3 morning):** Every prototype asset needed for B1F now works in the build. The priority is human playtesting; new art is requested only for problems that playtests find.

**Production change (Will, 12/3):** prototype art and simple animations come from ChatGPT for now; PixelLab production animation is deferred until the concept is validated. Items below marked PixelLab are produced by ChatGPT as `_proto_` or `_test_` files for now. Source of truth for design: the Master Design Catalog (decisions 1-105).
Shared folder: Magical Gardener Art / `hex_pipeline/`.

| Folder | Who writes | What goes there |
|---|---|---|
| `01_references_approved` | Claude | Art already in the build, or sheets Will reacted well to. References only, not final production art. |
| `02_screenshots_current_build` | Claude | Screens from the playable V2 build and the v3 title. |
| `03_rendering_references` | Claude | 960x540 render tests, the 35-degree board test, display modes. |
| `04_inbox_from_chatgpt` | ChatGPT (or Will uploading PixelLab output) | One asset per delivery, named exactly as in this queue. |
| `05_accepted_by_claude` | Claude | Accepted originals, plus the in-game version Claude cut or scaled from it. |

## Status key
`ACCEPTED (proto)` = imported into the prototype build, to be replaced later by production art.
`QUEUED` → `IN PROGRESS` (ChatGPT) → `DELIVERED` (file in 04) → `ACCEPTED` or `REVISE` (Claude's notes added under the item). Never overwrite a file: a revision is `_v2`, `_v3`, …

## Rules for every asset
- **One subject per image.** No scene, no floor, no background props, no second pot, no second character, no text, no watermark, no UI frame unless the item *is* a UI frame.
- **Background:** real transparency (alpha PNG). If the tool cannot give alpha, use flat pure magenta #FF00FF with no magenta anywhere in the subject, and no shadows or glow on the magenta.
- **Perspective for board sprites (decision 78):** camera pitched 35 degrees down. A circle on the floor reads as an ellipse 0.57 as tall as it is wide. Hex floor tiles are pointy-top; a tile's top face is about 0.66 as tall as it is wide.
- **Pixel art for board sprites (decision 79):** made on a 256x256 canvas, crisp hard-edged pixels, no anti-aliased soft edge into the background, no motion blur, limited palette. Claude shrinks each sprite offline to its in-game size (the render tests show this looks cleanest), so draw it to read clearly when it is small.
- **Anchor:** the "foot" pixel that sits on the centre of a hex. Given per item in canvas pixels, x from the left, y from the top.
- **Light:** soft light from the upper left; the leyline glow is green.
- **Albie's character design (do not change):** round green cactus body, one big pink five-petal flower with a yellow centre on top, large brown eyes with white highlights, pink blush cheeks, small stubby arm nubs, tiny pale spines. Cute and huggable. Never scary, never bloody.
- **Two pots, never in the same picture:**
  - *Upstairs Albie* (the original): small cracked terracotta flowerpot sitting on a round woven root-mat doily with little pink flowers.
  - *B1F Albie* (the leyline clone): sits in the **Leyline Pot**, which is wide, low and ancient. It has weathered stone and terracotta walls, a carved leaf emblem on the front and a mossy rim with pink buds. Green leyline light glows inside it, and glowing green roots spread out from its base. See `ingame_b1f_leyline_pot_v1.png` and `ingame_b1f_albie_in_leyline_pot_60px_internal_x8_preview_v1.png`.
- **Do not change Will's rules** to make an image easier, and do not name or imitate other games or characters.

## In-game sizes (decision 79, internal pixels in the 960x540 world)
Rat pack 16-24 (24-30 is the readable minimum in tests), roach pack 24-40, blank seedling 20-30, Sprout Albie 50-60, Bloom 65-80, Crown 80-100, Apex 100-120.

## Queue, in Claude's proposed order (ChatGPT may reorder for dependencies)

### 000 · `b1f_albie_leyline_reference_v2.png` · ChatGPT · ACCEPTED as the character reference (v1 rejected)
- **Use:** the character reference every later Albie sprite is checked against. Concept, not a game sprite.
- **Canvas:** 1024x1024. **Subject:** B1F Albie sitting in the Leyline Pot, about 700 px tall.
- **View:** 35-degree pitch, three-quarter front, facing the viewer slightly to the left.
- **Anchor:** centre of the pot's base at (512, 900).
- **Frames:** 1. **Background:** transparent or flat magenta.
- **Must not contain:** sewer, floor, pipes, water, a second pot, a terracotta flowerpot, the root-mat doily (that belongs to upstairs Albie), text.
- **Integration:** stays in `05_accepted_by_claude/` as the reference. Not imported into the game.

### 001 · `clone_sprout_idle_proto_v1.png` · ChatGPT composite · ACCEPTED (proto). Final production `clone_sprout_idle_v1.png` later
- **Use:** little Albie on the board (replaces `clone_*` plus `heart_*` drawn together).
- **Canvas:** 4 frames, each 256x256, in a horizontal strip 1024x256.
- **Visible size:** pot and Albie together about 200 px tall on the canvas → **60 px** in game.
- **View:** 35 degrees, three-quarter front, facing front-left. **Anchor:** (128, 216) in every frame, at the centre of the pot's base.
- **Animation:** idle breathing, 4 frames at 6 fps. Albie bobs 2-4 canvas px; the pot does not move.
- **Integration:** Claude makes `assets/hex/v3/clone_sprout_idle_v1_int.png` (60 px tall) and draws it at the anchor.

### 011 · `upstairs_albie_idle_proto_v1.png` (+ `.gif`) · ChatGPT · ACCEPTED (proto), approved by Will
- Use: title screen and the top-left portrait for the "content" mood. 4 x 512 cells, 180 ms a frame, anchor (256,500).
- Claude's import: `assets/hex/v3/upstairs_albie_idle_stable_v1.png`. Pot and mat are locked to frame 0 below row 310 (the generated frames wobbled slightly, about 1 px). Albie above the rim is untouched.

### 002 · `pack_rat_s_proto_v1.png` · ChatGPT · ACCEPTED (proto)
- Do the **small** pack (1-3 rats) first; m and l follow once s is accepted.
- **Canvas:** 2 frames, 256x256 each, horizontal strip 512x256. **Anchor:** (128, 216), the **same anchor as 001**, so all board sprites share one foot line.
- **Visible size:** 3 rats huddled, about 120 px wide and 80-90 px tall on the canvas, becoming **about 24 px tall** in game (0.285 scale, same as 001). Shown next to Albie, the pack is about 40% of his height.
- **View:** 35 degrees, three-quarter view, facing front-left like 001. Light from the upper left.
- **Look:** match `ref_vermin_pack_sizes_v1.png`: grey-brown sewer rats, pink tails, mischievous. Thick 2-3 px dark outline: at 24 px tall, the outline is what keeps them readable. No blood.
- **Motion:** frame 2 is a small jitter (heads and tails shift 2-4 px); the feet stay on the anchor line.
- **Transparency:** real alpha, no magenta, no soft halo.

### 002b/002c · `pack_rat_m_proto_v1.png`, `pack_rat_l_proto_v1.png` · ChatGPT · ACCEPTED (proto)
- **Use:** rat packs of 1-3, 4-6 and 7 or more.
- **Canvas:** 2 frames, each 256x256 (strip 512x256), one file per size.
- **Visible size:** a huddled group about 150 / 180 / 220 px wide → **24 / 30 / 38 px tall** in game.
- **View:** 35 degrees, facing front-left. **Anchor:** (128, 220).
- **Animation:** a 2-frame jitter at 4 fps.
- **Look:** grey-brown sewer rats with pink tails. Mischievous, not gory.

### 003 · `pack_roach_s/m/l_proto_v1.png` · ChatGPT · ACCEPTED (proto)
- Same as 002. Glossy amber-brown roaches with visible shells (they are armoured in the rules).

### 004 · `hex_floor_a/b_test_v2.png` · ChatGPT · ACCEPTED for PerspectiveTest only, with the engine grid overlay (v1 superseded)
- **Use:** floor tiles for the 35-degree board (decisions 78 and 103).
- **Canvas:** 256x256. **Top face:** a pointy-top hexagon **222 px wide, 147 px tall** (0.66), with 25 px of visible side wall below it.
- **Scale:** Claude shrinks by a third to the game's **74 px wide** tile.
- **Anchor:** the centre of the top face at (128, 110).
- **Look:** wet, mossy sewer stone; the edges stay dark so neighbouring tiles read as separate. Two variants.
- **Frames:** 1. **Integration:** `PerspectiveTest` first, then the V2 board once the test passes.

### 005 · `valve_wheel_proto_v1.png` · ChatGPT · ACCEPTED (proto)
- **Use:** the valve beside each pipe; it spins when the pipe is opened.
- **Canvas:** 6 frames, each 128x128 (strip 768x128).
- **Visible size:** wheel about 100 px wide on the canvas → **28 px** in game (raised from 20: the PerspectiveTest showed 20 px is unreadable).
- **Shape:** 4 spokes, a thick rim, and a hub cap. Draw it as seen at 35 degrees (an ellipse about 0.57 as tall as wide), sitting **flat on the floor beside the pipe mouth**, not upright.
- **View:** wheel lying on the floor, seen at 35 degrees. **Anchor:** (64, 64), the hub.
- **Animation:** one full turn over 6 frames. **Look:** tarnished brass.

### 006 · `portrait_albie_excited_v2.png`, `_nervous_v2`, `_disappointed_v2`, `_celebratory_v2` · ChatGPT · ACCEPTED (all four v2; all v1 rejected)
- **Use:** top-left reaction portrait of upstairs Albie (decision 88). Content, hungry, fed, alarmed, asleep and smug already exist; these four are missing.
- **Canvas:** 512x512 each, one file per mood. **Subject:** upstairs Albie in his terracotta pot on the root-mat doily, matching `ref_albie_upstairs_potted_rootmat_expressions_v1.png`.
- **View:** straight front, same framing as the existing sheet. **Anchor:** bottom-centre of the doily at (256, 500).
- **Size:** shown about 156 px wide in the UI at native resolution, not pixel-scaled. Transparent. 1 frame each.

### 007 · `plant_blank/brute/spitter/vat_proto_v1.png` · ChatGPT · ACCEPTED (proto; species looks provisional)
- **Use:** the seedling and the three plant species on the board.
- **Canvas:** 2 idle frames, each 256x256 (strip 512x256), per plant.
- **Visible size in game:** 26 / 40 / 44 / 34 px tall.
- **View:** 35 degrees, facing front-left. **Anchor:** (128, 220).
- **Look:** match `ref_hive_plants_v1.png`. Flesh-eating, but cute-creepy rather than gory.

### 008 · `title_logo_v1.png` · ChatGPT · ACCEPTED (working wordmark)
- **Use:** "ALBIE MUST EAT" wordmark on the title screen.
- **Canvas:** 1600x400, transparent. Shown at native resolution, about 900 px wide.
- **Anchor:** centre. 1 frame. No other text.

### 009 · `ui_ticket_frame_v2.png` · ChatGPT · ACCEPTED (v1 kept, superseded)
- **Use:** a 9-slice frame for the pipe ticket and the HUD panels.
- **Canvas:** 128x128, transparent. Corners exactly 24 px; the centre is plain so it can stretch.
- **Look:** dark slate panel with a brass edge.
- **Integration:** Godot StyleBoxTexture with 24 px margins.
- **Not acceptable:** a full generated screenshot.

### 010 · `title_mage_back_v1.png` · ChatGPT · ACCEPTED (decision 101)
- **Use:** the young nature mage on the title screen, **seen from behind or from the side**, bent over a book at a desk. Only part of the figure shows: head, hood and one shoulder and arm. Never the full face.
- **Canvas:** 1024x1536, transparent. Shown about 760 px tall at native resolution, cut off by the left edge of the screen.
- **Anchor:** bottom-left corner of the canvas.
- **Costume:** match `ref_mage_portrait_and_spells_v1.png`: moss-green hood with a leaf trim, brown hair, satchel.
- **Not allowed:** Albie, the desk or the room in this image.
- **Integration:** `title.gd` draws it if `assets/hex/title_mage_back.png` exists; until then a code-drawn placeholder stands in.

### 012 · `b1f_environment_plate_v4.png` (+ water, edge and lighting masks) · ChatGPT · ACCEPTED for the V3.4 visual test (v1-v3 superseded, kept)
Registration against `B1F_board_layout_v1.json` is exact. Used only in the separate 35-degree scene; the playable V2 board is unchanged. Not final art until the human playtest gate.

### 014 · B1F integration batch (root network, feeding, cultivation, combat feedback, tactical HUD, tide/pipe ticket, major wave, mastery, defeat/rebirth) · ChatGPT · ACCEPTED (proto) for the V3.4 visual test
Item by item in `docs/art/V3_4_INTEGRATION_LOG.md`. Unused cells: acid glob row, hex marker 3, intent icons 4-7, button "selected", HP/tide/roots resource icons.

### 013 · `title_study_concept_simple_v3.png` · ChatGPT · ACCEPTED as the title backdrop (Will approved 12/3)
- Claude erased the painted Albie from the plate (original kept) and stands the animated upstairs Albie on the desk in his place, with the **root mat removed** from the idle loop (`upstairs_albie_idle_nomat_v1.png`; the version with the mat is kept).
- Two independent layers sit over the plate. The mage breathes slowly while studying (a shader masked to his upper body), and the weather runs on the window glass only: stars, drifting clouds and rain, cycling slowly. No page flipping, no lamp, no gramophone.

## Still needed
**For the B1F playtest: nothing.**

Known gaps, deliberately deferred until playtests ask for them:
- A dormant (wilted) B1F clone. The run-lost pot still uses the older art.
- Plant states: dormant, cut off, and boosted are shown by tinting only.
- Final production art from PixelLab, after the concept is validated.
- The continuous environment plate, which replaces tiles in the long run.

## Claude's check before importing anything
1. The filename and version match this queue.
2. Dimensions, frame count and strip layout are exact.
3. Transparency is clean: no magenta fringe, no stray pixels.
4. The anchor is within ±2 canvas px, and the same in every frame.
5. Design rules hold: Albie's look, one pot only, the right pot for the right Albie, no gore.
6. Shrunk to its in-game size, it still reads; it is checked in `PerspectiveTest` next to the other sprites.
7. Nothing in the project is overwritten. Accepted art goes in as a new versioned file.
8. The result is recorded below.

## Review log
### 2026-12-03 evening · Claude reviewed the B1F integration batch (all 88 inbox files created after 19:05 UTC)
34 functional atlases/masks imported to `assets/hex/v3_4/` (character strips re-cut to the accepted scales and anchors, pots locked); 14 specs read; 2 overlays not re-applied (already in V4); 3 plates superseded; 34 preview/review/comparison files and the UI lab HTML not used as textures. No revisions requested. Build: `albie_hex_v3_4_visual_test_windows`.

### 2026-12-03 11:30 · Claude reviewed 16 deliveries (all files in `04_inbox_from_chatgpt` created after 15:55 UTC)
Imported versions: `assets/hex/v3_2/*_int.png`. Exact numbers for every sheet are in `assets/hex/v3_2/import_log.json`: scale, cell, anchor, visible size, and pixels fixed. Originals are kept unchanged in `assets/hex/source/inbox_2026-12-03b/`. Everything is in build v3.2. Every sheet is drawn with its measured foot pixel on the hex centre. The sources mostly used y=219-220, and the clone uses 216; a shared number matters less than each sheet's measured anchor.

Common to all: the filenames, dimensions and frame counts are as stated, and the background is real alpha. Fixes made on import:
- Removed stray bright-magenta pixels: 0-45 per sheet, 236 on each clone mood sheet.
- Recoloured dark-magenta matte between the vermin to a neutral shadow: rat m 1,967 px, rat l 1,227 px, roach s 653 px.
- Removed tiny islands: up to 28 per sheet.

**002 rats s/m/l and 003 roaches s/m/l → ACCEPTED (proto).**
- **Scaling:** normalised by **footprint width** (40, 48 and 56 px for s, m and l) rather than height, so each size steps up on the 74 px tile and a pack never overflows it.
- **Resulting heights:** rats 23, 37 and 36 px; roaches 17, 32 and 41 px. A rat in a medium pack is about the same size as one in a large pack, so the count reads correctly.
- **The small roach pack is low (17 px)** but readable as two beetles.
- **The count label stays authoritative**, as it should: the art shows 2, 4 and about 9 animals however many there really are.
- **Frames:** jitter of 2 px, with the feet fixed.

**005 valve → ACCEPTED (proto).**
- Source wheel 91x55 (h/w 0.60, close to the 35-degree 0.57); the hub measured (64,66).
- In game it is 28 px wide in a 40 px cell.
- It plays its 6 frames (one full turn) **only** when its pipe is opened, at the same moment as the valve sound and the tide and water rise, then stays still. Reduce motion skips the turn.

**007 plants → ACCEPTED (proto).**
- Visible heights: seedling 26, Brute 40, Spitter 43, Vat 34 (targets 26/40/44/34).
- No pots on any of them.
- How well they read: the Spitter's red needle cluster and the Vat's acid bulb read at once. The Brute reads as a root knot rather than a fighter, which is acceptable for now. The seedling has a face, like little Albie; that is fine and even cute, but watch whether playtesters mistake it for an Albie clone.
- Mechanics unchanged.

**001 B1F moods: hungry, alarmed, fed → ACCEPTED (proto).**
- Same cell, anchor and bob as the idle animation.
- The pot differed from the idle's by a few pixels per row, which would flicker on a mood change, so I **locked the pot and roots (rows 44+ at in-game size) to the idle animation**. Switching moods now changes only the face.
- Mapping: content and disappointed show idle; hungry and excited show hungry; nervous, and any time Albie is hurt, show alarmed; eating, celebrating, and while feeding show fed.

**004 tiles v2 → ACCEPTED for PerspectiveTest only.**
- The blue highlights are calmer, and the geometry and footprint are identical.
- **The 2-3 px dark rim disappears at one-third scale** (it becomes under 1 px), so on its own the board still reads as one carpet. With Godot's thin grid line (F7) the hexes read clearly, under the roots, enemies and plants alike.
- Decision: keep the engine grid overlay, which matches the dynamic hex overlay of the locked environment direction. **No further tile art needed.**
- The real board has **not** been migrated to the 35-degree view. That waits for human playtest feedback on V2 and v3.2, per the brief.
### 2026-12-03 11:05 · Claude reviewed 14 inbox files (all files in `04_inbox_from_chatgpt` are accounted for below)
Imported versions are in the project at `assets/hex/v3/`. Every original is kept unchanged in `assets/hex/source/inbox_2026-12-03/`. They are in the v3.1 test build; V2 is unchanged.

- **000 v2 → ACCEPTED as the reference.** Wide, low stone and terracotta Leyline Pot with the leaf emblem, moss, pink buds and a green glow; the correct five-petal flower and face. Remaining notes, not blockers: the view is still flatter than 35 degrees, and the subject touches the left edge (x=0). Use it for proportions and design, not for camera geometry.
- **001 `clone_sprout_idle_proto_v1` → ACCEPTED (proto).**
  - Measured: 4 cells of 256, body bobs 0/2/4/2 px, pot and roots identical in every frame (mean difference under 0.7), base centred at x=128. The anchor (128,216) sits at the pot base with root tips below it, as intended.
  - Fixed on import: about 1,100 magenta fringe pixels, mostly in the leaf and root outlines; subject alpha made fully opaque.
  - Result: 60 px tall at 0.285 scale, matching decision 79's Sprout target. Plays at 6 fps.
  - In PerspectiveTest it reads clearly on a 74 px tile and sorts correctly. In the V2-style board it replaces the old layered pot whenever Albie is content or hungry and healthy; other moods still use the layered art (see "Still needed" item 4).
- **006 v2 portraits (excited, nervous, disappointed, celebratory) → ACCEPTED.**
  - They match the six existing faces exactly: same pot, same root mat, same framing.
  - Fixed on import: magenta inside the root mat (about 600-1,500 px each). The **existing six in-game portraits had the same problem** (about 100k magenta pixels each in the mat), and all ten are now cleaned.
  - All six moods of decision 88 now have their own portrait in the HUD.
- **006 v1 (excited, nervous, celebratory, disappointed) → REJECTED**, superseded by v2. Kept for history.
- **008 `title_logo_v1` → ACCEPTED.** Clean alpha, 1600x400; shown 740 px wide on the title.
- **009 `ui_ticket_frame_v2` → ACCEPTED.**
  - 128x128; the 24 px corners hold the copper flowers and the centre stretches cleanly. It is now the pipe ticket's StyleBoxTexture (24 px margins, 18 px content padding) and reads well at 1080p.
  - v1 is kept but not used.
- **010 `title_mage_back_v1` → ACCEPTED.**
  - Hood, hair, glasses, a hand at the chin, a satchel with scrolls; no full face, so it meets decision 101. Shown at 0.62 scale, cut off by the left and bottom edges, with a slow breathing bob.
  - Note: the hair is purple-brown, not the brown of `ref_mage_portrait_and_spells_v1`. Fine unless Will wants them to match.
- **011 `upstairs_albie_idle_proto_v1` → ACCEPTED (proto)** (Will approved the look).
  - Found subtle drift in the pot and mat between frames (mean difference 6-8 below the rim, about 1 px of shimmer). Locked to frame 0 below the rim line; nothing above the rim changed.
  - Also removed about 650 magenta pixels in the mat.
  - Used on the title (still dancing to the beat) and as the "content" portrait.
- **004 `hex_floor_a/b_test_v1` → ACCEPTED for PerspectiveTest only.**
  - Geometry is exact: top face 222 x about 147 and a 25 px wall, giving 74 x 58 after the one-third scale.
  - **Defect:** the stone texture runs right to the edge with no dark rim, so neighbouring tiles merge into one carpet and the hexes can't be told apart. The test draws a faint grid line over them (F6 toggles the tile art).
  - For the real board, the v2 tiles need a 2-3 px dark edge on the top face, and fewer bright blue highlights, which compete with the units.
### 2026-12-03 00:15 · Claude reviewed 4 deliveries from `04_inbox_from_chatgpt`
Technical results apply to all four:
- 1254x1254 instead of the queued 1024 or 512. Acceptable: Claude scales down on import.
- Background is truly transparent (alpha 0, no magenta, no white halo).
- The subject is not fully opaque (alpha 252-253 instead of 255). Claude fixes this on import; nothing to redo.
- Edges are soft rather than hard pixels. Fine for the portraits, which are shown at native resolution.
- A few stray specks (1-11 tiny islands). Claude removes them on import.

**000 `b1f_albie_leyline_reference_v1.png` → REVISE, unless Will accepts the new pot (Will's call).**
Good:
- One subject, one pot, no environment, the correct cute face and eyes.
- Leaf emblem, moss, leyline-green glow, roots at the base.

Issues:
1. **The pot is a different design.** The established Leyline Pot is wide and low, with a mossy rim and **pink buds on the rim** (`ingame_b1f_leyline_pot_v1.png`). This one is a tall cauldron with iron bands and side handles, and has no buds. If Will prefers the new pot, the in-game pot must be redrawn to match and this becomes the reference. Otherwise, redraw the pot as wide and low.
2. **The flower** has 7 or more drooping lily petals with stamens, not Albie's five-petal flower with a round yellow centre.
3. **The view** is nearly straight-on: the pot rim's top is barely visible. Queue 000 asks for a 35-degree pitch, so the rim should read as an ellipse about 0.57 as tall as it is wide.
4. **The roots touch the left edge** of the canvas (x=0), so there is no margin. Keep the whole subject inside the frame with about 60 px of margin, with the pot-base centre near (512, 900) on a 1024 canvas.

**006 `portrait_albie_excited_v1` / `_nervous_v1` / `_celebratory_v1` → REVISE as a set (expressions approved).**
The expressions are exactly right: sparkle eyes and an "!" burst; sweat drops and a wobbly mouth; closed happy eyes with music notes. They must match the six portraits already in the game (`ref_albie_upstairs_potted_rootmat_expressions_v1.png`). They differ in:
1. **Pot:** an ornate band with a scroll pattern and vines. The existing pot is plain cracked terracotta with green cracks.
2. **Mat:** a cream **lace** doily. The existing one is the **root-mat doily** of woven golden roots with small pink flowers, which is also the plush quilt design. This one matters.
3. **Flower:** much bigger, drooping over the eyes. The existing flower is smaller, upright and five-petal.
4. **Framing:** the body fills more of the frame. Keep the same scale and placement as the existing sheet so faces don't jump when the mood changes.

Option for Will: keep the new pot and mat look and regenerate the existing six to match. Until he says so, match the existing six.
Next for ChatGPT: `portrait_albie_disappointed_v1.png` in the existing style, then revisions as `_v2` files. Do not overwrite v1.
- 2026-12-02: queue created. No assets delivered yet. ChatGPT rejected its own two attempts at 000 (a sewer scene with several pots, then the wrong character design) and uploaded neither.
