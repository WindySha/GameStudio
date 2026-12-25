#!/usr/bin/env python3
# -*- coding: utf-8 -*-
# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy==2.5.4", "soundfile==0.14.0"]
# ///
"""
gen_audio.py - procedural audio for 泡泡小鲸 (Bubble Whale), a gentle bubble shooter
for 4-10 year olds.  噗噗 (Pupu), a little whale, blows bubbles under a fairy-tale sea.
Two modes: the calm single-player "Little Adventure" (no failure, no timer) and the
livelier "Bubble Battle" against a friendly computer sea creature.

Run from the project root (system python has no numpy, so use uv):

    uv run --with numpy==2.5.4 --with soundfile==0.14.0 python tools/gen_audio.py

    ... tools/gen_audio.py --check    # only verify the files already on disk
    ... tools/gen_audio.py -v         # also print mix / composition diagnostics

(`uv run tools/gen_audio.py` does the same thing through the inline metadata above.)

Output (relative to the project root = parent of this script's directory):
    assets/audio/sfx/*.wav     21 effects, 16-bit mono PCM, 32000 Hz
    assets/audio/music/*.ogg   3 loops, Ogg Vorbis stereo, 32000 Hz, seamless

Everything is synthesised from scratch with numpy (additive synthesis, filtered
noise, a small convolution reverb).  All tunes are original compositions written
for this game as note-name melodies over common chord progressions.

Music
  title      D major, 4/4, 76 BPM, 16 bars    music box over harp, a flute in the middle,
                                              far-off "whale song" glides; states the theme
  adventure  G major, 4/4, 91 BPM, 24 bars    thumb piano and flute take turns over a sparse
                                              marimba figure and rolled harp chords
  battle     D major, 4/4, 133 BPM, 32 bars   xylophone tune over a hopping mallet bass and
                                              off-beat marimba; a low reed (the rival) answers
  The "Pupu motif" that opens the title theme is two bars of pentatonic melody: scale
  degrees 3 3 6 5 2 | 1 1 5 3 (in D: F# F# B A E | D D A F#).  Each bar starts with
  the same note twice, two quick eighths - "pu-pu" - then leaps up a fourth or fifth
  like a rising bubble and floats back down (eighth eighth dotted-quarter eighth
  quarter | eighth eighth dotted-quarter dotted-quarter); the second bar answers the
  first from a little lower down.  `adventure` quotes it in G in its last section,
  `battle` plays it at double speed in its third section (and the rival copies the
  "pu-pu" pick-up), the `win` jingle is the whole motif with a rising ending, the
  `again` jingle is its first bar turning upwards, and the `warn` effect is its
  F# -> B leap.

Design notes
  * The mood is warm and bubbly: major keys only, melodies with gaps in them, no loud
    drums, nothing tense or sad.  `again` (heard after a lost round) rises to the
    high tonic - an invitation, not a consolation.
  * Timbres are deliberately soft: sine/triangle-like voices with a handful of
    quickly fading harmonics, nothing synthesised above 9 kHz, gentle percussion.
  * Every loop uses a scale that contains D E F# A B (D major pentatonic).  The
    pitched effects use only those five notes (the two jingles add G and C# in their
    harmony), so an effect never clashes with whichever loop is playing.
  * `pop` has its pitch at D5 (587.33 Hz).  The game replays it with pitch_scale
    1, 9/8, 5/4, 3/2, 5/3, 2, 9/4, 5/2 for chain pops (D major pentatonic upwards), so
    it is short, has almost no tail and is band-limited so that even 2.4x faster it
    has nothing above 9 kHz.  `drop` (0.8-1.5x) and `star` (1 / 1.12 / 1.26x = D E F#)
    are band-limited for their own ranges in the same way.
  * Music loops are rendered on a circular timeline: every note tail, echo and the
    reverb wrap around the loop length, so the end flows into the start exactly.
    Loop length = samples-per-16th x steps-per-bar x bars (always a whole number).
    The player only has to set `loop = true` on the stream.
  * Sound effects start and end on an exact zero sample and are normalised by
    short-term A-weighted loudness into level classes (SFX_LEVELS): quiet (tap,
    shoot, bounce, snap, pop, drop, swap, tick) < soft < normal (the rewards and the
    warning) < full (win).  Frequent sounds sit well below the reward sounds.
  * Music is normalised quieter (RMS about 0.11-0.13, peaks under 0.8) so effects
    stay on top; the adventure loop sits a touch below the other two.
  * --check re-reads every file and verifies format, duration, peak, loudness
    window, brightness, the loudness order of the effects, the pitch of `pop`, `star`
    and `tick`, the pitch-shift headroom, the scale of the tonal effects and, for the
    loops, exact length, tempo window, size budget, scale and a seamless wrap; it
    exits non-zero if anything fails.

The script is deterministic: a fixed seed drives every noise source and the Ogg
stream serial number (normally random) is rewritten to a constant, so re-running
it with the same numpy / soundfile versions reproduces byte-identical files.
(The loops are handed to the Vorbis encoder in fixed-size blocks: libsndfile
crashes when given more than about a minute of audio in one call.)

The generic synthesis / mixing / verification helpers follow the house style of
lantern_fox/tools/gen_audio.py; every tune, motif and sound design here is new.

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
SEED = 52620                    # master seed for every noise source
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
    "quiet":   (0.130, (0.100, 0.160), (0.18, 0.70)),
    "soft":    (0.185, (0.160, 0.215), (0.28, SFX_PEAK_RANGE[1])),
    "normal":  (0.235, (0.215, 0.255), (0.40, SFX_PEAK_RANGE[1])),
    "full":    (SFX_LOUD_TARGET, (0.255, 0.285), SFX_PEAK_RANGE),
}
SFX_FREQUENT = ("tap", "snap", "pop", "bounce", "tick", "shoot")   # must stay well below ...
SFX_REWARD = ("win", "star", "combo", "cancel")                     # ... these
SFX_ORDER_RATIO = 0.7           # loudest frequent effect <= this x quietest reward
# effects the game replays faster: name -> highest pitch_scale it uses
SFX_PITCH_SCALE = {"pop": 2.5, "drop": 1.5, "star": 1.26}
SFX_SHIFT_LIMIT = 0.01          # max share of energy that a shifted effect has above FMAX
# effects with one defined pitch: name -> frequency of the strongest partial (Hz)
SFX_TUNED = {"pop": 587.33, "star": 1174.66, "tick": 1174.66}
SFX_TUNE_TOL = 0.012            # relative tolerance of that frequency (about 20 cents)
SFX_POP_TAIL = 0.03             # pop: RMS of its last 30 ms relative to its peak
MUSIC_RMS_RANGE = (0.07, 0.14)
MUSIC_LOUD_TARGET = 0.093       # sqrt(RMS * A-weighted RMS) aimed at by a music loop
MUSIC_LOUD_RANGE = (0.080, 0.102)   # allowed window of that loudness index
MUSIC_SIZE_KB = 700.0           # size budget per loop
MUSIC_HF_LIMIT = 0.005          # max share of a loop's energy above 6 kHz
MUSIC_OFFSCALE_LIMIT = 0.08     # max share of a loop's tonal energy on notes outside its scale
MUSIC_CEIL = 0.80               # soft-limiter ceiling before Vorbis encoding
OGG_QUALITY = 0.3               # Vorbis quality (libsndfile compression_level = 1 - q)
OGG_SERIAL = 0x50555055         # fixed Ogg stream serial ("PUPU") -> reproducible bytes
OGG_BLOCK = 1 << 16             # frames handed to the Vorbis encoder per write call

PENTATONIC = "D E F# A B"       # the notes every pitched effect is made of
D_MAJOR = "D E F# G A B C#"
G_MAJOR = "G A B C D E F#"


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


def scale_pcs(scale: str) -> set:
    """'D E F# A B' -> set of pitch classes."""
    return {(_NOTE[s[0]] + s.count("#") - s[1:].count("b")) % 12 for s in scale.split()}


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


def v_flute(m, gate):
    """Soft flute: an almost pure tone that speaks gently, with a trace of breath and
    a slow delayed vibrato."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.19, None), (3, 0.06, None), (4, 0.025, 0.4)],
             a=0.034, r=0.11, dec=0.22, sus=0.8, vib_rate=5.0, vib_depth=0.004,
             vib_delay=0.24, fmax=6000.0, breath=0.014, breath_tag=f"flute{int(m)}")
    return _norm(x, f)


def v_ocarina(m, gate):
    """Hollow little ocarina: nearly a sine with a touch of the third harmonic, a
    quick scoop into each note and no vibrato to speak of (battle lead)."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.07, None), (3, 0.11, None), (5, 0.02, 0.2)],
             a=0.016, r=0.06, dec=0.10, sus=0.72, vib_rate=5.5, vib_depth=0.002,
             vib_delay=0.2, scoop=0.45, fmax=6000.0, breath=0.010, breath_tag=f"oca{int(m)}")
    return _norm(x, f)


def v_bassoon(m, gate):
    """Friendly low reed, round and a little comical (the rival's voice in the battle)."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.30, None), (3, 0.36, None), (4, 0.12, None),
                       (5, 0.13, 0.5), (6, 0.05, 0.3), (7, 0.05, 0.25), (9, 0.02, 0.15)],
             a=0.018, r=0.07, dec=0.10, sus=0.72, scoop=0.3, fmax=4500.0)
    return _norm(x, f, ref=261.6)


def v_horn(m, gate):
    """Soft, horn-like brass for the win jingle."""
    f = hz(m)
    x = tone(f, gate, [(1, 1.0, None), (2, 0.5, None), (3, 0.3, None), (4, 0.16, 0.5),
                       (5, 0.08, 0.3), (6, 0.04, 0.2)],
             a=0.022, r=0.10, dec=0.14, sus=0.78, vib_rate=5.5, vib_depth=0.004,
             vib_delay=0.22, fmax=6500.0)
    return _norm(x, f)


def v_whale(m, gate):
    """Far-off whale song: a pure tone that swells in while it glides up a fourth to
    its note, then hangs there with a slow, shallow vibrato (title loop)."""
    f = hz(m)
    n_gate = int(round(gate * SR))
    n = n_gate + int(0.6 * SR)
    t = np.arange(n) / SR
    g = np.clip(t / (0.5 * gate), 0.0, 1.0)
    g = g * g * (3.0 - 2.0 * g)                                    # smooth step
    fi = f * 2.0 ** (-5.0 * (1.0 - g) / 12.0)
    fi *= 1.0 + 0.005 * np.clip((t - 0.5 * gate) / 0.3, 0.0, 1.0) * np.sin(TAU * 4.3 * t)
    ph = chirp_phase(fi)
    x = np.sin(ph) + 0.16 * np.sin(2 * ph) + 0.04 * np.sin(3 * ph)
    env = np.ones(n)
    na = int(min(0.35, 0.45 * gate) * SR)
    env[:na] = 0.5 - 0.5 * np.cos(np.pi * np.arange(na) / na)
    u = (np.arange(n - n_gate) + 1.0) / (n - n_gate)
    env[n_gate:] *= (0.5 + 0.5 * np.cos(np.pi * u))
    return _norm(x * env, f, ref=261.6)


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


def v_xylo(m, gate):
    """Xylophone bar: short and bright-ish, with the instrument's tuned twelfth
    (3rd harmonic) and a quick knock; rings freely (gate ignored)."""
    f = hz(m)
    tau = float(np.clip(0.13 * (880.0 / f) ** 0.5, 0.06, 0.22))
    x = tone(f, 4.0 * tau, [(1, 1.0, None), (3, 0.28, tau * 0.3), (2, 0.08, tau * 0.5),
                            (6.3, 0.06, tau * 0.1)],
             a=0.0015, r=0.03, tau=tau, fmax=7000.0)
    return _norm(x, f, ref=880.0)


def v_mbass(m, gate):
    """Bass-marimba bar: a round thump with enough 2nd/3rd harmonic to be heard on
    small speakers; rings freely (gate ignored)."""
    f = hz(m)
    tau = float(np.clip(0.26 * (110.0 / f) ** 0.3, 0.14, 0.34))
    x = tone(f, 3.5 * tau, [(1, 1.0, None), (2, 0.55, tau * 0.6), (3, 0.28, tau * 0.4),
                            (4, 0.16, tau * 0.2), (6, 0.05, tau * 0.1)],
             a=0.003, r=0.04, tau=tau)
    return x / peak(x)


def v_harp(m, gate):
    """Plucked string with harmonics that fade faster the higher they are."""
    f = hz(m)
    tau = float(np.clip(0.65 * (220.0 / f) ** 0.4, 0.2, 0.9))
    parts = [(k, 1.0 / k ** 1.25, tau / k ** 0.8) for k in range(1, 11)]
    x = tone(f, max(gate, 0.12), parts, a=0.003, r=0.18, tau=tau)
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


def bloop(f0, ratio, dur):
    """Tiny water bubble: a sine gliding from f0 to f0 * ratio under a rounded envelope."""
    m = max(int(round(dur * SR)), 16)
    u = np.arange(m) / m
    return np.sin(chirp_phase(f0 * ratio ** u)) * np.sin(np.pi * u ** 0.6) ** 1.5


def p_kick():
    """Soft, round kick - more of a felt thump than a drum."""
    n = int(0.26 * SR)
    t = np.arange(n) / SR
    ph = chirp_phase(52.0 + 60.0 * np.exp(-t / 0.028))
    x = np.sin(ph) * np.exp(-t / 0.09) + 0.2 * np.sin(2 * ph) * np.exp(-t / 0.035)
    return _n(fade(x, 0.003, 0.04))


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


def p_bongo(f0, tag):
    """Small hand drum with a clear pitch (played in a high / low pair)."""
    n = int(0.18 * SR)
    t = np.arange(n) / SR
    ph = chirp_phase(f0 * (1.0 + 0.22 * np.exp(-t / 0.010)))
    x = np.sin(ph) * np.exp(-t / 0.055) + 0.3 * np.sin(2.14 * ph) * np.exp(-t / 0.022)
    x += 0.3 * band_noise(tag, n, 800.0, 3500.0) * np.exp(-t / 0.006)
    return _n(fade(x, 0.002, 0.04))


def p_bubble(i=0):
    """One little bubble rising: an upward 'blip' that lands on a note of the home scale."""
    top = ("D5", "A5", "F#5", "B5", "E5", "D6")[i % 6]
    return _n(bloop(nf(top) / 1.7, 1.7, 0.07 - 0.004 * (i % 3)))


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
    "title":     (6300, 16, 16),
    "adventure": (5300, 16, 24),
    "battle":    (3600, 16, 32),
}
# name -> (key / metre, steps per felt beat, scale, allowed seconds, allowed BPM)
MUSIC_INFO = {
    "title":     ("D major, 4/4", 4, D_MAJOR, (40.0, 55.0), (66.0, 88.0)),
    "adventure": ("G major, 4/4", 4, G_MAJOR, (55.0, 70.0), (84.0, 96.0)),
    "battle":    ("D major, 4/4", 4, D_MAJOR, (45.0, 60.0), (126.0, 138.0)),
}


def loop_samples(name):
    step, spb, bars = MUSIC_SPECS[name]
    return step * spb * bars


def tempo_bpm(name):
    """Felt beats per minute (quarter notes)."""
    return 60.0 * SR / (MUSIC_SPECS[name][0] * MUSIC_INFO[name][1])


class Song:
    def __init__(self, name):
        self.name = name
        self.step, self.spb, self.bars = MUSIC_SPECS[name]
        self.n = self.step * self.spb * self.bars
        self.stems: dict = {}
        self.sends: dict = {}
        self.lint: list = []
        self.log: list = []             # (stem, start step, length, midi) of every pitched note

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
        self.log.append((stem, t, ln, int(m)))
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

    def roll(self, stem, voice, segs, lo, gain, idx=(0, 2, 3, 4), spread=0.3, ln=8, pan=0.0,
             width=0.2, bars=None, min_seg=8):
        """One rolled (harp-style) chord at the start of every chord segment that lasts
        at least min_seg steps: the chosen chord tones enter `spread` steps apart."""
        for t, sl, root, iv, _ in segs:
            if not self._in(t, bars) or sl < min_seg:
                continue
            tones = chord_tones(root, iv, lo)
            for k, i in enumerate(idx):
                g = gain * (1.0 - 0.06 * k)
                p = pan + width * (2.0 * k / max(1, len(idx) - 1) - 1.0)
                self.note(stem, voice, t + k * spread, ln, tones[i], g, p)

    def bass(self, stem, voice, segs, lo, pattern, gain, bars=None, art=0.85):
        """pattern: [(offset, len, kind)], kind: R root, 3 third, 5 fifth (kept in the same
        low octave as the roots), 8 octave above the root."""
        for bar in range(self.bars):
            for off, ln, kind in pattern:
                t = bar * self.spb + off
                if not self._in(t, bars):
                    continue
                start, _, root, iv, _ = chord_at(segs, t)
                if start == t and off != 0:
                    kind = "R"          # mid-bar chord change: state the new root
                if kind == "5":
                    m = root_above((root + 7) % 12, lo)
                elif kind == "3":
                    m = root_above((root + iv[1]) % 12, lo)
                else:
                    m = root_above(root, lo) + (12 if kind == "8" else 0)
                self.note(stem, voice, t, ln, m, gain, 0.0, art)

    def bass_segs(self, stem, voice, segs, lo, gain, bars=None, art=0.95, maxlen=14):
        """One root note per chord segment (for bars whose harmony moves mid-bar)."""
        for t, ln, root, _, _ in segs:
            if self._in(t, bars):
                self.note(stem, voice, t, min(ln, maxlen), root_above(root, lo), gain, 0.0, art)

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
        pcs = scale_pcs(scale)
        for t, ln, m in events:
            bar, pos = t // self.spb + 1, t % self.spb
            _, _, root, iv, sym = chord_at(segs, t)
            if m % 12 not in pcs:
                self.lint.append(f"bar {bar} step {pos}: {_PC_NAMES[m % 12]} not in scale")
            elif pos % beat == 0 and ln >= 3 and (m - root) % 12 not in iv:
                self.lint.append(f"bar {bar} step {pos}: {_PC_NAMES[m % 12]} (len {ln}) "
                                 f"is a non-chord tone over {sym}")

    def clashes(self):
        """Arrangement lint: notes written to sound together for two steps or more a
        semitone or a minor ninth apart (the only intervals that would really grate in
        this soft style).  Shorter overlaps are just one note ringing into the next."""
        total = self.spb * self.bars
        slots: dict = {}
        for k, (_, t, ln, _) in enumerate(self.log):
            for s in range(int(np.floor(t)), int(np.ceil(t + ln))):
                slots.setdefault(s % total, []).append(k)
        found = {}
        for s in sorted(slots):
            ids = slots[s]
            for i, ka in enumerate(ids):
                sa, ta, la, ma = self.log[ka]
                for kb in ids[i + 1:]:
                    sb, tb, lb, mb = self.log[kb]
                    shared = min(ta + la, tb + lb) - max(ta, tb)
                    if abs(tb - ta) > total / 2:                 # the pair straddles the loop point
                        shared = min(min(ta, tb) + total + (la if ta < tb else lb),
                                     max(ta, tb) + (lb if ta < tb else la)) - (min(ta, tb) + total)
                    if abs(ma - mb) in (1, 13) and shared >= 2.0:
                        lo, hi = sorted(((ma, sa), (mb, sb)))
                        found.setdefault((s // self.spb + 1, lo, hi), s % self.spb)
        return [f"bar {bar} step {pos}: {sa} {_PC_NAMES[ma % 12]}{ma // 12 - 1} against "
                f"{sb} {_PC_NAMES[mb % 12]}{mb // 12 - 1}"
                for (bar, (ma, sa), (mb, sb)), pos in found.items()]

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
            cl = self.clashes()
            print(f"      semitone / minor-ninth clashes between written notes: {len(cl)}")
            for msg in cl[:20]:
                print(f"      clash: {msg}")
        return out


# --------------------------------------------------------------------------- #
# Music: three original loops
# --------------------------------------------------------------------------- #
# The Pupu motif, two bars: 3 3 6 5 2 | 1 1 5 3.  Each bar opens with the same note
# twice ("pu-pu"), leaps up like a rising bubble and floats down again; bar 2
# answers bar 1 from a little lower down.  Written here in D (title, battle).
PUPU = ["F#5:2 F#5:2 B5:6 A5:2 E5:4",
        "D5:2 D5:2 A5:6 F#5:6"]
PUPU_CHORDS = ["D:4 G:8 A:4", "Bm7"]

REST = ["r:16"]


def song_title(verbose=False):
    """Title - D major, slow and dreamy.  A music box states the theme (the Pupu motif
    and its answer) over a harp figure with gaps in it; the second time a celesta
    doubles the long notes an octave up.  In the middle four bars a flute sends up
    three-note 'bubbles' after an eighth rest, then the music box returns with the
    motif and closes on the tonic.  At the end of every phrase a far-off whale song
    glides up a fourth to its note."""
    S = Song("title")
    pa = PUPU_CHORDS + ["G:8 D:8", "Em7:8 A:8"]
    pa2 = PUPU_CHORDS + ["G:8 A:8", "D"]
    pb = ["G", "F#m7", "Em7", "A"]
    pa3 = PUPU_CHORDS + ["Em7:8 A:8", "D"]
    segs = parse_prog(pa + pa2 + pb + pa3, S.spb)
    A = PUPU + ["B5:2 B5:2 D6:4 A5:4 F#5:4",
                "E5:4 G5:4 A5:4 r:4"]
    A2 = [PUPU[0],
          "D5:2 D5:2 A5:6 D6:6",
          "B5:2 B5:2 D6:4 E6:4 C#6:4",
          "D6:10 r:6"]
    B = ["r:2 G5:2 B5:4 D6:8",
         "r:2 A5:2 C#6:4 F#5:8",
         "r:2 G5:2 B5:4 E6:8",
         "r:2 E6:2 C#6:4 A5:4 r:4"]
    A3 = PUPU + ["G5:2 G5:2 B5:4 A5:4 E5:4",
                 "D5:12 r:4"]
    ev = parse_bars(A + A2 + B + A3, S.spb)
    S.check_melody(ev, segs, D_MAJOR)
    tri = triads(segs)
    # the pad holds one chord through the motif's quick D-G-A turn
    hold = ["D:4 G:12", "Bm7"]
    pads = parse_prog(hold + pa[2:] + hold + pa2[2:] + pb + hold + pa3[2:], S.spb)

    S.stem("box", send=0.6)
    S.stem("cel", send=0.65)
    S.stem("flute", send=0.5)
    S.stem("harp", send=0.4)
    S.stem("twinkle", send=0.75)
    S.stem("pad", send=0.5)
    S.stem("whale", send=0.85)
    S.stem("bass", send=0.1)
    S.stem("bubbles", send=0.5)

    S.melody("box", v_musicbox, ev, gain=0.30, pan=-0.05, bars=(0, 8))
    S.melody("box", v_musicbox, ev, gain=0.28, pan=-0.05, bars=(12, 16))
    S.echo("box", 3, level=0.12, taps=2)
    S.melody("cel", v_celesta, ev, gain=0.085, pan=0.25, transpose=12, bars=(4, 8), minlen=4)
    S.melody("cel", v_celesta, ev, gain=0.075, pan=0.25, transpose=12, bars=(12, 16), minlen=4)
    S.melody("flute", v_flute, ev, gain=0.20, pan=0.12, bars=(8, 12), art=0.95)
    S.melody("flute", v_flute, ev, gain=0.085, pan=0.2, transpose=-12, bars=(12, 16), minlen=4, art=0.95)
    acc = [1.0, 0.75, 0.85, 0.75]
    S.arp("harp", v_harp, tri, lo=midi("D3"), pattern=[0, 2, 3, None, 4, 3, None, 1], every=2, ln=3,
          gain=0.29, pan=0.08, pan_alt=0.15, bars=(0, 8), accents=acc)
    S.arp("harp", v_harp, tri, lo=midi("D3"), pattern=[0, 2, 3, 4, 5, 4, 3, 2], every=2, ln=3,
          gain=0.25, pan=0.08, pan_alt=0.15, bars=(8, 12), accents=acc)
    S.arp("harp", v_harp, tri, lo=midi("D3"), pattern=[0, 2, 3, 4, None, 3, 4, 1], every=2, ln=3,
          gain=0.28, pan=0.08, pan_alt=0.15, bars=(12, 16), accents=acc)
    S.arp("twinkle", v_celesta, tri, lo=midi("D6"),
          pattern=[None, None, None, None, None, 2, None, None,
                   None, None, None, 1, None, None, 3, None],
          every=2, ln=2, gain=0.07, pan=0.3, pan_alt=0.25, bars=(4, 16))
    S.echo("twinkle", 3, level=0.35, taps=3)
    S.pad("pad", v_pad, rootless(pads), lo=midi("F#3"), gain=0.075, bars=(4, 16))
    for bar, off, ln, nm in ((3, 8, 8, "A4"), (7, 8, 8, "F#4"), (11, 10, 6, "E4"), (15, 6, 9, "A4")):
        S.note("whale", v_whale, bar * S.spb + off, ln, midi(nm), 0.13, pan=-0.35, art=1.0)
    S.bass_segs("bass", v_softbass, segs, lo=midi("D2"), gain=0.19)
    S.drums("bubbles", [p_bubble(i) for i in range(6)],
            ["................", "..........o.....", "................", "......o......o.."],
            gain=0.085, pan=-0.45)
    S.drums("bubbles", [p_bubble(i) for i in (3, 0, 5, 2)],
            ["................", "................", "..o.............", "................",
             "..............o.", "................", "................", "..........o....."],
            gain=0.075, pan=0.5)
    return S.render(wet=0.24, rt60=1.7, verbose=verbose)


def song_adventure(verbose=False):
    """Little Adventure - G major, unhurried.  First a thumb piano asks short questions
    and leaves the second half of each bar to a flute's answer; then they swap roles
    (flute tune in long notes, thumb piano answers); in the last eight bars a music box
    plays the Pupu motif in G with the flute holding soft long notes underneath.  A
    sparse marimba figure, rolled harp chords, pizzicato bass, a shaker every other
    beat and a few bubbles - no drums."""
    S = Song("adventure")
    pa = ["G", "Bm7", "C", "D", "G", "Em7", "C:8 D:8", "G"]
    pa2 = ["G", "Em7", "C", "D", "Em7", "C", "Am7:8 D:8", "G"]
    pb = ["G:4 C:8 D:4", "Em7", "C:8 G:8", "Am7:8 D:8", "G:4 C:8 D:4", "Em7", "C:8 D:8", "G"]
    segs = parse_prog(pa + pa2 + pb, S.spb)
    kal_call = ["G5:2 B5:2 D6:4 r:8",
                "D6:2 B5:2 A5:4 r:8",
                "E5:2 G5:2 C6:4 r:8",
                "A5:2 F#5:2 D5:4 r:8",
                "G5:2 B5:2 D6:4 r:4 B5:2 D6:2",
                "E6:2 D6:2 B5:4 r:8",
                "E5:2 G5:2 C6:4 B5:2 A5:2 F#5:4",
                "G5:8 r:8"]
    flute_answer = ["r:8 B5:2 A5:2 G5:4",
                    "r:8 F#5:8",
                    "r:8 G5:4 E5:4",
                    "r:8 A5:6 r:2",
                    "r:16",
                    "r:8 G5:4 E5:4",
                    "r:16",
                    "r:10 D5:2 G5:2 A5:2"]
    flute_tune = ["B5:4 D6:8 B5:4",
                  "G5:4 B5:8 r:4",
                  "C6:4 E6:8 C6:4",
                  "A5:4 D6:8 r:4",
                  "B5:4 E6:8 D6:4",
                  "C6:4 G5:8 r:4",
                  "A5:4 C6:4 A5:4 F#5:4",
                  "G5:10 r:6"]
    kal_answer = ["r:16", "r:12 E6:2 D6:2", "r:16", "r:12 F#5:2 A5:2",
                  "r:16", "r:12 E5:2 G5:2", "r:16", "r:10 D5:2 G5:2 A5:2"]
    motif = ["B5:2 B5:2 E6:6 D6:2 A5:4",              # the Pupu motif in G
             "G5:2 G5:2 D6:6 B5:6",
             "E6:4 C6:4 D6:4 B5:4",
             "A5:2 C6:2 E6:4 D6:4 r:4",
             "B5:2 B5:2 E6:6 D6:2 A5:4",
             "G5:2 G5:2 D6:6 B5:6",
             "C6:2 E6:2 G6:4 F#6:2 D6:2 A5:4",
             "G5:8 r:8"]
    flute_hold = ["D5:4 E5:8 D5:4", "B4:8 D5:8", "E5:8 D5:8", "C5:8 D5:8",
                  "D5:4 E5:8 D5:4", "B4:8 E5:8", "E5:8 F#5:8", "D5:8 r:8"]
    ev_kal = parse_bars(kal_call + kal_answer + REST * 8, S.spb)
    ev_answer = parse_bars(flute_answer + REST * 16, S.spb)
    ev_tune = parse_bars(REST * 8 + flute_tune + REST * 8, S.spb)
    ev_hold = parse_bars(REST * 16 + flute_hold, S.spb)
    ev_motif = parse_bars(REST * 16 + motif, S.spb)
    for ev in (ev_kal, ev_answer, ev_tune, ev_hold, ev_motif):
        S.check_melody(ev, segs, G_MAJOR)
    tri = triads(segs)

    S.stem("kal", send=0.4)
    S.stem("flute", send=0.5)
    S.stem("box", send=0.55)
    S.stem("mar", send=0.35)
    S.stem("harp", send=0.45)
    S.stem("pad", send=0.5)
    S.stem("bass", send=0.05)
    S.stem("perc", send=0.3)

    S.melody("kal", v_kalimba, ev_kal, gain=0.27, pan=-0.2, bars=(0, 8))
    S.melody("kal", v_kalimba, ev_kal, gain=0.20, pan=-0.2, bars=(8, 16))
    S.melody("kal", v_kalimba, ev_motif, gain=0.11, pan=-0.2, transpose=-12)
    S.echo("kal", 3, level=0.14, taps=2)
    S.melody("flute", v_flute, ev_answer, gain=0.15, pan=0.2, art=0.9)
    S.melody("flute", v_flute, ev_tune, gain=0.18, pan=0.1, art=0.95)
    S.melody("flute", v_flute, ev_hold, gain=0.085, pan=0.25, art=0.97)
    S.melody("box", v_musicbox, ev_motif, gain=0.26, pan=0.05)
    S.echo("box", 3, level=0.10, taps=2)
    S.arp("mar", v_marimba, tri, lo=midi("G3"), pattern=[0, None, 2, None, 1, 2, None, None], every=2,
          ln=2, gain=0.21, pan=0.22, pan_alt=0.1, bars=(0, 16), accents=[1.0, 0.8, 0.85, 0.8])
    S.arp("mar", v_marimba, tri, lo=midi("G3"), pattern=[0, None, 2, 1, None, 2, 1, None], every=2,
          ln=2, gain=0.19, pan=0.22, pan_alt=0.1, bars=(16, 24), accents=[1.0, 0.8, 0.85, 0.8])
    S.roll("harp", v_harp, tri, lo=midi("G2"), gain=0.22, idx=(0, 2, 3, 4), spread=0.35, ln=8,
           pan=-0.05, bars=(0, 16))
    S.arp("harp", v_harp, tri, lo=midi("G3"), pattern=[0, 2, 3, 4, 3, 2, 3, 2], every=2, ln=3,
          gain=0.17, pan=-0.05, pan_alt=0.15, bars=(16, 24), accents=[1.0, 0.75, 0.85, 0.75])
    S.pad("pad", v_pad, rootless(segs), lo=midi("G3"), gain=0.05, bars=(8, 24))
    S.bass("bass", v_pizz, segs, lo=midi("E2"), gain=0.30, pattern=[(0, 6, "R"), (8, 6, "5")],
           art=1.0, bars=(0, 16))
    S.bass_segs("bass", v_pizz, segs, lo=midi("E2"), gain=0.30, bars=(16, 24), art=1.0, maxlen=8)
    S.drums("perc", [p_shaker(0), p_shaker(1)],
            ["................"] * 8 + ["....o.......o..."] * 16, gain=0.16, pan=0.35)
    S.drums("perc", [p_bubble(i) for i in range(6)],
            ["................", "..............o.", "................", "......o........."],
            gain=0.08, pan=-0.5)
    S.drums("perc", [p_bubble(i) for i in (4, 1, 5)],
            ["................"] * 5 + ["..............o."] + ["................"] * 2,
            gain=0.07, pan=0.55)
    return S.render(wet=0.18, rt60=1.2, target=0.088, verbose=verbose)


def song_battle(verbose=False):
    """Bubble Battle - D major, a playful race between friends.  A xylophone tune in a
    hopping 3+3+2 rhythm over an octave-jumping mallet bass, off-beat marimba chords,
    a shaker and small hand drums; an ocarina joins it the second time round.  In the
    third section the xylophone plays the Pupu motif at double speed and a low reed -
    the rival - answers with the same 'pu-pu' pick-up; the tune then returns with a
    celesta on top.  The rival also fills the gap at the end of every section."""
    S = Song("battle")
    pa = ["D", "G", "D", "A", "D", "G", "Em7:8 A:8", "D"]
    pa2 = ["D", "G", "D", "A", "Bm", "G", "Em7:8 A:8", "D"]
    pb = PUPU_CHORDS + ["G", "A"] + PUPU_CHORDS + ["Em7:8 A:8", "A"]
    segs = parse_prog(pa + pa2 + pb + pa, S.spb)
    head = ["F#5:3 A5:3 D6:2 r:2 B5:2 A5:4",
            "B5:3 D6:3 E6:2 r:2 D6:2 B5:4",
            "A5:2 A5:2 F#5:2 A5:2 D6:4 r:4",
            "C#6:3 B5:3 A5:2 r:2 E5:2 A5:4"]
    A = head + ["F#5:3 A5:3 D6:2 r:2 B5:2 A5:4",
                "B5:3 D6:3 E6:2 r:2 G6:2 D6:4",
                "E6:2 D6:2 B5:2 G5:2 A5:2 C#6:2 E6:2 C#6:2",
                "D6:6 r:10"]
    A2 = head + ["D6:3 B5:3 F#5:2 r:2 B5:2 D6:4",
                 "G6:3 E6:3 D6:2 r:2 B5:2 D6:4",
                 "G5:2 B5:2 E6:2 D6:2 C#6:2 A5:2 E5:2 A5:2",
                 "D5:4 r:4 D6:2 r:6"]
    B = [PUPU[0],                                     # the Pupu motif, twice as fast
         "D5:2 D5:2 A5:6 F#5:2 r:4",
         "r:16",
         "r:12 E6:2 A5:2",
         PUPU[0],
         "D5:2 D5:2 A5:6 D6:2 r:4",
         "E6:2 D6:2 B5:2 G5:2 A5:2 B5:2 C#6:2 E6:2",
         "E6:4 r:12"]
    A3 = head + ["F#5:3 A5:3 D6:2 r:2 F#6:2 D6:4",
                 "B5:3 D6:3 G6:2 r:2 E6:2 D6:4",
                 "E6:2 G6:2 E6:2 B5:2 C#6:2 E6:2 A5:2 C#6:2",
                 "D6:6 r:6 D5:2 E5:2"]
    rival = (REST * 7 + ["r:8 D4:2 F#4:2 A4:4"]
             + REST * 7 + ["r:10 A4:2 F#4:2 D4:2"]
             + REST * 2 + ["G4:2 G4:2 B4:2 D5:2 B4:4 r:4",
                           "A4:2 A4:2 C#5:2 E5:2 C#5:4 r:4"]
             + REST * 3 + ["A4:2 B4:2 C#5:2 E5:2 A5:4 r:4"]
             + REST * 7 + ["r:6 D4:2 A3:2 D4:2 r:4"])
    ev = parse_bars(A + A2 + B + A3, S.spb)
    ev_rival = parse_bars(rival, S.spb)
    S.check_melody(ev, segs, D_MAJOR)
    S.check_melody(ev_rival, segs, D_MAJOR)
    tri = triads(segs)

    S.stem("xylo", send=0.3)
    S.stem("oca", send=0.4)
    S.stem("rival", send=0.3)
    S.stem("cel", send=0.5)
    S.stem("skank", send=0.3)
    S.stem("pizz", send=0.25)
    S.stem("bass", send=0.0)
    S.stem("drums", send=0.12)

    S.melody("xylo", v_xylo, ev, gain=0.26, pan=-0.1)
    S.melody("oca", v_ocarina, ev, gain=0.10, pan=0.12, art=0.8, bars=(8, 16))
    S.melody("oca", v_ocarina, ev, gain=0.12, pan=0.12, art=0.8, bars=(16, 32))
    S.melody("cel", v_celesta, ev, gain=0.065, pan=0.3, transpose=12, bars=(24, 32), minlen=2)
    S.melody("rival", v_bassoon, ev_rival, gain=0.20, pan=0.3, art=0.8)
    S.stabs("skank", v_marimba, tri, lo=midi("A3"), offsets=[2, 6, 10, 14], ln=2, gain=0.12,
            bars=(0, 16))
    S.stabs("skank", v_marimba, tri, lo=midi("A3"), offsets=[2, 10], ln=2, gain=0.12, bars=(16, 24))
    S.stabs("skank", v_marimba, tri, lo=midi("A3"), offsets=[2, 6, 10, 14], ln=2, gain=0.12,
            bars=(24, 32))
    S.stabs("pizz", v_pizzs, tri, lo=midi("A3"), offsets=[4, 12], ln=2, gain=0.17, bars=(16, 24))
    hop = [(0, 3, "R"), (4, 2, "8"), (8, 3, "5"), (12, 2, "8")]
    skip = [(0, 3, "R"), (4, 2, "R"), (6, 2, "8"), (8, 3, "5"), (12, 2, "R"), (14, 2, "5")]
    S.bass("bass", v_mbass, segs, lo=midi("D2"), gain=0.34, pattern=hop, bars=(0, 16))
    S.bass("bass", v_mbass, segs, lo=midi("D2"), gain=0.34, pattern=skip, bars=(16, 24))
    S.bass("bass", v_mbass, segs, lo=midi("D2"), gain=0.34, pattern=hop, bars=(24, 32))
    S.drums("drums", p_kick(), ["x.......x.......", "x.......x.....o."], gain=0.24)
    S.drums("drums", p_brush(), ["................"] * 4 + ["....x.......x..."] * 28, gain=0.11, pan=0.1)
    S.drums("drums", [p_shaker(0), p_shaker(1), p_shaker(2)],
            ["..o...o...o...o."] * 8 + ["o.x.o.x.o.x.o.x."] * 24, gain=0.08, pan=-0.35)
    S.drums("drums", p_bongo(330.0, "bongo:hi"), ["...x......x.....", "...x......x..x.."], gain=0.12, pan=0.35)
    S.drums("drums", p_bongo(220.0, "bongo:lo"), ["......x.........", "......x........."], gain=0.13, pan=0.25)
    S.drums("drums", p_wood(), (["................"] * 7 + ["..........x.x.xx"]), gain=0.075, pan=-0.3)
    S.drums("drums", [p_jingle(0), p_jingle(1)],
            ["................"] * 24 + ["....x.......x..."] * 8, gain=0.05, pan=0.4)
    return S.render(wet=0.13, rt60=0.9, target=0.095, verbose=verbose)


SONGS = {"title": song_title, "adventure": song_adventure, "battle": song_battle}
assert set(SONGS) == set(MUSIC_SPECS) == set(MUSIC_INFO)
for _name, _info in MUSIC_INFO.items():
    assert scale_pcs(PENTATONIC) <= scale_pcs(_info[2]), f"{_name}: scale lacks the home pentatonic"


# --------------------------------------------------------------------------- #
# Sound effects.  Pitched material uses only D E F# A B (see the design notes).
# --------------------------------------------------------------------------- #
# name -> (shortest, longest allowed duration in seconds, level class)
SFX_SPEC = {
    # UI
    "tap": (0.08, 0.12, "quiet"), "locked": (0.26, 0.40, "soft"), "hint": (0.30, 0.42, "soft"),
    # shooting
    "shoot": (0.15, 0.21, "quiet"), "bounce": (0.10, 0.14, "quiet"), "snap": (0.07, 0.11, "quiet"),
    "swap": (0.12, 0.16, "quiet"),
    # popping and falling
    "pop": (0.09, 0.12, "quiet"), "drop": (0.17, 0.23, "quiet"), "splash": (0.26, 0.36, "soft"),
    "row": (0.26, 0.35, "soft"), "helper": (0.70, 0.90, "normal"),
    # battle
    "send": (0.35, 0.46, "soft"), "warn": (0.40, 0.50, "normal"), "tick": (0.05, 0.07, "quiet"),
    "arrive": (0.35, 0.46, "soft"), "cancel": (0.30, 0.40, "normal"),
    # rewards and jingles
    "star": (0.44, 0.56, "normal"), "combo": (0.44, 0.56, "normal"),
    "win": (2.5, 3.2, "full"), "again": (2.0, 2.6, "normal"),
}
# effects made of steady notes lasting long enough to measure: name -> (scale they must stay in,
# min share of tonal energy on it).  (pop and tick are too short for this; see SFX_TUNED.)
SFX_TONAL = {
    "locked": (PENTATONIC, 0.85), "hint": (PENTATONIC, 0.85), "swap": (PENTATONIC, 0.85),
    "warn": (PENTATONIC, 0.85), "cancel": (PENTATONIC, 0.85), "star": (PENTATONIC, 0.85),
    "combo": (PENTATONIC, 0.85), "helper": (PENTATONIC, 0.85),
    "win": (D_MAJOR, 0.85), "again": (D_MAJOR, 0.85),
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


def mallet(f, dur, tau):
    """Muted low marimba-like note."""
    n, t, u = _tu(dur)
    ph = TAU * f * t
    x = (np.sin(ph) + 0.7 * np.sin(2 * ph) * np.exp(-t / (tau * 0.8))
         + 0.3 * np.sin(4 * ph) * np.exp(-t / (tau * 0.3)))
    return fade(x * np.exp(-t / tau), 0.005, 0.03)


def vibe(f, dur, tau, trem=0.0):
    """Round vibraphone-like note (the warning's voice)."""
    n, t, u = _tu(dur)
    ph = TAU * f * t
    x = (np.sin(ph) + 0.28 * np.sin(2 * ph) * np.exp(-t / (tau * 0.6))
         + 0.07 * np.sin(4 * ph) * np.exp(-t / (tau * 0.25)))
    env = np.clip(t / 0.007, 0.0, 1.0) * np.exp(-t / tau)
    if trem:
        env = env * (1.0 + trem * np.sin(TAU * 7.0 * t))
    return fade(x * env, 0.002, 0.03)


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


def finish_sfx(x, dur, level, fin=0.003, fout=0.02, ceil=None, limit=False, lp=None):
    """Trim to length, remove DC and whatever reaches past the low-pass corner (FMAX
    by default; lower for effects the game replays faster), fade both ends to exactly
    zero, then normalise to the loudness of the given level class while keeping the
    peak inside that class's peak window.
    ceil  : lower peak cap for clicks and thuds whose loudness would otherwise be
            chased with sheer peak.
    limit : for a dense ensemble, round off the few highest peaks (by at most 2 dB)
            instead of turning the whole sound down."""
    target, _, (plo, phi) = SFX_LEVELS[level]
    n = int(round(dur * SR))
    y = np.zeros(n)
    y[:min(n, len(x))] = x[:n]
    y = padded_filter(padded_filter(y, lo=40.0, order=2), hi=lp or FMAX - 500.0, order=5)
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
    """Button: a soft bubble 'plip' - a quick upward glide that lands on A5."""
    dur = 0.10
    n, t, u = _tu(dur)
    ph = chirp_phase(nf("A5") * (1.0 - 0.38 * np.exp(-t / 0.010)))
    x = np.sin(ph) * np.clip(t / 0.003, 0.0, 1.0) * np.exp(-t / 0.022)
    x += 0.12 * np.sin(2 * ph) * np.exp(-t / 0.008)
    return finish_sfx(x, dur, "quiet", fin=0.002, fout=0.03)


def sfx_locked():
    """Soft 'not yet': two muted low marimba notes falling a third, F#4 -> D4 - a
    gentle 'uh-uh', not a buzzer."""
    dur = 0.32
    c = Clip(dur)
    c.put(0.0, mallet(nf("F#4"), 0.13, 0.05), 0.9)
    c.put(0.13, mallet(nf("D4"), 0.19, 0.065), 1.0)
    return finish_sfx(c.buf, dur, "soft", fin=0.004, fout=0.05)


def sfx_hint():
    """Idle hint, 'psst, look here': two small celesta notes falling a minor third,
    A6 -> F#6 - the interval of a friendly 'yoo-hoo'."""
    dur = 0.36
    c = Clip(dur)
    c.put(0.0, ding(nf("A6"), 0.20, 0.07, bright=0.18, a=0.005), 0.8)
    c.put(0.15, ding(nf("F#6"), 0.21, 0.085, bright=0.2, a=0.005), 1.0)
    return finish_sfx(c.buf, dur, "soft", fin=0.003, fout=0.08)


# -- shooting ----------------------------------------------------------------
def sfx_shoot():
    """The whale blows a bubble: an airy 'pwoop' - a round tone gliding quickly up from
    B3 to F#5 inside a puff of air that brightens with it."""
    dur = 0.18
    n, t, u = _tu(dur)
    g = np.clip(t / 0.085, 0.0, 1.0) ** 0.75
    ph = chirp_phase(nf("B3") * (nf("F#5") / nf("B3")) ** g)
    env = np.clip(t / 0.010, 0.0, 1.0) * np.exp(-np.maximum(t - 0.05, 0.0) / 0.04)
    x = harm(ph, [1.0, 0.22, 0.07]) * env
    fc = 600.0 * (2600.0 / 600.0) ** np.clip(t / 0.10, 0.0, 1.0)
    air = swept_noise("shoot", n, fc, 500.0, 3200.0, bands=6)
    x += 0.10 * air * np.sin(np.pi * np.clip(t / 0.13, 0.0, 1.0)) ** 1.5
    return finish_sfx(x, dur, "quiet", fin=0.004, fout=0.05)


def sfx_bounce():
    """A bubble bounces off the wall: a light rubbery 'boing' - a knock, then a note
    that drops onto A4 and quivers around it, in pitch and in level, as it dies away."""
    dur = 0.12
    n, t, u = _tu(dur)
    quiver = np.sin(TAU * 38.0 * t) * np.exp(-t / 0.035)
    f = nf("A4") * (1.0 + 0.5 * np.exp(-t / 0.007)) * 2.0 ** (0.6 * quiver / 12.0)
    ph = chirp_phase(f)
    x = (np.sin(ph) + 0.35 * np.sin(2 * ph) * np.exp(-t / 0.015)
         + 0.10 * np.sin(3 * ph) * np.exp(-t / 0.008)) * np.exp(-t / 0.032)
    x *= 1.0 + 0.25 * np.cos(TAU * 38.0 * t) * np.exp(-t / 0.04)
    x += 0.25 * band_noise("bounce", n, 900.0, 3000.0) * np.exp(-t / 0.002)
    return finish_sfx(x, dur, "quiet", fin=0.0015, fout=0.04)


def sfx_snap():
    """A bubble sticks to the pile: a soft wet 'tok' that falls onto F#5 with a little
    body an octave below."""
    dur = 0.09
    n, t, u = _tu(dur)
    ph = chirp_phase(nf("F#5") * (1.0 + 0.6 * np.exp(-t / 0.005)))
    x = np.sin(ph) * np.exp(-t / 0.016)
    x += 0.45 * np.sin(TAU * nf("F#4") * t) * np.exp(-t / 0.014)
    x += 0.2 * band_noise("snap", n, 1000.0, 3500.0) * np.exp(-t / 0.002)
    return finish_sfx(x, dur, "quiet", fin=0.0015, fout=0.03, lp=5000.0)


def sfx_swap():
    """Swapping the current and the next bubble: two quick round blips, E5 then A5."""
    dur = 0.14

    def blip(f, d):
        m, tm, um = _tu(d)
        return (np.sin(TAU * f * tm) + 0.15 * np.sin(TAU * 2 * f * tm)) * np.sin(np.pi * um ** 0.5) ** 1.3

    c = Clip(dur)
    c.put(0.0, blip(nf("E5"), 0.06), 0.9)
    c.put(0.068, blip(nf("A5"), 0.07), 1.0)
    return finish_sfx(c.buf, dur, "quiet", fin=0.003, fout=0.02)


# -- popping and falling -----------------------------------------------------
def sfx_pop():
    """ONE bubble pops: a tiny click and a short round note on D5 (587.33 Hz) that
    chirps up into its pitch and is gone within a tenth of a second.  The game plays
    it up to 2.5x faster for chain pops, so it is low-passed at 3.4 kHz."""
    dur = 0.11
    n, t, u = _tu(dur)
    ph = chirp_phase(nf("D5") * (1.0 - 0.22 * np.exp(-t / 0.0035)))
    env = np.clip(t / 0.0015, 0.0, 1.0) * np.exp(-t / 0.021)
    x = (np.sin(ph) + 0.20 * np.sin(2 * ph) * np.exp(-t / 0.010)
         + 0.06 * np.sin(3 * ph) * np.exp(-t / 0.006)) * env
    x += 0.22 * band_noise("pop", n, 1100.0, 2800.0) * np.exp(-t / 0.0022)
    return finish_sfx(x, dur, "quiet", fin=0.001, fout=0.03, lp=FMAX / SFX_PITCH_SCALE["pop"] - 200.0)


def sfx_drop():
    """A loose bubble falls away: a short downward 'bloop', gliding an octave from A5
    to A4 with a slight wobble."""
    dur = 0.20
    n, t, u = _tu(dur)
    f = nf("A5") * 0.5 ** (u ** 0.85)
    ph = chirp_phase(f * (1.0 + 0.02 * np.sin(TAU * 30.0 * t)))
    x = harm(ph, [1.0, 0.15, 0.04]) * np.sin(np.pi * u ** 0.55) ** 1.4
    return finish_sfx(x, dur, "quiet", fin=0.004, fout=0.04, lp=FMAX / SFX_PITCH_SCALE["drop"] - 500.0)


def sfx_splash():
    """Fallen bubbles vanish at the bottom: a small soft splash, a few rising droplets
    and three tiny sparkles (A6 D7 F#7)."""
    dur = 0.30
    n, t, u = _tu(dur)
    r = rng("splash")
    body = band_noise("splash:body", n, 700.0, 4200.0, order=2)
    body *= np.clip(t / 0.010, 0.0, 1.0) * np.exp(-t / 0.07) * (0.8 + 0.2 * np.sin(TAU * 31.0 * t))
    c = Clip(dur)
    c.put(0.0, body, 0.35)
    for k in range(6):
        t0 = 0.02 + 0.2 * (k + r.uniform(0.0, 1.0)) / 6.0
        c.put(t0, bloop(r.uniform(700.0, 1600.0), r.uniform(1.3, 1.8), r.uniform(0.03, 0.05)),
              r.uniform(0.25, 0.5))
    for nm, t0, g in (("A6", 0.03, 0.42), ("D7", 0.08, 0.38), ("F#7", 0.13, 0.26)):
        c.put(t0, ding(nf(nm), 0.15, 0.04, bright=0.05), g)
    return finish_sfx(c.buf, dur, "soft", fin=0.003, fout=0.08)


def sfx_row():
    """A new row of bubbles slides in from the top: a soft falling 'shff', then a
    small round 'tok' (D5 over D4) as it settles."""
    dur = 0.30
    m, tm, um = _tu(0.2)
    fc = 2600.0 * (700.0 / 2600.0) ** um
    sh = swept_noise("row", m, fc, 500.0, 3200.0, bands=6) * np.sin(np.pi * um ** 0.7) ** 1.4
    tok = click("row:tok", 0.1, [(nf("D5"), 0.8, 0.014), (nf("A5"), 0.3, 0.007), (nf("D4"), 0.6, 0.022)],
                noise=0.25, band=(900.0, 3000.0))
    c = Clip(dur)
    c.put(0.0, sh, 0.30)
    c.put(0.195, tok, 1.0)
    return finish_sfx(c.buf, dur, "soft", fin=0.02, fout=0.03)


def sfx_helper():
    """A friendly helper sweeps the lowest rows away: a harp glissando up the home
    pentatonic from D5 to B6, crowned by a small bell chord (D7 A6 F#6)."""
    dur = 0.80
    names = ["D5", "E5", "F#5", "A5", "B5", "D6", "E6", "F#6", "A6", "B6"]
    c = Clip(dur + 0.5)
    for i, nm in enumerate(names):
        c.put(0.045 * i, v_harp(midi(nm), 0.5), 0.30 + 0.02 * i)
        c.put(0.045 * i, v_celesta(midi(nm), 0), 0.10)
    top = 0.045 * len(names)
    for nm, g in (("D7", 0.30), ("A6", 0.20), ("F#6", 0.16)):
        d = v_bell(midi(nm), 0)
        c.put(top, d * (1.0 + 0.2 * np.sin(TAU * 12.0 * np.arange(len(d)) / SR)), g)
    return finish_sfx(c.reverb("helper", wet=0.15, rt60=0.8), dur, "normal", fin=0.003, fout=0.25)


# -- battle ------------------------------------------------------------------
def sfx_send():
    """Sending bubbles to the other side: an upward whoosh of air with a quick run of
    sparkles on top (D6 F#6 A6 D7 F#7)."""
    dur = 0.40
    n, t, u = _tu(dur)
    fc = 500.0 * (3600.0 / 500.0) ** (u ** 0.8)
    c = Clip(dur)
    c.put(0.0, swept_noise("send", n, fc, 400.0, 4200.0, bands=8) * np.sin(np.pi * u ** 0.6) ** 1.5, 0.22)
    c.put(0.0, np.sin(chirp_phase(nf("D4") * 4.0 ** (u ** 0.9))) * np.sin(np.pi * u ** 0.6) ** 2, 0.12)
    for i, nm in enumerate(("D6", "F#6", "A6", "D7", "F#7")):
        c.put(0.06 + 0.052 * i, ding(nf(nm), 0.16, 0.045, bright=0.1), 0.26 + 0.03 * i)
    return finish_sfx(c.buf, dur, "soft", fin=0.02, fout=0.08)


def sfx_warn():
    """Bubbles are on their way: a gentle two-note 'doo-dee', F#5 -> B5 (the leap of
    the Pupu motif) on a round vibraphone-like tone - a doorbell, not an alarm."""
    dur = 0.45
    c = Clip(dur)
    c.put(0.0, vibe(nf("F#5"), 0.24, 0.10), 0.9)
    c.put(0.19, vibe(nf("B5"), 0.26, 0.12, trem=0.08), 1.0)
    return finish_sfx(c.buf, dur, "normal", fin=0.003, fout=0.08)


def sfx_tick():
    """Countdown tick (once a second during the warning): a small soft 'tk' on D6."""
    dur = 0.06
    x = click("tick", dur, [(nf("D6"), 1.0, 0.014), (nf("A6"), 0.3, 0.006), (nf("D5"), 0.5, 0.016)],
              noise=0.12, band=(1500.0, 4000.0), ntau=0.002)
    return finish_sfx(x, dur, "quiet", fin=0.001, fout=0.02)


def sfx_arrive():
    """Incoming bubbles land on the pile: a low 'blub-blub-blub' - three round bubbles
    stepping down (B3 A3 F#3), each gliding up a fourth."""
    dur = 0.40
    c = Clip(dur)
    for nm, t0, g in (("B3", 0.0, 0.9), ("A3", 0.125, 0.9), ("F#3", 0.25, 1.0)):
        m = int(0.12 * SR)
        um = np.arange(m) / m
        ph = chirp_phase(nf(nm) * (4.0 / 3.0) ** um)
        c.put(t0, harm(ph, [1.0, 0.6, 0.35, 0.15, 0.06]) * np.sin(np.pi * um ** 0.6) ** 1.5, g)
    return finish_sfx(c.buf, dur, "soft", fin=0.004, fout=0.04)


def sfx_cancel():
    """Incoming bubbles cancelled: a bright little 'ting!' - a D major chime strummed
    in a blink (F#6 A6 D7) whose top note shimmers, and two tiny sparkles."""
    dur = 0.35
    c = Clip(dur)
    for i, (nm, g, tau) in enumerate((("F#6", 0.8, 0.10), ("A6", 0.7, 0.09), ("D7", 0.6, 0.085))):
        d = ding(nf(nm), 0.33, tau, bright=0.15)
        if i == 2:
            d = d * (1.0 + 0.3 * np.sin(TAU * 17.0 * np.arange(len(d)) / SR))
        c.put(0.009 * i, d, g)
    c.put(0.07, ding(nf("F#7"), 0.12, 0.03, bright=0.0), 0.12)
    c.put(0.12, ding(nf("A7"), 0.10, 0.025, bright=0.0), 0.08)
    return finish_sfx(c.buf, dur, "normal", fin=0.001, fout=0.1)


# -- rewards and jingles -------------------------------------------------------
def sfx_star():
    """A star is earned: a bright bell ding on D6 with a warm octave below and a
    touch of A6 and D7 on top.  The game plays it at 1 / 1.12 / 1.26x for stars 1-3,
    which lands on D, E and F#."""
    dur = 0.50
    n, t, u = _tu(dur)
    f = nf("D6")
    c = Clip(dur)
    c.put(0.0, ding(f, dur, 0.15, bright=0.28))
    c.put(0.0, 0.22 * np.sin(TAU * 0.5 * f * t) * np.exp(-t / 0.12))
    c.put(0.0, ding(nf("A6"), 0.3, 0.07, bright=0.08), 0.20)
    c.put(0.05, ding(nf("D7"), 0.2, 0.05, bright=0.0), 0.14)
    return finish_sfx(c.buf, dur, "normal", fin=0.002, fout=0.15,
                      lp=FMAX / SFX_PITCH_SCALE["star"] - 600.0)


def sfx_combo():
    """Big combo cheer: four sparkling notes racing up the D major chord (D6 F#6 A6
    D7); the last one rings with a shimmer."""
    dur = 0.50
    n, t, u = _tu(dur)
    c = Clip(dur)
    for i, (nm, g) in enumerate((("D6", 0.7), ("F#6", 0.8), ("A6", 0.9), ("D7", 1.0))):
        d = ding(nf(nm), 0.3 if i < 3 else 0.3, 0.07 + 0.012 * i, bright=0.2)
        if i == 3:
            d = d * (1.0 + 0.25 * np.sin(TAU * 15.0 * np.arange(len(d)) / SR))
        c.put(0.065 * i, d, g)
        c.put(0.065 * i, bloop(nf(nm) / 1.5, 1.5, 0.03), 0.2)
    c.put(0.0, band_noise("combo", n, 2500.0, 5500.0, order=2) * np.sin(np.pi * u ** 0.5) ** 2, 0.03)
    return finish_sfx(c.buf, dur, "normal", fin=0.002, fout=0.15)


def sfx_win():
    """Round won: the whole Pupu motif (F# F# B A E | D D A F#) as a small fanfare -
    soft horn, xylophone and celesta over rolled harp chords D - G - A - Bm - A7sus -
    then up through A to a long high D on the tonic chord, with a little bell arpeggio."""
    step, dur = 0.105, 2.9
    lead = [(0, 1, "F#5"), (1, 1, "F#5"), (2, 3, "B5"), (5, 1, "A5"), (6, 2, "E5"),
            (8, 1, "D5"), (9, 1, "D5"), (10, 2, "A5"), (12, 1, "F#5"), (13, 1, "A5"), (14, 11, "D6")]
    under = [(2, 3, "D5"), (6, 2, "C#5"), (10, 2, "F#5"), (14, 11, "F#5"), (14, 11, "A5")]
    chords = [(0, 2, ["D3", "A3", "D4", "F#4"]), (2, 4, ["G3", "D4", "G4", "B4"]),
              (6, 2, ["A3", "E4", "A4", "C#5"]), (8, 4, ["B3", "F#4", "A4", "D5"]),
              (12, 2, ["A3", "E4", "G4", "D5"]), (14, 12, ["D3", "A3", "D4", "F#4", "A4"])]
    bass = [(0, 2, "D3"), (2, 4, "G2"), (6, 2, "A2"), (8, 4, "B2"), (12, 2, "A2"), (14, 12, "D3")]
    c = Clip(dur + 0.6)
    c.play(step, v_horn, lead, 0.30, art=0.88)
    c.play(step, v_horn, under, 0.13, art=0.9)
    c.play(step, v_xylo, lead, 0.20)
    c.play(step, v_celesta, lead, 0.16, transpose=12)
    for t, ln, names in chords:
        for i, nm in enumerate(names):
            c.put(t * step + 0.016 * i, v_harp(midi(nm), ln * step), 0.12)       # rolled
            c.put(t * step, v_pad(midi(nm), ln * step * 0.9), 0.03)
    c.play(step, v_softbass, bass, 0.15)
    for i, (nm, g) in enumerate((("D6", 1.0), ("F#6", 0.8), ("A6", 0.7), ("D7", 0.6))):
        c.put((14 + i) * step, v_bell(midi(nm), 0), 0.10 * g)
    c.put(0.0, p_kick(), 0.10)
    c.put(14 * step, p_kick(), 0.14)
    return finish_sfx(c.reverb("win", wet=0.18, rt60=1.0), dur, "full", fin=0.004, fout=0.35, limit=True)


def sfx_again():
    """'Let's play again': the first bar of the Pupu motif (F# F# B A) turns upwards
    instead of falling - B, then a long high D - on flute and music box over rolled
    harp chords D - G - A9sus - D.  Warm and hopeful; it rises and ends on the tonic."""
    step, dur = 0.15, 2.4
    lead = [(0, 1, "F#5"), (1, 1, "F#5"), (2, 3, "B5"), (5, 1, "A5"), (6, 2, "B5"), (8, 8, "D6")]
    chords = [(0, 2, ["D3", "A3", "D4", "F#4"]), (2, 4, ["G3", "D4", "G4", "B4"]),
              (6, 2, ["A3", "E4", "G4", "B4"]), (8, 8, ["D3", "A3", "D4", "F#4", "A4"])]
    bass = [(0, 2, "D3"), (2, 4, "G2"), (6, 2, "A2"), (8, 8, "D3")]
    c = Clip(dur + 0.6)
    c.play(step, v_flute, lead, 0.34, art=0.95)
    c.play(step, v_musicbox, lead, 0.22)
    for t, ln, names in chords:
        for i, nm in enumerate(names):
            c.put(t * step + 0.02 * i, v_harp(midi(nm), ln * step), 0.13)        # rolled
            c.put(t * step, v_pad(midi(nm), ln * step * 0.9), 0.035)
    c.play(step, v_softbass, bass, 0.14)
    for i, (nm, g) in enumerate((("F#6", 0.8), ("A6", 0.7), ("D7", 0.6))):
        c.put((8 + i) * step, v_celesta(midi(nm), 0), 0.07 * g)
    return finish_sfx(c.reverb("again", wet=0.2, rt60=1.1), dur, "normal", fin=0.004, fout=0.35,
                      limit=True)


SFX = {
    "tap": sfx_tap, "locked": sfx_locked, "hint": sfx_hint,
    "shoot": sfx_shoot, "bounce": sfx_bounce, "snap": sfx_snap, "swap": sfx_swap,
    "pop": sfx_pop, "drop": sfx_drop, "splash": sfx_splash, "row": sfx_row, "helper": sfx_helper,
    "send": sfx_send, "warn": sfx_warn, "tick": sfx_tick, "arrive": sfx_arrive, "cancel": sfx_cancel,
    "star": sfx_star, "combo": sfx_combo, "win": sfx_win, "again": sfx_again,
}
assert set(SFX) == set(SFX_SPEC)
assert set(SFX_FREQUENT) | set(SFX_REWARD) | set(SFX_PITCH_SCALE) | set(SFX_TUNED) | set(SFX_TONAL) <= set(SFX)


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


def strongest_partial(x, lo=150.0, hi=5000.0):
    """Frequency (Hz) of the strongest spectral line, read off a zero-padded FFT."""
    n = 1 << 18
    X = np.abs(np.fft.rfft(x * np.hanning(len(x)), n))
    f = np.fft.rfftfreq(n, 1.0 / SR)
    sel = (f >= lo) & (f <= hi)
    return float(f[sel][np.argmax(X[sel])])


def scale_share(x, scale, lo=100.0, hi=3600.0, tol=35.0):
    """Of the spectral energy between lo and hi that lies within `tol` cents of an
    equal-tempered note, the fraction that falls on a note of `scale`."""
    mono = x.mean(axis=1) if x.ndim == 2 else x
    P = np.abs(np.fft.rfft(mono)) ** 2
    f = np.fft.rfftfreq(len(mono), 1.0 / SR)
    sel = (f >= lo) & (f <= hi)
    m = 69.0 + 12.0 * np.log2(f[sel] / 440.0)
    near = np.round(m)
    tonal = np.abs(m - near) * 100.0 <= tol
    inside = np.isin(near.astype(int) % 12, sorted(scale_pcs(scale)))
    P = P[sel]
    return float(P[tonal & inside].sum() / P[tonal].sum())


def check_sfx():
    ok = True
    print("\nSOUND EFFECTS  (assets/audio/sfx, required: 32000 Hz mono PCM_16, first and last sample "
          f"exactly 0, <= {100 * SFX_HF_LIMIT:.0f}% energy above 6 kHz and <= {100 * SFX_TOP_LIMIT:.1f}% "
          f"above {FMAX / 1000:.0f} kHz, peak <= {PEAK_LIMIT}, and per level class:)")
    for level, (target, (llo, lhi), (plo, phi)) in SFX_LEVELS.items():
        print(f"    {level:<8} loudness {llo:.3f}-{lhi:.3f} (aim {target:.3f})   peak {plo:.2f}-{phi:.2f}")
    hdr = (f"{'file':<13}{'level':<8}{'dur(s)':>7}{'rate':>7}{'ch':>3}{'fmt':>7}{'peak':>7}{'rms':>7}"
           f"{'loudA':>7}{'x0':>4}{'xN':>4}{'centroid':>9}{'HF>6k':>7}{'>9k':>7}{'KB':>7}  status")
    print(hdr)
    print("-" * len(hdr))
    loud, data = {}, {}
    for name, (dlo, dhi, level) in SFX_SPEC.items():
        _, (llo, lhi), (plo, phi) = SFX_LEVELS[level]
        p = SFX_DIR / f"{name}.wav"
        if not p.exists():
            print(f"{name + '.wav':<13}{level:<8} MISSING")
            ok = False
            continue
        info = sf.info(str(p))
        raw, _ = sf.read(str(p), dtype="int16", always_2d=True)
        x, sr = sf.read(str(p), dtype="float64", always_2d=True)
        ch = x.shape[1]
        x = x[:, 0]
        data[name] = x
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
        if raw[0, 0] != 0 or raw[-1, 0] != 0:
            errs.append("edge-not-zero")
        if abs(float(np.mean(x))) > 2e-3:
            errs.append("dc")
        if hf > SFX_HF_LIMIT or top > SFX_TOP_LIMIT:
            errs.append("too-bright")
        ok &= not errs
        print(f"{p.name:<13}{level:<8}{dur:>7.3f}{sr:>7d}{ch:>3d}{info.subtype:>7}{pk:>7.3f}{rm:>7.3f}"
              f"{ld:>7.3f}{int(raw[0, 0]):>4d}{int(raw[-1, 0]):>4d}"
              f"{centroid(x):>9.0f}{100 * hf:>6.2f}%{100 * top:>6.2f}%{p.stat().st_size / 1024:>7.1f}  "
              f"{'PASS' if not errs else 'FAIL: ' + ','.join(errs)}")
    if len(loud) != len(SFX_SPEC):
        return False
    # loudness order: frequent sounds well below the rewards, the win jingle the fullest of all
    freq = max(loud[n] for n in SFX_FREQUENT)
    rew = min(loud[n] for n in SFX_REWARD)
    top_name = max(loud, key=loud.get)
    order_ok = freq <= SFX_ORDER_RATIO * rew and top_name == "win"
    ok &= order_ok
    print(f"loudness order: loudest frequent effect {freq:.3f} ({db(freq / rew):+.1f} dB re quietest "
          f"reward {rew:.3f}, required <= {db(SFX_ORDER_RATIO):.1f} dB); loudest file: {top_name}"
          f"  ->  {'PASS' if order_ok else 'FAIL'}")
    # the pitch the game's pitch_scale steps are built on
    for name, f0 in SFX_TUNED.items():
        f = strongest_partial(data[name])
        good = abs(f / f0 - 1.0) <= SFX_TUNE_TOL
        ok &= good
        print(f"pitch: {name} strongest partial {f:8.2f} Hz, expected {f0:8.2f} Hz "
              f"({1200.0 * np.log2(f / f0):+5.1f} cents, tolerance {1200.0 * np.log2(1 + SFX_TUNE_TOL):.0f})"
              f"  ->  {'PASS' if good else 'FAIL'}")
    # effects that are replayed faster must stay below FMAX at their highest pitch_scale
    for name, scale in SFX_PITCH_SCALE.items():
        share = hf_share(data[name], FMAX / scale)
        good = share <= SFX_SHIFT_LIMIT
        ok &= good
        print(f"pitch-shift headroom: {name} at x{scale:<4} has {100 * share:5.2f}% of its energy above "
              f"{FMAX / 1000:.0f} kHz (limit {100 * SFX_SHIFT_LIMIT:.0f}%)  ->  {'PASS' if good else 'FAIL'}")
    x = data["pop"]
    tail = rms(x[-int(0.03 * SR):]) / peak(x)
    good = tail <= SFX_POP_TAIL
    ok &= good
    print(f"pop tail: RMS of the last 30 ms = {tail:.4f} x peak (limit {SFX_POP_TAIL})"
          f"  ->  {'PASS' if good else 'FAIL'}")
    # steady-pitched effects stay on the home scale
    parts = []
    for name, (scale, need) in SFX_TONAL.items():
        share = scale_share(data[name], scale)
        good = share >= need
        ok &= good
        parts.append(f"{name} {100 * share:.0f}%{'' if good else ' FAIL'}")
    print("share of tonal energy on the home scale (D E F# A B; D major for win/again; required >= "
          f"{100 * min(v[1] for v in SFX_TONAL.values()):.0f}%): " + ", ".join(parts))
    return ok


def check_music(sources=None):
    ok = True
    print("\nMUSIC LOOPS  (assets/audio/music, required: 32000 Hz stereo Ogg Vorbis, peak <= "
          f"{PEAK_LIMIT}, RMS {MUSIC_RMS_RANGE[0]}-{MUSIC_RMS_RANGE[1]}, loudness index "
          f"{MUSIC_LOUD_RANGE[0]}-{MUSIC_LOUD_RANGE[1]}, <= {MUSIC_SIZE_KB:.0f} KB, "
          f"<= {100 * MUSIC_HF_LIMIT:.1f}% energy above 6 kHz, <= {100 * MUSIC_OFFSCALE_LIMIT:.0f}% of the "
          "tonal energy off the scale, duration and tempo inside the track's window, exact length, "
          "seamless wrap)")
    hdr = (f"{'file':<15}{'dur(s)':>8}{'rate':>7}{'ch':>3}{'peak':>7}{'rms':>7}{'loud':>7}{'KB':>7}"
           f"{'samples dec/expected':>22}{'wrap jump':>11}{'med|d|':>9}{'p95|d|':>9}"
           f"{'wrap d2':>9}{'p99.9 d2':>9}{'HF>6k':>7}{'off-scale':>10}  status")
    print(hdr)
    print("-" * len(hdr))
    extra = []
    for name in MUSIC_SPECS:
        p = MUSIC_DIR / f"{name}.ogg"
        if not p.exists():
            print(f"{name + '.ogg':<15} MISSING")
            ok = False
            continue
        _, _, scale, (dlo, dhi), (blo, bhi) = MUSIC_INFO[name]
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
        off = 1.0 - scale_share(x, scale)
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
        if not (dlo <= n / sr <= dhi):
            errs.append("duration")
        if not (blo <= tempo_bpm(name) <= bhi):
            errs.append("tempo")
        if jump > p95:
            errs.append("wrap-jump")
        if wd2 > p999:
            errs.append("wrap-kink")
        if size > MUSIC_SIZE_KB:
            errs.append(f"size>{MUSIC_SIZE_KB:.0f}KB")
        if hf > MUSIC_HF_LIMIT:
            errs.append("too-bright")
        if off > MUSIC_OFFSCALE_LIMIT:
            errs.append("off-scale")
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
            extra.append(f"  {p.name:<14} codec SNR {snr:5.1f} dB | best alignment lag {best:+d} | "
                         f"codec error at loop point = {edge / max(rms(err), 1e-12):4.2f} x track average "
                         f"(other bar lines: {min(lines) / rms(err):4.2f}-{max(lines) / rms(err):4.2f} x) | "
                         f"source wrap jump {src_jump:.5f} | source peak {peak(src):.3f}")
        ok &= not errs
        print(f"{p.name:<15}{n / sr:>8.3f}{sr:>7d}{ch:>3d}{pk:>7.3f}{rm:>7.3f}{ld:>7.3f}{size:>7.1f}"
              f"{str(n) + '/' + str(expect):>22}{jump:>11.5f}{med:>9.5f}{p95:>9.5f}"
              f"{wd2:>9.5f}{p999:>9.5f}{100 * hf:>6.2f}%{100 * off:>9.2f}%  "
              f"{'PASS' if not errs else 'FAIL: ' + ','.join(errs)}")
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
        print(f"  {name + '.ogg':<14} {MUSIC_INFO[name][0]:<16} {tempo_bpm(name):7.2f} BPM  "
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
