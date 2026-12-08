"""77.72 proposal: Will's Goddot2 soft floor overlays (feathered, not on the 4 px grid by design). Cut into the 8 pieces
and box-downscale by 4 keeping the feathered alpha, so they lay soft transitions over the seamless ground."""
from PIL import Image
import numpy as np
from scipy import ndimage
NAMES = ['ov_wall_silt', 'ov_bank_damp', 'ov_corner_moss', 'ov_gravel_fan', 'ov_puddle_grime', 'ov_path_ns', 'ov_brazier_soot', 'ov_path_ew']
im = Image.open('art/goddot2_kit_v1/source_part3/soft_floor_overlays.png').convert('RGBA')
a = np.asarray(im)
lab, n = ndimage.label(ndimage.binary_dilation(a[..., 3] > 6, iterations=20))
boxes = sorted(ndimage.find_objects(lab), key=lambda s: (s[0].start // 120, s[1].start))
for name, sl in zip(NAMES, boxes):
    p = im.crop((sl[1].start, sl[0].start, sl[1].stop, sl[0].stop))
    p = p.convert('RGBa').resize((max(1, p.width // 4), max(1, p.height // 4)), Image.BOX).convert('RGBA')  # premultiplied: no dark fringe
    p.save(f'art/goddot2_kit_v1/native3/{name}.png'); print(name, p.size)
