# Current milestone: December 2026, playable layer 1

Approved by Will on 2026-12-01. Goal: a 7–10 minute Sewer Tunnels layer that strangers finish and want to replay.
**Done = Claude tested it in-game; Will approves weekly.**

## Side track (12/2): hex test, approved by Will
Will's revised direction (hex tactics, roots, blank clones, clean takes) is recorded in the Google Doc catalog. First test = the fight plus feeding.
- [x] **Converted to the hive rules (12/2 evening):** root heart, energy, sleeping plants, grabbing root, live feed, roots from meals, win by covering the floor. Details in `CHANGELOG.md`.
- [x] **Pipes version (12/2 night):** pipes the player opens, tide meter, major waves, clone Albie on the board, plant discoveries kept after a wipe. Details in `CHANGELOG.md`.
- [x] **Phase 1 alignment build (12/2 late):** mana upkeep and dormancy, nutrition for growth, full-size wave with a once-only early bonus, mastery by roots + wave + way down, mage Heal, Windows launcher for the hex prototype. Details in `CHANGELOG.md`.
- [x] **Hex v2 production pass (12/2, 23:00 brief):** HUD of decision 85, pipe ticket, feeding and root previews, nutrients, stay after mastery, title, render test. Build in `builds/albie_hex_v2_windows/`.
- [x] **v3 test build (12/2 late night):** decisions 101-105: title study with partial mage, music architecture, 35-degree board test, display modes, first-wave-only early bonus. `builds/albie_hex_v3_test_windows/`. Art queue in `docs/art/ASSET_QUEUE.md` and Drive `hex_pipeline/`.
- [ ] **Will plays three runs** (guide in `builds/albie_hex_windows/HOW_TO_PLAY.txt`). Phase 1 question: does the player put Albie in danger by choice because they want him to eat more?
- [x] `scenes/hex/HexTest.tscn` built as a separate scene (F6); rules, data and checks listed in `CHANGELOG.md`
- [x] Rule checks pass headless; scene played off-screen in Godot 4.7.2 (Linux) with simulated clicks
- [ ] Run on Will's PC in the editor (not done yet: Claude tested off the PC so Will's screen was left alone)
- [ ] Will plays it; then 5–10 fresh players (watch: swallowing on purpose, feeding with an aim, understanding a loss)
- [ ] PixelLab tiles and unit sprites to replace the placeholders

## Week 1 (Dec 1–7): stabilize and simplify
- [x] Git repo + `.gitignore`; tag `baseline-2026-12-01`
- [ ] Private GitHub backup (`albie-must-eat`) pushed
- [ ] A fresh clone runs (not tried yet; needs the GitHub repo); [x] a Windows export runs (12/1: release build in `builds/albie_windows/`, exe 104 MB + pck 126 MB + `HOW_TO_PLAY.txt`; launched once from File Explorer and stayed up; Will to eyeball it)
- [x] Test the untested 11/30 work (planting hotbar, auto-attack, pathfinding): all working; 8 problems logged in `PLAYTEST_LOG.md` (2026-12-01)
- [x] `GAME_DESIGN.md`, `CURRENT_MILESTONE.md`, `CLAUDE.md`, `PARKING_LOT.md`, `ASSET_LICENSES.md`
- [x] `ARCHITECTURE.md`: how the code fits together + the old → Albie rework map
- [x] Scope freeze: parked systems switched off via `data/scope.json` (Garden Edit Mode, Root Nursery window, Heart Mutate/Graft, floor travel to B2F, F7–F9 spells, root severing)
- [x] A full baseline playthrough to the Rat King without debug keys (~7:55, see `PLAYTEST_LOG.md`); timelapse in `screenshots/` on the PC

## Week 2 (Dec 8–14): make it satisfying
- [x] Biomass-only economy (`nature_energy` / `surge_materials` off in `scope.json`: Nature and materials hidden, buds / upgrades cost Biomass only)
- [x] Albie mode (`albie` in `scope.json`): the Heart becomes rooted Albie: his sprite on the Heart, HUD "Albie Lv N" on the Heart's HP, auto seed-spit from his mouth, hurt feedback, A/D pan + Space to recentre (placeholder sprite until PixelLab)
- [x] Start with 3 buds + mid-run seed offers for the other 2 (after surges 1 and 3); move buds between surges only (`data/seeds.json`)
- [x] Big Bite (Q) + Tongue Grab (E): mouse aim, cooldowns, `data/abilities.json` (nest-core grab still open, see the parking lot)
- [x] Enemy jobs (rats → Albie, roaches → buds, gnats → Creep Blooms); nests claim ground; nests moved within reach (~36 m / ~52 m); the Rat King marches on Albie (numbers in `data/vermin.json`, `data/creep.json`)
- [x] Surge pacing: 3 scripted surges (1:00 rats · ~2:50 + roaches · ~5:00 + gnats), then bigger overtime surges until both nests are dead (`data/surges.json`)
- [x] The 6 mutations + level-up offer screen (pauses the game); `data/mutations.json`; bud kills count as Albie's XP
- [x] Regrow on death → fresh run; attempt counter (`scripts/run/run_state.gd`, saved in `user://albie_runs.json`)
- [x] First natural playthroughs + two tuning passes (`PLAYTEST_LOG.md`, 12/1 evening): stairwell moved off the path, surges ~60% bigger, nests 550 HP, blooms 70 HP, Albie's spit prefers small vermin
- [x] Feel pass 1 (no sounds): bite hit-stop + shove, hit flash, off-screen "under attack" warning, bloom chaining, creep art = plantable area
- [x] Map pass (12/1 evening, after the ChatGPT map review): layout B "feeding chamber" (2 screens, nests ~15 m each side), Rat King climbs out of the last nest, per-wave budget (a dead nest takes its share), capped overtime + one catch-up grant, endgame banner
- [x] Tuning pass 1: Tongue Grab 14 m / 5 s, vermin hit Albie ×0.8, the Rat King's entrance roar (dazes buds at the breach), Tongue Grab fires from Albie first. Run cleared in 8:31 of play time
- [x] Tuning pass 2: runner rats, Acid Vat 170 HP (`data/buds.json`), level-up picks wait for the break, regrow mid-surge fix
- [x] Tuning pass 3: the Acid Vat shoots a nest in range first, with a 2.5 m self-defence guard (`data/buds.json`); Creep Bloom 100 HP; runner numbers re-tested (fine). Shorter calm periods dropped. Run cleared in 6:12 of play time, now under target
- [x] Finale pass: Rat King 1000 HP, bite 12, 2 rats every 14 s, berserk ×1.25 (30–40 s fight; kills a worn-down Albie); nests 700 HP; boss fight report in the Output panel; no surge report over the boss fight. Layer length with these numbers not yet measured
- [ ] Will's own playtest (the real check on run length and the 700 HP nests)
- [ ] Decide on "Recycled Nutrients" (compost carry-over, ChatGPT review 12/1); see `PARKING_LOT.md`
- [x] Nest cores via Borrowed Tongue (option b): tear the core out of a nest at 20% HP through a bud, Big Bite it at Albie's mouth (+15 Biomass on top of the nest rewards); debug Ctrl+Shift+N
- [ ] First AI sounds (needs Will's pick of a sound tool + his sign-in)
- [x] `docs/ART_BIBLE.md` + style anchor (`docs/art/style_anchor_v1.png`); look B applied to the placeholder art in-engine (`data/look.json`: background grade, sprite outlines, cold shafts; Ctrl+L compares)
- [ ] Albie's PixelLab sprite in-game (side view: idle / lunge bite / hurt); needs Will's PixelLab sign-in
- [ ] 1–2 friends' sanity checks

## Week 3 (Dec 15–21): playtest and polish
- [ ] 3–5 new players, watched silently; log in `PLAYTEST_LOG.md`
- [ ] Fix the top 3 problems
- [ ] Repaint the tunnel plates in look B (keep the layout) + the light-shaft overlay
- [ ] Readable HP / Biomass / XP / wave UI; pause, restart; boss entrance and death feedback; audio mix

## Week 4 (Dec 22–28): validate
- [ ] A Windows build to 5–10 fresh genre fans
- [ ] Fix crashes and blockers; pacing at 7–10 minutes
- [ ] A 30-second gameplay capture; first capsule experiments
- [ ] Study 15–20 comparable Steam games
- [ ] A written **go / iterate / pivot** decision + the next milestone

## Forbidden this month
- breeding / grafting UIs
- the Seed Archive
- hybrid / apex / cursed mutations
- new layers or procedural maps
- inventories or new currencies
- multiplayer
- big rewrites
- batches of new bud sprites
