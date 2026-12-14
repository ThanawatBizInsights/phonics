Drop finished Level 1 recordings in this folder.

- File names must match docs/design/level-1-audio-manifest.csv exactly,
  e.g. phoneme_s.wav, word_sat.wav, prompt_your_turn.wav.
- .wav is preferred (.m4a and .caf also load).
- The folder is part of the app target (synchronized group): files added here
  are bundled on the next build. No project edits needed.
- Missing clips never block a lesson. Debug builds show an orange
  "audio pending" banner and Grown-ups > Recordings lists what is still missing.
- Do not add synthesized (text-to-speech) isolated sounds or blending models.
  phoneme_s/short_a/t/p and blend_s_a_t/blend_p_a_t still need human recordings.
  The ElevenLabs instruction lines and whole words here were auto-checked and await a listening sign-off.

v1.3:
- word_sap.wav (Ava, auto-checked) is the new Level 1 word.
- blend_s_a_p ("/s/ /ae/ /p/ -> sap", on the sap word card) needs a human recording.
  Until it arrives, the card's "Hear the sounds" button shows "Audio coming later".
- song_l1_golden_drop.m4a is the Book 1 sing-along: a provisional ElevenLabs Music take,
  normalised to -16 LUFS. To change it, drop in a new file with the same name.
  Comparison and listening checklist: docs/audio-review/song-book1/scores.md.
- New songs for other books: song_l<n>_<name>.m4a, then fill in their entry in
  tools/build_songbook.py (see the README).
