# Albi Must Eat · B1F sewer floor

Use the 50° background for the first playable test. The higher view gives the player more screen space between an approaching rat and the back of Albi. The 35° background lets you compare that tradeoff at the same world positions.

| File | Size | Use |
| --- | --- | --- |
| b1f_sewer_floor_50deg.png | 960 × 540 | Recommended complete arena background |
| b1f_sewer_floor_35deg.png | 960 × 540 | Lower-angle comparison of the same arena |
| source/b1f_paving_overhead.png | 960 × 960 | Overhead floor material for reframing or a 3D ground plane |
| source/b1f_rear_bank.png | 960 × 184 | Painted rear wall, drains, water and stone lip for recomposition |

## Paste into Claude

> In Albi Must Eat, integrate b1f_sewer_floor_50deg.png into B1F at the 960 × 540 reference viewport. Replace the existing background wall strip and procedural brick fill with this single image. Draw it edge to edge behind the actors, using nearest-neighbor filtering. Keep Albi's root contact, vermin feet, and sprout bases anchored to their gameplay positions. Keep creep, build previews, bodies, range indicators and HUD as live layers. Preserve the real-time wave and graft mechanics. Show the same wave with a rat directly behind Albi and a graft being placed near the rear edge. Capture the same setup at 35° using the other image so I can judge visibility and click accuracy.

## Projection notes

Angles are elevations above a horizontal floor. 90° is directly overhead. Both backgrounds use the same ground material, horizontal scale, lighting and anchor. The background is already projected. In a 2D scene, a Sprite2D with centered disabled at the reference viewport's top-left can display it once at 1:1. Scale the composed view uniformly when adapting to other resolutions.

For a 2.5D implementation, keep unit positions and combat distances in ground coordinates. At the reference scale, one horizontal ground unit is one pixel. With the nominal Albi foot position at (480, 336) and ground depth increasing toward the viewer:

    screen_x = 480 + ground_dx
    screen_y = 336 + ground_dy * s
    ground_dx = screen_x - 480
    ground_dy = (screen_y - 336) / s

Use s = 0.7660 at 50° or 0.5736 at 35°. The lip sits near screen y = 124 at 50° and y = 177 at 35°. Ground circles project to ellipses with height/width equal to s. Apply this transform once to ground anchors, range marks and cursor targeting; keep sprite art upright. If the current scene has a projection helper, use its existing world scale and change the ratio there. A 3D orthographic camera can project its own floor geometry with the overhead source and native ray picking.

The art is for a single arena viewport. The visible drain mouths are scenery. Keep spawn rules, build legality and collision in game data. Use the existing tested route for offscreen entry. The source material has no seamless-repeat guarantee.
