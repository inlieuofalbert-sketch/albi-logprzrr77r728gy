# Common Sprout to Wide Maw in eight directions

The Common Sprout pulls down toward its roots, then grows into Wide Maw and opens its jaw. All eight sequences end on the corresponding combat idle at the same floor point.

Copy `art` to the Godot project root. Load `art/wide_maw_evolve_8d_v1/wide_maw_evolve_8d.tres` on an AnimatedSprite2D with nearest-neighbor filtering and centering disabled. Each cell is 72 × 56 pixels. Play `evolve_wide_maw_<direction>` once, with underscores in diagonal names. The JSON gives the row order and floor anchor for each facing. The 32-frame animation plays at 20 fps.

Use that facing's negative root anchor as the sprite offset. On completion, switch to the matching `idle_<direction>` animation from the eight-direction Wide Maw Bite pack and apply its idle anchor on the same plant node. The transition can be selected independently of target detection and damage.

To replay the B1F capture, copy `tools` into the project root as well. It requires the V5AB redesign scene and the eight-direction Wide Maw Bite pack.

```text
godot --path <project> --resolution 960x540 --script res://tools/rt/v5/wide_maw_evolve_8d_review/wide_maw_evolve_8d_capture.gd -- res://tools/rt/v5/wide_maw_evolve_8d_review/wide_maw_evolve_8d_view.gd <output-folder>
```
