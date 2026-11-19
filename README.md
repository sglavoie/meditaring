# Meditaring

An eyes-free meditation companion for iOS. Each sit is paced by **cyclic sighing**: a nasal
inhale, a short top-up inhale, then a long exhale through the mouth. When you notice your mind
has wandered, you tap to mark a **return**. Every sit grows a ring on your tree.

## Principles

- **Eyes-free.** Sound and haptics carry the breath. The screen is black and works as one big
  catch button.
- **Noticing is the practice.** A return is a success, never a mistake.
- **Allowing is part of it.** Whatever a sit brings up can be there too: the guide asks the
  meditator to let it be, without fixing it or pushing it away, before coming back. In a trial that
  took mindfulness training apart (Lindsay et al., 2018), acceptance was the part that lowered
  stress reactivity; noticing alone didn't.
- **Nothing is taken away.** Missed days leave a thin dormant line. The tree never withers.
- **No medical claims.**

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
see [Design/Voice](Design/Voice/README.md) and run `just voice`. The screen names the focus
too, and a return goes back to it. Each practice grows its own tree in its own
wood, and the guide gives its steps and its own **Take care** notes.

Natural breath and open awareness have no cues once they begin, so they can carry the allowing
instruction into the sit instead: **Say "let it be" midway** in their settings has the voice say
it once, halfway through, with no tone before it, since a tone means attention moves on. It lands
20 s after a minute bell rather than on one. It's on by default, since allowing is as much the
practice as noticing, and the line is the only thing said in an otherwise quiet sit; it shares the practice's **Voice volume**, recording sets and synthesized fallback.

## Counting breaths

Natural breath can count its breaths, one to ten and back to one, a classic way in from Zen and
Theravada: losing count is the drift to notice. **Count breaths** in its settings turns it on (off
by default), **Each breath** sets the pace close to the meditator's own (3 to 15 s, 6 by default),
**A bell at each count** rings a soft bell at each count, and **A tap at each count** taps it:
bells, taps or both (both by default; the last one on can't be turned off). **Try this pace**
plays the count there as a sit would, with its bells and taps as set, until it's stopped, showing the count as it
goes; changing **Each breath** while it plays takes hold at once, so the pace can be set by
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
soft **Shh** unless Settings chooses the wave, a hum or a flute), a
**Human breath** once the app has recordings, or **Haptics**, which gives the breath no sound at
all. The phone taps the start of each step instead, firmest for breathing in and softest for a
hold, so the breath can be followed without listening. Only the breath goes quiet: bells, returns,
the voice and the background sound play as set, and the taps come even when **Sits play** is set
to **Sound only**. Choosing Haptics taps one breath with the practice's counts.

## A catch always gets through

| Situation | How the catch arrives |
|---|---|
| Phone awake (the default during a sit) | Tap anywhere. The idle timer is disabled for the whole session. |
| Phone locked anyway | AirPods stem or headset button, or the Lock Screen play/pause control (`MPRemoteCommandCenter`). |
| App in the background | Same as locked. The `audio` background mode plus the running audio engine (even when silent) keep the app running. |
| Phone call or Siri interruption | The session clock is the audio sample clock, so the sit pauses and resumes where it left off. |

Presses less than 0.8 s apart count once.

## Settings

Settings opens on a short list, like the Settings app: why you sit and the starting plan, then rows
that each open a page of their own. **Practices** holds which practices have a page and their order, and
**Sit lengths**, just below it, the four lengths every practice offers. **Sound & haptics** holds how sits play and, a row deeper, the return sound.
**Reminder** holds the daily reminder. Everything already set as most people like it waits under
**Fine-tuning**: face down for silence, headphones, the breath tones, keeping sitting after the bell,
the sit screen, the app icon, rating how you feel and the opening sound. **Your sits** holds iCloud,
Apple Health and starting over, and **About** the support page and privacy policy. Each row shows
what it's set to, such as how many practices are on or the reminder's time.

## Sound, haptics or both

**Settings → Sound & haptics → Sits play** chooses how every sit carries its cues. **Sound and haptics**, the
default, plays the sit aloud and taps each breath step under it. **Sound only** leaves out the
taps: no breath taps, and none for pausing or carrying on; a **Vibration** return is still felt,
since that is the sound it was given. **Haptics only** makes every sit silent and lets taps carry
it all. A sound-only sit laid face down still goes silent, and the taps take over until it's
turned back up, so it's never left with nothing. The choice is kept as two switches, `hapticsOnly`
and `soundOnly`, so the haptics-only setting from before carries over unchanged.

## On silent

A sit plays through the ring/silent switch, so when the phone is on silent and its own speaker
would play the sit, sliding to begin first asks whether to sit with haptics only. **Haptics Only**
keeps that one sit silent, as the setting would; **Play Sound** begins it as usual, the switch
left as it is. With headphones or a speaker connected, or **Haptics only** already on, nothing is
asked. iOS has no API for the switch, so the app plays a short, silent system sound: system sounds
obey the switch, and a silenced one finishes at once.

## Face down for silence

Laying the phone face down during a sit lets it carry on in silence: tones, voice, background
sound and bells fade out over a second, two soft falling taps say so, and haptics carry the breath,
the returns, the minute bells and the closing bell, as with **Haptics only**. Screen taps don't
count while it's face down, since the glass is resting on something; a headset or Lock Screen press
still marks a return. Turn it back up and two rising taps bring the sound back, mid-breath: the
sound keeps playing underneath, unheard, and the sit's clock never stops. It has to lie face down
for a second, and be turned up for a moment, so a fumble never flips it.

It goes by the accelerometer (which way gravity pulls), not by light or the proximity sensor, so
it works the same in a dark room, needs no permission, and doesn't mistake a hand over the
screen for face down. The phone counts as face down within about 30° of flat, and as turned up
past about 50°, so one resting a little crooked on a cushion doesn't flicker between the two.
**Settings → Fine-tuning → Face down for silence** turns it off.

## Breath light

**Settings → Fine-tuning → Breath light** fills the sit screen with a soft warm glow on each inhale and lets it
ebb on each exhale, for the cyclic sigh and box breathing: the first inhale of a sigh fills most of
it and the top-up the rest, and a box hold keeps it still. In a dim room it shows through closed
eyelids, so the breath can be followed without a sound. It goes dark while the phone lies face down.
On by default: it's the one light a sit shows, and the first thing an open eye sees of the breath.

The sit screen's tap hint ("Tap anywhere when you notice you've drifted / Two-finger tap to pause")
puts itself away after 10 sits kept, once: **Settings → Fine-tuning → Show tap hint** brings it back for good.

## Pausing and ending early

A two-finger tap anywhere pauses the sit (VoiceOver's Magic Tap does too). One finger marks a
return and two fingers pause, so the two can't be mistaken for each other. A phone call, Siri or
disconnected headphones also pause it, and it stays paused when they're done. Paused, the clock
and the breath stand still. **Resume** carries on where it left off, as does a headset or Lock
Screen press. **End sit** is the only way to end a sit early, so ending always takes two steps.

Each pause is kept with the sit: where it began, how long it lasted and why. A pause under 5 s
is treated as a slip and not kept. A sit paused for 30 minutes ends on its own and keeps what was
sat. **Last sit** shows the interruptions, and the summary names them when nothing more pressing ended the sit.

## Sitting on after the bell

With **Keep sitting after the bell** on in Settings, the bell still rings when time is up (or the
three closing taps, for a silent sit), then the sit carries on unpaced for as long as you like,
and the screen suggests breathing naturally. Taps still mark returns. It ends the usual way, with a two-finger tap then **End sit**, and counts
as a full sit. The extra time is part of the sit and grows its ring: the sit keeps its total
length and, separately, how much of it came after the bell, shown on the summary and in **Last sit**.
A sit carries on for up to an hour past the bell, then ends on its own and is kept.

## Open-ended sits

The last choice in a practice's lengths, **∞ open**, sits with no length: there's no bell to sit
towards, the breath (or the practice) simply carries on, and the sit ends when you end it, with a
two-finger tap then **End sit**. How long it lasted is kept all the same and grows its ring; it
counts as a full sit, since ending it is how it's meant to end, and plans no length, so its ring
shows no **Planned**. The Lock Screen and the Live Activity count up instead of down. Minute bells
still ring if they're on. Midway has no meaning without a length, so **Say "let it be" midway** stays
quiet, and **Keep sitting after the bell** has nothing to follow. Body scan and loving-kindness
share the sit equally between their focuses, so they need a length and don't offer it. A sit left
running ends on its own after 3 hours: the bell rings and the sit is kept.

## A bell each minute

Each practice's settings (the line above its lengths) have a **Bell each minute** row that opens a page of its own, with a switch remembered per practice. With it on, a
bell marks every whole minute from the first breath, to keep the rhythm or as a gentle
reminder to carry on. Below the switch on that page, each practice chooses its own bell: a soft bell (the
default), a chime, a tingsha, a temple bell, a gong or a struck singing bowl. Tapping one chooses
it and plays it, over the background sound if that's being listened to. Like the background
sounds, every bell is synthesized: each is rendered once when the sit begins, at most 10 s long,
and peaks well under the closing bell. A silent sit feels one soft tap instead. A minute bell within 10 s of the
closing bell is left out, and minute bells carry on after the bell when the sit does.

## The return sound

**Settings → Sound & haptics → Return sound** chooses what a return sounds like in
every practice: the chime (A and E, gone in a moment, the default), a soft bell, a tingsha, a small
struck singing bowl or a crystal bowl, or **Vibration**: no sound, just a firm tap and a soft buzz
fading away over 2 s, in every sit, silent or not (the screen has to be on to feel it). Tapping
one chooses it and plays it, or plays the vibration. All but the chime ring
out slowly, for 10 to 22 s, until they've all but faded, so coming back can mean following the
sound all the way to silence.
Returns close together ring over each other instead of cutting each other off. Each is
synthesized once when the sit begins, matched in loudness to the chime, and peaks under the
closing bell. A silent sit feels a tap instead, as before.

## Background sound

Each practice's settings have a **Background sound** row that opens a page of its own, to add a sound under the whole sit: white, pink, brown or grey
noise, a singing bowl, or a pure tone from 60 Hz to 8 kHz, at a volume of your choosing. The
bowls are a medium, a large and a small bowl, each struck softly and left to ring until it has
faded to silence, so it can be followed all the way out, before it's struck again; a set of
three struck in turn every few seconds, ringing over each other; a bowl sung by circling its
rim; and a **bowl meditation** that plays for the whole sit. The meditation has seven bowls (two
large, three medium, two small), all on notes of one pentatonic scale over a root chosen for the sit,
each a few cents off as real bowls are. It plays them in short phrases chosen at random: a large bowl
left to ring far down, a few medium bowls moving mostly by step like a slow melody, soft small bowls
over a lower one, sometimes answered by a softer echo, and now and then a rest where everything rings
out to true silence. A few rules keep it from becoming a cacophony: two bowls a step apart are never
both loud, no more than three are clearly heard at once, a bowl isn't struck again until it has faded
well down, strikes are never closer than 3.5 s or on a pulse, and small bowls are kept soft. It opens on
the largest bowl and spaces out after a quarter of an hour. The strikes and the hand's drift are random and different in every sit. Like everything else, they're
synthesized, not recorded: each mode of the bowl rings as a pair of resonances a fraction of a
hertz apart, which gives a real bowl its slow beating. **Listen** plays it
there, so you can choose by ear. It starts with the sit and swells in over a few seconds, fades
out and back in around a pause, and fades away under the closing bell, or plays on when the sit
carries on past it. **Plays for** can instead let it fall silent after the first 2 to 20 minutes,
so it helps you settle and the rest of the sit is quiet: noise, tones and the sung bowl fade
slowly away over half a minute, and struck bowls simply aren't struck again and ring out. Ending
a sit early fades everything out rather than cutting it off. Sits with **Haptics only** on stay
silent.

## Stats

Tapping the line of totals under a tree opens its numbers full screen: practice time, days sat, sits and returns first,
then the average and longest sit, returns per 10 minutes (with a reminder that returns aren't a
score), how often a sit reached the bell, a chart of time sat, the split by practice and the time of day you sit. Filter by period
(7 days, 30 days, a year or all time) and by practice. It opens on the practice of the tree you
tapped. Days sat are counted against the days in the period ("Sat on 12 of 30 days"); no streak is
kept, since a run that breaks reads as something lost.

## The tree up close

The tree breathes, barely: it swells and settles by less than one percent, at its page's own breath
(not with Reduce Motion). A cyclic sigh's tree swells through the inhale and top-up and settles
through the long exhale, at the counts set for it; a box's holds hold still; the tree of all practice
and the unpaced practices follow the sigh. So the home screen already moves at the pace the sit will. Tapping a ring outlines its day in ink, with a light edge inside so it shows on the heartwood too, and a small label beside the
spot says what it holds: a sit's date, length and returns, or a whole day's sits added up when there
were several; a month's or year's sits, returns and time; or how many days a break lasted. A tap that
just misses a thin ring takes the nearest one, and the arrows either side of the label step to the day
before or after. Tap it again, the pith, or anywhere off the tree to let go. With VoiceOver, swiping
up or down on the tree steps through it a day at a time. Holding the tree replays its growth
from the pith out to today. The tree of all practice grows as one wood, pale ash darkening into the
heartwood with the seasons, as a real trunk does; choosing a practice's chip brings that practice's own
wood back to its rings while the others fade back, rather than snapping. A box breathing chip whose
counts are one of the presets goes by the preset's name (Box, Resonance, 4-7-8). As a page
is swiped, the trunk's outline melts into the next practice's shape. The dots at the foot of the screen
are tiny trunks in each practice's outline, and tapping one goes to its tree.

It's drawn as a sanded slice of real wood: each ring deepens towards its outer edge as latewood does,
wide rings show a hairline or two of finer grain, and a shader (`Rings/WoodGrain.metal`) lays the end
grain over it all: fibre running round the rings, pale rays running out from the pith, a scatter of
pores, broad patches of figure and the long shallow arcs of a saw. The grain belongs to the wood, so it
zooms and moves with it up close and looks the same on a print. The bark
is thick and rough, and the slice lies on the page with a soft shadow. A soft light plays across it
and slides as the phone leans (held still with Reduce Motion). By day the light comes from where the
sun is: low and warm from the left in the morning, high and white at noon, low and amber from the right
towards evening, worked out from the time and the season (no location is asked for). In Dark Mode
the slice sits under a lamp instead: the wood a little dimmer and warmer, and a soft pool of light
on the page around it. The totals under the tree are set like the label beside a specimen, in the
serif with old-style figures. A tree with half a year of heartwood
shows a few fine seasoning checks, as a drying log does.

**Explore this tree** (in the tree's menu, its mark at the top right of every tree) opens it up close,
the wood running edge to edge of the screen: it opens on the whole slice, as at home, then leans in
until the slice fills the screen's height, bark at the top and the foot, so the grain is the first thing
seen (with Reduce Motion it's simply there). The button at the top left shows the **Whole tree** again,
or **Fill the screen**. The arrows and a line on how to look wait in a panel at the foot; what a ring holds
comes up in it only once a ring is picked, and the wood moves up to keep that ring in sight above it. Pinch
or double-tap to zoom in, and drag to move about. Dragging across the whole tree, or holding still a
moment once zoomed in, brings out a magnifier above the finger that picks out the ring beneath it, with
a tick for each ring it crosses. Here every ring is its own pick, sit by sit, and **Further in** and
**Further out** step through them one at a time. Below the tree, the ring picked says more than its
label at home: when the sit began, its practice and timing, how long it lasted against what was
planned, time sat after the bell, returns and returns a minute, pauses, how it felt before and after,
its carved word and its milestones, and **Hear its returns** plays the sit's returns back as the tune
its summary played, each note where it fell round the ring and a light tap with it, then home to C
(quiet with the phone on silent); for a month or a year, the sits, time, returns and average sit,
and how the time was shared between practices.

**Seasons.** Like a real trunk, each ring records when it grew: wood from late spring and summer is
paler, wood from towards winter darker and a little redder, so a year of rings shows soft light and
dark bands. Month rings take their month's season, and year rings, holding all four, take none. South
of the equator (going by the phone's region) the seasons turn over.

**Into the heartwood.** The sapwood holds the last four weeks (fewer days, down to a week, when they
hold more than 42 sits, so the rings of someone who sits often never crowd into slivers), so each day a few rings move into the
heartwood. On the day's first look at the trees, the page on screen shows them going in, after the
opening ripple: each one slides and darkens into the month or year ring it joins, as the rest of the
tree makes room. When a month's last sits go in, the line under the tree says so for a moment
("September has settled into the heartwood."). Not with Reduce Motion.

**Today's ring, waiting.** On a day a tree hasn't been sat yet, a faint dotted gold line runs round
its bark, where the bark will be once today's ring has grown: as wide as the length chosen on its page
(on the tree of all practice, and for an open sit, the last sit's length), moving out as a longer one
is picked. The tree is drawn as it will be once that ring is in, so the summary's new ring lands on the
line. At home it glints at the page's breath, brightening on each in-breath and dimming on each
out-breath (still, with Reduce Motion), so it can be found on the pale wood by day. It isn't a reminder and says nothing; it's a place set at the table, and it goes once the day is
sat. A tree with no rings yet shows none, so a first ring still grows from its drop.

**Knots.** A few sits leave a knot in the wood for good: the 10th, 50th, 100th, 250th and 500th, then
every 500th from the 1,000th, and the first sit on or after each anniversary of the first. On a
practice's own tree they count that practice's sits. A knot stays at the same place round its ring
when the sit merges into a month or a year, and tapping the ring names it. There's no badge and
nothing to lose; they're just there to be found.

**Found, then told once.** What the trees can do that nothing on screen says is told once each, in
the line under the tree, a few seconds after it comes into view: after 2 sits "Tap a ring to see the
day it grew.", after 5 "Hold the tree to watch it grow again.", the tree growing again once on its own as it's
said (not with Reduce Motion, which has no replay), and after 10 "The tree's mark, top right, opens it up close." One a day at most, for seven
seconds, with nothing to dismiss; a gesture already found is never told.

**One line under the tree.** Everything the home screen has to say is said in the line under the
tree, one thing at a time (`Model/TreeLine.swift`): the totals of a group tapped first, since that
answers the meditator's own question; then the welcome back after several days away, which holds
the line for the day, set in the primary colour since it's said to them; then a month settling into the
heartwood; then a hint; otherwise the totals. What isn't said waits: under a welcome, a month still
settles, only without its line, and a hint stays untold for another day.

**Reading the wood.** **Reading the wood**, in the tree's menu, is the key to everything a tree can
show, set like the plate in a field guide: a made-up tree of all practice above, two and a half years
old and the same every time (`Rings/SpecimenTree.swift`), and below it a sit, returns, a carved word,
a break, a month, a quiet month, a year, a knot, and the woods and seasons, each named and said in a
line. Tapping one outlines its ring on the specimen in ink and looks in close on it through a round
lens; tapping it again, or the tree, looks at the whole tree again.

**Large text.** At the largest text sizes the home screen gives way in order: the tree shrinks first,
down to a size still worth looking at; the row of lengths folds into one moss capsule that opens them
as a menu; and the lines under the tree and above the lengths wrap, then scale a little. The slide to
begin grows a little with its prompt.

**Design principles.** What each colour, type style and kind of motion means, and the rules above,
are written down in [Design/PRINCIPLES.md](Design/PRINCIPLES.md); `Views/Motion.swift` holds the
four kinds of motion every view picks from.

**In the serif.** Every screen's title, the headings of Settings and each practice's settings, and
the words on the sit screen ("in through the nose") are set in the serif, like the trees' names and the summary, so the whole app reads as one book. The
guides are set as pages to read rather than forms: the serif at a comfortable measure, each part under
a small spaced heading, and a body scan's parts or loving-kindness's circle numbered in old-style figures.
The buttons are the app's own, in the hand of the length pill: a moss capsule with its label in the
serif for the way on (Done, Resume, Begin day), and a quiet linen one for the rest.

**One mark per practice.** Each practice is shown by its trunk's outline in its own wood, as the page
dots draw it: beside its name on its page, on the chips under the tree of all practice, in the stats'
practice menu, on the plan and in **Practices**. The Live Activity keeps a system symbol, since the
widget extension doesn't draw the trunks.

**One meaning per colour.** Moss is what can be pressed. Gold is the sit happening now: the slide's
fill, a return's ripple, the breath light, the ring growing on the summary and today's place round the
bark (amber on wood, where the mark's pale gold would vanish). A ring picked to look at is marked in
ink instead, so a ring tapped never reads as a ring just grown. The honey knob is the hand on the slide.

**Two buttons at the top.** The gear at the top left opens Settings from every tree. The tree's mark
at the top right opens its menu: **Explore this tree**, **Last sit**, sharing, and how it works.

**What a sit will be.** Above a practice's lengths, one line says what its sit will be once the eyes
are closed: the breath's counts, the breath cue when it isn't the tones, what the voice says, the
background sound and the minute bells ("In 4 + 1, out 8 · brown noise · soft bell each minute"). Only
what a sit does is named, never what's off; a sit with nothing more says "Quiet until the bell", and
with **Haptics only** on, only the counts and "silent, felt as taps". Tapping it opens the practice's
settings, where each part of it is set.

**Share this tree** (in the tree's menu) offers two pictures of the tree on screen.
**Share as a print** makes the slice on warm paper, its name, the months it spans and what it holds,
with the carved words cut into their rings, as a PNG for Photos, Messages or a printer. **Save as a
wallpaper** makes a Lock Screen picture the size of the phone's screen: the slice alone, a little below
the middle so the clock sits above it, on the paper by day or under the lamp in Dark Mode. Nothing is
written on it, not even carved words, since anyone nearby sees a Lock Screen. **Save Image** puts it in
Photos, to set as the wallpaper from there; iOS lets no app set one itself.

## Opening and closing a sit

**Slide to begin**: a sit starts once the knob reaches the far end, gold filling the wood behind it,
so a stray brush while choosing a length can't start one. Letting go short of the end slides the
knob home, and a tap nudges it to show the way. It makes no sound, but the thumb feels the wood: the gold uncovers
nine faint lines of grain, and crossing each one is a light tick that firms up towards the end
(sliding back is quiet), then a soft tap as the sit begins; VoiceOver begins at once, as any button. The lengths above it are a row of numbers, the chosen one in a pill of wood that slides
between them; the fifth is the practice's own length, and the sixth, **∞ open**, no length at all. First the sun sets over the tree: the light on the wood slides
low towards the far rim, turns amber and goes out, and the slice dims to dusk (after dark, the lamp
is turned down); then night closes in over it, and a drop falls into still water as the sit opens.
With Reduce Motion the night simply falls. Each return answers where the finger landed with a
faint gold ripple, for a sit with eyes open. When the bell ends a sit, the screen stays dark: the eyes
may still be closed, and the summary's dawn shouldn't be what opens them. It waits, as long as you
like, for the phone to be picked up (tilted well away from how it lay, or grabbed, by the
accelerometer, with no permission) or a tap, and a dim line after a few seconds says so for an
open eye. Unlocking the phone counts too. A sit ended by hand goes straight on. Then the screen
brightens into the summary like
dawn, or, after dark, into lamplight: warm, dim paper with light text, so an evening sit doesn't end
in glare. The ring is named for when it grew ("A November evening ring"). The tree grows its new ring
close up: seen through a round lens at the bark, the slice turns beneath a gold ring being laid down,
so its growing tip stays at twelve o'clock, and one full turn brings it back as it was. Each return
ticks in as the ring reaches it, felt as a light tap and heard as a soft bell note a step higher than
the last on a pentatonic scale, so a sit's returns play back as a short tune of its own, while "You
came back" counts up. A silent sit makes no sound. Once the ring has closed, the tune comes home to a low C, the
light rises over the slice from the near rim as a sun coming up (or the lamp turned up after dark),
and the view pulls back to the whole slice. Before it does, nothing moves for a moment: the ring
stays close up and closed, in gold, while the low C rings out over it, and the slice swells once, by
a few percent, and settles, as if it had taken the sit in. Only once the slice is whole again
does the one thing beside it come in (a milestone, how you feel, or a note), and the **…** beside
**Done**, so the ring lands before anything asks for attention; **Done** is there throughout. A tree's very first ring grows from a drop instead: it falls where the pith will be,
a gold ripple spreads with that same low C, and the wood appears ("Your first ring"). A sit that reached a milestone says
so under the summary, and its knot appears as the ring reaches it. **Done** carries the tree back
down to its place on the home screen. The opening ripple plays on every cold start; coming back
from the background goes straight to where you were. It's heard too: as the drop lands, a tiny rising
bubble, then a soft low C, with its fifth and octave, ripples out from it and wavers as the rings
spread, gone in about three seconds. It plays as an ambient sound, so it stays quiet with the phone on
silent, and it isn't played over other audio, with **Haptics only**, or with Reduce Motion, where no
drop falls. **Settings → Fine-tuning → Opening sound** turns it off.

**One thing beside the ring.** A summary always shows the ring, its name and its returns, and at
most one thing more, the one that matters most: what ended the sit on its own (an open sit's 3
hours, an hour past the bell, a 30-minute pause) or that it was too short to keep; then **How do
you feel now?** when you rated how you felt before it, since the check-in promised to ask again;
then a milestone reached (its knot still forms in the wood, and picking the ring in **Explore this tree** names it); then the sit's pauses, or, for a sit with
no returns, that a tap marks each drift. The rest waits in **Last sit** and **Explore this tree**.
**Carve a word** and **Undo sit** wait in the **…** beside **Done**; a word once carved shows under
the returns, and tapping it changes it.

**The breath handed back.** A paced sit lets go of its breath before the bell: over its last 75 s
(a quarter of a short sit), the tones or recorded breath, the taps and the breath light fade away
together, so the bell lands on a breath taken at the meditator's own pace. A tap too soft to feel
is left out. An open-ended sit has no bell to hand it back before, so it stays paced throughout.

**The tree of all practice begins nothing.** It's every practice together, not a sit of its own, so it
has no lengths and no slide: the tree takes the room, with its chips and its line beneath. A sit
begins on a practice's page, a swipe away. While a starting plan is under way, its day sits there
instead (see **A gentle start**).

**One key.** Every sound the app makes is in C: the closing bell rings C with its fifth, a return's
chime is A and E (the other return sounds ring on A, E, D or G), and the returns' tunes are C major pentatonic from G4, so a tune played while the
bell rings out sits inside it, with no B or F to rub against it.

**Carve a word**, in the **…** beside **Done** on the summary, keeps a word or a line with the ring
("restless", "rain on the window"). It's offered, never asked for. Tapping the ring on the tree shows it in quotes, for as long
as the sit stays in the sapwood, and **Last sit** can change it. In **Explore this tree** and on a
print, the word is cut into the wood itself, in small serif italics along the middle of its ring and
reading over the top of the slice, with a faint light edge under each letter as an incised one has;
zoomed in, it can be read. A word too small to read at the size drawn is left out.

## A year of rings

On the first look at the trees after each anniversary of the first sit, the year is told, once: the
tree of all practice as it stood that day grows again from the pith, playing the year back as a tune
as it goes, then home to C as the light rises over it. The year is cut into 26 stretches of about a
fortnight: each one sat in is a note, rising up the scale the more returns its sits held on average,
and each one not sat in is a rest, so a year of sitting sounds like no one else's. Its title ("One year of rings", "March
2025 to March 2026") and a few lines come in one by one: sits and days, time sat, returns, the
practice given most time and the part of the day most sits began in, and the longest sit. **Keep a
print** shares the tree as a print, and **Carry on** goes home. After dark it comes up under the
lamp. A year noticed more than 30 days late is let go rather than told, and years missed altogether
don't pile up: only the latest is told.

## The app icon

**Settings → Fine-tuning → Follow the seasons** lets the icon change with the seasons where the phone
is set: the same mark on a green night in spring, a warm indigo one in summer, its ring and drop
turned amber in autumn and frosted in winter (south of the equator the seasons turn over). Off by
default, since iOS shows an alert each time an app changes its icon; the icon is only changed when
the season has. `just icon` renders the four from `Design/Logo/seasons/`.

## Widgets, Siri and Control Center

- **Your tree** widget, on the Home Screen, in StandBy and on the Lock Screen: the tree of all
  practice as the app last drew it, and "Sat today" or when you last sat, never the days missed. In
  StandBy, on the bedside table, it shows the slice of real wood under its lamp instead, dim and warm,
  with its pool of light on the dark and the line beneath in lamplight.
- **Begin a Sit**, as a Control Center or Lock Screen control, on the Action button, in Shortcuts or
  with Siri ("Begin a sit in Meditaring", "Start box breathing in Meditaring"). It opens the app
  straight into a sit: the practice named, or the one on screen, or the one sat last, at that
  practice's length.
- A **Live Activity** shows the sit on the Lock Screen and in the Dynamic Island: the practice, a thin
  gold line filling towards the bell, and the time left. It holds still while paused and counts up
  past the bell.

## How you feel

With **Rate how you feel** on in Settings, **Begin** first asks how you feel right now, on the
seven steps Apple Health uses for State of Mind, from very unpleasant to very pleasant, each drawn as a
small cross-section, larger and with more rings towards either end; the one chosen fills with moss and
sends one ripple out. One tap
rates it and begins the sit; **Skip and begin** begins without it. The summary asks again. The
stats then show **How you felt**: the average change from before to after, in steps, over the
sits rated both times, and in **All practice** the same for each practice. It's off by default
(**Settings → Fine-tuning**): asked after every sit, it teaches that a sit should leave you feeling
better, when the practice is to let whatever is there be there, and a before and after mixes in
expectation and the pull back to the middle. The introduction's one-minute first sit always leaves it out.
**Last sit** shows both ratings.

## A gentle start

Before a first sit, a short introduction opens on its own, and the first thing it asks for is a
sit. It opens at night, as the launch leaves it, with the breath light slowly breathing behind
three lines: sound and taps carry the breath, a tap marks a wandering mind, a bell ends the minute.
**Slide to begin** starts a real one-minute cyclic sigh on the tree of all practice, so the first
thing anyone does here is sit, and the summary grows the tree's first ring from a drop. Once the
tree is back home, the introduction picks up: a small sit screen where a return (one finger) and a
pause (two fingers) can be tried, with the same haptics a sit makes, then the tree ("Your first
ring"), then the offer of a **starting plan**. **Look around first** goes to those pages without
sitting, **Skip** leaves at any point, and **How it works** on the tree of all practice shows it
again, where the welcome leads on rather than to a sit. Someone who has already sat never sees it
on its own. The first sit is sat before any plan begins, so it doesn't count as the plan's first day.

The plan is four weeks of short daily sits. The first week is five minutes a day, each day with a
practice to try and one line to bring to it: natural breath twice, the cyclic sigh, a body scan,
natural breath with eyes closed throughout, loving-kindness, then the practice that suited best.
Box breathing waits, since its holds are more to take on at first. Then each week runs a little
longer, with any practice: 7, then 10, then 12 minutes. Today's day sits on the tree of all practice
under the tree, and **Begin day N** starts it at its practice and length.

It moves on by days sat, never by the calendar: any sit that grows a ring counts for its day,
whatever its practice or length, more sits in a day count once, and a day off simply waits. A
practice that's turned off leaves that day's choice open. Once a day is sat, the card says what the
next one holds. **Settings → Starting plan** starts it later, shows where it stands, or leaves it.
Starting it offers a daily reminder linked to a routine (see **A daily reminder**).

## Why you sit

**Settings → Why you sit** takes one line, in your own words, on why you meditate. The app never
writes one for you: your own reason carries more weight than anything it could say. Now and then
it comes back on the sit screen as the sit settles in, in quotes above the breath prompt, and
fades after the first 10 seconds: on the first sit after you write it, then every 3 to 6 days,
never twice in a day, so it arrives unannounced rather than turning into wallpaper. **Show it
before a sit** turns that off.

It's written once and kept. **Write it anew** adds a new line and keeps the old one under
**Earlier**, so the lines build up over time like a journal, even several in one day. Within 10
minutes of writing a line, rewriting it corrects that line instead, as for a typo. Swipe an earlier line to delete it. The lines sync through
iCloud with the sits. **Export your words** shares them all as a plain text file, *Why I
meditate.txt*: a title, then each line under its date, oldest first, ready for Files, Notes or Mail.

## A daily reminder

**Settings → Reminder** can send one gentle note a day, at a time you choose. It invites and
never scolds: nothing about streaks, missed days or falling behind, and the wording changes a
little from day to day. It stays quiet on a day you've already sat, here or on another iPhone.
It's off by default, and asking to send notifications happens when it's turned on.

Starting the plan offers it once, in the introduction or from **Settings → Starting plan**, unless a
reminder is already on: **A moment each day** lists waking up, morning coffee, lunch, getting home
and going to bed, each with its usual time, and one tap links the reminder to it, every day at that
time, then asks to send notifications. **Not now** leaves it off. Its time, its days or a routine in
your own words wait in **Settings → Reminder** (`Views/ReminderOffer.swift`).

**Days** sets one time for **Every day**, or **Each day its own**: Sunday through Saturday each
open to a **Remind me** switch and a time, so a day can be left out or come at another hour. The
days keep what they were given while every day is in use, so switching back finds them as they
were.

**Linked to** ties the sit to something you already do every day: waking up, your morning
coffee, lunch, getting home or going to bed. A routine you already have reminds you better than a
bare alarm, so the note names it ("With your coffee done, a few quiet minutes are here if you'd
like them."), and choosing one moves the time, every day's, to when it usually happens, which
you can still change. **Something else…** takes a routine in your own words, written as it would begin a
sentence ("after I walk the dog", "when the kids are asleep"), and the note opens with it. Reminders are scheduled a day at a time, 60 days ahead, and top up whenever the app opens.

## Headphones

With headphones on, a sit's sounds sit around you instead of inside your head: the breath just in
front, the voice a little to its left, the bells ahead and to the right, low as if on the floor, a
return close by on the left, and a singing bowl behind you, with a little of a room's reverb on the
struck sounds. A bowl meditation's bowls sit in a half circle around your back instead: the large
ones right behind you, the others to the left and right, so a melody moves around you. Noise and pure tones fill the space rather than coming from somewhere, so they stay
unplaced. **Settings → Fine-tuning → Place sounds around you** turns it off. The phone's speaker plays
the sit as before, and a sit that began on the speaker stays as it was; headphones taken off or put
on partway through switch between placed and unplaced.

**Keep them still as you turn**, with AirPods that follow the head, turns the listener with the head
(`CMHeadphoneMotionManager`), so the sounds stay where they were in the room when the sit began. It
asks for Motion & Fitness once, when turned on, so a sit never stops to ask; it's off by default.

The sit is still synthesized as one render, split into five parts (`SitStem`): whichever part's node
is pulled first renders the next frames of all of them, and each reads its own copy, so the sample
clock still counts every frame once. If the placed graph can't start, the sit plays unplaced.

## Apple Health

**Settings → Your sits → Apple Health** saves each sit from then on as **Mindful Minutes**, split around its
pauses so only time sat counts, and, with ratings on, each rating as a **State of Mind**
(a momentary emotion) at the start and end of the sit. Both are off until turned on, and asking
for access happens then. Only the phone a sit was sat on saves it. Undoing, redoing or deleting a
sit takes its samples out of Health or puts them back: each sample carries the sit's start in its
metadata. The rating after a sit is saved when its summary closes, so it's final.

## Fixing a sit

A sit ended before 20 s is not kept. A sit under a minute offers **Undo sit** in the **…** beside **Done** on its summary,
for one started by mistake. Shaking the phone, as in Notes, offers to undo the last sit kept
since the app opened, whatever its length, and shaking again right after offers to redo it; it does nothing during a sit, and follows the Shake to
Undo setting in Accessibility. **Last sit**, in the tree's menu, opens the latest sit, where you can
correct how many times you came back, change the word carved in its ring, or delete it. Returns you add go in the middle of the
widest gaps, so the marks stay spread around the ring.

## Kept in iCloud

Every sit is mirrored to your private iCloud database as it's saved, so a lost or replaced
iPhone keeps every ring, and each iPhone signed in to the same account grows the same trees.
Sits saved before sync existed upload on the first launch with it. Without an iCloud account
they're kept on the phone and upload once you sign in. **Settings → Your sits** shows whether
sync is on. Settings themselves stay on each phone.

## Starting over

Since the sits live in iCloud, deleting the app doesn't clear them. **Settings → Your sits → Start over →
Erase all sits** does: every sit and its ring go, on every iPhone signed in to the same account,
along with anything the app saved to Apple Health, the starting plan, and the introduction, which
opens again. Your lines on why you sit stay unless you choose **Erase sits and why you sit**.
Settings stay as they are. It asks first, and can't be undone.

## Languages

Since 1.1, Meditaring is in **English, French and Spanish**: the app, the guide, the spoken focus
names, the widgets, the Live Activity, the reminders, the Siri phrases and the Apple Health
prompts, as well as the App Store listing, its screenshots and the website. French says *tu* and
Spanish *tú*; there is one version of each, with no regional variants.

The app follows the iPhone's language. To pick another for Meditaring alone, go to
**Settings › Apps › Meditaring › Language**; there is no picker inside the app. Reminders already
scheduled take the new language the next time the app opens.

- **Text:** String Catalogs, keyed by the English text: `Meditaring/Localizable.xcstrings`,
  `Meditaring/AppShortcuts.xcstrings` (Siri), `Meditaring/InfoPlist.xcstrings` (purpose
  strings, written by hand) and the widgets' two in `Widgets/`. Words and their tone are in
  `docs/localization-style.md`.
- **Voice:** `Design/Voice/lines/<lang>.txt` and recordings in `Design/Voice/raw/<lang>/`
  (see `Design/Voice/README.md`). A line with no recording is spoken by the system's voice in
  the app's language; French and Spanish have no recordings yet.
- **Store and site:** `Design/AppStore/listing/<lang>.md`, the captions in
  `Design/AppStore/scenes.json`, and `website/public/fr/` and `/es/`.

| Command | What it does |
|---|---|
| `just l10n-sync` | Build, then add the strings the code shows to the catalogs, as building in Xcode does |
| `just l10n-check [lang]` | List the strings still to translate or review, per language; fails if any |
| `just l10n-review <lang>` | Export a language for its reviewer: `build/l10n-review/<lang>.csv` and an `.xcloc` |
| `just l10n-pseudo [pseudo] [device] [scenes]` | Screenshot the app in a double-length or right-to-left pseudo-language, or a translation, to find cut text |

Adding a string: write it in English in the code, run `just l10n-sync`, translate it in both
catalogs' languages, and `just l10n-check` passes again. How the work was done, and what each
language decided, is in [docs/localization.md](docs/localization.md).

## Architecture

- `App/SitStore.swift` opens the SwiftData store with CloudKit mirroring to
  `iCloud.com.sglavoie.meditaring`. If CloudKit can't be set up it opens the same local store
  without sync, so no sit is lost.
- `Session/SessionPlan.swift` describes the whole session as a pure function of elapsed time.
  The audio thread and the UI both derive the breath from it. `CatchLog` holds the debounced returns.
- `Session/NoiseGenerator.swift` synthesizes the background noises and tones, and
  `Session/SingingBowl.swift` the bowls, with `Session/BowlMeditation.swift` playing seven of them
  by its rules, split left, middle and right for headphones; `Session/SoundPreview.swift` plays one alone while it's
  being chosen, and rings a minute bell to try it.
- `Model/MinuteBell.swift` lists the minute bells, and `Session/BellSynth.swift` renders each one
  from its modes with Accelerate (the singing bowl reuses `StruckBowl`).
- `Session/SessionAudio.swift` synthesizes the cues, chime and bells in an
  `AVAudioSourceNode`. Only `Atomic`s cross between threads: frames rendered and chime requests.
- `Session/RemoteCatchInput.swift` handles headset and Lock Screen catches, and resumes a paused sit.
- `Session/FaceDown.swift` tells from the accelerometer when the phone lies face down; the sit's
  audio then mutes without stopping its clock.
- `Session/PauseLog.swift` holds a sit's pauses. Sit time comes from the audio clock, which stands
  still while paused; pause lengths come from a wall clock.
- `Session/SessionController.swift` is the main-actor state machine. It keeps the screen awake,
  ticks the session and saves the `Sit` every 10 s, so a killed app still keeps its ring.
- `App/HealthSync.swift` writes Mindful Minutes and State of Mind samples, and removes a sit's
  samples when it's undone or deleted. `Model/Mood.swift` is the seven-step rating.
- `Model/Why.swift` holds the meditator's reasons (`WhyEntry`, synced like `Sit`), decides when
  one comes back before a sit, and writes the plain text export.
- `Model/StartingPlan.swift` lays out the starting plan and works out today's day from the days sat;
  `Views/IntroView.swift` is the introduction and `Views/PlanCard.swift` the day on the home screen.
- `Model/Reminder.swift` decides when the daily reminder comes and what it says;
  `App/Reminders.swift` schedules it as local notifications.
- `Model/SitStats.swift` works out the stats screen's numbers from plain `SitRecord`s.
- `Model/DayLight.swift` says when it's dark out, where the sun's light falls from and what a ring is
  named; `Session/ReturnChime.swift` renders the summary's bell notes.
- `Rings/Season.swift` gives each ring its season; `Model/Milestones.swift` marks the sits that leave
  a knot; `Rings/HeartwoodMerge.swift` works out how rings move into the heartwood from one day to
  the next; `Rings/WoodSheen.swift` is the light that follows the phone's lean.
- `Rings/WoodSheen.swift` also sets the sun over the slice as a sit begins (`Sunset`, driven by
  the `woodSunset` environment value from `HomeView`) and raises it on the summary.
- `Model/TreeLine.swift` decides what the line under the tree says, one thing at a time;
  `Model/SummaryNote.swift` the one thing beside a summary's ring (`SummaryAside`);
  `Rings/SpecimenTree.swift` grows the made-up tree that `Views/TreeKeyView.swift` reads the wood
  from; `Views/Motion.swift` holds the four kinds of motion and the resting tree's breath.
- `Model/TreeHint.swift` decides which hint the trees tell, and when; `Model/YearOfRings.swift`
  decides when a year is told and what it held, and `Views/YearRingView.swift` tells it;
  `Model/SeasonalIcon.swift` picks the season's icon.
- `Rings/RingLayout.swift` is the pure layout (one ring per sit, a dormant line for gaps of two
  or more days). `Rings/TreeRingView.swift` draws it with `Canvas`, animating highlights, replays
  and the newest ring's growth, and finds the ring under a tap. `Rings/Forest.swift` lays every
  tree out once per change to the sits, so redrawing every frame stays cheap.
  `Rings/RingSelection.swift` says which rings a tap picks (a day's sits together at home, each ring
  alone up close) and how the arrows step; `Rings/RingFacts.swift` gathers a ring's finer details, and
  `Views/ExploreView.swift` shows them beside the zoomable tree and its magnifier.
- `Views/SessionView.swift` lays the sit over the home screen (`SessionLayer`) rather than presenting
  it, so it can fade in as night and out as dawn, and the summary can carry its tree home.
- `Shared/` is compiled into the app and the `MeditaringWidgets` extension: the App Group, the
  `StartSitIntent` and the Live Activity's attributes. `App/TreeSnapshot.swift` draws the tree for
  the widget; `Session/SitLiveActivity.swift` keeps the Live Activity in step with the sit.

## Build

Requires Xcode 16+, [XcodeGen](https://github.com/yonaskolb/XcodeGen), [just](https://github.com/casey/just)
and `jq`. The `.xcodeproj` is generated and not committed.

| Command | What it does |
|---|---|
| `just device` | Build, sign, install and launch on your paired iPhone |
| `just sim` | Build, install and launch on the simulator |
| `just test` | Run the unit tests on the simulator |
| `just build` | Compile for the simulator |
| `just open` | Open the generated project in Xcode |
| `just devices` | List paired iPhones and simulators |
| `just voice` | Clean, trim, level and bundle each language's sets of spoken focus names in `Design/Voice/raw/<lang>` |
| `just website` | Serve the website (`website/`, meditaring.sglavoie.com) locally |
| `just website-deploy` | Check and publish the website; a push to `main` that changes it does this too |
| `just screenshots [lang] [device] [scene]` | Capture and caption the App Store images into `build/app-store/<lang>`, in English, French and Spanish or the one language named (see `Design/AppStore/README.md`) |
| `just screenshots-compose [lang]` | Re-caption the last captures, after editing captions, without the simulators |
| `just listing-check [lang]` | Check the App Store listings in `Design/AppStore/listing` against App Store Connect's limits |
| `just clean` | Remove build output and the generated project |

`just device-dev` and `just sim-dev` install **Meditaring Dev** beside the real app, with its own
sample history that never syncs to iCloud. In it, a 3-minute sit starts 5 seconds before its end, to test the bell, the
summary and sitting on after the bell without waiting. Other lengths play in full.

Debug builds read a few environment variables, for checking the transitions without touching the
glass: `MEDITARING_DEBUG_BEGIN=natural:3` asks for a sit at launch, `MEDITARING_DEBUG_DONE_AFTER=6`
taps Done on the summary that many seconds in, and `MEDITARING_DEBUG_TREE="3:select=0,5:replay,8:highlight=box,10:page=all"`
drives the trees (`explore`, `zoom=6` and `loupe` look at a tree up close). `MEDITARING_DEBUG_HOUR=22.5` sets the hour the light on the wood and the
lamplit summary go by. `MEDITARING_DEBUG_YEAR=1` tells that year of rings at launch, whatever the
calendar says. `MEDITARING_DEBUG_SIT="mood=1,10:return,24:return,open"` sits the sit it begins: it
answers the check-in with that rating (-3 to 3), marks a return at each time (seconds into the
sit), and opens the summary a moment after the bell instead of waiting for the phone to be picked
up. Pass them to `xcrun simctl launch` with a `SIMCTL_CHILD_` prefix.

Override defaults with `MEDITARING_TEAM` (signing team), `MEDITARING_DEVICE` (iPhone UDID) and
`MEDITARING_SIMULATOR` (simulator name).

iCloud sync needs a paid Apple Developer team: the first `just device` registers the
`iCloud.com.sglavoie.meditaring` container. Debug builds use CloudKit's development
environment. Before a TestFlight or App Store build, deploy the schema to production in the
CloudKit Console, and again whenever a model is added (as `WhyEntry` was) or `Sit` or `WhyEntry`
gains a property (as `Sit.note` did, for carved words).

The App Store checklist, with the privacy policy and support URLs, is in
[docs/app-store-submission.md](docs/app-store-submission.md).

## Not yet verified (needs a real device)

- iPhone Duo: the outer display is checked in the simulator (home pages, a sit, the summary, Explore,
  the introduction), where short pages close up their rows; Settings, Last sit and the custom
  length's dials there, and everything on the inner display, which the simulator can't unfold to.

- Sits syncing between two iPhones, and coming back after a reinstall.
- Catches from AirPods and the Lock Screen while locked. The simulator has no media remote.
- How the cue tones sound and how well the haptics pace the breath.
- How the spoken focus names sound over the background sound, and whether they carry on with the phone locked.
- Saving to Apple Health: the access prompt, the samples in the Health app, and their removal on undo.
  The dev variant signs without entitlements, so Health is unavailable there.
- The daily reminder: the permission prompt, the notes arriving, and today's going quiet after a sit.
- Battery use over a 15-minute sit with the screen on.
- Two-finger taps on glass, and pausing for a real call or for AirPods taken out.
- Why you sit: the line syncing to a second iPhone, and the export landing in Files, Notes and Mail
  from the share sheet.
- The widgets, the Begin a Sit control and the Siri phrases on a phone; and the Live Activity's
  Lock Screen and Dynamic Island views, which the simulator's screenshots don't show. The first
  `just device` after these were added has to register the App Group for signing. Meditaring Dev
  signs without entitlements, so its widget shows a seedling rather than the tree.
- Swiping between trees: the outline melting into the next practice's shape needs a finger.
- The light on the wood following the phone's lean (the simulator has no motion), and whether the
  lifelike drawing keeps swipes and replays smooth on an older phone.
- How the swell and rising tone feel and sound while holding **Begin**.
- The returns played back as notes on the summary (the simulator can't tap during a sit), and
  whether they sit well over the closing bell as it rings out.
- How bright the breath light is through closed eyelids, and the first ring's drop (the dev variant
  always has a sample history).
- The sunset as a sit begins and the sunrise on the summary: whether 1.5 s of sunset before a
  nightfall delayed by 0.55 s reads as a sunset rather than a lag, and whether the dusk is too dark.
- The grain under Begin: whether nine ticks feel like wood or like a ratchet, and how strong they are.
- Hear its returns in Explore, and the low C under the closing bell and under a first ring's drop.
- A year of rings with real history (the dev variant's sample sits work with `MEDITARING_DEBUG_YEAR`).
- The seasonal icons on a home screen, and the alert iOS shows as they change.
- Today's ring waiting: whether the dotted line reads as a place set rather than a nag, and whether
  the new ring lands on it in the summary.
- The opening sound on the phone's speaker and in AirPods, and that it stays quiet on silent.
- Carved words cut into the wood: legibility in Explore and on a print, and drawing speed while
  pinching a tree with many carved rings.
- The wallpaper on a real Lock Screen, behind the clock, and the StandBy widget at night.
- A year's tune with real history (`MEDITARING_DEBUG_YEAR=1`).
- Face down for silence: whether the accelerometer keeps reporting with the phone locked, and how
  the taps feel through a cushion.
- The line above the lengths: whether a long one (box breathing with a background sound and minute
  bells) wraps cleanly onto two lines on the smallest phones.
- The trunk marks as icons in menus and in the toolbar, at their small sizes, in light and dark.
- A ring picked in ink with its light edge: whether it reads on dark heartwood and under the lamp.
- The breath light in the gold of now, a little deeper than the peach it was: how it shows through
  closed eyelids.
