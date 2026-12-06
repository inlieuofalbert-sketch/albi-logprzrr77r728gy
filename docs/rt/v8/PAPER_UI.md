# 77.54 Sewer Field Notes paper HUD + click-to-select Field Card

Branch `paper-ui-v1` (from `upgrade-icons-v1` @ 6218b51). Build `builds\albi_paper_ui_windows\Play_PaperUI.bat`,
test save `%APPDATA%\AlbiMustEat_PaperUI`. Legacy HUD still available with env `RT_LEGACY_HUD=1`.

## What changed
- `scripts/rt/v8/paper_hud.gd` (`PaperHud extends EcoHud7`): a 480 x 270 SubViewport HUD shown at exact x2 (960 x 540)
  / x4 (1920 x 1080) with nearest filtering. Built from `albie_paper_ui/art` + `styles` (nine-patch skins, bars, pips,
  icons). `review/` is reference only and is excluded from the export. Every number, price, rank, bar, timer, lock reason
  and button state is read live from RtSim7 each refresh.
- Persistent HUD: Albie HP + bar, feeding status, floor + objective (pause / speed), Morsels + sun / dungeon / plant
  capacity ledger, upkeep strip (turns into a red Debt strip), short warning toast. Dock: H Heal, 1 Plant (live price),
  history tab, Mage Mana bar, U Upgrades. The running log lives in the history popover.
- Field Card (click a plant): name, growth state, HP, upkeep or debt; E Evolve, G Move, K Compost. Compost asks once
  ("Confirm +N" refund), and selection change, a world click or Esc cancels it. The selected plant gets the pack's
  selection ring; dormant plants get the pack's dormant marker; Move shows the legal / blocked marker + cost / reason.
- Evolve shelf: the sim's real evolve options with cost, effect and unlock reasons (2 per page). Click picks, click again
  or Enter evolves. Upgrade shelf: Hunt / Hold / Grow / Feed / Tend tabs, 2 tiles per page with the 77.53 icons, rank pips,
  price, current > next effect, rank + reason, distinct available / unaffordable / locked / maxed skins; Buy is a separate
  explicit button.
- One card, shelf or popover at a time; closing a shelf returns to the Field Card if the plant still exists. Combat keeps
  running while browsing.
- Input: paper UI gets mouse events first (`route_mouse`), any click over a paper panel is consumed, so clicks never plant,
  graft or spend through the UI. Keys: Esc (cancel compost > close panel > cancel plant / move > deselect), E, U, H, 1, G,
  K, arrows / Tab / Enter inside shelves; Space pause, S speed as before.
- Font: Will asked for easier-to-read text, so the pack's Jersey 15 is swapped for **Press Start 2P at 8 px**
  (OFL, `albie_paper_ui/fonts/PressStart2P_OFL.txt`). It is drawn on its own 1/8 em grid, so each glyph pixel is one
  native pixel (16 display px tall letters at 960 x 540). It is wide, so labels were shortened and shelves show 2 per page.
- Floor clean-up: the debug "FEED AUTO ..." world caption is hidden under the paper HUD.

Not changed: simulation, balance, feeding timing, Sprout evolution, Bulb capacity, upkeep, saves.

## Checks (`tools/rt/v8/paper_ui_checks.gd`, real mouse / key events via Input.parse_input_event)
35 ok, 0 failed at 960 x 540 and at 1920 x 1080. Regressions: v7_checks 52, cue_checks 48, vermin_size 18, floors 12,
vine 15, feed_v2 27, v6a 25 all pass. `upgrade_icon_checks` (8) inspects the legacy grid, so it passes with
`RT_LEGACY_HUD=1`; the paper shelf's own icon check (all 32 tiles, own icon) is in paper_ui_checks.

Screens: `1_idle`, `2_sprout_selected`, `3_evolve_open`, `4_upgrades_open`, `5_upkeep_dormant`, `6_albie_low_health`
at 960x540 and 1920x1080. Checked on Linux (xvfb, OpenGL 3); not launched on Windows.

## 77.55 fix: moving an evolved plant (branch `paper-ui-v2`)
Will: "game crashes when i move units". Cause: the Move preview fell through to the v1 base ghost, which looks the plant
up in its old sprout-era texture table. For a Cactus Tank (any form), Needle, Suncabbage, Dew Cup or Mana Wick that
lookup failed with "Invalid access to key 'tank'" on every frame while choosing a spot (since eco v1, in every build
with Move; plain Sprouts were fine, which is why the earlier checks passed). Fix: `eco_game7._draw_move_ghost` draws the
dashed line, the footprint and the plant's own current sprite for any species (paper and legacy HUD).
Also: the Field Card shows HP on its own right-aligned slot (long states like "Cactus Tank" no longer cut the HP off)
and the Move button reads "Esc back" while choosing.
Checks: `tools/rt/v8/move_species_checks.gd` moves all 9 species through the card button with the ghost hovered:
9 ok, 0 script errors. paper_ui_checks 35/35, v7 52, cues 48. Windows log for 77.54 (`%APPDATA%\AlbiMustEat_PaperUI\logs\godot.log`)
was empty when read, so the Windows crash itself is not confirmed to be this error.
