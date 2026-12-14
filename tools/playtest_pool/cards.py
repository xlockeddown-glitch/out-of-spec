"""Playtester cards: parse, validate, and the bounded notes self-edit.

A card is a markdown file with flat front matter, a locked core (everything above
`## Learned notes`) and a notes section a model may rewrite (capped, nothing else).
"""
from __future__ import annotations

import difflib
import hashlib
import re
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
CARDS_DIR = REPO / "playtest" / "agents"

# Router `code_review` reviewer pins. Gemini is suspended and the Claude API key is invalid.
MODEL_COMPANY = {
    "sol-6.2": "openai",
    "astra-6.3": "openai",
    "fable-cli": "anthropic",
    "grok": "xai",
}
ALLOWED_MODELS = frozenset(MODEL_COMPANY)
MAX_PER_COMPANY = 9
IMAGE_MODELS = frozenset({"fable-cli"})  # models that read screenshots well enough for the graphics card

REQUIRED_KEYS = ("id", "type", "focus", "mode", "skill", "model")
TYPES = ("style", "area")
MODES = ("solo", "coop")
SKILLS = ("new", "casual", "veteran")
STARTS = ("fresh", "unlocked")
NOTES_HEADER = "## Learned notes"
NOTES_CAP = 1500
CORE_SECTIONS = ("## Core (locked)", "### Goals", "### Habits", "### Report on", "### Rules")


class CardError(ValueError):
    """A card is malformed."""


class EditRejected(CardError):
    """A proposed notes edit broke a bound and was not applied."""


def _norm(text: str) -> str:
    return text.replace("\r\n", "\n").replace("\r", "\n")


def parse_text(text: str, path: Path | None = None) -> dict:
    text = _norm(text)
    lines = text.split("\n")
    if not lines or lines[0].strip() != "---":
        raise CardError("front matter must start with ---")
    try:
        end = next(i for i in range(1, len(lines)) if lines[i].strip() == "---")
    except StopIteration:
        raise CardError("front matter is not closed") from None
    meta: dict[str, str] = {}
    for raw in lines[1:end]:
        if not raw.strip() or raw.lstrip().startswith("#"):
            continue
        if ":" not in raw:
            raise CardError(f"bad front matter line: {raw!r}")
        key, value = raw.split(":", 1)
        value = re.sub(r"\s+#.*$", "", value).strip()
        meta[key.strip()] = value
    idx = text.find("\n" + NOTES_HEADER)
    if idx < 0:
        raise CardError(f"missing '{NOTES_HEADER}' section")
    core = text[: idx + 1]
    rest = text[idx + 1 :]
    after = rest[len(NOTES_HEADER) :].lstrip("\n")
    comment = ""
    if after.startswith("<!--"):
        end_c = after.find("-->")
        if end_c < 0:
            raise CardError("unterminated comment in notes section")
        comment = after[: end_c + 3]
        after = after[end_c + 3 :]
    notes = after.strip("\n").strip()
    return {
        "meta": meta,
        "id": meta.get("id", ""),
        "path": path,
        "text": text,
        "core": core,
        "comment": comment,
        "notes": notes,
    }


def load(path: Path) -> dict:
    path = Path(path)
    return parse_text(path.read_text(encoding="utf-8"), path)


def load_all(cards_dir: Path = CARDS_DIR) -> list[dict]:
    return [load(p) for p in sorted(Path(cards_dir).glob("*.md"))]


def core_text(card: dict) -> str:
    """Everything before `## Learned notes`."""
    return card["core"]


def core_hash(card_or_text) -> str:
    core = card_or_text["core"] if isinstance(card_or_text, dict) else card_or_text
    return hashlib.sha256(core.encode("utf-8")).hexdigest()


def start_mode(card: dict) -> str:
    """`fresh` or `unlocked`. A missing `start` key means fresh."""
    raw = str(card.get("meta", {}).get("start", "") or "").strip()
    if not raw:
        return "fresh"
    return raw


def validate(card: dict) -> list[str]:
    """Problems with a card; empty when it is fine."""
    problems: list[str] = []
    meta = card["meta"]
    for key in REQUIRED_KEYS:
        if not meta.get(key):
            problems.append(f"missing key {key}")
    if meta.get("type") and meta["type"] not in TYPES:
        problems.append(f"type {meta['type']!r} not in {TYPES}")
    if meta.get("mode") and meta["mode"] not in MODES:
        problems.append(f"mode {meta['mode']!r} not in {MODES}")
    if meta.get("skill") and meta["skill"] not in SKILLS:
        problems.append(f"skill {meta['skill']!r} not in {SKILLS}")
    if meta.get("model") and meta["model"] not in ALLOWED_MODELS:
        problems.append(f"model {meta['model']!r} not allowed")
    if "start" in meta and meta["start"] not in STARTS:
        problems.append(f"start {meta['start']!r} not in {STARTS}")
    if card["path"] is not None and meta.get("id") != Path(card["path"]).stem:
        problems.append(f"id {meta.get('id')!r} != file stem {Path(card['path']).stem!r}")
    if len(card["notes"]) > NOTES_CAP:
        problems.append(f"notes are {len(card['notes'])} chars (cap {NOTES_CAP})")
    for section in CORE_SECTIONS:
        if not re.search(r"^" + re.escape(section) + r"\s*$", card["core"], re.M):
            problems.append(f"missing section {section}")
    return problems


def check_notes(new_notes: str) -> None:
    """Raise EditRejected when a notes body breaks a bound."""
    if len(new_notes) > NOTES_CAP:
        raise EditRejected(f"notes are {len(new_notes)} chars (cap {NOTES_CAP})")
    for line in _norm(new_notes).split("\n"):
        if re.match(r"^\s*#{2,6}\s", line):
            raise EditRejected(f"notes contain a heading: {line.strip()!r}")
        if line.strip() == "---":
            raise EditRejected("notes contain a front-matter fence")


def splice_notes(card: dict, new_notes: str) -> str:
    """The full card text with only the notes body replaced."""
    body = _norm(new_notes).strip("\n")
    comment = card["comment"]
    out = card["core"] + NOTES_HEADER + "\n"
    if comment:
        out += comment + "\n"
    out += (body if body else "(none yet)") + "\n"
    return out


def apply_notes_edit(card_path, new_notes: str, run_id: str, history_dir) -> Path:
    """Replace the card's notes with `new_notes`, writing a diff to history_dir.

    Raises EditRejected (and writes nothing) when the notes break a bound or the
    proposed full text would change the locked core. Returns the diff path.
    """
    card_path = Path(card_path)
    history_dir = Path(history_dir)
    card = load(card_path)
    check_notes(new_notes)
    new_text = splice_notes(card, new_notes)
    proposed = parse_text(new_text, card_path)
    if core_hash(proposed) != core_hash(card):
        raise EditRejected("edit changes the locked core")
    if proposed["meta"] != card["meta"]:
        raise EditRejected("edit changes the front matter")
    problems = validate(proposed)
    if problems:
        raise EditRejected("proposed card is invalid: " + "; ".join(problems))
    if new_text == card["text"]:
        raise EditRejected("edit changes nothing")
    diff = list(
        difflib.unified_diff(
            card["text"].splitlines(keepends=True),
            new_text.splitlines(keepends=True),
            fromfile=f"a/{card_path.name}",
            tofile=f"b/{card_path.name}",
        )
    )
    history_dir.mkdir(parents=True, exist_ok=True)
    diff_path = history_dir / f"{run_id}_{card['id']}.diff"
    diff_path.write_text(f"# card: {card_path.name}\n" + "".join(diff), encoding="utf-8", newline="\n")
    card_path.write_text(new_text, encoding="utf-8", newline="\n")
    return diff_path


def _reverse_apply(current: str, diff_text: str) -> str:
    lines = current.split("\n")
    hunks = []
    cur = None
    for raw in diff_text.split("\n"):
        m = re.match(r"^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@", raw)
        if m:
            cur = {"new_start": int(m.group(3)), "new_len": int(m.group(4) or 1), "old": [], "new": []}
            hunks.append(cur)
        elif cur is not None and raw[:1] in (" ", "+", "-"):
            if raw[:1] in (" ", "-"):
                cur["old"].append(raw[1:])
            if raw[:1] in (" ", "+"):
                cur["new"].append(raw[1:])
    if not hunks:
        raise CardError("diff has no hunks")
    for h in reversed(hunks):
        start = h["new_start"] - 1 if h["new"] else h["new_start"]
        if lines[start : start + len(h["new"])] != h["new"]:
            raise CardError("card no longer matches the diff; cannot revert")
        lines[start : start + len(h["new"])] = h["old"]
    return "\n".join(lines)


def revert(diff_path, cards_dir=None) -> Path:
    """Restore the notes a diff replaced. Returns the card path."""
    diff_path = Path(diff_path)
    diff_text = _norm(diff_path.read_text(encoding="utf-8"))
    first = diff_text.split("\n", 1)[0]
    if not first.startswith("# card: "):
        raise CardError("diff lacks its '# card:' line")
    name = first[len("# card: ") :].strip()
    cards_dir = Path(cards_dir) if cards_dir else diff_path.parent.parent
    card_path = cards_dir / name
    current = _norm(card_path.read_text(encoding="utf-8"))
    restored = _reverse_apply(current, diff_text)
    before = parse_text(current, card_path)
    after = parse_text(restored, card_path)
    if core_hash(before) != core_hash(after):
        raise CardError("revert would change the core; refusing")
    card_path.write_text(restored, encoding="utf-8", newline="\n")
    return card_path
