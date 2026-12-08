"""77.72 proposal: bring Will's Goddot2 Sewer Kit (Google Drive /goddot2, Goddot2_Sewer_Kit.zip) to the game's native
pixel size. The kit art sits on a ~3.8 px grid; S = 3.83 makes one flagstone top face exactly 64 native px wide (4
CubeRoom cells). No new art: only crop, box-downscale, hard alpha, and cut the pixel water out of the canals (water is
a Godot shader, locked rule 2026-12-07)."""
from PIL import Image
import numpy as np, glob, os, json
SRC = 'art/goddot2_kit_v1/source'; OUT = 'art/goddot2_kit_v1/native'; S = 245 / 64
os.makedirs(OUT, exist_ok=True)
meta = {}
P2 = 'art/goddot2_kit_v1/source_part2'   # Part 2 (Drive /goddot2, Goddot2_Sewer_Kit_Part_2.zip): variants, same canvas sizes
for f in (glob.glob(f'{SRC}/structure/*.png') + glob.glob(f'{SRC}/props/*.png') + glob.glob(f'{P2}/masonry/*.png')
          + glob.glob(f'{P2}/props/*.png') + glob.glob(f'{P2}/water/*.png')):
    im = Image.open(f).convert('RGBA'); im = im.crop(im.getbbox())
    w, h = round(im.width / S), round(im.height / S)
    a = np.asarray(im.resize((w, h), Image.BOX)).copy()
    a[..., 3] = np.where(a[..., 3] > 110, 255, 0)
    name = os.path.splitext(os.path.basename(f))[0]
    if name.startswith('canal'):
        r, g, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
        water = (g > r + 12) & (b > r + 8)          # the teal pixel water -> hole for the shader water underneath
        a[water, 3] = 0
    Image.fromarray(a).save(f'{OUT}/{name}.png'); meta[name] = [w, h]
# flagstone: keep the top face only so it tiles as floor (the lip is the bottom ~13%)
for v in ['', '_cracked', '_damp', '_patched']:
    fl = Image.open(f'{OUT}/flagstone_slab{v}.png'); meta['floor_face' + v] = [fl.width, round(fl.height * 0.86)]
    fl.crop((0, 2, fl.width, 2 + meta['floor_face' + v][1])).save(f'{OUT}/floor_face{v}.png')
for e in ['soft_contact_shadow', 'amber_light_mask', 'ember_core_glow', 'amber_floor_pool']:
    Image.open(f'{SRC}/effects/{e}.png').save(f'{OUT}/{e}.png')
for i in range(1, 7):
    im = Image.open(f'{SRC}/effects/fire/flame_0{i}.png'); im = im.resize((round(48 / S * 1.6), round(56 / S * 1.6)), Image.BOX)
    im.save(f'{OUT}/flame_0{i}.png')
# canal variants: the water channel (incl. foam / algae flecks) is cut with the base canal's channel mask, so every
# variant keeps only its stone edges and the shader water shows through
for d in ['east_west', 'north_south']:
    base = np.asarray(Image.open(f'{OUT}/canal_{d}.png'))
    for v in ['still', 'rippled', 'foamy']:
        im = np.asarray(Image.open(f'{OUT}/canal_{d}_{v}.png')).copy()
        if im.shape == base.shape:
            im[..., 3] = np.minimum(im[..., 3], base[..., 3])
        Image.fromarray(im).save(f'{OUT}/canal_{d}_{v}.png')
json.dump(meta, open(f'{OUT}/sizes.json', 'w'), indent=1); print(meta)
