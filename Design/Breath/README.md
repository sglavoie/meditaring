# Breathing sounds

The cyclic sigh and box breathing can follow a person breathing calmly instead of the tones
(each practice's settings, **Breath cue → Human breath**). The option appears once the app has at
least one usable set.

## Sets and takes

Like the spoken focus names (`Design/Voice`), recordings come in **sets**: a few breaths by one
person in one sitting, in their own folder under `raw/` (`raw/1/`, `raw/2/`, `raw/soft/`…; any name
without `--`). Each sit breathes with one set and the next sit of that practice with another.

A set holds any number of **takes** of each part of the breath:

| File            | What                                        | Good length |
| --------------- | ------------------------------------------- | ----------- |
| `inhale.wav`    | a slow breath in through the nose           | 3–5 s       |
| `top-up.wav`    | the short second sip of a cyclic sigh       | about 1 s   |
| `exhale.wav`    | a slow breath out                           | 4–8 s       |

More takes go by `inhale-2.wav`, `exhale-3.wav` and so on. Within a sit the takes take turns, never
the same one twice in a row, so the breathing doesn't loop audibly. Three or four of each, at
different lengths (a 4 s exhale, a 6 s one, a 10 s one), give the most natural result. Every sit
picks the takes closest to the meditator's counts and stretches or squeezes them to fit exactly,
by up to double. A set needs at least one inhale and one exhale. Without a top-up, a cyclic sigh
borrows the start of an inhale for its second sip.

## Recording

1. Somewhere very quiet: a breath is soft, so room hiss and fans show more than with a voice.
   Mic 20–30 cm away and off to the side, so the air doesn't hit it and pop.
2. Breathe as you would sitting calmly, audibly but not forced. Breathe in through the nose; out
   through the nose or softly through the mouth. Leave at least half a second of silence after
   each take: the trim measures the room's hiss there.
3. Save each take in its set's folder: `raw/2/exhale-3.wav`… WAV is best (lossless).
4. Run `just breath`. For every set it reduces hiss very lightly, trims the silence, levels every
   take to the same quiet loudness and writes `Meditaring/Breath/breath-<set>--<take>.m4a`, which
   the app bundles. It reports how many takes of each kind each set has.

Recordings found elsewhere must be CC0 (no CC BY-NC), since a paid Plus may come later.
