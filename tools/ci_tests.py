"""Splits the test files into groups and runs them for .github/workflows/tests.yml.

  python tools/ci_tests.py run <job> <jobs> <out folder>   one job's share, PER_JOB groups at once
  python tools/ci_tests.py report <folder with every job's output>   one result; exit 1 unless all passed

GODOT names the engine. Every group gets its own user:// folder, and ends with a "Tests:" line
or counts as unfinished.
"""
import json
import os
import re
import subprocess
import sys
import threading
import time
from pathlib import Path

PER_JOB = 2
GROUP_LIMIT_S = 40 * 60
RESULT = re.compile(r"^(PASS|FAIL) (test_\w+\.gd)::")
ROOT = Path(__file__).resolve().parent.parent
TIMES = ROOT / "tools" / "ci_test_times.json"


def test_files() -> list[str]:
    return sorted(p.name for p in (ROOT / "tests").glob("test_*.gd"))


def groups(count: int) -> list[list[str]]:
    """Longest files first, each to the lightest group. A file with no known time goes by its size."""
    known = json.loads(TIMES.read_text(encoding="utf-8")) if TIMES.exists() else {}
    cost = {n: float(known.get(n, (ROOT / "tests" / n).stat().st_size / 3000)) for n in test_files()}
    out: list[list[str]] = [[] for _ in range(count)]
    load = [0.0] * count
    for name in sorted(cost, key=lambda n: (-cost[n], n)):
        i = load.index(min(load))
        out[i].append(name)
        load[i] += cost[name] + 0.05
    return out


def run_group(number: int, files: list[str], out: Path) -> None:
    env = dict(os.environ)
    home = out.resolve() / f"home{number}"
    home.mkdir(parents=True, exist_ok=True)
    for key in ("HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "APPDATA", "LOCALAPPDATA"):
        env[key] = str(home)
    start = last = time.monotonic()
    spent: dict[str, float] = {}
    summary = ""
    with open(out / f"group{number}.log", "w", encoding="utf-8") as log:
        run = subprocess.Popen(
            [env["GODOT"], "--headless", "--path", str(ROOT), "--script", "res://tests/run_tests.gd",
             "--", "--only=" + ",".join(files)],
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL,
            env=env, text=True, encoding="utf-8", errors="replace")
        killer = threading.Timer(GROUP_LIMIT_S, run.kill)
        killer.start()
        for line in run.stdout:
            log.write(line)
            hit = RESULT.match(line)
            if hit:
                now = time.monotonic()
                spent[hit[2]] = spent.get(hit[2], 0.0) + now - last
                last = now
            elif line.startswith("Tests:"):
                summary = line.strip()
        code = run.wait()
        killer.cancel()
    took = time.monotonic() - start
    (out / f"group{number}.json").write_text(json.dumps(
        {"files": files, "summary": summary, "exit": code, "seconds": round(took, 1),
         "times": {k: round(v, 2) for k, v in spent.items()}}), encoding="utf-8")
    print(f"group {number}: exit {code}, {took:.0f} s, {len(files)} files, {summary or 'UNFINISHED'}", flush=True)


def run(job: int, jobs: int, out: Path) -> int:
    out.mkdir(parents=True, exist_ok=True)
    every = groups(jobs * PER_JOB)
    mine = range(job * PER_JOB, (job + 1) * PER_JOB)
    threads = [threading.Thread(target=run_group, args=(n, every[n], out)) for n in mine if every[n]]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    return 0  # the report decides, so every group's result is kept


def report(folder: Path) -> int:
    results = [json.loads(p.read_text(encoding="utf-8")) for p in folder.rglob("group*.json")]
    lines = [line.rstrip("\n") for p in folder.rglob("group*.log")
             for line in open(p, encoding="utf-8", errors="replace")]
    passed = sum(line.startswith("PASS ") for line in lines)
    fails = [line for line in lines if line.startswith("FAIL ")]
    given = [f for r in results for f in r["files"]]
    seen = {f for r in results for f in r["times"]}
    missing = sorted(set(test_files()) - set(given))
    silent = sorted(set(given) - seen)
    unfinished = [r for r in results if not r["summary"]]
    bad_exit = [r for r in results if r["exit"] != 0]
    good = not (fails or missing or silent or unfinished or bad_exit or len(given) != len(set(given)))
    text = [f"## {'PASS' if good else 'FAIL'}",
            f"Files run: {len(seen)} of {len(test_files())}; PASS {passed} FAIL {len(fails)}",
            f"Groups: {len(results)}, unfinished {len(unfinished)}, nonzero exit {len(bad_exit)}; "
            f"slowest {max((r['seconds'] for r in results), default=0):.0f} s, "
            f"all together {sum(r['seconds'] for r in results):.0f} s"]
    if missing:
        text.append("Never started: " + ", ".join(missing))
    if silent:
        text.append("No result from: " + ", ".join(silent))
    text += ["- " + f[:400] for f in fails]
    times = {k: v for r in results for k, v in r["times"].items()}
    (folder / "ci_test_times.json").write_text(json.dumps(times, indent=0, sort_keys=True) + "\n", encoding="utf-8")
    print("\n".join(text))
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as f:
            f.write("\n\n".join(text) + "\n")
    return 0 if good else 1


if __name__ == "__main__":
    if sys.argv[1] == "run":
        sys.exit(run(int(sys.argv[2]), int(sys.argv[3]), Path(sys.argv[4])))
    sys.exit(report(Path(sys.argv[2])))
