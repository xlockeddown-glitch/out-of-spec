# Out of Spec

Desktop (1920x1080, Steam/PC) chunky 3D voxel life-sim: satellite-linked remote farming/mining, indoor tarantula terrariums, satirical metrology. Godot 4.7, Forward+, GDScript.

## For AI agents

Read this before you start, and again before you open or merge a PR. It keeps long autonomous sessions on track. If a rule here disagrees with a doc it links to, the linked doc wins, except [`docs/workflow.md`](docs/workflow.md), which defers to this section.

The process (asking Ryan multiple-choice questions with a write-in, asking 2 to 4 other models and moderating their answers, the path from idea to merge, art uploads, progress updates) is in [`docs/workflow.md`](docs/workflow.md).

### Ground rules (every task)

- **Never invent specs.** Numbers come from `data/`, a cited source, or Ryan. If you need a value nobody has given, use a clearly marked placeholder and list it as an open question. Flag every assumption in the PR description.
- **Canon wins.** [`docs/canon.md`](docs/canon.md) says which design source wins. [`docs/decisions.md`](docs/decisions.md) logs Ryan's calls. Don't reopen a logged decision; ask instead.
- **Player-facing text follows NIST SP 811.** See [`docs/sp811.md`](docs/sp811.md). In GDScript, format numbers with `SP811`.
- **Screens follow [`docs/ui_kit.md`](docs/ui_kit.md), and people talk as in [`docs/voices.md`](docs/voices.md).**
- **Palette:** teal `#38E1C6` in tolerance, amber `#F5A623` guard band, red `#FF5A5F` only when something is truly out of tolerance, shadow `#1D222B`. Red is earned, and the semantic colors are the only glow colors (never plain paint). See [Status palette](docs/canon.md#status-palette) and [Voxel global rules](docs/art/voxel_models.md#global-rules).
- **Stay in scope.** One PR does one job. Write follow-ups down as open questions or follow-up PRs instead of folding them in.
- **Keep it co-op safe.** Online co-op for 2 to 4 players is in: host or join from the title screen or F7 ([PR #120](https://github.com/xlockeddown-glitch/out-of-spec/pull/120); [decision](docs/decisions.md#2026-11-22-co-op-is-the-goal-build-so-it-can-be-added)). Shared-state rules still apply:
  - Keep shared game state in the autoloads (`GameState`, `GameClock`) as plain data (numbers, strings, arrays, dictionaries, ids), never node references, so it can be saved and sent to a joining player. View-only state (camera, open menus, animation) stays local.
  - Change shared state only through `GameState` functions, so the host can run them for every player. Pass ids and plain values, not nodes or objects. UI and input call those functions and react to signals; they never write state fields directly.
  - Don't assume there is one player. Anything that belongs to a person (position, held item, skills) should be keyed by a player id. Credits stay one farm wallet, but rovers become a list (the farm can buy more), so key rover state by a rover id (as `GameState.rover_transforms` does) and don't add more single-rover state like `steering`; see Ryan's answers in the decision.
  - Keep randomness in seeded `RandomNumberGenerator`s owned by the simulation, never the global `randf()`, `shuffle()` or `pick_random()`. Use `GameState.rng` (seeded from `GameState.world_seed`) or give the object its own generator reseeded from the world seed, as `DriftingSensor.reseed()` does.
  - Drive the simulation from `GameClock` (`time_advanced`, `day_started`), not `_process` delta.
  - Calibration records name a player by `GameState.local_player_id`; `GameState.performer_name()` gives the name to show. `DriftingSensor` state saves with `to_dict()`/`apply_dict()` (all of it: `GameState.sensors_to_dict()`).
  - The whole farm saves with `GameState.farm_to_dict()`/`farm_from_dict()`, and `SaveGame` writes it to a file. List every new `GameState` variable in `SAVED_FIELDS`, `SAVED_LATER` or `NOT_SAVED`; a test fails until you do.
- **Design principles.** [`docs/design/DESIGN_PRINCIPLES.md`](docs/design/DESIGN_PRINCIPLES.md) collects the game's design rules. The file is pinned by `tools/check_principles_pin.py`; update the pin in the same PR as any approved change.
- **Ask when unsure.** Design calls, names and numbers are Ryan's to make. Ask as in [Asking Ryan](docs/workflow.md#1-asking-ryan): 2 to 4 choices plus a write-in, with "Ask other models first" offered on design calls. If reviewers disagree, ask Ryan.

### Shortcuts by task

| If you are working on... | Read first | Then check |
|---|---|---|
| Gameplay code (GDScript) | [Layout](#layout), [`docs/decisions.md`](docs/decisions.md) | `scripts/autoload/GameState.gd` holds live state; add or extend a test in `tests/` (the runner finds `test_*.gd` itself) |
| Scenes and world | [`assets/voxels/README.md`](assets/voxels/README.md) | Models go in `ModelSlot` swap points; rocks stay on `collision_layer = 5` so they block line of sight |
| Calibration, drift, audits | [Calibration intervals and audit rules](docs/decisions.md#2026-11-21-calibration-intervals-and-audit-rules-after-fables-week-3-review), [Instrument drift has two sources](docs/decisions.md#2026-11-21-instrument-drift-has-two-sources) | `scripts/metrology/`, `tests/test_drifting_sensor.gd`, `tests/test_playtest_loop.gd`, `tests/test_audit_engine.gd` |
| A new instrument or sensor | [Instrument drift has two sources](docs/decisions.md#2026-11-21-instrument-drift-has-two-sources), the [design spec](docs/design/equipment_skills_robots.md) | `data/sensor_drift_config.json` plus the sensor in `GameState`; give it a test |
| Test equipment, OIRM, skills, robots | [Design spec](docs/design/equipment_skills_robots.md), its [build order](docs/design/equipment_skills_robots.md#5-build-order-milestone-prs-decided) and [Ryan's decisions](docs/design/equipment_skills_robots.md#6-ryans-decisions-2026-11-22) | Work the milestones in order, one PR each. `[PLACEHOLDER]` numbers stay placeholders until Ryan sets them; `[CITED]` and `[VERIFY]` values need a data-sheet check before they ship. Log the §6 decisions in `docs/decisions.md` with milestone 1 |
| Game data and tuning numbers | [Data](#data), [Week 2 numbers](docs/decisions.md#2026-11-21-week-2-numbers-board-vs-data) | Tests read values from `data/`, so don't hardcode them. `null` means not set, never 0 |
| UI text, dialogue, dispatches | [`docs/sp811.md`](docs/sp811.md), [`docs/voices.md`](docs/voices.md) | `python tools/check_sp811.py`, `python tools/check_copy_and_ui.py` |
| Screens | [`docs/ui_kit.md`](docs/ui_kit.md) | `python tools/check_copy_and_ui.py` |
| Voxel art and models | [Voxel global rules](docs/art/voxel_models.md#global-rules), [`assets/voxels/README.md`](assets/voxels/README.md) | Edit `tools/voxgen/build_models.py` (layer grids in `tools/voxgen/sheets/`) and rebuild; commit `.glb`, `.glb.import` and `.vox` together. Glowing parts are objects named `emit_*`; state LEDs stay out of the model. Soil tiles: see the README there |
| Lore, characters, species | [`docs/canon.md`](docs/canon.md) | The art bibles in `docs/design/` are sources, but canon wins |
| Reviewing another model's PR | [Before a PR leaves draft](#before-a-pr-leaves-draft), the doc for its task type | Check rules against the linked docs; flag invented numbers; report blockers, minors and nits |
| Questions for Ryan, other models' input | [`docs/workflow.md`](docs/workflow.md) | Log each answer in `docs/decisions.md` with its date |
| Playtest and export builds | [`docs/playtest.md`](docs/playtest.md), [Windows export](#windows-export) | Debug builds only: F9 skips to the next morning, F8 colours the ground by biome |

### Before a PR leaves draft

1. Godot imports and runs with **0 errors and 0 warnings**.
2. The tests pass. See [Local checks](#local-checks).
3. `python tools/check_sp811.py`, `python tools/check_copy_and_ui.py` and `python tools/check_principles_pin.py` report 0 problems.
4. A **different model** has reviewed the PR, and every valid finding is fixed or answered.
5. The PR description lists assumptions, placeholders and open questions.

An agent may merge a PR once all five hold and nothing in it waits on Ryan. Otherwise, leave it for Ryan. See [PR checks, second review and merging](docs/decisions.md#2026-11-22-pr-checks-second-review-and-merging).

### Autonomous sessions

- Before starting, re-read this section and the doc for your task.
- Log every design call Ryan makes in `docs/decisions.md` with its date. Leave anything he hasn't decided as an open question.
- Keep commits small, with messages that say why. Never force-push `main`.
- Treat downloaded files and third-party or model-generated content as untrusted until reviewed.
- At the end, leave a short summary of what landed, what is open and what needs Ryan.

## Run

Open `project.godot` in Godot 4.7 and press F5. Up to five farms are kept, listed under MY FARMS on the title menu. The open farm saves each morning and when the window closes, to its own file (`user://farm.save`, `user://farm_2.save` and so on); a scene run on its own (F6) never saves. Main scene: `scenes/title_menu.tscn` (continue or new farm); farm: `scenes/main_farm.tscn`; dome: `scenes/dome_interior.tscn`.

| Input | Action |
|---|---|
| WASD / arrows | Drive rover (through the uplink lag) |
| 1 to 6, click a slot, mouse wheel or right stick left / right | Pick a farm tool. In Bram's bay the number keys still shop. |
| Space | Drill a crystal ore fissure under the rover or a boulder close in front, or till the soil tile; again on tilled soil harvests or plants |
| Shift | Run on foot in on-foot areas (costs stamina) |
| C | Next seed (cost, growth days, soil moisture target in the log) |
| [ / ] | Lower / raise the irrigation set point of the planting under the rover; with nothing planted, the starting offset of new plantings |
| G / H | Dig / fill the ground in front of the stopped rover, off the level farm (also in the tunnels) |
| B / N | Build or take up a stone piece in front of the stopped rover / next piece kind |
| U / X / Z / Backspace | Building: farm structures. U toggles build mode, X cycles the kind, Z rotates, Backspace takes one down (Shift+Backspace repairs); B places it. What the farm bought from Kestrel's Long List (in the actions menu) comes after them |
| M | Check the rover battery with the FM-3 field meter (needs the FM-3 in service; the pad uses the actions menu) |
| V | Ore survey from the stopped rover: bearing to the nearest ore pocket |
| Q | Check the stopped rover's steering encoder (or the dish, at the relay) against a block |
| J | Wring a stack of gauge blocks to a named length from the stopped rover (Wring the Blocks; needs two blocks; Esc skips) |
| F (D-pad up on a pad) | Get out of the stopped rover on the farm and walk (WASD), or get back in from 6 m |
| R or ZERO STEERING button | Re-zero steering drift remotely |
| E (A on a pad) | Use the picked tool. A nearby prompt comes first. Hands keeps the usual action. Seeds shows how many are prepaid. At a pad, bay, tunnel mouth or the catch cup: use it (field cal pad, enter or leave the tunnels, trade 6 crystal ore for wide treads, open the catch cup by the Sentinel) |
| 1, 2, 3, 4, 5, 6, 7, 8, 9 (in Bram's bay) | Buy Bram's Tier 1 standards in catalog order, once unlocked (press twice to confirm) |
| L (in Bram's bay) | Sell the harvest bin to Lin |
| L (in the tunnels) | Rover lights on or low (the Sentinel bolts from lights on). On the farm the headlights are automatic: on at night and in storms |
| T (in Bram's bay) | Robots panel |
| Y (in Bram's bay) | Bram re-torques the rover's wheel nuts, once they are due. While his quest "To the Click" is open, Torque to Spec plays first: hold Space, let go at the click line, Esc skips |
| \ | On foot: buy a fuel can at Bram's bay, or pour the one you carry into the rover beside you |
| = | On foot: put the fuel can on the rover's rack, or take it off |
| - | On foot beside a rover: dip the fuel tank for its true level |
| 0 | On foot beside a rover, after a dip: calibrate the fuel gauge |
| K | Skills panel |
| F6 | Pets panel at the farm or in the lab |
| I | Tool Roll (what you hold: tools, crops, blocks, supplies) |
| P | Character and tractor: name your character and pick its six parts (offered once on a new farm) |
| O | Quests panel |
| F7 | Co-op panel (host or see who is here) |
| Middle mouse (co-op, on the farm) | Show friends the spot under the pointer. LOOK HERE, HELP, WAIT and WAVE are also rows in the actions menu while a friend is in |
| F1 | Controls guide: every verb in plain English, grouped, with its key and its pad button. F1 or Esc closes it. On a pad: LB + RB, then CONTROLS |
| F2 | F2 or LB + RB opens the actions menu. HERE puts nearby actions first. Press A for the first one. With nothing nearby, END THE DAY comes first. F2, Esc or B closes it |
| PageUp / PageDown | Scroll the field phone's dispatch log (right stick up / down on a pad) |
| Esc | Close a panel |
| F9 (debug builds) | Skip to the next morning |
| F8 (debug builds) | Colour the ground by biome (press again to turn it off) |
| Home | Take out the field phone or put it away. The watch shows news by default. Click it to open the phone. To turn its pages without a mouse, pick PHONE: TURN PAGES in the actions menu: arrows or the left stick move, Esc or B gives the keys back |
| F11 | Open a playtest note. Enter saves, Esc or F11 cancels |
| F12 | Tag out an instrument: hang a DO NOT USE tag on it, or take the tag off. F12 or Esc goes back, then closes it |
| Tab, airlock, or ENTER DOME | Swap farm <-> dome |
| Click (dome) | Bench calibration, terrarium info, collect silk spool |
| F3 or INSTALL SILK SPOOL (phone) | Slot a spool into the relay (cuts uplink lag); a whole one may replace a damaged one |
| F4 or WRAP ENCODER (phone, on the farm) | Wrap the steering encoder with a terracotta spool, once the wrap is open |
| F5 or LOOM (phone) | Open the Loom, once it is unlocked |
| Comma / Period / Slash / Semicolon / Apostrophe (the `, . / ; '` keys) | Accept job offer 1 / 2 / 3 / 4 / 5 on the phone's board (each ACCEPT button names its key; offers 4 and 5 need their lab gates) |

The on-screen prompts name the key, or the Xbox button once you use a pad (read from the Input Map, so they follow it). The game tells you about F1 once when the farm opens.

Week 2 loop: dome hygrometer starts out of tolerance -> calibrate at the bench -> the spider webs (20 s) -> collect spool -> farm -> install spool -> lower lag.

## Layout

```
scenes/          playable scenes
scripts/         GDScript (autoload/, rover/, world/, camera/, ui/)
ui/              UI scenes (field phone HUD)
data/            JSON game data, loaded by the DataManager autoload
scripts/autoload/   DataManager, GameClock, GameState (live state across scenes), FarmCommands, CoopSession, SaveGame, SceneSwitcher
scripts/metrology/  DriftingSensor: shared instrument drift + guard-band status
scripts/dome/       dome interior + terrarium visuals
assets/voxels/   MagicaVoxel exports (Week 4)
docs/design/     concept blueprint, art bible, Week 2 board (ignored by Godot via docs/.gdignore)
docs/canon.md      which design source wins (merged art bibles)
docs/sp811.md      NIST SP 811 rules for player-facing text
docs/ui_kit.md     the two screen looks and the rules for every screen
docs/voices.md     how people talk, and how long a text may be
docs/decisions.md  design calls that shape code and data
docs/workflow.md   how we work: questions, other models, PR flow, updates
docs/art/          voxel model spec and art sources
docs/playtest.md   first playtest script
docs/design/equipment_skills_robots.md  test equipment, OIRM, skills, robots
tests/             headless tests (run_tests.gd finds test_*.gd)
tools/             gate.sh (the full test gate), check_sp811.py, check_copy_and_ui.py, voxgen/ (voxel model generator)
```

## Playtest notes (F11)

Press F11 to type a local note while the game keeps running. Enter saves it with the time, location and a screenshot when available. Esc or F11 cancels. Use **Open folder** in the box to find the daily Markdown files in `user://playtest_notes/` (Windows `%APPDATA%\Godot\app_userdata\Out of Spec\playtest_notes`).

## Playtest unlock

To visit every zone without grinding, launch with the user argument `--playtest`: `OutOfSpec.exe -- --playtest` (in the editor, add `--playtest` under Run > Main Run Args after a `--` separator). It raises the lab level to the top, grants the shuttle license, repairs every lift, buys the Aquifer pump, opens the Colony Mine gate and the zone consoles, and tops the wallet up to 1,000,000 credits. No quest or story beat is completed. The game then saves to `user://playtest.save` instead, so your real `user://farm.save` is never changed; the title screen's CONTINUE and NEW FARM use that file.

In a debug build, F10 applies the same unlock to whichever farm is open. That changes that farm's save, so use it on a copy. In co-op only the host's F10 does anything. Code: `scripts/autoload/PlaytestUnlock.gd`.

## Local checks

Before pushing: open the project in Godot 4.7 with no errors or warnings in Output, and run `python tools/check_sp811.py` (NIST SP 811 text rules, see `docs/sp811.md`), `python tools/check_copy_and_ui.py` and `python tools/check_principles_pin.py`.

Tests: `godot --headless --path . --script res://tests/run_tests.gd` (on Windows, use the `Godot_v4.7.2-stable_win64_console.exe` build so the command waits and returns the exit code). On a fresh clone, open the project once in the editor or run `godot --headless --path . --editor --import` first so Godot discovers the script classes.

Run `tools/prejoin.sh` before joining a batch. It checks the Godot import and runs the three Python checks without running tests.

**Full gate:** `tools/gate.sh` runs every check in one go, on Linux and in Git Bash on Windows: import, a boot check, all tests, and the SP 811 check. It needs bash, Python 3.9 or later and Godot 4.7: set `GODOT` to the Godot executable, or have `godot` on your PATH.

```bash
GODOT=/path/to/Godot_v4.7.2-stable_linux.x86_64 tools/gate.sh
GODOT="C:/Godot/Godot_v4.7.2-stable_win64_console.exe" tools/gate.sh --jobs=2
```

- The last lines give the full commit and `tree clean` or `N changed files`, then the result. Exit codes: `0` `GATE GREEN` (a full gate, all passed, clean tree); `1` `GATE RED` (something failed); `2` it could not start (for example, Godot not found); `3` `GATE INCOMPLETE` (a test run stopped before its `Tests:` line, or not every test file ran); `4` `SUBSET PASSED` (`--only` was used, so this is not a full gate); `5` `GATE PASSED ON A CHANGED TREE` (nothing failed, but tracked files, or new `.gd`, `.tscn`, `.tres`, `.json` or `.gdshader` files, differ from the commit, at the start or at the end). Other new files are counted but do not block.
- On Windows the gate waits before each test process until 4 GB of memory is free and fewer than two other test runs are going (it prints `waiting for memory`), and starts them 6 s apart. `--no-wait` turns that off, `--wait` turns it on elsewhere.
- The screen shows one line per step and the names of failing tests. The full output is in the log folder it names.
- Every run uses its own empty user data folder, never your saves.
- It splits the test files over up to 4 processes. Use `--jobs=<n>` to change that; `--jobs=1` runs all files in one process, in name order.
- `--only=<pattern>` runs only some test files, with the patterns below. It says that it is not a full gate, and does not replace one.

To run only some test files, add `-- --only=<pattern>`, for example `godot --headless --path . --script res://tests/run_tests.gd -- --only=gauge`. A pattern is a file name or part of one, or a glob on the whole name (`--only="test_belt_*.gd"`); separate several with commas or repeat the option. A pattern that matches no file, or an argument the runner does not know, fails the run. A subset run says so in its output and does not replace the full run.

To find tests that lean on each other, add `--shuffle=7` (any whole number) to run the files in a mixed order, or `--shuffle=reverse` for last name first. It runs in one process and takes about half an hour. The same word gives the same order again, and `--only` leaves files out without moving the rest. So when a file fails only in a mixed run, repeat that run with `--only=<half of the files before it>,<the file>` and keep halving until one is left. Mend that one: it must put back what it changed. `tools/gate.sh` never mixes.

## Data

`DataManager` loads each file in `data/` as-is. Arrays of `{ "id": ... }` objects are indexed by id (`get_record`, `get_records`); everything else is read by path (`get_value("instruments/hygrometer/max_permissible_error")`). Add new record sections to `RECORD_SECTIONS` in `scripts/autoload/DataManager.gd`.

## Windows export

Use Godot 4.7.2 Standard and install its matching export templates via **Editor > Manage Export Templates**. From the project root, with the Godot executable on your PATH (on Windows, use the `_console.exe` build so each command waits and reports errors):

```powershell
New-Item -ItemType Directory -Force build | Out-Null
godot --headless --import
godot --headless --export-release "Windows Desktop"
```

Run `build/OutOfSpec.exe`. The Windows x86_64 preset embeds the game pack and includes the runtime JSON tables. For the [18-minute playtest](docs/playtest.md), use `--export-debug` in place of `--export-release` to enable the F9 morning skip. Both commands write to the same output path.

## Where it is

Weeks 1 to 4 of the first vertical slice are in:

1. Week 1: greybox rover, field-phone HUD, LOS-based uplink lag, steering drift, tilling
2. Week 2: one terrarium, sensor drift, bench zeroing, silk harvest
3. Week 3: day clock, morning dispatches, drop-pod, first audit
4. Week 4: MagicaVoxel models, lighting, one colonist

The five milestones in the [equipment spec's build order](docs/design/equipment_skills_robots.md#5-build-order-milestone-prs-decided) are also in:

- M1 Calibration core (sensor registry, Tier 0 standards, TUR)
- M2 OIRM and traceability (certificates, courier, recall)
- M3 Equipment tiers and new sensors (Tier 1 through 3, and Kestrel)
- M4 Skills (XP and levels)
- M5 Utility robots (Trellis: build, job cards, calibrate, collect spool)

Later work now in, in short: [host-or-join co-op](https://github.com/xlockeddown-glitch/out-of-spec/pull/120) (title screen or F7; also [PR #116](https://github.com/xlockeddown-glitch/out-of-spec/pull/116), [PR #117](https://github.com/xlockeddown-glitch/out-of-spec/pull/117), [PR #118](https://github.com/xlockeddown-glitch/out-of-spec/pull/118)), an [upgradeable lab](https://github.com/xlockeddown-glitch/out-of-spec/pull/53), [paid calibration jobs](https://github.com/xlockeddown-glitch/out-of-spec/pull/49), [credibility and OIRM contracts](https://github.com/xlockeddown-glitch/out-of-spec/pull/47) (and a [second contract](https://github.com/xlockeddown-glitch/out-of-spec/pull/278)), [crops sold to Lin](https://github.com/xlockeddown-glitch/out-of-spec/pull/48), zones away from the farm (see [`docs/design/zones.md`](docs/design/zones.md); first landings: [lava tubes](https://github.com/xlockeddown-glitch/out-of-spec/pull/196), [the aquifer](https://github.com/xlockeddown-glitch/out-of-spec/pull/240), [the colony mine](https://github.com/xlockeddown-glitch/out-of-spec/pull/247), [ice caves](https://github.com/xlockeddown-glitch/out-of-spec/pull/251), [Phobos](https://github.com/xlockeddown-glitch/out-of-spec/pull/224) and [Deimos](https://github.com/xlockeddown-glitch/out-of-spec/pull/236), [Valles](https://github.com/xlockeddown-glitch/out-of-spec/pull/281), [Olympus](https://github.com/xlockeddown-glitch/out-of-spec/pull/283), [the polar caps](https://github.com/xlockeddown-glitch/out-of-spec/pull/313), [the belt](https://github.com/xlockeddown-glitch/out-of-spec/pull/322) and [the outer moons](https://github.com/xlockeddown-glitch/out-of-spec/pull/324)), [the Larder on Phobos](https://github.com/xlockeddown-glitch/out-of-spec/pull/335) ([PR #338](https://github.com/xlockeddown-glitch/out-of-spec/pull/338), [PR #340](https://github.com/xlockeddown-glitch/out-of-spec/pull/340)), and [the Loom](https://github.com/xlockeddown-glitch/out-of-spec/pull/339) ([PR #341](https://github.com/xlockeddown-glitch/out-of-spec/pull/341), [PR #342](https://github.com/xlockeddown-glitch/out-of-spec/pull/342)).
