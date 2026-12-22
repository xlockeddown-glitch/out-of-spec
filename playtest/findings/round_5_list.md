# Playtest round 5: the list by hand

Written by hand beside round_5.md, which the pool's tool draws from the ledger. Five cards, two runs each, and two real games side by side, on December 22.

The runs were played on batch 22 with PRs 808 (skins), 809 (showpieces) and 802 (real molts) merged in by the tester; that merge was never pushed. Batch 22 went to main during the round, with 808 and 809 in it. Findings 1, 2, 3 and 5 below were then played again on main f4a35d20, and all four are there. 802 is still open.

Round 4's faults went straight into PR 784 and were never written to the ledger, so the ledger goes from 3 to 5.

## The five worst

1. **The words for placing furniture are hidden** under the dome's status card, refusals too. A red square, a click, and nothing is said. (`scripts/dome/house_wing.gd:80`; old, but PR 806 sends many more players there.)
2. **"Silk ready: click the tank" is not true any more.** The click only brings the lens closer; the silk is taken by the small spool beside the tank. (`scripts/autoload/GameState.gd:12302`, `scripts/dome/dome_interior.gd:638`; PR 793.)
3. **The farm writes an engine error every frame while a prompt shows**, up to 1,600 times in one run. Players don't see it, but it buries any real error in the log. (`scripts/world/zoom_label.gd:115`; PR 804.)
4. **The dome is crowded with signs**, HUMIDITY and ANGLE three times each along one wall, and three signs hang in front of a tank instead of over the bench. (PR 804 with the tank wall.)
5. **A friend can spend 3,000 CR on a room and no phone says so.** Only the ROOMS page names the buyer. (`GameState.buy_house_room()`; PR 806.)

No fault that loses a save was found.

## The next five

6. Up close, the spider is often behind her own plant or crystal. (PRs 793 and 802)
7. Three rare spiders are plain boxes beside detailed ones, and the close look shows it. PR 819 may replace them. (`scripts/dome/rare_spider_look.gd`)
8. The dome's bottom line goes on about the bench under open panels and in the bought rooms. (`scripts/dome/dome_interior.gd:11`; old)
9. A Line of Your Own: buttons that can't be pressed look ready, and the reason stands there twice. (`scripts/ui/line_ui.gd:161`; PR 801)
10. Dispatch says the rover is outside the guard band while the phone reads +0.00°. (`data/dialogue_dispatches.json:75`; old)

## Every piece on the list

| piece | result | what the pictures showed |
| --- | --- | --- |
| New farm until the tractor drives | seen | By keys alone, walking (seed 11), running (52) and with a pad (31): part, tractor, driving, tilling, planting. The round 3 fault at the pad is gone. |
| Feeding a spider, filling the dishes | seen | Cup, tank, she takes it, 2 CR; the tap fills every dish. The tester had set the last meal back nine days. |
| The tank close up | seen | Opens and closes well. She is often hidden (finding 6). |
| A molt in each stage | seen | All four stages on two species. The stage was set by the tester, then watched. |
| Pairing tank | seen | Refuses outside the window and says why; with both readings in the window the pair goes in and the friend's phone hears of it. |
| A Line of Your Own | seen | Measuring, the page after a reading, choosing a pair. Finding 9. |
| Reliability page and audit report | seen | Both read well, also at the largest text. The odds on the page agree with a sum by hand for steering (0.57 %). |
| House with a bought room | seen | Sun room and Cellar bought and stood in. A room pays its price and opens at once. Finding 1. |
| A finish on the tractor | seen | Bought, worn, and on the tractor on the farm, both looks. |
| The Long List and a showpiece placed | seen | All six showpieces placed by day and by night. |
| A track to a story place | seen | The camp and the ship, both looks. The track ends at the door. |
| Nana at Large | seen | Four listens at her radio; the averages are right. Finding her was not played. |
| Settings on the title screen | seen | Opens, text size changes at once. |
| A sign in every zone | seen | Seven zones and four moons. Finding 4, and several named things on the small moons are plain boxes. |
| Save and CONTINUE below on Phobos | seen | Deck 1 and deck 2: back on the same deck each time. |
| Sounds of the place, steering a real pad | not reached | No sound and no pad here. |

## Two players over 127.0.0.1

Two real games on one computer: the day-60 farm as host, a friend with a new profile. The rules were checked in the logs of runs without pictures, each step at least twice, and pictures were drawn from both screens in a slower run. The ride home stands in two logs; no picture was caught of it.

| what | result | what happened |
| --- | --- | --- |
| Joining | seen | The farm, then the friend walks into the dome. |
| One feeds while the other pairs | seen | Both went through at once. The fed spider, the full dishes and the pair show on both screens, and the friend's pairing panel stayed open and right while the other fed. |
| Both feed the same spider at once | seen | She eats once and 2 CR are paid once. |
| A room bought while the other is in the house | seen | The room is there for both and is paid once, and the ROOMS page names the buyer. No phone says so (finding 5). |
| Both place the same piece on the same spot | seen | One stands. The other is refused with 'Something is already there.', or 'You have no Rug in stock' when it was the last one, and both lines are under the status card (finding 1). |
| Both in a cave, one drives out | seen | The friend rides home, and both phones say 'PLAYER 2 rode home with the rover.' Played in the Lava Tubes with the host driving. |

## Small faults, ready for the next lane

Each looks like an hour or less. Look first for a branch that already has it.

1. `VerbPrompt.label_under()` skips a label with no text (finding 3).
2. `HouseWing` writes into the dome's bottom line instead of at (20, 20), and that line rests while a panel is open (findings 1 and 8).
3. "Take the spool beside the tank" in the three silk lines, or the click on a ready tank takes it (finding 2).
4. One phone line when a room is bought: who, which room, how much (finding 5).
5. `disp_11` and `disp_12` only while the reading is really in the guard band (finding 10).
6. "1 fan", and CR for the heater, the pump and the fan everywhere: `colony_mine.gd:509`, `ice_depth.gd:404`, `ice_caves.gd:335`, `mine_depth.gd:695`, `aquifer_depth.gd:477`, `flooded_aquifer.gd:438`.
7. The danger line in one form for every zone: "Cold 0 %.", "COLD: Cold 0 %." and "THIN AIR: Air 0 % used." today.
8. Read the Probe says its first step once.
9. "You have none" in the shop also counts what stands in the house (`house_ui.gd:409`).
10. One wording for Close on every panel.

## Known before this round, left out of the count

The view jumps up close at the main tank (BRIEF-red-tests-22). The names TITAN and RETICLE on small cards (PR 824). The old house pieces as boxes (PR 823). Wide screens (PR 821).

## What this kind of run can't judge

Frame rate, load times, sound, a real pad, lag between two real computers, and how anything feels in the hand. The runs draw about one picture a second on a computer without a graphics card. A friend's game that loads the farm there takes longer than the 20 s after which the host gives a friend up, so once the friend was dropped while loading; that is this computer and not a finding, though a very slow PC could meet the same.

The picture names in round_5.md are the tester's own. Ten of them are in `cloud-lanes/playtest-round-5/`, outside the repo.
