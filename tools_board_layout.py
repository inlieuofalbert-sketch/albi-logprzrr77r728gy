"""Generates the B1F board layout package for the continuous environment plate (decisions 78/79/103).
Geometry is identical to scripts/hex/perspective_world.gd (pointy-top, 35-degree squash), recentred
for the playable HUD layout. Run: python3 tools_board_layout.py"""
import json, math
from PIL import Image, ImageDraw, ImageFont
from shapely.geometry import Polygon
from shapely.ops import unary_union

TILE = 74.0
SQUASH = math.sin(math.radians(35))  # 0.5736
R = TILE / math.sqrt(3)
SLAB = 9
CENTER = (380, 276)  # internal px; = HexFloor's screen centre (760, 552) / 2
W, H = 960, 540
DATA = {"cells": [[-3,0],[-3,1],[-3,2],[-3,3],[-2,-1],[-2,0],[-2,1],[-2,2],[-2,3],[-1,-2],[-1,-1],[-1,0],[-1,1],[-1,2],[-1,3],[0,-3],[0,-2],[0,-1],[0,0],[0,1],[0,2],[0,3],[1,-3],[1,-2],[1,-1],[1,0],[1,1],[1,2],[2,-3],[2,-2],[2,-1],[2,0],[2,1],[3,-3],[3,-2],[3,-1],[3,0]],
        "exit": [1,2], "heart": [0,0], "pipes": [[3,0],[-3,3],[-3,0],[3,-3],[0,3],[0,-3]], "walls": [[1,-3],[2,-3]]}
# HUD keep-out zones in internal px (native UI drawn over the plate; see hex_floor.gd)
HUD = {"portrait_top_left": [0, 0, 135, 130], "tide_gauge_top_centre": [130, 0, 640, 80],
       "resources_and_inspector_right": [756, 0, 960, 540], "action_bar_bottom": [96, 480, 756, 540]}

def centre(q, r):
    return (round(CENTER[0] + TILE * (q + r / 2)), round(CENTER[1] + 1.5 * R * r * SQUASH))

def corners(c, inset=0.0):
    rr = R - inset
    return [(round(c[0] + math.cos(math.radians(-90 + 60 * i)) * rr), round(c[1] + math.sin(math.radians(-90 + 60 * i)) * rr * SQUASH)) for i in range(6)]

def kind(h):
    if h == DATA["heart"]: return "leyline_pot"
    if h == DATA["exit"]: return "descent_exit"
    if h in DATA["walls"]: return "obstacle_wall"
    if h in DATA["pipes"]: return "vermin_pipe"
    return "floor"

hexes = []
for q, r in DATA["cells"]:
    c = centre(q, r)
    hexes.append({"q": q, "r": r, "kind": kind([q, r]), "playable": kind([q, r]) != "obstacle_wall",
                  "centre_internal": list(c), "centre_1080p": [c[0] * 2, c[1] * 2], "top_face_corners_internal": [list(p) for p in corners(c)]})
board = unary_union([Polygon(corners(tuple(h["centre_internal"]))) for h in hexes])
board_with_sides = unary_union([board, Polygon([(x, y + SLAB) for x, y in board.exterior.coords])]).convex_hull.intersection(
    unary_union([board] + [Polygon([(x, y + d) for x, y in board.exterior.coords]) for d in range(1, SLAB + 1)]))
ledge = board.buffer(14, join_style=2)
back_wall_line = 96  # y (internal): above this is the cistern's back wall and arches
water = Polygon([(0, back_wall_line), (W, back_wall_line), (W, H), (0, H)]).difference(ledge)
pts = lambda g: [[round(x), round(y)] for x, y in g.exterior.coords]
layout = {
    "version": "B1F_board_layout_v1 (2026-12-03)",
    "world": {"internal_resolution": [W, H], "display": "2x integer at 1080p, nearest filtering", "camera": "orthographic, 35 deg pitch",
              "hex": "pointy-top, top face %.0f px wide x %.0f px tall internal (h/w %.3f)" % (TILE, 2 * R * SQUASH, 2 * R * SQUASH / TILE),
              "tile_side_wall_px": SLAB, "board_centre_internal": list(CENTER), "light": "upper left; leyline glow green",
              "axial_coords": "q to the right, r down-right (same as HexRules / HexFloor)"},
    "counts": {"hexes": len(hexes), "playable": sum(h["playable"] for h in hexes), "pipes": 6, "walls": 2},
    "hexes": hexes,
    "zones": {"board_top_outline_internal": pts(board), "stone_ledge_outline_internal": pts(ledge),
              "back_wall_above_y_internal": back_wall_line, "water_polygon_internal": pts(water) if water.geom_type == "Polygon" else [pts(g) for g in water.geoms],
              "hud_keep_out_internal": HUD},
}
json.dump(layout, open("docs/art/plate/B1F_board_layout_v1.json", "w"), indent=1)

# ---- guide image
COL = {"floor": (120, 132, 128), "vermin_pipe": (196, 150, 70), "obstacle_wall": (70, 60, 60), "leyline_pot": (90, 200, 90), "descent_exit": (80, 190, 230)}
img = Image.new("RGB", (W, H), (28, 34, 40))
d = ImageDraw.Draw(img, "RGBA")
d.rectangle([0, 0, W, back_wall_line], fill=(58, 52, 64))
d.polygon([tuple(p) for p in pts(water)] if water.geom_type == "Polygon" else [], fill=(34, 78, 92))
d.polygon([tuple(p) for p in pts(ledge)], fill=(92, 92, 86))
for h in sorted(hexes, key=lambda h: (h["r"], h["q"])):
    top = [tuple(p) for p in h["top_face_corners_internal"]]
    side = [top[1], top[2], top[3], top[4], (top[4][0], top[4][1] + SLAB), (top[3][0], top[3][1] + SLAB), (top[2][0], top[2][1] + SLAB), (top[1][0], top[1][1] + SLAB)]
    d.polygon(side, fill=(60, 50, 44))
    d.polygon(top, fill=COL[h["kind"]], outline=(10, 12, 12))
for name, (x0, y0, x1, y1) in HUD.items():
    for k in range(x0 - (y1 - y0), x1, 8):
        d.line([(max(k, x0), y0 + max(0, x0 - k)), (min(k + (y1 - y0), x1), y1 - max(0, k + (y1 - y0) - x1))], fill=(255, 80, 80, 60))
    d.rectangle([x0, y0, x1 - 1, y1 - 1], outline=(255, 90, 90, 200))
img.save("docs/art/plate/B1F_board_layout_guide_960x540.png")
big = img.resize((1920, 1080), Image.NEAREST)
db = ImageDraw.Draw(big, "RGBA")
try:
    f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 15)
    fs = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 13)
    fl = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 20)
except Exception:
    f = fs = fl = ImageFont.load_default()
LBL = {"vermin_pipe": "PIPE", "obstacle_wall": "WALL", "leyline_pot": "LEYLINE POT", "descent_exit": "DESCENT", "floor": ""}
for h in hexes:
    cx, cy = h["centre_1080p"]
    db.text((cx, cy - 10), "%d,%d" % (h["q"], h["r"]), font=fs, fill=(255, 255, 255), anchor="mm")
    if LBL[h["kind"]]:
        db.text((cx, cy + 8), LBL[h["kind"]], font=f, fill=(255, 255, 230), anchor="mm", stroke_width=2, stroke_fill=(0, 0, 0))
    db.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=(255, 0, 255))
for name, (x0, y0, x1, y1) in HUD.items():
    db.text((x0 * 2 + 8, y0 * 2 + 8), "HUD: " + name, font=fs, fill=(255, 140, 140))
db.text((40, 230), "BACK WALL / ARCHES (above y=96 internal)", font=fl, fill=(220, 210, 230))
db.text((40, 1000), "WATER", font=fl, fill=(170, 230, 240))
db.text((300, 1000), "Grey rim around the board = STONE LEDGE (14 px, not playable)", font=fl, fill=(230, 230, 220))
img2 = big
img2.save("docs/art/plate/B1F_board_layout_guide_1920x1080_labeled.png")
print(json.dumps(layout["counts"]), "board bounds", [round(v) for v in board.bounds], "ledge bounds", [round(v) for v in ledge.bounds])
