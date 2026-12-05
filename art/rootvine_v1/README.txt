ALBI MUST EAT | ROOTVINE FEED HANDOFF v1

The comparison GIF shows rats on top and roaches below. Columns are left,
right, and front. These are the six close-up routes. The left rat pickup
has explicit approval. Treat the other routes as review candidates.

ASSET IMPORT

The folders rat/{left,right,front} and roach/{left,right,front} each have
ground, rear, prey, and front PNGs. Each route atlas contains 96 frames,
8 columns, 128x96 transparent cells. Use nearest-neighbor filtering.
In junction native coordinates, place route art at (176,122), and the
shared 80x56 body and mouth art at (179,128). Body, rear root, prey, front
root, mouth, and optional junction foreground lip draw back to front.
Use manifest.json for positions and the phase timing. The review area
images are also included. The source_timing folder retains prior timing
and grip data in the original packages' coordinate systems.

VARIABLE RANGE IN GODOT

The close-up clips are local to Albi. Keep the same art at every range.
Add the long stem at runtime (Line2D or a textured strip), using points
supplied by gameplay navigation. Save the actual corpse grip at the time
of capture. The world-space path starts at the chosen socket, passes
through that route's authored staging grip, and ends at the corpse grip.
Route the extension and return around blocking terrain using the game's
legal paths. Measure reach using the same routed distance used to extend.

rootvine_travel.gd samples the ordered polyline. Grow visible_root(distance)
toward the corpse. Once gripped, add delta * drag_speed to the cumulative
drag distance each tick and pass it to during_drag. Drag speed is independent
of extension range. The returned polyline's last point is the moving grip.
Move the existing corpse sprite with that grip, retaining the art and its
anchor offset. An upgraded range changes which routes are possible. A
map-wide upgrade can remove the distance cap on any connected legal path.

As the returning grip reaches the staging anchor, replace the moving
corpse sprite with the aligned local prey track. The staged pose is
identical through frame 28, so frame 29 starts the authored short pull.
Transition the dynamic stem to the route's authored stem at this handoff.
Use the matching ground PNG as the visual reference. For a target already
at its staging anchor, play the full local clip directly. Add the shared
normal or quick chew, then gulp and settle after the feed clip.

Preserve the existing simulation as the owner of corpse claims, releases,
and the confirmed swallow payout. Frame 55 is the local art's prey-clear
marker. The later gulp is a presentation beat. Interruption, rerouting,
and the exact mapping from a gameplay socket to the art are integration
work. The included junction sockets are authored at one reference camera.
Other floors should supply actual world-space anchors and legal paths.

VERIFICATION

Godot 4.7.2 checked the six atlases, frame-by-frame staged hold continuity,
prey clearance, and path sampling on zero-distance and long curved routes.
This package is for isolated review and integration.
