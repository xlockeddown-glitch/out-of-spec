# Playtest round 3 (r3_20261222-080000)

27 findings from agent playtests, merged to 27 issues. Agent reports add to Ryan's playtests; they do not replace them.

## Cards

| card | model | start | findings |
| --- | --- | --- | --- |
| casual-relaxer | cloud | fresh | 8 |
| story-reader | cloud | fresh | 4 |
| ui-readability | cloud | fresh | 7 |
| lazy-cheeser | cloud | fresh | 4 |
| accessibility | cloud | fresh | 4 |

## [high] Walk to the field cal pad without Shift and there is no part to pick up
- kind: bug; seen by 1: casual-relaxer
- ids: F3-casual-relaxer-1
- state: unmarked
- The first errand says to hold Shift to run to the pad. A player who walks the whole way gets there and finds nothing: no part on the pad, no 'Pick up the drive coupling', and the hint still says 'Hold Shift to run to the field cal pad · Field cal pad: 1 m SE'. E at the pad reads the Steering Encoder Jig instead, so it looks as if the pad had been used. The part only shows after 5 m of running. Seen on seeds 33 and 77, and again on batch 9 with seed 78. Run a few metres anywhere, come back, and it is there. Cause: scripts/autoload/GameState.gd:3635 (_tractor_ran_m < TRACTOR_RUN_M returns before the distance is looked at). Suggestion: let arriving count, run or not.
- evidence: casual-relaxer/fh2/02_walked_whole_way.png, casual-relaxer/fh2/03_e_at_pad.png, casual-relaxer/fh2/04_after_run.png, casual-relaxer/fh3/02_e_again.png, casual-relaxer/fh3b9/02_e_again.png

## [high] Yellow route dots lead round the dome, not to the pad
- kind: confusion; seen by 1: casual-relaxer
- ids: F3-casual-relaxer-2
- state: unmarked
- From the start, the pad is about 20 m away in a straight line. The yellow dots take the roads: they begin at (13.6, -10), some 19 m from the player and out of the first view, pass Bram's stall, go round behind the dome and reach the pad from the far side. A player who walks straight down the screen meets the dots only at the end. Cause: scripts/autoload/GameState.gd:3582 tractor_route() asks PathNetwork for the road route. Suggestion: draw the dots from the player to the pad, or use the new Which Way arrow for this errand: today a pinned quest's arrow stays hidden while the errand line shows (scripts/ui/quest_guide.gd:186).
- evidence: casual-relaxer/story1/01_near_bram.png, casual-relaxer/story1/05_board.png, casual-relaxer/fh2/02_walked_whole_way.png, casual-relaxer/t1/03_arrow.png

## [med] Bram the rover mechanic says nothing about the dead tractor
- kind: suggestion; seen by 1: story-reader
- ids: F3-story-reader-3
- state: unmarked
- Bram stands 12 m from the start. The first talk opens with 'Lovely sound, that click. Could put a frame around it if it sat still.' and offers One Good Reading, a job at the bench in the dome, which can't be reached yet. Bram never names the tractor that won't start. One line from Bram about the coupling would make the start a small story and send the player to the pad.
- evidence: story-reader/story3/02_bram_1.png, story-reader/story3/04_bram_again.png

## [med] Compass words with no compass
- kind: confusion; seen by 1: accessibility
- ids: F3-accessibility-1
- state: unmarked
- The first errand's only live help is '28 m SE', '18 m S', '2 m NE'. No screen shows where north is, and the camera is turned 45 degrees: the pad was straight down the screen when the hint said SE and straight to the right when it said NE. Roz's '229 degrees and 119 m from your farm' has the same gap. Suggestion: an arrow, as Which Way draws for a pinned quest, or a small N on the phone.
- evidence: accessibility/fh2/00_start.png, accessibility/casual1/02_at_pad.png, accessibility/story1/01_near_bram.png

## [med] Developer text in the level 3 message
- kind: bug; seen by 1: story-reader
- ids: F3-story-reader-1
- state: unmarked
- At lab level 3 the phone says: 'LAB LEVEL UP: level 3. Open at this level: Daily asks on the Kestrel (also needs: set in data/quests.json, which must say the same level).' Cause: the 'needs' text of daily_asks in data/skills.json:760, printed by scripts/autoload/GameState.gd:4864. Every player meets it.
- evidence: story-reader/lazy1/result.json

## [med] Dome signs overlap and run off the picture
- kind: look; seen by 1: ui-readability
- ids: F3-ui-readability-4
- state: unmarked
- TRADE, FAB and TRAYS stand over one table and touch each other. HOUSE is cut by the right edge. The status panel covers the left lamp and touches the small ANGLE, HUMIDITY and SOIL MOISTURE signs, which are too small to read at 1280 x 720. Dr. Lin stands in the middle and hides the door. Later in a farm's life the CAL DUE sticker covers FAB as well (day 20, set by the tester's script).
- evidence: ui-readability/lazy2/02_bench.png, ui-readability/t5b/01_dome.png

## [med] First prompts of the game are Dip the tank and Take can
- kind: confusion; seen by 1: casual-relaxer
- ids: F3-casual-relaxer-3
- state: unmarked
- On the first frame the two big prompts over the tractor are '[-] Dip the tank' and '[\\] Take can'. Neither is part of the first errand. When the part is brought back, '[E] Fit the drive coupling' stands between them, second of three. Suggestion: hide the fuel prompts until the tractor runs.
- evidence: casual-relaxer/access1/01_start_text.png, casual-relaxer/casual1/05_back.png

## [med] Fourteen quests have come in by the fourth morning
- kind: suggestion; seen by 1: casual-relaxer
- ids: F3-casual-relaxer-8
- state: unmarked
- One tilled plot and three nights of sleep: six quests on day 1 beside the tractor errand, three more and Dr. Overton's call on day 2, two on day 3, three on day 4. One of them was done. All arrive as long phone lines at 06:00. The farming itself was one press to till, one to plant and one to harvest a single reed. The cosy part is over fast and the to-do list grows faster. Suggestion: hold MASA's quests until the matching Lin quest is done.
- evidence: casual-relaxer/casual2/result.json, casual-relaxer/casual2/03_day4.png

## [med] MASA has seen a soil probe log that doesn't exist, and Lin a turnip
- kind: bug; seen by 1: story-reader
- ids: F3-story-reader-2
- state: unmarked
- Day 2, on a farm where nobody had read or calibrated the probe: 'MASA: ... Saw your soil-probe log.' On the same morning Lin says 'Your irrigation thinks the bed is at 40 %. Your turnip disagrees.' with nothing planted, or with Biscuit Reed, which is the first seed in the tractor. Both quests are offered by the day alone (data/quests.json:101 and :858). Four farms showed it. Suggestion: wait for the first planting, or change the lines to fit any farm.
- evidence: story-reader/lazy1/result.json, story-reader/casual2/result.json, story-reader/story2/result.json, story-reader/story3/result.json

## [med] Nothing says that Space tills once the tractor runs
- kind: confusion; seen by 1: casual-relaxer
- ids: F3-casual-relaxer-4
- state: unmarked
- After the part is fitted the phone says 'Tractor controls: W drive, S reverse, A and D steer, F get out. I is the tool roll.' The bottom hint goes empty. The first two quests both ask to till a cell, and Space is named only after the first till ('Space again plants Biscuit Reed'). Suggestion: add Space to that line, or keep one hint up until the first cell is planted.
- evidence: casual-relaxer/casual1/07_in_rover.png, casual-relaxer/casual1/result.json

## [med] Sleep through the first audit and the Manager does the quests
- kind: balance; seen by 1: lazy-cheeser
- ids: F3-lazy-cheeser-1
- state: unmarked
- Nothing was done but going to bed. On day 5 the Manager recalibrated the hygrometer. That finished the first step of The Sticky Catch ('Calibrate the hygrometer at the bench'), counted as 1 of 2 in Audit Eve, and with The Audit on File gave 100 lab XP and lab level 3. The cost was Trust -5. First Calibration already leaves the Manager's work out ('not_performed_by' in data/quests.json:90); these two don't.
- evidence: lazy-cheeser/lazy1/result.json, lazy-cheeser/lazy1/05_day_n.png

## [med] Tab for the dome answers with the drive coupling
- kind: confusion; seen by 1: lazy-cheeser
- ids: F3-lazy-cheeser-2
- state: unmarked
- The phone shows ENTER DOME [Tab] as a lit button on foot. Pressing it says 'On foot. The tractor needs a drive coupling. Fetch it from the field cal pad first.' At the dome's glowing door E gives the same line, and the hint there says 'Press E to pick up the drive coupling · Field cal pad: 8 m W' while the pad is out of reach. It should say that the airlock takes the tractor, or the button should be greyed like the two beside it.
- evidence: lazy-cheeser/lazy1/result.json, lazy-cheeser/story2/01_dome.png, lazy-cheeser/t10/02_airlock_e.png

## [med] The bright square beside the tractor is not the cell that Space tills
- kind: confusion; seen by 1: casual-relaxer
- ids: F3-casual-relaxer-5
- state: unmarked
- In the tractor an amber or teal square is drawn on the cell in front. It is the dig target (scripts/world/dig_outline.gd). Till and plant act on the cell under the tractor, and the new seedling came up beside the square, not in it. A new player who has only tilling to do will aim with the wrong square.
- evidence: casual-relaxer/casual1/09_planted.png, casual-relaxer/casual2/01_first_plant.png

## [med] The coffee timetable's current stop is the hardest line to read
- kind: look; seen by 1: accessibility
- ids: F3-accessibility-2
- state: unmarked
- The two lines that matter, 'Parked at Station Square until 18:00' and the current stop, are light orange on cream: contrast 2.2 to 1 measured in the picture. The lines that don't matter are dark. 4.5 to 1 is the usual floor for text this size. The words '(here now)' help. (The clock was set to the afternoon by script.)
- evidence: accessibility/t1/08_coffee_post_read.png

## [med] The DOME sign hangs under Bram's feet
- kind: look; seen by 1: story-reader
- ids: F3-story-reader-4
- state: unmarked
- Bram's usual spot is right behind the dome from the camera, so the cyan DOME label sits just below the figure like a name tag. Bram's own name over the head is a few pixels high and can't be read. It reads as a person called Dome. Suggestion: move the label onto the dome or Bram a few metres along. The small name tags are already on the list for after PR 682.
- evidence: story-reader/story1/01_near_bram.png, story-reader/story3/05_dome.png, story-reader/casual1/02_at_pad.png

## [med] The farm notice board says NEW but can't be read on foot
- kind: confusion; seen by 1: casual-relaxer
- ids: F3-casual-relaxer-6
- state: unmarked
- MASA's first message says 'Start at the farm board' and the board has a NEW sign. On foot, right in front of it, E answers 'On foot. The tractor needs a drive coupling. Fetch it from the field cal pad first.' It is read by parking the rover there (scripts/main_farm.gd:817). Look Closer made the other props readable on foot, so this one stands out.
- evidence: casual-relaxer/t1/05_board_prompt.png, casual-relaxer/t1/06_board_open.png

## [med] The Which Way arrow is easy to read backwards
- kind: confusion; seen by 1: ui-readability
- ids: F3-ui-readability-2
- state: unmarked
- The new arrow is drawn right, but its shape is a dart almost as wide as it is long with a deep notch, 20 px across. With the dome down and to the right of the tractor, the picture reads as an arrow to the upper left. The point and the two wings look alike at that size. The tester read it wrong on two pictures before measuring it. Shape: scripts/ui/quest_guide.gd:44. Suggestion: a longer, narrower head or a stem.
- evidence: ui-readability/access2/02_pinned.png, ui-readability/t8/01_arrow_driving.png

## [low] A friend who joins is told the host is still earning the tractor
- kind: confusion; seen by 1: casual-relaxer
- ids: F3-casual-relaxer-7
- state: unmarked
- The guest starts in a rover of their own that drives. The only line on their screen is 'The host is still earning the tractor.' It stayed after the host had fitted the part ('Drive coupling fitted. The tractor starts.'), because the job only ends when the host gets in (scripts/autoload/GameState.gd tractor_hint). A friend reads it as 'wait'. Suggestion: tell the guest what they can do now, and end the line when the part is fitted.
- evidence: casual-relaxer/duo_guest/04_guest_farm.png, casual-relaxer/duo_host/02_host_sees_guest.png

## [low] Book Phobos can be pressed when no window is open
- kind: confusion; seen by 1: lazy-cheeser
- ids: F3-lazy-cheeser-4
- state: unmarked
- At 09:06 the terminal says 'Phobos: next window 11:30'. Book Phobos is lit all the same, and pressing it only repeats that line at the bottom of the panel. The expedition's button is greyed in the same case. Further down, 'Asteroid belt: window out down, opens in 5 days' is hard to read as a sentence. (Day 5 and the place were set by script, with everything unlocked.)
- evidence: lazy-cheeser/t7/02_terminal_ui.png, lazy-cheeser/t7/04_phobos.png

## [low] Bottom hints are drawn straight over signs and roads
- kind: look; seen by 1: accessibility
- ids: F3-accessibility-3
- state: unmarked
- The hint line has no backing. At the start it crosses the FIELD CAL PAD sign and the dome, at the board it crosses FARM NOTICE BOARD, and a two-line prop text in teal over grass covers STATION SQUARE.
- evidence: accessibility/w0/03_quests.png, accessibility/t1/02_probe_read.png, accessibility/casual1/05_back.png

## [low] E's row in the controls guide pushes its keys out of line
- kind: bug; seen by 1: ui-readability
- ids: F3-ui-readability-5
- state: unmarked
- 'Use what is in front of you (Bram's bay; on foot, the farm fuel pump)' is wider than its column, so E and A stand to the right of every other key. The words are old too: since Look Closer, E also talks, reads props and opens hatches. CHANGE KEYS has the short 'Use what is in front of you', which fits.
- evidence: ui-readability/panels/01_open_controls.png

## [low] No text size, and switches that show their state by a grey dot
- kind: suggestion; seen by 1: accessibility
- ids: F3-accessibility-4
- state: unmarked
- The pause menu has sound volume, Classic look and Reduced effects. There is no text size, and the phone's smallest lines are about 11 px high at 1080p. The two switches show on or off by where a small dot sits. SHOW THE WAY in the quest list says ON in words, which is better. Change keys works well, and no prompt went away before it could be read.
- evidence: accessibility/access1/03_options.png, accessibility/panels/01_open_controls.png

## [low] Press I to see the part, and the part isn't there
- kind: confusion; seen by 1: ui-readability
- ids: F3-ui-readability-7
- state: unmarked
- The errand's third step opens the tool roll, which opens on TOOLS. The drive coupling is on SUPPLIES, behind a tab nobody mentions, as a square with DC on it. The step is ticked all the same.
- evidence: ui-readability/fh3/05_inv_tools.png, ui-readability/fh3/06_inv_supplies.png

## [low] The calibration bench is the one station in the dome with no sign
- kind: confusion; seen by 1: ui-readability
- ids: F3-ui-readability-3
- state: unmarked
- First Calibration, The Sticky Catch, As-Found and Audit Eve all say 'at the bench in the dome'. In the dome, signs name FAST TRAVEL, LOOM, KITCHEN, PAIRING TANK, TRADE, FAB, TRAYS, PLAN BOARD and HOUSE. The bench has none. The bottom line does say 'Click the bench to calibrate', so a player who reads it will look for a bench, but nothing shows which of the three machines it is until it is pointed at (scripts/dome/dome_interior.gd:93).
- evidence: ui-readability/lazy2/01_dome.png, ui-readability/t5b/01_dome.png

## [low] Two styles of panel side by side
- kind: look; seen by 1: ui-readability
- ids: F3-ui-readability-6
- state: unmarked
- Quests, Skills, Tool roll, Notebook, Handbook, Change keys and Tag out have the cream frame and orange title. Controls, Actions, End the day, Co-op, Pets, Shuttle terminal and My postcards are plain black boxes with a thin green line. Going from CONTROLS to LAB HANDBOOK and back crosses the two.
- evidence: ui-readability/panels/01_open_controls.png, ui-readability/ui2/01_handbook.png, ui-readability/panels/03_open_pets.png, ui-readability/t7/02_terminal_ui.png

## [low] Valles Marineris shows ICE BEACON 01
- kind: bug; seen by 1: ui-readability
- ids: F3-ui-readability-1
- state: unmarked
- In the canyon the phone's uplink line reads ICE BEACON 01. Every other zone has its own name (POLAR, OLYMPUS, MINE, ...). Cause: relay_name in scenes/valles_marineris.tscn:99, copied from the ice caves. (The tester's script put the tractor by the pad.)
- evidence: ui-readability/t4/02_valles_in.png

## [low] W still walks the player while some panels are open
- kind: confusion; seen by 1: lazy-cheeser
- ids: F3-lazy-cheeser-3
- state: unmarked
- With the terminal panel up, W still walks the player over the landing field, and E is answered by the farm behind it. The panel stays open and a booking pressed from there is refused. scripts/ui/shuttle_ui.gd doesn't set RoverController.input_blocked, which most newer panels do. Quests, Skills and Co-op let the walk go on too (4 m a second in each); Actions, Tag out and Notebook hold the player still.
- evidence: lazy-cheeser/t7/04_phobos.png, lazy-cheeser/t9/result.json
