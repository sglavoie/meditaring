# Sound and haptics

How a sit sounds and how it feels in the hand. Back to the [README](../README.md).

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
closing bell. A silent sit feels a tap instead, as before. Taking a return back with a double tap
plays one sound whichever is chosen, two soft falling notes, or two light taps where returns are
felt; see [Undoing a return](sitting.md#undoing-a-return).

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

## Your music

Each practice's settings have a **Your music** row that opens a page of its own, to play an audio file of
yours under the sit, beneath everything else: the background sound, breath, voice, bells and returns all
play over it. **Add from Files…** copies a file into the app, so it plays offline and after the original
is gone; anything the system can decode works (MP3, M4A, Apple Lossless, WAV, AIFF, FLAC, CAF), and a file
that can't play, or is copy-protected like a streamed song, is turned away. The files make one list shared by every practice; each practice picks one, at
its own volume, and whether it repeats until the sit ends or plays once. The sit keeps its length either
way: music played once that's shorter leaves the rest quiet, and longer music fades away under the closing
bell, or plays on when the sit carries on past it.

It fades out and back in around a pause and picks up where it was, falls silent face down while it plays on
underneath, and stays silent in a **Haptics only** sit. With headphones it keeps its own stereo rather than
being placed. Deleting a file from the list removes the app's copy, and the practices that played it go
without. The files are kept in `Application Support/Music` and stay on the device, so the choice does too.
`MusicPlayer` plays it through an `AVAudioPlayer` of its own beside the sit's engine, so a long file is read
as it goes rather than held in memory.

## Headphones

With headphones on, a sit's sounds sit around you instead of inside your head: the breath just in
front, the voice a little to its left, the bells ahead and to the right, low as if on the floor, a
return close by on the left, and a singing bowl behind you, with a little of a room's reverb on the
struck sounds. A bowl meditation's bowls sit in a half circle around your back instead: the large
ones right behind you, the others to the left and right, so a melody moves around you. Noise and pure tones fill the space rather than coming from somewhere, so they stay
unplaced. **Settings → Fine-tuning → Place sounds around you** turns it off. The phone's speaker plays
the sit as before, and a sit that began on the speaker stays as it was; headphones taken off or put
on partway through switch between placed and unplaced.

**Keep sounds still as you turn**, with AirPods that follow the head, turns the listener with the head
(`CMHeadphoneMotionManager`), so the sounds stay where they were in the room when the sit began. It
asks for Motion & Fitness once, when turned on, so a sit never stops to ask; it's off by default.

The sit is still synthesized as one render, split into five parts (`SitStem`): whichever part's node
is pulled first renders the next frames of all of them, and each reads its own copy, so the sample
clock still counts every frame once. If the placed graph can't start, the sit plays unplaced.

## Hearing the sounds

Every sound the app synthesizes can be rendered to a WAV file and listened to outside the app,
to judge it or tweak it. `just sounds` renders them all into `build-sounds/`, one file per sound,
named for it; `just sounds-list` lists the names with what each one is:

| Files | What |
|---|---|
| `return-*` | the return sounds, and `return-undo`, a return taken back |
| `minute-*` | the bells each minute |
| `closing-bell` | the bell that ends a sit |
| `count-bell-01` … `10`, `count-bells-sequence` | natural breath's counting bells, one by one at the default 6 s pace, and a sit's ten counts and back to one |
| `focus-tone-*`, `focus-bells-*` | the soft tone before each focus of a body scan, loving-kindness or open awareness, laid 5 s apart, and the rising bells as Settings previews them |
| `breath-sigh-*`, `breath-box-*` | two breaths of the cyclic sigh and box breathing in each breath tone, at the default pitches and counts |
| `background-*` | each background sound at the default volume, swelling in as in a sit: noises and tones for 20 s, bowls for 2 minutes, the bowl meditation for 5 |
| `launch-ripple` | the drop and ripple as the app opens |
| `tune-note-01` … `10`, `tune-home`, `tune-example` | the summary's tune: each return's note, the low C it ends on, and a tune of six returns |

Name sounds to render only those, as names or globs: `just sounds 'minute-*' closing-bell`.
`just sound NAME…` renders them and plays each in turn; `just sound-compare NAME…` renders them
again and plays the previous render of each before the new one. A render replaced by a different
one is kept in `build-sounds/previous/`; one that comes out the same changes nothing, so comparing
again still plays the sound before the last change. So to tweak a sound, change it in the app's source (most are in
`Session/BellSynth.swift`, `ReturnSounds.swift`, `SingingBowl.swift`, `BowlMeditation.swift`,
`CountBell.swift`, `BreathTimbres.swift` and `CueVoice+Sounds.swift`), then
`just sound-compare return-tingsha`. Set `SOUNDS_PLAYER` to play them with something else than
`afplay`.

The files are made by the app's own code, built with `scripts/sounds.sh` as a small Mac command-line
tool (`scripts/sounds/main.swift`, rebuilt whenever a source it uses changes), so no simulator is
needed and nothing opens. A sit's sounds come from the same renderer a sit plays from (`CueVoice`).
Each file is 48 kHz mono at the level the phone's speaker plays it, unplaced: quiet sounds are
quiet on purpose, so two files compare as they'd be heard in one sit, and each line printed gives
the file's peak and RMS level. The bowls' strikes are random in a sit; here they're seeded the same
every time (`just sounds --seed 3 …` for another pattern, `--seconds 60` for another
background length). The spoken focus names and the human breath are recordings, already in
`Design/Voice` and `Design/Breath`. A new sound needs a line in `scripts/sounds/main.swift`'s
catalog, and a new source file it uses, a place in `scripts/sounds.sh`'s list.
