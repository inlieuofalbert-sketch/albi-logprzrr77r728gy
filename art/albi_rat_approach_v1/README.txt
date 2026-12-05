ALBI MUST EAT - RAT APPROACH v1 - December 4, 2026

REVIEW CANDIDATE, NOT AN APPROVED GAMEPLAY CHANGE

NEW PIXELLAB ART
Walk: job 0a155064-be28-46d7-8a6a-a656f3b0d86b. 24-frame loop, 400 ms at 60 fps. Raw output had an additional endpoint frame; omitted from loop.
Settle: job 36e1a301-679f-472c-a727-385896d44f00. 12 frames, 200 ms at 60 fps. Final frame explicitly replaced with the exact corrected source frame 0. Raw output retained separately in production workspace.
Cost: 2 subscription generations. Balance 841.10 -> 839.10. No dollar credits spent.

REUSED ART AND LOCAL ASSEMBLY
Approved junction background, stone lip, Albi body, roots and corrected feeding rat are reused. No new feeding-body or root animation was generated. Pipe exit uses walk frames and local translation/occlusion; it is not a separate AI-generated emergence animation.
Existing feed appended to preview for continuity; known root-base float remains in that existing footage. It is not fixed by this package.

IMPORT
Put this directory at res://art/albi_rat_approach_v1/ for the supplied SpriteFrames paths. Walk and settle atlases: 8 columns, 80x56 transparent cells. walk.tres loops; settle.tres does not. Use nearest-neighbor filtering, no mipmaps, integer 2x display. A frame lasts 1/60 second.
Separate tracks remain rear / prey / front / body. Approach rear/front root tracks are blank (empty_root_track.png). Use existing Albi body frame 0 throughout approach, at fixed cell origin (179,128). Keep existing foreground stone lip. Do not move Albi with the prey node.
At handoff, prey cell origin is (179,128), Albi contact (240,166), left root socket (200,170), all in native 480x270 space. For an uncentered sprite use the cell origin; for a centered 80x56 sprite add (40,28). Display viewport is 960x540.
Final settle/011.png is byte-identical to corrected_feed_000.png, extracted from Claude's prey_native_atlas_gripfix_v1.png. Source atlas SHA256: A16F6AC81E94CDADC99CA43F9575EF57AEC69BE735036BBDC65445805981FEBE.

PREVIEW TIMELINE (60 fps)
0-23: pipe exit, 400 ms; same walk cycle translated from cell origin (-8,128) to (25,128), masked by existing pipe lip at x<34, y120..189.
24-215: eight walk loops, 3200 ms; cell origin (25,128) to (179,128). Nominal stride 19.25 native pixels per cycle. This is illustrative travel, not authoritative movement speed.
216-227: settle, 200 ms; fixed origin (179,128).
228-323: existing 96-frame feeding animation, 1600 ms. Existing swallow is feed frame 55. It must be synchronized to simulation, not used to grant food.
324-353: final idle hold, 500 ms.
The preview resets after its ending; the entire preview is not a seamless animation loop. The walk cycle itself loops.

SIMULATION INTEGRATION
Drive walk phase from distance travelled, adjusting cycle speed to simulation velocity. Stop movement before settle. Avoid duplicating endpoint holds. Do not teleport arbitrary corpses or enemies into this lane. The staged approach does not solve general-position capture. Keep food awarded once by simulation, independent of playback. Live capture remains a rule proposal requiring implementation approval.

VALIDATION AND LIMITS
Inspected contact sheet and scene endpoint; confirmed exact endpoint file identity. Preview composited outside Godot. Supplied .tres resources have not been loaded in Godot in this pass. Windows gameplay and human testing remain outstanding. Judge feet/sliding, subtle southeast-facing rat versus eastward route, and the settle transition in motion before approval. 60 fps playback alone does not guarantee 60 distinct poses per second.
Original art and D:\MagicalGardener project were read only and preserved.
Queued: root-base correction, holding loop/bite overlay, chained recovery, roach prey adaptation; piercing roots and binding vines later.
