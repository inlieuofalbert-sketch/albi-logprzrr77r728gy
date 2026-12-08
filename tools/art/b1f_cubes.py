"""77.72 proposal: B1F rebuilt as a cube-ish room (SNES Zelda / GBA Pokemon block language + soft modern light).
Programmer art at the native 480x270 grid; shown at exact 2x (960x540). Keeps the live B1F layout: walkable floor
(4..476, 92..256), Albi's contact point (240,166), the ceiling-grate pools (85,108)-(162,132) and
(323,209)-(403,236), the right-side puddle and the open east/west ends where vermin enter.

Block proportions at the locked 50 deg camera: a 16 px block shows a 12 px top face and a 10 px front face.
Crisp layer (nearest): blocks, grates, props.  Soft layer (linear, drawn at canvas resolution in the engine): broad
stone shading, ambient occlusion at wall / ledge bases, puddle sheen.

    python3 tools/art/b1f_cubes.py art/b1f_cubes_v1
"""
import json, math, os, random, sys
import numpy as np
from PIL import Image

W, H = 1440, 270          # three screens wide; Albi starts dead center (screen 2)
CX = W // 2               # Albi x; the original 480-wide layout is shifted by SH = CX - 240
SH = CX - 240
rng = random.Random(11)
P = {  # deep teal wet stone + aged bronze (Palette C family)
    "ink": (10, 15, 19), "out": (14, 22, 27),
    "top0": (44, 70, 74), "top1": (56, 86, 88), "top2": (72, 104, 102), "top3": (92, 124, 116),
    "face0": (20, 33, 39), "face1": (27, 43, 49), "face2": (34, 53, 58),
    "floor0": (27, 42, 48), "floor1": (31, 48, 54), "floor2": (36, 55, 60), "floor3": (43, 64, 68), "grout": (21, 33, 38),
    "brick0": (24, 40, 46), "brick1": (30, 50, 56), "brick2": (38, 61, 66), "mortar": (16, 26, 31),
    "br0": (64, 42, 24), "br1": (102, 68, 36), "br2": (146, 100, 50), "br3": (190, 142, 74),
    "iron0": (26, 30, 34), "iron1": (48, 54, 58), "iron2": (84, 92, 94),
    "wat0": (14, 38, 46), "wat1": (24, 60, 68), "wat2": (60, 112, 116), "wat3": (130, 176, 170),
    "ivy0": (30, 62, 36), "ivy1": (52, 96, 52), "ivy2": (92, 138, 70),
}


def new():
    return np.zeros((H, W, 4), np.uint8)


def px(a, x, y, c, al=255):
    if 0 <= x < W and 0 <= y < H:
        a[y, x] = (*c, al)


def fill(a, x, y, w, h, c, al=255):
    x0, y0, x1, y1 = max(0, x), max(0, y), min(W, x + w), min(H, y + h)
    if x1 > x0 and y1 > y0:
        a[y0:y1, x0:x1] = (*c, al)


def block(a, x, y, w, top, front, lit=True, seam=16):
    """One raised block run: top face `top` px deep from y, front face `front` px tall below it, outlined."""
    for yy in range(y, y + top):
        k = (yy - y) / max(1, top - 1)
        for xx in range(x, x + w):
            c = P["top3"] if (yy == y + 1 and lit) else (P["top2"] if k < 0.35 else (P["top1"] if k < 0.8 else P["top0"]))
            if (xx - x) % seam == 0 and xx != x:
                c = P["top0"]
            px(a, xx, yy, c)
    for yy in range(y + top, y + top + front):
        k = (yy - y - top) / max(1, front - 1)
        for xx in range(x, x + w):
            c = P["face2"] if k < 0.25 else (P["face1"] if k < 0.7 else P["face0"])
            if (xx - x) % seam == 0 and xx != x:
                c = P["face0"]
            px(a, xx, yy, c)
    # outline: dark rim on the top edge and the bottom of the front face, crisp corners
    fill(a, x, y, w, 1, P["out"])
    fill(a, x, y + top + front - 1, w, 1, P["ink"])
    fill(a, x, y, 1, top + front, P["out"])
    fill(a, x + w - 1, y, 1, top + front, P["out"])
    fill(a, x + 1, y + top, w - 2, 1, P["face2"])  # front-face lip catches a little light


def floor_layer():
    a = new()
    # large quiet slabs 32 x 24 in the combat area, a running bond; low contrast, broad tones
    for y in range(80, H):
        row = (y - 80) // 24
        off = 16 if row % 2 else 0
        for x in range(W):
            key = ((x + off) // 32, row)
            r = random.Random(hash(key) & 0xffff).random()
            c = P["floor1"] if r < 0.55 else (P["floor2"] if r < 0.85 else P["floor0"])
            gx, gy = (x + off) % 32 == 0, (y - 80) % 24 == 0
            if gx or gy:
                c = P["grout"]
            elif (y - 80) % 24 == 1 or (x + off) % 32 == 1:
                c = P["floor3"] if c != P["floor0"] else P["floor1"]
            px(a, x, y, c)
    # Albi's cracks around (240,166), kept from the live floor
    for ang in (0.3, 1.4, 2.6, 3.7, 4.9):
        x, y = float(CX), 168.0
        for s in range(22):
            ang += rng.uniform(-0.3, 0.3)
            x += math.cos(ang) * 1.2
            y += math.sin(ang) * 0.75
            px(a, int(x), int(y), P["grout"])
    # puddle (right of the back wall), sheen comes from the soft layer
    cx, cy, rx, ry = 342 + SH, 112, 30, 8
    for y in range(cy - ry, cy + ry + 1):
        for x in range(cx - rx, cx + rx + 1):
            d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 + 0.25 * math.sin(x * 0.3)
            if d < 1:
                px(a, x, y, P["wat1"] if d < 0.6 else P["wat0"])
    return a


def wall_layer():
    a = new()
    # back wall: a row of tall blocks; cap (top face) in shadow, brick front face, bronze pipes in front of it
    fill(a, 0, 0, W, 8, P["ink"])
    for y in range(8, 14):  # wall cap top faces, dim (light comes from the grate, not over the wall)
        for x in range(W):
            px(a, x, y, P["face2"] if (x // 24) % 2 else P["face1"])
    fill(a, 0, 13, W, 1, P["out"])
    for y in range(14, 70):
        row = (y - 14) // 7
        off = 8 if row % 2 else 0
        for x in range(W):
            if (y - 14) % 7 == 0 or (x + off) % 16 == 0:
                c = P["mortar"]
            else:
                k = random.Random(hash(((x + off) // 16, row)) & 0xffff).random()
                c = P["brick1"] if k < 0.6 else (P["brick2"] if k < 0.8 else P["brick0"])
                if (y - 14) % 7 == 1:
                    c = P["brick2"] if c != P["brick0"] else P["brick1"]
            px(a, x, y, c)
    # maintenance ledge along the wall base: one block step (top 10, front 8), the walkway's back edge
    block(a, 0, 70, W, 10, 8, seam=24)
    # wall pipes: horizontal run + two drops in front of the brick (crisp bronze, outlined)
    for py in (22,):
        fill(a, 0, py - 1, W, 7, P["out"])
        fill(a, 0, py, W, 5, P["br1"]); fill(a, 0, py, W, 1, P["br3"]); fill(a, 0, py + 4, W, 1, P["br0"])
        for x in range(36, W, 108):
            fill(a, x - 1, py - 2, 7, 9, P["out"]); fill(a, x, py - 1, 5, 7, P["br2"]); fill(a, x, py - 1, 5, 1, P["br3"])
    for x in (128 + SH, 300 + SH, 200, 420, 1060, 1300):
        fill(a, x - 1, 26, 8, 46, P["out"]); fill(a, x, 26, 6, 45, P["br1"]); fill(a, x + 1, 26, 1, 45, P["br3"]); fill(a, x + 5, 26, 1, 45, P["br0"])
        fill(a, x - 2, 66, 10, 5, P["out"]); fill(a, x - 1, 67, 8, 3, P["br2"])
    # ivy hanging from the cap (small crisp clusters)
    for x0 in (52 + SH, 210 + SH, 396 + SH, 90, 330, 1020, 1240, 1400):
        for i in range(26):
            x = x0 + int(6 * math.sin(i * 0.7)) + rng.randrange(-1, 2)
            y = 14 + i
            if y > 60:
                break
            c = P["ivy1"] if i % 3 else P["ivy2"]
            px(a, x, y, c); px(a, x + 1, y, P["ivy0"])
            if i % 4 == 0:
                fill(a, x - 2, y, 3, 2, P["ivy2"]); px(a, x - 2, y + 1, P["ivy0"])
    return a


def drain(a, x, y):
    """Floor drain: a raised stone surround (top + inner front faces) around an iron grate."""
    w, h = 36, 20
    block(a, x, y, w, 4, 3, seam=36)               # back rim
    fill(a, x, y + 7, 4, h - 7, P["top1"]); fill(a, x + w - 4, y + 7, 4, h - 7, P["top1"])
    fill(a, x, y + h - 4, w, 4, P["top2"]); fill(a, x, y + h - 1, w, 1, P["ink"])
    fill(a, x, y, 1, h, P["out"]); fill(a, x + w - 1, y, 1, h, P["out"])
    fill(a, x + 4, y + 7, w - 8, h - 11, P["ink"])  # dark hole
    for gx in range(x + 6, x + w - 5, 4):          # crisp grate bars
        fill(a, gx, y + 7, 2, h - 11, P["iron1"]); fill(a, gx, y + 7, 1, h - 11, P["iron2"])
    fill(a, x + 4, y + 7 + (h - 11) // 2, w - 8, 1, P["iron1"])


def props_layer():
    """Props that stand on the floor (drawn crisp; their contact shadows come from the soft layer)."""
    a = new()
    for d0 in (36 + SH, 410 + SH, 150, 1290):   # drain surrounds: the two by Albi + one per outer screen
        drain(a, d0, 214)
    # low raised stone plinths along the back ledge (front 6): seats for crates
    for b0 in (8 + SH, 416 + SH, 60, 300, 1100, 1340):
        block(a, b0, 92, 56, 10, 6, seam=28)
    # crates (bronze-banded) and a bucket, crisp, standing on the plinths
    for (x, y) in [(14 + SH, 80), (32 + SH, 84), (424 + SH, 82), (70, 82), (312, 80), (1112, 84), (1350, 82), (1366, 84)]:
        fill(a, x - 1, y - 1, 16, 17, P["out"])
        fill(a, x, y, 14, 4, P["br2"]); fill(a, x, y, 14, 1, P["br3"])
        fill(a, x, y + 4, 14, 11, P["br1"]); fill(a, x, y + 9, 14, 1, P["br0"])
        for sx in (x + 4, x + 9):
            fill(a, sx, y + 4, 1, 11, P["br0"])
    x, y = 452 + SH, 86
    fill(a, x - 1, y - 1, 10, 13, P["out"]); fill(a, x, y, 8, 3, P["iron2"]); fill(a, x, y + 3, 8, 8, P["iron1"]); fill(a, x + 1, y + 6, 6, 1, P["iron0"])
    return a


def soft_layers():
    """Broad shading drawn at canvas resolution (linear): AO under the ledge / plinths / drains, a gentle
    darkening toward the room edges, puddle sheen. Black with alpha (multiply-like), white sheen separate."""
    ao = np.zeros((H, W), np.float32)
    def band(y0, x0, x1, depth, strength):
        for y in range(y0, min(H, y0 + depth)):
            k = (1 - (y - y0) / depth) ** 2 * strength
            ao[y, x0:x1] = np.maximum(ao[y, x0:x1], k)
    band(88, 0, W, 14, 0.55)          # under the maintenance ledge front face
    for b0 in (8 + SH, 416 + SH, 60, 300, 1100, 1340):
        band(108, b0, b0 + 56, 9, 0.5)                   # under the plinths
    for d0 in (36 + SH, 410 + SH, 150, 1290):
        band(234, d0, d0 + 36, 6, 0.45)                  # under drain surrounds
    yy, xx = np.mgrid[0:H, 0:W]
    edge = np.clip(np.clip((yy - 236) / 34.0, 0, 1) * 0.35, 0, 0.6)  # the room darkens toward the camera edge
    ao = np.maximum(ao, edge)
    a = np.zeros((H, W, 4), np.uint8)
    a[..., 3] = (ao * 255).astype(np.uint8)
    sheen = np.zeros((H, W, 4), np.uint8)
    cx, cy = 342 + SH, 112
    for y in range(cy - 8, cy + 9):
        for x in range(cx - 30, cx + 31):
            d = ((x - cx) / 30) ** 2 + ((y - cy) / 8) ** 2
            if d < 1:
                s = max(0.0, 1 - abs((x - cx + (y - cy) * 2) / 10.0)) * (1 - d) * 0.8
                sheen[y, x] = (200, 235, 240, int(s * 255))
    return a, sheen


def grate_light(out):
    """Projected ceiling-grate pool texture (white, soft edges, crisp-ish bar shadows) for a PointLight2D."""
    w, h = 96, 40
    a = np.zeros((h, w, 4), np.uint8)
    for y in range(h):
        for x in range(w):
            ex = min(x, w - 1 - x) / 12.0
            ey = min(y, h - 1 - y) / 8.0
            v = min(1.0, ex) * min(1.0, ey)
            bar = (x - 8) % 13 < 3 and 4 < y < h - 4
            if bar:
                v *= 0.25
            a[y, x] = (255, 255, 255, int(max(0, v) ** 1.2 * 255))
    Image.fromarray(a, "RGBA").save(out + "/grate_pool.png")
    # soft round falloff (lights + contact shadows)
    n = 64
    b = np.zeros((n, n, 4), np.uint8)
    for y in range(n):
        for x in range(n):
            d = math.hypot(x - n / 2 + .5, y - n / 2 + .5) / (n / 2)
            b[y, x] = (255, 255, 255, int(max(0.0, 1 - d) ** 1.8 * 255))
    Image.fromarray(b, "RGBA").save(out + "/soft.png")
    # shaft from the grate opening down to the pool
    sw, sh = 64, 120
    c = np.zeros((sh, sw, 4), np.uint8)
    for y in range(sh):
        half = 14 + y * 0.10
        for x in range(sw):
            dx = abs(x - sw / 2) / half
            if dx < 1:
                c[y, x] = (210, 236, 255, int((1 - dx) ** 1.4 * (0.85 - 0.6 * y / sh) * 255))
    Image.fromarray(c, "RGBA").save(out + "/shaft.png")


def creep(out):
    w, h = 120, 64
    a = np.zeros((h, w, 4), np.uint8)
    cx, cy = w // 2, h // 2
    for i in range(16):
        ang = i / 16 * math.tau + rng.uniform(-0.2, 0.2)
        x, y = float(cx), float(cy)
        for s in range(rng.randrange(22, 52)):
            ang += rng.uniform(-0.3, 0.3)
            x += math.cos(ang); y += math.sin(ang) * 0.55
            ix, iy = int(x), int(y)
            if 0 <= ix < w and 0 <= iy < h:
                c = (214, 182, 52) if s < 10 else ((150, 122, 30) if s < 30 else (98, 80, 24))
                a[iy, ix] = (*c, 255)
                if s < 14 and iy + 1 < h:
                    a[iy + 1, ix] = (88, 70, 22, 255)
    Image.fromarray(a, "RGBA").save(out + "/creep.png")


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "art/b1f_cubes_v1"
    os.makedirs(out, exist_ok=True)
    Image.fromarray(floor_layer(), "RGBA").save(out + "/floor.png")
    Image.fromarray(wall_layer(), "RGBA").save(out + "/wall.png")
    Image.fromarray(props_layer(), "RGBA").save(out + "/props.png")
    ao, sheen = soft_layers()
    Image.fromarray(ao, "RGBA").save(out + "/soft_ao.png")
    Image.fromarray(sheen, "RGBA").save(out + "/soft_sheen.png")
    grate_light(out)
    creep(out)
    json.dump({"map": [W, H], "albi": [CX, 166], "pools": [[85 + SH, 108, 162 + SH, 132], [323 + SH, 209, 403 + SH, 236]],
               "walk_live": [4 + SH, 92, 476 + SH, 256], "lamps": [[60 + 28, 78], [1100 + 28, 78]]},
              open(out + "/layout.json", "w"))
    print("written", out)
