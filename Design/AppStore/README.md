# App Store images

`just screenshots` makes every image the App Store asks for, in English, French and Spanish, in
about three minutes a device and language. `just screenshots fr` makes one language's.

| Output (in `build/app-store/<lang>/`) | Size | App Store Connect |
| --- | --- | --- |
| `iphone/NN-<scene>.png` | 1206×2622 | iPhone with Dynamic Island (medium display), required |
| `duo/NN-<scene>.png` | 1398×2034 | iPhone Duo, outer display; optional until April 2027 |
| `ipad/NN-<scene>.png` | 2064×2752 | iPad 13-inch display, required for an iPad app; smaller iPads get scaled copies |
| `mac/NN-<scene>.png` | 2880×1800 (16:10) | Mac, required for the Mac app: the window under its caption |
| `header.png` | 3840×1646 (21:9) | Product page header, optional |
| `search.png` | 3840×2560 (3:2) | Search results, optional |

Drag each language's into that language's listing, by number: the order is the order in
`scenes.json`. The listing's text is in `listing/<lang>.md` (`just listing-check` checks it
against App Store Connect's limits).

## How it works

1. `scripts/app-store-capture.sh` builds a Debug variant with its own bundle ID, no iCloud and seven
   years of sample sits, installs it on simulators kept for this ("Meditaring Shots iPhone 18 Pro",
   "Meditaring Shots iPhone Duo", "Meditaring Shots iPad Pro 13 inch M5 12GB", created on first use), and stages each scene in `scenes.json`
   with the app's `MEDITARING_DEBUG_*` hooks (README, Build). The simulators boot headless, so
   Simulator.app never opens, with a 9:41 status bar, and shut down when it's done. Each scene is
   launched in each language with `-AppleLanguages` and `-AppleLocale` (en_US, fr_FR, es_ES), so
   the simulator itself stays in English. Raw captures land in `build/app-store/raw/<lang>/`.
   The Mac's come from the Mac Catalyst build on this Mac instead: launched in the background with
   `open -g` (it never takes focus) and muted (`MEDITARING_DEBUG_MUTE`), it sizes its own window,
   sets the scene's appearance and saves the window, sheets included, after the scene's `wait`
   (`App/DebugMacCapture.swift`), since capturing a window from outside needs Screen Recording.
   Its sample sits live in the sandbox container of the screenshot bundle ID, reset each run.
2. `scripts/app-store-compose.py` puts each capture in a phone (on the Mac, a window) under its caption, on paper or night,
   and builds the header and search images from the `hero` scenes, with the name and subtitle
   from `listing/<lang>.md`. It first looks up every character of every language's captions,
   name and subtitle in each font in `fonts/`, and stops if one is missing, rather than
   leave a letter out of the image. It draws SVG and renders it with `resvg` in the website's fonts,
   then removes the alpha channel, which App Store Connect refuses.

## Changing them

- **A caption:** edit `scenes.json` (every scene has a caption in `en`, `fr` and `es`), then
  `just screenshots-compose` (seconds, no simulators; `just screenshots-compose fr` for one
  language). Captions wrap onto even lines by themselves; `\n` forces a break.
- **A caption that isn't true on a device:** give the scene `deviceCaptions` with that device's
  line in every language, as the sit scene has for the iPad and Mac (they have no haptics).
- **One scene:** `just screenshots fr iphone summary` captures that scene on that device in that
  language only; `just screenshots "" iphone summary` in every language.
- **A language:** add it to `languages` in `scripts/app-store-capture.sh`, a caption for it to
  every scene, and a `listing/<lang>.md`.
- **A new scene:** add it to `scenes.json`. `wait` must cover the launch ripple (about 4 s) and
  whatever the hooks do; a summary needs its sit's whole length plus the ring's growth (80 s for a
  one-minute sit).
- **The look:** colours, sizes and layout are at the top of `scripts/app-store-compose.py`.

## Known limits

- **iPhone Duo inner display:** `simctl` can't unfold the Duo and this Xcode has no Simulator.app
  to do it by hand, so only the outer display is captured. The inner display (2007×2853) would need
  a real device or a Simulator with a Fold menu.
- **iPad resize grip:** iPadOS draws a window-resize grip in the bottom-right corner of every
  capture, and the simulator won't leave windowed apps mode (SpringBoard's `SBFlexibleWindowingEnabled`
  and `UIRequiresFullScreen` don't change it). The composer covers it with the background just left of
  it (`IPAD_GRIP`), which only works while every scene's corner is plain background.
- **The sit scene** is caught mid-breath, so the breath light's glow varies a little between runs.
- **Fonts:** `fonts/` holds the app's and the website's Literata and Atkinson Hyperlegible Next as
  TTF for `resvg` (Latin subsets, SIL Open Font License 1.1, as in `website/public/fonts`).
  Literata is a static instance at its display optical size (`opsz` 72, regular), since the
  captions are set large. They cover Latin-1, Œ œ, curly quotes, ‹ › and
  the dashes, which is every French and Spanish letter, ¿ ¡ and « », but not the narrow no-break
  space (U+202F) French puts before `: ; ? !`: a caption with one of those would fail the font
  check, so write French captions without them, or use a plain no-break space (U+00A0).
