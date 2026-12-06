# 77.56 Selected Reference HUD + Field Notebook

Branch `field-notebook-v1` (from `paper-ui-v2` @ b0b4f1c). Build `builds\albi_field_notebook_windows\Play_FieldNotebook.bat`,
test save `%APPDATA%\AlbiMustEat_FieldNotebook`. Older HUDs: `RT_PAPER_HUD=1` (77.54/55 paper HUD), `RT_LEGACY_HUD=1`.

## Art
- `albi_photo_hud/` (Drive "Albi_Selected_Reference_HUD_Godot.zip") and `albi_field_notebook/` ("Albi_Field_Notebook_Godot_Art.zip").
- Both masters are 1672 x 941 canvases of the 16:9 screen. To keep the 480 x 270 native grid with nearest filtering they
  are box-downsampled once (premultiplied, alpha snapped at 50 %) to `art/Selected_HUD_Art_480.png` and
  `art/Field_Notebook_Plate_480.png`, and drawn 1:1 from `atlas_native/*.tres` (regions = layout.json `native_rect`).
  The pack's original full-size art and AtlasTextures are kept unchanged in the repo (not exported).
- The HUD keeps the selected reference's placement: stitched health/digestion panel with the vine tag, floor banner with
  pause / speed wells, the Morsels receipt with the upkeep tag, the Sprout Care card and the bound bottom dock.

## Text
Roboto Condensed (bundled, OFL) at wght 600 for labels and 700 for headings. Labels are drawn in a 4x text layer
(1920 x 1080 SubViewport) over each native art layer, placed at the layout.json slot x 4, so they stay legible at
960 x 540 and 1080p. Each label shrinks to fit its slot (down to 72 %) before it would ellipsize.

## Behaviour
- Click a Sprout: gold selection ring + the Sprout Care card (live portrait, name, HP, current upkeep "DUE n IN s",
  G Move with its cost, K Compost with its refund; Compost keeps its press-twice confirmation; Esc cancels).
- Dock: Mage Mana, H Nature Heal, the selected Sprout, 1 Plant, E Evolve, U Upgrades.
- Field Notebook (one shared book): E opens Evolve, U opens Upgrades, Tab switches, Esc / the Esc tab closes.
  - Evolve: left = the selected plant (live sprite, state, HP) and its real forms; right = the chosen form's preview,
    what changes (from the live plant table), requirements and real cost. Evolving is a separate confirm button (or
    Enter). With nothing selected the book explains how to pick a Sprout.
  - Upgrades: Hunt / Hold / Grow / Feed / Tend, a scrollable list (wheel / arrows) from the live catalog, and the picked
    upgrade's description, current -> next effect, rank pips, cost and Buy. Locked, unaffordable and max rank have their
    own looks and a disabled Buy with the reason.
  - The arena is dimmed and paused under the book; clicks never reach it, gameplay keys are held back (F-keys pass).
    The previous pause and speed come back on close.
- Commands are the existing ones (sim.evolve_option, sim.buy_upgrade via buy_state, nature_heal, graft, compost).
  Combat, balance, saves and evolution rules are unchanged.

## Checks
`tools/rt/v8/field_checks.gd`: 42 ok at 960 x 540 and at 1920 x 1080 (`field_checks_result.txt`). Regressions:
move_species 9 (both HUDs), paper_ui 35 (RT_PAPER_HUD=1), v7 52, cues 48, vermin 18, floors 12, vines 15, feed_v2 27,
v6a 25, upgrade_icons 8 (RT_LEGACY_HUD=1). Captures: `field_captures/`. Linux (xvfb, OpenGL 3) only.

Fixed on the way: `redesign_game5ab` threw "Nonexistent 'bool' constructor" every frame in older scenes without
`paper_ui` (from 77.54).
