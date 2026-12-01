"""Make a ChatGPT-edited tunnel variant join the base segment seamlessly:
resizes the variant to the base size and cross-fades its left/right edges into
the base image's edges (which already tile).
usage: python3 variant_edges.py base_tile.png variant.png out.png [edge_px]"""
import sys
import numpy as np
from PIL import Image

base_p, var_p, out_p = sys.argv[1:4]
edge = int(sys.argv[4]) if len(sys.argv) > 4 else 160
base = Image.open(base_p).convert('RGB')
W, H = base.size
var = Image.open(var_p).convert('RGB')
# The variant was edited from the untiled source (wider); crop/resize to match.
if var.size != (W, H):
    var = var.resize((round(var.width * H / var.height), H), Image.LANCZOS)
    x0 = (var.width - W) // 2
    var = var.crop((x0, 0, x0 + W, H))
b = np.array(base).astype(float)
v = np.array(var).astype(float)
ramp = np.clip(np.arange(W) / edge, 0, 1)
ramp = np.minimum(ramp, ramp[::-1])[None, :, None]   # 0 at both edges -> 1 inside
out = b * (1 - ramp) + v * ramp
Image.fromarray(out.clip(0, 255).astype('uint8')).save(out_p)
print(out_p, W, H)
