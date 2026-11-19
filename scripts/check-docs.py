#!/usr/bin/env python3
"""Checks that every relative Markdown link in README.md and docs/*.md points at a file or directory
that exists. Anchors (#...) are ignored, as are http(s): and mailto: links.

Prints each broken link with its file and line, and exits 1 if there are any.

  scripts/check-docs.py

Standard library only.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# [text](target) or [text](target "title"); images too. Code spans are taken out first.
LINK = re.compile(r"!?\[[^\]]*\]\(\s*<?([^)\s>]*)>?(?:\s+\"[^\"]*\")?\s*\)")
CODE_SPAN = re.compile(r"`[^`]*`")
SKIP = re.compile(r"^(https?:|mailto:|#)", re.I)


def files() -> list[Path]:
    return [ROOT / "README.md"] + sorted((ROOT / "docs").glob("*.md"))


def broken(path: Path) -> list[tuple[int, str]]:
    found = []
    fenced = False
    for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if line.lstrip().startswith(("```", "~~~")):
            fenced = not fenced
            continue
        if fenced:
            continue
        for match in LINK.finditer(CODE_SPAN.sub("", line)):
            target = match.group(1)
            if not target or SKIP.match(target):
                continue
            target = target.split("#", 1)[0]
            if target and not (path.parent / target).exists():
                found.append((number, match.group(1)))
    return found


def main() -> int:
    problems = 0
    for path in files():
        for number, target in broken(path):
            print(f"{path.relative_to(ROOT)}:{number}: broken link: {target}")
            problems += 1
    if problems:
        print(f"{problems} broken link(s).")
        return 1
    print(f"Every relative link in {len(files())} files resolves.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
