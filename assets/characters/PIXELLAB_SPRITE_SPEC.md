# Magical Gardener — PixelLab Sprite Spec

**Where files go:** Google Drive folder "Magical Gardener Art" → `characters/<name>/`
(on the PC: `G:\My Drive\Magical Gardener Art\characters\<name>\`). Claude copies them into the game at `D:\MagicalGardener\assets\characters\<name>\`.

## Locked rules (from Locked Game Spec v1 §5 and Stage 4)
- **8 directions:** `s` (facing the camera), `se`, `e`, `ne`, `n` (back to the camera), `nw`, `w`, `sw`.
- **View:** the game camera looks down at **35°** → in PixelLab pick **low top-down** (not side view, not straight top-down).
- **Size:** Will, Cactus Brute, Needle Spitter = **large** (256 px canvas where the tool allows; otherwise the largest available, e.g. 168). Flesh-Eater, Blood-Drinker, Acid Vat, vermin = **128 px**.
- **Look:** crisp 16-bit-era pixel art, clean dark outline, readable silhouette, transparent background, character centred with feet near the bottom of the frame, no ground shadow (the game adds one), no text.
- **Animations:** `idle` and `walk` first (plants: `idle` and `attack`). Later: `attack`, `hurt`, `die`.
- **File names:** one sprite sheet (frames left → right) **per animation per direction**: `idle_s.png`, `walk_se.png`, … (16 files for idle + walk). If PixelLab exports a single sheet or a zip, just drop it in the folder as-is and tell Claude.
- **Reference:** `concept/concept_surge_style_A.png` shows the target look (Will at centre-left with a staff, plants and vermin around him).

## Roster
| Name (folder) | Size | Description |
|---|---|---|
| `will` | large | Young, friendly adventurer-gardener: messy brown hair, green tunic, brown apron with seed pouches, sturdy boots, wooden staff with a sprouting green tip. Cheerful, a bit scruffy. |
| `cactus_brute` | large | Big broad cactus with thick roots for feet, large pale spines, a small pink flower on top, grumpy brave face. Front-line tank. |
| `needle_spitter` | large | Tall upright cactus stalk with visible needle clusters and a small pink flower, a "mouth" opening that fires needles. |
| `flesh_eater` | 128 | Wide toothy bloom on a leafy base, flytrap-like jaw silhouette, pink-red with cream teeth. |
| `blood_drinker` | 128 | Dark red veined pitcher plant that pulses, curled lid, leafy base. |
| `acid_vat` | 128 | Bulbous translucent glass-like vat plant full of bright green acid, leafy base, a spout. |
| `rat` | 128 | Chunky mutant sewer rat, grey-brown, red eyes, comical and gross-cute. |
| `roach` | 128 | Armored sewer roach, shiny brown shell, long antennae. |
| `gnat` | 128 | Buzzing sewer gnat, round body, translucent wings, red eyes (flying). |
