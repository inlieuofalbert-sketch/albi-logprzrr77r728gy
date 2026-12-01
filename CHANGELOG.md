# Changelog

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
