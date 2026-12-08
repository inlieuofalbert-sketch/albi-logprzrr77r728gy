# Needle Cactus eight-direction firing

The atlas adds eight facings for the rooted Needle Cactus in Albi Must Eat. The B1F review stages a rat in each direction to demonstrate the launch alignment.

Copy the `art` directory into the Godot project root. Load `art/needle_cactus_8d_v1/needle_cactus_8d_frames.tres` in an AnimatedSprite2D. Use nearest-neighbor filtering. Each frame measures 40 × 36 pixels. For a node positioned on the floor at the root anchor, disable centering and set its offset to `Vector2(-18, -29)`.

Rows run east, northeast, north, northwest, west, southwest, south, southeast. Atlas columns are idle, windup, fire and recovery. Use `idle_<direction>` and `shoot_<direction>` with underscores in diagonal names. The non-looping shoot animation starts with windup and releases the projectile on animation frame 1. Latch the selected facing through release and use the corresponding cell-space coordinate from `fire_muzzles` in the JSON file. Convert it to node-local coordinates by subtracting `Vector2(18, 29)`.

For the B1F review, also copy `tools` to the project root. The review requires the V5AB redesign scene and its existing art. The staged capture can run with an available graphical display.

```text
godot --path <project> --resolution 960x540 --script res://tools/rt/v5/needle_cactus_aim_review/needle_cactus_aim_capture.gd -- res://tools/rt/v5/needle_cactus_aim_review/needle_cactus_aim_view.gd <existing-output-folder>
```
