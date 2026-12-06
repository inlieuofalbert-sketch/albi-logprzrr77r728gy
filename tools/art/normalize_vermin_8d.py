"""Normalize Rat 8D / Roach 8D so the body is the same size in every direction (77.49).

The source packs draw some directions larger than others (rat NW/NE/N about 20-35 % longer than SW/SE). For each
direction we measure the body size (body_size: tail/legs stripped) across that atlas' frames, then rescale that direction's cells about the foot pivot (32, 39) so every direction matches the atlas'
median (see main()). Output stays on the 1:1 pixel grid (no in-game
scaling): downscales use alpha-weighted box filtering, then alpha is thresholded and every pixel is snapped to
the nearest colour of that cell's own palette; upscales use nearest neighbour.

Usage: python3 tools/art/normalize_vermin_8d.py   (writes art/<sp>_8d_v1/norm/*.png + norm/report.json)
"""
import json, os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DIRS = ["s", "sw", "w", "nw", "n", "ne", "e", "se"]
PIV = (32.0, 39.0)
CELL = 64


def length(a):
    ys, xs = np.nonzero(a > 0)
    if len(xs) < 3:
        return 0.0
    pts = np.stack([xs, ys], 1).astype(float)
    pts -= pts.mean(0)
    ev, evec = np.linalg.eigh(np.cov(pts.T))
    proj = pts @ evec[:, 1]
    return float(proj.max() - proj.min() + 1)


def body_size(a):
    """Visible body size: the cell's opaque pixels minus 1-px-thin parts (tail, legs, antennae, whiskers) via a 3x3
    opening, largest blob kept; size = sqrt(principal length x sqrt(area)), which scales linearly with the sprite.
    Counting the tail made side views (long tail, small body) read as 'big enough' when they look small in game."""
    c = ndimage.binary_opening(a > 0, structure=np.ones((3, 3), bool))
    lab, n = ndimage.label(c)
    if n == 0:
        return 0.0
    if n > 1:
        sizes = ndimage.sum(c, lab, range(1, n + 1))
        c = lab == (1 + int(np.argmax(sizes)))
    return float(np.sqrt(length(c.astype(np.uint8)) * np.sqrt(c.sum())))


def rescale_cell(cell, k):
    """cell: 64x64x4 uint8. Scale about the pivot by k, back onto a 64x64 cell."""
    if abs(k - 1.0) < 0.02:
        return cell.copy()
    src = cell.astype(float)
    opaque = src[..., 3] > 0
    palette = np.unique(src[opaque][:, :3], axis=0) if opaque.any() else np.zeros((1, 3))
    out = np.zeros_like(src)
    ss = 4  # supersampling per output pixel
    for y in range(CELL):
        for x in range(CELL):
            acc = np.zeros(4)
            for sy in range(ss):
                for sx in range(ss):
                    ox = x + (sx + 0.5) / ss
                    oy = y + (sy + 0.5) / ss
                    ix = int(np.floor(PIV[0] + (ox - PIV[0]) / k))
                    iy = int(np.floor(PIV[1] + (oy - PIV[1]) / k))
                    if 0 <= ix < CELL and 0 <= iy < CELL:
                        p = src[iy, ix]
                        acc += np.array([p[0] * p[3], p[1] * p[3], p[2] * p[3], p[3]])
            acc /= ss * ss
            if acc[3] >= 127.5:
                rgb = acc[:3] / acc[3]
                c = palette[np.argmin(((palette - rgb) ** 2).sum(1))]
                out[y, x] = [c[0], c[1], c[2], 255]
    return out.astype(np.uint8)


def cells(im, fn):
    """(dir, row, col) for every non-empty cell; facing atlases put the direction in the column."""
    out = []
    for r in range(im.shape[0] // CELL):
        for c in range(im.shape[1] // CELL):
            d = c if "facing" in fn else r
            if d > 7 or im[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL, 3].max() == 0:
                continue
            out.append((d, r, c))
    return out


def dir_lengths(im, fn):
    per = {d: [] for d in range(8)}
    for d, r, c in cells(im, fn):
        per[d].append(body_size(im[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL, 3]))
    return [float(np.median(per[d])) if per[d] else 0.0 for d in range(8)]


def main():
    """Per atlas (stand, walk, attack, hurt, dodge, death) and per direction: scale that direction's cells so its
    median body size (see body_size) matches the atlas' median over the 8 directions. Poses keep their own size relative to
    each other (an attack lunge stays longer than a stand); only the direction-to-direction swing is removed.
    Directions already within 4 % are left untouched (no resampling)."""
    report = {}
    for sp in ["rat", "roach"]:
        base = os.path.join(ROOT, "art", "%s_8d_v1" % sp)
        os.makedirs(os.path.join(base, "norm"), exist_ok=True)
        report[sp] = {}
        for fn in sorted(os.listdir(base)):
            if not fn.endswith(".png"):
                continue
            im = np.array(Image.open(os.path.join(base, fn)).convert("RGBA"))
            lens = dir_lengths(im, fn)
            target = float(np.median([l for l in lens if l > 0]))
            ks = [target / l if l > 0 else 1.0 for l in lens]
            ks = [1.0 if abs(k - 1.0) < 0.04 else k for k in ks]
            # resampling changes how much of the body survives the thin-part strip, so each direction's factor is
            # found by bisection against the resampled result (always rescaling from the original cells)
            cl = cells(im, fn)

            def dir_size(d, k):
                ms = [body_size(rescale_cell(im[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL], k)[..., 3]) for dd, r, c in cl if dd == d]
                return float(np.median(ms)) if ms else 0.0

            for d in range(8):
                if lens[d] == 0 or abs(lens[d] / target - 1.0) < 0.04:
                    ks[d] = 1.0
                    continue
                lo, hi = (0.55, 1.0) if lens[d] > target else (1.0, 1.6)
                best = (abs(lens[d] - target), 1.0)
                for _ in range(7):
                    mid = 0.5 * (lo + hi)
                    m = dir_size(d, mid)
                    best = min(best, (abs(m - target), mid))
                    if m > target:
                        hi = mid
                    else:
                        lo = mid
                ks[d] = best[1]
            out = im.copy()
            for d, r, c in cl:
                out[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL] = rescale_cell(im[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL], ks[d])
            after = dir_lengths(out, fn)
            Image.fromarray(out).save(os.path.join(base, "norm", fn))
            report[sp][fn] = {"target": target, "before": dict(zip(DIRS, lens)), "k": dict(zip(DIRS, ks)), "after": dict(zip(DIRS, after))}
            sw = lambda a: max(abs(x - np.median(a)) / np.median(a) for x in a if x > 0)
            print("%-22s target %4.1f  swing %4.1f%% -> %4.1f%%" % (fn, target, 100 * sw(lens), 100 * sw(after)))
        json.dump(report[sp], open(os.path.join(base, "norm", "report.json"), "w"), indent=1)


if __name__ == "__main__":
    main()
