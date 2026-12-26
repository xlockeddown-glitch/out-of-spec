#!/usr/bin/env python3
"""Checks screens and player-facing text against docs/ui_kit.md and docs/voices.md.

Screens (scripts/ui/*.gd): no raw colors and no PlanBoardUI/SkillsUI style helpers outside the files that own
a look. Text (data/*.json, keys starting with "_" and "id" are skipped): length limits, no em-dashes, no filler
words, no contractions in Dr. Lin's lines, no line said twice. String literals in scripts/**/*.gd: no em-dashes.

What was there before the rules is listed in tools/copy_ui_baseline.json, and only what goes beyond it fails.
Screens are counted per file, so moving or editing an old line is fine and adding one is not. Text is listed by
its own words, so moving an entry is fine and a reworded line has to fit.

Run from the repo root:  python tools/check_copy_and_ui.py
After a cleanup:         python tools/check_copy_and_ui.py --write-baseline
"""
from __future__ import annotations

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

RAW_COLOR = re.compile(r'\bColor\(\s*(?:"|[\d.])|\bColor8\(|\bColor\.(?:html|hex|hex64)\(')
OLD_HELPER = re.compile(r"\b(?:PlanBoardUI|SkillsUI)\.\w+")
GD_STRING = re.compile(r'"(?:[^"\\]|\\.)*"')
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
BEAT_KEYS = {"lines", "friend_lines", "opening", "closing", "offer_line"}
SAID_KEYS = {"lines", "friend_lines"}
# Shorter lines ("Hello.") may be said by more than one person.
SAID_TWICE_MIN = 24
# Enough of a long line to tell it from the others.
KEY_CHARS = 80

# What was found: key -> the places it was found, in order.
Found = dict[str, list[str]]


def check_scripts(root: Path) -> Found:
    found: Found = defaultdict(list)
    for path in sorted((root / "scripts").rglob("*.gd")):
        name = path.relative_to(root).as_posix()
        is_screen = path.parent == root / "scripts" / "ui"
        for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if line.lstrip().startswith("#"):
                continue
            place = f"{name}:{number}"
            # A dash on its own means "no value".
            if any(EM_DASH in text and text.strip('" ') != EM_DASH for text in GD_STRING.findall(line)):
                found[f"{name} | em-dash in a text"].append(place)
            if not is_screen:
                continue
            if path.name not in COLOR_OWNERS:
                found[f"{name} | raw color"] += [place] * len(RAW_COLOR.findall(line))
            if path.name not in HELPER_OWNERS:
                found[f"{name} | PlanBoardUI/SkillsUI helper"] += [place] * len(OLD_HELPER.findall(line))
    return {key: places for key, places in found.items() if places}


def is_lins(name: str, path: str, leaf: str) -> bool:
    return (name == "character_lin.json" and leaf in SAID_KEYS) or leaf in {"lin", "lin_again"} \
        or (name == "dialogue_dispatches.json" and path.startswith("/npcs/lin/") and leaf != "name")


def text_problems(name: str, path: str, leaf: str, text: str) -> list[str]:
    problems = []
    size = len(text)
    if EM_DASH in text:
        problems.append("em-dash")
    if FILLER.search(text):
        problems.append("filler word")
    if is_lins(name, path, leaf) and CONTRACTION.search(text):
        problems.append("contraction in Dr. Lin's line")
    if name == "quests.json" and leaf == "text" and "/steps[" in path and size > STEP_MAX:
        problems.append(f"quest step over {STEP_MAX} characters")
    if re.search(r"/choices\[\d+\]/text$", path) and size > CHOICE_MAX:
        problems.append(f"choice over {CHOICE_MAX} characters")
    if name == "lab_handbook.json" and leaf == "plain" and size > PLAIN_MAX:
        problems.append(f"plain meaning over {PLAIN_MAX} characters")
    said_in_dispatches = name == "dialogue_dispatches.json" and path.startswith(("/npcs/", "/morning_dispatches["))
    if (leaf in BEAT_KEYS or said_in_dispatches) and size > BEAT_MAX:
        problems.append(f"beat over {BEAT_MAX} characters")
    return problems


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
            if leaf in SAID_KEYS and len(text) >= SAID_TWICE_MIN:
                if text in said:
                    problems.append("line said twice")
                    place += f" (also {said[text]})"
                else:
                    said[text] = place
            for problem in problems:
                found[f"data/{name} | {problem} | {text[:KEY_CHARS]}"].append(place)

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
        path.write_text(json.dumps(counts, indent=1, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
        print(f"Wrote {sum(counts.values())} known problem(s) to {BASELINE}.")
        return 0
    for line in lines:
        print(line)
    fixed = sum(max(0, was - counts.get(key, 0)) for key, was in allowed.items())
    if fixed:
        print(f"{fixed} known problem(s) are gone. Lower the baseline with --write-baseline.")
    print(f"Copy and UI check: {count} problem(s).")
    return 1 if count else 0


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main())
