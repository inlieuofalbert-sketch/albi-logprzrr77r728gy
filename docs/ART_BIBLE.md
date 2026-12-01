# Art Bible: Albie Must Eat (v1, 2026-12-01)

All the art is placeholder until the week-4 go / iterate / pivot decision. This page says what "on-model" means, so every new piece (and the week-3 plate repaint) lands in one look instead of five.

**The reference image:** `assets/environment/concept/art_direction_B_light_from_above_v1.png` (look B, chosen 12/1).
**The style anchor:** `docs/art/style_anchor_v1.png`, the real game screen with today's settings (see section 9).

---

## 1. The look in one line
A dark, grimy, cool sewer lit by **cold daylight falling through street grates**. Backgrounds are muted and stay back; Albie, his buds and the vermin are the brightest, most saturated things on screen.

## 2. Value and colour
- **Backgrounds are dark and muted.** The look-B mock averages about 60/255 brightness and has about half the colour saturation of our current tunnel plates (measured 75 vs 132).
- **Background palette** (pulled from the mock):

| Role | Colours |
|---|---|
| Deep shadow | `#171717` |
| Wet stone | `#1e221f` `#262b25` `#2d332d` `#323c37` |
| Cold stone highlight | `#44534e` |
| Brick | `#2e2825` `#262120` (shadow) · `#5f3e3a` `#6f5546` (lit) |
| Grime red | `#4a272d` |
| Moss / lichen | `#75705a` `#a3a668` |

- **Character colours:** Albie is acid yellow-green with hot magenta petals and dark plum shadows. Vermin are brown-grey with pink tails and small bright eye glints. Acid and toxic effects are green; Albie's bloom magic is magenta.
- **Rule:** nothing in a background is brighter or more saturated than the characters standing in front of it.

## 3. Light
- **The key light comes from above:** cold shafts (about `#b8dbff`) from ceiling grates. Warm lanterns are small, secondary pools, never the main light.
- **Light shafts are an in-engine overlay** (`SunShaft`, `shaders/light_shaft.gdshader`), not painted into the plates. Plates should leave darker, emptier areas where shafts fall.
- **Sprites aren't lit by the scene** (they're unshaded). Draw their light coming from the top or upper left.

## 4. Sprites (characters and buds)
- **Side view:** the art faces right; the feet sit at the bottom of the frame. Leave **at least 1 transparent pixel on every side** of the shape in every frame: the engine draws an outline there.
- **Scale:** 1 art pixel = 1 screen pixel at 1080p (`SideSprite.METRES_PER_PIXEL` = 17.5 / 1080). For reference, Albie is about 150 px tall, a rat 38 px, a roach 45 px, the Rat King 186 px.
- **Outline:** the engine bakes a 1 px dark outline (`#0f090a`) round every creature and bud when it loads. **Don't draw your own outer outline** (it would double up); interior lines are fine.
- **No smoothing:** nearest filtering, no mipmaps, crisp pixels.
- **Animation:** 4–8 frames per clip at 6–12 fps. The silhouette must read in the first frame.

## 5. Albie
- **Always keep:** the petal ruff, the eye stalks, the bloom vines, the spotted head.
- **Never:** lips, a pot, or coming out of a pipe.
- **He's original:** prompts never name other characters, films, games or artists. Describe what he looks like, not what he resembles.
- **He's rooted at the Heart.** His poses are idle, lunge bite (Q), cast (E Tongue Grab) and hurt.

## 6. Vermin
- **Readable at a glance in the dark:**
  - rat: low and long-tailed
  - roach: flat, shiny shell
  - gnat: small and flying, with visible wings
  - nest: a fleshy breach in the wall
  - Rat King: big and unmistakable
- **Eye glints help:** a bright pixel or two lets a dark creature read against dark stone.

## 7. Plates (tunnel backgrounds)
- **Size:** 1576 × 941 per segment, repeated along the floor. **The layout is locked:** the walk mask, water mask and front layer must still line up, so a repaint keeps every wall, curb, grate and stair where it is.
- **Paint nothing that moves or is lit by the engine:** no characters, no light shafts, no UI.
- **Water** is animated by `shaders/plate_backdrop.gdshader` inside the water mask, so paint it calm.
- **Foreground pieces** (railings, parapets) go in a separate same-size PNG with transparency.

## 8. Effects and UI
- **Effects** (sparks, bursts, splats) are not outlined. Keep them bright and short.
- **UI** (copper pipes and vines) draws above the world and isn't graded. Text stays high-contrast.

## 9. What the engine applies today (`data/look.json`)
These settings bridge the gap until the art is redone in look B:

| Setting | Now | What it does |
|---|---|---|
| `plate.saturation` | 0.6 | Desaturates the tunnel backgrounds (not the characters) |
| `plate.brightness` | 0.86 | Darkens them |
| `plate.tint` / `tint_amount` | cold green-grey, 22% | Pulls the warm brick toward wet stone |
| `outline` | on, `#0f090a` | 1 px outline round creatures and buds |
| `shafts` | cold blue-white, 2.6 × 16 m, strength 0.42 | The grate light shafts, falling from the top of the screen |

- **Ctrl+L** turns the background grade on and off in-game, for comparison.
- **When the plates are repainted in look B,** set `plate` back toward neutral (saturation 1, brightness 1, tint_amount 0) so the grade isn't applied twice.

### Style anchor
- `docs/art/style_anchor_v1.png`: B1F with Albie, buds, creep and vermin, grade on.
- `docs/art/style_anchor_v1_raw.png`: the same frame with the grade off.

**Checking a new asset:** drop it into the game, press Ctrl+J at a similar framing, and compare it side by side with the anchor and the look-B mock.
- Does it read at a glance?
- Is it brighter than the background behind it?
- Is its outline doubled?
- Do its pixels match everything else's size?

## 10. Tools and licences
- **Tools:**
  - Albie's sprites: PixelLab
  - plates and concepts: ChatGPT (one image per chat; save it with the download button)
  - Steam capsule: AI-made, polished by Will
  - audio: AI-generated
- **Never use or trace commercial game art.**
- **Log every asset** in `docs/ASSET_LICENSES.md`; the Steam page gets an honest AI disclosure.

## 11. Prompt template: plate repaint (ChatGPT)
> Repaint this exact image, keeping every wall, curb, grate, pipe, arch and stair in the same place and the same size. 32-bit pixel art, side view of a sewer tunnel. Dark, grimy and cold: wet green-grey stone, dark brick, moss and lichen. The light comes from above: leave darker empty space where daylight would fall from ceiling grates, but don't paint the light beams themselves. Lanterns are small and dim. Calm, dark water in the channel. No characters, no creatures, no text, no UI. Muted colours so characters in front stand out. Palette: #171717, #1e221f, #262b25, #2d332d, #44534e, #2e2825, #5f3e3a, #6f5546, #4a272d, #75705a, #a3a668.
