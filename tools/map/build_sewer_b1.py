"""77.73 proposal: build the full B1 sewer map from Will's locked layout (docs/reference/map/sewer_city_map_locked_v1.png).

Trace: every 8x8 block of the map image becomes one cell (32 native px wide, 26.5 deep at the 50 deg camera):
  void (black), floor (grey rooms + corridors), main line (teal), gate (cream bars on the main lines).
Main lines become canals with towpaths: the middle of each teal line is the water channel, its outer cells are
walkable towpaths. Rooms are the wide parts of the floor; corridors the narrow parts.
Difficulty: walking distance from the centre hub (BFS over walkable cells) -> tier 1..5 per room, harder further out
(Will, 2026-12-07). Tier numbers live in data/map/sewer_tiers.json.

Outputs:
  data/map/sewer_b1_map.json   grid, rooms (tier, spawns), hub/start, gates, bridges, lights, props
  art/map_b1/grid.png          per cell: R class (0 void 1 floor 2 channel 3 gate 4 bridge)*50, G tier*40
  art/map_b1/flow.png          per cell: RG water flow dir, B foam, A shade (bridges / gates)
  art/map_b1/zone.png          per cell: R grime, G moss, B silt (ground mixing)
  art/map_b1/overview.png      tier-coloured overview for review
"""
from PIL import Image, ImageDraw
import numpy as np, json, os, random
from collections import deque
from scipy import ndimage

SRC = 'docs/reference/map/sewer_city_map_locked_v1.png'
BLOCK = 8
CW, CD = 32, 26.5
OUT_ART = 'art/map_b1'
os.makedirs(OUT_ART, exist_ok=True)
os.makedirs('data/map', exist_ok=True)
tiers_cfg = json.load(open('data/map/sewer_tiers.json'))
rnd = random.Random(7)

im = np.asarray(Image.open(SRC).convert('RGB')).astype(int)
H, W = im.shape[0] // BLOCK, im.shape[1] // BLOCK
r, g, b = im[..., 0], im[..., 1], im[..., 2]
teal = (g > r + 50) & (g > 90)
cream = (r > 195) & (b < 224) & (r - b > 8) & ~teal
grey = (r >= 38) & (r <= 150) & (np.abs(r - g) < 18) & (np.abs(g - b) < 18)


def frac(mask):
    m = mask[:H * BLOCK, :W * BLOCK].reshape(H, BLOCK, W, BLOCK)
    return m.mean(axis=(1, 3))


f_teal, f_cream, f_grey = frac(teal), frac(cream), frac(grey)
line = (f_teal + f_cream) > 0.35
gate = f_cream > 0.2
floor = (f_grey > 0.40) | line
floor = ndimage.binary_closing(floor, iterations=1) | line
floor = ndimage.binary_opening(floor, structure=np.ones((2, 2)))      # drop specks
# keep the main connected walkable body only
lab, n = ndimage.label(floor)
sizes = ndimage.sum(floor, lab, range(1, n + 1))
floor = lab == (1 + int(np.argmax(sizes)))
line &= floor
gate &= line
# channel = the middle of each teal line (towpaths stay walkable on both sides)
channel = ndimage.binary_erosion(line, structure=np.array([[0, 1, 0], [1, 1, 1], [0, 1, 0]]), iterations=1)
channel = ndimage.binary_opening(channel, structure=np.ones((2, 2)))
gate_marks = gate.copy()                 # the cream bars (gate sprites go here)
gate = gate & channel                    # only the water under the bars is a gate cell; the rest of the bar is towpath
channel &= ~gate

# rooms = wide floor; corridors = the rest
wide = ndimage.binary_opening(floor & ~line, structure=np.ones((5, 5)))
rlab, rn = ndimage.label(wide)
cls = np.zeros((H, W), np.uint8)
cls[floor] = 1
cls[channel] = 2
cls[gate] = 3

# hub = room under the image centre
cy, cx = H // 2, W // 2
hub_id = rlab[cy, cx]
if hub_id == 0:
    d = ndimage.distance_transform_edt(rlab == 0, return_indices=True)[1]
    hub_id = rlab[d[0][cy, cx], d[1][cy, cx]]
hy, hx = np.argwhere(rlab == hub_id).mean(axis=0)
start = (int(round(hx)), int(round(hy)))

# bridges: every ~14 cells along each channel run, and wherever a corridor touches the line on both sides
walk = (cls == 1) | (cls == 3)
bridges = []
chan_lab, cn = ndimage.label(channel)
for k in range(1, cn + 1):
    cells = np.argwhere(chan_lab == k)
    if len(cells) < 6:
        continue
    horiz = np.ptp(cells[:, 1]) >= np.ptp(cells[:, 0])
    cells = cells[np.argsort(cells[:, 1] if horiz else cells[:, 0])]
    for i, (yy, xx) in enumerate(cells):
        if i % 28 == 14:
            bridges.append((int(yy), int(xx), 'ns' if horiz else 'ew'))
for (yy, xx, o) in bridges:
    if o == 'ns':
        for dy in (-1, 0, 1):
            if 0 <= yy + dy < H and cls[yy + dy, xx] == 2:
                cls[yy + dy, xx] = 4
    else:
        for dx in (-1, 0, 1):
            if 0 <= xx + dx < W and cls[yy, xx + dx] == 2:
                cls[yy, xx + dx] = 4
walk = (cls == 1) | (cls == 3) | (cls == 4)

# BFS walking distance from the hub centre -> tiers
dist = np.full((H, W), -1, int)
q = deque([(start[1], start[0])])
dist[start[1], start[0]] = 0
while q:
    y, x = q.popleft()
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        ny, nx = y + dy, x + dx
        if 0 <= ny < H and 0 <= nx < W and walk[ny, nx] and dist[ny, nx] < 0:
            dist[ny, nx] = dist[y, x] + 1
            q.append((ny, nx))
reach = dist[dist >= 0]
bounds = np.quantile(reach, [0.15, 0.38, 0.60, 0.80])


def tier_of(dv):
    return 1 + int(np.searchsorted(bounds, dv))


rooms = []
tier_grid = np.zeros((H, W), np.uint8)
for k in range(1, rn + 1):
    cells = np.argwhere(rlab == k)
    if len(cells) < 12:
        continue
    ys, xs = cells[:, 0], cells[:, 1]
    dv = dist[ys, xs]
    dv = dv[dv >= 0]
    if len(dv) == 0:
        continue
    t = 0 if k == hub_id else tier_of(float(np.median(dv)))
    tier_grid[rlab == k] = t
    rooms.append({'id': int(k), 'hub': bool(k == hub_id), 'tier': t, 'cells': int(len(cells)),
                  'bbox': [int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())],
                  'center': [float(xs.mean() * CW + CW / 2), float(ys.mean() * CD + CD / 2)],
                  'walk_dist': int(np.median(dv))})
# corridors / towpaths take the tier of their distance too (used for ambience + strays)
for (y, x) in np.argwhere(walk & (tier_grid == 0)):
    if rlab[y, x] != hub_id and dist[y, x] >= 0:
        tier_grid[y, x] = tier_of(dist[y, x])

# spawns: count and mix from the tier table; edges of each room, centre left open
for room in rooms:
    if room['hub']:
        room['spawns'] = []
        continue
    tc = tiers_cfg['tiers'][str(room['tier'])]
    cells = np.argwhere((rlab == room['id']) & walk)
    n_sp = min(len(cells) // 10 + 1, rnd.randint(tc['count'][0], tc['count'][1]))
    sp = []
    for _ in range(n_sp):
        yy, xx = cells[rnd.randrange(len(cells))]
        kind = rnd.choices(list(tc['kinds'].keys()), weights=list(tc['kinds'].values()))[0]
        sp.append({'kind': kind, 'pos': [float(xx * CW + rnd.uniform(6, CW - 6)), float(yy * CD + rnd.uniform(8, CD - 2))]})
    room['spawns'] = sp

# water flow: every channel drains toward the hub, except the south line which carries it away south
chan = (cls == 2) | (cls == 4) | (cls == 3)
clab, ccount = ndimage.label(chan)
hub_mask = ndimage.binary_dilation(rlab == hub_id, iterations=3)
fdist = np.full((H, W), -1, int)
for k in range(1, ccount + 1):
    comp = clab == k
    cells = np.argwhere(comp)
    south = cells[:, 0].mean() > hy + 4 and abs(cells[:, 1].mean() - hx) < 20
    if south:   # source at the hub end, flows outward
        src = comp & hub_mask
        seeds = np.argwhere(src) if src.any() else cells[[np.argmin(cells[:, 0])]]
        far = None
    else:       # sink at the hub end (or nearest cell to the hub)
        src = comp & hub_mask
        if not src.any():
            dd = (cells[:, 0] - hy) ** 2 + (cells[:, 1] - hx) ** 2
            src = np.zeros_like(comp); src[tuple(cells[np.argmin(dd)])] = True
        seeds = np.argwhere(src)
    q = deque()
    for (y, x) in seeds:
        fdist[y, x] = 0; q.append((y, x))
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < H and 0 <= nx < W and comp[ny, nx] and fdist[ny, nx] < 0:
                fdist[ny, nx] = fdist[y, x] + 1; q.append((ny, nx))
    if south:
        fdist[comp] = fdist[comp].max() - fdist[comp]   # invert: flows away from the hub
fx = np.zeros((H, W)); fy = np.zeros((H, W))
for (y, x) in np.argwhere(chan):
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        ny, nx = y + dy, x + dx
        if 0 <= ny < H and 0 <= nx < W and chan[ny, nx] and fdist[ny, nx] >= 0 and fdist[ny, nx] < fdist[y, x]:
            fx[y, x] += dx; fy[y, x] += dy
fx = ndimage.gaussian_filter(fx, 0.8) * chan
fy = ndimage.gaussian_filter(fy, 0.8) * chan
mag = np.hypot(fx, fy) + 1e-6
fx, fy = fx / mag * chan, fy / mag * chan
nbrs = ndimage.convolve(chan.astype(int), np.array([[0, 1, 0], [1, 0, 1], [0, 1, 0]]), mode='constant')
foam = np.zeros((H, W))
foam[(cls == 3)] = 0.5                       # water striking the gate bars
# junctions churn: cells where the channel runs at least 3 cells both across and along (T / cross), not 2-wide runs
def run_len(mask, axis):
    out = np.zeros(mask.shape, int)
    lab_r, _ = ndimage.label(mask, structure=np.array([[0, 0, 0], [1, 1, 1], [0, 0, 0]]) if axis == 1 else np.array([[0, 1, 0], [0, 1, 0], [0, 1, 0]]))
    sizes_r = ndimage.sum(mask, lab_r, range(lab_r.max() + 1))
    out[mask] = np.asarray(sizes_r)[lab_r[mask]]
    return out
junction = chan & (run_len(chan, 0) >= 3) & (run_len(chan, 1) >= 3)
junction = ndimage.binary_dilation(junction, iterations=1) & chan
foam[junction] = np.maximum(foam[junction], 0.45)
# outfalls: the ends of each run (where the flow starts or arrives)
for k in range(1, ccount + 1):
    comp = (clab == k) & (fdist >= 0)
    if comp.any():
        mx = fdist[comp].max()
        ends = comp & ((fdist <= 1) | (fdist >= mx - 1))
        foam[ends] = np.maximum(foam[ends], 0.55)
shade = np.zeros((H, W))
shade[cls == 4] = 0.85
shade[cls == 3] = 0.45
flow_img = np.stack([(fx * 0.5 + 0.5) * 255, (fy * 0.5 + 0.5) * 255, foam * 255, shade * 255], -1).astype(np.uint8)
Image.fromarray(flow_img, 'RGBA').save(f'{OUT_ART}/flow.png')

# ground zones: grime hugs canals, moss in damp corners / dead ends, silt along north wall feet
voidm = ~walk & (cls != 2)
near_chan = ndimage.binary_dilation(chan, iterations=1) & ~chan
void_n = ndimage.convolve(voidm.astype(int), np.ones((3, 3)), mode='constant', cval=1)
grime = ndimage.gaussian_filter(near_chan.astype(float), 0.8) * 1.6
moss = ndimage.gaussian_filter((walk & (void_n >= 5)).astype(float), 1.0) * 1.4
north_foot = walk & np.roll(voidm, 1, axis=0)
silt = ndimage.gaussian_filter(north_foot.astype(float), 0.7) * 1.2
zone = np.clip(np.stack([grime, moss, silt], -1), 0, 1)
Image.fromarray((zone * 255).astype(np.uint8), 'RGB').save(f'{OUT_ART}/zone.png')

grid_img = np.stack([cls * 50, tier_grid * 40, np.zeros_like(cls), np.full_like(cls, 255)], -1).astype(np.uint8)
Image.fromarray(grid_img, 'RGBA').save(f'{OUT_ART}/grid.png')

# gates: one per cream run, oriented across its line
gates = []
glab, gn = ndimage.label(gate_marks)
for k in range(1, gn + 1):
    cells = np.argwhere(glab == k)
    ys, xs = cells[:, 0], cells[:, 1]
    lw = line[max(0, ys.min() - 2):ys.max() + 3, max(0, xs.min() - 2):xs.max() + 3]
    across_ns = np.ptp(ys) >= np.ptp(xs)       # gate bar runs north-south -> it spans an east-west line
    gates.append({'cell': [int(xs.mean()), int(ys.mean())], 'orient': 'ns' if across_ns else 'ew',
                  'pos': [float(xs.mean() * CW + CW / 2), float((ys.max() + 1) * CD)], 'tier': int(tier_grid[int(ys.mean()), int(xs.mean())])})

# lights: a brazier near the north wall of every room, lanterns along the main lines' north walls
lights = []
for room in rooms:
    x0, y0, x1, y1 = room['bbox']
    cxr = (x0 + x1) // 2
    for yy in range(y0, y1 + 1):
        if walk[yy, cxr] and (yy == 0 or not walk[yy - 1, cxr]):
            lights.append({'kind': 'brazier', 'pos': [float(cxr * CW + CW / 2), float(yy * CD + 30)], 'room': room['id']})
            break
lantern_cells = np.argwhere(line & np.roll(voidm, 1, axis=0) & ~chan)
lantern_cells = lantern_cells[np.lexsort((lantern_cells[:, 1], lantern_cells[:, 0]))]
last = {}
for (yy, xx) in lantern_cells:
    key = yy
    if key in last and xx - last[key] < 12:
        continue
    last[key] = xx
    lights.append({'kind': 'lantern', 'pos': [float(xx * CW + CW / 2), float(yy * CD)]})

# skylights: street grates in the ceiling (Will 2026-12-07: daylight by day, moonlight at night). One or two per room
# on open floor off-centre, and one every ~22 cells along the main-line towpaths.
skylights = []
for room in rooms:
    cells = np.argwhere((rlab == room['id']) & walk)
    n_sk = 1 if room['cells'] < 120 else 2
    for i in range(n_sk):
        yy, xx = cells[rnd.randrange(len(cells))]
        skylights.append({'pos': [float(xx * CW + CW / 2), float(yy * CD + CD / 2)], 'room': room['id']})
tow = np.argwhere(line & walk & ~chan)
tow = tow[np.lexsort((tow[:, 0], tow[:, 1]))]
lastx = -999
for (yy, xx) in tow:
    if xx - lastx >= 22:
        skylights.append({'pos': [float(xx * CW + CW / 2), float(yy * CD + CD / 2)], 'room': 0})
        lastx = xx
out = {
    '_note': '77.73 proposal: generated by tools/map/build_sewer_b1.py from the locked map. Cells are 32 x 26.5 native px.',
    'cell': [CW, CD], 'cols': int(W), 'rows': int(H),
    'grid': [''.join('.fwgb'[v] for v in row) for row in cls],
    'start': [float(start[0] * CW + CW / 2), float(start[1] * CD + CD / 2)],
    'hub_room': int(hub_id), 'tier_bounds_cells': [float(v) for v in bounds],
    'rooms': rooms, 'gates': gates,
    'bridges': [{'cell': [x, y], 'orient': o, 'pos': [float(x * CW), float(y * CD)]} for (y, x, o) in bridges],
    'lights': lights,
    'skylights': skylights,
}
json.dump(out, open('data/map/sewer_b1_map.json', 'w'), indent=1)

# overview for review: tiers coloured, water blue, gates cream, start marked
pal = {0: (60, 60, 64), 1: (70, 110, 70), 2: (120, 130, 60), 3: (150, 110, 50), 4: (160, 70, 50), 5: (150, 40, 60)}
ov = np.zeros((H, W, 3), np.uint8)
for (y, x) in np.argwhere(walk):
    ov[y, x] = pal[int(tier_grid[y, x])] if rlab[y, x] else tuple(int(c * 0.7) for c in pal[int(tier_grid[y, x])])
ov[(cls == 2)] = (40, 120, 140)
ov[(cls == 4)] = (130, 110, 90)
ov[(cls == 3)] = (230, 225, 200)
o = Image.fromarray(ov).resize((W * 6, H * 6), Image.NEAREST)
d = ImageDraw.Draw(o)
d.ellipse([start[0] * 6 - 6, start[1] * 6 - 6, start[0] * 6 + 12, start[1] * 6 + 12], fill=(255, 220, 60))
for room in rooms:
    cxp, cyp = room['center'][0] / CW * 6, room['center'][1] / CD * 6
    d.text((cxp - 3, cyp - 5), 'H' if room['hub'] else str(room['tier']), fill=(255, 255, 255))
o.save(f'{OUT_ART}/overview.png')
print('grid', W, 'x', H, 'rooms', len(rooms), 'gates', len(gates), 'bridges', len(bridges), 'lights', len(lights),
      'spawns', sum(len(r_['spawns']) for r_ in rooms), 'world', W * CW, 'x', H * CD)
