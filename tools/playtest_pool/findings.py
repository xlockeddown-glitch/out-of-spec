"""Findings ledger: append, de-duplicate within a round, link to fixes, score cards.

  python tools/playtest_pool/findings.py mark <finding_id> <fixed|queued|noise> <ref or reason>
  python tools/playtest_pool/findings.py link <finding_id> <slice-or-PR>   (= mark ... fixed)
  python tools/playtest_pool/findings.py report
  python tools/playtest_pool/findings.py render <round>
"""
from __future__ import annotations

import json
import re
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cards as cardlib  # noqa: E402

FINDINGS_DIR = cardlib.REPO / "playtest" / "findings"
JACCARD = 0.6
KIND_TITLE_JACCARD = 0.4
DETAIL_JACCARD = 0.4
SEVERITY_RANK = {"high": 3, "med": 2, "low": 1}
MIN_ROUNDS = 3
MIN_HIT_RATE = 0.10
MAX_DUP_SHARE = 0.70
# Finding states, strongest first: in a merged group that disagrees, fixed beats queued beats noise.
STATES = ("fixed", "queued", "noise")
STOP = {"a", "an", "the", "of", "to", "in", "on", "is", "are", "and", "for", "with", "at", "it", "when"}


def tokens(title: str) -> set[str]:
    words = re.findall(r"[a-z0-9]+", title.lower())
    return {w for w in words if w not in STOP}


def jaccard(a: set[str], b: set[str]) -> float:
    if not a and not b:
        return 1.0
    return len(a & b) / len(a | b)


def same_issue(a: dict, b: dict) -> bool:
    """True when two findings from different cards are the same issue.

    Normalised title-token Jaccard >= 0.6, or the same kind with title Jaccard >= 0.4
    and detail-token Jaccard >= 0.4. Evidence never counts. Two findings from the
    same card never match.
    """
    card_a, card_b = a.get("card"), b.get("card")
    if card_a and card_b and card_a == card_b:
        return False
    title_j = jaccard(tokens(str(a.get("title", ""))), tokens(str(b.get("title", ""))))
    if title_j >= JACCARD:
        return True
    if a.get("kind") != b.get("kind") or title_j < KIND_TITLE_JACCARD:
        return False
    return jaccard(tokens(str(a.get("detail", ""))), tokens(str(b.get("detail", "")))) >= DETAIL_JACCARD


def cluster(round_findings: list[dict]) -> list[list[dict]]:
    """Group findings that describe the same issue (union-find over same_issue).

    A group never holds two findings from the same card, including through a third card.
    """
    parent = list(range(len(round_findings)))

    def find(i: int) -> int:
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    def component_cards(root: int) -> set[str]:
        cards: set[str] = set()
        for i, f in enumerate(round_findings):
            if find(i) == root and f.get("card"):
                cards.add(f["card"])
        return cards

    for i in range(len(round_findings)):
        for j in range(i + 1, len(round_findings)):
            if not same_issue(round_findings[i], round_findings[j]):
                continue
            ri, rj = find(i), find(j)
            if ri == rj:
                continue
            if component_cards(ri) & component_cards(rj):
                continue
            parent[rj] = ri
    groups: dict[int, list[dict]] = defaultdict(list)
    for i, f in enumerate(round_findings):
        groups[find(i)].append(f)
    return list(groups.values())


def dedupe(round_findings: list[dict]) -> list[dict]:
    """One entry per issue: {title, kind, severity, detail, evidence, seen_by, ids}, ranked
    by severity then how many cards saw it."""
    merged = []
    for group in cluster(round_findings):
        best = max(group, key=lambda f: SEVERITY_RANK.get(f.get("severity", "low"), 1))
        seen_by: list[str] = []
        for f in group:
            if f["card"] not in seen_by:
                seen_by.append(f["card"])
        evidence: list[str] = []
        for f in group:
            for e in f.get("evidence", []):
                tagged = f"{f['card']}/{e}"
                if tagged not in evidence:
                    evidence.append(tagged)
        merged.append(
            {
                "title": best["title"],
                "kind": best.get("kind", ""),
                "severity": best.get("severity", "low"),
                "detail": best.get("detail", ""),
                "evidence": evidence,
                "seen_by": seen_by,
                "ids": [f.get("id", "") for f in group],
            }
        )
    merged.sort(key=lambda m: (-SEVERITY_RANK.get(m["severity"], 1), -len(m["seen_by"]), m["title"].lower()))
    return merged


def _append_jsonl(path: Path, rows: list[dict]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("a", encoding="utf-8", newline="\n") as fh:
        for row in rows:
            fh.write(json.dumps(row, ensure_ascii=False) + "\n")


def _read_jsonl(path: Path) -> list[dict]:
    if not path.exists():
        return []
    return [json.loads(line) for line in path.read_text(encoding="utf-8").splitlines() if line.strip()]


def _start_by_id() -> dict[str, str]:
    out: dict[str, str] = {}
    if not cardlib.CARDS_DIR.exists():
        return out
    for path in sorted(cardlib.CARDS_DIR.glob("*.md")):
        try:
            card = cardlib.load(path)
        except (OSError, cardlib.CardError):
            continue
        out[card["id"]] = cardlib.start_mode(card)
    return out


def card_table(rows: list[dict], runs: list[dict] | None = None) -> list[dict]:
    """One row per card that reported, then any run with no findings. Start comes from the card."""
    order: list[str] = []
    counts: dict[str, int] = {}
    models: dict[str, str] = {}
    for row in rows:
        cid = str(row.get("card", ""))
        if not cid:
            continue
        if cid not in counts:
            order.append(cid)
            counts[cid] = 0
            models[cid] = ""
        counts[cid] += 1
        if row.get("model"):
            models[cid] = str(row["model"])
    starts = _start_by_id()
    table = [
        {"card": cid, "model": models[cid], "start": starts.get(cid, "fresh"), "findings": counts[cid]}
        for cid in order
    ]
    seen = set(order)
    for run in runs or []:
        cid = str(run.get("card", ""))
        if not cid or cid in seen:
            continue
        table.append(
            {
                "card": cid,
                "model": str(run.get("model", "")),
                "start": starts.get(cid, "fresh"),
                "findings": int(run.get("count", 0) or 0),
            }
        )
        seen.add(cid)
    return table


def add_round(round_no: int, run_id: str, per_card: dict, findings_dir: Path = FINDINGS_DIR) -> list[dict]:
    """per_card: {card_id: {"model": str, "findings": [raw finding dicts]}}.
    Appends to ledger.jsonl and runs.jsonl, writes round_<n>.md. Returns the merged list."""
    findings_dir = Path(findings_dir)
    rows: list[dict] = []
    runs: list[dict] = []
    for card_id, info in per_card.items():
        for n, f in enumerate(info.get("findings", []), 1):
            rows.append(
                {
                    "id": f"F{round_no}-{card_id}-{n}",
                    "round": round_no,
                    "card": card_id,
                    "model": info.get("model", ""),
                    "run_id": run_id,
                    "kind": f.get("kind", "suggestion"),
                    "title": f.get("title", ""),
                    "detail": f.get("detail", ""),
                    "evidence": list(f.get("evidence", [])),
                    "severity": f.get("severity", "low"),
                }
            )
        runs.append({"round": round_no, "run_id": run_id, "card": card_id, "model": info.get("model", ""), "count": len(info.get("findings", []))})
    _append_jsonl(findings_dir / "ledger.jsonl", rows)
    _append_jsonl(findings_dir / "runs.jsonl", runs)
    merged = dedupe(rows)
    text = render_round(round_no, run_id, merged, len(rows), card_table(rows, runs), load_marks(findings_dir))
    (findings_dir / f"round_{round_no}.md").write_text(text, encoding="utf-8", newline="\n")
    return merged


def render_round(
    round_no: int, run_id: str, merged: list[dict], raw_count: int, cards: list[dict] | None = None, marks: dict | None = None
) -> str:
    out = [f"# Playtest round {round_no} ({run_id})", "", f"{raw_count} findings from agent playtests, merged to {len(merged)} issues. Agent reports add to Ryan's playtests; they do not replace them.", ""]
    if cards is not None:
        out.append("## Cards")
        out.append("")
        out.append("| card | model | start | findings |")
        out.append("| --- | --- | --- | --- |")
        for c in cards:
            out.append(f"| {c['card']} | {c['model']} | {c['start']} | {c['findings']} |")
        out.append("")
    for m in merged:
        out.append(f"## [{m['severity']}] {m['title']}")
        out.append(f"- kind: {m['kind']}; seen by {len(m['seen_by'])}: {', '.join(m['seen_by'])}")
        out.append(f"- ids: {', '.join(i for i in m['ids'] if i)}")
        if marks is not None:
            gm = group_mark(m["ids"], marks)
            out.append(f"- state: {gm['state']} ({gm['ref']})" if gm else "- state: unmarked")
        if m["detail"]:
            out.append(f"- {m['detail']}")
        if m["evidence"]:
            out.append(f"- evidence: {', '.join(m['evidence'])}")
        out.append("")
    return "\n".join(out)


def render(round_no: int, findings_dir: Path = FINDINGS_DIR) -> Path:
    """Rewrite round_<n>.md from the ledger. Does not append ledger or runs lines."""
    findings_dir = Path(findings_dir)
    round_no = int(round_no)
    rows = [r for r in _read_jsonl(findings_dir / "ledger.jsonl") if r.get("round") == round_no]
    runs = [r for r in _read_jsonl(findings_dir / "runs.jsonl") if r.get("round") == round_no]
    run_id = ""
    for source in (rows, runs):
        for row in source:
            if row.get("run_id"):
                run_id = str(row["run_id"])
                break
        if run_id:
            break
    merged = dedupe(rows)
    text = render_round(round_no, run_id, merged, len(rows), card_table(rows, runs), load_marks(findings_dir))
    path = findings_dir / f"round_{round_no}.md"
    path.write_text(text, encoding="utf-8", newline="\n")
    return path


def load_fixes(findings_dir: Path = FINDINGS_DIR) -> dict:
    p = Path(findings_dir) / "fixes.json"
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else {}


def _entry_mark(value) -> dict | None:
    """One fixes.json value as {"state", "ref"}. Old entries (a plain string, or a list of
    them from `link`) read as fixed. None when it holds nothing usable."""
    if isinstance(value, dict) and value.get("state") in STATES:
        return {"state": value["state"], "ref": str(value.get("ref", ""))}
    if isinstance(value, str) and value.strip():
        return {"state": "fixed", "ref": value.strip()}
    if isinstance(value, list):
        refs = [str(v).strip() for v in value if str(v).strip()]
        if refs:
            return {"state": "fixed", "ref": ", ".join(refs)}
    return None


def load_marks(findings_dir: Path = FINDINGS_DIR) -> dict[str, dict]:
    """{finding id: {"state": fixed|queued|noise, "ref": str}} from fixes.json."""
    out = {}
    for fid, value in load_fixes(findings_dir).items():
        m = _entry_mark(value)
        if m is not None:
            out[fid] = m
    return out


def group_mark(ids, marks: dict[str, dict]) -> dict | None:
    """The mark of a merged group: fixed beats queued beats noise. The ref lists every
    member's ref for that state. None when no member is marked."""
    found = [marks[i] for i in ids if i in marks]
    if not found:
        return None
    best = min(found, key=lambda m: STATES.index(m["state"]))["state"]
    refs: list[str] = []
    for m in found:
        if m["state"] == best and m["ref"] and m["ref"] not in refs:
            refs.append(m["ref"])
    return {"state": best, "ref": "; ".join(refs)}


def mark(finding_id: str, state: str, ref: str, findings_dir: Path = FINDINGS_DIR) -> None:
    """Sets a finding's state (fixed, queued or noise) with a ref or reason. Marking again
    replaces it. Raises KeyError for an unknown id, ValueError for a bad state or empty ref."""
    findings_dir = Path(findings_dir)
    if state not in STATES:
        raise ValueError(f"unknown state {state!r}: use one of {', '.join(STATES)}")
    ref = str(ref or "").strip()
    if not ref:
        raise ValueError("a mark needs a ref (slice or PR) or a reason")
    ledger = _read_jsonl(findings_dir / "ledger.jsonl")
    if not any(r.get("id") == finding_id for r in ledger):
        raise KeyError(f"no finding {finding_id} in the ledger")
    fixes = load_fixes(findings_dir)
    fixes[finding_id] = {"state": state, "ref": ref}
    (findings_dir / "fixes.json").write_text(json.dumps(fixes, indent=2, sort_keys=True) + "\n", encoding="utf-8", newline="\n")


def link(finding_id: str, ref: str, findings_dir: Path = FINDINGS_DIR) -> None:
    """Shorthand for mark(finding_id, "fixed", ref)."""
    mark(finding_id, "fixed", ref, findings_dir)


def card_stats(findings_dir: Path = FINDINGS_DIR) -> dict:
    """Per card: rounds, findings, and how its merged groups are marked: fixed (hits),
    queued (pending, left out of the rate), noise and unmarked (misses); dups (not the
    first of a cluster that another card also hit), hit_rate (fixed / settled, where
    settled = findings - queued), dup_share, flag."""
    findings_dir = Path(findings_dir)
    ledger = _read_jsonl(findings_dir / "ledger.jsonl")
    runs = _read_jsonl(findings_dir / "runs.jsonl")
    marks = load_marks(findings_dir)
    stats: dict[str, dict] = {}

    def st(card: str) -> dict:
        return stats.setdefault(
            card, {"rounds": 0, "findings": 0, "hits": 0, "queued": 0, "noise": 0, "unmarked": 0, "dups": 0, "model": ""}
        )

    for r in runs:
        s = st(r["card"])
        s["rounds"] += 1
        s["model"] = r.get("model", s["model"])
    by_round: dict[int, list[dict]] = defaultdict(list)
    for row in ledger:
        by_round[row["round"]].append(row)
    for rows in by_round.values():
        for group in cluster(rows):
            gm = group_mark([f["id"] for f in group], marks)
            state = gm["state"] if gm else ""
            first = min(group, key=lambda f: f["id"])
            cards_in = {f["card"] for f in group}
            for f in group:
                s = st(f["card"])
                s["findings"] += 1
                if state == "fixed":
                    s["hits"] += 1
                elif state == "queued":
                    s["queued"] += 1
                elif state == "noise":
                    s["noise"] += 1
                else:
                    s["unmarked"] += 1
                if len(cards_in) > 1 and f is not first and f["card"] != first["card"]:
                    s["dups"] += 1
    for card, s in stats.items():
        s["settled"] = s["findings"] - s["queued"]
        s["hit_rate"] = s["hits"] / s["settled"] if s["settled"] else 0.0
        s["dup_share"] = s["dups"] / s["findings"] if s["findings"] else 0.0
        reasons = []
        if s["rounds"] >= MIN_ROUNDS and s["settled"] and s["hit_rate"] < MIN_HIT_RATE:
            reasons.append(f"hit rate {s['hit_rate']:.0%} < {MIN_HIT_RATE:.0%}")
        if s["rounds"] >= MIN_ROUNDS and s["findings"] and s["dup_share"] >= MAX_DUP_SHARE:
            reasons.append(f"{s['dup_share']:.0%} of findings were duplicates of other cards'")
        s["flag"] = "; ".join(reasons)
    return stats


def report(findings_dir: Path = FINDINGS_DIR) -> str:
    stats = card_stats(findings_dir)
    if not stats:
        return "No findings recorded yet."
    lines = [
        f"{'card':20} {'model':10} {'rounds':>6} {'found':>5} {'fixed':>5} {'queued':>6} {'noise':>5} {'unmkd':>5} {'hit%':>5} {'dup%':>5}"
    ]
    flagged = []
    for card in sorted(stats):
        s = stats[card]
        hit = f"{s['hit_rate']*100:5.0f}" if s["settled"] else f"{'-':>5}"
        lines.append(
            f"{card:20} {s['model']:10} {s['rounds']:6d} {s['findings']:5d} {s['hits']:5d} {s['queued']:6d} "
            f"{s['noise']:5d} {s['unmarked']:5d} {hit} {s['dup_share']*100:5.0f}"
        )
        if s["flag"]:
            flagged.append(f"FLAG for Ryan (retire or rewrite): {card}: {s['flag']}")
    legend = "hit% = fixed / (found - queued); queued is pending, noise and unmarked are misses; '-' = nothing settled yet"
    return "\n".join(lines + [legend, ""] + flagged)


def main(argv: list[str]) -> int:
    if len(argv) >= 3 and argv[1] == "render":
        try:
            round_no = int(argv[2])
        except ValueError:
            print("render needs a round number")
            return 2
        path = render(round_no, FINDINGS_DIR)
        print(f"wrote {path}")
        return 0
    if len(argv) >= 5 and argv[1] == "mark":
        try:
            mark(argv[2], argv[3], " ".join(argv[4:]), FINDINGS_DIR)
        except (KeyError, ValueError) as e:
            print(e.args[0] if e.args else e)
            return 1
        print(f"marked {argv[2]} {argv[3]}: {' '.join(argv[4:]).strip()}")
        return 0
    if len(argv) >= 4 and argv[1] == "link":
        try:
            link(argv[2], " ".join(argv[3:]), FINDINGS_DIR)
        except (KeyError, ValueError) as e:
            print(e.args[0] if e.args else e)
            return 1
        print(f"linked {argv[2]} -> {' '.join(argv[3:]).strip()} (fixed)")
        return 0
    if len(argv) >= 2 and argv[1] == "report":
        print(report(FINDINGS_DIR))
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
