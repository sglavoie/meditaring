# Spoken focus names

The body scan, loving-kindness and open awareness name each focus aloud, and natural breath and
open awareness can say "let it be" midway. Each is a short recording, one per line of
`lines.txt` (file name, then the words to say).

## Sets

Recordings come in **sets**: a full reading of the lines, by one voice in one sitting, in its own
folder under `raw/` (`raw/1/`, `raw/2/`, `raw/soft/`…; any name without `--`). Each sit reads from
one set, so its voice stays consistent, and the next sit of that practice picks a different set,
so "feet" doesn't sound the same every time. A set can be partial: a line it lacks is borrowed
from another set, and a line no set has falls back to the system's synthesized voice.

## Recording

1. Somewhere quiet and soft, phone or mic 20–30 cm away and slightly off to the side.
2. Say each line slowly and warmly, as if to someone with their eyes closed. Leave at least half
   a second of silence after it: the trim measures the room's hiss there.
3. Save each one in its set's folder, named after its line, with any audio extension:
   `raw/2/lower-legs.wav`, `raw/2/someone-you-love.wav`… WAV is best (lossless).
4. Run `just voice`. For every set it reduces hiss lightly, trims the silence, levels each clip to
   the same quiet loudness and writes `Meditaring/Voice/<set>--<line>.m4a`, which the app bundles.
   It lists the lines each set is missing.

Don't normalize, compress or tightly trim in your editor; `just voice` does that evenly. Gentle
noise reduction beforehand is fine. If you add or rename a focus in `SessionMode`, add its line to
`lines.txt`: the file name is the spoken words, lower-cased, with spaces as dashes.
