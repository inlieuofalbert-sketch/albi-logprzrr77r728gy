# Common Sprout to Needle Cactus in eight directions

Common Sprout crouches into its roots and grows into the selected Needle Cactus facing. Each 28-frame clip plays once at 20 fps and ends on the corresponding combat idle.

Copy `art` to the Godot project. Assign `art/needle_cactus_evolve_8d_v1/needle_cactus_evolve_8d.tres` to an AnimatedSprite2D using nearest-neighbor filtering and no centering. Each cell is 64 × 56 pixels. Play `evolve_needle_cactus_<direction>`, with underscores in diagonal names, using offset `Vector2(-32, -42)` at the stationary floor anchor.

After evolution, switch to the matching Needle Cactus idle in the eight-direction firing pack and set the offset to `Vector2(-18, -29)`. The gameplay code owns targeting, projectile damage and timing. The staged B1F preview shows a first shot after each transition.

The review requires the V5AB redesign scene and the Needle Cactus eight-direction firing pack. Copy the `tools` directory, including the review rat walk texture, and run with an existing output directory.

```text
godot --path <project> --resolution 960x540 --script res://tools/rt/v5/needle_cactus_evolve_8d_review/needle_cactus_evolve_8d_capture.gd -- res://tools/rt/v5/needle_cactus_evolve_8d_review/needle_cactus_evolve_8d_view.gd <output-folder>
```
