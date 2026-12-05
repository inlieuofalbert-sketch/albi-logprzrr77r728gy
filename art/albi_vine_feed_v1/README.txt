ALBI MUST EAT - BINDING VINE FEED v1 - RAT AND ROACH REVIEW CANDIDATES
December5,2026

Two complete96-frame sequences,60fps,1.6seconds. Same Albi body animation, species-sized grips and separate enemy artwork. Each has body/rear/prey/front/mouth_front tracks. Back-to-front draw order is exactly that list, followed by the existing stone lip. Never put the full body above the prey.
80x56 transparent cells,8x12 atlases. Cell origin(179,128), mouth target(61,30), native(240,158); root socket(200,170), stem extends one pixel beneath lip. Install rat/ and roach/ at res://art/albi_vine_feed_v1/ to match supplied SpriteFrames. Nearest filtering, integer2x, no mipmaps. All five tracks use one shared clock.
Timing:0-7 emergence;8-26 sequential tightening;27-49 pull;50-54 mouth entry;55 prey absent;56-76 release/retraction;77-95 innocent idle. Preview adds30 idle frames. Mouth visibility tests include both front vine and mouth mask. No food award from animation; simulation owns one award and frame55 synchronization.

PROVENANCE
Zero new generations this pass. PixelLab binding-vine v2 frames reused from job7677d150-4279-4e44-80ad-17e1fdf9ecea. Two coil regions cropped and resized to prey; upper and lower portions split into rear/front layers. Connecting stem, timing, grip path and release were authored locally. This is a locally assembled feed using PixelLab artwork, not a newly generated full feeding animation.
Rat uses Claude-corrected prey poses. Roach uses PixelLab struggle job962aad88-b5df-404f-b705-33eae7494dcb. Albi body atlas reused byte-for-byte. Map and foreground stone lip reused. No original assets/builds overwritten.

REVIEW / IMPORT LIMITS
Not tested in Godot or by a human in gameplay. Candidate visuals and mouth visibility checked locally. Coil split is a simple image-space split, not a 3D rig; review intersections, grip stability and leg readability at gameplay speed. Walk-to-capture handoff must be validated for each species. Live struggle is not suitable for corpse feeding. No live-capture, damage or balance rules implemented.
