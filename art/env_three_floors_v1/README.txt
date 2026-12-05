ALBI MUST EAT — THREE FLOORS v1 — December 5, 2026
Status: art review candidates. Existing game builds and baseline artwork are untouched.

ART DIRECTION
B1F Brick Sewer Junction: teal utility brick, aged bronze pipework, restrained edge vegetation.
B2F Old Stone Vault: arched back-wall masonry, slab courses and more hanging growth.
B3F Overgrown Cistern: recessed wall openings, mineral-stained floor and the densest peripheral growth.
These are three treatments of the same arena footprint, not three new gameplay layouts. Preserve the shared entrance lanes and feeding coordinates. Panel C remains deep teal stone and aged bronze with bright living plants. The 50-degree camera is matched visually from the approved 2D reference; it is not a calibrated 3D camera render.

PIXEL CONTRACT
480 x 270 native viewport. 960 x 540 default window, integer scaling and nearest filtering.
Actor cells: 80 x 56. Feeding cell origin: (179,128).
Albi contact: (240,166). Mouth guide: (240,158). Left root socket: (200,170).
Central combat region approximately x110..370 / y110..235 remains low contrast.
No bloom, camera shake, full-screen distortion or bright ambient sparks in this pass.

FILES AND LAYERS
raw/b1.png through b3.png: unchanged PixelLab background originals.
project/floors/bN/00_architecture.png: transparent native canvas, rear architecture y0..79.
01_floor.png: floor and side structures y80..261. Side structures remain part of this plate.
02_foreground.png: bottom border y262..269.
These three static plates recompose to the exact original pixels. They are spatial cuts, not invented hidden surfaces; moving a whole architecture plate would expose gaps. Use them for compositing, not camera parallax.
water_mask.png: narrow lower side gutters, away from pipe mouths and walkable center.
placements.json: separate foliage sprite placements plus anchor metadata.
project/shared/water.png: PixelLab texture, moved by water.gdshader inside each mask.
shared/hanging.png and leaves.png: transparent PixelLab foliage sprites; foliage.gdshader pins one end, sways the free end in native-pixel steps and supports a growth reveal. Growth is a reveal of existing art, not a simulated branching root system.
shared/socket_lip.png: unchanged approved stone-lip overlay.
shared/albi.png, rat.png and roach.png: existing artwork reused for scale and readability checks, not newly generated enemies.
air.gdshader: locally authored, low-opacity edge haze.
review.gd: separate PointLight2D lamps, small LightOccluder2D bracket shadows and eight ambient particles. These are engine effects, not baked into the new PNGs. Painted masonry shading remains in the source art; a full per-pixel normal-map relighting pass is not included.

PREVIEW
Open project/project.godot in Godot 4.7.2 or a compatible Godot 4 version. Other versions have not been tested.
Keys: 1/2/3 select floor; E toggles ambient effects; Space pauses motion; G reveals/retracts foliage.
Preview characters are static scale witnesses. This package does not demonstrate attacking mobs or replace gameplay rules.
previews/ contains actual Godot captures and three-second 60-fps ambient clips. Clips are recorded at fixed simulation steps, not proof of real-time 60-fps performance on minimum hardware. Loop boundaries are not guaranteed seamless.

PROVENANCE AND COST
New PixelLab art: three 480x270 Pro backgrounds (25 generations each), hanging foliage, low leaves, water texture (1 each): 78 generations total.
Balance before 827.10; after 749.10. No new character or projectile generations.
Job IDs: B1 1e089040-ebb9-4281-ab1a-78976ad1c272; B2 44949173-d39d-4836-b3d7-9068a4c9f28c; B3 0aa3d4e3-e216-442a-80ef-60b7a047944f; hanging 258a0152-6b20-42c5-b5a2-7eedbc07eee3; leaves be1b39ad-6055-4418-8954-15a364c0a7c7; water 53f28e14-a09b-43f5-85d8-152f19643d26.
Local authored work: exact layer separation, placement masks, Godot shaders and scene, previews and integration notes. No other image generator used.

NEXT: PROJECTILES
Recommendation: build three shared attack families after background review: fast needle with a clean tip and two-frame launch flash; heavier thorn with readable silhouette and a short impact burst; arcing seed with a small contact puff. Magic can reuse this event/impact pipeline with stronger hue accents.
Use simulation-owned hit events and pooled visuals. Rotate or move sprites without changing their native art scale. Keep trail, projectile, impact and optional light separate. Reserve the brightest values and briefest flashes for the projectile tip/contact. Use local lights sparingly; avoid covering enemies in bloom or ambient particles. Add GPU particles only when the target renderer and measured benefit justify them; this compatibility preview uses CPU particles for its small ambient count.
Benchmark representative wave density on target hardware before raising effect counts. More effects is not automatically better readability. No projectile art, projectile gameplay or balancing changes have been made in this package.

REFERENCE DOCS
https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/canvas_item_shader.html
https://docs.godotengine.org/en/stable/tutorials/2d/2d_lights_and_shadows.html
