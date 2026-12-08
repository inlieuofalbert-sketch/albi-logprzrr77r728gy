# Wide Maw eight-direction bite

Wide Maw uses the same 13-frame bite timing in each of its eight facings. The B1F preview stages a close-range rat approach in each direction.

Copy `art` into the Godot project root. Load `art/wide_maw_8d_v1/wide_maw_8d_frames.tres` on an AnimatedSprite2D. Use nearest-neighbor filtering and disable centering. Each cell is 56 × 48 pixels. The JSON provides the direction order, root anchors, and bite contact points. Set the sprite offset to the negative root anchor for the selected facing.

Use `idle_<direction>` or `bite_<direction>`, with underscores in diagonal names. The bite runs once at 20 fps. Atlas and animation frame 6, indexed from zero, mark the snap for all eight facings. Subtract the root anchor from the bite contact point to put a visual cue in node-local coordinates. Existing combat rules decide reach and damage.

The atlas preserves the original east and west sequences. Northwest and southeast mirror the corresponding northeast and southwest art. The staged preview includes rat walk and hurt textures under `tools`; the Wide Maw animation resource does not depend on those textures.

To run the preview, copy `tools` into the project root. It also requires the V5AB redesign scene. Use a graphical display and an existing output folder.

```text
godot --path <project> --resolution 960x540 --script res://tools/rt/v5/wide_maw_aim_review/wide_maw_aim_capture.gd -- res://tools/rt/v5/wide_maw_aim_review/wide_maw_aim_view.gd <output-folder>
```
