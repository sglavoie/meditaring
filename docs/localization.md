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

### ☐ Session 2: Plumbing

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

### ☐ Session 3: Grammar out of code

Rewrite every place that builds English from pieces as whole localizable sentences with plural
variants: `Format` (count, practiceTime, pauses, sitLength), `DayLight`'s article, `Milestones`'
spelled numbers (use `.spellOut` number formatting or plain digits), `SitRecipe`'s joined line
and `capitalizedFirst`/`lowercasedFirst`, `Reminder`'s uppercasing. Drop the `en_US` pins so
numbers and decimals follow the locale. Each `.xcstrings` entry gets a comment saying where it
appears.

**Done when** English output is identical (the tests pass unchanged) and no code changes letter
case on translated text or adds English endings.

### ☐ Session 4: Model strings

Make every model-layer string the meditator can see localizable (`String(localized:)`, or
`LocalizedStringResource` where it's passed to a view or an intent): the files listed under
*What has to change*, and any others a sweep finds. Interpolated values become format arguments.
Log messages and `fatalError`s stay English.

**Done when** a sweep for capitalized string literals in `Meditaring/`, `Shared/` and `Widgets/`
finds only localized strings, identifiers and logs.

### ☐ Session 5: Views, system surfaces and layout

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

### ☐ Session 6: French

Translate all three catalogs into French, following the style guide, plurals included. `just
l10n-check` passes for `fr`. Walk every screen in French on the simulator. Export a review file
(`xcodebuild -exportLocalizations` or the catalogs) for the reviewer; apply their notes in a later
session or this one.

### ☐ Session 7: Spanish

Same as Session 6, for `es`.

### ☐ Session 8: Voice in each language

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

### ☐ Session 9: App Store listing and screenshots

- `Design/AppStore/listing/<lang>.md`: name, subtitle, promotional text, description, keywords,
  what's new, in en/fr/es, written to App Store Connect's character limits (keywords are written
  for each language, not translated).
- `scenes.json` gets captions per language; `just screenshots` and `screenshots-compose` take a
  language and launch the simulator in it (`-AppleLanguages`, `-AppleLocale`), writing
  `build/app-store/<lang>/…`. Check that the caption fonts have every accented character.

### ☐ Session 10: Website

`website/public/fr/` and `/es/` for the home, privacy and support pages, `hreflang` links and a
language switch in the footer, sitemap entries, and `scripts/check-website.sh` covering them.
The privacy policy's meaning must match the English exactly. The App Store listing can then
give each language its own privacy and support URL.

### ☐ Session 11: Full check and release 1.1

- `just l10n-check` passes; the tests pass.
- In each language, on the simulator (or a Parallels VM, never the MacBook): first launch, every
  practice with voice, summary, stats, tree up close, reminders, widgets, Live Activity,
  Siri/Shortcuts phrases, Apple Health prompts, changing the language in Settings.
- Native speakers try a TestFlight build.
- `MARKETING_VERSION` 1.1, upload, enter the listings and screenshots, submit.
- Update `README.md` (a Languages section) and `docs/app-store-submission.md`.

## Log

- November 11, 2026: plan written and decisions taken.
- November 11, 2026: Session 1 drafted `docs/localization-style.md` (glossary and tone); left unticked until the developer and reviewers agree every term.
