#!/usr/bin/env python3
"""Builds a sound-by-sound model ("/s/ … /æ/ … /p/ → sap") from one clean whole-word take.

Each sound is cut from the word itself (never TTS phonemes, which add vowels), given 5 ms fades,
separated by silent gaps, and followed by the whole word. The cut points come from a frame
analysis of the take (see docs/audio-review/spoken/README.md); stops are cut before any voicing.

Usage: make_segmented_model.py word.wav out.wav --s 0.000:0.110 --a 0.150:0.250 --p 0.430:0.470
"""
import argparse, numpy as np, soundfile as sf

ap = argparse.ArgumentParser()
ap.add_argument("word"); ap.add_argument("out")
ap.add_argument("--seg", action="append", required=True, help="start:end in seconds, in order")
ap.add_argument("--hold", type=float, default=0.0, help="stretch the first (fricative) segment to this length by overlap-add")
ap.add_argument("--gap", type=float, default=0.6)
a = ap.parse_args()

x, sr = sf.read(a.word)
if x.ndim > 1: x = x.mean(axis=1)

def fade(s, ms=5):
    n = min(int(sr * ms / 1000), len(s) // 2)
    r = np.linspace(0, 1, n)
    s = s.copy(); s[:n] *= r; s[-n:] *= r[::-1]
    return s

def hold(s, length):
    """Lengthen a noise-like segment by overlapping random windows of itself (fricatives only)."""
    w = min(len(s), int(0.04 * sr)); hop = w // 2; out = np.zeros(int(length * sr) + w)
    win = np.hanning(w); rng = np.random.default_rng(1)
    for i in range(0, len(out) - w, hop):
        j = rng.integers(0, len(s) - w + 1); out[i:i + w] += s[j:j + w] * win
    return out[: int(length * sr)]

parts = []
for k, spec in enumerate(a.seg):
    t0, t1 = map(float, spec.split(":"))
    s = x[int(t0 * sr):int(t1 * sr)]
    if k == 0 and a.hold > 0: s = hold(s, a.hold)
    parts += [fade(s), np.zeros(int(a.gap * sr))]
parts.append(x)
y = np.concatenate(parts)
y = y / max(1e-9, np.abs(y).max()) * 10 ** (-1 / 20)
sf.write(a.out, y, sr, subtype="PCM_16")
print(f"{a.out}: {len(y)/sr:.2f}s")
