# Albi Must Eat · Prey state overlays

The transparent RGBA sheet is 384×192 native pixels. Cells are 48×32.
Columns are fresh, frozen, three thaw steps, and three spoiled poses.
Rows are rat left, right, front, then roach left, right, front. These
use the original rootvine handoff's rat and roach floor poses.

Draw the overlay at prey crop top-left minus (11,10). If you draw the
full existing 128×96 route cell instead, add source_crop_xywh x/y to
that route origin first. Use nearest-neighbor filtering. Existing
sprite and overlay should move together while the body remains in the
matching floor pose. Return to the existing authored feeding frames
when the rootvine starts changing the body pose.

Let the game choose the frozen and thaw steps from its preservation
timer. End thaw on fresh or the current decay state. Spoiled poses
differ only in fly placement and can loop at 200 ms per frame.
The preview uses sample timing and native 480×270 game scale at exact 2×.
It compares the statuses in the B1F room with the original left prey poses.
