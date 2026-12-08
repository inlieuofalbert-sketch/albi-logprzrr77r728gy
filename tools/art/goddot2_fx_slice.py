"""77.84: slice Will's Goddot2 Magic Lanterns + Effects Kit (Drive /goddot2) into native frames (exact 4x4 grid ->
every 4th pixel, tight crop, pivot = bottom-centre of the cell). Water/light maps are kept full resolution (linear)."""
from PIL import Image
import numpy as np, json, os, shutil
S = 'art/goddot2_kit_v1/source_fx'; O = 'art/goddot2_kit_v1/fx'
os.makedirs(O, exist_ok=True)
meta = {}
def cut(sheet, regions, emit=None):
    a = np.asarray(Image.open(sheet).convert('RGBA'))[::4, ::4]
    e = np.asarray(Image.open(emit).convert('RGBA'))[::4, ::4] if emit else None
    for name, (x, y, w, h) in regions:
        c = a[y // 4:(y + h) // 4, x // 4:(x + w) // 4]
        if c[..., 3].max() == 0:
            continue
        ys, xs = np.where(c[..., 3] > 0)
        x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
        Image.fromarray(c[y0:y1, x0:x1].copy()).save(f'{O}/{name}.png')
        # pivot: where the cell's bottom-centre lands in the crop (cells are bottom-centre placed)
        meta[name] = {'size': [int(x1 - x0), int(y1 - y0)], 'cell_pivot': [int(w // 8 - x0), int(h // 4 - y0)]}
        if e is not None:
            ec = e[y // 4:(y + h) // 4, x // 4:(x + w) // 4][y0:y1, x0:x1]
            if ec[..., 3].max() > 0:
                Image.fromarray(ec.copy()).save(f'{O}/{name}__emit.png'); meta[name]['emit'] = True
L = json.load(open(f'{S}/Goddot2_Magic_Lanterns/atlas_regions.json'))
cut(f'{S}/Goddot2_Magic_Lanterns/Goddot2_Magic_Lanterns.png', list(L.items()), f'{S}/Goddot2_Magic_Lanterns/Goddot2_Magic_Lanterns_Emission.png')
E = json.load(open(f'{S}/Goddot2_Effects_Kit/atlas_regions.json'))
for sheet in ['Goddot2_Sewer_Particles.png', 'Goddot2_Blood_Effects.png']:
    if sheet in E:
        cut(f'{S}/Goddot2_Effects_Kit/{sheet}', E[sheet])
for f in os.listdir(f'{S}/Goddot2_Effects_Kit/water_and_light'):
    shutil.copy(f'{S}/Goddot2_Effects_Kit/water_and_light/{f}', f'{O}/{f}')
json.dump(meta, open(f'{O}/fx.json', 'w'), indent=1)
print(sorted(meta.keys()))
