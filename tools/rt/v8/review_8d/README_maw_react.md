# Wide Maw eight-direction reactions

This pack adds hurt and defeat to Wide Maw's eight-direction idle and bite set. The preview stages two rat bites from each direction. Wide Maw opens its jaw on the flinch, returns to idle, then slumps after the fatal hit.

Copy `art` to the Godot project root. Assign `art/wide_maw_reactions_8d_v1/wide_maw_reactions_8d.tres` to an AnimatedSprite2D. Use nearest-neighbor filtering and disable centering. Each cell is 64 × 52. The JSON lists the per-facing root anchors. Set the sprite offset to the negative root anchor on the stationary plant node.

Play `hurt_<direction>` or `defeat_<direction>`, with underscores in diagonal names. Keep the facing through each reaction. The hurt animation takes 9 frames and returns to the corresponding idle at the same floor point. Defeat takes 15 frames and holds its final pose until the gameplay code removes the plant. Both play once at 20 fps. Restore the Wide Maw idle offset when swapping back to the bite pack.

The B1F preview uses the V5AB redesign scene and the rat walk and attack textures provided under `tools`. Copy `tools` into the project root. The review captures a crop of the native B1F viewport.

```text
godot --path <project> --resolution 960x540 --script res://tools/rt/v5/wide_maw_reactions_8d_review/wide_maw_reactions_8d_capture.gd -- res://tools/rt/v5/wide_maw_reactions_8d_review/wide_maw_reactions_8d_view.gd <output-folder>
```
