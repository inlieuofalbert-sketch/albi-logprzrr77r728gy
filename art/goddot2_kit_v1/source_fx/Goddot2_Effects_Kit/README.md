# Goddot2 Effects Kit

- Light sources, top row: wall lantern unlit/lit, brazier unlit/lit. Middle row: rune lamp dark/lit, street grate. Bottom row: four isolated flame frames.
- Sewer particles, top to bottom: drip, embers, dust, steam, grit. Each row is a four-frame sequence.
- Blood effects, top to bottom: hit burst, falling droplets, floor decals. The last floor decal is the drag smear.

The PNG atlases use the kit's native 4 × 4 image-pixel clusters, true transparency and 64 px gutters. `atlas_regions.json` gives each frame as [x, y, width, height] in image pixels. Use nearest filtering on the atlases. The lit fixture sprites contain luminous pixels on the fixture itself. Cast light with the separate falloff texture tinted in the engine.

For the canal, sample the full-resolution maps with linear filtering. Use the ripple as a short-lived surface normal/displacement mask and expand it over time. Advect the blood tint downstream and reduce its opacity as it disperses. The street-grate mask provides a separate bank of soft daylight beams. These maps are texture inputs for runtime effects.
