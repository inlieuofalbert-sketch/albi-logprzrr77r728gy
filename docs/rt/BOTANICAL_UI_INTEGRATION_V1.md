# Botanical UI v1 integration (catalog 77.21)
December 5, 2026 · branch `integration-assets-v1` · build `builds/albi_integration_v1b_ui_windows/`

Approved reference: `UI_Botanical_v1_2x.png` (Drive 1_2TDSi94e9t-fEc76NuWeWUmAPDyUytB). Prototype: `UI_Botanical_v1.zip` (Drive 1xLCW8f5irBErubWc9K-2Slu2PYd-_lzJ), `project/ui_mockup.gd`. The mockup scene and its static actors were **not** imported; the look was rebuilt with Controls in the real game.

## How it's built
- **`scripts/rt/integration/botanical_hud.gd`** (`BotanicalHud`):
  - Every HUD Control lives in a 480×270 SubViewport (the native grid), shown ×4 with nearest filtering on the 1080p canvas, which is exactly ×2 in the 960×540 window.
  - Font: Godot fallback, no antialiasing and no subpixel positioning, as in the mockup. No external font.
- **`scripts/rt/integration/botanical_panel.gd`** (`BotanicalPanel`): one HUD island. Ink fill, offset shadow, leaf-green edge, gold top rule, static corner accents, optional leaf or warning icon. Nothing animates.
- **`ui/botanical/botanical_theme_v1.tres`**: reusable Theme. Button states normal / hover / pressed / disabled / focus, plus colours. Regenerate it with `tools/rt/integration/save_botanical_theme.gd`.
- **Input:** clicks go into the SubViewport first. If a HUD Control takes a click, it never reaches the world, so a button can't also plant or select.

## What each piece shows (live state only)
| Mockup element | Integrated as | Notes |
|---|---|---|
| ALBI / HEALTH 10/10 + bar | Albi HP / max HP; bar turns red below 50% | The legacy HP ring under Albi is removed |
| B1F / SUNLIGHT HUB, NEXT WAVE | floor id / sim label (B1F / SEWER, B2F / RUST DRAIN, B1F / GARDEN), plus the real wave state: next-wave countdown, WAVE n / k LEFT, MARKED TRIAL, PAUSED | Pause and speed buttons sit in this island |
| FOOD 24 / ROOT LINK: CONNECTED | FOOD n; second line only when a garden exists (GARDEN +x/S) | "Root link" isn't a sim state, so it isn't shown |
| Inspector (COMMON SPROUT…SUNFAN, Requires sunlight) | Selected plant only: name, species / growing % / grafting % / READY, trait, trait text, HP, kills, meals, GRAFT button (disabled with its reason) | Hidden with no selection; Tab hides it. No Sunfan or evolution readout (not in this sim) |
| Root-danger alert | Real conditions only: placing a plant, grafting, Albi below 50% HP, marked trial running (or forfeited) | Uses words and an icon, not colour alone |
| 1 SPROUT 2 EVOLVE 3 INSPECT 4 ROOTS | 1 SPITTER, 2 GULPER, 3 BITE, 4 RIND, each with its real price | These are the existing purchases. Unaffordable costs show red; the active placement cell shows as pressed; clicking it again cancels |
| — (not in mockup) | Floor-action panel: free seed, free cutting, marked trial, descend, visit/leave garden, golden knot | Appears only when the sim allows the action; keys 5–0 |
| — | Two-line log, garden panel, lost/preserve screen on the native grid | |

**Keys:**
- 1–4 action cells
- 5–0 floor actions
- G graft
- S speed
- Space pause
- Tab inspector
- Esc or right-click cancels

The mockup's preview keys didn't conflict except A, which toggled the alert; that one was dropped because the alert only follows real conditions. Buttons don't take keyboard focus, so Space can't press a focused button.

## Checks (`tools/rt/integration/ui_checks.gd`, 960×540 window, real input path): 31 ok, 0 failed
Covered:
- window size, native grid, nearest ×4, theme resource;
- health, food and costs bound to sim state;
- no invented readouts;
- cell 1 clicked at window px (246,500) arms a Spitter without planting;
- clicks on a HUD island never reach the world;
- the active cell cancels;
- keys 2, Esc, S, 3;
- pause button via the native mapping;
- world clicks outside the HUD still plant and select;
- inspector shows the real plant name, graft is disabled while growing, Tab hides and shows;
- the hurt alert appears and clears.

`integration_checks.gd` re-run with the HUD attached: simulation outcomes are still identical to main (see `integration_v1/integration_checks_output_ui.txt`).

## Not done / open
- Human playtest; controller and screen-reader accessibility.
- Wider-than-16:9 windows: islands are pinned to the 480×270 grid, so they don't hug the right edge.
- The inspector can cover the east lane while open (Tab or deselect closes it).
- Plant name labels and "rotting" text in the world are still legacy.
- Both B1F grate openings (native x 65..101 and 381..417, y 3..16) sit under the ALBI and FOOD islands, as they do in the approved mockup. The beams and floor pools stay visible.

## Update v1e — readable pixel-styled font (December 5, 2026)
- **Font:** Jersey 15 (SIL OFL 1.1, `ui/fonts/Jersey15-Regular.ttf` + `Jersey15_OFL.txt`).
  - It's a bold pixel-styled vector face.
  - Pixelify Sans was tried first and dropped: its B reads as G and its 5 as S at HUD sizes.
  - VT323, DotGothic16 and Silkscreen were compared too (`captures_ui/font_candidates_compare.png`).
- **Rendering:** the HUD SubViewport is now 960×540 with the layout still on the 480×270 grid (root scale ×2).
  - Panels keep their pixel edges.
  - Text renders at full window resolution as an MSDF font with smooth edges, instead of 1× jagged bitmap glyphs.
  - Font sizes are the mockup's ×1.25 (`BotanicalHud.fs`).
- **World labels:** plant names, "rotting" and floating "+food" messages use the same face (non-MSDF). They're enlarged from the base game's 13–20 px to 26–30 canvas px with an outline.
- **Not changed:** the placement-reason text under the ghost.
- **Checks:** UI 32/32, including the new click mapping; integration 30/30. The v1e pack's self-test passed on Linux.
