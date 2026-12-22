# Playtest round 1 (r1_20261213-221604)

40 findings from agent playtests, merged to 39 issues. Agent reports add to Ryan's playtests; they do not replace them.

## Cards

| card | model | start | findings |
| --- | --- | --- | --- |
| controller-only | grok | fresh | 7 |
| first-timer | fable-cli | fresh | 14 |
| co-op-guest | grok | fresh | 6 |
| graphics | fable-cli | unlocked | 13 |

## [high] Host and sleep do nothing when accepted
- kind: bug; seen by 1: co-op-guest
- ids: F1-co-op-guest-1
- state: noise (playtest state had no open farm; hosting and sleeping work in the game)
- CO-OP opened on CLOSE. Left, then ui_accept, moved the white focus box to HOST THIS FARM (06:06) and then to GO TO BED (06:08). Both times the body stayed "GO TO BED ends the day. No farm is open." No address appeared, the day stayed Day 1, and hud_log_new stayed empty. The unfocused labels are dim text, and the focused one looks pressable. After cmd go_to_bed the panel reopened the same way, focus back on CLOSE. Guess: ui_accept only moves focus on this panel, or the buttons no-op with no message.
- evidence: co-op-guest/02_coop_open.png, co-op-guest/03_coop_host_try.png, co-op-guest/04_coop_bed_try.png, co-op-guest/08_coop_after_bed.png, co-op-guest/09_end.png, co-op-guest/result.json

## [high] No join path and no address
- kind: confusion; seen by 1: co-op-guest
- ids: F1-co-op-guest-2
- state: fixed (slice 339 (PR 569))
- The only co-op screen says hosting lets friends join this farm while you play, and that anyone who knows your address can join, so share it only with friends. The buttons are GO TO BED, HOST THIS FARM, and CLOSE (F7 or Esc). There is no join control, code field, or address before or after the host try. Pause, the visible F1 page, the field phone, and the character picker also have no guest, join, or ownership line. This run stayed solo in the rover (on_foot false). Guess: a join flow exists off these screens.
- evidence: co-op-guest/02_coop_open.png, co-op-guest/03_coop_host_try.png, co-op-guest/05_pause_wording.png, co-op-guest/06_controls_coop.png, co-op-guest/07_picker.png, co-op-guest/result.json

## [high] Quests panel is empty on Day 1 and says a quest comes 'with the morning' when it is already morning
- kind: confusion; seen by 1: first-timer
- ids: F1-first-timer-1
- state: fixed (slice 339 (PR 569))
- Step 8-10: at DAY 1 06:17 the Quests panel reads 'No open quests. A new one comes with the morning.' A newcomer has no stated objective. The only pointer is the small dispatch log line 'Notices are up on the farm board.' Guess: the playtest state (everything unlocked, lab 99) may be why no starter quest shows.
- evidence: first-timer/03_quests_panel.png, first-timer/result.json

## [med] "No farm is open" while the farm is on screen
- kind: confusion; seen by 1: co-op-guest
- ids: F1-co-op-guest-3
- state: noise (playtest state had no open farm; hosting and sleeping work in the game)
- place is farm. The field, farm notice board, and dome are visible, and the phone shows LOS CLEAR, uplink lag 50 ms, full signal, 1 000 000 CR, and CRED: PROVISIONAL, 33% to TRUSTED. The co-op line still says no farm is open and puts that next to "GO TO BED ends the day" without saying sleep is blocked or what would open a farm. cmd go_to_bed returned the same sentence, "No farm is open." Hosting did not change it.
- evidence: co-op-guest/01_farm_arrival.png, co-op-guest/02_coop_open.png, co-op-guest/04_coop_bed_try.png, co-op-guest/08_coop_after_bed.png, co-op-guest/result.json

## [med] Actions menu is documented only as LB+RB
- kind: confusion; seen by 1: controller-only
- ids: F1-controller-only-3
- state: fixed (slice 338 (PR 568))
- The controls header says LB+RB together open the actions menu for verbs that have no button of their own. No keyboard key is named on that line. The menu was not opened this run.
- evidence: controller-only/05_controls_focus.png, controller-only/06_controls_arrow.png

## [med] After the controls sheet, I left pause open and showed no inventory
- kind: confusion; seen by 1: controller-only
- ids: F1-controller-only-2
- state: fixed (slice 338 (PR 568))
- Dispatch says Press F1 for the controls, and F1 opened CONTROLS. Close is labeled F1 or Esc. The next steps were Enter, Escape, then I. The inventory shot is the pause menu again, focused on RESUME, with no inventory panel. Guess: Escape closed the sheet and opened pause, and I was swallowed or is the wrong inventory key. The visible portion of the sheet does not name an inventory key.
- evidence: controller-only/02_till_hint.png, controller-only/05_controls_focus.png, controller-only/06_controls_arrow.png, controller-only/07_inventory_focus.png

## [med] Badlands ground is one flat colour
- kind: look; seen by 1: graphics
- ids: F1-graphics-1
- state: fixed (slice 341 (PR 570))
- At about (-70, 1.5, -118), 09:32 to 10:01, the whole screen is a single ochre fill with no texture and no visible relief, only very faint broad bands. Three to five small props per screen (a striped rock mound, a squiggle, grey-green stubs). Suggestion: pebble scatter, crack or ripple decals, tone patches, and a few larger mesas.
- evidence: graphics/09_drive_c.png, graphics/10_far_on_foot_scale.png, graphics/11_walk_a.png, graphics/14_end.png

## [med] Command refusals never reached the HUD
- kind: bug; seen by 1: co-op-guest
- ids: F1-co-op-guest-4
- state: fixed (slice 340 (PR 572))
- upgrade_house with tier 1 returned "'upgrade_house' has a bad tier." (the logged arg was 1.0). ask_master_audit returned "The master audit needs Accredited credibility (currently Provisional)." go_to_bed returned "No farm is open." The end snapshot at DAY 1 06:20 still has an empty hud_log_new, and the co-op panel did not gain those lines. The upgrade string is raw action text. None of the three say guest or host. Guess: the tier and credibility lines are progression gates.
- evidence: co-op-guest/result.json, co-op-guest/08_coop_after_bed.png, co-op-guest/09_end.png

## [med] Controls guide: pad L3 listed for both 'Get out of the rover' and 'Run'
- kind: confusion; seen by 1: first-timer
- ids: F1-first-timer-8
- state: fixed (slice 338 (PR 568))
- Step 4-6: under ON FOOT, 'Get out of the rover, or back in' shows PAD L3 and 'Run' also shows PAD L3. Guess: either a real clash or a press/hold split that the guide does not explain. Not tested with a pad.
- evidence: first-timer/02_controls_guide.png

## [med] Controls sheet lists the same buttons for different verbs
- kind: confusion; seen by 1: controller-only
- ids: F1-controller-only-4
- state: fixed (slice 338 (PR 568))
- In ON FOOT, Get out of the rover is F / L3 and Run is Shift / L3. D-pad left is listed for Tether and for Next seed. Space and R3 are listed for Jump and for Drill, till, plant or harvest. While driving, Space did till and then plant, which matches the till hint and the farming row. The shared buttons were not tried against each other.
- evidence: controller-only/05_controls_focus.png, controller-only/06_controls_arrow.png, controller-only/02_till_hint.png

## [med] F8 biome map has no legend and leaves a region untinted
- kind: confusion; seen by 1: graphics
- ids: F1-graphics-5
- state: fixed (slice 341 (PR 570))
- The overlay tints Badlands tan and Frost Flats cyan, but the top-right region stays untinted behind a ruler-straight diagonal edge. With the overlay off, the ground looks the same on both sides of that edge. Guess: it is a third biome with no overlay colour, or the overlay mesh ends there. There is no colour key, only the 'Biome map (F8)' label.
- evidence: graphics/07_drive_b.png, graphics/08_biome_overlay.png

## [med] Farm dome has much coarser voxels and blocks the view
- kind: look; seen by 1: graphics
- ids: F1-graphics-4
- state: queued (the cute look (PR 587) has a smooth dome; it still covers the field's corner (no slice yet))
- The dome at the bottom right of the start view is built from blocks roughly two to three times the size of the rover's and other props' voxels, so it reads as a different scale. It also covers the lower corner of the field and is cut off by the phone panel. Its cyan glow at dawn looks good.
- evidence: graphics/00_start.png, graphics/01_dawn_start.png, graphics/03_swapped_mode_scale.png, graphics/05_morning_same_spot.png

## [med] First objective not reached; driving 'forward' takes you away from the notice board
- kind: confusion; seen by 1: first-timer
- ids: F1-first-timer-3
- state: fixed (slice 339 (PR 569))
- Step 13: holding forward 3 s moved the rover about 22 m (z 2.0 to -19.9), off the plot field and up to a brick wall, away from the notice board. No marker or arrow points at the board. This is partly my script's choice; I never tried driving to the board, so whether it gives a clear objective is untested.
- evidence: first-timer/04_after_first_move.png, first-timer/result.json

## [med] First-timer runs start in an everything-unlocked state
- kind: suggestion; seen by 1: first-timer
- ids: F1-first-timer-13
- state: fixed (slice 342 (PR 571))
- The first snapshot shows 1 000 000 credits, lab level 99 and all seven zones unlocked, with 'PLAYTEST: everything unlocked' in the log. This persona cannot judge the real new-game opening from that state; a fresh-save option for this card would give truer findings.
- evidence: first-timer/result.json, first-timer/00_start.png

## [med] Frost Flats and farm grass are flat and low in detail
- kind: look; seen by 1: graphics
- ids: F1-graphics-2
- state: fixed (slice 341 (PR 570))
- Frost Flats at 08:42 to 09:06 is a pale grey-teal fill with sparse white dashes that read as stray pixels, and haze washes out contrast. The farm grass at 08:22 is a flat saturated green beside the crisply textured tilled field, so the two detail levels clash. Suggestion: subtle noise or frost-crack patterns on both.
- evidence: graphics/06_drive_a.png, graphics/07_drive_b.png, graphics/05_morning_same_spot.png

## [med] Headlights show no visible change at dawn
- kind: bug; seen by 1: graphics
- ids: F1-graphics-3
- state: fixed (slice 338 (PR 568))
- After pressing rover_lights at 06:03 on the farm, the shot looks identical by eye to the one before: no beam, glow or lit ground. Unconfirmed: the shot followed the press with no wait, so the lights may not have rendered yet (guess), or they are too weak at dawn.
- evidence: graphics/01_dawn_start.png, graphics/02_dawn_lights_on.png

## [med] No on-screen onboarding at start; the only hints are small lines in the phone's dispatch log
- kind: confusion; seen by 1: first-timer
- ids: F1-first-timer-2
- state: fixed (slice 339 (PR 569))
- Steps 0-3: after 4 s nothing appears on the playfield (00 and 01 are identical). 'Press F1 for the controls.' and 'Notices are up on the farm board.' sit in the dispatch log between a flavour message and 'PLAYTEST: everything unlocked'. Nothing says what to do first or which way to go. The 'FARM NOTICE BOARD' world label is visible at lower left and is the one clear cue.
- evidence: first-timer/00_start.png, first-timer/01_opening_hints.png

## [med] Pause keyboard focus skips Reduced effects
- kind: bug; seen by 1: controller-only
- ids: F1-controller-only-1
- state: noise (Reduced effects sits above Resume and is reached with Up; tested in 338)
- Escape opens PAUSED with RESUME (Esc) highlighted. One Down moves the highlight to SAVE AND QUIT. Reduced effects, the row between the blurb and RESUME, never highlights and names no key. Guess: that switch is click-only. SAVE AND QUIT is one Down from the opening focus and also names no key; Enter was not pressed, so activation is untested.
- evidence: controller-only/03_pause_focus.png, controller-only/04_pause_down.png

## [med] Phone panel is full of unexplained jargon for a first-timer
- kind: confusion; seen by 1: first-timer
- ids: F1-first-timer-6
- state: fixed (slice 340 (PR 572))
- From the first frame the phone shows 'STEERING DRIFT (AS-FOUND)', 'MPE ±4.00° ACCEPT ±3.20° (80 %)', 'CRED: PROVISIONAL, 33 % to TRUSTED', 'JOB BOARD opens at TRUSTED', 'LOOM (needs The Gossamer Link, the relay dish)' with no explanation. Drift went from +0.00° to +0.17° after the first drive with nothing saying why or whether it matters.
- evidence: first-timer/00_start.png, first-timer/04_after_first_move.png

## [med] Visible controls page has no co-op row
- kind: confusion; seen by 1: co-op-guest
- ids: F1-co-op-guest-5
- state: noise (F7 is listed lower in the controls guide)
- open_controls plus a 0.8s ui_down hold left the list on FARMING and BUILDING AND STONE, plus "LB + RB together open the actions menu." Close is labelled F1 or Esc. F7, host, join, and guest are not on that page. A scrollbar is visible, so more rows may sit below. Guess: co-op bindings are further down; this hold did not reveal them. The dispatch log only says "Press F1 for the controls."
- evidence: co-op-guest/06_controls_coop.png, co-op-guest/result.json

## [low] One frame-rate dip to 12 fps
- kind: bug; seen by 2: first-timer, graphics
- ids: F1-first-timer-14, F1-graphics-12
- state: noise (single frame-rate dip; watch in round 2)
- result.json reports fps avg 57.5, min 12.0 over 35 samples. Guess: a single hitch at load or during a screenshot; the run does not show when it happened.
- evidence: first-timer/result.json, graphics/result.json

## [low] 'RELAY: STOCK ...' is cut off with an ellipsis on the phone
- kind: look; seen by 1: first-timer
- ids: F1-first-timer-7
- state: fixed (slice 340 (PR 572))
- The relay status line reads 'RELAY: STOCK ...' in every shot, so its meaning is lost. Guess: text truncation, not intended wording.
- evidence: first-timer/00_start.png, first-timer/10_end.png

## [low] Controls guide clips its last visible row and opens with a pad-only tip
- kind: look; seen by 1: first-timer
- ids: F1-first-timer-9
- state: fixed (slice 338 (PR 568))
- The list cuts through a row at the bottom edge (half-hidden text above the Close button), with only a thin scrollbar to show there is more. The header line 'LB + RB together open the actions menu' gives no keyboard equivalent on a keyboard run. The panel's right edge also slightly overlaps the phone frame.
- evidence: first-timer/02_controls_guide.png

## [low] Cyan beam from the rover ends in mid-air and crosses labels
- kind: look; seen by 1: graphics
- ids: F1-graphics-7
- state: queued (art pass (no slice yet))
- The beam from the rover antenna stops abruptly at a fixed length. It points straight up on the farm and sideways out in the biomes, so its meaning is unclear (guess: it points at the relay). It draws across the '[F] Get in rover' label and through the player's body. Suggestion: fade the tip and draw it behind labels.
- evidence: graphics/01_dawn_start.png, graphics/03_swapped_mode_scale.png, graphics/10_far_on_foot_scale.png, graphics/09_drive_c.png

## [low] Dish beside the tall tower looks detached and off-style
- kind: look; seen by 1: first-timer
- ids: F1-first-timer-10
- state: queued (art pass (no slice yet))
- After walking to the tower pads, a brown crescent with a dark flat face hangs to the right of the tower top with a visible gap, and reads smooth and unshaded next to the voxel tower. Guess: it is the relay dish and is meant to be mounted.
- evidence: first-timer/07_after_drive.png, first-timer/10_end.png

## [low] Dispatch log wraps the percent sign onto its own line
- kind: look; seen by 1: controller-only
- ids: F1-controller-only-7
- state: fixed (slice 340 (PR 572))
- Plant and set-point lines break so % sits alone on the next line. The relay row reads RELAY: STOCK ... with the rest cut off. Same wrap is on the pause and controls shots.
- evidence: controller-only/03_pause_focus.png, controller-only/04_pause_down.png, controller-only/05_controls_focus.png, controller-only/06_controls_arrow.png

## [low] Dotted shadows next to soft ones
- kind: look; seen by 1: graphics
- ids: F1-graphics-11
- state: queued (art pass (no slice yet))
- The rover's shadow in Frost Flats and the shadows under the dark blue rock cluster and a signpost show a dotted screen-door pattern, while other shadows in the same shots are soft blobs.
- evidence: graphics/07_drive_b.png, graphics/06_drive_a.png

## [low] Duplicate get-in prompt on foot
- kind: look; seen by 1: graphics
- ids: F1-graphics-10
- state: fixed (slice 340 (PR 572); PR 637 did the first-start hint: scripts/main_farm.gd tractor_hint_line)
- Near the rover, a floating '[F] Get in rover' label and a bottom caption 'F: get in the rover' show at the same time.
- evidence: graphics/03_swapped_mode_scale.png, graphics/10_far_on_foot_scale.png, graphics/13_after_swap.png

## [low] Install silk spool names no key
- kind: confusion; seen by 1: controller-only
- ids: F1-controller-only-5
- state: fixed (slice 340 (PR 572); slice 355 (PR 586) gave the button its key, F3)
- The field phone labels ZERO STEERING [R] and ENTER DOME [Tab]. INSTALL SILK SPOOL has no bracketed key. LOOM is greyed, names no key, and says it needs The Gossamer Link. Neither button was pressed. Guess: spool install needs a click. R and Tab were not pressed, so those labels are unchecked.
- evidence: controller-only/00_start.png, controller-only/01_open_prompts.png, controller-only/02_till_hint.png

## [low] Interact with nothing in range gives no feedback
- kind: confusion; seen by 1: first-timer
- ids: F1-first-timer-4
- state: fixed (slice 338 (PR 568))
- Step 17: pressing interact (E) in the rover beside the wall changed nothing: no HUD line, no prompt, no log entry (hud_log_new empty at step 20). A newcomer cannot tell whether the key works.
- evidence: first-timer/05_after_interact.png, first-timer/result.json

## [low] On-foot hints work well; reuse the pattern for the first objective
- kind: suggestion; seen by 1: first-timer
- ids: F1-first-timer-12
- state: fixed (slice 339 (PR 569))
- Step 21 onward: getting out shows a world prompt '[F] Get in rover', a bottom caption, and a log line; later the caption becomes 'On foot. The rover is 32 m away.' This was the clearest guidance in the run. The same style of caption pointing at the notice board at start would fix the missing first objective.
- evidence: first-timer/06_after_get_out_in.png, first-timer/07_after_drive.png

## [low] Possible clipping: player into rover, machine into mesa
- kind: bug; seen by 1: graphics
- ids: F1-graphics-8
- state: queued (art pass (no slice yet))
- Both are guesses from single angles. In Badlands, after walking back to the rover, the player's lower body is hidden in the rover's roof and antenna area. West of the farm field at 06:13, the third grey machine in a diagonal row is cut by the edge of the big maroon mesa and may be inside it. The two mesas are also nearly black at dawn.
- evidence: graphics/12_walk_b.png, graphics/13_after_swap.png, graphics/04_side_view.png

## [low] Set-point hint does not say which bracket raises
- kind: confusion; seen by 1: controller-only
- ids: F1-controller-only-6
- state: fixed (slice 340 (PR 572))
- The till line says [ and ] change the starting set point. After ], the log moved from the planted 40% line to irrigation set point 41% with target 40%. The sheet labels [ as Set point down. ] is past the scrolled area. The key worked; the hint omits direction.
- evidence: controller-only/02_till_hint.png, controller-only/03_pause_focus.png, controller-only/06_controls_arrow.png

## [low] Smooth low-poly shapes mixed with voxel props
- kind: look; seen by 1: graphics
- ids: F1-graphics-6
- state: queued (art pass (no slice yet))
- White ice hexagons and sheets, the blue pool, grey-green stubs and a flat tan slab are smooth untextured polygons, sitting beside voxel rocks, trees and the rover. The ice sheets look like unfinished placeholders. Suggestion: voxelise them or give them a stepped edge.
- evidence: graphics/06_drive_a.png, graphics/07_drive_b.png, graphics/11_walk_a.png

## [low] Some path lamps are lit in daylight
- kind: look; seen by 1: graphics
- ids: F1-graphics-9
- state: fixed (slice 341 (PR 570))
- At 08:42, four lamps at the lower left glow yellow while two lamps further up are dark. Guess: the lamps do not all follow the same day and night switch.
- evidence: graphics/06_drive_a.png

## [low] Till while on foot does nothing, silently
- kind: confusion; seen by 1: first-timer
- ids: F1-first-timer-5
- state: noise (the game does say: On foot. Get in the rover first.)
- Step 31: holding rover_till for 3 s on foot, 32 m from the rover, gave no refusal line and no visible change (hud_log_new empty at step 34; 07 and 08 match apart from the clock and animals). A line such as 'Get in the rover to till' would help. I did not test tilling from the rover.
- evidence: first-timer/07_after_drive.png, first-timer/08_after_till.png, first-timer/result.json

## [low] Tool Roll gives no hint how to use a tool
- kind: confusion; seen by 1: first-timer
- ids: F1-first-timer-11
- state: fixed (slice 340 (PR 572))
- Step 35-37: the Tool Roll lists four tools, three with the same wrench icon and an unexplained 'Reference standard' subtitle. There is no prompt for selecting, equipping or using one; only 'CLOSE (I or Esc)'.
- evidence: first-timer/09_inventory.png

## [low] Tractor drive summary is unreadable
- kind: look; seen by 1: co-op-guest
- ids: F1-co-op-guest-6
- state: fixed (slice 340 (PR 572))
- CHARACTER AND TRACTOR lists Top speed, Acceleration, Braking, Turning, and Wading with no numbers. Beside them the word Base is stacked as clipped letters and repeated down the column. Head, body, chassis, power, and wheels are marked as looks only and say they do not change driving. The sheet covers the field phone, so that clock and credit line are cut off. No guest or ownership line is on this screen.
- evidence: co-op-guest/07_picker.png

## [low] Worth keeping: farm at dawn, tilled field, rover and player scale
- kind: suggestion; seen by 1: graphics
- ids: F1-graphics-13
- state: noise (praise, not an issue: keep the dawn farm look)
- The farm at 06:03 to 06:13 looks best: warm low light, long shadows, cyan dome and pad glow, and readable props. The tilled field texture and grid are crisp at dawn and at 08:22. The player stands about as tall as the rover, which reads right. The ice-fishing spot with its cyan highlight and '[E] Fish' prompt is clear. Props out in the biomes (rock ring, mound) are smaller than the rover; a few bigger landmarks would help.
- evidence: graphics/01_dawn_start.png, graphics/04_side_view.png, graphics/05_morning_same_spot.png, graphics/10_far_on_foot_scale.png, graphics/07_drive_b.png
