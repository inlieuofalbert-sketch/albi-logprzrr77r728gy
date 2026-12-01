# Changelog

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
