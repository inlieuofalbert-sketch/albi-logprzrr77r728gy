"""77.81: cut Will's four sprout-form canvases (Drive: shooters core / specialist, tanks, healer) into native-scale
sprites. Magenta key -> alpha (with despill), each figure box-downscaled by SCALE (body ~ Albi's size) with hard alpha.
Root pivot = bottom centre of the leaf skirt (the lowest opaque row). Hand-cannon muzzles are measured from the art."""
from PIL import Image
import numpy as np, json
from scipy import ndimage
SCALE = 14.0
SRC = 'art/sprout_forms_v1/source'; OUT = 'art/sprout_forms_v1'
sheets = {'shooters_core': ['needle', 'thorn', 'seed'], 'shooters_specialist': ['fan_needle', 'sap_lobber', 'piercing_burr'],
          'tanks': ['bristle', 'shield', 'anchor'], 'healer': ['mender_ready', 'mender_cast', 'mender_recharge']}
meta = {}
for sheet, names in sheets.items():
    a = np.asarray(Image.open(f'{SRC}/{sheet}.png').convert('RGB')).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    key = (r > 170) & (b > 170) & (g < 110)
    fg = ndimage.binary_opening(~key, iterations=2)
    lab, n = ndimage.label(ndimage.binary_dilation(fg, iterations=8))
    objs = sorted([o for o in ndimage.find_objects(lab) if (o[0].stop - o[0].start) * (o[1].stop - o[1].start) > 20000], key=lambda o: o[1].start)
    for name, o in zip(names, objs):
        crop = a[o].astype(np.uint8); m = fg[o]
        rgba = np.dstack([crop, (m * 255).astype(np.uint8)])
        # despill magenta fringe: pull purple-ish edge pixels toward the dark outline colour
        rr, gg, bb = rgba[..., 0].astype(int), rgba[..., 1].astype(int), rgba[..., 2].astype(int)
        spill = (rr > gg + 40) & (bb > gg + 40)
        rgba[spill, :3] = [32, 28, 24]
        im = Image.fromarray(rgba, 'RGBA').convert('RGBa')
        w, h = round(im.width / SCALE), round(im.height / SCALE)
        sm = np.asarray(im.resize((w, h), Image.BOX).convert('RGBA')).copy()
        sm[..., 3] = np.where(sm[..., 3] > 120, 255, 0)
        ys = np.where(sm[..., 3].max(axis=1) > 0)[0]
        Image.fromarray(sm).save(f'{OUT}/{name}.png')
        meta[name] = {'size': [w, h], 'pivot': [w // 2, int(ys.max())]}
        print(name, w, h)
json.dump(meta, open(f'{OUT}/forms.json', 'w'), indent=1)
