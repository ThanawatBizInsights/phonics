#!/usr/bin/env python3
"""Checks that can run without Xcode.

1. Curriculum: every reading word's graphemes spell it and are taught at or before its level;
   every sentence token is a readable word or an introduced tricky word.
2. Level 1 lesson: every reading target and letter on screen is taught; listening words exist.
3. Audio: the IDs the build can play (Swift Prompt/Effect enums + clips derived from lesson data)
   match docs/design/level-1-audio-manifest.csv exactly, with no duplicates.
4. Artwork: every image the lesson data references exists in the asset catalog or is listed as needed.

Exit code 1 on any problem.
"""
import csv, json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP = os.path.join(ROOT, "PhonicsPond", "PhonicsPond")
problems = []

cur = json.load(open(os.path.join(APP, "Resources", "Content", "curriculum.json"), encoding="utf-8"))
plan = json.load(open(os.path.join(APP, "Resources", "Content", "lesson_level1.json"), encoding="utf-8"))
levels = sorted(cur["levels"], key=lambda L: L["level"])

def taught(n):
    return {(g["grapheme"], g["phoneme"]) for L in levels if L["level"] <= n for g in L["graphemes"]}

def tricky(n):
    return {t["word"].lower() for L in levels if L["level"] <= n for t in L["tricky"]}

def word(text, n):
    for L in reversed([L for L in levels if L["level"] <= n]):
        for w in L["words"]:
            if w["text"] == text:
                return w
    return None

def readable(text, n):
    if text.lower() in tricky(n):
        return True
    w = word(text, n)
    if not w or w["role"] != "reading" or not w["gpcs"]:
        return False
    gp = [(g["grapheme"], g["phoneme"]) for g in w["gpcs"]]
    return "".join(g for g, _ in gp) == text and all(x in taught(n) for x in gp)

# 1. Curriculum
for L in levels:
    n = L["level"]
    for w in L["words"]:
        if w["role"] == "reading" and not readable(w["text"], n):
            problems.append(f"L{n}: reading word '{w['text']}' uses untaught correspondences")
    for s in L["sentences"]:
        for tok in [t for t in re.split(r"[^a-z]+", s.lower()) if t]:
            if not readable(tok, n):
                problems.append(f"L{n}: sentence '{s}': '{tok}' not readable yet")
    graph_dupes = [g["grapheme"] + g["phoneme"] for g in L["graphemes"]]
    if len(graph_dupes) != len(set(graph_dupes)):
        problems.append(f"L{n}: duplicate grapheme entries")

l5 = next(L for L in levels if L["level"] == 5)
for w in ("a", "is"):
    if w not in [t["word"] for t in l5["tricky"]]:
        problems.append(f"L5 is missing tricky word '{w}'")
if "a" in tricky(4):
    problems.append("tricky 'a' appears before Level 5")

# 2. Lesson plan
n = plan["level"]
letters_taught = {g for g, _ in taught(n)}
reading_shown, listening_used, words_audio, blends = set(), set(), [], []
CAST_FIRST_LEVEL = {"pat": 1, "puppy": 1, "pip": 2}
for page in plan["pages"]:
    for member in page.get("cast", ["pat"]):
        if member not in CAST_FIRST_LEVEL:
            problems.append(f"page {page['page']}: unknown cast member '{member}'")
        elif CAST_FIRST_LEVEL[member] > n:
            problems.append(f"page {page['page']}: '{member}' appears before Level {CAST_FIRST_LEVEL[member]}")
    stones = [s["stone"] for s in page["stages"]]
    if stones != ["ears", "sounds", "try", "words", "sticker"]:
        problems.append(f"page {page['page']}: stones out of order {stones}")
    for st in page["stages"]:
        a = st["activity"]; t = a["type"]
        reading = []
        if t in ("oralBlend", "readWords", "grownUpCheck"): reading = a["words"]
        if t == "wordBuilder": reading = [a["build"], a["change"]]
        if t == "lastSound": reading = sorted(set(a["rounds"]))
        letters = a.get("letters", []) + a.get("tray", []) + a.get("choices", [])
        for r in reading:
            reading_shown.add(r)
            if not readable(r, n):
                problems.append(f"page {page['page']} {st['stone']}: '{r}' shown for reading but not taught")
        for l in letters:
            if l not in letters_taught:
                problems.append(f"page {page['page']} {st['stone']}: letter '{l}' not taught")
        if t == "pictureTap":
            for w in a["words"]:
                listening_used.add(w)
                e = word(w, n)
                if not e:
                    problems.append(f"page {page['page']}: '{w}' not in word bank")
                elif e["role"] != "listening":
                    problems.append(f"page {page['page']}: picture-tap word '{w}' should be listening-only")
        def addw(w):
            e = word(w, n); i = (e or {}).get("audio") or f"word_{w}"
            if i not in words_audio: words_audio.append(i)
        if t in ("pictureTap", "readWords", "lastSound"):
            for w in a.get("words", a.get("rounds", [])): addw(w)
        if t == "oralBlend":
            for w in a["words"]:
                addw(w); b = "blend_" + "_".join(w)
                if b not in blends: blends.append(b)
        if t == "wordBuilder":
            for w in (a["build"], a["change"]):
                addw(w); b = "blend_" + "_".join(w)
                if b not in blends: blends.append(b)

# 2b. Storybooks and phonics examples
books = json.load(open(os.path.join(APP, "Resources", "Content", "storybooks.json"), encoding="utf-8"))["books"]
songbook = json.load(open(os.path.join(APP, "Resources", "Content", "songbook.json"), encoding="utf-8"))["songs"]
songs_by_id = {s["id"]: s for s in songbook}
asset_names = {d[:-9] for d in os.listdir(os.path.join(APP, "Resources", "Assets.xcassets")) if d.endswith(".imageset")}
STORY_MODES = ("tryReading", "readTogether")
ids = set()
for b in books:
    lv = b["level"]
    if b["id"] in ids: problems.append(f"duplicate book id {b['id']}")
    ids.add(b["id"])
    req = [p for p in b["pages"] if p.get("required", True)]
    if len(req) < 5: problems.append(f"{b['id']}: only {len(req)} required pages (need 5+)")
    if "pip" in b.get("cast", []) and lv < 2: problems.append(f"{b['id']}: Pip before Level 2")
    if not b["pages"] or b["pages"][0]["mode"] != "singAlong":
        problems.append(f"{b['id']}: the sing-along must be the first page")
    for p in b["pages"]:
        if p["id"] in ids: problems.append(f"duplicate page id {p['id']}")
        ids.add(p["id"])
        if p["mode"] == "singAlong":
            s_ = songs_by_id.get(p.get("song"))
            if not s_: problems.append(f"{p['id']}: song '{p.get('song')}' is not in songbook.json")
            elif s_["book"] != lv: problems.append(f"{p['id']}: song {s_['id']} belongs to book {s_['book']}")
            if p["chips"]: problems.append(f"{p['id']}: a sing-along page has no chips")
            continue
        if p["mode"] == "wordCard":
            c = p.get("card") or {}
            w_ = c.get("word", "")
            if p["chips"] != [w_]: problems.append(f"{p['id']}: a word card's chip is its word")
            if not re.search(r"\b%s\b" % re.escape(w_), c.get("example", "").lower()):
                problems.append(f"{p['id']}: example must contain '{w_}'")
            if not c.get("meaning"): problems.append(f"{p['id']}: card needs a meaning")
            if c.get("picture") not in asset_names: problems.append(f"{p['id']}: card picture '{c.get('picture')}' missing")
            if c.get("wordAudio") != f"word_{w_}": problems.append(f"{p['id']}: wordAudio should be word_{w_}")
        if p["mode"] in STORY_MODES and not 1 <= len(p["chips"]) <= 3: problems.append(f"{p['id']}: needs 1–3 chips")
        for c in p["chips"]:
            if not readable(c, lv): problems.append(f"{p['id']}: chip '{c}' is not readable at Level {lv}")
        if p.get("hearSounds") and p["hearSounds"] not in p["chips"]:
            problems.append(f"{p['id']}: hearSounds word must be one of the chips")
        if p["mode"] == "tryReading":
            for tok in [t for t in re.split(r"[^a-z]+", (p["line"] or "").lower()) if t]:
                if not readable(tok, lv): problems.append(f"{p['id']}: try-reading word '{tok}' is not taught at Level {lv}")
        if b["status"] == "ready" and p["mode"] in STORY_MODES:
            if not p["line"]: problems.append(f"{p['id']}: ready book page has no line")
            if not p["layers"]: problems.append(f"{p['id']}: ready book page has no scene layers")
phon = json.load(open(os.path.join(APP, "Resources", "Content", "phonics_examples.json"), encoding="utf-8"))["levels"]
for lvl in phon:
    for t in lvl["tiles"]:
        if not t["examples"]: problems.append(f"phonics L{lvl['level']} {t['grapheme']}: no examples")
        for w in t["examples"]:
            if not readable(w, lvl["level"]): problems.append(f"phonics L{lvl['level']} {t['grapheme']}: '{w}' not readable")
            wd = word(w, lvl["level"])
            if t["phoneme"] and wd and not any(g["grapheme"] == t["grapheme"] and g["phoneme"] == t["phoneme"] for g in wd["gpcs"]):
                problems.append(f"phonics L{lvl['level']} {t['grapheme']}: '{w}' does not use {t['grapheme']} → /{t['phoneme']}/")
if any(w == "as" for t in phon[0]["tiles"] for w in t["examples"]):
    problems.append("Level 1 phonics examples must not include as")

# 2c. Songbook: one song per book (1–12), bonus songs outside the levels, exact lyrics for ready songs.
TIMING_DIR = os.path.join(APP, "Resources", "Content", "song_timing")


def timing_problems(song):
    """Word timing must belong to this exact recording and cover every displayed word in order."""
    import hashlib
    out, sid = [], song["id"]
    path = os.path.join(TIMING_DIR, song["timing"])
    if not os.path.exists(path):
        return [f"{sid}: timing file {song['timing']} is missing"]
    t = json.load(open(path, encoding="utf-8"))
    if song["status"] != "ready" or not song["audio"]:
        return [f"{sid}: only a ready song with a recording can have word timing"]
    if t.get("song") != sid or t.get("audio") != song["audio"]:
        out.append(f"{sid}: timing is for {t.get('song')}/{t.get('audio')}")
    audio = next((os.path.join(APP, "Resources", "Audio", f"{song['audio']}.{e}") for e in ("m4a", "wav", "caf", "mp3")
                  if os.path.exists(os.path.join(APP, "Resources", "Audio", f"{song['audio']}.{e}"))), None)
    if audio and hashlib.sha256(open(audio, "rb").read()).hexdigest() != t.get("audioSHA256"):
        out.append(f"{sid}: {os.path.basename(audio)} changed since it was timed (SHA-256 differs): retime it")
    if t.get("status") not in ("verified", "machineChecked", "pending"):
        out.append(f"{sid}: timing status {t.get('status')!r} is not verified/machineChecked/pending")
    if t.get("status") == "machineChecked":
        chk = (t.get("checks") or {}).get("pocketsphinx") or {}
        if not chk or chk.get("unresolved") != 0:
            out.append(f"{sid}: machineChecked timing needs its cross-check numbers with no unresolved words")
    expected = [(f"s{si}.l{li}.w{wi}", tok) for si, sec in enumerate(song["sections"])
                for li, line in enumerate(sec["lines"]) for wi, tok in enumerate(line.split())]
    words = t.get("words", [])
    if [(w["id"], w["text"]) for w in words] != expected:
        out.append(f"{sid}: timing words don't match the displayed lyrics token for token ({len(words)} cues, {len(expected)} words)")
    prev = 0.0
    for w in words:
        if not w["start"] < w["end"]: out.append(f"{sid}: {w['id']} ends before it starts")
        if w["start"] < prev - 1e-4: out.append(f"{sid}: {w['id']} overlaps the word before it")
        if w["end"] - w["start"] < 0.08: out.append(f"{sid}: {w['id']} is shorter than 80 ms")
        prev = w["end"]
    if words and words[-1]["end"] > t.get("audioDuration", 0) + 0.05:
        out.append(f"{sid}: cues run past the end of the recording")
    return out


known_timing = {s_["timing"] for s_ in songbook if s_.get("timing")}
for f in sorted(os.listdir(TIMING_DIR)) if os.path.isdir(TIMING_DIR) else []:
    if f not in known_timing: problems.append(f"song_timing/{f} is not used by any song")

for lv in range(1, 13):
    n = [s_ for s_ in songbook if s_["book"] == lv]
    if len(n) != 1: problems.append(f"book {lv}: needs exactly one song (has {len(n)})")
if len(songs_by_id) != len(songbook): problems.append("songbook has duplicate song IDs")
for s_ in songbook:
    lines = [l for sec in s_["sections"] for l in sec["lines"]]
    if s_["status"] == "ready":
        if not s_["audio"]: problems.append(f"{s_['id']}: ready song has no audio ID")
        elif not any(os.path.exists(os.path.join(APP, "Resources", "Audio", f"{s_['audio']}.{e}")) for e in ("m4a", "wav", "caf", "mp3")):
            problems.append(f"{s_['id']}: recording {s_['audio']} is not bundled")
        if not lines or any(not l.strip() for l in lines): problems.append(f"{s_['id']}: ready song needs every lyric line")
        if any(not sec["lines"] for sec in s_["sections"]): problems.append(f"{s_['id']}: empty section")
    elif s_["audio"]:
        problems.append(f"{s_['id']}: a preparing song must not point at audio yet")
    if s_.get("timing"):
        problems += timing_problems(s_)
    if s_["picture"] not in asset_names: problems.append(f"{s_['id']}: picture '{s_['picture']}' missing")
if not any(s_["book"] is None for s_ in songbook): problems.append("no bonus song slot")

l1 = next(b for b in books if b["level"] == 1)
story_audio = [p["narration"] for p in l1["pages"] if p["mode"] in STORY_MODES]
for p in l1["pages"]:
    for k in ("wordAudio", "soundsAudio"):
        a_ = (p.get("card") or {}).get(k)
        if a_ and a_ not in story_audio: story_audio.append(a_)
story_audio += [s_["audio"] for s_ in songbook if s_["book"] == 1 and s_["audio"]]

# 3. Audio IDs: Swift enums + derived clips vs manifest
swift = open(os.path.join(APP, "Core", "AudioIDs.swift"), encoding="utf-8").read()
prompt_block = swift.split("enum Prompt")[1].split("var text")[0]
prompts = re.findall(r'case \w+ = "([a-z_]+)"', prompt_block)
effect_block = swift.split("enum Effect")[1].split("}")[0]
effects = re.findall(r'case \w+ = "([a-z_]+)"', effect_block)
phonemes = [g["audio"] for g in next(L for L in levels if L["level"] == 1)["graphemes"] if g["audio"]]
build_ids = phonemes + words_audio + blends + prompts + effects + [a for a in story_audio if a not in words_audio + blends] + ["music_pond_loop"]

# Every Prompt case must have on-screen text
for p in prompts:
    case = re.search(r'case (\w+) = "%s"' % p, prompt_block).group(1)
    if not re.search(r"case \.%s: return \"" % case, swift):
        problems.append(f"Prompt {p} has no text")

manifest_path = os.path.join(ROOT, "docs", "design", "level-1-audio-manifest.csv")
rows = list(csv.DictReader(open(manifest_path, encoding="utf-8")))
mids = [r["audio_id"] for r in rows]
if len(mids) != len(set(mids)):
    problems.append("manifest has duplicate audio IDs")
for r in rows:
    if r["filename"] not in (r["audio_id"] + ".wav", r["audio_id"] + ".m4a"):
        problems.append(f"manifest filename mismatch for {r['audio_id']}")
    bundled = os.path.exists(os.path.join(APP, "Resources", "Audio", r["filename"]))
    if r["status"].startswith("Ready") and not bundled:
        problems.append(f"{r['audio_id']} marked '{r['status']}' but file is missing")
    if (r["status"] in ("To record", "Needs human recording")) and bundled:
        problems.append(f"{r['audio_id']} is '{r['status']}' but a file is bundled (keep candidates out of the app)")
    p = re.search(r'case (\w+) = "%s"' % r["audio_id"], prompt_block)
    if p:
        text = re.search(r'case \.%s: return "((?:[^"\\]|\\.)*)"' % p.group(1), swift).group(1).replace('\\"', '"')
        if text != r["line_or_sound"]:
            problems.append(f"manifest line for {r['audio_id']} differs from screen text: {r['line_or_sound']!r} vs {text!r}")
missing_in_manifest = [i for i in build_ids if i not in mids]
unused_in_manifest = [i for i in mids if i not in build_ids]
if missing_in_manifest: problems.append(f"build plays clips not in manifest: {missing_in_manifest}")
if unused_in_manifest: problems.append(f"manifest lists clips the build never plays: {unused_in_manifest}")

# Swift string literals that look like audio IDs must be known
for path, _, files in os.walk(APP):
    for f in files:
        if f.endswith(".swift"):
            for lit in re.findall(r'"((?:phoneme|word|blend|prompt|cue|effect)_[a-z_]+)"', open(os.path.join(path, f), encoding="utf-8").read()):
                if lit not in mids:
                    problems.append(f"{f}: audio literal '{lit}' not in manifest")

# No synthesized audio shipped: everything in Resources/Audio must be a manifest file
audio_dir = os.path.join(APP, "Resources", "Audio")
for f in os.listdir(audio_dir):
    if f.endswith((".wav", ".m4a", ".caf", ".mp3")) and os.path.splitext(f)[0] not in mids:
        problems.append(f"unexpected audio file {f}")
present = [f for f in os.listdir(audio_dir) if f.endswith(".wav")]

# 4. Artwork
assets = {d[:-9] for d in os.listdir(os.path.join(APP, "Resources", "Assets.xcassets")) if d.endswith(".imageset")}
pond = open(os.path.join(APP, "UI", "PondBackground.swift"), encoding="utf-8").read()
required = set(re.findall(r'"([a-z_]+)"', pond.split("static let requiredAssets: [String] = [")[1].split("]")[0]))
required |= set(re.findall(r'static let \w+ = "([a-z_]+)"', pond))
for L in levels:
    for w in L["words"]:
        if w.get("picture") and w["picture"] not in assets and w["picture"] not in required:
            problems.append(f"picture '{w['picture']}' for '{w['text']}' is neither supplied nor listed as needed")
missing_art = sorted(required - assets)

print(f"Curriculum levels: {len(levels)} · Level 1 reading targets on screen: {sorted(reading_shown)}")
print(f"Level 1 listening-only words used: {sorted(listening_used)}")
print(f"Audio clips the build can play: {len(build_ids)} · manifest rows: {len(rows)} · recordings present: {len(present)}")
print(f"Artwork supplied: {sorted(assets)}")
print(f"Artwork still needed (placeholders shown): {missing_art}")
if problems:
    print("\nPROBLEMS:")
    for p in problems: print(" -", p)
    sys.exit(1)
print("\nAll content checks passed.")
