"""77.72 proposal: slice Will's Goddot2 part-3 sheets (Drive /goddot2, 9 PNG sheets made from
docs/reference/map/goddot2_chatgpt_prompts.md). The sheets sit on an exact 4 px grid, so native = every 4th pixel
(lossless). Pieces are found as alpha islands (grown a few px so chains / broken gates stay one piece), read in rows
top-to-bottom, left-to-right, and named from the prompt lists. Magenta = water hole for the shader."""
from PIL import Image
import numpy as np, json, os
from scipy import ndimage
SRC = 'art/goddot2_kit_v1/source_part3'; OUT = 'art/goddot2_kit_v1/native3'
os.makedirs(OUT, exist_ok=True)
NAMES = {
 'floor_tiles': ['floor_plain', 'floor_cracked', 'floor_split', 'floor_mossy', 'floor_grime', 'floor_rubble', 'floor_ring', 'floor_scratch'],
 'north_wall_modules': ['nwall_mid', 'nwall_end_left', 'nwall_end_right', 'nwall_corner_left', 'nwall_corner_right', 'nwall_pipe', 'nwall_ivy', 'nwall_vent'],
 'west_east_wall_runs': ['swall_mid', 'swall_north_end', 'swall_south_end', 'swall_gap_top', 'swall_gap_bottom'],
 'south_wall_cutaways': ['cut_mid', 'cut_end_left', 'cut_end_right', 'cut_door_left', 'cut_door_right'],
 'canal_channel_modules': ['canal_ew', 'canal_ns', 'canal_corner_a', 'canal_corner_b', 'canal_corner_c', 'canal_corner_d',
                           'canal_t_a', 'canal_t_b', 'canal_t_c', 'canal_t_d', 'canal_cross', 'canal_outfall', 'canal_mouth'],
 'checkpoint_gates': ['gate_ew_closed', 'gate_ew_half', 'gate_ew_broken', 'gate_ns_closed', 'gate_ns_half', 'gate_ns_broken'],
 'narrow_corridor_modules': ['cor_ew', 'cor_ns', 'cor_corner_a', 'cor_corner_b', 'cor_corner_c', 'cor_corner_d', 'cor_t_a', 'cor_t_b',
                             'cor_t_c', 'cor_t_d', 'cor_cross', 'cor_deadend', 'cor_door'],
 'floor_decals': [f'decal_{i:02d}' for i in range(16)],
 'floor_drains_grates_hatches': ['drain_intact', 'drain_rusted', 'drain_broken', 'grate_intact', 'grate_rusted', 'grate_broken',
                                 'hatch_intact', 'hatch_rusted', 'hatch_broken'],
 'bridges_and_catwalks': ['bridge_ew', 'bridge_ew_broken', 'bridge_ns', 'bridge_ns_broken', 'catwalk_ew', 'catwalk_ew_broken',
                          'catwalk_ns', 'catwalk_ns_broken'],
 'floor_variation': ['fv_wear_a', 'fv_wear_b', 'fv_wear_c', 'fv_wear_d', 'fv_wear_e', 'fv_wear_f', 'fv_moss_a', 'fv_moss_b',
                     'fv_crack_a', 'fv_crack_b', 'fv_split_v', 'fv_split_h', 'fv_joints_a', 'fv_joints_b', 'fv_joints_c', 'fv_joints_d'],
 'floor_patches': ['patch_staggered', 'patch_long', 'patch_irregular'],
 'seamless_ground_textures': ['ground_paving', 'ground_brick', 'ground_silt', 'ground_grime', 'ground_moss', 'ground_concrete'],
 'floor_decals_part2': [f'fd2_{i:02d}' for i in range(12)],
 'wall_decals': [f'wd_{i:02d}' for i in range(12)],
 'sewer_dressing': ['pipe_run', 'pipe_elbow', 'pipe_t', 'pipe_cap', 'pipe_valve', 'pipe_broken', 'crate', 'crates_stacked',
                    'crate_busted', 'barrel', 'locker', 'tool_bin', 'sacks', 'bin_damaged', 'bottles', 'planks', 'scrap', 'rope'],
 'sewer_life': ['mush_teal', 'mush_amber', 'mush_violet', 'mush_jade', 'moss_teal', 'moss_green', 'moss_teal_wall', 'moss_amber',
                'ivy_hang', 'ivy_trail', 'ivy_climb', 'ivy_branch', 'snail', 'beetle', 'moth', 'slugs'],
 'north_wall_props': ['wp_pipe_straight', 'wp_pipe_elbow', 'wp_pipe_valve', 'wp_drip', 'wp_chains', 'wp_plate_07', 'wp_cobweb', 'wp_ladder', 'wp_hatch'],
}
GROW = {'bridges_and_catwalks': 8, 'sewer_dressing': 5, 'sewer_life': 4, 'floor_decals_part2': 6, 'wall_decals': 5, 'checkpoint_gates': 6, 'floor_decals': 6, 'north_wall_props': 5, 'west_east_wall_runs': 2}
meta = {}
for sheet, names in NAMES.items():
    a = np.asarray(Image.open(f'{SRC}/{sheet}.png').convert('RGBA'))[::4, ::4].copy()
    mask = a[..., 3] > 0
    grown = ndimage.binary_dilation(mask, iterations=GROW.get(sheet, 1))
    lab, n = ndimage.label(grown)
    boxes = ndimage.find_objects(lab)
    items = []
    for i, sl in enumerate(boxes):
        sub = (lab[sl] == i + 1) & mask[sl]
        if sub.sum() < 6:
            continue
        items.append((sl, sub))
    # rows: cluster by top y
    items.sort(key=lambda it: it[0][0].start)
    rows, cur = [], []
    for it in items:
        if cur and it[0][0].start - cur[0][0][0].start > 12:
            rows.append(cur); cur = []
        cur.append(it)
    rows.append(cur)
    ordered = [it for r in rows for it in sorted(r, key=lambda it: it[0][1].start)]
    print(sheet, len(ordered), 'pieces vs', len(names), 'names')
    for k, (sl, sub) in enumerate(ordered):
        name = names[k] if k < len(names) else f'{sheet}_{k:02d}'
        piece = a[sl].copy(); piece[~sub] = 0
        ys, xs = np.where(sub)                       # tight crop (the grown island adds empty margin)
        piece = piece[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        sl = (slice(sl[0].start + ys.min(), 0), slice(sl[1].start + xs.min(), 0))
        mag = (piece[..., 0] > 240) & (piece[..., 1] < 20) & (piece[..., 2] > 240)
        piece[mag] = 0
        Image.fromarray(piece).save(f'{OUT}/{name}.png')
        if mag.any():
            Image.fromarray((mag * 255).astype(np.uint8)).save(f'{OUT}/{name}__water.png')
        meta[name] = {'size': [piece.shape[1], piece.shape[0]], 'sheet_xy': [int(sl[1].start), int(sl[0].start)], 'water': bool(mag.any())}
# canal / corridor junctions: name them by which sides are open (water touching the piece edge); the corridor sheet
# follows the canal sheet's layout one-for-one, so it takes the same opening names
canal_names = NAMES['canal_channel_modules']; cor_names = NAMES['narrow_corridor_modules']
for cn, rn in zip(canal_names[:11], cor_names[:11]):
    w = np.asarray(Image.open(f'{OUT}/{cn}__water.png')) > 0
    sides = ''.join(k for k, v in (('n', w[0].any()), ('e', w[:, -1].any()), ('s', w[-1].any()), ('w', w[:, 0].any())) if v)
    for old, new in ((cn, 'canal_' + sides), (rn, 'cor_' + sides)):
        for suf in ('', '__water'):
            if os.path.exists(f'{OUT}/{old}{suf}.png'):
                os.replace(f'{OUT}/{old}{suf}.png', f'{OUT}/{new}{suf}.png')
        meta[new] = meta.pop(old); meta[new]['open'] = sides
# seamless ground: the sheet repeats its first row / column as the last one; drop it so the period is exact
for g in NAMES['seamless_ground_textures']:
    im = Image.open(f'{OUT}/{g}.png'); a = np.asarray(im)
    if (a[:, 0] == a[:, -1]).all():
        a = a[:, :-1]
    if (a[0] == a[-1]).all():
        a = a[:-1]
    Image.fromarray(a).save(f'{OUT}/{g}.png'); meta[g]['size'] = [a.shape[1], a.shape[0]]
# glowing plants: the emission sheet shares the life sheet's layout -> same crops, saved as <name>__emit.png
em = np.asarray(Image.open(f'{SRC}/sewer_life_emission.png').convert('RGBA'))[::4, ::4]
for nm in NAMES['sewer_life'][:8]:
    x, y = meta[nm]['sheet_xy']; w, h = meta[nm]['size']
    e = em[y:y + h, x:x + w]
    if e[..., 3].max() > 0:
        Image.fromarray(e.copy()).save(f'{OUT}/{nm}__emit.png'); meta[nm]['emit'] = True
# 77.76 glow pack (Drive /goddot2/Goddot2_Sewer_Glow.zip): Plants.png = the life sheet's top two rows, so its
# Emission.png / Halo.png cells (256x192 at x 64+320c, y 64+256r) line up with the same plants. The halo is soft
# (box-downscaled, premultiplied); halo_off = its cell origin relative to the plant's tight crop.
gsrc = 'art/goddot2_kit_v1/source_glow'
if os.path.exists(f'{gsrc}/Halo.png'):
    halo = Image.open(f'{gsrc}/Halo.png').convert('RGBA')
    gem = np.asarray(Image.open(f'{gsrc}/Emission.png').convert('RGBA'))[::4, ::4]
    for i, nm in enumerate(NAMES['sewer_life'][:8]):
        col, row = i % 4, i // 4
        cx, cy = 64 + 320 * col, 64 + 256 * row
        hc = halo.crop((cx, cy, cx + 256, cy + 192)).convert('RGBa').resize((64, 48), Image.BOX).convert('RGBA')
        hc.save(f'{OUT}/{nm}__halo.png')
        x, y = meta[nm]['sheet_xy']; w, h = meta[nm]['size']
        e = gem[y:y + h, x:x + w]
        if e[..., 3].max() > 0:
            Image.fromarray(e.copy()).save(f'{OUT}/{nm}__emit.png'); meta[nm]['emit'] = True
        meta[nm]['halo_off'] = [cx // 4 - x, cy // 4 - y]
json.dump(meta, open(f'{OUT}/pieces.json', 'w'), indent=1)
