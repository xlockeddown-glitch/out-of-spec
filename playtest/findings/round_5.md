# Playtest round 5 (r5_20261222-190400)

20 findings from agent playtests, merged to 20 issues. Agent reports add to Ryan's playtests; they do not replace them.

## Cards

| card | model | start | findings |
| --- | --- | --- | --- |
| speedrunner | cloud | fresh | 4 |
| animal-lover | cloud | fresh | 4 |
| completionist | cloud | fresh | 5 |
| controller-only | cloud | fresh | 2 |
| detail-hunter | cloud | unlocked | 4 |
| co-op-guest | cloud | fresh | 1 |

## [high] 'Silk ready: click the tank' is not true any more
- kind: bug; seen by 1: animal-lover
- ids: F5-animal-lover-1
- state: unmarked
- The phone, the dome's status card and every tank's text say the silk is ready and to click the tank. Three clicks on the tank only bring the lens closer: 483 spools before and after. A click on the small spool beside it takes the silk (484). Tried twice, once on main f4a35d20. Text: scripts/autoload/GameState.gd:12302 and scripts/dome/dome_interior.gd:638. The look up close came with PR 793 (batch 21); the words stayed. Suggestion: 'take the spool beside the tank', or let the click on a ready tank take it.
- evidence: animal-lover/animal2/log, animal-lover/mainchk/log, animal-lover/animal1/00_hungry_dome.png

## [high] The farm writes an engine error every frame while a prompt shows
- kind: bug; seen by 1: speedrunner
- ids: F5-speedrunner-1
- state: unmarked
- Whenever any [E] prompt is on screen on the farm, the engine writes 'Rect2 size is negative' with a stack trace, again and again: 30 to 1,600 times in a run of a few minutes, on every farm run of this round, new farm and day 60. The player sees nothing, but the log file fills up, and a real error would drown in it. Cause: the Liar sign's label is empty on most days, and ZoomLabel._words_px() (scripts/world/zoom_label.gd:115) then answers (6, -6), which verb_prompt.gd:87 turns into a box. Seen on main f4a35d20 too (158 times in 30 s). From PR 804. Suggestion: skip labels with no text in VerbPrompt.label_under().
- evidence: speedrunner/mainchk/log, speedrunner/rect_b/log, speedrunner/speed1/log, speedrunner/large2/log

## [high] The words for placing furniture are hidden under the status card
- kind: bug; seen by 1: completionist
- ids: F5-completionist-1
- state: unmarked
- Placing a piece in the house writes 'Click to place, R to rotate, Esc to cancel' and every refusal ('Something is already there.', 'That is outside the room.', 'Needs 3 decor slots, 2 available.') at the top left corner, where the dome's status card covers them. The player sees a red square, clicks, and nothing happens and nothing is said. scripts/dome/house_wing.gd:80 puts the line at (20, 20). Seen in the first room and in a bought one, alone and with two players, and on main. The line is old (slice 331); the rooms of PR 806 send many more people there. Suggestion: write into the dome's bottom line.
- evidence: completionist/place/01_ghost.png, completionist/place/03_room_full.png, completionist/room/03_ghost.png

## [med] A friend can spend 3,000 CR and no phone says so
- kind: confusion; seen by 1: co-op-guest
- ids: F5-co-op-guest-1
- state: unmarked
- A guest bought the Sun room. The shared wallet went from 59,996 to 56,996 CR on the host's screen while the host stood in the house panel, and neither phone said a word. Only the ROOMS page names the buyer ('PLAYER 2 bought it on day 62.'), if the host thinks of looking there. A showpiece and a finish do post a line. GameState.buy_house_room() (scripts/autoload/GameState.gd, 'func buy_house_room') has no post_phone. Two real games on one computer; alone it is silent too, on main. PR 806. Suggestion: one line like the showpieces' with who and how much.
- evidence: co-op-guest/duoD_host/06_host_house_after.png, co-op-guest/duoh_host/log, co-op-guest/mainchk/log

## [med] A Line of Your Own: buttons that can't be pressed look ready
- kind: confusion; seen by 1: completionist
- ids: F5-completionist-3
- state: unmarked
- TAKE 1, TAKE 5 READINGS and NAME No. 2 STANDARD-BEARER keep the bright ink when they do nothing: line_ui.gd:161 gives the disabled face the normal ink on purpose. The reason the table isn't ready stands there twice, the second time in amber on cream, which is hard to read. The panel also changes size from page to page. In the pairing panel a chip says READY and LET THEM MEET is bright while both gauges say NO WINDOW.
- evidence: completionist/line/00_pairing.png, completionist/line/01_line_measure.png, completionist/line/02_line_after_reading.png

## [med] Dispatch states a measurement that isn't so
- kind: confusion; seen by 1: speedrunner
- ids: F5-speedrunner-3
- state: unmarked
- On day 1 a message says 'The rover is inside tolerance but outside our guard-banded acceptance limit' while the phone shows +0.00 degrees, IN TOLERANCE. It is picked at random (data/dialogue_dispatches.json:75, disp_12; disp_11 does the same with a TUR). In a game about measuring, a player will go and look for the fault. Suggestion: send disp_12 only while the reading is in the guard band.
- evidence: speedrunner/speed1/log

## [med] On the small moons several named things are plain boxes
- kind: look; seen by 1: detail-hunter
- ids: F5-detail-hunter-2
- state: unmarked
- On the outer moons, the belt and Deimos the ice hatch, the balance and scale and the sealed can are signs over plain grey boxes, two of them over the same one, beside a dock and a camp made with care. Phobos deck 2 is close to black. The signs of PR 804 now name things that can't be told apart. The place is older than today.
- evidence: detail-hunter/zones2/01_deimos.png, detail-hunter/zones2/02_asteroid_belt.png, detail-hunter/zones2/03_outer_moons.png, detail-hunter/phobos/02_below2.png

## [med] The bottom line goes on talking about the dome under open panels
- kind: confusion; seen by 1: completionist
- ids: F5-completionist-2
- state: unmarked
- With the House, the pairing tank or the finish picker open, or while standing in the Cellar, the line at the bottom still says 'Click the bench to calibrate ...' or the name of the last thing pointed at, such as 'Kitchen'. While placing furniture it is the only line that can be read, and it is about the bench. scripts/dome/dome_interior.gd:11. Old, more visible with 806 and 808.
- evidence: completionist/pair/02_house.png, completionist/detail1/02_cellar.png, completionist/pad1/05_pad_house.png

## [med] The dome is crowded with signs, and the same word comes three times
- kind: look; seen by 1: detail-hunter
- ids: F5-detail-hunter-1
- state: unmarked
- Day 1 has 17 signs in the dome and day 60 has 27. Along the back wall HUMIDITY hangs three times, ANGLE three times and SOIL twice, with nothing to say what each is for, and one SOIL hangs over the certificates. On a grown farm FAB, TRAYS and CALIBRATION BENCH hang in front of the Terracotta Knee's tank instead of over the bench. '+14 more' is too small to read. PR 804 with the tank wall. Suggestion: one sign for each bay ('Wall gauges'), and none in front of a tank.
- evidence: detail-hunter/dome/00_dome.png, detail-hunter/feed/00_cup_in_hand.png, detail-hunter/speed1/06_dome_day1.png

## [med] Three rare spiders are plain boxes next to detailed ones
- kind: look; seen by 1: animal-lover
- ids: F5-animal-lover-3
- state: unmarked
- Low-G Titan, Brass Glint Reticle and Rime Carapace Spinner are built from boxes in one color (scripts/dome/rare_spider_look.gd). From across the dome that passed. The close look (PR 793) shows it, and the Titan has a smear of shadow under it. PR 819 (plush look) may replace them.
- evidence: animal-lover/animal1/06_guest_close.png, animal-lover/animal2/02_near_spinnertank.png, animal-lover/animal2/05_near_brassglintreticle.png

## [med] Up close the spider is often behind her own scenery
- kind: look; seen by 1: animal-lover
- ids: F5-animal-lover-2
- state: unmarked
- The lens goes to the tank, not to her. She waits by her dish behind a plant or a crystal block, so a player who came to look at her sees half of her or less: the first tank and the Cobalt Sentinel, both with the hungry pose. PR 802 (real molts) and 793. Suggestion: clear the line from the lens to the waiting place, or wait on the near side of the dish.
- evidence: animal-lover/animal1/01_close_hungry.png, animal-lover/animal1/03_sentinel_close.png, animal-lover/animal1/04_sentinel_later.png

## [low] At the largest text the panels cover the phone, and its log shows two lines
- kind: look; seen by 1: completionist
- ids: F5-completionist-5
- state: unmarked
- The quest list, the controls and the actions menu lie over a part of the phone, more so at the largest size, and the phone's log is left with one or two lines. Nothing is cut off and nothing leaves the screen: no label was outside the picture in the dome or on two farms. Dr. Lin's second line touches the ring round the mother's list in the pairing panel.
- evidence: completionist/large2/01_open_actions.png, completionist/large2/02_open_quests.png, completionist/large2/04_farm_60.png, completionist/large1/14_pairingtankclick.png

## [low] Close is written five ways
- kind: confusion; seen by 1: controller-only
- ids: F5-controller-only-2
- state: unmarked
- CLOSE (Esc), CLOSE, CLOSE [Esc], Close and BACK (Esc), depending on the panel, and Ship's radio is in mixed case where the others are in capitals. All of them close with the same button.
- evidence: controller-only/pad1/04_pad_pairing.png, controller-only/large2/05_long_list.png

## [low] END THE DAY leads the dome menu but only says to go to the farm
- kind: suggestion; seen by 1: speedrunner
- ids: F5-speedrunner-4
- state: unmarked
- In the dome the actions menu opens with END THE DAY at the top and lit. Pressing it answers 'Go to bed from the farm, not the dome, the tunnels or a menu.' (scripts/autoload/CoopBeds.gd:70). Suggestion: put it last in the dome, or take the player home. Old.
- evidence: speedrunner/speed1/07_end_day.png

## [low] In the caves the phone shows one job of four
- kind: confusion; seen by 1: detail-hunter
- ids: F5-detail-hunter-4
- state: unmarked
- The job board on the phone has room for one row in a zone and two on the farm, with four offers and a very small scroll knob, and the accept button's letters are tiny. PR 817 made room for the log at the cost of this.
- evidence: detail-hunter/detail1/06_mine.png, detail-hunter/zones3/00_lava_tubes.png

## [low] Money and dangers are worded differently from zone to zone
- kind: confusion; seen by 1: detail-hunter
- ids: F5-detail-hunter-3
- state: unmarked
- 'the farm has 1 fans' (scripts/world/colony_mine.gd:509). A heater 'costs 40 credits' where the fan costs CR (ice_depth.gd:404, ice_caves.gd:335, mine_depth.gd:695, aquifer_depth.gd:477). The danger line is 'Cold 0 %.' in one zone, 'COLD: Cold 0 %.' in another and 'THIN AIR: Air 0 % used.' in a third. Old.
- evidence: detail-hunter/zones1/log, detail-hunter/zones3/log

## [low] Read the Probe says the same thing twice
- kind: confusion; seen by 1: speedrunner
- ids: F5-speedrunner-2
- state: unmarked
- The quest's row on the phone reads: 'Walk up to the soil probe just outside the plot, on its south side, and read what it says. ... On foot, walk up to the soil probe just outside the plot, on its south side, and look at what it says.' The offer and the first step are the same sentence (data/dialogue_dispatches.json:253 and data/quests.json:83, 1061). Old text, seen on seeds 11 and 52.
- evidence: speedrunner/speed1/00_start.png, speedrunner/speed2/log

## [low] The Brazilian Black is blue
- kind: look; seen by 1: animal-lover
- ids: F5-animal-lover-4
- state: unmarked
- The real Grammostola pulchra is velvet black. The model is painted in slate blue to pale blue (assets/voxels/brazilian_black.glb, five blues), and the cyan tank light brings it out. Old model; the close look makes it plain.
- evidence: animal-lover/animal2/01_near_brazilianblacktank.png

## [low] The shop says 'You have none' of a chair that stands in the room
- kind: confusion; seen by 1: completionist
- ids: F5-completionist-4
- state: unmarked
- BUY counts only what is in the box, not what is placed: 'Chair ... You have none.' with two chairs in the house. scripts/ui/house_ui.gd:409. Suggestion: 'None left to place, 2 in the house'. Old.
- evidence: completionist/pair/02_house.png

## [low] Three prompts in one pile beside the rover
- kind: confusion; seen by 1: controller-only
- ids: F5-controller-only-1
- state: unmarked
- On foot at the rover the prompts Dip the tank, Get in rover and Pour fuel stand on top of each other over the rover. Most of the time only Get in is wanted. Suggestion: show the other two after the first, or only with the can in hand. Old.
- evidence: controller-only/fin/04_camp_track_finish.png
