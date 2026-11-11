#!/usr/bin/env python3
"""Lists, per language, the strings of every String Catalog (.xcstrings) still to translate:

  missing        no translation at all
  new            a translation not yet looked at (or one Xcode added as a copy of the English)
  needs_review   a translation whose English changed since, or that was flagged for a reread

Exits 1 if any language has one, so a release can't ship half translated.

  scripts/l10n-check.py          every language in project.yml's knownRegions but English
  scripts/l10n-check.py fr       French only

Skipped: strings marked "Don't translate" (shouldTranslate false), stale ones (gone from the code),
and keys with nothing to translate once their values (%@, %lld, ${name}) are taken out, such as
"%@ · %@" (mark those "Don't translate"). Quotation marks count as something to translate: "“%@”"
becomes "« %@ »" in French. Plural and device variations count as one string, at their least finished state.
Standard library only.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CATALOG_DIRS = ["Meditaring", "Widgets", "Shared"]
# Worst first: a string is as unfinished as its least finished variation.
ORDER = ["missing", "new", "needs_review", "translated"]
QUOTES = "“”‘’«»"
PLACEHOLDER = re.compile(r"%(\d+\$)?[-+ #0]*\d*(\.\d+)?(ll|l|h|hh|z|t|j|q)?[@dDuUxXoOfeEgGcCsSaAp%]|\$\{[^}]*\}")


def languages() -> list[str]:
    match = re.search(r"^\s*knownRegions:\s*\[(.*)\]", (ROOT / "project.yml").read_text(), re.M)
    if not match:
        sys.exit("No knownRegions: [..] line in project.yml.")
    return [r.strip() for r in match.group(1).split(",") if r.strip() not in ("", "en", "Base")]


def states(node) -> list[str]:
    """Every state under a localization: its stringUnit or stringSet, and those of its variations."""
    found = []
    if isinstance(node, dict):
        for kind in ("stringUnit", "stringSet"):
            if kind in node:
                found.append(node[kind].get("state", "translated"))
        for key, value in node.items():
            if key not in ("stringUnit", "stringSet"):
                found += states(value)
    return found


def status(entry: dict, language: str) -> str:
    localization = entry.get("localizations", {}).get(language)
    found = states(localization) if localization else []
    if not found:
        return "missing"
    return min(found, key=lambda s: ORDER.index(s) if s in ORDER else 0)


def to_translate(key: str, entry: dict) -> bool:
    if entry.get("shouldTranslate") is False or entry.get("extractionState") == "stale":
        return False
    return any(c.isalpha() or c in QUOTES for c in PLACEHOLDER.sub("", key))


def main() -> int:
    wanted = languages()
    if len(sys.argv) > 1:
        unknown = [a for a in sys.argv[1:] if a not in wanted]
        if unknown:
            sys.exit(f"Not in project.yml's knownRegions: {', '.join(unknown)} (have {', '.join(wanted)}).")
        wanted = sys.argv[1:]
    catalogs = sorted(p for d in CATALOG_DIRS for p in (ROOT / d).rglob("*.xcstrings"))
    if not catalogs:
        sys.exit("No String Catalogs (.xcstrings) found.")

    unfinished = 0
    for language in wanted:
        lines = []
        counts = dict.fromkeys(ORDER[:-1], 0)
        for catalog in catalogs:
            strings = json.loads(catalog.read_text())["strings"]
            todo = [(status(entry, language), key) for key, entry in strings.items() if to_translate(key, entry)]
            todo = sorted((s, k) for s, k in todo if s != "translated")
            if todo:
                lines.append(f"  {catalog.relative_to(ROOT)}")
                lines += [f"    {s:<13}{json.dumps(k, ensure_ascii=False)}" for s, k in todo]
            for s, _ in todo:
                counts[s] += 1
        total = sum(counts.values())
        unfinished += total
        if total:
            summary = ", ".join(f"{n} {s}" for s, n in counts.items() if n)
            print(f"✗ {language}: {total} to translate ({summary})")
            print("\n".join(lines))
        else:
            print(f"✓ {language}: every string translated and reviewed")
    return 1 if unfinished else 0


if __name__ == "__main__":
    sys.exit(main())
