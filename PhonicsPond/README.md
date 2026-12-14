# Phonics Pond (iPad and iPhone, SwiftUI)

An original phonics app for a 6-year-old Thai learner of English. Landscape only. iPad is laid out on an
11-inch canvas (1194 × 834 pt) and scaled to other iPads; iPhone (v1.4) uses a compact 1194 × 600 canvas
with its own layout for every screen.

## v1.4: Word-by-word sing-along, and iPhone

**The highlight follows the singing.** On the sing-along, the word being sung gets a soft golden
background. "Pat" lights up as it is sung, then "sat", then "by", and so on. The full line stays in dark
Andika and every word keeps the same padding, so nothing moves or reflows. Only the lyrics panel scrolls,
gently, to keep the sung line in view; with Reduce Motion it jumps instead. The layout is unchanged:
picture and title on the left; Play/Pause, Restart, the time, the (now draggable) progress bar and the
lyrics on the right; **Learn the words** below.

| Event | What the highlight does |
|---|---|
| Play | follows `AVAudioPlayer.currentTime`, the source of truth, redrawn up to 30 times a second |
| Pause | freezes on the current word |
| Play again | carries on from the real audio position |
| Restart | back to 0:00, no word lit, lyrics scrolled back to Verse 1 |
| Seek (drag or tap the bar; VoiceOver: swipe up/down = ±5 s) | the right word and line at once, even while paused |
| Intro, breaths between phrases, instrumental break, outro | no word lit |
| Held note | stays lit until the singer stops |
| Song ends | no word lit, Learn the words ready |
| Learn the words, page turn, Back, Home, background | playback and highlighting stop; reopening the book starts at Page 1, paused at 0:00 |

**Which books have it.** Only Book 1, timed to its bundled recording
`Resources/Audio/song_l1_golden_drop.m4a` (SHA-256 `685acb8d…5895f`, 135.0 s). Books 2–12 and the bonus song
have no recordings yet; their pages show the lyrics (or "coming soon") with no highlight. Grown-ups ›
Recordings lists each song's word-timing status.

**How it is stored.** `Resources/Content/song_timing/<audio>.timing.json`, named by the song's `timing`
field in `songbook.json`. It has one cue per displayed word: an `id` `s<section>.l<line>.w<word>` (so the four
"Goodnight," and the two "pat"s are all distinct), the `text` exactly as displayed (punctuation included),
and `start`/`end` in seconds. The lyrics in `songbook.json` are untouched. The file records the recording's
SHA-256 and the app checks it on load (`Core/SongTiming.swift`), so a new take dropped in under the same
name turns highlighting **off** until it is retimed; it never replays old cues. `validate_content.py` checks
the same thing, plus token-for-token coverage of the lyrics, ordered and non-overlapping cues of at
least 80 ms, and the status.

**Status.** `verified` (checked by ear), `machineChecked` (aligned and cross-checked by machine, not yet
heard), or `pending` (no highlight). Book 1 ships as **machineChecked**. Its method, numbers, spot-check
plots and preview videos are in `docs/audio-review/song-book1/timing/README.md`. After listening, mark it:

```bash
python3 tools/align_song.py song_l1_golden_drop --set-status verified --checked-by "your name"
```

### How to time a new song

Never spread words evenly or estimate from the tempo. If the vocals can't be aligned, leave `timing: null`
(lyrics still show, no highlight).

1. Bundle the final `song_l<n>_<name>.m4a`, mark the song `ready` and fill in the exact lyrics in `tools/build_songbook.py`.
2. Get Scribe word timestamps for that exact file (`docs/audio-review/.../transcripts/full_words.json`).
3. Split the vocals: `spleeter separate -p spleeter:2stems -o stems <file>` (Python 3.10 venv).
4. Align: `python3 tools/align_song.py <audio> --song song.l<n> --scribe <words.json> --vocals stems/<audio>/vocals.wav`.
5. Cross-check: `python3 tools/check_song_timing_sphinx.py stems/<audio>/vocals.wav <timing.json> <out.json>`.
   Look at every word over 120 ms with `tools/plot_song_timing.py`, fix it or write down why the cue stands,
   then re-run `align_song.py ... --check <summary.json>`.
6. Watch a preview with the audio: `python3 tools/render_timing_preview.py <audio> --from 0 --to 30`.
7. Set `"timing": "<audio>.timing.json"` in `build_songbook.py`, then run `build_songbook.py` and `validate_content.py`.

**iPhone (landscape).** The project now targets iPhone and iPad (`TARGETED_DEVICE_FAMILY 1,2`, landscape
only on both). On iPhone, `CanvasSize.isCompact` selects a 1194 × 600 canvas, and each screen uses its compact
layout: three Home cards in a row; shelf covers with the picture beside the words; a shorter story scene above
the words and controls; a 260-pt sing-along picture with the controls and about four lyric lines beside it;
the word card with its picture to the left; the Phonics sound beside Pat; and the sticker beside its buttons.
Control rows are 80 instead of 76 on the canvas, so they are at least 44 pt even on an iPhone SE (scale 0.559),
while labels keep their iPad size and still fit their pills. The retired Level 1 lesson screens (reachable
only from Grown-ups) keep the iPad canvas and are letterboxed. Launch with `-compactLayout` to see the phone
layout on an iPad simulator.

### v1.4 manual checklist (iPad and iPhone simulators)

1. Book 1 → Play: "Pat" lights up on the first sung note (0.94 s), then "sat", "by"… The highlight is golden, the text stays dark, and nothing shifts.
2. Pause on a word: it stays lit. Play: it carries on from there.
3. Drag the bar to about 1:15: "Goodnight," (held) is lit at once and the chorus line scrolls into view.
4. Drag to about 1:41 (instrumental break): nothing is lit.
5. Restart: nothing lit, lyrics back at Verse 1.
6. While it sings, tap Learn the words: silence, the trophy, then the sap card. Back to books and reopen: Page 1, paused at 0:00.
7. Reduce Motion on: the lyrics jump to the line instead of gliding.
8. Repeat 1–6 on an iPhone (e.g. iPhone 16 and iPhone SE, landscape): nothing is clipped, and every screen in the manual check below fits.
9. Compare the highlight with your ear across the whole song; report any word that is early or late.

## v1.3: Sing along → Learn the words → Earn a reward

Every book now opens on an illustrated **sing-along** (Page 1). Next come the **word cards**
("Learn the words"), then the story pages. Book 1, **"Pat and the Golden Drop"**, is the complete example:

| Page | What it is |
|---|---|
| 1 | Sing-along: picture, title, **Play/Pause**, **Restart**, time and progress bar next to the lyrics; exact lyrics in large Andika, scrolled by hand |
| 2 | Word card **sap**: "Liquid that moves through a plant or tree." · "Pat saw a drop of sap." · Hear sap · Hear the sounds (/s/ /æ/ /p/ → sap) |
| 3 | Word card **sat**: "Rested on a seat or on the ground." · "Pat sat by the pond." |
| 4 | Word card **pat**: "A gentle tap with your hand." · "Mama gave Pat a gentle pat." |
| 5–9 | The five story pages (unchanged IDs `l1.p1`…`l1.p5`) |

- **The song never starts by itself.** Opening or reopening a book lands on the sing-along, paused at 0:00.
- **One sound at a time.** Play stops any spoken clip and holds the background music. A spoken clip
  stops the song. Turning the page, "Learn the words", Back, Home, leaving the book and the app going
  to the background all stop the song and rewind it. The rules live in `SongPlayback` (`Core/Songbook.swift`),
  which is unit-tested. `Audio/SongPlayer.swift` plays the bundled file offline.
- **Highlighting**: superseded in v1.4 by word-by-word timing (above).
- **Rewards are unchanged.** Every page, the song and the cards included, earns its small trophy on its
  first finish. The big trophy comes after the last story page. Trophies earned before the update are kept,
  and a finished Level 1 stays finished.
- **Books 2–12** have a sing-along page that says **"New song coming soon"**, and their shelf covers say so too.
- **Bonus sing-along** (shelf header): "Where the Lanterns Lead", outside the levels and coming soon.
  It awards nothing and never unlocks a level.
- Songs are stored in `Resources/Content/songbook.json`, written by `tools/build_songbook.py`:
  `id`, `book` (or `null` for a bonus), `title`, `status` (`ready`/`preparing`), `audio`, `picture`,
  `sections` (label + exact lines), `timing` (v1.4: word-timing file or `null`), `credit`. To add a song for a book:
  1. Put `song_l<n>_<name>.m4a` in `Resources/Audio/`.
  2. Fill in its entry (status `ready`, audio, lyrics).
  3. Run `python3 tools/build_songbook.py && python3 tools/validate_content.py`.

  Word cards are pages in `tools/build_storybooks.py` (`card_page(...)`).
- **Art:** the new Book 1 cover and the sap card picture are ElevenLabs images (`docs/design/source/book1-art/`).
- **Song:** a provisional ElevenLabs Music take. See `docs/audio-review/song-book1/scores.md` and listen
  before release.

### v1.3 manual checklist (simulator)

1. Storybook → Book 1: Page 1 of 9 is the sing-along, showing **Play** and `0:00`.
2. Play → Pause → Play: the song carries on from where it paused. Restart: back to the beginning.
3. Lyrics: the whole song scrolls by hand. Every line matches `scores.md`.
4. While it plays: Learn the words → small trophy → **Learn the words** → the sap card, and the song is silent.
5. Hear sap plays the word. Hear the sounds shows "Audio coming later" until a human recording arrives.
6. Back to books while singing, then reopen: paused at 0:00. Same after pressing Home on the iPad.
7. Music on: the background loop pauses while the song plays and comes back after.
8. Airplane mode: everything above still works.
9. Book 2's cover says "new song coming soon". **Bonus sing-along** shows the Lanterns page, coming soon.
10. Larger Text (Accessibility sizes): Play, Restart, Learn the words and the card buttons are not clipped.

## v1.1: Storybook, Phonics, Stickers

- **Home** has three large cards (Storybook, Phonics, Stickers) with Pat by the pond, plus a hold-to-open
  **Grown-ups** lock. Cards come from one array in `UI/V11/HomeView.swift`, and the row below is kept clear
  for future activities.
- **Storybook shelf**: 12 illustrated covers on two screens of six. A cover is open, finished (big trophy),
  locked, or coming soon. Unlocked covers say **Open book** (unfinished) or **Read again** (finished).
- **Every book opens at Page 1**, from the shelf, Grown-ups › Books or the level trophy's Next level, whether it's new,
  unfinished or finished. A short trip to the background keeps the open page. Leaving the book and opening it again
  starts at Page 1. Earned trophies, unlocks and sticker practice are kept, and rereading never awards a duplicate.
- **Story pages** work for books of any length (Level 1 has 5). Each page shows:
  - Back to books, "Level 1 · Page X of Y", and Read to me.
  - The layered scene, the line, and one to three word chips.
  - Hear sounds (where set), and previous/next. The last page shows Finish story.
- **Trophies**: the first finish of a page earns a small trophy, and finishing every required page earns
  the level's big trophy. Both are saved in one write with the unlock. Rereading never awards a duplicate.
- **Phonics** is one "Listen and repeat" screen.
  - A level menu (unlocked levels only) and IPA sound tabs (Level 1: /s/ /æ/ /t/ /p/).
  - The large sound with Pat and the gesture picture, one **Hear sound** button, and "Your turn!".
  - **Try these words**: rows with fixed picture, word and speaker columns. The speaker is labelled "Hear pat".
  - No mouth pictures or mouth instructions. The `mouth_*` art stays in the asset catalog for a later
    pronunciation update. There are no video controls in this release.
- **Stickers**: random word or sound from completed levels only, with no repeats until the pool is used up.
  There's an optional single-level filter and My trophies. With nothing finished, it says
  "Finish Level 1 to start sticker practice."
- **Levels**: only Level 1 ("Pat by the Pond") is `ready`. Levels 2–12 are `draft`: they have titles,
  covers, story beats and target words, but no lines or scenes, so they stay "coming soon".
  To finish a level:
  1. Write its lines and layers in `tools/build_storybooks.py`.
  2. Set it to `ready`.
  3. Run `tools/build_storybooks.py` and `tools/validate_content.py`.
- **Controls in a row line up.** Buttons, word chips and speakers sharing a row use one height, one padding,
  and one centre line (`ControlMetrics`, `PillLabel`, `alignedRow()` in `UI/V11/V11Components.swift`).
  - On story pages, Previous page stays at the left edge and Next page / Finish story at the right, on the same
    row as the word chips.
  - Control labels follow the system text size, capped at about Accessibility 1. They wrap to two lines
    rather than being cut off.
  - The story row stacks the word chips above the navigation when it doesn't fit.
  - A control with no recording shows a small clock inside the button instead of a caption below it.
- The old five-stone Level 1 lessons are retired from navigation. Their code (`LessonView`,
  `UI/Activities`, `LegacyLessonHomeView`) is kept.

### Background music

- **The track:** `Resources/Audio/music_pond_loop.wav` is one original instrumental loop, generated with
  ElevenLabs Music in instrumental mode.
- **How the loop was made:**
  - Cut at 42.0 s, before the source fade-out.
  - A 2 s equal-power crossfade into the head.
  - −23 LUFS.
  - Bundled as 16-bit WAV, because an IMA4 CAF clicked at the seam.
  - Rebuild it with `tools/make_music_loop.py`.
- **Status:** the loop is auto-checked but still needs your listening sign-off. The seam preview is
  `docs/audio-review/music_loop_seam_preview.wav`.
- **Playback (`Audio/MusicPlayer.swift`):**
  - One player for the whole app.
  - Low under story and phonics screens (0.16), a little louder elsewhere (0.28).
  - Ducks to 0.05 while any teaching clip plays.
  - Pauses when the app leaves the foreground, and resumes only if **Grown-ups → Settings → Background
    music** is on. That setting is saved.

### Voice on hold

- **Waiting for recordings:** story narration (`story_l1_p1…p5`), phonemes and blends.
- **Controls without a recording** are disabled, with a "coming later" caption and the accessibility label
  "… Audio coming later".
- **Pages never need audio** to be read or finished.
- **The Ava word clips still play.**
- **No text-to-speech or voice selection** is in this update.

## Open, run, test

Requirements: Xcode 16 or later (the project uses synchronized folders), iOS 17 SDK.

1. Open `PhonicsPond/PhonicsPond.xcodeproj`.
2. Select the **PhonicsPond** scheme and an **iPad Pro 11-inch** / **iPad Air 11-inch** simulator, or an
   **iPhone** simulator (rotate to landscape).
3. Set your team under Signing & Capabilities if you run on a device (bundle ID `app.phonicspond.PhonicsPond`).
4. Run (⌘R). Test (⌘U) runs the unit tests and the UI flow tests.

Manual check on the simulator:
1. Home → each of the three cards.
2. Storybook: both shelf screens.
3. Read all nine Level 1 pages (song, three word cards, five story pages); each first finish shows a small trophy, and Finish story shows the big trophy.
4. Open an unfinished book and a finished one (Read again): both start at Page 1. Trophies and unlocks are unchanged
   after rereading, and no new trophy appears.
5. Press Home during a book and come back: the same page is still open.
6. Stickers: random word and sound, then the Level 1 filter.
7. Phonics: four IPA tabs, one Hear sound, example rows aligned, and no mouth pictures.
   Repeat steps 3 and 7 at Settings › Accessibility › Display & Text Size › Larger Text (Accessibility sizes):
   labels fit and rows stay aligned.
8. Music keeps looping across screens and stays lower on story pages.
9. Grown-ups → Settings → Background music Off survives a relaunch.

From the command line:

```bash
xcodebuild test -project PhonicsPond/PhonicsPond.xcodeproj -scheme PhonicsPond -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)'
```

```bash
xcodebuild test -project PhonicsPond/PhonicsPond.xcodeproj -scheme PhonicsPond -destination 'platform=iOS Simulator,name=iPhone 16'
```

Record the first verse on a booted simulator (start, play the song, stop after about 30 s with Ctrl-C):

```bash
xcrun simctl io booted recordVideo --codec h264 first_verse.mp4
```

Checks that run without Xcode (content, audio list, Swift syntax):

```bash
python3 tools/validate_content.py
```

```bash
pip install tree-sitter tree-sitter-language-pack && python3 tools/check_swift_syntax.py
```

## Audio status (Level 1)

35 voice clips (plus the music loop and the Book 1 song) are bundled in `Resources/Audio/`. They use one General American ElevenLabs voice (Ava – Clear Warm Educator) and include every instruction and cue line plus the 8 whole words (v1.3 adds `word_sap`). Each passed automated checks: the line matches the screen text, /æ/ formants, the final consonant is released, and nothing is clipped. **No one has listened to them yet.** Their status is "Ready – auto-checked; needs your listening sign-off".

These 7 clips are **Needs human recording**: `phoneme_s`, `phoneme_short_a`, `phoneme_t`, `phoneme_p`, `blend_s_a_t`, `blend_p_a_t`, and (v1.3) `blend_s_a_p`. The sap model cut from `word_sap` lost its quiet /s/ and its /p/, so it's in `docs/audio-review/spoken/` for reference only. The ElevenLabs takes added vowels or letter names, so they're kept out of the app. They're in `docs/audio-review/rejected/` for reference. Until the recordings arrive, "hear the sounds" and letter taps show the debug "audio pending" banner.

Details for every take are in `docs/design/level-1-audio-manifest.csv` and `docs/audio-review/`. To re-run the acoustic checks:

```bash
python3 tools/audio_review.py PhonicsPond/PhonicsPond/Resources/Audio
```

## Where to put recordings

Drop finished `.wav` files into **`PhonicsPond/PhonicsPond/Resources/Audio/`**, named exactly as in
`docs/design/level-1-audio-manifest.csv` (for example `phoneme_s.wav`, `word_sat.wav`, `prompt_your_turn.wav`).
The folder is synchronized with the app target, so the next build bundles them; no project edits.
Then change the row's status in the CSV from "Needs human recording" to "Ready …" and run `tools/validate_content.py`. It fails if a "Needs human recording" clip is bundled, or if a "Ready" clip is missing.

Missing recordings never block a lesson. In Debug builds an orange "audio pending" banner names the clip,
and **Grown-ups → Recordings** lists every clip with its status and a play button.
Do not add text-to-speech phonemes or word models.

The Book 1 song is `song_l1_golden_drop.m4a` (status "Ready – provisional; needs your listening sign-off"). Replace it with a file of the same name to change the take.

## Where to put artwork

Add images to `Resources/Assets.xcassets` using the names in `docs/design/level-1-asset-list.md`.
Anything missing shows a marked "art needed" placeholder with the asset name.

## Structure

| Folder | Contents |
|---|---|
| `PhonicsPond/App` | App entry, `AppModel` (routes, content, store, audio) |
| `PhonicsPond/Core` | Pure logic: curriculum + eligibility validator, storybooks + trophies + sticker pools (`Storybook.swift`), progress, lesson plan, Word Builder, tracing, audio IDs |
| `PhonicsPond/Audio` | `AudioPlayer` (one speech channel, stop-before-play, interruptions, missing files); `MusicPlayer` (looping background music, ducking) |
| `PhonicsPond/UI/V11` | v1.1 Home, shelf, story pages, trophy overlays and shelf, Phonics, Stickers, shared kit components |
| `PhonicsPond/UI` | Theme, components, root routing, Parent Area, retired lesson screens |
| `PhonicsPond/UI/Activities` | Picture tap, sound cards, review, offline card, oral blend, trace, Word Builder, last sound, read words, grown-up check, finish |
| `PhonicsPond/Resources/Content` | `curriculum.json` (Levels 1–12), `storybooks.json` (12 books), `phonics_examples.json`, `lesson_level1.json` (retired lessons) |
| `PhonicsPondTests` | Content eligibility, storybooks, trophies, unlocks, sticker pools, old-save decoding, music, Word Builder, tracing, audio player |
| `PhonicsPondUITests` | Home destinations, 12 covers, read + resume, trophies once, missing audio, sticker filter, music toggle, Reduce Motion |
| `tools/` | Generators for the curriculum JSON, recording list and Xcode project; validators |

`curriculum.json` is generated by `tools/build_curriculum.py`; `storybooks.json` and `phonics_examples.json` by `tools/build_storybooks.py`; the Xcode project by `tools/gen_xcodeproj.py`;
the recording list by `tools/build_audio_manifest.py`.

## Motion and feedback

- The pond background never moves. Pat and friends are separate cut-out layers that sway around their feet, each at a different rhythm. Tapping one gives a single brief wobble.
- Text, word tiles and navigation never move. Attention cues are a softly fading ring, not a bounce.
- Reduce Motion (Settings › Accessibility › Motion) stops all sway and replaces the tap wobble with a soft glow. For UI tests, the `-reduceMotion` launch argument does the same.
- Idle motion pauses when a screen is offscreen or the app isn't active.
- Buttons give a brief press-and-release; with Reduce Motion they only change brightness.
- The letter, word or picture whose clip is playing gets a butter highlight right away.
- A new tap stops the current clip first. "next" ignores double taps.
- A soft chime marks a completed activity. The next instruction waits for it, so effects never overlap narration. Phonics buttons make no sound except their teaching audio.

## Fonts

Andika Regular/Bold (SIL Open Font License, `Resources/Fonts/Andika-OFL.txt`) for the single-storey a and g.
Registered at launch, so no Info.plist entry is needed.
