"""Turn a ChatGPT side-view sprite sheet (rows x cols, facing RIGHT, transparent)
into the game's 8-row character format (rows S,SW,W,NW,N,NE,E,SE; left-facing rows
are mirrored) at the exact on-screen size.
usage: python3 side_sheet.py sheet.png out_dir rows cols body_px clips.json
clips.json: [{"anim":"walk","row":0,"cols":[0,1,2,3,4,5],"fps":10,"loop":true}, ...]
Each frame is taken from its grid cell, all components inside the cell are kept,
feet are aligned to one baseline, and the frame is scaled so the character's height
(measured on the tallest idle/walk frame) becomes body_px."""
import json, sys
import numpy as np
from PIL import Image

src, out_dir, rows, cols, body_px, clips_path = sys.argv[1:7]
rows, cols, body_px = int(rows), int(cols), int(body_px)
clips = json.load(open(clips_path))
im = Image.open(src).convert('RGBA')
W, H = im.size
cw, ch = W / cols, H / rows

def cell(r, c):
    return im.crop((round(c * cw), round(r * ch), round((c + 1) * cw), round((r + 1) * ch)))

def bbox(img):
    a = np.array(img)[..., 3] > 40
    ys, xs = np.nonzero(a)
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1

# Character height from the first clip's frames (walk/idle), in source px.
first = clips[0]
src_h = max(bbox(cell(first['row'], c))[3] - bbox(cell(first['row'], c))[1] for c in first['cols'])
scale = body_px / src_h
cell_px = int(np.ceil(max(cw, ch) * scale / 8.0) * 8)
feet = 4
DIRS = ['s', 'sw', 'w', 'nw', 'n', 'ne', 'e', 'se']
LEFT = {'sw', 'w', 'nw'}
manifest = {"role": "will", "note": "Side-view sheet from ChatGPT (facing right), mirrored for left. Made by tools/side_sheet.py.",
            "cell": [cell_px, cell_px], "feetPx": feet, "side": True, "clips": []}

def prep(img):
    x0, y0, x1, y1 = bbox(img)
    # premultiplied downscale, hard alpha
    a = np.array(img).astype(float); a[..., :3] *= a[..., 3:4] / 255
    nw, nh = max(1, round(img.width * scale)), max(1, round(img.height * scale))
    s = np.array(Image.fromarray(a.astype('uint8'), 'RGBA').resize((nw, nh), Image.LANCZOS)).astype(float)
    al = s[..., 3:4]
    s[..., :3] = np.where(al > 0, s[..., :3] * 255 / np.maximum(al, 1), 0)
    s[..., 3] = np.where(s[..., 3] > 110, 255, 0)
    small = Image.fromarray(s.clip(0, 255).astype('uint8'), 'RGBA')
    bottom = round(y1 * scale)
    cx = round(img.width * 0.5 * scale)      # keep the cell's own horizontal placement
    out = Image.new('RGBA', (cell_px, cell_px), (0, 0, 0, 0))
    out.alpha_composite(small, (cell_px // 2 - cx, cell_px - feet - bottom))
    return out

for clip in clips:
    frames = [prep(cell(clip['row'], c)) for c in clip['cols']]
    sheet = Image.new('RGBA', (cell_px * len(frames), cell_px * 8), (0, 0, 0, 0))
    for r, d in enumerate(DIRS):
        for i, f in enumerate(frames):
            sheet.alpha_composite(f.transpose(Image.FLIP_LEFT_RIGHT) if d in LEFT else f, (i * cell_px, r * cell_px))
    name = clip['anim'] + '.png'
    sheet.save(f'{out_dir}/{name}')
    manifest['clips'].append({"anim": clip['anim'], "path": name, "frames": len(frames),
                              "fps": clip.get('fps', 8), "loop": clip.get('loop', True)})
json.dump(manifest, open(f'{out_dir}/manifest.json', 'w'), indent=2)
print('cell', cell_px, 'scale', round(scale, 3), 'src_h', src_h)
