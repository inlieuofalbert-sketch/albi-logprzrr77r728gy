ALBI MUST EAT - ANIMATED VINE HOLD v1
Rat and roach held-meal loops,96frames60fps,1.6seconds. No prey disappears and there is no swallow/food event. Separate body/rear/prey/front/mouth_front atlases,80x56cells,8x12. Five tracks share a clock; stone lip remains external. Install species folders under res://art/albi_vine_hold_v1/ for SpriteFrames paths.

PURPOSE
Replace a frozen meal with a struggling enemy and moving vine coils while Albi is busy. This package establishes the holding loop at the completed grip pose (vine feed frame26). It does not implement a defensive-bite overlay or engine interruption logic.

HANDOFF CONTRACT
Holding frame0 matches vine feed v1 frame26 in all layers (see validation). Loop combines24-frame prey phases and32-frame vine phases, repeating together every96frames. Albi stays in the held idle pose. An independent body-bite clip may replace the body track later while prey and coils continue. Do not make the body bite award food or hide the held prey.
Only the frame26 entry is supplied. Interruptions at other pull positions require a position-specific hold or continuity-preserving retarget; never snap them to this location. Resuming at an arbitrary loop phase requires phase-aware transition into the feed. Do not wait for a full1.6second loop if the simulation says resume: runtime blending/retargeting remains to be designed and tested. No seamless arbitrary-phase resume is claimed.

ART AND PROVENANCE
Reuses PixelLab vine v2 animation and existing rat/roach struggle artwork; phase sequencing, layer split and hold assembly authored locally. No new PixelLab calls or credits. Original assets/builds preserved. No game rules changed. Live struggle is not suitable for corpse holds.
Validated frame0 handoff identity and prey presence in all96frames. Local preview only, not tested in Godot. Review loop seam, grip drift and prey readability in-engine before approval.
