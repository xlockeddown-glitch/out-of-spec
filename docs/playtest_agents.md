# Playtester agents

A pool of about 24 model-driven playtester **cards**. Each round plays 4-5 of them. Their
findings are merged into one ledger that a later slice turns into bug-fix work.
**Agent reports add to Ryan's own playtests; they do not replace them.**

## How an agent plays

For each picked card, in its own folder `playtest/runs/<run_id>/<card_id>/` (git-ignored):

1. **Plan.** The card's model gets `card.md` and `GUIDE.md` (the step schema, the InputMap
   action names and the FarmCommands action names, read from the repo) and replies with a
   JSON action script, at most 40 steps and 150 s of game time.
2. **Drive.** `tools/playtest_agent.gd` plays the script in a windowed Godot run with its own
   throwaway user folder (see below). It starts a real new game the way the title menu's NEW
   GAME does (`SaveGame.start_new()`, the clock unpaused, the character picker skipped), so the
   farm is open, it saves, and hosting and sleeping work. `seed=N` rebuilds that new farm from
   seed N and saves it again. The farm is the tree's current scene; the game may change scene
   on its own and the driver follows. It takes screenshots and state snapshots, and an fps
   sample each second. It rewrites `result.json` after every step, with
   `"complete": false` until the script finishes (`"ok"` matches that), then `true`. A quit or
   crash leaves the partial file. A clean quit also sets `"ended_by": "game_quit"`. `run_round`
   still runs phase 2 in that case, and logs `driver ended early after step N`.
   The player may start **on foot**; no card or script may assume the rover. The first
   snapshot carries `on_foot`. Each snapshot holds `day`, `clock`, `credits`, `world_seed`,
   `on_foot`, `place`, `scene`, `rover_position`, `farm_open`, `hosting`, `save_exists`,
   `save_mtime` (the save file's modified time, 0 when there is none), `phone_log_new` (phone lines since the last
   snapshot), `hud_log_new` (HUD log lines since the last snapshot: most refusals the player
   sees, such as "ROVER: Stop the rover first.", land here; null when the HUD is not found),
   `harvest_bin`, `zones_unlocked` and `lab_xp`. `result.json` also lists every new line of
   the run in top-level `phone_log_new` and `hud_log_new`. The rover must be stopped before
   `get_out_in` works (wait about 2 s after a `hold` of `rover_forward` or `rover_reverse`).
3. **Report.** The same model reads `result.json` and the PNGs and replies with findings
   (`bug|confusion|balance|look|suggestion`, severity, evidence files) and, optionally, new
   learned notes for its own card.

### Own user folder per run

The real `%APPDATA%/Godot/app_userdata/Out of Spec` folder (your own save) must never be touched
by a playtest. `run_round` gives each card's driver run an empty folder `<card folder>/u` and runs
Godot with a copied environment (its own `os.environ` is never changed): `APPDATA=u/r` and
`LOCALAPPDATA=u/l`; on Linux and macOS also `HOME=u/h`, `XDG_DATA_HOME=u/d`,
`XDG_CONFIG_HOME=u/c` and `XDG_CACHE_HOME=u/k`. It passes `user_root=<abs u>` to the driver.
Before it opens, creates or saves any farm, the driver checks that `OS.get_user_data_dir()` is
inside `user_root`. It normalises slashes, ignores case on Windows and requires a whole-folder
match. It refuses any `..` segment, drive-relative paths such as `C:foo`, and roots with fewer
than two folder segments below the drive, share or `/`. The check does not resolve links.
On refusal the driver prints why and exits 1 without creating a save, output folder or result.
If `u` already contains files or cannot be prepared, the runner logs a driver failure for that
card and continues the round.

`run_round` lists the real user folder (path, size, modified time) before and after each run and
writes `isolation.json` in the card folder (`checked`, `unchanged`, `changed`, `added`, `removed`).
A change triggers a warning naming the files. If the real folder is unknown or the parent
environment points inside this run's `u`, the runner logs a warning and records
`"checked": false`, `"unchanged": null` and a reason.
Each run starts with cold shader caches. One short FPS dip early in a run is expected and
should be excluded from findings. Afterwards the runner deletes `shader_cache` folders and
the `vulkan` pipeline cache directly under `app_userdata/Out of Spec/` inside `u`. Cleanup
skips symlinks and junctions and logs failed deletions. The save stays in
`u/r/Godot/app_userdata/Out of Spec/` for inspection on Windows. `--dry-run` skips the driver
and these checks.

Run the driver by hand (Windows PowerShell; `$u` is any empty folder):

```
$u = "C:\temp\oos_run\u"; $env:APPDATA = "$u\r"; $env:LOCALAPPDATA = "$u\l"
godot --path . --script res://tools/playtest_agent.gd -- script=<abs .json> user_root=$u out=<abs dir> [seed=N] [playtest]
```

Set those two variables in that PowerShell window only (or open a new one afterwards): every
Godot started from it uses the throwaway folder. Bash (Linux, macOS, or Git Bash on Windows):

```
u=/tmp/oos_run/u; mkdir -p "$u"/{r,l,h,d,c,k}
APPDATA="$u/r" LOCALAPPDATA="$u/l" HOME="$u/h" XDG_DATA_HOME="$u/d" XDG_CONFIG_HOME="$u/c" XDG_CACHE_HOME="$u/k" \
  godot --path . --script res://tools/playtest_agent.gd -- script=<abs .json> user_root="$u" out=<abs dir> [seed=N] [playtest]
```

(Git Bash on Windows needs `user_root` as a Windows path, e.g. `user_root="$(cygpath -w "$u")"`.)
`playtest` is the unlocked start (1 000 000 credits, level 99, all zones). `run_round` passes it
only for cards with `start: unlocked`. Other cards start fresh and the argument is omitted.
Step kinds: `hold` (one `action`, or `actions`: 1-4 held together, e.g. `rover_forward` with
`walk_run` to run), `press`, `key`, `click`, `button` (presses the visible, enabled button whose
text matches, case ignored, e.g. `HOST THIS FARM`), `cmd` (a `FarmCommands.ACTIONS` name),
`wait`, `shot`, `state`. Invalid steps are recorded as errors and skipped. It refuses a headless run.

### The start: the tractor job

A fresh card starts like a new player: on foot beside the rover, with the rover **LOCKED**
("The tractor won't start - it needs a part") until the tractor job is done: walk about 5 m
(the `rover_*` actions move you on foot), run about 5 m (hold a move with `walk_run`), take the
drive coupling at the field cal pad (`interact`), look in the inventory (`inventory`), fit it
within about 6 m of the rover (`interact`), then board (`get_out_in`). The unlocked start keeps
this lock too, as the game's own `--playtest` start does.

### Hosting, sleeping, saving

Host: `press open_coop` (F7) opens the co-op panel, then `button "HOST THIS FARM"`; the
snapshot's `hosting` turns true. Sleep: `cmd go_to_bed` (or `button "GO TO BED"` in the same
panel, then `button "PRESS AGAIN TO END THE DAY"`) skips to the next morning, and the game autosaves each morning (watch `save_mtime`).
The driver stops hosting before it exits.

## Harness limits

Hosting, sleeping and saving now work, in the run's throwaway folder. What is left: no gamepad
(pad-only checks are guesses), no audio capture, and one player only: you can host, but nobody
can join, so co-op cards check the host side, menus and wording, not a live session. These are
harness limits, not game bugs, and `GUIDE.md` tells the agent not to report them. Learned notes
written before this change may describe the old limits ("No farm is open.", an empty Quests
panel on Day 1); `GUIDE.md` wins.

## Cards and the locked core

`playtest/agents/<id>.md`: flat front matter (`id type focus mode skill model start`), then
`## Core (locked)` (Goals, Habits, Report on, Rules) and `## Learned notes`.
Everything above `## Learned notes` is the locked core; habits and front matter are part of it.
Only the notes (cap 1500 characters) change after runs. A notes edit that changes `start`, or any
other front-matter key, is rejected. `start` is `fresh` or `unlocked`; a missing key means fresh.
`fresh` is a new farm at the real starting credits, level and zones. `unlocked` passes `playtest`
(1 000 000 credits, level 99, all zones). Unlocked cards: graphics, world-layout, explorer,
performance, audio, veteran-returner, detail-hunter. Every other card is `fresh`.
`type` is `style` (a way of playing) or `area` (one part
of the game; area cards lean on screenshots and must give improvement suggestions as well as bugs).
`mode: coop` cards still play solo but probe co-op menus and flows.

## Models

Router `code_review` reviewer pins (`ALLOWED_MODELS` in `tools/playtest_pool/cards.py`):
`sol-6.2`, `astra-6.3` (OpenAI), `fable-cli` (Anthropic, Claude Code CLI, reads images) and
`grok` (xAI). Gemini is suspended and the Claude API key is invalid, so neither is used. No
company has more than 9 of the 24 cards. `fable-cli` takes the cards that depend on reading
images (graphics, ui-readability, world-layout, accessibility, detail-hunter, story-reader,
first-timer).

## Rotation

`rotation.py` picks 4-5 cards per round, never the whole pool: longest-unused first
(never-used before all), at least one style and one area card, no two with the same focus,
and not the exact set of the previous round. Weakest of all: among equally stale candidates it
prefers a set in which no model appears twice (it never trades staleness, the mix, distinct
focuses or the last-set rule for that). State is `playtest/agents/rotation_state.json`
(`round`, `last_used`, `last_set`, `log`; an older file without `log` still loads).
Each round appends to `log`: `round`, `cards`, `models`, and `repeats`, one
`{model, cards, forced, reason}` per known model used more than once. `forced` means the search
established a minimum total repeat count for the chosen staleness profile and the stronger rules.
The search is capped. With `--cards`, the log uses `forced: false` and `"picked by hand"`.
When the exact last set plays again, the entry records `last_set_repeated` and
`last_set_reason`, including whether the search exceeded its cap. `run_round` prints forced
repeats and a repeated set as `rotation: ...` lines.

## Self-edit bounds and revert

The model proposes a replacement notes body only. `cards.apply_notes_edit` splices it into the
card and refuses (raises, writes nothing) if the notes are over 1500 characters, contain a
`## ` heading or a `---` fence, or the proposed full card changes the core hash, the front
matter or fails validation. A rejected edit is logged and the card is left as it was.
A successful edit writes `playtest/agents/history/<run_id>_<id>.diff`; undo it with
`cards.revert(<diff path>)` (it refuses if the card no longer matches the diff). Anything
bigger than notes (new habits, goals, model) is a human edit: see below.

## Findings ledger

`findings.py` appends every finding to `playtest/findings/ledger.jsonl` as
`F<round>-<card>-<n>` (card, model, run id), records who ran in `runs.jsonl`, and writes
`playtest/findings/round_<n>.md`: findings from different cards are merged when their normalised
title tokens have Jaccard >= 0.6, or they share a kind and both the title Jaccard and the detail
token Jaccard are >= 0.4. Two findings from the same card never merge, and evidence never counts
on its own. A merged entry keeps `seen_by`; the file is ranked by severity, then by how many
cards saw it. The file starts with a card table (card, model, start, finding count).
Rebuild one round from the ledger without adding lines:
`python tools/playtest_pool/findings.py render <round>`.

- Mark a finding: `python tools/playtest_pool/findings.py mark <finding_id> <fixed|queued|noise> <ref or reason>`
  (`fixed` with the slice or PR, `queued` with the slice it waits on, `noise` with why it is not
  a real issue). `link <finding_id> <slice-or-PR>` is shorthand for `mark ... fixed` and
  now replaces any earlier mark on that finding. Unknown IDs, unknown states and empty refs
  are refused. Marks are kept in `playtest/findings/fixes.json`. Old string and list entries
  read as `fixed`.
- A mark applies to the whole merged group. When members disagree, fixed beats queued beats
  noise. `render <round>` shows each merged finding's state and ref (or `unmarked`).
- `python tools/playtest_pool/findings.py report` prints per card the findings and how many are
  fixed, queued, noise and unmarked, the hit rate and the duplicate share. Only `fixed` is a hit;
  `queued` is pending and left out of the rate (hit rate = fixed / (findings - queued), `-` when
  nothing is settled); `noise` and unmarked are misses. It **flags a card for Ryan (retire or
  rewrite)** when it has run at least 3 rounds and either its hit rate is under 10 % (only once
  something is settled), or at least 70 % of its findings were duplicates of other cards'
  findings. Nothing is retired automatically.

## Running a round

```
python tools/playtest_pool/run_round.py [--n 4] [--cards a,b] [--seed N] [--godot PATH] [--dry-run] [--no-edit]
```

Needs the AI router at `http://localhost:8765/mcp` and a desktop window (the driver is
windowed; `--godot` defaults to env `GODOT`, then `godot`; 6 minute limit per card).
`--dry-run` uses a FakeRouter with canned replies, skips the driver, and writes state,
ledger, history and any note edits under the run folder, not the repo.
Tests: `python -m unittest discover -s tools/playtest_pool/tests`.

## Adding or rewriting a card

Copy a card in `playtest/agents/`, keep the id equal to the file name, pick a `model` from
`ALLOWED_MODELS`, and make the goals and habits concrete and different from the others. Run the
unit tests: they parse and validate every card and check the model spread. A rewrite is a
normal commit; start the new notes empty. Retire a card by deleting its file; its ledger rows stay.
