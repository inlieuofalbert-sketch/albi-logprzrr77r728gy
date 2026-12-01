"""Cut one row of a ChatGPT sprite sheet (rows x cols, transparent) into a
horizontal strip PNG for the game: every frame in an equal cell, feet on one
baseline, scaled so the tallest frame is `height_px` (drawn 1:1 in game).
usage: python3 strip.py sheet.png rows cols row height_px out.png [flip]
`flip` mirrors the frames (use when the art faces left; game art faces right)."""
import sys
import numpy as np
from PIL import Image

src, rows, cols, row, height_px, dst = sys.argv[1:7]
rows, cols, row, height_px = int(rows), int(cols), int(row), int(height_px)
flip = 'flip' in sys.argv[7:]
soft = 'soft' in sys.argv[7:]
im = Image.open(src).convert('RGBA')
cw, ch = im.width / cols, im.height / rows
cells = [im.crop((round(c * cw), round(row * ch), round((c + 1) * cw), round((row + 1) * ch))) for c in range(cols)]

def emissive(img):
    """Glow art: drop the dark halo. Composite over black, then alpha = brightness,
    so the effect lights up whatever is behind it (close to additive blending)."""
    a = np.array(img).astype(float) / 255.0
    rgb = a[..., :3] * a[..., 3:4]
    al = rgb.max(axis=2, keepdims=True)
    al = np.clip((al - 0.08) / 0.92, 0, 1)          # cut the faint dark smog
    col = np.where(al > 0, np.clip(rgb / np.maximum(rgb.max(axis=2, keepdims=True), 1e-4), 0, 1), 0)
    out = np.concatenate([col, al], axis=2)
    return Image.fromarray((out * 255).astype('uint8'), 'RGBA')

def own_parts(img):
    """Keep only the blobs centred in this cell (neighbours' glows bleed in)."""
    from scipy import ndimage
    a = np.array(img)
    m = a[..., 3] > 12
    lab, n = ndimage.label(ndimage.binary_dilation(m, iterations=4))
    keep = np.zeros_like(m)
    w = img.width
    for i in range(1, n + 1):
        ys, xs = np.nonzero(lab == i)
        if w * 0.15 < xs.mean() < w * 0.85:
            keep |= (lab == i)
    a[..., 3] = np.where(keep, a[..., 3], 0)
    return Image.fromarray(a, 'RGBA')

if soft:
    cells = [emissive(own_parts(c)) for c in cells]

def bbox(img):
    ys, xs = np.nonzero(np.array(img)[..., 3] > (12 if soft else 40))
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1

boxes = [bbox(c) for c in cells]
tall = max(b[3] - b[1] for b in boxes)
scale = height_px / tall
# Common crop window in cell space: union of all frames (keeps relative motion).
x0 = min(b[0] for b in boxes); x1 = max(b[2] for b in boxes)
y0 = min(b[1] for b in boxes); y1 = max(b[3] for b in boxes)
fw = max(1, round((x1 - x0) * scale)) + 2
fh = max(1, round((y1 - y0) * scale)) + 2
strip = Image.new('RGBA', (fw * cols, fh), (0, 0, 0, 0))
for i, c in enumerate(cells):
    c = c.crop((x0, y0, x1, y1))
    a = np.array(c).astype(float); a[..., :3] *= a[..., 3:4] / 255
    s = np.array(Image.fromarray(a.astype('uint8'), 'RGBA').resize((fw - 2, fh - 2), Image.LANCZOS)).astype(float)
    al = s[..., 3:4]
    s[..., :3] = np.where(al > 0, s[..., :3] * 255 / np.maximum(al, 1), 0)
    if not soft:
        s[..., 3] = np.where(s[..., 3] > 110, 255, 0)
    f = Image.fromarray(s.clip(0, 255).astype('uint8'), 'RGBA')
    if flip:
        f = f.transpose(Image.FLIP_LEFT_RIGHT)
    strip.alpha_composite(f, (i * fw + 1, 1))
strip.save(dst)
print(dst, 'frame', fw, 'x', fh)
