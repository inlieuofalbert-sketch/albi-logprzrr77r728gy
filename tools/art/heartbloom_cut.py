"""77.91: cut Will's Heartblooms + flower garden canvas (4 x 3) into native sprites. Tolerant magenta key + despill,
each figure box-downscaled with hard alpha: Heartblooms at 1/12 (about plant size), garden flowers at 1/18
(visibly smaller). Pivot = bottom centre of the lowest opaque row (the ground anchor)."""
from PIL import Image
import numpy as np, json
from scipy import ndimage
SRC = 'art/heartbloom_garden_v1/source/Albi_Heartblooms_and_Flower_Garden.png'; OUT = 'art/heartbloom_garden_v1'
names = [['bloom_needle', 'bloom_thorn', 'bloom_seed', 'bloom_bark'],
         ['flower_pink', 'flower_hearts', 'flower_sun', 'flower_puffs'],
         ['flower_bells', 'flower_stars', 'flower_trumpets', 'flower_roses']]
a = np.asarray(Image.open(SRC).convert('RGB')).astype(int)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
key = (r > 150) & (b > 150) & (g < 120) & (np.abs(r - b) < 90)
fg = ndimage.binary_opening(~key, iterations=2)
lab, n = ndimage.label(ndimage.binary_dilation(fg, iterations=10))
objs = [o for o in ndimage.find_objects(lab) if (o[0].stop - o[0].start) * (o[1].stop - o[1].start) > 15000]
H, W = a.shape[:2]
meta = {}
for o in objs:
    cy, cx = (o[0].start + o[0].stop) / 2, (o[1].start + o[1].stop) / 2
    row = min(2, int(cy / (H / 3))); col = min(3, int(cx / (W / 4)))
    name = names[row][col]
    scale = 12.0 if row == 0 else 18.0
    crop = a[o].astype(np.uint8); m = fg[o] & (lab[o] == lab[o].max() if False else True)
    rgba = np.dstack([crop, (m * 255).astype(np.uint8)])
    rr, gg, bb = rgba[..., 0].astype(int), rgba[..., 1].astype(int), rgba[..., 2].astype(int)
    edge = m & ~ndimage.binary_erosion(m, iterations=3)   # despill the fringe only (purple petals stay purple)
    spill = edge & (rr > gg + 50) & (bb > gg + 50) & (np.abs(rr - bb) < 80)
    rgba[spill, :3] = [30, 26, 22]
    im = Image.fromarray(rgba, 'RGBA').convert('RGBa')
    w, h = round(im.width / scale), round(im.height / scale)
    sm = np.asarray(im.resize((w, h), Image.BOX).convert('RGBA')).copy()
    sm[..., 3] = np.where(sm[..., 3] > 120, 255, 0)
    ys = np.where(sm[..., 3].max(axis=1) > 0)[0]
    Image.fromarray(sm).save(f'{OUT}/{name}.png')
    meta[name] = {'size': [w, h], 'pivot': [w // 2, int(ys.max())]}
    print(name, w, h)
json.dump(meta, open(f'{OUT}/sprites.json', 'w'), indent=1)
