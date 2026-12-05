ALBI MUST EAT - MOUTH ENTRY CORRECTION v2

SHARED REQUIREMENT FOR EVERY EATING ANIMATION
Prey must visibly travel to Albi's mouth, never behind his torso, head or flower. Use an explicit mouth target and mouth-only foreground occlusion. Preserve prey visibility until mouth entry. Validate each species and variant at 1x gameplay speed and enlarged size. Any future animation that hides prey behind the whole body before mouth entry fails art review.

This package corrects the current rat and roach feeding candidates. Old approved baseline art and Godot project are untouched. This is an asset/import correction, not a changed gameplay rule. Older prototypes are superseded for mouth-entry behavior, not retroactively edited.

IMPORT CHANGE REQUIRED
Previously: rear / prey / front / body caused the body to conceal food.
Now back-to-front: body / rear / prey / front / mouth_front / existing stone lip.
The new fifth mouth_front track contains only the mouth-region foreground during frames50-54. Its aperture is transparent, leaving prey visible inside the mouth; the rest of Albi's body never masks approaching prey. Do not use the full body as the foreground mouth mask. Do not import these atlases into the old four-layer ordering.
Keep all five tracks on one shared frame clock. mouth_front is empty outside entry frames. New root loops release during final entry. Albi's body atlas is byte-identical to the existing source. Paths converge on cell(61,30), native(240,158), inside the visible mouth. Aperture guide: cell rect(51,25,18,9); revise per-frame mouth tracking if future body animation changes.

CONTRACT
96 frames, 60 fps, 80x56 cells, 8x12 atlas. Cell origin(179,128), Albi ground contact(240,166), root socket(200,170). Both prey are visible through frame54 and absent on frame55. Food remains awarded once by simulation; synchronize frame55 to the confirmed event.
Import species directory contents under res://art/albi_mouth_entry_v2/roach/ or /rat/ for included .tres paths. Nearest filtering, integer2x, native480x270. Source clips and old versions retained. Rat v2 reframes the corrected struggle poses; verify approach-to-feed handoff anew rather than assuming v1's exact endpoint still matches.

PROVENANCE AND LIMITS
Zero new PixelLab generations. Roach motion reused from PixelLab job962aad88-b5df-404f-b705-33eae7494dcb. Rat poses reused from Claude's corrected prey atlas. Local path, scale, shell alignment, grip loops and mouth-mask edits; existing Albi and environment reused. Not newly generated PixelLab footage.
Static contact and mouth-entry frames inspected; visibility counts included for50-55. Not tested in Godot. Both revised feeds are review candidates. No claim that old builds or every historical prototype has been patched. Claude must update draw order and test mouth visibility in the isolated scene before gameplay integration.
