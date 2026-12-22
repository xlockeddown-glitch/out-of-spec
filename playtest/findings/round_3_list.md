# Playtest round 3: tonight's list

Written by hand beside round_3.md, which the pool's tool draws from the ledger.
Runs were on main 36b49669 (batches 1 to 8). A short look at batch 9 (main fa2d1d51) is at the end.

Most pieces were set up by the tester's own script: the day, the quest step or the place was set, and then the game was played with key presses. The first hour, the five cards' farm runs and the errand were played from a new game with keys only.

| piece | result | what the pictures showed |
| --- | --- | --- |
| Look Closer (props read on foot) | seen | Soil probe, jig, truck timetable and B Shift's log read with E. The farm notice board still can't be read on foot. |
| Call It a Day (END THE DAY page) | seen | Opens from Actions, sums up the day, ends it. |
| Spice Trays | seen | Opens in the dome with tray, seed, price and days. Planted nothing. |
| Farm and dome sounds | seen in the log only | The motor's loop runs while the tractor moves, the river's loop by the West River, the air's loop in the dome. Standing still on the farm nothing plays, which is how it was built. Nobody has heard any of it here. |
| Pairing Tank | seen | Opens with two spiders, the shared window and the guard band. Refuses while the hygrometer is overdue, and says so. Pairing itself not tried. |
| Form T-4 | seen | There on day 16 in this run. The form and its Countersign button draw. Not signed. |
| Drill Hut | seen | Entered from the polar caps hub. The rooms are plain colored boxes. |
| Quest arrow (Which Way) | seen | Points the right way on foot and in the tractor. The shape is easy to read backwards (see findings). Hidden during the first errand. |
| Bench rain and webs | seen | Rain on the bench only, webs over the as-found display, BRUSH OFF THE WEB is the button. |
| Camps at Valles and Olympus | seen | Buy supplies, then sleep, then the next morning at the camp. |
| Notebook | seen | Opens on foot from its key. |
| Two-player well | not reached (the host's half was seen) | The host set up the rig, bolted it and took the drill, and the screen asked for a friend at the valve. The guest saw the rig go up, but the tester's script had put the guest a step out of reach, so the two didn't drill together. |
| Your Keys (CHANGE KEYS) | seen | Listens for a key, names a clash and offers the swap. |
| Lab handbook | seen | T and G turn to topics, the margin notes read well. |
| Hygrometer case | seen | Panel by the airlock, Dr. Lin's quest, the case screen with its four tabs. Not solved. |
| Ice Point truck | seen | Parked where the timetable says, by day and by night. |
| Photo mode and postcards | seen | On the farm and on Phobos. |
| Shuttle | seen | Booked and flew to Phobos in a window. |
| Sticks (Something Knocks Back) | seen | Knock at the pipe, hatch opens, B Shift's room with Aggie, Wendell and Juniper. Stopped after the first room. |

## The first ten faults, worst for a player first

1. Walk to the field cal pad without Shift and there is no part to pick up. The first errand stops there.
2. The yellow route dots lead round the dome instead of to the pad.
3. Nothing says that Space tills, though the first two quests ask for it.
4. The Which Way arrow is easy to read backwards.
5. MASA has seen a soil probe log that doesn't exist, and Dr. Lin a turnip.
6. Developer text in the level 3 message.
7. The farm notice board says NEW but can't be read on foot.
8. Compass words with no compass.
9. The first prompts of the game are Dip the tank and Take can.
10. Fourteen quests have come in by the fourth morning.

## Five that look like an hour each, ready for the next lane

1. Let arriving at the pad count, run or not (scripts/autoload/GameState.gd:3635).
2. Take the developer note out of the level 3 message (data/skills.json:760), and give Valles its own beacon name (scenes/valles_marineris.tscn:99).
3. Give the Which Way arrow a longer head or a stem (scripts/ui/quest_guide.gd:44).
4. Name Space in the Tractor controls line (scripts/autoload/GameState.gd:206).
5. Leave the Manager's calibrations out of The Sticky Catch and Audit Eve, as First Calibration does (data/quests.json:90 shows how).

## Two players over 127.0.0.1

A host and a guest ran on one computer, at normal speed.

| what | result | what the pictures showed |
| --- | --- | --- |
| Joining | seen | JOIN A FRIEND, the address, the farm. After a long pause the guest dropped out once and came back alone, with no key pressed. |
| Seeing each other on the farm | seen | Orange and blue suits, each on the other's screen, walking. |
| Names | seen | On Deimos PLAYER 1 and PLAYER 2 read well. On the farm the same names are about 4 pixels high and can't be read (already on the list for after PR 682). |
| Seeing each other on a moon | seen | Both flew to Deimos on one booking for 80 CR and saw each other walk. |
| A gift | seen | The guest gave Bram a Biscuit Reed. It left the shared bin, Bram thanked the guest, and the friendship went from 2 to 7. A gift from player to player isn't on main. |
| A cave door opened by the guest | seen | In the Olympus crawl the guest pulled the lever and the door opened on both screens. A script had put both players by the lever. |
| Wave | not caught | It was sent from the Actions list, and was over before the next picture. |

## Batch 9, a short look

The Bridge That Doesn't Fit: seen. The long table, the three measurements, the crossing, Whose Meter and the choice. The next morning the chosen piece stood on the bridge and Form 12 was ready. The middle steps were set by script. The Vote: seen. Quade and Dov, the pick, and three new huts the next morning. The ring crossing the night sky was not reached. Certainty Plus: seen up to the offer. Subscribing and the stickers were not reached. Every spider's own tank and the cave finds: not reached. The pad fault, number 1 above, is still there on batch 9.

## What this kind of run can't judge

Frame rate, load times, sound as it is heard, a real pad, lag between two real computers, and how anything feels in the hand. The runs draw about one picture a second on a computer without a graphics card.

The picture names in round_3.md are the tester's own. The pictures are kept outside the repo.
