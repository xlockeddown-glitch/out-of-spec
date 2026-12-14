# Playtester agents

A pool of about 24 model-driven playtester **cards**. Each round plays 4-5 of them. Their
findings are merged into one ledger that a later slice turns into bug-fix work.
**Agent reports add to Ryan's own playtests; they do not replace them.**

## How an agent plays

For each picked card, in its own folder `playtest/runs/<run_id>/<card_id>/` (git-ignored):

1. **Plan.** The card's model gets `card.md` and `GUIDE.md` (the step schema, the InputMap
   action names and the FarmCommands action names, read from the repo) and replies with a
   JSON action script, at most 40 steps and 150 s of game time.
2. **Drive.** `tools/playtest_agent.gd` plays the script in a windowed Godot run: new farm in
   memory, `SaveGame.farm_open` stays false (never writes a save), screenshots and state
   snapshots, an fps sample each second. It rewrites `result.json` after every step, with
   `"complete": false` until the script finishes (`"ok"` matches that), then `true`. A quit or
   crash leaves the partial file. A clean quit also sets `"ended_by": "game_quit"`. `run_round`
   still runs phase 2 in that case, and logs `driver ended early after step N`.
   The player may start **on foot**; no card or script may assume the rover. The first
   snapshot carries `on_foot`. Each snapshot holds `day`, `clock`, `credits`, `world_seed`,
   `on_foot`, `place`, `rover_position`, `phone_log_new` (phone lines since the last
   snapshot), `hud_log_new` (HUD log lines since the last snapshot: most refusals the player
   sees, such as "ROVER: Stop the rover first.", land here; null when the HUD is not found),
   `harvest_bin`, `zones_unlocked` and `lab_xp`. `result.json` also lists every new line of
   the run in top-level `phone_log_new` and `hud_log_new`. The rover must be stopped before
   `get_out_in` works (wait about 2 s after a `hold` of `rover_forward` or `rover_reverse`).
3. **Report.** The same model reads `result.json` and the PNGs and replies with findings
   (`bug|confusion|balance|look|suggestion`, severity, evidence files) and, optionally, new
   learned notes for its own card.

Run the driver by hand:
`godot --path . --script res://tools/playtest_agent.gd -- script=<abs .json> out=<abs dir> [seed=N] [playtest]`
`playtest` is the unlocked start (1 000 000 credits, level 99, all zones). `run_round` passes it
only for cards with `start: unlocked`. Other cards start fresh and the argument is omitted.
Step kinds: `hold`, `press`, `key`, `click`, `cmd` (a `FarmCommands.ACTIONS` name), `wait`,
`shot`, `state`. Invalid steps are recorded as errors and skipped. It refuses a headless run.

## Harness limits

The driver keeps `SaveGame.farm_open` false, so nothing is ever saved. Anything that needs an
open farm does nothing: co-op HOST THIS FARM, GO TO BED / ending the day, and saving. The line
"No farm is open." is that limit. There is no gamepad (pad-only checks are guesses), no audio
capture, and only one player (co-op cards check menus and wording, not a live session). These
are harness limits, not game bugs. `GUIDE.md` tells the agent not to report them as bugs.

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
and not the exact set of the previous round. State is `playtest/agents/rotation_state.json`
(`round`, `last_used`, `last_set`).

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

- Link a finding to its fix: `python tools/playtest_pool/findings.py link <finding_id> <slice-or-PR>`
  (kept in `playtest/findings/fixes.json`; a fix counts for every card in the merged group).
- `python tools/playtest_pool/findings.py report` prints per-card findings, fixes and hit rate,
  and **flags a card for Ryan (retire or rewrite)** when it has run at least 3 rounds and either
  its hit rate (findings with a linked fix) is under 10 %, or at least 70 % of its findings
  were duplicates of other cards' findings. Nothing is retired automatically.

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
