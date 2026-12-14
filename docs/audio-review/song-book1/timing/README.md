# Book 1 word timing: "Pat and the Golden Drop"

**Status: `machineChecked`.** Aligned and cross-checked by machine. No one has listened to it yet.
The app highlights it. After an ear check, run
`python3 tools/align_song.py song_l1_golden_drop --set-status verified --checked-by "<name>"`.

## The recording that was timed

| | |
|---|---|
| File | `PhonicsPond/PhonicsPond/Resources/Audio/song_l1_golden_drop.m4a` (the only song in the app bundle) |
| Format | AAC, 44.1 kHz stereo, 135.000 s, start time 0 |
| SHA-256 | `685acb8d5e396b5e9b666113e0e45989648ac0ee72d5847d9c0556b89145895f` |
| Source | Loudness-normalised encode of `../full_provisional_vocal-style_A_warm_female.mp3` |
| Offset vs. that mp3 | 0 ms (cross-correlation 0.9993), so Scribe's stamps for the mp3 apply directly |

The timing file stores this hash. The app and `validate_content.py` both refuse the cues if the bundled file
changes, so a new take can't reuse them.

## Method

1. **Starting point.** ElevenLabs Scribe word stamps for the same take (`../transcripts/full_words.json`).
   All 90 words match the displayed lyrics in order.
2. **Vocal stem.** Spleeter 2-stems on the bundled m4a, so the piano and guitar don't move the boundaries.
3. **Refinement** (`tools/align_song.py`) on the stem:
   - Sung segments come from pYIN voicing plus RMS. Gaps under 60 ms are merged. Quiet accompaniment
     leakage and breaths before a phrase are trimmed.
   - Each word goes to the sung segment it overlaps most. A phrase's first word starts where the voice
     starts. Its last word ends where the voice stops, so held notes stay lit to the end.
   - Boundaries inside a legato phrase go to the deepest energy dip within ±120 ms of Scribe's boundary,
     kept clear of both words' cores.
   - Words that start with an unvoiced consonant (s, sh, f, th, h, t, p, k) start at the high-frequency
     onset, not at the vowel.
   - Every cue is at least 80 ms long. Anything between cues (intro, breaths, the instrumental break,
     outro) has no active word.
4. **Independent cross-check.** pocketsphinx forced alignment of each line on the stem
   (`tools/check_song_timing_sphinx.py`, output in `pocketsphinx_crosscheck.json`).
   - 90 of 90 words aligned.
   - Median start difference 40 ms; 90th percentile 190 ms.
   - 15 words differed by more than 120 ms. I examined each one in the spectrogram. All 15 keep the
     app cue, and the reason for each is in `crosscheck_summary.json`. Most were legato boundaries inside
     a held note, or places where pocketsphinx lost its place in "flipper,". None is unresolved.
5. **Spot checks** (`spot_checks/`, made with `tools/plot_song_timing.py`).
   - **What each plot shows:**
     - the vocal-stem spectrogram;
     - the app cues in gold, with each cue start as a green line;
     - Scribe's words in blue;
     - pocketsphinx starts as red dashes.
   - **What I looked at:**
     - **Verse 1:** `vocals_000.0-014.0.png`, `vocals_013.5-029.0.png`.
     - **Verse 2:** `vocals_033.5-047.0.png`, `vocals_046.0-063.0.png`.
     - **Chorus:** `vocals_063.0-080.0.png`, `vocals_080.0-097.0.png`. The held "Goodnight," is 74.36–76.67 s.
     - **The break:** `vocals_094.0-110.0.png`. 95.87–107.50 s is instrumental. It is not a held "pat",
       so no word is lit.
     - **Quiet ending:** `vocals_106.0-124.0.png`. The last "goodnight." runs 120.61–122.94 s.

## Previews for an ear check

These render the bundled audio and the lyrics panel frame by frame, using the same cue rules and golden
highlight as the app. They are **not** screen recordings: no Mac or simulator was available.

- `preview_verse1.mp4`: 0–29 s.
- `preview_full_song.mp4`: the whole song.

To capture the real thing on a Mac, see the README (`xcrun simctl io booted recordVideo`).

## Key cues

| Word | ID | Start–end (s) |
|---|---|---|
| Pat (first sung word) | s0.l0.w0 | 0.94–1.52 |
| sat | s0.l0.w1 | 1.52–2.16 |
| by (held) | s0.l0.w2 | 2.28–3.43 |
| “Are | s0.l3.w0 | 21.03–21.73 |
| Goodnight, (1st, chorus) | s2.l0.w0 | 67.70–68.79 |
| Goodnight, (2nd) | s2.l0.w2 | 71.05–72.14 |
| Goodnight, (3rd, held) | s2.l1.w0 | 74.36–76.67 |
| pat. (end of chorus) | s2.l3.w6 | 94.33–95.87 |
| The (quiet ending) | s3.l0.w0 | 107.50–107.65 |
| goodnight.” (last word) | s3.l1.w5 | 120.61–122.94 |

## Re-running

The Python environment used:
- Python 3.10;
- `spleeter` (tensorflow 2.12);
- `librosa`, `soundfile`, `scipy`;
- `pocketsphinx`.

```bash
spleeter separate -p spleeter:2stems -o stems PhonicsPond/PhonicsPond/Resources/Audio/song_l1_golden_drop.m4a
```

```bash
python3 tools/check_song_timing_sphinx.py stems/song_l1_golden_drop/vocals.wav PhonicsPond/PhonicsPond/Resources/Content/song_timing/song_l1_golden_drop.timing.json docs/audio-review/song-book1/timing/pocketsphinx_crosscheck.json
```

```bash
python3 tools/align_song.py song_l1_golden_drop --song song.l1 --scribe docs/audio-review/song-book1/transcripts/full_words.json --vocals stems/song_l1_golden_drop/vocals.wav --check docs/audio-review/song-book1/timing/crosscheck_summary.json
```
