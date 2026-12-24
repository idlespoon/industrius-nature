"""Generates the tiling building textures in art/world/surfaces and the gravel ground texture (original work)."""
import os
import sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from make_ground_textures import N, noise, save

Y, X = np.mgrid[0:N, 0:N] / N


def mix(a, b, t):
    return a * (1 - t[..., None]) + np.array(b, float) * t[..., None]


def flat(color):
    return np.ones((N, N, 1)) * np.array(color, float)


def write(out, name, rgb, height, rough, bump):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * bump
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * bump
    n = np.dstack([-dx, dy, np.ones_like(dx)])
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).save(f"{out}/{name}_albedo.png")
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)).save(f"{out}/{name}_normal.png")
    Image.fromarray((np.clip(rough, 0, 1) * 255).astype(np.uint8)).save(f"{out}/{name}_rough.png")


def step(v, low, high):
    t = np.clip((v - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def corrugated(rng, out, name, paint, rust_amount):
    wave = 0.5 + 0.5 * np.cos(X * 2 * np.pi * 16)
    broad = noise(rng, 1, 6, 1.0)
    fine = noise(rng, 20, 160, 0.6)
    streak = np.repeat(noise(rng, 4, 90, 0.4).mean(0, keepdims=True), N, 0)
    streak = (streak - streak.min()) / np.ptp(streak)
    rust = step(0.55 * broad + 0.3 * fine + 0.25 * streak, 1.02 - rust_amount, 1.16 - rust_amount)
    rgb = flat(paint) * (0.8 + 0.12 * broad + 0.14 * wave + 0.08 * fine)[..., None]
    rusty = mix(flat((92, 52, 32)), (142, 86, 50), fine)
    rgb = rgb * (1 - rust[..., None]) + rusty * rust[..., None]
    seam = (np.abs((X * 2) % 1 - 0.5) > 0.494) | (np.abs(Y - 0.5) > 0.495)
    rgb = np.where(seam[..., None], rgb * 0.6, rgb)
    screws = (np.hypot((X * 16) % 1 - 0.5, ((Y * 4) % 1 - 0.5) * 4) < 0.13)
    rgb = np.where(screws[..., None], rgb * 0.7, rgb)
    write(out, name, rgb, wave + 0.05 * fine - 0.05 * rust, 0.55 + 0.35 * rust + 0.1 * fine, 3.2)


def brick(rng, out):
    rows, cols = 16, 8
    row = np.floor(Y * rows).astype(int)
    u = X * cols + 0.5 * (row % 2)
    col = np.floor(u).astype(int) % cols
    fu, fv = u % 1, (Y * rows) % 1
    edge = np.minimum(np.minimum(fu, 1 - fu) * 2, np.minimum(fv, 1 - fv))
    face = step(edge, 0.05, 0.13)
    tone = rng.random((rows, cols))[row, col]
    fine, broad = noise(rng, 24, 180, 0.4), noise(rng, 1, 5)
    rgb = mix(flat((104, 56, 44)), (148, 88, 66), tone) * (0.8 + 0.3 * fine)[..., None]
    rgb = mix(flat((126, 120, 110)) * (0.8 + 0.25 * fine)[..., None], (0, 0, 0), np.zeros((N, N))) * (1 - face[..., None]) + rgb * face[..., None]
    rgb *= (0.78 + 0.3 * broad)[..., None]
    write(out, "brick", rgb, face + 0.12 * fine, 0.88 + 0.08 * fine, 2.2)


def concrete(rng, out):
    broad, fine = noise(rng, 1, 7), noise(rng, 30, 220, 0.3)
    pits = step(noise(rng, 30, 90, 0.2), 0.86, 0.96)
    joint = (np.minimum(X, 1 - X) < 0.004) | (np.minimum(Y, 1 - Y) < 0.004)
    stain = step(noise(rng, 2, 12), 0.6, 1.0)
    rgb = flat((142, 139, 131)) * (0.82 + 0.16 * broad + 0.1 * fine - 0.12 * stain - 0.2 * pits)[..., None]
    rgb = np.where(joint[..., None], rgb * 0.6, rgb)
    write(out, "concrete", rgb, 0.3 * fine - 0.5 * pits - 0.6 * joint, 0.82 + 0.12 * fine, 1.4)


def planks(rng, out):
    boards = 8
    index = np.floor(X * boards).astype(int)
    f = (X * boards) % 1
    gap = step(np.minimum(f, 1 - f), 0.015, 0.05)
    grain = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * np.exp(-((np.fft.fftfreq(N)[:, None] * 90) ** 2))).real
    grain = np.clip((grain - np.percentile(grain, 2)) / np.ptp(np.percentile(grain, [2, 98])), 0, 1)
    tone = rng.random(boards)[index]
    rgb = mix(flat((104, 80, 56)), (142, 112, 80), tone) * (0.72 + 0.36 * grain)[..., None] * (0.35 + 0.65 * gap)[..., None]
    write(out, "planks", rgb, gap + 0.15 * grain, 0.82 + 0.1 * grain, 1.8)


def gravel(rng, out):
    """Worley-style stones, tiling."""
    pts = rng.random((900, 2))
    tones = rng.random(900)
    best = np.full((N, N), 9.0)
    second = np.full((N, N), 9.0)
    who = np.zeros((N, N), int)
    for i, (px, py) in enumerate(pts):
        dx = np.abs(X - px)
        dy = np.abs(Y - py)
        d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy))
        closer = d < best
        second = np.where(closer, best, np.minimum(second, d))
        who = np.where(closer, i, who)
        best = np.where(closer, d, best)
    stone = step(second - best, 0.0, 0.016)
    height = np.clip(stone * (0.55 + 0.45 * tones[who]) + 0.1 * noise(rng, 30, 160), 0, 1)
    save(out, "gravel", height, 0.75 * tones[who] * stone + 0.25 * noise(rng, 2, 9),
         [(82, 76, 68), (116, 110, 101), (146, 140, 130)], 2.6, 0.88 + 0.08 * stone)


def main(surfaces="art/world/surfaces", ground="art/world/terrain"):
    os.makedirs(surfaces, exist_ok=True)
    rng = np.random.default_rng(23)
    corrugated(rng, surfaces, "metal_green", (104, 128, 104), 0.36)
    corrugated(rng, surfaces, "metal_roof", (112, 112, 110), 0.3)
    brick(rng, surfaces)
    concrete(rng, surfaces)
    planks(rng, surfaces)
    gravel(rng, ground)


if __name__ == "__main__":
    main()
