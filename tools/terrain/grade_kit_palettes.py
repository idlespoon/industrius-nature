"""Mutes the bright Kenney palettes and turns their salmon wood brown, so kit props suit the terrain.

Already applied to the kits in art. Run once on an original colormap.png: python3 tools/terrain/grade_kit_palettes.py FILE...
"""
import sys
import numpy as np
from PIL import Image

for path in sys.argv[1:]:
    image = Image.open(path).convert("RGBA")
    a = np.asarray(image).astype(float)
    rgb = a[..., :3] / 255
    hue = np.asarray(image.convert("RGB").convert("HSV"))[..., 0].astype(float) * 360 / 255
    grey = rgb @ np.array([0.3, 0.59, 0.11])
    out = grey[..., None] + (rgb - grey[..., None]) * 0.72
    low = np.zeros(hue.shape, bool)
    low[hue.shape[0] * 3 // 4:] = True
    wood = low & (hue > 8) & (hue < 45) & (np.ptp(rgb, axis=-1) > 0.08)
    out[wood] = out[wood] * np.array([0.70, 0.63, 0.52])
    teal = (hue > 130) & (hue < 185) & (np.ptp(rgb, axis=-1) > 0.2)
    out[teal] = out[teal] * np.array([0.85, 0.8, 0.5])
    a[..., :3] = np.clip(out * 0.94, 0, 1) * 255
    Image.fromarray(a.astype(np.uint8)).save(path)
