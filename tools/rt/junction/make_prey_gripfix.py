"""Builds an isolated grip-fix copy of the junction prey track (approved baseline left untouched).

The approved native prey atlas is an exact nearest-neighbour /4 sample of the 320x224 working frames.
During the grip (frames 20-49) the struggle poses swing the rat's torso axis by up to ~23 degrees
inside the root coil, so the body appears to turn within the grip. For each of those frames this
rotates the working frame about the root/prey contact point so the torso axis follows a smooth
(least-squares linear) path instead, then resamples to native exactly like the kit (nearest /4).
Frames 0-19 (approach, no grip yet) and 50-95 (mouth entry and after) are copied unchanged.

usage: python3 make_prey_gripfix.py <kit_feed_dir> <out_png> <report_json>
"""
import json, sys
import numpy as np
from PIL import Image
from scipy.ndimage import binary_dilation, binary_erosion

kit, out_png, out_rep = sys.argv[1], sys.argv[2], sys.argv[3]
COLS, CW, CH, K = 8, 80, 56, 4
GRIP = range(20, 50)


def native(name, i):
    a = np.array(Image.open(f"{kit}/{name}_native_atlas.png").convert("RGBA"))
    c, r = i % COLS, i // COLS
    return a[r * CH:(r + 1) * CH, c * CW:(c + 1) * CW]


def axis_and_centre(mask):
    """Torso axis and centre. Works at working resolution (320x224); a native 80x56 mask is first
    upsampled x4 so both are measured the same way. Erosion strips the thin tail, legs and ears."""
    if mask.shape[1] == CW:
        mask = np.kron(mask, np.ones((K, K), bool))
    body = binary_erosion(mask, iterations=6)
    if body.sum() < 40:
        body = binary_erosion(mask, iterations=2)
    if body.sum() < 10:
        body = mask
    ys, xs = np.nonzero(body)
    X = np.stack([xs - xs.mean(), ys - ys.mean()])
    w, v = np.linalg.eigh(np.cov(X))
    ax = v[:, 1]
    ang = np.degrees(np.arctan2(ax[1], ax[0]))
    while ang > 90: ang -= 180
    while ang < -90: ang += 180
    return ang, np.array([xs.mean(), ys.mean()]) / K  # centre in native pixels


def grip_point(i):
    p = native("prey", i)[:, :, 3] > 127
    root = (native("front", i)[:, :, 3] > 127) | (native("rear", i)[:, :, 3] > 127)
    cont = binary_dilation(p, iterations=1) & root
    ys, xs = np.nonzero(cont)
    return np.array([xs.mean(), ys.mean()])


def work_mask(img):
    return np.array(img)[:, :, 3] > 127


rows = []
for i in GRIP:
    w = Image.open(f"{kit}/prey/{i:03d}.png").convert("RGBA")
    ang, cen = axis_and_centre(work_mask(w))
    rows.append((i, ang, cen, grip_point(i)))
idx = np.array([r[0] for r in rows], float)
angs = np.array([r[1] for r in rows])
fit = np.polyval(np.polyfit(idx, angs, 1), idx)  # smooth target path for the torso axis

atlas = np.array(Image.open(f"{kit}/prey_native_atlas.png").convert("RGBA")).copy()
report = {"frames": [], "method": "rotate working frame about root contact point to a linear torso-axis path, nearest /4 resample"}
after_angles, before_off, after_off = [], [], []
for (i, ang, cen, gp), target in zip(rows, fit):
    corr = float(target - ang)
    w = Image.open(f"{kit}/prey/{i:03d}.png").convert("RGBA")
    pivot = tuple(gp * K + K / 2.0)  # native contact point in working pixels
    # axis angles are measured with y pointing down, so a positive (clockwise on screen) correction is PIL rotate(-corr)
    rot = w.rotate(-corr, resample=Image.NEAREST, center=pivot)
    nat = np.array(rot.resize((CW, CH), Image.NEAREST))
    c, r = i % COLS, i // COLS
    atlas[r * CH:(r + 1) * CH, c * CW:(c + 1) * CW] = nat
    a2, cen2 = axis_and_centre(nat[:, :, 3] > 127)
    after_angles.append(a2)
    before_off.append(axis_and_centre(native("prey", i)[:, :, 3] > 127)[1] - gp)
    after_off.append(cen2 - gp)
    report["frames"].append({"frame": i, "axis_before": round(float(ang), 2), "target": round(float(target), 2), "correction": round(corr, 2), "axis_after": round(float(a2), 2)})


def resid(a):
    a = np.array(a, float)
    return float(np.abs(a - np.polyval(np.polyfit(idx, a, 1), idx)).max())


bo, ao = np.array(before_off), np.array(after_off)
report["summary"] = {
    "grip_frames": [int(idx[0]), int(idx[-1])],
    "torso_axis_wobble_deg_before": round(resid(angs), 2),
    "torso_axis_wobble_deg_after": round(resid(after_angles), 2),
    "torso_to_grip_offset_range_px_before": [round(float(np.ptp(bo[:, 0])), 2), round(float(np.ptp(bo[:, 1])), 2)],
    "torso_to_grip_offset_range_px_after": [round(float(np.ptp(ao[:, 0])), 2), round(float(np.ptp(ao[:, 1])), 2)],
}
Image.fromarray(atlas).save(out_png)
json.dump(report, open(out_rep, "w"), indent=1)
print(json.dumps(report["summary"]))
