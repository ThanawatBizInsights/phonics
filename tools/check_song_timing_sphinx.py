"""Independent cross-check: pocketsphinx forced alignment of each lyric line on the vocal stem.

Usage: check_song_timing_sphinx.py <vocals.wav> <timing.json> <out.json>  (needs pocketsphinx, scipy, soundfile)"""
import sys, json, re, numpy as np, soundfile as sf
from pocketsphinx import Decoder
vocals, timing, out = sys.argv[1:4]
v, sr = sf.read(vocals); v = v.mean(1) if v.ndim > 1 else v
import scipy.signal as ss
y = ss.resample_poly(v, 16000, sr); pcm = (np.clip(y / (np.abs(y).max() + 1e-9), -1, 1) * 32000).astype(np.int16)
cues = json.load(open(timing))["words"]
lines = {}
for c in cues:
    lines.setdefault(c["id"].rsplit(".w", 1)[0], []).append(c)
norm = lambda t: re.sub(r"[^a-z']", "", t.lower().replace("’", "'"))
rows = []
for key, ws in lines.items():
    a, b = ws[0]["start"] - 0.4, ws[-1]["end"] + 0.4
    d = Decoder(samprate=16000, bestpath=False)
    words = [norm(w["text"]).replace("'", "") if norm(w["text"]) not in ("pat's",) else "pat's" for w in ws]
    text = " ".join(words)
    try:
        d.set_align_text(text)
    except Exception as e:
        print("skip", key, e); continue
    buf = pcm[int(a*16000):int(b*16000)].tobytes()
    d.start_utt(); d.process_raw(buf, full_utt=True); d.end_utt()
    if d.hyp() is None:
        print("no alignment", key); continue
    got = [(seg.word, a + seg.start_frame / 100) for seg in d.seg() if seg.word not in ("<sil>", "<s>", "</s>", "[NOISE]", "(NULL)")]
    if len(got) != len(ws):
        print("count mismatch", key, [g[0] for g in got]); continue
    for w, (name, t) in zip(ws, got):
        rows.append({"id": w["id"], "text": w["text"], "cue": w["start"], "sphinx": round(t, 2), "diff": round(t - w["start"], 2)})
json.dump(rows, open(out, "w"), indent=1)
d = np.array([abs(r["diff"]) for r in rows])
print(f"{len(rows)} words cross-checked; median |diff| {np.median(d)*1000:.0f} ms; 90th pct {np.percentile(d,90)*1000:.0f} ms; max {d.max()*1000:.0f} ms")
for r in rows:
    if abs(r["diff"]) > 0.12: print("  >120 ms:", r)
