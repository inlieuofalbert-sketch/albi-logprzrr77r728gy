# B1F eco v1 (catalog 77.46)

Branch `b1f-eco-v1`, built on `env-b1f-shadow-v1` (Feed A/B v2 + Anim v6a + the B1F shadow update).
Scene `scenes/rt/v7/EcoGame_v7.tscn`; sim `RtSim7` (`scripts/rt/v7/rt_sim7.gd`) extends RtSim5.
Data: `data/rt_balance_v7.json` (rules and values) and `data/rt_upgrades_v7.json` (tracks, merged at runtime).
Test save: `user://rt_v7_test/` inside `%APPDATA%\AlbiMustEat_EcoV1`.

## Fixed rules
1. **B1F environment**: the hidden-grate pack (`docs/art/reference/env_b1f/Albie_B1F_Hidden_Grate_Godot.zip`) replaces the three B1F textures and EnvB1FV6, taken whole because the repo copy had no newer edits. It has one ceiling beam on the left with the grate above the frame, one rippling puddle on the right, and six swaying ivy plus five wall sprouts. Pebbles, dust and the 0.24 s overhead shadow are kept.
2. **Blocks removed**: the rootvine prototype's two stand-in rubble walls are gone, from the data, the vine routing and the view. The tiles they covered are ordinary floor. Old saves need no migration because walls were never saved.
3. **One walkable floor**: `boundary.b1f` is an 8-point polygon in native px.
   - **Outside the polygon**: the wall and its angled top corners, the front lip, and everything past x 4 / 476.
   - **Legal footprint**: a ground mob is legal when its whole footprint ellipse is inside. The ellipse is radius × 0.6 / 4 native px across and ×0.766 of that down.
   - **Movement**: every enemy position change on a bounded floor goes through `_legal_move`, in sub-steps of ≤1.5 px. Each sub-step must stay legal; otherwise the mob slides along one axis or stops. This covers wander, pursuit and harness `path_to`.
   - **Dodge and knockback**: the sim has neither, so any added later must use `_legal_move`.
   - **The rootvine grid**: it uses the same polygon.
4. **Spawns**: arrivals happen only at the 14 listed spawn spots, 7 at each open end, where the footprint fits and no mob or plant is in the way. If every spot is busy, the arrival waits 0.25 s and retries without using up its interval. Old saves move any off-floor mob onto legal floor.
5. **Vermin**: new B1F mobs wander on legal floor, with a slow drift toward the middle. They switch to the existing targeting and combat when:
   - they are inside Albi's attraction radius, or
   - they are hurt, or
   - they are within 150 of a plant.
   Mobs from older saves are already hunting. The v6a stall, where a mob stopped exactly at its stop distance and never bit, is fixed in the new mover.
6. **Feeding vines**: you start with 1, and capacity goes up to 3, which is a hard cap (one per socket: left, right, front).
   - Vine 1 belongs to the mouth and works exactly as RtSim5 did.
   - Extra vines only work while the mouth is busy or digesting. Each one claims a corpse on a free socket, drags it along its route, and parks it at that socket.
   - When the mouth is free, a parked corpse is promoted to the mouth's meal, starting at the local clip's frame 0.
   - Payout happens only at the profile's prey-clear tick, guarded by `paid_ids`.
   - A bite holds every vine. X releases all claims. A corpse that disappears cancels its vine with no payout.
7. **Upkeep**: every awake, grown, non-Bulb sprout is charged every 30 s, oldest first. The n-th costs base + step × (n−1), times Lean Roots, rounded up.
   - **Unpaid**: the sprout goes dormant. It doesn't attack, swallow, produce or transfer, it's dimmed with a "Zz", and it owes that one charge.
   - **Waking**: dormant sprouts wake oldest first as soon as you have the Morsels to cover their debt.
   - **Recovery**: feeding (Morsels), composting (lower bill plus a return), or Lean Roots.
8. **Graft / Move**: this is the existing graft. The sprout keeps its id, growth, HP, branch, mutation and lineage.
   - **Allowed spots**: the floor polygon plus the normal placement and creep rules. The preview dots every legal spot.
   - **Cost**: charged when the move starts and refunded if it never completes (for example, the plant dies mid-move).
9. **Compost**: returns floor(yield × the Morsels this sprout cost: planting price + evolution charges + upkeep paid). Yield is under 1 at every rank, so buying and composting always loses Morsels. Each sprout can only be composted once. Bulbs, moving plants and a plant mid-swallow can't be composted. The return is shown before you confirm, and you press twice.
10. **Sell**: this is a **dependency**. The build has no market or currency, so the button is disabled with that reason and no currency was added.

## Starting balance (tunable)
| Track | Ranks | Values | Costs (Morsels) |
|---|---|---|---|
| Vine Capacity (Feed) | 0–2 | 1 / 2 / 3 vines (hard cap 3) | 10, 18 |
| Digestion Speed (Feed) | 0–4 | 2.5 / 2.0 / 1.6 / 1.2 / 0.9 s | 5, 8, 12, 17 |
| Attractor (Feed) | 0–4 | radius 300 / 400 / 520 / 660 / 840 ground (75–210 native px) | 4, 7, 11, 16 |
| Spawn Rate (Feed, needs Attractor 1) | 0–4 | interval ×1.0 / 0.85 / 0.72 / 0.6 / 0.5 | 5, 8, 12, 17 |
| Snatch Range (Hunt, was Long Vine) | 0–5 | 60 / 90 / 130 / 180 / 260 px / map-wide | 4, 7, 11, 16, 22 |
| Drag Speed (Hunt, was Quick Pull) | 0–5 | 32 / 40 / 48 / 56 / 64 / 72 px/s | 5, 8, 12, 17, 23 |
| Lean Roots (Tend) | 0–3 | upkeep ×100 / 90 / 80 / 70 % | 6, 10, 15 |
| Easy Graft (Tend) | 0–3 | Graft / Move 4 / 3 / 2 / 1 Morsels | 5, 8, 12 |
| Rich Compost (Tend) | 0–3 | 40 / 50 / 60 / 70 % | 5, 9, 14 |

Other values:
- **Upkeep**: every 30 s (first due at 30 s), base 1, step 1. So 5 sprouts cost 1+2+3+4+5 = 15 per period.
- **Wander**: speed ×0.6, steps of 120–380 ground, pauses of 0.3–1.0 s, drift toward the middle 0.5, plant notice 150.

## Rank-3 caps
- All 25 sheet tracks (77.35) have max 3 as design data. Snatch Range and Drag Speed are extended to 5, Vine Capacity's hard cap is 3, and the other sheet tracks keep max 3.
- The only debug cap was the V test key, which cycled Long Vine 0–3. It now cycles all 6 ranks.

## Keys
- **F3**: boundary overlay. It shows the floor polygon, spawn spots (green = free, red = busy), the lure ring, mob footprints (yellow = wandering, red = hunting) and wander targets.
- **K**: compost (press twice). **G**: Graft / Move.
- **V / X / C**: test keys.
- **F7 / F6**: as in the earlier builds.
- The surface-roots review toggle that used F3 in older builds isn't reachable here.

## Open points
- **Sunlight data**: `sun.patches_native` (the gameplay lit areas) still lists the old east patch. The art now has one beam. That's gameplay data, so it's unchanged and still Will's call.
- **Old plants off the floor**: plants from old saves standing off the new floor stay where they are. Mobs that can't reach them count as being in contact within 24 units.
- **Sell**: needs a market and currency system.
- **Feeding art**: the parked-corpse art reuses each route's ground.png at its socket's staging spot. No new feeding art was made.
