# French and Spanish

**Started November 11, 2026.** Meditaring 1.0 shipped in English only. This plan takes the whole app
to French and Spanish (UI, voice, App Store listing, website) over several sessions. Each session
is sized to finish in one sitting and leave `main` shippable. Start a session by reading this file,
do the next unchecked one, then tick it and add a line to the log at the end.

## Decisions

- **Address:** *tu* in French, *tú* in Spanish, throughout (app, voice, store, website).
- **One version per language:** `fr` and `es`, no regional variants. App Store Connect gets one
  listing for each language (French and Spanish storefronts pick it up).
- **Voice:** the developer records the French and Spanish lines. Until a language has recordings,
  the system's synthesized voice in that language stands in, as it already does for missing lines.
- **Review:** native speakers read every translation before it ships.
- **Language choice is iOS's:** the app follows the device language, and Settings › Apps ›
  Meditaring › Language overrides it. No in-app language picker.
- **English stays as it is.** Sessions 2–5 change no English text the meditator sees; the tests
  keep asserting the English strings.
- **Not overengineered:** Xcode String Catalogs (`.xcstrings`) and the tools already here (`just`,
  `xcodegen`, the screenshot and voice scripts). No translation service, no fastlane, no
  string-key enums: the English text is the key.

## What has to change

Found on November 11, 2026:

- No String Catalog yet. About 650 distinct English strings, 220 of them with values inserted.
- Plain `String`s that SwiftUI never localizes, built in the model: `Welcome`, `SummaryNote`,
  `TreeHint`, `Milestones`, `Reminder`, `SessionMode`, `BackgroundSound`, `Forest`, `RingFacts`,
  `HeartwoodMerge`, `SitRecipe` and others.
- English grammar in code: `Format.count` pluralizes by adding "s"; `Format.practiceTime` and
  `pauses` build sentences from pieces; `DayLight` picks "A"/"An" by first letter; `Milestones`
  spells numbers in English; `SitRecipe` lowercases titles and joins them, then `capitalizedFirst`.
- Numbers pinned to `en_US` (`Format.swift`, `Mood.swift`).
- Outside Swift views: purpose strings in `project.yml`, Siri phrases in `App/Shortcuts.swift`,
  widgets, the Live Activity, reminder notifications (written when scheduled, so stale after a
  language change).
- Voice: `Design/Voice/lines.txt` and its 17 lines × 5 sets are English; the clip names come from
  the English words (`SessionMode.clipName`); `FocusSpeech.voice` only looks for English voices.
- App Store captions in `Design/AppStore/scenes.json`, the listing text, and `website/public/`.

## Sessions

### ☐ Session 1: Glossary and style

Write `docs/localization-style.md`: how each of Meditaring's own words is said in French and
Spanish (sit, return, ring, tree, wood, heartwood, dormant line, bell, bowl, catch, drift, the
practices, cyclic sigh, box breathing, body scan, loving-kindness, open awareness, let it be, Take
care), and short tone notes per language: *tu*/*tú*, warm and plain, short lines, sentence case,
typography (French spaces before `: ; ? !` as narrow no-break spaces, « » quotes; Spanish ¿ ¡),
no medical claims (`Design/PRINCIPLES.md`). Give alternatives where the choice isn't obvious.

**Done when** the developer and the reviewers have agreed every term. Sessions 2–5 can go ahead
while the review happens.

### ☑ Session 2: Plumbing

- `project.yml`: `developmentLanguage: en`, `knownRegions: [en, fr, es, Base]`; add
  `Localizable.xcstrings` and `InfoPlist.xcstrings` to both the app and the widgets, and
  `AppShortcuts.xcstrings` to the app. `just gen` and check that a build extracts strings into them.
- Move the purpose strings and display name into `InfoPlist.xcstrings`.
- Pin the test scheme's language and region to English, so the tests' English assertions hold
  on any simulator language.
- `just l10n-check`: a short script over the `.xcstrings` JSON that lists, per language, every key
  that's missing, still `new` or `needs_review`, and that exits non-zero if there are any. Before
  Session 6 it just reports.
- Check that nothing persisted (SwiftData, App Group, CloudKit, `Why` export) stores display text
  that should follow the language. Write down what's found.

**Done when** the app builds, the tests pass, and the catalogs hold the strings SwiftUI found by
itself.

Done November 11, 2026. How it came out:

- Catalogs: `Meditaring/Localizable.xcstrings`, `Meditaring/InfoPlist.xcstrings` and
  `Meditaring/AppShortcuts.xcstrings` for the app; `Widgets/Localizable.xcstrings` and
  `Widgets/InfoPlist.xcstrings` for the widgets. The strings in `Shared/` are compiled into both
  targets, so they land in both `Localizable` catalogs and are translated in each.
- Building in Xcode adds new strings to the catalogs; `xcodebuild` doesn't. `just l10n-sync`
  builds and does the same from the command line (`xcstringstool sync`), and marks strings gone
  from the code as stale. The first sync found 325 strings for the app (one of them the five Siri
  phrases, as a set) and 21 for the widgets; the plain `String`s Sessions 3–5 convert aren't
  among them yet.
- XcodeGen ignores `knownRegions` and only lists the languages a catalog already translates, so
  `just gen` writes project.yml's `knownRegions` into the project itself.
- `InfoPlist.xcstrings` holds the three purpose strings, written by hand (no build extracts
  them; `just l10n-sync` leaves that catalog alone). project.yml keeps the same English as the
  fallback; change both together. The display name stays out of the catalogs: it's "Meditaring"
  in every language, and a translated `CFBundleDisplayName` would also rename the dev variant,
  which `MEDITARING_DISPLAY_NAME` calls "Meditaring Dev". The widgets' `InfoPlist.xcstrings` is
  empty for the same reason.
- The test action runs in `en`, region `US`.
- `just l10n-check [fr|es]` lists, per catalog, the strings missing, `new` or `needs_review`, and
  fails while there are any. It skips stale strings, ones marked "Don't translate", and keys with
  nothing to translate once their values are taken out (`%@ · %@`, the empty key); those are
  marked "Don't translate" in the catalog. Quotation marks count as text: `“%@”` is translated.
- `just l10n-review <lang>` writes `build/l10n-review/<lang>.csv` (one row per string, plural
  form or Siri phrase, with its comment and an empty Note column) and Xcode's `<lang>.xcloc`
  for the reviewer. The export also writes the bundle names into both `InfoPlist.xcstrings`,
  so the recipe puts every catalog back afterwards.
- `just l10n-pseudo fr` (or `es`) captures the same scenes as the pseudo-languages in a real
  translation, into `build/l10n-pseudo/<lang>/`; a run with no argument leaves the languages out.

What's persisted, and whether it holds text in the language it was written in:

- SwiftData, synced through CloudKit (`Sit`, `WhyEntry`): raw values only (`modeRawValue`,
  `timing`, `pauseCauses`, moods as numbers), plus the meditator's own words (`note`,
  `WhyEntry.text`), which aren't translated. Nothing to change.
- App Group, `TreeSummary` (`Shared/AppGroup.swift`): `practiceTime` ("4 h 10 min of practice")
  and `counts` ("22 sits · 61 returns") are stored as finished English sentences, written by
  `TreeSnapshot.save` when home lays out the forest. After a language change the widgets keep the
  old language until the app next opens. Session 5: either store the numbers and let the widget
  word them, or rewrite the summary when the app starts. `lastSatLine` is worded by the widget
  at display time, so it follows the language once localized.
- App Group, `PendingSit`: a practice's raw value and minutes. Nothing to change.
- `UserDefaults` settings: raw values and numbers, plus `reminder.customRoutine`, the
  meditator's own words. Nothing to change.
- Live Activity (`SitActivityAttributes.practice`): the practice's name, in the language the sit
  began in. It lasts one sit, so that's fine.
- Reminder notifications: iOS keeps their title and body as written when scheduled. They're
  rescheduled whenever the app becomes active, so they catch up on the first open after a
  language change (Session 5 checks this).
- Apple Health: the samples' only metadata is the sit's start as a number. Nothing to change.
- `Why` export (`WhyJournal.text`): built when shared, never stored. Its dates already follow the
  locale; its title and file name ("Why I meditate") are English constants for Session 4.

### ☑ Session 3: Grammar out of code

Rewrite every place that builds English from pieces as whole localizable sentences with plural
variants: `Format` (count, practiceTime, pauses, sitLength), `DayLight`'s article, `Milestones`'
spelled numbers (use `.spellOut` number formatting or plain digits), `SitRecipe`'s joined line
and `capitalizedFirst`/`lowercasedFirst`, `Reminder`'s uppercasing. Drop the `en_US` pins so
numbers and decimals follow the locale. Each `.xcstrings` entry gets a comment saying where it
appears.

**Done when** English output is identical (the tests pass unchanged) and no code changes letter
case on translated text or adds English endings.

Done November 11, 2026. How it came out:

- Counts: `Format.count(n, .sit)` picks one plural entry per thing counted (`%lld sits`,
  `%lld returns`, `%lld days`, the practice-time units, and the tree's `recent sits`, `older
  months`, `earlier years`). English has its `one`/`other` forms in the catalog; French and
  Spanish fill theirs in Session 6/7. The tests' `Format.count(1, "sit")` still reads, as a
  literal names a `Format.Counted`.
- Practice time lists its units with the locale's narrow list style: commas throughout in
  English and French ("16 hours, 40 minutes"), "y" before the last part in Spanish.
  `sitLength` (`%lld sec`), `pauses` and "under a minute" are whole entries.
- Numbers follow the locale everywhere: the `en_US` pins in `Format`, `Mood.change` and
  `RingFacts` are gone. `Mood.change` has four whole entries (`+%@ step`, `+%@ steps`, `−…`).
- Ring names ("A November evening ring") are 48 entries, one per month and part of the day, as
  the article and word order change with the month and the language. `DayLight.Part` names the
  parts of the day.
- Milestones: the ordinal comes from the locale's ordinal formatter ("10th") into `Your %@ sit`
  and `Your %@ sit of %@`, with the practice named by its new `SessionMode.titleInSentence`
  rather than a lowercased title. Anniversaries two to ten years on are whole sentences ("Three
  years since your first ring"); `.spellOut` gives no capital at the start of a sentence, so
  from eleven they read in digits (`%lld years since your first ring`), where English said
  "Eleven" before.
- The recipe line: each part is two whole entries, one to open the line and one to follow a
  " · " ("Brown noise for 5 min" / "brown noise for 5 min"), with mid-sentence names in the new
  `titleInSentence` of `BackgroundSound.Kind` and `MinuteBell`. `lowercasedFirst` is gone. Box
  breathing has one sentence per arrangement of its holds. The quoted "let it be" is written
  into the recipe's entries; it must stay in step with `SessionMode.allowingReminder`.
- The guide lists focuses from `SessionMode.listedFocuses` ("The feet"), not by capitalizing.
- `capitalizedFirst` is kept for the meditator's own words only (the custom reminder routine),
  and capitalizes as the device's language does.
- Left for Sessions 4 and 5: sentences around these values still built from pieces in the
  model and views (`YearOfRings`, `RingFacts` "A break of %@", `Forest`'s captions, the stats
  lines, `TreeRingView`'s accessibility label, "Your first %@ ring", the reminder bodies), and
  the other `.title.lowercased()` calls (`SummaryView`, `HomeView`, `StatsView`, `YearOfRings`,
  `PlanCard`, `BreathTonesSection`, `SlideToBegin`), which can use `titleInSentence`-style
  entries.

### ☑ Session 4: Model strings

Make every model-layer string the meditator can see localizable (`String(localized:)`, or
`LocalizedStringResource` where it's passed to a view or an intent): the files listed under
*What has to change*, and any others a sweep finds. Interpolated values become format arguments.
Log messages and `fatalError`s stay English.

**Done when** a sweep for capitalized string literals in `Meditaring/`, `Shared/` and `Widgets/`
finds only localized strings, identifiers and logs.

Done November 11, 2026. How it came out:

- Every name and description in the model is a `String(localized:)` entry with a comment saying
  where it shows: practices, sounds, bells, breath cues, tones, moods, pause causes, periods and
  parts of the day, reminder routines and lines, welcome lines, hints, summary notes, the
  starting plan, the year of rings, the tree's key, a ring's facts and captions, the widgets'
  "Last sat" line, the Lock Screen's hints while a sit plays. The app's catalog went from 475 to
  863 strings; the widgets' holds their own copies of the `Shared/` lines.
- The sweep also covered the views' own `String`s (footers, values, alerts built in code), as
  the Done-when names all of `Meditaring/`. Helpers that only pass a title to SwiftUI
  (`GuideSection`, `StatTile`, Stats' `section`, `TimingNote`, the timing steppers, the custom
  length's dials, Intro's wide buttons, Settings' rows) now take a `LocalizedStringKey`.
- No more case changes on translated text: `Mood` and the stats periods gained mid-sentence forms
  (`Mood.titleInSentence`) or whole entries, and every `.title.lowercased()` is gone; the plan
  card's heading uses `.textCase(.uppercase)`. Footers that added sentence pieces are whole
  sentences joined by a space.
- The sit screen's focus line comes from `SessionMode.focusPrompts` ("feel the feet", "wish
  yourself well"), whole entries. `focuses` stays English: the voice says those words and names
  its clips after them (Session 8). The voice footer and the "let it be" switch quote the spoken
  words inside their entries, like the recipe line, so they must stay in step with the voice.
- The slide to begin takes its track words as an entry of their own ("Slide to begin", "Slide to
  begin day 3") instead of lowercasing its title.
- Units are entries too: `SitLengths.label` ("45 min", "2 h", "1 h 30"), a length picker's "min"
  and "h", a paced practice's timing ("3 + 1 in · 6 out s"). Quotation marks around the
  meditator's words are the `“%@”` entry, so French can use « ».
- One English change, VoiceOver only: Breath tones' stop button said "Stop hear a cyclic sigh";
  it now says "Stop the cyclic sigh" (and "Stop the box breath").
- Left English on purpose: the voice's words (`focuses`, `spokenFocuses`, `allowingReminder`),
  identifiers (raw values, keys, file and asset names), URLs, logs and preconditions, and the "Hz"
  and "kHz" symbols. Shortcuts' phrases and the intent's names were already localizable.

### ☑ Session 5: Views, system surfaces and layout

- Views: `Text(someString)`, `Label`, `navigationTitle`, alerts, `accessibilityLabel`/`Hint`,
  `GuideView`'s long text (keep its paragraphs as whole entries).
- Widgets, Live Activity, Control Center control, `StartSitIntent`, Siri phrases
  (`AppShortcuts.xcstrings`).
- Reminders: localized title and body, and rescheduled when the app starts in a different
  language from the one they were written in.
- Layout: run the app in the double-length pseudo-language and right-to-left pseudo-language
  (layout only; RTL isn't a target) on the iPhone 18 Pro and the iPhone Duo; fix truncation and
  overflow, mostly on home, summary, the plan card and the slide to begin.

**Done when** the pseudo-language shows no English left and no cut text on either screen.

Done November 11, 2026. How it came out:

- `just l10n-pseudo [double|rtl] [iphone|duo] [scenes]` screenshots 16 scenes (home, a practice's
  page, the plan card, a ring picked, the sit, the summary, the tree up close, a year of rings,
  settings, a practice's settings, both guides, the last sit, the key, stats, the introduction)
  into `build/l10n-pseudo/`, on the screenshot simulators, headless. A new `open=…` step in
  `MEDITARING_DEBUG_TREE` opens the sheets.
- The double-length pseudo-language is made by `scripts/l10n-pseudo-strings.py`, which doubles
  every catalog string in a copy of the built app ("Last sat %@" reads "Last sat %@ Last sat")
  and signs it again. iOS's own `-NSDoubleLocalizedStrings` doubles the plural formats as well
  and garbles every count ("#@value@ %#@value@"), so it can't be used here. A line that stays
  single is English the catalogs miss. Right to left uses the system's launch arguments.
- English found: "open" and "own" under the length picker, "open"/"open-ended" beside the
  practice on the tree of all practice, and "Off" for a reminder day and the minute bell. Each
  was a literal in a `cond ? "…" : someString`, which makes a plain `String` SwiftUI shows as
  is. They're entries now.
- Cut text fixed: the plan card's heading and practice line (the length drops beneath the
  practice when they don't fit), the slide to begin (a long prompt uses the room past the knob,
  then two lines, then smaller type), the quick-begin line on the tree of all practice, the
  mood scale's ends and "How do you feel now?", a year of rings' lines, the length picker's
  units, and the stats' periods (a menu when the segments would cut). Inline sheet titles that
  could run long (a practice's settings, the last sit, the key, stats, the tree up close) wrap
  to two lines (`wrappingInlineTitle`); the guide sets its large title in the page so it wraps,
  and the bar shows it once it scrolls away. Chevrons that point along the reading direction
  are `chevron.forward`/`backward`, so they turn round right to left.
- Widgets, the Control Center control, the Live Activity, `StartSitIntent` and the Siri phrases
  were already localizable (`LocalizedStringKey`/`LocalizedStringResource` and
  `AppShortcuts.xcstrings`, which keeps the `${applicationName}` token). The Live Activity's
  practice name is the practice's localized title.
- Reminders and the widgets' totals follow a language change without new code: changing the
  app's language restarts it, and at launch `Reminders.reschedule()` rewrites every pending
  reminder and `TreeSnapshot` (empty at launch) writes the widgets' words again. Until the app
  is opened in the new language, both keep the old one.
- Checked on the iPhone 18 Pro and the iPhone Duo (folded, its outer display; simctl can't
  unfold it). On the Duo's outer display the home tree may now shrink to 72 pt (was 120) so the
  plan's card and a long line fit, and a year of rings' tree gives up all its room to doubled
  lines; real French or Spanish, about a third longer than English, leaves it more. The view literals SwiftUI extracts (about 330) still have no comments; Session 6
  can add them where a translator needs context.

### ☑ Session 6: French

Translate all three catalogs into French, following the style guide, plurals included. `just
l10n-check` passes for `fr`. Walk every screen in French on the simulator. Export a review file
(`xcodebuild -exportLocalizations` or the catalogs) for the reviewer; apply their notes in a later
session or this one.

Done November 11, 2026:

- Every string of the app's three catalogs (Localizable, InfoPlist, AppShortcuts) and the
  widgets' Localizable is in French by the draft glossary (*assise*, *cerne*, *bois de cœur*,
  *ligne de repos*, *retour*), *tu* throughout, sentence case, narrow no-break spaces before
  `: ; ?` and inside « », curly apostrophes. Plurals have `one` (0 and 1 in French) and `other`.
  Entries are `translated`, not `needs_review`: the native-speaker review comes next, from the
  export.
- Wordings chosen where the English structure doesn't carry over: ring names are *Un cerne d’un
  matin de novembre* (elided *d’avril*, *d’août*, *d’octobre*); the heartwood line is *Tout
  octobre s’est déposé dans le bois de cœur* (the month stays lowercase); returns are *Ton
  attention est revenue 4 fois* (no participle agreeing with the meditator); the year's most-sat
  practice is *Pratique principale : respiration naturelle*; the mood average is *En général
  neutre avant, agréable après*; a practice's guide in the tree menu is *Comment ça marche :
  scan corporel*; streaks are *D’affilée, actuel · record*. Words that would agree with the
  meditator (*assis*, *prêt*, *détendu*, *revenu*) are rephrased, and *encore*/*de nouveau*
  avoided.
- Apple's French names: *Réglages*, *Santé*, *Minutes de pleine conscience*, *État d’esprit*,
  *Confidentialité et sécurité*, *Mouvements et forme*, *écran verrouillé*. The modes are *Son et
  vibrations*, *Son seul*, *Vibrations seules*.
- Walked in French with `just l10n-pseudo fr` on the iPhone 18 Pro and the iPhone Duo's outer
  display (16 scenes each). Nothing English was left; three labels that wrapped were shortened
  (*Vers le cœur*/*Vers l’écorce*, the streak tile) and the cyclic sigh's counts reworded
  (*inspir 3 + 1 · expir 6 s*). The year of rings' tree keeps its room on the Duo in French.
  Screens the debug hooks don't reach (reminder, sound and haptics, why you sit, your sits,
  about, background sound, bells, fine-tuning, widgets) were checked through the catalog, not
  on screen.
- Review files: `just l10n-review fr` → `build/l10n-review/fr.csv` and `fr.xcloc`.

### ☑ Session 7: Spanish

Same as Session 6, for `es`.

Done November 11, 2026:

- Every string of the same four catalogs is in Spanish by the draft glossary (*sesión*,
  *anillo*, *corazón de la madera*, *línea de reposo*, *regreso*), *tú* throughout, sentence
  case, ¿ before every question, «» with no inner spaces (the RAE's style; “ ” is the open
  alternative), no apostrophes. Plurals have `one` and `other`. Entries are `translated`; the
  native review comes from the export.
- Wordings chosen where the English structure doesn't carry over: ring names are *Un anillo de
  una tarde de noviembre* (evening is *de un anochecer*, so it differs from *noche*); the stats'
  parts of the day are *Mañana*, *Tarde*, *Anochecer*, *Noche*; the heartwood line is *Todo
  octubre se ha asentado en el corazón de la madera*; milestones are *Tu 100.º anillo* because
  the system's Spanish ordinal is masculine (*100.º*) and *sesión* is feminine; *Welcome* is *Te
  damos la bienvenida* (no gender); the breath is *inhala*/*exhala* (nouns *inhalación*,
  *exhalación*); *yourself* in loving-kindness is *ti* (*deséate el bien*); streaks are
  *Seguidos, ahora · récord* (no *racha*); the year's most-sat practice is *Sobre todo
  respiración natural, casi siempre por la mañana*.
- Apple's Spanish names: *Ajustes*, *Salud*, *Minutos de atención plena*, *Estado de ánimo*,
  *Privacidad y seguridad*, *Movimiento y forma física*, *pantalla bloqueada*. The modes are
  *Sonido y vibración*, *Solo sonido*, *Solo vibración*.
- Walked in Spanish with `just l10n-pseudo es` on the iPhone 18 Pro and the iPhone Duo's outer
  display (16 scenes each). Nothing English was left; the streak tile was shortened. The same
  screens as in French were checked through the catalog only.
- Review files: `just l10n-review es` → `build/l10n-review/es.csv` and `es.xcloc`.

### ☑ Session 8: Voice in each language

- `Design/Voice/lines/<lang>.txt` (from `lines.txt`): the same clip IDs (the current English
  file names, kept as stable IDs), with the words to say in that language. Check whether
  "whatever arises" (open awareness) is spoken, and add it if it is.
- `Design/Voice/raw/<lang>/<set>/…`; existing English sets move to `raw/en/`.
- `just voice` processes each language into `Meditaring/Voice/<lang>--<set>--<line>.m4a` (the
  bundle stays flat) and lists what's missing per language.
- `VoiceSets` reads only the current language's clips; `FocusSpeech` picks a voice in the app's
  language; the synthesized text comes from the catalog.
- Update `Design/Voice/README.md` and the tests.

**Done when** French and Spanish sits speak with the synthesized voice and switch to recordings
as soon as `just voice` bundles them. Recording happens outside sessions, at the developer's pace.

Done November 11, 2026:

- `Design/Voice/lines/en.txt` (was `lines.txt`), `fr.txt` and `es.txt` list the same 17 clip IDs
  with each language's words, as in `docs/localization-style.md` (*les pieds*, *toi-même*,
  *présence ouverte*, *laisse être*; *los pies*, *ti*, *conciencia abierta*, *déjalo ser*).
  "Whatever arises" is only on the sit screen: open awareness says its own name, so no line was
  added.
- The five English sets moved to `Design/Voice/raw/en/1…5`; `raw/fr/` and `raw/es/` wait, empty.
  `just voice` writes `Meditaring/Voice/<lang>--<set>--<line>.m4a`, says which languages have no
  recordings yet, stops when a language's IDs differ from English, and warns about a folder in
  `raw/` that isn't a language.
- `VoiceSets` reads only the app's language (`Bundle.main.preferredLocalizations`), so a French or
  Spanish sit, with no recordings, leaves every line to the synthesized voice and picks up a set
  as soon as one is bundled. `FocusSpeech.voice` picks a voice in that language (the meditator's
  own variety first, then quality, then fr-FR / es-ES / en-US).
- `SessionMode.spokenFocuses` and `allowingReminder` are catalog entries now, keyed by the
  English words; the clip IDs come from the English words, whatever the language. A test checks
  that each `lines/<lang>.txt` says what the catalog says.
- Not heard on a device or simulator in French or Spanish: the tests cover the choice of clips
  and voice, and the synthesized voice itself is iOS's.

### ☑ Session 9: App Store listing and screenshots

- `Design/AppStore/listing/<lang>.md`: name, subtitle, promotional text, description, keywords,
  what's new, in en/fr/es, written to App Store Connect's character limits (keywords are written
  for each language, not translated).
- `scenes.json` gets captions per language; `just screenshots` and `screenshots-compose` take a
  language and launch the simulator in it (`-AppleLanguages`, `-AppleLocale`), writing
  `build/app-store/<lang>/…`. Check that the caption fonts have every accented character.

Done November 11, 2026:

- `Design/AppStore/listing/en.md`, `fr.md` and `es.md` hold each field to paste, under a heading
  with its limit. The English text moved there from `docs/app-store-submission.md`, unchanged
  except for an "In English, French and Spanish" line and the 1.1 what's new. French and Spanish
  are written in the glossary's words, *tu*/*tú*, with Apple's names (*Santé*, *Minutes de pleine
  conscience*, *État d’esprit*; *Salud*, *Minutos de atención plena*, *Estado de ánimo*). The
  subtitles are *Médite les yeux fermés* and *Medita con los ojos cerrados*. Keywords are chosen
  per language, with no word from the name or subtitle and none twice.
- `just listing-check [lang]` (`scripts/app-store-listing.py`) checks every field against its
  limit, keeps the keywords within 100 bytes as well as characters, and checks French narrow
  no-break spaces. A repeated keyword is a warning: the English keywords have "breathing" twice
  (*breathing*, *box breathing*), as in 1.0; left for the developer.
- `scenes.json` captions are `{ "en", "fr", "es" }`. `just screenshots [lang] [device] [scene]`
  launches each scene with `-AppleLanguages (<lang>) -AppleLocale <lang>_<REGION>` (en_US, fr_FR,
  es_ES) and writes `build/app-store/raw/<lang>/` and `build/app-store/<lang>/`; with no language
  it does all three. `just screenshots-compose [lang]` re-captions every captured language, and
  takes the header and search images' name and subtitle from the listing. The argument order
  changed: one scene is now `just screenshots fr iphone summary`.
- The caption fonts have every French and Spanish letter, « » and ¿ ¡ (Latin-1, Œ œ, curly
  quotes), but not the narrow no-break space. `screenshots-compose` now reads each font's
  character map and stops if any language's caption, name or subtitle has a character a font
  lacks; French captions avoid `: ; ? !`.
- Captured in French and Spanish on the iPhone 18 Pro (not the Duo). The captions fit in two
  lines; the French ring caption was shortened to stay at two.

### ☑ Session 10: Website

`website/public/fr/` and `/es/` for the home, privacy and support pages, `hreflang` links and a
language switch in the footer, sitemap entries, and `scripts/check-website.sh` covering them.
The privacy policy's meaning must match the English exactly. The App Store listing can then
give each language its own privacy and support URL.

Done November 11, 2026:

- `fr/` and `es/` each have `index.html`, `privacy/index.html`, `support/index.html` and a
  `404.html` (Cloudflare serves the nearest 404 page, so a missing `/fr/…` gets the French one).
  The paths below the language are the English ones (`/fr/privacy/`), so each page's versions
  are found by swapping the first folder, and the `#fragment` ids stay the same.
- The privacy policies are translated sentence by sentence, nothing added or left out; the
  effective date stays November 7, 2026. Apple's and Cloudflare's policies link to their French
  and Spanish pages. One English wording has no app label behind it: "Share this tree" (the
  tree's menu says *Share as a print* and *Save as a wallpaper*), so the translations say "when
  you choose to share a tree".
- Every app label quoted is the catalog's (*Réglages › Tes assises › Santé*, *Effacer toutes les
  assises*; *Ajustes › Tus sesiones › Salud*, *Borrar todas las sesiones*…), and Apple's names
  are iOS's (*Mouvements et forme*, *Movimiento y forma física*). The Siri example is the
  shortcut's own phrase in each language (« Commencer une assise dans Meditaring », «Empezar
  una sesión en Meditaring»), since *Start box breathing* has no natural French or Spanish form
  with the practice inserted.
- Every page, English included, has `hreflang` links (en, fr, es, x-default → English) and a
  footer language switch to the same page in each language. `sitemap.xml` lists all nine pages
  with their alternates.
- `demo.js` speaks the page's language (`<html lang>`): the sit's cues, the return count, the
  sample tree's practices, carved words, dates and ring descriptions.
- On the home page the French and Spanish headline lines are longer than "Grow a ring.", so
  there the headline is a little smaller and its lines may wrap (`style.css`).
- `scripts/check-website.sh` now also fails when a page lacks a version in another language,
  says the wrong `<html lang>`, has wrong or missing `hreflang` links or canonical, has no
  footer switch (or doesn't mark its own language), is missing from the sitemap, or the
  sitemap lists a page that doesn't exist; and when French text (including the title and
  descriptions) lacks the U+202F before `: ; ? !` or inside « ». The site's fonts don't have
  U+202F; browsers draw that space from a fallback font, which is fine for a space.
- Not done: the app's Settings › About links still open the English pages
  (`Meditaring/App/SiteLinks.swift`); they could follow the app's language.

### ☐ Session 11: Full check and release 1.1

- `just l10n-check` passes; the tests pass.
- In each language, on the simulator (or a Parallels VM, never the MacBook): first launch, every
  practice with voice, summary, stats, tree up close, reminders, widgets, Live Activity,
  Siri/Shortcuts phrases, Apple Health prompts, changing the language in Settings.
- Native speakers try a TestFlight build.
- `MARKETING_VERSION` 1.1, upload, enter the listings and screenshots, submit.
- Update `README.md` (a Languages section) and `docs/app-store-submission.md`.

Done November 11, 2026, in the repository; left unticked until 1.1 is submitted:

- `just l10n-check` passes for French and Spanish and `just test` passes.
- `MARKETING_VERSION` is 1.1 in `project.yml`. The build number stays 2: `just upload --bumped`
  raises it.
- `README.md` has a Languages section (what's translated, how the language is chosen, where the
  catalogs, voice lines, listing and site live, and the `l10n` recipes).
- `docs/app-store-submission.md` has "Releasing 1.1 (French and Spanish)": the developer's steps
  in order, from the native speakers' review and deploying the site to the per-language
  walkthrough, TestFlight, and entering each language's listing, URLs and screenshots.
- The developer's: the walkthrough in each language (simulator or Parallels VM, never the
  MacBook), native speakers on TestFlight, the upload, the listings and screenshots in App Store
  Connect, and submitting. Session 1's glossary is still waiting on the reviewers too.

## Log

- November 11, 2026: plan written and decisions taken.
- November 11, 2026: Session 1 drafted `docs/localization-style.md` (glossary and tone); left unticked until the developer and reviewers agree every term.
- November 11, 2026: Session 2 added the String Catalogs, `just l10n-sync` and `just l10n-check`, pinned the tests to English, and wrote down what persisted data holds display text.
- November 11, 2026: Session 3 took the grammar out of code: plural entries for counts, whole sentences for ring names, milestones and the recipe line, and numbers that follow the locale.
- November 11, 2026: Session 4 made the model's strings, and the strings views build in code, catalog entries with comments, with no code changing the case of translated text.
- November 11, 2026: Session 5 added `just l10n-pseudo`, localized the last English literals in views, and fixed the text the double-length pseudo-language cut on the iPhone 18 Pro and the iPhone Duo.
- November 11, 2026: Session 6 translated every catalog into French, walked the app in French on both simulators, and added `just l10n-review` for the reviewer's export.
- November 11, 2026: Session 7 translated every catalog into Spanish, walked the app in Spanish on both simulators, and exported the reviewer's files.
- November 11, 2026: Session 8 gave the voice a lines file and recordings folder per language, bundled as `<lang>--<set>--<line>`, with the synthesized voice speaking the app's language from the catalog until a language is recorded.
- November 11, 2026: Session 9 wrote the App Store listing in English, French and Spanish with `just listing-check`, gave the screenshots a caption per language, and made `just screenshots` capture and caption each language into `build/app-store/<lang>`.
- November 11, 2026: Session 10 put the website's home, privacy and support pages in French and Spanish, with `hreflang` links, a footer language switch, sitemap entries and `scripts/check-website.sh` checking all of it.
- November 11, 2026: Session 11 set the version to 1.1, added the README's Languages section and the release steps for 1.1 to `docs/app-store-submission.md`; the walkthrough, TestFlight and submission are the developer's.
