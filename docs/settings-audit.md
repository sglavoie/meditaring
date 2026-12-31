# Settings audit

What Settings asks of the meditator, as of November 2026: every setting, where it lives, and what
could be lighter. Back to [Settings](settings.md).

The screenshots are in `build/settings-audit/en/` (not committed): run
`scripts/settings-capture.sh` to make them again, in English or with `fr` or `es`. It uses a Debug
build, sample sits and the `MEDITARING_DEBUG_*` hooks, on the screenshot simulator, booted
headless, and its scene list is its own, so the App Store scenes are untouched.

## How to read the table

- **Taps** counts taps from a tree's page: the gear opens Settings (1), a row in it opens a page (2),
  a row in that page another (3). A practice's settings open from the line above its lengths (1).
- **Per practice** is *yes* when each practice keeps its own value, *one practice* when only one
  practice shows it, and *two* for the paced pair (cyclic sigh and box breathing).
- **Syncs** follows `SettingsSync.syncedKeys` and the table in [data.md](data.md#settings-in-icloud).
- **Marks**: **R** repeats (the same control on several pages), **L** nearly everyone leaves it alone
  (an audit judgement from the defaults, footers and who the setting is for, not usage data; the app
  collects none), **N** the name doesn't say what it does.

Settings has 22 switches in its source (some repeat per practice or per weekday, several show only
under another choice), on 13 pages: Settings, Why you sit, Practices, Sit lengths, Sound & haptics,
Return sound, Reminder, Fine-tuning, Your sits, About, a practice's settings (six of them), and from
each practice its Background sound and Bells pages.

## Every setting

### Settings (the gear)

| Setting | Where | Taps | Default | Per practice | Syncs | Marks |
| --- | --- | --- | --- | --- | --- | --- |
| Why you sit (a line of text) | Settings › Why you sit | 2 | not written | no | in iCloud with the sits | |
| Show it before a sit | Settings › Why you sit (once written) | 2 | on | no | yes | L |
| Starting plan (start / leave) | Settings | 1 | not started | no | stays | |
| Practices shown (one switch each) | Settings › Practices | 2 | all six on | no | yes | |
| Practices' order (drag) and Reset order | Settings › Practices | 2 | the app's order | no | yes | |
| Length 1–4, and Reset | Settings › Sit lengths | 2 | 3 · 5 · 10 · 15 min | no (a custom length per practice sits on its page) | yes | |
| Sits play (Sound and haptics / Sound only / Haptics only) | Settings › Sound & haptics | 2 | Sound and haptics | no | yes | R |
| Return sound | Settings › Sound & haptics › Return sound | 3 | Chime | no | yes | |
| Daily reminder | Settings › Reminder | 2 | off | no | stays | |
| Linked to, Your routine | Settings › Reminder (reminder on) | 2 | Nothing | no | stays | |
| Days (Every day / Each day its own), Time | Settings › Reminder (reminder on) | 2 | Every day, 8:00 | no | stays | |
| A day's Remind me and Time | Settings › Reminder › a weekday (opens in place) | 3 | on, the everyday time | no | stays | R |
| Face down for silence | Settings › Fine-tuning › Face down | 2 | on | no | stays | L |
| Place sounds around you | Settings › Fine-tuning › Headphones | 2 | on | no | stays | L |
| Keep them still as you turn | Settings › Fine-tuning › Headphones (with the above on) | 2 | off | no | stays | L, N |
| Breath tones: Sound (Shh / Wave / Hum / Flute) | Settings › Fine-tuning › Breath tones | 2 | Shh | two | yes | N |
| Breath tones: Starts at, Ends at, and Reset | Settings › Fine-tuning › Breath tones | 2 | 196 Hz → 294 Hz | two | yes | L |
| Keep sitting after the bell | Settings › Fine-tuning › When time is up | 2 | off | no | yes | |
| Show tap hint | Settings › Fine-tuning › Sit screen | 2 | on, retired by itself after 10 sits | no | yes | L |
| Breath light | Settings › Fine-tuning › Sit screen | 2 | on | no (two use it) | yes | L |
| Dim text during a sit | Settings › Fine-tuning › Sit screen | 2 | on | no | yes | L |
| Dimmed text brightness (slider) | Settings › Fine-tuning › Sit screen (dimming on) | 2 | 0.22 | no | yes | L |
| Follow the seasons (app icon) | Settings › Fine-tuning › App icon | 2 | off | no | stays | |
| Rate how you feel | Settings › Fine-tuning › How you feel | 2 | off | no | yes | |
| Opening sound | Settings › Fine-tuning › Opening | 2 | on | no | yes | L, N |
| Mindful Minutes (Apple Health) | Settings › Your sits › Apple Health | 2 | off | no | stays | |
| Ratings as State of Mind (Apple Health) | Settings › Your sits › Apple Health (needs Rate how you feel) | 2 | off | no | stays | |

Your sits also holds iCloud's status, Export your sits and Erase all sits, and About holds two
links: actions, not settings.

### A practice's settings

| Setting | Practices | Taps | Default | Per practice | Syncs | Marks |
| --- | --- | --- | --- | --- | --- | --- |
| Timing: Breathe in, Breathe out, and Reset | Cyclic sigh | 1 | 3 s in · 6 s out | one practice | yes | |
| Presets (Box, Resonance, 4-7-8) | Box breathing | 1 | Box | one practice | yes | |
| Timing: Breathe in, Hold full, Breathe out, Hold empty | Box breathing | 1 | 4 · 4 · 4 · 4 s | one practice | yes | |
| Count breaths | Natural breath | 1 | off | one practice | yes | |
| Each breath (seconds a count lasts) | Natural breath (counting on) | 1 | 6 s | one practice | yes | N |
| A bell at each count, A tap at each count | Natural breath (counting on) | 1 | both on | one practice | yes | L |
| Your words (Sit screen) | Natural breath, Open awareness | 1 | empty, the app's words | yes | yes | |
| Pattern (Up / Down / Sweeps) | Body scan | 1 | Up | one practice | yes | |
| Minutes a sweep | Body scan (Sweeps) | 1 | 3 min | one practice | yes | |
| Cues (Rising bells / Voice) | Body scan (not Sweeps), Loving-kindness | 1 | Rising bells | yes | yes | |
| Parts | Body scan (bells, not Sweeps) | 1 | 10 | one practice | yes | |
| Speak at the start | Open awareness | 1 | on | one practice | yes | N |
| Say "let it be" midway | Natural breath, Open awareness | 1 | on | yes | yes | R |
| Voice volume (slider) | Natural breath, Open awareness, and Body scan and Loving-kindness with Voice | 1 | 0.6 | yes | yes | R, L |
| Close with mettā, Minutes before the bell, Say "may all beings be well" | Natural breath, Body scan (not with an open length) | 1 | off, 2 min, on | yes | yes | L |
| Breath cue (Tones / Haptics, and Human breath once recordings ship) | Cyclic sigh, Box breathing | 1 | Tones | yes | yes | R |
| Breathing volume (slider) | Cyclic sigh, Box breathing (Human breath) | 1 | 0.6 | yes | yes | L |
| Guide me for (Whole sit / 1, 3, 5 min / Custom) | Cyclic sigh, Box breathing | 1 | Whole sit | yes | yes | |
| Background sound (Off, noises, bowls, tones) | all six | 2 | Off | yes | yes | R |
| Background volume (slider) | all six (a sound chosen) | 2 | 0.5 | yes | yes | R, L |
| Plays for (the whole sit / the first N min) | all six (a sound chosen) | 2 | The whole sit | yes | yes | R, L |
| Your music (Off, the files added) | all six | 2 | Off | yes | no, its files stay on the device | |
| Music volume (slider), Repeat until the sit ends | all six (a file chosen) | 2 | 0.5, on | yes | no | |
| Bell each minute | all six | 2 | off | yes | yes | R, N |
| The minute bell's sound | all six (bell on) | 2 | Soft bell | yes | yes | R, L |

## What repeats

- **Background sound and Bell each minute** are on all six practices' pages, so the same two pages
  exist six times; setting one sound for every practice takes six visits, each two taps deep.
- **The voice's volume** is set apart in four practices, in two different sections (Voice, Cues).
- **Haptics only** is chosen in Sound & haptics, then comes back as a notice at the top of every
  practice's settings and in the footers of Return sound, Counting and Cues. That's on purpose (it
  silences everything) and works as a reminder, not a second control.
- **Resets** exist for five things, each its own way: the cyclic sigh's timing ("Reset to 3 in ·
  6 out"), box breathing (the Box preset stands in for one), Sit lengths ("Reset to 3 · 5 · 10 ·
  15 min"), the breath tones' pitches (not their sound), and Practices' order. Nothing resets a
  whole practice.
- **The breath tones** belong to the two paced practices' Breath cue but live in Fine-tuning; the
  Breath cue's footer sends the meditator there as "in Settings, on the tree of all practice",
  which no longer matches where they are (Settings opens from every tree, and the tones are a page
  further in, under Fine-tuning).

## What nearly everyone leaves alone

Fine-tuning says so itself ("Each is already set as most people like it"), and most of it is:
face down, the headphones' two switches, the tap hint (which retires itself), breath light, the
dimming and its level, the opening sound. Inside a practice: the voice and breathing volumes,
the counting's bell and tap pair, the background sound's volume and Plays for, and which bell rings
each minute. None of these is wrong; they make the pages long. Fine-tuning is the longest page:
more than three screens on an iPhone 18 Pro, mostly footers.

## Names that don't say what they do

Checked against the French and Spanish, which follow the English closely, so a fix in English needs
both catalogs changed with it.

- **Bell each minute** opens a page titled **Bells** (fr *Cloches*, es *Campanas*), which sounds like
  every bell in the sit, including the closing one it doesn't touch.
- **Opening sound** (fr *Son d'ouverture*, es *Sonido inicial*) is the app's launch sound, but
  "opening" is also what the sit's first tone is called in the voice footer ("after the opening
  tone"); in Spanish *Sonido inicial* reads as the sit's first sound even more.
- **Keep them still as you turn** (fr *Les garder immobiles…*, es *Mantenerlos quietos…*) only
  makes sense right under Place sounds around you: "them" is the sounds.
- **Fine-tuning** (fr *Réglages fins*, es *Ajuste fino*) says how fine, not what's inside; a
  meditator looking for the breath tones, the sit screen or the app icon wouldn't look there first.
- **Breath tones: Sound** shares its name with the practice page's **Sound** section (Background
  sound, Bell each minute) and with Sound & haptics.
- **Each breath** (fr *Chaque respiration*, es *Cada respiración*) is the seconds one count lasts;
  read alone it could be a switch.
- **Speak at the start** (Open awareness) doesn't say what is spoken: the practice's name.

## Proposals

None of these changes how a sit sounds or behaves, or takes a setting away.

1. **A mark on a row whose setting differs from its default**: a small dot beside the row's value
   (and on the row that opens its page), so the meditator sees at a glance what they've changed.
   *Trade-off:* a little more on screen, and every row needs its default known in one place
   (most already are, in `SettingsSync` and data.md); a mark on a row that opens a page must
   look inside it, so the page and its row can disagree if one is missed. VoiceOver needs to say
   it ("changed").
2. **Reset this practice** at the foot of a practice's settings, beside the resets already there:
   one button, with a confirmation, that puts that practice's timing, cues, voice, breath cue,
   background sound and minute bell back to their defaults. *Trade-off:* one more destructive
   button on a page that has none; the shared settings it touches (box and sigh timing, counting,
   body scan parts, the tones) must be decided one by one (the tones stay, they're two
   practices'), and with sync the reset reaches every phone.
3. **Fold what nearly everyone leaves alone**, without removing it: on a practice's page, the
   volumes, Plays for and the counting's bell and tap under a closed "More" row; in Fine-tuning,
   each section's long footer shortened to one line, with the rest behind a "More about this"
   disclosure. *Trade-off:* one tap more for the few who use them, and some text the meditator
   reads today becomes hidden; folded rows must still show when changed (proposal 1 helps).
4. **Clearer names**, in all three languages: the Bells page titled **Bell each minute**, like its
   row; **Opening sound** becomes **Sound as the app opens**; **Keep them still as you turn**
   becomes **Keep sounds still as you turn**; **Each breath** becomes **Seconds a count lasts** (or
   similar); and the Breath cue's footer names the tones' real place, "in Settings, under
   Fine-tuning". *Trade-off:* longer labels in French and Spanish, which may wrap at large text
   sizes; the App Store screenshots and docs that quote the old names need updating.
5. **Move the breath tones next to the Breath cue** they shape: a "Tones" row in the cyclic sigh's
   and box breathing's settings opening the same shared page (still one setting for both), leaving
   Fine-tuning shorter. *Trade-off:* the same page reached from two places (or moved out of
   Fine-tuning entirely, where people who already know it would look first); the page must say it
   applies to both practices.

## Chosen

The developer's answer, on November 19, 2026, in their words:

> Build 1, 2, 4 and 5. Not 3: rarely-changed rows stay where they are, and the Fine-tuning footers stay as they are.

## Built

On November 19, 2026, the four proposals chosen, and nothing else. No setting's key or stored
value changed: the renames are labels only, the reset removes keys rather than writing new
ones, and `SettingsSync.syncedKeys` is untouched. The screenshots after the change are in
`build/settings-audit/after/` (not committed), made with
`SETTINGS_CAPTURE_OUT=build/settings-audit/after scripts/settings-capture.sh`, beside the
ones above in `build/settings-audit/en/`.

1. **The mark on a changed row.** A small moss dot in the row's left margin, like an unread
   message's, and "changed" after the row's label for VoiceOver (`changedMark`). It's on every
   switch, stepper, slider and picker in Settings and a practice's settings whose value differs
   from the app's own; on a chosen sound, bell or cue that isn't the app's own; and on each row
   that opens a page holding one: all of Settings' rows but About, Return sound, and a practice's
   Background sound, Bell each minute and Tones. The rule for a setting that depends on another,
   left open by the audit: it counts only while it shows, since hidden it changes nothing a sit
   does (Ratings as State of Mind only with Rate how you feel on, Keep sounds still only with
   Place sounds around you on, the dimmed level only with dimming on, a background sound's volume
   and Plays for only with a sound chosen, the minute bell's sound only with the bell on,
   counting's pace and marks only with counting on, the voice's volume only while the voice speaks).
   `SettingChanges` holds the rules for rows that open pages, read again whenever the defaults
   change, so a change made a page deeper, or synced from another phone, marks its row on the way
   back. Not marked: the line above a practice's lengths on home, which opens its settings but
   isn't a settings row; Why you sit's line of text and the starting plan, which have no default to
   differ from; the Reminder's routine you write yourself, which has no default; the box presets,
   which stand for the four counts marked below them. The Reminder's rows below its switch, shown
   once it's on, are marked like any other: Linked to when a routine is chosen, Days when each day
   has its own, the everyday Time away from 08:00, and in a day a Remind me switched off or a Time
   away from 08:00, with the day's own row marked when either differs, so it shows while closed.
2. **Reset this practice**, a red button at the foot of each practice's settings, enabled once
   something there differs. It asks first ("Reset Box breathing?"), with its footer saying what it
   does and that it reaches every phone that syncs. It removes the practice's own keys
   (`SettingChanges.practiceKeys`): its cue, voice switches and volume, breath cue and breathing
   volume, background sound and minute bell, plus box timing for box breathing, sigh timing for the
   cyclic sigh, counting for natural breath and the parts for body scan. The breath tones stay
   (both paced practices share them, and the footer says so in those two), and so do the sit
   lengths and the practice's chosen length, which belong to its tree. The page is built again
   after a reset, so every section reads the defaults afresh.
3. **Clearer names**, in English, French and Spanish: the minute bell's page is titled **Bell each
   minute** (fr *Cloche à chaque minute*, es *Campana cada minuto*), as its row is; **Opening
   sound** became **Sound as the app opens** (*Son à l'ouverture de l'app*, *Sonido al abrir la
   app*); **Keep them still as you turn** became **Keep sounds still as you turn** (*Garder les
   sons immobiles quand tu tournes la tête*, *Mantener los sonidos quietos al girar la cabeza*);
   **Each breath** became **Seconds a count lasts** (*Secondes par compte*, *Segundos por cuenta*),
   with the Counting footer and the Try this pace hint that name it; and the Breath cue's footer
   now says the tones are set from **Tones** just below, and also in Settings, under Fine-tuning.
   The Fine-tuning section header **Opening** and every Fine-tuning footer stay word for word, as
   chosen. The docs that quoted the old names (practices, sound and haptics, sitting, data, the App
   Store review notes) follow.
4. **The breath tones beside the Breath cue** (proposal 5): a **Tones** row at the end of the cyclic
   sigh's and box breathing's Breath cue section, showing the tones' sound and opening the same
   Breath tones page as Fine-tuning, whose footer already says it's for both practices. Fine-tuning
   keeps it too, so nobody who knows it there loses it; the guide's paced-practice pages now say
   the tones' sound is set in the practice's settings.

Nothing chosen turned out impossible.
