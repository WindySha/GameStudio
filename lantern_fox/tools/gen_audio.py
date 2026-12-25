#!/usr/bin/env python3
# -*- coding: utf-8 -*-
# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy==2.5.4", "soundfile==0.14.0"]
# ///
"""
gen_audio.py - procedural audio for 提灯小狐 (Lantern Fox), a calm 3D diorama
puzzle-adventure for 10-15 year olds: a fox cub with a lantern crosses small floating
islands above a sea of clouds while the player, a firefly spirit, slides rune stones,
turns bridges, tilts mirrors and holds critters still.  Every level ends by lighting a
star lantern.  Four chapters: morning forest, mirror lake, sunset canyon, starry ruins.

Run from the project root (system python has no numpy, so use uv):

    uv run --with numpy==2.5.4 --with soundfile==0.14.0 python tools/gen_audio.py

    ... tools/gen_audio.py --check    # only verify the files already on disk
    ... tools/gen_audio.py -v         # also print mix / composition diagnostics

(`uv run tools/gen_audio.py` does the same thing through the inline metadata above.)

Output (relative to the project root = parent of this script's directory):
    assets/audio/sfx/*.wav     30 effects, 16-bit mono PCM, 32000 Hz
    assets/audio/music/*.ogg   6 loops, Ogg Vorbis stereo, 32000 Hz, seamless

Everything is synthesised from scratch with numpy (additive synthesis, filtered
noise, a small convolution reverb).  All tunes are original compositions written
for this game as note-name melodies over common chord progressions.

Music
  title   D major, 4/4      music box + harp, a flute joins; states the main theme
  ch1     G major, 4/4      morning forest: flute over pizzicato and marimba
  ch2     D major, 6/8      mirror lake: bells over flowing harp; mirrored phrases
  ch3     A Mixolydian, 4/4 sunset canyon: reed over plucked strings and hand drums
  ch4     D major, 4/4      starry ruins: music box lullaby, celesta sparkles, pad
  ending  D major, 4/4      the title theme again, fuller and brighter
  The main theme opens with the "lantern motif" (scale degrees 3 2 1 5 | 6 5 3, a
  dotted long-short-long-long rhythm).  ch1 and ch3 quote it in their own keys in
  their middle sections, ch4 closes on it and ch2 opens with its tail.

Design notes
  * The mood is relaxed and light-hearted: major or Mixolydian only, moderate tempi,
    melodies with gaps in them, no loud drums, nothing tense or sad.
  * Timbres are deliberately soft: sine/triangle-like voices with a handful of
    quickly fading harmonics, nothing synthesised above 9 kHz, gentle percussion.
  * Every loop uses a scale that contains D E F# A B (D major pentatonic) and G
    natural.  The pitched effects use only those five notes (the jingles may add G
    in their harmony), so an effect never clashes with whichever loop is playing.
  * Music loops are rendered on a circular timeline: every note tail, echo and the
    reverb wrap around the loop length, so the end flows into the start exactly.
    Loop length = samples-per-16th x steps-per-bar x bars (always a whole number).
    The player only has to set `loop = true` on the stream.
  * Sound effects start and end on an exact zero sample and are normalised by
    short-term A-weighted loudness into one of five level classes (SFX_LEVELS):
    whisper (footsteps) < quiet (tap, stone tick, plates, jump, land, release,
    blocked) < soft < normal < full (lantern, win, finale).  "full" is the common
    loudness target; frequent sounds sit well below the reward sounds.
  * Music is normalised quieter (RMS about 0.11-0.13, peaks under 0.8) so effects
    stay on top; the four chapter loops sit a touch below the title and ending.
  * --check re-reads every file and verifies format, duration, peak, loudness
    window, brightness, the loudness order of the effects and, for the loops, exact
    length, size budget and a seamless wrap; it exits non-zero if anything fails.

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
SEED = 90417                    # master seed for every noise source
ROOT = Path(__file__).resolve().parent.parent
SFX_DIR = ROOT / "assets" / "audio" / "sfx"
MUSIC_DIR = ROOT / "assets" / "audio" / "music"

TAU = 2.0 * np.pi
SQRT2 = float(np.sqrt(2.0))
FMAX = 9000.0                   # no synthesised partial above this (no piercing highs)

PEAK_LIMIT = 0.89               # hard requirement for every file (about -1 dBFS)
SFX_PEAK_RANGE = (0.45, 0.85)   # peak window of a full-level sound effect
SFX_LOUD_TARGET = 0.27          # short-term A-weighted RMS of a full-level effect
SFX_HF_LIMIT = 0.12             # max share of an effect's energy above 6 kHz
SFX_TOP_LIMIT = 0.005           # max share of an effect's energy above FMAX (9 kHz)
# level class -> (loudness aimed at, allowed loudness window, allowed peak window)
SFX_LEVELS = {
    "whisper": (0.065, (0.045, 0.090), (0.08, 0.40)),
    "quiet":   (0.130, (0.100, 0.160), (0.18, 0.70)),
    "soft":    (0.185, (0.160, 0.215), (0.28, SFX_PEAK_RANGE[1])),
    "normal":  (0.235, (0.215, 0.255), (0.40, SFX_PEAK_RANGE[1])),
    "full":    (SFX_LOUD_TARGET, (0.255, 0.285), SFX_PEAK_RANGE),
}
SFX_FREQUENT = ("tap", "step_a", "step_b", "stone_tick")   # must stay well below ...
SFX_REWARD = ("lantern", "win", "finale")                  # ... these, the fullest ones
MUSIC_RMS_RANGE = (0.07, 0.14)
MUSIC_LOUD_TARGET = 0.093       # sqrt(RMS * A-weighted RMS) aimed at by a music loop
MUSIC_LOUD_RANGE = (0.080, 0.102)   # allowed window of that loudness index
MUSIC_DUR_RANGE = (48.0, 72.0)  # seconds
MUSIC_SIZE_KB = 650.0           # size budget per loop
MUSIC_HF_LIMIT = 0.005          # max share of a loop's energy above 6 kHz
MUSIC_CEIL = 0.80               # soft-limiter ceiling before Vorbis encoding
OGG_QUALITY = 0.3               # Vorbis quality (libsndfile compression_level = 1 - q)
OGG_SERIAL = 0x4C464F58         # fixed Ogg stream serial -> reproducible bytes
OGG_BLOCK = 1 << 16             # frames handed to the Vorbis encoder per write call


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
         vib_rate=0.0, vib_depth=0.0, vib_delay=0.15, scoop=0.0, fmax=FMAX,
         breath=0.0, breath_tag=""):
    """One note.
    partials : [(frequency ratio, amplitude, own decay time-constant or None)]
    a / r    : attack (raised cosine) and release (smooth, reaches exactly 0)
    dec, sus : exponential decay to a sustain level (ADSR style)
    tau      : overall exponential decay (plucked / struck sounds)
    vib_*    : delayed vibrato; scoop: start slightly flat (semitones)
    breath   : level of a band of air noise mixed into the note."""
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
    """Soft triangle-ish lead with mild delayed vibrato (ending loop)."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.22, None), (3, 0.17, 0.6), (4, 0.05, 0.3),
                       (5, 0.07, 0.25), (7, 0.02, 0.12)],
             a=0.007, r=0.09, dec=0.12, sus=0.5, vib_rate=5.6, vib_depth=0.0045,
             vib_delay=0.18, fmax=6500.0)
    return _norm(x, f)


def v_flute(m, gate):
    """Soft flute / ocarina: an almost pure tone that speaks gently, with a trace of
    breath and a slow delayed vibrato."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.19, None), (3, 0.06, None), (4, 0.025, 0.4)],
             a=0.034, r=0.11, dec=0.22, sus=0.8, vib_rate=5.0, vib_depth=0.004,
             vib_delay=0.24, fmax=6000.0, breath=0.014, breath_tag=f"flute{int(m)}")
    return _norm(x, f)


def v_reed(m, gate):
    """Mellow clarinet-like reed (odd harmonics) with a small pitch scoop (canyon)."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.05, None), (3, 0.30, None), (4, 0.04, None),
                       (5, 0.12, 0.7), (7, 0.04, 0.35), (9, 0.015, 0.2)],
             a=0.028, r=0.11, dec=0.18, sus=0.7, vib_rate=5.2, vib_depth=0.0045,
             vib_delay=0.22, scoop=0.3, fmax=6000.0)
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
    """Soft, horn-like brass for the finale."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.5, None), (3, 0.3, None), (4, 0.16, 0.5),
                       (5, 0.08, 0.3), (6, 0.04, 0.2)],
             a=0.022, r=0.10, dec=0.14, sus=0.78, vib_rate=5.5, vib_depth=0.004,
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
    """Small music-box comb tone, rings freely (gate ignored)."""
    f = hz(m)
    tau = float(np.clip(0.42 * (880.0 / f) ** 0.4, 0.15, 0.7))
    x = tone(f, min(3.0 * tau, 1.5), [(1, 1.0, None), (2, 0.32, tau * 0.5),
                                      (3, 0.07, tau * 0.3), (5.2, 0.05, tau * 0.12)],
             a=0.002, r=0.04, tau=tau)
    return _norm(x, f, ref=1046.5)


def v_celesta(m, gate):
    """Celesta: rounder and longer than the music box, with a soft octave chime on
    top; rings freely (gate ignored)."""
    f = hz(m)
    tau = float(np.clip(0.55 * (880.0 / f) ** 0.45, 0.2, 0.9))
    x = tone(f, min(3.0 * tau, 1.8), [(1, 1.0, None), (2, 0.18, tau * 0.4),
                                      (4, 0.10, tau * 0.2), (6.3, 0.03, tau * 0.1)],
             a=0.003, r=0.05, tau=tau)
    return _norm(x, f, ref=1046.5)


def v_kalimba(m, gate):
    """Thumb-piano tine: round fundamental with a quick metallic tick overtone, rings
    freely (gate ignored)."""
    f = hz(m)
    tau = float(np.clip(0.32 * (440.0 / f) ** 0.45, 0.12, 0.5))
    x = tone(f, 3.5 * tau, [(1, 1.0, None), (2, 0.14, tau * 0.5), (3, 0.05, tau * 0.3),
                            (5.6, 0.12, tau * 0.07)],
             a=0.002, r=0.04, tau=tau)
    return _norm(x, f)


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


def v_guitar(m, gate):
    """Nylon-string pluck: warm, a little dry (canyon ostinato)."""
    f = hz(m)
    tau = float(np.clip(0.38 * (220.0 / f) ** 0.4, 0.12, 0.6))
    parts = [(k, 1.0 / k ** 1.15, tau / k ** 0.7) for k in range(1, 10)]
    x = tone(f, max(gate, 0.1), parts, a=0.002, r=0.12, tau=tau, fmax=6000.0)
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


def v_glasspad(m, gate):
    """Very slow, glassy pad that swells in and out (lake, starry ruins)."""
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
    """Soft pizzicato bass."""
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
    ph = chirp_phase(50.0 + 70.0 * np.exp(-t / 0.03))
    x = np.sin(ph) * np.exp(-t / 0.10) + 0.22 * np.sin(2 * ph) * np.exp(-t / 0.04)
    return _n(fade(x, 0.002, 0.04))


def p_brush():
    """Soft brushed back-beat: a rounded puff of noise over a small low thump."""
    n = int(0.17 * SR)
    t = np.arange(n) / SR
    env = np.minimum(1.0, t / 0.006) * np.exp(-np.maximum(t - 0.006, 0.0) / 0.04)
    x = band_noise("brush", n, 900.0, 5000.0, order=2) * env
    x += 0.6 * np.sin(TAU * 205.0 * t) * np.exp(-t / 0.035)
    return _n(fade(x, 0.003, 0.04))


def p_shaker(i=0):
    n = int(0.13 * SR)
    t = np.arange(n) / SR
    env = np.minimum(1.0, t / 0.012) * np.exp(-np.maximum(t - 0.012, 0.0) / 0.03)
    x = band_noise(f"shaker{i}", n, 2800.0, 7000.0) * env
    return _n(fade(x, 0.003, 0.03))


def p_wood():
    """Small woodblock 'tok'."""
    n = int(0.09 * SR)
    t = np.arange(n) / SR
    x = np.sin(TAU * 1040.0 * t) * np.exp(-t / 0.012) + 0.5 * np.sin(TAU * 1630.0 * t) * np.exp(-t / 0.007)
    x += 0.12 * band_noise("wood", n, 1500.0, 5000.0) * np.exp(-t / 0.003)
    return _n(fade(x, 0.001, 0.02))


def p_dum():
    """Low hand-drum stroke."""
    n = int(0.32 * SR)
    t = np.arange(n) / SR
    ph = chirp_phase(74.0 + 58.0 * np.exp(-t / 0.02))
    x = np.sin(ph) * np.exp(-t / 0.13) + 0.3 * np.sin(2 * ph) * np.exp(-t / 0.05)
    x += 0.1 * band_noise("dum", n, 300.0, 1500.0) * np.exp(-t / 0.012)
    return _n(fade(x, 0.002, 0.05))


def p_tek():
    """Hand-drum rim stroke, kept round."""
    n = int(0.14 * SR)
    t = np.arange(n) / SR
    x = 0.8 * np.sin(TAU * 460.0 * t) * np.exp(-t / 0.032)
    x += 0.7 * band_noise("tek", n, 1400.0, 5000.0) * np.exp(-t / 0.02)
    return _n(fade(x, 0.002, 0.03))


def p_ka():
    """Lighter, shorter finger stroke."""
    n = int(0.08 * SR)
    t = np.arange(n) / SR
    x = 0.55 * np.sin(TAU * 680.0 * t) * np.exp(-t / 0.015)
    x += 0.85 * band_noise("ka", n, 2200.0, 6000.0) * np.exp(-t / 0.012)
    return _n(fade(x, 0.002, 0.02))


def p_jingle(i=0):
    """Tambourine jingle: a cloud of short high partials."""
    n = int(0.26 * SR)
    t = np.arange(n) / SR
    r = rng(f"jingle{i}")
    x = np.zeros(n)
    for _ in range(10):
        x += np.sin(TAU * r.uniform(3000.0, 6600.0) * t + r.uniform(0, TAU)) * np.exp(-t / r.uniform(0.03, 0.09))
    x = x / 10.0 + 0.22 * band_noise(f"jingle{i}", n, 3800.0, 7500.0) * np.exp(-t / 0.03)
    d = int(0.035 * SR)                       # a second, smaller rattle
    x[d:] += 0.45 * x[:-d]
    return _n(fade(x, 0.003, 0.05))


# --------------------------------------------------------------------------- #
# Looping song container.  Every write wraps around the loop length, so note
# tails, echoes and reverb that run past the end are folded back onto the start.
# --------------------------------------------------------------------------- #
# name -> (samples per 16th step, steps per bar, bars)
MUSIC_SPECS = {
    "title":  (5700, 16, 24),
    "ch1":    (4900, 16, 24),
    "ch2":    (6000, 12, 24),
    "ch3":    (5300, 16, 24),
    "ch4":    (6600, 16, 16),
    "ending": (4800, 16, 24),
}
# name -> (key / metre, steps per felt beat)
MUSIC_INFO = {
    "title":  ("D major, 4/4", 4),
    "ch1":    ("G major, 4/4", 4),
    "ch2":    ("D major, 6/8", 6),
    "ch3":    ("A Mixolydian, 4/4", 4),
    "ch4":    ("D major (opens on IV), 4/4", 4),
    "ending": ("D major, 4/4", 4),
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
            # loudness over the form: one figure per 4 bars (dB relative to the whole loop)
            seg = self.step * self.spb * 4
            print("      level per 4 bars: "
                  + " ".join(f"{db(rms(out[k:k + seg]) / rms(out)):+5.1f}" for k in range(0, self.n, seg))
                  + " dB")
            for msg in self.lint:
                print(f"      lint: {msg}")
        return out


# --------------------------------------------------------------------------- #
# Music: six original loops
# --------------------------------------------------------------------------- #
# The main theme, shared by the title and the ending.  Bars 1-2 are the lantern
# motif: F#. E D A | B. A F#  (3 2 1 5 | 6 5 3).
THEME_A = ["F#5:6 E5:2 D5:4 A5:4",
           "B5:6 A5:2 F#5:8",
           "G5:6 F#5:2 E5:4 B5:4",
           "A5:8 r:4 A4:2 D5:2",
           "F#5:6 E5:2 D5:4 A5:4",
           "B5:6 D6:2 A5:8",
           "G5:4 B5:4 A5:4 E5:4",
           "D5:12 r:4"]
THEME_A2 = ["F#5:6 E5:2 D5:4 A5:4",
            "B5:6 A5:2 F#5:8",
            "G5:6 F#5:2 E5:4 B5:4",
            "A5:8 r:4 A5:2 B5:2",
            "D6:6 B5:2 A5:4 F#5:4",
            "B5:6 A5:2 F#5:8",
            "E5:4 G5:4 E5:4 C#5:4",
            "D5:12 r:4"]
THEME_B = ["B5:4 D6:4 B5:4 G5:4",
           "A5:6 F#5:2 D5:8",
           "B5:4 D6:4 E6:4 D6:4",
           "C#6:8 A5:8",
           "D6:6 C#6:2 B5:4 F#5:4",
           "G5:6 A5:2 B5:8",
           "E5:4 G5:4 B5:4 D6:4",
           "C#6:6 B5:2 A5:4 E5:4"]
THEME_PA = ["D", "Bm", "Em7", "A", "D", "Bm7", "G:8 A:8", "D"]
THEME_PA2 = ["D", "Bm", "Em7", "A", "D", "Gmaj7", "Em7:8 A:8", "D"]
THEME_PB = ["G", "D", "Em7", "A", "Bm", "G", "Em7", "A"]
D_MAJOR = "D E F# G A B C#"


def song_title(verbose=False):
    """Title - D major, unhurried: a music box states the main theme over a harp figure
    with gaps in it; a flute shadows the tune the second time round and then leads the
    middle section, which ends on the dominant so that the loop falls back into the theme."""
    S = Song("title")
    segs = parse_prog(THEME_PA + THEME_PA2 + THEME_PB, S.spb)
    ev = parse_bars(THEME_A + THEME_A2 + THEME_B, S.spb)
    S.check_melody(ev, segs, D_MAJOR)
    tri = triads(segs)

    S.stem("lead", send=0.55)
    S.stem("flute", send=0.5)
    S.stem("harp", send=0.4)
    S.stem("twinkle", send=0.7)
    S.stem("pad", send=0.5)
    S.stem("bass", send=0.1)
    S.stem("perc", send=0.25)

    S.melody("lead", v_musicbox, ev, gain=0.30, pan=-0.05, bars=(0, 16))
    S.melody("lead", v_musicbox, ev, gain=0.13, pan=-0.05, bars=(16, 24), minlen=4)
    S.echo("lead", 3, level=0.12, taps=2)
    # the flute shadows the long notes an octave lower, then takes the middle section
    S.melody("flute", v_flute, ev, gain=0.10, pan=0.2, transpose=-12, bars=(8, 16), minlen=4, art=0.95)
    S.melody("flute", v_flute, ev, gain=0.19, pan=0.15, bars=(16, 24), art=0.92)
    S.arp("harp", v_harp, tri, lo=midi("D3"), pattern=[0, 2, 3, None, 4, None, 3, 2], every=2, ln=3,
          gain=0.30, pan=0.2, pan_alt=0.12, bars=(0, 16), accents=[1.0, 0.75, 0.85, 0.75])
    S.arp("harp", v_harp, tri, lo=midi("D3"), pattern=[0, 2, 3, 4, 5, 4, 3, 2], every=2, ln=3,
          gain=0.27, pan=0.2, pan_alt=0.12, bars=(16, 24), accents=[1.0, 0.75, 0.85, 0.75])
    S.arp("twinkle", v_celesta, tri, lo=midi("D6"),
          pattern=[None, None, None, 2, None, None, None, None,
                   None, None, None, None, None, 1, None, 3],
          every=2, ln=2, gain=0.075, pan=0.3, pan_alt=0.25, bars=(8, 24))
    S.echo("twinkle", 3, level=0.35, taps=3)
    S.pad("pad", v_pad, rootless(segs), lo=midi("F#3"), gain=0.08, bars=(8, 24))
    S.bass("bass", v_pizz, segs, lo=midi("D2"), gain=0.30, pattern=[(0, 6, "R"), (8, 6, "5")], art=1.0)
    S.bass("bass", v_softbass, segs, lo=midi("D2"), gain=0.11, pattern=[(0, 7, "R"), (8, 7, "R")],
           bars=(8, 24), art=0.95)
    S.drums("perc", [p_shaker(0), p_shaker(1)],
            ["................"] * 8 + ["....o.......o..."] * 8 + ["....o...o...o..."] * 8,
            gain=0.17, pan=0.3)
    return S.render(wet=0.22, rt60=1.6, verbose=verbose)


def song_ch1(verbose=False):
    """Chapter 1, morning forest - G major, light and bouncy: a flute tune that leaves
    the second half of every other bar free, over pizzicato 'boom-chick' and an
    off-beat marimba.  In the middle section a music box quotes the lantern motif."""
    S = Song("ch1")
    pa = ["G:8 D:8", "G", "C:8 G:8", "D", "Em7", "C", "Am7:8 D:8", "G"]
    pa2 = ["G:8 D:8", "G", "C:8 G:8", "D", "C", "G", "Am7:8 D:8", "G"]
    pb = ["G", "Em7", "Am7", "D", "C", "G", "Am7", "D"]
    segs = parse_prog(pa + pa2 + pb, S.spb)
    A = ["B5:2 D6:2 B5:2 G5:2 A5:4 D5:4",
         "G5:2 A5:2 B5:4 r:8",
         "C6:2 E6:2 C6:2 A5:2 B5:4 G5:4",
         "A5:2 B5:2 A5:4 r:8",
         "B5:2 D6:2 B5:2 G5:2 E6:4 D6:4",
         "B5:2 A5:2 G5:4 r:8",
         "A5:2 C6:2 E6:4 D6:2 C6:2 A5:4",
         "G5:8 r:8"]
    A2 = A[:4] + ["E6:2 D6:2 C6:2 G5:2 A5:4 C6:4",
                  "B5:2 A5:2 G5:4 r:8",
                  "A5:2 C6:2 E6:4 D6:2 F#5:2 A5:4",
                  "G5:8 r:4 G5:2 A5:2"]
    B = ["B5:6 A5:2 G5:4 D6:4",              # the lantern motif in G
         "E6:6 D6:2 B5:8",
         "C6:6 B5:2 A5:4 E6:4",
         "D6:10 r:6",
         "E6:6 D6:2 C6:4 G5:4",
         "B5:6 A5:2 G5:8",
         "A5:4 C6:4 E6:4 C6:4",
         "D6:4 A5:4 F#5:4 r:4"]
    rest = ["r:16"]
    ev_flute = parse_bars(A + A2 + rest * 8, S.spb)
    ev_box = parse_bars(rest * 16 + B, S.spb)
    # the flute answers the music box in the gaps of the middle section
    ev_answer = parse_bars(rest * 19 + ["r:8 A5:2 F#5:2 A5:4"] + rest * 3 + ["r:12 D5:2 A5:2"], S.spb)
    for ev in (ev_flute, ev_box, ev_answer):
        S.check_melody(ev, segs, "G A B C D E F#")
    tri = triads(segs)

    S.stem("flute", send=0.45)
    S.stem("box", send=0.55)
    S.stem("mar", send=0.35)
    S.stem("pizz", send=0.3)
    S.stem("pad", send=0.5)
    S.stem("bass", send=0.05)
    S.stem("perc", send=0.2)

    S.melody("flute", v_flute, ev_flute, gain=0.19, pan=-0.1, art=0.85)
    S.melody("flute", v_flute, ev_answer, gain=0.15, pan=-0.2, art=0.85)
    S.melody("box", v_musicbox, ev_box, gain=0.25, pan=0.1)
    S.melody("box", v_celesta, ev_flute, gain=0.07, pan=0.3, transpose=12, bars=(8, 16), minlen=4)
    S.echo("box", 3, level=0.12, taps=2)
    S.arp("mar", v_marimba, tri, lo=midi("G3"), pattern=[None, 2, 3, None, 2, None, 3, 2], every=2,
          ln=2, gain=0.25, pan=0.25, pan_alt=0.12, accents=[1.0, 0.8, 0.9, 1.0, 0.85, 1.0, 0.9, 0.75])
    S.stabs("pizz", v_pizzs, segs, lo=midi("B3"), offsets=[4, 12], ln=2, gain=0.25)
    S.pad("pad", v_pad, tri, lo=midi("G3"), gain=0.05, bars=(16, 24))
    S.bass("bass", v_pizz, segs, lo=midi("E2"), gain=0.34, pattern=[(0, 4, "R"), (8, 4, "5")],
           art=1.0, bars=(0, 16))
    S.bass("bass", v_pizz, segs, lo=midi("E2"), gain=0.34,
           pattern=[(0, 4, "R"), (6, 2, "R"), (8, 4, "5")], art=1.0, bars=(16, 24))
    S.drums("perc", [p_shaker(0), p_shaker(1), p_shaker(2)],
            ["................"] * 4 + ["..o...o...o...o."] * 20, gain=0.085, pan=0.35)
    S.drums("perc", p_wood(), ["................"] * 8 + ["......o.......x.", "......o......ox."] * 8,
            gain=0.075, pan=-0.3)
    return S.render(wet=0.16, rt60=1.0, target=0.090, verbose=verbose)


def song_ch2(verbose=False):
    """Chapter 2, mirror lake - D major in a slow, rocking 6/8: bell tones over a
    flowing harp figure and a glassy pad.  The phrases are little palindromes
    (F# A B A F#, answered upside down by D B A B D), like reflections in the water."""
    S = Song("ch2")
    pa = ["Dmaj7", "Gmaj7", "Dmaj7", "A", "Bm7", "D", "Em7", "A"]
    pa2 = ["Dmaj7", "Gmaj7", "Dmaj7", "A", "Bm7", "Gmaj7", "A", "D"]
    pb = ["G", "D", "G", "A", "Bm7", "F#m7", "Gmaj7", "A"]
    segs = parse_prog(pa + pa2 + pb, S.spb)
    A = ["F#5:6 A5:6",
         "B5:4 A5:2 F#5:6",
         "A5:6 D6:6",
         "E6:4 D6:2 A5:6",
         "D6:6 B5:6",
         "A5:4 B5:2 D6:6",
         "G5:6 B5:6",
         "A5:10 r:2"]
    A2 = A[:4] + ["F#6:6 D6:6",
                  "B5:4 D6:2 F#6:6",
                  "E6:6 C#6:4 A5:2",
                  "D6:10 r:2"]
    B = ["B5:6 D6:4 B5:2",
         "A5:12",
         "B5:6 D6:4 E6:2",
         "C#6:10 r:2",
         "D6:6 B5:4 A5:2",
         "A5:6 F#5:6",
         "G5:4 A5:2 B5:6",
         "A5:6 E5:6"]
    ev = parse_bars(A + A2 + B, S.spb)
    S.check_melody(ev, segs, D_MAJOR, beat=6)
    tri = triads(segs)

    S.stem("bell", send=0.7)
    S.stem("flute", send=0.55)
    S.stem("glint", send=0.8)
    S.stem("harp", send=0.45)
    S.stem("pad", send=0.6)
    S.stem("bass", send=0.1)

    S.melody("bell", v_bell, ev, gain=0.18, pan=-0.1, bars=(0, 16), beat=6)
    S.echo("bell", 2, level=0.15, taps=2)
    S.melody("flute", v_flute, ev, gain=0.16, pan=0.1, bars=(16, 24), beat=6, art=0.95)
    S.melody("glint", v_celesta, ev, gain=0.06, pan=0.3, transpose=12, bars=(8, 16), minlen=6, beat=6)
    S.arp("glint", v_bell, tri, lo=midi("A5"),
          pattern=[None, None, None, 1, None, None, None, None, None, None, 2, None],
          every=2, ln=2, gain=0.055, pan=0.0, pan_alt=0.4, bars=(16, 24))
    S.echo("glint", 2, level=0.3, taps=3)
    S.arp("harp", v_harp, tri, lo=midi("D3"), pattern=[0, 2, 3, 4, 3, 2, 0, 2, 4, 5, 4, 2], every=2,
          ln=3, gain=0.29, pan=0.15, pan_alt=0.15, accents=[1.0, 0.72, 0.8, 0.9, 0.72, 0.8])
    S.pad("pad", v_glasspad, rootless(segs), lo=midi("A3"), gain=0.085)
    S.bass("bass", v_softbass, segs, lo=midi("D2"), pattern=[(0, 11, "R")], gain=0.20, art=0.95)
    return S.render(wet=0.27, rt60=2.0, target=0.088, verbose=verbose)


def song_ch3(verbose=False):
    """Chapter 3, sunset canyon - A Mixolydian (the warm A-G-D-A turn): a mellow reed
    in its low register over a plucked 3+3+2 ostinato, a round bass and gentle hand
    percussion.  A thumb piano picks out the long notes the second time round and joins
    in fully for the lantern motif in the middle section."""
    S = Song("ch3")
    pa = ["A", "G", "D", "A", "A", "G", "Em7", "A"]
    pa2 = ["A", "G", "D", "A", "A", "G", "D:8 Em7:8", "A"]
    pb = ["A", "F#m", "Bm7", "Em7", "D", "A", "G", "G"]
    segs = parse_prog(pa + pa2 + pb, S.spb)
    A = ["E5:4 A5:4 C#6:6 B5:2",
         "A5:2 B5:2 G5:4 D5:8",
         "F#5:4 A5:4 D6:6 B5:2",
         "A5:8 r:8",
         "E5:4 A5:4 C#6:6 E6:2",
         "D6:4 B5:4 G5:8",
         "E5:2 G5:2 B5:4 A5:2 G5:2 E5:4",
         "A5:8 r:8"]
    A2 = A[:3] + ["A5:8 r:4 A5:2 B5:2",
                  "C#6:6 E6:2 C#6:4 A5:4",
                  "B5:6 D6:2 B5:4 G5:4",
                  "A5:6 F#5:2 G5:4 B5:4",
                  "A5:12 r:4"]
    B = ["C#6:6 B5:2 A5:4 E6:4",             # the lantern motif in A
         "F#6:6 E6:2 C#6:8",
         "D6:6 C#6:2 B5:4 F#6:4",
         "E6:8 r:8",
         "F#6:4 D6:4 A5:6 B5:2",
         "C#6:6 A5:2 E5:8",
         "D5:4 G5:4 B5:6 A5:2",
         "G5:8 r:4 B4:2 D5:2"]
    ev = parse_bars(A + A2 + B, S.spb)
    S.check_melody(ev, segs, "A B C# D E F# G")
    tri = triads(segs)

    S.stem("reed", send=0.45)
    S.stem("kal", send=0.4)
    S.stem("gtr", send=0.3)
    S.stem("drone", send=0.4)
    S.stem("bass", send=0.0)
    S.stem("drums", send=0.15)

    S.melody("reed", v_reed, ev, gain=0.135, pan=0.05, art=0.9, transpose=-12)
    S.echo("reed", 4, level=0.10, taps=2)
    S.melody("kal", v_kalimba, ev, gain=0.08, pan=-0.25, bars=(8, 16), minlen=4)
    S.melody("kal", v_kalimba, ev, gain=0.15, pan=-0.25, bars=(16, 24))
    S.echo("kal", 3, level=0.15, taps=2)
    S.arp("gtr", v_guitar, tri, lo=midi("E3"), pattern=[0, 2, 3, None, 2, 4, None, 3], every=2, ln=2,
          gain=0.33, pan=-0.3, pan_alt=0.1, accents=[1.0, 0.7, 0.8, 1.0, 0.9, 0.8, 1.0, 0.75])
    # open-fifth drone (no third) keeps the modal colour
    drone = [(t, ln, root, (0, 7), sym) for t, ln, root, _, sym in segs]
    S.pad("drone", v_pad, drone, lo=midi("A3"), gain=0.05, nv=2, pans=(-0.4, 0.4))
    S.bass("bass", v_bass, segs, lo=midi("D2"), gain=0.23, art=0.8,
           pattern=[(0, 5, "R"), (6, 5, "5"), (12, 3, "R")])
    S.drums("drums", p_dum(), ["x.....o.........", "x.....o...o....."], gain=0.25)
    S.drums("drums", p_tek(), ["............x..."] * 7 + ["............x.o."], gain=0.13, pan=0.25)
    S.drums("drums", p_ka(), ["....o.....o.....", "....o.....o...o."], gain=0.10, pan=-0.25)
    S.drums("drums", [p_shaker(0), p_shaker(1), p_shaker(2)], "o.o.x.o.o.o.x.o.", gain=0.05, pan=0.4)
    S.drums("drums", [p_jingle(0), p_jingle(1)],
            ["................"] * 16 + ["........x......."] * 8, gain=0.05, pan=-0.4)
    return S.render(wet=0.17, rt60=1.1, target=0.090, verbose=verbose)


def song_ch4(verbose=False):
    """Chapter 4, starry-night ruins - D major that keeps opening on the IV chord
    (Gmaj7-A-F#m7-Bm7), slow: a music-box lullaby in one repeating rhythm, celesta
    sparkles with long echoes, a glassy pad.  Its last two bars are the lantern motif."""
    S = Song("ch4")
    segs = parse_prog(["Gmaj7", "A", "F#m7", "Bm7", "Gmaj7", "A", "D", "D",
                       "Gmaj7", "A", "F#m7", "Bm7", "Em7", "A", "D", "Bm7"], S.spb)
    mel = ["r:4 B5:4 D6:4 F#6:4",
           "E6:6 C#6:2 A5:8",
           "r:4 A5:4 C#6:4 E6:4",
           "D6:6 B5:2 F#5:8",
           "r:4 G5:4 B5:4 D6:4",
           "C#6:6 B5:2 A5:8",
           "F#5:4 A5:4 D6:8",
           "r:16",
           "r:4 B5:4 D6:4 F#6:4",
           "E6:6 C#6:2 A5:8",
           "r:4 A5:4 C#6:4 E6:4",
           "F#6:6 D6:2 B5:8",
           "r:4 G5:4 B5:4 E6:4",
           "C#6:6 B5:2 A5:4 E5:4",
           "F#5:6 E5:2 D5:4 A5:4",             # the lantern motif
           "B5:6 A5:2 F#5:8"]
    ev = parse_bars(mel, S.spb)
    S.check_melody(ev, segs, D_MAJOR)
    tri = triads(segs)

    S.stem("box", send=0.65)
    S.stem("bell", send=0.7)
    S.stem("star", send=0.85)
    S.stem("harp", send=0.5)
    S.stem("pad", send=0.6)
    S.stem("bass", send=0.1)

    S.melody("box", v_musicbox, ev, gain=0.24, pan=-0.05)
    S.echo("box", 3, level=0.2, taps=3)
    S.melody("bell", v_bell, ev, gain=0.06, pan=0.3, bars=(8, 16), minlen=4)
    S.arp("star", v_celesta, tri, lo=midi("A5"),
          pattern=[None, None, None, None, None, None, None, 3,
                   None, None, None, None, 4, None, 2, None],
          every=2, ln=2, gain=0.07, pan=0.0, pan_alt=0.5)
    S.echo("star", 3, level=0.4, taps=3)
    S.arp("harp", v_harp, tri, lo=midi("D3"), pattern=[0, 2, 3, 4], every=4, ln=5, gain=0.25,
          pan=0.2, pan_alt=0.1, accents=[1.0, 0.8, 0.85, 0.8])
    S.pad("pad", v_glasspad, rootless(segs), lo=midi("F#3"), gain=0.11)
    S.bass("bass", v_softbass, segs, lo=midi("D2"), pattern=[(0, 14, "R")], gain=0.19, art=0.95)
    return S.render(wet=0.30, rt60=2.2, target=0.088, verbose=verbose)


def song_ending(verbose=False):
    """Ending - the main theme at a brighter walking pace: soft lead over harp and
    pizzicato, a hopping bass and light brushed drums; the second phrase is lifted an
    octave, a flute doubles the middle section and a glockenspiel joins the reprise."""
    S = Song("ending")
    segs = parse_prog(THEME_PA + THEME_PB + THEME_PA2, S.spb)
    A = ["F#5:6 E5:2 D5:4 A5:4",
         "B5:6 A5:2 F#5:6 D5:2",
         "G5:6 F#5:2 E5:4 B5:4",
         "A5:8 r:2 A5:2 B5:2 D6:2",
         "F#6:6 E6:2 D6:4 A5:4",
         "B5:6 D6:2 A5:8",
         "G5:4 B5:4 A5:4 E5:4",
         "D5:8 r:4 F#5:2 A5:2"]
    ev = parse_bars(A + THEME_B + THEME_A2, S.spb)
    S.check_melody(ev, segs, D_MAJOR)
    tri = triads(segs)

    S.stem("lead", send=0.4)
    S.stem("flute", send=0.45)
    S.stem("glock", send=0.5)
    S.stem("harp", send=0.35)
    S.stem("pizz", send=0.3)
    S.stem("pad", send=0.4)
    S.stem("bass", send=0.0)
    S.stem("drums", send=0.12)

    S.melody("lead", v_lead, ev, gain=0.30, pan=-0.05, art=0.85)
    S.echo("lead", 3, level=0.08, taps=2)
    S.melody("flute", v_flute, ev, gain=0.11, pan=0.2, bars=(8, 16), art=0.9)
    S.melody("glock", v_bell, ev, gain=0.11, pan=0.35, transpose=12, bars=(16, 24), minlen=2)
    S.arp("harp", v_harp, tri, lo=midi("D3"), pattern=[0, 2, 3, 4, 3, 2, 3, 4], every=2, ln=3,
          gain=0.25, pan=0.25, pan_alt=0.1, accents=[1.0, 0.75, 0.85, 0.75])
    S.stabs("pizz", v_pizzs, segs, lo=midi("A3"), offsets=[4, 12], ln=2, gain=0.27)
    S.pad("pad", v_pad, rootless(segs), lo=midi("F#3"), gain=0.055, bars=(8, 24))
    S.bass("bass", v_bass, segs, lo=midi("D2"), gain=0.33, art=0.75,
           pattern=[(0, 4, "R"), (6, 2, "8"), (8, 4, "5"), (12, 3, "R")])
    S.drums("drums", p_kick(), ["x.......x.......", "x.......x.....o."], gain=0.30)
    S.drums("drums", p_brush(), ["....x.......x..."] * 7 + ["....x.......x.o."], gain=0.13, pan=0.1)
    S.drums("drums", [p_shaker(0), p_shaker(1), p_shaker(2)],
            ["..o...o...o...o."] * 8 + ["o.x.o.x.o.x.o.x."] * 16, gain=0.07, pan=-0.3)
    S.drums("drums", [p_jingle(0), p_jingle(1)],
            ["................"] * 16 + ["....x.......x..."] * 8, gain=0.05, pan=0.4)
    return S.render(wet=0.15, rt60=1.0, target=0.095, verbose=verbose)


SONGS = {
    "title": song_title, "ch1": song_ch1, "ch2": song_ch2,
    "ch3": song_ch3, "ch4": song_ch4, "ending": song_ending,
}
assert set(SONGS) == set(MUSIC_SPECS) == set(MUSIC_INFO)


# --------------------------------------------------------------------------- #
# Sound effects.  Pitched material uses only D E F# A B (see the design notes).
# --------------------------------------------------------------------------- #
# name -> (shortest, longest allowed duration in seconds, level class)
SFX_SPEC = {
    # UI
    "tap": (0.05, 0.08, "quiet"), "page": (0.26, 0.38, "soft"), "locked": (0.26, 0.36, "soft"),
    # fox
    "step_a": (0.07, 0.095, "whisper"), "step_b": (0.07, 0.095, "whisper"),
    "jump": (0.13, 0.20, "quiet"), "land": (0.11, 0.17, "quiet"),
    "poof": (0.50, 0.72, "soft"), "splash": (0.60, 0.85, "normal"),
    "spring": (0.34, 0.46, "soft"), "portal": (0.55, 0.75, "normal"),
    # spirit hand
    "grab": (0.26, 0.38, "soft"), "release": (0.20, 0.30, "quiet"),
    "stone_tick": (0.05, 0.085, "quiet"), "stone_stop": (0.30, 0.42, "soft"),
    "blocked": (0.13, 0.20, "quiet"),
    # mechanisms
    "plate_on": (0.09, 0.14, "quiet"), "plate_off": (0.08, 0.13, "quiet"),
    "gate": (0.55, 0.70, "soft"), "bridge": (0.45, 0.60, "soft"),
    "mirror": (0.38, 0.52, "normal"), "beam_on": (0.75, 0.95, "normal"),
    "beam_off": (0.30, 0.42, "soft"), "water": (1.10, 1.35, "normal"),
    "freeze": (0.36, 0.50, "normal"), "thaw": (0.17, 0.25, "soft"),
    # rewards
    "dew": (0.36, 0.46, "normal"), "lantern": (2.0, 2.4, "full"), "win": (2.8, 3.3, "full"),
    "star": (0.36, 0.50, "normal"), "hint": (0.55, 0.72, "normal"), "finale": (5.0, 6.0, "full"),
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


def bloop(f0, ratio, dur):
    """Tiny water bubble: a sine gliding from f0 to f0 * ratio under a rounded envelope."""
    m = max(int(round(dur * SR)), 16)
    u = np.arange(m) / m
    return np.sin(chirp_phase(f0 * ratio ** u)) * np.sin(np.pi * u ** 0.6) ** 1.5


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
        """events: [(start step, length in steps, note name)]."""
        for t, ln, nm in events:
            self.put(t * step, voice(midi(nm) + transpose, ln * step * art), gain)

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
def sfx_tap():
    """Button: one tiny, round 'tok' that settles on D5."""
    dur = 0.06
    n, t, u = _tu(dur)
    x = np.sin(chirp_phase(nf("D5") * (1.0 + 0.4 * np.exp(-t / 0.006)))) * np.exp(-t / 0.014)
    x += 0.14 * np.sin(TAU * nf("A6") * t) * np.exp(-t / 0.004)
    return finish_sfx(x, dur, "quiet", fin=0.002, fout=0.02)


def sfx_page():
    """Screen change: a soft airy swish whose colour rises and falls again."""
    dur = 0.32
    n, t, u = _tu(dur)
    fc = 600.0 * (2300.0 / 600.0) ** (np.sin(np.pi * u ** 0.8) ** 1.2)
    x = swept_noise("page", n, fc, 400.0, 3400.0) * np.sin(np.pi * u ** 0.7) ** 1.6
    return finish_sfx(x, dur, "soft", fin=0.03, fout=0.06)


def _mallet(f, dur, tau, droop=0.0):
    """Muted low mallet note; droop (semitones) lets the pitch sag towards the end."""
    n, t, u = _tu(dur)
    ph = chirp_phase(f * 2.0 ** (-droop * u / 12.0))
    x = (np.sin(ph) + 0.8 * np.sin(2 * ph) * np.exp(-t / (tau * 0.9))
         + 0.25 * np.sin(3 * ph) * np.exp(-t / (tau * 0.4)))
    return fade(x * np.exp(-t / tau), 0.006, 0.03)


def sfx_locked():
    """Soft 'no': the same muted low note twice (A4), the second one sagging a little -
    a friendly 'nuh-uh' rather than a buzzer."""
    dur = 0.3
    c = Clip(dur)
    c.put(0.0, _mallet(nf("A4"), 0.12, 0.05), 0.9)
    c.put(0.13, _mallet(nf("A4"), 0.17, 0.065, droop=0.7), 1.0)
    return finish_sfx(c.buf, dur, "soft", fin=0.004, fout=0.04)


# -- fox ---------------------------------------------------------------------
def _step(tag, f0, band, lp):
    """One footstep on grass: a small low pat under a short low-passed rustle."""
    dur = 0.08
    n, t, u = _tu(dur)
    ph = chirp_phase(f0 * (1.0 + 0.6 * np.exp(-t / 0.008)))
    x = 0.4 * np.sin(ph) * np.exp(-t / 0.016) + 0.2 * np.sin(2 * ph) * np.exp(-t / 0.010)
    rustle = band_noise(tag, n, band[0], band[1], order=2)
    x += 0.9 * rustle * np.clip(t / 0.004, 0.0, 1.0) * np.exp(-t / 0.014)
    return finish_sfx(padded_filter(x, hi=lp, order=3), dur, "whisper", fin=0.003, fout=0.03)


def sfx_step_a():
    return _step("step_a", 185.0, (350.0, 1700.0), 2200.0)


def sfx_step_b():
    return _step("step_b", 165.0, (420.0, 2000.0), 2400.0)


def sfx_jump():
    """Light upward blip: a soft glide from D5 up a fifth to A5."""
    dur = 0.16
    n, t, u = _tu(dur)
    f = nf("D5") * (nf("A5") / nf("D5")) ** (np.clip(u / 0.55, 0.0, 1.0) ** 0.8)
    x = harm(chirp_phase(f), [1.0, 0.2, 0.06])
    env = np.clip(t / 0.008, 0.0, 1.0) * np.exp(-np.maximum(t - 0.03, 0.0) / 0.05)
    return finish_sfx(x * env, dur, "quiet", fin=0.004, fout=0.04)


def sfx_spring():
    """A mushroom throws the fox up: a round, rubbery glide from D4 up an octave and a
    half, wobbling as it goes, with a glint of A6 at the top."""
    dur = 0.4
    n, t, u = _tu(dur)
    f = nf("D4") * (nf("A5") / nf("D4")) ** (np.clip(u / 0.6, 0.0, 1.0) ** 0.7)
    f = f * (1.0 + 0.045 * np.sin(TAU * 17.0 * t) * np.exp(-t / 0.16))
    x = harm(chirp_phase(f), [1.0, 0.28, 0.1])
    env = np.clip(t / 0.006, 0.0, 1.0) * np.exp(-np.maximum(t - 0.05, 0.0) / 0.1)
    c = Clip(dur)
    c.put(0.0, x * env, 1.0)
    c.put(0.14, ding(nf("A6"), 0.24, 0.07, bright=0.15), 0.22)
    return finish_sfx(c.buf, dur, "soft", fin=0.004, fout=0.08)


def sfx_portal():
    """Through a flower: a run of glassy notes up (D5 F# A), a breath of air, and the same
    chord an octave higher where the fox comes out."""
    dur = 0.66
    n, t, u = _tu(dur)
    c = Clip(dur)
    c.put(0.0, _shimmer(("D5", "F#5", "A5"), 0.05, 0.07, (0.7, 0.75, 0.8), False))
    c.put(0.0, band_noise("portal", n, 900.0, 3800.0, order=2) * np.sin(np.pi * u) ** 2, 0.14)
    c.put(0.24, _shimmer(("D6", "F#6", "A6"), 0.045, 0.1, (0.75, 0.8, 0.85), True))
    return finish_sfx(c.buf, dur, "normal", fin=0.004, fout=0.14)


def sfx_land():
    """Soft thud of four paws: a short low thump with a puff of grass."""
    dur = 0.14
    n, t, u = _tu(dur)
    ph = chirp_phase(150.0 + 110.0 * np.exp(-t / 0.012))
    x = (0.5 * np.sin(ph) * np.exp(-t / 0.030) + 0.6 * np.sin(2 * ph) * np.exp(-t / 0.022)
         + 0.3 * np.sin(3 * ph) * np.exp(-t / 0.014))
    x += 0.9 * band_noise("land", n, 250.0, 1400.0, order=2) * np.exp(-t / 0.014)
    return finish_sfx(padded_filter(x, hi=2500.0, order=3), dur, "quiet", fin=0.002, fout=0.04)


def sfx_poof():
    """Fell off and reappears: a soft puff of cloud, then three tiny chime notes
    stepping down the D major triad (A6 F#6 D6) - friendly, not a punishment."""
    dur = 0.6
    m, tm, um = _tu(0.3)
    fc = 2400.0 * (600.0 / 2400.0) ** np.clip(tm / 0.22, 0.0, 1.0)
    puff = swept_noise("poof", m, fc, 400.0, 3600.0, bands=7)
    puff *= np.clip(tm / 0.012, 0.0, 1.0) * np.exp(-tm / 0.07)
    fwump = np.sin(chirp_phase(230.0 * 0.55 ** np.clip(tm / 0.15, 0.0, 1.0))) * np.exp(-tm / 0.05)
    c = Clip(dur)
    c.put(0.0, fade(puff, 0.004, 0.05), 0.30)
    c.put(0.0, fade(fwump, 0.004, 0.05), 0.22)
    for nm, t0, g in (("A6", 0.13, 0.50), ("F#6", 0.22, 0.55), ("D6", 0.31, 0.65)):
        c.put(t0, ding(nf(nm), 0.27, 0.085, bright=0.2), g)
    return finish_sfx(c.buf, dur, "soft", fin=0.004, fout=0.08)


def sfx_splash():
    """Fell in the water: a rounded splash, a low plunge and a few droplets."""
    dur = 0.72
    n, t, u = _tu(dur)
    r = rng("splash")
    body = band_noise("splash:body", n, 500.0, 4000.0, order=3)
    body *= np.clip(t / 0.008, 0.0, 1.0) * np.exp(-t / 0.11) * (0.75 + 0.25 * np.sin(TAU * 27.0 * t + 1.0))
    plunge = np.sin(chirp_phase(140.0 + 220.0 * np.exp(-t / 0.05))) * np.exp(-t / 0.08)
    c = Clip(dur)
    c.put(0.0, body, 1.0)
    c.put(0.0, plunge * np.clip(t / 0.004, 0.0, 1.0), 0.45)
    for k in range(10):
        t0 = 0.10 + 0.5 * (k + r.uniform(0.0, 1.0)) / 10.0
        f0 = r.uniform(500.0, 1500.0)
        c.put(t0, bloop(f0, r.uniform(1.25, 1.8), r.uniform(0.03, 0.06)),
              r.uniform(0.3, 0.7) * (1.0 - 0.06 * k))
    return finish_sfx(c.buf, dur, "normal", fin=0.003, fout=0.12)


# -- spirit hand -------------------------------------------------------------
def _shimmer(names, gap, tau, gains, trem_last):
    """A quick run of glassy notes; the last one may shimmer (tremolo)."""
    c = Clip(gap * (len(names) - 1) + 6.0 * tau)
    for i, nm in enumerate(names):
        d = ding(nf(nm), 5.0 * tau, tau * (1.0 + 0.15 * i), bright=0.18)
        if trem_last and i == len(names) - 1:
            d = d * (1.0 + 0.25 * np.sin(TAU * 16.0 * np.arange(len(d)) / SR))
        c.put(gap * i, d, gains[i])
    return c.buf


def sfx_grab():
    """The spirit takes hold: three quick rising glassy notes (A5 D6 A6) melting into
    a little shimmer of air."""
    dur = 0.32
    n, t, u = _tu(dur)
    c = Clip(dur)
    c.put(0.0, _shimmer(("A5", "D6", "A6"), 0.04, 0.085, (0.6, 0.8, 1.0), True))
    c.put(0.0, band_noise("grab", n, 2500.0, 5500.0, order=2) * np.sin(np.pi * u ** 0.5) ** 2, 0.05)
    return finish_sfx(c.buf, dur, "soft", fin=0.004, fout=0.1)


def sfx_release():
    """Letting go: the same three notes falling (A6 D6 A5), shorter and softer."""
    dur = 0.25
    c = Clip(dur)
    c.put(0.0, _shimmer(("A6", "D6", "A5"), 0.045, 0.05, (0.6, 0.75, 0.9), False))
    return finish_sfx(c.buf, dur, "quiet", fin=0.004, fout=0.08)


def sfx_stone_tick():
    """A rune stone passes one grid step: stony click with a faint A5 glow in it."""
    dur = 0.07
    n, t, u = _tu(dur)
    x = click("stone_tick", dur, [(1250.0, 0.8, 0.005), (2380.0, 0.4, 0.003), (610.0, 0.5, 0.009)],
              noise=0.35, band=(900.0, 4500.0), ntau=0.004)
    x += 0.6 * np.sin(TAU * nf("A5") * t) * np.exp(-t / 0.030)
    return finish_sfx(x, dur, "quiet", fin=0.001, fout=0.02, ceil=0.58)     # it repeats quickly


def sfx_stone_stop():
    """The stone settles into place: soft thud, then a small ping (A5 with a hint of E6)."""
    dur = 0.36
    m, tm, um = _tu(0.2)
    thud = np.sin(chirp_phase(115.0 + 90.0 * np.exp(-tm / 0.014))) * np.exp(-tm / 0.04)
    thud += 0.5 * np.sin(TAU * 340.0 * tm) * np.exp(-tm / 0.02)
    thud += 0.3 * band_noise("stone_stop", m, 400.0, 2200.0) * np.exp(-tm / 0.007)
    c = Clip(dur)
    c.put(0.0, fade(thud, 0.0015, 0.04), 0.6)
    c.put(0.035, ding(nf("A5"), 0.32, 0.11, bright=0.2), 0.5)
    c.put(0.035, ding(nf("E6"), 0.25, 0.07, bright=0.1), 0.15)
    return finish_sfx(c.buf, dur, "soft", fin=0.002, fout=0.1)


def sfx_blocked():
    """Something is in the way: a dull, muted knock with a small rebound."""
    dur = 0.16

    def knock(tag, d):
        n, t, u = _tu(d)
        # the modes start out of phase with each other, which keeps the peak low
        x = np.zeros(n)
        for f, amp, tau, phase in ((210.0, 0.4, 0.030, 0.0), (455.0, 1.0, 0.030, 1.9),
                                   (720.0, 0.7, 0.018, 3.6), (1010.0, 0.3, 0.010, 5.1)):
            x += amp * np.sin(TAU * f * t + phase) * np.exp(-t / tau)
        x += 0.4 * band_noise(tag, n, 350.0, 1800.0) * np.exp(-t / 0.008)
        return fade(x, 0.0015, 0.02)

    c = Clip(dur)
    c.put(0.0, knock("blocked1", 0.09), 1.0)
    c.put(0.075, knock("blocked2", 0.08), 0.4)
    return finish_sfx(padded_filter(c.buf, hi=2200.0, order=3), dur, "quiet", fin=0.002, fout=0.03)


# -- mechanisms --------------------------------------------------------------
def sfx_plate_on():
    """Pressure plate goes down: a light click, then a lower 'tock' (B4 over B3)."""
    dur = 0.11
    n, t, u = _tu(dur)
    x = click("plate_on", dur, [(1450.0, 0.6, 0.004), (760.0, 0.5, 0.008)], noise=0.4,
              band=(1200.0, 4500.0))
    t2 = np.maximum(t - 0.028, 0.0)
    x += np.clip(t2 / 0.0015, 0.0, 1.0) * (np.sin(TAU * nf("B4") * t2) * np.exp(-t2 / 0.02)
                                           + 0.6 * np.sin(TAU * nf("B3") * t2) * np.exp(-t2 / 0.026))
    return finish_sfx(x, dur, "quiet", fin=0.001, fout=0.03)


def sfx_plate_off():
    """Pressure plate comes back up: a low tick, then a lighter, higher one (E5)."""
    dur = 0.1
    n, t, u = _tu(dur)
    x = 0.6 * np.sin(TAU * nf("B3") * t) * np.exp(-t / 0.012)
    x += 0.3 * band_noise("plate_off", n, 1200.0, 4500.0) * np.exp(-t / 0.004)
    t2 = np.maximum(t - 0.024, 0.0)
    x += np.clip(t2 / 0.0015, 0.0, 1.0) * (np.sin(TAU * nf("E5") * t2) * np.exp(-t2 / 0.014)
                                           + 0.3 * np.sin(TAU * nf("E6") * t2) * np.exp(-t2 / 0.007))
    return finish_sfx(x, dur, "quiet", fin=0.001, fout=0.025)


def sfx_gate():
    """A stone pillar rumbles up or down: low rumble and gritty stick-slip grinding,
    then a soft stop."""
    dur = 0.62
    n, t, u = _tu(dur)
    move = np.sin(0.5 * np.pi * np.clip(u / 0.07, 0.0, 1.0) * np.clip((0.84 - u) / 0.05, 0.0, 1.0)) ** 2
    grind = (0.5 + 0.5 * np.sin(chirp_phase(31.0 + 5.0 * np.sin(TAU * 2.2 * t)))) ** 2
    x = 0.35 * band_noise("gate:low", n, 80.0, 330.0) * move
    x += 0.75 * band_noise("gate:grit", n, 330.0, 1300.0, order=2) * move * (0.35 + 0.65 * grind)
    x += 0.15 * band_noise("gate:dust", n, 1300.0, 3200.0, order=2) * move * grind
    m, tm, um = _tu(0.1)
    stop = np.sin(chirp_phase(95.0 + 70.0 * np.exp(-tm / 0.02))) * np.exp(-tm / 0.045)
    stop += 0.5 * np.sin(TAU * 310.0 * tm) * np.exp(-tm / 0.02)
    c = Clip(dur)
    c.put(0.0, x)
    c.put(0.515, fade(stop, 0.002, 0.03), 0.8)
    return finish_sfx(c.buf, dur, "soft", fin=0.02, fout=0.05)


def sfx_bridge():
    """A wooden bridge turns: a short stick-slip creak that rises a little, then the
    clunk of it dropping into its new position."""
    dur = 0.52
    m, tm, um = _tu(0.37)
    turn = np.sin(np.pi * um) ** 0.6
    f = 290.0 * (1.0 + 0.22 * um + 0.05 * np.sin(TAU * 7.0 * tm))
    ph = chirp_phase(f)
    creak = sum(a * np.sin(k * ph + 0.9 * k * k) for k, a in enumerate([1.0, 0.5, 0.36, 0.22, 0.12, 0.06], 1))
    creak *= (0.5 + 0.5 * np.sin(chirp_phase(21.0 + 22.0 * um))) ** 2
    wood = band_noise("bridge:wood", m, 220.0, 1100.0, order=2) * (0.6 + 0.4 * np.sin(TAU * 17.0 * tm))
    k, tk, uk = _tu(0.13)
    clunk = 0.35 * band_noise("bridge:clunk", k, 500.0, 3000.0) * np.exp(-tk / 0.005)
    for fm, amp, tau in ((215.0, 0.6, 0.030), (560.0, 0.8, 0.016), (1130.0, 0.35, 0.008)):
        clunk += amp * np.sin(TAU * fm * tk) * np.exp(-tk / tau)
    c = Clip(dur)
    c.put(0.0, (0.6 * creak + 0.5 * wood) * turn)
    c.put(0.385, fade(clunk, 0.001, 0.03), 0.6)
    return finish_sfx(c.buf, dur, "soft", fin=0.015, fout=0.04)


def sfx_mirror():
    """A mirror turns: one glassy 'ting' on A6 - a slowly beating pair with a few
    inharmonic glass partials above it."""
    dur = 0.45
    n, t, u = _tu(dur)
    f = nf("A6")
    x = (0.7 * np.sin(TAU * (f - 1.6) * t) + 0.3 * np.sin(TAU * (f + 1.6) * t)) * np.exp(-t / 0.16)
    x += 0.22 * np.sin(TAU * nf("E7") * t) * np.exp(-t / 0.10)
    x += 0.30 * np.sin(TAU * 2.76 * f * t) * np.exp(-t / 0.06)
    x += 0.10 * np.sin(TAU * 4.6 * f * t) * np.exp(-t / 0.02)
    x += 0.2 * band_noise("mirror", n, 2500.0, 6000.0) * np.exp(-t / 0.002)
    return finish_sfx(x, dur, "normal", fin=0.001, fout=0.12)


def sfx_beam_on():
    """A light crystal lights up: a D major chord swells in, every note shimmering at
    its own rate, with three small sparkles as it reaches full glow."""
    dur = 0.85
    n, t, u = _tu(dur)
    swell = np.sin(0.5 * np.pi * np.clip(u / 0.6, 0.0, 1.0)) ** 2 * np.clip((1.0 - u) / 0.28, 0.0, 1.0) ** 1.5
    x = np.zeros(n)
    for i, (nm, g) in enumerate((("D5", 0.7), ("A5", 0.8), ("D6", 1.0), ("F#6", 0.7), ("A6", 0.4))):
        f = nf(nm)
        trem = 1.0 + (0.12 + 0.05 * i) * np.sin(TAU * (9.0 + 1.7 * i) * t + i)
        up, down = f * 2.0 ** (4.0 / 1200.0), f * 2.0 ** (-4.0 / 1200.0)       # a slowly beating pair
        x += g * trem * (np.sin(TAU * up * t) + np.sin(TAU * down * t) + 0.15 * np.sin(TAU * 2.0 * f * t))
    c = Clip(dur)
    c.put(0.0, x * swell, 0.25)
    c.put(0.0, band_noise("beam_on", n, 2500.0, 5500.0, order=2) * swell, 0.03)
    for nm, t0 in (("A6", 0.42), ("D7", 0.50), ("F#7", 0.58)):
        c.put(t0, ding(nf(nm), 0.2, 0.06, bright=0.1), 0.25)
    return finish_sfx(c.reverb("beam_on", wet=0.12, rt60=0.7), dur, "normal", fin=0.02, fout=0.2)


def sfx_beam_off():
    """The light goes out: the same chord fading top-down with a slight sag in pitch."""
    dur = 0.36
    n, t, u = _tu(dur)
    bend = 2.0 ** (-1.2 * u ** 2 / 12.0)
    x = np.zeros(n)
    for nm, g, tau in (("D5", 0.8, 0.14), ("A5", 0.9, 0.11), ("D6", 1.0, 0.085), ("F#6", 0.5, 0.06)):
        ph = chirp_phase(nf(nm) * bend)
        x += g * (np.sin(ph) + 0.12 * np.sin(2 * ph)) * np.exp(-t / tau)
    x *= 1.0 + 0.15 * np.sin(TAU * 11.0 * t)
    return finish_sfx(x, dur, "soft", fin=0.01, fout=0.1)


def sfx_water():
    """The water level rises or falls: a slow wash of noise that swells and ebbs, full
    of little gurgling bubbles."""
    dur = 1.25
    n, t, u = _tu(dur)
    r = rng("water")
    swell = np.sin(np.pi * u ** 0.8) ** 1.2
    fc = 500.0 * 3.0 ** np.sin(np.pi * u)
    c = Clip(dur)
    c.put(0.0, swept_noise("water:wash", n, fc, 300.0, 2800.0, bands=7) * swell
          * (0.8 + 0.2 * np.sin(TAU * 6.0 * t)), 0.5)
    c.put(0.0, band_noise("water:low", n, 100.0, 350.0) * swell, 0.35)
    for k in range(36):
        t0 = 0.08 + 1.0 * (k + r.uniform(0.0, 1.0)) / 36.0
        f0 = r.uniform(320.0, 950.0)
        w = float(np.sin(np.pi * min(1.0, t0 / dur)) ** 0.7)
        c.put(t0, bloop(f0, r.uniform(1.2, 1.7), r.uniform(0.03, 0.07)),
              r.uniform(0.3, 0.9) * (0.3 + 0.7 * w) * (300.0 / f0 + 0.6))
    return finish_sfx(c.buf, dur, "normal", fin=0.05, fout=0.2)


def sfx_freeze():
    """A critter is caught in a light bubble: a bubbly pop-in glide, then the bubble
    rings (E6 with B6) with a fast wobble."""
    dur = 0.42
    ring = ding(nf("E6"), 0.34, 0.11, bright=0.2)
    ring = ring * (1.0 + 0.3 * np.sin(TAU * 19.0 * np.arange(len(ring)) / SR))
    c = Clip(dur)
    c.put(0.0, bloop(300.0, 3.4, 0.075), 0.9)
    c.put(0.06, ring, 0.8)
    c.put(0.06, ding(nf("B6"), 0.28, 0.07, bright=0.1), 0.3)
    c.put(0.10, bloop(900.0, 1.5, 0.04), 0.25)
    return finish_sfx(c.buf, dur, "normal", fin=0.003, fout=0.1)


def sfx_thaw():
    """The bubble pops: a quick downward 'pip' and three tiny falling droplets."""
    dur = 0.2
    m, tm, um = _tu(0.05)
    pop = np.sin(chirp_phase(1150.0 * 0.42 ** um)) * np.sin(np.pi * um ** 0.5) ** 1.2
    pop += 0.4 * band_noise("thaw", m, 1200.0, 5000.0) * np.exp(-tm / 0.003)
    c = Clip(dur)
    c.put(0.0, fade(pop, 0.001, 0.01), 1.0)
    for nm, t0, g in (("B6", 0.045, 0.30), ("A6", 0.075, 0.26), ("F#6", 0.11, 0.22)):
        c.put(t0, ding(nf(nm), 0.08, 0.025, bright=0.1), g)
    return finish_sfx(c.buf, dur, "soft", fin=0.002, fout=0.04)


# -- rewards -----------------------------------------------------------------
def sfx_dew():
    """A dew drop collected: the drop's 'blip', then a sparkly pluck on D6 with its
    fifth and octave.  (The game pitch-shifts this for the 1st / 2nd / 3rd drop.)"""
    dur = 0.4
    c = Clip(dur)
    c.put(0.0, bloop(950.0, 1.9, 0.035), 0.45)
    c.put(0.028, ding(nf("D6"), 0.37, 0.11, bright=0.3), 1.0)
    c.put(0.028, ding(nf("A6"), 0.30, 0.07, bright=0.12), 0.3)
    c.put(0.085, ding(nf("D7"), 0.20, 0.05, bright=0.08), 0.22)
    c.put(0.14, ding(nf("A7"), 0.12, 0.035, bright=0.0), 0.09)
    return finish_sfx(c.buf, dur, "normal", fin=0.002, fout=0.12)


def sfx_lantern():
    """The star lantern catches fire and blooms: a soft 'fwoom', a warm harp arpeggio
    rising through D major from D4 to A6, and a shimmering chord with a few sparkles
    drifting off the top."""
    dur = 2.25
    c = Clip(dur + 0.6)
    m, tm, um = _tu(0.4)
    c.put(0.0, band_noise("lantern:fire", m, 250.0, 1600.0, order=2) * np.sin(np.pi * um ** 0.45) ** 2, 0.10)
    c.put(0.0, np.sin(chirp_phase(140.0 * 2.2 ** um)) * np.sin(np.pi * um ** 0.5) ** 2, 0.12)
    names = ["D4", "A4", "D5", "F#5", "A5", "D6", "F#6", "A6"]
    for i, nm in enumerate(names):
        c.put(0.14 + 0.105 * i, v_harp(midi(nm), 0.9), 0.30 + 0.02 * i)
        c.put(0.14 + 0.105 * i, v_celesta(midi(nm) + 12, 0), 0.07 + 0.01 * i)
    top = 0.14 + 0.105 * len(names)
    for nm, g in (("D7", 0.20), ("A6", 0.14), ("F#6", 0.12)):       # the bloom
        d = v_bell(midi(nm), 0)
        c.put(top, d * (1.0 + 0.25 * np.sin(TAU * 11.0 * np.arange(len(d)) / SR)), g)
    for nm in ("D4", "A4", "F#5"):
        c.put(0.14, v_pad(midi(nm), 1.5), 0.05)
    c.put(0.14, v_softbass(midi("D3"), 1.4), 0.12)
    r = rng("lantern")
    pool = ["A6", "B6", "D7", "E7", "F#7"]
    for k in range(9):
        t0 = top + 0.07 + 0.075 * k + r.uniform(0.0, 0.03)
        c.put(t0, ding(nf(pool[int(r.integers(len(pool)))]), 0.16, 0.045, bright=0.05), 0.085 - 0.006 * k)
    return finish_sfx(c.reverb("lantern", wet=0.2, rt60=1.2), dur, "full", fin=0.01, fout=0.5)


def sfx_win():
    """Level complete: a short, happy pentatonic phrase for flute and celesta
    (A D F# | E D B | A B D E | F# -> D) over harp chords D - Em7 - A7sus - D; it ends
    resolved on the tonic with a little bell arpeggio."""
    step, dur = 0.125, 3.0
    lead = [(0, 1, "A5"), (1, 1, "D6"), (2, 2, "F#6"), (4, 1, "E6"), (5, 1, "D6"), (6, 2, "B5"),
            (8, 1, "A5"), (9, 1, "B5"), (10, 1, "D6"), (11, 1, "E6"), (12, 2, "F#6"), (14, 7, "D6")]
    chords = [(0, 4, ["D4", "F#4", "A4"]), (4, 4, ["E4", "G4", "B4", "D5"]),
              (8, 4, ["A3", "E4", "G4", "D5"]), (12, 2, ["D4", "A4", "D5"]),
              (14, 8, ["D3", "A3", "D4", "F#4", "A4"])]
    bass = [(0, 4, "D3"), (4, 4, "E3"), (8, 4, "A2"), (12, 9, "D3")]
    c = Clip(dur + 0.6)
    c.play(step, v_flute, lead, 0.38, art=0.9)
    c.play(step, v_celesta, lead, 0.22)
    for t, ln, names in chords:
        for i, nm in enumerate(names):
            c.put(t * step + 0.018 * i, v_harp(midi(nm), ln * step), 0.13)       # rolled
            c.put(t * step, v_pad(midi(nm), ln * step * 0.9), 0.03)
    c.play(step, v_softbass, bass, 0.15)
    for i, (nm, g) in enumerate((("D6", 1.0), ("F#6", 0.8), ("A6", 0.7), ("D7", 0.6))):
        c.put((14 + i) * step, v_bell(midi(nm), 0), 0.10 * g)
    return finish_sfx(c.reverb("win", wet=0.18, rt60=1.0), dur, "full", fin=0.004, fout=0.35)


def sfx_finale():
    """The last, big lantern: the lantern motif (F#. E D A | B. A F#) as a warm
    fanfare - soft horns an octave below a flute-and-celesta lead, rolled harp
    chords, bass, a few soft drum strokes - then a rising G - A7sus line that lands on
    a long D major chord with bells."""
    step, dur = 0.082, 5.7
    lead = [(0, 6, "F#5"), (6, 2, "E5"), (8, 4, "D5"), (12, 4, "A5"),
            (16, 6, "B5"), (22, 2, "A5"), (24, 8, "F#5"),
            (32, 4, "G5"), (36, 4, "B5"), (40, 4, "D6"), (44, 4, "E6"),
            (48, 4, "F#6"), (52, 15, "D6")]
    harmony = [(0, 6, "D5"), (8, 4, "A4"), (12, 4, "F#5"), (16, 6, "F#5"), (24, 8, "D5"),
               (32, 4, "D5"), (36, 4, "G5"), (40, 4, "B5"), (44, 4, "B5"),
               (48, 4, "A5"), (52, 15, "A5"), (52, 15, "F#5")]
    chords = [(0, 16, ["D3", "A3", "D4", "F#4"]), (16, 16, ["B2", "F#3", "B3", "D4"]),
              (32, 8, ["G2", "D3", "G3", "B3"]), (40, 8, ["A2", "E3", "G3", "B3", "D4"]),
              (48, 19, ["D3", "A3", "D4", "F#4", "A4"])]
    bass = [(0, 15, "D3"), (16, 15, "B2"), (32, 7, "G2"), (40, 7, "A2"), (48, 19, "D3"), (48, 19, "D2")]
    bells = [(24, "F#6", 0.5), (48, "D6", 1.0), (49, "F#6", 0.9), (50, "A6", 0.9), (52, "D7", 1.0),
             (54, "A6", 0.6), (56, "F#6", 0.5), (58, "D7", 0.5)]
    kicks = [(0, 0.8), (16, 0.7), (32, 0.8), (40, 0.8), (48, 1.2)]
    c = Clip(dur + 0.6)
    c.play(step, v_brass, lead, 0.32, transpose=-12)
    c.play(step, v_brass, harmony, 0.14, transpose=-12)
    c.play(step, v_flute, lead, 0.27)
    c.play(step, v_celesta, lead, 0.17)
    for t, ln, names in chords:
        for i, nm in enumerate(names):
            c.put(t * step + 0.02 * i, v_harp(midi(nm), ln * step), 0.11)        # rolled
            c.put(t * step, v_epiano(midi(nm), ln * step), 0.05)
            c.put(t * step, v_pad(midi(nm), ln * step * 0.9), 0.03)
    c.play(step, v_bass, bass, 0.16, art=0.9)
    for t, nm, g in bells:
        c.put(t * step, v_bell(midi(nm), 0), 0.10 * g)
    for t, g in kicks:
        c.put(t * step, p_kick(), 0.18 * g)
    # a soft breath of air swelling into the final chord instead of a cymbal crash
    m, tm, um = _tu(10 * step)
    air = band_noise("finale:air", m, 1500.0, 5000.0, order=2) * um ** 2 * np.clip((1.0 - um) / 0.08, 0.0, 1.0)
    c.put(39 * step, air, 0.035)
    return finish_sfx(c.reverb("finale", wet=0.18, rt60=1.1), dur, "full", fin=0.004, fout=0.4, limit=True)


def sfx_star():
    """One counting ping for the results screen: a bright A6 ding with a touch of its
    fifth above and a warm octave below."""
    dur = 0.42
    n, t, u = _tu(dur)
    f = nf("A6")
    c = Clip(dur)
    c.put(0.0, ding(f, dur, 0.13, bright=0.26))
    c.put(0.0, 0.2 * np.sin(TAU * 0.5 * f * t) * np.exp(-t / 0.10))
    c.put(0.0, ding(nf("E7"), 0.2, 0.05, bright=0.05), 0.2)
    c.put(0.06, ding(nf("A7"), 0.12, 0.03, bright=0.0), 0.1)
    return finish_sfx(c.buf, dur, "normal", fin=0.002, fout=0.12)


def sfx_hint():
    """Soft question: two celesta-like notes rising a fifth, A5 -> E6.  The second one
    starts slightly flat and leans upward, and E (the second degree of D) leaves the
    phrase open - 'hm?'."""
    dur = 0.62
    m, tm, um = _tu(0.44)
    ph = chirp_phase(nf("E6") * 2.0 ** (-0.35 * np.exp(-tm / 0.05) / 12.0))
    y = (np.sin(ph) + 0.22 * np.sin(2 * ph) * np.exp(-tm / 0.09)
         + 0.07 * np.sin(3 * ph) * np.exp(-tm / 0.05)) * np.exp(-tm / 0.17)
    c = Clip(dur)
    c.put(0.0, ding(nf("A5"), 0.3, 0.12, bright=0.25, a=0.006), 0.85)
    c.put(0.17, fade(y, 0.006, 0.02), 1.0)
    return finish_sfx(c.buf, dur, "normal", fin=0.003, fout=0.15)


SFX = {
    "tap": sfx_tap, "page": sfx_page, "locked": sfx_locked,
    "step_a": sfx_step_a, "step_b": sfx_step_b, "jump": sfx_jump, "land": sfx_land,
    "poof": sfx_poof, "splash": sfx_splash, "spring": sfx_spring, "portal": sfx_portal,
    "grab": sfx_grab, "release": sfx_release, "stone_tick": sfx_stone_tick,
    "stone_stop": sfx_stone_stop, "blocked": sfx_blocked,
    "plate_on": sfx_plate_on, "plate_off": sfx_plate_off, "gate": sfx_gate, "bridge": sfx_bridge,
    "mirror": sfx_mirror, "beam_on": sfx_beam_on, "beam_off": sfx_beam_off, "water": sfx_water,
    "freeze": sfx_freeze, "thaw": sfx_thaw,
    "dew": sfx_dew, "lantern": sfx_lantern, "win": sfx_win, "star": sfx_star, "hint": sfx_hint,
    "finale": sfx_finale,
}
assert set(SFX) == set(SFX_SPEC)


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
    loud = {}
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
        # loudness order: frequent sounds well below the rewards, rewards the fullest of all
        freq = max(loud[n] for n in SFX_FREQUENT)
        rew = min(loud[n] for n in SFX_REWARD)
        rest = max(v for n, v in loud.items() if n not in SFX_REWARD)
        order_ok = freq <= 0.7 * rew and rest <= rew
        ok &= order_ok
        print(f"loudness order: loudest frequent effect {freq:.3f} ({db(freq / rew):+.1f} dB re quietest "
              f"reward {rew:.3f}); loudest other effect {rest:.3f}  ->  {'PASS' if order_ok else 'FAIL'}")
    return ok


def check_music(sources=None):
    ok = True
    print("\nMUSIC LOOPS  (assets/audio/music, required: 32000 Hz stereo Ogg Vorbis, peak <= "
          f"{PEAK_LIMIT}, RMS {MUSIC_RMS_RANGE[0]}-{MUSIC_RMS_RANGE[1]}, loudness index "
          f"{MUSIC_LOUD_RANGE[0]}-{MUSIC_LOUD_RANGE[1]}, {MUSIC_DUR_RANGE[0]:.0f}-{MUSIC_DUR_RANGE[1]:.0f} s, "
          f"<= {MUSIC_SIZE_KB:.0f} KB, <= {100 * MUSIC_HF_LIMIT:.1f}% energy above 6 kHz, exact length, "
          "seamless wrap)")
    hdr = (f"{'file':<12}{'dur(s)':>8}{'rate':>7}{'ch':>3}{'peak':>7}{'rms':>7}{'loud':>7}{'KB':>7}"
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
            extra.append(f"  {p.name:<11} codec SNR {snr:5.1f} dB | best alignment lag {best:+d} | "
                         f"codec error at loop point = {edge / max(rms(err), 1e-12):4.2f} x track average "
                         f"(other bar lines: {min(lines) / rms(err):4.2f}-{max(lines) / rms(err):4.2f} x) | "
                         f"source wrap jump {src_jump:.5f} | source peak {peak(src):.3f}")
        ok &= not errs
        print(f"{p.name:<12}{n / sr:>8.3f}{sr:>7d}{ch:>3d}{pk:>7.3f}{rm:>7.3f}{ld:>7.3f}{size:>7.1f}"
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
