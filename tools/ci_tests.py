"""Splits the test files into groups and runs them for .github/workflows/tests.yml.

  python tools/ci_tests.py plan   how many machines the run needs, as GitHub step outputs
  python tools/ci_tests.py run <job> <jobs> <out folder>   one job's share, PER_JOB groups at once
  python tools/ci_tests.py report <folder with every job's output>   one result; exit 1 unless all passed

TESTS, if set, is a comma list like the runner's --only and picks the files; else all of them.
CI_ROOT names the project to test when this script is not inside it.
GODOT names the engine. Every group gets its own user:// folder, and ends with the runner's own
closing lines or counts as unfinished. A test can start the runner again (test_runner_exit_code.gd),
and on Linux those children write into the same output, so only results of the group's own files
and the group's own closing lines count. A file that failed gets one more try by itself.
"""
import fnmatch
import json
import math
import os
import re
import signal
import subprocess
import sys
import threading
import time
from pathlib import Path

PER_JOB = 2
FULL_JOBS = 18
SMALL_JOB_FILES = 10  # files to a machine when only some are asked for
GROUP_LIMIT_S = 40 * 60
SECOND_LIMIT_S = 15 * 60  # the longest single file takes about 11 minutes
GROUP_END_S = 52 * 60  # second tries stop here, so the job's 60 minutes still leave room to report
RESULT = re.compile(r"^(PASS|FAIL) (test_\w+\.gd)(?:::|: )")
COUNTS = re.compile(r"^Tests: (\d+) passed, (\d+) failed")
ROOT = Path(os.environ.get("CI_ROOT") or Path(__file__).resolve().parent.parent).resolve()
TIMES = Path(__file__).resolve().with_name("ci_test_times.json")


def test_files() -> list[str]:
    return sorted(p.name for p in (ROOT / "tests").glob("test_*.gd"))


def wanted() -> list[str]:
    """The files to run. Each TESTS entry is a glob if it has * or ?, else a part of a name."""
    every = test_files()
    asked = [w.strip() for w in os.environ.get("TESTS", "").split(",") if w.strip()]
    if not asked:
        return every
    picked: set[str] = set()
    for word in asked:
        hits = [n for n in every if (fnmatch.fnmatchcase(n, word) if "*" in word or "?" in word else word in n)]
        if not hits:
            sys.exit(f"No test file matches '{word}'. Nothing was run.")
        picked.update(hits)
    return sorted(picked)


def plan() -> int:
    files = wanted()
    jobs = FULL_JOBS
    if os.environ.get("TESTS", "").strip():
        jobs = min(FULL_JOBS, math.ceil(len(files) / SMALL_JOB_FILES))
    print(f"jobs={jobs}\nmatrix={json.dumps(list(range(jobs)))}")
    print(f"{len(files)} files on {jobs} machine(s)", file=sys.stderr)
    return 0


def groups(count: int) -> list[list[str]]:
    """Longest files first, each to the lightest group. A file with no known time goes by its size."""
    known = json.loads(TIMES.read_text(encoding="utf-8")) if TIMES.exists() else {}
    cost = {n: float(known.get(n, (ROOT / "tests" / n).stat().st_size / 3000)) for n in wanted()}
    out: list[list[str]] = [[] for _ in range(count)]
    load = [0.0] * count
    for name in sorted(cost, key=lambda n: (-cost[n], n)):
        i = load.index(min(load))
        out[i].append(name)
        load[i] += cost[name] + 0.05
    return out


class Output:
    """Reads one runner's output, line by line."""

    def __init__(self, files: list[str]) -> None:
        self.files = set(files)
        # The runner prints this before its first file and again after its "Tests:" line.
        self.mark = "(--only=" + ",".join(files) + "). This is not"
        self.marks = 0
        self.tests = self.summary = ""
        self.fails: list[tuple[str, str]] = []  # (own file, line)
        self.others: list[str] = []  # the runner's own, or a child's
        self.spent: dict[str, float] = {}
        self.last = time.monotonic()

    def read(self, line: str) -> None:
        hit = RESULT.match(line)
        if hit and hit[2] in self.files:
            now = time.monotonic()
            self.spent[hit[2]] = self.spent.get(hit[2], 0.0) + now - self.last
            self.last = now
            if hit[1] == "FAIL":
                self.fails.append((hit[2], line.strip()))
        elif line.startswith("FAIL "):
            self.others.append(line.strip())
        elif line.startswith("Tests:"):
            self.tests = line.strip()
        elif self.mark in line:
            self.marks += 1
            if self.marks == 2:
                self.summary = self.tests

    def counts(self) -> tuple[int, int]:
        hit = COUNTS.match(self.summary)
        return (int(hit[1]), int(hit[2])) if hit else (0, 0)


def kill_strays(home: Path) -> None:
    """Ends what still runs with this HOME: a child Godot starts gets a session of its own, out of killpg's reach."""
    mark = f"HOME={home}".encode()
    for entry in Path("/proc").glob("[0-9]*"):
        try:
            if int(entry.name) != os.getpid() and mark in (entry / "environ").read_bytes().split(b"\0"):
                os.kill(int(entry.name), signal.SIGKILL)
        except OSError:
            pass  # ended already, or not ours to read


def kill_all(run: subprocess.Popen, home: Path) -> None:
    """Ends the engine and every child it started; a child left alive would hold the output open."""
    if hasattr(os, "killpg"):
        try:
            os.killpg(run.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        kill_strays(home)
    else:
        run.kill()


def run_files(files: list[str], home: Path, log, limit: float = GROUP_LIMIT_S) -> tuple[Output, int]:
    env = dict(os.environ)
    home.mkdir(parents=True, exist_ok=True)
    for key in ("HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "APPDATA", "LOCALAPPDATA"):
        env[key] = str(home)
    said = Output(files)
    run = subprocess.Popen(
        [env["GODOT"], "--headless", "--path", str(ROOT), "--script", "res://tests/run_tests.gd",
         "--", "--only=" + ",".join(files)],
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL,
        env=env, text=True, encoding="utf-8", errors="replace", start_new_session=True)
    killer = threading.Timer(limit, kill_all, [run, home])
    killer.start()
    for line in run.stdout:
        log.write(line)
        said.read(line)
    code = run.wait()
    killer.cancel()
    return said, code


def run_group(number: int, files: list[str], out: Path) -> None:
    home = out.resolve() / f"home{number}"
    start = time.monotonic()
    with open(out / f"group{number}.log", "w", encoding="utf-8") as log:
        said, code = run_files(files, home, log)
        took = time.monotonic() - start
        passed, failed = said.counts()
        fails = [line for _, line in said.fails]
        second: list[dict] = []
        ok = bool(said.summary) and code == 0 and failed == 0 and not fails
        # A second try only when every failure the runner counted belongs to a named file.
        if said.summary and code == 1 and failed > 0 and failed == len(fails):
            fails = []
            for name in sorted({name for name, _ in said.fails}):
                first = [line for n, line in said.fails if n == name]
                left = min(SECOND_LIMIT_S, GROUP_END_S - (time.monotonic() - start))
                if left <= 0:
                    fails += first + [f"(second try) {name}: no time left for it"]
                    continue
                log.write(f"=== second try: {name}\n")
                again, again_code = run_files([name], home.with_name(f"{home.name}_again_{Path(name).stem}"), log, left)
                if again.summary and again_code == 0 and again.counts()[1] == 0 and not again.fails:
                    second.append({"file": name, "first": first[0]})
                    passed += len(first)
                else:
                    fails += first + [f"(second try) {line}" for _, line in again.fails]
                    if not again.fails:
                        fails.append(f"(second try) {name}: exit {again_code}, {again.summary or 'UNFINISHED'}")
            ok = not fails
        elif not ok:
            # Something beside a file's own tests went wrong: show every FAIL line there is.
            fails += said.others
    (out / f"group{number}.json").write_text(json.dumps(
        {"files": files, "summary": said.summary, "exit": code, "ok": ok, "passed": passed, "fails": fails,
         "second": second, "seconds": round(took, 1), "total_seconds": round(time.monotonic() - start, 1),
         "times": {k: round(v, 2) for k, v in said.spent.items()}}), encoding="utf-8")
    print(f"group {number}: exit {code}, {took:.0f} s, {len(files)} files, {said.summary or 'UNFINISHED'}"
          f"{f', {len(second)} passed on second try' if second else ''}", flush=True)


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
    fails = [line for r in results for line in r["fails"]]
    second = [s for r in results for s in r["second"]]
    given = [f for r in results for f in r["files"]]
    seen = {f for r in results for f in r["times"]}
    asked = wanted()
    missing = sorted(set(asked) - set(given))
    silent = sorted(set(given) - seen)
    unfinished = [r for r in results if not r["summary"]]
    bad = [r for r in results if not r["ok"]]
    good = bool(results) and not (bad or missing or silent or len(given) != len(set(given)))
    subset = len(asked) < len(test_files())
    text = [f"## {'PASS' if good else 'FAIL'} {'SUBSET' if subset else 'FULL'}"
            f"{f', {len(second)} only on second try' if second else ''}",
            f"Commit: {os.environ.get('CI_SHA') or 'unknown'}",
            f"Files run: {len(seen)} of {len(asked)}{' asked for' if subset else ''}; PASS {sum(r['passed'] for r in results)} "
            f"FAIL {len(fails)}",
            f"Groups: {len(results)}, unfinished {len(unfinished)}, failed {len(bad)}; "
            f"slowest {max((r['total_seconds'] for r in results), default=0):.0f} s, "
            f"all together {sum(r['total_seconds'] for r in results):.0f} s"]
    if missing:
        text.append("Never started: " + ", ".join(missing))
    if silent:
        text.append("No result from: " + ", ".join(silent))
    text += ["- " + f[:400] for f in fails]
    if second:
        text.append(f"Passed on second try ({len(second)}), with the first failure:")
        text += ["- " + s["first"][:400] for s in second]
    times = {k: v for r in results for k, v in r["times"].items()}
    (folder / "ci_test_times.json").write_text(json.dumps(times, indent=0, sort_keys=True) + "\n", encoding="utf-8")
    (folder / "ci_report.txt").write_text("\n".join(text) + "\n", encoding="utf-8")
    print("\n".join(text))
    for s in second:  # shows on the run's own page, not only inside the report
        said = s["first"][:400].replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
        print(f"::warning::Passed only on second try: {said}")
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as f:
            f.write("\n\n".join(text) + "\n")
    return 0 if good else 1


if __name__ == "__main__":
    if sys.argv[1] == "plan":
        sys.exit(plan())
    if sys.argv[1] == "run":
        sys.exit(run(int(sys.argv[2]), int(sys.argv[3]), Path(sys.argv[4])))
    sys.exit(report(Path(sys.argv[2])))
