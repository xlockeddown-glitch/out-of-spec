#!/usr/bin/env python3
"""Sums up a folder of soak runs (tools/soak.sh) as Markdown: what broke, the farmers' books, what grew.

    python3 tools/soak_report.py <out folder>
"""
import json
import sys
from pathlib import Path

DAYS = (2, 11, 21, 31, 41, 51, 61, 71, 81, 91, 101, 111, 121)


def at_day(rows: list, day: int) -> dict | None:
    """The first morning on or after `day` (a farmer who stays up late can skip one). None before a run began."""
    return next((row for row in rows if row["day"] >= day), None) if rows and rows[0]["day"] <= day else None


def table(head: list, rows: list) -> str:
    lines = ["| " + " | ".join(head) + " |", "|" + " --- |" * len(head)]
    return "\n".join(lines + ["| " + " | ".join(str(cell) for cell in row) + " |" for row in rows])


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    runs = {path.stem: json.loads(path.read_text()) for path in sorted(Path(sys.argv[1]).glob("*.json"))}
    if not runs:
        print("No runs found.")
        return 1
    print("Commit:", ", ".join(sorted({run["commit"] for run in runs.values()})))
    print("\n## Runs\n")
    print(table(["run", "farmer", "seed", "last day", "commands asked", "done", "kinds done", "faults", "audits passed", "seconds"], [
        [name, run["farmer"], run["seed"], run["last_day"], run["commands"], run["commands_done"], f'{run["kinds_done"]} of {run["kinds"]}',
         len(run["faults"]), f'{sum(audit["passed"] for audit in run["audits"])} of {len(run["audits"])}', round(run["seconds"])]
        for name, run in runs.items()]))
    print("\n## Faults\n")
    for name, run in runs.items():
        for fault in run["faults"]:
            print(f'- **{name}, {fault["clock"]}**, {fault["times"]} time(s), last on day {fault["last_day"]}: {fault["kind"]}: {fault["text"]}')
            print(f'  after {fault["after"]}' + (f'; {fault["trace"]}' if fault["trace"] else ""))
    for title, key in (("Credits", "credits"), ("Player XP", "xp"), ("Lab level", "lab_level"), ("Credibility", "credibility"),
                       ("Things left in the shop", "shop"), ("What they would cost, CR", "shop_cr"),
                       ("Open quests", "open_quests"), ("Quests done", "done_quests"), ("Spools", "spools"), ("Ore", "ore"),
                       ("Save, KB", "save_bytes"), ("Memory, MB", "memory_mb")):
        rows = []
        for name, run in runs.items():
            cells = [at_day(run["days"], day) for day in DAYS]
            rows.append([name] + ["" if row is None else round(row[key] / 1024) if key == "save_bytes" else row[key] for row in cells])
        print(f"\n## {title} by day\n\n" + table(["run"] + [str(day) for day in DAYS], rows))
    print("\n## What takes the room in the save on the last day, KB\n")
    print(table(["run", "biggest"], [[name, ", ".join(f"{key} {size / 1024:.0f}" for key, size in
          sorted(run["days"][-1]["sizes"].items(), key=lambda item: -item[1])[:5])] for name, run in runs.items() if run["days"]]))
    print("\n## Calibrations found in tolerance\n")
    kinds = sorted({key for run in runs.values() for key in run["calibrations"]})
    print(table(["instrument"] + list(runs), [[kind] + [f'{run["calibrations"][kind][1]} of {run["calibrations"][kind][0]}'
          if kind in run["calibrations"] else "" for run in runs.values()] for kind in kinds]))
    print("\n## Quests still open at the end\n")
    for name, run in runs.items():
        print(f"- **{name}:** " + ", ".join(f'{quest} ({row["steps"]}, since day {row["since"]})' for quest, row in run["open_quests"].items()))
    print("\n## What the farm costs with a friend in it, on the last day\n")
    print(table(["run", "day", "KB", "KB packed", "ms for the host, once a second and after a command", "ms for the friend, each time"], [
        [name, run["last_day"]] + [run["sync"][key] for key in ("kb", "packed_kb", "host_ms", "friend_ms")] for name, run in runs.items() if "sync" in run]))
    dressed = {name: run["lifted"] for name, run in runs.items() if run.get("lifted")}
    if dressed:
        print("\n## Set by hand to make an old farm\n")
        for name, lifted in dressed.items():
            print(f"- **{name}:** " + ", ".join(f"{what} {before} to {after}" for what, (before, after) in lifted.items()))
    print("\n## Skill levels, daily asks done and fish landed, on the last day\n")
    for name, run in runs.items():
        for title, key in (("skills", "skills"), ("asks", "asks")):
            print(f"- **{name}, {title}:** " + ", ".join(f"{what} {count}" for what, count in run.get(key, [])))
        print(f"- **{name}, fish:** " + ", ".join(sorted(run.get("fish", []))))
    print("\n## Where the money came from and went, CR\n")
    for name, run in runs.items():
        for side, word in enumerate(("in", "out")):
            rows = sorted(((book[side], what) for what, book in run["books"].items() if book[side]), reverse=True)[:8]
            print(f"- **{name}, {word}:** " + ", ".join(f"{what} {sum_:,}" for sum_, what in rows))
    print("\n## Still in the shop at the end\n")
    for name, run in runs.items():
        print(f"- **{name}:** " + (", ".join(f"{what} {price}" for what, price in run["shop_left"].items()) or "nothing"))
    print("\n## Commands no run ever got done\n")
    never = set.intersection(*(set(run["never_done"]) for run in runs.values()))
    print(", ".join(sorted(never)) or "none")
    return 0


if __name__ == "__main__":
    sys.exit(main())
