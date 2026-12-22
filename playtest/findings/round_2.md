# Playtest round 2 (r2_20261216-195558)

22 findings from agent playtests, merged to 22 issues. Agent reports add to Ryan's playtests; they do not replace them.

## Cards

| card | model | start | findings |
| --- | --- | --- | --- |
| explorer | grok | unlocked | 5 |
| bug-hunter | sol-6.2 | fresh | 4 |
| world-layout | fable-cli | unlocked | 3 |
| co-op-host | astra-6.3 | fresh | 3 |
| economy-balance | sol-6.2 | fresh | 7 |

## [med] Day 1 quest notices repeat themselves and break at the sign-off
- kind: bug; seen by 1: bug-hunter
- ids: F2-bug-hunter-1
- state: fixed (slice 346 (PR 579): scripts/quests/quest_engine.gd new_quest_line says the step once and puts Masa's sign-off on its own line; Odalys's quest is titled The Audit on File)
- Each Lin notice is one log line that repeats its instruction. First Water repeats the till-and-plant line and "The cistern waters planted ground at dawn." Read the Probe repeats "Click the soil probe in the plot and read what it says." First Calibration repeats the bench-calibration line. Odalys's quest is titled "Warmly, Dispatch." Masa's notice ends "- Desk 4, MASA Till a cell of the plot with the rover." with the sign-off glued to the objective. The start shot's dispatch log shows that Masa/Odalys run-on.
- evidence: bug-hunter/result.json, bug-hunter/00_start.png

## [med] Day-1 quests and the Lin sell line never name a credit amount
- kind: confusion; seen by 1: economy-balance
- ids: F2-economy-balance-4
- state: fixed (slice 351 (PR 582): scripts/quests/quest_log.gd rows show the pay or no pay; scripts/autoload/GameState.gd lin_bin_quote gives the unit prices)
- Quests panel lists Earn the tractor, LIN First Water, LIN Read the Probe, ODALYS Warmly Dispatch, and MASA Public-Lease Orientation, each with an objective and no CR figure. Phone also posts VANCE Every Sticker Counts and LIN First Calibration with no amount. Day 2 adds LIN The Thirsty Probe, MASA As-Found Not As-Wished, and MASA The Sticky Catch. The thirsty-probe line says an out-of-spec probe makes crops sell to Dr. Lin for less, with no price. The empty sell returned 0, so a unit price was never shown. Guess: story jobs pay 0, and the row should say so.
- evidence: economy-balance/03_quests_rewards.png, economy-balance/result.json, economy-balance/05_end.png

## [med] Field-cal-pad walk has no readable direction
- kind: confusion; seen by 1: world-layout
- ids: F2-world-layout-1
- state: fixed (slice 349 (PR 578): scripts/world/place_bearing.gd gives the pad's distance and direction in the hint; the pad has a floating name)
- From 06:10 through 06:27 the hint says to run to the field cal pad and only counts distance to the rover: 18 m at the notice board, 33 m at the four-way crossing, 36 m while facing the dome. The notice board's floating FARM NOTICE BOARD / NEW label is readable. The sign boards at the board fork and at the crossing do not show words in these wide shots. Four short turns at that crossing (06:16 to 06:27) moved rover distance only from 33 m to 36 m. The dome and cyan door are the landmark straight ahead, so they read as the destination. The coupling was then picked up after about 2 s more walking from that view, and fitted back at the rover by 06:40.
- evidence: world-layout/02_notice_board.png, world-layout/03_station_square.png, world-layout/04_lab_yard.png, world-layout/result.json

## [med] Host panel lists three join addresses and no public one
- kind: confusion; seen by 1: co-op-host
- ids: F2-co-op-host-1
- state: fixed (slice 350 (PR 580): scripts/ui/coop_ui.gd host_text labels each address, local network first, and gives the public one or how to find it)
- After HOST THIS FARM the panel said it was hosting on UDP port 24711 and that friends on the network join <address 1> or <address 2> or <address 3>. The addresses are unlabeled, and 'or' treats them as interchangeable. The next sentence says internet friends join your public address and that the router must forward that port, but no public address is shown. The same text was still up on day 2 after sleep. Guess: <address 2> is the LAN address, and <address 1> and <address 3> are a virtual adapter and a tailnet address, so a friend given the wrong one cannot join.
- evidence: co-op-host/04_coop_hosting.png, co-op-host/05_bed_morning.png

## [med] Interact on foot says to get in the rover that will not start
- kind: confusion; seen by 1: bug-hunter
- ids: F2-bug-hunter-2
- state: fixed (slice 348 (PR 581): scripts/autoload/FarmCommands.gd on_foot_line names the drive coupling and the field cal pad while the tractor is locked)
- With the tractor still missing its part, interact with nothing in range logged "On foot. Get in the rover first." That fired once while the quests panel was open (open_quests, interact, open_quests during the walk) and again on a second interact at the field cal pad right after "TRACTOR: Picked up the drive coupling." In range, the pad shot shows "[E] Pick up the drive coupling" and the hint "Press E to pick up the drive coupling · On foot. The rover is 20 m away." The first in-range interact did pick the part up. The refusal points at boarding, which get_out_in and get_into_rover both refuse until the part is fitted.
- evidence: bug-hunter/result.json, bug-hunter/01_at_pad.png

## [med] Path signs stay illegible at every crossing shot
- kind: look; seen by 1: world-layout
- ids: F2-world-layout-2
- state: queued (slice 349 (PR 578) made the path signs readable; the market, lab and dome names wait for the plaza labels lane (feat/plaza-labels-belt))
- Wide shots show sign boards at the station four-way, the badlands edge from the cab, and the landing approach. None of the faces resolve into words. Zone changes show up as dispatch lines only: Entering Badlands at 06:56 near rover (17, 28), Entering Landing Field at 07:20 near (-11, 92). The 07:32 landing shot (rover near (8, 110)) frames the lit gantry, pad lights, and yellow dashed road, and no place-name sign. This drive never showed a readable market, lab, dome, pad, or landing name. The dome shape and the gantry still work as landmarks once you are on them. Passing the pad also logged that the tire gauge needs the WD-1 reference gauge and that Bram sells it, with no place named for Bram.
- evidence: world-layout/03_station_square.png, world-layout/05_square_from_cab.png, world-layout/06_market_square.png, world-layout/07_landing_sign.png, world-layout/08_end.png, world-layout/result.json

## [med] Rover and dome gates block the purse before any price
- kind: confusion; seen by 1: economy-balance
- ids: F2-economy-balance-5
- state: fixed (slice 348 (PR 581): scripts/autoload/FarmCommands.gd on_foot_line quotes the price for buy_pump and Bram's stocked standards and says what is needed first)
- The run stayed on foot. Forward 3s then shift-run 4s left the hint on "Hold Shift to run to the field cal pad" and "The rover is 42 m away." Interact logged "On foot. Get in the rover first." Boarding logged "The tractor won't start - it needs a part" (the designed lock). The tool roll had no drive coupling. buy_pump and buy_standard use that same get-in line, so those sinks stay shut until the pad is done, and neither line includes a price. Decor points at the dome house instead. First gates actually printed are level gates: loom needs lab level 40 (lab is level 1, 0 XP, 50 XP for level 2), job board at TRUSTED, CAREFUL at Calibration 5, CALIBRATE card at Robotics 15 and Calibration 10.
- evidence: economy-balance/02_inventory_coupling.png, economy-balance/04_skills_unlocks.png, economy-balance/05_end.png, economy-balance/result.json

## [med] Starting 500 CR never moved
- kind: balance; seen by 1: economy-balance
- ids: F2-economy-balance-1
- state: noise (every trade and buy call in the run was refused, so no credits moved; ruled out by Ryan (PR 582))
- Field phone and snapshots stay on 500 CR from day 1 06:03 through day 2 06:07. Deltas: trade_buy stone 1, trade_sell stone 1, trade_buy crystal_ore 3, trade_sell crystal_ore 3, upgrade_house 1 all return "That didn't work. Try it again from its panel." and change 0. buy_decor decor_shop_bunk returns "Use the house in the dome." buy_pump and buy_standard return "On foot. Get in the rover first." sell_harvest_to_lin on an empty harvest bin returns 0. Sleep pays nothing. No action quoted a price.
- evidence: economy-balance/result.json, economy-balance/01_start_credits.png, economy-balance/03_quests_rewards.png, economy-balance/05_end.png, economy-balance/driver.log

## [med] Surface area names appear while driving in the lava tubes
- kind: bug; seen by 1: explorer
- ids: F2-explorer-1
- state: fixed (slice 347 (PR 577): scripts/autoload/CoopRovers.gd _sample_biome skips the rover on a zone trip)
- After the tractor entered the lava tubes (scene basalt_tunnels.tscn, place lava_tubes), the HUD and phone posted 'Entering Badlands.', 'Entering Farm.' and 'Entering Lab Quarter.' several times. Each snapshot still said place=lava_tubes. It looks like the surface area check keeps running underground, probably mapping tunnel coordinates onto the farm map (this cause is a guess). The player is told they are on the farm while inside a cave.
- evidence: explorer/result.json, explorer/04_map_edge.png, explorer/07_end.png

## [med] Trust line fell from 33% to 30% on the idle sleep
- kind: balance; seen by 1: economy-balance
- ids: F2-economy-balance-3
- state: fixed (slice 351 (PR 582): scripts/autoload/GameState.gd has no overnight trust loss; a sleep leaves trust unchanged and each change gives its reason)
- Day 1 phone reads CRED provisional, 33% to TRUSTED, beside 500 CR, and JOB BOARD opens at TRUSTED. After go_to_bed the day becomes day 2, the log says Saved., credits stay 500, and the phone reads 30% to TRUSTED. No job was completed. Snapshots do not store this percent. Cause of the 3-point drop is not shown. Guess: idle-night decay, or a scripted day-2 hit. Guess for the pre-tractor change: 0, so sleeping before the tractor job does not move the job-board gate backward.
- evidence: economy-balance/01_start_credits.png, economy-balance/04_skills_unlocks.png, economy-balance/05_end.png, economy-balance/result.json

## [low] Bed line says the day ends at once while waiting for friends
- kind: confusion; seen by 1: co-op-host
- ids: F2-co-op-host-3
- state: fixed (slice 350 (PR 580): scripts/ui/coop_ui.gd bed_text says what changes once friends join)
- With hosting already on and the strip saying WAITING FOR FRIENDS, the panel still said GO TO BED ends the day. Pressing it alone moved the clock from day 1 06:07 to day 2 06:04, the HUD said Saved, save_mtime advanced, and hosting stayed on. The panel never said what sleep does once a friend is in. Guess: the wait-for-everyone rule is absent until someone has joined, so a host cannot read it while setting up.
- evidence: co-op-host/04_coop_hosting.png, co-op-host/05_bed_morning.png, co-op-host/result.json

## [low] Fitting the drive coupling is logged twice
- kind: bug; seen by 1: bug-hunter
- ids: F2-bug-hunter-3
- state: fixed (slice 346 (PR 579): scripts/main_farm.gd no longer adds its own line; scripts/autoload/GameState.gd tractor_fit posts it once)
- The fit logged both "Drive coupling fitted. The tractor starts." and "TRACTOR: Drive coupling fitted. The tractor starts." on the HUD, and the plain sentence again on the phone. Pickup was logged once ("TRACTOR: Picked up the drive coupling.") and the tractor-controls line once. The end shot's dispatch log shows both fit sentences. The fit worked, and the following get_out_in boarded the rover.
- evidence: bug-hunter/result.json, bug-hunter/02_end.png

## [low] Lights on foot does not use the on-foot refusal
- kind: confusion; seen by 1: bug-hunter
- ids: F2-bug-hunter-4
- state: fixed (slice 348 (PR 581): scripts/main_farm.gd gives rover_lights the on-foot refusal before the headlights line)
- On foot beside the locked tractor, rover_till and rover_fill each logged "On foot. Get in the rover first." The rover_lights press in that same burst logged "The rover's headlights are automatic here: on at night and in storms." No later shot shows a headlight change. Guess: the lights action answers with that rule before the on-foot check till and fill use.
- evidence: bug-hunter/result.json, bug-hunter/01_at_pad.png

## [low] Long holds covered little ground; the rover often ended stopped
- kind: confusion; seen by 1: explorer
- ids: F2-explorer-4
- state: noise (the hub is closed in by rock walls with colliders, so the rover stopping there is by design; not reproduced in slice 347 (PR 577))
- Two forward holds (18 s total) and later pushes left the rover inside about 30 m of the tunnel hub. Positions ranged from (-1.5,22.5) to (-19.6,-5.9) to (-14.9,-21.0), and SPEED read 0.0 m/s in later shots. The rover is probably stuck against tunnel walls or bridges (guess). No edge, void or fall-through was reached. Black void shows beyond the rock walls but stayed walled off.
- evidence: explorer/04_map_edge.png, explorer/05_edge_push.png, explorer/06_along_edge.png, explorer/07_end.png, explorer/result.json

## [low] Quest messages posted again on entering the tunnel
- kind: bug; seen by 1: explorer
- ids: F2-explorer-2
- state: fixed (slice 346 (PR 579): scripts/autoload/GameState.gd phone_replay_lines leaves out quest, job and tractor notices on a scene change; a few ordinary lines still replay by design)
- On the move into the lava tubes (06:35 snapshot), the HUD posted the First Calibration, Warmly Dispatch, Public-Lease Orientation, 'PLAYTEST: everything unlocked', coupling and tractor-controls messages a second time. They had already been shown at start or a few steps earlier. The game seems to replay them on each scene change.
- evidence: explorer/result.json

## [low] Quest notices repeat the objective and the dispatch log clips them
- kind: look; seen by 1: economy-balance
- ids: F2-economy-balance-7
- state: fixed (slice 346 (PR 579): scripts/quests/quest_engine.gd new_quest_line says the step once; scripts/ui/field_phone_hud.gd scrolls long notices instead of clipping them)
- Phone and HUD quest grants append the objective twice. Example: First Water states the till-and-plant line, then states it again at the end of the same notice. Read the Probe, First Calibration, As-Found, and The Sticky Catch do the same. The quest panel states each objective once. The dispatch log cuts these long lines off mid-sentence, which is where a payout would have to be read.
- evidence: economy-balance/result.json, economy-balance/03_quests_rewards.png, economy-balance/05_end.png

## [low] Repeated LOS / LIFT / BEACON prompts fill the dispatch log
- kind: suggestion; seen by 1: explorer
- ids: F2-explorer-5
- state: fixed (slice 346 (PR 579): scripts/ui/field_phone_hud.gd drops a repeated press-key line for 8 s and logs LOS only once it holds for 2 s)
- 'LIFT: press E to ride it down to depth 6.', 'SYS: LOS lost' and 'BEACON SPOT: press E...' each posted 2-3 times during short driving. Together with the wrong area names, they push useful lines out of the 5-line dispatch log.
- evidence: explorer/06_along_edge.png, explorer/07_end.png

## [low] Skills header says total level 31 at 0 XP
- kind: look; seen by 1: economy-balance
- ids: F2-economy-balance-6
- state: fixed (slice 351 (PR 582): scripts/player/cosmetics.gd total_level counts only levels above 1, so a new game reads 0)
- The skills panel title reads Total level 31 while Lab, Calibration, Uncertainty, Robotics, and Metrology Theory each read level 1, 0 XP, 50 XP for level 2. The phone lab line says level 1. More rows sit below the fold. Guess: the total adds many level-1 tracks. As printed, day 1 looks far along the unlock ladder.
- evidence: economy-balance/04_skills_unlocks.png

## [low] Solo roster names no rover, and the 500 CR balance is never called shared
- kind: confusion; seen by 1: co-op-host
- ids: F2-co-op-host-2
- state: fixed (slice 350 (PR 580): scripts/ui/coop_ui.gd players_text names the rover and SHARED_CREDITS_LINE says the credits are shared)
- The only player line while hosting alone reads PLAYER 1, HOST, YOU, FARM, with no labels. It does not name a rover. The strip stayed CO-OP WAITING FOR FRIENDS (F7) while the host drove the one tractor, and it did not say who was driving. The field phone showed one 500 CR figure from the start through host, sleep, drive, and stop host. The co-op panel and the phone never say that balance is shared. CRED on the phone is lab credibility: PROVISIONAL, 33% to TRUSTED on day 1, then 30% on day 2 beside the hygrometer-expiry notice. The credit count stayed 500.
- evidence: co-op-host/00_start.png, co-op-host/04_coop_hosting.png, co-op-host/05_bed_morning.png, co-op-host/08_driving_host.png, co-op-host/09_end.png

## [low] Trade and house-upgrade refusals blame the panel
- kind: bug; seen by 1: economy-balance
- ids: F2-economy-balance-2
- state: fixed (slice 348 (PR 581): scripts/autoload/FarmCommands.gd bad_argument_text names the argument that was rejected)
- The four trade calls and upgrade_house 1 returned the panel sentence above. driver.log instead refused trade_buy and trade_sell for bad units, and upgrade_house for a bad tier. The run passed item ids with a count, and tier 1. Those calls never reached a price, and the returned sentence does not say the argument was rejected.
- evidence: economy-balance/driver.log, economy-balance/result.json

## [low] Tunnel mouth crossed with no clear 'you are underground' moment
- kind: confusion; seen by 1: explorer
- ids: F2-explorer-3
- state: fixed (slice 347 (PR 577): scripts/autoload/GameState.gd _crossing_line posts Entering Lava Tubes once at the mouth)
- Holding forward plus steer right for 4 s, then pressing interact, moved the run from the farm straight into the lava tubes (scene change, rover at -1.5,0,22.5). The first tunnel message was only 'LIGHTS: press L...'. There was no 'Entering Lava Tubes' line, while the wrong surface names did appear later. The tunnel hub (notice board, way down, lift, beacon rack) is clearly labelled, though.
- evidence: explorer/01_crossed_mouth.png, explorer/result.json

## [low] Use the notice-board label style for place names
- kind: suggestion; seen by 1: world-layout
- ids: F2-world-layout-3
- state: fixed (slice 349 (PR 578): scripts/world/place_labels.gd names the pad, the Badlands, the gantry and Bram's stall; the hint points at the pad)
- Give the field cal pad, the badlands edge, and the landing gantry the same camera-readable floating label the farm notice board already has. While the hint says to run to the pad, point that hint at the pad (direction or meters) instead of only reporting rover distance. Put Bram's stall on a sign if the tire-gauge line is going to name him.
- evidence: world-layout/02_notice_board.png, world-layout/03_station_square.png, world-layout/05_square_from_cab.png, world-layout/07_landing_sign.png
