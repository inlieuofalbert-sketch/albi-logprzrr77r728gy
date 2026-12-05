ALBI MUST EAT: STAGE-1 SLEEPING SEEDLING v1
Review candidate, not owner-approved final production art.

Native 80x56 transparent cells. Ground contact (61,38). Match world planting position by subtracting this anchor when using top-left rendering. Do not resize the native sprite. Display the 480x270 game at integer 2x with nearest filtering.
Atlas 640x168, eight columns, three rows. Play frames 0-15 at 100ms each; loop 1.6 seconds. Frame16 is the corrected terminal/rest reference, excluded from playback. Runtime preview is 60fps; this is not 60 unique authored poses per second. Generated exit snapped back abruptly and differed from the reference by12pixels: output frames9 and10 reuse source2 and1 in reverse, and frames11-16 reuse source0 for a clean resting seam. This pass includes intentional held/reused poses, not16 unique drawings.
Use seedling_sleep_v1.tres beside its atlas; if moving files into Claude's project, rewrite its res:// atlas path. AnimatedSprite2D: centered=false and offset=Vector2(-61,-38).
This is a non-attacking newly planted stage. It remains asleep; growth duration and transition triggers belong to the simulation and are not specified by this loop. No combat or food events.

New art: PixelLab static reference (5 generation units), PixelLab animation (2). Starting balance720; isolated job cost7. Reference was translated +22,+2 without resizing. Animation received exact locked-palette cleanup and a fixed basal strip restored from the reference at y>=34. Raw exports retained. No ChatGPT image generator used for these production frames; the approved design concepts were ChatGPT image generation.

Preview: Windows Godot4.7.2, isolated scene, 192frames at60fps. B1F v6 static background capture reused for context; no main project modifications or combat tests. Editor import logged an editor-settings safe-save warning; runtime render error log was empty. No claim of exact perspective calibration from a concept prompt.
Three plants in preview have staggered phases. The enlarged inset is4x native; output video is2x native. Effects drool/Zs and growth stages2-4 remain queued. No new PixelLab variants spent.

Existing locked Albi master, feeding atlases, mouth-entry timing, simulation, and baselines preserved. Claude should review before integrating this new cactus seedling in place of historical leafy sprout art. Do not treat this art as approval of unresolved aggro or evolution rules.
