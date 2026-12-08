# Albi Must Eat · Meal sorting icons

Transparent RGBA atlas, 48×16 native pixels. Three cells of 16×16.
Draw with nearest-neighbor filtering and snap the icon origin to whole native pixels.
Use the bottom-center anchor (8,15); a starting placement is 3 native pixels above
the top of the prey sprite. The preview is staged at B1F's exact 2× display scale.

- feed_albi: flowered green Albi silhouette. The prey is suitable for Albi.
- alternate_digestion: short bronze vessel with bubbles. The prey should go to an alternate digestion plant.
- spoiled: broken ivory bone and fly. The prey has reached the spoiled state.

Choose the visible icon from gameplay's current destination or decay state.
For a single visible badge, suggested precedence is spoiled.
Keep the status icon separate from the corpse sprite and its prey condition overlay.
