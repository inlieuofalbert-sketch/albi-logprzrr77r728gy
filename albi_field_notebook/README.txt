ALBI MUST EAT / FIELD NOTEBOOK

One shared open book for Evolve and Upgrades. Field_Notebook_Plate.png is a
text-free transparent image authored against a full 16:9 canvas. The outer
book spans about 86% of the viewport width and 82% of its height with tabs.
The review PNGs show example page content. All costs, ranks, stats, and
evolution options in the review PNGs are sample values.

In Godot put the art behind a full-viewport Control on the 480x270 HUD layer.
Keep the 16:9 plate at [0,0,480,270] native, with nearest filtering and integer
viewport scaling. Place a dimmer beneath it and render live controls above it.
Suggested native rectangles [x,y,width,height]:
  Evolve tab       [71,29,68,19]
  Upgrades tab     [145,29,66,19]
  Esc tab          [391,39,25,14]
  Left title       [89,63,118,19]
  Right title      [279,63,115,19]
  Left content     [57,91,173,143]
  Right content    [253,91,167,142]
  Confirm action   [255,193,163,32]
The transparent plate can use the photoref HUD pack's bundled Roboto Condensed
font and its skin/icon assets. The neutral tab art is baked. Apply the live
focus/selection highlight and all text in separate controls.

E opens the Evolve tab for the current plant. Left page shows the plant and
its available forms. Right page previews the chosen form, its benefits,
requirements and cost, with a distinct confirmation action. If nothing is
selected, show a short instruction to select a plant. U opens Upgrades.
Left page shows categories and scrollable ranks/options. Right page shows
the change, the rank, the price and Buy. Click an option to inspect it.
Confirm the action separately. Preserve the underlying game APIs and prices.

Esc closes the book. While open, the modal captures clicks so none reach the
arena. Suggested playtest behavior: pause the live simulation under the book
because this panel obscures nearby threats, then restore the prior pause
and speed state on close. Keep page/input controls responsive while paused.
This is a design recommendation, not implemented behavior.
