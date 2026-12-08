# ChatGPT prompts: Goddot2 Sewer Kit, part 2 (what the floor still needs)

For every prompt, attach `structure_atlas.png` and `props_atlas.png` from Goddot2_Sewer_Kit, then paste the STYLE BLOCK first and one ASSET BLOCK after it. One sheet per message works best.

## STYLE BLOCK (paste first every time)

```
Match the attached Goddot2 Sewer Kit sheets exactly: same pixel-art style, same warm grey-brown flagstone, same dark outlines, same bronze/iron metal, same lighting from the upper left. Elevated top-down 2D view (about 50 degrees), so every block shows its TOP face and its FRONT (south) face, never a side face. No perspective, no vanishing point: verticals stay vertical.

Foreshortening rule: anything lying flat on the floor (slabs, drains, grates, hatches, decals, canal water surfaces, rugs, cracks) is squashed front-to-back exactly like the attached flagstone_slab top face, so a square on the floor is drawn 256 px wide by 212 px deep. Never draw a floor item straight top-down as a perfect square or circle. Circles on the floor become wide ovals. Raised things (walls, crates, gates) show a top face squashed the same way plus an upright front face.

Strict pixel grid: every art pixel is exactly 4x4 image pixels, hard edges, no anti-aliasing, no blur, no gradients, no dithering noise. One floor flagstone top face = 256 px wide (64 art pixels). Wall front faces are 160 px tall (40 art pixels) plus a 64 px tall cap.

Transparent background (real alpha, no checkerboard). Lay pieces out on a sheet with at least 64 px empty space between them, no labels, no text, no shadows on the background, no light glow baked in. Any water area must be flat solid #FF00FF magenta with no ripples (water is added later in the engine).
```

## ASSET BLOCKS

### 1. Floor variants (makes the big rooms stop looking like a grid)
```
Sheet of 8 floor tiles, each one flagstone top face exactly 256x212 px, seamless on all four edges with the attached flagstone slab: plain, cracked, two-slab split, mossy corner, wet/dark grime stain, rubble chips, slab with a small iron ring, slab with a chalk scratch mark. Top face only, no front lip.
```

### 2. Back wall run (north walls of every room)
```
Sheet of north-wall modules matching the attached wall_east_west: a seamless repeatable middle segment exactly 256 px wide, a left end cap, a right end cap, an inside corner turning south on the left, an inside corner turning south on the right, a segment with a rusty pipe coming out of the wall, a segment with hanging ivy and moss, a segment with a small barred vent. Same cap height and front-face height on every piece so they line up.
```

### 3. Side walls (west/east walls seen from above)
```
Sheet of west/east wall run pieces seen from the elevated view, so only the wall CAP (top) shows as a long north-south strip 64 px wide: a seamless repeatable 212 px tall middle piece, a north end that meets the back wall, a south end that shows a short brick front face, and a version with a gap opening for a corridor.
```

### 4. Near wall cut-away (south edge of rooms)
```
Sheet of south-wall cut-away pieces: just the stone cap of a wall running east-west, seen from above and slightly in front, 256 px wide seamless middle, left and right ends, and a version with a doorway gap 256 px wide. Dark mass, cap highlight on the room side only.
```

### 5. Main line canals (the teal lines on the map)
```
Sheet of canal channel pieces matching the attached canal_east_west and canal_north_south (stone edges both sides, water flat #FF00FF): straight east-west 256 px long seamless, straight north-south seamless, 4 corners (NE, NW, SE, SW), 4 T-junctions, one cross junction, a canal end that runs into a barred outfall in a wall, and a canal mouth where it enters a room floor.
```

### 6. Gates (the cream bars on the map)
```
Sheet of a heavy sewer checkpoint gate that spans a 256 px wide canal-side walkway, built from the same stone and bronze: closed (bronze bars down, chained), half open (bars raised), broken open (bent bars, cracked stone), and the same three states for a north-south gate. Same style as the attached sluice_gate.
```

### 7. Side tunnels (grey corridors between rooms)
```
Sheet of narrow corridor pieces 128 px wide (half a flagstone) with low walls both sides, matching the kit stone: straight east-west seamless, straight north-south seamless, 4 corners, 4 T-junctions, a cross, a dead-end nub, and a corridor-into-room doorway.
```

### 8. Floor decals (dressing)
```
Sheet of 16 small floor decals on transparent background, flat on the floor (no front face): grime patches, moss tufts, scattered rubble, broken bricks, a small bone pile, rusty bolts, paper scraps, cracks, roots pushing through a slab. Each 64 to 192 px wide.
```

### 9. Wall dressing
```
Sheet of things that hang on or sit against the north wall front face: wall pipe runs (straight, elbow, valve), drip stains, hanging chains, a faded painted sewer line number plate, cobwebs in a corner, a wall-mounted ladder, a small iron hatch. Bottoms aligned so they sit on the wall face.
```

## After generating
Drop the sheets in Drive `/goddot2` (or here). I cut them, downscale by exactly 4 to native size (one flagstone = 64 game px, same as the existing kit after its 3.83 scale), and slot them into the hub scene. Nothing gets drawn by me.

## Part 4: seamless ground (2026-12-07, "less choppy")
Will's references: the floor is one continuous surface (sand, dirt, paving) with no tile outlines; only raised things
(walls, crates, walkways, plinths) are blocky. The engine will lay these as one world-space surface per room and blend
two of them with a soft noise mask, so the grid disappears.

### 10. Seamless ground textures
```
Sheet of 6 seamless, tileable ground textures for the same sewer, each exactly 512 x 424 px, wrapping perfectly on all four edges (left matches right, top matches bottom). Same elevated ~50 degree view as the attached flagstone, so every pattern is squashed front-to-back exactly like it. NO outlines around the texture, NO tile borders, NO grid: it must read as one continuous floor when repeated.
1. worn stone paving, large irregular stones, joints wander and never line up
2. old brick paving in a running bond, a few bricks sunken or missing
3. packed sewer silt / dried mud with faint drag marks
4. wet grime slick, darker, with tiny standing-water glints
5. mossy damp stone, patches of dark green moss in the joints
6. broken concrete with cracks and gravel
Same palette and pixel size as the kit (4x4 px art pixels), soft low contrast so characters stay readable on top. Each texture on its own, 64 px transparent gap between them.
```

### 11. Soft edge blends
```
Sheet of transition pieces to blend the seamless ground into walls and canals: 8 irregular soft-edged overlays (no hard rectangle edges) 256 x 106 px, transparent background, same 4x4 px pixels: silt drift piling against a wall foot, damp dark stain spreading from a canal bank, moss creeping out from a corner, scattered gravel fan, puddle-edge grime ring, worn path (lighter trodden stone) running east-west, the same running north-south, and a soot scorch around a brazier base.
```
