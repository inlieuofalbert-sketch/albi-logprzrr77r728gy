# 77.65 Rat and roach variants (branch `vermin-variants-v1`)

Pack: `Albi_Vermin_Variants_Godot.zip` (Drive, Dec 6). Its appearance script is installed unchanged at
`art/vermin_variants_v1/vermin_appearance.gd`; the zip and the B1F preview GIF are kept in `art/vermin_variants_v1/source/`.
The review scene is in `tools/rt/v5/vermin_variants_review/`.

## What a variant is
Each rat and roach gets one look when it spawns. It keeps that look for its whole life: walking, standing, attacking, getting
hurt, the roach collapse, its corpse, the rootvine's pickup and drag (main vine and extra vines), and the prey layer in Albi's
mouth. A look is the pack's tint plus a small length / girth stretch around the sprite's floor (or grip) anchor. Only the trait's
multiplier changes; cooldown, hitbox radius, swallow / digest rewards and the arrivals (kinds, sides, pacing, caps) do not.

| Species | Look | Trait | Max HP | Move speed | Bite damage |
|---|---|---|---|---|---|
| Rat | Sewer Brown | Standard | 3.00 | 62.0 | 1.00 |
| Rat | Rustback | Sturdier (+12% HP) | 3.36 | 62.0 | 1.00 |
| Rat | Slate | Faster (+10% speed) | 3.00 | 68.2 | 1.00 |
| Rat | Dustcoat | Stronger (+10% damage) | 3.00 | 62.0 | 1.10 |
| Roach | Sewer Red | Standard | 3.00 | 50.0 | 1.00 |
| Roach | Amber Shell | Sturdier | 3.36 | 50.0 | 1.00 |
| Roach | Soot Shell | Faster | 3.00 | 55.0 | 1.00 |
| Roach | Copper Shell | Stronger | 3.00 | 50.0 | 1.10 |

Cooldowns stay 1.2 s (rat) and 1.4 s (roach). In the live check, Slate walked 68.2 vs 62.0 px/s, and all three looks bit every 1.2 s.
Drain rats and drain beetles have no variants.

## Tuning (data/rt_balance_v7.json -> `vermin_variants`)
- `enabled`: turns variants off. Every enemy then spawns as the standard look with base stats.
- `weights`: the share of spawns for each row. The default `[3, 1, 1, 1]` is the pack's suggestion (about 50% standard, 17% each other look).
- `species.<rat|roach>[i]`: `hp_mult`, `speed_mult`, `damage_mult` for each row. The row order matches the appearance profiles.
- `seed`: the variant seed. Each run mixes it with the run seed. A spawn's look comes from hash(seed, floor, that floor's spawn
  count), so it never draws from the gameplay RNG. The same run seed rebuilds the same wave of looks, and variants on vs off give
  the same arrivals. The seed is saved, and older saves without looks load as the standard look.

## Rounding report
The simulation keeps HP and damage as floats and never rounds them. A kill happens at HP <= 0, so whole hits decide the outcome.
The values below use base damage; upgrades that change damage shift them.

Hits to kill a Sturdier rat / roach (3 -> 3.36 HP):

| Source | Damage | Standard | Sturdier | Effect |
|---|---|---|---|---|
| Albi bite | 1.0 | 3 | 4 | +33%: much bigger than +12% |
| Sprout, Tank Pads | 0.6 | 5 | 6 | +20% |
| Tank, Needle | 0.8 | 4 | 5 | +25% |
| Tank Hook | 1.0 | 3 | 4 | +33% |
| Wide Maw | 1.2 | 3 | 3 | erased |
| Tank Jaws | 2.6 | 2 | 2 | erased |

Bites a Stronger rat / roach needs (damage 1.0 -> 1.1):

| Target | HP | Standard | Stronger | Effect |
|---|---|---|---|---|
| Albi | 20 | 20 | 19 | -5% |
| Sprout, Needle | 8 | 8 | 8 | erased |
| Wide Maw, Bulb | 12 | 12 | 11 | -8% |
| Tank | 22 | 22 | 20 | -9% |
| Tank Jaws / Hook / Pads | 24 / 26 / 30 | 24 / 26 / 30 | 22 / 24 / 28 | -7 to -8% |

**Threshold side effect (fixed):** Tank Jaws' heavy-first targeting ignores enemies with max HP <= 3. A Sturdier rat's 3.36 HP
would have counted as "heavy", so the Jaws would have locked onto it. The pick now uses species HP (`base_max_hp`), so a Sturdier
rat is still a small rat to the Jaws.

## Checks
`tools/rt/v8/variant_checks.gd`: 76 checks. The results are in `variant_checks_result.txt`.
- Data and mix: about 50 / 17 / 17 / 17 over 6000 spawns per species.
- Seed: the same seed gives the same looks; another seed gives different looks; the gameplay RNG is untouched.
- Effective stats: verified for every row.
- Rounding: the hits table is computed through the game's own damage path.
- Jaws: still treats a Sturdier rat as a small rat.
- Drawn pixels:
  - Method: the same frame with the standard look and then with each variant, comparing the median recolour of the same
    pixels against the tint.
  - Covered: walk / stand (all 6 variants), corpse, roach collapse, rootvine drag and the mouth's prey layer.
  - Corpses stay on their spot with the stretch (the centre moves < 1 px).
- Live B1F wave: 260 s of real arrivals with two sprouts and two vines.
  - 61 arrivals; all 8 looks appeared.
  - No enemy ever changed look; the tint was right every tick.
  - All looks were seen in attack and hurt.
  - Corpses: 57 / 57. Roach collapses: 19-26. Rootvine pickups: 16 / 16. Meals: 36 / 36.
- Save / load: keeps looks, stats and the seed.

Captures are in `variant_captures/`: the lineup (rats on top, roaches below, in pack order), the live wave, a Rustback on the
vine and a Rustback in Albi's mouth.

## Bugs this pass found and fixed
- The rat / roach walk art (integration_game `_draw_enemy`) was drawn with no modulate, so a tint never reached the screen there.
- The close-up feed routes in `redesign_game5ab` (PLD / defensive bite) drew the prey layer untinted.

## Known limits
- Albi's chew / gulp body frames have the prey baked into his art, so those frames can't carry a look. The look shows up to the
  moment the prey is inside him (route prey layer).
- Mobs in older saves have no look, so they draw and fight as standard.
