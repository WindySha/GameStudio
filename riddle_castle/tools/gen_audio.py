#!/usr/bin/env python3
# -*- coding: utf-8 -*-
# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy==2.5.4", "soundfile==0.14.0"]
# ///
"""
gen_audio.py - procedural audio for 谜语城堡 (Riddle Castle), a calm point-and-click
escape-room game for 8-9 year olds.

Run from the project root (system python has no numpy, so use uv):

    uv run --with numpy==2.5.4 --with soundfile==0.14.0 python tools/gen_audio.py

    ... tools/gen_audio.py --check    # only verify the files already on disk
    ... tools/gen_audio.py -v         # also print mix / composition diagnostics

(`uv run tools/gen_audio.py` does the same thing through the inline metadata above.)

Output (relative to the project root = parent of this script's directory):
    assets/audio/sfx/*.wav     19 effects, 16-bit mono PCM, 32000 Hz
    assets/audio/music/*.ogg   5 loops, Ogg Vorbis stereo, 32000 Hz, seamless

Everything is synthesised from scratch with numpy (additive synthesis, filtered
noise, a small convolution reverb).  All tunes are original compositions written
for this game as scale-degree melodies over common chord progressions.

Design notes
  * Timbres are deliberately soft: sine/triangle-like voices with a handful of
    quickly fading harmonics, nothing synthesised above 9 kHz, gentle percussion.
  * The three room loops share G as their tonal centre (G major, G minor, C Lydian)
    and the pitched effects stick to notes that fit all of them (G, A, C, D, plus
    the G major triad for the "success" sounds), so an effect never clashes with
    whatever room music is playing underneath.
  * Music loops are rendered on a circular timeline: every note tail, echo and the
    reverb wrap around the loop length, so the end flows into the start exactly.
    Loop length = samples-per-16th x steps-per-bar x bars (always a whole number).
    The player only has to set `loop = true` on the stream.
  * Sound effects are normalised to a common short-term A-weighted loudness with
    the peak kept inside 0.45-0.85; they start and end on an exact zero sample.
  * Small, frequent sounds (tap, dial, switch, page, move) are deliberately set a
    little lower than the reward sounds.
  * Music is normalised quieter (RMS about 0.11-0.13, peaks under 0.8) so effects
    stay on top; the three room loops sit a touch below the title and ending.

The script is deterministic: a fixed seed drives every noise source and the Ogg
stream serial number (normally random) is rewritten to a constant, so re-running
it with the same numpy / soundfile versions reproduces byte-identical files.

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
SEED = 61201                    # master seed for every noise source
ROOT = Path(__file__).resolve().parent.parent
SFX_DIR = ROOT / "assets" / "audio" / "sfx"
MUSIC_DIR = ROOT / "assets" / "audio" / "music"

TAU = 2.0 * np.pi
SQRT2 = float(np.sqrt(2.0))
FMAX = 9000.0                   # no synthesised partial above this (no piercing highs)

PEAK_LIMIT = 0.89               # hard requirement for every file (about -1 dBFS)
SFX_PEAK_RANGE = (0.45, 0.85)   # required peak window for sound effects
SFX_LOUD_TARGET = 0.27          # short-term A-weighted RMS aimed at by every SFX
SFX_HF_LIMIT = 0.12             # max share of an effect's energy above 6 kHz
MUSIC_RMS_RANGE = (0.07, 0.14)
MUSIC_LOUD_TARGET = 0.093       # sqrt(RMS * A-weighted RMS) aimed at by a music loop
MUSIC_DUR_RANGE = (45.0, 70.0)  # seconds
MUSIC_SIZE_KB = 650.0           # soft size budget per loop
MUSIC_CEIL = 0.80               # soft-limiter ceiling before Vorbis encoding
OGG_QUALITY = 0.3               # Vorbis quality (libsndfile compression_level = 1 - q)
OGG_SERIAL = 0x5249444C         # fixed Ogg stream serial -> reproducible bytes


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


def nf(name: str) -> float:
    """Note name -> frequency in Hz."""
    return hz(midi(name))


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


def triads(segs):
    """Same progression with every chord reduced to its triad (for clean arpeggios)."""
    return [(t, ln, root, iv[:3], sym) for t, ln, root, iv, sym in segs]


def rootless(segs):
    """Same progression with the root left out of every four-note chord (the bass has
    it), so close pad voicings never contain the maj7's root/seventh semitone."""
    return [(t, ln, root, iv[1:] if len(iv) > 3 else iv, sym) for t, ln, root, iv, sym in segs]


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
    """Soft triangle-ish lead with mild delayed vibrato (ending loop, fanfares)."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.22, None), (3, 0.17, 0.6), (4, 0.05, 0.3),
                       (5, 0.07, 0.25), (7, 0.02, 0.12)],
             a=0.007, r=0.09, dec=0.12, sus=0.5, vib_rate=5.6, vib_depth=0.0045,
             vib_delay=0.18, fmax=6500.0)
    return _norm(x, f)


def v_reed(m, gate):
    """Mellow reed / ney-like lead with a small pitch scoop (pyramid / pirate rooms)."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.10, None), (3, 0.34, None), (4, 0.05, None),
                       (5, 0.13, 0.6), (7, 0.04, 0.3)],
             a=0.022, r=0.10, dec=0.15, sus=0.62, vib_rate=5.4, vib_depth=0.005,
             vib_delay=0.2, scoop=0.4, fmax=6000.0)
    return _norm(x, f)


def v_epiano(m, gate):
    """Warm electric-piano-like pluck."""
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


def v_harp(m, gate):
    """Plucked string with harmonics that fade faster the higher they are."""
    f = hz(m)
    tau = float(np.clip(0.65 * (220.0 / f) ** 0.4, 0.2, 0.9))
    parts = [(k, 1.0 / k ** 1.25, tau / k ** 0.8) for k in range(1, 11)]
    x = tone(f, max(gate, 0.12), parts, a=0.003, r=0.18, tau=tau)
    return _norm(x, f, ref=261.6)


def v_oud(m, gate):
    """Brighter, drier pluck (pyramid / pirate ostinato)."""
    f = hz(m)
    tau = float(np.clip(0.3 * (220.0 / f) ** 0.4, 0.1, 0.5))
    parts = [(k, 1.0 / k ** 1.2, tau / k ** 0.7) for k in range(1, 10)]
    x = tone(f, max(gate, 0.08), parts, a=0.002, r=0.1, tau=tau, fmax=6500.0)
    return _norm(x, f, ref=261.6)


def v_pizzs(m, gate):
    """Pizzicato string-section note: short round pluck, rings freely (gate ignored)."""
    f = hz(m)
    tau = float(np.clip(0.17 * (330.0 / f) ** 0.4, 0.08, 0.26))
    parts = [(k, 1.0 / k ** 1.4, tau / k ** 0.8) for k in range(1, 8)]
    x = tone(f, 3.0 * tau, parts, a=0.004, r=0.05, tau=tau, fmax=6000.0)
    return _norm(x, f, ref=261.6)


def v_pad(m, gate):
    """Warm slow pad: two slightly detuned mellow oscillators."""
    f = hz(m)
    parts = [(1, 1.0, None), (2, 0.33, None), (3, 0.14, None), (4, 0.07, None), (5, 0.03, None)]
    x = (tone(f * 2.0 ** (5.0 / 1200.0), gate, parts, a=0.14, r=0.4)
         + tone(f * 2.0 ** (-5.0 / 1200.0), gate, parts, a=0.14, r=0.4))
    return _norm(x, f, ref=261.6)


def v_spacepad(m, gate):
    """Very slow, glassy pad that swells in and out (space station / clock tower)."""
    f = hz(m)
    parts = [(1, 1.0, None), (2, 0.24, None), (3, 0.08, None), (4, 0.03, None)]
    x = (tone(f * 2.0 ** (4.0 / 1200.0), gate, parts, a=0.9, r=1.5)
         + tone(f * 2.0 ** (-4.0 / 1200.0), gate, parts, a=0.9, r=1.5))
    return _norm(x, f, ref=261.6)


def v_bass(m, gate):
    """Round bass with a little 2nd/3rd harmonic so it survives small speakers."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.55, 0.6), (3, 0.3, 0.35), (4, 0.12, 0.2),
                       (5, 0.05, 0.12)],
             a=0.006, r=0.07, dec=0.12, sus=0.6)
    return x / peak(x)


def v_softbass(m, gate):
    """Long, gently swelling bass note for the slow loops."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.5, 1.2), (3, 0.25, 0.7), (4, 0.08, 0.4)],
             a=0.03, r=0.35, dec=0.5, sus=0.55)
    return x / peak(x)


def v_pizz(m, gate):
    """Soft pizzicato bass (waltz)."""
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
    x = band_noise(f"hat{i}", n, 5000.0, 9000.0) * np.exp(-t / 0.02)
    return _n(fade(x, 0.002, 0.02))


def p_shaker(i=0):
    n = int(0.13 * SR)
    t = np.arange(n) / SR
    env = np.minimum(1.0, t / 0.012) * np.exp(-np.maximum(t - 0.012, 0.0) / 0.03)
    x = band_noise(f"shaker{i}", n, 3000.0, 8000.0) * env
    return _n(fade(x, 0.003, 0.03))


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
    """Tambourine jingle: a cloud of short high partials."""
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


def p_tick(f=2100.0, tag="tick"):
    """Clock escapement tick: a tiny, round, slightly pitched click."""
    n = int(0.06 * SR)
    t = np.arange(n) / SR
    x = np.sin(TAU * f * t) * np.exp(-t / 0.007) + 0.4 * np.sin(TAU * 1.52 * f * t) * np.exp(-t / 0.004)
    x += 0.5 * np.sin(TAU * 0.4 * f * t) * np.exp(-t / 0.010)
    x += 0.15 * band_noise(tag, n, 2500.0, 6500.0) * np.exp(-t / 0.003)
    return _n(fade(x, 0.001, 0.02))


# --------------------------------------------------------------------------- #
# Looping song container.  Every write wraps around the loop length, so note
# tails, echoes and reverb that run past the end are folded back onto the start.
# --------------------------------------------------------------------------- #
# name -> (samples per 16th step, steps per bar, bars)
MUSIC_SPECS = {
    "title":  (4200, 12, 32),
    "room_a": (7200, 16, 16),
    "room_b": (5200, 12, 32),
    "room_c": (8000, 16, 16),
    "ending": (4100, 16, 24),
}
# name -> (key / metre, steps per felt beat)
MUSIC_INFO = {
    "title":  ("D minor, 3/4 waltz", 4),
    "room_a": ("G major, 4/4", 4),
    "room_b": ("G minor (Andalusian), 6/8", 6),
    "room_c": ("C Lydian, 4/4", 4),
    "ending": ("G major, 4/4", 4),
}


def loop_samples(name):
    step, spb, bars = MUSIC_SPECS[name]
    return step * spb * bars


def tempo_bpm(name):
    """Felt beats per minute (quarter notes, or dotted quarters in 6/8)."""
    return 60.0 * SR / (MUSIC_SPECS[name][0] * MUSIC_INFO[name][1])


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
        start = int(round(t * self.step)) % self.n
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
        self.put(stem, t, vnote(voice, m, ln * self.step * art / SR), gain, pan)

    def _in(self, t, bars):
        return bars is None or bars[0] <= t // self.spb < bars[1]

    # -- arrangement helpers -------------------------------------------------
    def melody(self, stem, voice, events, gain=1.0, pan=0.0, art=0.9, transpose=0,
               bars=None, minlen=1, beat=4):
        r = rng(f"{self.name}:{stem}:mel")
        for t, ln, m in events:
            if not self._in(t, bars) or ln < minlen:
                continue
            pos = t % self.spb
            acc = 1.0 if pos % beat == 0 else (0.92 if pos % 2 == 0 else 0.84)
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

    def drums(self, stem, samples, patterns, gain, pan=0.0, offset=0.0):
        """patterns: one string per bar (cycled). x = hit, o = soft, X = accent, . = rest.
        offset (in steps) lays the hits slightly behind the grid."""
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
                    self.put(stem, bar * self.spb + i + offset, samples[k % len(samples)], gain * vel, pan)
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

    def check_melody(self, events, segs, scale, beat=4):
        """Composition lint: out-of-scale notes and strong-beat non-chord tones."""
        pcs = {(_NOTE[s[0]] + s.count("#") - s[1:].count("b")) % 12 for s in scale.split()}
        for t, ln, m in events:
            bar, pos = t // self.spb + 1, t % self.spb
            _, _, root, iv, sym = chord_at(segs, t)
            if m % 12 not in pcs:
                self.lint.append(f"bar {bar} step {pos}: {_PC_NAMES[m % 12]} not in scale")
            elif pos % beat == 0 and ln >= 3 and (m - root) % 12 not in iv:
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
            print(f"  [{self.name}] {MUSIC_INFO[self.name][0]}, {tempo_bpm(self.name):.2f} BPM, "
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
# Music: five original loops
# --------------------------------------------------------------------------- #
def song_title(verbose=False):
    """Title - D minor music-box waltz: curious and a little mysterious, kept friendly
    by pizzicato strings, a soft bass and a sunnier middle section in F major."""
    S = Song("title")
    pa = ["Dm", "Dm", "Bb", "F", "Gm", "Dm", "Gm", "A"]
    pa2 = ["Dm", "Dm", "Bb", "F", "Gm", "Dm", "A", "Dm"]
    pb = ["F", "C", "Dm", "Bb", "F", "C", "Gm", "A"]
    segs = parse_prog(pa + pa2 + pb + pa2, S.spb)
    A = ["D5:4 F5:2 A5:2 D6:4",
         "C#6:2 D6:2 A5:8",
         "Bb5:4 D6:2 Bb5:2 F5:4",
         "A5:8 r:4",
         "G5:4 Bb5:2 D6:2 G6:4",
         "F6:2 E6:2 D6:8",
         "Bb5:4 A5:2 G5:2 Bb5:4",
         "A5:8 E5:4"]
    A2 = ["D5:4 F5:2 A5:2 D6:4",
          "C#6:2 D6:2 A5:8",
          "Bb5:4 D6:2 F6:2 D6:4",
          "C6:8 r:4",
          "G5:4 Bb5:2 D6:2 G6:4",
          "F6:2 E6:2 D6:4 A5:4",
          "C#6:4 E6:2 C#6:2 A5:4",
          "D6:8 r:4"]
    B = ["F5:4 A5:4 C6:4",
         "E6:6 D6:2 C6:4",
         "A5:4 D6:4 F6:4",
         "D6:8 Bb5:4",
         "A5:4 C6:4 F6:4",
         "E6:6 G6:2 E6:4",
         "D6:4 Bb5:4 G5:4",
         "A5:4 C#6:4 E6:4"]
    A3 = A2[:6] + ["E6:4 C#6:4 A5:4", "D6:8 r:2 C#5:2"]
    ev = parse_bars(A + A2 + B + A3, S.spb)
    S.check_melody(ev, segs, "D E F G A Bb C C#")

    S.stem("lead", send=0.55)
    S.stem("warm", send=0.5)
    S.stem("pizz", send=0.35)
    S.stem("harp", send=0.4)
    S.stem("twinkle", send=0.7)
    S.stem("pad", send=0.5)
    S.stem("bass", send=0.1)
    S.stem("perc", send=0.25)

    S.melody("lead", v_musicbox, ev, gain=0.30, pan=-0.05)
    S.echo("lead", 2, level=0.13, taps=2)
    # an e-piano shadows the long melody notes an octave lower once the tune repeats
    S.melody("warm", v_epiano, ev, gain=0.15, pan=0.2, transpose=-12, bars=(8, 16), minlen=4)
    S.melody("warm", v_epiano, ev, gain=0.16, pan=0.2, transpose=-12, bars=(24, 32), minlen=4)
    S.stabs("pizz", v_pizzs, segs, lo=midi("A3"), offsets=[4, 8], ln=3, gain=0.30, bars=(0, 16))
    S.stabs("pizz", v_pizzs, segs, lo=midi("A3"), offsets=[4, 8], ln=3, gain=0.30, bars=(24, 32))
    S.arp("harp", v_harp, segs, lo=midi("F3"), pattern=[0, 2, 3, 4, 3, 2], every=2, ln=3,
          gain=0.36, pan=0.2, pan_alt=0.12, bars=(16, 24), accents=[1.0, 0.75, 0.85])
    S.arp("twinkle", v_musicbox, segs, lo=midi("D6"), pattern=[None, None, 1, None, 2, None],
          every=2, ln=2, gain=0.09, pan=0.35, pan_alt=0.2, bars=(24, 32))
    S.pad("pad", v_pad, segs, lo=midi("F3"), gain=0.085, bars=(8, 32))
    S.bass("bass", v_pizz, segs, lo=midi("D2"), gain=0.34, pattern=[(0, 6, "R")], art=1.0)
    S.bass("bass", v_softbass, segs, lo=midi("D2"), gain=0.11, pattern=[(0, 11, "R")],
           bars=(8, 32), art=0.95)
    S.drums("perc", [p_shaker(0), p_shaker(1)],
            ["............"] * 8 + ["....o...o..."] * 8 + ["....o......."] * 8 + ["....o...o..."] * 8,
            gain=0.22, pan=0.3)
    return S.render(wet=0.22, rt60=1.6, verbose=verbose)


def song_room_a(verbose=False):
    """Rooms A (study, lab) - G major 'thinking' music: slow pad chords, a harp figure
    with gaps in it and a few unhurried e-piano notes.  No drums, no busy lead."""
    S = Song("room_a")
    segs = parse_prog(["Gmaj7", "Em7", "Cmaj7", "D", "Gmaj7", "Bm7", "Cmaj7", "D",
                       "Em7", "Cmaj7", "Gmaj7", "D", "Am7", "Bm7", "Cmaj7", "D"], S.spb)
    mel = ["r:8 D5:4 B4:4",
           "E5:8 r:8",
           "r:8 E5:4 G5:4",
           "F#5:8 r:8",
           "r:8 D5:4 B4:4",
           "D5:6 F#5:2 A5:8",
           "G5:8 E5:8",
           "D5:8 r:8",
           "r:4 G5:4 B5:4 G5:4",
           "E5:8 r:8",
           "r:4 D5:4 G5:4 B5:4",
           "A5:8 r:8",
           "r:4 C5:4 E5:4 G5:4",
           "F#5:8 D5:8",
           "E5:8 r:4 G5:4",
           "F#5:6 E5:2 D5:8"]
    ev = parse_bars(mel, S.spb)
    S.check_melody(ev, segs, "G A B C D E F#")
    tri = triads(segs)

    S.stem("lead", send=0.6)
    S.stem("bells", send=0.7)
    S.stem("harp", send=0.45)
    S.stem("pad", send=0.5)
    S.stem("bass", send=0.0)

    S.melody("lead", v_epiano, ev, gain=0.165, pan=-0.1, art=1.0)
    S.echo("lead", 3, level=0.2, taps=3)
    S.melody("bells", v_bell, ev, gain=0.045, pan=0.3, transpose=12, bars=(8, 16), minlen=8)
    S.arp("harp", v_harp, tri, lo=midi("D3"), pattern=[0, None, 2, None, 3, 4, None, 2],
          every=2, ln=4, gain=0.22, pan=0.2, pan_alt=0.12, accents=[1.0, 0.8, 0.85, 0.8])
    S.pad("pad", v_pad, rootless(segs), lo=midi("G3"), gain=0.095)
    S.bass("bass", v_softbass, segs, lo=midi("E2"), pattern=[(0, 13, "R")], gain=0.20, art=0.95)
    return S.render(wet=0.25, rt60=1.8, target=0.088, verbose=verbose)


def song_room_b(verbose=False):
    """Rooms B (pyramid, pirate cabin) - G minor in a rocking 6/8 over the descending
    Gm-F-Eb-D cadence; the D chords bring the 'exotic' Eb-F# step.  Reed phrases with
    long gaps, a plucked ostinato and a light frame drum."""
    S = Song("room_b")
    pa = ["Gm", "Gm", "F", "F", "Eb", "Eb", "D", "D"]
    pa2 = ["Gm", "Gm", "F", "F", "Eb", "Cm", "D", "Gm"]
    pb = ["Bb", "F", "Gm", "D", "Bb", "F", "Eb", "D"]
    pa3 = ["Gm", "Gm", "F", "F", "Eb", "Cm", "D", "D"]
    segs = parse_prog(pa + pa2 + pb + pa3, S.spb)
    A = ["G4:4 Bb4:2 D5:6",
         "C5:2 Bb4:2 A4:2 G4:6",
         "r:12",
         "r:6 A4:2 C5:2 F5:2",
         "G5:6 Eb5:4 D5:2",
         "Eb5:4 D5:2 Bb4:6",
         "D5:4 Eb5:2 F#5:6",
         "Eb5:2 D5:2 C5:2 D5:6"]
    A2 = ["G4:4 Bb4:2 D5:6",
          "G5:4 F5:2 D5:6",
          "r:12",
          "r:6 C5:2 F5:2 A5:2",
          "Bb5:6 G5:4 Eb5:2",
          "G5:4 Eb5:2 C5:6",
          "D5:4 F#5:2 A5:6",
          "G5:6 r:6"]
    B = ["D5:4 F5:2 Bb5:6",
         "A5:4 G5:2 F5:6",
         "Bb5:4 A5:2 G5:6",
         "F#5:4 Eb5:2 D5:6",
         "r:6 D5:2 F5:2 Bb5:2",
         "C6:6 A5:6",
         "G5:4 Bb5:2 G5:4 Eb5:2",
         "F#5:6 D5:6"]
    A3 = ["G4:4 Bb4:2 D5:6",
          "C5:2 Bb4:2 A4:2 G4:6",
          "r:12",
          "r:6 A4:2 C5:2 F5:2",
          "G5:6 Eb5:4 D5:2",
          "C5:4 Eb5:2 G5:6",
          "F#5:4 Eb5:2 D5:6",
          "r:12"]
    ev = parse_bars(A + A2 + B + A3, S.spb)
    S.check_melody(ev, segs, "G A Bb C D Eb F F#", beat=6)

    S.stem("lead", send=0.5)
    S.stem("oud", send=0.3)
    S.stem("drone", send=0.4)
    S.stem("bass", send=0.0)
    S.stem("drums", send=0.15)

    S.melody("lead", v_reed, ev, gain=0.165, pan=0.05, art=0.9, beat=6)
    S.echo("lead", 6, level=0.12, taps=2)
    S.arp("oud", v_oud, segs, lo=midi("G3"), pattern=[0, None, 2, 3, None, 2], every=2, ln=2,
          gain=0.36, pan=-0.3, pan_alt=0.1, accents=[1.0, 0.7, 0.8, 0.9, 0.7, 0.8])
    # open-fifth drone (no third) keeps the modal colour
    drone = [(t, ln, root, (0, 7), sym) for t, ln, root, _, sym in segs]
    S.pad("drone", v_pad, drone, lo=midi("D3"), gain=0.07, nv=2, pans=(-0.4, 0.4))
    S.bass("bass", v_bass, segs, lo=midi("D2"), gain=0.27, art=0.8,
           pattern=[(0, 5, "R"), (6, 5, "5")])
    S.drums("drums", p_dum(), ["x...........", "x.........o."], gain=0.27)
    S.drums("drums", p_tek(), ["......x....."] * 31 + ["......x.o.x."], gain=0.17, pan=0.25)
    S.drums("drums", p_ka(), ["....o.....o.", "....o...o.o."], gain=0.12, pan=-0.25)
    S.drums("drums", [p_shaker(0), p_shaker(1), p_shaker(2)], "x.o.o.x.o.o.", gain=0.06, pan=0.4)
    S.drums("drums", [p_jingle(0), p_jingle(1)],
            ["............"] * 16 + ["......x....."] * 8 + ["............"] * 8, gain=0.06, pan=-0.4)
    return S.render(wet=0.17, rt60=1.1, target=0.090, verbose=verbose)


def song_room_c(verbose=False):
    """Rooms C (space station, clock tower) - C Lydian at exactly 60 BPM: a clock's
    tick-tock on the beat, slow glassy pads, sparse bell tones with long echoes and a
    quiet mallet 'cog' figure on the off-beats."""
    S = Song("room_c")
    segs = parse_prog(["Cmaj7", "D", "Cmaj7", "D", "Em7", "D", "Cmaj7", "Bm7",
                       "Cmaj7", "D", "Em7", "G", "Am7", "G", "Cmaj7", "D"], S.spb)
    mel = ["E5:4 G5:4 B5:8",
           "A5:8 F#5:8",
           "r:8 G5:4 E5:4",
           "F#5:8 r:8",
           "E5:4 G5:4 D6:8",
           "A5:8 F#5:4 D5:4",
           "E5:8 B5:8",
           "A5:8 F#5:8",
           "G5:4 B5:4 E6:8",
           "D6:8 A5:8",
           "B5:8 G5:4 E5:4",
           "D5:8 r:8",
           "r:4 C5:4 E5:4 G5:4",
           "B5:8 G5:8",
           "E5:4 G5:4 B5:4 E6:4",
           "D6:12 r:4"]
    ev = parse_bars(mel, S.spb)
    S.check_melody(ev, segs, "C D E F# G A B")
    tri = triads(segs)

    S.stem("bell", send=0.7)
    S.stem("chime", send=0.8)
    S.stem("cogs", send=0.4)
    S.stem("pad", send=0.6)
    S.stem("bass", send=0.1)
    S.stem("tick", send=0.3)

    S.melody("bell", v_bell, ev, gain=0.20, pan=-0.1)
    S.echo("bell", 3, level=0.22, taps=3)
    S.arp("chime", v_musicbox, tri, lo=midi("G5"),
          pattern=[None, None, None, 2, None, None, None, 1], every=2, ln=2,
          gain=0.07, pan=0.0, pan_alt=0.5, bars=(8, 16))
    S.echo("chime", 3, level=0.4, taps=3)
    S.arp("cogs", v_marimba, tri, lo=midi("G4"), pattern=[None, 0, None, 2, None, 1, None, 2],
          every=2, ln=2, gain=0.16, pan=0.25, pan_alt=0.15, bars=(4, 16))
    S.pad("pad", v_spacepad, rootless(segs), lo=midi("G3"), gain=0.11)
    S.bass("bass", v_softbass, segs, lo=midi("G2"), pattern=[(0, 14, "R")], gain=0.19, art=0.95)
    # the clock sits 7.5 ms behind the grid so that no sharp onset lands on the loop point
    S.drums("tick", p_tick(2100.0, "tick"), "x.......x.......", gain=0.24, pan=-0.2, offset=0.03)
    S.drums("tick", p_tick(1650.0, "tock"), "....x.......x...", gain=0.21, pan=0.2, offset=0.03)
    return S.render(wet=0.30, rt60=2.2, target=0.088, verbose=verbose)


def song_ending(verbose=False):
    """Ending - G major, bright and bouncy: soft lead over mallet off-beats, a hopping
    bass and light drums; a glockenspiel joins for the last eight bars."""
    S = Song("ending")
    pa = ["G", "C", "D", "G", "Em", "C", "Am:8 D:8", "G"]
    pb = ["C", "G", "C", "D", "Em", "Bm", "C", "D"]
    segs = parse_prog(pa + pb + pa, S.spb)
    A = ["B4:2 D5:2 G5:4 D5:2 B4:2 D5:4",
         "E5:2 G5:2 C5:4 E5:2 D5:2 C5:4",
         "A4:2 D5:2 F#5:4 A5:3 G5:1 F#5:4",
         "G5:4 D5:2 B4:2 G4:4 r:4",
         "B4:2 E5:2 G5:4 E5:2 B4:2 E5:4",
         "C5:2 E5:2 G5:4 A5:2 G5:2 E5:4",
         "A5:2 E5:2 C5:2 E5:2 D5:2 F#5:2 A5:2 F#5:2",
         "G5:6 D5:2 B4:2 G4:2 r:4"]
    B = ["E5:3 G5:3 E5:2 C5:2 D5:2 E5:4",
         "D5:3 G5:3 D5:2 B4:2 C5:2 D5:4",
         "E5:3 G5:3 C6:2 G5:2 E5:2 G5:4",
         "F#5:3 A5:3 F#5:2 D5:4 r:4",
         "G5:2 E5:2 B4:2 E5:2 G5:2 B5:2 G5:4",
         "F#5:2 D5:2 B4:2 D5:2 F#5:2 B5:2 F#5:4",
         "E5:2 C5:2 G4:2 C5:2 E5:2 G5:2 C6:4",
         "A5:4 F#5:2 D5:2 E5:2 F#5:2 A5:2 r:2"]
    A2 = A[:6] + ["A5:2 E5:2 C5:2 E5:2 D5:2 F#5:2 A5:2 D6:2",
                  "G5:6 D5:2 B4:2 D5:2 G5:2 r:2"]
    ev = parse_bars(A + B + A2, S.spb)
    S.check_melody(ev, segs, "G A B C D E F#")

    S.stem("lead", send=0.4)
    S.stem("glock", send=0.5)
    S.stem("stabs", send=0.3)
    S.stem("pad", send=0.4)
    S.stem("bass", send=0.0)
    S.stem("drums", send=0.12)

    S.melody("lead", v_lead, ev, gain=0.37, pan=-0.05, art=0.82)
    S.echo("lead", 3, level=0.09, taps=2)
    S.melody("glock", v_bell, ev, gain=0.12, pan=0.35, transpose=12, bars=(16, 24), minlen=2)
    S.stabs("stabs", v_marimba, segs, lo=midi("B3"), offsets=[2, 6, 10, 14], ln=2, gain=0.23)
    S.pad("pad", v_pad, segs, lo=midi("G3"), gain=0.055, bars=(8, 16))
    S.bass("bass", v_bass, segs, lo=midi("E2"), gain=0.35, art=0.7,
           pattern=[(0, 3, "R"), (6, 2, "R"), (8, 3, "5"), (14, 2, "R")])
    S.drums("drums", p_kick(), ["x.......x.......", "x.......x.....o."], gain=0.34)
    S.drums("drums", p_snare(), ["....x.......x..."] * 7 + ["....x.......x.oo"], gain=0.17, pan=0.1)
    S.drums("drums", [p_hat(0), p_hat(1), p_hat(2)],
            ["..x...x...x...x."] * 8 + ["o.x.o.x.o.x.o.x."] * 16, gain=0.10, pan=-0.3)
    S.drums("drums", [p_jingle(0), p_jingle(1)],
            ["................"] * 8 + ["....x.......x..."] * 8 + ["................"] * 8,
            gain=0.06, pan=0.4)
    return S.render(wet=0.14, rt60=0.9, target=0.095, verbose=verbose)


SONGS = {
    "title": song_title, "room_a": song_room_a, "room_b": song_room_b,
    "room_c": song_room_c, "ending": song_ending,
}


# --------------------------------------------------------------------------- #
# Sound effects
# --------------------------------------------------------------------------- #
# name -> allowed duration range in seconds
SFX_DUR = {
    "tap": (0.05, 0.08), "pickup": (0.21, 0.30), "use": (0.30, 0.41), "wrong": (0.30, 0.41),
    "dial": (0.04, 0.065), "unlock": (0.52, 0.69), "open": (0.43, 0.58), "solve": (0.78, 1.03),
    "hint": (0.43, 0.58), "page": (0.21, 0.30), "water": (0.60, 0.80), "move": (0.10, 0.145),
    "switch": (0.065, 0.10), "pop": (0.17, 0.24), "gear": (0.78, 1.03), "bell": (1.4, 1.8),
    "star": (0.43, 0.58), "escape": (2.2, 2.8), "finale": (4.1, 5.0),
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
    return fade(x * env, 0.0005, 0.015)


def click(tag, dur, modes, noise=0.0, band=(1500.0, 6000.0), ntau=0.003):
    """Small struck-object click: decaying resonances [(Hz, amp, tau)] plus a very
    short noise burst for the contact."""
    n, t, _ = _tu(dur)
    x = np.zeros(n)
    for f, amp, tau in modes:
        x += amp * np.sin(TAU * f * t) * np.exp(-t / tau)
    if noise:
        x += noise * band_noise(tag, n, band[0], band[1]) * np.exp(-t / ntau)
    return fade(x, 0.001, min(0.015, dur * 0.3))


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


def finish_sfx(x, dur, fin=0.003, fout=0.02, trim=1.0, ceil=None):
    """Trim to length, remove DC, fade both ends to exactly zero, then normalise to
    the common loudness target while keeping the peak inside SFX_PEAK_RANGE.
    trim scales the target for sounds meant to sit lower (taps, ticks); ceil lowers
    the peak cap for clicks whose loudness would otherwise be chased with sheer peak."""
    n = int(round(dur * SR))
    y = np.zeros(n)
    y[:min(n, len(x))] = x[:n]
    y = fade(padded_filter(y, lo=40.0, order=2), fin, fout)
    g = SFX_LOUD_TARGET * trim / st_loudness(y)
    pk = float(np.clip(peak(y) * g, SFX_PEAK_RANGE[0] + 0.02, ceil or SFX_PEAK_RANGE[1] - 0.01))
    return y * (pk / peak(y))


def sfx_tap():
    """UI tap: one tiny, round, low 'tok'."""
    dur = 0.06
    n, t, u = _tu(dur)
    x = np.sin(chirp_phase(640.0 + 240.0 * np.exp(-t / 0.008))) * np.exp(-t / 0.013)
    x += 0.12 * np.sin(TAU * 1500.0 * t) * np.exp(-t / 0.004)
    return finish_sfx(x, dur, fin=0.002, fout=0.02, trim=0.55)


def sfx_pickup():
    """Item collected: bright quick two-note rise, a fourth (D6 -> G6)."""
    dur = 0.26
    c = Clip(dur)
    c.put(0.0, ding(nf("D6"), 0.12, 0.05, bright=0.28), 0.85)
    c.put(0.075, ding(nf("G6"), 0.185, 0.065, bright=0.22), 1.0)
    return finish_sfx(c.buf, dur, fin=0.003, fout=0.04, trim=0.95)


def sfx_use():
    """Item used: soft click, then a small D6 chime with a quiet fifth above."""
    dur = 0.36
    c = Clip(dur)
    c.put(0.0, click("use", 0.05, [(1250.0, 1.0, 0.006), (640.0, 0.7, 0.010)], noise=0.3), 0.55)
    c.put(0.07, ding(nf("D6"), 0.29, 0.085, bright=0.25), 1.0)
    c.put(0.07, ding(nf("A6"), 0.24, 0.06, bright=0.1), 0.28)
    return finish_sfx(c.buf, dur, fin=0.002, fout=0.06)


def sfx_wrong():
    """Not quite: two soft low mallet notes stepping down a minor third (C4 -> A3); a
    strong octave partial keeps the pitch audible on small speakers."""
    dur = 0.36
    parts = [(1, 1.0, None), (2, 0.9, 0.30), (3, 0.3, 0.12), (4, 0.1, 0.05)]
    c = Clip(dur)
    c.put(0.0, tone(nf("C4"), 0.11, parts, a=0.010, r=0.06, tau=0.16), 0.9)
    c.put(0.15, tone(nf("A3"), 0.13, parts, a=0.010, r=0.08, tau=0.20), 1.0)
    return finish_sfx(c.buf, dur, fin=0.004, fout=0.05)


def sfx_dial():
    """One tick of a combination-lock dial: tiny metal-on-wood click."""
    dur = 0.05
    x = click("dial", dur, [(1900.0, 0.8, 0.006), (3100.0, 0.4, 0.003), (780.0, 0.7, 0.010)],
              noise=0.45, band=(1500.0, 5500.0))
    return finish_sfx(x, dur, fin=0.001, fout=0.015, ceil=0.70)


def sfx_unlock():
    """Lock springs open: a two-stage clack, then a short rising sparkle."""
    dur = 0.62
    c = Clip(dur)
    c.put(0.0, click("unlock1", 0.09, [(520.0, 1.0, 0.018), (1200.0, 0.6, 0.008)],
                     noise=0.6, band=(900.0, 4500.0), ntau=0.006), 0.7)
    c.put(0.07, click("unlock2", 0.10, [(380.0, 1.0, 0.022), (870.0, 0.6, 0.010)],
                      noise=0.6, band=(900.0, 4500.0), ntau=0.006), 1.0)
    for i, nm in enumerate(["D6", "G6", "B6", "D7"]):
        c.put(0.16 + 0.058 * i, ding(nf(nm), 0.27, 0.10, bright=0.2), 0.45 + 0.05 * i)
    return finish_sfx(c.buf, dur, fin=0.002, fout=0.1)


def sfx_open():
    """Drawer / door sliding open: low wooden rumble with a slow creak and a soft stop."""
    dur = 0.5
    n, t, u = _tu(dur)
    slide = np.sin(np.pi * np.clip(u / 0.8, 0.0, 1.0)) ** 0.7        # the slide ends at 80 %
    x = 0.75 * band_noise("open:low", n, 110.0, 520.0) * slide
    x += 0.50 * band_noise("open:scrape", n, 500.0, 1800.0, order=2) * slide * (
        0.6 + 0.4 * np.sin(TAU * 23.0 * t + 1.0))
    creak = harm(chirp_phase(230.0 * (1.0 + 0.3 * u)), [1.0, 0.55, 0.35, 0.2, 0.1])
    creak *= (0.5 + 0.5 * np.sin(chirp_phase(26.0 + 16.0 * u))) ** 3  # stick-slip pulses
    x += 0.36 * creak * slide
    t2 = np.maximum(t - 0.40, 0.0)
    stop = np.sin(TAU * 150.0 * t2) * np.exp(-t2 / 0.028) + 0.6 * np.sin(TAU * 420.0 * t2) * np.exp(-t2 / 0.014)
    x += 0.9 * stop * (t >= 0.40)
    return finish_sfx(x, dur, fin=0.02, fout=0.06)


def sfx_solve():
    """Puzzle solved: sparkly ascending G-major (add 9) arpeggio with a shimmering top."""
    dur = 0.92
    c = Clip(dur)
    names = ["G5", "B5", "D6", "G6", "A6", "B6", "D7"]
    for i, nm in enumerate(names):
        last = i == len(names) - 1
        d = ding(nf(nm), 0.46 if last else 0.24, 0.17 if last else 0.09, bright=0.22)
        if last:
            tt = np.arange(len(d)) / SR
            d = d * (1.0 + 0.22 * np.sin(TAU * 15.0 * tt))
        c.put(0.075 * i, d, 0.62 + 0.06 * i)
    for nm in ("G6", "B6"):                                         # soft chord under the top note
        c.put(0.45, ding(nf(nm), 0.44, 0.16, bright=0.15), 0.3)
    return finish_sfx(c.reverb("solve", wet=0.10, rt60=0.6), dur, fin=0.003, fout=0.12)


def sfx_hint():
    """The mechanical owl: a cute, soft 'hoo-hoo' (short C5, longer D5)."""
    dur = 0.5

    def hoot(f0, d, tag):
        n, t, u = _tu(d)
        f = f0 * (1.0 + 0.05 * np.sin(np.pi * u) - 0.035 * u) * (1.0 + 0.005 * np.sin(TAU * 6.0 * t))
        x = harm(chirp_phase(f), [1.0, 0.16, 0.06, 0.02])
        x += 0.03 * band_noise(tag, n, 600.0, 2500.0)
        env = np.clip(u / 0.25, 0.0, 1.0) * np.clip((1.0 - u) / 0.45, 0.0, 1.0)
        return x * np.sin(0.5 * np.pi * env) ** 2

    c = Clip(dur)
    c.put(0.0, hoot(nf("C5"), 0.17, "hoot1"), 0.85)
    c.put(0.2, hoot(nf("D5"), 0.30, "hoot2"), 1.0)
    return finish_sfx(c.buf, dur, fin=0.01, fout=0.03)


def sfx_page():
    """Notebook page flip: soft swish of rising filtered noise ending in a tiny flick."""
    dur = 0.25
    n, t, u = _tu(dur)
    centers = np.geomspace(700.0, 5200.0, 8)
    fc = 1000.0 * (3800.0 / 1000.0) ** (u ** 0.8)
    x = np.zeros(n)
    for i, c in enumerate(centers):
        w = np.exp(-0.5 * (np.log2(c / fc) / 0.5) ** 2)
        x += w * band_noise(f"page{i}", n, c / 1.3, c * 1.3, order=2)
    x *= np.sin(np.pi * u ** 0.75) ** 1.4
    t2 = np.maximum(t - 0.19, 0.0)
    x += 0.8 * band_noise("page:flick", n, 1800.0, 5500.0) * np.clip(t2 / 0.002, 0.0, 1.0) * np.exp(-t2 / 0.007)
    return finish_sfx(x, dur, fin=0.02, fout=0.04, trim=0.75)


def sfx_water():
    """Water pouring: a soft trickle with a stream of little rising 'bloop' bubbles."""
    dur = 0.7
    n, t, u = _tu(dur)
    r = rng("water")
    c = Clip(dur)
    c.put(0.0, 0.16 * band_noise("water:trickle", n, 700.0, 3200.0, order=2)
          * (0.65 + 0.35 * np.sin(TAU * 9.0 * t)) * (0.8 + 0.2 * np.sin(TAU * 31.0 * t + 2.0)))
    for k in range(30):
        t0 = 0.6 * (k + r.uniform(0.0, 1.0)) / 30.0
        d = r.uniform(0.028, 0.065)
        f0 = r.uniform(380.0, 1050.0)
        m = int(d * SR)
        uu = np.arange(m) / m
        b = np.sin(chirp_phase(f0 * r.uniform(1.2, 1.75) ** uu)) * np.sin(np.pi * uu ** 0.6) ** 1.5
        c.put(t0, b, r.uniform(0.35, 1.0) * (300.0 / f0 + 0.6))
    return finish_sfx(c.buf, dur, fin=0.03, fout=0.14)


def sfx_move():
    """A wooden piece set down: one soft knock."""
    dur = 0.12
    n, t, u = _tu(dur)
    x = 0.6 * np.sin(chirp_phase(175.0 + 90.0 * np.exp(-t / 0.012))) * np.exp(-t / 0.024)
    x += 1.0 * np.sin(TAU * 540.0 * t) * np.exp(-t / 0.018)
    x += 0.4 * np.sin(TAU * 910.0 * t) * np.exp(-t / 0.011)
    x += 0.22 * band_noise("move", n, 800.0, 3500.0) * np.exp(-t / 0.004)
    return finish_sfx(x, dur, fin=0.0015, fout=0.03, ceil=0.80)


def sfx_switch():
    """Toggle / rotate: a light tick followed at once by a pitched 'tock' (A5)."""
    dur = 0.08
    n, t, u = _tu(dur)
    x = 0.55 * np.sin(TAU * 1500.0 * t) * np.exp(-t / 0.004)
    x += 0.25 * band_noise("switch", n, 2000.0, 5500.0) * np.exp(-t / 0.003)
    t2 = np.maximum(t - 0.024, 0.0)
    x += (np.sin(TAU * 880.0 * t2) * np.exp(-t2 / 0.014) + 0.3 * np.sin(TAU * 1760.0 * t2) * np.exp(-t2 / 0.007))
    return finish_sfx(x, dur, fin=0.001, fout=0.02, trim=0.7)


def sfx_pop():
    """Light comic pop: a quick upward 'bwip' with a small boing wobble."""
    dur = 0.2
    n, t, u = _tu(dur)
    f = 270.0 + 680.0 * (1.0 - np.exp(-t / 0.018))
    f *= 1.0 + 0.12 * np.exp(-t / 0.06) * np.sin(TAU * 32.0 * t)
    x = harm(chirp_phase(f), [1.0, 0.25, 0.08]) * np.exp(-t / 0.055)
    x += 0.2 * band_noise("pop", n, 1000.0, 4000.0) * np.exp(-t / 0.004)
    return finish_sfx(x, dur, fin=0.002, fout=0.04)


def sfx_gear():
    """Clockwork ratchet: fifteen quick ticks that speed up and rise an octave over a
    quiet whirr."""
    dur = 0.9
    n, t, u = _tu(dur)
    c = Clip(dur)
    t0 = 0.01
    for i in range(15):
        f = 900.0 * 2.0 ** (i / 14.0)
        tick = click(f"gear{i}", 0.045, [(f, 1.0, 0.007), (1.5 * f, 0.45, 0.004), (0.5 * f, 0.4, 0.009)],
                     noise=0.3, band=(1500.0, 5000.0))
        c.put(t0, tick, 0.6 + 0.4 * i / 14.0)
        t0 += 0.084 * 0.94 ** i
    whirr = band_noise("gear:whirr", n, 300.0, 1400.0) * np.sin(np.pi * u) ** 0.5
    whirr *= (0.5 + 0.5 * np.sin(chirp_phase(12.0 + 16.0 * u))) ** 2
    return finish_sfx(c.buf + 0.10 * whirr, dur, fin=0.003, fout=0.06)


def sfx_bell():
    """Warm clock-tower bell (strike note G4): hum, prime, tierce, quint and octave
    partials, each a slowly beating pair, after a soft mallet thud."""
    dur = 1.6
    n, t, u = _tu(dur)
    f = nf("G4")
    parts = [(0.5, 0.40, 1.5), (1.0, 1.0, 1.0), (1.2, 0.28, 0.7), (1.5, 0.22, 0.55),
             (2.0, 0.55, 0.5), (2.5, 0.15, 0.32), (3.0, 0.16, 0.26), (4.0, 0.08, 0.18),
             (5.33, 0.04, 0.10)]
    x = np.zeros(n)
    for k, (ratio, amp, tau) in enumerate(parts):
        det = 0.22 + 0.11 * k                    # every partial beats at its own slow rate
        x += amp * np.exp(-t / tau) * (0.72 * np.sin(TAU * (f * ratio - det) * t)
                                       + 0.28 * np.sin(TAU * (f * ratio + det) * t))
    x += 0.22 * band_noise("bell:strike", n, 300.0, 2500.0) * np.exp(-t / 0.010)
    c = Clip(dur)
    c.put(0.0, x)
    return finish_sfx(c.reverb("bell", wet=0.14, rt60=1.1), dur, fin=0.003, fout=0.4)


def sfx_star():
    """Star awarded: one bright D6 bell ding with a tremolo shimmer and a few tiny
    sparkles above it."""
    dur = 0.5
    n, t, u = _tu(dur)
    f = nf("D6")
    c = Clip(dur)
    c.put(0.0, ding(f, dur, 0.17, bright=0.32) * (1.0 + 0.2 * np.sin(TAU * 13.0 * t)))
    c.put(0.0, 0.18 * np.sin(TAU * 0.5 * f * t) * np.exp(-t / 0.12))    # warm octave below
    for nm, t0 in (("A6", 0.05), ("D7", 0.10), ("G7", 0.155), ("D7", 0.215), ("A6", 0.28)):
        c.put(t0, ding(nf(nm), 0.13, 0.035, bright=0.08), 0.13)
    return finish_sfx(c.buf, dur, fin=0.002, fout=0.14)


def _fanfare(step, dur, lead, harmony, chords, bass, bells, kicks, snares, tag):
    """Brass lead (with a soft octave-up doubling for sparkle), brass harmony, e-piano
    and pad chords, bass, bells, soft kick and snare, in a small room."""
    c = Clip(dur + 0.6)
    for t, ln, nm in lead:
        c.put(t * step, v_brass(midi(nm), ln * step * 0.92), 0.50)
        c.put(t * step, v_lead(midi(nm) + 12, ln * step * 0.92), 0.17)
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


def sfx_escape():
    """Room escaped: three quick rising arpeggio figures (I-IV-V) landing on a held
    tonic, G major (original)."""
    step = 0.09
    lead = [(0, 1, "D4"), (1, 1, "G4"), (2, 2, "B4"), (4, 1, "G4"), (5, 1, "B4"),
            (6, 2, "C5"), (8, 1, "G4"), (9, 1, "C5"), (10, 2, "E5"),
            (12, 2, "D5"), (14, 1, "A4"), (15, 1, "D5"), (16, 2, "F#5"), (18, 1, "D5"), (19, 1, "F#5"),
            (20, 8, "G5")]
    harmony = [(2, 2, "G4"), (10, 2, "C5"), (16, 2, "D5"), (20, 8, "D5"), (20, 8, "B4")]
    chords = [(0, 5, ["B3", "D4", "G4"]), (6, 5, ["C4", "E4", "G4"]),
              (12, 7, ["A3", "D4", "F#4"]), (20, 8, ["B3", "D4", "G4", "B4"])]
    bass = [(0, 5, "G2"), (6, 5, "C3"), (12, 7, "D3"), (20, 8, "G2")]
    bells = [(20, "G6", 1.0), (21, "B6", 0.9), (22, "D7", 0.8), (24, "G6", 0.6)]
    kicks = [(0, 1.0), (6, 1.0), (12, 1.0), (20, 1.2)]
    snares = [(18, 0.6), (19, 0.8)]
    x = _fanfare(step, 2.6, lead, harmony, chords, bass, bells, kicks, snares, "escape")
    return finish_sfx(x, 2.6, fin=0.004, fout=0.22)


def sfx_finale():
    """Whole castle escaped: the escape figure grown into a longer fanfare with a
    deceptive turn (vi-IV) before the final V-I, G major (original)."""
    step = 0.1
    lead = [(0, 1, "D4"), (1, 1, "G4"), (2, 1, "B4"), (3, 5, "D5"),
            (8, 1, "E4"), (9, 1, "G4"), (10, 1, "C5"), (11, 5, "E5"),
            (16, 2, "C5"), (18, 2, "E5"), (20, 2, "D5"), (22, 2, "F#5"),
            (24, 3, "G5"), (27, 1, "F#5"), (28, 3, "E5"), (31, 1, "C5"),
            (32, 1, "D5"), (33, 1, "F#5"), (34, 2, "A5"),
            (36, 8, "G5")]
    harmony = [(3, 5, "B4"), (11, 5, "C5"), (16, 2, "A4"), (18, 2, "C5"), (20, 2, "A4"),
               (22, 2, "D5"), (24, 3, "E5"), (28, 3, "C5"), (34, 2, "F#5"),
               (36, 8, "D5"), (36, 8, "B4")]
    chords = [(0, 7, ["B3", "D4", "G4"]), (8, 7, ["C4", "E4", "G4"]), (16, 4, ["A3", "C4", "E4"]),
              (20, 4, ["A3", "D4", "F#4"]), (24, 4, ["B3", "E4", "G4"]), (28, 4, ["C4", "E4", "G4"]),
              (32, 4, ["A3", "D4", "F#4"]), (36, 8, ["B3", "D4", "G4", "B4"])]
    bass = [(0, 7, "G2"), (8, 7, "C3"), (16, 4, "A2"), (20, 4, "D3"), (24, 4, "E3"),
            (28, 4, "C3"), (32, 4, "D3"), (36, 8, "G2"), (36, 8, "G3")]
    bells = [(3, "D6", 0.7), (11, "E6", 0.7), (24, "G6", 0.8),
             (36, "G6", 1.0), (36, "B5", 0.8), (37, "B6", 0.9), (38, "D7", 0.9),
             (40, "G6", 0.7), (41, "B6", 0.6), (42, "D7", 0.55)]
    kicks = [(0, 1.0), (8, 1.0), (16, 1.0), (20, 0.8), (24, 1.0), (28, 0.8), (32, 1.0), (36, 1.3)]
    snares = [(28 + i, 0.35 + 0.08 * i) for i in range(6)] + [(34, 0.85), (35, 0.95)]
    x = _fanfare(step, 4.7, lead, harmony, chords, bass, bells, kicks, snares, "finale")
    return finish_sfx(x, 4.7, fin=0.004, fout=0.3)


SFX = {
    "tap": sfx_tap, "pickup": sfx_pickup, "use": sfx_use, "wrong": sfx_wrong, "dial": sfx_dial,
    "unlock": sfx_unlock, "open": sfx_open, "solve": sfx_solve, "hint": sfx_hint,
    "page": sfx_page, "water": sfx_water, "move": sfx_move, "switch": sfx_switch,
    "pop": sfx_pop, "gear": sfx_gear, "bell": sfx_bell, "star": sfx_star,
    "escape": sfx_escape, "finale": sfx_finale,
}
assert set(SFX) == set(SFX_DUR)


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


def generate(verbose=False):
    """Render everything.  Returns the pre-encoding music buffers for verification."""
    SFX_DIR.mkdir(parents=True, exist_ok=True)
    MUSIC_DIR.mkdir(parents=True, exist_ok=True)
    print(f"Generating {len(SFX)} sound effects -> {SFX_DIR}")
    for name, fn in SFX.items():
        write_wav(SFX_DIR / f"{name}.wav", fn())
    print(f"Generating {len(SONGS)} music loops -> {MUSIC_DIR}")
    sources = {}
    for name, fn in SONGS.items():
        mix = fn(verbose)
        assert mix.shape == (loop_samples(name), 2) and np.all(np.isfinite(mix))
        write_ogg(MUSIC_DIR / f"{name}.ogg", mix)
        sources[name] = mix
        print(f"  {name}.ogg  {MUSIC_INFO[name][0]}, {tempo_bpm(name):.2f} BPM, "
              f"{MUSIC_SPECS[name][2]} bars, {loop_samples(name) / SR:.3f} s")
    return sources


# --------------------------------------------------------------------------- #
# Verification
# --------------------------------------------------------------------------- #
def hf_share(x, fc=6000.0):
    """Fraction of signal energy above fc."""
    X = np.abs(np.fft.rfft(x, axis=0)) ** 2
    f = np.fft.rfftfreq(x.shape[0], 1.0 / SR)
    return float(X[f >= fc].sum() / X.sum())


def centroid(x):
    """Spectral centroid in Hz (a rough 'brightness' figure)."""
    X = np.abs(np.fft.rfft(x)) ** 2
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    return float((X * f).sum() / X.sum())


def check_sfx():
    ok = True
    print("\nSOUND EFFECTS  (assets/audio/sfx, required: 32000 Hz mono PCM_16, "
          f"peak {SFX_PEAK_RANGE[0]:.2f}-{SFX_PEAK_RANGE[1]:.2f}, zero start/end, "
          f"<= {100 * SFX_HF_LIMIT:.0f}% energy above 6 kHz)")
    hdr = (f"{'file':<13}{'dur(s)':>7}{'rate':>7}{'ch':>3}{'fmt':>7}{'peak':>7}{'rms':>7}"
           f"{'loudA':>7}{'|x0|':>8}{'|xN|':>8}{'centroid':>9}{'HF>6k':>7}{'KB':>7}  status")
    print(hdr)
    print("-" * len(hdr))
    for name, (dlo, dhi) in SFX_DUR.items():
        p = SFX_DIR / f"{name}.wav"
        if not p.exists():
            print(f"{name + '.wav':<13} MISSING")
            ok = False
            continue
        info = sf.info(str(p))
        x, sr = sf.read(str(p), dtype="float64", always_2d=True)
        ch = x.shape[1]
        x = x[:, 0]
        dur = len(x) / sr
        pk, rm, hf = peak(x), rms(x), hf_share(x)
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
        if hf > SFX_HF_LIMIT:
            errs.append("too-bright")
        ok &= not errs
        print(f"{p.name:<13}{dur:>7.3f}{sr:>7d}{ch:>3d}{info.subtype:>7}{pk:>7.3f}{rm:>7.3f}"
              f"{st_loudness(x):>7.3f}{abs(x[0]):>8.5f}{abs(x[-1]):>8.5f}"
              f"{centroid(x):>9.0f}{100 * hf:>6.2f}%{p.stat().st_size / 1024:>7.1f}  "
              f"{'PASS' if not errs else 'FAIL: ' + ','.join(errs)}")
    return ok


def check_music(sources=None):
    ok = True
    print("\nMUSIC LOOPS  (assets/audio/music, required: 32000 Hz stereo Ogg Vorbis, peak <= "
          f"{PEAK_LIMIT}, RMS {MUSIC_RMS_RANGE[0]}-{MUSIC_RMS_RANGE[1]}, "
          f"{MUSIC_DUR_RANGE[0]:.0f}-{MUSIC_DUR_RANGE[1]:.0f} s, exact length, seamless wrap)")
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
        if ch != 2:
            errs.append("channels")
        if info.format != "OGG" or info.subtype != "VORBIS":
            errs.append("format")
        if n != expect:
            errs.append("length")
        if pk > PEAK_LIMIT:
            errs.append("CLIP")
        if not (MUSIC_RMS_RANGE[0] <= rm <= MUSIC_RMS_RANGE[1]):
            errs.append("rms")
        if not (MUSIC_DUR_RANGE[0] <= n / sr <= MUSIC_DUR_RANGE[1]):
            errs.append("duration")
        if jump > p95:
            errs.append("wrap-jump")
        if wd2 > p999:
            errs.append("wrap-kink")
        if size > MUSIC_SIZE_KB:
            warns.append(f"size>{MUSIC_SIZE_KB:.0f}KB")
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
    expected = {f"{n}.wav" for n in SFX} | {f"{n}.ogg" for n in SONGS}
    stray = [p.name for p in listing
             if p.suffix not in (".import",) and p.name not in expected and not p.name.startswith(".")]
    total = sum(p.stat().st_size for p in files)
    print("\nMusic key / tempo / length:")
    for name in MUSIC_SPECS:
        step, spb, bars = MUSIC_SPECS[name]
        print(f"  {name + '.ogg':<11} {MUSIC_INFO[name][0]:<28} {tempo_bpm(name):7.2f} BPM  "
              f"{bars} bars  ({step} samples per 16th note)")
    print(f"\nTotal audio size: {total / 1024:.1f} KB in {len(files)} wav/ogg files"
          + (f"  (unexpected files present: {stray})" if stray else ""))
    ok = ok_s and ok_m
    print("RESULT:", "ALL CHECKS PASSED" if ok else "SOME CHECKS FAILED")
    return ok


def main():
    ap = argparse.ArgumentParser(description="Generate and verify the game's audio assets.")
    ap.add_argument("--check", action="store_true", help="only verify the files already on disk")
    ap.add_argument("-v", "--verbose", action="store_true", help="print mix/composition diagnostics")
    args = ap.parse_args()
    sources = None if args.check else generate(args.verbose)
    sys.exit(0 if check_all(sources) else 1)


if __name__ == "__main__":
    main()
