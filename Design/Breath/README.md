# Breathing sounds

The cyclic sigh and box breathing can follow a person breathing calmly instead of the tones
(each practice's settings, **Breath cue → Human breath**). The option appears once the app has at
least one usable set.

## Sets and takes

Like the spoken focus names (`Design/Voice`), recordings come in **sets**: a few breaths by one
person in one sitting, in their own folder under `raw/` (`raw/1/`, `raw/2/`, `raw/soft/`…; any name
without `--`). Each sit breathes with one set and the next sit of that practice with another.

A set has a **take for every whole second** a count can be, named for its length:

| Files                              | What                                   | Takes |
| ---------------------------------- | -------------------------------------- | ----- |
| `inhale-2.wav` … `inhale-10.wav`   | a slow breath in through the nose      | 9     |
| `exhale-2.wav` … `exhale-15.wav`   | a slow breath out                      | 14    |
| `top-up.wav`                       | the short second sip of a cyclic sigh, about 1 s | 1 |

That covers every count of both practices: box breathing's 2–10 s in and out, and the cyclic
sigh's 2–6 s in and 3–15 s out. Inhales and exhales are separate takes, so there are no
combinations to record: a sigh of 3 in and 6 out plays `inhale-3`, `top-up`, then `exhale-6`, and
box breathing uses the same files. The top-up is the same for every count.

**The app never speeds a take up or slows it down**: each one plays at the pace it was breathed,
so the cadence comes from the recording. A 6 s exhale plays `exhale-6`, and nothing else. For
variety within a sit, record more takes of the same count, `exhale-6-2.wav`, `exhale-6-3.wav`
(or `top-up-2.wav`): they take turns, never the same twice in a row. With one take per count,
every breath of a sit sounds the same.

So **breathe each take for its whole count**, with a timer in view, from the first audible air to
the last. A breath that ends a little early is fine: the step stays quiet until the next one. One
that runs past its count is cut short with a quick fade. `just breath` measures each take after
trimming its silence, warns when one runs past its count or falls well short of it, and lists the
counts each set is still missing.

A set missing some counts still plays: the nearest count it has stands in, the shorter on a tie,
so it ends early or is cut short. A set needs at least one inhale and one exhale; without a
top-up, a cyclic sigh plays the start of its shortest inhale as the second sip.

## Recording

1. Somewhere very quiet: a breath is soft, so room hiss and fans show more than with a voice.
   Mic 20–30 cm away and off to the side, so the air doesn't hit it and pop.
2. Breathe as you would sitting calmly, audibly but not forced. Breathe in through the nose; out
   through the nose or softly through the mouth. Leave at least half a second of silence after
   each take: the trim measures the room's hiss there.
3. Save each take in its set's folder: `raw/2/exhale-6.wav`… WAV is best (lossless). A take's
   file can hold silence before and after; only the breath itself is measured.
4. Run `just breath`. For every set it reduces hiss very lightly, trims the silence, levels every
   take to the same quiet loudness and writes `Meditaring/Breath/breath-<set>--<take>.m4a`, which
   the app bundles. It reports how many takes each set has, and which lengths it still lacks.

Recordings found elsewhere must be CC0 (no CC BY-NC), since a paid Plus may come later.
