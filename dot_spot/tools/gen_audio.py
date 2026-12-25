#!/usr/bin/env python3
# -*- coding: utf-8 -*-
# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy==2.5.4", "soundfile==0.14.0"]
# ///
"""
gen_audio.py - procedural audio for 点点找不同 (Dotty's Spot the Difference), a gentle
spot-the-difference picture game for 4-7 year olds.  A ladybug called 点点 / Dotty
shows two picture-book scenes side by side; the child taps what is different.  There
is no timer and nothing can be lost, so every sound here is soft, warm and round:
music box, marimba, kalimba, glockenspiel, celesta, pizzicato, lullaby pads.

Run from the project root (system python has no numpy, so use uv):

    uv run --with numpy==2.5.4 --with soundfile==0.14.0 python tools/gen_audio.py

    ... tools/gen_audio.py --check    # only verify the files already on disk
    ... tools/gen_audio.py -v         # also print mix / composition diagnostics

(`uv run tools/gen_audio.py` does the same thing through the inline metadata above.)

Output (relative to the project root = parent of this script's directory):
    assets/audio/sfx/*.wav     22 effects, 16-bit mono PCM, 32000 Hz
    assets/audio/music/*.ogg   4 loops, Ogg Vorbis stereo, 32000 Hz, seamless

Everything is synthesised from scratch with numpy (additive synthesis, filtered
noise, a small convolution reverb).  All tunes are original compositions written
for this game as note-name melodies over common chord progressions.

Music
  title    C major, 4/4   title + level map: music box over a plucked lyre figure and
                          a soft plucked bass; a glockenspiel leads the middle part
  level_a  G major, 4/4   sunny outdoor levels: hopping marimba tune with rests in it,
                          pizzicato "boom-chick", a music box quotes the Dotty motif
  level_b  F major, 3/4   cosy indoor levels: music-box waltz, a kalimba takes the
                          middle section (the Dotty motif in waltz time)
  level_c  C major, 4/4   dreamy levels: slow celesta lullaby over a glassy pad; its
                          last two bars are the Dotty motif, very slowly
  The "Dotty motif" opens the title theme: two short repeated notes (the ladybug's
  dots), a breath, then a little climb and a settle -
      C C . E G A | G. E D       (scale degrees 1 1 . 3 5 6 | 5. 3 2)
  The `win` jingle starts with it at double speed and `cheer` plays it as a fanfare.

Design notes
  * Background for a child who is concentrating on pictures: major keys only,
    moderate or slow tempi, melodies with gaps, no drums (level_a has a whisper of
    shaker and a wood tick, nothing else), nothing tense, sad or startling.
  * Timbres are deliberately soft: sine-like voices with a handful of quickly fading
    partials, nothing synthesised above 9 kHz.
  * Harmony rule: the three keys used (C, G and F major) all contain C D E G A, the
    C major pentatonic.  Every pitched effect uses only those five notes (enforced:
    the effects can only look pitches up through pm()/pf(), which refuse any other
    note), so an effect never clashes with whichever loop is playing.
  * found_1 .. found_6 are one three-note figure (root, third-ish, octave) moved up
    the pentatonic one step per file: C D E G A C.  found_1 and found_6 are both the
    C major chord, an octave apart, so the sixth find lands home and brightest.
  * Music loops are rendered on a circular timeline: every note tail, echo and the
    reverb wrap around the loop length, so the end flows into the start exactly.
    Loop length = samples-per-16th x steps-per-bar x bars (always a whole number).
    The player only has to set `loop = true` on the stream.
  * Sound effects start and end on an exact zero sample and are normalised by
    short-term A-weighted loudness into one of five level classes (SFX_LEVELS):
    hush (wrong, calm) < quiet (tap, pop, whoosh, toggles) < soft < normal
    (found_*, unlock) < full (win, cheer).  Frequent sounds sit well below the
    reward sounds and a wrong tap is the quietest thing in the game.
  * Music is normalised quieter still (RMS about 0.07-0.10, peaks under 0.8) so the
    effects and the spoken guidance stay on top.
  * --check re-reads every file and verifies format, duration, peak, loudness
    window, brightness, the loudness order of the effects, the found_* staircase
    and, for the loops, exact length, size budget and a seamless wrap; it exits
    non-zero if anything fails.

The script is deterministic: a fixed seed drives every noise source and the Ogg
stream serial number (normally random) is rewritten to a constant, so re-running
it with the same numpy / soundfile versions reproduces byte-identical files.
(The loops are handed to the Vorbis encoder in fixed-size blocks: libsndfile
crashes when given more than about a minute of audio in one call.)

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
SEED = 70125                    # master seed for every noise source
ROOT = Path(__file__).resolve().parent.parent
SFX_DIR = ROOT / "assets" / "audio" / "sfx"
MUSIC_DIR = ROOT / "assets" / "audio" / "music"

TAU = 2.0 * np.pi
SQRT2 = float(np.sqrt(2.0))
FMAX = 9000.0                   # no synthesised partial above this (no piercing highs)

PEAK_LIMIT = 0.89               # hard requirement for every file (about -1 dBFS)
SFX_HF_LIMIT = 0.12             # max share of an effect's energy above 6 kHz
SFX_TOP_LIMIT = 0.005           # max share of an effect's energy above FMAX (9 kHz)
# level class -> (loudness aimed at, allowed loudness window, allowed peak window)
SFX_LEVELS = {
    "hush":   (0.085, (0.070, 0.100), (0.08, 0.50)),
    "quiet":  (0.125, (0.108, 0.145), (0.15, 0.70)),
    "soft":   (0.180, (0.160, 0.205), (0.20, 0.85)),
    "normal": (0.230, (0.212, 0.250), (0.36, 0.85)),
    "full":   (0.270, (0.255, 0.285), (0.45, 0.85)),
}
SFX_FREQUENT = ("tap", "wrong", "pop", "whoosh", "toggle_on", "toggle_off")   # well below ...
SFX_REWARD = ("found_1", "found_2", "found_3", "found_4", "found_5", "found_6",
              "win", "cheer")                                                # ... these
SFX_HUSHED = ("wrong", "calm")                                  # the quietest of all
MUSIC_RMS_RANGE = (0.055, 0.125)
MUSIC_LOUD_TARGET = 0.082       # sqrt(RMS * A-weighted RMS) aimed at by a music loop
MUSIC_LOUD_RANGE = (0.068, 0.092)   # allowed window of that loudness index
MUSIC_DUR_RANGE = (45.0, 70.0)  # seconds
MUSIC_SIZE_KB = 650.0           # size budget per loop
MUSIC_HF_LIMIT = 0.005          # max share of a loop's energy above 6 kHz
MUSIC_CEIL = 0.80               # soft-limiter ceiling before Vorbis encoding
OGG_QUALITY = 0.3               # Vorbis quality (libsndfile compression_level = 1 - q)
OGG_SERIAL = 0x444F5454         # fixed Ogg stream serial ("DOTT") -> reproducible bytes
OGG_BLOCK = 1 << 16             # frames handed to the Vorbis encoder per write call


def rng(tag: str) -> np.random.Generator:
    """Independent deterministic random stream for a named purpose."""
    return np.random.default_rng([SEED, zlib.crc32(tag.encode("utf-8"))])


# --------------------------------------------------------------------------- #
# Pitch helpers
# --------------------------------------------------------------------------- #
_NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
_PC_NAMES = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "G#", "A", "Bb", "B"]

PENTA = ("C", "D", "E", "G", "A")            # shared by every loop; all the effects use
PENTA_PCS = frozenset(_NOTE[n] for n in PENTA)
C_MAJOR = "C D E F G A B"
G_MAJOR = "G A B C D E F#"
F_MAJOR = "F G A Bb C D E"


def midi(name: str) -> int:
    """'C#5' / 'Bb4' -> MIDI note number (A4 = 69)."""
    i, acc = 1, 0
    while name[i] in "#b":
        acc += 1 if name[i] == "#" else -1
        i += 1
    return 12 * (int(name[i:]) + 1) + _NOTE[name[0]] + acc


def hz(m: float) -> float:
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


def pm(name: str) -> int:
    """Note name -> MIDI number, for the effects: refuses anything outside C D E G A."""
    m = midi(name)
    assert m % 12 in PENTA_PCS, f"{name} is not in the shared pentatonic {' '.join(PENTA)}"
    return m


def pf(name: str) -> float:
    """Note name -> Hz, pentatonic notes only (see pm)."""
    return hz(pm(name))


def scale_pcs(scale: str):
    return {(_NOTE[s[0]] + s.count("#") - s[1:].count("b")) % 12 for s in scale.split()}


_QUAL = {
    "": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10),
    "maj7": (0, 4, 7, 11), "5": (0, 7),
}


def parse_chord(sym: str):
    """'F#m7' / 'Bb' -> (root pitch class, intervals)."""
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


def swept_noise(tag, n, fc, lo, hi, bands=8, width=0.55):
    """Noise whose spectral centre follows the array fc (Hz): a bank of fixed bands
    between lo and hi, cross-faded with Gaussian weights on a log-frequency axis."""
    x = np.zeros(n)
    for i, c in enumerate(np.geomspace(lo, hi, bands)):
        w = np.exp(-0.5 * (np.log2(c / fc) / width) ** 2)
        x += w * band_noise(f"{tag}{i}", n, c / 1.3, c * 1.3, order=2)
    return x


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
         vib_rate=0.0, vib_depth=0.0, vib_delay=0.15, fmax=FMAX, breath=0.0, breath_tag=""):
    """One note.
    partials : [(frequency ratio, amplitude, own decay time-constant or None)]
    a / r    : attack (raised cosine) and release (smooth, reaches exactly 0)
    dec, sus : exponential decay to a sustain level (ADSR style)
    tau      : overall exponential decay (plucked / struck sounds)
    vib_*    : delayed vibrato
    breath   : level of a band of air noise mixed into the note."""
    n_gate = max(int(round(gate * SR)), int(a * SR) + 8)
    n = n_gate + max(int(round(r * SR)), 8)
    t = np.arange(n) / SR
    if vib_depth:
        ramp = np.clip((t - vib_delay) / 0.18, 0.0, 1.0)
        ph = TAU * np.cumsum(f * (1.0 + vib_depth * ramp * np.sin(TAU * vib_rate * t))) / SR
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


def v_musicbox(m, gate):
    """Music-box comb tooth: a clear fundamental, a soft octave and a tiny bright
    'plink' that is gone at once.  Rings freely (gate ignored)."""
    f = hz(m)
    tau = float(np.clip(0.46 * (880.0 / f) ** 0.42, 0.16, 0.75))
    x = tone(f, min(3.0 * tau, 1.6), [(1, 1.0, None), (2, 0.27, tau * 0.45),
                                      (3, 0.06, tau * 0.25), (4.9, 0.05, tau * 0.10)],
             a=0.002, r=0.04, tau=tau)
    return _norm(x, f, ref=1046.5)


def v_glock(m, gate):
    """Glockenspiel bar (partials near 1 : 2.76 : 5.4), rings freely (gate ignored)."""
    f = hz(m)
    tau = float(np.clip(0.80 * (880.0 / f) ** 0.5, 0.28, 1.2))
    x = tone(f, min(3.2 * tau, 2.2), [(1, 1.0, None), (2, 0.08, tau * 0.5),
                                      (2.76, 0.22, tau * 0.32), (5.40, 0.07, tau * 0.13)],
             a=0.002, r=0.05, tau=tau)
    return _norm(x, f, ref=1046.5)


def v_celesta(m, gate):
    """Celesta: rounder and longer than the music box, with a soft chime two octaves
    up; rings freely (gate ignored)."""
    f = hz(m)
    tau = float(np.clip(0.60 * (880.0 / f) ** 0.45, 0.22, 1.0))
    x = tone(f, min(3.0 * tau, 2.0), [(1, 1.0, None), (2, 0.16, tau * 0.4),
                                      (4, 0.09, tau * 0.2), (6.2, 0.025, tau * 0.1)],
             a=0.004, r=0.05, tau=tau)
    return _norm(x, f, ref=1046.5)


def v_kalimba(m, gate):
    """Thumb-piano tine: round fundamental with a quick metallic tick overtone, rings
    freely (gate ignored)."""
    f = hz(m)
    tau = float(np.clip(0.34 * (440.0 / f) ** 0.45, 0.13, 0.55))
    x = tone(f, 3.5 * tau, [(1, 1.0, None), (2, 0.12, tau * 0.5), (3, 0.045, tau * 0.3),
                            (5.8, 0.11, tau * 0.07)],
             a=0.002, r=0.04, tau=tau)
    return _norm(x, f)


def v_marimba(m, gate):
    """Rosewood bar under a soft mallet (partials near 1 : 4 : 10), short and woody;
    rings freely (gate ignored)."""
    f = hz(m)
    tau = float(np.clip(0.22 * (440.0 / f) ** 0.5, 0.075, 0.36))
    x = tone(f, 4.0 * tau, [(1, 1.0, None), (3.93, 0.19, tau * 0.2), (9.6, 0.035, tau * 0.07)],
             a=0.0025, r=0.03, tau=tau)
    return _norm(x, f, ref=261.6)


def v_lyre(m, gate):
    """Small plucked lyre / harp string: harmonics fade faster the higher they are."""
    f = hz(m)
    tau = float(np.clip(0.60 * (220.0 / f) ** 0.4, 0.2, 0.85))
    parts = [(k, 1.0 / k ** 1.35, tau / k ** 0.85) for k in range(1, 9)]
    x = tone(f, max(gate, 0.12), parts, a=0.003, r=0.18, tau=tau, fmax=6500.0)
    return _norm(x, f, ref=261.6)


def v_pizzs(m, gate):
    """Pizzicato strings: short round pluck, rings freely (gate ignored)."""
    f = hz(m)
    tau = float(np.clip(0.16 * (330.0 / f) ** 0.4, 0.08, 0.25))
    parts = [(k, 1.0 / k ** 1.45, tau / k ** 0.8) for k in range(1, 8)]
    x = tone(f, 3.0 * tau, parts, a=0.004, r=0.05, tau=tau, fmax=6000.0)
    return _norm(x, f, ref=261.6)


def v_ocarina(m, gate):
    """Clay ocarina: an almost pure tone that speaks gently, with a trace of breath."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.14, None), (3, 0.05, None), (4, 0.015, 0.4)],
             a=0.030, r=0.10, dec=0.2, sus=0.8, vib_rate=5.0, vib_depth=0.0035,
             vib_delay=0.22, fmax=6000.0, breath=0.012, breath_tag=f"oca{int(m)}")
    return _norm(x, f)


def v_pad(m, gate):
    """Warm slow pad: two slightly detuned mellow oscillators."""
    f = hz(m)
    parts = [(1, 1.0, None), (2, 0.30, None), (3, 0.12, None), (4, 0.05, None)]
    x = (tone(f * 2.0 ** (5.0 / 1200.0), gate, parts, a=0.16, r=0.4)
         + tone(f * 2.0 ** (-5.0 / 1200.0), gate, parts, a=0.16, r=0.4))
    return _norm(x, f, ref=261.6)


def v_glasspad(m, gate):
    """Very slow, glassy pad that swells in and out (waltz, lullaby)."""
    f = hz(m)
    parts = [(1, 1.0, None), (2, 0.22, None), (3, 0.07, None), (4, 0.025, None)]
    x = (tone(f * 2.0 ** (4.0 / 1200.0), gate, parts, a=0.8, r=1.4)
         + tone(f * 2.0 ** (-4.0 / 1200.0), gate, parts, a=0.8, r=1.4))
    return _norm(x, f, ref=261.6)


def v_pluckbass(m, gate):
    """Soft plucked bass (pizzicato double bass seen from far away): a little 2nd and
    3rd harmonic so that it survives small speakers."""
    f = hz(m)
    x = tone(f, max(gate, 0.2), [(1, 1.0, None), (2, 0.42, 0.22), (3, 0.16, 0.11), (4, 0.05, 0.06)],
             a=0.005, r=0.12, tau=0.36)
    return x / peak(x)


def v_softbass(m, gate):
    """Long, gently swelling bass note for the slow loops."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.5, 1.2), (3, 0.24, 0.7), (4, 0.07, 0.4)],
             a=0.035, r=0.35, dec=0.5, sus=0.55)
    return x / peak(x)


_NOTE_CACHE: dict = {}


def vnote(voice, m, gate):
    key = (voice.__name__, int(m), int(round(gate * SR)))
    if key not in _NOTE_CACHE:
        _NOTE_CACHE[key] = voice(m, gate)
    return _NOTE_CACHE[key]


# --------------------------------------------------------------------------- #
# The only two "percussion" sounds in the game's music, both tiny
# --------------------------------------------------------------------------- #
def _n(x):
    return x / peak(x)


def p_shaker(i=0):
    """A pinch of seeds: a rounded puff of high noise."""
    n = int(0.12 * SR)
    t = np.arange(n) / SR
    env = np.minimum(1.0, t / 0.014) * np.exp(-np.maximum(t - 0.014, 0.0) / 0.028)
    x = band_noise(f"shaker{i}", n, 2600.0, 6500.0) * env
    return _n(fade(x, 0.003, 0.03))


def p_tick():
    """Soft wooden 'tik', like two pencils."""
    n = int(0.08 * SR)
    t = np.arange(n) / SR
    x = np.sin(TAU * 920.0 * t) * np.exp(-t / 0.011) + 0.45 * np.sin(TAU * 1510.0 * t) * np.exp(-t / 0.006)
    x += 0.10 * band_noise("tick", n, 1500.0, 4500.0) * np.exp(-t / 0.003)
    return _n(fade(x, 0.0015, 0.02))


# --------------------------------------------------------------------------- #
# Looping song container.  Every write wraps around the loop length, so note
# tails, echoes and reverb that run past the end are folded back onto the start.
# --------------------------------------------------------------------------- #
# name -> (samples per 16th step, steps per bar, bars)
MUSIC_SPECS = {
    "title":   (5200, 16, 24),
    "level_a": (4450, 16, 24),
    "level_b": (4600, 12, 32),
    "level_c": (7200, 16, 16),
}
# name -> (key / metre, scale, instrumentation)
MUSIC_INFO = {
    "title":   ("C major, 4/4", C_MAJOR, "music box, glockenspiel, lyre, celesta, pad, plucked bass"),
    "level_a": ("G major, 4/4", G_MAJOR, "marimba, pizzicato, music box, kalimba, plucked bass, shaker"),
    "level_b": ("F major, 3/4", F_MAJOR, "music box, kalimba, lyre, celesta, glass pad, plucked bass"),
    "level_c": ("C major, 4/4", C_MAJOR, "celesta, glockenspiel, lyre, glass pad, soft bass"),
}
for _name, (_, _scale, _) in MUSIC_INFO.items():
    assert PENTA_PCS <= scale_pcs(_scale), f"{_name}: scale does not contain the shared pentatonic"


def loop_samples(name):
    step, spb, bars = MUSIC_SPECS[name]
    return step * spb * bars


def tempo_bpm(name):
    """Quarter notes per minute (a quarter is four 16th steps in every loop)."""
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
        """pattern: chord-tone index (or None = rest) per slot of `every` steps.  It may
        span one bar or several whole bars; it is cycled over the loop."""
        slots = self.spb * self.bars // every
        assert slots % len(pattern) == 0, f"{self.name}/{stem}: arp pattern does not fit the loop"
        r = rng(f"{self.name}:{stem}:arp")
        for i, t in enumerate(range(0, self.spb * self.bars, every)):
            if not self._in(t, bars):
                continue
            idx = pattern[i % len(pattern)]
            if idx is None:
                continue
            k = (t % self.spb) // every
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
              bars=None, skip=0, accents=None):
        """Small chords at the given offsets of every bar (accents: one gain per offset)."""
        for bar in range(self.bars):
            for j, off in enumerate(offsets):
                t = bar * self.spb + off
                if not self._in(t, bars):
                    continue
                _, _, root, iv, _ = chord_at(segs, t)
                g = gain * (accents[j] if accents else 1.0)
                for i, m in enumerate(chord_tones(root, iv, lo)[skip:skip + nv]):
                    self.note(stem, voice, t, ln, m, g, pans[i % len(pans)])

    def ticks(self, stem, samples, patterns, gain, pan=0.0):
        """patterns: one string per bar (cycled). x = hit, o = soft, . = rest."""
        if isinstance(patterns, str):
            patterns = [patterns]
        if not isinstance(samples, (list, tuple)):
            samples = [samples]
        lv = {"x": 1.0, "o": 0.55}
        r = rng(f"{self.name}:{stem}:{pan}:{gain}")
        k = 0
        for bar in range(self.bars):
            pat = patterns[bar % len(patterns)]
            assert len(pat) == self.spb, f"{self.name}/{stem}: tick bar {bar + 1} len {len(pat)}"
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

    def check_melody(self, events, segs, beat=4):
        """Composition lint: out-of-scale notes and strong-beat non-chord tones."""
        pcs = scale_pcs(MUSIC_INFO[self.name][1])
        for t, ln, m in events:
            bar, pos = t // self.spb + 1, t % self.spb
            _, _, root, iv, sym = chord_at(segs, t)
            if m % 12 not in pcs:
                self.lint.append(f"bar {bar} step {pos}: {_PC_NAMES[m % 12]} not in scale")
            elif pos % beat == 0 and ln >= 3 and (m - root) % 12 not in iv:
                self.lint.append(f"bar {bar} step {pos}: {_PC_NAMES[m % 12]} (len {ln}) "
                                 f"is a non-chord tone over {sym}")
        for _, _, root, iv, sym in segs:
            if any((root + i) % 12 not in pcs for i in iv):
                self.lint.append(f"chord {sym} leaves the scale")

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
            # loudness over the form: one figure per 4 bars (dB relative to the whole loop)
            seg = self.step * self.spb * 4
            print("      level per 4 bars: "
                  + " ".join(f"{db(rms(out[k:k + seg]) / rms(out)):+5.1f}" for k in range(0, self.n, seg))
                  + " dB")
            for msg in self.lint:
                print(f"      lint: {msg}")
        return out


# --------------------------------------------------------------------------- #
# Music: four original loops
# --------------------------------------------------------------------------- #
# The Dotty motif (bars 1-2 of the title theme): two short repeated notes - the
# ladybug's dots - a breath, a little climb and a settle.
#     C C . E G A | G. E D        (1 1 . 3 5 6 | 5. 3 2)
# Bars 3-4 answer it one step higher and land on the upper tonic.
TITLE_A = ["C5:2 C5:2 r:2 E5:2 G5:4 A5:4",
           "G5:6 E5:2 D5:8",
           "D5:2 D5:2 r:2 F5:2 A5:4 B5:4",
           "C6:6 A5:2 G5:8",
           "C5:2 C5:2 r:2 E5:2 G5:4 A5:4",
           "A5:6 C6:2 A5:4 F5:4",
           "G5:4 E5:4 D5:4 B4:4",
           "C5:12 r:4"]
TITLE_A2 = TITLE_A[:4] + ["E6:2 E6:2 r:2 C6:2 A5:4 C6:4",      # the dots turned upside down
                          "D6:6 C6:2 A5:8",
                          "G5:4 B5:4 D6:4 B5:4",
                          "C6:12 r:4"]
TITLE_B = ["A5:4 E5:2 A5:2 C6:8",
           "C6:4 A5:2 F5:2 A5:8",
           "G5:4 E5:2 G5:2 C6:8",
           "B5:4 G5:2 A5:2 B5:4 D6:4",
           "E6:6 D6:2 C6:4 A5:4",
           "C6:6 A5:2 F5:8",
           "D5:2 F5:2 A5:4 G5:2 B5:2 D6:4",
           "D6:4 B5:4 G5:4 r:4"]
TITLE_PA = ["C:12 F:4", "G", "Dm:12 G:4", "C", "C:12 F:4", "F", "C:8 G:8", "C"]
TITLE_PA2 = ["C:12 F:4", "G", "Dm:12 G:4", "C", "Am", "Dm7", "G", "C"]
TITLE_PB = ["Am", "F", "C", "G", "Am", "F", "Dm7:8 G:8", "G"]


def song_title(verbose=False):
    """Title and level map - C major, unhurried and welcoming: a music box states the
    Dotty theme over a lyre figure with gaps in it and a soft plucked bass; the second
    time a glockenspiel rings the long notes an octave up; in the middle section the
    glockenspiel leads, the music box drops an octave underneath, and the section
    ends on the dominant so that the loop falls back into the theme."""
    S = Song("title")
    segs = parse_prog(TITLE_PA + TITLE_PA2 + TITLE_PB, S.spb)
    ev = parse_bars(TITLE_A + TITLE_A2 + TITLE_B, S.spb)
    S.check_melody(ev, segs)
    tri = triads(segs)

    S.stem("box", send=0.55)
    S.stem("glock", send=0.6)
    S.stem("lyre", send=0.4)
    S.stem("twinkle", send=0.7)
    S.stem("pad", send=0.5)
    S.stem("bass", send=0.1)

    S.melody("box", v_musicbox, ev, gain=0.30, pan=-0.05, bars=(0, 16))
    S.melody("box", v_musicbox, ev, gain=0.15, pan=-0.05, bars=(16, 24), transpose=-12)
    S.echo("box", 3, level=0.10, taps=2)
    S.melody("glock", v_glock, ev, gain=0.050, pan=0.25, transpose=12, bars=(8, 16), minlen=4)
    S.melody("glock", v_glock, ev, gain=0.15, pan=0.15, bars=(16, 24))
    S.arp("lyre", v_lyre, tri, lo=midi("C3"), pattern=[0, None, 2, 3, None, 2, 4, None], every=2,
          ln=3, gain=0.26, pan=0.2, pan_alt=0.12, bars=(0, 16), accents=[1.0, 0.75, 0.85, 0.75])
    S.arp("lyre", v_lyre, tri, lo=midi("C3"), pattern=[0, 2, 3, 2, 4, 2, 3, None], every=2,
          ln=3, gain=0.23, pan=0.2, pan_alt=0.12, bars=(16, 24), accents=[1.0, 0.75, 0.85, 0.75])
    S.arp("twinkle", v_celesta, tri, lo=midi("C6"),
          pattern=[None, None, None, None, None, 2, None, None,
                   None, None, None, None, 1, None, None, 3],
          every=2, ln=2, gain=0.065, pan=0.3, pan_alt=0.25, bars=(8, 24))
    S.echo("twinkle", 3, level=0.35, taps=3)
    S.pad("pad", v_pad, rootless(segs), lo=midi("E3"), gain=0.065, bars=(8, 24))
    S.bass("bass", v_pluckbass, segs, lo=midi("C2"), gain=0.30,
           pattern=[(0, 8, "R"), (10, 2, "R"), (12, 4, "5")], art=1.0)
    return S.render(wet=0.22, rt60=1.5, target=0.086, verbose=verbose)


def song_level_a(verbose=False):
    """Sunny outdoor levels - G major, light and bouncy: a marimba tune built from one
    skipping 'long-short-long' hop that leaves half of most bars empty, over pizzicato
    'boom-chick' and a plucked bass.  In the middle section a music box plays the
    Dotty motif in G and the marimba answers in the gaps."""
    S = Song("level_a")
    pa = ["G", "Em7", "C", "D", "G", "Em7", "C:8 D7:8", "G"]
    pa2 = ["G", "Em7", "C", "D", "C", "G", "Am7:8 D7:8", "G"]
    pb = ["G:12 C:4", "D", "Am:12 D:4", "G", "C", "G", "Am7", "D"]
    segs = parse_prog(pa + pa2 + pb, S.spb)
    A = ["D6:3 B5:1 G5:4 r:4 G5:2 A5:2",
         "B5:3 A5:1 G5:2 E5:2 r:8",
         "E5:3 G5:1 C6:4 r:4 C6:2 B5:2",
         "A5:3 B5:1 A5:2 F#5:2 D5:4 r:4",
         "D6:3 B5:1 G5:4 r:4 B5:2 D6:2",
         "E6:3 D6:1 B5:2 G5:2 r:8",
         "C6:2 E6:2 C6:2 G5:2 A5:2 C6:2 A5:2 F#5:2",
         "G5:4 r:12"]
    A2 = A[:4] + ["E6:3 C6:1 G5:4 r:4 G5:2 C6:2",
                  "B5:3 G5:1 D5:4 r:8",
                  "A5:2 C6:2 E6:2 C6:2 D6:2 C6:2 A5:2 F#5:2",
                  "G5:4 r:12"]
    B = ["G5:2 G5:2 r:2 B5:2 D6:4 E6:4",            # the Dotty motif in G
         "D6:6 B5:2 A5:8",
         "A5:2 A5:2 r:2 C6:2 E6:4 F#6:4",
         "G6:6 E6:2 D6:8",
         "E6:4 C6:4 G5:4 r:4",
         "D6:4 B5:4 G5:4 r:4",
         "C6:4 A5:4 E5:4 A5:4",
         "F#5:4 A5:4 D6:4 r:4"]
    rest = ["r:16"]
    ev_mar = parse_bars(A + A2 + rest * 8, S.spb)
    ev_box = parse_bars(rest * 16 + B, S.spb)
    # the marimba answers the music box in the gaps of the middle section
    ev_answer = parse_bars(rest * 20 + ["r:12 G5:2 C6:2", "r:12 B5:2 D6:2", "r:16", "r:12 D5:2 F#5:2"],
                           S.spb)
    for ev in (ev_mar, ev_box, ev_answer):
        S.check_melody(ev, segs)
    tri = triads(segs)

    S.stem("mar", send=0.35)
    S.stem("box", send=0.55)
    S.stem("pizz", send=0.3)
    S.stem("kal", send=0.4)
    S.stem("pad", send=0.5)
    S.stem("bass", send=0.05)
    S.stem("perc", send=0.2)

    S.melody("mar", v_marimba, ev_mar, gain=0.46, pan=-0.1)
    S.melody("mar", v_marimba, ev_answer, gain=0.34, pan=-0.25)
    S.melody("pizz", v_pizzs, ev_mar, gain=0.11, pan=0.2, transpose=-12, bars=(8, 16))
    S.melody("box", v_musicbox, ev_box, gain=0.20, pan=0.1)
    S.melody("box", v_glock, ev_box, gain=0.045, pan=0.3, minlen=4)
    S.echo("box", 3, level=0.12, taps=2)
    S.stabs("pizz", v_pizzs, tri, lo=midi("B3"), offsets=[4, 12], ln=2, gain=0.21, nv=2,
            pans=(-0.25, 0.25), accents=[1.0, 0.85])
    S.arp("kal", v_kalimba, tri, lo=midi("G4"), pattern=[None, None, None, 1, None, None, None, 2],
          every=2, ln=2, gain=0.15, pan=0.3, pan_alt=0.1, bars=(8, 24))
    S.pad("pad", v_pad, tri, lo=midi("G3"), gain=0.04, bars=(16, 24))
    S.bass("bass", v_pluckbass, segs, lo=midi("E2"), gain=0.27, pattern=[(0, 4, "R"), (8, 4, "5")],
           art=1.0, bars=(0, 16))
    S.bass("bass", v_pluckbass, segs, lo=midi("E2"), gain=0.27,
           pattern=[(0, 4, "R"), (8, 4, "5"), (14, 2, "R")], art=1.0, bars=(16, 23))
    # the last bar leaves out the pick-up, so the loop point sits in a quiet spot
    S.bass("bass", v_pluckbass, segs, lo=midi("E2"), gain=0.27, pattern=[(0, 4, "R"), (8, 4, "5")],
           art=1.0, bars=(23, 24))
    S.ticks("perc", [p_shaker(0), p_shaker(1), p_shaker(2)],
            ["................"] * 8 + ["..o...o...o...o."] * 16, gain=0.055, pan=0.35)
    S.ticks("perc", p_tick(), ["................"] * 16 + ["..........o.....", "......o...o....."] * 4,
            gain=0.05, pan=-0.3)
    return S.render(wet=0.16, rt60=1.0, verbose=verbose)


def song_level_b(verbose=False):
    """Cosy indoor levels - F major, a gentle 3/4: a music-box waltz in plain quarter
    notes over 'oom-pah-pah' (plucked bass, two lyre notes).  A kalimba takes the middle
    section, which is the Dotty motif in waltz time; the last eight bars bring the
    first tune back from the top of its range with the kalimba an octave below."""
    S = Song("level_b")
    pa = ["F", "Am", "Dm", "C", "Bb", "F", "Dm7", "C"]
    pa2 = ["F", "Am", "Dm", "C", "Bb", "F", "C7", "F"]
    pb = ["F", "C", "Gm7", "F", "Dm", "Bb", "Gm7", "C"]
    pa3 = ["F", "Am", "Dm", "C", "Bb", "F", "Dm7", "C"]
    segs = parse_prog(pa + pa2 + pb + pa3, S.spb)
    A = ["A5:4 C6:4 F6:4",
         "E6:8 C6:4",
         "D6:4 F6:4 D6:4",
         "C6:8 r:4",
         "D6:4 Bb5:4 D6:4",
         "C6:8 A5:4",
         "A5:4 F5:4 A5:4",
         "G5:8 r:4"]
    A2 = A[:3] + ["E6:8 C6:4",
                  "D6:4 F6:4 D6:4",
                  "C6:4 A5:4 F5:4",
                  "G5:4 A5:4 E5:4",
                  "F5:8 r:4"]
    B = ["F5:2 F5:2 r:2 A5:2 C6:2 D6:2",            # the Dotty motif in F, in three
         "C6:6 A5:2 G5:4",
         "G5:2 G5:2 r:2 Bb5:2 D6:2 E6:2",
         "F6:6 D6:2 C6:4",
         "D6:4 A5:4 F5:4",
         "D6:4 Bb5:4 F5:4",
         "G5:4 Bb5:4 D6:4",
         "C6:8 r:4"]
    A3 = ["F6:8 C6:4",
          "E6:4 C6:4 A5:4",
          "D6:8 A5:4",
          "C6:4 G5:4 E5:4",
          "D6:4 Bb5:4 D6:4",
          "C6:8 A5:4",
          "A5:4 G5:4 F5:4",
          "G5:8 r:4"]
    ev = parse_bars(A + A2 + B + A3, S.spb)
    S.check_melody(ev, segs, beat=12)
    tri = triads(segs)

    S.stem("box", send=0.55)
    S.stem("kal", send=0.45)
    S.stem("pah", send=0.4)
    S.stem("twinkle", send=0.75)
    S.stem("pad", send=0.55)
    S.stem("bass", send=0.1)

    S.melody("box", v_musicbox, ev, gain=0.28, pan=-0.05, bars=(0, 16), beat=12)
    S.melody("box", v_musicbox, ev, gain=0.23, pan=-0.05, bars=(24, 32), beat=12)
    S.echo("box", 2, level=0.10, taps=2)
    S.melody("kal", v_kalimba, ev, gain=0.33, pan=0.1, bars=(16, 24), beat=12)
    S.melody("kal", v_kalimba, ev, gain=0.13, pan=0.2, bars=(24, 32), beat=12, transpose=-12)
    S.echo("kal", 2, level=0.12, taps=2)
    S.stabs("pah", v_lyre, tri, lo=midi("A3"), offsets=[4, 8], ln=3, gain=0.115, nv=2,
            pans=(-0.3, 0.3), accents=[1.0, 0.8])
    S.arp("twinkle", v_celesta, tri, lo=midi("C6"),
          pattern=[None, None, None, None, None, 2, None, None, None, None, None, None,
                   None, None, None, None, 1, None, None, None, None, None, None, None],
          every=2, ln=2, gain=0.07, pan=0.3, pan_alt=0.3, bars=(8, 32))
    S.echo("twinkle", 2, level=0.35, taps=3)
    S.pad("pad", v_glasspad, rootless(segs), lo=midi("F3"), gain=0.075, bars=(8, 32))
    S.bass("bass", v_pluckbass, segs, lo=midi("D2"), gain=0.30, pattern=[(0, 8, "R")], art=1.0)
    return S.render(wet=0.22, rt60=1.5, verbose=verbose)


def song_level_c(verbose=False):
    """Dreamy levels - C major, slow: a celesta lullaby in one rocking rhythm (long,
    short, long) with long echoes, a glassy pad, a slow lyre figure and a few glock
    'stars'.  Its last two bars are the Dotty motif, which at this tempo sounds like
    the ladybug yawning; it rests on the dominant and the loop begins again."""
    S = Song("level_c")
    segs = parse_prog(["Cmaj7", "Am7", "Fmaj7", "G", "Cmaj7", "Em7", "Fmaj7", "G",
                       "Am7", "Fmaj7", "Cmaj7", "G", "Fmaj7", "Dm7:8 G:8", "C:12 F:4", "G"], S.spb)
    mel = ["E5:6 G5:2 B5:8",
           "C6:6 A5:2 E5:8",
           "F5:6 A5:2 C6:8",
           "D6:6 B5:2 G5:4 r:4",
           "E5:6 G5:2 B5:8",
           "D6:6 B5:2 G5:8",
           "A5:6 C6:2 E6:8",
           "D6:12 r:4",
           "E6:8 C6:4 A5:4",
           "C6:6 A5:2 F5:8",
           "E6:8 C6:4 G5:4",
           "B5:6 G5:2 D5:8",
           "A5:6 G5:2 F5:4 A5:4",
           "F5:4 A5:4 G5:4 B5:4",
           "C5:2 C5:2 r:2 E5:2 G5:4 A5:4",           # the Dotty motif
           "G5:6 E5:2 D5:8"]
    ev = parse_bars(mel, S.spb)
    S.check_melody(ev, segs)
    tri = triads(segs)

    S.stem("cel", send=0.65)
    S.stem("star", send=0.85)
    S.stem("lyre", send=0.5)
    S.stem("pad", send=0.6)
    S.stem("bass", send=0.1)

    S.melody("cel", v_celesta, ev, gain=0.26, pan=-0.05)
    S.echo("cel", 3, level=0.2, taps=3)
    S.melody("star", v_glock, ev, gain=0.045, pan=0.3, transpose=12, bars=(8, 14), minlen=8)
    S.arp("star", v_glock, tri, lo=midi("G5"),
          pattern=[None, None, None, None, None, None, None, None,
                   None, None, None, 2, None, None, None, None,
                   None, None, None, None, None, None, None, None,
                   None, None, None, None, None, 3, None, 1],
          every=2, ln=2, gain=0.06, pan=0.0, pan_alt=0.5)
    S.echo("star", 3, level=0.4, taps=3)
    S.arp("lyre", v_lyre, tri, lo=midi("C3"), pattern=[0, 2, 4, 2], every=4, ln=6, gain=0.20,
          pan=0.2, pan_alt=0.1, accents=[1.0, 0.8, 0.85, 0.75])
    S.pad("pad", v_glasspad, rootless(segs), lo=midi("E3"), gain=0.11)
    S.bass("bass", v_softbass, segs, lo=midi("C2"), pattern=[(0, 14, "R")], gain=0.18, art=0.95)
    return S.render(wet=0.30, rt60=2.2, verbose=verbose)


SONGS = {"title": song_title, "level_a": song_level_a, "level_b": song_level_b, "level_c": song_level_c}
assert set(SONGS) == set(MUSIC_SPECS) == set(MUSIC_INFO)


# --------------------------------------------------------------------------- #
# Sound effects.  Pitched material uses only C D E G A (see the design notes):
# every pitch below goes through pm() / pf(), which refuse any other note.
# --------------------------------------------------------------------------- #
# The pentatonic ladder the found_N staircase climbs, and the shape of one find:
# ladder step i, i+2 and i+5 (the octave of step i).
FOUND_LADDER = ["C5", "D5", "E5", "G5", "A5", "C6", "D6", "E6", "G6", "A6", "C7"]
FOUND_SHAPE = (0, 2, 5)
FOUND_TIMES = (0.0, 0.105, 0.21)

# name -> (shortest, longest allowed duration in seconds, level class)
SFX_SPEC = {
    # UI
    "tap": (0.07, 0.13, "quiet"), "page": (0.28, 0.42, "soft"), "locked": (0.25, 0.36, "soft"),
    "toggle_on": (0.10, 0.20, "quiet"), "toggle_off": (0.10, 0.20, "quiet"),
    # play
    "found_1": (0.70, 0.90, "normal"), "found_2": (0.70, 0.90, "normal"),
    "found_3": (0.70, 0.90, "normal"), "found_4": (0.70, 0.90, "normal"),
    "found_5": (0.70, 0.90, "normal"), "found_6": (0.70, 0.90, "normal"),
    "wrong": (0.20, 0.30, "hush"), "calm": (0.42, 0.58, "hush"),
    "hint": (0.85, 1.15, "soft"), "star": (0.28, 0.42, "soft"), "whoosh": (0.32, 0.48, "quiet"),
    "pop": (0.11, 0.19, "quiet"), "boing": (0.28, 0.42, "soft"),
    # rewards and Dotty
    "win": (2.8, 3.5, "full"), "cheer": (4.5, 5.6, "full"), "unlock": (0.68, 0.92, "normal"),
    "hello": (0.32, 0.48, "soft"),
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


def bloop(f0, ratio, dur):
    """Tiny bubble: a sine gliding from f0 to f0 * ratio under a rounded envelope."""
    m = max(int(round(dur * SR)), 16)
    u = np.arange(m) / m
    return np.sin(chirp_phase(f0 * ratio ** u)) * np.sin(np.pi * u ** 0.6) ** 1.5


def shimmer(x, rate, depth):
    """Gentle tremolo."""
    return x * (1.0 + depth * np.sin(TAU * rate * np.arange(len(x)) / SR))


class Clip:
    """Plain (non-looping) mono mix buffer addressed in seconds."""

    def __init__(self, dur):
        self.buf = np.zeros(int(round(dur * SR)))

    def put(self, t, sig, gain=1.0):
        s = int(round(t * SR))
        e = min(len(self.buf), s + len(sig))
        if e > s:
            self.buf[s:e] += gain * sig[:e - s]

    def play(self, step, voice, events, gain, art=0.92, transpose=0):
        """events: [(start step, length in steps, pentatonic note name)]."""
        for t, ln, nm in events:
            self.put(t * step, voice(pm(nm) + transpose, ln * step * art), gain)

    def reverb(self, tag, wet, rt60):
        ir = reverb_ir(tag, rt60=rt60)[:, 0]
        n = len(self.buf) + len(ir)
        y = np.fft.irfft(np.fft.rfft(self.buf, n) * np.fft.rfft(ir, n), n)[:len(self.buf)]
        return self.buf + wet * y


def finish_sfx(x, dur, level, fin=0.003, fout=0.02, ceil=None, limit=False):
    """Trim to length, remove DC and whatever noise skirt reaches past FMAX, fade both
    ends to exactly zero, then normalise to the loudness of the given level class
    while keeping the peak inside that class's peak window.
    ceil  : lower peak cap for clicks and thuds whose loudness would otherwise be
            chased with sheer peak.
    limit : for a dense ensemble, round off the few highest peaks (by at most 2 dB)
            instead of turning the whole sound down."""
    target, _, (plo, phi) = SFX_LEVELS[level]
    n = int(round(dur * SR))
    y = np.zeros(n)
    y[:min(n, len(x))] = x[:n]
    y = padded_filter(padded_filter(y, lo=40.0, order=2), hi=FMAX - 500.0, order=5)   # no DC, no hiss
    y = fade(y, fin, fout)
    g = target / st_loudness(y)
    cap = (ceil or phi) - 0.01
    if limit and peak(y) * g > cap:
        g_max = 1.26 * cap / peak(y)
        for _ in range(6):
            g = min(g * target / st_loudness(soft_limit(y * g, knee=0.7 * cap, ceil=cap)), g_max)
        return soft_limit(y * g, knee=0.7 * cap, ceil=cap)
    pk = float(np.clip(peak(y) * g, plo + 0.02, cap))
    return y * (pk / peak(y))


# -- UI ----------------------------------------------------------------------
def _pluck(name, dur, tau, wood=0.3):
    """Tiny wooden pluck on one note: fundamental, a warm octave below, a marimba-like
    overtone that is gone in a few milliseconds."""
    n, t, _ = _tu(dur)
    f = pf(name)
    x = (np.sin(TAU * f * t) * np.exp(-t / tau)
         + 0.45 * np.sin(TAU * 0.5 * f * t) * np.exp(-t / (tau * 1.2))
         + wood * np.sin(TAU * 3.93 * f * t) * np.exp(-t / (tau * 0.25)))
    return fade(x, 0.0012, min(0.02, dur * 0.3))


def sfx_tap():
    """Button: one soft wooden 'tok' on G5 with the faintest contact click."""
    dur = 0.10
    n, t, u = _tu(dur)
    x = _pluck("G5", dur, 0.018)
    x += 0.22 * band_noise("tap", n, 1200.0, 4500.0) * np.exp(-t / 0.0025)
    return finish_sfx(x, dur, "quiet", fin=0.0015, fout=0.03)


def sfx_page():
    """Screen change: a picture-book page turning - one soft rising swish and a
    lighter flick as the page lands."""
    dur = 0.35
    c = Clip(dur)
    m, tm, um = _tu(0.26)
    fc = 480.0 * (2500.0 / 480.0) ** (um ** 1.2)
    c.put(0.0, swept_noise("page:a", m, fc, 400.0, 3200.0)
          * um ** 1.3 * np.clip((1.0 - um) / 0.35, 0.0, 1.0) ** 1.5)
    k, tk, uk = _tu(0.15)
    fc = 2600.0 * (900.0 / 2600.0) ** uk
    c.put(0.19, swept_noise("page:b", k, fc, 600.0, 3400.0, bands=6) * np.sin(np.pi * uk ** 0.5) ** 2, 0.45)
    return finish_sfx(c.buf, dur, "soft", fin=0.03, fout=0.06)


def _donk(tag, name, dur, tau):
    """Muted low wooden note: the mallet stays on the bar."""
    n, t, _ = _tu(dur)
    f = pf(name)
    x = (np.sin(TAU * f * t) + 0.5 * np.sin(TAU * 2.0 * f * t) * np.exp(-t / (tau * 0.6))
         + 0.15 * np.sin(TAU * 3.93 * f * t) * np.exp(-t / (tau * 0.2))) * np.exp(-t / tau)
    x += 0.25 * band_noise(tag, n, 200.0, 900.0, order=2) * np.exp(-t / 0.006)
    return fade(x, 0.004, 0.03)


def sfx_locked():
    """Not open yet: 'donk-donk', the same muted wooden G4 twice, the second a little
    softer - like knocking politely on a door, not a buzzer."""
    dur = 0.3
    c = Clip(dur)
    c.put(0.0, _donk("locked1", "G4", 0.12, 0.042), 1.0)
    c.put(0.135, _donk("locked2", "G4", 0.16, 0.05), 0.78)
    return finish_sfx(c.buf, dur, "soft", fin=0.003, fout=0.04)


def _toggle(first, second):
    dur = 0.15
    c = Clip(dur)
    c.put(0.0, _pluck(first, 0.07, 0.016, wood=0.2), 0.8)
    c.put(0.055, _pluck(second, 0.095, 0.024, wood=0.2), 1.0)
    return finish_sfx(c.buf, dur, "quiet", fin=0.0015, fout=0.03)


def sfx_toggle_on():
    """Switch on: two tiny plucks going up a fourth, G5 -> C6."""
    return _toggle("G5", "C6")


def sfx_toggle_off():
    """Switch off: the same two plucks coming down, C6 -> G5."""
    return _toggle("C6", "G5")


# -- play --------------------------------------------------------------------
def found_notes(k):
    """Note names of the k-th find (k = 1..6)."""
    return [FOUND_LADDER[k - 1 + s] for s in FOUND_SHAPE]


def _found(k):
    """A difference was found: 'ding-ding-ding!' - three marimba notes with a
    glockenspiel on top, climbing to the octave; the last one rings and shimmers.
    Each file sits one pentatonic step above the one before."""
    dur = 0.82
    c = Clip(dur + 0.4)
    names = found_notes(k)
    for i, (nm, t0) in enumerate(zip(names, FOUND_TIMES)):
        m = pm(nm)
        last = i == len(names) - 1
        c.put(t0, v_marimba(m, 0), 0.85 if last else 0.7)
        bell = v_glock(m, 0)
        c.put(t0, shimmer(bell, 13.0, 0.22) if last else bell, 0.62 if last else 0.30)
    return finish_sfx(c.reverb("found", wet=0.10, rt60=0.6), dur, "normal", fin=0.002, fout=0.25)


def sfx_wrong():
    """Not there: one very soft, low, round 'boop' that leans down from C4 to A3 with
    a little wobble - a shrug, not a scolding."""
    dur = 0.25
    n, t, u = _tu(dur)
    f = pf("C4") * (pf("A3") / pf("C4")) ** (u ** 0.7) * (1.0 + 0.022 * np.sin(TAU * 15.0 * t))
    x = harm(chirp_phase(f), [1.0, 0.42, 0.10]) * np.sin(np.pi * u ** 0.45) ** 1.5
    return finish_sfx(padded_filter(x, hi=1600.0, order=3), dur, "hush", fin=0.012, fout=0.08)


def _hum(name, dur, vib=0.006):
    """One closed-mouth 'mm': a few low harmonics, a slow soft swell and a slight waver."""
    n, t, u = _tu(dur)
    ph = chirp_phase(pf(name) * (1.0 + vib * np.sin(TAU * 5.5 * t)) * 2.0 ** (-0.25 * u / 12.0))
    return harm(ph, [1.0, 0.45, 0.20, 0.06]) * np.sin(np.pi * u ** 0.6) ** 1.3


def sfx_calm():
    """Slow down, little one: a gentle hummed 'mm-mm' falling a third, E4 -> C4."""
    dur = 0.5
    c = Clip(dur)
    c.put(0.0, _hum("E4", 0.22), 1.0)
    c.put(0.235, _hum("C4", 0.265), 0.92)
    return finish_sfx(padded_filter(c.buf, hi=1500.0, order=3), dur, "hush", fin=0.02, fout=0.1)


def sfx_hint():
    """Look over here: a twinkle of seven little bell notes wandering upward through
    the pentatonic, each softer attack blurring into the next."""
    dur = 1.0
    seq = (("E6", 0.00, 0.60), ("G6", 0.10, 0.65), ("C7", 0.20, 0.60), ("A6", 0.31, 0.60),
           ("D7", 0.42, 0.55), ("G6", 0.53, 0.50), ("E7", 0.64, 0.50))
    c = Clip(dur + 0.3)
    for i, (nm, t0, g) in enumerate(seq):
        d = ding(pf(nm), 0.34, 0.085 + 0.006 * i, bright=0.14, a=0.004)
        c.put(t0, shimmer(d, 17.0, 0.2) if i == len(seq) - 1 else d, g)
    return finish_sfx(c.reverb("hint", wet=0.16, rt60=0.8), dur, "soft", fin=0.003, fout=0.3)


def sfx_star():
    """A star lands in the progress row: one bright small glockenspiel 'ting' on G6
    with a glint an octave above."""
    dur = 0.35
    c = Clip(dur)
    c.put(0.0, v_glock(pm("G6"), 0), 1.0)
    c.put(0.0, ding(pf("G7"), 0.16, 0.04, bright=0.0), 0.16)
    c.put(0.0, ding(pf("G5"), 0.22, 0.07, bright=0.1), 0.18)
    return finish_sfx(c.buf, dur, "soft", fin=0.0015, fout=0.14)


def sfx_whoosh():
    """A star flies to the progress row: a soft breath of air that rises as it goes,
    with a faint flutter in it."""
    dur = 0.4
    n, t, u = _tu(dur)
    fc = 620.0 * (3300.0 / 620.0) ** (u ** 0.8)
    x = swept_noise("whoosh", n, fc, 500.0, 3800.0) * np.sin(np.pi * u ** 0.75) ** 1.8
    x *= 1.0 + 0.18 * np.sin(TAU * (19.0 + 14.0 * u) * t)
    return finish_sfx(x, dur, "quiet", fin=0.04, fout=0.09)


def sfx_pop():
    """The ring is drawn / a bubble pops: a quick upward 'bup' with a droplet of E6
    left hanging for a moment."""
    dur = 0.15
    n, t, u = _tu(dur)
    c = Clip(dur)
    c.put(0.0, bloop(470.0, 2.6, 0.045), 1.0)
    c.put(0.0, band_noise("pop", n, 1500.0, 5000.0) * np.exp(-t / 0.002), 0.14)
    c.put(0.032, ding(pf("E6"), 0.11, 0.024, bright=0.1), 0.28)
    return finish_sfx(c.buf, dur, "quiet", fin=0.0015, fout=0.04)


def sfx_boing():
    """An object's little reaction: a soft spring - the pitch bounces around G4, each
    bounce smaller, and settles."""
    dur = 0.35
    n, t, u = _tu(dur)
    bounce = 0.26 * np.exp(-t / 0.085) * np.sin(TAU * 19.0 * t)
    ph = chirp_phase(pf("G4") * (1.0 + bounce) * (1.0 + 0.35 * np.exp(-t / 0.012)))
    x = harm(ph, [1.0, 0.32, 0.10]) * np.clip(t / 0.004, 0.0, 1.0) * np.exp(-t / 0.105)
    x *= 1.0 + 0.25 * np.exp(-t / 0.085) * np.sin(TAU * 19.0 * t + 1.2)
    return finish_sfx(x, dur, "soft", fin=0.003, fout=0.1)


# -- rewards and Dotty ---------------------------------------------------------
def sfx_unlock():
    """A new level opens: six quick celesta notes running up the pentatonic from G5,
    blooming into a shimmering C7 over a rising breath of air."""
    dur = 0.8
    c = Clip(dur + 0.3)
    run = ["G5", "A5", "C6", "D6", "E6", "G6"]
    for i, nm in enumerate(run):
        c.put(0.052 * i, ding(pf(nm), 0.3, 0.07, bright=0.22), 0.45 + 0.06 * i)
    top = 0.052 * len(run)
    c.put(top, shimmer(v_glock(pm("C7"), 0), 14.0, 0.25), 0.9)
    c.put(top, ding(pf("G6"), 0.4, 0.12, bright=0.1), 0.3)
    m, tm, um = _tu(top + 0.06)
    air = swept_noise("unlock", m, 900.0 * (3600.0 / 900.0) ** um, 800.0, 4000.0, bands=6)
    c.put(0.0, air * um ** 1.5 * np.clip((1.0 - um) / 0.15, 0.0, 1.0), 0.05)
    return finish_sfx(c.reverb("unlock", wet=0.14, rt60=0.7), dur, "normal", fin=0.003, fout=0.25)


def _rolled(c, t0, names, gate, gain, voice=v_lyre, roll=0.018):
    for i, nm in enumerate(names):
        c.put(t0 + roll * i, voice(pm(nm), gate), gain)


def sfx_win():
    """Level complete: the Dotty dots at double speed (C C . E G A) on music box and
    glockenspiel, a skip back down (G E D), then E G up to a long C with a little bell
    arpeggio.  Rolled lyre chords C - Am7 - Dsus - Gsus - C, all inside the pentatonic,
    so it ends fully resolved."""
    step, dur = 0.15, 3.2
    lead = [(0, 1, "C5"), (1, 1, "C5"), (3, 1, "E5"), (4, 2, "G5"), (6, 2, "A5"),
            (8, 1, "G5"), (9, 1, "E5"), (10, 2, "D5"), (12, 1, "E5"), (13, 1, "G5"), (14, 8, "C6")]
    chords = [(0, 4, ["C4", "G4", "E5"]), (4, 4, ["A3", "E4", "G4", "C5"]),
              (8, 4, ["D4", "G4", "A4"]), (12, 2, ["G3", "D4", "A4"]),
              (14, 8, ["C3", "G3", "C4", "E4", "G4"])]
    bass = [(0, 4, "C3"), (4, 4, "A2"), (8, 4, "D3"), (12, 2, "G2"), (14, 8, "C3")]
    c = Clip(dur + 0.6)
    c.play(step, v_musicbox, lead, 0.42)
    c.play(step, v_glock, lead, 0.15, transpose=12)
    for t, ln, names in chords:
        _rolled(c, t * step, names, ln * step, 0.12)
    c.play(step, v_pluckbass, bass, 0.16)
    for i, (nm, g) in enumerate((("E6", 0.8), ("G6", 0.8), ("C7", 1.0), ("G6", 0.5), ("C7", 0.45))):
        c.put((15 + i) * step, v_glock(pm(nm), 0), 0.10 * g)
    return finish_sfx(c.reverb("win", wet=0.18, rt60=1.0), dur, "full", fin=0.003, fout=0.4, limit=True)


def sfx_cheer():
    """All fifteen levels done: the whole Dotty motif (C C . E G A | G. E D) as a soft
    fanfare - music box and glockenspiel on top, an ocarina singing along, marimba in
    thirds and sixths below, rolled lyre chords and a plucked bass - then a run up the
    pentatonic (E G A C D E D) that lands on a long C major chord under falling bells.
    No drums; a breath of air swells into the last chord."""
    step, dur = 0.084, 5.2
    lead = [(0, 2, "C5"), (2, 2, "C5"), (6, 2, "E5"), (8, 4, "G5"), (12, 4, "A5"),
            (16, 6, "G5"), (22, 2, "E5"), (24, 8, "D5"),
            (32, 2, "E5"), (34, 2, "G5"), (36, 2, "A5"), (38, 2, "C6"), (40, 4, "D6"),
            (44, 2, "E6"), (46, 2, "D6"), (48, 14, "C6")]
    under = [(0, 2, "E4"), (2, 2, "E4"), (6, 2, "G4"), (8, 4, "C5"), (12, 4, "E5"),
             (16, 6, "E5"), (22, 2, "C5"), (24, 8, "A4"),
             (32, 4, "C5"), (36, 4, "E5"), (40, 4, "A5"), (44, 4, "G5"), (48, 14, "E5"), (48, 14, "G5")]
    chords = [(0, 12, ["C3", "G3", "E4", "G4"]), (12, 4, ["A2", "E3", "G3", "C4"]),
              (16, 8, ["G2", "E3", "G3", "C4"]), (24, 8, ["G2", "D3", "G3", "A3"]),
              (32, 8, ["A2", "E3", "A3", "C4"]), (40, 8, ["G2", "D3", "G3", "A3", "D4"]),
              (48, 16, ["C3", "G3", "C4", "E4", "G4"])]
    bass = [(0, 11, "C3"), (12, 4, "A2"), (16, 15, "G2"), (32, 7, "A2"), (40, 7, "G2"),
            (48, 16, "C3"), (48, 16, "C2")]
    bells = [(24, "D6", 0.5), (48, "C7", 1.0), (50, "G6", 0.9), (52, "E6", 0.8), (54, "C6", 0.8),
             (56, "E6", 0.6), (58, "G6", 0.6), (60, "C7", 0.6)]
    c = Clip(dur + 0.6)
    c.play(step, v_musicbox, lead, 0.34)
    c.play(step, v_glock, lead, 0.13, transpose=12)
    c.play(step, v_ocarina, lead, 0.22, art=0.9)
    c.play(step, v_marimba, under, 0.26)
    c.play(step, v_ocarina, under, 0.07, art=0.9)
    for t, ln, names in chords:
        _rolled(c, t * step, names, ln * step, 0.12, roll=0.02)
        for nm in names:
            c.put(t * step, v_pad(pm(nm), ln * step * 0.9), 0.028)
    c.play(step, v_pluckbass, bass, 0.20, art=1.0)
    c.play(step, v_softbass, bass[-2:], 0.10, art=0.9)
    for t, nm, g in bells:
        c.put(t * step, v_glock(pm(nm), 0), 0.10 * g)
    m, tm, um = _tu(9 * step)
    air = band_noise("cheer:air", m, 1500.0, 5000.0, order=2) * um ** 2 * np.clip((1.0 - um) / 0.08, 0.0, 1.0)
    c.put(39 * step, air, 0.03)
    return finish_sfx(c.reverb("cheer", wet=0.18, rt60=1.1), dur, "full", fin=0.003, fout=0.45, limit=True)


def _chirp(name, dur, scoop):
    """One of Dotty's squeaks: a soft, nearly pure note that slides up into place
    (scoop semitones) and wavers a little."""
    n, t, u = _tu(dur)
    f = pf(name) * 2.0 ** (-scoop * np.exp(-t / 0.022) / 12.0) * (1.0 + 0.012 * np.sin(TAU * 27.0 * t))
    return harm(chirp_phase(f), [1.0, 0.22, 0.06]) * np.sin(np.pi * u ** 0.5) ** 1.2


def sfx_hello():
    """Dotty says hello: two squeaky-soft chirps, E6 then up to A6 - 'pi-pip!'."""
    dur = 0.4
    c = Clip(dur)
    c.put(0.0, _chirp("E6", 0.13, 5.0), 0.85)
    c.put(0.165, _chirp("A6", 0.21, 4.0), 1.0)
    return finish_sfx(c.buf, dur, "soft", fin=0.004, fout=0.05)


SFX = {
    "tap": sfx_tap, "page": sfx_page, "locked": sfx_locked,
    "toggle_on": sfx_toggle_on, "toggle_off": sfx_toggle_off,
    "found_1": lambda: _found(1), "found_2": lambda: _found(2), "found_3": lambda: _found(3),
    "found_4": lambda: _found(4), "found_5": lambda: _found(5), "found_6": lambda: _found(6),
    "wrong": sfx_wrong, "calm": sfx_calm, "hint": sfx_hint, "star": sfx_star,
    "whoosh": sfx_whoosh, "pop": sfx_pop, "boing": sfx_boing,
    "win": sfx_win, "cheer": sfx_cheer, "unlock": sfx_unlock, "hello": sfx_hello,
}
assert set(SFX) == set(SFX_SPEC) and len(SFX) == 22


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
    # libsndfile's Vorbis writer overflows the stack (segfault) when it is handed more
    # than about a minute of audio in a single call, so the loop is fed in blocks.
    data = x.astype(np.float32)
    with sf.SoundFile(str(path), "w", samplerate=SR, channels=data.shape[1], format="OGG",
                      subtype="VORBIS", compression_level=1.0 - OGG_QUALITY) as f:
        for k in range(0, len(data), OGG_BLOCK):
            f.write(data[k:k + OGG_BLOCK])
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


def main_pitch(x, t0, t1):
    """Frequency (Hz) of the strongest spectral line between t0 and t1 seconds."""
    seg = x[int(t0 * SR):int(t1 * SR)]
    seg = seg * np.hanning(len(seg))
    n = 1 << 16
    X = np.abs(np.fft.rfft(seg, n))
    return float(np.argmax(X) * SR / n)


def check_sfx():
    ok = True
    print("\nSOUND EFFECTS  (assets/audio/sfx, required: 32000 Hz mono PCM_16, zero start/end, "
          f"<= {100 * SFX_HF_LIMIT:.0f}% energy above 6 kHz and <= {100 * SFX_TOP_LIMIT:.1f}% above "
          f"{FMAX / 1000:.0f} kHz, peak <= {PEAK_LIMIT}, and per level class:)")
    for level, (target, (llo, lhi), (plo, phi)) in SFX_LEVELS.items():
        print(f"    {level:<8} loudness {llo:.3f}-{lhi:.3f} (aim {target:.3f})   peak {plo:.2f}-{phi:.2f}")
    hdr = (f"{'file':<16}{'level':<8}{'dur(s)':>7}{'rate':>7}{'ch':>3}{'fmt':>7}{'peak':>7}{'rms':>7}"
           f"{'loudA':>7}{'|x0|':>8}{'|xN|':>8}{'centroid':>9}{'HF>6k':>7}{'>9k':>7}{'KB':>7}  status")
    print(hdr)
    print("-" * len(hdr))
    loud, audio = {}, {}
    for name, (dlo, dhi, level) in SFX_SPEC.items():
        _, (llo, lhi), (plo, phi) = SFX_LEVELS[level]
        p = SFX_DIR / f"{name}.wav"
        if not p.exists():
            print(f"{name + '.wav':<16}{level:<8} MISSING")
            ok = False
            continue
        info = sf.info(str(p))
        x, sr = sf.read(str(p), dtype="float64", always_2d=True)
        ch = x.shape[1]
        x = x[:, 0]
        audio[name] = x
        dur = len(x) / sr
        pk, rm, hf, top = peak(x), rms(x), hf_share(x), hf_share(x, FMAX)
        loud[name] = ld = st_loudness(x)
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
        if not (plo <= pk <= phi):
            errs.append("peak-range")
        if not (llo <= ld <= lhi):
            errs.append("loudness")
        if abs(x[0]) > 1e-3 or abs(x[-1]) > 1e-3:
            errs.append("edge-not-zero")
        if abs(float(np.mean(x))) > 2e-3:
            errs.append("dc")
        if hf > SFX_HF_LIMIT or top > SFX_TOP_LIMIT:
            errs.append("too-bright")
        ok &= not errs
        print(f"{p.name:<16}{level:<8}{dur:>7.3f}{sr:>7d}{ch:>3d}{info.subtype:>7}{pk:>7.3f}{rm:>7.3f}"
              f"{ld:>7.3f}{abs(x[0]):>8.5f}{abs(x[-1]):>8.5f}"
              f"{centroid(x):>9.0f}{100 * hf:>6.2f}%{100 * top:>6.2f}%{p.stat().st_size / 1024:>7.1f}  "
              f"{'PASS' if not errs else 'FAIL: ' + ','.join(errs)}")
    if len(loud) == len(SFX_SPEC):
        # loudness order: frequent sounds well below the rewards, win / cheer the fullest
        # of all, and a wrong tap (and the 'calm' hum) quieter than everything else
        freq = max(loud[n] for n in SFX_FREQUENT)
        rew = min(loud[n] for n in SFX_REWARD)
        top = min(loud["win"], loud["cheer"])
        rest = max(v for n, v in loud.items() if n not in ("win", "cheer"))
        hush = max(loud[n] for n in SFX_HUSHED)
        others = min(v for n, v in loud.items() if n not in SFX_HUSHED)
        order_ok = freq <= 0.7 * rew and rest <= top and hush <= 0.9 * others
        ok &= order_ok
        print(f"loudness order: loudest frequent effect {freq:.3f} ({db(freq / rew):+.1f} dB re quietest "
              f"reward {rew:.3f}); loudest effect other than win/cheer {rest:.3f} vs {top:.3f}; "
              f"wrong/calm {hush:.3f} vs quietest other {others:.3f}  ->  {'PASS' if order_ok else 'FAIL'}")
        # the found_N staircase: the ringing last note of each file must be the expected
        # pentatonic step, one step above the file before
        tops = []
        for k in range(1, 7):
            want = hz(midi(found_notes(k)[-1]))
            got = main_pitch(audio[f"found_{k}"], FOUND_TIMES[-1] + 0.05, FOUND_TIMES[-1] + 0.35)
            tops.append((found_notes(k), want, got))
        stair_ok = (all(abs(got / want - 1.0) < 0.01 for _, want, got in tops)
                    and all(b[2] > a[2] for a, b in zip(tops, tops[1:])))
        ok &= stair_ok
        print("found_N staircase (notes; last note expected / measured Hz): "
              + "  ".join(f"{k + 1}:{'-'.join(n)} {w:.0f}/{g:.0f}" for k, (n, w, g) in enumerate(tops))
              + f"  ->  {'PASS' if stair_ok else 'FAIL'}")
    return ok


def check_music(sources=None):
    ok = True
    print("\nMUSIC LOOPS  (assets/audio/music, required: 32000 Hz stereo Ogg Vorbis, peak <= "
          f"{PEAK_LIMIT}, RMS {MUSIC_RMS_RANGE[0]}-{MUSIC_RMS_RANGE[1]}, loudness index "
          f"{MUSIC_LOUD_RANGE[0]}-{MUSIC_LOUD_RANGE[1]}, {MUSIC_DUR_RANGE[0]:.0f}-{MUSIC_DUR_RANGE[1]:.0f} s, "
          f"<= {MUSIC_SIZE_KB:.0f} KB, <= {100 * MUSIC_HF_LIMIT:.1f}% energy above 6 kHz, exact length, "
          "seamless wrap)")
    hdr = (f"{'file':<13}{'dur(s)':>8}{'rate':>7}{'ch':>3}{'peak':>7}{'rms':>7}{'loud':>7}{'KB':>7}"
           f"{'samples dec/expected':>22}{'wrap jump':>11}{'med|d|':>9}{'p95|d|':>9}"
           f"{'wrap d2':>9}{'p99.9 d2':>9}{'HF>6k':>7}  status")
    print(hdr)
    print("-" * len(hdr))
    extra = []
    for name in MUSIC_SPECS:
        p = MUSIC_DIR / f"{name}.ogg"
        if not p.exists():
            print(f"{name + '.ogg':<13} MISSING")
            ok = False
            continue
        info = sf.info(str(p))
        x, sr = sf.read(str(p), dtype="float64", always_2d=True)
        n, ch = x.shape
        expect = loop_samples(name)
        pk, rm = peak(x), rms(x)
        ld = float(np.sqrt(rm * a_rms(x)))
        # loop boundary: last sample -> first sample versus ordinary neighbours
        jump = float(np.max(np.abs(x[0] - x[-1])))
        d1 = np.abs(np.diff(x, axis=0))
        med, p95 = float(np.median(d1)), float(np.percentile(d1, 95))
        wrap = np.concatenate([x[-2:], x[:2]])
        wd2 = float(np.max(np.abs(np.diff(wrap, n=2, axis=0))))
        p999 = float(np.percentile(np.abs(np.diff(x, n=2, axis=0)), 99.9))
        hf = hf_share(x)
        size = p.stat().st_size / 1024
        errs = []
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
        if not (MUSIC_LOUD_RANGE[0] <= ld <= MUSIC_LOUD_RANGE[1]):
            errs.append("loudness")
        if not (MUSIC_DUR_RANGE[0] <= n / sr <= MUSIC_DUR_RANGE[1]):
            errs.append("duration")
        if jump > p95:
            errs.append("wrap-jump")
        if wd2 > p999:
            errs.append("wrap-kink")
        if size > MUSIC_SIZE_KB:
            errs.append(f"size>{MUSIC_SIZE_KB:.0f}KB")
        if hf > MUSIC_HF_LIMIT:
            errs.append("too-bright")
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
            extra.append(f"  {p.name:<12} codec SNR {snr:5.1f} dB | best alignment lag {best:+d} | "
                         f"codec error at loop point = {edge / max(rms(err), 1e-12):4.2f} x track average "
                         f"(other bar lines: {min(lines) / rms(err):4.2f}-{max(lines) / rms(err):4.2f} x) | "
                         f"source wrap jump {src_jump:.5f} | source peak {peak(src):.3f}")
        ok &= not errs
        print(f"{p.name:<13}{n / sr:>8.3f}{sr:>7d}{ch:>3d}{pk:>7.3f}{rm:>7.3f}{ld:>7.3f}{size:>7.1f}"
              f"{str(n) + '/' + str(expect):>22}{jump:>11.5f}{med:>9.5f}{p95:>9.5f}"
              f"{wd2:>9.5f}{p999:>9.5f}{100 * hf:>6.2f}%  {'PASS' if not errs else 'FAIL: ' + ','.join(errs)}")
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
    print(f"\nShared pentatonic (all pitched effects): {' '.join(PENTA)}")
    print("Music key / tempo / length / instruments:")
    for name in MUSIC_SPECS:
        step, spb, bars = MUSIC_SPECS[name]
        print(f"  {name + '.ogg':<12} {MUSIC_INFO[name][0]:<14} {tempo_bpm(name):7.2f} BPM  "
              f"{bars} bars  ({step} samples per 16th note)  {MUSIC_INFO[name][2]}")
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
