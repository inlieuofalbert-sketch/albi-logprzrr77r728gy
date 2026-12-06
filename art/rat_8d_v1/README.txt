ALBI MUST EAT | SEWER RAT COMBAT SPRITES v1

Eight facings in atlas row order: S, SW, W, NW, N, NE, E, SE.
The turnaround uses the current live sewer rat as the reference.
Walk, hurt, attack, and dodge each have all eight directions.

Import project.godot to watch the clips. Press F5 to play, R to replay,
Space to pause or Left and Right to step.

Copy the four rat_8d action atlases and rat_8d.tres to res://art/.
Use the 64x64 transparent cells, common pivot (32,39), and nearest
filtering. For a centered AnimatedSprite2D, set offset to (0,-7).
Walk loops. Hurt, attack, and dodge play once and return to their
matching facing. Animation IDs use the action and compass suffix,
for example walk_sw, hurt_n, attack_e, or dodge_se.

Motion timing, source job groups and provisional bite frame are in
art/manifest.json. Hurt recoils, attack lunges toward the muzzle, and
dodge hops backward while retaining its facing. The little offsets
are visual cues. The game owns movement, hit detection, cooldowns and
damage. These sprites can be evaluated in a standalone review.

Existing death material included here is the untouched rat corpse
pose from the left-socket handoff. This is the staged terminal pose,
with its own cell and grip anchor in the manifest. A separate existing
rat combat-death transition was not verified in the available assets.
The corpse remains compatible with the existing feeding handoff.
