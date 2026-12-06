# B1F / B2F / B3F environments (catalog 77.47)

Branch `floors-b123-v1`, built on `b1f-eco-v1` (eco v1, RtSim7). Scene `scenes/rt/v7/EcoGame_v7.tscn`.

## Packs (source of truth, in `docs/art/reference/`)
- **B1F Upper Sewer**: `env_b1f/Albie_B1F_Hidden_Grate_Godot.zip`. This is the same file as eco v1, which already integrated it byte for byte with no newer script edits to merge. It has one ceiling beam on the left whose grate pattern falls on the floor from above the frame, the 0.24 s overhead shadow, the rippling puddle on the right, and swaying ivy and wall sprouts.
- **B2F Old Stone Vault**: `env_floors/Albie_B2F_Old_Stone_Vault_Godot.zip`, which replaces `art/env_three_floors_v1/floors/b2/*`. It has darker slate, rusted pipes and damp masonry. No sunlight, grate or shadow pass.
- **B3F Deep Sewer**: `env_floors/Albie_B3F_Deep_Sewer_Godot.zip`, which replaces `art/env_three_floors_v1/floors/b3/*`. It has soot-black stone, mineral stains and tangled roots. No sunlight.

## Drawing
- Each floor draws its own 00_architecture / 01_floor / 02_foreground layers at 480 × 270 native, ×4 to the 1920 × 1080 canvas (exactly ×2 of the 960 × 540 window). The camera and draw order are unchanged:
  1. architecture and floor below everything;
  2. actors;
  3. foreground above actors.
- `integration_game.gd` keeps `plates[floor_id]` for B2F and B3F. EnvB1FV6 (beam, shadow, puddle, ivy, pebbles, dust) is drawn only when the shown floor is B1F, so none of it carries over below.
- Gameplay sunlight is `is_lit`, B1F only. Water is B1F only, and mana deposits are B2F only, both unchanged.

## Walkable floors
- All three packs share one footprint (the art handoff says so, and the layers' alpha extents match). B2F and B3F therefore use the same 8-point walkable polygon and the same 14 open-end spawn spots as B1F (`rt_balance_v7.json` boundary.b2f / b3f).
- Full-footprint legality, swept movement and deferred spawns apply on every floor. Wandering stays a B1F rule; mobs on B2F and B3F hunt as before.
- The rootvine grid uses the polygon on all three floors.

## Reaching each floor
| Floor | Playable | How to reach it | Rule |
|---|---|---|---|
| B1F Upper Sewer | yes | start of a run | |
| B2F Old Stone Vault | yes | pass the hands-off stability check on B1F, then descend (existing rule, RtSim2) | defined |
| B3F Deep Sewer | yes (review) | **Shift+3** debug floor selector (Shift+1 / 2 / 3 jump to B1F / B2F / B3F) | **missing**: no B2F → B3F rule exists (`can_descend` on B2F says "This is as deep as the prototype goes."). B3F arrivals are a provisional copy of B2F's with more beetles. |

A debug jump marks the run as debug, keeps Albi, and releases any vine claims. A floor it opens starts fresh.

## Verification (Linux, xvfb/llvmpipe; not run on Windows)
`tools/rt/v7/floors_checks.gd`: 12/12.
- B2F and B3F show exactly their pack layers: 100% of architecture and foreground pixels match, and 99.3–99.6% of floor pixels away from Albi.
- B2F and B3F show no B1F warm light, and `is_lit` is false there.
- B1F shows its beam and lit gameplay patch.
- Six back-and-forth floor swaps change all three layers every time.
- 120 s at max Spawn Rate on each floor: every spawn on a legal spot, and every mob footprint legal on every tick.
- Progression: B1F → B2F works; B2F → B3F has no rule.
- B3F is playable through the selector.

Screenshots: `floor_B1F_Upper_Sewer.png`, `floor_B2F_Old_Stone_Vault.png` (reached by the real descent), `floor_B3F_Deep_Sewer.png`.
