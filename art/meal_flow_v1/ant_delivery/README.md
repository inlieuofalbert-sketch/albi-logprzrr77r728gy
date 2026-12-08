# Albi Must Eat · Ant meal delivery

Transparent native atlas, 20 columns by 8 rows, 16×16 px cells, foot pivot (8,10).
Use nearest-neighbor filtering. Direction rows are ant facing, S through SE.
Pickup and set-down are six poses each, once. Loaded walk is eight poses, looped.
Preview pacing uses 10 FPS. The ant walks backward under load, so its facing is opposite its travel direction.

Keep prey as a separate sprite at its normal size. Put its leading grip point at the
ant pivot plus the frame's grip_px. Apply prey_lift_px upward to the visual
position only. The ant art draws in front of the cargo. During pickup, attach on
frame 3. During set-down, settle to the floor on frame 2 and release on frame 3
(zero-based). World movement, corpse ownership and route validity belong to gameplay.
Start the existing rootvine route after the corpse has been released. In the GIF
the rat and roach land at their existing left route's staging point. Each crop
is taken from the corresponding existing route, so it stays aligned at the swap.

The preview is an isolated 50° sewer sequence at 480×270 native, shown at 2×.
It reuses the existing walk, rootvine, prey, and Albi feeding art. The PNG contains
the worker states alone. Continue to use the existing gameplay assets for prey,
rootvine and Albi.
