# Book 1 spoken clips (checked separately from the singing)

| File | What | Status |
|---|---|---|
| `word_sap_ava.mp3` | ElevenLabs TTS take, Ava – Clear Warm Educator (`eleven_multilingual_v2`), text "sap." | source take |
| `word_sap.wav` | The same take, 44.1 kHz mono. Bundled as `Resources/Audio/word_sap.wav` | **Ready – auto-checked; needs your listening sign-off** |
| `blend_s_a_p_CANDIDATE.wav` | /s/ … /æ/ … /p/ … sap, cut from `word_sap` with `tools/make_segmented_model.py` | **Rejected – needs a human recording** (not bundled) |

## word_sap: automated checks

- `tools/audio_review.py`: OK. 0.74 s; /æ/ F1 865 Hz, F2 3019 Hz; final release −17.6 dB; peak −0.8 dBFS;
  −16.1 LUFS (the existing `word_sat` is −16.0).
- Frame by frame:
  - 0–110 ms: /s/ (energy only above 4 kHz).
  - 120–260 ms: vowel.
  - 270–430 ms: closure, with a small burst around 350 ms.
  - 445–505 ms: a low lip pop below 150 Hz, with 300–2000 Hz about 50 dB under the vowel.

  So there is no voiced "uh" after the /p/.
- Not run through Scribe: on earlier TTS clips Scribe just echoed the prompt, so it proves nothing here.

## blend_s_a_p: why it was rejected

Built with `--seg 0.000:0.108 --seg 0.140:0.250 --seg 0.435:0.475 --hold 0.6` (0.6 s gaps, then the whole word).

- The /s/ is about 28 dB quieter than the vowel. `audio_review.py` reads it as a long silence at the start.
- The /p/ on its own is only a low pop, which is close to inaudible.

A child would hear "… a … … sap". The repo's rule is no synthesized sound models, so the sap card's
**Hear the sounds** button shows "Audio coming later" until a person records "/s/ /æ/ /p/ → sap"
(no added vowels) and saves it as `Resources/Audio/blend_s_a_p.wav`.

## Listening checklist

- [ ] `word_sap`: short /æ/ as in "cat", a crisp /s/, the /p/ released with no "uh", General American.
- [ ] Its volume matches `word_sat` and `word_pat` on the sat/pat cards.
