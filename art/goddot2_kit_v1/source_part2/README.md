# Goddot2 Sewer Kit — Part 2

A companion to the first kit. This pack adds alternate artwork for nine frequently repeated sewer pieces. Each family has three PNG variants in the original sprite's canvas size, with transparent padding and a bottom-centered placement.

| Folder | Families | Variations |
| --- | --- | --- |
| masonry | Flagstone slab, east-west wall, north-south wall | Cracked, damp, patched |
| water | East-west canal, north-south canal | Still, rippled, foamy |
| props | Floor drain, wall lantern, brazier, maintenance crate | Three designs per fixture |

Keep the first kit's collision or navigation data and confirm the sprite edge alignment in your scene, especially on canal joins. Use the quieter slab, wall, and water pieces on long runs. Place cracks, patches, and foam farther apart so they read as variation.

The unlit fixtures take Part 1's flame and light textures. Place the flame at the bowl or wick for each silhouette. Use nearest filtering for the sprites and leave soft light on its own layer.

The original three generation atlases are included in `atlases/`. The contact sheet shows the extracted variants over the same background for comparison.
