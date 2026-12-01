"""Shrink a ChatGPT sprite (transparent PNG) to native game pixel size.
usage: python3 sprite_native.py in.png out.png height_px [colors]
Crops to visible pixels, box-downscales with premultiplied alpha, hard alpha edge,
limits the palette (no dither) so it reads as hand-placed pixel art."""
import sys
import numpy as np
from PIL import Image
src, dst, h = sys.argv[1], sys.argv[2], int(sys.argv[3])
colors = int(sys.argv[4]) if len(sys.argv) > 4 else 24
im = Image.open(src).convert('RGBA')
a = np.array(im)
mask = Image.fromarray(((a[..., 3] > 40) * 255).astype('uint8'), 'L')
im = im.crop(mask.getbbox())
w = max(1, round(im.width * h / im.height))
f = np.array(im).astype(float)
f[..., :3] *= f[..., 3:4] / 255
pm = np.array(Image.fromarray(f.astype('uint8'), 'RGBA').resize((w, h), Image.BOX)).astype(float)
al = pm[..., 3:4]
pm[..., :3] = np.where(al > 0, pm[..., :3] * 255 / np.maximum(al, 1), 0)
rgb = Image.fromarray(pm[..., :3].clip(0, 255).astype('uint8'), 'RGB')
rgb = rgb.quantize(colors=colors, method=Image.MEDIANCUT, dither=Image.Dither.NONE).convert('RGBA')
rgb.putalpha(Image.fromarray(((pm[..., 3] > 110) * 255).astype('uint8'), 'L'))
rgb.save(dst)
print(dst, rgb.size)
