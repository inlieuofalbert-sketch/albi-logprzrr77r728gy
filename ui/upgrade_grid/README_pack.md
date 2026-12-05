# Albi upgrade grid
Open project.godot in Godot 4, then run Preview. The isolated scene lets you switch Hunt, Hold and Grow, inspect prerequisites and make sample purchases. It has no game save and its Morsels, prices, and one-purchase-per-node behavior are preview data. In the real game, bind those values, ranks, lock state, and effects to the simulation.

The 25 slots use the approved three-column botanical grid. There are 9 Hunt, 7 Hold, and 9 Grow upgrades. Long Vine is first. Quick Chew replaces Long Jaw and shortens the chew phase only. Quick Pull changes corpse reel-in speed. Digestion Cooldown has its own icon and no upgrade tile. The revised atlas coordinates differ from the earlier pack. Use icon IDs from atlas_regions.json, or import the individual PNGs.

Assets include 47 24×24 transparent icons (35 retained and 12 new) and 11 20×20 expandable UI skins. Use four-pixel margins on StyleBoxTexture and nearest filtering. The preview starts at 480×270 and defaults to a 960×540 window. It demonstrates the interactive grid on its own. Mount that panel in the live game's right-side HUD, keeping the Mage Mana and Nature Heal controls accessible. Specialist prerequisites need to read the actual game unlocks. The preview does not unlock the specialist units.

Verified on Godot 4.7.2 headless: resource import, all three tabs, purchase accounting, locked prerequisites, and low-balance gating.
