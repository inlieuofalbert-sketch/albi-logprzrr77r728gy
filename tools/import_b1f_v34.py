"""Import the 12/3 (c) B1F integration batch into assets/hex/v3_4/.

usage: python3 tools/import_b1f_v34.py <inbox dir> <out dir>

Native-pixel atlases (plate, masks, root/fx/HUD atlases) are copied unchanged (checked RGBA/size).
The 256-px character strips are reduced with the same pipeline as v3.2 (assets/hex/v3_2/import_log.json):
saturated magenta -> transparent, specks < 20 px removed, premultiplied Lanczos at the accepted
per-sprite scale, hard alpha at 128. Each output frame keeps the accepted cell and anchor, so a strip can
replace the idle sprite for a moment without the sprite jumping.
"""
import json
import os
import shutil
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

SRC, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
log = {}

NATIVE = {
    "b1f_environment_plate_v4.png": (960, 540),
    "b1f_environment_water_mask_v1.png": (960, 540),
    "b1f_lighting_masks_proto_v1.png": (960, 540),
    "b1f_water_edge_masks_proto_v1.png": (960, 540),
    "b1f_root_links_proto_v1.png": (288, 192),
    "b1f_root_territory_proto_v1.png": (192, 64),
    "b1f_root_growth_proto_v1.png": (576, 384),
    "b1f_nutrient_pulse_proto_v1.png": (192, 24),
    "b1f_root_sever_proto_v1.png": (288, 384),
    "b1f_gulp_contact_proto_v1.png": (192, 32),
    "b1f_brute_guard_fx_proto_v1.png": (384, 48),
    "b1f_spitter_needle_fx_proto_v1.png": (256, 288),
    "b1f_vat_acid_fx_proto_v1.png": (512, 96),
    "b1f_enemy_hit_block_fx_proto_v1.png": (384, 96),
    "b1f_enemy_defeat_fx_proto_v1.png": (512, 48),
    "b1f_nutrition_credit_fx_proto_v1.png": (384, 48),
    "b1f_tactical_intent_icons_proto_v1.png": (96, 48),
    "b1f_tactical_hex_markers_proto_v1.png": (288, 128),
    "b1f_hud_panel_proto_v1.png": (128, 128),
    "b1f_hud_button_states_proto_v1.png": (640, 48),
    "b1f_hud_resource_icons_proto_v1.png": (256, 32),
    "b1f_pipe_risk_icons_proto_v1.png": (128, 32),
    "b1f_tide_segments_proto_v1.png": (320, 32),
    "b1f_wave_water_ripple_proto_v1.png": (768, 48),
    "b1f_wave_event_icons_proto_v1.png": (96, 32),
    "b1f_mastery_root_pulse_proto_v1.png": (512, 48),
    "b1f_mastery_icons_proto_v1.png": (128, 32),
    "b1f_descent_ready_marker_proto_v1.png": (96, 64),
}
for name, size in NATIVE.items():
    im = Image.open(os.path.join(SRC, name))
    assert im.size == size, (name, im.size)
    shutil.copyfile(os.path.join(SRC, name), os.path.join(OUT, name))
    log[name] = {"native": True, "size": list(size), "mode": im.mode}


def clean(cell: np.ndarray):
    a = cell.copy()
    rgb = a[..., :3].astype(int)
    mag = (rgb[..., 0] > 170) & (rgb[..., 1] < 90) & (rgb[..., 2] > 140) & (a[..., 3] > 0)
    a[mag, 3] = 0
    lab, n = ndimage.label(a[..., 3] >= 128)
    specks = 0
    if n:
        sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
        for i, s in enumerate(sizes, 1):
            if s < 20:
                a[lab == i, 3] = 0
                specks += 1
    return a, int(mag.sum()), specks


def shrink(cell: np.ndarray, k: float, out_cell: int, anchor_out, anchor_src=(128.0, 216.0)):
    """Scale a 256 cell by k so that anchor_src lands on anchor_out of an out_cell square."""
    f = cell.astype(float)
    f[..., :3] *= f[..., 3:4] / 255.0
    big = Image.fromarray(f.clip(0, 255).astype("uint8"), "RGBA")
    w = max(1, round(256 * k))
    small = np.array(big.resize((w, w), Image.LANCZOS)).astype(float)
    al = small[..., 3:4]
    small[..., :3] = np.where(al > 0, small[..., :3] * 255.0 / np.maximum(al, 1), 0)
    small[..., 3] = np.where(small[..., 3] >= 128, 255, 0)
    out = np.zeros((out_cell, out_cell, 4), "uint8")
    ox = int(round(anchor_out[0] - anchor_src[0] * k))
    oy = int(round(anchor_out[1] - anchor_src[1] * k))
    for y in range(w):
        ty = y + oy
        if 0 <= ty < out_cell:
            for x in range(w):
                tx = x + ox
                if 0 <= tx < out_cell and small[y, x, 3] > 0:
                    out[ty, tx] = small[y, x].clip(0, 255).astype("uint8")
    return out


C, AX, AY = 96, 48, 84
V32 = os.path.join(os.path.dirname(OUT.rstrip("/")), "v3_2")


def ref_frame(sheet_name, cell, anchor):
    """Frame 0 of an accepted v3.2 sheet, placed in a C cell so its anchor sits on (AX, AY)."""
    a = np.array(Image.open(os.path.join(V32, sheet_name)).convert("RGBA"))[:cell, :cell]
    out = np.zeros((C, C, 4), "uint8")
    ox, oy = AX - anchor[0], AY - anchor[1]
    out[oy:oy + cell, ox:ox + cell] = a
    return out


def shift(a, dx, dy):
    out = np.zeros_like(a)
    h, w = a.shape[:2]
    out[max(0, dy):min(h, h + dy), max(0, dx):min(w, w + dx)] = a[max(0, -dy):min(h, h - dy), max(0, -dx):min(w, w - dx)]
    return out


def mismatch(a, b):
    return int(((a[..., 3] > 0) != (b[..., 3] > 0)).sum())


def strip(name, rows, frames, plan, out_name, refs, lock_pot=False):
    """plan(row, frame) -> (k, anchor_src). Output cell C, anchor (AX, AY).
    refs[row] = (first_ref or None, last_ref or None): accepted frames the strip must start/end on.
    Each row is shifted (at most 2 px) to best match its reference, then the endpoint frames are the
    reference pixels themselves, so switching between the idle sprite and the clip never jumps."""
    im = np.array(Image.open(os.path.join(SRC, name)).convert("RGBA"))
    cell_out, anchor = C, (AX, AY)
    sheet = np.zeros((cell_out * rows, cell_out * frames, 4), "uint8")
    mag_total = specks_total = 0
    shifts = []
    for r in range(rows):
        row = []
        for f in range(frames):
            c, mag, sp = clean(im[r * 256:(r + 1) * 256, f * 256:(f + 1) * 256])
            mag_total += mag
            specks_total += sp
            k, asrc = plan(r, f)
            row.append(shrink(c, k, cell_out, anchor, asrc))
        first, last = refs[r]
        pairs = [(row[0], first)] if first is not None else []
        pairs += [(row[-1], last)] if last is not None else []
        best = min(((sum(mismatch(shift(a, dx, dy), b) for a, b in pairs), dx, dy)
                    for dx in range(-2, 3) for dy in range(-2, 3)))
        shifts.append(best[1:])
        row = [shift(a, best[1], best[2]) for a in row]
        if lock_pot:
            # the Leyline Pot is fixed: rows from the rim down come from the accepted idle pot, darkened
            # by the source frame's own dimming so the wilt still reads
            ref = first if first is not None else last
            rim = AY - 62 + 48
            base = row[0] if first is not None else row[-1]
            for f in range(frames):
                src_l = row[f][rim:, :, :3][row[f][rim:, :, 3] > 0].astype(float).mean(0)
                ref_l = base[rim:, :, :3][base[rim:, :, 3] > 0].astype(float).mean(0)
                dim = np.clip(src_l / np.maximum(ref_l, 1), 0, 1.2)
                pot = ref[rim:].astype(float)
                pot[..., :3] = (pot[..., :3] * dim).clip(0, 255)
                row[f] = row[f].copy()
                row[f][rim:] = pot.astype("uint8")
        if first is not None:
            row[0] = first
        if last is not None:
            row[-1] = last
        for f in range(frames):
            sheet[r * cell_out:(r + 1) * cell_out, f * cell_out:(f + 1) * cell_out] = row[f]
    Image.fromarray(sheet, "RGBA").save(os.path.join(OUT, out_name))
    log[out_name] = {"from": name, "cell": cell_out, "anchor": list(anchor), "frames": frames, "rows": rows,
                     "row_shift_px": shifts, "endpoints": "accepted v3.2 frames", "pot_locked": lock_pot,
                     "magenta_removed": mag_total, "specks_removed": specks_total}


CLONE_K = 0.2852
PLANT_K = {"blank": 0.1711, "brute": 0.2614, "spitter": 0.2839, "vat": 0.2313}
IDLE = ref_frame("clone_sprout_idle_proto_v1_int.png", 73, (36, 62))
HUNGRY = ref_frame("clone_sprout_hungry_proto_v1_int.png", 73, (36, 62))
FED = ref_frame("clone_sprout_fed_proto_v1_int.png", 73, (36, 62))
BLANK = ref_frame("plant_blank_proto_v1_int.png", 44, (22, 38))
SP = {"brute": ref_frame("plant_brute_proto_v1_int.png", 67, (33, 57)),
      "spitter": ref_frame("plant_spitter_proto_v1_int.png", 73, (36, 62)),
      "vat": ref_frame("plant_vat_proto_v1_int.png", 59, (30, 51))}
# feed: starts from the hungry face and settles on the fed face; the pot is the idle pot throughout
strip("b1f_clone_feed_proto_v1.png", 1, 8, lambda r, f: (CLONE_K, (128, 216)), "clone_feed_v34_int.png",
      [(None, None)], lock_pot=False)
strip("b1f_clone_wilt_proto_v1.png", 1, 8, lambda r, f: (CLONE_K, (128, 216)), "clone_wilt_v34_int.png",
      [(IDLE, None)], lock_pot=True)
strip("b1f_clone_rebirth_proto_v1.png", 1, 8, lambda r, f: (CLONE_K, (128, 216)), "clone_rebirth_v34_int.png",
      [(None, IDLE)], lock_pot=True)
strip("b1f_seedling_emerge_proto_v1.png", 1, 8, lambda r, f: (PLANT_K["blank"], (128, 220)), "seedling_emerge_v34_int.png",
      [(None, BLANK)])
strip("b1f_seedling_feed_react_proto_v1.png", 1, 8, lambda r, f: (PLANT_K["blank"], (128, 220)), "seedling_feed_react_v34_int.png",
      [(BLANK, BLANK)])
SPECIES = ["brute", "spitter", "vat"]
strip("b1f_offspring_transform_proto_v1.png", 3, 8,
      lambda r, f: (PLANT_K["blank"] if f <= 3 else PLANT_K[SPECIES[r]], (128, 220)), "offspring_transform_v34_int.png",
      [(BLANK, SP[s]) for s in SPECIES])

# clone feed: the body moves, the pot must not. Align to the idle pot, then lock the pot rows to it.
fs = np.array(Image.open(os.path.join(OUT, "clone_feed_v34_int.png")).convert("RGBA"))
rim = AY - 62 + 48
best = min(((mismatch(shift(fs[:, :C], dx, dy)[rim:], IDLE[rim:]), dx, dy) for dx in range(-2, 3) for dy in range(-2, 3)))
for f in range(8):
    c = shift(fs[:, f * C:(f + 1) * C], best[1], best[2])
    c[rim:] = IDLE[rim:]
    fs[:, f * C:(f + 1) * C] = c
Image.fromarray(fs, "RGBA").save(os.path.join(OUT, "clone_feed_v34_int.png"))
log["clone_feed_v34_int.png"].update({"row_shift_px": [best[1:]], "pot_locked": True})

json.dump(log, open(os.path.join(OUT, "import_log.json"), "w"), indent=1)
print(json.dumps({k: v for k, v in log.items() if not v.get("native")}, indent=1))

# Small UI icons split offline (RichTextLabel [img] needs a file per icon; no atlas bleed).
ICONS = {
    "b1f_hud_resource_icons_proto_v1.png": (32, ["nutrition", "rat", "roach", "hive_mana", "mage_mana", "hp", "tide", "roots"]),
    "b1f_pipe_risk_icons_proto_v1.png": (32, ["risk_low", "risk_medium", "risk_high", "risk_unknown"]),
    "b1f_mastery_icons_proto_v1.png": (32, ["mastery_incomplete", "mastery_complete", "descent_ready", "mastered"]),
    "b1f_wave_event_icons_proto_v1.png": (32, ["wave_forecast", "wave_active", "wave_clear"]),
}
os.makedirs(os.path.join(OUT, "icons"), exist_ok=True)
for sheet, (cell, names) in ICONS.items():
    im = Image.open(os.path.join(OUT, sheet)).convert("RGBA")
    for i, n in enumerate(names):
        im.crop((i * cell, 0, (i + 1) * cell, cell)).save(os.path.join(OUT, "icons", n + ".png"))
log["icons"] = {k: v[1] for k, v in ICONS.items()}
json.dump(log, open(os.path.join(OUT, "import_log.json"), "w"), indent=1)
