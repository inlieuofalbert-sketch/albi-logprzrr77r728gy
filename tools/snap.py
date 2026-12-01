"""Snap a ChatGPT 32-bit painting to the game's pixel grid and shared palette.
usage: python3 snap.py palette_source.png in.png out.png [target_w]
- box-downscales to target_w art pixels (default 836 = half of 1672),
- maps every pixel to a shared palette built from the style target (no dither),
- nearest-upscales back to the original size (1672x941) so the projection keeps its UVs.
"""
import sys
from PIL import Image
pal_src, src, dst = sys.argv[1:4]
tw = int(sys.argv[4]) if len(sys.argv) > 4 else 836
ref = Image.open(pal_src).convert('RGB')
ref = ref.resize((ref.width // 2, ref.height // 2), Image.BOX)
pal = ref.quantize(colors=128, method=Image.MEDIANCUT, dither=Image.Dither.NONE)
im = Image.open(src).convert('RGB')
W, H = im.size
th = round(tw * H / W)
small = im.resize((tw, th), Image.BOX)
q = small.quantize(palette=pal, dither=Image.Dither.NONE).convert('RGB')
q.resize((W, H), Image.NEAREST).save(dst)
print(dst, (W, H), 'grid', (tw, th))
