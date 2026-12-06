ALBI MUST EAT / SELECTED IMAGE PARCHMENT HUD

Use this art in place of the drawn V2/V2.1 plates. Selected_Reference.png is
the exact selected image. Selected_HUD_Art.png is its text-free transparent
extraction. The extraction can have small edge and texture differences from
the reference. The empty wells and portrait space are ready for live UI.

Drop albi_photo_hud/ in the Godot project root. Load atlas/*.tres into separate
TextureRects. layout.json maps each atlas region and approximate live
text/portrait/fill slot to the 480 x 270 viewport. The hanging tags share
an atlas region with the plate each attaches to, preserving their hooks.
The lower-right card and bottom dock are independent controls. The full master
is also available for use as a single alignment overlay. Inspect the common
edge between the care card and the dock at integration size.

Use provided Roboto Condensed at weight 600 for labels and 700 for headings.
Keep names, values, timers, hotkeys, portraits and colored meter fills live.
Use the V2.1 behavior and the same input mappings, combat, economy and saves.
Match the selected source placement and keep Evolve in the bound dock. The
characters and arena in the source are reference material. Render those
from the game scene. This plate covers the HUD art only. New modal sheets,
hover/focus states and game wiring are integration work.
