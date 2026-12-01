"""Make a horizontally tileable plate from a ChatGPT tunnel segment.
usage: python3 make_tileable.py in.png out.png [overlap_px]
The last `overlap` columns are cross-faded into the first ones and then cut off,
so copies placed side by side join without a seam. Output is overlap px narrower."""
import sys
import numpy as np
from PIL import Image
src, dst = sys.argv[1], sys.argv[2]
ov = int(sys.argv[3]) if len(sys.argv) > 3 else 96
a = np.array(Image.open(src).convert('RGB')).astype(float)
h, w, _ = a.shape
tile = a[:, : w - ov].copy()
ramp = np.linspace(0.0, 1.0, ov)[None, :, None]           # 0 at the seam -> 1 inside
tile[:, :ov] = a[:, w - ov:] * (1.0 - ramp) + a[:, :ov] * ramp
Image.fromarray(tile.clip(0, 255).astype('uint8')).save(dst)
print(dst, tile.shape[1], 'x', h)
