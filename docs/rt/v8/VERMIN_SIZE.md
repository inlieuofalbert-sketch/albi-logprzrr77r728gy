# Vermin size + big rat removal (catalog 77.49)

Branch `vermin-size-v1` on top of `rootvine-leafy-v1`. Build: `builds\albi_vermin_fix_windows`.

## Same size in all 8 directions
- The Rat 8D pack drew some directions much bigger than others: NW/NE/N about 30 % bigger than W/E/SW/SE, so a rat
  grew and shrank as it turned. Roach 8D was off by 5-8 %.
- `tools/art/normalize_vermin_8d.py` writes `art/rat_8d_v1/norm/` and `art/roach_8d_v1/norm/`. Per atlas (stand,
  walk, attack, hurt, dodge, roach death) and per direction it rescales the cells about the foot pivot (32, 39) so the
  body size matches that atlas' median over the 8 directions.
- Body size is measured with the tail, legs and antennae stripped off: opaque pixels, 3x3 opening, largest blob,
  sqrt(length x sqrt(area)). Counting the tail made the side views (long tail, small body) look "big enough".
- The output stays on the 1:1 pixel grid at the same x4 draw scale. Downscales use alpha-weighted box filtering
  and snap to the cell's own palette; directions already within 4 % are left untouched. Each factor is found by
  bisection on the resampled result. Per-direction factors are in `norm/report.json`.
- `data/anim_v7.json` = `anim_v6a.json` pointing at the `norm/` atlases. Only EcoGame_v7 loads it
  (`anim_path()` override), so older builds are unchanged.
- Result (in game, every state): rat worst 7.9 % from its median, roach 3.4 % (rat walk was 29 % before).

## Big rat removed
- `big_rat` had no 8D art. It drew the old stand-in sprite at x1.25, faced the wrong way and broke the pixel grid.
- Removed from every arrival mix (`make_v7_data.py`). The prey entry stays only so old data parses.
- Old saves: a big rat loads as a plain rat (rat HP and radius), and a big-rat corpse loads as a rat corpse.

## B2F / B3F stand-ins
- `drain_rat` and `drain_beetle` used the same scaled stand-in sprites. They now draw with the Rat / Roach 8D
  packs at 1:1 (`vermin_aliases` in anim_v7.json). Their stats (HP, speed, hit radius) are unchanged.
- `FeedV2Bridge.species_of`: drain_beetle now eats as a roach (it was falling through to rat).

## Checks
`tools/rt/v8/vermin_size_checks.gd` (18) runs these:
- per-direction body size for every state, from the exact regions the game draws
- every 8D kind draws a 64x64 cell at x4
- no big_rat in any mix; 10 min x 2 seeds x 3 floors at max Spawn Rate with no big rat
- old-save conversion
- species_of

Capture: `tools/rt/v8/record_vermin.gd`.
