#!/usr/bin/env python3
"""Turns the raw captures from scripts/app-store-capture.sh into App Store images:

  build/app-store/<device>/NN-<scene>.png   each screenshot under its caption, at the device's size
  build/app-store/header.png                product page header, 3840×1646 (21:9)
  build/app-store/search.png                search results, 3840×2560 (3:2)

Captions and order come from Design/AppStore/scenes.json; `hero` scenes make the header and
search images. Everything is drawn as SVG and rendered by resvg in the website's own fonts
(Design/AppStore/fonts), then flattened: App Store Connect refuses images with an alpha channel.
Standard library only.
"""
import html
import json
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCENES = ROOT / "Design/AppStore/scenes.json"
FONTS = ROOT / "Design/AppStore/fonts"
RAW = ROOT / "build/app-store/raw"
OUT = ROOT / "build/app-store"

# The website's palette (website/public/style.css), which the app shares.
PAPER, INK, MUTED = "#f3eee3", "#2a2b22", "#5f5f53"
NIGHT, NIGHT_INK, NIGHT_MUTED = "#10140f", "#ece7da", "#a9a898"
GOLD = "#debd8f"
BACKDROPS = {"paper": (PAPER, INK), "night": (NIGHT, NIGHT_INK)}

DISPLAY = "Newsreader 16pt"
UI = "Atkinson Hyperlegible Next"
# Newsreader's average advance is close to half its size; enough to wrap a caption by.
CHAR_EM = 0.47

NAME = "Meditaring"
SUBTITLE = "Meditate with your eyes closed"


def wrap(text, size, width):
    """Splits a caption into the fewest lines that fit `width`, as even in length as can be, so
    no word is left alone on the last line. A literal \n forces a break."""
    fits = lambda line: len(line) * size * CHAR_EM <= width
    lines = []
    for paragraph in text.split("\n"):
        words = paragraph.split()
        for count in range(1, len(words) + 1):
            best = None
            # Every way to cut the words into `count` lines; captions are short enough to try them all.
            def cuts(start, left):
                if left == 1:
                    yield [" ".join(words[start:])]
                    return
                for end in range(start + 1, len(words) - left + 2):
                    for rest in cuts(end, left - 1):
                        yield [" ".join(words[start:end])] + rest
            for option in cuts(0, count):
                if all(fits(line) for line in option):
                    longest = max(len(line) for line in option)
                    if best is None or longest < best[0]:
                        best = (longest, option)
            if best:
                lines += best[1]
                break
        else:
            lines += words or [""]
    return lines


def text_block(lines, x, y, size, fill, family=DISPLAY, anchor="middle", leading=1.18, weight=400):
    """Lines of text whose first baseline is at `y`."""
    spans = "".join(
        f'<tspan x="{x:.1f}" y="{y + i * size * leading:.1f}">{html.escape(line)}</tspan>'
        for i, line in enumerate(lines)
    )
    # Quoted: a family name with a number in it ("Newsreader 16pt") doesn't parse bare.
    return (f'<text font-family="&quot;{family}&quot;" font-size="{size:.1f}" font-weight="{weight}" '
            f'fill="{fill}" text-anchor="{anchor}">{spans}</text>')


def phone(image, x, y, width, height, night=False, uid="p"):
    """A screenshot in a simple phone body: a dark bezel round a screen with the device's corners."""
    bezel = width * 0.022
    radius = width * 0.135
    body = "#2f382c" if night else "#1f211c"
    w, h = width + 2 * bezel, height + 2 * bezel
    return f"""
  <defs>
    <clipPath id="screen-{uid}"><rect x="{x:.1f}" y="{y:.1f}" width="{width:.1f}" height="{height:.1f}" rx="{radius:.1f}"/></clipPath>
    <filter id="shadow-{uid}" x="-20%" y="-20%" width="140%" height="140%">
      <feDropShadow dx="0" dy="{width * 0.02:.1f}" stdDeviation="{width * 0.035:.1f}" flood-color="#000" flood-opacity="{0.45 if night else 0.18}"/>
    </filter>
  </defs>
  <rect x="{x - bezel:.1f}" y="{y - bezel:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{radius + bezel:.1f}" fill="{body}" filter="url(#shadow-{uid})"/>
  <image href="{image}" x="{x:.1f}" y="{y:.1f}" width="{width:.1f}" height="{height:.1f}" clip-path="url(#screen-{uid})" preserveAspectRatio="xMidYMid slice"/>"""


def png_size(path):
    with open(path, "rb") as f:
        head = f.read(24)
    return int.from_bytes(head[16:20], "big"), int.from_bytes(head[20:24], "big")


def render(svg, width, height, dest):
    """Renders `svg` at width×height into `dest`, with no alpha channel."""
    dest.parent.mkdir(parents=True, exist_ok=True)
    source = OUT / "svg" / (dest.stem + ".svg")
    source.parent.mkdir(parents=True, exist_ok=True)
    source.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" '
                      f'viewBox="0 0 {width} {height}">{svg}\n</svg>\n')
    subprocess.run(["resvg", "--skip-system-fonts", "--use-fonts-dir", str(FONTS),
                    "--resources-dir", str(ROOT), "-w", str(width), "-h", str(height),
                    str(source), str(dest)], check=True)
    if shutil.which("magick"):
        subprocess.run(["magick", str(dest), "-alpha", "off", f"PNG24:{dest}"], check=True)
    else:
        jpeg = dest.with_suffix(".jpg")
        subprocess.run(["sips", "-s", "format", "jpeg", "-s", "formatOptions", "100", str(dest), "--out", str(jpeg)],
                       check=True, capture_output=True)
        subprocess.run(["sips", "-s", "format", "png", str(jpeg), "--out", str(dest)], check=True, capture_output=True)
        jpeg.unlink()


def screenshot(scene, raw, dest):
    """The capture under its caption, on a canvas of the capture's own size."""
    width, height = png_size(raw)
    background, ink = BACKDROPS[scene.get("backdrop", "paper")]
    night = scene.get("backdrop") == "night"
    # The phone takes the lower 82% and runs off the bottom edge, keeping its proportions.
    top = height * 0.185
    scale = 0.84
    w, h = width * scale, height * scale
    size = height * 0.034
    lines = wrap(scene["caption"], size, width * 0.84)
    block = size * 1.18 * (len(lines) - 1)
    first = (top - block) / 2 + size * 0.36
    svg = (f'<rect width="100%" height="100%" fill="{background}"/>'
           + text_block(lines, width / 2, first, size, ink)
           + phone(raw, (width - w) / 2, top, w, h, night=night))
    render(svg, width, height, dest)


def header(heroes, dest):
    """21:9: the name and subtitle on the left, the hero screens in a row on the right."""
    width, height = 3840, 1646
    margin = 240
    ph = 1400
    shots = [(raw, png_size(raw)) for raw in heroes]
    pw = [ph * w / h for _, (w, h) in shots]
    gap = 90
    x = width - margin - sum(pw) - gap * (len(pw) - 1)
    svg = f'<rect width="100%" height="100%" fill="{PAPER}"/>'
    sub_lines = wrap(SUBTITLE, 92, x - margin - 120)
    svg += text_block([NAME], margin, 700, 230, INK, anchor="start")
    svg += text_block(sub_lines, margin, 860, 92, MUTED, anchor="start")
    svg += f'<rect x="{margin}" y="{860 + 92 * 1.18 * (len(sub_lines) - 1) + 90}" width="160" height="8" rx="4" fill="{GOLD}"/>'
    for i, ((raw, _), w) in enumerate(zip(shots, pw)):
        svg += phone(raw, x, (height - ph) / 2, w, ph, uid=f"h{i}")
        x += w + gap
    render(svg, width, height, dest)


def search(heroes, dest):
    """3:2: the subtitle over the hero screens, which run off the bottom edge."""
    width, height = 3840, 2560
    ph = 2150
    shots = [(raw, png_size(raw)) for raw in heroes]
    pw = [ph * w / h for _, (w, h) in shots]
    gap = 150
    x = (width - sum(pw) - gap * (len(pw) - 1)) / 2
    svg = f'<rect width="100%" height="100%" fill="{PAPER}"/>'
    svg += text_block([SUBTITLE], width / 2, 330, 150, INK)
    for i, ((raw, _), w) in enumerate(zip(shots, pw)):
        svg += phone(raw, x, 520, w, ph, uid=f"s{i}")
        x += w + gap
    render(svg, width, height, dest)


def main():
    if not shutil.which("resvg"):
        sys.exit("resvg is needed: brew install resvg")
    scenes = json.loads(SCENES.read_text())["scenes"]
    made = []
    for device in sorted(p for p in RAW.iterdir() if p.is_dir()) if RAW.exists() else []:
        target = OUT / device.name
        if target.exists():
            shutil.rmtree(target)
        for n, scene in enumerate(scenes, 1):
            raw = device / f"{scene['id']}.png"
            if raw.exists():
                dest = target / f"{n:02d}-{scene['id']}.png"
                screenshot(scene, raw, dest)
                made.append(dest)
    # The header and search images use the iPhone's captures, the closest to what most people hold.
    heroes = [RAW / "iphone" / f"{s['id']}.png" for s in scenes if s.get("hero")]
    if heroes and all(p.exists() for p in heroes):
        header(heroes, OUT / "header.png")
        search(heroes, OUT / "search.png")
        made += [OUT / "header.png", OUT / "search.png"]
    if not made:
        sys.exit("No captures in build/app-store/raw: run scripts/app-store-capture.sh first.")
    for path in made:
        w, h = png_size(path)
        print(f"✓ {path.relative_to(ROOT)}  {w}×{h}")


if __name__ == "__main__":
    main()
