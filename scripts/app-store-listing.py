#!/usr/bin/env python3
"""Checks the App Store listings in Design/AppStore/listing/<lang>.md against App Store Connect's
limits, and reads their fields for scripts/app-store-compose.py.

  scripts/app-store-listing.py          every language
  scripts/app-store-listing.py fr       one language

Each field is a `## <Field> (<limit>)` heading followed by a fenced block holding the text to
paste. Besides the limits, it checks that the keywords have no space next to a comma and fit in
100 bytes as well as 100 characters (accented letters may count twice), and French typography (a
narrow no-break space, not a plain one, before `: ; ? !`). A keyword used twice, or already in the
name or subtitle (which the App Store indexes anyway), is a warning: it wastes characters.
Standard library only.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LISTINGS = ROOT / "Design/AppStore/listing"
FIELDS = ["Name", "Subtitle", "Keywords", "Promotional text", "Description", "What's new"]
SECTION = re.compile(r"^## (.+?) \((\d+)\)\n(?:(?!^## ).)*?^```\n(.*?)\n```", re.M | re.S)


def read(lang):
    """{field: (text, limit)} for one language."""
    path = LISTINGS / f"{lang}.md"
    if not path.exists():
        sys.exit(f"No listing for '{lang}': {path.relative_to(ROOT)}")
    return {m[1]: (m[3], int(m[2])) for m in SECTION.finditer(path.read_text())}


def languages():
    return sorted(p.stem for p in LISTINGS.glob("*.md"))


def words(text):
    return re.findall(r"\w+", text.lower())


def check(lang):
    fields = read(lang)
    problems = [f"no '{name}' section" for name in FIELDS if name not in fields]
    # Worth a look, but the developer's call: a repeated keyword wastes characters.
    warnings = []
    for name, (text, limit) in fields.items():
        if len(text) > limit:
            problems.append(f"{name}: {len(text)} characters, over {limit}")
        if not text.strip():
            problems.append(f"{name}: empty")
    if "Keywords" in fields:
        keywords = fields["Keywords"][0]
        if len(keywords.encode()) > 100:
            problems.append(f"Keywords: {len(keywords.encode())} bytes, over 100")
        if re.search(r",\s|\s,", keywords) or "\n" in keywords:
            problems.append("Keywords: a space or line break next to a comma")
        seen = set()
        indexed = set(words(fields.get("Name", ("", 0))[0] + " " + fields.get("Subtitle", ("", 0))[0]))
        for word in words(keywords):
            if word in seen:
                warnings.append(f"Keywords: '{word}' twice")
            if word in indexed:
                warnings.append(f"Keywords: '{word}' is already in the name or subtitle")
            seen.add(word)
    if lang == "fr":
        for name, (text, _) in fields.items():
            for m in re.finditer(r"[:;?!]", text):
                if text[m.start() - 1:m.start()] != "\u202f":
                    near = text[max(0, m.start() - 15):m.end()]
                    problems.append(f"{name}: no narrow no-break space before “{m[0]}” in “{near}”")
    return fields, problems, warnings


def main():
    langs = sys.argv[1:] or languages()
    failed = False
    for lang in langs:
        fields, problems, warnings = check(lang)
        if problems:
            failed = True
            print(f"✗ {lang}")
            for problem in problems:
                print(f"    {problem}")
        else:
            sizes = ", ".join(f"{name.lower()} {len(text)}/{limit}" for name, (text, limit) in fields.items())
            print(f"✓ {lang}: {sizes}")
        for warning in warnings:
            print(f"    warning: {warning}")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
