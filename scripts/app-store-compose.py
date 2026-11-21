#!/usr/bin/env python3
"""Turns the raw captures from scripts/app-store-capture.sh into App Store images, per language:

  build/app-store/<lang>/<device>/NN-<scene>.png   each screenshot under its caption, at the device's size
  build/app-store/<lang>/header.png                product page header, 3840×1646 (21:9)
  build/app-store/<lang>/search.png                search results, 3840×2560 (3:2)

  scripts/app-store-compose.py          every language captured in build/app-store/raw/<lang>
  scripts/app-store-compose.py fr       one language

Captions and order come from Design/AppStore/scenes.json, the name and subtitle from the listing
in Design/AppStore/listing/<lang>.md; `hero` scenes make the header and search images. Before
drawing, every character of the text is looked up in the fonts, so a letter a font lacks stops
the run rather than going missing from the image. Everything is drawn as SVG and rendered by resvg in the
website's own fonts (Design/AppStore/fonts), then flattened: App Store Connect refuses images
with an alpha channel. Standard library only.
"""
import html
import importlib.util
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

DISPLAY = "Literata"
UI = "Atkinson Hyperlegible Next"
# Captions wrap by the display font's own advance widths, with this much room left for kerning.
WRAP_SLACK = 0.97

# The listing's fields, read by scripts/app-store-listing.py.
_spec = importlib.util.spec_from_file_location("listing", ROOT / "scripts/app-store-listing.py")
listing = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(listing)


def glyphs(font):
    """Each character `font` (a TrueType file) has a glyph for, with that glyph's id, from its
    Unicode cmap."""
    data = font.read_bytes()
    u16 = lambda at: int.from_bytes(data[at:at + 2], "big")
    u32 = lambda at: int.from_bytes(data[at:at + 4], "big")
    tables = {data[12 + 16 * i:16 + 16 * i].decode("latin-1"): u32(20 + 16 * i) for i in range(u16(4))}
    cmap = tables["cmap"]
    found = {}
    for i in range(u16(cmap + 2)):
        platform, encoding, offset = u16(cmap + 4 + 8 * i), u16(cmap + 6 + 8 * i), u32(cmap + 8 + 8 * i)
        if (platform, encoding) not in ((0, 3), (0, 4), (3, 1), (3, 10)):
            continue
        at = cmap + offset
        if u16(at) == 4:
            segments = u16(at + 6) // 2
            ends, starts = at + 14, at + 16 + 2 * segments
            deltas, ranges = starts + 2 * segments, starts + 4 * segments
            for k in range(segments):
                end, start = u16(ends + 2 * k), u16(starts + 2 * k)
                delta, range_offset = u16(deltas + 2 * k), u16(ranges + 2 * k)
                for c in range(start, min(end, 0xFFFE) + 1):
                    if range_offset == 0:
                        glyph = (c + delta) & 0xFFFF
                    else:
                        glyph = u16(ranges + 2 * k + range_offset + 2 * (c - start))
                        glyph = (glyph + delta) & 0xFFFF if glyph else 0
                    if glyph:
                        found[chr(c)] = glyph
        elif u16(at) == 12:
            for k in range(u32(at + 12)):
                start, end, glyph = u32(at + 16 + 12 * k), u32(at + 20 + 12 * k), u32(at + 24 + 12 * k)
                found.update({chr(c): glyph + c - start for c in range(start, end + 1) if glyph + c - start})
    return found


def characters(font):
    """Every character `font` (a TrueType file) has a glyph for."""
    return set(glyphs(font))


def advances(font):
    """Each character's advance width in `font`, as a fraction of its size, from hhea and hmtx."""
    data = font.read_bytes()
    u16 = lambda at: int.from_bytes(data[at:at + 2], "big")
    u32 = lambda at: int.from_bytes(data[at:at + 4], "big")
    tables = {data[12 + 16 * i:16 + 16 * i].decode("latin-1"): u32(20 + 16 * i) for i in range(u16(4))}
    per_em, metrics = u16(tables["head"] + 18), u16(tables["hhea"] + 34)
    advance = lambda glyph: u16(tables["hmtx"] + 4 * min(glyph, metrics - 1))
    return {c: advance(g) / per_em for c, g in glyphs(font).items()}


def check_fonts(texts):
    """Exits if a font used for these texts lacks a character in them. `texts` is (font file, text)."""
    missing = {}
    cache = {}
    for font, text in texts:
        have = cache.setdefault(font, characters(FONTS / font))
        for c in set(text) - have - {"\n"}:
            missing.setdefault(font, set()).add(c)
    if missing:
        sys.exit("Characters the caption fonts don't have:\n" + "\n".join(
            f"  {font}: " + " ".join(f"{c} (U+{ord(c):04X})" for c in sorted(chars)) for font, chars in missing.items()))


_display_advances = None


def display_advances():
    """The advance widths of the display font's regular face, read once."""
    global _display_advances
    if _display_advances is None:
        _display_advances = advances(FONTS / "literata.ttf")
    return _display_advances


def wrap(text, size, width):
    """Splits a caption into the fewest lines that fit `width`, as even in length as can be, so
    no word is left alone on the last line. A literal \n forces a break."""
    em = display_advances()
    fits = lambda line: sum(em.get(c, 0.5) for c in line) * size <= width * WRAP_SLACK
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
    # Quoted, so a family name with a space or a number in it parses.
    return (f'<text font-family="&quot;{family}&quot;" font-size="{size:.1f}" font-weight="{weight}" '
            f'fill="{fill}" text-anchor="{anchor}">{spans}</text>')


# Each device's body, as fractions of its screen's width: the bezel, and the screen's corner radius.
# An iPhone's corners are deep; an iPad's are shallow, and its bezel a touch wider.
BODIES = {"ipad": (0.026, 0.034)}
PHONE_BODY = (0.022, 0.135)


def phone(image, x, y, width, height, night=False, uid="p", device="iphone"):
    """A screenshot in a simple device body: a dark bezel round a screen with the device's corners."""
    bezel_ratio, radius_ratio = BODIES.get(device, PHONE_BODY)
    bezel = width * bezel_ratio
    radius = width * radius_ratio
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


def mac_window(image, x, y, width, height, night=False, uid="m"):
    """A screenshot in a plain Mac window: a title bar with its three lights over the content."""
    bar = width * 0.028
    radius = width * 0.012
    frame = "#2a3027" if night else "#e9e4d8"
    lights = "".join(
        f'<circle cx="{x + bar * (0.75 + 0.62 * i):.1f}" cy="{y + bar / 2:.1f}" r="{bar * 0.2:.1f}" fill="{c}"/>'
        for i, c in enumerate(["#ec6a5e", "#f4bf4f", "#61c554"]))
    return f"""
  <defs>
    <clipPath id="window-{uid}"><rect x="{x:.1f}" y="{y:.1f}" width="{width:.1f}" height="{height + bar:.1f}" rx="{radius:.1f}"/></clipPath>
    <filter id="shadow-{uid}" x="-10%" y="-10%" width="120%" height="130%">
      <feDropShadow dx="0" dy="{width * 0.01:.1f}" stdDeviation="{width * 0.018:.1f}" flood-color="#000" flood-opacity="{0.5 if night else 0.22}"/>
    </filter>
  </defs>
  <rect x="{x:.1f}" y="{y:.1f}" width="{width:.1f}" height="{height + bar:.1f}" rx="{radius:.1f}" fill="{frame}" filter="url(#shadow-{uid})"/>
  <g clip-path="url(#window-{uid})">
    <image href="{image}" x="{x:.1f}" y="{y + bar:.1f}" width="{width:.1f}" height="{height:.1f}" preserveAspectRatio="xMidYMid slice"/>
  </g>
  {lights}"""


def png_size(path):
    with open(path, "rb") as f:
        head = f.read(24)
    return int.from_bytes(head[16:20], "big"), int.from_bytes(head[20:24], "big")


def render(svg, width, height, dest):
    """Renders `svg` at width×height into `dest`, with no alpha channel."""
    dest.parent.mkdir(parents=True, exist_ok=True)
    source = OUT / "svg" / dest.relative_to(OUT).with_suffix(".svg")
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


# The Mac's images: App Store Connect takes 16:10, and this is its largest size.
MAC_SIZE = (2880, 1800)


def mac_screenshot(scene, caption, raw, dest):
    """The window under its caption, on a 16:10 canvas."""
    width, height = MAC_SIZE
    background, ink = BACKDROPS[scene.get("backdrop", "paper")]
    night = scene.get("backdrop") == "night"
    raw_w, raw_h = png_size(raw)
    top = height * 0.17
    size = height * 0.045
    lines = wrap(caption, size, width * 0.8)
    block = size * 1.18 * (len(lines) - 1)
    first = (top - block) / 2 + size * 0.36
    # The window fills the room below the caption, keeping its proportions, and stops short of the foot.
    room_h = height - top - height * 0.06
    h = min(room_h / (1 + 0.028 * raw_w / raw_h), width * 0.86 * raw_h / raw_w)
    w = h * raw_w / raw_h
    svg = (f'<rect width="100%" height="100%" fill="{background}"/>'
           + text_block(lines, width / 2, first, size, ink)
           + mac_window(raw, (width - w) / 2, top, w, h, night=night))
    render(svg, width, height, dest)


# iPadOS draws a window-resize grip in the screen's bottom-right corner, and the simulator gives no
# way to turn windowed apps off (neither SpringBoard's defaults nor UIRequiresFullScreen do it). That
# corner is plain background in every scene, so the grip is covered with the background just left of it:
# a square this many pixels wide, copied from one square over.
IPAD_GRIP = 110


def without_grip(raw, dest):
    """A copy of an iPad capture with the window-resize grip covered; the capture itself if ImageMagick is missing."""
    if not shutil.which("magick"):
        print(f"! magick is missing, so {raw.relative_to(ROOT)} keeps iPadOS's resize grip", file=sys.stderr)
        return raw
    width, height = png_size(raw)
    g = IPAD_GRIP
    dest.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["magick", str(raw), "(", "+clone", "-crop", f"{g}x{g}+{width - 2 * g}+{height - g}", "+repage", ")",
                    "-geometry", f"+{width - g}+{height - g}", "-composite", str(dest)], check=True)
    return dest


def caption_for(scene, device, lang):
    """The scene's caption for `device`, where it has one of its own, or its usual one."""
    return scene.get("deviceCaptions", {}).get(device, {}).get(lang) or scene["caption"][lang]


def screenshot(scene, caption, raw, dest, device="iphone"):
    """The capture under its caption, on a canvas of the capture's own size."""
    width, height = png_size(raw)
    background, ink = BACKDROPS[scene.get("backdrop", "paper")]
    night = scene.get("backdrop") == "night"
    top = height * 0.185
    if device == "ipad":
        # The iPad sits whole below the caption, short of the foot: its shallow corners would leave
        # the bottom of the screen (the summary's Done button) cut off at the edge if it ran off.
        scale = (height * 0.955 - top) / height
    else:
        # The phone takes the lower 82% and runs off the bottom edge, keeping its proportions.
        scale = 0.84
    w, h = width * scale, height * scale
    size = height * 0.034
    lines = wrap(caption, size, width * 0.84)
    block = size * 1.18 * (len(lines) - 1)
    first = (top - block) / 2 + size * 0.36
    svg = (f'<rect width="100%" height="100%" fill="{background}"/>'
           + text_block(lines, width / 2, first, size, ink)
           + phone(raw, (width - w) / 2, top, w, h, night=night, device=device))
    render(svg, width, height, dest)


def header(heroes, name, subtitle, dest):
    """21:9: the name and subtitle on the left, the hero screens in a row on the right."""
    width, height = 3840, 1646
    margin = 240
    ph = 1400
    shots = [(raw, png_size(raw)) for raw in heroes]
    pw = [ph * w / h for _, (w, h) in shots]
    gap = 90
    x = width - margin - sum(pw) - gap * (len(pw) - 1)
    svg = f'<rect width="100%" height="100%" fill="{PAPER}"/>'
    room = x - margin - 120
    sub_lines = wrap(subtitle, 92, room)
    # The name at 230 px, or smaller if a wider name or face would run into the first screen.
    name_size = min(230, room / sum(display_advances().get(c, 0.5) for c in name))
    svg += text_block([name], margin, 700, name_size, INK, anchor="start")
    svg += text_block(sub_lines, margin, 860, 92, MUTED, anchor="start")
    svg += f'<rect x="{margin}" y="{860 + 92 * 1.18 * (len(sub_lines) - 1) + 90}" width="160" height="8" rx="4" fill="{GOLD}"/>'
    for i, ((raw, _), w) in enumerate(zip(shots, pw)):
        svg += phone(raw, x, (height - ph) / 2, w, ph, uid=f"h{i}")
        x += w + gap
    render(svg, width, height, dest)


def search(heroes, subtitle, dest):
    """3:2: the subtitle over the hero screens, which run off the bottom edge."""
    width, height = 3840, 2560
    ph = 2150
    shots = [(raw, png_size(raw)) for raw in heroes]
    pw = [ph * w / h for _, (w, h) in shots]
    gap = 150
    x = (width - sum(pw) - gap * (len(pw) - 1)) / 2
    svg = f'<rect width="100%" height="100%" fill="{PAPER}"/>'
    svg += text_block(wrap(subtitle, 150, width - 480), width / 2, 330, 150, INK)
    for i, ((raw, _), w) in enumerate(zip(shots, pw)):
        svg += phone(raw, x, 520, w, ph, uid=f"s{i}")
        x += w + gap
    render(svg, width, height, dest)


def compose(lang, scenes):
    """Every image for one language, from build/app-store/raw/<lang>; the paths made."""
    raw_dir, out = RAW / lang, OUT / lang
    fields = listing.read(lang)
    name, subtitle = fields["Name"][0], fields["Subtitle"][0]
    made = []
    for device in sorted(p for p in raw_dir.iterdir() if p.is_dir()):
        target = out / device.name
        if target.exists():
            shutil.rmtree(target)
        for n, scene in enumerate(scenes, 1):
            raw = device / f"{scene['id']}.png"
            if raw.exists():
                dest = target / f"{n:02d}-{scene['id']}.png"
                caption = caption_for(scene, device.name, lang)
                if device.name == "ipad":
                    raw = without_grip(raw, OUT / "clean" / lang / "ipad" / raw.name)
                if device.name == "mac":
                    mac_screenshot(scene, caption, raw, dest)
                else:
                    screenshot(scene, caption, raw, dest, device=device.name)
                made.append(dest)
    # The header and search images use the iPhone's captures, the closest to what most people hold.
    heroes = [raw_dir / "iphone" / f"{s['id']}.png" for s in scenes if s.get("hero")]
    if heroes and all(p.exists() for p in heroes):
        header(heroes, name, subtitle, out / "header.png")
        search(heroes, subtitle, out / "search.png")
        made += [out / "header.png", out / "search.png"]
    return made


def main():
    if not shutil.which("resvg"):
        sys.exit("resvg is needed: brew install resvg")
    scenes = json.loads(SCENES.read_text())["scenes"]
    captured = sorted(p.name for p in RAW.iterdir() if p.is_dir()) if RAW.exists() else []
    langs = sys.argv[1:] or [lang for lang in captured if lang in listing.languages()]
    for lang in langs:
        if lang not in listing.languages():
            sys.exit(f"No language '{lang}': " + ", ".join(listing.languages()))
    # Every language's text is checked in every caption font, captured or not, so neither a caption
    # edit nor a change of font can hide a missing accent.
    texts = []
    for lang in listing.languages():
        fields = listing.read(lang)
        texts += [fields["Name"][0], fields["Subtitle"][0]]
        for scene in scenes:
            if lang not in scene["caption"]:
                sys.exit(f"Scene '{scene['id']}' has no '{lang}' caption in {SCENES.relative_to(ROOT)}")
            texts.append(scene["caption"][lang])
            texts += [captions[lang] for captions in scene.get("deviceCaptions", {}).values() if lang in captions]
    check_fonts([(font.name, text) for font in sorted(FONTS.glob("*.ttf")) for text in texts])
    made = []
    for lang in langs:
        if (RAW / lang).is_dir():
            made += compose(lang, scenes)
    if not made:
        sys.exit("No captures in build/app-store/raw/<lang>: run scripts/app-store-capture.sh first.")
    for path in made:
        w, h = png_size(path)
        print(f"✓ {path.relative_to(ROOT)}  {w}×{h}")


if __name__ == "__main__":
    main()
