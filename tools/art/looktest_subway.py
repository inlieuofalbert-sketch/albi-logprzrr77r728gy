"""Look test (77.72 proposal): procedural stand-in art for a top-down, 3/4-view subway junction at the game's
native pixel size (1 art px = 4 screen px at 1080p). Programmer art only: it exists to judge camera angle, depth and
lighting, and gets replaced by real tiles if the direction is approved.

    python3 tools/art/looktest_subway.py art/looktest_v1

Writes: floor.png (the whole map floor), wall.png (back wall strip), props/*.png (front-face + top-face sprites),
creep.png (Albi's conquered root mat), shaft.png (light-shaft gradient), soft.png (soft radial blob for contact
shadows / lights), layout.json (prop positions, map size).
"""
import json, math, os, random, sys
import numpy as np
from PIL import Image

W, H = 720, 405          # map size in native px (1.5 screens each way)
WALL = 78                # back wall height (face-on)
TRACK_Y = 300            # top of the track trench
TRACK_H = 46
rng = random.Random(7)

# palette: deep teal wet stone, aged bronze, golden roots (Albi Palette C family)
C = {
    "ink": (12, 16, 20), "stone0": (24, 36, 42), "stone1": (32, 49, 56), "stone2": (41, 62, 68), "stone3": (54, 79, 83),
    "grout": (17, 26, 31), "tileW0": (88, 104, 100), "tileW1": (112, 128, 118), "tileW2": (138, 150, 134),
    "tileGap": (46, 58, 58), "bronze0": (70, 46, 26), "bronze1": (110, 74, 38), "bronze2": (156, 108, 52),
    "bronze3": (198, 150, 78), "rust": (122, 58, 34), "rail0": (60, 62, 66), "rail1": (120, 124, 126),
    "rail2": (178, 182, 180), "sleeper0": (46, 32, 24), "sleeper1": (70, 50, 36), "yellow0": (150, 120, 30),
    "yellow1": (214, 176, 52), "water0": (16, 44, 52), "water1": (30, 74, 82), "water2": (70, 130, 132),
    "root0": (88, 70, 22), "root1": (150, 122, 30), "root2": (214, 182, 52), "moss0": (36, 72, 40),
    "moss1": (64, 108, 52), "moss2": (110, 150, 70),
}


def img(w, h):
    return np.zeros((h, w, 4), dtype=np.uint8)


def put(a, x, y, c, al=255):
    if 0 <= x < a.shape[1] and 0 <= y < a.shape[0]:
        a[y, x] = (*c, al)


def rect(a, x0, y0, w, h, c, al=255):
    a[max(0, y0):max(0, y0 + h), max(0, x0):max(0, x0 + w)] = (*c, al)


def save(a, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray(a, "RGBA").save(path)


def floor(out):
    a = img(W, H)
    # stone slabs, 16 x 12 with a staggered running bond, a little lighter toward the camera (depth)
    slab = {}
    for y in range(WALL, H):
        for x in range(W):
            row = (y - WALL) // 12
            off = 8 if row % 2 else 0
            key = ((x + off) // 16, row)
            if key not in slab:  # one tone per slab, a few slabs cracked or mossy
                k = rng.random()
                slab[key] = C["stone1"] if k < 0.5 else (C["stone2"] if k < 0.85 else C["stone0"])
            gx = (x + off) % 16 == 0
            gy = (y - WALL) % 12 == 0
            base = slab[key]
            if gx or gy:
                base = C["grout"]
            elif (x + off) % 16 == 1 or (y - WALL) % 12 == 1:
                base = C["stone3"] if base != C["stone0"] else C["stone1"]   # lit top-left bevel
            elif (x + off) % 16 == 15 or (y - WALL) % 12 == 11:
                base = C["stone0"] if base != C["stone0"] else C["grout"]    # shaded bottom-right bevel
            elif rng.random() < 0.05:
                base = C["stone0"] if rng.random() < 0.6 else C["stone3"]
            put(a, x, y, base)
    # track trench across the bottom: platform edge (yellow safety line), drop, sleepers, rails
    rect(a, 0, TRACK_Y - 6, W, 2, C["yellow1"])
    for x in range(0, W, 4):
        put(a, x, TRACK_Y - 5, C["yellow0"])
    rect(a, 0, TRACK_Y - 4, W, 4, C["stone3"])            # platform lip top face
    rect(a, 0, TRACK_Y, W, 7, C["stone0"])                # platform front face (vertical, darker)
    for x in range(0, W, 9):
        rect(a, x, TRACK_Y + 1, 1, 6, C["grout"])
    rect(a, 0, TRACK_Y + 7, W, TRACK_H - 7, C["ink"])     # trench floor
    for x in range(-4, W, 14):
        rect(a, x, TRACK_Y + 13, 10, 26, C["sleeper0"])
        rect(a, x, TRACK_Y + 13, 10, 2, C["sleeper1"])
    for ry in (TRACK_Y + 17, TRACK_Y + 33):
        rect(a, 0, ry, W, 3, C["rail0"])
        rect(a, 0, ry, W, 1, C["rail2"])
        rect(a, 0, ry + 1, W, 1, C["rail1"])
    # near platform below the trench (camera side)
    for y in range(TRACK_Y + TRACK_H, H):
        for x in range(W):
            g = (x % 16 == 0) or ((y - TRACK_Y - TRACK_H) % 12 == 0)
            put(a, x, y, C["grout"] if g else (C["stone1"] if (x // 16 + y // 12) % 3 else C["stone0"]))
    rect(a, 0, TRACK_Y + TRACK_H, W, 2, C["yellow1"])
    # puddles (reflective later via light), a few cracks
    for (px, py, rx, ry) in [(520, 182, 22, 7), (612, 246, 16, 5), (170, 252, 14, 4), (330, 130, 12, 4)]:
        for y in range(py - ry, py + ry + 1):
            for x in range(px - rx, px + rx + 1):
                d = ((x - px) / rx) ** 2 + ((y - py) / ry) ** 2
                if d < 1:
                    put(a, x, y, C["water2"] if d < 0.15 and (x + y) % 5 == 0 else (C["water1"] if d < 0.55 else C["water0"]))
    for _ in range(30):
        x, y = rng.randrange(W), rng.randrange(WALL + 4, TRACK_Y - 10)
        for _ in range(rng.randrange(3, 9)):
            put(a, x, y, C["grout"])
            x += rng.choice((-1, 0, 1)); y += rng.choice((0, 1))
    save(a, out + "/floor.png")


def wall(out):
    a = img(W, WALL)
    # classic subway wall tiles (8 x 4 glazed) above a bronze dado, a top cornice in shadow
    for y in range(WALL):
        for x in range(W):
            if y < 10:
                put(a, x, y, C["ink"] if y < 6 else C["stone0"])
                continue
            if y >= WALL - 14:
                c = C["bronze1"] if (y - (WALL - 14)) > 1 else C["bronze3"]
                if (y - (WALL - 14)) > 10:
                    c = C["bronze0"]
                put(a, x, y, c)
                continue
            row = (y - 10) // 5
            off = 4 if row % 2 else 0
            if (y - 10) % 5 == 0 or (x + off) % 9 == 0:
                put(a, x, y, C["tileGap"])
            else:
                grime = (y - 10) / (WALL - 24)
                c = C["tileW1"] if rng.random() > 0.25 + grime * 0.4 else C["tileW0"]
                if (y - 10) % 5 == 1 and rng.random() < 0.5:
                    c = C["tileW2"]
                put(a, x, y, c)
    # grime streaks and two big pipe runs
    for _ in range(40):
        x = rng.randrange(W)
        for y in range(10, rng.randrange(20, WALL - 14)):
            if rng.random() < 0.8:
                put(a, x, y, C["tileW0"] if rng.random() < 0.6 else C["tileGap"])
    for py in (16, 24):
        rect(a, 0, py, W, 5, C["bronze1"])
        rect(a, 0, py, W, 1, C["bronze3"])
        rect(a, 0, py + 4, W, 1, C["bronze0"])
        for x in range(30, W, 96):
            rect(a, x, py - 1, 4, 7, C["bronze2"])
            rect(a, x, py - 1, 4, 1, C["bronze3"])
    # station name plate and an open drain arch (where vermin come from)
    rect(a, 300, 36, 90, 16, C["ink"]); rect(a, 302, 38, 86, 12, (40, 80, 120)); rect(a, 302, 38, 86, 1, (90, 140, 180))
    for (x0, x1) in [(60, 104), (590, 634)]:
        for y in range(34, WALL):
            for x in range(x0, x1):
                cx = (x0 + x1) / 2
                if (x - cx) ** 2 / ((x1 - x0) / 2) ** 2 + max(0, 50 - y) ** 2 / 16 ** 2 < 1 or y > 50:
                    put(a, x, y, C["ink"])
        for x in range(x0 + 4, x1 - 3, 5):
            rect(a, x, 46, 1, WALL - 46, C["rail0"])
    save(a, out + "/wall.png")


def box(w, h, top, face, edge, dark, out, name, detail=None):
    """A prop with a visible top face (h_top px) and front face: the main 3/4 depth cue."""
    a = img(w, h)
    t = max(3, h // 4)
    rect(a, 0, 0, w, t, top)
    rect(a, 0, 0, w, 1, edge)
    rect(a, 0, t, w, h - t, face)
    rect(a, 0, t, w, 1, dark)
    rect(a, 0, 0, 1, h, dark); rect(a, w - 1, 0, 1, h, dark); rect(a, 0, h - 1, w, 1, C["ink"])
    if detail:
        detail(a, t)
    save(a, out + "/props/" + name + ".png")


def props(out):
    def crate_d(a, t):
        for x in range(2, a.shape[1] - 2, 5):
            rect(a, x, t + 2, 1, a.shape[0] - t - 4, C["bronze0"])
        rect(a, 1, t + (a.shape[0] - t) // 2, a.shape[1] - 2, 1, C["bronze0"])
    box(18, 20, C["bronze2"], C["bronze1"], C["bronze3"], C["bronze0"], out, "crate", crate_d)

    def col_d(a, t):
        for y in range(t + 3, a.shape[0] - 2, 6):
            rect(a, 2, y, a.shape[1] - 4, 1, C["rail0"])
        rect(a, 2, t + 1, 1, a.shape[0] - t - 2, C["rail2"])
    box(10, 64, C["rail1"], C["rail0"], C["rail2"], C["ink"], out, "column", col_d)

    def barrel_d(a, t):
        rect(a, 1, t + 4, a.shape[1] - 2, 1, C["rust"]); rect(a, 1, a.shape[0] - 5, a.shape[1] - 2, 1, C["rust"])
        rect(a, 3, t + 1, 2, a.shape[0] - t - 3, C["moss2"])
    box(12, 16, C["moss1"], C["moss0"], C["moss2"], C["ink"], out, "barrel", barrel_d)

    # brazier / work lamp: post + warm cage (the cage is the light source)
    a = img(9, 30)
    rect(a, 4, 8, 2, 22, C["rail0"]); rect(a, 4, 8, 1, 22, C["rail1"])
    rect(a, 1, 0, 7, 9, C["bronze0"]); rect(a, 2, 1, 5, 7, (255, 214, 120)); rect(a, 3, 2, 3, 4, (255, 246, 210))
    rect(a, 1, 29, 7, 1, C["ink"])
    save(a, out + "/props/lamp.png")

    # sign post with a rotated arrow (just a readable silhouette)
    a = img(22, 28)
    rect(a, 10, 10, 2, 18, C["rail0"])
    rect(a, 0, 0, 22, 11, C["ink"]); rect(a, 1, 1, 20, 9, (40, 80, 120)); rect(a, 4, 4, 12, 2, C["tileW2"]); rect(a, 14, 3, 3, 4, C["tileW2"])
    save(a, out + "/props/sign.png")

    # foreground silhouette: a near railing piece, drawn dark (it sits in front and gets blurred)
    a = img(W, 30)
    for x in range(0, W, 40):
        rect(a, x, 0, 6, 30, C["ink"])
    rect(a, 0, 4, W, 4, C["ink"]); rect(a, 0, 16, W, 3, C["ink"])
    save(a, out + "/props/fg_rail.png")


def creep(out):
    """Albi's conquered ground: a gold-green root mat with tendrils, alpha-masked, centred on Albi."""
    w, h = 220, 120
    a = img(w, h)
    cx, cy = w // 2, h // 2
    field = np.zeros((h, w))
    for _ in range(26):
        ang = rng.random() * math.tau
        x, y = float(cx), float(cy)
        ln = rng.randrange(30, 105)
        for s in range(ln):
            ang += rng.uniform(-0.35, 0.35)
            x += math.cos(ang) * 1.0
            y += math.sin(ang) * 0.55
            ix, iy = int(x), int(y)
            if 0 <= ix < w and 0 <= iy < h:
                field[iy, ix] = max(field[iy, ix], 1.0 - s / ln * 0.6)
    for y in range(h):
        for x in range(w):
            d = ((x - cx) / (w / 2)) ** 2 + ((y - cy) / (h / 2)) ** 2
            mat = d < 0.33 + 0.05 * math.sin(x * 0.4) * math.cos(y * 0.5)
            v = field[y, x]
            if mat and rng.random() < 0.96:
                k = (math.sin(x * 0.9) + math.cos(y * 1.3) + rng.random() * 0.8)
                put(a, x, y, C["moss1"] if k > 0.4 else (C["moss0"] if k > -0.9 else C["moss2"]))
            if v > 0:
                put(a, x, y, C["root2"] if v > 0.85 else (C["root1"] if v > 0.6 else C["root0"]))
    save(a, out + "/creep.png")


def gradients(out):
    # soft radial blob (white with alpha falloff) for contact shadows and light textures
    n = 64
    a = img(n, n)
    for y in range(n):
        for x in range(n):
            d = math.hypot(x - n / 2 + 0.5, y - n / 2 + 0.5) / (n / 2)
            al = max(0.0, 1.0 - d) ** 1.6
            a[y, x] = (255, 255, 255, int(al * 255))
    save(a, out + "/soft.png")
    # light shaft: a vertical trapezoid gradient
    w, h = 64, 160
    a = img(w, h)
    for y in range(h):
        half = 10 + y * 0.12
        for x in range(w):
            dx = abs(x - w / 2) / half
            if dx < 1:
                al = (1 - dx) ** 1.5 * (0.9 - 0.75 * y / h)
                a[y, x] = (200, 230, 255, int(max(0, al) * 255))
    save(a, out + "/shaft.png")


def layout(out):
    L = {
        "map": [W, H], "wall_h": WALL, "track_y": TRACK_Y,
        "albi": [250, 196],
        "grate": [250, 8],
        "columns": [[120, 226], [380, 226], [540, 226], [120, 128], [380, 128], [540, 128], [680, 180]],
        "crates": [[420, 170], [436, 176], [610, 150], [70, 270]],
        "barrels": [[452, 186], [640, 260], [86, 150]],
        "lamps": [[176, 160], [330, 250], [600, 200]],
        "signs": [[460, 112]],
        "sprouts": [[214, 214], [292, 222], [246, 242]],
        "rats": [[[520, 140], [660, 140], [660, 240], [520, 240]], [[600, 270], [470, 210], [600, 170]]],
        "roaches": [[[440, 240], [560, 280], [690, 250]], [[150, 280], [60, 250], [40, 200]]],
    }
    json.dump(L, open(out + "/layout.json", "w"), indent=1)


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "art/looktest_v1"
    floor(out); wall(out); props(out); creep(out); gradients(out); layout(out)
    print("written to", out)
