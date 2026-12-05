ALBI MUST EAT - STAGE 2 SLEEPING CACTUS v1
Review candidate. Growing, non-attacking plant with closed eyes, yellow-green body, pink crown bud and blue-green basal leaves. Not approved final art until Will reviews.

80x56 transparent cells, anchor(61,38), 640x168 atlas,8columns. Play0-15 at100ms per frame,1.6second loop. Terminal16 retained outside playback. SpriteFrames resource assumes atlas at res://seedling_sleep_atlas_v1.png; rewrite path if integrated in a subfolder. centered=false, offset=(-61,-38). Native480x270 at integer2x with nearest filtering. Runtime60fps is not60 unique drawings per second.

PixelLab source reference:2dda38ee-b9cd-486e-b2a9-5f1c08d6ad54,24x24, padded to80x56 without resizing. Earlier reference d2cd644c-8713-40cd-baea-e37f24c96649 was44px tall and rejected; seedling_raw.png retains it for history only. DO NOT IMPORT oversized rejected reference.
PixelLab animation:b0063719-5ab1-454a-bad2-11c62aefce40. New source art and animation are PixelLab; ChatGPT concepts guided the design. Deterministic postprocessing maps any drift to the43color palette, restores reference basal strip y>=34, and restores terminal/rest frames15-16 tosource0. Raw exports retained.
Cost12generation units:5 rejected size draft+5 bounded24x24 reference+2animation. No animation retry. Drool and Zs remain queued as separate overlays, not baked into these frames.

Isolated Windows Godot4.7.2 visual preview uses B1F v6 still for context, phase-offset seedlings and4x expression inset. No main game edits, simulation integration or human gameplay test. Ground-contact, palette and loop validation in final_validation.json. Existing Albi master/feed layers untouched. Growth rate, aggro, stats and evolution triggers remain simulation decisions.
Art direction cleanup: source8-12 over-stretched the body. Final source order is0,1,2,3,4,5,6,7,6,5,4,3,2,1,0,0 with terminal0. Reused poses give a controlled exhale and exact seam; not16 unique drawings.
