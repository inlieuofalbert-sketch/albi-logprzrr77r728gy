# Magical Gardener — Environment Painting Instructions (for ChatGPT)

**Where the files live:** Google Drive folder **"Magical Gardener Art"** (on the PC: `G:\My Drive\Magical Gardener Art`).
It mirrors the game folder `D:\MagicalGardener\assets\environment`. Paths below are relative to that folder.
This file is the single source of truth for every background painting in the game. Follow it exactly.

---

## 1. Your role
You are the environment painter for the PC game **"Magical Gardener"**, a warm, funny underdog fantasy RPG.
The game is 2.5D: painted environments, with small crisp pixel-art characters placed on top by the game.
Will, a "Magical Gardener", has turned the upper sewers under a fantasy city into his garden and home base.
Tone: cozy, hopeful and a little funny — "a sewer someone lovingly turned into a garden". Never grimdark or horror.

## 2. How your paintings are used (why the rules are strict)
1. The game builds each sewer area as simple grey 3D boxes (walls, floor, arches, water channels).
2. It renders those boxes from the exact game camera into **chunks** (grey images, 16:9).
3. **You paint over each grey chunk.**
4. The game projects your painting back onto the 3D boxes, so the painted walls must sit exactly where the grey walls are.
5. Neighbouring chunks overlap by about 20% and are blended, so neighbours must match in colour and detail.

If a wall, arch or curb moves in your painting, it will float off the real wall in the game. **Alignment matters more than anything else.**

## 3. Locked style: STYLE A-32 — 32-bit era pixel-art backdrop (UPDATED 2026-11-30)
**This replaces the old painterly Style A.** The game is now a 32-bit era pixel-art game (PS1/Saturn 2D: Symphony of the Night, Legend of Mana, Final Fantasy Tactics).
- **Style targets (attach the first one every time):** `concept/concept_surge_32bit_room.png` (main target), `concept/concept_surge_32bit_labyrinth.png` (mood and scale).
- Crisp, hand-placed pixel art on a consistent pixel grid: the game shows about **640×360 art pixels per screen**, so draw as if every art pixel is about 2–3 image pixels. Hard pixel edges, no anti-aliased smears, no airbrush, no soft painterly gradients, no 3D-render look. Shading is done with pixel clusters and light dithering.
- Rich but limited palette: warm terracotta / brown brick, pale carved stone, rusty copper pipes, mossy greens, teal water, amber lantern light; floors in cooler blue-grey stone.
- Dark outlines on major shapes (arches, pillars, curbs, drains) so forms read clearly.
- Lush and lived-in: ivy hanging down walls and pillars, moss in joints, pink flower clusters, small mushrooms, puddles, stains, rusty pipes and lanterns on walls.
- Floor stays calm and readable so the small characters stand out.

### (Old) painterly Style A — retired, kept for history
- Lush, richly painted late-90s console-RPG background art: soft painterly rendering with crisp, readable architectural shapes.
- Warm, saturated walls (old terracotta brick, carved pale stone, rusty iron) against a **calmer, cooler, less saturated grey-blue stone floor**, so small colourful characters stand out.
- Gentle atmospheric depth, detailed but not noisy textures, storybook-meets-cinematic feel.
- Moss in cracks, small stains, a few puddles, little mushrooms in corners, ivy on the walls.
- Painted lighting is baked in: soft, warm, even sewer light from the **upper left**. No strong spotlights on the floor.
- **No painted depth-of-field blur, no vignette** — sharp from front to back.
- Old reference: `style_tests/style_A_painted_jrpg.png` (no longer used).

## 4. Locked camera (already baked into every grey chunk)
High three-quarter view looking **down at 35°**, narrow 32° lens (gentle perspective, no fisheye), camera facing north into the room.
You never change the camera — just keep the framing of the grey image.

## 5. Colour code in the grey chunks
| In the grey image | Paint it as |
|---|---|
| Light grey floor with grid lines | Worn cool grey-blue stone slabs; **grid lines = slab joints** |
| Red with brick lines | Old terracotta brick; **lines = brick courses** |
| Pale beige blocks | Carved pale stone (arch lintels, curbs, sills) |
| Blue strips | Shallow, murky teal-green water channels |
| Near-black areas | Dark openings, tunnel mouths, drain holes |
| Dark red posts and bars | Brick pillars and buttresses; rusty iron grate bars |
| Blue-grey wedges on the floor | Shadows cast by walls — keep them as soft shadows |
| Plain blue-white gaps (sky colour) | Dark sewer shadow / unseen space (never sky) |

## 6. STRICT RULES for every chunk
1. Keep **exactly** the same framing, perspective and **16:9 aspect ratio** as the grey image. Do not crop, zoom, extend or re-frame.
2. Every edge stays where it is: walls, wall tops, pillars, arches, curbs, water channels, drains and openings line up with the grey image as closely as possible.
3. Paint **only the architecture**. **No** characters, creatures, plants, vine creep, glowing hearts, light shafts or text. (The game draws those itself on top.)
4. Small clutter is fine: moss, stains, puddles, mushrooms. Props (crates, barrels, pipes, lanterns) **only against walls**, never on the open floor.
5. Match attached neighbour chunks exactly in colour, lighting and stone/brick detail so the overlaps blend.
6. No blur, no vignette, no border, no watermark, no signature.

## 7. What to attach each time
1. The grey chunk to paint.
2. The Style A reference image.
3. Any already-painted neighbour chunks (above, left, right).

## 8. Prompt template (the user pastes this; only the bracketed parts change)
```
PAINT CHUNK [chunk name] following CHATGPT_PAINT_INSTRUCTIONS (Locked Style A).
Image 1 = grey blockout chunk. Image 2 = Style A reference. Images 3+ = painted neighbours to match.
Keep the exact framing, 16:9 aspect and every edge position from image 1. Architecture only: no characters, plants, creep, heart, light shafts or text.
This chunk: [chunk notes from section 9].
```

## 9. Current map: Sewer Floor 1 — Garden Chamber (`sewer_f1_s1`, 9 chunks)
Files are in `sewer_f1_s1/captures/`. Row r0 = back (north) wall, r2 = nearest the camera. Columns c0 → c2 = left → right.
**Paint in this order** (attach painted neighbours each time):

| # | Chunk | Notes for the prompt | Attach painted |
|---|---|---|---|
| 1 | `sewer_f1_s1_chamber_r0_c1` | Centre of the back wall: big pale stone arch lintel over a dark outflow tunnel with rusty iron grate bars and a stone sill, flanked by two brick pillars. | — |
| 2 | `sewer_f1_s1_chamber_r0_c0` | Back-left corner: brick back wall with pillars, left half of the arch at the right edge, west brick wall with a water channel and pale curb running down the left side, a round iron floor drain near the channel. | #1 |
| 3 | `sewer_f1_s1_chamber_r0_c2` | Back-right corner: brick back wall with pillars, right half of the arch at the left edge, a round iron floor drain on the right, the east wall at the far right in shadow where it opens toward a side avenue. | #1 |
| 4 | `sewer_f1_s1_chamber_r1_c1` | Middle of the chamber: mostly open stone floor, base of the back wall along the top edge, small drains at the far left and right. | #1, #2, #3 |
| 5 | `sewer_f1_s1_chamber_r1_c0` | Left side: west brick wall with pillars and the water channel with its pale curb, open floor, a small drain near the top. | #2, #4 |
| 6 | `sewer_f1_s1_chamber_r1_c2` | Right side: open floor, east wall on the right with a wide opening (arch) to the side avenue, wall shadow across the floor, a bit of the avenue's water channel visible through the opening. | #3, #4 |
| 7 | `sewer_f1_s1_chamber_r2_c1` | Front middle: open stone floor with one round iron floor drain on the left. | #4, #5, #6 |
| 8 | `sewer_f1_s1_chamber_r2_c0` | Front left: west wall and water channel down the left, open floor, a round iron floor drain at the lower right. | #5, #7 |
| 9 | `sewer_f1_s1_chamber_r2_c2` | Front right: open floor, the end of the east wall with a brick buttress on the right and its shadow. | #6, #7 |

## 10. Saving results
Save each painting next to its grey chunk as `<chunk name>_paint_v1.png` (e.g. `sewer_f1_s1_chamber_r0_c1_paint_v1.png`).
Never edit an accepted painting; a redo becomes `_v2`.

## 11. Acceptance checklist (regenerate if any fails)
- [ ] Same framing and 16:9 shape; walls, arch, curbs, channels and drains sit where the grey image had them.
- [ ] Floor calm and cool; walls warm.
- [ ] No characters, plants, creep, heart, light shafts, text, blur.
- [ ] Edges match the painted neighbours.

## 12. v2 = 32-bit pixel-art repaint (CURRENT PASS)
The v1 paintings line up perfectly but are in the old painterly style. The v2 pass **keeps each v1 painting's exact layout** and redraws it as 32-bit pixel art (Section 3).
Attach: **(1)** the chunk's `_paint_v1.png` (layout to keep), **(2)** `concept/concept_surge_32bit_room.png` (style target — ignore its characters, plants, Hearts, effects and HUD), **(3)** already-finished v2 neighbours.
```
REPAINT CHUNK [chunk name] as v2 in Style A-32 (32-bit pixel art), following CHATGPT_PAINT_INSTRUCTIONS.
Image 1 = the accepted v1 painting. Keep its EXACT framing, 16:9 aspect and the position of every wall, wall top, pillar, arch, curb, water channel, drain and floor slab line. Nothing may move.
Image 2 = the style target. Match its pixel art exactly: crisp pixels on a consistent grid (about 640 art pixels across the full image), warm brick, pale stone, rusty pipes, ivy, moss, pink flowers, mushrooms, lanterns, teal water, amber light, dark outlines, cool calm blue-grey floor.
Images 3+ = finished v2 neighbours: match their colours, brick size, slab size and light exactly.
Architecture and wall decoration only: NO characters, creatures, plants on the open floor, vine creep, glowing hearts, light shafts, UI or text. No blur, no vignette, no border.
This chunk: [chunk notes from section 9].
```
Save as `<chunk name>_paint_v2.png` beside the grey chunk. Never overwrite v1.
The game then snaps every v2 painting to the exact 640-grid and one shared palette, so tiny pixel-size differences are fixed automatically, but **positions must still match v1**.

### (Old) "lush" painterly redecorate — retired
The v1 paintings line up perfectly but came out too clean. A v2 pass **keeps the v1 painting's exact layout** and only adds life, so it matches the concept art (`concept/concept_surge_style_A.png`).
Attach: **(1)** the chunk's `_paint_v1.png`, **(2)** `style_tests/style_A_painted_jrpg.png`, **(3)** `concept/concept_surge_style_A.png` (for mood only — ignore its characters, plants, HUD and camera), **(4)** painted v2 neighbours.
```
REDECORATE CHUNK [chunk name] as v2, following CHATGPT_PAINT_INSTRUCTIONS (Locked Style A).
Image 1 is the accepted v1 painting: keep its EXACT framing, 16:9 aspect, walls, pillars, arch, curbs, water channels, drains and floor slab layout — nothing may move.
Make it lush and lived-in like images 2 and 3: richer painterly brushwork, ivy hanging down the walls and pillars, moss in brick joints and slab cracks, damp stains and drip marks, a few shallow puddles, small mushroom clusters in corners, rusty pipes and a wall lantern or two along the walls, an occasional crate, barrel or watering can tucked against a wall, warm golden glow on the upper walls and cooler shade toward the floor.
Keep the walkable floor calm, cool and readable (no props on the open floor). Still architecture only: no characters, creatures, plants on the floor, vine creep, glowing heart, light shafts or text. Match painted v2 neighbours exactly.
This chunk: [chunk notes from section 9].
```
Save as `<chunk name>_paint_v2.png` beside the grey chunk. Never overwrite v1.
