# The long machine-played test

A scripted farmer plays the farm by itself for many days, alone or with a guest, and a set of checks runs every morning. It finds what only shows up late: saves that change, lists that never stop growing, quests that hang, script errors in things played once a week.

It is **not part of the gate**. `tests/test_soak.gd` is: it hands each check a farm with one thing wrong and expects a complaint.

## Run it

```
GODOT=<godot 4.7.2> tools/soak.sh quick              # about two minutes
GODOT=<godot 4.7.2> tools/soak.sh full /tmp/soak     # the whole set, about an hour on 4 cores
GODOT=<godot 4.7.2> tools/soak.sh old /tmp/old 75437698 b8d10c65 211b0bcf   # saves from old builds
```

Each run gets a user folder of its own, so no real farm is touched. `out` gets one `.json` and one `.log` a run, and `report.md`, written by `tools/soak_report.py`.

To see one fault again, use the run's own words from `tools/soak.sh`:

```
tools/soak.sh one again /tmp/again farmer=careful seed=2 days=21 views
tools/soak.sh one again /tmp/again farmer=careful seed=1 days=15 watch=field_hanging_scale
```

`watch=<instrument>` prints each time the instrument's true error moves by a tenth of its limit, and what the farmer had just done.

## The farmers

| farmer | what it does |
| --- | --- |
| `careful` | Works the field, calibrates what is due, takes jobs, plays the stories in order, goes below or flies every other day. The day before an audit it stays home and calibrates everything. |
| `careful stickers` | The same, but goes by the due dates alone. |
| `forgetful` | The same day, but never calibrates anything on purpose. |
| `random` | 260 commands a day in no order, with words taken from the game's own tests or from today's farm. |

`unlocked` starts from the playtest's open start, `odds` also tries whatever the farmer never got done, and `views` opens 20 real scenes on the farm every 20 days.

Everything goes through `FarmCommands`, as it does from a screen. Two things don't: the farmer is put where it wants to be instead of walking there, and the clock is run on by the tool.

## The checks, each morning

- The save is written, read into a second farm and written again. The two must be the same.
- Every 7 days the farm is closed and opened from its file. Every 10 days one idle day is played on, and played again from a save. The two must end the same.
- No script error, engine error or game warning since the last command.
- No number that isn't finite, none below zero where there can't be, and nothing that points at a crop, quest, sensor, robot, rover or species that isn't there.
- With a guest: every field of the guest's farm against the host's, but for the host's secrets and the guest's own planting choice. Every 6 days the guest leaves and comes back.
- For the report: money, XP, credibility, quests open and since when, and how much room each saved thing takes.

## What it can't tell

- Two games on one computer are not two people on two networks. Nothing here is late, lost or out of order.
- It runs without a screen. It can't see what a picture shows, a sound, a frame rate or a panel that covers another.
- It doesn't walk or drive, so it can't get stuck on a rock, and it never presses a button.
- It plays the way its writer thought of. A quest it leaves open is only a hint. Someone has to look before calling it broken.
- A few of the game's dice are rolled fresh each time (Orin's sights, the river, the claim, fishing), so a run comes out nearly, not exactly, the same again.
