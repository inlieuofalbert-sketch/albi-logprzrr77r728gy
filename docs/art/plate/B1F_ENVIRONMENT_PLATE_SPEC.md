# B1F continuous environment plate: board layout spec (v1, 2026-12-03)

For ChatGPT, for the **future** B1F plate. **Do not migrate the playable board yet.** Human playtesting of V2 and v3.2 comes first. The game's geometry is authoritative; the accepted Albie concept is not a geometry reference.

## Files (same folder)
- **`B1F_board_layout_guide_960x540.png`:** the exact layout at internal resolution, with no labels. Use it as the underlay or trace layer.
- **`B1F_board_layout_guide_1920x1080_labeled.png`:** the same layout at 2x, with axial coordinates, feature labels and HUD keep-out zones.
- **`B1F_board_layout_v1.json`:** every hex: axial (q, r), kind, playable flag, centre and the 6 top-face corners in internal px; plus the board outline, stone ledge, water polygon and HUD zones.

## Camera and grid (locked: decisions 78, 79, 103, 104)
- **Camera:** orthographic, pitched 35 degrees down. No perspective convergence and no vanishing points.
- **Resolution:** 960x540 internal world, shown at exactly 2x (1920x1080) with nearest filtering.
- **Hexes:** pointy-top. Each top face is **74 px wide x 49 px tall** internal (h/w 0.66), with a **9 px** visible side wall under the front edges.
- **Board:** 37 hexes, a radius-3 hexagon centred at internal **(380, 276)**. The board's top outline spans x 121-639, y 141-411; with the ledge, x 107-653, y 126-426.
- **Light:** soft, from the upper left. The leyline glow is green.

| Feature | Hexes (q, r) | Painting notes |
|---|---|---|
| Leyline Pot | (0, 0) | Paint **only the floor under it**: a stone socket with green leyline roots radiating out. The pot and Albie are separate sprites; **never paint the pot into the plate**. |
| Descent exit | (1, 2) | A floor grate or stair mouth leading down, readable but not glowing brighter than the pot. Must stay walkable-looking. |
| Vermin pipes (6) | (0, -3), (3, -3), (-3, 0), (3, 0), (-3, 3), (0, 3) | A **pipe mouth in the floor**, centred on the hex, about 30 px wide. Leave the top-right of each pipe hex clear: the brass valve sprite (28 px) is drawn there in-engine. No valve in the plate. |
| Obstacles (2) | (1, -3), (2, -3) | Raised rubble or a broken wall chunk filling the hex footprint, up to about 30 px tall. Not playable. |
| Floor (26) | all others | Walkable stone, varied but low-contrast. Every hex must read as walkable. |

## Zones (all internal px)
- **Playable area:** exactly the 35 non-wall hex top faces. Nothing tall (pillars, pipes rising up, hanging chains) may cover them. Units stand up to about 60 px above a hex centre, so keep the space above each hex visually calm as well.
- **Stone ledge:** a 14 px non-playable rim around the board (`stone_ledge_outline_internal`). This is the platform's edge; the drop into the water starts here.
- **Water:** everything below y = 96 that is outside the ledge (`water_polygon_internal`). The engine animates it with a shader and raises it with the tide.
  - Keep the water surface **flat and darkish**, with no painted foam lines or strong reflections near the board.
  - Waterfalls are allowed only at the far left or right edges, and outside the HUD zones.
- **Back wall:** y < 96, the cistern's back wall and arches. It may be detailed, but stays darker than the board.
- **HUD keep-out:** native UI covers these areas, so paint only low-detail background there.
  - Top-left portrait: 0-135 x 0-130.
  - Tide gauge: 130-640 x 0-80.
  - Right panel: 756-960 x full height.
  - Bottom action bar: 96-756 x 480-540.

## Painting rules
- One continuous image, 960x540 (or exactly 2x or 4x, which Claude reduces).
- **No hex outlines painted in.** The engine draws the grid overlay, highlights, roots, units, the valve, the pot and all text. Each hex area must still read as a distinct stone slab, using subtle seams that follow the hex edges.
- No characters, vermin, plants, UI, text or watermark.
- Pixel-art look that matches the accepted sprites: crisp edges, a limited palette, no blur.

## Delivery
- Filename: `b1f_environment_plate_v1.png` (then `_v2` and so on), into `04_inbox_from_chatgpt`.
- Claude will check it against the JSON by overlaying hex centres and outlines before importing it. It goes into a separate test scene first; it is not part of the playtest builds.
