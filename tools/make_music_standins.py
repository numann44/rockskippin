#!/usr/bin/env python3
"""Synthesizes TEMPORARY background music loops for every throwable.

These are stand-ins until the real tracks from music pack 11 arrive (see the prompt pack). Each
throwable gets three layers of the same 8-bar loop, in the key and tempo of its music pack track:

    audio/music/<id>_calm.ogg    bass + chords (always playing during a run, also on the menu)
    audio/music/<id>_groove.ogg  drums / percussion (fades in with a PERFECT streak)
    audio/music/<id>_full.ogg    lead melody + sparkle (fades in with a longer streak)

All three have exactly the same length, so the game plays them in sync and only moves their
volumes. Loops are seamless: the tail of the last bar is folded back onto the start.

    python3 tools/make_music_standins.py            (needs numpy and ffmpeg with libvorbis)

To use a real track instead, drop OGG files with the same names into audio/music/.
"""
import os
import subprocess
import tempfile
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "audio", "music")
BARS = 8

MAJOR = [0, 2, 4, 5, 7, 9, 11]
MINOR = [0, 2, 3, 5, 7, 8, 10]
DORIAN = [0, 2, 3, 5, 7, 9, 10]
LYDIAN = [0, 2, 4, 6, 7, 9, 11]

# key: tonic in semitones from C4 (the same "key" as in throwables.gd FEEL)
# prog: scale degrees (0 = I) of the chord for each bar, 8 bars
# lead / chords / bass: timbres below, drums: pattern name, swing: 0..0.33 of an 8th
TRACKS = {
    "stone_classic": dict(bpm=92, key=0, scale=MAJOR, prog=[0, 4, 5, 3, 0, 4, 3, 4],
                          chords="guitar", bass="upright", drums="brush", lead="marimba", sparkle="glock", seed=1),
    "stone_pebble_small": dict(bpm=112, key=2, scale=MAJOR, prog=[0, 3, 4, 0, 5, 3, 4, 4],
                               chords="toypiano", bass="staccato", drums="woodblock", lead="kalimba", sparkle="glock", seed=2),
    "stone_heavy": dict(bpm=76, key=0, scale=MINOR, prog=[0, 5, 3, 4, 0, 5, 3, 4],
                        chords="pizz_low", bass="tuba", drums="stomp", lead="bassoon", sparkle=None, seed=3, lead_oct=-1),
    "stone_heart": dict(bpm=84, key=3, scale=MAJOR, prog=[0, 5, 3, 4, 0, 5, 1, 4],
                        chords="epiano", bass="round", drums="heartbeat", lead="celesta", sparkle="glock", seed=4),
    "obj_pancake": dict(bpm=88, key=-2, scale=MAJOR, prog=[0, 5, 1, 4, 0, 5, 1, 4], swing=0.3,
                        chords="piano", bass="walking", drums="brush", lead="mute_trumpet", sparkle=None, seed=5),
    "obj_vinyl": dict(bpm=96, key=2, scale=DORIAN, prog=[0, 3, 0, 3, 0, 3, 6, 4],
                      chords="clav", bass="funk", drums="break", lead="horns", sparkle=None, seed=6, crackle=True),
    "obj_pizza_slice": dict(bpm=116, key=-3, scale=MAJOR, prog=[0, 4, 4, 0, 0, 3, 4, 0],
                            chords="accordion", bass="oompah", drums="tambourine", lead="mandolin", sparkle=None, seed=7),
    "obj_frisbee": dict(bpm=100, key=2, scale=LYDIAN, prog=[0, 1, 0, 1, 5, 4, 1, 4],
                        chords="guitar", bass="round", drums="bongos", lead="steelpan", sparkle=None, seed=8),
    "obj_cookie": dict(bpm=90, key=1, scale=MAJOR, prog=[0, 3, 5, 4, 0, 3, 1, 4],
                       chords="piano", bass="pluck_cello", drums="brush", lead="clarinet", sparkle="xylo", seed=9),
    "obj_rubber_duck_flat": dict(bpm=104, key=-2, scale=MAJOR, prog=[0, 0, 3, 0, 4, 4, 0, 4],
                                 chords="ragtime", bass="tuba", drums="woodblock", lead="xylo", sparkle=None, seed=10),
    "obj_crystal_shard": dict(bpm=80, key=-3, scale=LYDIAN, prog=[0, 1, 0, 1, 5, 1, 3, 4],
                              chords="harp", bass="sub", drums="soft", lead="musicbox", sparkle="glock", seed=11),
    "obj_golden_stone": dict(bpm=96, key=0, scale=MAJOR, prog=[0, 3, 4, 0, 5, 1, 4, 4],
                             chords="harpsichord", bass="upright", drums="march", lead="brass", sparkle="glock", seed=12),
}


# ----------------------------------------------------------------- sound building blocks

def hz(semi):
    """Frequency of a note in semitones from C4."""
    return 261.6256 * 2.0 ** (semi / 12.0)


def t_axis(sec):
    return np.arange(int(sec * SR)) / SR


def adsr(n, a=0.005, d=0.2, s=0.0, r=0.05, hold=None):
    """Envelope over n samples: attack, exponential decay to sustain, release at the end."""
    t = np.arange(n) / SR
    e = np.where(t < a, t / max(a, 1e-6), s + (1 - s) * np.exp(-(t - a) / max(d, 1e-6)))
    rel = int(r * SR)
    if rel > 0 and n > rel:
        e[-rel:] *= np.linspace(1, 0, rel)
    return e


def lp(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return y


def lp_fast(x, cutoff):
    """One-pole low-pass in the frequency domain (fast, close enough for stand-ins)."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    h = 1.0 / np.sqrt(1.0 + (f / cutoff) ** 2)
    return np.fft.irfft(np.fft.rfft(x) * h, len(x))


def hp_fast(x, cutoff):
    f = np.fft.rfftfreq(len(x), 1 / SR)
    h = (f / cutoff) / np.sqrt(1.0 + (f / cutoff) ** 2)
    return np.fft.irfft(np.fft.rfft(x) * h, len(x))


def partials(f, sec, ratios, gains, decays, vib=0.0, vib_hz=5.0):
    t = t_axis(sec)
    out = np.zeros_like(t)
    ph = 2 * np.pi * f * (t + (vib / (2 * np.pi * vib_hz)) * np.sin(2 * np.pi * vib_hz * t) if vib else t)
    for r, g, d in zip(ratios, gains, decays):
        out += g * np.sin(ph * r) * np.exp(-t / d)
    return out


def ks(f, sec, bright=0.5, decay=0.996, rng=None):
    """Karplus-Strong plucked string."""
    n = int(sec * SR)
    period = max(2, int(SR / f))
    rng = rng or np.random.default_rng(0)
    buf = rng.uniform(-1, 1, period)
    buf = lp_fast(buf, 800 + 7000 * bright) if period > 64 else buf
    out = np.empty(n)
    idx = 0
    for i in range(n):
        v = buf[idx]
        nxt = buf[(idx + 1) % period]
        buf[idx] = decay * (0.5 * (v + nxt))
        out[i] = v
        idx = (idx + 1) % period
    return out


def reed(f, sec, bright=1500, vib=0.006, attack=0.04, odd=True):
    """Soft reed/brass: band-limited square-ish or saw-ish tone, filtered, with vibrato."""
    t = t_axis(sec)
    vibr = 1 + vib * np.sin(2 * np.pi * 5.2 * t) * np.clip(t / 0.25, 0, 1)
    ph = 2 * np.pi * f * np.cumsum(vibr) / SR
    out = np.zeros_like(t)
    for k in range(1, 12):
        if odd and k % 2 == 0:
            g = 0.12 / k
        else:
            g = 1.0 / k
        if f * k > 9000:
            break
        out += g * np.sin(k * ph)
    out = lp_fast(out, bright)
    return out * adsr(len(t), attack, 0.6, 0.65, 0.06)


def noise(sec, rng):
    return rng.uniform(-1, 1, int(sec * SR))


# ----------------------------------------------------------------- instruments

def inst(name, f, sec, vel, rng):
    """One note of an instrument; vel 0..1."""
    if name == "marimba":
        x = partials(f, sec, (1, 3.99, 10.1), (1, 0.35, 0.08), (0.35, 0.08, 0.02))
    elif name == "glock":
        x = partials(f * 2, sec, (1, 2.76, 5.4), (1, 0.3, 0.1), (0.6, 0.2, 0.08)) * 0.5
    elif name == "kalimba":
        x = partials(f, sec, (1, 5.9, 2.0), (1, 0.25, 0.15), (0.45, 0.05, 0.1))
    elif name == "celesta":
        x = partials(f * 2, sec, (1, 3.0, 4.1), (1, 0.2, 0.08), (0.7, 0.15, 0.06)) * 0.7
    elif name == "musicbox":
        x = partials(f * 2, sec, (1, 4.2, 6.8), (1, 0.3, 0.12), (0.9, 0.12, 0.05)) * 0.7
    elif name == "xylo":
        x = partials(f * 2, sec, (1, 3.0, 9.8), (1, 0.4, 0.1), (0.18, 0.05, 0.02))
    elif name == "steelpan":
        x = partials(f, sec, (1, 2.0, 3.0, 4.0), (1, 0.55, 0.25, 0.2), (0.5, 0.3, 0.12, 0.08))
        x *= adsr(len(x), 0.012, 1.0, 1.0, 0.03)
    elif name in ("guitar", "mandolin", "harp", "pizz_low", "pluck_cello", "harpsichord"):
        bright = {"guitar": 0.35, "mandolin": 0.7, "harp": 0.45, "pizz_low": 0.3, "pluck_cello": 0.3,
                  "harpsichord": 0.95}[name]
        dec = {"guitar": 0.996, "mandolin": 0.993, "harp": 0.998, "pizz_low": 0.99, "pluck_cello": 0.993,
               "harpsichord": 0.995}[name]
        x = ks(f, sec, bright, dec, rng)
        if name == "mandolin":
            # tremolo picking
            t = t_axis(sec)
            x = x * (0.6 + 0.4 * np.abs(np.sin(2 * np.pi * 7.5 * t)))
    elif name in ("piano", "toypiano", "ragtime"):
        st = {"piano": (1, 2.0, 3.0, 4.01), "toypiano": (1, 2.9, 5.1, 7.3), "ragtime": (1, 2.003, 3.01, 4.02)}[name]
        dec = {"piano": (1.2, 0.5, 0.3, 0.2), "toypiano": (0.5, 0.2, 0.1, 0.05), "ragtime": (0.6, 0.35, 0.2, 0.12)}[name]
        x = partials(f, sec, st, (1, 0.4, 0.2, 0.1), dec)
        if name == "ragtime":
            x += 0.6 * partials(f * 1.004, sec, st, (1, 0.4, 0.2, 0.1), dec)
        x *= adsr(len(x), 0.003, 10, 1.0, 0.05)
    elif name == "epiano":
        x = partials(f, sec, (1, 2.0, 14.0), (1, 0.15, 0.06), (1.4, 0.6, 0.05))
        t = t_axis(sec)
        x *= 1 + 0.12 * np.sin(2 * np.pi * 4.5 * t)
    elif name == "clav":
        x = ks(f, sec, 0.9, 0.985, rng)
        x = hp_fast(x, 300)
    elif name == "accordion":
        x = reed(f, sec, 2200, 0.0, 0.03) + 0.7 * reed(f * 1.006, sec, 2200, 0.0, 0.03)
    elif name in ("clarinet",):
        x = reed(f, sec, 1800, 0.008, 0.05, odd=True)
    elif name == "bassoon":
        x = reed(f, sec, 900, 0.006, 0.05, odd=False)
    elif name == "mute_trumpet":
        x = reed(f, sec, 1300, 0.01, 0.04, odd=False)
    elif name in ("horns", "brass"):
        x = reed(f, sec, 2000, 0.005, 0.03, odd=False) + 0.6 * reed(f * 1.5, sec, 1600, 0.005, 0.03, odd=False)
    # bass
    elif name in ("upright", "walking", "pluck_bass"):
        x = partials(f, sec, (1, 2, 3), (1, 0.5, 0.2), (0.5, 0.25, 0.12))
        x *= adsr(len(x), 0.008, 10, 1.0, 0.04)
    elif name == "staccato":
        x = partials(f, sec, (1, 2), (1, 0.4), (0.15, 0.08))
    elif name == "round":
        x = partials(f, sec, (1, 2), (1, 0.25), (0.8, 0.3))
    elif name == "sub":
        x = partials(f, sec, (1,), (1,), (2.0,)) * adsr(int(sec * SR), 0.05, 10, 1.0, 0.1)
    elif name == "tuba":
        x = reed(f, sec, 600, 0.0, 0.03, odd=False) * 1.4
    elif name == "funk":
        x = partials(f, sec, (1, 2, 3, 4), (1, 0.6, 0.35, 0.2), (0.4, 0.2, 0.12, 0.08))
    elif name == "oompah":
        x = reed(f, sec, 650, 0.0, 0.02, odd=False) * 1.4
    else:
        raise ValueError(name)
    if len(x) < int(sec * SR):
        x = np.pad(x, (0, int(sec * SR) - len(x)))
    x = x[: int(sec * SR)]
    # short fade out at the note end avoids clicks
    r = min(len(x), int(0.01 * SR))
    if r:
        x[-r:] *= np.linspace(1, 0, r)
    return x * vel


# ----------------------------------------------------------------- drums

def kick(rng, soft=1.0):
    t = t_axis(0.3)
    f = 50 + 90 * np.exp(-t / 0.03)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / (0.12 * soft)) * 0.9


def snare(rng, brush=False):
    n = noise(0.25 if brush else 0.18, rng)
    if brush:
        x = lp_fast(hp_fast(n, 1500), 6000) * adsr(len(n), 0.01, 0.08, 0.0, 0.02)
        return x * 0.45
    t = t_axis(0.18)
    body = np.sin(2 * np.pi * 190 * t) * np.exp(-t / 0.04)
    return (0.5 * body + lp_fast(hp_fast(n, 1200), 7000) * np.exp(-t / 0.06)) * 0.6


def hat(rng, open_=False):
    n = noise(0.12 if open_ else 0.05, rng)
    x = hp_fast(n, 7000) * adsr(len(n), 0.001, 0.05 if open_ else 0.015, 0, 0.005)
    return x * 0.35


def shaker(rng):
    n = noise(0.07, rng)
    return hp_fast(n, 5000) * adsr(len(n), 0.015, 0.025, 0, 0.01) * 0.3


def wood(rng, pitch=900):
    t = t_axis(0.08)
    return np.sin(2 * np.pi * pitch * t) * np.exp(-t / 0.018) * 0.5


def tambourine(rng):
    n = noise(0.15, rng)
    t = t_axis(0.15)
    jingle = hp_fast(n, 6000) * np.exp(-t / 0.05) * (0.7 + 0.3 * np.sin(2 * np.pi * 60 * t))
    return jingle * 0.4


def bongo(rng, hi=True):
    t = t_axis(0.2)
    f0 = 420 if hi else 300
    f = f0 * (1 + 0.15 * np.exp(-t / 0.01))
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.07) * 0.5


def clap(rng):
    n = noise(0.2, rng)
    t = t_axis(0.2)
    env = sum(np.exp(-np.clip(t - d, 0, None) / 0.008) * (t >= d) for d in (0, 0.01, 0.02)) / 3
    env += 0.5 * np.exp(-np.clip(t - 0.03, 0, None) / 0.06) * (t >= 0.03)
    return lp_fast(hp_fast(n, 900), 5000) * env * 0.4


def timp(rng):
    t = t_axis(0.5)
    return (np.sin(2 * np.pi * 98 * t) + 0.3 * np.sin(2 * np.pi * 150 * t)) * np.exp(-t / 0.25) * 0.4


# pattern: list of (16th index within a bar, sound, gain)
def drum_pattern(name, rng):
    k = lambda: kick(rng)
    if name == "brush":
        p = [(0, "k", 0.7), (8, "k", 0.5), (4, "sb", 1), (12, "sb", 1)] + [(i, "sh", 0.8) for i in range(0, 16, 2)]
    elif name == "woodblock":
        p = [(0, "k", 0.6), (8, "k", 0.5), (4, "w", 1), (12, "w", 1), (14, "w2", 0.6)] + [(i, "sh", 0.7) for i in range(0, 16, 2)]
    elif name == "stomp":
        p = [(0, "k", 1.0), (8, "k", 0.9), (4, "tp", 0.8), (12, "tp", 0.8), (6, "sh", 0.6), (14, "sh", 0.6)]
    elif name == "heartbeat":
        p = [(0, "k", 0.8), (2, "k", 0.5), (8, "k", 0.8), (10, "k", 0.5), (4, "sb", 0.7), (12, "sb", 0.7)] + [(i, "sh", 0.5) for i in range(2, 16, 4)]
    elif name == "break":
        p = [(0, "k", 1), (7, "k", 0.6), (10, "k", 0.8), (4, "s", 1), (12, "s", 1)] + [(i, "h", 0.9 if i % 4 == 0 else 0.6) for i in range(0, 16, 2)] + [(14, "ho", 0.6)]
    elif name == "tambourine":
        p = [(0, "k", 0.8), (4, "k", 0.7), (8, "k", 0.8), (12, "k", 0.7), (2, "tm", 0.9), (6, "tm", 0.9), (10, "tm", 0.9), (14, "tm", 0.9), (4, "s", 0.4), (12, "s", 0.4)]
    elif name == "bongos":
        p = [(0, "k", 0.6), (8, "k", 0.5), (4, "cl", 0.8), (12, "cl", 0.8), (0, "bh", 0.7), (3, "bl", 0.6), (6, "bh", 0.6), (10, "bl", 0.6), (11, "bh", 0.5), (14, "bh", 0.6)] + [(i, "sh", 0.5) for i in range(0, 16, 2)]
    elif name == "soft":
        p = [(0, "k", 0.5), (8, "k", 0.35), (4, "w3", 0.5), (12, "w3", 0.5)] + [(i, "sh", 0.4) for i in range(0, 16, 4)]
    elif name == "march":
        p = [(0, "k", 0.6), (8, "k", 0.5), (0, "tp", 0.6), (4, "s", 0.7), (12, "s", 0.7), (14, "s", 0.35), (15, "s", 0.45)] + [(i, "sh", 0.4) for i in range(0, 16, 2)]
    else:
        raise ValueError(name)
    sounds = {"k": k(), "sb": snare(rng, True), "s": snare(rng), "sh": shaker(rng), "h": hat(rng), "ho": hat(rng, True),
              "w": wood(rng, 900), "w2": wood(rng, 1250), "w3": wood(rng, 2400) * 0.5, "tp": timp(rng), "tm": tambourine(rng),
              "bh": bongo(rng, True), "bl": bongo(rng, False), "cl": clap(rng)}
    return p, sounds


# ----------------------------------------------------------------- composing

def chord_notes(scale, degree, key, octave=0):
    """Triad (plus 7th sometimes) on a scale degree, as semitones from C4."""
    out = []
    for step in (0, 2, 4):
        d = degree + step
        out.append(key + scale[d % 7] + 12 * (d // 7) + 12 * octave)
    return out


def place(buf, x, at):
    i = int(at * SR)
    if i >= len(buf):
        return
    end = min(len(buf), i + len(x))
    buf[i:end] += x[: end - i]


def swing_time(sixteenth, s16, swing):
    """Time of a 16th index; swing delays the off-beat 8ths."""
    t = sixteenth * s16
    if swing and sixteenth % 4 == 2:
        t += swing * 2 * s16
    return t


def make_melody(cfg, rng):
    """A 2-bar motif, repeated with variations, as (start 16th, length 16ths, scale step) per bar."""
    rhythms = [
        [(0, 3), (3, 1), (4, 4), (8, 2), (10, 2), (12, 4)],
        [(0, 2), (2, 2), (4, 2), (6, 2), (8, 6), (14, 2)],
        [(0, 4), (4, 2), (6, 2), (8, 4), (12, 2), (14, 2)],
        [(2, 2), (4, 2), (6, 4), (10, 2), (12, 4)],
        [(0, 6), (6, 2), (8, 8)],
    ]
    motif = []
    for b in range(2):
        r = rhythms[rng.integers(len(rhythms))]
        motif.append(r)
    bars = []
    step = 4
    for bar in range(BARS):
        r = motif[bar % 2] if bar < 6 else rhythms[(bar + int(cfg["seed"])) % len(rhythms)]
        notes = []
        deg = cfg["prog"][bar]
        chord_steps = [deg, deg + 2, deg + 4]
        for j, (st, ln) in enumerate(r):
            if j == 0 or (st % 8 == 0):
                # strong beats land on a chord tone near the last note
                cands = [c + 7 * o for c in chord_steps for o in (0, 1)]
                step = min(cands, key=lambda c: abs(c - step) + rng.uniform(0, 1.5))
            else:
                step += int(rng.choice([-2, -1, -1, 1, 1, 2]))
            step = int(np.clip(step, 0, 11))
            notes.append((st, ln, step))
        if bar == BARS - 1:
            # last note leads back to the start
            notes[-1] = (notes[-1][0], notes[-1][1], 4)
        bars.append(notes)
    return bars


def render(tid, cfg):
    rng = np.random.default_rng(cfg["seed"])
    beat = 60.0 / cfg["bpm"]
    bar_len = 4 * beat
    s16 = beat / 4
    total = BARS * bar_len
    tail = 2.0
    n = int((total + tail) * SR)
    calm = np.zeros(n)
    groove = np.zeros(n)
    full = np.zeros(n)
    key = cfg["key"]
    scale = cfg["scale"]
    swing = cfg.get("swing", 0.0)

    # chords and bass
    for bar in range(BARS):
        t0 = bar * bar_len
        deg = cfg["prog"][bar]
        notes = chord_notes(scale, deg, key, 0)
        ch = cfg["chords"]
        if ch in ("guitar", "harp", "harpsichord", "toypiano", "pizz_low"):
            # arpeggio / picking pattern
            seq = [0, 1, 2, 1, 0, 2, 1, 2] if ch != "harp" else [0, 1, 2, 3, 2, 1, 0, 1]
            octv = -12 if ch == "pizz_low" else 0
            for i, s in enumerate(seq):
                idx = s % 3
                f = hz(notes[idx] + octv + (12 if s == 3 else 0))
                at = t0 + swing_time(i * 2, s16, swing)
                place(calm, inst(ch, f, 2 * beat, 0.32, rng), at)
        elif ch in ("piano", "epiano", "ragtime"):
            hits = [0, 6, 8, 14] if ch != "ragtime" else [2, 6, 10, 14]
            for h in hits:
                for nt in notes:
                    place(calm, inst(ch, hz(nt), 1.6 * beat, 0.22, rng), t0 + swing_time(h, s16, swing))
        elif ch in ("clav",):
            for h in [0, 3, 6, 8, 11, 14]:
                for nt in notes:
                    place(calm, inst(ch, hz(nt), 0.6 * beat, 0.2, rng), t0 + h * s16)
        elif ch == "accordion":
            for h in [4, 12, 6, 14]:
                for nt in notes:
                    place(calm, inst(ch, hz(nt), 0.8 * beat, 0.11, rng), t0 + h * s16)
        else:
            raise ValueError(ch)

        # bass
        root = key + scale[deg % 7] - 24
        fifth = key + scale[(deg + 4) % 7] - 24
        if fifth > root + 7:
            fifth -= 12
        b = cfg["bass"]
        if b in ("walking",):
            seq = [root, root + scale[(deg + 2) % 7] - scale[deg % 7], fifth, fifth + 2]
            for i, nt in enumerate(seq):
                place(calm, inst("upright", hz(nt), beat * 0.95, 0.75, rng), t0 + swing_time(i * 4, s16, swing))
        elif b in ("oompah",):
            for i, nt in enumerate([root, fifth, root, fifth]):
                place(calm, inst("oompah", hz(nt), beat * 0.45, 0.5, rng), t0 + i * beat)
        elif b == "tuba":
            for i, nt in enumerate([root, fifth]):
                place(calm, inst("tuba", hz(nt), beat * 0.9, 0.55, rng), t0 + i * 2 * beat)
        elif b == "funk":
            for h, nt in [(0, root), (3, root + 12), (6, root), (10, fifth), (12, root), (14, root + 12)]:
                place(calm, inst("funk", hz(nt), s16 * 1.8, 0.7, rng), t0 + h * s16)
        elif b == "staccato":
            for h, nt in [(0, root), (4, fifth), (8, root), (12, fifth), (14, root)]:
                place(calm, inst("staccato", hz(nt), s16 * 1.5, 0.8, rng), t0 + h * s16)
        elif b == "sub":
            place(calm, inst("sub", hz(root), bar_len * 0.98, 0.6, rng), t0)
        elif b == "pluck_cello":
            for h, nt in [(0, root), (6, fifth), (8, root), (14, fifth)]:
                place(calm, inst("pizz_low", hz(nt + 12), beat * 1.2, 0.7, rng), t0 + swing_time(h, s16, swing))
        else:
            for h, nt in [(0, root), (8, fifth), (14, root)]:
                place(calm, inst(b, hz(nt), beat * 1.5, 0.75, rng), t0 + swing_time(h, s16, swing))

    # drums
    pat, sounds = drum_pattern(cfg["drums"], rng)
    for bar in range(BARS):
        t0 = bar * bar_len
        for i, s, g in pat:
            jitter = rng.uniform(-0.004, 0.004)
            gain = g * rng.uniform(0.85, 1.0)
            place(groove, sounds[s] * gain, t0 + swing_time(i, s16, swing) + max(0.0, jitter))
        if bar % 4 == 3 and cfg["drums"] not in ("soft", "heartbeat"):
            # little fill at the end of each phrase
            for i in (13, 14, 15):
                place(groove, sounds["s" if "s" in sounds else "sb"] * 0.35 * (i - 12), t0 + i * s16)

    # lead melody and sparkle
    oct_ = cfg.get("lead_oct", 0)
    for bar, notes in enumerate(make_melody(cfg, rng)):
        t0 = bar * bar_len
        for st, ln, step in notes:
            semi = key + scale[step % 7] + 12 * (step // 7) + 12 * oct_
            dur = ln * s16 * 0.95 + 0.25
            place(full, inst(cfg["lead"], hz(semi), dur, 0.42, rng), t0 + swing_time(st, s16, swing))
    if cfg.get("sparkle"):
        for bar in range(BARS):
            t0 = bar * bar_len
            notes = chord_notes(scale, cfg["prog"][bar], key, 1)
            for i, h in enumerate([2, 7, 10, 15] if bar % 2 else [3, 11]):
                place(full, inst(cfg["sparkle"], hz(notes[i % 3]), 1.0, 0.12, rng), t0 + swing_time(h, s16, swing))
    if cfg.get("crackle"):
        cr = np.zeros(n)
        pos = rng.integers(0, n - 200, int(total * 14))
        for p in pos:
            cr[p] += rng.uniform(-1, 1) * rng.uniform(0.2, 1.0)
        cr = hp_fast(cr, 2500) * 0.25
        calm += cr

    # Fold the tail back onto the start so the loop is seamless, then trim
    out = []
    for x in (calm, groove, full):
        L = int(total * SR)
        y = x[:L].copy()
        y[: n - L] += x[L:]
        out.append(y)
    return out


def write_ogg(path, x, peak):
    x = x / peak * 0.8
    x = np.clip(x, -1, 1)
    pcm = (x * 32767).astype(np.int16)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        tmp_path = tmp.name
    with wave.open(tmp_path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", tmp_path, "-c:a", "libvorbis", "-q:a", "2", path], check=True)
    os.unlink(tmp_path)


def main():
    os.makedirs(OUT, exist_ok=True)
    only = os.environ.get("ONLY")
    for tid, cfg in TRACKS.items():
        if only and tid != only:
            continue
        calm, groove, full = render(tid, cfg)
        # Balance the layers against each other, then one shared peak so their mix never clips
        calm *= 0.16 / (np.sqrt(np.mean(calm ** 2)) + 1e-9)
        groove *= 0.09 / (np.sqrt(np.mean(groove ** 2)) + 1e-9)
        full *= 0.11 / (np.sqrt(np.mean(full ** 2)) + 1e-9)
        peak = max(np.max(np.abs(calm + groove + full)), 1e-9)
        for name, x in (("calm", calm), ("groove", groove), ("full", full)):
            write_ogg(os.path.join(OUT, f"{tid}_{name}.ogg"), x, peak)
        print(tid, "%.1f s" % (len(calm) / SR))


if __name__ == "__main__":
    main()
