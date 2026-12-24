"""Generates the tiling ground textures in art/world/terrain (original work, no third-party source).

Albedo carries height in alpha and the normal map carries roughness in alpha, as Terrain3D expects.
"""
import sys
import numpy as np
from PIL import Image

N = 512


def noise(rng, low, high, slope=1.0):
    """Tiling band-limited noise, normalised to 0..1."""
    f = np.fft.fftfreq(N) * N
    r = np.hypot(*np.meshgrid(f, f))
    spectrum = np.fft.fft2(rng.standard_normal((N, N)))
    spectrum *= np.where((r >= low) & (r <= high), 1.0 / np.maximum(r, 1) ** slope, 0)
    n = np.fft.ifft2(spectrum).real
    lo, hi = np.percentile(n, [1, 99])
    return np.clip((n - lo) / (hi - lo), 0, 1)


def save(out, name, height, tint, colors, bump, rough):
    stops = np.linspace(0, 1, len(colors))
    c = np.array(colors, float)
    rgb = np.stack([np.interp(tint, stops, c[:, i]) for i in range(3)], -1)
    rgb *= (0.82 + 0.3 * height)[..., None]
    albedo = np.dstack([np.clip(rgb, 0, 255), height * 255]).astype(np.uint8)
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * bump
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * bump
    n = np.dstack([-dx, dy, np.ones_like(dx)])
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    normal = np.dstack([(n * 0.5 + 0.5) * 255, np.clip(rough, 0, 1) * 255]).astype(np.uint8)
    Image.fromarray(albedo, "RGBA").save(f"{out}/{name}_albedo_height.png")
    Image.fromarray(normal, "RGBA").save(f"{out}/{name}_normal_rough.png")


def main(out):
    rng = np.random.default_rng(11)
    blades = 0.7 * noise(rng, 50, 230, 0.3) + 0.3 * noise(rng, 4, 20)
    save(out, "grass", blades, 0.6 * noise(rng, 2, 10) + 0.4 * blades,
         [(58, 78, 36), (76, 98, 45), (98, 118, 58)], 1.6, 0.86 + 0.1 * blades)
    ridges = 1 - np.abs(2 * noise(rng, 2, 24, 1.3) - 1)
    rock = 0.75 * ridges + 0.25 * noise(rng, 20, 120, 0.8)
    save(out, "rock", rock, 0.5 * noise(rng, 2, 8) + 0.5 * rock,
         [(78, 75, 70), (104, 100, 93), (128, 123, 114)], 6.0, 0.72 + 0.15 * rock)
    pebbles = np.clip((noise(rng, 14, 36, 0.3) - 0.8) * 4.0, 0, 1)
    dirt = np.clip(0.55 * noise(rng, 6, 90, 0.9) + 0.5 * pebbles, 0, 1)
    save(out, "dirt", dirt, 0.55 * noise(rng, 2, 9) + 0.45 * pebbles,
         [(88, 68, 48), (112, 88, 62), (136, 114, 88)], 3.0, 0.9 - 0.12 * pebbles)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "art/world/terrain")
