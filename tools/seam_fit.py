"""Seamless plates without ghosting (replaces the cross-fades in make_tileable.py
and variant_edges.py, which doubled floor stones wherever the two images didn't
line up exactly).

Two jobs:
  tile    python3 seam_fit.py tile    source.png out.png [overlap_px]
          Make a horizontally tileable plate from a ChatGPT segment. The image is
          cut to (width - overlap); in the overlap the end of the image is joined
          to the start along the path where they match best (min-error boundary
          cut, as in image quilting), with a 2 px feather instead of a fade.
  variant python3 seam_fit.py variant base_tile.png variant_src.png out.png
          Fit a ChatGPT-edited variant onto a base tile: resize to the base height,
          find the crop offset that lines its kept edges up with the base (search,
          not centred), then use the base for the outer edges and the variant for
          the middle, switching along the best-matching path in each edge band.
"""
import sys
import numpy as np
from PIL import Image


def min_cut(err):
    """err: (H, W) cost. Returns, per row, the column of a top-to-bottom path
    (moving at most 1 column per row) with the smallest total cost."""
    h, w = err.shape
    acc = err.copy()
    back = np.zeros((h, w), dtype=np.int8)
    for y in range(1, h):
        left = np.r_[np.inf, acc[y - 1, :-1]]
        mid = acc[y - 1]
        right = np.r_[acc[y - 1, 1:], np.inf]
        stack = np.vstack([left, mid, right])
        k = np.argmin(stack, axis=0)
        acc[y] += stack[k, np.arange(w)]
        back[y] = k - 1
    path = np.zeros(h, dtype=int)
    path[-1] = int(np.argmin(acc[-1]))
    for y in range(h - 1, 0, -1):
        path[y - 1] = path[y] + back[y, path[y]]
    return np.clip(path, 0, w - 1)


def straight_cut(err):
    """A vertical cut (same column every row) where the two images agree best:
    on a floor whose joints are all vertical it reads as one more joint."""
    h, w = err.shape
    col = int(np.argmin(err.sum(axis=0)[2:-2])) + 2
    return np.full(h, col, dtype=int)


def cut_mask(path, w, feather=2):
    """Per-row weight of the RIGHT image: 0 left of the path, 1 right of it."""
    xs = np.arange(w)[None, :]
    p = path[:, None]
    return np.clip((xs - p + feather) / (2.0 * feather), 0.0, 1.0)


def err_map(a, b):
    e = ((a - b) ** 2).sum(axis=2)
    # Smooth a little so the path prefers whole matching regions, not single pixels.
    k = np.ones(5) / 5.0
    e = np.apply_along_axis(lambda r: np.convolve(r, k, mode='same'), 1, e)
    return e


def tile(src_p, out_p, ov):
    a = np.array(Image.open(src_p).convert('RGB')).astype(float)
    h, w, _ = a.shape
    end = a[:, w - ov:]          # continues from column w-ov-1 (left of the cut)
    start = a[:, :ov]            # continues into column ov (right of the cut)
    m = cut_mask(min_cut(err_map(end, start)), ov)[..., None]
    t = a[:, : w - ov].copy()
    t[:, :ov] = end * (1 - m) + start * m
    Image.fromarray(t.clip(0, 255).astype('uint8')).save(out_p)
    print(out_p, t.shape[1], 'x', h)


FLOOR_Y = int(__import__("os").environ.get("FLOOR_Y", 548))
FLOOR_BAND = (330, 430)


def fit_to(base, img_p):
    """Load a ChatGPT image, scale it to the base height (and width if the aspect
    changed), and find the crop offset that lines it up with `base`."""
    H, W, _ = base.shape
    v = Image.open(img_p).convert('RGB')
    w = max(W, round(v.width * H / v.height))
    v = np.array(v.resize((w, H), Image.LANCZOS)).astype(float)
    gb, gv = base.mean(axis=2), v.mean(axis=2)
    best, best_dx = None, 0
    for dx in range(0, v.shape[1] - W + 1):
        e = ((gv[:FLOOR_Y, dx:dx + W] - gb[:FLOOR_Y]) ** 2).mean()   # wall + water stay put
        if best is None or e < best:
            best, best_dx = e, dx
    return v[:, best_dx:best_dx + W], best_dx, best


def floorfix(base_p, fixed_rolled_p, out_p, left=160, right=520):
    base = np.array(Image.open(base_p).convert('RGB')).astype(float)
    H, W, _ = base.shape
    half = W // 2
    rolled = np.concatenate([base[:, half:], base[:, :half]], axis=1)
    fix, dx, err = fit_to(rolled, fixed_rolled_p)
    y0, y1 = FLOOR_Y, 792
    mid = W - half            # where the join sits in the rolled image
    x0, x1 = mid - left, mid + right   # the slanted stones sit at the start of the tile
    out = rolled.copy()
    reg_r, reg_f = rolled[y0:y1], fix[y0:y1]
    b = 90
    la, lb = x0, x0 + b
    m = cut_mask(straight_cut(err_map(reg_r[:, la:lb], reg_f[:, la:lb])), b)[..., None]
    out[y0:y1, la:lb] = reg_r[:, la:lb] * (1 - m) + reg_f[:, la:lb] * m
    out[y0:y1, lb:x1 - b] = reg_f[:, lb:x1 - b]
    ra, rb = x1 - b, x1
    m = cut_mask(straight_cut(err_map(reg_f[:, ra:rb], reg_r[:, ra:rb])), b)[..., None]
    out[y0:y1, ra:rb] = reg_f[:, ra:rb] * (1 - m) + reg_r[:, ra:rb] * m
    for k in range(4):          # soften the top / bottom rows of the pasted strip
        t = (k + 1) / 5.0
        for yy in (y0 + k, y1 - 1 - k):
            out[yy, x0:x1] = rolled[yy, x0:x1] * (1 - t) + out[yy, x0:x1] * t
    back = np.concatenate([out[:, W - half:], out[:, :W - half]], axis=1)
    Image.fromarray(back.clip(0, 255).astype('uint8')).save(out_p)
    print(out_p, 'offset', dx, 'wall error', round(err, 1))


def variant(base_p, var_p, out_p, band=(30, 300)):
    base = np.array(Image.open(base_p).convert('RGB')).astype(float)
    H, W, _ = base.shape
    v = Image.open(var_p).convert('RGB')
    if v.height != H:
        v = v.resize((round(v.width * H / v.height), H), Image.LANCZOS)
    v = np.array(v).astype(float)
    # Search the crop offset that best matches the base in the kept edge strips.
    edge = 180
    best, best_dx = None, 0
    gray_b = base.mean(axis=2)
    gray_v = v.mean(axis=2)
    for dx in range(0, v.shape[1] - W + 1):
        c = gray_v[:, dx:dx + W]
        e = ((c[:, edge // 3:edge] - gray_b[:, edge // 3:edge]) ** 2).mean() \
            + ((c[:, W - edge:W - edge // 3] - gray_b[:, W - edge:W - edge // 3]) ** 2).mean()
        if best is None or e < best:
            best, best_dx = e, dx
    v = v[:, best_dx:best_dx + W]
    out = v.copy()
    b0, b1 = band
    # Left band: base on the left of the path, variant on the right.
    m = cut_mask(min_cut(err_map(base[:, b0:b1], v[:, b0:b1])), b1 - b0)[..., None]
    out[:, :b0] = base[:, :b0]
    out[:, b0:b1] = base[:, b0:b1] * (1 - m) + v[:, b0:b1] * m
    # Right band (mirrored): variant on the left of the path, base on the right.
    r0, r1 = W - b1, W - b0
    m = cut_mask(min_cut(err_map(v[:, r0:r1], base[:, r0:r1])), r1 - r0)[..., None]
    out[:, r0:r1] = v[:, r0:r1] * (1 - m) + base[:, r0:r1] * m
    out[:, r1:] = base[:, r1:]
    # Floor + railing rows: keep the base out to FLOOR_BAND so the floor joints at
    # every copy's edges are the base's (straight) ones.
    fb0, fb1 = FLOOR_BAND
    fl, fv = base[FLOOR_Y:], v[FLOOR_Y:]
    o = out[FLOOR_Y:]
    o[:, :fb0] = fl[:, :fb0]
    m = cut_mask(straight_cut(err_map(fl[:, fb0:fb1], fv[:, fb0:fb1])), fb1 - fb0)[..., None]
    o[:, fb0:fb1] = fl[:, fb0:fb1] * (1 - m) + fv[:, fb0:fb1] * m
    q0, q1 = W - fb1, W - fb0
    m = cut_mask(straight_cut(err_map(fv[:, q0:q1], fl[:, q0:q1])), q1 - q0)[..., None]
    o[:, q0:q1] = fv[:, q0:q1] * (1 - m) + fl[:, q0:q1] * m
    o[:, q1:] = fl[:, q1:]
    Image.fromarray(out.clip(0, 255).astype('uint8')).save(out_p)
    print(out_p, W, H, 'crop offset', best_dx, 'edge error', round(best, 1))


if __name__ == '__main__':
    mode = sys.argv[1]
    if mode == 'tile':
        tile(sys.argv[2], sys.argv[3], int(sys.argv[4]) if len(sys.argv) > 4 else 96)
    elif mode == 'variant':
        variant(sys.argv[2], sys.argv[3], sys.argv[4])
    elif mode == 'floorfix':
        floorfix(sys.argv[2], sys.argv[3], sys.argv[4],
                 *[int(a) for a in sys.argv[5:7]])
    else:
        sys.exit(__doc__)
