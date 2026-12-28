# Practices

The practices, and how each one paces the breath. Back to the [README](../README.md).

## Practices

Three practices rest on the breath: **Natural breath** (unpaced), **Cyclic sigh** and **Box
breathing**. Three train other capacities, still eyes-free:

- **Body scan**: attention moves up through ten parts of the body, from the feet to the whole
  body.
- **Loving-kindness**: good wishes to yourself, someone you love, someone you barely know,
  someone difficult, then all beings.
- **Open awareness**: no anchor. One soft tone opens the sit, and the bell closes it.

These split the sit equally between their focuses, and two gentle taps mark the start of each
one. Body scan and loving-kindness mark each move with **Rising bells** or the **Voice**, chosen
under **Cues** in the practice's settings. Bells are the default: a soft struck bell at each move,
its pitch climbing C major's pentatonic scale from the first focus to the last (the same ten bells
Natural breath counts with, spread over however many focuses there are), so the sequence can be
followed with eyes closed and no words. With bells, a body scan moves through as many parts as the
meditator chooses, 2 to 10, the screen then reading "part 3 of 5" unless it's the usual ten, and
**Hear the bells** plays them all; loving-kindness lists its circle so each person's bell can be
heard on its own before sitting, and **Hear the whole circle** plays them in order. With the voice,
a soft rising tone comes first and a voice then names the focus ("feet", "lower legs", "someone
you love"), always the usual ten parts in a body scan; **Voice volume** sets how loud it is, and
**Hear the voice** plays a sample. Open awareness has only the voice, saying its name once as the
sit begins, which **Speak at the start** turns off. The names are short
recordings mixed into the sit's own audio, so they pause with it and play with the phone locked; a
sit with **Haptics only** on says nothing. Recordings come in sets, and each sit reads from a
different set than the last one, so the same words don't always sound the same. Any name not yet recorded falls back to the system's synthesized voice. To record them,
see [Design/Voice](../Design/Voice/README.md) and run `just voice`. The screen names the focus
too, and a return goes back to it. Each practice grows its own tree in its own
wood, and the guide gives its steps and its own **Take care** notes.

## Body scan's pattern

Body scan's settings open with **Pattern** (`ScanPattern`): **Up**, the scan above, as
Mindfulness-Based Stress Reduction teaches it; **Down**, the same parts from the head to the feet
and then the whole body, the order Vipassana courses in U Ba Khin's and S. N. Goenka's tradition
teach; and **Sweeps**, attention sweeping head to feet and back again, over and over.

- **Down** keeps the cue chosen under **Cues**. With bells, they fall instead of rising, the pitch
  saying how far down the scan is. With the voice, it names the usual ten parts from "face and
  head" down to "feet", then "whole body". With the meditator's own number of parts the screen
  counts them from the head ("part 1 of 5").
- **Sweeps** sets **Minutes a sweep**, 1 to 10 (3 by default), for one way: three minutes down,
  then three up, and so on. A sweep that would begin within 15 s of the rest isn't begun, so the
  one before carries on; there's always at least one. The last minute or so (a quarter of the sit
  at most) rests with the whole body. Only the turns are marked, with two taps and a bell: high as a
  sweep leaves the head, low as it leaves the feet, and the one between for the whole body.
  **Hear the turns** plays the three. Between them the sweep flows unmarked, so there are no parts
  to choose and no voice: **Cues** and **Parts** are hidden while Sweeps is chosen. The sit screen
  reads "sweeping down", "sweeping up", then "feel the whole body". Sweeps set their own pace, so
  unlike the other body scans they can be **∞ open**: they loop until the sit is ended, with no
  whole-body rest, since there's no bell to rest before.

In the plan, each move through the focuses is a mark (`SessionPlan.mark(_:)`): when it begins,
which focus it is and which bell marks it. The bells, the soft tones, the voice and the taps all
follow the marks, so a pattern changes only the marks.

## Closing with mettā

Natural breath and Body scan can end with **Close with mettā** (`MettaClose`, off by default),
under **Closing** in their settings: the last 1 to 3 minutes (**Minutes before the bell**, 2 by
default) turn to good wishes for all beings, as Vipassana courses end each sit. Loving-kindness's
highest bell, the one for all beings, and two taps mark the turn; 1.5 s later the voice says "may
all beings be well", unless **Say "may all beings be well"** is off or the sit is haptics only. It
shares the practice's **Voice volume**, recording sets and synthesized fallback; Body scan shows a
volume slider beside it when its cues don't already. The sit screen shows the wish.

The close never takes more than two fifths of the sit. The practice shares only the time before it:
a body scan's parts, or its sweeps and whole-body rest, end where the close begins, and a counted
breath hands its count back before it rather than before the bell. Midway's "let it be" is
halfway through the whole sit, so it always comes first. **Keep sitting after the bell** sits on
unguided after the close. An open-ended sit has no end to count back from, so it never closes this
way: the section is dimmed, with a note, while the practice's length is ∞.

Natural breath and open awareness have no cues once they begin, so they can carry the allowing
instruction into the sit instead: **Say "let it be" midway** in their settings has the voice say
it once, halfway through, with no tone before it, since a tone means attention moves on. It lands
20 s after a minute bell rather than on one. It's on by default, since allowing is as much the
practice as noticing, and the line is the only thing said in an otherwise quiet sit; it shares the practice's **Voice volume**, recording sets and synthesized fallback.

## Your own words

Natural breath and Open awareness each show one line for most of the sit, "breathe naturally" and
"rest with whatever arises". **Your words**, under **Sit screen** in their settings, replaces it
with a line of the meditator's own, up to 60 characters (`SitWords`), kept per practice; empty, the
app's words come back. Only that line changes: settling in, the closing mettā and the words after
the bell stay the app's, and the voice never reads it. While Natural breath counts, the count shows
instead. The other practices' words say what to do now, so they can't be replaced.

## Counting breaths

Natural breath can count its breaths, one to ten and back to one, a classic way in from Zen and
Theravada: losing count is the drift to notice. **Count breaths** in its settings turns it on (off
by default), **Seconds a count lasts** sets the pace close to the meditator's own (3 to 15 s, 6 by default),
**A bell at each count** rings a soft bell at each count, and **A tap at each count** taps it:
bells, taps or both (both by default; the last one on can't be turned off). **Try this pace**
plays the count there as a sit would, with its bells and taps as set, until it's stopped, showing the count as it
goes; changing **Seconds a count lasts** while it plays takes hold at once, so the pace can be set by
breathing along (`CountPacePreview`). The bells climb C
major's pentatonic scale from G3 at one to E5 at ten (196 to 659 Hz), so their pitch alone says
where the count is with eyes closed. Each rings about until the next count (`CountBell`), peaking
well under the minute bells. Taps are a hard, sharp tap at every count of one, so each round of ten
is felt, and a soft, rounded tap at every other count. Chosen for the count, they come even when
**Sits play** is **Sound only**. With taps off, the bells carry the count, unless they can't be
heard (**Haptics only**, or the phone face down): the taps then come anyway, so the count is never
lost. Like a paced breath, the count fades away over the release before the closing bell,
and it stops at the bell. The sit screen shows the count ("count 3"), and the recipe line names it
("Count to 10 with bells and taps, 6 s each"). The introduction's first minute never counts.

## Breath timing

The cyclic sigh's settings set its two counts, at the top under **Timing**: the first inhale (2 to
6 s) and the long exhale (3 to 15 s); a 1 s top-up always sits between them. Box breathing sets all
four counts there, or picks one of three **Presets** above them: **Box** (4 · 4 · 4 · 4, the
default), **Resonance** (5 · 0 · 5 · 0, six breaths a minute, the pace slow-breathing research
studies most) and **4-7-8** (4 · 7 · 8 · 0). A preset only sets the counts, which stay editable, and
the one matching the counts shows a checkmark. Each sit keeps the timing it was sat with. Neither stops a choice, but each gives a short note when a timing
works against calm: an exhale that doesn't outlast the inhale, or a box hold longer than its
breaths. The guide for each practice ends with a short **Take care** section: what to do if
you feel lightheaded, and that difficult feelings after a sit are worth talking about.

## Breath cue

Each paced practice's settings choose how its breath is carried: **Tones** (the default, gliding as a
soft **Shh** unless the breath tones choose the wave, a hum or a flute), a
**Human breath** once the app has recordings, or **Haptics**, which gives the breath no sound at
all. The phone taps the start of each step instead, firmest for breathing in and softest for a
hold, so the breath can be followed without listening. Only the breath goes quiet: bells, returns,
the voice and the background sound play as set, and the taps come even when **Sits play** is set
to **Sound only**. Choosing Haptics taps one breath with the practice's counts.

The **Tones** row under the breath cue opens the breath tones: their sound and the two pitches
they glide between. It's the same page as **Settings → Fine-tuning → Breath tones**, one setting
shared by the cyclic sigh and box breathing, so a change made from either practice is heard in both.

## A guided start

**Guide me for**, under the breath cue, sets how long the paced breath is guided: the **Whole sit**
(the default), **1 min**, **3 min**, **5 min** or a **Custom** length of 1 to 60 minutes, kept for
when it's chosen again. Each paced practice keeps its own. Counted from the first breath, the
guidance includes its own release (up to 75 s, or a quarter of the guidance): the tones or recorded
breath, the taps and the breath light fade away together, and by the chosen minute they're gone.
The rest of the sit is unpaced, the screen saying "breathe naturally", with no announcement or bell
to mark the change. Minute bells, returns, the background sound and the closing bell play as set,
and it stays one sit of that practice, on its tree, with its full length. The summary counts the
breaths that were guided. A timed sit no longer than the guidance is guided throughout, handing the
breath back before the bell as always; an open-ended sit can start guided and carry on unpaced for
as long as it lasts. Pausing holds the guidance where it was. `SessionPlan.guideSeconds` sets it; the
recipe line says "guided for 3 min".

## Open-ended sits

The last choice in a practice's lengths, **∞ open**, sits with no length: there's no bell to sit
towards, the breath (or the practice) simply carries on, and the sit ends when you end it, with a
two-finger tap then **End sit**. How long it lasted is kept all the same and grows its ring; it
counts as a full sit, since ending it is how it's meant to end, and plans no length, so its ring
shows no **Planned**. The Lock Screen and the Live Activity count up instead of down. Minute bells
still ring if they're on. Midway has no meaning without a length, so **Say "let it be" midway** stays
quiet, and **Keep sitting after the bell** has nothing to follow, nor does a closing mettā count back
from anything. Body scan and loving-kindness share the sit equally between their focuses, so they
need a length and don't offer it, except a body scan in sweeps, which keeps its own pace. A sit left
running ends on its own after 3 hours: the bell rings and the sit is kept.
