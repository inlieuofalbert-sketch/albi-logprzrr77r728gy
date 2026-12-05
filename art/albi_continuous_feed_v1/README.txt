ALBI MUST EAT - CONTINUOUS INTERRUPTED FEED v1
December5,2026. Rat and roach. Completed art preview, pending human review and Godot integration.

TIMELINE (60fps,144frames,2.4seconds)
0-26 capture and grip.
27-74 held meal: position paused, prey and vine phases continue.
38-61 Albi defensive bite on an independent body track during the hold.
75-97 resume pulling with continuing prey/vine phases.
98-102 enter visible mouth (feed-local frames50-54).
103 prey disappears (feed-local frame55).
104-124 gulp and retract.
125-143 innocent idle. Video adds30 idle frames after the asset ends.

NO-JUMP RESUME
Unlike concatenating standalone clips, this composite keeps a global prey phase(mod24) and vine phase(mod32) throughout capture, hold, bite and resume. Only the feed-position progression pauses. Frames26/27 and74/75 have identical grip coordinates; phases advance one tick without reset. The path resumes smoothly from that position. No need to wait for the1.6second holding loop to end. The800ms hold is an illustrative preview choice, not a gameplay rule or mandatory pause.

IMPORT
80x56 transparent cells;8columns x18rows;144frames in each body/rear/prey/front/mouth_front atlas. Draw in that order, then existing external stone lip. Origin(179,128); mouth(61,30) cell/native(240,158); ground contact(240,166). Native480x270,2x viewport960x540, nearest filtering. Install species folders under res://art/albi_continuous_feed_v1/. Five tracks share the continuous demo clock. Included SpriteFrames have no event callbacks.
This baked demo is for isolated review. Runtime should preserve separate phase clocks and paused feed progress, rather than requiring this exact800ms interruption. Only the completed-grip interruption is demonstrated; arbitrary interruption positions need additional validation. Attack hitboxes and damage are not part of this asset.

SIMULATION AUTHORITY
Do NOT delay the game's food event to match this demo. The demo assumes an800ms interrupted meal for illustration. In the real build, animation timing must follow the confirmed simulation swallow, with exactly one food award. No swallow/food event occurs during the defensive bite. Global frame103 equals local feed frame55 only in this baked demo. No game rules or source project were edited.

PROVENANCE / TESTS
Existing PixelLab vine/prey art and approved Albi body reused. Motion sequencing, coil split, stem/path, phase-continuous resume and compositing authored locally. No new generation or credits. Original assets preserved.
Validation.json checks start/end identity, uninterrupted phase advancement, grip-coordinate continuity, prey presence before swallow, absence afterwards, and visible mouth entry through both foreground masks. Local frame/contact inspection only; not Godot-tested or human-playtested. These checks do not guarantee subjective animation quality. Review previews at gameplay size before approval.
