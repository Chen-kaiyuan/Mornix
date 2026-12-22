#!/usr/bin/env python3
"""Synthesise Mornix's six alarm sounds (v2 — "morning / wake-up" theme).

Every sound is generated from first principles (sine partials, harmonic stacks,
envelopes, seeded noise), so the project owns the audio outright: no sampled
material, no licence file beyond this header.

Theme (user decision 2026-12-22): all six evoke early morning —
    dawn      拂晓  low pad that brightens, four soft bells on top
    chime     晨钟  ascending chimes, lots of air
    birdsong  鸟鸣  three phrases of songbird chirps with pauses between
    sunrise   日出  rising major arpeggio that blooms
    cockcrow  晨鸡  stylised four-syllable rooster crow, twice
    breeze    晨风  pentatonic wind chimes over a soft noise swell

Output: 48 kHz, mono, 16-bit PCM WAV, 4.0–5.0 s, loop-safe (6 ms fade in/out),
peak -1 dBFS. `afconvert` turns them into .caf for the app bundle (see --caf).

Determinism: every noise source uses an explicit seed; two runs on the same
numpy build produce byte-identical WAVs. The committed .caf files are the
source of truth; this script is the provenance record.

    python3 gen-alarm-sounds.py --out <dir> [--caf <dir>]
"""
from __future__ import annotations

import argparse
import math
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

SR = 48000
PEAK = 10 ** (-1.0 / 20)  # -1 dBFS


def _t(dur: float) -> np.ndarray:
    return np.arange(int(SR * dur)) / SR


def _env_asr(n: int, attack: float, release: float) -> np.ndarray:
    """Raised-cosine attack and release, flat in between."""
    e = np.ones(n)
    a = min(n // 2, int(SR * attack))
    r = min(n // 2, int(SR * release))
    if a > 0:
        e[:a] = 0.5 - 0.5 * np.cos(np.linspace(0.0, math.pi, a))
    if r > 0:
        e[n - r:] *= 0.5 + 0.5 * np.cos(np.linspace(0.0, math.pi, r))
    return e


def _note(freq: float, dur: float, partials=((1, 1.0), (2, 0.35), (3, 0.12)), decay: float = 6.0) -> np.ndarray:
    """A struck/bell-ish tone: partials with exponential decay, soft 4 ms attack."""
    t = _t(dur)
    out = np.zeros_like(t)
    for mult, amp in partials:
        out += amp * np.sin(2 * math.pi * freq * mult * t) * np.exp(-decay * mult ** 0.5 * t)
    attack = int(SR * 0.004)
    out[:attack] *= np.linspace(0, 1, attack)
    return out


def _bell(freq: float, dur: float) -> np.ndarray:
    """Inharmonic bell partials (ratios from a small orchestral chime)."""
    ratios = (0.56, 0.92, 1.19, 1.71, 2.0, 2.74, 3.0, 3.76)
    amps = (1.0, 0.7, 0.6, 0.45, 0.3, 0.2, 0.15, 0.1)
    t = _t(dur)
    out = np.zeros_like(t)
    for r, a in zip(ratios, amps):
        out += a * np.sin(2 * math.pi * freq * r * t) * np.exp(-2.2 * (0.6 + r * 0.5) * t)
    attack = int(SR * 0.003)
    out[:attack] *= np.linspace(0, 1, attack)
    return out


def _glide_tone(f0: float, f1: float, dur: float,
                partials=((1, 1.0), (2, 0.35), (3, 0.10)), curve: float = 1.0) -> np.ndarray:
    """Tone whose pitch glides f0 -> f1 (curve > 1 = late rise), Hann-shaped."""
    t = _t(dur)
    u = t / dur
    glide = f0 + (f1 - f0) * u ** curve
    phase = 2 * math.pi * np.cumsum(glide) / SR
    out = np.zeros_like(t)
    for mult, amp in partials:
        out += amp * np.sin(mult * phase)
    return out * np.hanning(len(t))


def _pad(freqs: tuple, dur: float, attack: float, release: float) -> np.ndarray:
    """Slow sine pad: a slightly detuned pair per note plus the octave, soft edges."""
    t = _t(dur)
    out = np.zeros_like(t)
    for f in freqs:
        out += np.sin(2 * math.pi * f * t) + 0.6 * np.sin(2 * math.pi * f * 1.004 * t + 0.7)
        out += 0.3 * np.sin(2 * math.pi * 2 * f * t + 0.3)
    return out * _env_asr(len(t), attack, release)


def _filtered_noise(dur: float, lo: float, hi: float, seed: int) -> np.ndarray:
    """Band-limited white noise (FFT mask, log-Gaussian edges), peak normalised to 1."""
    n = int(SR * dur)
    rng = np.random.default_rng(seed)
    spec = np.fft.rfft(rng.standard_normal(n))
    freqs = np.fft.rfftfreq(n, 1 / SR)
    centre = math.sqrt(lo * hi)
    sigma = 0.5 * math.log(hi / lo)
    mask = np.exp(-0.5 * (np.log(np.maximum(freqs, 1.0) / centre) / sigma) ** 2)
    out = np.fft.irfft(spec * mask, n=n)
    return out / (float(np.max(np.abs(out))) or 1.0)


def _crow_syllable(f0: float, f1: float, dur: float, curve: float = 1.0,
                   vib: tuple = (0.0, 0.0)) -> np.ndarray:
    """One vocal syllable: 12-partial harmonic stack shaped by two formants (1.2 / 2.8 kHz)."""
    t = _t(dur)
    u = t / dur
    glide = f0 + (f1 - f0) * u ** curve
    if vib[0] > 0:
        glide = glide * (1.0 + vib[1] * np.sin(2 * math.pi * vib[0] * t) * u)
    phase = 2 * math.pi * np.cumsum(glide) / SR
    out = np.zeros_like(t)
    for k in range(1, 13):
        fk = glide * k
        formant = 1.0 / (1.0 + ((fk - 1200.0) / 500.0) ** 2) + 0.6 / (1.0 + ((fk - 2800.0) / 700.0) ** 2)
        out += (1.0 / k) * formant * np.sin(k * phase)
    out *= _env_asr(len(t), min(0.04, dur * 0.3), min(0.08, dur * 0.4))
    return out


def _place(buf: np.ndarray, sample: np.ndarray, at: float) -> None:
    i = int(SR * at)
    j = min(len(buf), i + len(sample))
    if j > i:
        buf[i:j] += sample[: j - i]


def _fade_edges(x: np.ndarray, ms: float = 6) -> np.ndarray:
    n = int(SR * ms / 1000)
    if len(x) > 2 * n:
        x[:n] *= np.linspace(0, 1, n)
        x[-n:] *= np.linspace(1, 0, n)
    return x


def _normalise(x: np.ndarray) -> np.ndarray:
    m = float(np.max(np.abs(x))) or 1.0
    return x / m * PEAK


# --- the six -----------------------------------------------------------------

def dawn() -> np.ndarray:
    """「拂晓」— a low pad that slowly brightens, four soft bells on top. The calm one."""
    buf = np.zeros(int(SR * 5.0))
    _place(buf, _pad((130.81, 196.0, 261.63), 5.0, 1.6, 2.0) * 0.5, 0.0)    # C3 G3 C4
    _place(buf, _pad((392.0, 523.25), 4.0, 2.2, 1.5) * 0.35, 1.0)             # G4 C5 join in
    for i, f in enumerate((523.25, 659.25, 783.99, 1046.5)):                  # C5 E5 G5 C6
        _place(buf, _bell(f, 2.0) * (0.6 + 0.12 * i), 0.9 + 0.55 * i)
    return _normalise(_fade_edges(buf))


def chime() -> np.ndarray:
    """「晨钟」— ascending chimes, lots of air. The gentle one."""
    buf = np.zeros(int(SR * 4.0))
    _place(buf, _bell(523.25, 2.4), 0.0)   # C5
    _place(buf, _bell(783.99, 2.4), 0.9)   # G5
    _place(buf, _bell(1046.5, 2.0), 1.8)   # C6
    return _normalise(_fade_edges(buf))


def birdsong() -> np.ndarray:
    """「鸟鸣」— three phrases of songbird chirps with pauses between, over a faint low bed."""
    buf = np.zeros(int(SR * 5.0))
    rng = np.random.default_rng(11)
    _place(buf, _pad((261.63, 392.0), 5.0, 1.2, 1.8) * 0.22, 0.0)                # faint C4 / G4 bed
    at = 0.15
    for phrase in range(3):
        for k in range(3 + phrase):                                              # 3, 4, 5 chirps
            f0 = 2200 + 350 * ((phrase + k) % 3) + float(rng.uniform(-90, 90))
            shape = (k + phrase) % 3
            dur = 0.10 + 0.03 * shape
            f1 = f0 * (1.40 if shape == 0 else 0.72 if shape == 1 else 1.0)      # up / down / flat
            chirp = _glide_tone(f0, f1, dur)
            if shape == 2:
                chirp *= 1.0 + 0.5 * np.sin(2 * math.pi * 28 * _t(dur))          # amplitude trill
            _place(buf, chirp * 0.9, at)
            at += dur + 0.06 + 0.03 * ((k + 1) % 2)
        at += 0.55                                                                # breath between phrases
    _place(buf, _glide_tone(2800, 3600, 0.22) * 0.7, at + 0.1)                    # final flourish
    return _normalise(_fade_edges(buf))


def sunrise() -> np.ndarray:
    """「日出」— a rising major arpeggio that blooms, the optimistic one."""
    buf = np.zeros(int(SR * 5.0))
    notes = (261.63, 329.63, 392.0, 523.25, 659.25, 783.99, 1046.5)  # C major, up two octaves-ish
    for i, f in enumerate(notes):
        _place(buf, _note(f, 1.6, decay=3.5) * (0.55 + 0.075 * i), i * 0.32)
    for f in (523.25, 659.25, 783.99):
        _place(buf, _note(f, 2.2, decay=2.0) * 0.4, 2.6)
    return _normalise(_fade_edges(buf))


def cockcrow() -> np.ndarray:
    """「晨鸡」— a stylised four-syllable rooster crow, twice, over a soft low bed."""
    buf = np.zeros(int(SR * 4.5))
    _place(buf, _pad((98.0, 146.83), 4.5, 0.8, 1.5) * 0.25, 0.0)                # G2 D3 bed
    syllables = (                                                                 # f0, f1, dur, curve, (vib Hz, depth), amp
        (480.0, 820.0, 0.18, 1.4, (0.0, 0.0), 0.75),     # "cock"      short rise
        (760.0, 640.0, 0.14, 1.0, (0.0, 0.0), 0.70),     # "a"        short fall
        (640.0, 1120.0, 0.32, 1.3, (6.0, 0.015), 0.85),  # "doo"      rise, light vibrato
        (1120.0, 700.0, 0.75, 0.7, (5.5, 0.03), 1.0),    # "dle-doo"  long fall, wide vibrato
    )

    def crow(at: float, gain: float, shift: float) -> None:
        """Place one crow at `at`; `shift` transposes it."""
        t = at
        for f0, f1, dur, curve, vib, amp in syllables:
            _place(buf, _crow_syllable(f0 * shift, f1 * shift, dur, curve, vib) * amp * gain, t)
            breath = _filtered_noise(dur, 1500.0, 4000.0, seed=int(f0)) * _env_asr(int(SR * dur), 0.02, 0.05)
            _place(buf, breath * 0.12 * amp * gain, t)
            t += dur + 0.05

    crow(0.10, 1.0, 1.0)
    crow(2.10, 0.9, 1.06)   # second crow: a touch softer, about a semitone higher
    return _normalise(_fade_edges(buf))


def breeze() -> np.ndarray:
    """「晨风」— pentatonic wind chimes scattered over a soft band of noise that swells twice."""
    buf = np.zeros(int(SR * 5.0))
    t = _t(5.0)
    swell = 0.5 - 0.5 * np.cos(2 * math.pi * 0.45 * t)           # 0 at 0 s, 1 at 1.1 s, 0 at 2.2 s, 1 at 3.3 s
    _place(buf, _filtered_noise(5.0, 300.0, 1800.0, seed=5) * swell * 0.18, 0.0)
    rng = np.random.default_rng(5)
    scale = (523.25, 587.33, 659.25, 783.99, 880.0, 1046.5, 1174.66, 1318.5)   # C major pentatonic, two octaves
    at = 0.05
    for _ in range(8):
        f = scale[int(rng.integers(0, len(scale)))]
        _place(buf, _bell(f, 1.6) * float(rng.uniform(0.55, 0.95)), at)
        at += 0.18 + 0.22 * float(rng.uniform(0.0, 1.0))
    return _normalise(_fade_edges(buf))


SOUNDS = {
    "dawn": dawn,
    "chime": chime,
    "birdsong": birdsong,
    "sunrise": sunrise,
    "cockcrow": cockcrow,
    "breeze": breeze,
}


def write_wav(path: Path, x: np.ndarray) -> None:
    pcm = np.clip(x, -1, 1)
    data = (pcm * 32767).astype("<i2").tobytes()
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=Path, required=True, help="directory for the .wav files")
    ap.add_argument("--caf", type=Path, help="also write .caf files here via afconvert")
    args = ap.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    print(f"numpy {np.__version__}")
    rc = 0
    for name, make in SOUNDS.items():
        x = make()
        wav = args.out / f"{name}.wav"
        write_wav(wav, x)
        dur = len(x) / SR
        peak = 20 * math.log10(float(np.max(np.abs(x))))
        rms = 20 * math.log10(float(np.sqrt(np.mean(x ** 2))) + 1e-9)
        head = float(np.sum(x[: 2 * SR] ** 2)) / (float(np.sum(x ** 2)) or 1.0)
        print(f"{name:10s} {dur:4.1f}s  peak {peak:5.1f} dBFS  rms {rms:5.1f} dBFS  "
              f"first-2s energy {head * 100:3.0f}%  -> {wav}")
        if args.caf:
            args.caf.mkdir(parents=True, exist_ok=True)
            caf = args.caf / f"{name}.caf"
            r = subprocess.run(["afconvert", "-f", "caff", "-d", "LEI16@48000", "-c", "1", str(wav), str(caf)],
                               capture_output=True, text=True)
            if r.returncode != 0:
                print(f"  afconvert FAILED: {r.stderr.strip()}", file=sys.stderr)
                rc = 1
            else:
                print(f"           caf -> {caf} ({caf.stat().st_size} B)")
    return rc


if __name__ == "__main__":
    raise SystemExit(main())
