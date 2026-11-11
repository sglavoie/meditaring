#!/usr/bin/env python3
"""Turns a built app's English strings into a double-length pseudo-language, in place:

  scripts/l10n-pseudo-strings.py path/to/Meditaring.app

Every string the catalogs hold is written twice over, its values (%@, %lld) kept once:
"Last sat %@" reads "Last sat %@ Last sat". A line on screen that isn't doubled is English the
catalogs miss. iOS's own -NSDoubleLocalizedStrings doubles plural formats too ("%#@value@"), which
garbles every count, hence this. The app and its widgets are signed again, ad hoc, for the simulator.
Standard library only, plus `codesign`.
"""
import json
import plistlib
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CATALOGS = {"": ROOT / "Meditaring/Localizable.xcstrings",
            "PlugIns/MeditaringWidgets.appex": ROOT / "Widgets/Localizable.xcstrings"}
PLACEHOLDER = re.compile(r"%(\d+\$)?[-+ #0]*\d*(\.\d+)?(ll|l|h|hh|z|t|j|q)?[@dDuUxXoOfeEgGcCsSaAp%]|%#@[^@]*@")
# Keys of a .stringsdict entry that aren't text.
FORMAT_KEYS = {"NSStringLocalizedFormatKey", "NSStringFormatSpecTypeKey", "NSStringFormatValueTypeKey"}


def doubled(text: str) -> str:
    words = " ".join(PLACEHOLDER.sub(" ", text).split())
    return f"{text} {words}" if any(c.isalpha() for c in words) else text


def double_variations(node):
    return {k: (v if k in FORMAT_KEYS else doubled(v) if isinstance(v, str) else double_variations(v))
            for k, v in node.items()}


def pseudo(bundle: Path, catalog: Path) -> None:
    lproj = bundle / "en.lproj"
    lproj.mkdir(exist_ok=True)
    strings = {}
    for key, entry in json.loads(catalog.read_text())["strings"].items():
        english = entry.get("localizations", {}).get("en", {})
        if "variations" in english:
            continue  # compiled into Localizable.stringsdict
        strings[key] = doubled(english.get("stringUnit", {}).get("value", key))
    (lproj / "Localizable.strings").write_bytes(plistlib.dumps(strings, fmt=plistlib.FMT_BINARY))
    plurals = lproj / "Localizable.stringsdict"
    if plurals.exists():
        table = plistlib.loads(plurals.read_bytes())
        plurals.write_bytes(plistlib.dumps({k: double_variations(v) for k, v in table.items()}, fmt=plistlib.FMT_BINARY))
    print(f"✓ {bundle.name}: {len(strings)} strings doubled")


def main() -> int:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    app = Path(sys.argv[1])
    for inside, catalog in CATALOGS.items():
        pseudo(app / inside if inside else app, catalog)
    for inside in [k for k in CATALOGS if k] + [""]:
        subprocess.run(["codesign", "--force", "--sign", "-", "--timestamp=none", str(app / inside if inside else app)],
                       check=True, capture_output=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
