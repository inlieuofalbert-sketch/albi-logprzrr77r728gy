# Albi Must Eat — asset manifest and integration log v1
December 5, 2026 · branch `integration-assets-v1` (from `feed-runtime-v2` b428ddf) · scene `scenes/rt/integration/IntegrationGame_v1.tscn`

The integration build is the real-time prototype (RtSim + `data/rt_balance_v1.json`, unchanged) with its presentation swapped where an approved, compatible asset exists. `main`, V2, V3.4, `feed-runtime-v2`, `sunlight-specialist-test`, the original atlases and every earlier build are untouched. Nothing in this branch changes balance, combat, food timing or capture rules.

Status words: **approved** = signed off in the catalog; **candidate** = delivered for review, not signed off; **legacy** = what main uses, no approved replacement exists; **missing** = no asset exists. Hashes are the first 12 hex digits of SHA-256.

## 1. What the game used before (main 7bd85d1, `rt_game.gd`)

| Role | File | sha256 | Status |
|---|---|---|---|
| Albi (4 moods) | `assets/hex/clone_{content,alarmed,fed,hungry}.png` | 142bfd5c3702 / 7d1255fc88df / 0b9004ef7056 / 2a9209d39dc0 | legacy (hex-era clone sprite, scaled 0.52) |
| Garden clone | `assets/hex/pot_content.png` | b16d01e2c4f9 | legacy, kept |
| Needle Spitter / Gulper / sprout | `assets/hex/unit_{spitter,vat,blank}.png` | f3bbeef05d35 / f1206ea099bd / 793d63d87c2f | legacy, kept (no approved plant art) |
| Rats (all rat kinds) | `assets/sprites/vermin/rat.png` | 580fdedaa461 | legacy |
| Roaches / beetles | `assets/sprites/vermin/roach.png` | 7145d65629a3 | legacy |
| Bite / gulp effects | `assets/hex/fx_{bite,gulp}.png` | f20b4774bfbb / 0e79e85c659c | legacy, kept for plants |
| Needles, hits, pops | drawn in code (`_draw_fx`) | — | legacy, kept |
| B1F floor | `assets/rt/b1f_floor_kit_v1/b1f_sewer_floor_50deg.png` | 141a3c3e3df2 | approved earlier kit; replaced in this build |
| Wall band | `assets/rt/b1f_wall_band_panel_c_v1.png` | 472ceacbe17b | legacy, unused here |
| B2F floor | same B1F kit, retinted in code | — | replaced in this build |

## 2. What this build uses

### Albi and feeding (feed runtime v2, catalog 77.1–77.9)
| Asset | Path | sha256 (rat atlas) | Version | Status | Usage now |
|---|---|---|---|---|---|
| Unbroken vine feed, 5 tracks | `art/albi_vine_feed_v1/{rat,roach}/` | body 69405f33856c | 77.3 | approved | every meal |
| Continuous feed (resume branch) | `art/albi_continuous_feed_v1/` | body d3623ddc7dd7 | 77.3 | approved | resume after a hold |
| Vine hold loop | `art/albi_vine_hold_v1/` | body 21fff910ab67 | 77.4 | approved | Albi bites mid-meal |
| Defensive bite (body track) | `art/albi_defensive_bite_v1/body_bite_atlas.png` | b9e9159c20e7 | 77.4 | approved | every `albi_bite` |
| Mouth entry v2 | `art/albi_mouth_entry_v2/` | — | 77.2 | approved | frames 40–55 |
| Prey poses, corpse entries | `art/albi_feed_runtime_v2/{pose,corpse_entry}_*.png` | pose_rat 695a3920e15d, pose_roach db0aa57a2f9a | 77.9 (derived, pixel-exact recomposition) | built from approved art | prey track + floor corpses |
| Rat walk / settle | `art/albi_rat_approach_v1/{walk,settle}_atlas.png` | 39d6cd31a6cb / f45d8f61f445 | 77.6 | approved (stride provisional) | live rats on the floor |
| Roach walk | `art/albi_roach_v1/walk_atlas.png` | d4ec6e29f99f | 77.6 | approved (stride provisional) | live roaches |
| Roach struggle | `art/albi_roach_v1/struggle_atlas.png` | ad164b827baf | 77.6 | approved | not wired (no struggle state in the sim) |

Contract kept: 80×56 cells, 8-column atlases, 60 fps, cell origin (179,128), mouth (61,30) in-cell, socket (200,170), five tracks, prey always enters the visible mouth, food paid only by RtSim (frame 55 lands on the pay tick).

### Environment
| Asset | Path | sha256 | Version | Status | Usage now |
|---|---|---|---|---|---|
| B1F plates (architecture / floor / foreground) | `art/env_b1f_v6/floors/b1/0{0,1,2}_*.png` | cb880fdeb3d7 / 0210b6c6e5e7 / 8b900b9d80a5 | v6 (= Three Floors b1) | candidate | B1F background |
| Crack patch (replaces socket pits) | `art/env_b1f_v6/floor_patch.png` at (176,136) | 310ffd93bb0a | v3→v6 | candidate | B1F |
| Wall ivy, 17 frames + pin | `art/env_b1f_v6/ivy/00..16.png` | 00 f5c980c07d32, 16 ec8dd9b49f60 | v4→v6 | candidate | B1F, top 8 rows pinned |
| Sun grates, pools, footstep shadows | code, ported from `review_v6.gd` | — | v6 | candidate, **lighting reference** | B1F only |
| Puddles (oval), ripples | code (v6) | — | v6 | candidate; irregular puddles pending (77.19) | B1F |
| Dry rubble hops, impact dust | code (v6) | — | v6 | candidate | B1F |
| Crack greens, optional surface roots | code (v6), F3 toggles roots | — | v6 | candidate, separate overlay | B1F |
| Albi contact shadow + seam | code (v3/v6) | — | v6 | candidate | B1F and B2F |
| B2F plates "Old Stone Vault" | `art/env_three_floors_v1/floors/b2/` | 5c674778a667 / c3c14e0bcf02 / d3a8cd219a23 | Three Floors v1 | candidate | B2F, no sun |
| B3F plates "Overgrown Cistern" | `art/env_three_floors_v1/floors/b3/` | floor 12369b4d8e94 | Three Floors v1 | candidate | imported, unused (the sim has no B3F) |
| Junction background + stone lip | `assets/rt/junction_v1/{junction_background,socket_foreground}_480.png` | unchanged | junction v1 | approved | F4 A/B only |
| Source packages | `docs/art/reference/env/{B1F_Environment_v6,Albi_Three_Floors_v1,B1F_Grounded_v3,B1F_Environment_v4}.zip` | 6ff9f161ecf2 / 55dd8ef19408 / ccf5e1e97da6 / 8dff42f9ecb7 | — | reference | archived as received |

v6 was taken for **lighting only**, as its README says: its static reference characters (`shared/albi.png`, `rat.png`, `roach.png`) were not imported; the animated feed actors stay.

## 3. Not replaced: missing or unapproved

| Item | Why | What the build shows |
|---|---|---|
| Albi idle animation | none approved (Hungry Idle PixelLab candidate unapproved) | static feed body frame 0; bite clip on every bite |
| big_rat, drain_rat, drain_beetle walk art | none exists | legacy sprites (live). Their meals and corpses use the **rat** feed kit at the feed's fixed size, including drain_beetle (the bridge maps any kind without "roach" to rat). Flagged: a beetle swallowed as a rat |
| Plants, sprouts, garden clone | no approved art | legacy hex sprites |
| Needles, hits, Gulper bite/gulp | no approved effects | legacy code effects |
| Revised stone-lip / fissure occlusion for the v6 crack patch | not delivered | v6 mode draws no lip (prey occlusion comes from the mouth-front track only); F4 shows the approved lip on its own background |
| Natural irregular puddles; side walls/pipes removed | pending (77.19) | v6 ovals; walls and pipes still in `01_floor` |
| B2F gutter water, hanging foliage sway, lamps (Three Floors `review.gd`) | engine effects not ported in this pass | static plates only |
| Scale review (housecat-class Albi and vermin) | pending | sprites unchanged; no feeding track resized |
| Floor naming | the sim calls B2F "Rust Drain"; the art calls it "Old Stone Vault" | sim label kept |

## 4. Conflicts found
1. **Stone lip vs crack patch.** The approved lip (`socket_foreground_480.png`, bbox 187..297 × 172..213) was cut for the junction socket pits; v3–v6 replace those pits with cracks, so drawing the lip on v6 brings the pits back. Needs a revised lip; until then v6 runs without it.
2. **Sun pools vs the sunlight test's patches.** In native px the test's three placeholder patches sit at about (186,140), (322,201) and (240,215), radius ~17. Only the second touches a v6 pool (its top-left edge, (323..403, 209..236)); the other two are in shade. The sunlight test is not merged here; the reconciliation is an open gameplay question (asked separately).
3. **Projection.** Feed kit anchor (960,664) vs main's floor kit (960,672): this build uses the feed kit's projection (8 canvas px higher); the main look (F2) keeps its own.

## 5. Change log (this branch)
- `scripts/rt/integration/integration_game.gd` — new; subclass of `rt_game.gd` (presentation only), F2 before/after, F3 surface roots, F4 junction+lip.
- `scripts/rt/integration/env_b1f_v6.gd` — new; v6 environment port.
- `scripts/rt/feed_v2/feed_v2_bridge.gd` — `update(sim, new_events = null)`: optional event slice for callers that step several times per frame. Default behaviour unchanged (feed v2 and junction checks re-run: 27/27 each).
- `scripts/rt/feed_v2/feed_v2_view.gd` — `draw_on()`: draws a view into any CanvasItem with the same track order and clipping as the sprites.
- `scenes/rt/integration/IntegrationGame_v1.tscn`, `tools/rt/integration/{integration_checks,record_integration}.gd`.
- Art copied in, not modified: `art/env_b1f_v6/`, `art/env_three_floors_v1/`, reference zips.

## 6. Update v1c — cactus seedlings (catalog 77.25), December 5, 2026
| Kit | Path | Status | Used as |
|---|---|---|---|
| Seedling stage 1–4 sleep loops (16 × 100 ms) | `art/cactus_sprout_v1/stage{1..4}_sleep/atlas.png` | review candidates | any growing offspring: stage = floor(grow × 4) + 1, phase staggered per plant |
| Sprout wake (17 × 50 ms, once) | `art/cactus_sprout_v1/wake/atlas.png` | review candidate | plays once when RtSim emits `grown`, then the species' legacy sprite |
| Awake idle, melee right | `art/cactus_sprout_v1/{awake_idle,melee_right}/` | review candidates | **imported, not used**: the sim has no grown cactus-sprout unit; sprout melee and aggro rules are unresolved (77.23) |

Source packages are archived in `docs/art/reference/sprout/`. Growing plants already don't act in RtSim (`_plants_act` skips grow < 1), so the sleeping seedlings match the 77.23 "seedling does not attack" direction without any rule change.
**Flag:** after waking, a Spitter or Gulper still pops into its legacy hex-era sprite, because there's no approved grown-species art yet.
Checks: `tools/rt/integration/sprout_checks.gd` 11/11; `ui_checks` 31/31.
