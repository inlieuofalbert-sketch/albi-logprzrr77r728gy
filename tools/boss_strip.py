"""Boss sheet (2 rows x 4, transparent) -> one 8-frame strip at a SHARED scale (tallest frame = height_px), feet on one baseline.
Also drops the faint red fringe ChatGPT leaves on transparent edges and stray bits from neighbouring cells.
usage: python3 boss_strip.py sheet.png out.png height_px"""
import sys, numpy as np
from PIL import Image
from scipy import ndimage
src, dst, H = sys.argv[1], sys.argv[2], int(sys.argv[3])
im = np.array(Image.open(src).convert('RGBA')).astype(float)
# Drop the reddish fringe: semi-transparent, red-dominant pixels.
r,g,b,a = [im[...,i] for i in range(4)]
fringe = (a < 230) & (r > 120) & (r > g * 1.8) & (r > b * 1.8)
im[fringe, 3] = 0
im[im[...,3] < 40, 3] = 0
img = Image.fromarray(im.clip(0,255).astype('uint8'), 'RGBA')
rows, cols = 2, 4
cw, ch = img.width / cols, img.height / rows
cells = []
for rr in range(rows):
    for c in range(cols):
        cell = np.array(img.crop((round(c*cw), round(rr*ch), round((c+1)*cw), round((rr+1)*ch))))
        m = cell[...,3] > 0
        lab, n = ndimage.label(ndimage.binary_dilation(m, iterations=3))
        sizes = ndimage.sum(m, lab, range(1, n+1))
        main = 1 + int(np.argmax(sizes))
        keep = lab == main
        # also keep sizable parts close to the main body (e.g. a detached claw)
        for i in range(1, n+1):
            if i != main and sizes[i-1] > 400:
                keep |= lab == i
        cell[~keep, 3] = 0
        ys, xs = np.nonzero(cell[...,3] > 0)
        cells.append(Image.fromarray(cell).crop((xs.min(), ys.min(), xs.max()+1, ys.max()+1)))
tallest = max(c.height for c in cells)
s = H / tallest
cells = [c.resize((max(1,round(c.width*s)), max(1,round(c.height*s))), Image.LANCZOS) for c in cells]
W = max(c.width for c in cells) + 8
out = Image.new('RGBA', (W*len(cells), H + 2), (0,0,0,0))
for i, c in enumerate(cells):
    # feet on the baseline, body centred in the frame
    out.paste(c, (i*W + (W - c.width)//2, H + 2 - c.height), c)
# crisp alpha for alpha-scissor rendering
o = np.array(out); o[...,3] = np.where(o[...,3] > 110, 255, 0); 
Image.fromarray(o).save(dst)
print(dst, out.size, 'frame', W, 'scale', round(s,3))
