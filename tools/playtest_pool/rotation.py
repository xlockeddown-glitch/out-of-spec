"""Pick which cards play this round: 4-5 of the pool, never all of it."""
from __future__ import annotations

import itertools
import json
import math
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
    data.setdefault("log", [])
    return data


def save_state(state: dict, path: Path = STATE_PATH) -> None:
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(state, indent=2, sort_keys=True) + "\n", encoding="utf-8", newline="\n")


def _focus(card: dict) -> str:
    return card["meta"].get("focus", "").strip().lower()


def _type(card: dict) -> str:
    return card["meta"].get("type", "")


def _model(card: dict) -> str:
    return str(card["meta"].get("model", ""))


def _repeats(cards: list[dict]) -> int:
    """How many cards share a model with an earlier card in `cards`."""
    models = [_model(c) for c in cards]
    return len(models) - len(set(models))


def pick(cards: list[dict], state: dict, n: int = 4, rng: random.Random | None = None) -> list[dict]:
    """Choose n (4..5, and always fewer than the pool) cards.

    Longest-unused first (never-used before all), with both a style and an area card
    and distinct focuses. Avoid the exact set played last round when possible.
    Among equally stale candidates, prefer a set in which no model appears twice.
    Raise ValueError when the pool cannot support the requested pick.
    """
    return pick_with_info(cards, state, n, rng)[0]


def pick_with_info(cards: list[dict], state: dict, n: int = 4, rng: random.Random | None = None) -> tuple[list[dict], dict]:
    """pick(), plus {"repeats": [...], "last_set_repeated": bool} for record()."""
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

    stale = lambda c: last_used.get(c["id"], NEVER)  # noqa: E731

    # Greedy, stalest first. Within one staleness level, a card whose model is not in
    # the set yet goes before one whose model is (the shuffle breaks remaining ties).
    chosen: list[dict] = []
    focuses: set[str] = set()
    tiers: list[list[dict]] = []
    for card in order:
        if tiers and stale(tiers[-1][0]) == stale(card):
            tiers[-1].append(card)
        else:
            tiers.append([card])
    for tier in tiers:
        left = list(tier)
        while left and len(chosen) < n:
            models = {_model(c) for c in chosen}
            usable = [c for c in left if _focus(c) not in focuses]
            if not usable:
                break
            card = next((c for c in usable if _model(c) not in models), usable[0])
            left.remove(card)
            chosen.append(card)
            focuses.add(_focus(card))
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
    last_set = sorted(state.get("last_set", []))
    last_set_repeated = False
    if sorted(c["id"] for c in chosen) == last_set and len(cards) > len(chosen):
        swapped = _swap_one(chosen, order, last_used, required_types)
        if swapped is None:
            last_set_repeated = True
        else:
            chosen = swapped

    # Last and weakest: among sets exactly as stale as this one that keep every other
    # rule, take one with the fewest repeated models.
    best, fewest = _fewest_repeats(chosen, order, last_used, required_types, last_set, last_set_repeated)
    if best is not None:
        chosen = best
    chosen.sort(key=stale)
    info = {"repeats": repeat_entries(chosen, forced_floor=fewest, pool=cards), "last_set_repeated": last_set_repeated}
    return chosen, info


# The search below is exhaustive over cards at the chosen staleness levels; past this
# many candidate sets it is skipped (the greedy pick stands, repeats are not called forced).
SEARCH_CAP = 300_000


def _fewest_repeats(chosen, order, last_used, required_types, last_set, last_set_repeated):
    """(a set with the fewest model repeats among those as stale as `chosen` that keep the
    focus, mix and last-set rules, that fewest number) or (None, None) when not searched."""
    stale = lambda c: last_used.get(c["id"], NEVER)  # noqa: E731
    want = sorted(stale(c) for c in chosen)
    levels = set(want)
    pool = [c for c in order if stale(c) in levels]
    if math.comb(len(pool), len(chosen)) > SEARCH_CAP:
        return None, None
    best, fewest = None, None
    for combo in itertools.combinations(pool, len(chosen)):
        if sorted(stale(c) for c in combo) != want:
            continue
        if len({_focus(c) for c in combo}) != len(combo):
            continue
        if not required_types <= {_type(c) for c in combo}:
            continue
        if not last_set_repeated and sorted(c["id"] for c in combo) == last_set:
            continue
        r = _repeats(list(combo))
        if fewest is None or r < fewest:
            best, fewest = list(combo), r
            if r == 0:
                break
    if best is not None and _repeats(chosen) <= fewest:
        best = None  # keep the greedy pick when it is already as good
    return best, (fewest if fewest is not None else _repeats(chosen))


def repeat_entries(cards: list[dict], forced_floor: int | None = None, pool: list[dict] | None = None, by_hand: bool = False) -> list[dict]:
    """One {model, cards, forced, reason} per model that appears more than once in `cards`.

    forced: the picker could not avoid it (`forced_floor` is the fewest repeats any set
    allowed by the stronger rules had; None means that was not worked out). By hand: never forced."""
    by_model: dict[str, list[str]] = {}
    for c in cards:
        by_model.setdefault(_model(c), []).append(c["id"])
    out = []
    pool_models = len({_model(c) for c in pool}) if pool else None
    for model, ids in by_model.items():
        if len(ids) < 2:
            continue
        if by_hand:
            forced, reason = False, "picked by hand"
        elif forced_floor is not None and _repeats(cards) <= forced_floor:
            forced = True
            if pool_models is not None and pool_models < len(cards):
                reason = f"only {pool_models} models in the pool for {len(cards)} cards"
            else:
                reason = "staleness, the style/area mix, distinct focuses or the last-set rule left no set without it"
        else:
            forced, reason = False, "the picker did not look for a set without it"
        out.append({"model": model, "cards": ids, "forced": forced, "reason": reason})
    return out


def _swap_one(chosen: list[dict], order: list[dict], last_used: dict, required_types: set[str]) -> list[dict] | None:
    """Replace one card (freshest first) with the stalest outsider, keeping focuses
    distinct and the style/area mix intact. Among equally stale choices, the one that
    leaves the fewest repeated models. None when no swap works."""
    stale = lambda c: last_used.get(c["id"], NEVER)  # noqa: E731
    ids = {c["id"] for c in chosen}
    best_key, best = None, None
    for ai, alt in enumerate(c for c in order if c["id"] not in ids):
        for vi, victim in enumerate(chosen):
            rest = [c for c in chosen if c is not victim]
            if _focus(alt) in {_focus(c) for c in rest}:
                continue
            if not required_types <= {_type(c) for c in rest + [alt]}:
                continue
            key = (stale(alt), -stale(victim), _repeats(rest + [alt]), ai, vi)
            if best_key is None or key < best_key:
                best_key, best = key, rest + [alt]
    return best


def record(state: dict, picked_ids: list[str], models: dict | None = None, info: dict | None = None, by_hand: bool = False) -> dict:
    """Advance the state after a round that played `picked_ids`, and append a `log` entry.

    `models` is {card id: model}. `info` is pick_with_info()'s info for a picked set;
    cards named by hand (`by_hand`) have their repeats logged as not forced, "picked by hand".
    The log entry: round, cards, models, repeats [{model, cards, forced, reason}] and, when
    the exact previous set was played again because no swap existed, last_set_repeated."""
    previous = sorted(state.get("last_set", []))
    state["round"] = int(state.get("round", 0)) + 1
    state.setdefault("last_used", {})
    for cid in picked_ids:
        state["last_used"][cid] = state["round"]
    state["last_set"] = list(picked_ids)
    models = models or {}
    cards = [{"id": cid, "meta": {"model": models.get(cid, "")}} for cid in picked_ids]
    if by_hand:
        repeats = repeat_entries(cards, by_hand=True)
        last_repeat = bool(previous) and sorted(picked_ids) == previous
    else:
        info = info or {}
        repeats = info.get("repeats")
        if repeats is None:
            repeats = repeat_entries(cards)
        last_repeat = bool(info.get("last_set_repeated"))
    entry = {
        "round": state["round"],
        "cards": list(picked_ids),
        "models": [models.get(cid, "") for cid in picked_ids],
        "repeats": repeats,
    }
    if last_repeat:
        entry["last_set_repeated"] = True
        entry["last_set_reason"] = "picked by hand" if by_hand else "no swap kept the style/area mix and distinct focuses"
    state.setdefault("log", []).append(entry)
    return state


def forced_lines(entry: dict) -> list[str]:
    """Human lines for a log entry's forced repeats and a repeated last set (for run_round's log)."""
    out = [
        f"forced repeat: model {r['model']} on {', '.join(r['cards'])} ({r['reason']})"
        for r in entry.get("repeats", [])
        if r.get("forced")
    ]
    if entry.get("last_set_repeated"):
        out.append(f"last round's exact set played again ({entry.get('last_set_reason', '')})")
    return out
