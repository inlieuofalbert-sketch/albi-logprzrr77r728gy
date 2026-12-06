ALBIE MUST EAT
Sewer Field Notes / Paper Field Card v1
Godot 4 UI integration and visual review kit

INTEGRATION
Extract at the project root so res://albie_paper_ui/art/ resolves. Art and
StyleBoxTexture resources are import-ready. Review states, stats, prices,
specimen placements and tooltips are staged. Build interactive Godot controls
over the artwork. Keep the B1F floor plate and sprites as review references
and keep the live game's map and character assets in use.

480 x 270 SubViewport. At 960 x 540 and 1920 x 1080 present at exact 2x and
4x respectively. Snap positions and placements to whole native pixels.
Nearest filtering on Control and world-art inheritance. Use integer scale
plus letterboxing for other sizes. Keep trees, pixels, borders and keys crisp.
Use the bundled Jersey 15 under OFL.txt. Start at font_size 15–17 for primary
values, 13–15 for ordinary labels, 11–12 only for secondary hints or pips.
At 960 x 540, target actual cap height of at least 18–20 display px for
routine labels and 24 px for primary labels when layout and font permit.
Measure the imported font's glyphs and line heights in Godot. Enlarge or
shorten text if it falls below the target. Use whole pixels and disabled
font smoothing for the pixel treatment. Keep all text and values live.
Controls should be at least 20 native px high whenever the layout permits.
Keep narrow 12–15 px controls paired with keyboard access and a generous
wrapped hit area where it can expand without overlapping its neighbor.

COMPONENTS
art/ contains standalone RGBA PNGs. sheets/ contains opaque #FF00FF authoring
sheets and JSON with exact regions. Use the RGBA files or key magenta out
before importing an atlas into runtime. Preserve straight alpha and gutters.
All patch margins are L, T, R, B, in native px.
20x20 art / 24x24 sheet cells, 2px gutters: panel, warning, ledger,
tooltip, buttons, tabs, card skins. Nine-patch margins 5,5,5,5.
16x8 art / 20x12 cells, 2px gutters: meter frame, backing, static fill
templates. Margins 2,2,2,2. Clip a solid fill Control to the actual fill
width. 8x8 pips centered in the same sheet cells, no patch.
16x16 art / 20x20 cells, 2px gutters: singular icons with silhouette-led
states and Sprout portrait. The existing upgrade pack retains its per-track
icons. UI sheets include a few of those icons for continuity and review.
32x16 art / 36x20 cells: selection ellipse and Move preview markers.
No text is baked into these assets. Asset names and exact atlas regions are
documented in sheets/*_atlas.json. palette.json records the paper colors.
styles/ includes ready-to-import StyleBoxTexture resources with patch margins.
reviews are in review/ along with an optional scripted display of live DOM text.
Serve the pack directory with a local HTTP server to use review/index.html.

LAYOUT / 480x270 NATIVE
Element             x   y   w   h     Anchor
Albie health        8   8 128  24     Top left
Feeding strip       8  33 128  19     Top left
Floor / objective 146   8 188  34     Top center
Pause             295  12  15  14     Floor
Speed             312  12  18  14     Floor
Resources          344   8 128  34     Top right
Upkeep             344  44 128  16     Top right
Toast              146  44 188  17     Top center
History popover    314  64 158  53     Top right
Heal                 8 242  72  20     Bottom left
Plant               84 242  72  20     Bottom left
History tab        160 242  20  20     Bottom left
Mage mana          184 245 126  14     Bottom left
Upgrades           384 242  88  20     Bottom right
Field Card         306 180 166  58     Bottom right
  Portrait         312 184  17  17     Field Card
  Name / state     334 182 132  21     Field Card
  Evolve/upkeep    312 204 154  15     Field Card
  Move             312 220  74  15     Field Card
  Compost          390 220  76  15     Field Card
Evolve shelf        78 178 324  60     Bottom center
Upgrade shelf       62 178 356  60     Bottom center

The visible playfield gets the middle. Selecting a plant shows its Field Card,
with a floor-anchored selection ring. Clear selection by clicking empty floor
outside planting/move mode or pressing Esc. E opens the Evolve shelf for the
current plant. U opens the upgrade shelf. Only one Field Card, shelf, or history
popover may occupy the screen. When closing the shelf, restore the Field Card
if its selected plant still exists. Close or refresh the card when the plant
dies or changes form. Preserve simulation and existing pause/speed controls.
World controls receive clicks outside open UI, subject to the current action
mode. Route UI clicks, mouse wheel and Esc before world inputs to prevent
click-through, accidental planting or purchase. Preserve current G, K, E, H,
1 and U hotkeys with context and disabled checks. Position floating feedback
away from the target sprite; clamp it away from open UI. HP microbars: 18 native
px wide, visible on selected or recently hit plants. Put detailed text in the
card. Dormant sprouts get moon/Zz. Threat lines are contextual when danger
or selection matters. Move preview combines shape/check or X and short reason
with cost. World placement validity stays authoritative in simulation.
Floor/status shows an active objective, stability check or descent action based
on the existing state. Capacity stays in the resource ledger. Show water
where useful or via expandable resource details. Mana number and heal remain
visible, and history opens from its tab with scrollable entries. The preview
uses short “Heal” on the dock; tooltip and screen-reader label use Nature Heal.

STATES AND FEEDBACK
Available: active title, actionable price, solid icon. Hover/focus: raised
outline and distinct focus corners. Pressed: inset edge. Selected: tab/card
outline plus focus/state wording, no purchase on focus. Unaffordable: price
and missing resource in words, coin icon; dim purchase action only. Locked:
lock icon, rule-specific reason, and disabled activation. Maxed: full pips
plus “Max rank”; no spend. Cooldown: numerical time plus bar or clock icon.
Optional water and dormant debt never need color alone. Scrolling or paging
shows the full real track lists and all eligible evolutions. Upgrade tabs are
Hunt / Hold / Grow / Feed / Tend. Tile selection reveals the actual current →
next values; explicit Buy sends one existing upgrade call. Evolve cards show
cost/requirements and one deliberate confirmation, with no charge for opening
the shelf. For Compost, first press changes the label to “Confirm +N”; second
press commits once. Esc, changing plant or clicking another action cancels.
Dormant care shows payable debt and delegates wake-up to the existing
simulation. Move labels show cost; confirm only on a valid creep spot.
No change to how Sprouts evolve, the capacity limit or its Bulb grant,
resource math, feeding clocks, debt, combat or stability rules.

Suggested motion, at 60 rendered frames/s equivalent:
Purchase: 1px down on press, settle by 84 ms; new rank pip holds 250 ms.
Morsels/HP: one local float rises ~8 native px over 500–650 ms; coalesce
frequent events and respect the player's motion settings. Match payout to
the existing feeding signal. Never infer economy from animation poses.
Upkeep due: one 160 ms border emphasis, hold notice 1.4 s; debt stays visible
until resolved. Dormancy: moon plus existing plant visuals.
Nature Heal: mana changes on authoritative spend; small HP glints 180 ms.
Error: one 140 ms outline cue and reason at the focused control.
Low HP: strong outline plus exact HP and short alert. No full-screen flash.
Digestion: readable phase and a live timer, at a steady update cadence.

REVIEW
Six states each at 480x270 and 960x540: idle, Sprout selected, Evolve,
Upgrades, upkeep due with dormant Sprout, and low HP. Every capture stages
sample values. Browser display is a review aid, with DOM labels and a state
selector. It has no gameplay simulation. Exact scale, clipping and pointer
handling should also be confirmed inside Godot at 2x and 4x.
