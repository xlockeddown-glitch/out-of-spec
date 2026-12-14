"""Run one playtest round: pick cards, plan -> drive -> report, update ledger and rotation.

  python tools/playtest_pool/run_round.py [--n 4] [--cards a,b] [--seed N]
         [--godot PATH] [--dry-run] [--no-edit]

--dry-run uses the FakeRouter, skips the Godot driver (it needs a window), and writes
rotation state, ledger, history and any notes edits under the run folder instead of the repo.
"""
from __future__ import annotations

import argparse
import json
import os
import random
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cards as cardlib  # noqa: E402
import findings as findlib  # noqa: E402
import rotation  # noqa: E402
import router as routerlib  # noqa: E402

REPO = cardlib.REPO
RUNS_DIR = REPO / "playtest" / "runs"
DRIVER_TIMEOUT_S = 6 * 60
MAX_STEPS = 40
MAX_GAME_SECS = 150.0
MAX_HOLD = 10.0
MAX_WAIT = 30.0
DOS = ("hold", "press", "key", "click", "cmd", "wait", "shot", "state")
KINDS = ("bug", "confusion", "balance", "look", "suggestion")
SEVERITIES = ("high", "med", "low")


def input_actions(project_godot: Path = REPO / "project.godot") -> list[str]:
    names, in_input = [], False
    for line in project_godot.read_text(encoding="utf-8").splitlines():
        if line.startswith("["):
            in_input = line.strip() == "[input]"
        elif in_input:
            m = re.match(r"^([A-Za-z0-9_]+)=\{", line)
            if m:
                names.append(m.group(1))
    return names


def farm_command_names(path: Path = REPO / "scripts" / "autoload" / "FarmCommands.gd") -> list[str]:
    text = path.read_text(encoding="utf-8")
    m = re.search(r"const ACTIONS: Array\[StringName\] = \[(.*?)\n\]", text, re.S)
    return re.findall(r'&"([a-z0-9_]+)"', m.group(1)) if m else []


def validate_step(step, cmd_names: list[str]) -> str:
    """Python twin of tools/playtest_agent_steps.gd validate(); '' when fine."""
    if not isinstance(step, dict):
        return "step is not an object"
    what = step.get("do")
    if what not in DOS:
        return f"unknown do {what!r}"
    num = lambda v: isinstance(v, (int, float)) and not isinstance(v, bool)  # noqa: E731
    if what in ("hold", "press") and not (isinstance(step.get("action"), str) and step["action"]):
        return "needs an action name"
    if what in ("hold", "wait"):
        cap = MAX_HOLD if what == "hold" else MAX_WAIT
        if not num(step.get("secs")) or step["secs"] < 0:
            return "needs non-negative secs"
        if step["secs"] > cap:
            return f"secs over the cap {cap:.0f}"
    if what == "key" and not (isinstance(step.get("keycode"), str) and step["keycode"]):
        return "key needs a keycode"
    if what == "click" and not (num(step.get("x")) and num(step.get("y"))):
        return "click needs x and y"
    if what == "cmd":
        if step.get("name") not in cmd_names:
            return f"unknown cmd {step.get('name')!r}"
        if "args" in step and not isinstance(step["args"], list):
            return "cmd args must be an array"
    if what == "shot" and not (isinstance(step.get("name"), str) and re.fullmatch(r"[a-z0-9_]{1,40}", step["name"])):
        return "bad shot name"
    return ""


def clean_script(obj, cmd_names: list[str]) -> tuple[dict, list[str]]:
    """Drop invalid steps and apply the step/time caps. Returns (script, notes)."""
    notes: list[str] = []
    if not isinstance(obj, dict) or not isinstance(obj.get("steps"), list):
        return {"steps": []}, ["reply had no {\"steps\": [...]}"]
    steps, secs = [], 0.0
    for i, step in enumerate(obj["steps"]):
        why = validate_step(step, cmd_names)
        if why:
            notes.append(f"step {i} dropped: {why}")
            continue
        add = float(step.get("secs", 0)) if step["do"] in ("hold", "wait") else 0.0
        if len(steps) >= MAX_STEPS or secs + add > MAX_GAME_SECS:
            notes.append(f"steps from {i} dropped: over the step/time cap")
            break
        secs += add
        steps.append(step)
    return {"steps": steps}, notes


def write_guide(path: Path, actions: list[str], commands: list[str], start: str = "fresh") -> None:
    if start == "unlocked":
        start_text = (
            "This card's start state is **unlocked**. The driver passes `playtest`: "
            "1 000 000 credits, level 99, all zones open. Do not report that wealth or those open zones as a bug.\n"
        )
    else:
        start_text = (
            "This card's start state is **fresh**. The driver does not pass `playtest`: "
            "a new farm at the real starting credits, level and zones.\n"
        )
    path.write_text(
        "# Driver guide\n\n"
        "You plan a short action script; a Godot driver plays it in a windowed run and saves screenshots and state.\n"
        + start_text
        + "A new game may start ON FOOT, not in the rover. Check `on_foot` in the first snapshot; do not assume a rover.\n"
        "The rover must be stopped before `get_out_in` works: after a `hold` of `rover_forward` or `rover_reverse`, "
        "add a `wait` of about 2 s, then press `get_out_in`.\n"
        "A refused action (for example \"ROVER: Stop the rover first.\") shows up as a line in `hud_log_new` "
        "in the next snapshot, so take a `state` after anything that might be refused.\n\n"
        "## Harness limits\n\n"
        "These are limits of the driver, not bugs in the game. Do not report them as game bugs.\n"
        "- `SaveGame.farm_open` stays false, so nothing is ever saved. Anything that needs an open farm does nothing: "
        "co-op HOST THIS FARM, GO TO BED / ending the day, and saving. The line \"No farm is open.\" is this limit.\n"
        "- No gamepad. Pad-only checks are guesses.\n"
        "- No audio capture. You cannot hear the game; say what you could not hear.\n"
        "- One player only. Co-op cards check menus and wording, not a live session with a second player.\n\n"
        "## Script\n"
        'Reply with ONE fenced ```json block holding `{"steps": [...]}`. At most 40 steps and 150 s of hold/wait time.\n'
        "Steps (anything else is skipped and recorded as an error):\n"
        '- `{"do":"hold","action":"<InputMap action>","secs":S}`  S <= 10\n'
        '- `{"do":"press","action":"<InputMap action>"}`  (needed for get_out_in, interact, swap_scene, open_pause, inventory, build_mode)\n'
        '- `{"do":"key","keycode":"E"}`  (a physical key without an action)\n'
        '- `{"do":"click","x":X,"y":Y}`  (window coordinates)\n'
        '- `{"do":"cmd","name":"<FarmCommands action>","args":[...]}`  (the return value, refusals included, is recorded)\n'
        '- `{"do":"wait","secs":S}`  S <= 30\n'
        '- `{"do":"shot","name":"a_z0_9"}`  name is a-z 0-9 _ only; saved as <nn>_<name>.png\n'
        '- `{"do":"state"}`  snapshot: day, clock, credits, world_seed, on_foot, place, rover position, new phone lines (`phone_log_new`), new HUD log lines (`hud_log_new`: refusals and hints the player sees), harvest_bin, zones_unlocked, lab_xp\n'
        "A shot is taken automatically at the start and end.\n\n"
        "## After the run\n"
        "The folder holds result.json (steps, snapshots, all new phone and HUD log lines, fps samples, errors) and the PNGs. Read them. "
        "The driver rewrites result.json after every step. \"complete\" is false until the script finishes; a quit or crash leaves the partial file. "
        "\"ended_by\": \"game_quit\" means the game quit early. That can itself be a finding: which key quit the game.\n\n"
        "## InputMap actions\n" + ", ".join(f"`{a}`" for a in actions) + "\n\n"
        "## FarmCommands actions (for `cmd`)\n" + ", ".join(f"`{c}`" for c in commands) + "\n",
        encoding="utf-8",
        newline="\n",
    )


def phase1_prompt(card: dict) -> str:
    return (
        "PHASE 1 of 2: plan a playtest.\n"
        "You are a game playtester for 'Out of Spec' (a Mars farming/rover game). Your card is in card.md and the driver rules in GUIDE.md "
        "in this folder. Read both. Plan what to try in a single run, true to your card, then reply with ONE fenced ```json block "
        'holding {"steps": [...]} (at most 40 steps). Put the json block last.'
    )


def phase2_prompt(card: dict, ended_early: bool = False, step_n: int | None = None, ended_by: str = "") -> str:
    early = ""
    if ended_early:
        how = f' It records "ended_by": "{ended_by}".' if ended_by else ""
        early = (
            f"The run ended early after step {step_n}: result.json has \"complete\": false.{how} "
            "That itself may be a finding: which key quit the game. "
        )
    return (
        "PHASE 2 of 2: report.\n"
        "The driver ran your script. This folder now holds result.json and the screenshots (PNG files); read result.json and look at the images "
        "if you can. "
        + early
        + "Do not report harness limits from GUIDE.md as game bugs (no save, no open farm, no gamepad, no audio capture, one player only). "
        "Report only what the run showed; mark guesses as guesses. Reply with ONE fenced ```json block, last in your reply:\n"
        '{"findings":[{"kind":"bug|confusion|balance|look|suggestion","title":"...","detail":"...","evidence":["file names from this folder"],'
        '"severity":"high|med|low"}], "notes":"<your new Learned notes for your card: at most 1500 characters, plain lines, no headings, '
        'or empty to leave them as they are>"}\n'
        "Your card's locked core cannot be changed; only the notes can."
    )


def clean_findings(obj) -> tuple[list[dict], str | None]:
    out: list[dict] = []
    if not isinstance(obj, dict):
        return out, None
    for f in obj.get("findings", []) if isinstance(obj.get("findings"), list) else []:
        if not isinstance(f, dict) or not str(f.get("title", "")).strip():
            continue
        kind = f.get("kind") if f.get("kind") in KINDS else "suggestion"
        sev = f.get("severity") if f.get("severity") in SEVERITIES else "low"
        ev = f.get("evidence", [])
        out.append(
            {
                "kind": kind,
                "title": str(f["title"]).strip()[:200],
                "detail": str(f.get("detail", "")).strip()[:2000],
                "evidence": [str(e) for e in ev] if isinstance(ev, list) else [],
                "severity": sev,
            }
        )
    notes = obj.get("notes")
    return out, (notes if isinstance(notes, str) and notes.strip() else None)


def driver_command(godot: str, script_path: Path, out_dir: Path, seed: int | None, playtest: bool) -> list[str]:
    """Argv for the Godot driver. `playtest` (everything unlocked) is only for start: unlocked."""
    cmd = [
        godot,
        "--path",
        str(REPO),
        "--script",
        "res://tools/playtest_agent.gd",
        "--",
        f"script={script_path}",
        f"out={out_dir}",
    ]
    if playtest:
        cmd.append("playtest")
    if seed is not None:
        cmd.append(f"seed={seed}")
    return cmd


def early_end(result: dict | None) -> tuple[bool, int]:
    """(True, last step index) when result.json exists but complete is false.

    The index is the last recorded step's `i`, or 0 when no step was recorded.
    A result with no `complete` key (a dry run, or an older file) is not an early end.
    """
    if not isinstance(result, dict) or result.get("complete") is not False:
        return False, 0
    steps = result.get("steps")
    if isinstance(steps, list) and steps and isinstance(steps[-1], dict):
        i = steps[-1].get("i")
        if isinstance(i, int) and not isinstance(i, bool):
            return True, i
        return True, max(len(steps) - 1, 0)
    return True, 0


def load_result(out_dir: Path) -> dict | None:
    path = Path(out_dir) / "result.json"
    if not path.is_file():
        return None
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return None
    return data if isinstance(data, dict) else None


def run_driver(godot: str, script_path: Path, out_dir: Path, seed: int | None, playtest: bool, log) -> bool:
    cmd = driver_command(godot, script_path, out_dir, seed, playtest)
    try:
        proc = subprocess.run(cmd, capture_output=True, text=True, timeout=DRIVER_TIMEOUT_S, cwd=REPO)
    except (subprocess.TimeoutExpired, OSError) as e:
        log(f"  driver failed: {e}")
        return False
    (out_dir / "driver.log").write_text((proc.stdout or "") + (proc.stderr or ""), encoding="utf-8", errors="replace")
    if proc.returncode != 0:
        log(f"  driver exit {proc.returncode} (see driver.log)")
    return proc.returncode == 0 and (out_dir / "result.json").exists()


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--n", type=int, default=4)
    ap.add_argument("--cards", default="")
    ap.add_argument("--seed", type=int, default=None)
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--no-edit", action="store_true")
    ap.add_argument("--timeout-min", type=float, default=20.0, help="router job timeout")
    args = ap.parse_args(argv)
    log = lambda s: print(s, flush=True)  # noqa: E731

    pool = cardlib.load_all()
    bad = {c["id"]: p for c in pool if (p := cardlib.validate(c))}
    if bad:
        log(f"invalid cards: {bad}")
        return 2
    state_path = rotation.STATE_PATH
    state = rotation.load_state(state_path)
    round_no = state["round"] + 1
    run_id = f"r{round_no}_{time.strftime('%Y%m%d-%H%M%S')}"
    run_dir = RUNS_DIR / run_id
    run_dir.mkdir(parents=True, exist_ok=True)
    (RUNS_DIR / ".gitignore").write_text("*\n!.gitignore\n", encoding="utf-8", newline="\n")

    history_dir = cardlib.CARDS_DIR / "history"
    findings_dir = findlib.FINDINGS_DIR
    cards_root = cardlib.CARDS_DIR
    if args.dry_run:
        sandbox = run_dir / "_dry"
        state_path = sandbox / "rotation_state.json"
        history_dir = sandbox / "history"
        findings_dir = sandbox / "findings"
        cards_root = sandbox / "cards"
        cards_root.mkdir(parents=True, exist_ok=True)
        client = routerlib.FakeRouter()
        log("dry run: FakeRouter, no driver, writes go under " + str(sandbox))
    else:
        client = routerlib.Router(timeout_s=args.timeout_min * 60)

    by_id = {c["id"]: c for c in pool}
    if args.cards:
        wanted = [x.strip() for x in args.cards.split(",") if x.strip()]
        missing = [w for w in wanted if w not in by_id]
        if missing:
            log(f"unknown cards: {missing}")
            return 2
        picked = [by_id[w] for w in wanted]
    else:
        picked = rotation.pick(pool, state, args.n, random.Random())
    log(f"round {round_no} ({run_id}): " + ", ".join(c["id"] for c in picked))

    actions, commands = input_actions(), farm_command_names()
    per_card: dict[str, dict] = {}
    for card in picked:
        cid, model = card["id"], card["meta"]["model"]
        work = run_dir / cid
        work.mkdir(parents=True, exist_ok=True)
        card_copy = cards_root / f"{cid}.md"
        if args.dry_run:
            shutil.copyfile(card["path"], card_copy)
        (work / "card.md").write_text(card["text"], encoding="utf-8", newline="\n")
        start = cardlib.start_mode(card)
        write_guide(work / "GUIDE.md", actions, commands, start)
        log(f"- {cid} [{model}] start={start}")
        info = {"model": model, "findings": []}
        per_card[cid] = info
        ended_early, step_n, ended_by = False, 0, ""
        try:
            reply = client.ask(model, work, phase1_prompt(card))
            script, notes = clean_script(routerlib.extract_json(reply), commands)
            for n in notes:
                log("  " + n)
            script_path = work / "script.json"
            script_path.write_text(json.dumps(script, indent=2), encoding="utf-8", newline="\n")
            if args.dry_run:
                (work / "result.json").write_text(json.dumps({"ok": False, "dry_run": True, "steps": [], "screenshots": []}), encoding="utf-8")
                log("  driver skipped (dry run)")
            elif not script["steps"]:
                log("  no usable steps; skipping the driver")
            else:
                finished = run_driver(args.godot, script_path, work, args.seed, start == "unlocked", log)
                result = load_result(work)
                ended_early, step_n = early_end(result)
                if ended_early:
                    ended_by = str((result or {}).get("ended_by", "") or "")
                    log(f"  driver ended early after step {step_n}")
                elif not finished:
                    log("  driver did not complete; reporting on what exists")
            reply2 = client.ask(model, work, phase2_prompt(card, ended_early, step_n, ended_by))
        except routerlib.RouterError as e:
            log(f"  router failure: {e}")
            continue
        found, new_notes = clean_findings(routerlib.extract_json(reply2))
        info["findings"] = found
        log(f"  {len(found)} findings")
        if new_notes is not None and not args.no_edit:
            try:
                diff = cardlib.apply_notes_edit(card_copy if args.dry_run else card["path"], new_notes, run_id, history_dir)
                log(f"  notes updated ({diff.name})")
            except cardlib.CardError as e:
                log(f"  notes edit rejected: {e}")

    merged = findlib.add_round(round_no, run_id, per_card, findings_dir)
    rotation.record(state, [c["id"] for c in picked])
    rotation.save_state(state, state_path)
    log(f"round {round_no} done: {sum(len(i['findings']) for i in per_card.values())} findings, {len(merged)} merged -> {findings_dir / f'round_{round_no}.md'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
