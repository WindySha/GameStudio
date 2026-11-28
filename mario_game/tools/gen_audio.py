#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
gen_audio.py - procedural audio for the 汤圆 (Tangyuan the panda) platformer.

Everything is synthesised from scratch with numpy (additive synthesis, filtered
noise, a small convolution reverb).  All tunes are original compositions written
for this game as scale-degree melodies over common chord progressions.

Design notes
  * Timbres are deliberately soft: sine/triangle-like voices with a handful of
    quickly fading harmonics, nothing synthesised above 9 kHz, gentle percussion.
  * Music loops are rendered on a circular timeline: every note tail, echo and the
    reverb wrap around the loop length, so the end flows into the start exactly.
    Loop length = samples-per-16th x steps-per-bar x bars (always a whole number).
  * Sound effects are normalised to a common short-term A-weighted loudness with
    the peak kept inside 0.60-0.85; they start and end on an exact zero sample.
  * Music is normalised quieter (RMS about 0.10-0.12) so effects stay on top.

Usage:
    python tools/gen_audio.py            # generate every file, then verify
    python tools/gen_audio.py --check    # only verify the files already on disk
    python tools/gen_audio.py -v         # also print mix / composition diagnostics
    python tools/gen_audio.py --only zap,coin   # write only these effects (no music), then verify

Output (relative to the project root = parent of this script's directory):
    assets/audio/sfx/*.wav     16-bit mono PCM, 32000 Hz
    assets/audio/music/*.ogg   Ogg Vorbis stereo, 32000 Hz, seamless loops

The script is deterministic: a fixed seed drives every noise source and the Ogg
stream serial number (normally random) is rewritten to a constant, so re-running
it reproduces byte-identical files.

Dependencies: numpy, soundfile (libsndfile with Vorbis support).
"""
from __future__ import annotations

import argparse
import struct
import sys
import zlib
from pathlib import Path

import numpy as np
import soundfile as sf

# --------------------------------------------------------------------------- #
# Global settings
# --------------------------------------------------------------------------- #
SR = 32000                      # sample rate of every asset
SEED = 20261114                 # master seed for every noise source
ROOT = Path(__file__).resolve().parent.parent
SFX_DIR = ROOT / "assets" / "audio" / "sfx"
MUSIC_DIR = ROOT / "assets" / "audio" / "music"

TAU = 2.0 * np.pi
SQRT2 = float(np.sqrt(2.0))
FMAX = 9000.0                   # no synthesised partial above this (no piercing highs)

PEAK_LIMIT = 0.89               # hard requirement for every file (about -1 dBFS)
SFX_PEAK_RANGE = (0.60, 0.85)   # required peak window for sound effects
SFX_LOUD_TARGET = 0.30          # short-term A-weighted RMS aimed at by every SFX
MUSIC_RMS_RANGE = (0.08, 0.14)
MUSIC_LOUD_TARGET = 0.093      # sqrt(RMS * A-weighted RMS) aimed at by every music loop
MUSIC_CEIL = 0.80               # soft-limiter ceiling before Vorbis encoding
OGG_QUALITY = 0.4               # Vorbis quality (libsndfile compression_level = 1 - q)
OGG_SERIAL = 0x54414E47         # fixed Ogg stream serial -> reproducible bytes


def rng(tag: str) -> np.random.Generator:
    """Independent deterministic random stream for a named purpose."""
    return np.random.default_rng([SEED, zlib.crc32(tag.encode("utf-8"))])


# --------------------------------------------------------------------------- #
# Pitch helpers
# --------------------------------------------------------------------------- #
_NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
_PC_NAMES = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "G#", "A", "Bb", "B"]


def midi(name: str) -> int:
    """'C#5' / 'Bb4' -> MIDI note number (A4 = 69)."""
    i, acc = 1, 0
    while name[i] in "#b":
        acc += 1 if name[i] == "#" else -1
        i += 1
    return 12 * (int(name[i:]) + 1) + _NOTE[name[0]] + acc


def hz(m: float) -> float:
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


_QUAL = {
    "": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10),
    "maj7": (0, 4, 7, 11), "5": (0, 7),
}


def parse_chord(sym: str):
    """'F#m7' -> (root pitch class, intervals)."""
    i, acc = 1, 0
    while i < len(sym) and sym[i] in "#b":
        acc += 1 if sym[i] == "#" else -1
        i += 1
    return (_NOTE[sym[0]] + acc) % 12, _QUAL[sym[i:]]


def parse_prog(prog, spb):
    """List of bars ('G' or 'C:8 D:8') -> [(start_step, len, root_pc, intervals, symbol)]."""
    segs, t = [], 0
    for n, bar in enumerate(prog):
        parts = bar.split()
        if len(parts) == 1 and ":" not in parts[0]:
            parts = [f"{parts[0]}:{spb}"]
        tot = 0
        for p in parts:
            sym, ln = p.split(":")
            root, iv = parse_chord(sym)
            segs.append((t + tot, int(ln), root, iv, sym))
            tot += int(ln)
        assert tot == spb, f"chord bar {n + 1} has {tot} steps, expected {spb}"
        t += spb
    return segs


def chord_at(segs, step):
    for s in segs:
        if s[0] <= step < s[0] + s[1]:
            return s
    raise ValueError(step)


def chord_tones(root, iv, lo, count=8):
    """Ascending chord tones starting at the lowest one >= lo (gives smooth inversions)."""
    out = [m for m in range(lo, lo + 48) if (m - root) % 12 in iv]
    return out[:count]


def root_above(root, lo):
    return lo + (root - lo) % 12


def parse_bars(bars, spb):
    """Melody bars such as 'E5:2 G5:2 r:4 ...' (length in 16th steps) -> [(start, len, midi)]."""
    ev, t = [], 0
    for n, bar in enumerate(bars):
        tot = 0
        for tok in bar.split():
            name, ln = tok.split(":")
            if name != "r":
                ev.append((t + tot, int(ln), midi(name)))
            tot += int(ln)
        assert tot == spb, f"melody bar {n + 1} has {tot} steps, expected {spb}: {bar!r}"
        t += spb
    return ev


# --------------------------------------------------------------------------- #
# DSP helpers
# --------------------------------------------------------------------------- #
def peak(x) -> float:
    return float(np.max(np.abs(x))) if len(x) else 0.0


def rms(x) -> float:
    return float(np.sqrt(np.mean(np.square(x)))) if len(x) else 0.0


def db(x) -> float:
    return 20.0 * np.log10(max(float(x), 1e-12))


def spec_filter(x, lo=None, hi=None, order=4):
    """Zero-phase Butterworth-magnitude high/low-pass applied in the FFT domain.
    The operation is circular, which is exactly what the looped music needs;
    one-shot signals are padded by the caller."""
    n = x.shape[0]
    f = np.fft.rfftfreq(n, 1.0 / SR)
    h = np.ones_like(f)
    if lo:
        h *= 1.0 / np.sqrt(1.0 + (lo / np.maximum(f, 1e-6)) ** (2 * order))
    if hi:
        h *= 1.0 / np.sqrt(1.0 + (f / hi) ** (2 * order))
    if x.ndim == 2:
        h = h[:, None]
    return np.fft.irfft(np.fft.rfft(x, axis=0) * h, n, axis=0)


def padded_filter(x, lo=None, hi=None, order=4, pad=2048):
    y = np.concatenate([np.zeros(pad), x, np.zeros(pad)])
    return spec_filter(y, lo, hi, order)[pad:pad + len(x)]


def band_noise(tag, n, lo, hi, order=3):
    """Unit-RMS band-limited noise of n samples (deterministic per tag)."""
    pad = 2048
    w = rng(tag).standard_normal(n + 2 * pad)
    y = spec_filter(w, lo, hi, order)[pad:pad + n]
    return y / rms(y)


def a_weight(f):
    """A-weighting magnitude response (0 dB at 1 kHz)."""
    f2 = np.square(np.asarray(f, dtype=float))
    num = (12194.0 ** 2) * f2 * f2
    den = (f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194.0 ** 2)
    return 1.2589 * num / np.maximum(den, 1e-30)


def a_filtered(x):
    n = x.shape[0]
    h = a_weight(np.fft.rfftfreq(n, 1.0 / SR))
    if x.ndim == 2:
        h = h[:, None]
    return np.fft.irfft(np.fft.rfft(x, axis=0) * h, n, axis=0)


def a_rms(x) -> float:
    return rms(a_filtered(x))


def st_loudness(x, win=0.05) -> float:
    """Perceived-loudness proxy for short sounds: the largest A-weighted RMS found
    in any sliding 50 ms window."""
    y = np.square(a_filtered(x))
    w = min(len(y), int(win * SR))
    c = np.concatenate([[0.0], np.cumsum(y)])
    return float(np.sqrt(np.max(c[w:] - c[:-w]) / w))


def fade(x, fin=0.003, fout=0.012):
    """Raised-cosine fade-in / fade-out; first and last samples become exactly 0."""
    y = np.array(x, dtype=float)
    a = min(len(y), max(2, int(round(fin * SR))))
    b = min(len(y), max(2, int(round(fout * SR))))
    y[:a] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a)
    y[len(y) - b:] *= 0.5 + 0.5 * np.cos(np.pi * (np.arange(b) + 1.0) / b)
    return y


def soft_limit(x, knee=0.55, ceil=MUSIC_CEIL):
    """Memoryless soft limiter (so it cannot break loop continuity)."""
    a = np.abs(x)
    over = a > knee
    y = x.copy()
    y[over] = np.sign(x[over]) * (knee + (ceil - knee) * np.tanh((a[over] - knee) / (ceil - knee)))
    return y


def chirp_phase(f):
    """Instantaneous-frequency array (Hz) -> phase (rad)."""
    return TAU * np.cumsum(f) / SR


def harm(ph, amps):
    """Sum of harmonics 1..k of a phase ramp."""
    x = np.zeros_like(ph)
    for k, a in enumerate(amps):
        if a:
            x += a * np.sin((k + 1) * ph)
    return x


def reverb_ir(tag, rt60=1.2, lo=300.0, hi=4500.0, predelay=0.015):
    """Synthetic stereo room: exponentially decaying band-limited noise, unit energy."""
    n = int(rt60 * 1.1 * SR)
    t = np.arange(n) / SR
    env = np.exp(-6.908 * t / rt60)
    k = int(0.004 * SR)
    env[:k] *= np.linspace(0.0, 1.0, k)
    ir = rng("ir:" + tag).standard_normal((n, 2)) * env[:, None]
    pad = 1024
    buf = np.zeros((n + 2 * pad, 2))
    buf[pad:pad + n] = ir
    ir = spec_filter(buf, lo, hi, order=2)[pad:pad + n]
    k = int(0.05 * SR)
    ir[-k:] *= np.linspace(1.0, 0.0, k)[:, None]
    ir /= np.sqrt(np.sum(ir * ir, axis=0))
    return np.concatenate([np.zeros((int(predelay * SR), 2)), ir])


# --------------------------------------------------------------------------- #
# Pitched voices (additive synthesis).  Every voice returns a mono note with
# peak ~1 (slightly tilted so high notes do not poke out).
# --------------------------------------------------------------------------- #
def tone(f, gate, partials, a=0.006, r=0.08, dec=None, sus=1.0, tau=None,
         vib_rate=0.0, vib_depth=0.0, vib_delay=0.15, scoop=0.0, fmax=FMAX,
         breath=0.0, breath_tag=""):
    """One note.
    partials : [(frequency ratio, amplitude, own decay time-constant or None)]
    a / r    : attack (raised cosine) and release (smooth, reaches exactly 0)
    dec, sus : exponential decay to a sustain level (ADSR style)
    tau      : overall exponential decay (plucked / struck sounds)
    vib_*    : delayed vibrato; scoop: start slightly flat (semitones)."""
    n_gate = max(int(round(gate * SR)), int(a * SR) + 8)
    n = n_gate + max(int(round(r * SR)), 8)
    t = np.arange(n) / SR
    if vib_depth or scoop:
        fi = np.full(n, float(f))
        if vib_depth:
            ramp = np.clip((t - vib_delay) / 0.18, 0.0, 1.0)
            fi *= 1.0 + vib_depth * ramp * np.sin(TAU * vib_rate * t)
        if scoop:
            fi *= 2.0 ** (-scoop * np.exp(-t / 0.022) / 12.0)
        ph = TAU * np.cumsum(fi) / SR
    else:
        ph = TAU * f * t
    x = np.zeros(n)
    for ratio, amp, tk in partials:
        if ratio * f > fmax:
            continue
        p = amp * np.sin(ratio * ph)
        if tk:
            p = p * np.exp(-t / tk)
        x += p
    if breath:
        x += breath * band_noise(breath_tag, n, 1500.0, 5000.0)
    env = np.ones(n)
    na = max(2, int(a * SR))
    env[:na] = 0.5 - 0.5 * np.cos(np.pi * np.arange(na) / na)
    if tau:
        env *= np.exp(-t / tau)
    if dec:
        env *= sus + (1.0 - sus) * np.exp(-t / dec)
    u = (np.arange(n - n_gate) + 1.0) / (n - n_gate)
    env[n_gate:] *= (1.0 - u) ** 2
    return x * env


def _norm(x, f, ref=523.25, p=0.3):
    return x / peak(x) * float(np.clip((ref / f) ** p, 0.6, 1.25))


def v_lead(m, gate):
    """Soft triangle-ish lead with mild delayed vibrato (meadow)."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.22, None), (3, 0.17, 0.6), (4, 0.05, 0.3),
                       (5, 0.07, 0.25), (7, 0.02, 0.12)],
             a=0.007, r=0.09, dec=0.12, sus=0.5, vib_rate=5.6, vib_depth=0.0045,
             vib_delay=0.18, fmax=6500.0)
    return _norm(x, f)


def v_candy(m, gate):
    """Rounded 'soft square' lead: a few fast-fading odd harmonics (candy world)."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.10, None), (3, 0.30, 0.5), (5, 0.13, 0.25),
                       (7, 0.05, 0.12)],
             a=0.004, r=0.06, dec=0.09, sus=0.42, vib_rate=6.0, vib_depth=0.004,
             vib_delay=0.2, fmax=6500.0)
    return _norm(x, f)


def v_reed(m, gate):
    """Mellow reed / ney-like lead with a small pitch scoop (desert)."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.10, None), (3, 0.38, None), (4, 0.05, None),
                       (5, 0.16, 0.6), (7, 0.06, 0.3)],
             a=0.018, r=0.08, dec=0.15, sus=0.62, vib_rate=5.8, vib_depth=0.006,
             vib_delay=0.15, scoop=0.5, fmax=6500.0)
    return _norm(x, f)


def v_ocarina(m, gate):
    """Nearly pure, breathy ocarina with slow attack and vibrato (night forest)."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.12, None), (3, 0.06, None), (4, 0.02, 0.4)],
             a=0.03, r=0.12, dec=0.3, sus=0.72, vib_rate=5.0, vib_depth=0.005, vib_delay=0.2,
             scoop=0.3,
             breath=0.012, breath_tag=f"oca{m}")
    return _norm(x, f)


def v_epiano(m, gate):
    """Warm electric-piano-like pluck (menu lead)."""
    f = hz(m)
    tau = 1.1 * (261.6 / f) ** 0.35
    x = tone(f, gate, [(1, 1.0, None), (2, 0.42, tau * 0.6), (3, 0.16, tau * 0.35),
                       (4, 0.08, tau * 0.2), (5, 0.04, tau * 0.12), (6, 0.03, tau * 0.08),
                       (8, 0.03, 0.05)],
             a=0.004, r=0.2, tau=tau)
    return _norm(x, f)


def v_brass(m, gate):
    """Soft brass for the fanfares."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.5, None), (3, 0.3, None), (4, 0.16, 0.5),
                       (5, 0.08, 0.3), (6, 0.04, 0.2)],
             a=0.016, r=0.09, dec=0.12, sus=0.78, vib_rate=5.5, vib_depth=0.004,
             vib_delay=0.22, fmax=6500.0)
    return _norm(x, f)


def v_bell(m, gate):
    """Glockenspiel-like bell, rings freely (gate ignored)."""
    f = hz(m)
    tau = float(np.clip(0.85 * (880.0 / f) ** 0.5, 0.3, 1.3))
    x = tone(f, min(3.2 * tau, 2.2), [(1, 1.0, None), (2, 0.10, tau * 0.5),
                                      (2.76, 0.26, tau * 0.35), (5.40, 0.09, tau * 0.15)],
             a=0.002, r=0.05, tau=tau)
    return _norm(x, f, ref=1046.5)


def v_musicbox(m, gate):
    """Small music-box / celesta comb tone, rings freely (gate ignored)."""
    f = hz(m)
    tau = float(np.clip(0.42 * (880.0 / f) ** 0.4, 0.15, 0.7))
    x = tone(f, min(3.0 * tau, 1.5), [(1, 1.0, None), (2, 0.32, tau * 0.5),
                                      (3, 0.07, tau * 0.3), (5.2, 0.05, tau * 0.12)],
             a=0.002, r=0.04, tau=tau)
    return _norm(x, f, ref=1046.5)


def v_marimba(m, gate):
    """Short woody mallet note, rings freely (gate ignored)."""
    f = hz(m)
    tau = float(np.clip(0.2 * (440.0 / f) ** 0.5, 0.07, 0.35))
    x = tone(f, 4.0 * tau, [(1, 1.0, None), (4, 0.2, tau * 0.2), (9.2, 0.04, tau * 0.08)],
             a=0.002, r=0.03, tau=tau)
    return _norm(x, f, ref=261.6)


def v_blip(m, gate):
    """Bubbly soft-square pluck for chord stabs (candy world)."""
    f = hz(m)
    tau = float(np.clip(0.14 * (330.0 / f) ** 0.4, 0.07, 0.2))
    x = tone(f, 3.5 * tau, [(1, 1.0, None), (2, 0.15, tau), (3, 0.26, tau * 0.6), (5, 0.09, tau * 0.35),
                            (7, 0.03, tau * 0.2)],
             a=0.003, r=0.04, tau=tau, fmax=6500.0)
    return _norm(x, f, ref=261.6)


def v_harp(m, gate):
    """Plucked string with harmonics that fade faster the higher they are."""
    f = hz(m)
    tau = float(np.clip(0.65 * (220.0 / f) ** 0.4, 0.2, 0.9))
    parts = [(k, 1.0 / k ** 1.25, tau / k ** 0.8) for k in range(1, 11)]
    x = tone(f, max(gate, 0.12), parts, a=0.003, r=0.18, tau=tau)
    return _norm(x, f, ref=261.6)


def v_oud(m, gate):
    """Brighter, drier pluck (desert ostinato)."""
    f = hz(m)
    tau = float(np.clip(0.3 * (220.0 / f) ** 0.4, 0.1, 0.5))
    parts = [(k, 1.0 / k ** 1.15, tau / k ** 0.7) for k in range(1, 10)]
    x = tone(f, max(gate, 0.08), parts, a=0.002, r=0.1, tau=tau, fmax=7000.0)
    return _norm(x, f, ref=261.6)


def v_pad(m, gate):
    """Warm slow pad: two slightly detuned mellow oscillators."""
    f = hz(m)
    parts = [(1, 1.0, None), (2, 0.33, None), (3, 0.14, None), (4, 0.07, None), (5, 0.03, None)]
    x = (tone(f * 2.0 ** (5.0 / 1200.0), gate, parts, a=0.14, r=0.4)
         + tone(f * 2.0 ** (-5.0 / 1200.0), gate, parts, a=0.14, r=0.4))
    return _norm(x, f, ref=261.6)


def v_bass(m, gate):
    """Round bass with a little 2nd/3rd harmonic so it survives small speakers."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.55, 0.6), (3, 0.3, 0.35), (4, 0.12, 0.2),
                       (5, 0.05, 0.12)],
             a=0.006, r=0.07, dec=0.12, sus=0.6)
    return x / peak(x)


def v_pizz(m, gate):
    """Soft pizzicato bass (snow waltz)."""
    f = hz(m)
    x = tone(f, max(gate, 0.2), [(1, 1.0, None), (2, 0.4, 0.2), (3, 0.15, 0.1)],
             a=0.005, r=0.12, tau=0.35)
    return x / peak(x)


_NOTE_CACHE: dict = {}


def vnote(voice, m, gate):
    key = (voice.__name__, int(m), int(round(gate * SR)))
    if key not in _NOTE_CACHE:
        _NOTE_CACHE[key] = voice(m, gate)
    return _NOTE_CACHE[key]


# --------------------------------------------------------------------------- #
# Percussion one-shots (all soft; peak ~1 before the mix gain)
# --------------------------------------------------------------------------- #
def _n(x):
    return x / peak(x)


def p_kick():
    n = int(0.28 * SR)
    t = np.arange(n) / SR
    ph = chirp_phase(48.0 + 75.0 * np.exp(-t / 0.03))
    x = np.sin(ph) * np.exp(-t / 0.10) + 0.22 * np.sin(2 * ph) * np.exp(-t / 0.04)
    return _n(fade(x, 0.002, 0.04))


def p_snare():
    n = int(0.22 * SR)
    t = np.arange(n) / SR
    x = 0.9 * band_noise("snare", n, 1000.0, 6000.0) * np.exp(-t / 0.055)
    x += 1.2 * np.sin(TAU * 190.0 * t) * np.exp(-t / 0.045)
    return _n(fade(x, 0.002, 0.03))


def p_hat(i=0):
    n = int(0.09 * SR)
    t = np.arange(n) / SR
    x = band_noise(f"hat{i}", n, 5000.0, 9500.0) * np.exp(-t / 0.02)
    return _n(fade(x, 0.002, 0.02))


def p_shaker(i=0):
    n = int(0.13 * SR)
    t = np.arange(n) / SR
    env = np.minimum(1.0, t / 0.012) * np.exp(-np.maximum(t - 0.012, 0.0) / 0.03)
    x = band_noise(f"shaker{i}", n, 3000.0, 8000.0) * env
    return _n(fade(x, 0.003, 0.03))


def p_rim():
    n = int(0.07 * SR)
    t = np.arange(n) / SR
    x = np.sin(TAU * 1200.0 * t) * np.exp(-t / 0.010) + 0.5 * np.sin(TAU * 1750.0 * t) * np.exp(-t / 0.008)
    x += 0.15 * band_noise("rim", n, 2000.0, 6000.0) * np.exp(-t / 0.006)
    return _n(fade(x, 0.002, 0.02))


def p_dum():
    """Low hand-drum stroke."""
    n = int(0.32 * SR)
    t = np.arange(n) / SR
    ph = chirp_phase(72.0 + 60.0 * np.exp(-t / 0.02))
    x = np.sin(ph) * np.exp(-t / 0.13) + 0.3 * np.sin(2 * ph) * np.exp(-t / 0.05)
    x += 0.1 * band_noise("dum", n, 300.0, 1500.0) * np.exp(-t / 0.012)
    return _n(fade(x, 0.002, 0.05))


def p_tek():
    """Bright hand-drum rim stroke."""
    n = int(0.14 * SR)
    t = np.arange(n) / SR
    x = 0.7 * np.sin(TAU * 480.0 * t) * np.exp(-t / 0.03)
    x += 0.8 * band_noise("tek", n, 1500.0, 5500.0) * np.exp(-t / 0.022)
    return _n(fade(x, 0.002, 0.03))


def p_ka():
    """Lighter, shorter finger stroke."""
    n = int(0.08 * SR)
    t = np.arange(n) / SR
    x = 0.5 * np.sin(TAU * 700.0 * t) * np.exp(-t / 0.015)
    x += 0.9 * band_noise("ka", n, 2500.0, 7000.0) * np.exp(-t / 0.012)
    return _n(fade(x, 0.002, 0.02))


def p_jingle(i=0):
    """Sleigh-bell / tambourine jingle: a cloud of short high partials."""
    n = int(0.26 * SR)
    t = np.arange(n) / SR
    r = rng(f"jingle{i}")
    x = np.zeros(n)
    for _ in range(10):
        x += np.sin(TAU * r.uniform(3200.0, 7200.0) * t + r.uniform(0, TAU)) * np.exp(-t / r.uniform(0.03, 0.09))
    x = x / 10.0 + 0.25 * band_noise(f"jingle{i}", n, 4000.0, 8500.0) * np.exp(-t / 0.03)
    d = int(0.035 * SR)                       # a second, smaller rattle
    x[d:] += 0.45 * x[:-d]
    return _n(fade(x, 0.003, 0.05))


# --------------------------------------------------------------------------- #
# Looping song container.  Every write wraps around the loop length, so note
# tails, echoes and reverb that run past the end are folded back onto the start.
# --------------------------------------------------------------------------- #
# name -> (samples per 16th step, steps per bar, bars)
MUSIC_SPECS = {
    "menu":   (5400, 16, 16),
    "world1": (4000, 16, 16),
    "world2": (4400, 16, 16),
    "world3": (4500, 12, 24),
    "world4": (5000, 16, 16),
    "world5": (3200, 16, 24),
}
MUSIC_INFO = {
    "menu":   "F major, 4/4",
    "world1": "G major, 4/4",
    "world2": "E Phrygian dominant, 4/4",
    "world3": "D major, 3/4",
    "world4": "C Dorian, 4/4",
    "world5": "A major, 4/4",
}


# Light shuffle: where inside each beat the off-beat 8th note falls (0.5 = straight).
SWING = {"world1": 0.60}


def swing_warp(name, t):
    """Map a straight step position (16ths, may be fractional) to its swung position."""
    sw = SWING.get(name, 0.5)
    if sw == 0.5:
        return t
    beat, frac = divmod(t, 4.0)
    a = 4.0 * sw
    frac = frac * a / 2.0 if frac < 2.0 else a + (frac - 2.0) * (4.0 - a) / 2.0
    return beat * 4.0 + frac


def loop_samples(name):
    step, spb, bars = MUSIC_SPECS[name]
    return step * spb * bars


def tempo_bpm(name):
    return 60.0 * SR / (MUSIC_SPECS[name][0] * 4)


class Song:
    def __init__(self, name):
        self.name = name
        self.step, self.spb, self.bars = MUSIC_SPECS[name]
        self.n = self.step * self.spb * self.bars
        self.stems: dict = {}
        self.sends: dict = {}
        self.lint: list = []

    # -- low level ---------------------------------------------------------
    def stem(self, name, send=0.0):
        self.stems[name] = np.zeros((self.n, 2))
        self.sends[name] = send

    def put(self, stem, t, sig, gain=1.0, pan=0.0):
        """Circular overlap-add of a mono signal at step position t (may be fractional)."""
        buf = self.stems[stem]
        start = int(round(swing_warp(self.name, t) * self.step)) % self.n
        ang = (float(np.clip(pan, -1.0, 1.0)) + 1.0) * np.pi / 4.0
        gl, gr = gain * np.cos(ang) * SQRT2, gain * np.sin(ang) * SQRT2
        pos, m = 0, len(sig)
        while pos < m:
            k = min(m - pos, self.n - start)
            buf[start:start + k, 0] += gl * sig[pos:pos + k]
            buf[start:start + k, 1] += gr * sig[pos:pos + k]
            pos += k
            start = 0

    def note(self, stem, voice, t, ln, m, gain=1.0, pan=0.0, art=0.9):
        dur = swing_warp(self.name, t + ln) - swing_warp(self.name, t)
        self.put(stem, t, vnote(voice, m, dur * self.step * art / SR), gain, pan)

    def _in(self, t, bars):
        return bars is None or bars[0] <= t // self.spb < bars[1]

    # -- arrangement helpers -------------------------------------------------
    def melody(self, stem, voice, events, gain=1.0, pan=0.0, art=0.9, transpose=0,
               bars=None, minlen=1):
        r = rng(f"{self.name}:{stem}:mel")
        for t, ln, m in events:
            if not self._in(t, bars) or ln < minlen:
                continue
            pos = t % self.spb
            acc = 1.0 if pos % 4 == 0 else (0.92 if pos % 2 == 0 else 0.84)
            vel = acc * (1.0 + 0.04 * float(np.clip(r.standard_normal(), -2, 2)))
            self.note(stem, voice, t, ln, m + transpose, gain * vel, pan, art)

    def pad(self, stem, voice, segs, lo, gain, nv=3, pans=(-0.45, 0.45, 0.0, 0.2), bars=None):
        for t, ln, root, iv, _ in segs:
            if not self._in(t, bars):
                continue
            for i, m in enumerate(chord_tones(root, iv, lo)[:nv]):
                self.note(stem, voice, t, ln, m, gain, pans[i % len(pans)], art=0.98)

    def arp(self, stem, voice, segs, lo, pattern, every, ln, gain, pan=0.0, pan_alt=0.0,
            bars=None, accents=None):
        r = rng(f"{self.name}:{stem}:arp")
        for i, t in enumerate(range(0, self.spb * self.bars, every)):
            if not self._in(t, bars):
                continue
            k = (t % self.spb) // every
            idx = pattern[k % len(pattern)]
            if idx is None:
                continue
            _, _, root, iv, _ = chord_at(segs, t)
            m = chord_tones(root, iv, lo)[idx]
            acc = accents[k % len(accents)] if accents else 1.0
            vel = acc * (1.0 + 0.05 * float(np.clip(r.standard_normal(), -2, 2)))
            self.note(stem, voice, t, ln, m, gain * vel, pan + (pan_alt if i % 2 else -pan_alt))

    def bass(self, stem, voice, segs, lo, pattern, gain, bars=None, art=0.85):
        """pattern: [(offset, len, kind)], kind: R root, 5 fifth (kept in the same low
        octave as the roots), 8 octave above the root."""
        for bar in range(self.bars):
            for off, ln, kind in pattern:
                t = bar * self.spb + off
                if not self._in(t, bars):
                    continue
                start, _, root, _, _ = chord_at(segs, t)
                if start == t and off != 0:
                    kind = "R"          # mid-bar chord change: state the new root
                if kind == "5":
                    m = root_above((root + 7) % 12, lo)
                else:
                    m = root_above(root, lo) + (12 if kind == "8" else 0)
                self.note(stem, voice, t, ln, m, gain, 0.0, art)

    def stabs(self, stem, voice, segs, lo, offsets, ln, gain, nv=3, pans=(-0.3, 0.3, 0.0),
              bars=None, skip=0):
        for bar in range(self.bars):
            for off in offsets:
                t = bar * self.spb + off
                if not self._in(t, bars):
                    continue
                _, _, root, iv, _ = chord_at(segs, t)
                for i, m in enumerate(chord_tones(root, iv, lo)[skip:skip + nv]):
                    self.note(stem, voice, t, ln, m, gain, pans[i % len(pans)])

    def drums(self, stem, samples, patterns, gain, pan=0.0):
        """patterns: one string per bar (cycled). x = hit, o = soft, X = accent, . = rest."""
        if isinstance(patterns, str):
            patterns = [patterns]
        if not isinstance(samples, (list, tuple)):
            samples = [samples]
        lv = {"x": 1.0, "o": 0.55, "X": 1.3}
        r = rng(f"{self.name}:{stem}:{pan}:{gain}")
        k = 0
        for bar in range(self.bars):
            pat = patterns[bar % len(patterns)]
            assert len(pat) == self.spb, f"{self.name}/{stem}: drum bar {bar + 1} len {len(pat)}"
            for i, c in enumerate(pat):
                if c in lv:
                    vel = lv[c] * (1.0 + 0.05 * float(np.clip(r.standard_normal(), -2, 2)))
                    self.put(stem, bar * self.spb + i, samples[k % len(samples)], gain * vel, pan)
                    k += 1

    def echo(self, stem, delay_steps, level=0.25, fb=0.5, taps=3, spread=0.6):
        """Tempo-synced ping-pong echo.  Uses a circular shift of the (already
        folded) loop buffer, so echoes across the loop point wrap seamlessly."""
        src = self.stems[stem].mean(axis=1)
        d = int(round(delay_steps * self.step))
        out = self.stems[stem]
        for k in range(1, taps + 1):
            g = level * fb ** (k - 1)
            rolled = np.roll(src, k * d)
            side = spread if k % 2 else -spread
            out[:, 0] += g * (1.0 - side) * rolled
            out[:, 1] += g * (1.0 + side) * rolled

    def check_melody(self, events, segs, scale):
        """Composition lint: out-of-scale notes and strong-beat non-chord tones."""
        pcs = {(_NOTE[s[0]] + s.count("#") - s[1:].count("b")) % 12 for s in scale.split()}
        for t, ln, m in events:
            bar, pos = t // self.spb + 1, t % self.spb
            _, _, root, iv, sym = chord_at(segs, t)
            if m % 12 not in pcs:
                self.lint.append(f"bar {bar} step {pos}: {_PC_NAMES[m % 12]} not in scale")
            elif pos % 4 == 0 and ln >= 3 and (m - root) % 12 not in iv:
                self.lint.append(f"bar {bar} step {pos}: {_PC_NAMES[m % 12]} (len {ln}) "
                                 f"is a non-chord tone over {sym}")

    # -- mixdown -------------------------------------------------------------
    def render(self, wet=0.2, rt60=1.2, target=MUSIC_LOUD_TARGET, verbose=False):
        dry = np.zeros((self.n, 2))
        send = np.zeros(self.n)
        for name, buf in self.stems.items():
            dry += buf
            send += self.sends[name] * buf.mean(axis=1)
        ir = reverb_ir(self.name, rt60=rt60)
        assert len(ir) < self.n
        # circular convolution == reverb whose tail wraps around the loop point
        wetsig = np.fft.irfft(np.fft.rfft(send)[:, None] * np.fft.rfft(ir, self.n, axis=0),
                              self.n, axis=0)
        mix = spec_filter(dry + wet * wetsig, lo=30.0, hi=10000.0, order=3)
        # Loudness index = geometric mean of plain and A-weighted RMS: a compromise that
        # keeps bass-light (bell) and bass-heavy tracks at a similar perceived level.
        mix *= target / np.sqrt(rms(mix) * a_rms(mix))
        mix *= float(np.clip(rms(mix), MUSIC_RMS_RANGE[0] + 0.008, MUSIC_RMS_RANGE[1] - 0.008)) / rms(mix)
        pre_peak = peak(mix)
        out = soft_limit(mix)
        if verbose:
            ref = a_rms(dry)
            print(f"  [{self.name}] {MUSIC_INFO[self.name]}, {tempo_bpm(self.name):.2f} BPM, "
                  f"{self.bars} bars, {self.n} samples; peak before limiter {pre_peak:.3f}, "
                  f"samples limited {100.0 * np.mean(np.abs(mix) > 0.55):.3f}%")
            for name, buf in self.stems.items():
                print(f"      stem {name:8s} A-RMS {db(a_rms(buf) / ref):6.1f} dB   "
                      f"RMS {db(rms(buf) / rms(dry)):6.1f} dB   (rel. dry mix)")
            print(f"      reverb         RMS {db(rms(wet * wetsig) / rms(dry)):6.1f} dB")
            P = (np.abs(np.fft.rfft(out, axis=0)) ** 2).sum(axis=1)
            fr = np.fft.rfftfreq(self.n, 1.0 / SR)
            edges = [0, 150, 400, 1000, 2500, 6000, SR / 2 + 1]
            shares = [P[(fr >= a) & (fr < b)].sum() / P.sum() for a, b in zip(edges, edges[1:])]
            print("      band energy <150/150-400/400-1k/1k-2.5k/2.5k-6k/>6k Hz: "
                  + " ".join(f"{db(np.sqrt(s)):6.1f}" for s in shares)
                  + f" dB;  A-weighted RMS of mix {a_rms(out):.4f}")
            for msg in self.lint:
                print(f"      lint: {msg}")
        return out


# --------------------------------------------------------------------------- #
# Music: six original loops
# --------------------------------------------------------------------------- #
def song_menu(verbose=False):
    """Menu - F major, calm and warm: e-piano melody over pad, harp and soft bass."""
    S = Song("menu")
    segs = parse_prog(["Fmaj7", "Dm7", "Bbmaj7", "C", "Fmaj7", "Dm7", "Gm7", "C",
                       "Bb", "C", "Am7", "Dm7", "Gm7", "C7", "F", "C"], S.spb)
    A = ["C5:4 A4:2 C5:2 F5:6 r:2",
         "F5:2 E5:2 D5:4 A4:6 r:2",
         "D5:4 Bb4:2 D5:2 F5:6 r:2",
         "E5:2 G5:2 E5:2 D5:2 C5:6 r:2",
         "C5:4 A4:2 C5:2 F5:4 A5:4",
         "A5:2 F5:2 D5:4 F5:6 r:2",
         "G5:4 F5:2 D5:2 Bb4:6 r:2",
         "C5:4 D5:2 E5:2 G5:4 r:4"]
    B = ["F5:6 D5:2 Bb4:4 D5:4",
         "E5:6 C5:2 G4:4 C5:4",
         "E5:4 C5:2 E5:2 A5:6 r:2",
         "F5:4 E5:2 D5:2 A4:6 r:2",
         "Bb4:2 D5:2 G5:4 F5:4 D5:4",
         "E5:2 G5:2 C6:4 Bb5:4 G5:4",
         "A5:8 F5:4 C5:4",
         "G5:4 E5:4 D5:6 r:2"]
    ev = parse_bars(A + B, S.spb)
    S.check_melody(ev, segs, "F G A Bb C D E")

    S.stem("lead", send=0.55)
    S.stem("bells", send=0.6)
    S.stem("pad", send=0.5)
    S.stem("harp", send=0.35)
    S.stem("bass", send=0.0)
    S.stem("perc", send=0.2)

    S.melody("lead", v_epiano, ev, gain=0.39, pan=-0.08, art=0.95)
    S.echo("lead", 3, level=0.16)
    S.melody("bells", v_bell, ev, gain=0.10, pan=0.3, transpose=12, bars=(8, 16), minlen=4)
    S.pad("pad", v_pad, segs, lo=midi("F3"), gain=0.075, nv=4)
    S.arp("harp", v_harp, segs, lo=midi("C3"), pattern=[0, 2, 3, 4, 5, 4, 3, 2], every=2, ln=3,
          gain=0.30, pan=0.22, pan_alt=0.12, accents=[1.0, 0.8, 0.9, 0.8])
    S.bass("bass", v_bass, segs, lo=midi("D2"), pattern=[(0, 9, "R"), (10, 6, "R")], gain=0.34)
    S.drums("perc", [p_shaker(0), p_shaker(1)], "..o...x...o...x.", gain=0.08, pan=0.35)
    S.drums("perc", p_kick(), "x.........o.....", gain=0.28)
    S.drums("perc", p_rim(), "....o.......o...", gain=0.06, pan=-0.3)
    return S.render(wet=0.22, rt60=1.5, verbose=verbose)


def song_world1(verbose=False):
    """World 1, green meadow - G major, lightly swung oom-pah with a soft whistle-like lead."""
    S = Song("world1")
    segs = parse_prog(["G", "Em", "C", "D", "G", "Em", "C:8 D:8", "G",
                       "C", "G", "Am", "D", "C", "G", "Am:8 D:8", "G:8 D:8"], S.spb)
    A = ["D5:2 G5:2 B5:2 G5:2 A5:2 B5:1 A5:1 G5:4",
         "E5:2 G5:2 B5:2 G5:2 A5:3 G5:1 E5:4",
         "E5:3 E5:1 G5:2 C6:2 B5:2 A5:2 G5:4",
         "A5:3 A5:1 F#5:2 D5:2 E5:2 F#5:2 A5:2 r:2",
         "D5:2 G5:2 B5:2 G5:2 A5:2 B5:1 A5:1 G5:4",
         "E5:2 G5:2 B5:2 D6:2 B5:3 A5:1 G5:4",
         "C6:2 B5:2 A5:2 G5:2 F#5:2 A5:2 D6:2 C6:2",
         "B5:4 G5:2 D5:2 G5:4 r:4"]
    B = ["E5:2 r:2 E5:2 G5:2 C6:4 G5:2 E5:2",
         "D5:2 r:2 D5:2 G5:2 B5:4 G5:2 D5:2",
         "C5:2 E5:2 A5:2 E5:2 C6:3 B5:1 A5:4",
         "F#5:2 A5:2 D6:4 C6:2 A5:2 F#5:2 r:2",
         "E5:2 r:2 E5:2 G5:2 C6:4 D6:2 E6:2",
         "D6:4 B5:2 G5:2 B5:3 A5:1 G5:4",
         "A5:2 C6:2 E6:2 C6:2 D6:2 C6:2 A5:2 F#5:2",
         "G5:4 B5:2 G5:2 A5:2 F#5:2 D5:2 r:2"]
    ev = parse_bars(A + B, S.spb)
    S.check_melody(ev, segs, "G A B C D E F#")

    S.stem("lead", send=0.4)
    S.stem("glock", send=0.5)
    S.stem("stabs", send=0.3)
    S.stem("pad", send=0.4)
    S.stem("bass", send=0.0)
    S.stem("drums", send=0.12)

    S.melody("lead", v_lead, ev, gain=0.37, pan=-0.05, art=0.82)
    S.echo("lead", 4, level=0.09, taps=2)
    S.melody("glock", v_bell, ev, gain=0.12, pan=0.35, transpose=12, bars=(8, 16), minlen=2)
    S.stabs("stabs", v_marimba, segs, lo=midi("B3"), offsets=[2, 6, 10, 14], ln=2, gain=0.235)
    S.pad("pad", v_pad, segs, lo=midi("G3"), gain=0.055, bars=(8, 16))
    S.bass("bass", v_bass, segs, lo=midi("E2"), gain=0.36, art=0.7,
           pattern=[(0, 3, "R"), (8, 3, "5"), (14, 2, "R")])
    S.drums("drums", p_kick(), ["x.......x.......", "x.......x.....o."], gain=0.36)
    S.drums("drums", p_snare(), ["....x.......x..."] * 7 + ["....x.......x.oo"], gain=0.17, pan=0.1)
    S.drums("drums", [p_hat(0), p_hat(1), p_hat(2)],
            ["..x...x...x...x."] * 8 + ["o.x.o.x.o.x.o.x."] * 8, gain=0.09, pan=-0.3)
    return S.render(wet=0.14, rt60=0.9, verbose=verbose)


def song_world2(verbose=False):
    """World 2, sunny desert - E Phrygian dominant, reed lead over a 3-3-2 groove."""
    S = Song("world2")
    segs = parse_prog(["E", "E", "F", "E", "E", "E", "F:8 Dm:8", "E",
                       "Am", "Dm", "F", "E", "Am", "Dm", "F", "E"], S.spb)
    A = ["E5:2 G#5:2 B5:2 G#5:1 A5:1 B5:4 r:4",
         "C6:2 B5:2 A5:1 G#5:1 A5:2 B5:2 G#5:2 E5:4",
         "F5:2 A5:2 C6:2 D6:1 C6:1 A5:4 r:4",
         "B5:2 A5:2 G#5:2 F5:2 E5:1 F5:1 E5:2 r:4",
         "E5:2 G#5:2 B5:2 G#5:1 A5:1 B5:2 D6:2 B5:4",
         "E6:2 D6:2 C6:1 B5:1 C6:2 D6:2 B5:2 G#5:4",
         "A5:2 C6:2 F6:2 C6:2 D6:2 C6:1 A5:1 F5:2 A5:2",
         "G#5:2 F5:2 E5:4 r:2 B4:2 E5:2 r:2"]
    B = ["A5:4 C6:2 E6:2 D6:2 C6:2 A5:4",
         "F5:4 A5:2 D6:2 C6:2 A5:2 F5:4",
         "C6:3 A5:1 F5:2 A5:2 C6:2 D6:2 C6:2 A5:2",
         "B5:2 G#5:2 E5:2 G#5:2 B5:1 C6:1 B5:2 r:4",
         "A5:2 r:2 A5:2 C6:2 E6:4 C6:2 A5:2",
         "D6:2 r:2 D6:2 F6:2 E6:2 D6:2 C6:2 A5:2",
         "A5:2 C6:2 F6:4 E6:1 D6:1 C6:2 A5:2 F5:2",
         "G#5:2 B5:2 E6:4 D6:1 C6:1 B5:2 G#5:2 F5:2"]
    ev = parse_bars(A + B, S.spb)
    S.check_melody(ev, segs, "E F G# A B C D")

    S.stem("lead", send=0.45)
    S.stem("oud", send=0.3)
    S.stem("drone", send=0.4)
    S.stem("bass", send=0.0)
    S.stem("drums", send=0.15)

    S.melody("lead", v_reed, ev, gain=0.33, pan=0.05, art=0.86, transpose=-12)
    S.echo("lead", 3, level=0.12, taps=2)
    S.arp("oud", v_oud, segs, lo=midi("E3"), pattern=[0, 2, 3, 2, 4, 2, 3, 2], every=2, ln=2,
          gain=0.38, pan=-0.3, pan_alt=0.1, accents=[1.0, 0.75, 0.9, 0.75])
    # open-fifth drone (no third) keeps the modal colour
    drone = [(t, ln, root, (0, 7), sym) for t, ln, root, _, sym in segs]
    S.pad("drone", v_pad, drone, lo=midi("D3"), gain=0.07, nv=2, pans=(-0.4, 0.4))
    S.bass("bass", v_bass, segs, lo=midi("D2"), gain=0.36, art=0.75,
           pattern=[(0, 5, "R"), (6, 5, "R"), (12, 4, "5")])
    S.drums("drums", p_dum(), ["x.......x.......", "x.....o.x......."], gain=0.34)
    S.drums("drums", p_tek(), "..x...x.....x...", gain=0.19, pan=0.25)
    S.drums("drums", p_ka(), "....o.....o...o.", gain=0.135, pan=-0.25)
    S.drums("drums", [p_jingle(0), p_jingle(1)], ["................"] * 8 + ["....x.......x..."] * 8,
            gain=0.07, pan=0.4)
    return S.render(wet=0.16, rt60=1.0, verbose=verbose)


def song_world3(verbose=False):
    """World 3, snow land - D major waltz for glockenspiel, celesta and sleigh bells."""
    S = Song("world3")
    pa = ["D", "A", "Bm", "G", "D", "A", "G", "A"]
    pb = ["G", "D", "Em", "A", "G", "D", "Em:8 A:4", "D"]
    pc = ["D", "A", "Bm", "G", "D", "A", "G:8 A:4", "D"]
    segs = parse_prog(pa + pb + pc, S.spb)
    A = ["F#5:4 A5:4 D6:4",
         "C#6:6 B5:2 A5:4",
         "B5:4 D6:4 F#6:4",
         "E6:2 D6:2 B5:4 G5:4",
         "F#5:4 A5:4 D6:2 E6:2",
         "C#6:4 E6:4 A5:4",
         "B5:4 D6:2 B5:2 G5:4",
         "A5:4 C#6:4 E6:4"]
    B = ["D6:2 B5:2 G5:2 B5:2 D6:4",
         "A5:2 F#5:2 D5:2 F#5:2 A5:4",
         "G5:2 B5:2 E6:4 D6:2 B5:2",
         "C#6:6 E6:2 A5:4",
         "D6:2 B5:2 G5:2 B5:2 D6:2 G6:2",
         "F#6:4 D6:4 A5:4",
         "G5:2 B5:2 E6:4 C#6:4",
         "D6:8 r:4"]
    A2 = A[:6] + ["B5:4 D6:4 C#6:2 E6:2", "D6:8 r:4"]
    ev = parse_bars(A + B + A2, S.spb)
    S.check_melody(ev, segs, "D E F# G A B C#")

    S.stem("lead", send=0.6)
    S.stem("celesta", send=0.5)
    S.stem("twinkle", send=0.7)
    S.stem("pad", send=0.5)
    S.stem("bass", send=0.1)
    S.stem("perc", send=0.3)

    S.melody("lead", v_bell, ev, gain=0.33, pan=-0.05)
    S.echo("lead", 2, level=0.14, taps=2)
    S.stabs("celesta", v_musicbox, segs, lo=midi("F#4"), offsets=[4, 8], ln=3, gain=0.14, nv=2,
            pans=(-0.3, 0.3))
    S.arp("twinkle", v_musicbox, segs, lo=midi("D6"), pattern=[None, 2, 1, 0, 1, 2], every=2, ln=2,
          gain=0.08, pan=0.3, pan_alt=0.25, bars=(8, 16))
    S.arp("twinkle", v_musicbox, segs, lo=midi("D6"), pattern=[0, 1, 2, 3, 2, 1], every=2, ln=2,
          gain=0.085, pan=0.3, pan_alt=0.25, bars=(16, 24))
    S.pad("pad", v_pad, segs, lo=midi("A3"), gain=0.055)
    S.bass("bass", v_pizz, segs, lo=midi("D2"), gain=0.40, pattern=[(0, 4, "R")], art=1.0)
    S.bass("bass", v_pizz, segs, lo=midi("D2"), gain=0.16, pattern=[(8, 4, "5")], art=1.0,
           bars=(8, 24))
    S.drums("perc", [p_jingle(0), p_jingle(1), p_jingle(2)], "x...o...o...", gain=0.11, pan=0.3)
    S.drums("perc", [p_shaker(0), p_shaker(1)], "....o...x...", gain=0.055, pan=-0.3)
    return S.render(wet=0.21, rt60=1.6, verbose=verbose)


def song_world4(verbose=False):
    """World 4, night forest - C Dorian, cosy ocarina over harp ostinato and soft pad."""
    S = Song("world4")
    segs = parse_prog(["Cm", "F", "Cm", "F", "Eb", "Bb", "F", "Gm",
                       "Eb", "Bb", "Cm", "F", "Eb", "Bb", "Dm", "Gm"], S.spb)
    A = ["Eb5:4 D5:2 C5:2 G4:6 r:2",
         "A4:4 C5:2 Eb5:2 F5:6 r:2",
         "G5:4 F5:2 Eb5:2 C5:6 r:2",
         "A4:2 C5:2 F5:4 A5:6 r:2",
         "G5:4 Eb5:2 Bb4:2 Eb5:4 F5:2 G5:2",
         "F5:4 D5:2 Bb4:2 D5:6 r:2",
         "C5:2 F5:2 A5:4 G5:2 F5:2 Eb5:2 C5:2",
         "D5:6 Bb4:2 G4:4 r:4"]
    B = ["Eb5:2 G5:2 Bb5:4 G5:2 F5:2 Eb5:4",
         "D5:2 F5:2 Bb5:4 F5:2 Eb5:2 D5:4",
         "C5:2 Eb5:2 G5:4 C6:4 Bb5:2 G5:2",
         "A5:6 F5:2 C5:4 r:4",
         "G5:2 Bb5:2 Eb6:4 D6:2 Bb5:2 G5:4",
         "F5:2 Bb5:2 D6:4 C6:2 Bb5:2 F5:4",
         "A5:4 F5:2 D5:2 F5:4 A5:4",
         "G5:6 D5:2 Bb4:4 r:4"]
    ev = parse_bars(A + B, S.spb)
    S.check_melody(ev, segs, "C D Eb F G A Bb")

    S.stem("lead", send=0.6)
    S.stem("harp", send=0.4)
    S.stem("firefly", send=0.8)
    S.stem("pad", send=0.5)
    S.stem("bass", send=0.0)
    S.stem("perc", send=0.25)

    S.melody("lead", v_ocarina, ev, gain=0.305, pan=0.05, art=0.95)
    S.echo("lead", 3, level=0.18)
    S.arp("harp", v_harp, segs, lo=midi("C3"), pattern=[0, 2, 4, 2, 3, 2, 4, 2], every=2, ln=3,
          gain=0.29, pan=-0.25, pan_alt=0.12, accents=[1.0, 0.75, 0.9, 0.75])
    S.arp("firefly", v_bell, segs, lo=midi("G5"),
          pattern=[None, None, None, 2, None, None, None, 1], every=2, ln=2,
          gain=0.095, pan=0.0, pan_alt=0.5, bars=(8, 16))
    S.echo("firefly", 3, level=0.4, taps=3)
    S.pad("pad", v_pad, segs, lo=midi("G3"), gain=0.072)
    S.bass("bass", v_bass, segs, lo=midi("D2"), gain=0.34, pattern=[(0, 9, "R"), (10, 6, "5")])
    S.drums("perc", p_kick(), ["x.....o.........", "x.....o...o....."], gain=0.28)
    S.drums("perc", p_rim(), ["........x.......", "........x.....o."], gain=0.07, pan=0.3)
    S.drums("perc", [p_shaker(0), p_shaker(1)], "....o.......x...", gain=0.075, pan=-0.35)
    return S.render(wet=0.19, rt60=1.6, verbose=verbose)


def song_world5(verbose=False):
    """World 5, candy cloud kingdom - A major, fastest and sparkliest of the set."""
    S = Song("world5")
    pa = ["A", "E", "F#m", "D", "A", "E", "D:8 E:8", "A"]
    pb = ["D", "E", "C#m", "F#m", "D", "E", "A", "E"]
    segs = parse_prog(pa + pb + pa, S.spb)
    A = ["E5:2 E5:1 D5:1 E5:2 C#5:2 A4:2 B4:2 C#5:2 E5:2",
         "B4:2 B4:1 A4:1 B4:2 G#4:2 E4:2 F#4:2 G#4:2 B4:2",
         "C#5:2 C#5:1 B4:1 C#5:2 A4:2 F#4:2 A4:2 C#5:2 F#5:2",
         "F#5:3 E5:1 D5:2 A4:2 D5:2 E5:2 F#5:2 r:2",
         "E5:2 E5:1 D5:1 E5:2 C#5:2 A4:2 B4:2 C#5:2 E5:2",
         "G#5:2 G#5:1 F#5:1 G#5:2 E5:2 B4:2 E5:2 G#5:2 B5:2",
         "A5:2 F#5:2 D5:2 F#5:2 G#5:2 E5:2 B4:2 E5:2",
         "A5:6 E5:2 C#5:2 A4:2 r:4"]
    B = ["F#5:3 A5:3 F#5:2 D5:2 E5:2 F#5:4",
         "G#5:3 B5:3 G#5:2 E5:2 F#5:2 G#5:4",
         "E5:3 G#5:3 E5:2 C#5:2 E5:2 G#5:4",
         "A5:3 F#5:3 C#5:2 F#5:2 A5:2 C#6:4",
         "D6:3 A5:3 F#5:2 D5:2 F#5:2 A5:4",
         "B5:3 G#5:3 E5:2 G#5:2 B5:2 E6:4",
         "C#6:2 A5:2 E5:2 A5:2 C#6:2 E6:2 C#6:2 A5:2",
         "B5:4 G#5:2 E5:2 F#5:2 G#5:2 B5:2 r:2"]
    ev = parse_bars(A + B + A, S.spb)
    S.check_melody(ev, segs, "A B C# D E F# G#")

    S.stem("lead", send=0.35)
    S.stem("bells", send=0.5)
    S.stem("sparkle", send=0.6)
    S.stem("stabs", send=0.3)
    S.stem("pad", send=0.4)
    S.stem("bass", send=0.0)
    S.stem("drums", send=0.1)

    S.melody("lead", v_candy, ev, gain=0.36, pan=-0.05, art=0.85)
    S.echo("lead", 3, level=0.10, taps=2)
    S.melody("bells", v_bell, ev, gain=0.105, pan=0.3, transpose=12, bars=(16, 24), minlen=2)
    S.arp("sparkle", v_musicbox, segs, lo=midi("A5"), pattern=[0, 2, 1, 3, 2, 4, 3, 2], every=1,
          ln=1, gain=0.06, pan=0.0, pan_alt=0.45, bars=(8, 24),
          accents=[1.0, 0.7, 0.85, 0.7])
    S.stabs("stabs", v_blip, segs, lo=midi("A3"), offsets=[2, 6, 10, 14], ln=2, gain=0.20)
    S.pad("pad", v_pad, segs, lo=midi("A3"), gain=0.06, bars=(8, 16))
    S.bass("bass", v_bass, segs, lo=midi("E2"), gain=0.34, art=0.7,
           pattern=[(0, 2, "R"), (2, 2, "8"), (4, 2, "R"), (6, 2, "8"),
                    (8, 2, "R"), (10, 2, "8"), (12, 2, "R"), (14, 2, "8")])
    S.drums("drums", p_kick(), "x...x...x...x...", gain=0.34)
    S.drums("drums", p_snare(), ["....x.......x..."] * 7 + ["....x.......x.xx"], gain=0.17, pan=0.1)
    S.drums("drums", [p_hat(0), p_hat(1), p_hat(2)], "..x...x...x...x.", gain=0.095, pan=-0.3)
    S.drums("drums", [p_shaker(0), p_shaker(1), p_shaker(2)],
            ["................"] * 8 + ["xoxoxoxoxoxoxoxo"] * 16, gain=0.045, pan=0.35)
    return S.render(wet=0.13, rt60=0.9, verbose=verbose)


SONGS = {
    "menu": song_menu, "world1": song_world1, "world2": song_world2,
    "world3": song_world3, "world4": song_world4, "world5": song_world5,
}


# --------------------------------------------------------------------------- #
# Sound effects
# --------------------------------------------------------------------------- #
# name -> (allowed duration range in seconds)
SFX_DUR = {
    "jump": (0.15, 0.21), "jump2": (0.15, 0.21), "star": (0.15, 0.20), "gem": (0.52, 0.68),
    "heart": (0.34, 0.46), "stomp": (0.17, 0.24), "hurt": (0.26, 0.35), "fall": (0.44, 0.56),
    "spring": (0.30, 0.40), "checkpoint": (0.52, 0.68), "crumble": (0.34, 0.46),
    "click": (0.06, 0.10), "whoosh": (0.44, 0.56), "win": (2.2, 2.8), "victory": (4.0, 5.0),
    "power": (0.52, 0.68), "bonk": (0.13, 0.19), "boom": (0.32, 0.44), "zap": (0.26, 0.34),
    "robot": (0.56, 0.76), "freeze": (0.36, 0.48), "rocket": (0.26, 0.34), "coin": (0.32, 0.44),
}


def _tu(dur):
    n = int(round(dur * SR))
    t = np.arange(n) / SR
    return n, t, t / dur


def ding(f, dur, tau, bright=0.3, a=0.003):
    """Sweet chime note: fundamental plus quickly fading 2nd and 3rd harmonics."""
    n, t, _ = _tu(dur)
    x = (np.sin(TAU * f * t)
         + bright * np.sin(TAU * 2 * f * t) * np.exp(-t / (tau * 0.5))
         + 0.35 * bright * np.sin(TAU * 3 * f * t) * np.exp(-t / (tau * 0.3)))
    env = np.exp(-t / tau)
    na = int(a * SR)
    env[:na] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(na) / na)
    return x * env


class Clip:
    """Plain (non-looping) mono mix buffer addressed in seconds."""

    def __init__(self, dur):
        self.buf = np.zeros(int(round(dur * SR)))

    def put(self, t, sig, gain=1.0):
        s = int(round(t * SR))
        e = min(len(self.buf), s + len(sig))
        if e > s:
            self.buf[s:e] += gain * sig[:e - s]

    def reverb(self, tag, wet, rt60):
        ir = reverb_ir(tag, rt60=rt60)[:, 0]
        n = len(self.buf) + len(ir)
        y = np.fft.irfft(np.fft.rfft(self.buf, n) * np.fft.rfft(ir, n), n)[:len(self.buf)]
        return self.buf + wet * y


def finish_sfx(x, dur, fin=0.003, fout=0.02, trim=1.0):
    """Trim to length, remove DC, fade both ends to exactly zero, then normalise to
    the common loudness target while keeping the peak inside SFX_PEAK_RANGE."""
    n = int(round(dur * SR))
    y = np.zeros(n)
    y[:min(n, len(x))] = x[:n]
    y = fade(padded_filter(y, lo=40.0, order=2), fin, fout)
    g = SFX_LOUD_TARGET * trim / st_loudness(y)
    pk = float(np.clip(peak(y) * g, SFX_PEAK_RANGE[0] + 0.02, SFX_PEAK_RANGE[1] - 0.01))
    return y * (pk / peak(y))


def sfx_jump():
    """Soft rising 'boing' chirp (about an octave up)."""
    n, t, u = _tu(0.18)
    f = 330.0 * 2.2 ** (u ** 0.8)
    f *= 1.0 + 0.035 * np.exp(-t / 0.035) * np.sin(TAU * 38.0 * t)
    x = harm(chirp_phase(f), [1.0, 0.28, 0.10, 0.03]) * np.exp(-t / 0.11)
    return finish_sfx(x, 0.18, fin=0.004, fout=0.03)


def sfx_jump2():
    """Double jump: higher and airier."""
    n, t, u = _tu(0.18)
    f = 480.0 * 2.2 ** (u ** 0.7)
    env = np.exp(-t / 0.09)
    x = harm(chirp_phase(f), [1.0, 0.16, 0.05]) * env
    x += 0.10 * band_noise("jump2", n, 2500.0, 7000.0) * np.sin(np.pi * u) ** 0.7
    return finish_sfx(x, 0.18, fin=0.004, fout=0.03)


def sfx_star():
    """Small pickup: bright two-note ding, a rising fifth (A5 -> E6)."""
    c = Clip(0.19)
    c.put(0.0, ding(hz(midi("A5")), 0.10, 0.045), 0.85)
    c.put(0.062, ding(hz(midi("E6")), 0.128, 0.05), 1.0)
    return finish_sfx(c.buf, 0.19, fin=0.003, fout=0.03, trim=0.9)


def sfx_gem():
    """Big gem: sparkly ascending E-major arpeggio with a shimmering last note."""
    c = Clip(0.62)
    names = ["E5", "G#5", "B5", "E6", "G#6", "B6"]
    for i, nm in enumerate(names):
        last = i == len(names) - 1
        d = ding(hz(midi(nm)), 0.33 if last else 0.22, 0.13 if last else 0.09, bright=0.28)
        if last:
            tt = np.arange(len(d)) / SR
            d = d * (1.0 + 0.25 * np.sin(TAU * 17.0 * tt))
        c.put(0.055 * i, d, 0.65 + 0.07 * i)
    return finish_sfx(c.buf, 0.62, fin=0.003, fout=0.08)


def sfx_heart():
    """Healing: warm rising two notes (A4, then a C#5+E5 dyad)."""
    parts = [(1, 1.0, None), (2, 0.35, 0.3), (3, 0.12, 0.15)]
    c = Clip(0.42)
    c.put(0.0, tone(440.0, 0.15, parts, a=0.012, r=0.1, tau=0.35), 0.9)
    for m, g in (("C#5", 0.7), ("E5", 0.55)):
        c.put(0.15, tone(hz(midi(m)), 0.16, parts, a=0.012, r=0.11, tau=0.4,
                         vib_rate=6.0, vib_depth=0.004, vib_delay=0.05), g)
    return finish_sfx(c.buf, 0.42, fin=0.005, fout=0.06)


def sfx_stomp():
    """Squishy pop: quick downward thump, tiny noise squish, then a little upward blip."""
    n, t, u = _tu(0.2)
    body = 0.85 * harm(chirp_phase(150.0 + 480.0 * np.exp(-t / 0.03)), [1.0, 0.3, 0.1]) * np.exp(-t / 0.045)
    squish = 0.35 * band_noise("stomp", n, 700.0, 3500.0) * np.exp(-t / 0.018)
    t2 = np.maximum(t - 0.06, 0.0)
    u2 = np.clip(t2 / 0.13, 0.0, 1.0)
    blip = 0.85 * harm(chirp_phase(340.0 * 2.1 ** u2), [1.0, 0.2]) * np.sin(np.pi * u2) ** 2
    return finish_sfx(body + squish + blip, 0.2, fin=0.003, fout=0.03)


def sfx_hurt():
    """Gentle 'ouch': soft tone sliding down with a slight wobble."""
    n, t, u = _tu(0.3)
    f = 620.0 * (330.0 / 620.0) ** (u ** 0.9) * (1.0 + 0.02 * np.sin(TAU * 13.0 * t))
    env = np.exp(-t / 0.17) * (1.0 - 0.3 * np.exp(-((t - 0.12) / 0.025) ** 2))
    x = harm(chirp_phase(f), [1.0, 0.25, 0.12, 0.03]) * env
    return finish_sfx(x, 0.3, fin=0.008, fout=0.06)


def sfx_fall():
    """Falling into a pit: descending slide-whistle."""
    n, t, u = _tu(0.5)
    f = 1500.0 * (260.0 / 1500.0) ** (u ** 1.1) * (1.0 + 0.012 * (0.3 + u) * np.sin(TAU * 7.0 * t))
    amp = 0.55 + 0.45 * u                      # louder as it drops: evens out perceived level
    x = harm(chirp_phase(f), [1.0, 0.12, 0.04]) * amp
    x += 0.03 * band_noise("fall", n, 1000.0, 4000.0) * amp
    return finish_sfx(x, 0.5, fin=0.015, fout=0.12)


def sfx_spring():
    """Springboard 'boing': rising pitch with a strong decaying wobble."""
    n, t, u = _tu(0.36)
    f = 250.0 * 2.4 ** (u ** 0.6) * (1.0 + 0.30 * np.exp(-t / 0.11) * np.sin(TAU * 27.0 * t))
    x = harm(chirp_phase(f), [1.0, 0.4, 0.15, 0.05]) * np.exp(-t / 0.16)
    return finish_sfx(x, 0.36, fin=0.003, fout=0.07)


def sfx_checkpoint():
    """Cheerful 3-note chime: G5, C6, E6."""
    c = Clip(0.62)
    for i, (nm, tau) in enumerate((("G5", 0.13), ("C6", 0.15), ("E6", 0.22))):
        f = hz(midi(nm))
        d = ding(f, 0.38, tau, bright=0.3)
        tt = np.arange(len(d)) / SR
        d += 0.22 * np.sin(TAU * 0.5 * f * tt) * np.exp(-tt / tau)     # warm octave below
        c.put(0.115 * i, fade(d, 0.003, 0.02), 0.8 + 0.1 * i)
    return finish_sfx(c.buf, 0.62, fin=0.003, fout=0.1)


def sfx_crumble():
    """Crumbling platform: low filtered-noise rumble with a few gritty grains."""
    n, t, u = _tu(0.4)
    r = rng("crumble")
    x = 0.8 * band_noise("crumble:low", n, 90.0, 800.0) * np.exp(-t / 0.17)
    grit = band_noise("crumble:grit", n, 400.0, 2200.0)
    genv = np.zeros(n)
    for k in range(11):
        t0 = r.uniform(0.0, 0.30)
        tt = np.maximum(t - t0, 0.0)
        genv += (t >= t0) * r.uniform(0.4, 1.0) * np.exp(-tt / r.uniform(0.012, 0.03)) * (1.0 - 0.6 * t0 / 0.30)
    x += 1.1 * grit * genv
    return finish_sfx(x, 0.4, fin=0.004, fout=0.1)


def sfx_click():
    """UI tap: tiny soft woodblock-like tick."""
    n, t, u = _tu(0.075)
    x = np.sin(chirp_phase(900.0 + 500.0 * np.exp(-t / 0.006))) * np.exp(-t / 0.014)
    x += 0.25 * np.sin(TAU * 2200.0 * t) * np.exp(-t / 0.005)
    return finish_sfx(x, 0.075, fin=0.002, fout=0.02, trim=0.85)


def sfx_whoosh():
    """Soft airy whoosh: noise through a band that sweeps up and back down."""
    n, t, u = _tu(0.5)
    centers = np.geomspace(300.0, 3800.0, 9)
    fc = 420.0 * (2300.0 / 420.0) ** (np.sin(np.pi * u) ** 1.2)
    x = np.zeros(n)
    for i, c in enumerate(centers):
        w = np.exp(-0.5 * (np.log2(c / fc) / 0.45) ** 2)
        x += w * band_noise(f"whoosh{i}", n, c / 1.3, c * 1.3, order=2)
    x *= np.sin(np.pi * u) ** 1.5
    return finish_sfx(x, 0.5, fin=0.03, fout=0.08)


def _fanfare(step, dur, lead, harmony, chords, bass, bells, kicks, snares, tag):
    c = Clip(dur + 0.6)
    for t, ln, nm in lead:
        c.put(t * step, v_brass(midi(nm), ln * step * 0.92), 0.50)
        c.put(t * step, v_lead(midi(nm), ln * step * 0.92), 0.22)
    for t, ln, nm in harmony:
        c.put(t * step, v_brass(midi(nm), ln * step * 0.92), 0.24)
    for t, ln, names in chords:
        for nm in names:
            c.put(t * step, v_epiano(midi(nm), ln * step), 0.12)
            c.put(t * step, v_pad(midi(nm), ln * step * 0.9), 0.035)
    for t, ln, nm in bass:
        c.put(t * step, v_bass(midi(nm), ln * step * 0.9), 0.34)
    for t, nm, g in bells:
        c.put(t * step, v_bell(midi(nm), 0), 0.11 * g)
    for t, g in kicks:
        c.put(t * step, p_kick(), 0.34 * g)
    for t, g in snares:
        c.put(t * step, p_snare(), 0.10 * g)
    return c.reverb(tag, wet=0.16, rt60=0.9)


def sfx_win():
    """Level complete: a short rocking motif climbing IV-V-I (original)."""
    step = 0.09
    lead = [(0, 2, "G5"), (2, 1, "E5"), (3, 3, "G5"),
            (6, 2, "A5"), (8, 1, "F5"), (9, 3, "A5"),
            (12, 2, "B5"), (14, 1, "G5"), (15, 3, "D6"),
            (18, 9, "C6")]
    harmony = [(3, 3, "E5"), (9, 3, "F5"), (15, 3, "B5"), (18, 9, "G5"), (18, 9, "E5")]
    chords = [(0, 5, ["C4", "E4", "G4"]), (6, 5, ["C4", "F4", "A4"]),
              (12, 5, ["D4", "G4", "B4"]), (18, 9, ["C4", "E4", "G4", "C5"])]
    bass = [(0, 5, "C3"), (6, 5, "F3"), (12, 5, "G3"), (18, 9, "C3")]
    bells = [(18, "C6", 1.0), (19, "E6", 0.9), (20, "G6", 0.9), (21, "C7", 0.8), (23, "G6", 0.6)]
    kicks = [(0, 1.0), (6, 1.0), (12, 1.0), (18, 1.2)]
    snares = [(16, 0.6), (17, 0.8)]
    x = _fanfare(step, 2.55, lead, harmony, chords, bass, bells, kicks, snares, "win")
    return finish_sfx(x, 2.55, fin=0.004, fout=0.22)


def sfx_victory():
    """Whole game complete: longer, grander fanfare with a 'ta-daa' ending (original)."""
    step = 0.1
    lead = [(0, 3, "E5"), (3, 1, "E5"), (4, 2, "G5"), (6, 2, "C6"),
            (8, 3, "A5"), (11, 1, "A5"), (12, 2, "F5"), (14, 2, "A5"),
            (16, 2, "D5"), (18, 2, "F5"), (20, 2, "A5"), (22, 2, "D6"),
            (24, 3, "B5"), (27, 1, "B5"), (28, 2, "D6"), (30, 2, "G5"),
            (32, 5, "C6"), (38, 2, "B5"), (40, 8, "C6")]
    harmony = [(0, 3, "C5"), (6, 2, "G5"), (8, 3, "F5"), (14, 2, "F5"), (22, 2, "A5"),
               (24, 3, "G5"), (28, 2, "B5"), (32, 5, "G5"), (32, 5, "E5"), (38, 2, "G5"),
               (40, 8, "G5"), (40, 8, "E5")]
    chords = [(0, 7, ["C4", "E4", "G4"]), (8, 7, ["C4", "F4", "A4"]), (16, 7, ["D4", "F4", "A4"]),
              (24, 7, ["D4", "G4", "B4"]), (32, 5, ["E4", "G4", "C5"]), (38, 2, ["D4", "G4", "B4"]),
              (40, 8, ["C4", "E4", "G4", "C5"])]
    bass = [(0, 7, "C3"), (8, 7, "F3"), (16, 7, "D3"), (24, 7, "G3"), (32, 5, "C3"),
            (38, 2, "G2"), (40, 8, "C3"), (40, 8, "C2")]
    bells = [(32, "C6", 1.0), (33, "E6", 0.9), (34, "G6", 0.9), (35, "C7", 0.8),
             (40, "E6", 1.0), (40, "C6", 0.8), (41, "G6", 0.9), (42, "C7", 0.9),
             (44, "G6", 0.6), (46, "C7", 0.5)]
    kicks = [(0, 1.0), (8, 1.0), (16, 1.0), (24, 1.0), (32, 1.2), (40, 1.3)]
    snares = [(24 + i, 0.35 + 0.08 * i) for i in range(8)] + [(38, 0.8), (39, 0.9)]
    x = _fanfare(step, 4.95, lead, harmony, chords, bass, bells, kicks, snares, "victory")
    return finish_sfx(x, 4.95, fin=0.004, fout=0.3)


def harm_lim(ph, fpeak, amps, fmax=FMAX, cos=False):
    """harm() minus every harmonic whose highest instantaneous frequency (k x fpeak)
    would go above fmax.  cos=True puts the harmonics in cosine phase: same spectrum,
    but a peakier wave, so steady buzzy tones are not pushed too loud by the SFX
    peak floor (the caller must fade the start in)."""
    keep = [a if (k + 1) * fpeak <= fmax else 0.0 for k, a in enumerate(amps)]
    if not cos:
        return harm(ph, keep)
    x = np.zeros_like(ph)
    for k, a in enumerate(keep):
        if a:
            x += a * np.cos((k + 1) * ph)
    return x


def sparkle(tag, dur, t0, t1, count, flo=3200.0, fhi=7000.0, taus=(0.015, 0.05)):
    """A sprinkle of tiny high sine pings at random times in [t0, t1)."""
    n, t, _ = _tu(dur)
    r = rng(tag)
    x = np.zeros(n)
    for _ in range(count):
        s, f, tk, g = r.uniform(t0, t1), r.uniform(flo, fhi), r.uniform(*taus), r.uniform(0.4, 1.0)
        tt = np.maximum(t - s, 0.0)
        x += g * np.sin(TAU * f * tt) * np.exp(-tt / tk) * (1.0 - np.exp(-tt / 0.0015))
    return x


def sfx_power():
    """Power-up: a quick zig-zag climb of soft-square blips through two octaves of
    C major over a rising glide, landing on a shimmering C7/G6 with sparkles."""
    dur = 0.6
    c = Clip(dur)
    n, t, u = _tu(dur)
    v = np.clip(t / 0.36, 0.0, 1.0)
    glide = harm(chirp_phase(523.25 * 4.0 ** v * (1.0 + 0.006 * np.sin(TAU * 9.0 * t))), [1.0, 0.15])
    c.put(0.0, glide * np.sin(np.pi * np.clip(t / 0.42, 0.0, 1.0)) ** 2, 0.16)
    blip = [(1, 1.0, None), (2, 0.10, 0.05), (3, 0.26, 0.04), (5, 0.09, 0.025), (7, 0.03, 0.015)]
    names = ["C5", "G5", "E5", "C6", "G5", "E6", "C6", "G6"]
    for i, nm in enumerate(names):
        c.put(0.038 * i, tone(hz(midi(nm)), 0.045, blip, a=0.003, r=0.06, tau=0.09), 0.5 + 0.035 * i)
    for nm, g in (("C7", 0.55), ("G6", 0.4)):
        d = ding(hz(midi(nm)), 0.29, 0.11, bright=0.18)
        tt = np.arange(len(d)) / SR
        c.put(0.31, d * (1.0 + 0.3 * np.sin(TAU * 15.0 * tt)), g)
    c.put(0.0, sparkle("power", dur, 0.26, 0.48, 9), 0.13)
    return finish_sfx(c.buf, dur, fin=0.003, fout=0.08)


def sfx_bonk():
    """Head bump on a surprise block: hollow woody 'bonk' (block modes with a quick
    pitch drop and a tiny contact tick) topped with a small E6 chime."""
    dur = 0.16
    n, t, u = _tu(dur)
    ph = chirp_phase(400.0 * (1.0 + 0.3 * np.exp(-t / 0.008)))
    x = 0.7 * np.sin(ph) * np.exp(-t / 0.06)
    x += 0.7 * np.sin(2.76 * ph + 1.5) * np.exp(-t / 0.035)    # staggered phases: rounder peak
    x += 0.2 * np.sin(5.40 * ph + 0.7) * np.exp(-t / 0.010)
    x += 0.12 * band_noise("bonk", n, 900.0, 4000.0) * np.exp(-t / 0.003)
    c = Clip(dur)
    c.put(0.0, x)
    c.put(0.01, ding(hz(midi("E6")), dur, 0.045, bright=0.2), 0.55)
    return finish_sfx(c.buf, dur, fin=0.0015, fout=0.03)


def sfx_boom():
    """Cannon 'poomf': a round low thump that drops in pitch (softened attack), with a
    warm puff of air whose brightness slides down - friendly rather than a bang."""
    dur = 0.38
    n, t, u = _tu(dur)
    att = 1.0 - np.exp(-t / 0.005)
    ph = chirp_phase(85.0 + 120.0 * np.exp(-t / 0.03))
    # strong 2nd/3rd harmonics (in staggered phase) keep it audible on small speakers
    thump = (0.6 * np.sin(ph) + 0.7 * np.sin(2 * ph + 1.6) * np.exp(-t / 0.06)
             + 0.45 * np.sin(3 * ph + 0.8) * np.exp(-t / 0.035)) * np.exp(-t / 0.10) * att
    fc = 1800.0 * (260.0 / 1800.0) ** (u ** 0.55)
    puff = np.zeros(n)
    for i, cf in enumerate(np.geomspace(150.0, 2400.0, 8)):
        w = np.exp(-0.5 * (np.log2(cf / fc) / 0.6) ** 2)
        puff += w * band_noise(f"boom{i}", n, cf / 1.3, cf * 1.3, order=2)
    puff *= (1.0 - np.exp(-t / 0.012)) * np.exp(-t / 0.10)
    return finish_sfx(thump + 0.8 * puff, dur, fin=0.002, fout=0.1)


def sfx_zap():
    """Little robot laser: a cute descending 'pew' - fast exponential drop from about
    2.3 kHz with a light soft-square edge and a faint echo."""
    dur = 0.3
    n, t, u = _tu(dur)
    f = 430.0 + 1900.0 * np.exp(-t / 0.055)
    x = harm_lim(chirp_phase(f), float(f.max()), [1.0, 0.16, 0.22, 0.05], cos=True)
    x *= (1.0 - np.exp(-t / 0.002)) * np.exp(-t / 0.065)
    c = Clip(dur)
    c.put(0.0, x)
    c.put(0.075, x, 0.22)
    return finish_sfx(c.buf, dur, fin=0.002, fout=0.06)


def sfx_robot():
    """Cheerful robot chatter 'beep-boop-bip-bweep': four soft-square blips at
    different pitches, the second bending down and the last gliding up."""
    dur = 0.62
    c = Clip(dur)
    blips = [(0.00, 0.085, "C6", "C6", 0.8), (0.13, 0.12, "G5", "E5", 1.0),
             (0.30, 0.05, "E6", "E6", 0.75), (0.40, 0.15, "A5", "D6", 0.9)]
    for t0, ln, a, b, g in blips:
        n, t, _ = _tu(ln + 0.02)
        f0, f1 = hz(midi(a)), hz(midi(b))
        f = f0 * (f1 / f0) ** (np.clip(t / ln, 0.0, 1.0) ** 0.7)
        x = harm_lim(chirp_phase(f), max(f0, f1), [1.0, 0.08, 0.30, 0.0, 0.12, 0.0, 0.05], cos=True)
        x *= 0.65 + 0.35 * np.exp(-t / 0.03)                    # tiny pluck at each blip start
        c.put(t0, fade(x, 0.004, 0.02), g)
    return finish_sfx(c.buf, dur, fin=0.003, fout=0.04)


def sfx_freeze():
    """Freezing into ice: a light crackle of tiny crystal grains, a quick upward tinkle
    of glassy pings and a high beating cluster that shimmers out over icy air."""
    dur = 0.42
    n, t, u = _tu(dur)
    r = rng("freeze")
    genv = np.zeros(n)
    for k in range(18):
        t0 = 0.24 * r.random() ** 1.5
        tt = np.maximum(t - t0, 0.0)
        genv += (t >= t0) * r.uniform(0.4, 1.0) * (1.0 - t0 / 0.3) * np.exp(-tt / r.uniform(0.002, 0.006))
    air = band_noise("freeze:air", n, 3500.0, 7000.0) * np.exp(-t / 0.12) * (1.0 - np.exp(-t / 0.02))
    x = padded_filter(0.28 * band_noise("freeze:crackle", n, 1500.0, 6000.0) * genv + 0.06 * air,
                      hi=7500.0)
    c = Clip(dur)
    for i, nm in enumerate(["E6", "F#6", "B6", "C#7", "E7", "F#7"]):
        f = hz(midi(nm))
        nn, tt, _ = _tu(0.25)
        p = (np.sin(TAU * f * tt) + 0.2 * np.sin(TAU * 2.76 * f * tt) * np.exp(-tt / 0.03)) * np.exp(-tt / 0.07)
        c.put(0.03 * i, fade(p, 0.002, 0.02), 0.35 + 0.03 * i)
    nn, tt, _ = _tu(dur - 0.12)
    shim = sum(g * np.sin(TAU * f * tt + ph0) for f, g, ph0 in
               ((2637.0, 1.0, 0.0), (2651.0, 0.9, 1.3), (3951.0, 0.45, 0.4), (3968.0, 0.4, 2.1)))
    c.put(0.12, shim * (1.0 - np.exp(-tt / 0.02)) * np.exp(-tt / 0.13), 0.3)
    return finish_sfx(c.buf + x, dur, fin=0.002, fout=0.08)


def sfx_rocket():
    """Rocket-boot burst: a quick 'fshhh' - noise through a band that jumps up and then
    eases down, over a low fluttering rumble and a faint rising jet tone."""
    dur = 0.3
    n, t, u = _tu(dur)
    fc = 600.0 + 2000.0 * (1.0 - np.exp(-t / 0.035)) * (1.0 - 0.45 * u)
    x = np.zeros(n)
    for i, cf in enumerate(np.geomspace(250.0, 4500.0, 10)):
        w = np.exp(-0.5 * (np.log2(cf / fc) / 0.55) ** 2)
        x += w * band_noise(f"rocket{i}", n, cf / 1.3, cf * 1.3, order=2)
    x += 0.45 * band_noise("rocket:low", n, 70.0, 380.0) * (1.0 + 0.35 * np.sin(TAU * 31.0 * t))
    x += 0.2 * harm(chirp_phase(260.0 * 2.0 ** (1.2 * u)), [1.0, 0.3])
    x *= (1.0 - np.exp(-t / 0.008)) * np.exp(-t / 0.13)
    return finish_sfx(padded_filter(x, hi=7000.0), dur, fin=0.004, fout=0.06)


def sfx_coin():
    """Shop purchase 'ka-ching': a short 'ka' (metal tick + quick G5 note), then a bright
    ringing G6 'ching' with bell-like overtones, a gentle shimmer and a few sparkles."""
    dur = 0.38
    c = Clip(dur)
    nt, tt, _ = _tu(0.03)
    c.put(0.0, band_noise("coin:tick", nt, 1500.0, 6000.0) * np.exp(-tt / 0.004), 0.3)
    c.put(0.0, ding(hz(midi("G5")), 0.09, 0.03, bright=0.35), 0.65)
    f = hz(midi("G6"))
    n, t, _ = _tu(dur - 0.07)
    ching = (np.sin(TAU * f * t) + 0.6 * np.sin(TAU * f * 1.0035 * t + 0.7)
             + 0.25 * np.sin(TAU * 2.0 * f * t) * np.exp(-t / 0.06)
             + 0.22 * np.sin(TAU * 2.76 * f * t) * np.exp(-t / 0.04)
             + 0.05 * np.sin(TAU * 5.40 * f * t) * np.exp(-t / 0.015))
    c.put(0.07, ching * (1.0 - np.exp(-t / 0.0015)) * np.exp(-t / 0.13), 0.75)
    c.put(0.0, sparkle("coin", dur, 0.1, 0.24, 4, flo=4000.0), 0.12)
    return finish_sfx(c.buf, dur, fin=0.002, fout=0.07)


SFX = {
    "jump": sfx_jump, "jump2": sfx_jump2, "star": sfx_star, "gem": sfx_gem, "heart": sfx_heart,
    "stomp": sfx_stomp, "hurt": sfx_hurt, "fall": sfx_fall, "spring": sfx_spring,
    "checkpoint": sfx_checkpoint, "crumble": sfx_crumble, "click": sfx_click,
    "whoosh": sfx_whoosh, "win": sfx_win, "victory": sfx_victory,
    "power": sfx_power, "bonk": sfx_bonk, "boom": sfx_boom, "zap": sfx_zap, "robot": sfx_robot,
    "freeze": sfx_freeze, "rocket": sfx_rocket, "coin": sfx_coin,
}


# --------------------------------------------------------------------------- #
# File output
# --------------------------------------------------------------------------- #
def write_wav(path: Path, x):
    pcm = np.round(np.clip(x, -1.0, 1.0) * 32767.0).astype("<i2")
    sf.write(str(path), pcm, SR, subtype="PCM_16", format="WAV")


def _ogg_crc_table():
    tbl = []
    for i in range(256):
        r = i << 24
        for _ in range(8):
            r = ((r << 1) ^ 0x04C11DB7) if r & 0x80000000 else (r << 1)
            r &= 0xFFFFFFFF
        tbl.append(r)
    return tbl


def ogg_fix_serial(path: Path, serial=OGG_SERIAL):
    """libsndfile picks a time-seeded Ogg stream serial; rewrite it (and each page
    CRC) so that the encoded file is byte-for-byte reproducible."""
    tbl = _ogg_crc_table()
    data = bytearray(path.read_bytes())
    pos = 0
    while pos < len(data):
        assert data[pos:pos + 4] == b"OggS", f"bad Ogg page at {pos} in {path.name}"
        nseg = data[pos + 26]
        plen = 27 + nseg + sum(data[pos + 27:pos + 27 + nseg])
        struct.pack_into("<I", data, pos + 14, serial)
        struct.pack_into("<I", data, pos + 22, 0)
        crc = 0
        for b in data[pos:pos + plen]:
            crc = ((crc << 8) & 0xFFFFFFFF) ^ tbl[((crc >> 24) ^ b) & 0xFF]
        struct.pack_into("<I", data, pos + 22, crc)
        pos += plen
    path.write_bytes(bytes(data))


def write_ogg(path: Path, x):
    sf.write(str(path), x.astype(np.float32), SR, format="OGG", subtype="VORBIS",
             compression_level=1.0 - OGG_QUALITY)
    ogg_fix_serial(path)


def generate_sfx(names=None):
    """Render and write the named sound effects (default: all of them)."""
    names = list(SFX) if names is None else names
    SFX_DIR.mkdir(parents=True, exist_ok=True)
    print(f"Generating {len(names)} sound effects -> {SFX_DIR}")
    for name in names:
        write_wav(SFX_DIR / f"{name}.wav", SFX[name]())


def generate(verbose=False):
    """Render everything.  Returns the pre-encoding music buffers for verification."""
    generate_sfx()
    MUSIC_DIR.mkdir(parents=True, exist_ok=True)
    print(f"Generating {len(SONGS)} music loops -> {MUSIC_DIR}")
    sources = {}
    for name, fn in SONGS.items():
        mix = fn(verbose)
        assert mix.shape == (loop_samples(name), 2) and np.all(np.isfinite(mix))
        write_ogg(MUSIC_DIR / f"{name}.ogg", mix)
        sources[name] = mix
        print(f"  {name}.ogg  {MUSIC_INFO[name]}, {tempo_bpm(name):.2f} BPM, "
              f"{MUSIC_SPECS[name][2]} bars, {loop_samples(name) / SR:.3f} s")
    return sources


# --------------------------------------------------------------------------- #
# Verification
# --------------------------------------------------------------------------- #
def dom_freq(seg):
    """Strongest spectral peak (Hz) of a segment."""
    if len(seg) < 64:
        return 0.0
    nfft = max(8192, len(seg))
    X = np.abs(np.fft.rfft(seg * np.hanning(len(seg)), nfft))
    return float(np.argmax(X)) * SR / nfft


def hf_share(x, fc=6000.0):
    """Fraction of signal energy above fc."""
    X = np.abs(np.fft.rfft(x, axis=0)) ** 2
    f = np.fft.rfftfreq(x.shape[0], 1.0 / SR)
    return float(X[f >= fc].sum() / X.sum())


def check_sfx():
    ok = True
    print("\nSOUND EFFECTS  (assets/audio/sfx, required: 32000 Hz mono PCM_16, "
          f"peak {SFX_PEAK_RANGE[0]:.2f}-{SFX_PEAK_RANGE[1]:.2f}, zero start/end)")
    hdr = (f"{'file':<15}{'dur(s)':>7}{'rate':>7}{'ch':>3}{'fmt':>7}{'peak':>7}{'rms':>7}"
           f"{'loudA':>7}{'|x0|':>8}{'|xN|':>8}{'f.start>f.end Hz':>18}{'KB':>7}  status")
    print(hdr)
    print("-" * len(hdr))
    for name, (dlo, dhi) in SFX_DUR.items():
        p = SFX_DIR / f"{name}.wav"
        if not p.exists():
            print(f"{name + '.wav':<15} MISSING")
            ok = False
            continue
        info = sf.info(str(p))
        x, sr = sf.read(str(p), dtype="float64", always_2d=True)
        ch = x.shape[1]
        x = x[:, 0]
        dur = len(x) / sr
        pk, rm = peak(x), rms(x)
        k = int(0.35 * len(x))
        f0, f1 = dom_freq(x[:k]), dom_freq(x[-k:])
        errs = []
        if sr != SR:
            errs.append("rate")
        if ch != 1:
            errs.append("channels")
        if info.subtype != "PCM_16":
            errs.append("subtype")
        if not (dlo <= dur <= dhi):
            errs.append("duration")
        if pk > PEAK_LIMIT:
            errs.append("CLIP")
        if not (SFX_PEAK_RANGE[0] <= pk <= SFX_PEAK_RANGE[1]):
            errs.append("peak-range")
        if abs(x[0]) > 1e-3 or abs(x[-1]) > 1e-3:
            errs.append("edge-not-zero")
        if abs(float(np.mean(x))) > 2e-3:
            errs.append("dc")
        ok &= not errs
        print(f"{p.name:<15}{dur:>7.3f}{sr:>7d}{ch:>3d}{info.subtype:>7}{pk:>7.3f}{rm:>7.3f}"
              f"{st_loudness(x):>7.3f}{abs(x[0]):>8.5f}{abs(x[-1]):>8.5f}"
              f"{f0:>9.0f} >{f1:>6.0f} {p.stat().st_size / 1024:>7.1f}  "
              f"{'PASS' if not errs else 'FAIL: ' + ','.join(errs)}")
    return ok


def check_music(sources=None):
    ok = True
    print("\nMUSIC LOOPS  (assets/audio/music, required: 32000 Hz Ogg Vorbis, peak <= "
          f"{PEAK_LIMIT}, RMS {MUSIC_RMS_RANGE[0]}-{MUSIC_RMS_RANGE[1]}, exact length, seamless wrap)")
    hdr = (f"{'file':<12}{'dur(s)':>8}{'rate':>7}{'ch':>3}{'peak':>7}{'rms':>7}{'KB':>7}"
           f"{'samples dec/expected':>22}{'wrap jump':>11}{'med|d|':>9}{'p95|d|':>9}"
           f"{'wrap d2':>9}{'p99.9 d2':>9}{'HF>6k':>7}  status")
    print(hdr)
    print("-" * len(hdr))
    extra = []
    for name in MUSIC_SPECS:
        p = MUSIC_DIR / f"{name}.ogg"
        if not p.exists():
            print(f"{name + '.ogg':<12} MISSING")
            ok = False
            continue
        info = sf.info(str(p))
        x, sr = sf.read(str(p), dtype="float64", always_2d=True)
        n, ch = x.shape
        expect = loop_samples(name)
        pk, rm = peak(x), rms(x)
        # loop boundary: last sample -> first sample versus ordinary neighbours
        jump = float(np.max(np.abs(x[0] - x[-1])))
        d1 = np.abs(np.diff(x, axis=0))
        med, p95 = float(np.median(d1)), float(np.percentile(d1, 95))
        wrap = np.concatenate([x[-2:], x[:2]])
        wd2 = float(np.max(np.abs(np.diff(wrap, n=2, axis=0))))
        p999 = float(np.percentile(np.abs(np.diff(x, n=2, axis=0)), 99.9))
        hf = hf_share(x)
        size = p.stat().st_size / 1024
        errs, warns = [], []
        if sr != SR:
            errs.append("rate")
        if info.format != "OGG" or info.subtype != "VORBIS":
            errs.append("format")
        if n != expect:
            errs.append("length")
        if pk > PEAK_LIMIT:
            errs.append("CLIP")
        if not (MUSIC_RMS_RANGE[0] <= rm <= MUSIC_RMS_RANGE[1]):
            errs.append("rms")
        if not (30.0 <= n / sr <= 45.0):
            errs.append("duration")
        if jump > p95:
            errs.append("wrap-jump")
        if wd2 > p999:
            errs.append("wrap-kink")
        if size > 500.0:
            warns.append("size>500KB")
        if sources is not None and name in sources and n == expect:
            src = sources[name]
            err = x - src
            snr = db(rms(src) / max(rms(err), 1e-12))
            m = 2048
            edge = rms(np.concatenate([err[:m], err[-m:]]))
            # alignment: correlation of decoded vs source at lags -3..3 (mono sum)
            a, b = x.sum(axis=1), src.sum(axis=1)
            cors = {lag: float(np.dot(a[8:-8], np.roll(b, lag)[8:-8])) for lag in range(-3, 4)}
            best = max(cors, key=cors.get)
            if best != 0:
                errs.append("codec-shift")
            step, spb, bars = MUSIC_SPECS[name]
            ext = np.concatenate([err, err[:m]])
            lines = [rms(ext[k * step * spb - m:k * step * spb + m]) for k in range(1, bars)]
            if edge > 1.5 * max(lines):
                errs.append("codec-edge")
            src_jump = float(np.max(np.abs(src[0] - src[-1])))
            extra.append(f"  {p.name:<11} codec SNR {snr:5.1f} dB | best alignment lag {best:+d} | "
                         f"codec error at loop point = {edge / max(rms(err), 1e-12):4.2f} x track average "
                         f"(other bar lines: {min(lines) / rms(err):4.2f}-{max(lines) / rms(err):4.2f} x) | "
                         f"source wrap jump {src_jump:.5f} | source peak {peak(src):.3f}")
        ok &= not errs
        status = "PASS" if not errs else "FAIL: " + ",".join(errs)
        if warns:
            status += " (warn: " + ",".join(warns) + ")"
        print(f"{p.name:<12}{n / sr:>8.3f}{sr:>7d}{ch:>3d}{pk:>7.3f}{rm:>7.3f}{size:>7.1f}"
              f"{str(n) + '/' + str(expect):>22}{jump:>11.5f}{med:>9.5f}{p95:>9.5f}"
              f"{wd2:>9.5f}{p999:>9.5f}{100 * hf:>6.2f}%  {status}")
    if extra:
        print("\nDecoded Ogg compared with the exactly periodic source render:")
        print("\n".join(extra))
    return ok


def check_all(sources=None):
    ok_s = check_sfx()
    ok_m = check_music(sources)
    listing = [p for d in (SFX_DIR, MUSIC_DIR) if d.exists() for p in sorted(d.iterdir())]
    files = [p for p in listing if p.suffix in (".wav", ".ogg")]
    stray = [p.name for p in listing if p.suffix not in (".wav", ".ogg", ".import")]
    total = sum(p.stat().st_size for p in files)
    print(f"\nMusic key / tempo / length:")
    for name in MUSIC_SPECS:
        step, spb, bars = MUSIC_SPECS[name]
        print(f"  {name + '.ogg':<11} {MUSIC_INFO[name]:<28} {tempo_bpm(name):7.2f} BPM  "
              f"{bars} bars  ({step} samples per 16th note)")
    print(f"\nTotal audio size: {total / 1024:.1f} KB in {len(files)} wav/ogg files"
          + (f"  (other files present: {stray})" if stray else ""))
    ok = ok_s and ok_m
    print("RESULT:", "ALL CHECKS PASSED" if ok else "SOME CHECKS FAILED")
    return ok


def main():
    ap = argparse.ArgumentParser(description="Generate and verify the game's audio assets.")
    ap.add_argument("--check", action="store_true", help="only verify the files already on disk")
    ap.add_argument("-v", "--verbose", action="store_true", help="print mix/composition diagnostics")
    ap.add_argument("--only", metavar="NAME[,NAME...]",
                    help="render and write only these sound effects (no music), then verify")
    args = ap.parse_args()
    if args.only is not None:
        if args.check:
            ap.error("--only and --check cannot be combined")
        names = list(dict.fromkeys(s.strip() for s in args.only.split(",") if s.strip()))
        unknown = [s for s in names if s not in SFX]
        if not names or unknown:
            ap.error(f"unknown sound effect(s): {', '.join(unknown) or '(none given)'}; "
                     f"choose from: {', '.join(SFX)}")
        generate_sfx(names)
        sources = None
    else:
        sources = None if args.check else generate(args.verbose)
    sys.exit(0 if check_all(sources) else 1)


if __name__ == "__main__":
    main()
