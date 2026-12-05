Cactus sprout v1 kits (catalog 77.25 + Sprout Melee Right v1), copied unchanged from the ChatGPT inbox
packages (archived in docs/art/reference/sprout). Each folder: atlas.png (= the kit's seedling_sleep_atlas_v1.png;
the kits reuse that legacy filename), manifest.json, README.txt, final_validation.json.
All REVIEW CANDIDATES. 80x56 cells, anchor (61,38), 8-column 640x168 atlases.
Used by the integration build: stage1..4_sleep (16 frames x 100 ms, loop) while an offspring grows; wake
(17 frames x 50 ms, once, hold 16) right after the simulation reports it grown. Not used: awake_idle and
melee_right (the simulation has no grown cactus-sprout unit; sprout melee and aggro rules are unresolved).
