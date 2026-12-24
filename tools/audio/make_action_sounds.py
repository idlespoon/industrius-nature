"""Builds the project's own chop, mining, and weapon sounds. No sampled material is used.

Run from the project root: python tools/audio/make_action_sounds.py
Needs numpy, and ffmpeg on PATH.
"""

import pathlib
import subprocess

import numpy as np

RATE = 44100
OUT = pathlib.Path("assets/audio/sfx/action")


def times(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def band(signal, low, high):
    """Keeps low..high Hz with soft edges."""
    size = len(signal) * 2
    spectrum = np.fft.rfft(signal, size)
    freq = np.fft.rfftfreq(size, 1 / RATE)
    gain = 1 / (1 + (freq / high) ** 4)
    gain *= 1 - 1 / (1 + (freq / max(low, 1)) ** 4)
    return np.fft.irfft(spectrum * gain, size)[: len(signal)]


def burst(rng, seconds, low, high, decay, attack=0.0005):
    t = times(seconds)
    noise = band(rng.standard_normal(len(t)), low, high)
    noise /= np.max(np.abs(noise)) + 1e-9
    return noise * np.exp(-t / decay) * np.minimum(1, t / attack)


def modes(seconds, partials):
    t = times(seconds)
    return sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, a, d in partials)


def thump(seconds, start, end, decay):
    t = times(seconds)
    freq = end + (start - end) * np.exp(-t / 0.018)
    return np.sin(2 * np.pi * np.cumsum(freq) / RATE) * np.exp(-t / decay)


def echoes(signal, rng, count, spread, level, cutoff):
    """Scattered, progressively duller reflections, as heard outdoors."""
    out = signal.copy()
    dull = band(signal, 60, cutoff)
    for delay in np.sort(rng.uniform(0.03, spread, count)):
        start = int(delay * RATE)
        out[start:] += dull[: len(out) - start] * level * np.exp(-3 * delay / spread)
    return out


def chop(rng, pitch):
    length = 0.42
    body = modes(length, [(185 * pitch, 0.9, 0.05), (410 * pitch, 0.6, 0.035), (735 * pitch, 0.35, 0.022), (1240 * pitch, 0.2, 0.012)])
    crack = burst(rng, length, 900, 6500, 0.011) * 0.9
    fibre = burst(rng, length, 350, 2600, 0.045) * 0.35
    return echoes(body + crack + fibre + thump(length, 150, 80, 0.05) * 0.5, rng, 5, 0.2, 0.1, 1800)


def mine(rng, pitch):
    length = 0.6
    ring = modes(length, [(1870 * pitch, 0.42, 0.10), (2960 * pitch, 0.30, 0.075), (4410 * pitch, 0.2, 0.05), (6120 * pitch, 0.12, 0.03)])
    strike = burst(rng, length, 1200, 9000, 0.008) * 0.9
    stone = burst(rng, length, 250, 1800, 0.03) * 0.7
    grit = burst(rng, length, 1800, 7000, 0.12, 0.03) * (rng.random(len(ring)) < 0.02) * 0.6
    return echoes(ring + strike + stone + grit + thump(length, 190, 95, 0.035) * 0.5, rng, 5, 0.25, 0.1, 2600)


def gunshot(rng, length, weight, bright, tail):
    crack = burst(rng, length, 700, bright, 0.010, 0.0002) * 1.3
    blast = burst(rng, length, 90, 2200, 0.05 * weight, 0.0004) * 1.1
    boom = thump(length, 210 / weight, 52 / weight, 0.09 * weight) * 0.9
    rumble = burst(rng, length, 60, 700, tail, 0.012) * 0.28
    return np.tanh(echoes(crack + blast + boom + rumble, rng, 14, length * 0.7, 0.13, 1300) * 1.6)


def bow(rng):
    length = 0.4
    string = modes(length, [(148, 0.6, 0.07), (296, 0.35, 0.05), (447, 0.2, 0.035)])
    t = times(length)
    whoosh = burst(rng, length, 700, 4200, 0.09, 0.03) * 0.35 * np.exp(-((t - 0.07) / 0.07) ** 2)
    return string + burst(rng, length, 500, 3500, 0.008) * 0.6 + whoosh


def dry_fire(rng):
    length = 0.14
    click = burst(rng, length, 1800, 9000, 0.004) + modes(length, [(2300, 0.3, 0.012), (3700, 0.2, 0.008)])
    second = np.zeros_like(click)
    shift = int(0.035 * RATE)
    second[shift:] = click[:-shift] * 0.5
    return click + second


def save(name, signal, peak):
    fade = int(0.02 * RATE)
    signal = signal.copy()
    signal[-fade:] *= np.linspace(1, 0, fade)
    signal = signal / np.max(np.abs(signal)) * peak
    pcm = (signal * 32767).astype("<i2").tobytes()
    command = ["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-",
               "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "6", str(OUT / f"{name}.ogg")]
    subprocess.run(command, input=pcm, check=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for index, pitch in enumerate([1.0, 0.92, 1.09], 1):
        save(f"chop_{index}", chop(np.random.default_rng(10 + index), pitch), 0.85)
        save(f"mine_{index}", mine(np.random.default_rng(20 + index), pitch), 0.75)
    save("shot_pistol", gunshot(np.random.default_rng(31), 0.9, 0.85, 9000, 0.16), 0.95)
    save("shot_rifle", gunshot(np.random.default_rng(32), 1.4, 1.1, 10000, 0.30), 0.97)
    save("shot_shotgun", gunshot(np.random.default_rng(33), 1.3, 1.45, 6500, 0.26), 0.97)
    save("shot_bow", bow(np.random.default_rng(34)), 0.7)
    save("dry_fire", dry_fire(np.random.default_rng(35)), 0.6)


if __name__ == "__main__":
    main()
