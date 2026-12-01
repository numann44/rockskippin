#!/usr/bin/env python3
"""Synthesizes every throwable's own sounds into audio/throwables/<id>_<kind>.wav.

kinds: throw, skip (EARLY/LATE contact), perfect (brighter contact with a tonal layer; the game
raises its pitch along a pentatonic scale with the PERFECT streak), sink (end of the run).
Everything is generated from sine waves and filtered noise, so it is reproducible:

    python3 tools/make_throwable_sfx.py

To use a recorded sound instead, drop a WAV with the same name into audio/throwables/.
"""
import os
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "audio", "throwables")
rng = np.random.default_rng(7)

# Loudness targets (RMS of the audible part) per kind, matched to the general sounds
TARGET = {"throw": 0.15, "skip": 0.16, "perfect": 0.18, "sink": 0.13}
PEAK = 0.85
# Longest allowed length per kind (a run has many skips: short tails keep voices free)
MAX_LEN = {"throw": 0.5, "skip": 0.24, "perfect": 0.5, "sink": 1.2}


# ----------------------------------------------------------------- building blocks

def silence(sec):
    return np.zeros(int(SR * sec))


def t_axis(sec):
    return np.arange(int(SR * sec)) / SR


def env(sec, attack=0.003, decay=0.1, hold=0.0):
    t = t_axis(sec)
    e = np.minimum(1.0, t / max(attack, 1e-4))
    e *= np.where(t < attack + hold, 1.0, np.exp(-(t - attack - hold) / max(decay, 1e-4)))
    return e


def sweep_sine(sec, f0, f1, curve=1.0, vib=0.0, vib_hz=0.0):
    t = t_axis(sec)
    k = (t / sec) ** curve
    f = f0 + (f1 - f0) * k
    if vib:
        f = f * (1.0 + vib * np.sin(2 * np.pi * vib_hz * t))
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def noise(sec):
    return rng.uniform(-1.0, 1.0, int(SR * sec))


def onepole_lp(x, cutoff):
    """One-pole low-pass; cutoff may be a number or an array (sweeping)."""
    c = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = 1.0 - np.exp(-2 * np.pi * c / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def bandpass(x, lo, hi):
    return onepole_lp(x, hi) - onepole_lp(onepole_lp(x, hi), lo)


def fft_band(x, center, width):
    """Smooth gaussian band-pass in the frequency domain (fixed band)."""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= np.exp(-0.5 * ((f - center) / width) ** 2)
    return np.fft.irfft(X, len(x))


def mix(*parts):
    """parts: (signal, start_sec, gain)"""
    end = max(int(s * SR) + len(sig) for sig, s, g in parts)
    out = np.zeros(end)
    for sig, s, g in parts:
        i = int(s * SR)
        out[i:i + len(sig)] += sig * g
    return out


def bell(f, sec=0.5, ratios=(1.0, 2.0, 3.0), gains=(1.0, 0.35, 0.15), decay=0.18):
    t = t_axis(sec)
    out = np.zeros_like(t)
    for r, g in zip(ratios, gains):
        out += g * np.sin(2 * np.pi * f * r * t) * np.exp(-t / (decay / (0.6 + 0.4 * r)))
    return out * np.minimum(1.0, t / 0.002)


def plop(f0, sec=0.09, rise=1.8, decay=0.035):
    """A water drop: a resonant bubble whose pitch rises quickly."""
    return sweep_sine(sec, f0, f0 * rise, curve=0.6) * env(sec, 0.002, decay)


def splash_noise(sec=0.12, cutoff=3500, decay=0.04):
    return onepole_lp(noise(sec), cutoff) * env(sec, 0.001, decay)


def click(sec=0.01, cutoff=6000):
    return onepole_lp(noise(sec), cutoff) * env(sec, 0.0005, 0.002)


def whoosh(sec, f_lo, f_hi, peak_at=0.55, q=0.6):
    t = t_axis(sec)
    center = f_lo + (f_hi - f_lo) * np.sin(np.pi * np.clip(t / sec, 0, 1)) ** 1.5
    n = noise(sec)
    y = onepole_lp(n, center * (1 + q)) - onepole_lp(onepole_lp(n, center * (1 + q)), center * (1 - q * 0.8))
    shape = np.sin(np.pi * np.clip(t / sec, 0, 1) ** (np.log(0.5) / np.log(peak_at))) ** 2
    return y * shape


def bubbles(sec, count, f_lo, f_hi, size=0.06):
    out = silence(sec)
    for _ in range(count):
        s = rng.uniform(0.0, sec - size - 0.01)
        f = rng.uniform(f_lo, f_hi)
        b = plop(f, size, rise=rng.uniform(1.5, 2.3), decay=size * 0.4) * rng.uniform(0.35, 1.0)
        i = int(s * SR)
        out[i:i + len(b)] += b
    return out


def saw(sec, f0, f1, curve=1.0):
    t = t_axis(sec)
    f = f0 + (f1 - f0) * (t / sec) ** curve
    ph = np.cumsum(f) / SR
    return 2.0 * (ph - np.floor(ph + 0.5))


def crunch(sec, density=900, lo=900, hi=5000):
    n = int(SR * sec)
    grains = (rng.uniform(0, 1, n) < density / SR) * rng.uniform(-1, 1, n)
    g = bandpass(grains * 6.0 + noise(sec) * 0.08, lo, hi)
    return g * env(sec, 0.002, sec * 0.45)


def finish(x, kind):
    x = np.asarray(x, dtype=float)[: int(MAX_LEN[kind] * SR)].copy()
    # Short fades so nothing clicks
    fi, fo = int(0.002 * SR), int(0.04 * SR)
    x[:fi] *= np.linspace(0, 1, fi)
    x[-fo:] *= np.linspace(1, 0, fo)
    x = x - np.mean(x)
    loud = np.abs(x) > 0.02 * np.abs(x).max()
    rms = np.sqrt(np.mean(x[loud] ** 2))
    x *= TARGET[kind] / max(rms, 1e-6)
    # Soft limiter instead of a hard clip, then a peak ceiling
    x = np.tanh(x * 1.4) / 1.4
    if np.abs(x).max() > PEAK:
        x *= PEAK / np.abs(x).max()
    return x


def write(name, x):
    os.makedirs(OUT, exist_ok=True)
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


# Notes (Hz)
C5, D5, E5, G5, A5 = 523.25, 587.33, 659.25, 783.99, 880.0
C6, D6, E6, G6, A6 = 1046.5, 1174.66, 1318.51, 1567.98, 1760.0
C7, E7, G7 = 2093.0, 2637.02, 3135.96


# ----------------------------------------------------------------- the throwables

def stone_classic():
    skip = mix((plop(520, 0.1), 0, 1.0), (splash_noise(0.12, 3000, 0.035), 0, 0.45), (click(), 0, 0.4))
    perfect = mix((skip, 0, 1.0), (bell(C6, 0.45), 0.005, 0.55), (bell(G6, 0.35), 0.03, 0.25))
    throw = mix((whoosh(0.3, 400, 1600), 0, 1.0))
    sink = mix((plop(180, 0.22, 1.7, 0.09), 0, 1.0), (splash_noise(0.25, 1800, 0.08), 0, 0.5),
               (bubbles(0.8, 7, 320, 800), 0.12, 0.45))
    return throw, skip, perfect, sink


def stone_pebble_small():
    skip = mix((plop(1150, 0.05, 1.6, 0.018), 0, 1.0), (click(0.008, 8000), 0, 0.5),
               (splash_noise(0.05, 6000, 0.012), 0, 0.25))
    perfect = mix((skip, 0, 1.0), (bell(C7, 0.3, decay=0.1), 0.004, 0.45), (bell(E7, 0.25, decay=0.08), 0.035, 0.3))
    throw = whoosh(0.18, 900, 2600)
    sink = mix((plop(900, 0.07, 1.9, 0.025), 0, 1.0), (bubbles(0.35, 3, 900, 1500, 0.04), 0.06, 0.5))
    return throw, skip, perfect, sink


def stone_heavy():
    thud = sweep_sine(0.25, 105, 55, 0.5) * env(0.25, 0.002, 0.09)
    skip = mix((thud, 0, 1.0), (onepole_lp(noise(0.18), 500) * env(0.18, 0.001, 0.05), 0, 0.8),
               (plop(230, 0.14, 1.6, 0.05), 0.005, 0.55), (splash_noise(0.2, 1800, 0.06), 0.01, 0.4))
    perfect = mix((skip, 0, 1.0), (bell(C5, 0.6, decay=0.28), 0.01, 0.55), (bell(G5, 0.5, decay=0.22), 0.04, 0.25))
    grumble = bandpass(saw(0.16, 150, 120), 300, 1100) * env(0.16, 0.02, 0.06, 0.04)
    throw = mix((whoosh(0.45, 200, 750), 0, 1.0), (grumble, 0.0, 0.7))
    sink = mix((sweep_sine(0.35, 90, 45, 0.5) * env(0.35, 0.002, 0.15), 0, 1.0),
               (plop(140, 0.3, 1.6, 0.12), 0, 0.8), (splash_noise(0.3, 1200, 0.1), 0, 0.6),
               (bubbles(0.9, 6, 150, 380, 0.12), 0.1, 0.8))
    return throw, skip, perfect, sink


def stone_heart():
    boop = sweep_sine(0.12, 640, 520, 0.7) * env(0.12, 0.008, 0.045)
    skip = mix((boop, 0, 1.0), (plop(600, 0.07), 0, 0.5), (splash_noise(0.08, 2500, 0.02), 0, 0.2))
    perfect = mix((boop, 0, 0.8), (bell(E6, 0.35, decay=0.14), 0.0, 0.55), (bell(A6, 0.45, decay=0.18), 0.09, 0.6))
    throw = mix((whoosh(0.26, 500, 1500), 0, 0.9), (sweep_sine(0.1, 520, 700) * env(0.1, 0.01, 0.04), 0.0, 0.3))
    aww = sweep_sine(0.7, 720, 360, 0.8, vib=0.03, vib_hz=6) * env(0.7, 0.03, 0.3, 0.15)
    sink = mix((plop(400, 0.12), 0, 0.6), (aww, 0.03, 0.7), (bubbles(0.8, 4, 500, 900), 0.15, 0.35))
    return throw, skip, perfect, sink


def obj_pancake():
    slap = bandpass(noise(0.07), 700, 2600) * env(0.07, 0.001, 0.016)
    body = sweep_sine(0.08, 170, 120) * env(0.08, 0.001, 0.025)
    squelch = sweep_sine(0.07, 300, 650, 0.6) * env(0.07, 0.004, 0.02)
    skip = mix((slap, 0, 1.0), (body, 0, 0.7), (squelch, 0.012, 0.4))
    sizzle = bandpass(noise(0.3), 5000, 9000) * env(0.3, 0.01, 0.1)
    perfect = mix((skip, 0, 1.0), (bell(G6, 0.4, decay=0.15), 0.008, 0.5), (sizzle, 0.02, 0.35))
    t = t_axis(0.32)
    throw = whoosh(0.32, 350, 1200) * (0.7 + 0.3 * np.sin(2 * np.pi * 22 * t))
    sink = mix((slap, 0, 0.7), (sweep_sine(0.25, 260, 520, 0.5) * env(0.25, 0.01, 0.08), 0.02, 0.6),
               (bandpass(noise(0.4), 300, 1200) * env(0.4, 0.05, 0.12), 0.05, 0.4),
               (bubbles(0.9, 5, 250, 600, 0.08), 0.25, 0.6))
    return throw, skip, perfect, sink


def obj_vinyl():
    n = noise(0.11)
    t = t_axis(0.11)
    center = 700 + 1900 * np.sin(np.pi * t / 0.11) ** 2
    scratch = (onepole_lp(n, center * 1.4) - onepole_lp(onepole_lp(n, center * 1.4), center * 0.6))
    scratch *= env(0.11, 0.005, 0.05)
    skip = mix((scratch, 0, 1.0), (plop(480, 0.06), 0.0, 0.35))
    chord = sum(onepole_lp(saw(0.18, f, f), 2600) for f in (C6, E6, G6)) / 3
    chord *= env(0.18, 0.003, 0.06)
    perfect = mix((scratch, 0, 0.8), (chord, 0.03, 0.65), (bell(C7, 0.3, decay=0.1), 0.03, 0.25))
    tt = t_axis(0.3)
    throw = mix((whoosh(0.3, 500, 1700) * (0.75 + 0.25 * np.sin(2 * np.pi * 38 * tt)), 0, 1.0))
    # Tape stop: a chord sliding down to a halt
    ts = t_axis(0.75)
    rate = np.exp(-ts * 3.2)
    ph = np.cumsum(rate) / SR
    tape = sum(np.sin(2 * np.pi * f * ph) for f in (C5, E5, G5)) / 3 * env(0.75, 0.005, 0.4, 0.2)
    sink = mix((tape, 0, 1.0), (plop(260, 0.15, 1.6, 0.06), 0.25, 0.5), (bubbles(0.5, 3, 300, 700), 0.4, 0.4))
    return throw, skip, perfect, sink


def obj_pizza_slice():
    flop = mix((sweep_sine(0.09, 250, 180) * env(0.09, 0.002, 0.03), 0, 1.0),
               (bandpass(noise(0.06), 400, 1500) * env(0.06, 0.001, 0.015), 0, 0.6))
    bwip = sweep_sine(0.06, 420, 860, 0.7) * env(0.06, 0.004, 0.02)
    skip = mix((flop, 0, 1.0), (bwip, 0.015, 0.45))
    perfect = mix((skip, 0, 1.0), (bell(D6, 0.42, decay=0.16), 0.01, 0.5), (crunch(0.06, 600), 0.0, 0.3))
    t = t_axis(0.32)
    throw = whoosh(0.32, 380, 1300) * (0.6 + 0.4 * np.abs(np.sin(2 * np.pi * 7 * t)))
    bwoop = sweep_sine(0.35, 520, 230, 0.8) * env(0.35, 0.01, 0.13)
    sink = mix((flop, 0, 0.8), (plop(300, 0.15), 0.01, 0.6), (bwoop, 0.06, 0.6), (bubbles(0.7, 4, 300, 700), 0.2, 0.4))
    return throw, skip, perfect, sink


def obj_frisbee():
    tok = bell(1300, 0.08, ratios=(1.0, 2.1), gains=(1.0, 0.4), decay=0.03)
    fwip = whoosh(0.1, 2200, 5200, peak_at=0.3)
    skip = mix((tok, 0, 0.9), (fwip, 0, 0.8), (plop(700, 0.06), 0.005, 0.3))
    whistle = sweep_sine(0.24, G6, G6 * 1.03, vib=0.012, vib_hz=7) * env(0.24, 0.02, 0.08, 0.06)
    perfect = mix((tok, 0, 0.8), (fwip, 0, 0.5), (whistle, 0.02, 0.45), (bell(G6, 0.3, decay=0.1), 0.0, 0.25))
    throw = whoosh(0.38, 1200, 4200, peak_at=0.4)
    wob = sweep_sine(0.75, 1250, 480, 0.8, vib=0.05, vib_hz=8) * env(0.75, 0.02, 0.3, 0.2)
    sink = mix((tok, 0, 0.5), (wob, 0.02, 0.45), (plop(500, 0.12), 0.5, 0.6), (bubbles(0.4, 2, 500, 900), 0.6, 0.3))
    return throw, skip, perfect, sink


def obj_cookie():
    skip = mix((crunch(0.09, 1100), 0, 1.0), (plop(560, 0.06), 0.004, 0.35))
    perfect = mix((crunch(0.1, 1300), 0, 0.9), (bell(A6, 0.4, decay=0.15), 0.006, 0.5), (bell(E7, 0.25, decay=0.08), 0.04, 0.2))
    throw = mix((whoosh(0.28, 450, 1500), 0, 1.0), (crunch(0.05, 500), 0.0, 0.35))
    sink = mix((crunch(0.14, 700, 500, 2500), 0, 0.8), (crunch(0.12, 400, 400, 1800), 0.18, 0.5),
               (plop(380, 0.12), 0.05, 0.5), (bubbles(0.8, 5, 300, 700), 0.25, 0.45))
    return throw, skip, perfect, sink


def obj_rubber_duck_flat():
    def squeak(sec, f0, fpk, f1):
        t = t_axis(sec)
        k = t / sec
        f = np.where(k < 0.35, f0 + (fpk - f0) * (k / 0.35), fpk + (f1 - fpk) * ((k - 0.35) / 0.65))
        ph = np.cumsum(f) / SR
        pulse = np.sign(np.sin(2 * np.pi * ph)) * 0.5 + np.sin(2 * np.pi * ph) * 0.5
        return bandpass(pulse, 700, 3200) * env(sec, 0.01, sec * 0.35, sec * 0.3)
    skip = mix((squeak(0.12, 950, 1300, 1050), 0, 1.0), (plop(600, 0.06), 0, 0.3))
    perfect = mix((squeak(0.09, 1100, 1450, 1250), 0, 0.9), (squeak(0.11, 1300, 1700, 1450), 0.09, 0.9))
    quack = bandpass(saw(0.15, 320, 260), 600, 1500) * env(0.15, 0.008, 0.05, 0.04)
    throw = mix((quack, 0, 0.9), (whoosh(0.25, 500, 1500), 0.02, 0.6))
    hiss = bandpass(noise(0.8), 2500, 7000) * env(0.8, 0.05, 0.3, 0.2)
    deflate = squeak(0.8, 1300, 1200, 330)
    sink = mix((deflate, 0, 0.8), (hiss, 0, 0.35), (bubbles(0.6, 5, 400, 900), 0.4, 0.4))
    return throw, skip, perfect, sink


def obj_crystal_shard():
    chime = lambda f, d=0.16: bell(f, 0.5, ratios=(1.0, 2.76, 5.4), gains=(1.0, 0.45, 0.2), decay=d)
    skip = mix((chime(C7, 0.09), 0, 0.8), (plop(800, 0.05), 0, 0.35), (click(0.006, 9000), 0, 0.3))
    perfect = mix((chime(C7), 0, 0.7), (chime(E7, 0.12), 0.04, 0.5), (chime(G7, 0.12), 0.08, 0.45))
    throw = mix((whoosh(0.3, 1500, 4500, peak_at=0.45), 0, 0.8), (chime(G7, 0.06), 0.05, 0.25))
    sink = mix((plop(600, 0.1), 0, 0.5), (chime(G7, 0.1), 0.05, 0.5), (chime(E7, 0.1), 0.2, 0.45),
               (chime(C7, 0.12), 0.35, 0.4), (chime(G6, 0.16), 0.5, 0.4))
    return throw, skip, perfect, sink


def obj_golden_stone():
    ting = lambda f, d=0.1: bell(f, 0.4, ratios=(1.0, 1.5, 2.0), gains=(1.0, 0.5, 0.3), decay=d)
    skip = mix((ting(E7, 0.06), 0, 0.75), (plop(520, 0.08), 0, 0.5), (click(), 0, 0.35))
    perfect = mix((ting(E7), 0, 0.7), (ting(E7 * 1.335, 0.14), 0.065, 0.6),
                  (bandpass(noise(0.3), 6000, 10000) * env(0.3, 0.01, 0.1), 0.06, 0.25))
    throw = mix((whoosh(0.3, 600, 2200), 0, 1.0), (ting(E7, 0.05), 0.06, 0.25))
    parts = [(plop(300, 0.15), 0, 0.5)]
    s, f, gap = 0.04, E7, 0.16
    for _ in range(6):
        parts.append((ting(f, 0.05), s, 0.45))
        s += gap
        gap *= 0.72
        f *= 0.93
    sink = mix(*parts, (bubbles(0.6, 3, 400, 800), 0.4, 0.35))
    return throw, skip, perfect, sink


ALL = {
    "stone_classic": stone_classic,
    "stone_pebble_small": stone_pebble_small,
    "stone_heavy": stone_heavy,
    "stone_heart": stone_heart,
    "obj_pancake": obj_pancake,
    "obj_vinyl": obj_vinyl,
    "obj_pizza_slice": obj_pizza_slice,
    "obj_frisbee": obj_frisbee,
    "obj_cookie": obj_cookie,
    "obj_rubber_duck_flat": obj_rubber_duck_flat,
    "obj_crystal_shard": obj_crystal_shard,
    "obj_golden_stone": obj_golden_stone,
}

if __name__ == "__main__":
    for tid, fn in ALL.items():
        for kind, x in zip(("throw", "skip", "perfect", "sink"), fn()):
            write(f"{tid}_{kind}", finish(x, kind))
        print("wrote", tid)
