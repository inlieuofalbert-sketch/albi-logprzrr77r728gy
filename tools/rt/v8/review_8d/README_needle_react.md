# Needle Cactus hurt and defeat

The pack provides eight directional hurt animations and eight directional defeat animations for Albi Must Eat. The B1F review stages two rat bites, first showing a flinch and recovery, then a collapse into a dry stump.

Copy `art` to the project root and load `art/needle_cactus_reactions_v1/needle_cactus_reactions.tres`. Use nearest-neighbor filtering and turn off centering for an AnimatedSprite2D. Each frame measures 40 × 40 pixels. Set the reaction sprite offset to `Vector2(-20, -30)` when the node sits on the cactus root point. The aiming pack uses its own idle offset, `Vector2(-18, -29)`. Apply the respective offset when changing SpriteFrames to keep both resources anchored at the same floor location.

Play `hurt_<direction>` or `defeat_<direction>` using the cactus's current facing and keep it through the reaction. Direction names are `east`, `north_east`, `north`, `north_west`, `west`, `south_west`, `south`, and `south_east`. The hurt clip runs for 0.40 seconds. The defeat clip runs for 0.60 seconds and ends on a stump that can hold until gameplay clears it. Both animations play once at 20 fps. Let the existing gameplay state decide when a hit interrupts firing and when to remove the defeated sprout.

To replay the B1F review, copy `tools` to the same project root. The review requires the existing V5AB redesign scene and game art. Run the capture on a graphical display with an existing output folder.

```text
godot --path <project> --resolution 960x540 --script res://tools/rt/v5/needle_cactus_reaction_review/needle_cactus_reaction_capture.gd -- res://tools/rt/v5/needle_cactus_reaction_review/needle_cactus_reaction_view.gd <output-folder>
```
