# Common cactus sprout combat set — integration test v1
December 5, 2026 · branch `integration-sprout-combat-v1` (from `integration-assets-v1` f1920ee) · build `builds/albi_integration_v1d_sprout_combat_windows/`

**Status of every sprout asset: REVIEW CANDIDATE. Nothing here is approved.** Imported = copied into the repo unchanged. Tested = exercised in the running game by the checks below. No art was generated and no PixelLab credits were spent.

## Stand-in host (read this first)
The simulation has **no grown cactus-sprout unit**: offspring are still bought as Needle Spitters (ranged) or Gulpers (short-range). To test the set in real waves without new rules, **grown Gulpers stand in for the sprout**.
- Each Gulper's real `gulper_bite`, `hit_plant` and `plant_dead` events drive attack, hurt and death.
- Reach, damage, cooldown, HP and swallowing all stay the Gulper's own.
- Spitters, growing plants and grafting ends are unchanged. Growing plants show the cactus seedlings, then the wake clip.
- **F5** toggles the stand-in off. **F6** switches the attack between v1 and v2.
- Default is **v1**, the baseline in the combined review package. v2 replaces nothing.

## Asset / version inventory
| Clip | Repo path | Source package (Drive id) | Version | Frames / timing | sha256 (12) | Status |
|---|---|---|---|---|---|---|
| Idle | `art/cactus_sprout_v1/combat_review_v1/idle.png` | Combat Set Review v1 (1xVv9fZ…) = Awake Idle v1 (1314yA…) | v1 | 16 @ 10 fps, loop | ec894c9cd3b9 | candidate · imported · tested |
| Attack v1 (arm jab) | `…/combat_review_v1/attack.png` | Combat Set Review v1 = Melee Right v1 (inbox copy) | v1 | 16 @ 30 fps, one-shot | 624b2c50d5c2 | candidate · imported · tested · default |
| Attack v2 (body bump) | `art/cactus_sprout_v1/attack_v2/atlas.png` | Sprout Melee v2 (1w0DOB…) | v2 | 17 @ 32 fps (531.25 ms), one-shot; 9 poses + reversed recovery; proposed visual contact at frame 8 / 250 ms (marker only) | see manifest | candidate · imported · tested (F6) |
| Hurt | `…/combat_review_v1/hurt.png` | Combat Set Review v1 = Sprout Hurt v1 (14-k2A…) | v1 | 17 @ 40 fps (425 ms), one-shot | a2f18558fea4 | candidate · imported · tested |
| Death | `…/combat_review_v1/death.png` + `remains.png` | Combat Set Review v1 = Sprout Death v1 (1DN9Q…) | v1 | 17 @ 20 fps (850 ms), one-shot, hold frame 16 | 3aed4862d908 | candidate · imported · tested |
| Seedling stages 1–4, wake | `art/cactus_sprout_v1/stage*_sleep/`, `wake/` | 77.25 links (unchanged since v1c) | v1 | 16 @ 10 fps loop / 17 @ 20 fps once | — | candidate · in use since v1c |

**Cross-checks:**
- The combined package's four atlases are byte-identical to the standalone hurt and death packs and to the idle and attack v1 kits imported in v1c.
- `remains.png` equals death frame 16.

**Imported-frame checks** (all clips, my own run):
- 0 off-palette pixels against the 43-colour Palette C core.
- 0 partial-alpha pixels.
- Ground contact on row 38 in every frame of every clip; anchor (61,38).

**Not imported:** any raw or rejected exports (`raw.png`, `rejected_*`, `*_raw.png`), review scenes and scripts, and preview videos. The full packages are archived in `docs/art/reference/sprout/`.

**Conflicts or missing files:** none found. The catalog's Melee Right v1 link (1AK-V0iE…) is a different Drive file from the inbox copy I imported, but the combined package's attack atlas matches the inbox copy byte for byte.

## Presentation policy (priority: death > hurt > attack > idle)
- **Attack** starts on each `gulper_bite` attributed to that Gulper (the nearest grown Gulper whose reach covers the bitten enemy). A new bite restarts it; it's ignored while hurt is playing.
- **Hurt** starts on `hit_plant` and cancels a running attack. A hit during a running hurt doesn't restart it. A new hurt can start only 0.15 s after the last one ended. Damage still lands on every hit in the sim: no invulnerability, no stun.
- **Death** plays on `plant_dead` at the plant's last position and never loops or returns to idle. The remains frame is held until the current wave ends. The sim has no remains entity, so this lifetime is a presentation placeholder.
- **Return to idle:** every one-shot ends on the ready pose, so idle restarts at frame 0, which matches exactly (0 pixels different).
- **Starting a clip** interrupts idle at whatever frame it's on; it's never delayed. Measured snap: idle frames 4–13 differ from the ready pose by up to 70 of 355 visible pixels; frames 0–3, 14 and 15 by at most 5. Mid-attack → hurt: worst case 24 px for v1 and 231 px for v2. Full table: `integration_v1/sprout_transition_snap_analysis.txt`.

## Tests (automated, engine-rendered; no human playtest, no Windows launch)
**`sprout_combat_checks.gd`: 27/27.** Seed 3, three Gulpers, 150 s of waves; the set on with v1, on with v2, and off.
- The simulation is identical in all three (food 99, kills 27, paid 27, HP 19, wave 5).
- 35 attack clips per variant, 2 hurt clips, 1 hurt-interrupts-attack.
- No hurt restarts and no attacks during hurt.
- 34 returns to idle, all on frame 0.
- Attack frames stay in range.
- This run had no deaths.

**`sprout_stress_checks.gd`: 7/7.** Test harness: one Gulper away from Albi, with rats and roaches spawned beside it every 0.75 s (existing kinds and stats). The set on and off give an identical simulation.
- The Gulper died at t = 12.45 s: one death clip, held on frame 16, never drawn alive alongside it.
- 5 hurt clips, 6 repeat hits suppressed, 3 attacks suppressed by hurt.
- *Caveat:* the swarm also killed Albi at ~23 s, so "remains held until the wave ends" was only checked up to the end of the run, not through a real calm.

**Earlier suites re-run on this branch (`*_v1d.txt` in `integration_v1/`):** UI 31/31; sprout growth 11/11; integration 30/30 (simulation still matches main); `rt_play_checks` 0 fails; `feed_v2_checks` 27/27 (Albi's feeding tracks and timing unchanged); `junction_feed_checks` 0 fails. The exported v1d pack's self-test passed on Linux.

**Captures (exact 2×):**
- `captures_sprout_combat/busy_v1_2x.mp4` and `busy_v2_2x.mp4`: wave 4, three stand-in sprouts, 25 s each. Stills: `wave4_three_sprouts_{2x,native}.png`; close-up of a v2 bump during a wave: `attack_v2_in_wave_crop_x2.png`.
- `stress_death_2x.mp4` and `stress_hurt_death_strip_x2.png`: hurt spam and a combat death.

## Visual problems (candid)
1. **Readability at gameplay size is poor.** The sprout is about 24×23 native px. Rats and roaches standing in its reach overlap it, and depth-sorting draws them on top. Attack v1's 3-pixel arm jab is nearly invisible during a wave. v2's body bump is easier to spot, but is still mostly hidden when prey sits on top of it.
2. **Facing:** only a screen-right attack exists. Prey to the left still triggers the right-facing clip; I didn't mirror it (77.25: mirroring needs anatomy and light review).
3. **Stand-in mismatch:** Gulpers also swallow prey. The legacy gulp swirl and "+food (swallowed)" text still appear over a sprout that has no swallow animation. The sprout idles while swallowing.
4. **Idle interruption snap:** starting attack, hurt or death from idle frames 4–13 jumps up to 70 px. It's small at native size, but visible when slowed down.
5. **v2 → hurt** interrupting mid-bump jumps up to 231 px (whole-body pose change).
6. **Legacy effects** on top of the new art: Gulper bite marks and the HP bar remain.
7. **Scale review is still pending:** vermin read larger than the sprout. The sprite wasn't resized.
