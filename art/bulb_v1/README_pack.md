# Sprout-first action dock

Run project.godot to review the dock and evolution tray. The isolated demo uses placeholder numbers and a fixed selection. Click Bulb to preview seven native animation poses and the 3/3 → 2/5 capacity transition. The demo timer and gameplay controls are presentation stubs. Wire the command signals to the live game's simulation.

## Art assets

The existing brass-and-teal nine-slice frames and UI icons are reused. Panel margins are 4 px. Use nearest filtering at 480 × 270 native. The new Bulb candidate starts on the exact grown Sprout awake-idle frame, retains the fixed ground pivot (61,38), and exports seven 80 × 56 transparent frames, a 560 × 56 atlas, mature idle and a JSON manifest. The pose interval of 0.08 s is for the animation preview. The asset does not set growth duration or award capacity.

## Gameplay contract

Plant creates a Sprout. Most branches begin from a grown Sprout. A Bulb is an in-place evolution and uses the same unit ID, ground anchor and root links. The conversion is legal at cap and spends its configured cost once. The existing slot remains occupied while the Bulb grows. After simulation-confirmed maturity the support Bulb releases the Sprout slot and contributes +2 capacity for the prototype. Loss removes the bonus without deleting other plants. Leave earlier builds intact. Overlay Evolve and Upgrades mutually exclusively and keep combat running. Bind lock reasons and resource previews to actual state.
