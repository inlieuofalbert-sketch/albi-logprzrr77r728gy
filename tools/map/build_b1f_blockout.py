"""77.131 B1F Brick Sewer Junction blockout (Al's blueprint, 2026-12-12).

Environment only: 13 hand-placed rooms, corridors, the east-west canal with two bridges, the Rail Walk channel,
lanterns, street grates. No spawns. Same grid format as tools/map/build_sewer_b1.py, so the existing sewer renderer
(walls, banks, water, lights, dressing) draws it.

  data/map/b1f_blockout.json   grid ('.' void, 'f' floor, 'w' water, 'b' bridge), rooms, bridges, lights, skylights
  art/map_b1f/grid.png         per cell: R class*50, G tier*40
  art/map_b1f/flow.png         per cell: RG water flow, B foam, A shade (bridges)
  art/map_b1f/zone.png         per cell: R grime, G moss, B silt
  art/map_b1f/overview.png     room-numbered overview for review

Run from the repo root: python3 tools/map/build_b1f_blockout.py
"""
import json
import os
import random

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

CW, CD = 32, 26.5
W, H = 158, 100
OUT_ART = 'art/map_b1f'
rnd = random.Random(7)

F, WAT, BR = 1, 2, 4
cls = np.zeros((H, W), np.uint8)
rlab = np.zeros((H, W), np.uint8)

# id, name, centre col, centre row, width, height, shape
ROOMS = [
    (1, 'Grate Garden', 78, 38, 24, 18, 'chamfer'),
    (2, 'Junction Canal', 78, 64, 88, 15, 'rect'),
    (3, 'Rail Walk', 46, 38, 22, 10, 'rect'),
    (4, 'Pump Room', 110, 38, 20, 14, 'rect'),
    (5, 'Lantern Alcove', 46, 88, 14, 10, 'chamfer'),
    (6, 'Overflow Basin', 16, 38, 20, 14, 'chamfer'),
    (7, 'Maintenance Office', 140, 38, 18, 14, 'rect'),
    (8, 'Collapsed Run', 140, 64, 16, 14, 'jagged'),
    (9, 'North Grate Shaft', 78, 12, 16, 12, 'chamfer'),
    (10, 'Outflow Pipe', 16, 64, 16, 14, 'rect'),
    (11, "Rat King's Cistern", 16, 88, 19, 15, 'circle'),
    (12, "Roach Queen's Nursery", 140, 88, 18, 14, 'chamfer'),
    (13, 'Descent Hatch', 78, 88, 12, 10, 'rect'),
]


def room_mask(cx, cy, w, h, shape):
    m = np.zeros((H, W), bool)
    x0, y0 = cx - w // 2, cy - h // 2
    x1, y1 = x0 + w - 1, y0 + h - 1
    m[y0:y1 + 1, x0:x1 + 1] = True
    if shape == 'chamfer':
        k = 3
        for i in range(k):
            for j in range(k - i):
                for (yy, xx) in ((y0 + i, x0 + j), (y0 + i, x1 - j), (y1 - i, x0 + j), (y1 - i, x1 - j)):
                    m[yy, xx] = False
    elif shape == 'circle':
        yy, xx = np.mgrid[0:H, 0:W]
        m = ((xx - cx) / (w / 2.0)) ** 2 + ((yy - cy) / (h / 2.0)) ** 2 <= 1.0
    elif shape == 'jagged':
        r = random.Random(cx * 31 + cy)
        for _ in range(7):   # fallen brick bites into the edges
            side = r.randrange(4)
            bw, bh = r.randint(2, 4), r.randint(1, 3)
            if side == 0:
                bx, by = r.randint(x0, x1 - bw), y0
            elif side == 1:
                bx, by = r.randint(x0, x1 - bw), y1 - bh + 1
            elif side == 2:
                bx, by = x0, r.randint(y0 + 3, y1 - bh - 3)
            else:
                bx, by = x1 - bw + 1, r.randint(y0 + 3, y1 - bh - 3)
            m[by:by + bh, bx:bx + bw] = False
    return m


for (rid, name, cx, cy, w, h, shape) in ROOMS:
    m = room_mask(cx, cy, w, h, shape)
    cls[m] = F
    rlab[m] = rid


def corridor(x0, y0, x1, y1, width=4):
    """Straight corridor between two points (one axis), carved only through void."""
    if y0 == y1:
        xa, xb = sorted((x0, x1))
        sl = np.s_[y0 - width // 2:y0 - width // 2 + width, xa:xb + 1]
    else:
        ya, yb = sorted((y0, y1))
        sl = np.s_[ya:yb + 1, x0 - width // 2:x0 - width // 2 + width]
    sub = cls[sl]
    sub[sub == 0] = F


corridor(78, 12, 78, 38)       # 9 - 1
corridor(16, 37, 46, 37)       # 6 - 3
corridor(46, 37, 78, 37)       # 3 - 1
corridor(78, 38, 110, 38)      # 1 - 4
corridor(110, 38, 140, 38)     # 4 - 7
corridor(78, 38, 78, 64)       # 1 - 2
corridor(16, 38, 16, 64)       # 6 - 10
corridor(140, 38, 140, 64)     # 7 - 8
corridor(16, 59, 140, 59)      # 10 - 2 - 8 along the canal's north bank
corridor(16, 64, 16, 88)       # 10 - 11
corridor(140, 64, 140, 88)     # 8 - 12
corridor(46, 64, 46, 88)       # 2 - 5
corridor(78, 64, 78, 88)       # 2 - 13

# the canal: two rows of water from the Outflow Pipe's mouth (west) through the junction to the Collapsed Run (east),
# with a bank row either side where it runs through corridor void
CANAL_Y = 63
for x in range(10, 146):
    for y in (CANAL_Y - 2, CANAL_Y - 1, CANAL_Y + 2, CANAL_Y + 3):
        if cls[y, x] == 0:
            cls[y, x] = F
    cls[CANAL_Y, x] = WAT
    cls[CANAL_Y + 1, x] = WAT
# Rail Walk: a channel along the south of the ledge
for x in range(36, 57):
    cls[41, x] = WAT
    cls[42, x] = WAT
# the two Junction bridges (2 columns wide each): west one on the way to the Lantern Alcove, east one to the hatch
bridges = []
for bx in (45, 46, 77, 78):
    cls[CANAL_Y, bx] = BR
    cls[CANAL_Y + 1, bx] = BR
    bridges.append({'cell': [bx, CANAL_Y], 'orient': 'ns', 'pos': [float(bx * CW), float(CANAL_Y * CD)]})
# a footbridge onto the Rail Walk's south ledge is not needed: the channel ends at the ledge walls

walk = (cls == F) | (cls == BR)
chan = (cls == WAT) | (cls == BR)

# label corridor cells with no room as room 0
start = (78, 39)

rooms = []
for (rid, name, cx, cy, w, h, shape) in ROOMS:
    cells = np.argwhere((rlab == rid) & walk)
    ys, xs = cells[:, 0], cells[:, 1]
    rooms.append({'id': rid, 'name': name, 'hub': rid == 1, 'tier': 0, 'cells': int(len(cells)),
                  'bbox': [int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())],
                  'center': [float(xs.mean() * CW + CW / 2), float(ys.mean() * CD + CD / 2)],
                  'walk_dist': 0, 'spawns': []})


def north_wall_row(col, y0, y1):
    for yy in range(y0, y1 + 1):
        if walk[yy, col] and not walk[yy - 1, col] and cls[yy - 1, col] != WAT:
            return yy
    return -1


# lights per the blueprint: (room, kind, where) - brazier = pedestal lantern standing on the floor, lantern = wall lantern
LIGHT_PLAN = {
    1: [('lantern', 0.25), ('lantern', 0.75), ('brazier_at', (70, 44)), ('brazier_at', (86, 44))],
    2: [('brazier_at', (42, 61)), ('brazier_at', (50, 61)), ('brazier_at', (74, 61)), ('brazier_at', (82, 61))],
    3: [('lantern', 0.2), ('lantern', 0.8)],
    4: [('brazier', 0.5)],
    5: [('brazier', 0.3), ('brazier', 0.7), ('lantern', 0.5)],
    6: [('lantern', 0.5)],
    7: [('brazier', 0.65)],
    8: [],
    9: [('lantern', 0.5)],
    10: [('lantern', 0.5)],
    11: [('brazier', 0.5)],
    12: [('brazier', 0.5)],
    13: [('lantern', 0.5)],
}
lights = []
for room in rooms:
    x0, y0, x1, y1 = room['bbox']
    for kind, where in LIGHT_PLAN[room['id']]:
        if kind == 'brazier_at':
            cx_, cy_ = where
            lights.append({'kind': 'brazier', 'pos': [float(cx_ * CW + CW / 2), float(cy_ * CD + CD - 24)], 'room': room['id']})
            continue
        col = int(round(x0 + (x1 - x0) * where))
        yy = north_wall_row(col, y0, y1)
        if yy < 0:
            continue
        if kind == 'lantern':
            lights.append({'kind': 'lantern', 'pos': [float(col * CW + CW / 2), float(yy * CD)], 'room': room['id']})
        else:
            lights.append({'kind': 'brazier', 'pos': [float(col * CW + CW / 2), float(yy * CD + 30)], 'room': room['id']})

# street grates: a big cluster over the Grate Garden, one over the North Grate Shaft, thin cracks in the Collapsed Run
SKY = [(1, 74, 35), (1, 82, 35), (1, 78, 40), (9, 78, 12), (9, 75, 10), (8, 137, 62), (8, 143, 67)]
skylights = [{'pos': [float(x * CW + CW / 2), float(y * CD + CD / 2)], 'room': r} for (r, x, y) in SKY]

# water flow: west to east everywhere; foam where the pipe pours in and where it leaves
fx = chan.astype(float)
fy = np.zeros((H, W))
foam = np.zeros((H, W))
for (y, x) in np.argwhere(chan):
    if not chan[y, x - 1] or not chan[y, x + 1]:
        foam[y, x] = 0.55
shade = np.zeros((H, W))
shade[cls == BR] = 0.85
os.makedirs(OUT_ART, exist_ok=True)
flow_img = np.stack([(fx * 0.5 + 0.5) * 255, (fy * 0.5 + 0.5) * 255, foam * 255, shade * 255], -1).astype(np.uint8)
Image.fromarray(flow_img, 'RGBA').save(f'{OUT_ART}/flow.png')

voidm = ~walk & ~chan
near_chan = ndimage.binary_dilation(chan, iterations=1) & ~chan
void_n = ndimage.convolve(voidm.astype(int), np.ones((3, 3)), mode='constant', cval=1)
grime = ndimage.gaussian_filter(near_chan.astype(float), 0.8) * 1.6
moss = ndimage.gaussian_filter((walk & (void_n >= 5)).astype(float), 1.0) * 1.4
north_foot = walk & np.roll(voidm, 1, axis=0)
silt = ndimage.gaussian_filter(north_foot.astype(float), 0.7) * 1.2
zone = np.clip(np.stack([grime, moss, silt], -1), 0, 1)
Image.fromarray((zone * 255).astype(np.uint8), 'RGB').save(f'{OUT_ART}/zone.png')
grid_img = np.stack([cls * 50, np.zeros_like(cls), np.zeros_like(cls), np.full_like(cls, 255)], -1).astype(np.uint8)
Image.fromarray(grid_img, 'RGBA').save(f'{OUT_ART}/grid.png')

out = {
    '_note': '77.131 B1F Brick Sewer Junction blockout (environment only), generated by tools/map/build_b1f_blockout.py. Cells are 32 x 26.5 native px.',
    'cell': [CW, CD], 'cols': W, 'rows': H,
    'grid': [''.join('.fw.b'[v] for v in row) for row in cls],
    'start': [float(start[0] * CW + CW / 2), float(start[1] * CD + CD / 2)],
    'hub_room': 1, 'tier_bounds_cells': [0, 0, 0, 0],
    'rooms': rooms, 'gates': [], 'bridges': bridges, 'lights': lights, 'skylights': skylights,
}
json.dump(out, open('data/map/b1f_blockout.json', 'w'), indent=1)

# overview: floor grey, water blue, bridges brown, room numbers
ov = np.zeros((H, W, 3), np.uint8)
ov[walk] = (70, 70, 76)
ov[cls == WAT] = (40, 120, 140)
ov[cls == BR] = (130, 110, 90)
S = 6
o = Image.fromarray(ov).resize((W * S, H * S), Image.NEAREST)
d = ImageDraw.Draw(o)
for room in rooms:
    d.text((room['center'][0] / CW * S - 4, room['center'][1] / CD * S - 5), str(room['id']), fill=(255, 230, 120))
for L in lights:
    d.ellipse([L['pos'][0] / CW * S - 3, L['pos'][1] / CD * S - 3, L['pos'][0] / CW * S + 3, L['pos'][1] / CD * S + 3], fill=(255, 170, 60))
for sk in skylights:
    d.rectangle([sk['pos'][0] / CW * S - 4, sk['pos'][1] / CD * S - 4, sk['pos'][0] / CW * S + 4, sk['pos'][1] / CD * S + 4], outline=(255, 255, 200))
o.save(f'{OUT_ART}/overview.png')
print('grid', W, 'x', H, 'rooms', len(rooms), 'bridges', len(bridges), 'lights', len(lights), 'skylights', len(skylights),
      'world', W * CW, 'x', H * CD)
