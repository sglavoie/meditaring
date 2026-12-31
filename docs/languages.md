# Languages

What is translated and how. Back to the [README](../README.md).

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
catalogs' languages, and `just l10n-check` passes again. The words and tone each
language uses are in [French and Spanish: words and style](localization-style.md).
