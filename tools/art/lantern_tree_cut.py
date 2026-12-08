"""77.95: cut Will's Lantern Tree sheets. Tier sheet (1536x1024, magenta): top Lesser, bottom Greater; left unlit,
right lit. Runtime body = the UNLIT body (box-downscaled 1/12, hard alpha), both tiers on the same root pivot
(bottom centre of the lowest opaque row). The lit body is only a reference: lit minus unlit gives the flame's size
and the wick point. The flame is the game's existing fire animation (Goddot2 kit flame_01..06), box-downscaled per
tier to the lit reference's flame height, alpha fringe trimmed, anchored bottom-centre at the wick. (The loose flame
poses from the second sheet were cut first; Will asked to use the existing fire instead.)"""
from PIL import Image
import numpy as np, json
from scipy import ndimage
S = 12.0
OUT = 'art/lantern_tree_v1'
A = np.asarray(Image.open(f'{OUT}/source/Albi_Lantern_Tree_Lesser_Greater.png').convert('RGB')).astype(int)
r, g, b = A[..., 0], A[..., 1], A[..., 2]
key = (r > 150) & (b > 150) & (g < 120) & (np.abs(r - b) < 90)
fg = ndimage.binary_opening(~key, iterations=2)
lab, n = ndimage.label(ndimage.binary_dilation(fg, iterations=12))
objs = [o for o in ndimage.find_objects(lab) if (o[0].stop - o[0].start) * (o[1].stop - o[1].start) > 30000]
H, W = A.shape[:2]
cells = {}
for o in objs:
    cy, cx = (o[0].start + o[0].stop) / 2, (o[1].start + o[1].stop) / 2
    cells[('lesser' if cy < H / 2 else 'greater', 'unlit' if cx < W / 2 else 'lit')] = o

def cut(o):
    crop = A[o].astype(np.uint8); m = fg[o]
    rgba = np.dstack([crop, (m * 255).astype(np.uint8)])
    edge = m & ~ndimage.binary_erosion(m, iterations=3)
    rr, gg, bb = rgba[..., 0].astype(int), rgba[..., 1].astype(int), rgba[..., 2].astype(int)
    rgba[edge & (rr > gg + 50) & (bb > gg + 50), :3] = [30, 26, 22]
    return rgba

def down(rgba, s, thr=120):
    im = Image.fromarray(rgba, 'RGBA').convert('RGBa')
    w, h = max(1, round(im.width / s)), max(1, round(im.height / s))
    sm = np.asarray(im.resize((w, h), Image.BOX).convert('RGBA')).copy()
    sm[..., 3] = np.where(sm[..., 3] > thr, 255, 0)
    return sm

# loose flames (transparent PNG: key on alpha, trim the faint fringe)
FA = np.asarray(Image.open(f'{OUT}/source/Albi_Lantern_Tree_Sprites.png').convert('RGBA'))
fa = FA[..., 3] > 200
flab, fn = ndimage.label(ndimage.binary_dilation(fa, iterations=2))
fobjs = sorted([o for o in ndimage.find_objects(flab) if o[0].start > FA.shape[0] * 0.62 and (o[0].stop - o[0].start) > 60], key=lambda o: o[1].start)
flames_src = []
for o in fobjs:
    crop = FA[o].copy()
    crop[..., 3] = np.where(crop[..., 3] > 200, 255, 0).astype(np.uint8)
    flames_src.append(crop)
print('flames found', len(flames_src))

meta = {}
for tier in ['lesser', 'greater']:
    ou, ol = cells[(tier, 'unlit')], cells[(tier, 'lit')]
    unlit = cut(ou); lit = cut(ol)
    body = down(unlit, S)
    ys = np.where(body[..., 3].max(axis=1) > 0)[0]
    xs = np.where(body[..., 3][ys.max()] > 0)[0]
    pivot = [int(round((xs.min() + xs.max()) / 2)), int(ys.max())]
    Image.fromarray(body).save(f'{OUT}/{tier}_body.png')
    # flame reference: lit pixels that are bright flame colours and absent in unlit (align by bottom-centre of the crops)
    hl, wl = lit.shape[:2]; hu, wu = unlit.shape[:2]
    lr, lg, lb = lit[..., 0].astype(int), lit[..., 1].astype(int), lit[..., 2].astype(int)
    flame_m = (lit[..., 3] > 0) & (lr > 200) & (lg > 120) & (lb < 170) & (lr - lb > 80)
    lab2, _ = ndimage.label(ndimage.binary_dilation(flame_m, iterations=3))
    top_lab = lab2[np.where(flame_m)][np.argmin(np.where(flame_m)[0])]
    fy, fx = np.where((lab2 == top_lab) & flame_m)
    fh = fy.max() - fy.min() + 1
    # wick tip in source px measured from the lit crop's bottom centre, mapped to the unlit crop (same bottom centre)
    wick_lit = np.array([(fx.min() + fx.max()) / 2.0, fy.max()])
    off = wick_lit - np.array([wl / 2.0, hl])
    wick_unlit = np.array([wu / 2.0, hu]) + off
    wick_native = [float(wick_unlit[0] / S - pivot[0]), float(wick_unlit[1] / S - pivot[1])]
    # Will (2026-12-08): use the fire animation already in the game (Goddot2 kit flame_01..06), sized per tier to
    # the lit reference's flame height
    frames = []
    for i in range(1, 7):
        fi = np.asarray(Image.open(f'art/goddot2_kit_v1/source/effects/fire/flame_0{i}.png').convert('RGBA'))
        ys_, xs_ = np.where(fi[..., 3] > 40)
        fi = fi[ys_.min():ys_.max() + 1, xs_.min():xs_.max() + 1]
        sc = fi.shape[0] / (fh / S * 1.4)   # the bright-colour mask under-measures the lit flame (its orange rim)
        frames.append(down(fi, sc, 110))
    fw = max(f.shape[1] for f in frames); fhh = max(f.shape[0] for f in frames)
    strip = Image.new('RGBA', (fw * len(frames), fhh))
    for i, fr in enumerate(frames):
        strip.paste(Image.fromarray(fr), (i * fw + (fw - fr.shape[1]) // 2, fhh - fr.shape[0]))
    strip.save(f'{OUT}/{tier}_flame.png')
    meta[tier] = {'body': f'{tier}_body.png', 'size': [int(body.shape[1]), int(body.shape[0])], 'pivot': pivot,
                  'wick_from_pivot': [round(wick_native[0], 1), round(wick_native[1], 1)],
                  'flame': f'{tier}_flame.png', 'flame_cell': [fw, fhh], 'flame_frames': len(frames), 'flame_pivot': [fw // 2, fhh - 1]}
    print(tier, meta[tier])
json.dump(meta, open(f'{OUT}/lantern_tree.json', 'w'), indent=1)
