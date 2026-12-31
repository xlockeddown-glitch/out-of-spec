#!/usr/bin/env python3
"""Raise the co-op version once, when slices join a batch.

Slices don't change the version themselves, so they don't collide on it. This sets
CoopSession.PROTOCOL and the number the tests expect to one more than main's.
Running it again gives the same number until main moves. The checkout must contain the
latest main: two batches started from the same main would otherwise both take the same
number and merge without a conflict. If main moves before the merge, merge main in and
run this again.

Usage, from anywhere in the checkout, after `git fetch origin`:
    python tools/raise_protocol.py
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAIN = "origin/main"
FILES = {
    "scripts/autoload/CoopSession.gd": re.compile(rb"^(const PROTOCOL: int = )(\d+)(?=[ \t]*(?:#[^\n]*)?\r?$)", re.M),
    "tests/helpers/protocol_pin.gd": re.compile(rb"^(const EXPECTED: int = )(\d+)(?=[ \t]*(?:#[^\n]*)?\r?$)", re.M),
}


def number(text: bytes, path: str) -> int:
    found = FILES[path].findall(text)
    if len(found) != 1:
        sys.exit(f"Expected one co-op version in {path}, found {len(found)}.")
    return int(found[0][1])


def main() -> None:
    if subprocess.run(["git", "merge-base", "--is-ancestor", MAIN, "HEAD"], cwd=ROOT).returncode != 0:
        sys.exit(f"This branch does not contain the latest {MAIN}. Merge it in first.")
    on_main = set()
    for path in FILES:
        shown = subprocess.run(["git", "show", f"{MAIN}:{path}"], cwd=ROOT, capture_output=True)
        if shown.returncode != 0:
            sys.exit(f"Could not read {path} on {MAIN}. Run git fetch origin first.")
        on_main.add(number(shown.stdout, path))
    if len(on_main) != 1:
        sys.exit(f"The two files disagree on {MAIN}: {sorted(on_main)}.")
    new = on_main.pop() + 1
    # Read and check both files before writing either.
    texts = {path: (ROOT / path).read_bytes() for path in FILES}
    here = {number(text, path) for path, text in texts.items()}
    if len(here) != 1:
        sys.exit(f"The two files disagree in this checkout: {sorted(here)}.")
    if not here <= {new - 1, new}:
        sys.exit(f"This checkout has {here.pop()}, but {MAIN} has {new - 1}. Undo the slice's own change first.")
    for path, text in texts.items():
        (ROOT / path).write_bytes(FILES[path].sub(rb"\g<1>%d" % new, text))
    print(f"Co-op version {new} ({MAIN} has {new - 1}).")


if __name__ == "__main__":
    main()
