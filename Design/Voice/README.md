# Spoken focus names

The body scan, loving-kindness and open awareness name each focus aloud, natural breath and
open awareness can say "let it be" midway, and natural breath and the body scan can close with
"may all beings be well". Each is a short recording, one per line of
`lines/<lang>.txt` (clip ID, a tab, then the words to say in that language).

## Languages

The voice speaks the app's language (English, French or Spanish, as iOS picks it for the app).
Every `lines/<lang>.txt` lists the same clip IDs: the English file names (`lower-legs`,
`someone-you-love`), kept whatever the language since they are file names, not words anyone
sees. Only the words after the tab change: in `lines/fr.txt`, `lower-legs` says *le bas des jambes*. French and Spanish
keep the article (*les pieds*, *los pies*); see `docs/localization-style.md`.

The words are also in the String Catalog (`Meditaring/Localizable.xcstrings`, keyed by the English
words), which is what the synthesized voice reads: a line no set has recorded is spoken by the
system's voice in that language. Keep the two in step; a test checks that they agree. A language
with no recordings at all is spoken entirely by the synthesized voice, and switches to its
recordings as soon as `just voice` bundles them.

## Sets

Recordings come in **sets**: a full reading of one language's lines, by one voice in one sitting,
in its own folder under `raw/<lang>/` (`raw/en/1/`, `raw/fr/1/`, `raw/es/soft/`…; any name
without `--`). Each sit reads from one set of the app's language, so its voice stays consistent,
and the next sit of that practice picks a different set, so "feet" doesn't sound the same every
time. A set can be partial: a line it lacks is borrowed from another set of the same language,
and a line no set has falls back to the synthesized voice.

## Recording

1. Somewhere quiet and soft, phone or mic 20–30 cm away and slightly off to the side.
2. Say each line slowly and warmly, as if to someone with their eyes closed. Leave at least half
   a second of silence after it: the trim measures the room's hiss there.
3. Save each one in its set's folder, named after its clip ID, with any audio extension:
   `raw/fr/1/lower-legs.wav` says *le bas des jambes*, `raw/es/1/someone-you-love.wav` says
   *alguien a quien quieres*… WAV is best (lossless).
4. Run `just voice`. For every language and set it reduces hiss lightly, trims the silence,
   levels each clip to the same quiet loudness and writes
   `Meditaring/Voice/<lang>--<set>--<line>.m4a`, which the app bundles (the bundle has no folders).
   It lists the lines each set is missing, and each language with no recordings yet.

Don't normalize, compress or tightly trim in your editor; `just voice` does that evenly. Gentle
noise reduction beforehand is fine.

## Adding a line or a language

If you add or rename a focus in `SessionMode`, add its line to every `lines/<lang>.txt`, and its
words to the catalog: the clip ID is the English spoken words, lower-cased, with spaces as dashes.
`just voice` stops if a language's file doesn't list the same IDs as `lines/en.txt`.

A new app language gets a `lines/<lang>.txt` (its code, as in the catalog: `de`, `it`), a
`raw/<lang>/` folder, and a usual variety for its synthesized voice in
`FocusSpeech.standardVariety`.
