#!/usr/bin/env python3
"""Writes Resources/Content/songbook.json: one bedtime sing-along per book, plus bonus songs.

Format (one entry per song):
  id         "song.l1" for a book's song, "song.bonus.<name>" for a bonus song
  book       the book's level (1–12), or null for a bonus song outside the numbered progression
  title      shown above the lyrics
  status     "ready" (recording bundled) or "preparing" (shown as "New song coming soon")
  audio      clip ID in Resources/Audio (ready songs only); null while preparing
  picture    asset shown beside the lyrics (the book's cover until a scene is made)
  sections   [{label, lines}]: the exact sung lyrics, line by line. Never paraphrase.
  timing     word timing file for this exact recording (Resources/Content/song_timing/<audio>.timing.json,
             written by tools/align_song.py), or null: the app shows the lyrics for manual scrolling
             and highlights nothing. The file carries the recording's SHA-256, so a new take needs new
             timing; status "pending" also turns highlighting off.
  credit     where the recording came from

To add a song for Books 2–12: put its lyrics in SONGS below with status "preparing", add the
recording to Resources/Audio and a manifest row, then set status "ready" and its audio ID.
tools/validate_content.py checks the rules above.
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CONTENT = os.path.join(ROOT, "PhonicsPond", "PhonicsPond", "Resources", "Content")

BOOK1 = {
    "id": "song.l1", "book": 1, "title": "Pat and the Golden Drop", "status": "ready",
    "audio": "song_l1_golden_drop", "picture": "song_scene_l1",
    "sections": [
        {"label": "Verse 1", "lines": [
            "Pat sat by the pond one night.",
            "The moon was round and softly bright.",
            "A golden drop hung on a tree.",
            "“Are you crying?” whispered Pat. “Tell me.”"]},
        {"label": "Verse 2", "lines": [
            "Mama came and looked up too.",
            "“That little drop is sap,” she said.",
            "“It flows inside the tree.” Pat smiled,",
            "Then took her flipper, off to bed."]},
        {"label": "Chorus", "lines": [
            "Goodnight, pond. Goodnight, tree.",
            "Goodnight, little drop of sap.",
            "Mama tucked the blanket in",
            "And gave Pat’s head a gentle pat."]},
        {"label": "Quiet ending", "lines": [
            "The pond went still. The stars shone bright.",
            "Pat closed his eyes. “Goodnight, goodnight.”"]},
    ],
    # Word cues aligned to the vocals of this take (status machineChecked: not yet reviewed by ear).
    "timing": "song_l1_golden_drop.timing.json",
    "credit": "ElevenLabs Music (eleven_music_v2_5), vocal-style take A: warm adult female. Provisional.",
}

storybooks = json.load(open(os.path.join(CONTENT, "storybooks.json"), encoding="utf-8"))["books"]
songs = [BOOK1]
for b in sorted(storybooks, key=lambda b: b["level"]):
    if b["level"] == 1:
        continue
    songs.append({"id": f"song.l{b['level']}", "book": b["level"], "title": b["title"], "status": "preparing",
                  "audio": None, "picture": b["cover"], "sections": [], "timing": None, "credit": None})

songs.append({"id": "song.bonus.lanterns", "book": None, "title": "Where the Lanterns Lead", "status": "preparing",
              "audio": None, "picture": "book_cover_01", "sections": [], "timing": None, "credit": None})

with open(os.path.join(CONTENT, "songbook.json"), "w", encoding="utf-8") as f:
    json.dump({"version": 1, "songs": songs}, f, ensure_ascii=False, indent=1)
    f.write("\n")
print("songs", len(songs), "· ready", [s["id"] for s in songs if s["status"] == "ready"])
