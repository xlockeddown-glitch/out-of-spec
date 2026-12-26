#!/usr/bin/env python3
"""Checks screens and player-facing text against docs/ui_kit.md and docs/voices.md.

Screens (scripts/ui/*.gd): no raw colors and no PlanBoardUI/SkillsUI style helpers outside the files that own
a look. Text (data/*.json, keys starting with "_" and "id" are skipped): length limits, no em-dashes, no filler
words, no contractions in Dr. Lin's lines, no "lines" or
"friend_lines" said twice. String literals in scripts/**/*.gd: no em-dashes.

What was there before the rules is listed in tools/copy_ui_baseline.json. Going beyond it fails, and so does a
list that is longer than what is left, because the gap would let new problems in. Screens are counted per file,
so moving or editing an old line is fine and adding one is not. Text is listed by its own words, so moving an
entry is fine and a reworded line has to fit.

Run from the repo root:  python tools/check_copy_and_ui.py
After a cleanup:         python tools/check_copy_and_ui.py --lower-baseline   (never lets a new problem in)
After a merge:           python tools/check_copy_and_ui.py --write-baseline   (allows all there is; read its list)
"""
from __future__ import annotations

import hashlib
import json
import re
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASELINE = "tools/copy_ui_baseline.json"

# These files own a look, so their colors live there.
COLOR_OWNERS = {"scope_theme.gd", "paper_panel.gd", "notebook_paper.gd", "notebook_sticker.gd", "notebook_ui.gd"}
HELPER_OWNERS = {"plan_board_ui.gd", "skills_ui.gd"}

# WHITE and TRANSPARENT are how a tint is taken off, so they are not a look.
RAW_COLOR = re.compile(r"""\bColor\(\s*["'\d.]|\bColor8\(|\bColor\.(?:html|hex|hex64|from_\w+)\("""
                       r"""|\bColor\.(?!WHITE\b|TRANSPARENT\b)[A-Z][A-Z_]+\b""")
OLD_HELPER = re.compile(r"\b(?:PlanBoardUI|SkillsUI)\.\w+")
# Strings and comments, in the order they start, so a "#" in a string is no comment and a quote in a comment no string.
GD_TOKEN = re.compile(r"""\"{3}[\s\S]*?\"{3}|'{3}[\s\S]*?'{3}|"(?:[^"\\\n]|\\[\s\S])*"|'(?:[^'\\\n]|\\[\s\S])*'|#[^\n]*""")
# Words for the log, which no player sees.
LOG_CALL = re.compile(r"\b(?:print\w*|push_warning|push_error|assert)\(")
EM_DASH = "\u2014"
FILLER = re.compile(
    r"(?i)\b(?:furthermore|additionally|moreover|utiliz(?:e|es|ed|ing)|delv(?:e|es|ed|ing)|tapestry|synergy|holistic)\b"
)
CONTRACTION = re.compile(
    r"(?i)\b\w+(?:n['\u2019]t|['\u2019](?:re|ve|ll|d|m))\b"
    r"|\b(?:it|that|there|here|he|she|let|what|who|where|how)['\u2019]s\b"
)

STEP_MAX = 90
CHOICE_MAX = 36
PLAIN_MAX = 140
BEAT_MAX = 160
BEAT_KEYS = {"lines", "friend_lines", "memory_lines", "opening", "closing", "offer_line", "line", "say", "says", "said",
             "speech", "reply", "replies", "thanks", "shrug", "wrong", "dishes", "leaving_line",
             "phone", "errand_lines"}
SAID_KEYS = {"lines", "friend_lines"}
# Shorter lines ("Hello.") may be said by more than one person. A text without a space is an id.
SAID_TWICE_MIN = 24
# Enough of a long line to know it by. A short hash of the whole line follows.
KEY_CHARS = 60

# What was found: key -> the places it was found, in order.
Found = dict[str, list[str]]


def check_scripts(root: Path) -> Found:
    found: Found = defaultdict(list)
    for path in sorted((root / "scripts").rglob("*.gd")):
        name = path.relative_to(root).as_posix()
        is_screen = path.parent == root / "scripts" / "ui"
        source = path.read_text(encoding="utf-8")
        for token in GD_TOKEN.finditer(source):
            text = token.group()
            # A dash on its own means "no value".
            if text.startswith("#") or EM_DASH not in text or text.strip("\"'") == EM_DASH:
                continue
            before = source[source.rfind("\n", 0, token.start()) + 1:token.start()]
            if not LOG_CALL.search(before):
                found[f"{name} | em-dash in a text"].append(f"{name}:{source.count(chr(10), 0, token.start()) + 1}")
        if not is_screen:
            continue
        code = GD_TOKEN.sub(lambda token: "" if token.group().startswith("#") else token.group(), source)
        for number, line in enumerate(code.splitlines(), 1):
            place = f"{name}:{number}"
            if path.name not in COLOR_OWNERS:
                found[f"{name} | raw color"] += [place] * len(RAW_COLOR.findall(line))
            if path.name not in HELPER_OWNERS:
                found[f"{name} | PlanBoardUI/SkillsUI helper"] += [place] * len(OLD_HELPER.findall(line))
    return {key: places for key, places in found.items() if places}


def keys_above(path: str) -> list[str]:
    """Every key on the way to a text, its own included: speech is often kept by mood or by what happened."""
    return re.findall(r"[^/\[\]]+", path)


def is_speech(name: str, path: str) -> bool:
    return any(key in BEAT_KEYS or key.startswith("reply_") for key in keys_above(path)) \
        or (name == "dialogue_dispatches.json" and path.startswith(("/npcs/", "/morning_dispatches[")))


def is_lins(name: str, path: str, leaf: str, text: str) -> bool:
    if text.startswith(("LIN: ", "DR. LIN: ")) or (name == "character_lin.json" and is_speech(name, path)):
        return True
    return leaf not in {"name", "label", "title"} and not {"lin", "lin_again"}.isdisjoint(keys_above(path))


def text_problems(name: str, path: str, leaf: str, text: str) -> list[str]:
    problems = []
    size = len(text)
    if EM_DASH in text and text != EM_DASH:
        problems.append("em-dash")
    if FILLER.search(text):
        problems.append("filler word")
    if is_lins(name, path, leaf, text) and CONTRACTION.search(text):
        problems.append("contraction in Dr. Lin's line")
    if re.search(r"/steps\[\d+\]/text$", path) and size > STEP_MAX:
        problems.append(f"quest step over {STEP_MAX} characters")
    if re.search(r"/choices\[\d+\]/text$", path) and size > CHOICE_MAX:
        problems.append(f"choice over {CHOICE_MAX} characters")
    if name == "lab_handbook.json" and leaf == "plain" and size > PLAIN_MAX:
        problems.append(f"plain meaning over {PLAIN_MAX} characters")
    if is_speech(name, path) and size > BEAT_MAX:
        problems.append(f"beat over {BEAT_MAX} characters")
    return problems


def text_key(text: str) -> str:
    if len(text) <= KEY_CHARS:
        return text
    return f"{text[:KEY_CHARS]}... #{hashlib.sha256(text.encode()).hexdigest()[:8]}"


def check_data(root: Path) -> Found:
    found: Found = defaultdict(list)
    said: dict[str, str] = {}

    def walk(node: object, name: str, path: str, leaf: str) -> None:
        if isinstance(node, dict):
            for key, value in node.items():
                if not key.startswith("_") and key != "id":
                    walk(value, name, f"{path}/{key}", key)
        elif isinstance(node, list):
            for index, item in enumerate(node):
                walk(item, name, f"{path}[{index}]", leaf)
        elif isinstance(node, str):
            text = node.replace("[PLACEHOLDER] ", "").strip()
            place = f"data/{name}:{path}"
            problems = text_problems(name, path, leaf, text)
            if not SAID_KEYS.isdisjoint(keys_above(path)) and len(text) >= SAID_TWICE_MIN and " " in text:
                if text in said:
                    problems.append("line said twice")
                    place += f" (also {said[text]})"
                else:
                    said[text] = place
            for problem in problems:
                found[f"data/{name} | {problem} | {text_key(text)}"].append(place)

    for path in sorted((root / "data").glob("*.json")):
        walk(json.loads(path.read_text(encoding="utf-8")), path.name, "", "")
    return dict(found)


def compare(found: Found, allowed: dict[str, int]) -> tuple[list[str], int]:
    """The lines to print for what goes beyond the baseline, and how many problems that is."""
    lines, count = [], 0
    for key, places in found.items():
        over = len(places) - allowed.get(key, 0)
        if over <= 0:
            continue
        count += over
        where = ", ".join(dict.fromkeys(places))
        was = f" (now {len(places)}, was {allowed[key]})" if key in allowed else ""
        lines.append(f"{key}{was}: {where}")
    return lines, count


def write_baseline(path: Path, counts: dict[str, int]) -> None:
    with path.open("w", encoding="utf-8", newline="\n") as file:
        file.write(json.dumps(counts, indent=1, ensure_ascii=False) + "\n")
    print(f"Wrote {sum(counts.values())} known problem(s) to {BASELINE}.")


def main(root: Path = ROOT, args: list[str] | None = None) -> int:
    args = sys.argv[1:] if args is None else args
    found = {**check_scripts(root), **check_data(root)}
    counts = {key: len(places) for key, places in sorted(found.items())}
    path = root / BASELINE
    allowed = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
    lines, count = compare(found, allowed)
    if "--write-baseline" in args:
        for line in lines:
            print(f"newly allowed: {line}")
        write_baseline(path, counts)
        return 0
    if "--lower-baseline" in args:
        allowed = {key: min(was, counts[key]) for key, was in allowed.items() if key in counts}
        write_baseline(path, allowed)
    for line in lines:
        print(line)
    fixed = sum(max(0, was - counts.get(key, 0)) for key, was in allowed.items())
    if fixed:
        count += 1
        print(f"{BASELINE} | {fixed} known problem(s) are gone. Thank you! Now run this with --lower-baseline.")
    print(f"Copy and UI check: {count} problem(s).")
    return 1 if count else 0


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main())
