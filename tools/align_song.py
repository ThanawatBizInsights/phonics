"""Word timing for a sing-along recording (`Resources/Content/song_timing/<audio>.timing.json`).

Starting point: an ElevenLabs Scribe word transcript of the same take (word order and rough times).
Refinement: the isolated vocal stem of the *bundled* file (Spleeter 2-stems):
  - vocal activity = stem RMS within 30 dB of its loud level; breaths (activity with no pitched
    frames, pYIN) are not words;
  - a word starts where the singing it belongs to starts (never inside silence or a breath), and,
    between two words sung legato, at the energy dip nearest Scribe's boundary (±120 ms);
  - a word ends where the next word starts (legato) or where the voice stops (held notes keep the
    word until the singer finishes; gaps, intro and outro have no word).
Nothing is spread evenly or derived from the tempo: every cue comes from the vocals.

Usage (see docs/audio-review/song-book1/timing/README.md for the full recipe):
  spleeter separate -p spleeter:2stems -o <out> Resources/Audio/<audio>.m4a
  python3 tools/align_song.py <audio> --song song.l1 --scribe <words.json> --vocals <out>/<audio>/vocals.wav \
      [--status machineChecked|verified|pending] [--check <crosscheck.json>]
  python3 tools/align_song.py <audio> --set-status verified     # after an ear check
Needs numpy, soundfile, librosa (not needed for --set-status).
"""
import argparse, hashlib, json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP = os.path.join(ROOT, "PhonicsPond", "PhonicsPond", "Resources")
TIMING_DIR = os.path.join(APP, "Content", "song_timing")
HOP = 0.01


def tokens(line):
    """Displayed words of a lyric line. Must match SongTiming.tokens(of:) in Swift."""
    return line.split()


def norm(word):
    return re.sub(r"[^a-z]", "", word.lower().replace("’", "'"))


def lyric_tokens(song):
    out = []
    for s, sec in enumerate(song["sections"]):
        for l, line in enumerate(sec["lines"]):
            for w, tok in enumerate(tokens(line)):
                out.append((f"s{s}.l{l}.w{w}", tok))
    return out


def audio_path(audio):
    for ext in ("m4a", "wav", "caf", "mp3"):
        p = os.path.join(APP, "Audio", f"{audio}.{ext}")
        if os.path.exists(p):
            return p
    sys.exit(f"{audio} is not bundled")


def sha256(path):
    return hashlib.sha256(open(path, "rb").read()).hexdigest()


def vocal_frames(vocals_path):
    import numpy as np, soundfile as sf, librosa
    v, sr = sf.read(vocals_path)
    if v.ndim > 1:
        v = v.mean(1)
    hop = int(sr * HOP)
    rms = librosa.feature.rms(y=v, frame_length=2048, hop_length=hop)[0]
    db = 20 * np.log10(rms + 1e-9)
    y = librosa.resample(v, orig_sr=sr, target_sr=16000)
    _, _, vp = librosa.pyin(y, fmin=80, fmax=900, sr=16000, frame_length=1024, hop_length=160)
    S = np.abs(librosa.stft(v, n_fft=2048, hop_length=hop)) ** 2
    freqs = librosa.fft_frequencies(sr=sr, n_fft=2048)
    hf = 10 * np.log10(S[freqs >= 3500].sum(0) + 1e-12)
    n = min(len(db), len(vp), len(hf))
    db, vp, hf = db[:n], np.nan_to_num(vp[:n]), hf[:n]
    thr = np.percentile(db, 99) - 30
    return db, vp, hf, thr, len(v) / sr


def segments(db, vp, thr):
    import numpy as np
    """Sung stretches: active runs (gaps < 60 ms merged) that contain pitched frames."""
    act = db > thr
    runs, start = [], None
    for i, a in enumerate(list(act) + [False]):
        if a and start is None:
            start = i
        elif not a and start is not None:
            runs.append([start, i]); start = None
    merged = []
    for r in runs:
        if merged and r[0] - merged[-1][1] < 6:
            merged[-1][1] = r[1]
        else:
            merged.append(r)
    sung = [r for r in merged if (vp[r[0]:r[1]] > 0.5).sum() >= 5]
    breaths = [r for r in merged if r not in sung]
    # A quiet unvoiced lead-in longer than 0.15 s is a breath plus a consonant: keep only 0.12 s of it.
    for r in sung:
        # Quiet lead-in more than 12 dB under the stretch's own level is leakage, not singing.
        peak = np.percentile(db[r[0]:r[1]], 90)
        while r[1] - r[0] > 20 and db[r[0]] < peak - 12 and db[r[0]:r[0] + 8].max() < peak - 12:
            r[0] += 1
        voiced = [k for k in range(r[0], r[1]) if vp[k] > 0.5]
        # (Only a quiet lead-in: a short word sung loudly can be missed by the pitch tracker.)
        if voiced[0] - r[0] > 15 and db[r[0]:voiced[0]].max() < peak - 8:
            r[0] = voiced[0] - 12
    return sung, breaths


def align(scribe, lyric, db, vp, hf, thr):
    import numpy as np
    sung, breaths = segments(db, vp, thr)
    assert len(scribe) == len(lyric), f"Scribe has {len(scribe)} words, lyrics {len(lyric)}"
    for (wid, tok), s in zip(lyric, scribe):
        assert norm(tok) == norm(s["text"]), f"{wid}: lyric {tok!r} vs Scribe {s['text']!r}"

    def seg_of(t0, t1):
        """The sung segment with the most overlap with [t0, t1], or the next one after t0."""
        f0, f1 = int(t0 / HOP), int(t1 / HOP)
        best = max(sung, key=lambda r: min(r[1], f1) - max(r[0], f0))
        if min(best[1], f1) - max(best[0], f0) > 0:
            return best
        later = [r for r in sung if r[0] >= f0]
        return later[0] if later else best

    def overlapping(t0, t1):
        f0, f1 = int(t0 / HOP), int(t1 / HOP)
        return [r for r in sung if min(r[1], f1) - max(r[0], f0) > 0]

    segs = []
    for i, s in enumerate(scribe):
        seg = seg_of(s["start"], s["end"])
        # Scribe stretches a word back across a breath gap by starting it exactly where the previous
        # word ended. Such a word belongs to the later sung stretch it overlaps.
        over = overlapping(s["start"], s["end"])
        if i > 0 and abs(s["start"] - scribe[i - 1]["end"]) < 0.02 and len(over) > 1:
            seg = over[-1]
        segs.append(seg)
    cues, notes = [], []
    for i, ((wid, tok), s) in enumerate(zip(lyric, scribe)):
        seg = segs[i]
        first_in_seg = i == 0 or segs[i - 1] is not seg
        last_in_seg = i == len(scribe) - 1 or segs[i + 1] is not seg
        if first_in_seg:
            start = seg[0] * HOP
        else:
            start = cues[-1]["end"]
        if last_in_seg:
            end = seg[1] * HOP
        else:
            # Legato boundary: deepest energy dip within ±120 ms of Scribe's boundary.
            b = (s["end"] + scribe[i + 1]["start"]) / 2
            # Keep the boundary clear of both words' cores (at least 60% of Scribe's length each, 0.1 s min).
            nxt = scribe[i + 1]
            core_end = start + max(0.1, 0.6 * (s["end"] - s["start"]))
            next_core = nxt["end"] - max(0.1, 0.6 * (nxt["end"] - nxt["start"]))
            lo = max(int((b - 0.12) / HOP), int(core_end / HOP))
            hi = min(int((b + 0.12) / HOP), int(next_core / HOP), seg[1] - 4)
            if hi > lo:
                end = (lo + int(np.argmin(db[lo:hi]))) * HOP
            else:
                end = b
                notes.append(f"{wid} {tok}: no room to refine the boundary; kept Scribe's {b:.2f}")
            moved = abs(end - b)
            if moved > 0.1:
                notes.append(f"{wid} {tok}: boundary moved {moved*1000:.0f} ms to an energy dip")
        if abs(start - s["start"]) > 0.3:
            notes.append(f"{wid} {tok}: start {s['start']:.2f} → {start:.2f} (Scribe start was outside the singing)")
        if abs(end - s["end"]) > 0.3:
            notes.append(f"{wid} {tok}: end {s['end']:.2f} → {end:.2f}")
        cues.append({"id": wid, "text": tok, "start": round(start, 2), "end": round(end, 2)})
    # Words that begin with an unvoiced consonant (s, sh, f, th, h, t, p, k, c) start at the onset of
    # its hiss/burst (energy above 3.5 kHz), not at the vowel: look back up to 0.25 s from the boundary.
    hf_floor = np.percentile(hf, 60)
    for i, c in enumerate(cues):
        w = norm(c["text"])
        if not re.match(r"(s|sh|f|th|h|t|p|k|c)", w) or w.startswith("th") and w in ("the", "that", "they"):
            continue
        b = int(round(c["start"] / HOP))
        prev_core = int(round((cues[i - 1]["start"] + 0.6 * (cues[i - 1]["end"] - cues[i - 1]["start"])) / HOP)) if i else 0
        lo = max(b - 25, prev_core)
        win = hf[lo:b + 3]
        if len(win) < 5:
            continue
        rise = hf_floor + 12
        hot = np.where(win > rise)[0]
        if len(hot) == 0:
            continue
        k = lo + hot[0]
        if k < b - 3:
            new = round(k * HOP, 2)
            notes.append(f"{c['id']} {c['text']}: start {c['start']:.2f} → {new:.2f} (onset of the consonant)")
            if i and cues[i - 1]["end"] > new:
                cues[i - 1]["end"] = new
            c["start"] = new
    for c in cues:
        assert c["end"] - c["start"] >= 0.08, c
    return cues, notes, sung, breaths


def write(audio, data):
    os.makedirs(TIMING_DIR, exist_ok=True)
    path = os.path.join(TIMING_DIR, f"{audio}.timing.json")
    with open(path, "w") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
        f.write("\n")
    return path


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("audio")
    ap.add_argument("--song")
    ap.add_argument("--scribe")
    ap.add_argument("--vocals")
    ap.add_argument("--status", default="machineChecked", choices=["machineChecked", "verified", "pending"])
    ap.add_argument("--check", help="cross-check summary JSON to embed")
    ap.add_argument("--set-status", choices=["machineChecked", "verified", "pending"])
    ap.add_argument("--checked-by", default="")
    a = ap.parse_args()

    if a.set_status:
        path = os.path.join(TIMING_DIR, f"{a.audio}.timing.json")
        data = json.load(open(path))
        if data["audioSHA256"] != sha256(audio_path(a.audio)):
            sys.exit("The bundled recording changed since it was timed: retime it first.")
        data["status"] = a.set_status
        if a.checked_by:
            data["checkedBy"] = a.checked_by
        print("wrote", write(a.audio, data))
        return

    book = json.load(open(os.path.join(APP, "Content", "songbook.json")))
    song = next(s for s in book["songs"] if s["id"] == a.song)
    assert song["audio"] == a.audio
    scribe = [w for w in json.load(open(a.scribe))["words"] if w["type"] == "word"]
    db, vp, hf, thr, dur = vocal_frames(a.vocals)
    cues, notes, sung, breaths = align(scribe, lyric_tokens(song), db, vp, hf, thr)
    path = audio_path(a.audio)
    data = {
        "version": 1, "song": a.song, "audio": a.audio,
        "audioFile": os.path.basename(path), "audioSHA256": sha256(path), "audioDuration": round(dur, 3),
        "status": a.status,
        "method": "ElevenLabs Scribe word order + Spleeter vocal-stem refinement (tools/align_song.py)",
        "checkedBy": a.checked_by or "automated checks only; not yet reviewed by ear",
        "checks": json.load(open(a.check)) if a.check else None,
        "words": cues,
    }
    print("wrote", write(a.audio, data))
    print(f"{len(cues)} words, {len(sung)} sung stretches, {len(breaths)} breaths ignored")
    for n in notes:
        print(" -", n)


if __name__ == "__main__":
    main()
