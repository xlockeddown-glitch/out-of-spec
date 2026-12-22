# The long machine-played test

A scripted farmer plays the farm by itself for many days, alone or with a guest, and a set of checks runs every morning. It finds what only shows up late: saves that change, lists that never stop growing, quests that hang, script errors in things played once a week.

It is **not part of the gate**. `tests/test_soak.gd` is: it hands each check a farm with one thing wrong and expects a complaint.

## Run it

```
GODOT=<godot 4.7.2> tools/soak.sh quick              # about two minutes
GODOT=<godot 4.7.2> tools/soak.sh full /tmp/soak     # the whole set, about an hour on 4 cores
GODOT=<godot 4.7.2> tools/soak.sh late /tmp/late     # an old farm: three seeds from day 60 to 120, then a guest on two of them
GODOT=<godot 4.7.2> tools/soak.sh mornings /tmp/m    # ten seeds, 40 days, the farm closed and opened every morning
GODOT=<godot 4.7.2> tools/soak.sh links /tmp/links   # a friend over three poor connections, 5 days each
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

Four more words are for an old farm:

| word | what it does |
| --- | --- |
| `late` | Makes an old farm of the one that is open: at least day 60, nine skills at level 96, the lab at 94, Trust at 80 or more. It uses the game's own awards, and the report lists each level it lifted, from what to what. Money, quests and records stay as they were played, so load a farm that was played to day 60 first (`load=`), as the `late` set does. A guest gets the skills too. |
| `slide=<n>` | From day n on nothing is calibrated, until the lab has lost its accreditation and the Long Recal is offered. Then the farmer plays that to its end. |
| `reopen=<n>` | Closes the farm and opens it from its file every n days instead of every 7. |
| `farms` | At the end, fills the shelf of farms, plays a day on each, takes one away, and looks whether the first farm is as it was left. |

What only an old farm does is in `tools/soak_late.gd`: the kitchen, the trays, the workshop, the house, the pairing tank, gifts, pets, building, fuel cans, a fourth robot, the Larder on Phobos and the late stories.

Everything goes through `FarmCommands`, as it does from a screen. Two things don't: the farmer is put where it wants to be instead of walking there, and the clock is run on by the tool.

## The checks, each morning

- The save is written, read into a second farm and written again. The two must be the same.
- Every 7 days the farm is closed and opened from its file. Every 10 days one idle day is played on, and played again from a save. The two must end the same.
- No script error, engine error or game warning since the last command.
- No number that isn't finite, none below zero where there can't be, and nothing that points at a crop, quest, sensor, robot, rover or species that isn't there.
- With a guest: every field of the guest's farm against the host's, but for the host's secrets and the guest's own planting choice. Every 6 days the guest leaves and comes back.
- For the report: what the shop still has to sell and what it would cost, money, XP, credibility, quests open and since when, and how much room each saved thing takes.

## What it can't tell

- Two games on one computer are not two people on two networks. Nothing here is late, lost or out of order.
- It runs without a screen. It can't see what a picture shows, a sound, a frame rate or a panel that covers another.
- It doesn't walk or drive, so it can't get stuck on a rock, and it never presses a button.
- It plays the way its writer thought of. A quest it leaves open is only a hint. Someone has to look before calling it broken.
- A few of the game's dice are rolled fresh each time (Orin's sights, the river, the claim, fishing), so a run comes out nearly, not exactly, the same again.

## Over a poor connection

`tools/bad_link.py` stands between two games on this computer and makes the packets late, out of step or lost, each way on its own. It listens on 127.0.0.1 only. The strengths are made up, and nobody's line was measured:

| | Late, each way | Lost, each way |
|---|---|---|
| fair | 25 to 40 ms | 0.5 % |
| weak | 50 to 110 ms | 3 % |
| bad | 80 to 180 ms | 6 % |

`link=weak` on any run with a guest sends the guest through it. The report then has how long each answer took, and how long each morning's farm took to be the same on both sides.

`tools/bad_link.sh <save> weak walk,cave,gone:9` plays scenes in the real farm screen instead: driving, walking, the lava tubes, beds, both pressing the same thing, and a line that is gone for some seconds. It prints what both screens showed. The host's game leads and tells the friend's what to do next over a second line that is never poor. `LINK="--width 24"` makes the line thin, `SEED=2` loses other packets, and `WORDS=rtt` says every second how long the link has been quiet. After each scene it says for how long the friend heard nothing and how long WAITING FOR THE HOST was up.

`LINK="--listen 24711" tools/bad_link.sh <save> weak stay:8,back:8` times ten presses after a gap of 8 s, by a friend who stays in and by one whose game goes back in when a press is stuck (`CoopSession.is_press_stuck`).
