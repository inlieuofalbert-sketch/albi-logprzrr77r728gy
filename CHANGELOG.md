# Changelog

## 2026-12-05: feed runtime v2 (branch feed-runtime-v2, isolated)
- Dec 5 feeding packages installed unchanged under `art/` (continuous, binding vine, holds, defensive bite, mouth-entry v2, rat approach, roach); originals in `docs/art/reference/feed_v2/`.
- `FeedV2Runtime` / `FeedV2View` / `FeedV2Bridge`: five-track mouth entry (body / rear / prey / front / mouth_front, then the stone lip), separate prey and vine phases that never reset, animated hold at the grip, body-track defensive bite, phase-continuous resume, real-position corpse slide, compressed chained recovery. RtSim and food timing unchanged.
- Replay `scenes/rt/feed_v2/FeedV2Replay.tscn` (9 scenarios) and isolated playable test `scenes/rt/feed_v2/FeedV2Test.tscn`.
- Checks `tools/rt/feed_v2/feed_v2_checks.gd` (27 ok, FAILS 0); notes `docs/rt/FEED_RUNTIME_V2.md`. No existing file changed except this changelog and the asset log.

## 2026-12-04 (evening): central sewer junction feed, integration v1 (isolated)
- Approved junction kit imported with the native-map contract (`assets/rt/junction_v1/`); originals kept unmodified in `docs/art/reference/junction_v1/`.
- `JunctionFeedClip` drives the four native tracks from one shared frame index; standalone replay `scenes/rt/junction/JunctionFeedReplay_v1.tscn` with replay, step, slow, close-up, anchor overlay and baseline/grip-fix toggle.
- `JunctionFeedBridge` maps the existing confirmed swallow (RtSim, unchanged) to the clip: frame 55 on the payment tick, cleanup on cancel, idle while a swallow is stalled before the grip. Isolated playable test `scenes/rt/junction/JunctionFeedTest_v1.tscn`.
- Grip-drift fix in an isolated prey copy (`prey_native_gripfix_v1`): torso-axis wobble 15.9 to 5.7 degrees. Approved baseline untouched.
- Checks `tools/rt/junction/junction_feed_checks.gd` (27, FAILS 0); notes `docs/rt/JUNCTION_FEED_INTEGRATION_V1.md`. No existing file changed; no builds re-exported.

## 2026-12-04 (afternoon, 3): camera pass closed at 50 deg
- Ordinary-wave 1x check recorded (`tools/rt/clip_ordinary_wave_graft.gd`); decision noted in `docs/rt/RT_PROTOTYPE_V1_NOTES.md`.

## 2026-12-04 (afternoon, 2): B1F camera locked at 50 deg; occlusion outline
- Gameplay camera locked at 50 deg; the player HUD camera switch is removed. 35 deg remains a developer comparison (`RT_CAMERA=35` or `-- --camera=35`).
- Living vermin behind Albi or an offspring get a thin warm bone inner rim on the hidden part only (`shaders/rt_occluded_rim.gdshader`, clip-children masks of the exact occluder sprite). Depth sorting unchanged; corpses never outlined.
- Measured at 50 deg: a rat behind Albi is never fully hidden (at least about 9% visible at contact distance, 5% even inside his footprint).
- Tools: `tools/rt/clip_rat_behind_albi.gd` (movie-maker 1x clip with per-frame visibility), `tools/rt/creep_edge_click_test.gd`. Scripted lanes use a test-only `path_to` on prey. The self-test now also captures an occlusion moment.

## 2026-12-04 (afternoon): B1F floor kit and camera comparison (real-time v1)
- B1F now draws the floor kit backgrounds (`assets/rt/b1f_floor_kit_v1/`, 50 deg default, 35 deg switchable from the side panel or `RT_CAMERA`), edge to edge with nearest filtering, replacing the panel C wall strip and the procedural bricks. Rules stay in flat ground coordinates; the view projects ground anchors, creep, ranges and the cursor with s = 0.7660 (50 deg) or 0.5736 (35 deg) around Albi's foot. Actors are depth-sorted by ground depth.
- World bounds now in ground units (`wall_y` 110, `h` 1400, side entries up to y 1100) so entries stay off-screen at both angles. Play checks: 26 of 26 still pass.
- Tools: `tools/rt/capture_camera_compare.gd`, `tools/rt/click_accuracy_test.gd`. Kit sources (overhead paving, rear bank) kept under `docs/art/reference/b1f_floor_kit_v1/`.

## 2026-12-04: Real-time rebuild, prototype v1 (separate scenes, data, save and build)
- New continuous, real-time game per Will's Dec 4 handoff: `scripts/rt/` (`RtSim` rules, `rt_game.gd` view, `rt_title.gd`), `scenes/rt/`, numbers in `data/rt_balance_v1.json`. Automatic combat; food on Albi or on offspring at any time; free placement on creep; bodies digested by creep or swallowed for more; one-charge grafts with withering and growing ends; a hands-off marked trial earns B1F; Albi descends to B2F Rust Drain and a rooted clone keeps the garden producing; death loses the run and one preserved seed carries its trait into the next.
- Checks: `scripts/rt/rt_play_checks.gd` (26 checks, FAILS 0). Notes and starting values: `docs/rt/RT_PROTOTYPE_V1_NOTES.md`.
- Build `builds/albi_realtime_v1_windows` with its own exe name, pck and user folder. Hex sources and every earlier build are unchanged.

## 2026-12-03 (night): V3.5 Individual Vermin experiment (separate rules, scene and build)
- Will waived the V2 human-playtest gate at 22:08; V2 and V3.5 are to be played side by side instead.
- New rules `HexRulesIndividual` (`scripts/hex/hex_rules_individual.gd`, extends `HexRules`) with numbers in `data/hex_floor_individual.json` (all experimental): one creature per hex with its own HP, shell and bite; visible pipe queues that release only onto the pipe hex or a free neighbour in a fixed order; no seedlings on pipe hexes; species instincts with fixed tie-breaks and an exact plant-phase preview (`plants_preview()`); waves of 8 / 12 / 16.
- Gates: `scripts/hex/hex_rules_individual_test.gd` (35 checks, FAILS 0; preview matched in 1,006 sampled states).
- Scene `HexFloorIndividual` (extends the v3.4 board; temporary sprites): HP in creature labels, queue badges, next-emergence rings, per-creature plant-hit preview in the inspector.
- Build `builds/albie_hex_v3_5_individual_test_windows`. `hex_rules.gd`, `hex_floor.gd`, `hex_floor_35.gd`, `data/hex_floor.json`, `project.godot` and every earlier build are byte-identical.

## 2026-12-03 (evening): B1F visual integration test (v3.4 visual test build)
- New separate scene `HexFloor35` (`scripts/hex/hex_floor_35.gd`): the same game on the 35-degree environment plate V4 with tide-driven water (`shaders/b1f_plate.gdshader`), the living root network, feeding and cultivation clips, combat feedback, tactical markers and intent icons, the textured HUD, tide segments, wave ripples, mastery pulse, wilt and rebirth. Every effect starts from a real rules event; reduce motion skips them all.
- `hex_rules.gd` reports `bud`, `fed`, `block`, `defeat` and attacker details on `bite`/`acid` (presentation only; tests and bot summaries byte-identical).
- Title Play target is now the project setting `albie/hex/play_scene` (default `HexFloor.tscn`, unchanged for V2); the v3.4 build sets it to `HexFloor35.tscn`.
- Asset import: `tools/import_b1f_v34.py`; log `docs/art/V3_4_INTEGRATION_LOG.md`; queue v6. V2 and v3-v3.3 builds untouched; the board is not migrated.

## 2026-12-03 (afternoon 2): approved simplified title, B1F plate layout package (v3.3 test build)
- **Title:** the approved concept `title_study_concept_simple_v3` is now the backdrop, with its painted Albie erased.
  - Upstairs Albie stands directly on the desk in his terracotta pot, with the root mat removed from the idle loop and a gentle sway.
  - The mage breathes while studying (`shaders/title_study.gdshader`, masked). The weather layers (stars, clouds, rain) appear on the window glass only.
  - No page flipping, lamp or gramophone. Reduce motion freezes everything. Menu polish is now frozen.
- **B1F environment plate package** in `docs/art/plate/`: the spec, layout JSON (37 hexes with centres and corners, pipes, walls, pot, exit, ledge, water polygon, HUD keep-out), and guide images. Generator: `tools_board_layout.py`. The board is not migrated.
- No rules or board changes. V2, v3, v3.1 and v3.2 are untouched; the new build is `builds/albie_hex_v3_3_test_windows`.

## 2026-12-03 (afternoon): prototype art integration (v3.2 test build)
All outstanding queue categories were delivered by ChatGPT and imported; see `docs/art/ASSET_QUEUE.md` v4 and `assets/hex/v3_2/import_log.json`. Originals are kept unchanged in `assets/hex/source/inbox_2026-12-03b/`. V2, v3 and v3.1 are untouched; the new build is `builds/albie_hex_v3_2_test_windows`. No rules changed.
- **Board (HexFloor):**
  - Rat and roach packs: small, medium and large, 2-frame idle at 4 fps.
  - Seedling, Brute, Spitter and Vat: 2-frame idle at 4 fps.
  - B1F Albie: four animated faces (content, hungry, alarmed, fed) in one locked pot. Hurt shows alarmed and feeding shows fed.
  - Brass valve: still until its pipe opens, then one full turn alongside the valve sound and the tide rise.
  - All sprites are pre-scaled offline to internal size and drawn at 2x with nearest filtering.
- **PerspectiveTest:**
  - Tiles: v2 test tiles. F7 toggles the grid overlay, which is still needed (see the queue).
  - Units: the whole cast stands on the 35-degree board.
  - Clicks: clicking Albie cycles his faces; clicking the pipe turns the valve.
- Reduce motion holds every sprite on frame 0 (checked: 0 changed pixels over 30 frames).

## 2026-12-03: prototype art import (v3.1 test build)
ChatGPT's 12/3 deliveries were reviewed and imported; see `docs/art/ASSET_QUEUE.md` v3. Originals are kept unchanged in `assets/hex/source/inbox_2026-12-03/`; imported versions are in `assets/hex/v3/`. V2 and the v3 test build are untouched; the new build is `builds/albie_hex_v3_1_test_windows`.
- **Title:** Will's approved upstairs Albie idle loop (with the pot and mat stabilised), the title logo, and the mage seen from behind (replacing the code-drawn placeholder).
- **HUD portrait:** all six moods now have their own art; "content" plays the idle loop. Magenta was removed from all ten portraits, including the six older ones.
- **Pipe ticket:** now uses the 9-slice frame (24 px margins).
- **B1F Albie:** the 4-frame Sprout idle (6 fps) on the board when he is content or hungry and healthy, and in PerspectiveTest at 60 px.
- **PerspectiveTest:** shows the test floor tiles with a grid overlay; F6 toggles the tile art.

## 2026-12-02 (late night): decisions 101-105, v3 test build
V2 (`builds/albie_hex_v2_windows`) is frozen for human playtesting and was not rebuilt. The test build is `builds/albie_hex_v3_test_windows`.
- **Title (101):** the mage's study at night. The mage is seen from behind at the left edge, studying a book; Albie dances on the desk. The mage is drawn in code until art item 010 is approved. A new "35-degree board test" button opens the perspective test.
- **Music (102):** `scripts/audio/music_director.gd` and `data/music.json`. A track plays only with a file, cleared rights, a commercial-use grant, a licence and a source. No tracks are included. The title has a Music toggle.
- **35-degree test (103):** `scenes/hex/PerspectiveTest.tscn` with a pointy-top board at 0.66, Albie in the Leyline Pot (60 px), an offspring, a moving pack, a pipe, roots that can be clicked, and exact picking.
- **Display modes (104):** pixel-perfect (whole-number scale, the default) or full-screen (fractional scale, nearest or linear filter). The UI moves into spare border space. Tested at 720p, 1080p, 1440p and 4K.
- **Early-wave bonus (105):** only the floor's first major wave qualifies, and only if it is called early and beaten.
- **Art pipeline:** `docs/art/ASSET_QUEUE.md` (also in Drive: Magical Gardener Art/hex_pipeline) with 11 specified assets, references, screenshots and render tests uploaded.
- Checks: rules test FAILS 0 (2 new checks for 105); legacy test FAILS 0; perspective picking 0 mismatches; clicks map correctly at 4 resolutions in 2 modes.

## 2026-12-02 (23:00 brief): hex prototype v2, production alignment
Brief "Prototype Alignment and Production" (decisions 78-100). New scenes; the alignment build is preserved.
- **Preserved:** `scenes/hex/HexTest.tscn` now runs on a frozen copy of its rules (`scripts/hex/legacy/hex_rules_v1.gd`, `HexRulesV1`, data `data/hex_test.json`), with its own passing test. `builds/albie_hex_windows` and `builds/albie_windows` are untouched.
- **Rules (`HexRules`, data `data/hex_floor.json`):** nutrition and **specialized nutrients** are separate (decision 82): each pack eaten gives nutrition (1 per vermin, +2 if swallowed whole) and 1 rat or roach nutrient; seedlings are fed nutrients, not nutrition. Seedling cost 2 -> 3 nutrition (balance: at 2 the low-risk-only bot won every seed). **Mastery no longer ends the run** (decision 83): the floor is marked mastered, and the player descends when ready (`descend()`). New previews for the UI: `offer_yield` (pipe ticket), `grow_preview`, `feed_preview`.
- **New scene `scenes/hex/HexFloor.tscn`** with the decision-85 HUD: portrait and clone HP top left; tide gauge, forecast and Call Wave top centre; nutrition, nutrients, hive mana, mage mana and Heal top right; collapsible inspector (mastery checklist, selection, log) on the right; contextual action bar bottom; End Turn bottom right; Descend after mastery. Select-then-act: click selects, clicking again or 1-4 acts, right-click/Esc cancels, Shift-click grows a root. Nothing reverses a pipe.
- **Greed moment:** hovering a pipe shows a ticket (species, pack size, nutrition range, nutrients, tide before/after, wave warning); the tide gauge pulses the forecast cells and the cistern water shows a dashed forecast line. Opening spins the valve, plays a valve sound, packs pop in, the tide and the cistern water rise.
- **Feeding:** recipients show what they would gain when a held pack is ready; meals float "+N nutrition +N nutrient" and send sap motes along the roots to the pot. **Roots:** growable hexes are ringed; hovering shows a ghost root with cost, gain, mastery count, reconnects and way-down.
- **Albie reactions** (content, hungry, excited, nervous, disappointed, celebratory, eating) from the six existing potted faces; **System** deadpan toasts at key moments; recipe clues for undiscovered species (decision 90).
- **Title scene** `scenes/hex/Title.tscn` (main scene of the v2 pack): dancing potted Albie, Play / How to play / Reduce motion / Sound / Quit. No music. No mage (decision 86 conflicts with Will's earlier "mage never fully shown").
- **Render test** `scenes/hex/RenderTest.tscn`: 960x540 world at integer scale with nearest filtering, three ways of shrinking the art, and the 35-degree hex squash next to the current one.
- **Sound:** seven short effects generated by Claude in code (no samples, no third-party rights).
- Pause menu (Esc), settings saved in `user://settings.json`, immersive mode (I), inspector toggle (Tab).
- Checks: rules test FAILS 0 (glutton 0/10, timid 0/10, gardener 10/10 about 24 turns); legacy test FAILS 0; scenes captured off-screen at 1920x1080; v2 pack verified with the Linux engine.
- Windows: `builds/albie_hex_v2_windows/`.

## 2026-12-02 (late): hex test, Phase 1 alignment build
Approved by Will at 20:53 after the 77-decision lock (answers Q1 B, Q2 B, Q3 A, Q4 B, Q5 A). Same scene (`scenes/hex/HexTest.tscn`). The old real-time game, `Main.tscn` and `builds/albie_windows` are untouched.
- **Mana with upkeep and dormancy** replaces waking plants each turn. Each active plant costs 1 mana a turn; what is left pays for the grabbing root and for eating. Key 5 toggles a plant between active and dormant, and it stays as set. If upkeep exceeds what the pot makes, plants go dormant by themselves, seedlings first.
- **Nutrition builds, mana maintains** (Will): roots cost 1 nutrition, a seedling costs 2 nutrition (was 2 energy), feeding a seedling is nutrition. "Energy" and "meals" are now mana and nutrition on screen.
- **Major wave:** the same size whenever it comes (34 vermin: rats 10, 9, 8 and roaches 7). Calling it early (W) pays bonus nutrition when it is beaten, 1 per empty step of the tide meter, **once per floor**, so it cannot be farmed.
- **Mastery (decision 25):** 27 of 35 hexes rooted, one major wave beaten, and a root on the **way down** (a marked hex at the front right). Replaces "every hex and two waves".
- **Any death of Albie ends the run.**
- **Mage Heal (H):** the mage has their own mana (4 max, starts at 2, +1 a turn). Heal costs 4 and gives little Albie 3 HP and every joined plant 2.
- **Rules card:** the rules open as a card over the board; F1 hides and shows it. Esc quits. The log has more room.
- **Windows build of the hex prototype:** `builds/albie_hex_windows/Play Albie Hex Prototype.bat` runs `AlbieHex.pck` (9.5 MB, hex scene, its art, data and shader only) with the engine file from `builds/albie_windows`. Made with `--export-pack` from a copy of the project whose main scene is the hex scene; the real `project.godot` is unchanged.
- Checks: 60 rule checks; bots over 10 seeds: passive loses, glutton 0/10, low-risk-only 0/10, gardener 10/10 in about 25 turns.
- Not built (later phases): evolution ranks, genetics, grafting, breeding, cuttings, digestion timers, status effects, a third vermin, more floors, permanent mage progress, Journal.

## 2026-12-02 (night): hex test, pipes version
Approved by Will at 19:06. Same scene (`scenes/hex/HexTest.tscn`, F6). The question this version asks: does the player put Albie in danger by choice because they want him to eat more?
- **No scripted vermin.** Six pipes each show an offer (small rat pack, roach colony, rat swarm, mixed swarm). Nothing comes out until you **open** one (key 9, free). There is always at least one low-risk pipe.
- **Tide meter** (12 steps): +1 every turn and +1 or +2 for every pipe opened. When it is full the **major wave** comes from four pipes. **W** calls it early, at half size on an empty meter. Each wave after the first is 40% bigger. No pipes can be opened during a major wave.
- **Food scales with the pack:** 1 meal per vermin that came out of the pipe, +2 if absorbed whole. Major-wave vermin are worth 1 meal a pack.
- **At most two plants of a kind**, so rats alone give two Brutes and no more; Vats and Spitters need roaches.
- **Win:** roots on all 35 hexes and one major wave beaten. **Lose:** the clone dies ("the leyline will grow another").
- **Clone Albie on the board:** the cute cactus sits in the Leyline Pot on the centre hex and makes the same faces as the Albie in the corner window (`assets/hex/clone_*.png`, cut from the potted sheet).
- **Kept between runs:** plant types you have grown, in `user://hex_discoveries.json`, shown in the status lines. Nothing else carries over yet.
- **Two waves to win (19:25):** the floor now needs two beaten major waves, the second 40% bigger. With one wave the low-risk-only bot won every game; with two it never does, and the bot that takes roach and swarm pipes at calm moments wins 9 in 10.
- **Moving water on the backdrop:** `shaders/hex_water.gdshader` on the cistern painting, steered by `assets/hex/backdrop_mask.png` (red water, green waterfalls, blue light shafts): slow swell, caustic light, glints, rings where the waterfalls land, streaks down the falls, breathing light shafts, the board's shadow on the water and a leyline glow under it that flares when Albie feeds. The water gets rougher during a major wave. Mist at the waterfalls and dust in the shafts are `CPUParticles2D`. One pass, no project settings changed.
- Checks: 48 rule checks; four bots over 10 seeds each (see `docs/PLAYTEST_LOG.md`).
- Not built: genetics, grafting, permanent growth stages, the six new plant types, mage spells, leylines, deeper floors.

## 2026-12-02 (evening): hex test converted to the hive rules
Will's choices this evening replace most of the first hex test's rules. Same scene (`scenes/hex/HexTest.tscn`, F6), same board, backdrop and vermin.
- **Root heart** on the centre hex replaces Albie on the board. If it dies, the floor is lost. Albie sits in his pot **upstairs**, shown in a corner window, and reacts (content, hungry, fed, alarmed, smug, asleep).
- **Energy** replaces action points: the heart makes 4 a turn, plus 1 for every 8 hexes of living root. Unspent energy is lost.
- **Plants sleep unless woken** (1 energy each, every turn). Awake plants attack by themselves as before. A sleeping Brute does not hold vermin.
- **Grabbing root** replaces bite, tongue and swallow: snatch a pack of 3 or fewer within 2 hexes (1 energy). It bites the heart while held. From the next turn, **absorb** it (4 meals, heart heals 1) or **hand it alive** to a plant.
- **Live feed:** a seedling fed live prey grows at once (rats: Brute, roaches: Vat). A grown plant is healed and boosted for 2 turns (Brute and Vat double damage; Spitter +1 range and ignores shells) and gives 2 meals.
- **Roots come from meals:** placing a root costs 1 meal and no energy. Meals also feed seedlings (two meals decide the type, as before). A plant kill gives 2 meals. The game starts with 4 rat meals.
- **Win by covering the floor:** all 35 open hexes rooted and joined to the heart. The wave still comes on turn 10 (smaller: 8, 6, 5, then 6), and after it the pipes drip a pack every 2 turns until the floor is covered.
- "Clones" are now **plants** and "blanks" are **seedlings** in the code and on screen. Brute 7 HP / 3 damage, Vat 5 HP / 2 damage, heart 12 HP.
- New art cut from Will's ChatGPT sheets: `assets/hex/heart_{healthy,feeding,hurt,dormant}.png`, `assets/hex/pot_{content,hungry,fed,alarmed,asleep,smug}.png`. The old `unit_albie_*.png` poses are no longer used. The four plants still use the old Brute, Spitter, Vat and blank sprites.
- Checks: 29 rule checks + three bots (doing nothing loses on turn 8; growing plants but never waking them loses on turn 12; feeding, waking and spreading roots wins on turn 32 with 7/12 HP).
- **Twin pots (19:05):** the board piece is now the **Leyline Pot** (`heart_*.png` recut from `leyline_pot_sheet_chatgpt_v1.png`; still called the heart in code). On-screen text says pot. Rules unchanged.
- Not built yet: the six new plant types, growth stages, the mage's spells, leylines, tide meter.

## 2026-12-02: hex test scene (fight + feeding prototype)
- **New, separate scene** `scenes/hex/HexTest.tscn` (open it and press **F6**). The tower-defense build (`Main.tscn`, F5) is untouched.
- Rules in `scripts/hex/hex_rules.gd` (no drawing), view and input in `scripts/hex/hex_test.gd`, every number in `data/hex_test.json`.
- What it tests (Will's choices, 12/2): rooted Albie on a 37-hex board, **root lines** (clones only work while connected; a pack that sits on a root for a turn chews through it), **packs with counts** ("Rats x5"), Bite, Tongue pull, **swallow whole at 3 or fewer** (clean: 2 meals + 1 HP; a messy kill gives 1 meal), **blank clones** fed into Brute (rat + rat), Vat (roach + roach) or Spitter (rat + roach), visible enemy intent, then one wave at turn 10.
- Left out on purpose: the mage, tide meter, leyline hexes, drop tokens, mutations, the town.
- **2.5D floating blocks** (Will, 12/2): the board is seen from above and in front. Tiles are ChatGPT block sprites with a ragged underside (`assets/hex/block_*.png`: two floors, pipe, puddle, grate, rubble for walls). They sit slightly apart and bob (`GAP`, `BOB`). The grid follows the art's proportions (`TILE_W`, `SLANT`, `STRAIGHT`, `SLAB`, `ART_CORNER_ROW` in `hex_test.gd`), so replacement tiles must keep the same top face. Back rows draw first.
- **Backdrop:** a flooded sewer cistern painting behind the board (`assets/hex/backdrop.png`), scaled to cover the window, with a dark panel behind the side text.
- Placeholder art from ChatGPT (PixelLab versions to follow), all optional: clone sprites; Albie in five poses (idle, bite, tongue, swallow, hurt) that follow his actions; rat and roach packs in three sizes by count (3 or fewer, 4–6, 7+); root knots, segments and a chewed stump; button icons; short effects for bites, acid, gulps, root growth, chewed roots, healing and a blank growing up. `HexRules.events` reports what happened and the scene turns it into poses and effects. A cut-off clone is drawn dark. Without the files the scene falls back to flat shapes. The mage portrait, spell icons and leyline tiles are saved in `assets/hex/source/` for later.
- Checks: `godot --headless --path . -s res://scripts/hex/hex_rules_test.gd` (16 rule checks + three bots: doing nothing loses on turn 7, bite-only loses on turn 13, hunt + feed + plant wins).
- Each finished game appends one line to `user://hex_test_log.jsonl` (swallows, messy kills, feeds, what grew, roots cut, result).

## 2026-12-01: first Windows build (week 2)
- Installed the Godot 4.7.2 **Windows x86_64 release** export templates through Godot's template manager (the official mirror dropped the connection a few times; the debug templates are still missing, which only matters for "Export With Debug").
- Exported a release build to `builds/albie_windows/` (not in git): `AlbieMustEat.exe` (104 MB) + `AlbieMustEat.pck` (126 MB) + `HOW_TO_PLAY.txt` (controls and what to report; copy in `docs/build/`).
- **Test keys are off in release builds** (`OS.is_debug_build()`): F10–F12, the Ctrl debug keys, Ctrl+G grid and Ctrl+J screenshots. Ctrl+H still shows the controls (without the debug list). The editor and debug exports keep everything.

## 2026-12-01: nest cores via Borrowed Tongue (week 2)
- **Nest cores (option b):** with Borrowed Tongue, Tongue Grab aimed at a nest at 20% HP or less (a bud within 10 m of it) tears out the nest's core. The core rolls to Albie and waits 15 s; Big Bite eats it (priority over other prey) and the nest collapses with its normal rewards plus +15 Biomass. Too slow and it rolls back. New `world/nest_core.gd` (NestCore); numbers in `data/abilities.json` "nest_core".
- Weak nests show "✦ core loose (E)" when you have Borrowed Tongue; aiming at a nest that isn't ready says why. Borrowed Tongue's card mentions the core.
- Debug: **Ctrl+Shift+N** gives Borrowed Tongue and drops both nests to 15%.

## 2026-12-01: finale pass (week 2)
- **Rat King:** 1000 HP (was 500), bite 12 (was 8), 2 rats every 14 s (was 16 s), berserk ×1.25 (was ×1.4). First try (1200 HP, 3 rats, ×1.4) killed a Lv 6 Albie twice.
- **Nests 700 HP** (was 550), in `data/vermin.json` and the chamber plate file.
- **Boss fight report:** when the Rat King dies, the Output panel prints the fight length, when he reached Albie and damage by source (`Vermin._boss_report`).
- **Fix:** with no nests left, the end-of-surge report no longer opens over the boss fight; it's one feed line instead.
- Five boss tries logged in `docs/PLAYTEST_LOG.md` (problems 49–50). Meta-progression question (Will) parked with ChatGPT's answer pending a decision.

## 2026-12-01: tuning pass 3 (week 2)
- **The Acid Vat is the nest-buster:** it shoots a nest in range before any other vermin (new `nest_first` bud stat), so a vat planted by a nest melts it during surges instead of only in the lulls. **Self-defence guard:** vermin within 2.5 m of it are shot first (`nest_first_guard`), because a pure nest-first vat let everything from that nest walk past it to Albie (he died in surge 2 twice). Both in `data/buds.json`; the hotbar tooltip says "it always shoots the nest first".
- **Creep Bloom 100 HP** (was 70, `data/creep.json`).
- Runner rat counts re-tested: fine. Shorter calm periods dropped (the layer is now short).
- Three natural runs: cleared in 6:12 of play time; the back half and the Rat King are now too easy. See `docs/PLAYTEST_LOG.md` (problems 47–48).

## 2026-12-01: tuning pass 2 (week 2)
- **Level-up picks wait for the break:** level-ups during a surge or the boss fight show a gold "★ N evolutions waiting (after this fight)" line and a feed note; the picks open in the next break, one after another, titled by level ("Lv 2 … (1 more after this)").
- **Runner rats** (`data/vermin.json` type `runner`): 18 HP, fast, `ignores_blockers` so they dodge past Cactus Brutes and go for Albie. They reuse the rat sprite with a reddish tint (new `sprite`, `tint`, `sprite_scale` keys for any vermin). A few per wave in `data/surges.json`; the first try overshot and was halved.
- **`data/buds.json`:** per-bud stat overrides on top of `plant_catalog.gd`. Acid Vat 100 → 170 HP.
- **Fix:** the surge phase is static and could carry over when Albie regrew mid-surge; it now resets with each new run.
- Natural run + debug checks: see `docs/PLAYTEST_LOG.md` (problems 44–46).

## 2026-12-01: tuning pass 1 on the feeding chamber (week 2)
- **Tongue Grab:** 14 m range, 5 s cooldown (was 10 m / 7 s), so pulling vermin off forward buds is in reach.
- **Tongue Grab fires from Albie first:** with Borrowed Tongue it used to fire from the bud nearest the target, yanking a roach onto the very bud it was eating. Now buds only extend Albie's reach.
- **Vermin hit Albie at ×0.8** (was ×0.5; `data/vermin.json` `heart_damage_mult`).
- **The Rat King's entrance roar** (`data/vermin.json` `boss.entrance_roar_*`): when he climbs out, buds within 7 m are dazed for 6 s (dim and bluish, "dazed" tag, no attacks, no taunting) and lose 35% of their max HP. New `GardenPlant.stun()`.
- Natural run: cleared in 8:31 of play time; Albie fell to 79/300 in the boss fight. See `docs/PLAYTEST_LOG.md` (problems 42–43).

## 2026-12-01: map pass, layout B "feeding chamber" (week 2)
- **New default B1F layout** `assets/environment/plates/b1f_chamber.json`: two copies of the nest plate (~58 m), Albie rooted halfway between the breaches (~15 m from each). `data/layout.json` switches back to the old eight-screen `b1f_tunnel.json`.
- **Rat King climbs out of the last nest killed** (`boss.from_last_nest`): the breach shakes and glows red for ~3 s, then he crawls out ("Warning: your meal appears to have a parent."). The timer pauses with level-up picks.
- **Wave budget** (`data/surges.json` `budget`), applied as each wave starts:
  - with one nest dead, waves are 62.5% of the scripted size (instead of the survivor spawning everything)
  - overtime is capped at 125% / 150% (both nests) or 75% / 87.5% (one nest), replacing the endless +35% growth
  - one +20 Biomass "second wind" if a nest survives surge 3 (`catchup_biomass`)
- **Endgame banner:** with no nests left the surge clock stops; the banner says "No nests left: something is coming...", then "eat the Rat King!", then "Layer cleared in m:ss!".
- Played a full natural run on layout B: see `docs/PLAYTEST_LOG.md` (~11–12 min; the forward Acid Vat is the new bottleneck).
- Decided: nest cores only via Borrowed Tongue (rules in `GAME_DESIGN.md`, not built yet).

## 2026-12-01: art bible + look B on the placeholder art (week 2)
- **`docs/ART_BIBLE.md`:** look B rules (value, palette, light, sprites, Albie's identity rules, vermin, plates, effects), what the engine applies, the style anchor, tools and licences, and a plate-repaint prompt template.
- **Style anchor:** `docs/art/style_anchor_v1.png` (grade on) and `_raw.png` (grade off).
- **`data/look.json` + `scripts/data/look.gd`:**
  - background grade on the plates and railings (saturation 0.6, brightness 0.86, cold tint 22%), via `plate_backdrop.gdshader` and the new `plate_front.gdshader`; Ctrl+L toggles it
  - 1 px dark outline baked onto every creature and bud sprite at load (`Art.outline_image`, engine blits); effects are left alone
  - light shafts recoloured to cold daylight and stretched to fall from the top of the screen
- **Design note:** breeding results are rolled, not picked (decided with Will; breeding stays parked). Luck ideas parked for a talk.

## 2026-12-01: feel pass 1 (week 2, no sounds yet)
- **Big Bite:** a short hit-stop on impact (0.05 s, 0.09 s on a kill). The chomp shoves every vermin within 1.8 m back 1.2 m and dazes them for 0.35 s (bosses and nests don't budge). Numbers in `data/abilities.json`.
- **Vermin hit flash:** a quick red flash on every hit.
- **Off-screen "under attack" warning:** when a bud or Creep Bloom you can't see gets hit, a red "◀ !" / "! ▶" pulses at that screen edge and the feed says "Your Acid Vat is under attack (west)!" (once per 8 s per bud). New `scripts/ui/threat_alerts.gd`.
- **Planting:** the creep art is now drawn at 2× its radius (was 2.3×), so the visible patch matches where you can plant. Pressing the armed seed's key again no longer puts it away. After planting a Creep Bloom the seed stays in hand for the next one.
- **Wording:** overtime surges that end with no nests left say "The last vermin fled into the dark."
- Tested in-game: see `docs/PLAYTEST_LOG.md`.

## 2026-12-01: first natural playthroughs + tuning (week 2)
- Played two full runs without debug keys (see `docs/PLAYTEST_LOG.md`).
- **Run clock:** `RunState.run_time` (pauses don't count); beating the Rat King posts "[Layer cleared in m:ss] Attempt #N."
- **Layout:** the B1F stairwell moved from copy 5 to copy 1 (west of the west nest), so the push east is open floor (data only, `b1f_tunnel.json`).
- **Albie's seed spit** now goes for the small vermin first; the boss is Big Bite's job. (Before, he spat at the Rat King while its rats ate him.)
- **Numbers** (all in data files):
  - surges ~60% bigger, with tighter clumps (`spawn_stagger_sec` 0.35); surge 3 has one gnat fewer per wave than pass 1
  - rats 3.2 → 3.6 speed
  - nests 400 → 550 HP
  - Creep Blooms 40 → 70 HP
- **Wording:** a dead bud is "X was eaten." and the report says "Buds eaten: N" (no Root Nursery text in Albie mode).

## 2026-12-01: starting buds, seed offers, moving between surges (week 2)
- Each run starts with **Cactus Brute (F1), Needle Spitter (F2), Acid Vat (F3)**. F4 / F5 (Flesh-Eater, Blood-Drinker) show as dark "?" slots until found; F6 stays the Creep Bloom. (The hotbar order changed: Acid Vat moved from F5 to F3.)
- **Seed offers:** after surges 1 and 3, a random seed not yet found turns up for free: "[New seed] A … seed sprouts from the leftovers. Plant it with F5." in the feed, and "New seed: … (F5)" in the surge report.
- **Moving buds only between surges:** mid-surge the plant menu shows "Move (after the surge)" greyed out. Uproot still works any time.
- New `data/seeds.json` and **RunSeeds** (`scripts/run/run_seeds.gd`, reset on regrow).
- Tested in-game: see `docs/PLAYTEST_LOG.md`.

## 2026-12-01: the 6 mutations + level-up offers (week 2)
- **Offer screen:** every level-up pauses the game and shows 3 cards (path, name, one line); pick with a click or 1 / 2 / 3. The run's first offer has one per path; later ones draw from the unpicked; no repeats. The pick posts its System line to the feed ("[Mutation acquired: …]") and joins the "Mutations:" list above the ability slots.
- **The demo six** (Mutation_System_v1):
  - **Second Helping:** a Big Bite kill makes the next bite ready at once (2.5 s window, once).
  - **Bone Spitter:** Big Bite kills spray 5 shards (18 damage) at vermin within 6 m.
  - **Seeking Roots:** new Creep Blooms make a smaller patch plus one long runner outward (about 14 m forward instead of 8).
  - **Bramble Border:** the first ground vermin to walk into each creep patch each wave is tangled for 2 s.
  - **Shared Reflex:** Big Bite makes every bud within 7 m of the target strike once ("!").
  - **Borrowed Tongue:** Tongue Grab can fire from any bud (7 m), pulling the prey to that bud; misses show every source's range. Bosses are still too heavy.
- **XP (Albie mode):** every kill counts as Albie's (buds included, Locked rule), 5 XP each; levels cost 60, 100, 140, 180… (`data/mutations.json`).
- Mutations reset with the run on regrow. New `PlayerProgress.leveled_up` signal.
- Dev: **Ctrl+R** spawns a rat at the mouse (Ctrl+Shift+R a roach); Ctrl+J now works on pause screens.
- System lines for Bone Spitter, Bramble Border and Borrowed Tongue are Claude's drafts (the others are from the doc); Will to rewrite.
- Tested in-game: see `docs/PLAYTEST_LOG.md` (findings 27–30).

## 2026-12-01: Big Bite + Tongue Grab (week 2)
- **Q Big Bite:** a stalk lunge at a vermin within 3.2 m. 70 damage that ignores armour, 4 s cooldown. A kill gives +3 Biomass ("CHOMP! +3") and counts for Albie's XP. Spark and a small camera shake.
- **E Tongue Grab:** a pink tongue shoots out to a vermin within 10 m, latches, drags it 1.7 m in front of Albie and stuns it for 1.2 s (set-up for a bite). 7 s cooldown. Bosses are "Too heavy to pull!" (no cooldown spent).
- **Aiming:** the vermin nearest the mouse cursor in reach; with none near the cursor, the nearest in reach. With nothing in reach you get a message and a reach ring.
- **Ability slots** (Q / E) left of the hotbar, with a cooldown shade and seconds left.
- New `data/abilities.json` and `scripts/actors/albie_abilities.gd` (**AlbieAbilities**, created by Albie). `Vermin.yank_to()`, `PlateRoom.add_shake()`. Help text (Ctrl+H) lists Q / E.
- Open: the "nest core" part of Tongue Grab (parking lot).
- Tested in-game: see `docs/PLAYTEST_LOG.md` (findings 24–26).

## 2026-12-01: regrow on death (week 2)
- New **RunState** (`scripts/run/run_state.gd`), created by Albie and kept under the tree root so it outlives the level.
  - When Albie's HP hits 0, the game pauses for a short regrow moment: "Albie withers." / "Germination attempt #N." (no game-over screen; Locked Decision 24).
  - Then a fresh run: the level reloads, and `GardenNetwork`, `PlantLab` and `PlayerProgress` reset through new `reset_run()` functions, along with the UI flags.
- The attempt counter is saved in `user://albie_runs.json` and carries over between sessions. Each run starts with "Germination attempt #N." in the feed.
- Albie mode: dying mid-surge no longer ends the surge with a revive; the regrow takes over. This fixes the soft-lock (playtest problem 17).
- Tested in-game: see `docs/PLAYTEST_LOG.md`.

## 2026-12-01: surge pacing for the 7–10 minute layer (week 2)
- New `data/surges.json` (Albie mode): three scripted surges, then overtime.
  - Surge 1 at 1:00: rats only.
  - Surge 2 about 50 s after surge 1 ends: adds roaches.
  - Surge 3 about 55 s after surge 2 ends: adds gnats.
  - Overtime: while a nest still stands, a surge every 40 s calm, each 35% bigger than the last scripted one.
  - 15 s warning, 18 s max between waves, leftovers retreat after 60 s.
  - The classic 10–15 minute timer is untouched when `albie` is off.
- HUD: "Next surge in…", "Surge in 0:15: the nests are stirring!", "SURGE 2/3 — Wave 1/3", "SURGE 4 (overtime)", and "No nests left: no more surges". The report says "Surge N" and "Albie held! Every vermin was eaten."
- Fix: no crash if the last nest dies while a wave is still spawning.
- Tested in a fresh run without debug Biomass (see `docs/PLAYTEST_LOG.md`, problems 22–23).

## 2026-12-01: enemy jobs, nests claim ground, the Rat King comes to Albie (week 2)
- **Enemy jobs** (Albie mode): rats rush Albie and only blockers (Cactus Brutes) stop them; roaches hunt the nearest bud anywhere on the floor; gnats fly over everything to the nearest Creep Bloom.
- **Creep Blooms** have HP (40) and can be eaten; their creep withers. Buds and blooms that hung off an eaten bloom go dark until creep reaches them again, then reconnect. Blooms heal after each surge. The bloom menu shows HP.
- **Bloom reach** 4.5 → 8 m, and a bloom links to any creep it stands in, so a chain of blooms can reach a nest.
- **Nests moved within reach** (`b1f_tunnel.json`, data only): west nest at copy 3 (~36 m from Albie), east nest at copy 6 (~52 m), the lair at copy 7, the floor 8 copies long. The floor grate in copy 6 is gone, so surges climb out of the nests only and stop once both are dead.
- **Destroying a nest** pays +40 Biomass and +60 XP and claims its ground (an 8 m patch of Albie's creep).
- **The Rat King marches on Albie** when the lair opens (1.4× speed), bites blockers in its way, calls rats as it comes, and bites Albie at full strength. Its reach is now 1.5 m so blockers can hit back.
- **Data files:** new `data/vermin.json` (vermin types, jobs, ranges, nest bounty, boss numbers) and `data/creep.json` (bloom radius / cost / HP, claimed-nest radius), read through the new `DataFile` helper.
- Albie stops spitting while he's down (0 HP); level-ups say "Albie reached Lv N!".
- Dev: Ctrl+J also saves `screenshots/latest.png`. Added the missing `scope.gd.uid` to the repo.
- Tested in-game: see `docs/PLAYTEST_LOG.md` (problems 16–21).

## 2026-12-01: Albie mode (week 2)
- New `albie` switch in `data/scope.json` (on). The Grove Heart becomes **Albie**, the rooted hero:
  - Albie stands on the Heart's spot and never moves; the old Heart model is hidden. His HP **is** the Heart's HP.
  - He keeps the auto seed-spit (from his mouth, facing the target) but never chases out of range.
  - HUD shows "Albie Lv N" with the Heart's HP and an Albie portrait; the Heart menu is titled "Albie".
  - Getting hit shows a red damage number and his recoil pose.
  - A/D (or the arrows) pan the camera along the tunnel; Space snaps back to Albie.
  - Vermin no longer target the hero's body; they go for buds, then Albie (the Heart).
- Placeholder sprite: `assets/characters/albie/` (idle / lunge / recoil cut from the ChatGPT concept sheet, side view, mirrored) + `assets/ui/portrait_albie.png`. To be replaced by PixelLab sprites.
- Help text (Ctrl+H) updated: F11 now "hurt Albie (Shift: heal)".
- Tested in-game: two surges, F11 damage, panning, 0 errors (see `docs/PLAYTEST_LOG.md`).

## 2026-12-01: Biomass-only economy (week 2, item 1)
- `scope.json`: `nature_energy` and `surge_materials` off.
- Buds, Creep Blooms and upgrades cost Biomass only; the resource panel shows only Biomass (tooltip explains it).
- Surge Report: no Nature, materials or graft parts; "Plants lost" no longer mentions the Root Nursery.
- Tested in-game: planting, the Mature upgrade (30 Biomass) and a full surge report.

## 2026-12-01: scope freeze
- New `data/scope.json` + `scripts/data/scope.gd` (`Scope.on("flag")`): parked systems stay in the code but are switched off.
- Off for December: Garden Edit Mode (E), Root Nursery window (L), Grove Heart Mutate/Breed/Graft, travel between floors (B2F), Will's F7–F9 spells, vermin severing roots.
- The Grove Heart menu now only shows its health.
- Tested in-game (see `docs/PLAYTEST_LOG.md`). Found: Will can't walk into the B1F stairwell (likely a pathfinding regression).

## 2026-12-01: `baseline-2026-12-01`
Restore point taken the day the game was redirected from *Magical Gardener* to *Albie Must Eat*.

**What the code is:** the Magical Gardener prototype as of 2026-11-30:
- the plate-based sewer tunnels (B1F and B2F), floor travel, nests, the Rat King boss and lair
- vermin with A* pathfinding
- the tower-defense planting hotbar (F1–F6 seeds, ghost + range ring, plant / Heart menus)
- the Creep Bloom, auto Seed Shot, and the Grove Heart

**Untested:** the planting hotbar, auto-attack, pathfinding and seam fixes from 11/30 were **built but never run**. Week 1 tests them.

**Added today (docs only, no code changes):**
- `README.md`, `CLAUDE.md`, `CHANGELOG.md`
- `docs/GAME_DESIGN.md`, `docs/CURRENT_MILESTONE.md`, `docs/PARKING_LOT.md`, `docs/ASSET_LICENSES.md`
- `.gitattributes`, an updated `.gitignore`

**New art references:**
- Albie master sheet + eye study (`assets/characters/albie/concept/`)
- art direction B "light from above" + style tests A and C (`assets/environment/concept/`)
