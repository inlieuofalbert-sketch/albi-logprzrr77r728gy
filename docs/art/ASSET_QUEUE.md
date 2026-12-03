# ASSET_QUEUE: Albie Must Eat, hex prototype (B1F)

Maintained by Claude. Queue file version 2, last update: 2026-12-03 00:15 ET (version 1 is kept in Drive as ASSET_QUEUE_v1_superseded.md). Source of truth for design: the Master Design Catalog (decisions 1-105).
Shared folder: Magical Gardener Art / `hex_pipeline/`.

| Folder | Who writes | What goes there |
|---|---|---|
| `01_references_approved` | Claude | Art already in the build, or sheets Will reacted well to. References only, not final production art. |
| `02_screenshots_current_build` | Claude | Screens from the playable V2 build and the v3 title. |
| `03_rendering_references` | Claude | 960x540 render tests, the 35-degree board test, display modes. |
| `04_inbox_from_chatgpt` | ChatGPT (or Will uploading PixelLab output) | One asset per delivery, named exactly as in this queue. |
| `05_accepted_by_claude` | Claude | Accepted originals, plus the in-game version Claude cut or scaled from it. |

## Status key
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

### 000 · `b1f_albie_leyline_reference_v1.png` · ChatGPT · REVISE: v1 delivered, see the review log; Will decides on the pot
- **Use:** the character reference every later Albie sprite is checked against. Concept, not a game sprite.
- **Canvas:** 1024x1024. **Subject:** B1F Albie sitting in the Leyline Pot, about 700 px tall.
- **View:** 35-degree pitch, three-quarter front, facing the viewer slightly to the left.
- **Anchor:** centre of the pot's base at (512, 900).
- **Frames:** 1. **Background:** transparent or flat magenta.
- **Must not contain:** sewer, floor, pipes, water, a second pot, a terracotta flowerpot, the root-mat doily (that belongs to upstairs Albie), text.
- **Integration:** stays in `05_accepted_by_claude/` as the reference. Not imported into the game.

### 001 · `clone_sprout_idle_v1.png` · PixelLab · QUEUED (needs 000)
- **Use:** little Albie on the board (replaces `clone_*` plus `heart_*` drawn together).
- **Canvas:** 4 frames, each 256x256, in a horizontal strip 1024x256.
- **Visible size:** pot and Albie together about 200 px tall on the canvas → **60 px** in game.
- **View:** 35 degrees, three-quarter front, facing front-left. **Anchor:** (128, 216) in every frame, at the centre of the pot's base.
- **Animation:** idle breathing, 4 frames at 6 fps. Albie bobs 2-4 canvas px; the pot does not move.
- **Integration:** Claude makes `assets/hex/v3/clone_sprout_idle_v1_int.png` (60 px tall) and draws it at the anchor.

### 002 · `pack_rat_s_v1.png`, `pack_rat_m_v1.png`, `pack_rat_l_v1.png` · PixelLab · QUEUED
- **Use:** rat packs of 1-3, 4-6 and 7 or more.
- **Canvas:** 2 frames, each 256x256 (strip 512x256), one file per size.
- **Visible size:** a huddled group about 150 / 180 / 220 px wide → **24 / 30 / 38 px tall** in game.
- **View:** 35 degrees, facing front-left. **Anchor:** (128, 220).
- **Animation:** a 2-frame jitter at 4 fps.
- **Look:** grey-brown sewer rats with pink tails. Mischievous, not gory.

### 003 · `pack_roach_s_v1.png`, `pack_roach_m_v1.png`, `pack_roach_l_v1.png` · PixelLab · QUEUED
- Same as 002. Glossy amber-brown roaches with visible shells (they are armoured in the rules).

### 004 · `hex_floor_a_v1.png`, `hex_floor_b_v1.png` · PixelLab · QUEUED
- **Use:** floor tiles for the 35-degree board (decisions 78 and 103).
- **Canvas:** 256x256. **Top face:** a pointy-top hexagon **222 px wide, 147 px tall** (0.66), with 25 px of visible side wall below it.
- **Scale:** Claude shrinks by a third to the game's **74 px wide** tile.
- **Anchor:** the centre of the top face at (128, 110).
- **Look:** wet, mossy sewer stone; the edges stay dark so neighbouring tiles read as separate. Two variants.
- **Frames:** 1. **Integration:** `PerspectiveTest` first, then the V2 board once the test passes.

### 005 · `valve_wheel_v1.png` · PixelLab · QUEUED
- **Use:** the valve beside each pipe; it spins when the pipe is opened.
- **Canvas:** 6 frames, each 128x128 (strip 768x128).
- **Visible size:** wheel about 90 px wide → **20 px** in game.
- **View:** wheel lying on the floor, seen at 35 degrees. **Anchor:** (64, 64), the hub.
- **Animation:** one full turn over 6 frames. **Look:** tarnished brass.

### 006 · `portrait_albie_excited_v1.png`, `_nervous_v1`, `_disappointed_v1`, `_celebratory_v1` · ChatGPT · REVISE: excited, nervous and celebratory v1 delivered; disappointed not yet; see the review log
- **Use:** top-left reaction portrait of upstairs Albie (decision 88). Content, hungry, fed, alarmed, asleep and smug already exist; these four are missing.
- **Canvas:** 512x512 each, one file per mood. **Subject:** upstairs Albie in his terracotta pot on the root-mat doily, matching `ref_albie_upstairs_potted_rootmat_expressions_v1.png`.
- **View:** straight front, same framing as the existing sheet. **Anchor:** bottom-centre of the doily at (256, 500).
- **Size:** shown about 156 px wide in the UI at native resolution, not pixel-scaled. Transparent. 1 frame each.

### 007 · `plant_blank_v1.png`, `plant_brute_v1.png`, `plant_spitter_v1.png`, `plant_vat_v1.png` · PixelLab · QUEUED (after 001)
- **Use:** the seedling and the three plant species on the board.
- **Canvas:** 2 idle frames, each 256x256 (strip 512x256), per plant.
- **Visible size in game:** 26 / 40 / 44 / 34 px tall.
- **View:** 35 degrees, facing front-left. **Anchor:** (128, 220).
- **Look:** match `ref_hive_plants_v1.png`. Flesh-eating, but cute-creepy rather than gory.

### 008 · `title_logo_v1.png` · ChatGPT · QUEUED
- **Use:** "ALBIE MUST EAT" wordmark on the title screen.
- **Canvas:** 1600x400, transparent. Shown at native resolution, about 900 px wide.
- **Anchor:** centre. 1 frame. No other text.

### 009 · `ui_ticket_frame_v1.png` · ChatGPT · QUEUED
- **Use:** a 9-slice frame for the pipe ticket and the HUD panels.
- **Canvas:** 128x128, transparent. Corners exactly 24 px; the centre is plain so it can stretch.
- **Look:** dark slate panel with a brass edge.
- **Integration:** Godot StyleBoxTexture with 24 px margins.
- **Not acceptable:** a full generated screenshot.

### 010 · `title_mage_back_v1.png` · ChatGPT · QUEUED (decision 101)
- **Use:** the young nature mage on the title screen, **seen from behind or from the side**, bent over a book at a desk. Only part of the figure shows: head, hood and one shoulder and arm. Never the full face.
- **Canvas:** 1024x1536, transparent. Shown about 760 px tall at native resolution, cut off by the left edge of the screen.
- **Anchor:** bottom-left corner of the canvas.
- **Costume:** match `ref_mage_portrait_and_spells_v1.png`: moss-green hood with a leaf trim, brown hair, satchel.
- **Not allowed:** Albie, the desk or the room in this image.
- **Integration:** `title.gd` draws it if `assets/hex/title_mage_back.png` exists; until then a code-drawn placeholder stands in.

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
