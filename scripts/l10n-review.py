#!/usr/bin/env python3
"""Writes one language's translations as a spreadsheet for a native-speaker review:

  build/l10n-review/<language>.csv    catalog, where it shows, English, translation, state, note

One row per string, and one per plural form ("one", "other"…) or Siri phrase. The "Note" column
is left empty for the reviewer; send the file back with notes there, and a later session applies
them to the String Catalogs. The CSV is UTF-8 with a byte-order mark so Numbers and Excel open the
accents and the narrow no-break spaces (U+202F, before : ; ? and inside « ») correctly.

  scripts/l10n-review.py fr

Strings marked "Don't translate" and stale ones are left out. Standard library only.
"""
import csv
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CATALOG_DIRS = ["Meditaring", "Widgets", "Shared"]


def units(localization: dict) -> dict[str, tuple[str, str]]:
    """Form name ("" for a plain string) to (value, state)."""
    if not localization:
        return {}
    if "stringUnit" in localization:
        unit = localization["stringUnit"]
        return {"": (unit.get("value", ""), unit.get("state", ""))}
    if "stringSet" in localization:
        found = localization["stringSet"]
        return {f"phrase {i + 1}": (v, found.get("state", "")) for i, v in enumerate(found.get("values", []))}
    found = {}
    for kind, forms in localization.get("variations", {}).items():
        for form, node in forms.items():
            for name, pair in units(node).items():
                found[f"{kind} {form}" + (f" {name}" if name else "")] = pair
    return found


def main() -> int:
    if len(sys.argv) != 2:
        sys.exit("Usage: scripts/l10n-review.py <language>, e.g. fr")
    language = sys.argv[1]
    out = ROOT / "build" / "l10n-review" / f"{language}.csv"
    out.parent.mkdir(parents=True, exist_ok=True)
    rows = 0
    with out.open("w", newline="", encoding="utf-8-sig") as f:
        writer = csv.writer(f)
        writer.writerow(["Catalog", "Where it shows", "Form", "English", language, "State", "Note"])
        for catalog in sorted(p for d in CATALOG_DIRS for p in (ROOT / d).rglob("*.xcstrings")):
            strings = json.loads(catalog.read_text())["strings"]
            for key, entry in sorted(strings.items(), key=lambda kv: kv[0].casefold()):
                if entry.get("shouldTranslate") is False or entry.get("extractionState") == "stale":
                    continue
                localizations = entry.get("localizations", {})
                english = units(localizations.get("en")) or {"": (key, "")}
                translated = units(localizations.get(language))
                for form in sorted(english.keys() | translated.keys()):
                    writer.writerow([
                        catalog.relative_to(ROOT).as_posix(),
                        entry.get("comment", ""),
                        form,
                        english.get(form, english.get("plural other", ("", "")))[0],
                        translated.get(form, ("", "missing"))[0],
                        translated.get(form, ("", "missing"))[1],
                        "",
                    ])
                    rows += 1
    print(f"✓ {rows} rows in {out.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
