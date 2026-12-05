"""Install the December 5 feeding packages and derive the runtime tables for feed runtime v2.

Usage: python3 -I tools/rt/feed_v2/build_feed_v2_assets.py <dir with the extracted packages> <project root>

1. Installs each package's atlases, SpriteFrames (.tres), manifests and validation files unchanged at the
   res://art/<name>/ paths the supplied .tres files expect. Per-frame PNG folders, contact sheets and
   preview videos stay in the reference zips (docs/art/reference/feed_v2/), not in the import tree.
2. Writes derived runtime data under res://art/albi_feed_runtime_v2/. Everything there is recomposed
   from supplied pixels only (no new drawing):
   - pose_<sp>.png: the 24 prey poses at the completed-grip position, one per prey phase (taken from
     the hold atlas, whose prey is the same pose library at grip (25.5, 32)).
   - corpse_entry_<sp>.png: frames 51-54 of mouth entry for a corpse: the fixed corpse pose, shifted
     like the authored path and clipped to the authored frame's visible prey pixels (the authored
     entry frames shrink a struggling prey; a corpse must not struggle).
   - runtime_<sp>.json: prey offsets per feed frame and phase (validated pixel-exact against every
     authored prey frame 0-50), vine phase bookkeeping and hold frame per vine phase.
"""
import json
import math
import os
import shutil
import sys

import numpy as np
from PIL import Image

SRC = sys.argv[1]
ROOT = sys.argv[2]
ART = os.path.join(ROOT, "art")
RT = os.path.join(ART, "albi_feed_runtime_v2")
CW, CH = 80, 56
CORPSE_PHASE = 0

INSTALL = {  # package dir -> res://art/<dest> (from each package's .tres ext_resource paths)
    "albi_continuous_feeds_v1": "albi_continuous_feed_v1",
    "albi_binding_vine_feeds_v1": "albi_vine_feed_v1",
    "albi_vine_holds_v1": "albi_vine_hold_v1",
    "albi_defensive_bite_v1": "albi_defensive_bite_v1",
    "albi_mouth_entry_v2": "albi_mouth_entry_v2",
    "albi_rat_approach_v1": "albi_rat_approach_v1",
    "albi_roach_v1": "albi_roach_v1",
}
KEEP_EXT = (".png", ".tres", ".json", ".txt")


def install() -> list:
    out = []
    for pkg, dest in INSTALL.items():
        src = os.path.join(SRC, pkg)
        for dp, dns, fns in os.walk(src):
            rel = os.path.relpath(dp, src)
            depth = 0 if rel == "." else rel.count(os.sep) + 1
            for fn in fns:
                if not fn.endswith(KEEP_EXT) or "contact" in fn or fn.startswith("handoff_scene"):
                    continue
                # per-frame folders (body/000.png ...) are not imported; only atlases and top-level files
                if fn.endswith(".png") and not ("atlas" in fn or fn in ("corrected_feed_000.png", "empty_root_track.png")):
                    continue
                if depth > 1:
                    continue
                d = os.path.join(ART, dest, rel)
                os.makedirs(d, exist_ok=True)
                shutil.copy2(os.path.join(dp, fn), os.path.join(d, fn))
                out.append(os.path.relpath(os.path.join(d, fn), ROOT))
    return out


def atlas(path: str, n: int, cols: int = 8) -> list:
    a = np.array(Image.open(path).convert("RGBA"))
    return [a[(i // cols) * CH:(i // cols) * CH + CH, (i % cols) * CW:(i % cols) * CW + CW] for i in range(n)]


def shift(img, dx, dy):
    o = np.zeros_like(img)
    h, w = img.shape[:2]
    o[max(0, dy):min(h, h + dy), max(0, dx):min(w, w + dx)] = img[max(0, -dy):min(h, h - dy), max(0, -dx):min(w, w - dx)]
    return o


def fh(x: float) -> int:
    return math.floor(x + 0.5)


def pack(frames: list, cols: int = 8) -> Image.Image:
    rows = (len(frames) + cols - 1) // cols
    im = np.zeros((rows * CH, cols * CW, 4), np.uint8)
    for i, f in enumerate(frames):
        im[(i // cols) * CH:(i // cols) * CH + CH, (i % cols) * CW:(i % cols) * CW + CW] = f
    return Image.fromarray(im)


def derive(sp: str) -> dict:
    vf = os.path.join(SRC, "albi_binding_vine_feeds_v1", sp)
    vh = os.path.join(SRC, "albi_vine_holds_v1", sp)
    vc = os.path.join(SRC, "albi_continuous_feeds_v1", sp)
    fm = json.load(open(os.path.join(vf, "manifest.json")))["frame_data"]
    hm = json.load(open(os.path.join(vh, "manifest.json")))["frame_data"]
    cm = json.load(open(os.path.join(vc, "manifest.json")))["frame_data"]
    hold_prey = atlas(os.path.join(vh, "prey_atlas.png"), 96)
    feed_prey = atlas(os.path.join(vf, "prey_atlas.png"), 96)
    pose_idx, pivot = {}, {}
    for i, d in enumerate(hm):
        pose_idx.setdefault(d["prey_phase"], i)
        pivot[d["prey_phase"]] = d["source_pivot"]
    poses = [hold_prey[pose_idx[p]] for p in range(24)]
    g0 = hm[0]["grip_cell"]
    # offsets[f][p]: how far pose p moves from the grip pose to sit at the authored grip of feed frame f
    offsets = []
    for f in range(55):
        g = fm[f]["grip_cell"]
        offsets.append([[fh(g[0] - pivot[p][0]) - fh(g0[0] - pivot[p][0]), fh(g[1] - pivot[p][1]) - fh(g0[1] - pivot[p][1])] for p in range(24)])
    exact = [f for f in range(51) if np.array_equal(shift(poses[fm[f]["prey_phase"]], *offsets[f][fm[f]["prey_phase"]]), feed_prey[f])]
    assert len(exact) == 51, ("prey recomposition is not exact", sp, sorted(set(range(51)) - set(exact)))
    # corpse entry 51-54: fixed pose, clipped to the authored visible prey pixels of that frame
    corpse = []
    for f in range(51, 55):
        s = shift(poses[CORPSE_PHASE], *offsets[f][CORPSE_PHASE])
        mask = feed_prey[f][..., 3] > 0
        c = np.zeros_like(s)
        c[mask] = s[mask]
        corpse.append(c)
    hold_by_vine = {}
    for i, d in enumerate(hm):
        hold_by_vine.setdefault(d["vine_phase"], i)
    os.makedirs(RT, exist_ok=True)
    pack(poses).save(os.path.join(RT, f"pose_{sp}.png"))
    pack(corpse, 4).save(os.path.join(RT, f"corpse_entry_{sp}.png"))
    info = {
        "species": sp,
        "cell": [CW, CH],
        "pose_atlas": f"res://art/albi_feed_runtime_v2/pose_{sp}.png",
        "corpse_entry_atlas": f"res://art/albi_feed_runtime_v2/corpse_entry_{sp}.png",
        "corpse_phase": CORPSE_PHASE,
        "prey_offsets": offsets,
        "prey_exact_frames": len(exact),
        "authored_prey_phase": [d["prey_phase"] for d in fm[:55]],
        "feed_vine_phase": [(f + 24) % 32 for f in range(96)],
        "continuous_vine_phase_pull": {str(f): (cm[f + 48]["vine_phase"]) for f in range(27, 55)},
        "hold_frame_for_vine_phase": [hold_by_vine[v] for v in range(32)],
        "hold_entry_feed_frame": 26,
        "grip": [fm[f]["grip_cell"] for f in range(55)],
        "rounding": "floor(x + 0.5), validated pixel-exact for authored frames 0-50",
    }
    json.dump(info, open(os.path.join(RT, f"runtime_{sp}.json"), "w"), indent=1)
    return info


if __name__ == "__main__":
    files = install()
    for sp in ("rat", "roach"):
        i = derive(sp)
        print(sp, "prey frames recomposed exactly:", i["prey_exact_frames"])
    print("installed", len(files), "files")
