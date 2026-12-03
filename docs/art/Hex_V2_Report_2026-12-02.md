# Hex prototype v2: production alignment report (2026-12-02, 23:00 brief)

Build: `D:\MagicalGardener\builds\albie_hex_v2_windows\` (Play Albie Hex V2.bat). Cloud repo commits `3a412a1` and the uid follow-up.

## 1. Inspection
- The PC project matched the cloud mirror; Will had made no edits. Missing `.import` files show the editor has not been opened since the hex work, so nothing has run in the Windows editor yet.
- There is no evidence of a human playtest. Claude cannot read the AppData result log.
- No Rookie/Champion/Ultimate/Mega strings appear anywhere in the code or data, so there was nothing to rename.
- The alignment build already covered most of decisions 80-84. The missing pieces were the nutrient split (82) and staying after mastery (83).

## 2. Discrepancies
- Decision 86 (studying mage on the title) conflicted with Will's earlier "mage never fully shown". *Resolved by decision 101; see the addendum.*
- 78/79: the board is drawn at about 0.81 height/width, not 0.66, at 1080p with linear filtering, not 960x540 at 2x.
- 79 target sizes: on-screen sizes at 1080p, halved to internal pixels, are already near the targets (clone about 54 px, small rat pack about 24 px, brute about 47 px). The mismatch is in filtering and projection, not scale.
- 85: the old scene used numbered keys, not select-then-act. V2 fixes this.
- 88: only 6 potted faces exist; excited and celebratory reuse hungry and smug with added motion.
- 87: no music. Every track needs rights cleared first.

## 3. Plan (done in this order)
1. Freeze the old rules (`HexRulesV1`) so the old HexTest scene keeps working.
2. Split nutrients from nutrition, raise the seedling cost to 3, make mastery a flag, add descend.
3. New HexFloor scene: decision-85 HUD, pipe ticket, forecast, feeding and root previews, reactions, System lines.
4. Title, render test, V2 export, docs.

## 5. Tests
- Rules: FAILS 0. Bots over 10 seeds: glutton 0/10, timid 0/10, gardener 10/10 (about 24 turns). Balance is on a knife edge: at seedling cost 2, timid wins 10/10.
- Legacy test: FAILS 0.
- Off-screen captures at 1920x1080: start, pipe ticket, feed preview, wave, victory card, title.
- V2 pack run with the Linux engine: title, HexFloor and RenderTest all load from the pack. Claude has not run it on Windows.

## Render test findings (78/79)
- 1080p: 960x540 at exactly 2x, no borders. Works.
- 1440p: 2x with 320x180 borders (2.67 is not a whole number).
- 720p: only 1x (1.33), with 160x90 borders.
- Art shrunk offline (row B) is clearly the cleanest. Shrinking at runtime with nearest filtering (A) sparkles; linear filtering (C) is soft.
- Rats at 20 internal px are barely readable; 24-30 px is the realistic minimum.
- UI text must stay at native resolution; 12 px internal text is unreadable at 2x.

## 9. Art list
Superseded by **ASSET_QUEUE.md** (same folder), which holds the exact specifications, the folder workflow and the review log.

## 10. Open questions (as of the V2 report)
- Balance: seedling 3, wave 34, coverage 27/35. Only one narrow band works; it needs human runs.
- Nutrient values: 1 per pack eaten. Is needing 2 rat nutrients per seedling too slow for roaches?
- Mage on the title, music, projection timing, 720p/1440p fallback, anti-farm rule: **answered by decisions 101-105.**
- Bloom/Crown naming versus the upstairs growth stages. The prototype has no evolution yet.
- Should staying after mastery have a reward or a pressure? (Today the tide keeps rising and waves keep coming.)

## Addendum, 2026-12-02 late night: decisions 101-105 implemented (test build, not V2)
V2 (`builds/albie_hex_v2_windows`) is frozen for human playtesting and was not rebuilt.
- **101 Mage:** the title is now the mage's study at night. The mage is seen from behind at the left edge, bent over a book (a page turns every few seconds), and Albie dances on the desk. The mage is drawn in code as a placeholder until queue item 010 is approved.
- **102 Music:** `MusicDirector` plus `data/music.json`. A track plays only if its file exists and its rights record shows it is cleared, with commercial use, a licence and a source. No tracks are included. The title has a Music toggle that says "(no cleared tracks yet)".
- **103 Perspective:** a new `PerspectiveTest` scene. It shows a pointy-top board at 35 degrees (top face 0.676 h/w after pixel rounding, target 0.66) in a 960x540 world, with Albie in the Leyline Pot (60 px), a brute offspring, a moving rat pack and a pipe with a valve. Clicking grows and removes roots. Checks:
  - Every hex centre picks back to its own hex (0 mismatches).
  - A click lands on the right hex at 720p, 1080p, 1440p and 4K in both display modes.
  - Sprites sort by their foot position.
- **104 Display:** F2 switches between pixel-perfect (whole-number scale, the default) and full-screen (fractional scale). F3 switches the full-screen filter. The choice is saved as `display_mode`.

  | Resolution | Pixel-perfect scale | Borders | UI placement |
  |---|---|---|---|
  | 720p | 1x | 160/90 | overlay |
  | 1080p | 2x | none | overlay |
  | 1440p | 2x | 320/180 | info panel moves into the side border |
  | 4K | 4x | none | overlay |

  Fractional full-screen at 1440p (2.67x) gives visibly uneven pixel widths with nearest filtering, as expected.
- **105 Early wave:** the bonus is offered only if the floor's first major wave is called early, and it is paid when that wave is beaten. If the first wave comes by itself, no later wave qualifies. Tested.
- **Findings for the migration:** at 35 degrees, Albie at 60 px fits comfortably on a 74 px tile. The pipe and valve at 20 px are too small to read, so item 005 may need 24-28 px. The current tiles are drawn for the older 0.81 view, so the board waits for item 004.
