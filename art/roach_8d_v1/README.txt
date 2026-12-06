ALBI MUST EAT | SEWER ROACH COMBAT SPRITES v1

Eight facings in atlas row order: S, SW, W, NW, N, NE, E, SE.
The existing live roach supplies the reference. Walk, hurt, attack,
dodge, and death each have eight directions.

Import project.godot and press F5 to play the comparison. R replays.
Space pauses. Left and Right step through playback.

Copy the five roach_8d action atlases and roach_8d.tres to res://art/.
Cells are transparent 64x64 pixels and share pivot (32,39).
Use nearest filtering. A centered AnimatedSprite2D uses offset (0,-7).
Walk loops. Hurt, attack, and dodge play once and return to the
matching facing. Death plays once and holds its collapsed pose.
Animation IDs use action and compass suffix (walk_sw, attack_e, death_n).

The directional collapse is new review art. The pack also keeps the
byte-identical left-socket roach corpse pose for rootvine feeding.
Its separate grip anchor is in the manifest. Choosing between the
terminal combat pose and feeding pose is a gameplay integration step.

Timing and source animation IDs are in art/manifest.json.
The game owns movement, hit detection, damage, and food rewards.
