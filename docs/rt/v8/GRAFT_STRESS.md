# 77.58 Graft / Move stress test

`tools/rt/v8/graft_stress_checks.gd` drives real input (G, Esc, K, E, U, F8/F9, Shift+1/2, floor clicks, the Move button, ghost hover sweeps).

**Every form:** sprout, tank, tank_pads, tank_hook, tank_jaws, needle, suncabbage, manawick, dewcup.
- G starts Move, and the ghost is swept over legal and illegal spots (Albi, off-floor, the plant itself).
- An illegal click is refused with no charge.
- A legal click charges the move price once and lands on the exact spot.
- A second move from the HUD Move button also lands.

**Refusals:** a Bulb, a growing seedling, a plant already moving, and 0 Morsels.

**Edge cases:**
- G then Esc
- two plants moving at once
- compost during a move (refused: "Wait for the move to finish.")
- a plant killed mid-move (removed, refunded once)
- F8/F9 save + load mid-move (the move resumes and lands)
- a dormant plant
- G while the notebook is open (held)
- a move paused under the notebook, then finished
- evolve during a move (refused: "Finish the graft first.")
- floor switch mid-move
- 10 fast clicks (one charge)

## Results (Linux, Godot 4.7.2, xvfb, 960x540)

| HUD | Checks | Script errors |
|---|---|---|
| FieldHud (default) | 83 ok / 0 failed | 0 |
| PaperHud (`RT_PAPER_HUD=1`) | 80 ok / 0 failed | 0 |
| Legacy (`RT_LEGACY_HUD=1`) | 62 ok / 0 failed | 0 |

No crashes. The only engine `ERROR` line is ALSA (no sound card in the cloud box).

**Fixed:** `FieldHud._draw_sprite_box` / `set_sprite` called `get_meta("tex", null)`. In 4.7 a null default counts as "no default", so the engine printed an error every frame before a sprite was set (about 60 errors per second while the Sprout Care card was empty). It now uses `has_meta`. It didn't crash, but on Windows that log spam could slow things down and bury real errors.

**Legacy-only behaviour (unchanged):** G always enters aim mode and the refusal comes on the click. Nothing is charged.

**Not tested here:** nothing has been launched on Windows.
