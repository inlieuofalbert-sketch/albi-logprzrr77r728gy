"""77.69b: derive a deeper floor's layers from an existing floor pack by a per-colour remap (no filtering, no
new pixels: every source colour maps to exactly one output colour, so the pixel art and its palette size stay).

    python3 tools/art/recolor_floor.py <src_dir> <dst_dir> <recipe>

Recipe 'foundry' (B4F Sluice Foundry, from B2F Old Stone Vault): cold charcoal stone a step darker, rust and
pipe accents pushed to oxidized orange, ivy turned to dead rust-brown leaves, teal glints turned to ember specks.
"""
import colorsys, json, os, shutil, sys
from PIL import Image

RECIPES = {
    "foundry": {"stone_sat": 0.22, "stone_val": 0.66, "stone_tint": (1.0, 0.99, 1.03),
                "rust_sat": 1.7, "rust_val": 1.18, "leaf_hue": 24 / 360, "leaf_sat": 0.85, "leaf_val": 0.80,
                "ember_hue": 28 / 360},
}


def remap(rgb, r):
    R, G, B = [c / 255.0 for c in rgb]
    h, s, v = colorsys.rgb_to_hsv(R, G, B)
    deg = h * 360.0
    if s > 0.22 and 70 <= deg <= 165:            # ivy / moss / sprouts -> dead rust-brown leaves
        h, s, v = r["leaf_hue"], min(1.0, s * r["leaf_sat"]), v * r["leaf_val"]
    elif s > 0.25 and (deg <= 50 or deg >= 345):  # rust, pipe stains -> oxidized orange accents
        s, v = min(1.0, s * r["rust_sat"]), min(1.0, v * r["rust_val"])
    elif s > 0.45 and 165 < deg <= 215 and v > 0.45:  # bright teal glints -> ember specks
        h = r["ember_hue"]
    else:                                         # stone -> cold charcoal, a step darker
        s, v = s * r["stone_sat"], v * r["stone_val"]
        R2, G2, B2 = colorsys.hsv_to_rgb(h, s, v)
        t = r["stone_tint"]
        return tuple(max(0, min(255, round(c * k * 255))) for c, k in zip((R2, G2, B2), t))
    R2, G2, B2 = colorsys.hsv_to_rgb(h, s, v)
    return tuple(max(0, min(255, round(c * 255))) for c in (R2, G2, B2))


def recolor(src, dst, recipe):
    r = RECIPES[recipe]
    im = Image.open(src).convert("RGBA")
    px = im.load()
    cache = {}
    for y in range(im.height):
        for x in range(im.width):
            p = px[x, y]
            if p[3] == 0:
                continue
            k = p[:3]
            if k not in cache:
                cache[k] = remap(k, r)
            px[x, y] = cache[k] + (p[3],)
    im.save(dst)
    return len(cache)


def main():
    src_dir, dst_dir, recipe = sys.argv[1], sys.argv[2], sys.argv[3]
    os.makedirs(dst_dir, exist_ok=True)
    for n in ["00_architecture", "01_floor", "02_foreground"]:
        c = recolor(os.path.join(src_dir, n + ".png"), os.path.join(dst_dir, n + ".png"), recipe)
        print(n, "colours remapped:", c)
    for extra in ["water_mask.png", "placements.json"]:
        if os.path.exists(os.path.join(src_dir, extra)):
            shutil.copy(os.path.join(src_dir, extra), os.path.join(dst_dir, extra))
    with open(os.path.join(dst_dir, "SOURCE.json"), "w") as f:
        json.dump({"derived_from": src_dir, "recipe": recipe, "params": RECIPES[recipe],
                   "tool": "tools/art/recolor_floor.py", "note": "Stand-in until B4F gets its own pack."}, f, indent=1)


if __name__ == "__main__":
    main()
