#!/usr/bin/env python3
"""Turns the takes from scripts/app-store-preview.sh into App Store preview videos, per language:

  build/app-store/<lang>/preview-iphone.mp4   886×1920, 30 fps, H.264 and stereo AAC at 256 kbps

  scripts/app-store-preview.py          every language recorded in build/preview-takes/<lang>
  scripts/app-store-preview.py fr       one language

The cuts, their dissolves and the captions come from Design/AppStore/preview.json; a caption names
a scene in Design/AppStore/scenes.json and takes its line in each language from there, so the
video and the screenshots say the same things. The sound is the app's own: everything it played
during the take, kept by the app (`MEDITARING_DEBUG_SOUNDTRACK`), laid back on the recording's
timeline at the moments it was played, then cut and dissolved with the picture and brought to an
even loudness. Captions are drawn as SVG in the website's fonts and rendered by resvg, as the
screenshots' are. Needs ffmpeg and resvg; standard library otherwise.
"""
import html
import importlib.util
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
STORY = ROOT / "Design/AppStore/preview.json"
SCENES = ROOT / "Design/AppStore/scenes.json"
RAW = ROOT / "build/preview-takes"
OUT = ROOT / "build/app-store"
WORK = RAW / "work"

# App Store Connect's size for every iPhone with a 19.5:9 screen, portrait.
WIDTH, HEIGHT = 886, 1920
FPS = 30
RATE = 48_000
# The finished video's limits in App Store Connect.
SHORTEST, LONGEST = 15.0, 30.0
# Loudness for the whole video: calm, a little under what music services aim for, with room for the bells.
LOUDNESS, TRUE_PEAK = -20.0, -2.0
# A caption's fade, in and out.
CAPTION_FADE = 0.5

_spec = importlib.util.spec_from_file_location("compose", ROOT / "scripts/app-store-compose.py")
compose = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(compose)

# The screens' own colours, as the app draws them, so a caption's band melts into what's beneath it.
BACKDROPS = {"paper": ("#f4eee4", compose.INK), "night": ("#11140e", compose.NIGHT_INK)}


def run(args, **kwargs):
    return subprocess.run([str(a) for a in args], check=True, **kwargs)


def events(take):
    """The sounds the app kept during `take`, in the order they began."""
    path = take / "soundtrack/events.jsonl"
    if not path.exists():
        sys.exit(f"No soundtrack in {take}: was it recorded with MEDITARING_DEBUG_SOUNDTRACK?")
    return [json.loads(line) for line in path.read_text().splitlines() if line.strip()]


def resolver(timing, sounds):
    """Turns a time in preview.json into seconds into the recording: a number is seconds after the
    app was launched, "sit+12.5" seconds after the sit's sound began, and "summary+2" seconds after
    a moment the app marked (DebugSoundtrack.mark), the first time it was marked."""
    anchors = {"launch": timing["launched"]}
    for event in sounds:
        name = "sit" if event["kind"] == "stream" else event.get("name") if event["kind"] == "mark" else None
        if name:
            anchors.setdefault(name, event["start"])

    def at(value):
        if isinstance(value, (int, float)):
            wall = anchors["launch"] + value
        else:
            match = re.fullmatch(r"\s*(\w+)\s*([+-]\s*[\d.]+)?\s*", value)
            if not match or match[1] not in anchors:
                sys.exit(f"Can't place '{value}': use seconds after launch, or one of "
                         + ", ".join(f"'{a}+N'" for a in anchors if a != "launch") + ".")
            wall = anchors[match[1]] + float((match[2] or "0").replace(" ", ""))
        return wall - timing["recording"]

    return at


def soundtrack(take, timing, length, dest):
    """Everything the app played, laid on the recording's timeline: a stereo WAV `length` long."""
    sounds = [e for e in events(take) if e["kind"] != "mark"]
    inputs, chains = [], []
    for i, event in enumerate(sounds):
        file = take / "soundtrack" / event["file"]
        delay = max(0.0, event["start"] - timing["recording"])
        if event["kind"] == "stream":
            inputs += ["-f", "f32le", "-ar", str(int(event["rate"])), "-ac", str(event["channels"]), "-i", file]
            gain = 1.0
            cut = ""
        else:
            inputs += ["-i", file]
            gain = event.get("volume", 1.0)
            # A player started again cuts itself off, as it did in the app.
            later = next((e for e in sounds[i + 1:] if e.get("voice") == event.get("voice")), None)
            cut = f"atrim=0:{later['start'] - event['start']:.4f}," if later else ""
        chains.append(f"[{i}:a]aresample={RATE},{cut}pan=stereo|c0=c0|c1=c0,volume={gain:.4f},"
                      f"adelay={delay * 1000:.1f}:all=1[s{i}]")
    mix = "".join(f"[s{i}]" for i in range(len(sounds)))
    graph = ";".join(chains + [f"{mix}amix=inputs={len(sounds)}:normalize=0:duration=longest,"
                               f"apad,atrim=0:{length:.4f}[out]"])
    run(["ffmpeg", "-v", "error", "-y", *inputs, "-filter_complex", graph, "-map", "[out]",
         "-ar", RATE, "-c:a", "pcm_f32le", dest])


def duration(path):
    out = run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
              capture_output=True, text=True).stdout
    return float(out.strip())


def plan(story, at):
    """Each cut as (start, end, dissolve into it) in the recording's seconds, and the video's length."""
    cuts = []
    for k, cut in enumerate(story["cuts"]):
        start, end = at(cut["from"]), at(cut["to"])
        if end <= start:
            sys.exit(f"Cut {k + 1} ends before it starts: {cut}")
        # A join of identical frames needs no dissolve; xfade wants at least a frame.
        dissolve = 0.0 if k == 0 else max(cut.get("dissolve", story["dissolve"]), 1 / FPS)
        cuts.append((start, end, dissolve))
    length = sum(end - start for start, end, _ in cuts) - sum(d for _, _, d in cuts)
    return cuts, length


def caption_png(text, backdrop, dest):
    """A caption in a band of its screen's own colour across the top, over the status bar and the
    toolbar, fading into the screen beneath: 886 wide, transparent below the band."""
    background, ink = BACKDROPS[backdrop]
    # One line if it fits; otherwise two, set smaller so they clear the page's title. Never more.
    size = 54
    lines = compose.wrap(text, size, WIDTH - 2 * 64)
    if len(lines) > 1:
        size = 46
        lines = compose.wrap(text, size, WIDTH - 2 * 64)
    while len(lines) > 2:
        size -= 2
        lines = compose.wrap(text, size, WIDTH - 2 * 64)
    leading = 1.14
    # Between the Dynamic Island (its foot near y 110) and the toolbar's (near 240), so the band
    # covers the gear and the tree's mark but stops short of the page's title (near 280).
    first = 154 if len(lines) > 1 else 196
    solid, fade = 248, 274
    svg = f"""
  <defs>
    <linearGradient id="band" x1="0" y1="0" x2="0" y2="{fade}" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{background}"/>
      <stop offset="{solid / fade:.4f}" stop-color="{background}"/>
      <stop offset="1" stop-color="{background}" stop-opacity="0"/>
    </linearGradient>
  </defs>
  <rect x="0" y="0" width="{WIDTH}" height="{fade:.0f}" fill="url(#band)"/>
  {compose.text_block(lines, WIDTH / 2, first, size, ink, leading=leading)}"""
    dest.parent.mkdir(parents=True, exist_ok=True)
    source = dest.with_suffix(".svg")
    source.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{WIDTH}" height="{HEIGHT}" '
                      f'viewBox="0 0 {WIDTH} {HEIGHT}">{svg}\n</svg>\n')
    # Kept with its alpha: it's laid over the picture, not uploaded.
    run(["resvg", "--skip-system-fonts", "--use-fonts-dir", compose.FONTS, "-w", WIDTH, "-h", HEIGHT,
         source, dest])


def loudness(audio):
    """The measurements ffmpeg's loudnorm needs for a second, linear pass over `audio`."""
    err = run(["ffmpeg", "-hide_banner", "-nostats", "-i", audio, "-af",
               f"loudnorm=I={LOUDNESS}:TP={TRUE_PEAK}:LRA=20:print_format=json", "-f", "null", "-"],
              capture_output=True, text=True).stderr
    return json.loads(err[err.rindex("{"):err.rindex("}") + 1])


def make(lang, story, scenes):
    take = RAW / lang / "iphone"
    timing = json.loads((take / "timing.json").read_text())
    sounds = events(take)
    at = resolver(timing, sounds)
    work = WORK / lang
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)

    screen = take / "screen.mov"
    recorded = duration(screen)
    cuts, length = plan(story, at)
    if not SHORTEST <= length <= LONGEST:
        sys.exit(f"The cuts make {length:.2f} s; App Store Connect takes {SHORTEST:.0f} to {LONGEST:.0f} s.")
    if cuts[-1][1] > recorded:
        sys.exit(f"The last cut ends at {cuts[-1][1]:.2f} s, after the {recorded:.2f} s recorded: lengthen the take.")

    # The sound, on the recording's timeline, then cut as the picture is.
    take_audio = work / "take.wav"
    soundtrack(take, timing, recorded, take_audio)
    n = len(cuts)
    graph = [f"[0:a]asplit={n}" + "".join(f"[a{k}]" for k in range(n))]
    for k, (start, end, _) in enumerate(cuts):
        graph.append(f"[a{k}]atrim={start:.4f}:{end:.4f},asetpts=PTS-STARTPTS[ac{k}]")
    last = "ac0"
    for k in range(1, n):
        graph.append(f"[{last}][ac{k}]acrossfade=d={cuts[k][2]:.4f}:c1=tri:c2=tri[ax{k}]")
        last = f"ax{k}"
    graph.append(f"[{last}]afade=t=in:d=0.15,afade=t=out:st={length - 1.2:.4f}:d=1.2[aout]")
    cut_audio = work / "cut.wav"
    run(["ffmpeg", "-v", "error", "-y", "-i", take_audio, "-filter_complex", ";".join(graph),
         "-map", "[aout]", "-c:a", "pcm_f32le", cut_audio])
    measured = loudness(cut_audio)
    normalize = (f"loudnorm=I={LOUDNESS}:TP={TRUE_PEAK}:LRA=20:linear=true"
                 f":measured_I={measured['input_i']}:measured_TP={measured['input_tp']}"
                 f":measured_LRA={measured['input_lra']}:measured_thresh={measured['input_thresh']}"
                 f":offset={measured['target_offset']},aresample={RATE}")

    # The picture: the screen at 30 fps, scaled to App Store Connect's width (the 19.5:9 screen is a
    # few pixels taller than its 886×1920, so a sliver of the status bar and home indicator goes).
    scaled_height = round(WIDTH * 2622 / 1206 / 2) * 2
    graph = [f"[0:v]fps={FPS},scale={WIDTH}:{scaled_height}:flags=lanczos,"
             f"crop={WIDTH}:{HEIGHT}:0:{(scaled_height - HEIGHT) // 2},setsar=1,split={n}"
             + "".join(f"[v{k}]" for k in range(n))]
    for k, (start, end, _) in enumerate(cuts):
        graph.append(f"[v{k}]trim={start:.4f}:{end:.4f},setpts=PTS-STARTPTS[vc{k}]")
    last, offset = "vc0", cuts[0][1] - cuts[0][0]
    for k in range(1, n):
        offset -= cuts[k][2]
        graph.append(f"[{last}][vc{k}]xfade=transition=fade:duration={cuts[k][2]:.4f}:offset={offset:.4f}[vx{k}]")
        last = f"vx{k}"
        offset += cuts[k][1] - cuts[k][0]

    inputs = ["-i", screen, "-i", cut_audio]
    by_id = {scene["id"]: scene for scene in scenes}
    texts = [by_id[c["scene"]]["caption"][lang] for c in story["captions"]]
    compose.check_fonts(("literata.ttf", t) for t in texts)
    for k, (caption, text) in enumerate(zip(story["captions"], texts)):
        png = work / f"caption-{k + 1}.png"
        caption_png(text, caption.get("backdrop", "paper"), png)
        inputs += ["-loop", "1", "-framerate", FPS, "-t", f"{length:.4f}", "-i", png]
        start, end = caption["from"], caption["to"]
        graph.append(f"[{k + 2}:v]format=rgba,fade=t=in:st={start}:d={CAPTION_FADE}:alpha=1,"
                     f"fade=t=out:st={end - CAPTION_FADE}:d={CAPTION_FADE}:alpha=1[cap{k}]")
        graph.append(f"[{last}][cap{k}]overlay=0:0:format=auto[vo{k}]")
        last = f"vo{k}"
    graph.append(f"[{last}]format=yuv420p,trim=0:{length:.4f}[vout]")
    graph.append(f"[1:a]{normalize}[aout]")

    dest = OUT / lang / "preview-iphone.mp4"
    dest.parent.mkdir(parents=True, exist_ok=True)
    run(["ffmpeg", "-v", "error", "-y", *inputs, "-filter_complex", ";".join(graph),
         "-map", "[vout]", "-map", "[aout]",
         "-c:v", "libx264", "-preset", "slow", "-profile:v", "high", "-level:v", "4.0",
         "-b:v", "11M", "-maxrate", "12M", "-bufsize", "24M", "-r", FPS, "-pix_fmt", "yuv420p",
         "-c:a", "aac", "-b:a", "256k", "-ar", RATE, "-ac", "2",
         "-t", f"{length:.4f}", "-movflags", "+faststart", dest])
    return dest


def check(path):
    """The finished file against App Store Connect's specification."""
    info = json.loads(run(["ffprobe", "-v", "error", "-show_streams", "-show_format", "-of", "json", path],
                          capture_output=True, text=True).stdout)
    video = next(s for s in info["streams"] if s["codec_type"] == "video")
    audio = next(s for s in info["streams"] if s["codec_type"] == "audio")
    seconds = float(info["format"]["duration"])
    num, den = map(int, video["avg_frame_rate"].split("/"))
    problems = []
    if (video["width"], video["height"]) != (WIDTH, HEIGHT):
        problems.append(f"{video['width']}×{video['height']}, not {WIDTH}×{HEIGHT}")
    if num / den > FPS + 0.01:
        problems.append(f"{num / den:.2f} fps, over {FPS}")
    if not SHORTEST <= seconds <= LONGEST:
        problems.append(f"{seconds:.2f} s long")
    if audio["codec_name"] != "aac" or audio["channels"] != 2 or int(audio["sample_rate"]) != RATE:
        problems.append(f"audio {audio['codec_name']} {audio['channels']} ch {audio['sample_rate']} Hz")
    if Path(path).stat().st_size > 500 * 1024 * 1024:
        problems.append("over 500 MB")
    if problems:
        sys.exit(f"✗ {path.relative_to(ROOT)}: " + "; ".join(problems))
    print(f"✓ {path.relative_to(ROOT)}  {WIDTH}×{HEIGHT}, {seconds:.2f} s, "
          f"{Path(path).stat().st_size / 1e6:.1f} MB")


def main():
    for tool in ("ffmpeg", "ffprobe", "resvg"):
        if not shutil.which(tool):
            sys.exit(f"{tool} is needed: brew install {'ffmpeg' if tool.startswith('ff') else tool}")
    story = json.loads(STORY.read_text())
    scenes = json.loads(SCENES.read_text())["scenes"]
    langs = sys.argv[1:] or sorted(p.name for p in RAW.iterdir() if (p / "iphone/timing.json").exists())
    if not langs:
        sys.exit(f"No takes in {RAW.relative_to(ROOT)}: run scripts/app-store-preview.sh first.")
    for lang in langs:
        check(make(lang, story, scenes))


if __name__ == "__main__":
    main()
