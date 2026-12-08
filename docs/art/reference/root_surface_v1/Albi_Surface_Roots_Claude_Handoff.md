# Claude handoff · Albi Must Eat surface roots

Integrate this package into the existing real-time Godot 4 project. First run its standalone demo and read its README. Reuse the live project’s placement, plant roles, combat, save data, pathfinding, and visibility systems.

- [Godot project, assets, and integration README](https://drive.google.com/file/d/1D6agILBxkKI4WyeoHm2kxjzvS-o3vxc_/view)
- [Visual comparison](https://drive.google.com/file/d/1qCh0qwg1C-wZyOZDsp-jE0rwpIPbRDsP/view)

## Surface routes

Keep the fixed 50° view, 480×270 native viewport, and nearest-neighbor scaling. Route each link between fixed plant anchors using walkable cells. Use a stable seed per link, so paths vary naturally and the same connection looks consistent after a reload. Grow the visible root from its tip. Use varied stems, individual leaves, moss clumps, and hanging ivy from the atlases.

Most of a surface road should remain visible. At a few short points, show roots going into a stone crack or the ground and emerging nearby. Keep the underlying gameplay connection continuous across those buried stretches. Use live damage or removal events to break a connection.

## Two connection types

| Type | Endpoints and logic |
| --- | --- |
| Root road | Albi, a Mage Healer Plant, or a Root Node Plant can occupy either endpoint. The Root Node Plant expands root territory. Eligible units form roads through the existing gameplay graph. |
| Moss attachment | When another unit is placed, resolve the live Root Node that serves it and check that node’s AoE radius. Grow a live moss trail between the node and the unit along valid terrain. Ivy can grow along it as a visual variant. Resolve placement, reassignment, and lost connections from gameplay events. |

Use add_link() with the explicit role IDs albi, mage_healer, and root_node. Use add_moss_connector() for other units. Keep a stable node ID so node loss removes that node’s attachments. Route validity may be tighter than the radial check when the terrain is blocked.

## Ant Bloom

Add the separate Ant Bloom sprite as an ant-support Heartbloom. Follow the existing Heartbloom upkeep and defense rules. It receives a moss attachment to its Root Node. While the bloom is active, ants move faster on grown, exposed root roads. Keep speed at baseline off-road, across buried stretches, and along moss-only attachments. Use ant_road_multiplier() to check the current position. The standalone demo uses +25% as a tunable starting point.

## Fog of war

Place RootFog.gd above the world art and below the HUD. Feed it the game’s actual visibility state: fully opaque deep shadow for undiscovered ground, dimmed memory for explored ground, and clear terrain for currently visible ground. Keep the stepped organic edge treatment. The preview mask is a staged example. Keep unknown units, routes, and hover information hidden through the existing visibility rules.

## Acceptance checks

1. Connect the three eligible roles, reject primary roads for ordinary units, and show an ordinary plant with a moss connection inside a node’s AoE.
2. Reject a placement attachment outside node range, then remove a node and verify its moss links disappear or reassign using the existing rules.
3. Reload a saved seed, grow the same route, and show the root entering and exiting stone while the gameplay connection stays live.
4. Compare one ant on exposed roots, buried roots, moss, and bare stone. Toggle Ant Bloom or destroy it and confirm the road bonus disappears.
5. Reveal a new area and verify all three fog states. Capture the route growth, Ant Bloom speed change, and discovery in a short gameplay clip.
