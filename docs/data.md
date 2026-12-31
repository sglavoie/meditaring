# Your sits

Where the sits are kept, how to export them, and how to clear them. Back to the [README](../README.md).

## Kept in iCloud

Every sit is mirrored to your private iCloud database as it's saved, so a lost or replaced
iPhone keeps every ring, and each iPhone signed in to the same account grows the same trees.
Sits saved before sync existed upload on the first launch with it. Without an iCloud account
they're kept on the phone and upload once you sign in. **Settings → Your sits** shows whether
sync is on. Settings come along too, apart from a few that belong to each phone: see
**Settings in iCloud**.

## Settings in iCloud

Choices about how sits play follow you to each iPhone signed in to the same iCloud, through
iCloud's key-value store (`App/SettingsSync.swift`), so a new phone sits the way the old one did.
A change on one phone reaches the others; the last change wins, and nothing is merged. On a phone's
first launch with sync, a choice already in iCloud replaces the phone's default, but one the phone
had already made itself is kept and sent up instead. So is one made before iCloud's first download
finishes: iCloud's initial-sync notices say that download is still going and drop what was written
meanwhile, so the choice stays pending and goes up again at each notice and each launch, until a
server change shows the download is over; after that, a change from another phone wins. A pending
choice found missing from iCloud on a later launch counts as removed by another phone only if iCloud
was seen holding it: one whose upload iCloud dropped stays pending and goes up once writes stick.
The dev variant has no iCloud, so its settings
stay on the device.

Some stay on each phone: the reminder (a notification on this phone, so two phones would both
ring), Apple Health (only the phone a sit was sat on saves it), face down for silence, sounds
placed around you and kept still (they depend on the headphones), your music (its files are only on
this device), following the seasons (iOS asks
on each phone), and what the screens remember rather than what you chose. A key added later
follows the same split: a choice about how sits play syncs; anything tied to this phone's
hardware, permissions or notifications, or a screen's own state, stays.

An iPad or a Mac signed in to the same iCloud gets the same choices, and reads the ones it can't
carry out as the nearest it can (`App/Hardware.swift`, [iPad and Mac](ipad-and-mac.md)): with no
haptics, Haptics only plays the sit aloud, a Haptics breath cue plays the tones, a Vibration return
rings the chime, and a count marked by taps alone rings its bells too. The choice itself is left as
it is, so the iPhone still sits the way it was set.

Every key the app keeps in `UserDefaults`, and in the App Group it shares with the widgets.
*Per practice* keys end in the practice's name (`natural`, `cyclicSigh`, `bodyScan`,
`lovingKindness`, `openAwareness`, `box`); *per tree* ones in `all` or a practice's name.

| Key | Default | Sync or stays |
| --- | --- | --- |
| `hiddenPractices` (practices shown and their order) | every practice, in the app's order | sync |
| `sitLengths` (the four lengths) | `3,5,10,15` | sync |
| `sitLengthChoice.`*tree* (length chosen) | the second length, or the old `sessionMinutes.`*tree* | sync |
| `sitLengthCustom.`*tree* (custom length) | 20 minutes | sync |
| `boxTiming` | `4,4,4,4` | sync |
| `sighTiming` | `3,6` | sync |
| `breathCounting` (count breaths) | off, 6 s, bells and taps | sync |
| `bodyScanParts` | 10 | sync |
| `bodyScanPattern` (up, down or sweeps) | up | sync |
| `bodyScanSweepMinutes` (one sweep, one way) | 3 | sync |
| `sitWords.`*practice* (your own words on the sit screen; Natural breath and Open awareness only) | none, the app's words | sync |
| `mettaClose.`*practice* (closing wishes; Natural breath and Body scan only) | off, 2 min, voice on | sync |
| `focusCue.`*practice* (rising bells or voice) | bells | sync |
| `speaksFocuses.`*practice* | on | sync |
| `voiceVolume.`*practice* | 0.6 | sync |
| `remindsToAllow.`*practice* ("let it be" midway) | on | sync |
| `minuteBell.`*practice* (a bell each minute) | off | sync |
| `minuteBellSound.`*practice* | soft bell | sync |
| `backgroundSound.`*practice* | off, volume 0.5 | sync |
| `music.`*practice* (your music: once or repeating, volume, file) | none, volume 0.5, repeating | stays |
| `breathSound.`*practice* (breath cue) | tones | sync |
| `breathVolume.`*practice* | 0.6 | sync |
| `guidedStart.`*practice* (guide me for; Cyclic sigh and Box breathing only) | whole sit, custom 10 min | sync |
| `breathTones` | G3 to D4, shh | sync |
| `breathLight` | on | sync |
| `returnSound` | chime | sync |
| `hapticsOnly`, `soundOnly` (sits play) | off | sync |
| `keepSittingAfterBell` | off | sync |
| `moodRatings` (rate how you feel) | off | sync |
| `launchSound` (sound as the app opens) | on | sync |
| `showSessionHint` (show tap hint) | on | sync |
| `dimSessionText`, `sessionDimLevel` (the sit's text dims) | on, 0.22 | sync |
| `whyShowsBeforeSit` | on | sync |
| `reminder.on`, `reminder.minutes`, `reminder.anchor`, `reminder.customRoutine`, `reminder.week` | off, 8:00, no routine, every day | stays |
| `health.mindfulMinutes`, `health.stateOfMind` | off | stays |
| `faceDownSilences` | on | stays |
| `spatialSound`, `spatialFollowsHead` | on, off | stays |
| `iconFollowsSeasons` | off | stays |
| `homePage` | `natural` | stays |
| `statsPeriod` | month | stays |
| `treeSeenAt` | never | stays |
| `treeHintsSeen`, `treeHintShownAt` (hints told) | none, never | stays |
| `sessionHintRetired` (the tap hint retired) | no | stays |
| `introSeen` | no | stays |
| `startingPlanStartedAt` | not started | stays |
| `whyLastShownAt` | never | stays |
| `yearsCelebrated` | 0 | stays |
| `voiceSet.last.`*practice*, `breathSet.last.`*practice* (the recording last used, so the next sit picks another) | none | stays |
| `sessionMinutes.`*tree* (lengths saved before 1.0's dials, read once) | none | stays |
| `settingsSync.started` (sync has run on this phone) | no | stays |
| `settingsSync.pending` (choices to send up until iCloud's first download finishes) | none | stays |
| `settingsSync.awaitingServer` (iCloud's first download hasn't finished yet) | no | stays |
| `settingsSync.firstAnswered` (iCloud has sent an initial-sync notice) | no | stays |
| `settingsSync.mirrored` (settings that have been through iCloud, so one gone from it was removed by another phone) | none | stays |
| `treeSummary` (App Group: the widgets' totals) | none | stays |
| `pendingSit` (App Group: a sit asked for from Siri or Control Center) | none | stays |

## Apple Health

**Settings → Your sits → Apple Health** saves each sit from then on as **Mindful Minutes**, split around its
pauses so only time sat counts, and, with ratings on, each rating as a **State of Mind**
(a momentary emotion) at the start and end of the sit. Both are off until turned on, and asking
for access happens then. Only the phone a sit was sat on saves it. Undoing, redoing or deleting a
sit takes its samples out of Health or puts them back: each sample carries the sit's start in its
metadata. The rating after a sit is saved when its summary closes, so it's final.

## Exporting your sits

**Settings → Your sits → Export your sits** shares two files at once, to save in Files, open in
Numbers or send anywhere. The footer says how many sits go out. With no sits yet, the row is there
but can't be tapped. They're your copy, outside the app; the JSON one can be restored (see
**Restoring a copy**).

- ***Meditaring sits.csv*** (named in the phone's language) for spreadsheets: one row per sit,
  oldest first, under a header row. Fields are quoted as RFC 4180 says, since a carved word can hold
  a comma, a quote or a line break, and lines end in CRLF.
- ***Meditaring sits.json***, a complete copy: `format` (1), `exported_at`, `app_version`, then
  `sits` with every field of each sit, its pauses included, and `why` with every line you've written
  on why you sit and its date. An empty line there marks when you cleared it.

The names are English and never translated, since they're read by tools. Times are ISO 8601 in UTC
(`2026-11-18T13:30:00Z`): a sit keeps the moment it began but not the time zone it was sat in, so
that's all the export claims. Seconds are plain numbers, to the millisecond, with a dot.

| CSV column | JSON field | What it holds |
| --- | --- | --- |
| `uuid` | `uuid` | The sit's lasting ID, the same on every phone |
| `started_at` | `started_at` | When it began |
| `practice` | `practice` | `natural`, `cyclicSigh`, `bodyScan`, `lovingKindness`, `openAwareness` or `box` |
| `timing` | `timing` | The practice's settings when it began, such as a box timing; often empty |
| `planned_seconds` | `planned_seconds` | The length chosen; empty (null) for an open-ended sit |
| `sat_seconds` | `sat_seconds` | The whole sit, pauses left out, time sat after the bell included |
| `after_bell_seconds` | `after_bell_seconds` | The part sat on after the bell, by choice |
| `completed` | `completed` | `true` when it reached the bell |
| `returns` | | How many times you came back from drifting |
| `return_offsets` | `return_offsets` | Seconds into the sit of each return; joined with `;` in the CSV |
| `pauses` | `pauses` | How many pauses; in the JSON, each with `offset_seconds`, `seconds` and `cause` (`you`, `interruption` or `headphones`) |
| `paused_seconds` | | All the pauses together |
| `mood_before`, `mood_after` | `mood_before`, `mood_after` | The ratings, from -3 to 3; empty (null) when not rated |
| `word` | `word` | The word or line carved into the ring, if any |

## Restoring a copy

**Settings → Your sits → Restore from a copy…** opens Files to choose a ***Meditaring sits.json***,
as after a lost phone without iCloud or a start over you regret (`Model/SitImport.swift`). It
only adds: every sit and line on why you sit that isn't here yet goes in, and nothing already here
is changed or taken away, so the same copy restored twice adds nothing the second time. A sit is
known by its `uuid`, or, without one, by its start to the second (the export keeps no finer). A
line is known by its moment and its words. Before anything is added an alert says how many sits
go in and how many are here already; with nothing new, it says so instead.

The copy is read whole first, so a file that can't be read adds nothing at all: not JSON or without
`format` and `sits` (the CSV is turned away, since it has neither the pauses' details nor the lines
on why you sit), a later `format`, a practice or pause cause this version doesn't know (both ask for
a later app), or a value that can't be a sit's, like a rating outside -3 to 3. A sit needs only
`started_at`, `practice`, `sat_seconds` and `completed`; anything else left out reads as empty, so a
copy trimmed by hand still restores. Restored sits sync to iCloud like any other, and aren't saved
to Apple Health, which only hears of sits sat on the phone.

## Starting over

Since the sits live in iCloud, deleting the app doesn't clear them. **Settings → Your sits → Start over →
Erase all sits** does: every sit and its ring go, on every iPhone signed in to the same account,
along with anything the app saved to Apple Health, the starting plan, and the introduction, which
opens again. Your lines on why you sit stay unless you choose **Erase sits and why you sit**.
Settings stay as they are. It asks first, and can't be undone.
