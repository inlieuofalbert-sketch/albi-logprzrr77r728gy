ALBI MUST EAT | POLITE LITTLE DINER v1

Extract and import project.godot into Godot 4.7.2. Press F5 to play the
loop, R to replay, and Space to pause. The preview includes a short
hold before and after the one-shot animation.

The one-shot takes 106 ticks at 60 FPS (1.77 seconds). The left rootvine
wraps the limp rat and drags it headfirst. Albi pauses, opens wide, shows
both rows of teeth, snaps shut, and follows with a quick cheek bump
and gulp. The final idle is the same source pose as the opening idle.

This alternate feeding performance uses the existing rat corpse,
left rootvine tracks, and toothy bite. It plays the original mouth
sequence from frames 46 through 63 in order at full speed. The roots,
prey, face, and mouth remain separate tracks. Use timing.json to sample
the layers. It records all 106 ticks and the phase boundaries.

Prey clears once at presentation tick 81. Production feeding rules,
rewards, and Quick Chew balancing belong to the existing game systems.

The headless Godot check verified duration, the continuous 18-tick
mouth action, prey clearance, root retraction, and the return to the
opening idle pose.
