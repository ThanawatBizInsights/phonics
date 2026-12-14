# Book 1 song – "Pat and the Golden Drop": demo comparison

**Status: provisional. Nobody has listened to these yet.** I can't hear audio. Take A was picked
from the measurements below and the brief's style, not by ear. Please listen to all four files
before the song ships.

## How they were made

- ElevenLabs Music, `eleven_music_v2_5`, `lyrics_type: custom`, the exact lyrics from the brief.
- Shared prompt: slow bedtime lullaby around 72 BPM, small melodic range, clear pauses between
  sung lines, soft felt piano with very light acoustic guitar, close clear lead vocal in General
  American English, no spoken intro, no ad-libs, minimal reverb.
- **Singing with a chosen voice isn't available.** The music node has a `voice` input, but a run with
  library voices wired in was refused ("Singing with a voice is not available yet"). Nothing was
  charged. The three demos therefore differ only by one vocal-style sentence in the prompt, so they
  are **vocal-style takes**, not specific voices:
  - **A:** "warm adult female voice singing softly like a mother's bedtime lullaby"
  - **B:** "gentle adult male voice, soft and reassuring, clear consonants"
  - **C:** "bright, youthful-sounding adult voice, playful yet calm"
- Exactly 3 demos (Verse 1 + Chorus, 60 s each) and 1 full take (all four sections, 135 s).
  Nothing was regenerated.

## Demos (Verse 1 + Chorus)

| | A – warm female | B – gentle male | C – bright youthful |
|---|---|---|---|
| File | `demo_A_vocal-style_warm_female.mp3` | `demo_B_vocal-style_gentle_male.mp3` | `demo_C_vocal-style_bright_youthful.mp3` |
| Scribe vs. lyrics (52 words) | all 52 in order | all 52 in order | all 52 in order |
| "sap" / "sat" / "pat" heard | yes / yes / yes | yes / yes / yes | yes / yes / yes |
| Spoken intro or ad-libs | none | none | none |
| Tempo (librosa) | 144 BPM, i.e. ~72 at half-time | 144 (~72) | 144 (~72) |
| Gaps between lines | steady 1.2–1.6 s | ~10 s gap before the chorus (25.6 → 35.7 s) | fastest; ~2 s gap before "a gentle pat" |
| "sap" length | 0.44 s | 0.60 s | 0.52 s |
| Loudness / range | −14.9 LUFS / 6.7 LU | −14.6 LUFS / 7.6 LU | −13.8 LUFS / 9.8 LU |
| Peak | −1.1 dBFS | −1.9 dBFS | −1.5 dBFS |

Scribe wrote "Goodnight" as "Good night" in all three. That's a spelling difference, not a sung
error. The word timings differ between the takes, so these are real alignments, not the lyrics
echoed back.

**Pick: A.** It has the evenest phrasing (steady breaths between lines, which suits a child
following the text by hand), the calmest dynamics, and the warm lullaby style the brief asked for
first. B's long gap before the chorus and C's wider dynamics and quicker pace fit a bedtime song
less well. **Your ears overrule this.**

## Full take (provisional)

- File: `full_provisional_vocal-style_A_warm_female.mp3`. Bundled as
  `Resources/Audio/song_l1_golden_drop.m4a` (AAC 128 kb/s, 44.1 kHz stereo, 135 s).
- Bundled loudness: −16.0 LUFS integrated, peak −3.0 dBFS, range 4.5 LU (two-pass loudnorm,
  in line with the spoken clips). It ends with a fade (last 1.5 s average −51 dB) and has no
  silent gaps of 1.5 s or more.
- Scribe: all 90 lyric words, in order, through Verse 1, Verse 2, Chorus and Quiet ending.
- **Check by ear:** Scribe stretched the word "pat." across 94.4–107.5 s. That is very likely an
  instrumental break after "a gentle pat" before the Quiet ending, but it could also be a long held
  note. Please listen there.

### Line times (from the word timing the app uses)

The earlier table here was wrong: it was built from Scribe's word list by matching the first "the"
of the song to line 2, which shifted lines 2–3 by several seconds. These rows come from
`Resources/Content/song_timing/song_l1_golden_drop.timing.json`: the first word's start and the
last word's end, timed on the bundled `song_l1_golden_drop.m4a`. See `timing/README.md`.

| Start s | End s | Section | Line |
|---|---|---|---|
| 0.94 | 6.47 | Verse 1 | Pat sat by the pond one night. |
| 7.52 | 13.10 | Verse 1 | The moon was round and softly bright. |
| 14.16 | 19.76 | Verse 1 | A golden drop hung on a tree. |
| 21.03 | 28.23 | Verse 1 | “Are you crying?” whispered Pat. “Tell me.” |
| 34.26 | 39.81 | Verse 2 | Mama came and looked up too. |
| 40.64 | 46.48 | Verse 2 | “That little drop is sap,” she said. |
| 47.29 | 56.34 | Verse 2 | “It flows inside the tree.” Pat smiled, |
| 56.46 | 62.23 | Verse 2 | Then took her flipper, off to bed. |
| 67.70 | 73.17 | Chorus | Goodnight, pond. Goodnight, tree. |
| 74.36 | 79.77 | Chorus | Goodnight, little drop of sap. |
| 80.98 | 86.49 | Chorus | Mama tucked the blanket in |
| 87.28 | 95.87 | Chorus | And gave Pat’s head a gentle pat. |
| 107.50 | 113.35 | Quiet ending | The pond went still. The stars shone bright. |
| 114.30 | 122.94 | Quiet ending | Pat closed his eyes. “Goodnight, goodnight.” |

Between lines there is no active word: the intro (0–0.94 s), the breaths between phrases, the
instrumental break (95.87–107.50 s) and the outro after 122.94 s.

## Listening checklist

- [ ] Melody is calm and singable; nothing startling for a 4–6-year-old at bedtime.
- [ ] Every word is clear, especially **sap**, **sat** and **pat** (short /æ/, no added "uh").
- [ ] General American accent throughout.
- [ ] Lyrics match the screen word for word, including "Then took her flipper, off to bed."
- [ ] The 94–107 s stretch is an instrumental break, not a smeared note.
- [ ] Volume sits comfortably next to the word clips and the background music.
- [ ] If you'd rather use B or C, or a different take, swap `song_l1_golden_drop.m4a` (same name)
      and update the credit in `tools/build_songbook.py`.
