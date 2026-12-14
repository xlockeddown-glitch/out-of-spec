"""Pick which cards play this round: 4-5 of the pool, never all of it."""
from __future__ import annotations

import json
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cards as cardlib  # noqa: E402

STATE_PATH = cardlib.REPO / "playtest" / "agents" / "rotation_state.json"
NEVER = -10**9


def load_state(path: Path = STATE_PATH) -> dict:
    path = Path(path)
    if path.exists():
        data = json.loads(path.read_text(encoding="utf-8"))
    else:
        data = {}
    data.setdefault("round", 0)
    data.setdefault("last_used", {})
    data.setdefault("last_set", [])
    return data


def save_state(state: dict, path: Path = STATE_PATH) -> None:
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(state, indent=2, sort_keys=True) + "\n", encoding="utf-8", newline="\n")


def _focus(card: dict) -> str:
    return card["meta"].get("focus", "").strip().lower()


def _type(card: dict) -> str:
    return card["meta"].get("type", "")


def pick(cards: list[dict], state: dict, n: int = 4, rng: random.Random | None = None) -> list[dict]:
    """Choose n (4..5, and always fewer than the pool) cards.

    Longest-unused first (never-used before all), with both a style and an area card
    and distinct focuses. Avoid the exact set played last round when possible.
    Raise ValueError when the pool cannot support the requested pick.
    """
    rng = rng or random.Random()
    n = max(4, min(5, n))
    if len(cards) <= 5:
        raise ValueError("pool too small to rotate: need at least 6 cards")
    required_types = {"style", "area"}
    for kind in ("style", "area"):
        if not any(_type(c) == kind for c in cards):
            raise ValueError(f"cannot pick {n} cards: pool has no {kind} card")
    last_used = state.get("last_used", {})
    shuffled = list(cards)
    rng.shuffle(shuffled)  # random tie-break among equally stale cards
    order = sorted(shuffled, key=lambda c: last_used.get(c["id"], NEVER))

    chosen = []
    focuses = set()
    for card in order:
        focus = _focus(card)
        if focus in focuses or any(card["id"] == c["id"] for c in chosen):
            continue
        chosen.append(card)
        focuses.add(focus)
        if len(chosen) == n:
            break
    if len(chosen) < n:
        raise ValueError(f"cannot pick {n} cards with distinct focuses (found {len(chosen)})")
    if not required_types <= {_type(c) for c in chosen}:
        mixed = _swap_one(chosen, order, last_used, required_types)
        if mixed is None:
            raise ValueError(f"cannot pick {n} cards with distinct focuses and both style and area cards")
        chosen = mixed

    # Do not repeat the exact previous set.
    if sorted(c["id"] for c in chosen) == sorted(state.get("last_set", [])) and len(cards) > len(chosen):
        chosen = _swap_one(chosen, order, last_used, required_types) or chosen
    chosen.sort(key=lambda c: last_used.get(c["id"], NEVER))
    return chosen


def _swap_one(chosen: list[dict], order: list[dict], last_used: dict, required_types: set[str]) -> list[dict] | None:
    """Replace one card (freshest first) with the stalest outsider, keeping focuses
    distinct and the style/area mix intact. None when no swap works."""
    ids = {c["id"] for c in chosen}
    victims = sorted(chosen, key=lambda c: last_used.get(c["id"], NEVER), reverse=True)
    for alt in (c for c in order if c["id"] not in ids):
        for victim in victims:
            rest = [c for c in chosen if c is not victim]
            if _focus(alt) in {_focus(c) for c in rest}:
                continue
            if not required_types <= {_type(c) for c in rest + [alt]}:
                continue
            return rest + [alt]
    return None


def record(state: dict, picked_ids: list[str]) -> dict:
    """Advance the state after a round that played `picked_ids`."""
    state["round"] = int(state.get("round", 0)) + 1
    for cid in picked_ids:
        state["last_used"][cid] = state["round"]
    state["last_set"] = list(picked_ids)
    return state
