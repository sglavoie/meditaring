# Your sits

Where the sits are kept, how to export them, and how to clear them. Back to the [README](../README.md).

## Kept in iCloud

Every sit is mirrored to your private iCloud database as it's saved, so a lost or replaced
iPhone keeps every ring, and each iPhone signed in to the same account grows the same trees.
Sits saved before sync existed upload on the first launch with it. Without an iCloud account
they're kept on the phone and upload once you sign in. **Settings → Your sits** shows whether
sync is on. Settings themselves stay on each phone.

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
but can't be tapped. Nothing is ever read back in from them: they're your copy, outside the app.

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

## Starting over

Since the sits live in iCloud, deleting the app doesn't clear them. **Settings → Your sits → Start over →
Erase all sits** does: every sit and its ring go, on every iPhone signed in to the same account,
along with anything the app saved to Apple Health, the starting plan, and the introduction, which
opens again. Your lines on why you sit stay unless you choose **Erase sits and why you sit**.
Settings stay as they are. It asks first, and can't be undone.
