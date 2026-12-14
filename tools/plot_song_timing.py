"""Spot-check plots: the vocal stem spectrogram with the app cues (gold), Scribe words (blue) and
pocketsphinx starts (red, if SPHINX=<crosscheck json> is set).

Usage: plot_song_timing.py <vocals.wav> <timing.json> <scribe words.json> <out dir> <from:to> [...]"""
import sys, json, numpy as np, soundfile as sf, librosa, matplotlib
matplotlib.use("Agg"); import matplotlib.pyplot as plt
vocals, timing, scribe, out = sys.argv[1:5]; windows = [tuple(map(float, w.split(":"))) for w in sys.argv[5:]]
v, sr = sf.read(vocals); v = v.mean(1)
cues = json.load(open(timing))["words"]
sw = [w for w in json.load(open(scribe))["words"] if w["type"] == "word"]
import os
sph = json.load(open(os.environ["SPHINX"])) if os.environ.get("SPHINX") else []
for a, b in windows:
    seg = v[int(a*sr):int(b*sr)]
    S = librosa.amplitude_to_db(np.abs(librosa.stft(seg, n_fft=2048, hop_length=256)), ref=np.max)
    fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(max(12, (b-a)*1.6), 5.5), sharex=True, gridspec_kw={"height_ratios": [3, 1.3]})
    ax1.imshow(S, origin="lower", aspect="auto", extent=[a, b, 0, sr/2], cmap="magma", vmin=-70, vmax=0)
    ax1.set_ylim(0, 5000); ax1.set_ylabel("Hz (vocal stem)")
    for c in cues:
        if c["end"] > a and c["start"] < b:
            ax1.axvspan(c["start"], c["end"], ymin=0.86, ymax=0.98, color="gold", alpha=0.85)
            ax1.text((c["start"]+c["end"])/2, 4500, c["text"], ha="center", va="center", fontsize=9, color="black")
            ax1.axvline(c["start"], color="lime", lw=0.8)
    for w in sw:
        if w["end"] > a and w["start"] < b:
            ax2.axvspan(w["start"], w["end"], ymin=0.55, ymax=0.95, color="tab:blue", alpha=0.35)
            ax2.text((w["start"]+w["end"])/2, 0.75, w["text"], ha="center", fontsize=8, transform=ax2.get_xaxis_transform())
    rms = librosa.feature.rms(y=seg, frame_length=2048, hop_length=441)[0]
    t = a + np.arange(len(rms)) * 0.01
    ax2.plot(t, 20*np.log10(rms+1e-9), color="k", lw=0.8); ax2.set_ylim(-70, 0); ax2.set_ylabel("dB")
    for c in cues:
        if c["end"] > a and c["start"] < b:
            ax2.axvspan(c["start"], c["end"], ymin=0.0, ymax=0.12, color="gold")
    for r in sph:
        if a <= r["sphinx"] <= b:
            ax1.axvline(r["sphinx"], color="red", lw=1.2, ls="--")
            ax1.text(r["sphinx"], 3700, r["text"], color="red", fontsize=8, rotation=90, va="top")
    ax2.set_xlabel("seconds (gold = app cue, green = cue start; blue = Scribe; red dashed = pocketsphinx start)")
    fig.tight_layout(); fig.savefig(f"{out}/vocals_{a:05.1f}-{b:05.1f}.png", dpi=70); plt.close(fig)
    print("saved", f"{out}/vocals_{a:05.1f}-{b:05.1f}.png")
