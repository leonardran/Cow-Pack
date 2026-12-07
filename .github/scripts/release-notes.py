#!/usr/bin/env python3
"""Keeps the release pages in step with the code.

    .github/scripts/release-notes.py --version 1.0 --build 42 --notes /tmp/notes.md

Writes the notes for a GitHub release, taken from the top of BUGS.md, and adds the version to the
table in RELEASES.md if it is not there yet. Prints whether RELEASES.md changed.
"""

import argparse
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]


def newest_bug_section() -> str:
    """The most recent block of BUGS.md: the fixes that went out in the newest build."""
    text = (ROOT / "BUGS.md").read_text(encoding="utf-8")
    parts = re.split(r"\n## ", text)
    for part in parts[1:]:
        title = part.splitlines()[0].strip() if part.strip() else ""
        if title.lower().startswith("not yet in a release"):
            continue
        return "## " + part.strip()
    return ""


def add_to_release_table(version: str, build: str) -> bool:
    path = ROOT / "RELEASES.md"
    lines = path.read_text(encoding="utf-8").splitlines()
    marker = f"| {version} | {build} |"
    if any(line.startswith(marker) for line in lines):
        return False

    rows = [index for index, line in enumerate(lines) if line.startswith("| ")]
    if not rows:
        return False
    # After the header row and its dashes, which is where the newest version belongs.
    insert_at = rows[0] + 2
    lines.insert(insert_at, f"{marker} Fixed and polished; see [BUGS.md](BUGS.md). |")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return True


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--version", required=True)
    parser.add_argument("--build", required=True)
    parser.add_argument("--notes", required=True)
    parser.add_argument("--repository", default="leonardran/Cow-Pet")
    options = parser.parse_args()

    changed = add_to_release_table(options.version, options.build)

    fixes = newest_bug_section()
    notes = [
        f"Cow Pack {options.version} (build {options.build}) for macOS 14 or later, on Apple Silicon",
        "and Intel Macs.",
        "",
        "**Download:** Cow-Pack.dmg below. Open it, drag Cow Pack into Applications, then right-click",
        "the app and choose Open the first time.",
        "",
        "## What changed",
        "",
        fixes if fixes else "_See BUGS.md for the full list._",
        "",
        f"Every fix ever made is written up in [BUGS.md](https://github.com/{options.repository}"
        "/blob/main/BUGS.md), and every version in [RELEASES.md](https://github.com/"
        f"{options.repository}/blob/main/RELEASES.md).",
        "",
    ]
    pathlib.Path(options.notes).write_text("\n".join(notes), encoding="utf-8")

    print(f"RELEASES.md {'updated' if changed else 'already had this version'}")
    print(f"notes written to {options.notes}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
