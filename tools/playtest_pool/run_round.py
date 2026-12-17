"""Run one playtest round: pick cards, plan -> drive -> report, update ledger and rotation.

  python tools/playtest_pool/run_round.py [--n 4] [--cards a,b] [--seed N]
         [--godot PATH] [--dry-run] [--no-edit]

--dry-run uses the FakeRouter, skips the Godot driver (it needs a window), and writes
rotation state, ledger, history and any notes edits under the run folder instead of the repo.

Each driver run gets its own user folder (<card folder>/u, passed as user_root=) through a
copied environment (APPDATA/LOCALAPPDATA, elsewhere also HOME and XDG_*), so it plays a real,
saving farm without touching the player's own save. The real user folder is only listed,
before and after, and the result goes to isolation.json and the log.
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
MAX_BUTTON_TEXT = 60
MAX_HOLD_ACTIONS = 4
DOS = ("hold", "press", "key", "click", "button", "cmd", "wait", "shot", "state")
GAME_NAME = "Out of Spec"  # project.godot config/name: the user folder's name
# Each card's driver run gets its own user folder, `<card run folder>/u`. Short names on
# purpose: Windows paths have a length limit and the shader cache nests deep.
USER_ROOT_NAME = "u"
SHADER_CACHE_NAMES = ("shader_cache",)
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
    if what == "hold" and "actions" in step:
        acts = step["actions"]
        if "action" in step:
            return "give action or actions, not both"
        if not (isinstance(acts, list) and 1 <= len(acts) <= MAX_HOLD_ACTIONS and all(isinstance(a, str) and a for a in acts)):
            return f"actions must be 1-{MAX_HOLD_ACTIONS} action names"
    elif what in ("hold", "press") and not (isinstance(step.get("action"), str) and step["action"]):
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
    if what == "button":
        text = step.get("text")
        if not (isinstance(text, str) and text.strip()):
            return "button needs its text"
        if len(text) > MAX_BUTTON_TEXT:
            return "button text too long"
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
        "The driver starts a real NEW GAME (as the title menu does) in a throwaway save folder made for this run, "
        "so the farm is open: the game saves, you can host, and you can go to bed. "
        "The character picker that a real NEW GAME opens is skipped.\n"
        + start_text
        + "\n## The start: earn the tractor\n\n"
        "Every new farm (fresh or unlocked) starts with the tractor job. You start ON FOOT beside the parked rover, "
        "and the rover is LOCKED until the job is done: `get_out_in` then says \"The tractor won't start - it needs a part\". "
        "That lock is the game's design, not a bug. The HUD hint line names the current step. The steps:\n"
        "1. Walk about 5 m. On foot, W/A/S/D are the same actions as driving: `rover_forward`, `rover_reverse`, "
        "`rover_steer_left`, `rover_steer_right`.\n"
        "2. Run to the field cal pad: hold `walk_run` together with a walk action, for example "
        "`{\"do\":\"hold\",\"actions\":[\"rover_forward\",\"walk_run\"],\"secs\":4}`; at least 5 m of it must be running.\n"
        "3. Press `interact` at the field cal pad to pick up the drive coupling.\n"
        "4. Press `inventory` to check it.\n"
        "5. Press `interact` within about 6 m of the rover to fit the part.\n"
        "6. Press `get_out_in` to get in. Then the rover drives.\n"
        "Check `on_foot` in the first snapshot; do not assume a rover.\n"
        "The rover must be stopped before `get_out_in` works: after a `hold` of `rover_forward` or `rover_reverse`, "
        "add a `wait` of about 2 s, then press `get_out_in`.\n"
        "A refused action (for example \"ROVER: Stop the rover first.\") shows up as a line in `hud_log_new` "
        "in the next snapshot, so take a `state` after anything that might be refused.\n\n"
        "## Hosting, sleeping and saving\n\n"
        "- Host: press `open_coop` (F7) to open the co-op panel, then `{\"do\":\"button\",\"text\":\"HOST THIS FARM\"}`. "
        "The panel then shows the address and STOP HOSTING. Press `open_coop` again to close the panel. "
        "Snapshots show `hosting`.\n"
        "- Sleep: `{\"do\":\"cmd\",\"name\":\"go_to_bed\"}`, or the GO TO BED button in the same panel. "
        "Alone, the day ends at once and the next morning starts; beds work on the farm only (not the dome or the tunnels).\n"
        "- Save: the game saves itself each morning (so after sleeping) and when the window is closed. "
        "Snapshots show `farm_open`, `save_exists` and `save_mtime` (unix seconds, 0 when there is no save).\n\n"
        "## Harness limits\n\n"
        "These are limits of the driver, not bugs in the game. Do not report them as game bugs.\n"
        "- Each run starts with cold shader caches. One short FPS dip early in the run is expected and should be excluded from findings.\n"
        "- No gamepad. Pad-only checks are guesses.\n"
        "- No audio capture. You cannot hear the game; say what you could not hear.\n"
        "- One player only. You can host, but nobody can join: co-op cards check the host side, menus and wording, "
        "not a live session with a second player.\n"
        "- Learned notes written before this change may describe old limits (\"No farm is open.\", "
        "an empty Quests panel on Day 1, hosting or sleeping not working). Those are out of date: this guide wins.\n\n"
        "## Script\n"
        'Reply with ONE fenced ```json block holding `{"steps": [...]}`. At most 40 steps and 150 s of hold/wait time.\n'
        "Steps (anything else is skipped and recorded as an error):\n"
        '- `{"do":"hold","action":"<InputMap action>","secs":S}`  S <= 10; or `"actions":["a","b"]` (up to 4) to hold several at once\n'
        '- `{"do":"press","action":"<InputMap action>"}`  (needed for get_out_in, interact, swap_scene, open_pause, inventory, open_coop, build_mode)\n'
        '- `{"do":"key","keycode":"E"}`  (a physical key without an action)\n'
        '- `{"do":"click","x":X,"y":Y}`  (window coordinates)\n'
        '- `{"do":"button","text":"HOST THIS FARM"}`  presses the visible, enabled on-screen button with that text '
        "(case does not matter); refused when there is none\n"
        '- `{"do":"cmd","name":"<FarmCommands action>","args":[...]}`  (the return value, refusals included, is recorded)\n'
        '- `{"do":"wait","secs":S}`  S <= 30\n'
        '- `{"do":"shot","name":"a_z0_9"}`  name is a-z 0-9 _ only; saved as <nn>_<name>.png\n'
        '- `{"do":"state"}`  snapshot: day, clock, credits, world_seed, on_foot, place, rover position, new phone lines (`phone_log_new`), new HUD log lines (`hud_log_new`: refusals and hints the player sees), harvest_bin, zones_unlocked, lab_xp, farm_open, hosting, save_exists, save_mtime\n'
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
        + "The run played a real open farm in a throwaway save folder: hosting, sleeping and saving work, so if one of them failed, "
        "that is a finding. Do not report harness limits from GUIDE.md as game bugs (no gamepad, no audio capture, one player only: "
        "you can host but nobody can join). The rover locked until the tractor job is done is the game's design. "
        "Learned notes from before may describe old limits (\"No farm is open.\", an empty Quests panel on Day 1); GUIDE.md wins. "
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


def driver_command(
    godot: str, script_path: Path, out_dir: Path, seed: int | None, playtest: bool, user_root: Path | None = None
) -> list[str]:
    """Argv for the Godot driver. `playtest` (everything unlocked) is only for start: unlocked.
    `user_root` is the run's own user folder; the driver refuses to play without it."""
    cmd = [
        godot,
        "--path",
        str(REPO),
        "--script",
        "res://tools/playtest_agent.gd",
        "--",
        f"script={script_path}",
    ]
    if user_root is not None:
        cmd.append(f"user_root={Path(user_root).resolve()}")
    cmd.append(f"out={out_dir}")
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


def isolated_env(user_root: Path, base=None, windows: bool | None = None) -> dict:
    """A copy of `base` (os.environ by default) whose user/data/cache folders all point
    inside `user_root`, so Godot's user:// is the run's own folder. `base` is never changed."""
    env = dict(os.environ if base is None else base)
    root = Path(user_root).resolve()
    windows = os.name == "nt" if windows is None else windows
    env["APPDATA"] = str(root / "r")
    env["LOCALAPPDATA"] = str(root / "l")
    if not windows:
        env["HOME"] = str(root / "h")
        env["XDG_DATA_HOME"] = str(root / "d")
        env["XDG_CONFIG_HOME"] = str(root / "c")
        env["XDG_CACHE_HOME"] = str(root / "k")
    for key in ("APPDATA", "LOCALAPPDATA", "HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
        if key in env and env[key].startswith(str(root)):
            Path(env[key]).mkdir(parents=True, exist_ok=True)
    return env


def real_user_dir(env=None, platform: str | None = None) -> Path | None:
    """The player's real Out of Spec user folder (user://) for this machine; None when the
    environment does not say where it is. Only ever read, never written."""
    env = os.environ if env is None else env
    platform = sys.platform if platform is None else platform
    if platform.startswith("win"):
        base = env.get("APPDATA")
        return Path(base) / "Godot" / "app_userdata" / GAME_NAME if base else None
    if platform == "darwin":
        home = env.get("HOME")
        return Path(home) / "Library" / "Application Support" / "Godot" / "app_userdata" / GAME_NAME if home else None
    data = env.get("XDG_DATA_HOME") or (str(Path(env["HOME"]) / ".local" / "share") if env.get("HOME") else "")
    return Path(data) / "godot" / "app_userdata" / GAME_NAME if data else None


def filesystem_path(resolved: Path) -> Path:
    """Use the extended-length spelling of a resolved path on Windows."""
    if os.name != "nt":
        return resolved
    path = str(resolved)
    if path.startswith("\\\\?\\"):
        return resolved
    if path.startswith("\\\\"):
        return Path("\\\\?\\UNC\\" + path[2:])
    return Path("\\\\?\\" + path)


def folder_listing(folder: Path | None) -> dict[str, list[int]]:
    """{relative path: [size, mtime_ns]} of every file under `folder`; {} when it is missing.
    Read-only: only stats files."""
    out: dict[str, list[int]] = {}
    if folder is None:
        return out
    folder = Path(folder)
    if os.name == "nt":
        folder = filesystem_path(folder.resolve())
    if not folder.is_dir():
        return out
    for dirpath, _dirs, files in os.walk(folder):
        for name in files:
            path = Path(dirpath) / name
            try:
                st = path.stat()
            except OSError:
                continue  # gone between the walk and the stat
            out[path.relative_to(folder).as_posix()] = [st.st_size, st.st_mtime_ns]
    return out


def listing_changes(before: dict, after: dict) -> dict[str, list[str]]:
    return {
        "changed": sorted(k for k in before if k in after and list(before[k]) != list(after[k])),
        "added": sorted(k for k in after if k not in before),
        "removed": sorted(k for k in before if k not in after),
    }


def remove_shader_cache(user_root: Path, log) -> None:
    """Deletes the shader cache folders under the run's own `user_root` (never outside it).
    The save and settings files stay for inspection. A failed delete is only logged."""
    root = filesystem_path(Path(user_root).absolute())
    if root.is_symlink() or root.is_junction() or not root.is_dir():
        return
    root = filesystem_path(root.resolve())
    found: list[Path] = []
    for dirpath, dirs, _files in os.walk(root):
        parent = Path(dirpath)
        for name in list(dirs):
            path = parent / name
            is_cache = name in SHADER_CACHE_NAMES or (
                name == "vulkan" and parent.name == GAME_NAME and parent.parent.name == "app_userdata"
            )
            if path.is_symlink() or path.is_junction():
                dirs.remove(name)
            elif is_cache:
                found.append(path)
                dirs.remove(name)
    for path in found:
        try:
            real = filesystem_path(path.resolve())
            if path.is_symlink() or path.is_junction() or not real.is_relative_to(root) or real == root:
                log(f"  shader cache not deleted (linked or outside the run folder): {path}")
                continue
            shutil.rmtree(real)
        except OSError as e:
            log(f"  could not delete shader cache {path}: {e}")


def check_real_user_dir(before: dict | None, real_dir: Path | None, out_dir: Path, log) -> dict:
    """Writes isolation.json and logs changes or why the real folder could not be checked."""
    checked = before is not None and real_dir is not None
    changes = listing_changes(before, folder_listing(real_dir)) if checked else listing_changes({}, {})
    unchanged = not any(changes.values()) if checked else None
    record = {"real_user_dir": str(real_dir) if real_dir else None, "checked": checked, "unchanged": unchanged, **changes}
    if not checked:
        record["reason"] = (
            "the parent environment does not identify the real user folder"
            if real_dir is None else "the parent environment points to a user folder inside this run's u folder"
        )
    try:
        (Path(out_dir) / "isolation.json").write_text(json.dumps(record, indent=2), encoding="utf-8", newline="\n")
    except OSError as e:
        log(f"  could not write isolation.json: {e}")
    if not checked:
        log(f"  WARNING: real user folder isolation was not checked: {record['reason']}")
    elif unchanged:
        log("  real user folder unchanged")
    else:
        names = ", ".join(
            f"{what} {name}" for what in ("changed", "added", "removed") for name in changes[what]
        )
        log("  " + "!" * 60)
        log(f"  WARNING: the real {GAME_NAME} user folder changed during this run ({real_dir}): {names}")
        log("  (if you were playing at the same time this may be you; otherwise the isolation failed)")
        log("  " + "!" * 60)
    return record


def run_driver(godot: str, script_path: Path, out_dir: Path, seed: int | None, playtest: bool, log) -> bool:
    """Runs the driver with its own user folder (`out_dir/u`), watching the real one."""
    out_dir = Path(out_dir)
    user_root = out_dir / USER_ROOT_NAME
    try:
        if user_root.is_symlink() or user_root.is_junction():
            log(f"  driver refused: user root is a linked folder: {user_root}")
            return False
        user_root = user_root.resolve()
        io_root = filesystem_path(user_root)
        io_root.mkdir(parents=True, exist_ok=True)
        if next(io_root.iterdir(), None) is not None:
            log(f"  driver refused: user root is not empty: {user_root}")
            return False
    except OSError as e:
        log(f"  driver refused: could not prepare user root {user_root}: {e}")
        return False
    real_dir = real_user_dir()
    before = None
    if real_dir is not None and not real_dir.resolve().is_relative_to(user_root):
        before = folder_listing(real_dir)
    cmd = driver_command(godot, script_path, out_dir, seed, playtest, user_root)
    try:
        try:
            proc = subprocess.run(
                cmd, capture_output=True, text=True, timeout=DRIVER_TIMEOUT_S, cwd=REPO, env=isolated_env(user_root)
            )
        except (subprocess.TimeoutExpired, OSError) as e:
            log(f"  driver failed: {e}")
            return False
        (out_dir / "driver.log").write_text((proc.stdout or "") + (proc.stderr or ""), encoding="utf-8", errors="replace")
        if proc.returncode != 0:
            log(f"  driver exit {proc.returncode} (see driver.log)")
        return proc.returncode == 0 and (out_dir / "result.json").exists()
    finally:
        check_real_user_dir(before, real_dir, out_dir, log)
        remove_shader_cache(user_root, log)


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
        pick_info = None
    else:
        picked, pick_info = rotation.pick_with_info(pool, state, args.n, random.Random())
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
    rotation.record(
        state,
        [c["id"] for c in picked],
        {c["id"]: c["meta"].get("model", "") for c in picked},
        pick_info,
        by_hand=pick_info is None,
    )
    for line in rotation.forced_lines(state["log"][-1]):
        log("rotation: " + line)
    rotation.save_state(state, state_path)
    log(f"round {round_no} done: {sum(len(i['findings']) for i in per_card.values())} findings, {len(merged)} merged -> {findings_dir / f'round_{round_no}.md'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
