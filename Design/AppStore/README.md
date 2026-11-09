# App Store images

`just screenshots` makes every image the App Store asks for, in about three minutes a device:

| Output (in `build/app-store/`) | Size | App Store Connect |
| --- | --- | --- |
| `iphone/NN-<scene>.png` | 1206×2622 | iPhone with Dynamic Island (medium display), required |
| `duo/NN-<scene>.png` | 1398×2034 | iPhone Duo, outer display; optional until April 2027 |
| `header.png` | 3840×1646 (21:9) | Product page header, optional |
| `search.png` | 3840×2560 (3:2) | Search results, optional |

Drag them in by number: the order is the order in `scenes.json`.

## How it works

1. `scripts/app-store-capture.sh` builds a Debug variant with its own bundle ID, no iCloud and seven
   years of sample sits, installs it on simulators kept for this ("Meditaring Shots iPhone 18 Pro",
   "Meditaring Shots iPhone Duo", created on first use), and stages each scene in `scenes.json`
   with the app's `MEDITARING_DEBUG_*` hooks (README, Build). The simulators boot headless, so
   Simulator.app never opens, with a 9:41 status bar, and shut down when it's done. Raw captures
   land in `build/app-store/raw/`.
2. `scripts/app-store-compose.py` puts each capture in a phone under its caption, on paper or night,
   and builds the header and search images from the `hero` scenes. It draws SVG and renders it with
   `resvg` in the website's fonts (`fonts/`), then removes the alpha channel, which App Store
   Connect refuses.

## Changing them

- **A caption:** edit `scenes.json`, then `just screenshots-compose` (seconds, no simulators).
  Captions wrap onto even lines by themselves; `\n` forces a break.
- **One scene:** `just screenshots iphone summary` captures that scene on that device only.
- **A new scene:** add it to `scenes.json`. `wait` must cover the launch ripple (about 4 s) and
  whatever the hooks do; a summary needs its sit's whole length plus the ring's growth (80 s for a
  one-minute sit).
- **The look:** colours, sizes and layout are at the top of `scripts/app-store-compose.py`.

## Known limits

- **iPhone Duo inner display:** `simctl` can't unfold the Duo and this Xcode has no Simulator.app
  to do it by hand, so only the outer display is captured. The inner display (2007×2853) would need
  a real device or a Simulator with a Fold menu.
- **The sit scene** is caught mid-breath, so the breath light's glow varies a little between runs.
- **Fonts:** `fonts/` holds the website's Newsreader and Atkinson Hyperlegible Next converted to
  TTF for `resvg` (Latin subsets, SIL Open Font License 1.1, as in `website/public/fonts`).
  Newsreader's family name is "Newsreader 16pt".
