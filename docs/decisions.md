# Design decisions

Short log of calls that shape code and data. Newest first.

## 2026-12-27 Nearby actions on a controller (slice 813)

On the farm and in walkable tunnels, LB + RB opens HERE when the prompt has a menu action. A takes the first row. The other rows include everything folded into "+N more". Each row keeps the same tractor until the menu closes. A gray row says why it stopped working. The usual groups still have all their rows.

At a low tank, move down to Dip the tank before pouring. Open the menu again and press A to calibrate. Pouring or driving changes the fuel, so a new dip is needed. The pump keeps A outside the menu.

## 2026-12-23: Pictures for the other three endings (slice 579)

Naming the Standard-Bearer, signing the Dealer Agreement and hanging the compliance sign each get a chapter card and a picture: `bearer`, `breeder` and `wild`. They follow the same rules as the five of slice 576.

- **In the table they stand before `export`,** so an old farm with everything open still sees the export card first and has the rest marked as seen. They are all in the notebook.
- **`wild` is open while the sign hangs.** Taking it down closes the chapter again; the card itself shows once.

## 2026-12-23: Story chapter pictures (slice 576)

The main story's five chapters each get one drawn picture: `assets/ui/chapters/arrival`, `trusted`, `approx`, `silk` and `export` (WebP, 1280 x 720, at most 400 kB each).

- **An exception.** Concept art is a reference and stays out of the game. These five were drawn for the game, in the house style, and are shown only on the chapter card.
- **No words in a picture.** Titles and lines are the game's own text, so they can be read at every text size and changed without a new drawing.
- **Vance and the four inspector robots** had no fixed look before. The ones in "The Silk Standard" are the starting point when they get figures of their own.
- `assets/ui/chapters/README.md` says what each picture shows, what was asked for and its SHA-256. `tools/chapter_art.py` cuts a drawing to size and writes the sum. A replaced picture has to be looked at again.

## 2026-12-22: Alien spiders have an ideal climate

- **Decided (Ryan):** the alien morphs keep the ideal climates they have in the game, and `docs/canon.md` now lists them. The question came up with the Crystal Weaver, (24 ± 1.5) °C and (68 ± 4) %, and the Basalt Thermal-Vent, (34 ± 0.4) °C and (22 ± 1.5) %. No number changed.
- **Where the numbers come from:** the tolerances are the Worldbuilding bible's. The set points are the game's own playtest values, except the Cobalt Sentinel's, which comes from real care sheets (see its `_source`). They may still be tuned in `data/tarantula_species.json`; change canon's table with them.
- **What no longer holds:** "ideal set points stay `null`" in the 2026-11-21 entry on the morphs, and the notes in `docs/design/larder.md` that the Orbital Silk-Spinner has no climate numbers.

## 2026-12-22: Older notes that no longer hold

- **Every spider has a dome tank.** `NO_DOME_TANK` is empty since the ceiling tanks (`GuestTanks`): the Runner, the Brass Glint Reticle and the Low-G Titan Carapace now molt, give silk and are on the lab sitter's round. The older entries that keep them or the Spinner out no longer hold. The list stays, for a species that is caught before its tank is built.
- **Going to bed** is END THE DAY, first in the actions menu of every scene, and takes a second press on its own page. The F7 panel is no longer the only way.

## 2026-12-21: Slice 391 follow-up: Rick Stewart, and pay for letting the Old One go

- **The keeper is Rick Stewart** (Ryan). This replaces the placeholder name everywhere a player sees it, and phone messages are signed RICK. The id stays `rill` in saves, data and code, so farms that already started the quests carry on.
- **Letting the Old One go pays 2000 CR** [PLACEHOLDER], once, on top of the quest reward both endings give (`release_cr` in `data/downstream.json`). A kept one sells for 900 to 3234 CR, about 1900 CR for an average size at 5 stars. So letting it go beats a typical sale, and only a bigger, better one is worth more in the bag. Rick names the pay before the choice. Farms that already let it go get nothing extra.

## 2026-12-21: Slice 394: Repeat barrels, grades and hauling

- **Back to the pad.** Selling First Barrel to Roz permanently completes the quest. E at the capped well opens the same screen for repeat runs. The span, valve and trim carry over. The scale spring shifts, the pressure settles and the gauge takes a knock. The host mixes fresh local randomness with the world seed once per run and saves the draw. All numbers and lines in `data/marmalade_run.json` are [PLACEHOLDER].
- **Two checks.** The stamped weight tests the tank scale. Listening follows true pressure, and a WD-1 check applies only to the current valve setting. The clock counts only wax actually pumped outside the green band as cloudy, even on the last partial tick. Draining removes the same fraction of clear and cloudy wax.
- **One drum.** Sealing at a reading of at least 390 kg starts two days of rest. Load on foot with your tractor parked within 6 m. The drum rides opposite the can rack. Losing the tractor, lending it underground or losing its driver on disconnect returns the load to the pad. Only a parked delivery at Bram’s bay clears the drum.
- **Bram’s slip.** The worse of the stamp error and cloudy share sets the price per true kg. A allows up to 1 % off and 5 % cloudy for 0.50 CR/kg. B allows up to 4 % off and 30 % cloudy for 0.35 CR/kg. C pays 0.20 CR/kg. The slip shows both results after sale and stays up through the next run.
- **Saves and co-op.** Protocol 144 shares `marmalade_state` and keeps `marmalade_secret` and `barrel_secret` on the host. A farm without the new fields continues First Barrel where it left off. Repeat barrels use the original tank jobs and their save format.

## 2026-12-21: Slice 391: Downstream, seven quests with Rick Stewart

- **What's in it.** Rick Stewart, the young keeper of the river works, stands by the pump house and gives seven quests in a row: catch a river fish, hear that the panel is fine, find the lying gauge, prove the meter, set the panel's range, balance the plant, and the Old One in the lake. Rules in `scripts/quest/downstream_case.gd`, lines (all placeholders) in `data/downstream.json`, quests in `data/quests.json`, moods in `data/character_rill.json`, the figure in `scripts/npc/npc_figure.gd`. Rick trusts the panel at first and learns to check. The name is new here; Rick goes by they/them.
- **Beats, not a second set of rules.** The quests look at what slices 389 and 390 already record (gauges tested, meter proved, range set, balance good). A beat, once marked, stays marked, so later drift never takes a quest back. A farm that did the pump or plant work first gets those beats at once and only has the talks left.
- **The WD-1 is lent, not given.** Bram's shop is the only place that sells it. When Rick hears about the two gauges they lend theirs for good, but it only works at the pump and the plant; the farm's own standards don't change.
- **Two choices, no wrong one.** Episode 6: the first clean water goes to the farm or the colony, and the choice may change until water made after it is sent there. Episode 7: keep the Old One or let it go. Both pay the same quest reward; a kept Old One can be sold, and letting it go pays extra (see the follow-up above).
- **The Old One.** While its quest is open, any line cast in the lake by any player has it on, at any level, until one is landed. Only the player who caught it may let it go; the host removes that very fish and the catcher's own copy follows. If it was sold or its catcher is away, anyone may finish the quest by keeping it.
- **Alone, Rick reads the panel out.** With one player on the farm, the pump and plant screens carry Rick's reading of the instruments. It uses only what the screen shows, never the hidden values, and doesn't say which instrument lies.
- **Co-op.** `downstream_state` is shared on `downstream_changed`; the three `downstream_*` commands run on the host and need the player on foot within 3 m of Rick. PROTOCOL 144.

## 2026-12-21: Slice 390: The clean water plant (rules)

- **What's in it.** An automated plant on the river pump's pad whose screen only knows what four lying instruments tell it: a filter gauge stuck at 0 (checked with WD-1, cartridge swapped), a panel set to the wrong 4-20 mA range (fed 4/8/12/16/20 mA, compared with the nameplate's 0-60 L/min, range set), a tank level sensor that reads wrong (dipped, zeroed, dipped again), and a timed balance run (in = clean + waste) that says which way the gap goes but never which instrument lies. Rules in `scripts/quest/water_plant.gd`, numbers and lines (all placeholders) in `data/water_plant.json`.
- **Hidden values stay on the host.** The true clog, stuck gauge, panel range, sensor error, tank litres and drift way live in `river_secret.plant`, which `FarmSync.capture` never sends. Only their effects (gauge shown, panel readings, sensor level, dip, balance totals, litres delivered) reach `river_state.plant`, `view()` and reply lines. Guests send `plant_*` commands; the host answers.
- **Clean water goes on top of the free water.** The free morning cistern refill is unchanged. Plant water sent to the farm lands on top of it, up to 200 L over capacity [PLACEHOLDER]; the next morning's refill sets it back to capacity as before, so the plant can only ever add. Water can also be sold to the colony at 0.5 credit per litre [PLACEHOLDER]. A save may now hold `cistern_liters` up to capacity + 200 L; the cistern gauge shows full above capacity.
- **Drift, floor 30 %.** While running, the filter clogs, the sensor drifts and the panel range creeps every day, so output falls until the player rechecks and fixes them. Drift never clears a passed check (the player finds out by checking again), never touches the pump's own values, and output never falls below 30 % of full. An idle plant does not age. It never breaks for good.
- **Old saves.** `river_state.plant` and `river_secret.plant` are optional on load; `RiverPump.wake` fills the plant in and draws its secret from the world seed plus host-only randomness (a guest knows the world seed, so the seed alone must not decide it), saved once, without changing the pump's own 389 draw.
- **The balance run is a proving run.** Its clean water goes back to the river, so it never fills the tank and cannot be farmed for sellable water. A day's output counts only what the tank has room for (a full tank makes 0 and adds nothing to `total`). The host wakes the pump and runs the plant's day at every day start, wherever the host is.

## 2026-12-21: Slice 389: The river pump, its two gauges and the flow meter

- **What's in it.** A pump house on the west bank with a gauge before and after the pump, a pipe line east toward the future plant, and a flow meter with a weighed tank to prove it. Rules in `scripts/quest/river_pump.gd`, numbers and lines (all placeholders) in `data/river_pump.json`, the place in `scripts/world/river_pump_site.gd`, the panel in `scripts/ui/river_pump_ui.gd`.
- **Pressure.** Pump on: before = 60 − 1 per speed notch, boost = 6 per notch, after = before + boost (kPa). Healthy is a TRUE boost of 90 to 110 kPa (15 to 18 notches). Flow is the boost above 60 kPa, up to 50 L/min; under 60 kPa nothing moves, above the band the relief valve hisses. Pump off: both gauges stand at the same 60 kPa.
- **One gauge lies, and the seed picks which.** The plan says one gauge reads high. Here the liar is either the "after" gauge reading 21 to 30 kPa high or the "before" gauge reading 21 to 30 kPa low. Either way the boost looks healthy at the start speed while the pipe only dribbles, so the player can't learn the answer once and reuse it. Its own salt (`river_pump`), nothing shared with the well.
- **Ways to find it.** Turn the pump off (two gauges on one still line must agree), listen, look at the water at the pipe's end, or test each gauge against the WD-1 with the hand pump (the existing Pump to Points game, three points, 5 kPa limit). Only the test and trim need the WD-1. A trimmed gauge must be tested again before it counts.
- **Flow meter.** It counts 8 to 15 % too much. Time water into the weighed tank (120 L, tare 20 kg, 1 L taken as 1 kg), compare, set the meter factor, prove again within 2 %. The stopwatch is up to 1 s out each run, so a run under 60 s proves nothing (it costs its time, and the last good run stands) and a longer run is a better one; too long by the stopwatch and the tank spills.
- **Honest clues.** The sound, the water at the outfall and the tank scale follow the true flow. Only the two dials and the meter can be wrong.
- **Co-op and saves.** `river_state` is shared on `river_changed`; `river_secret` stays with the host and is never sent. Every job goes through FarmCommands on foot. A save without the pump wakes one on load, and one saved under other numbers is put right there (settings brought into range, results that no longer fit dropped), so editing the data file can't lock a farm out. As with the well, the secret can be worked out from the world seed; co-op is friends, accepted.
- **Ground.** The station and the plant's pad (x −32 to −22, z 5 to 10.6, staked, empty) can't be dug or built on. An old save with something there gets it cleared with its refund, as at the river (slice 388). The four farm boulders are placed by the seed, and on about seven farms in ten one stood on or right by it: only that boulder is drawn again, so every other boulder on a saved farm stays where it was. What the moved one lands on in an old save goes back to stock.
- **Left for later.** Slice 390 reads `RiverPump.ready`, `gauges_ok`, `meter_ok`, `true_flow_lpm` and `meter_lpm` and builds on the pad; slice 391 adds the keeper, quests and rewards. No XP or money here, and the gauges don't drift yet.

## 2026-12-21: Slice 385: First Barrel, the pump and tank on the finished well

- **What's in it.** Once the well is capped, E on its pad sets up a pump and a tank on a platform scale. The pump fills the tank over game time and stops itself when the scale reads 400 kg. Roz check-weighs the tank on her own scale and the claim office pays by the true kg. Rules in `scripts/quest/barrel_case.gd`, text and numbers in `data/first_barrel.json`, the scene in `scripts/world/barrel_site.gd`, the screen in `scripts/ui/barrel_ui.gd`, models by `tools/voxgen/build_barrel.py`. All numbers and lines are [PLACEHOLDER].
- **Right at empty, wrong when full.** The well gauge (384) had a wrong zero. This scale has a right zero and a wrong span: 4 to 8 notches of 2 % either way, drawn from the world seed and kept on the host with the true mass (`barrel_secret`). The smallest error already puts an unchecked tank outside the 390 to 410 kg Roz takes.
- **The test weight.** A stamped 50 kg weight can be hung at any fill. The screen shows what the scale makes of it, and the span screw turns only while it hangs. One notch is 1 kg on the weight, so the right notch reads exactly 50; one notch out still sells.
- **Nothing is a dead end.** A short or full tank is refused with both scales' numbers and a true hint. The player can trim, pump on, or let 20 kg run back down the well. A float stops the pump at 480 true kg.
- **Time.** Set up 1 h, hang the weight ¼, let some out ¼, sale ½, wait 1. Pumping runs at 40 kg an hour on the farm clock, also while the players are away or asleep, and a phone line says when it stops.
- **One tank, sold on Mars.** The claim office buys it here. Nothing says what the wax is used for, and nothing leaves Mars (the "Still to ask Ryan" line under Quest lines below is still open: silk is the first export). Repeat barrels, grades and hauling are a later slice.
- **Names.** Everything is `barrel_*`, because `pump` already means the farm's fuel pump (375) and the river pump (389).
- **Co-op.** Shared `barrel_state` syncs on `barrel_changed`; the reading moves in 2 kg steps, so a filling tank sends little. Each job carries what the screen showed (reading, span, weight, pump) and is refused if the tank has changed. As with the well, the secret is not cheat-proof.
- **Seams keep dry.** `ClaimCase.draw_secret` now skips spots by the river, the lake and the wash. Only the draw changed: a save from before this slice keeps its seams, wet ones too, and the pad search still copes with them.

## 2026-12-21: Slice 379: The Maybe, episode 7 and the ending

- **Everyone Agrees.** Eight thermometers match because Tibby set them all by one old brass thermometer from her teacher, Professor Pell. A gap in its red thread makes it read 12.0 °C high. Agreement between copies proves nothing, so the case is solved with Dr. Lin's certified thermometer, ice water (0.0 °C for everyone) and a new spare nobody has set. The fix is to retire the old one and recall its work.
- **The ending.** Once all seven cases are solved, the case board offers Tibby's one-line form and a choice: frame the old thermometer on the Wall of Sorry, or keep it on the shelf with a label. Neither is better, and there is no XP. Then her kettle works the first time. The done text stays on the board, so a player who was away can read it later.
- **One choice per farm.** Any player in the shed can choose, the first choice stands, and it takes two presses. The host decides and everyone sees it at once. New co-op command `maybe_sign_out`; PROTOCOL 140 (main was 139 when this merged).
- **Saves.** `maybe_ending` is a new saved field ("", "wall" or "lesson"), kept outside `maybe_state` because that dictionary is matched key for key. Old saves load with no choice made. A choice in a save without all seven cases solved is refused.
- **[PLACEHOLDER] numbers.** The choir reads 60.0 in 48.0 °C tea and 12.0 in ice water. All of it lives in `data/maybe_cases.json`.

## 2026-12-20: Slice 383: walking figures, buildings, and a dome talk when Dr. Lin leaves

- **The talk ends with a line from her.** A conversation opened face to face with Dr. Lin in the dome (the local player in the dome with her there) does not stay live once she has walked out: the screen stays up, her goodbye line (`leaving_line` in `data/character_lin.json`) shows, the offers, choices and gifts are gone, and only Close is left, focused. An action already on its way finishes first and its reply still shows. If she comes back into the dome, the ended talk stays ended.
- **She does not wait.** Holding her for an open screen would, in co-op, hold her for everybody, so she keeps her round; this needs no new co-op message, and the saved shape is unchanged.
- **Scope.** Only that face-to-face dome talk: a phone or farm talk is unchanged, and so is Kestrel's.
- **Dr. Lin's midday stop moved** from behind a rock to open ground by Bram's bay (`data/npc_rounds.json`), which changes the length of her round. A farm saved in the middle of her day may show her walking on once to the new place; the next morning puts her right. The saved and sent shapes are the same, so PROTOCOL stays. Two builds of the same PROTOCOL can show her a few metres apart, as after any change to a round.
- **Figures walk round what players built.** A stop with a building on it moves to the nearest free ground, and a figure whose stop is walled in stands outside the wall. Nobody is ever stuck. A long way round can make a figure late, and it then goes on to the stop for the hour. Host and guests work the same way round out from the same buildings, so nothing new is saved or sent. Building on a spot where somebody stands is refused.

## 2026-12-20: Slice 384: The Marmalade Patch drill rig, well gauge and pressure

- **What's in it.** After a good stake, E by the seam sets up a drill rig on a 6 m pad (3×3 cells). Bolt it down, then hold the line pressure in the green band and drill three sections, adding a pipe after each. The well is then capped and done. Rules in `scripts/quest/well_rig.gd`, gauge maths in `scripts/quest/gauge_rules.gd` (shared with the river pump later), text and numbers in `data/well_rig.json`, the rig in `scripts/world/well_site.gd`, the screen in `scripts/ui/well_ui.gd` with `scripts/ui/pressure_dial.gd`. All numbers and lines are [PLACEHOLDER].
- **Pressure.** True kPa = 60 + 5 per valve notch + 6 per pipe in. The band is 110 to 130 kPa of TRUE pressure. Each pipe raises the back-pressure, so the valve has to come down again after it.
- **The gauge is wrong.** A hidden offset of 21 to 30 kPa, either sign, drawn from the world seed and kept on the host (`well_secret`, never sent to a guest). The offset is wider than the 20 kPa band, so any needle position inside the green misses. The WD-1 reference gauge (Bram's `reference_gauge`) checks the well gauge at the present valve setting; trim then makes them agree. A trim survives a reset.
- **No WD-1, still solvable.** Listen says low, right or high from the true pressure, and a burp under a green needle says the gauge reads high, a crack under a green needle says it reads low. The check and trim buttons only show with the WD-1; the screen says it's missing.
- **Outcomes.** Too low: burp, nothing drilled, nothing lost. Too high: crack, 3 of 6 mud lost; at 0 the hole caves in and drilling starts again from the top (the rig stays bolted, the trim stays). Reset pulls the rig down and starts again at any time. Nothing is a dead end.
- **Time.** Each job costs game hours (bolt 1, check and trim ¼, drill 1, pipe ½, reset 1, listen ½); the valve is free. A job the day can't fit is refused like other farm jobs.
- **Pad.** The pad is the 3×3 cells centred on the seam's cell, or the nearest clear one within 8 rings (16 m; the nearest middle in each ring wins, north rows first on a tie). 8 rings because the west river (slice 388) puts about one seam in seven in its "too near the water" band; the worst of seeds 1-40 needed 6, and the screen says how far off it went. Then no digging, stone or building there. The walker setting up is ignored when picking the pad (they stand on the seam to press E); other walkers and rovers block cells.
- **Co-op.** Shared `well_state` syncs on `well_changed`; every job goes to the host through FarmCommands and is allowed on foot. PROTOCOL 139 (main was 138 when this merged).
- **Honest clues.** The dial shows the gauge's reading (true + offset + trim), but every clue (listening, a burp or crack under a green needle) follows the TRUE pressure, so a lying gauge can always be found out, with or without the WD-1.
- **Listen costs time.** Listen is the fallback when there is no WD-1 and costs 0.5 h, so the gauge is the fast way. It is refused late in the day like the other timed jobs. The offset (21-30 kPa) is wider than the 20 kPa band.
- **Secret is not cheat-proof.** The offset is host-only on the wire and in guest saves, but it comes from the world seed, and a guest could also compute it from the shared well_state (dial - trim - true pressure). Co-op here is friends, not anti-cheat; accepted.
- **Stale-state guard.** `well_push` and `well_reset` carry what the screen showed, `[valve, pipes, depth]`. A push also carries whether a crewed section was under way, so a finish pressed as the other hand leaves never drills alone, and `well_listen` carries whether both hands were on the rig, so a free feel never turns into a paid listen. If the host's well differs, the job is refused (`moved_on`) and spends no time. The argument is optional when the rules are called directly.
- **Reuse.** `GaugeRules` and `PressureDial` know nothing of the well, so slice 389 (river pump and pipes) can use them as they are. Slice 385 (pump, tank, selling) may read a done `well_state` and its `hours`. The two-player split (one drills, one works the valve) is a later slice.

## 2026-12-20: Slice 381: The Marmalade Patch, rules, world and screen

- **What's in it.** Roz Tandy at her claim in the Badlands, about 119 m out on 229°. She phones on day 4. Something Orange: meet her, scoop a sample, read the empty and full hook, then pick the wax weight (tin minus empty; a wrong pick gives a hint and costs nothing). Two Lines and a Stake: shoot two bearings from a stopped rover with V, walk to where they cross and plant. Rules in `scripts/quest/claim_case.gd`, text in `data/claim_case.json`. Part B adds the scene, board and V key.
- **Secret on the host.** `claim_secret` (three seams, hook offset, wax) is drawn from the world seed, saved, and never sent to a guest. `claim_state` is shared and saved. The readings are stored in it so every player sees the same numbers.
- **Lines.** Two are kept. A new line from within 6 m of an old one replaces it, or else the oldest goes. A bad stake says why (planted off, mixed lines, too shallow a crossing, or the encoder) and can be pulled and tried again. After a good stake the board shows the seam and the true bearings.
- **Check post.** From the sighting mark the rover reads the painted 300.0° post plus its encoder error, any time after meeting Roz.
- **Quests are offered at once** when the claim changes, so they don't wait for the next sync. All numbers are [PLACEHOLDER].
- **Tolerance.** A stake is good within 0.75 m of the seam, and the yellow ring where the lines cross has that radius: with good lines, anywhere inside it passes. At 1 m, an encoder 1.4° out could still pass, and the player would never need the check post.
- **In tolerance, not fit for this job.** The steering's own limit is ±4°, which is fine for driving and over a meter out at 20 m. Zeroing leaves about 0.2°.
- **Layout.** The board and sign face south-east, toward the farm camera, and stand clear of Roz. The ground lines use the blue and purple of the board's map.
- **Why it missed.** Planted off: the crossing itself was good enough, or the stake is further from the crossing than the crossing is from the seam. Too shallow: the same bearing errors at a square crossing would have passed. Otherwise it's the encoder. Only the first cause that holds is told, so a stake planted far off bad lines can need two fixes.
- **V near the claim.** From weighing until the good stake, V from a stopped rover within 32 m of the claim shoots a claim line, not an ore survey. The prompt says which. After the good stake it surveys ore there again.
- **Wax.** Nothing says or hints that it's fuel (Ryan hasn't confirmed it).

## 2026-12-20: Slice 382: tank substrates

- **Bonus only (Ryan).** A spider molts sooner on a bed it likes. An empty floor or any other bed leaves the usual timing and calibration rules in place. No substrate is required.
- **Why molt time?** A wider tolerance would reward skipping calibration, and slower drift is hard to notice. The tank always shows molt progress.
- **Replacement.** The old bed goes to compost, not back into stock. If it came back, swapping the same two beds back and forth would give endless free Husbandry XP. Each lay still uses up a bought bed, so credits can buy Husbandry XP (15 XP for 20 or 30 CR). Ryan asked for a daily limit: each player gets at most 60 % of the XP between their current Husbandry level and the next from beds in one day [PLACEHOLDER], 30 XP at level 1. Past it a bed can still be laid, helps the molt and counts for quests, with no XP until the next day.
- **Lin's stock.** Only morphs with dome tanks get their canon substrates for now. The Cobalt Sentinel likes frontier moss and the Terracotta Knee likes rust sand. Other canon pairings can follow when their tanks arrive.
- **[PLACEHOLDER] numbers.** Moss costs 30 CR and sand costs 20 CR. A match multiplies molt time by 0.9. Laying a bed earns 15 Husbandry XP and Lin's moss quest pays 35 CR.

## 2026-12-20: Quest lines: Ryan's picks

- **Order.** The Maybe comes first. The rest of the order is a suggestion, not a decision: Marmalade Patch, The Second Opinion, Give or Take.
- **Names.** Official: Roz Tandy, Dr. Tibby Overton, Captain Ondine Quill, Pim, Nana Bea, Ballast. Rows are in `docs/canon.md`.
- **Marmalade Patch** is a new surface patch in the Badlands. Refining its wax into tractor fuel is an idea that Ryan hasn't confirmed.
- **The Second Opinion.** The colony is off from its published position by a small, funny, harmless distance. Nothing moves. The reveal comes after Orin's confession.
- **Still to ask Ryan.** Does Chet learn to measure? Did the first crew get home? When does Give or Take happen? Does marmalade stay on Mars until certified silk is the first export?

## 2026-12-20: Slice 377: The Maybe, heater, cannon and Wall of Sorry

- **Episodes 3 and 4.** The Hiccuping Heater (a dial that shows whole degrees, so a 21.4 °C cup reads 21) and The Seed Cannon (a loose clamp; ten shots spread ±10 cm around 120 cm). Both use the existing case rules unchanged. Each opens after the one before it, and each solve sends the next phone line. The "building" line comes only after the cannon.
- **Machines.** One machine stands at the machine spot: the open case's machine, or else the last solved one. The chute, robot and heater move to the side. The cannon, door and scale wait along the front rim (slice 402; spots [PLACEHOLDER]). Tibby's face belongs to the robot. Beans hang in the ceiling only while the cannon case is open.
- **Wall of Sorry.** A new station, `wall`, on the west wall south of the door. It shows one card per solved case in episode order, with the title, Tibby's mistake and the lesson, and the line "N of M cards pinned". It is read only for everyone and derived from `maybe_state.solved`, so there are no new saved fields or co-op messages and the PROTOCOL is unchanged. Every episode must have a `sorry` entry (DataManager checks), so episodes 5 to 7 add their cards automatically.
- **[PLACEHOLDER] numbers.** The heater dial reads 21 before the fix and 21.4 after. The cannon spread and all other readings live in `data/maybe_cases.json`.

## 2026-12-20: Slice 376: The Maybe, first playable part

- **What's in it.** Dr. Tibby Overton, her shed The Maybe in the Lab Quarter (walk in from a rover pad), the case board, bench, machine and speaking tube, and two episodes: Air Mail (zero drift) and Vance's Second Nose (backlash). Story text lives in `data/maybe_cases.json`; rules in `scripts/quest/maybe_case.gd`. Episodes 2 to 7 and the Wall of Sorry are slices 377 to 379.
- **No dead ends.** Readings cost nothing. A wrong cause or fix costs 1 hour and adds a clue, and the card stays crossed out. Cause cards stay locked until the needed readings are in, so every wrong guess comes after a fair clue. Tea skips to the next part of the day, so a solo player never has to wait for real.
- **Moods never block.** Tibby's mood changes after a wrong guess (frazzled) and a solved case (upbeat), but no `maybe_*` result depends on it.
- **Co-op.** The host owns `maybe_state`. A partner can hold the bench end; then the reading row waits for Compare and each side sees only its own number. Alone, Tibby holds the other end and rows are compared at once. Every command needs the player to be inside the shed. Who holds the bench is synced but never saved; it goes back to Tibby when the holder leaves.
- **How a player finds it.** One phone message from Dr. Overton, the first time the rover stops at the shed pad or on day 2, and one more when Air Mail is solved. Each is sent once per farm and saved.
- **Saves.** `maybe_state` and `maybe_invited` are new saved fields; old saves load with a fresh state. A save with an impossible case (wrong order, unknown card, impossible reading, a guess without the evidence) is refused with a reason.
- **[PLACEHOLDER] numbers.** Day parts start at 6:00 (with the game day), 11:00 and 16:00; a wrong guess costs 1 hour; the notebook keeps 24 rows; the invitation falls back to day 2; every reading and tolerance in `data/maybe_cases.json`.

## 2026-12-20: Slice 374: tractor fuel

- **Range.** [PLACEHOLDER] A full tank holds 20 L. Driving costs 0.004 L per horizontal metre, or 5 km per tank at base capacity. The power unit scales range and storms cut it to 70 %. The host charges for distance travelled, including autopilot. A dry tractor can brake and be towed. Dawn recharges the battery but leaves the tank alone. Missing tanks in old saves start full.
- **One tractor, one tank.** A lent farm rover uses its own tank and rack throughout the trip. The shared field rover keeps its separate tank, with no rack. [PLACEHOLDER] Starting a fresh field trip brings that tank up to at least 10 L. Joining a trip or borrowing a farm rover adds nothing.
- **Cans.** [PLACEHOLDER] Bram sells 10 L for 30 CR at his bay, on foot or parked. Each new farm rover starts with one spare. An older farm gets one on the host rover. Carry one can and rack one per farm rover. Walk up to any tractor to pour, from the hand first, then the rack on a separate pour. Leave the excess in the can and refuse with less than 0.5 L of room. A player short of the price with no can in hand or on their rover and under 1 L in their tank (true or on the gauge) gets a 4 L kindness can once a day.
- **The dash.** All rovers share one drifting unit, `rover_fuel_gauge`. [PLACEHOLDER] Drift is 0.06 L/day plus 0.00008 L/m, with 1 L MPE, 3 L maximum error and an initial 5-day interval. Clamp to the tank and round to 0.5 L. The phone colours and warnings follow the reading (amber below 25 %, red below 10 %). A late gauge gets the usual notice and a question mark. Autopilot prices a loop against the gauge. Only the real tank stops motion, so a fooled autopilot waits with its route until refuelled.
- **Dip, then calibrate.** The certified `fuel_dipstick` comes with the tractor and has its own drift and OIRM cycle. [PLACEHOLDER] It has 0.25 L marks, 0.125 L MPE and a 120-day initial interval. A dip costs 5 minutes and compares the two readings. On foot beside any stopped tractor on the farm or in the Basalt Tunnels, use **Dip the tank** (`-`) then **Calibrate fuel gauge** (`0`), or use the actions menu. A dip applies to that tank for the day and expires on driving, pouring, loading or use. Calibration goes through the usual uncertainty, traceability, record and XP rules. An overdue dipstick can adjust the gauge but breaks traceability. The one exception to "dip first" is the existing one-time audit grace, when the manager sets right whatever Vance would have cited. The bench and robots are refused.
- **Fair warning.** [PLACEHOLDER] At 1.5 L remaining (about 375 m at base range) the engine coughs. If the gauge reads higher, the tractor quotes it. At a displayed zero with fuel left, the engine keeps going and gets one dry line. The host remembers each clue per tank until refuelling and shares it through the phone. A pour suggests the dipstick only when the gauge is out of tolerance and its movement or promised space disagrees with the can. No clue gives away the actual liters. A pour does report what left the can: if fuel is left over, the tank is at the brim, which anyone can see, and calibrating still needs a fresh dip.
- **Slice 375** adds a farm pump and fuel growing with temperature.

## 2026-12-08: Test runner subsets (slice 238)

- `tests/run_tests.gd` takes `-- --only=<pattern>[,...]` (substring of a test file name, or a glob on the whole name). With no argument it runs everything, as before.
- It fails rather than guesses: an unknown or empty argument, `--only` before the `--`, or any pattern that matches no file exits 1 with no tests run.
- Subset runs keep the guard probe, script-error checks and throwaway settings paths, and print `SUBSET RUN` before and after. Parsing is in `tests/helpers/test_filter.gd`.

## 2026-12-06 — Zone ambience fixes: mine lamp re-entry, reduced effects setting, aquifer parenting (slice 195)

- **Mine lamp dim on re-entry:** `MineAmbience` ([scripts/world/mine_ambience.gd](../scripts/world/mine_ambience.gd)) now defines `_enter_tree()` to re-apply `_apply_lamp_dim()` and `_sync_state()` when re-entering the scene tree after `_exit_tree()` restored `Headlights.depth_dim_multiplier` to `1.0`. `ColonyMine._build_zone()` ([scripts/world/colony_mine.gd](../scripts/world/colony_mine.gd)) continues to call `apply(...)` on scene entry/rebuild.
- **Local `Reduced effects` setting:** Added `GameSettings` ([scripts/game_settings.gd](../scripts/game_settings.gd)), a local-only `ConfigFile` (`user://settings.cfg`, never in `SaveGame` or `CoopSession`) with `reduced_effects()` / `set_reduced_effects(enabled)` and a `bus().reduced_effects_changed` signal. Added a `"Reduced effects"` `CheckButton` (`ReducedEffectsButton`) to `PauseUI` ([scripts/ui/pause_ui.gd](../scripts/ui/pause_ui.gd)). Wired `MineAmbience` ([scripts/world/mine_ambience.gd](../scripts/world/mine_ambience.gd)) and `AquiferAmbience` ([scripts/world/aquifer_ambience.gd](../scripts/world/aquifer_ambience.gd)) to read `GameSettings.reduced_effects()` on entry and on every tree re-entry (the bus is disconnected while detached) and react live when toggled.
- **Aquifer ambience parenting:** Verified `FloodedAquifer._build_ambience()` already parents `AquiferAmbience` beside `_rover` (`_rover.get_parent().add_child(_ambience)` inside `WorldView/WorldViewport/World`), so it follows the camera focus and is freed with the zone; strengthened the scene test assertion. No production change was needed for the parenting itself.
- **Protocol & saves:** `CoopSession.PROTOCOL` and `SaveGame` are unchanged (all ambience and settings remain local-only).
- **Tests:** Added re-entry, bad-air re-entry, zone-swap order (old zone exit must not wipe the new zone's dim; the dim is owner-tagged on the lights), toggle-while-detached, settings-bus connect/disconnect, `GameSettings` persistence, live toggle and pause-menu resync tests in [tests/test_mine_ambience.gd](../tests/test_mine_ambience.gd), [tests/test_aquifer_ambience.gd](../tests/test_aquifer_ambience.gd) and [tests/test_ui_restyle_2.gd](../tests/test_ui_restyle_2.gd). `tests/run_tests.gd` points `GameSettings.path` at a throwaway file (cleared at start) so no suite touches the real `user://settings.cfg`.
- **Single source:** `GameSettings` is the only source of `reduced_effects`; `MineAmbience.apply()` has no override parameter and both ambiences re-read it on every tree entry.

## 2026-12-06 — Disarm next_residual_scale on calibrate() refusal (slice 194)

- Fixed the slice 168 gap in `GameState.calibrate()` ([scripts/autoload/GameState.gd](../scripts/autoload/GameState.gd)): `next_operator_scale` and `next_score` are already taken at function entry, and `next_residual_scale` is taken back there for a robot or the manager, but a refused calibration (the only return between entry and the zeroing, which consumes the factor itself) left a player's armed Set the Zero factor in place. The refusal branch now resets `sensor.next_residual_scale` to `1.0`, so direct `calibrate()` callers match `FarmCommands.execute()`. An unknown instrument returns before anything is armed.
- Tests in [tests/test_bench_scores.gd](../tests/test_bench_scores.gd): `test_refused_and_failed_calibration_with_score_armed` now asserts `next_residual_scale == 1.0` after a refusal (the manual `MinigameScore.disarm()` workaround is gone); `test_guest_refusal_disarms_residual_scale` covers a second player's refusal on `calibrate()` (fails without the fix), a standard-less and a robot calibration after arming (as written in slice 194 these two only showed the factor was gone afterwards, which `zero()` does by itself; slice 229 made the robot one compare as-left values), and `FarmCommands.execute()` as a regression guard (it already disarmed). The guest client never arms locally: arming happens only in the host's `execute()`. The test pins its own `GameState` instance's world seed; the shared `_run()` is unchanged.
- `CoopSession.PROTOCOL` and save format are unchanged.

## 2026-12-06 (feat/camps-mine-polar) — Colony Mine and Polar Caps camps (slice 189)

- Added camps for the Abandoned Colony Mine (`colony_mine`) and Polar Caps (`polar_caps`) in [scripts/world/camp.gd](../scripts/world/camp.gd), [scripts/world/colony_mine.gd](../scripts/world/colony_mine.gd), [scripts/world/polar_hub.gd](../scripts/world/polar_hub.gd), [scripts/autoload/GameState.gd](../scripts/autoload/GameState.gd), [data/quests.json](../data/quests.json), and [data/dialogue_dispatches.json](../data/dialogue_dispatches.json).
- **Cells (`[PLACEHOLDER]`):** `Camp.CELLS["colony_mine"] = Vector2i(14, 13)` (north edge, one cell in from the east wall so the bedroll and heater stay on open floor, of the Mine's winch yard, clear of the hatch `(8, 16)`, lift `(11, 16)`, prop crate `(12, 18)`, fan crate, sign `(8, 18)`, winch `(14, 15)`, and `#` blocks) and `Camp.CELLS["polar_caps"] = Vector2i(13, 16)` (east side of the Polar Caps landing, one cell in from its east edge so the bedroll stays on open floor, clear of the hatch `(8, 16)`, sign `(14, 11)`, core rack `(17, 5)`, snow drift, spires, and ice layers), each with at least a 1-cell margin. Both `ColonyMine._build_zone()` and `PolarHub._build_zone()` add `CampProps.new(...)` on the hub (depth 0) beside the rover, as the Aquifer and Ice Caves do, shown only while open. Their `_mine_near()` / `_polar_near()` end in `_camp_near()` and `_tell_hub()` handles `CAMP`, so the base `_use_hub` / `_hub_verb` buy and sleep branches are reached.
- **Cold rule decision (`[ASSUMPTION]`):** No cold *refusal* for `polar_caps` (`Camp.cold_problem()` stays Ice Caves only: `PolarDepth` has no heater cartridge to buy). But the camp's own heater runs all night, so `GameState._warm_cold_campers()` now resets `cold_since` for a camper at the Polar Caps as well as the Ice Caves; otherwise a night at 12 %/h would wake them at 100 % with finds blocked. The Mine has no cold.
- **Counters:** `reached_colony_mine` and `reached_polar_caps` were already recorded by `GameState._move_rover()`, `fast_travel()`, and `_note_player_visit()` via `REACHED_PREFIX + zone`. Added `GameState.MINE_FIND_COUNT = "take_mine_find"` (no quest reads a Polar find count, so none was added), incremented in `GameState.take_find()` (excluding `MANAGER_ID`). Per-zone night counters use `Camp.night_key()` (`camp_night_colony_mine`, `camp_night_polar_caps`).
- **Quests & dialogue (`[PLACEHOLDER]`):**
  - `night_shift_in_the_mine` (`kind: "lab"`, `giver: "bram"`, `scope: "farm"`, `zone: "colony_mine"`, `camp: "colony_mine"`, `gates: { "lab_level": 10 }`, `offer`: `reached_colony_mine >= 1`, `any_order: true`, steps `camp_night_colony_mine` and `take_mine_find`, rewards `lab_xp: 150` and `npcs/bram/quests/night_shift_in_the_mine_done`).
  - `a_night_at_the_pole` (`kind: "personal"`, `giver: "orin"`, `scope: "player"`, `zone: "polar_caps"`, `camp: "polar_caps"`, `gates: { "lab_level": 14 }`, `offer`: `reached_polar_caps >= 1`, step `camp_night_polar_caps`, rewards `xp_certificate: 30` and `npcs/orin/quests/a_night_at_the_pole_done`).
- **Protocol:** `CoopSession.PROTOCOL` stays `98` (no new command or synced field).
- **Tests:** added [tests/test_camps_mine_polar.gd](../tests/test_camps_mine_polar.gd); the "no camp" zone sentinel in [tests/test_campouts.gd](../tests/test_campouts.gd) and [tests/test_camps_aquifer_ice.gd](../tests/test_camps_aquifer_ice.gd) is now derived at runtime (first `ZoneData.ids()` entry with no camp) so it cannot go stale.

## 2026-12-06 (feat/lava-loose-basalt) — Lava Tubes loose basalt hazard (slice 188)

- Built the Lava Tubes loose-basalt rover wear and drill-clear hazard in [scripts/world/zone_depth.gd](../scripts/world/zone_depth.gd), [scripts/world/zone_depth_props.gd](../scripts/world/zone_depth_props.gd), [scripts/world/tunnel_rock.gd](../scripts/world/tunnel_rock.gd), [scripts/basalt_tunnels.gd](../scripts/basalt_tunnels.gd), [scripts/autoload/GameState.gd](../scripts/autoload/GameState.gd), [scripts/autoload/FarmCommands.gd](../scripts/autoload/FarmCommands.gd), and [scripts/autoload/FarmSync.gd](../scripts/autoload/FarmSync.gd).
- **Rules & state (`[ASSUMPTION]`):**
  - `ZoneDepth.layout(world_seed, zone, depth, day, cleared = false)` keeps uncleared layouts byte-identical; when `cleared` is `true` and a deep fall exists, `fall["cells"]` stay `"."` (floor) and `fall["cleared"] = true`.
  - Host-run `GameState.clear_loose_basalt(layout_day, player_id)` (in `FarmCommands.ACTIONS` and `BELOW_ONLY`) requires the rover in `lava_tubes` at a depth with a non-empty `"fall"`, within `ZoneDepth.REACH_M + ZoneDepth.HOST_REACH_SLACK_M` of `fall["beside"]`, and spends `BASALT_CLEAR_ORE` crystal ore from the shared stock; refuses with `"No loose basalt here."`, `"Too far."`, `"Already cleared today."`, or `"Not enough crystal ore."`. Marks the fall cleared for the day per depth in `basalt_cleared` (keyed via `basalt_storage_id(depth)`), increments `"clear_loose_basalt"` in `action_counts` per player, and emits `lava_changed`.
  - Going down (`GameState.change_depth`, and `use_lift` down) into a deep Lava depth whose fall is not cleared today knocks steering once per player per depth per day via `steering.add_usage(BASALT_KNOCK_M)` (host-only, recorded in `basalt_knocked` with the same per-day storage shape as `basalt_cleared`, posts `"Loose basalt: the steering takes a knock."`).
  - `basalt_cleared` and `basalt_knocked` are in `SAVED_LATER`, pruned by day on save, load, and clear/knock, validated in `farm_dict_problem` (including wrong-zone key rejection), and synced on `FarmSync.SHOWN_BY[&"lava_changed"]` and join (`farm_from_dict`).
- **Look:** `ZoneDepthProps.build_rockfall` removes the pile and `"LOOSE BASALT"` label when cleared and places small rubble boxes at `"beside"` (primitives only, zero colliders); `BasaltTunnels._resync_depth` rebuilds `ZoneDepthProps` and `TunnelRock.rebuild_from_layout()` in place so blocked-cell colliders are gone once cleared, and offers `"Drill it clear (2 ore)"` near an uncleared pile.
- **Placeholders (`[PLACEHOLDER]`):** `BASALT_CLEAR_ORE = 2` crystal ore; `BASALT_KNOCK_M = 400.0` metres-equivalent steering wear; `ZoneDepth.REACH_M = 4.0` (+ `HOST_REACH_SLACK_M = 1.5`); cleared rubble box offsets/sizes; refusal and prompt strings.
- **Protocol:** bumped `CoopSession.PROTOCOL` `98 -> 99` in [scripts/autoload/CoopSession.gd](../scripts/autoload/CoopSession.gd) and updated PROTOCOL pins in [tests/test_mine_hub.gd](../tests/test_mine_hub.gd) and [tests/test_mine_deep.gd](../tests/test_mine_deep.gd).
- **Tests:** added [tests/test_lava_loose_basalt.gd](../tests/test_lava_loose_basalt.gd).

## 2026-12-06 (feat/gauge-cache-missing) — Zone gauge-block caches fill only missing set pieces (slice 192)

- Implemented [docs/design/zones.md](design/zones.md) §10.1 ("Gauge blocks") and §14.1 answer 11 in [scripts/metrology/gauge_set.gd](../scripts/metrology/gauge_set.gd), [scripts/world/mine_depth.gd](../scripts/world/mine_depth.gd), [scripts/world/aquifer_depth.gd](../scripts/world/aquifer_depth.gd), and [scripts/autoload/GameState.gd](../scripts/autoload/GameState.gd).
- **Shared helper (`[ASSUMPTION]`):** `GaugeSet.cache_cell(world_seed, found)` returns the next unfound buried block cell from `MineDepth.block_cells(world_seed)` (sorted `(x, y)` order) that raises the count of distinct placed sizes in `GaugeSet.placed(world_seed, found.keys())`, or `null` once `size_count()` (81) sizes are held or no unfound buried block adds a new size. `MineDepth.next_block_cell` is removed; callers pass `MineDepth.block_cells(world_seed)` as the candidate list so `GaugeSet` no longer depends on `MineDepth`. `placed` gives every block its own size until the set is full, so any unfound block adds a size; blockless candidates are skipped.
- **No grade upgrades `[ASSUMPTION]`:** once all 81 sizes are held, caches no longer yield blocks, so a case cannot hand over a better-grade duplicate to upgrade `set_grade`. `AquiferDepth.is_success_reply` treats `""`, the wet-pack text, `CASE_BLOCK_REPLY` and the combined text as success in `flooded_aquifer.gd` and the coop test. `MineDepth.case_fallback_reply()` now reads "your gauge block set is full already" (true even with blocks still buried).
- **Mine colonist case (`[ASSUMPTION]`):** `GameState.take_find` uses `GaugeSet.cache_cell(world_seed, found_blocks)` so the case claims a block only while the 81-piece set has gaps; once full (even while unfound buried blocks remain), it pays `MineDepth.CASE_FALLBACK_CREDITS` (15 `[PLACEHOLDER]`) with `MineDepth.case_fallback_reply()`.
- **Aquifer deep sealed case (`[ASSUMPTION]`):** on depths 4–6, `GameState.take_find` keeps the existing `"case"` ore + credits reward (`AquiferDepth.reward`) and additionally claims `GaugeSet.cache_cell(world_seed, found_blocks)` through `_find_block_at(cache, who)` (`found_blocks`, `find_block` XP, `blocks_changed`). When a block is claimed, it replies `AquiferDepth.CASE_BLOCK_REPLY` (`"The case holds a gauge block your set was missing."` `[PLACEHOLDER]`), joined with a space before `AquiferDepth.wet_pack_reply` if wading also fires; when the set is full, nothing extra is claimed and the usual reply is returned.
- **Not built here:** exotic low-expansion gauge blocks (§14.1 answer 11) are left out of this slice. Added later on Phobos and Deimos (PR #643).
- **Protocol:** `CoopSession.PROTOCOL` stays `98` (no new command or synced field; `found_blocks` is already saved and synced).
- **Tests:** added [tests/test_gauge_cache.gd](../tests/test_gauge_cache.gd) covering `cache_cell` gap-filling and full-set `null`, Mine case gap vs fallback, Aquifer deep case block + pay + wet-pack combination, determinism, guest host-only guard, and `PROTOCOL == 98`.

## 2026-12-06 (feat/mine-finds) — Colony Mine lost gear and robot parts (slice 186)

- Added `"lost_gear"` and `"robot_parts"` finds to the Abandoned Colony Mine in [scripts/world/mine_depth.gd](../scripts/world/mine_depth.gd), matching `data/zones.json` (except `"gauge_blocks"`, which remains a later slice).
- **Rules (`[ASSUMPTION]`):** In `MineDepth._finds()`, after drawing base `KINDS` and before the colonist-case override, each find whose base kind is `"scrap"` is redrawn via `MineDepth.gear_kind(base, index, depth)` using `GEAR_TAG = 430` (`430 + find index`, distinct from `100`/`200`/`400`/`401`/`410`/`411`/`420`/`421`) over `GEAR_ROLL_MOD = 4`: `0 -> "lost_gear"`, `1 -> "robot_parts"` at `depth >= 2` (`GEAR_ROBOT_MIN_DEPTH = 2`; at depth 1 it stays `"scrap"`), `2-3 -> "scrap"`. `KINDS` is unchanged so every find's id, cell, room, and `"ore"`/`"mineral"` draws are untouched, and the colonist case still overrides any slot including gear.
- **Placeholders (`[PLACEHOLDER]`):** `REWARDS`: `"lost_gear": { "credits": 16 }`, `"robot_parts": { "credits": 24 }`; `CREDITS_PER_LEVEL`: `"lost_gear": 5`, `"robot_parts": 8`; `NAMES`: `"lost_gear": "lost gear"`, `"robot_parts": "robot parts"`. Payouts go through the existing `GameState.take_find()` path with no new commands.
- **Protocol & pins:** bumped `CoopSession.PROTOCOL` `97 -> 98` (host and guest on different versions would derive different find kinds from the same hash); every PROTOCOL pin and history list in the tests moved with it (about 70 files). The depth-1 layout hash pins in `tests/test_mine_deep.gd` (`test_depth_one_is_as_it_was`) and `tests/test_mine_hub.gd` (`test_mine_depth_one_layout_hash`) were not recomputed: both fold `lost_gear`/`robot_parts` back to `scrap` before hashing, so they keep guarding cells, rooms and the rest, and `tests/test_mine_finds.gd` pins the gear draw itself with literal (seed, depth, day -> kinds) rows and a share bound (about a quarter of scrap slots each).
- **Readers of find kinds:** `GameState.take_find` pays through `MineDepth.reward`/`REWARDS`/`CREDITS_PER_LEVEL` and `MineDepth.NAMES` (all given entries) and counts `find:colony_mine:<kind>`; no quest or counter in `data/` is keyed on `find:colony_mine:scrap`, so gear needs no quest change and simply counts under its own kinds (scrap finds are rarer by about half at depth 2+, a quarter at depth 1, which no quest sees). `ZoneDepthProps._draw_find` would have drawn both kinds as the shared plinth labelled with the raw id, so `ColonyMine._build_gear()` gives each a primitive pile and its `MineDepth.NAMES` label, zero colliders; `ZoneData.FINDS` and `data/zones.json` already list both words. The tag range `GEAR_TAG..GEAR_TAG + find_count() - 1` (430-436) is guarded by `GEAR_TAG_LIMIT = 440` in a test; no other draw sits in 430-439.
- **Tests:** added [tests/test_mine_finds.gd](../tests/test_mine_finds.gd) (draw, pins, share, depth 1/2/4 payouts and reward text) and a scene look test in `tests/test_mine_look.gd`; the `_gear_as_scrap` helper in `test_mine_deep` now works on a deep copy.

## 2026-12-06 (feat/mine-old-charges) — Colony Mine old charges hazard (slice 185)

- Built the Abandoned Colony Mine old-charges hazard in [scripts/world/mine_depth.gd](../scripts/world/mine_depth.gd), [scripts/autoload/GameState.gd](../scripts/autoload/GameState.gd), [scripts/autoload/FarmCommands.gd](../scripts/autoload/FarmCommands.gd), [scripts/autoload/FarmSync.gd](../scripts/autoload/FarmSync.gd), and [scripts/world/colony_mine.gd](../scripts/world/colony_mine.gd).
- **Rules & state (`[ASSUMPTION]`):** `MineDepth` draws old charges per depth per day from the integer hash (`CHARGE_DAY_TAG = 420`, `CHARGE_SLOT_TAG = 421`) on floor cells inside side rooms (`ROOMS`) not blocked by a rockfall (the bad-air pocket's room is allowed, its pocket cell is not), never on a find cell; if no side room is left (every room blocked: depth 6) they go on the carved corridors' floor (`CARVES` minus `LANDING`, never in a `ROOMS` rect, off find, lift, hatch, start and way-up cells and off rockfall markers and their Chebyshev-1 neighbours, `room` -1), so depths 3 to 6 always get 1 to 2. Placement depends only on the hash-drawn rockfalls and pocket, never on shoring or clearing, exposed as `layout["charges"]` (`[{"id": "c0", "room": i, "cell": Vector2i, "safe": bool}, ...]`, `[]` when none). `MineDepth.find_problem()` refuses finds within `CHARGE_REACH_CELLS = 1` (Chebyshev cell distance, diagonals count) of an unsafe charge after lockout, rockfall, and bad-air checks (`"An old charge sits by it, wires bare. Make it safe first."`), with no lockout. Host-run `GameState.make_charge_safe(charge_id, layout_day, player_id)` (in `FarmCommands.ACTIONS` and `BELOW_ONLY`) checks `SHORE_REACH_M`, costs nothing, marks the charge safe for the day per depth (`charges_safe` keyed via `storage_id`, pruned on save, load, take, and make-safe; saved in `SAVED_LATER` and validated like `air_cleared`, including wrong-zone key rejection; synced on `FarmSync.SHOWN_BY[&"mine_changed"]` and join), records the `"old_charges"` find (`find:colony_mine:old_charges`), pays a spent detonator worth `12 * depth` credits to the shared wallet, and increments `"make_charge_safe"` in `action_counts` per player.
- **Look:** `ColonyMine` draws a small dull-red cylinder bundle with a wire stub per unsafe charge and a grey capped bundle once safe (primitives only, zero colliders), with interact prompt `"Make the old charge safe"`.
- **Depth 6 note (`[PLACEHOLDER]`):** finds live in rooms, so a corridor charge is rarely within one cell of a find; at depth 6 the hazard is mostly a free `72` CR per charge per day. Reach is by cell distance and ignores walls, so a find diagonally across a room corner can be refused. Left as is for Ryan to tune.
- **Placeholders (`[PLACEHOLDER]`):** 0–1 charges at depths 1–2, 1–2 at depth 3+ (`CHARGE_DEEP_FROM = 3`); `CHARGE_REACH_CELLS = 1`; `SHORE_REACH_M = 4.0` for make-safe; spent detonator payout `12 * depth` credits (`CHARGE_CREDITS_PER_DEPTH = 12`); `CHARGE_DULL_RED`, `CHARGE_SAFE_GREY`, and refusal/prompt strings.
- **Protocol:** bumped `CoopSession.PROTOCOL` `96 -> 97` in [scripts/autoload/CoopSession.gd](../scripts/autoload/CoopSession.gd) and updated the PROTOCOL pins in [tests/test_mine_hub.gd](../tests/test_mine_hub.gd) and [tests/test_mine_deep.gd](../tests/test_mine_deep.gd).
- **Tests:** added [tests/test_mine_old_charges.gd](../tests/test_mine_old_charges.gd) and extended the depth-1 layout hash pins in [tests/test_mine_hub.gd](../tests/test_mine_hub.gd) and [tests/test_mine_deep.gd](../tests/test_mine_deep.gd) to erase `"charges"`. (Run singly with the one-test runner. The only known flake is the `test_stone_ground` pad-group test; the date-dependent finds failure on main is fixed here by `_shore_all` in `tests/test_mine_deep.gd`.)

## 2026-12-06 (feat/mine-bad-air) — Colony Mine bad air hazard (slice 184)

- Built the Abandoned Colony Mine bad-air hazard in [scripts/world/mine_depth.gd](../scripts/world/mine_depth.gd), [scripts/autoload/GameState.gd](../scripts/autoload/GameState.gd), [scripts/autoload/FarmCommands.gd](../scripts/autoload/FarmCommands.gd), [scripts/autoload/FarmSync.gd](../scripts/autoload/FarmSync.gd), [scripts/world/mine_ambience.gd](../scripts/world/mine_ambience.gd), and [scripts/world/colony_mine.gd](../scripts/world/colony_mine.gd).
- **Rules & state:** at most one pocket (`"a0"`) per depth per day in an unblocked side room (`AIR_DAY_TAG = 410`, `AIR_SLOT_TAG = 411`; none if all rooms are blocked, e.g. depth 6). `take_find()` checks `bad_air_until` lockout first, then `blocked_problem`, then `air_problem` (setting `bad_air_until` on air refusal). Host-run `buy_mine_fan` and `clear_bad_air` added to `FarmCommands.ACTIONS` and `BELOW_ONLY`. `mine_fans` and `air_cleared` are saved (`SAVED_LATER`, `air_cleared` pruned by day and keyed by depth via `storage_id`) and synced on `FarmSync.SHOWN_BY[&"mine_changed"]`. `bad_air_until` is synced via `FarmSync.clock()` / `_follow()` (late-joiner and updates), NOT saved (`NOT_SAVED`), and cleared on 02:00 recall, leaving the Mine, and 06:00.
- **Look & ambience:** `ColonyMine` draws a greenish-yellow alpha haze box over an uncleared pocket room or a small fan prop at the edge once cleared (primitives only, zero colliders), adds a `"FAN CRATE"` (`"Buy a fan (30 CR)"`) beside `"PROP CRATE"`, and offers `"Run a fan (N held)"` at the pocket edge. `MineAmbience.combined_lamp_multiplier(depth, in_bad_air)` multiplies `BAD_AIR_LAMP_MULT` onto `lamp_dim_multiplier(depth)` (depth floor applies only to the depth part; local-only).
- **Placeholders (`[PLACEHOLDER]`):** `AIR_ODDS_SHALLOW = 2` (1 day in 2 at depths 1–2), `AIR_DEEP_FROM = 3` (every day at depth 3+), `BAD_AIR_LOCKOUT_MIN = 15`, `FAN_COST_CREDITS = 30`, `FANS_PER_BUY = 1`, `FANS_PER_POCKET = 1`, `MAX_FANS = 9999`, `BAD_AIR_LAMP_MULT = 0.5`, `BAD_AIR_HAZE_COLOR = Color(0.68, 0.82, 0.22, 0.22)`, `BAD_AIR_HAZE_HEIGHT_M = 2.6`, `MineDepth.FAN_CRATE_OFFSET = Vector3(-2.0, 0.0, 0.0)` (fan crate reach is `ZoneDepth.REACH_M`, shared by the prompt and the host via `near_fan_crate`; where it overlaps the prop crate the nearer one is offered), and refusal/prompt strings.
- **Protocol:** bumped `CoopSession.PROTOCOL` `95 -> 96` in [scripts/autoload/CoopSession.gd](../scripts/autoload/CoopSession.gd) and rebumped the PROTOCOL pins across the suite.
- **Tests:** added [tests/test_mine_bad_air.gd](../tests/test_mine_bad_air.gd). Full suite: 3222 tests (3221 plus the guest argument-shape test).

## 2026-12-06 — zones.md status sync (slice 178)

- Synced [docs/design/zones.md](design/zones.md) §13 (`docs/zones.md` does not exist in this repo) and updated stale header comments in [scripts/world/mine_depth.gd](../scripts/world/mine_depth.gd) and [scripts/world/aquifer_depth.gd](../scripts/world/aquifer_depth.gd) (docs-only, no code changes).
- **Status changes and false/stale claims found:**
  - **Valles Marineris (§13 item 9):** claimed only depths 1–2 and "No `valles_deep` gate"; code has depths 1–4 (`VallesDepth.MAX_DEPTH = 4`, slice 122), `valles_deep` gate at lab level 56 (`built: true` in `data/skills.json`), and `daily_vance_core` (`data/quests.json`).
  - **Polar Caps (§13 item 9 & item 19):** missing from §13; code has hub + depths 1–3 (`PolarDepth.MAX_DEPTH = 3`, slices 44 and 121) and `polar_caps_deep` gate at lab level 66 (`built: true` in `data/skills.json`).
  - **Lava Tubes vents (§13 item 8):** claimed depth 1 only; `ZoneHazards.VENT_DEPTHS = [1, 2, 3]` (`scripts/world/zone_hazards.gd`) with HUD hints in `ZoneHazards.hint()` / `BasaltTunnels._watch_vents()` (`scripts/basalt_tunnels.gd`).
  - **Flooded Aquifer (§13 item 13 & `aquifer_depth.gd`):** §13 item 13 claimed only depth 1 and no lift (while `feat/aquifer-deep` was misplaced under item 14), and `aquifer_depth.gd` header claimed "depth 1" and "Not built here: Vance's quests, a camp". Code has depths 1–6 (`AquiferDepth.MAX_DEPTH = 6`), depths 2–6 from `feat/aquifer-deep` (PR 266, 2026-11-27) with the permanent basins added by slice 89, lifts at 3 and 6 (`FloodedAquifer`), `aquifer_deep` gate (`data/skills.json`), `Camp.CELLS["flooded_aquifer"]` (`scripts/world/camp.gd`), and `the_sump_sample` (`data/quests.json`). Still not built: `dry_boots` quest, walkers in the Aquifer, and pressure-drop time/drift cost.
  - **Colony Mine (§13 item 14 & `mine_depth.gd`):** §13 item 14 still listed depth 2+, the lift, and `feat/mine-quests` inconsistently with "Later PRs: the lift, depth 2 and below", and `mine_depth.gd` header omitted the depth 4–6 rockfall scaling (`TWO_BLOCKED_FROM = 4`, `ALL_BLOCKED_AT = 6`) and lifts at 3 and 6. Still not built: `bad_air`, `old_charges`, Old Props' lift-repair step (`data/quests.json`), and a Mine camp (`scripts/world/camp.gd`).
  - **Polar Ice Caves (§13 item 15):** step 15's "Left out on purpose: the lift, depth 2 and below" contradicted the later depth 2 and depths 3–4+lift bullets, and omitted `IceSlick` (`scripts/world/ice_slick.gd`).
  - **Late game zones & quest zone checks (§13 item 19):** had no status; all 5 far sites (`VallesDepth`, `OlympusDepth`, `PolarDepth`, `BeltDepth`, `MoonDepth`) and §10.2 quest checks (`zone_visited`, `depth_reached`, `find_in_zone` in `QuestEngine.CHECKS` / `GameState.action_counts`, slice 170) are built.
- **Review fixes (slice 178):** removed the leftover contradictions in §13 (vents on depths 1–3 only, never 4–6; Mine lifts at 3 and 6 with only the `old_props` lift step unbuilt; Ice Caves depth 1 "had no lift" is now history, not current; Aquifer seals on every depth). The `feat/aquifer-deep` bullet was moved intact under step 13 (not dropped) with the save, gate, `PROTOCOL` 42 and [PLACEHOLDER] facts. The vent cell ranges are back (depth 1: x 11–12, y 7–12; depths 2–3: `DEEP_TRUNK`). Moon hub scene is `scenes/moon_hub.tscn`. Olympus breakdown blocks are slice 111. Re-review: two new [PLACEHOLDER] tags (200 CR / 4 ore, lab level 14; untagged on main) are added to the moved bullet; Ice Caves white-out is confirmed in `IceSlick` / `ice_caves.gd` (`whiteout_active`), so the text stays; the Mine's colonist's case is placed on every depth with side rooms (`MineDepth._finds`, `has_case`), so "Each depth" is correct. The `.gd` changes are comments only.

## 2026-12-05 — Save round-trip at every max depth (slice 177)

- Added [tests/test_depth_save_all.gd](../tests/test_depth_save_all.gd) (tests-only slice; no game code changed, `CoopSession.PROTOCOL` stays 93).
- `test_save_round_trip_at_every_zones_max_depth` discovers zones from `ZoneData.ids()` + `ZoneDepth.max_depth_of(zone) > 0`: `lava_tubes` (6), `flooded_aquifer` (6), `colony_mine` (6), `ice_caves` (4), `valles_marineris` (2), `olympus_caves` (2), `polar_caps` (3), `asteroid_belt` (6), and `outer_moons` (6). Each is entered through `change_depth`/`report_place`/`change_belt_depth` to max depth (zone extras such as `pump_owned`, `pools_drained`, `rooms_shored`, `_debris_judged` and the shuttle trip are set directly) with its per-depth saved state (`finds_taken`, `lifts_repaired`, `deepest_depth`, `zones_unlocked`, `action_counts`, `pools_drained`/`valves_shut`/`packs_wet`/`pump_owned`, `rooms_shored`/`mine_props`/`mine_gate_open`, `olympus_markers`, `belt_finds_taken`/`_debris_judged`, `moon_finds_taken` (`cold_since`/`dose_state` are compared but empty in this scenario), `shuttle_trips`) and snapshotted (deep copy) before saving, then round-tripped via `farm_to_dict()` -> `var_to_bytes`/`bytes_to_var` (SaveGame's format) -> `farm_dict_problem() == ""` -> `put_farm()`. The player's place is not saved: load puts the player at the farm hub, depth 0 (asserted exactly).
- `test_save_round_trip_for_phobos_and_deimos_deep_decks` covers `phobos` (`PhobosDepth.MAX_DEPTH = 1`, `phobos_finds_taken`) and `deimos` (`DeimosDepth.MAX_DEPTH = 1`, `deimos_crates_opened`), which are not in `ZoneDepth.max_depth_of()` (returns 0; deck presence `_on_phobos_deck`/`_on_deimos_deck` is transient and is asserted set before the save; the player stays at depth 0 on those decks). The debris pass index is one that `prune_judged` keeps (checked on the inner `HOST -> depth` entry before and after load), not a real `passes_between` result: this is a schema test. Pre-save checks also require each compared must-field to exist, be non-empty and differ from a fresh state.
- Both test methods were run headless on 2026-12-06 and pass.

## 2026-12-05 — Aquifer drips and water sound (slice 174)

- `AquiferAmbience` ([scripts/world/aquifer_ambience.gd](../scripts/world/aquifer_ambience.gd)) adds purely cosmetic, local-only ceiling drips (`CPUParticles3D` `"Drips"`, unshaded billboard quads, `cast_shadow = OFF`) and a water-sound hook (`AudioStreamPlayer` `"WaterAmbience"`) to `FloodedAquifer._build_zone()` ([scripts/world/flooded_aquifer.gd](../scripts/world/flooded_aquifer.gd)). Nothing is saved or synced; `CoopSession.PROTOCOL` is untouched.
- `AquiferAmbience.strength_at_depth(depth)` reads `DEPTH_STRENGTH` (`[0.0, 0.3, 0.4, 0.5, 0.68, 0.84, 1.0]` for hub `0` and depths `1..6`, clamped above `MAX_DEPTH`) [PLACEHOLDER]. `CPUParticles3D` has no `amount_ratio`, so the drip `amount` is scaled 1..`MAX_DRIP_COUNT = 24` [PLACEHOLDER] (matching `FrostWind.DRIFT_COUNT`) from the public `drip_ratio` (depth 1 gives 7 drops, `MAX_DEPTH` gives 24). Changing `amount` restarts the emitter, so it is only written when the value differs, never on a same-depth `refresh()` or a `reduced_effects` toggle. The node sits beside the rover with no `target`, so drips follow this client's camera focus (`FrostWind.focus_of`), and `WaterAmbience` scales `volume_db` (`MIN_VOLUME_DB = -24.0` to `MAX_VOLUME_DB = -8.0`) and `pitch_scale` (`MAX_PITCH_SCALE = 1.05` down to `MIN_PITCH_SCALE = 0.85`) [PLACEHOLDER] with `stream = null` [PLACEHOLDER] because no water `.ogg`/`.wav` asset exists in `assets/` yet.
- No existing `reduce_motion` / reduced-effects / particles setting was found in the repo, so `AquiferAmbience.reduced_effects` (and `drips_enabled()`) provides the local hook to turn drips off. It is not wired to any setting yet, so players cannot reach it.
- Tests: [tests/test_aquifer_ambience.gd](../tests/test_aquifer_ambience.gd).

## 2026-12-05 — Mine lamp dim and dust (slice 175)

- `MineAmbience` ([scripts/world/mine_ambience.gd](../scripts/world/mine_ambience.gd)) adds purely cosmetic, local-only depth atmosphere for `ColonyMine` ([scripts/world/colony_mine.gd](../scripts/world/colony_mine.gd)): `strength_at_depth(depth)`, `lamp_dim_multiplier(depth)`, and `dust_count(depth, reduced_effects)` drive rover headlight dimming (`RoverLights.depth_dim_multiplier` in [scripts/rover/rover_lights.gd](../scripts/rover/rover_lights.gd), kept separate from `ENERGY` so slice 184 bad-air dimming can combine with it) and a single `CPUParticles3D` (`DustMotes`) positioned ahead of the headlights when lit.
- Nothing is saved or synced; `CoopSession.PROTOCOL` and `SaveGame` are untouched. No global reduced-effects setting exists in this branch yet, so `reduced_effects` is wired via `dust_count(depth, reduced_effects)` / `set_reduced_effects(enabled)`.
- Placeholders (`[PLACEHOLDER]`): `STRENGTH_BY_DEPTH = [0.0, 0.15, 0.30, 0.48, 0.66, 0.84, 1.0]`, `LAMP_DIM_BY_DEPTH = [1.0, 0.96, 0.90, 0.84, 0.78, 0.72, 0.66]`, `LAMP_DIM_FLOOR = 0.60`, `DUST_COUNT_BY_DEPTH = [0, 6, 10, 14, 18, 22, 26]` (`MAX_DUST_COUNT = 26`), `DUST_MOTE_SIZE_M = 0.05`, `DUST_BOX_EXTENTS = Vector3(3.5, 0.9, 4.5)`, `DUST_AHEAD_OFFSET = Vector3(0.0, 0.1, -4.5)`, `DUST_LIFETIME_S = 3.5`.
- Review fixes: `amount` is written only when it changes (it restarts the emitter); dust follows `is_visible_in_tree()`, stops (no emit at the origin) when headlights are missing or freed; the multiplier is restored to 1.0 on `_exit_tree` and on headlight swap; `ColonyMine` warns and skips ambience without a `Headlights` node and reuses an existing `MineAmbience`.
- Co-op: the mine scene has exactly one `Rover`/`RoverLights` (the local view); other players are not drawn with their own `RoverLights` here, so the dim is local-only presentation by design. Nothing is synced.
- `reduced_effects` is not wired to any setting yet (like the aquifer slice); production passes false. `STRENGTH_BY_DEPTH` is currently only consumed by tests (reserved for later atmosphere work).
- Tests: [tests/test_mine_ambience.gd](../tests/test_mine_ambience.gd).

## 2026-12-05 — Hazard first-contact hints (slice 173)

- `HazardHints` (`scripts/world/hazard_hints.gd`) gives one `TIP:` line the first time this PC's player meets each hazard kind: heat (hot vent, tunnels), cold, slick ice and white-out (Ice Caves), water (pool or wet pack) and open seal (Aquifer), rockfall (Colony Mine), dust (Phobos and Deimos decks), drift (a missed catch in the Belt). Each line names what helps (zones.md section 5).
- No hint store existed. It reuses the `QuestSeen` pattern: a local ConfigFile (`user://hazards_seen.cfg`) keyed by farm seed, player and kind. It is never in the farm save and never sent, so a guest is told on its own screen and the host is not told about the guest's contact. It survives quitting and reloading the same farm on the same PC. No new saved or co-op fields; `CoopSession.PROTOCOL` stays 93.
- Shown where the hazard line already shows: the log in the Mars zones, the toast on Phobos, Deimos and the Belt. Slick ice is told on whichever PC drives onto a slick cell: the host when its own roll skids, a guest on its own screen when its rover enters the cell (the host still decides the skid). Zones.md section 5 hazards with no hint: bad air (not built), low gravity and the window (no cost or contact event), locked crates (no contact event), and loose basalt (drawn as a pile in the deep Lava Tubes, but only a layout, with no contact event to hook; the Colony Mine's rockfall at the hub is hinted). The exposure meters (Olympus heat, Moon and Belt air) are not hinted in this slice either.

**Decisions for Ryan**

- Tests: `tests/run_tests.gd` points `HazardHints.path` at a test file so no suite writes the real `user://hazards_seen.cfg`; the Phobos and Deimos dust hint only fires on a real shuttle trip, not on a bare scene load. Hook-site tests are in `tests/test_hazard_hints.gd`.
- [PLACEHOLDER] All nine lines in `HazardHints.WORDS`, e.g. "TIP: the cold drains your batteries and makes the instruments in your pack drift. A heater cartridge from the hub crate sets the cold back to zero."
- [PLACEHOLDER] Hints are per PC, not in the save: a player who moves to another PC is told again.

## 2026-12-06 — Low-end PC checklist (slice 179)

- Added [§9 Low-end PC measurement checklist](design/layout_density.md#9-low-end-pc-measurement-checklist) to [docs/design/layout_density.md](design/layout_density.md) and updated §8 step 2 to point to it.
- Covers hardware notes, measurement tools (`tools/measure_windowed.gd`, an external overlay, OS tools and a stopwatch; no in-game FPS overlay exists; `F8`/`F9` are debug-only biome map and morning skip), the heaviest scenes (dense `main_farm.tscn`, `dome_interior.tscn`, all zones at max depth, and co-op with guests), existing reference ceilings (`budget not set` for FPS/frame-time/load-time/memory), and a results table template. No code changes.
- **Review fixes (slice 179):** the owed line is back (a low-end PC run is still owed; no run done). Max depths now match the code (`VallesDepth` 4, `OlympusDepth` 2, `MoonDepth` 6, behind lab level 94; `data/zones.json` still calls moon depths 5 and 6 not built, left alone). The table is fillable: run of record is a Windows debug export of the `Windows Desktop` preset; p95 only from `measure_windowed.gd` on six surface spots (`p95 n/a` elsewhere); load time by stopwatch; no debug route for a progressed save exists (only `F8`/`F9`), so copy `user://farm.save`; in co-op the host is the low-end PC; VSync is not set in `project.godot`, so check the driver or OS. Dropped the unverified Godot Monitor names. Phobos service tunnel has its own row.

## 2026-12-05 — Polar depth 2-3 co-op tests (slice 176)

- Added [tests/test_polar_depth_coop.gd](../tests/test_polar_depth_coop.gd) (tests-only; no game code changes; `CoopSession.PROTOCOL` untouched):
  - `change_depth` parity (depths 2 and 3, host vs guest through `FarmCommands.request` / `execute`, lab level 66 gate, hatch reach, guest-with-rover check, ascent without gate, and a manual `FarmSync.capture`/`update` into a side `GameState` copy).
  - `use_airlock` parity at depths 2 and 3 (blocks both host and guest at lab level 65 with `polar_depth_problem`, permits both at lab level 66 and records `_in_transit`; depth 1 stays open).
  - Depth-3 skip prevention (`change_depth(3)` from depth 1 refused with the exact step text at the depth 1 hatch, locked and unlocked, for host and guest; an unlocked `report_place` never moves the rover; `report_place` to depth 2/3 and `take_find` at depth 3 refused for guest and host while lab level < 66).
  - `take_find` at depths 2 and 3 (guest's find decided by host via `FarmCommands`, depth-scaled rewards and cold-box `ICE_CORE_TAKEN_COUNT` credited to guest, no double-take by host or guest, the side copy seeing the taken ids, and binary `farm_to_dict -> farm_dict_problem -> put_farm` save/load round-trip).
- Refusals are pinned to exact texts (gate, reach, not-with-rover, step, already-taken), so a timeout or a different shared failure cannot pass at those sites (the locked `report_place` loop is pinned to `polar_depth_problem`; the unlocked `report_place` only fails on a timeout or on moving the rover or deepest depth); the after-load double-take check compares to the already-taken text. `change_depth` leaves players' own places alone (scenes report them), so the tests set places by hand.
- Run: all four test methods were run headless in Godot 4.7.2 with the single-test runner and pass; the full gate (all tests, boot, SP811) passed with this file included (3194 passed, 0 failed). The refusal texts are copied literals (`GameState`, `ZoneDepth`) and the tests use fresh `GameState` instances (freed in `_finish`), not the autoload.
- Gaps: the guest-side sync is a manual capture/update on a side copy, not the live host-to-guest broadcast (that needs FarmSync nodes on both sessions); `report_place` is a presence claim and is not asserted to succeed or fail when unlocked.

## 2026-12-05 — Recalled standards and robot work (slice 169)

- **Standard selection & co-op:** Both hand work (`GameState.calibrate_at_bench()` -> `calibrate()`) and robot cards (`GameState._robot_calibrate()` -> `calibrate()`) pick the unit's fixed `sensor.calibrated_by` from the farm's shared `sensors`, `owned_standards`, `certificates`, and `suspect_units` (`GameState` runs robot cards host-side in `_run_robot_cards()`, using `card["added_by"]` for skill/XP attribution while sharing farm standards in co-op).
- **Already-recalled standard:** Hand work (`calibrate_at_bench()` / `calibrate()`) does not refuse when `standard_problem(standard_id)` is `"suspect"` (or `"overdue"`, etc.); it adjusts the unit untraceably (`traceable = false`, `standard_problem = "suspect"`, `_untraceable_since_cal[id] = true`, `cal_due_day` unchanged, no XP). By contrast, `GameState._robot_calibrate()` explicitly checks `standard_problem(standard_id)` and **refuses** any non-traceable standard (`"The <standard> is suspect."` / `"overdue"` / etc.), posting once per card day and leaving `cal_log`, robot wear, and XP untouched. Kept this intentional refusal (already pinned for `"overdue"` by `tests/test_robot_calibrate.gd::test_refusals_are_reported_once`) rather than weakening `_robot_calibrate()` to calibrate untraceably.
- **Post-job recall & audit trail:** When a standard is found out of tolerance after a robot's traceable calibration (`oirm_calibrate()` / `_certify_on_bench()` -> `recall()`), `recall()` re-judges every traceable record made with it (any `performed_by`), inside the certificate window (`since_day`, and the `certificate` on a cascade), with the standard's as-found error carried in. It flags a record only if that **flips its result**; a record far from its limit stays clear. A flagged record gets `suspect`, `recalled_by`; the unit goes in `suspect_units` if that is its latest traceable record, `traceability_chain()` breaks, and the next audit fines the suspect finding. A standard calibrated against a recalled one is flagged the same way and cascades. Redoing it traceably clears `suspect_units`; the old record keeps `suspect` / `recalled_by` as the audit trail. Hand and robot records are flagged by the same rule (the robot's record is not special-cased), but this is only shown for the robot's record, not by a hand-work comparison. A robot sensor out of tolerance is a separate path (`_recall_after_robot_failure()`): it flags the robot's own jobs since that sensor's last good one whether or not their result would change.
- **Tests:** [tests/test_recalled_standard_robot.gd](../tests/test_recalled_standard_robot.gd) covers: the recalled standard reached through the real pressure controller -> reference gauge cascade with the real error clamps (each record is made just inside its limit so the clamped error flips it; hand work untraceable, no XP, no due day; robot refusal once per card day with no XP, wear or log, `"clock", 12` not running before noon, running once the standard is redone); a recall flagging only the flipping record (negative control, clamped standard error, audit fine on the suspect finding, chain traceable again, old record kept); the `since_day` / certificate window through the real `oirm_calibrate()` and bench (`_certify_on_bench()`) callers, and a direct `recall()` filter check; the robot-sensor recall (a job from before the sensor's last good calibration stands); the cascade (earlier-certificate work stands); and a guest's card attributed to the guest (record, XP) and recalled like any other. Refusal for `"overdue"` stays pinned by `tests/test_robot_calibrate.gd::test_refusals_are_reported_once`. `CoopSession.PROTOCOL` and save format untouched.

## 2026-12-05 — Phobos content check (slice 172)

- **Outcome:** Phobos is already covered on all three axes (native species, daily finds, and quests) by earlier slices (`feat/phobos-strays` and `feat/phobos-deep` plus `larder`). No new content or save/protocol change is needed; `CoopSession.PROTOCOL` is untouched.
- **Comparison across all 11 zones** (`data/zones.json`, `data/tarantula_species.json`, `data/quests.json`, and `scripts/world/*_depth.gd`):

| Zone | Native species | Finds taken there | Quests sending the player there |
|---|---|---|---|
| `lava_tubes` | `cobalt_sentinel` (wild catch in `basalt_tunnels.gd`) | `ZoneDepth` (depths 1–6): `ore`, `mineral`, `sample` | `beacon_run`, `two_sunsets`, `masa_sticky_catch`, `the_gate_key` |
| `flooded_aquifer` | None | `AquiferDepth` (depths 1–6): `water`, `brine`, `gear`, plus `case` (depths 4–6) | `the_sump_sample` |
| `colony_mine` | None | `MineDepth` (depths 1–6): `ore`, `mineral`, `scrap`, plus `colonist_case` (1 day in 2) | `the_gate_key`, `old_props`, `colonists_set` |
| `ice_caves` | `rime_carapace_spinner` (`open_test_pod`) | `IceDepth` (depths 1–4): `core` / `deep_core`, `mineral`, `probe`, plus test pod | `a_core_to_certify`, `test_pod`, `a_night_on_the_ice` |
| **`phobos`** | **`banded_regolith_runner`** (`PhobosServiceTunnel` `catch_stray`) | **`PhobosDepth`** (depth 1, 3–5/day): `station_data`, `robot_parts`; plus 3 daily strays in `PhobosServiceTunnel` | **`strays`** (`reached_phobos` -> `catch_stray`), **`larder`** (fly to Phobos, dock crate, calibrate bed, release) |
| `deimos` | `brass_glint_reticle`, `low_g_titan_carapace` (`open_cache`) | `DeimosDepth` (depth 1, 2–4 crates/day): `lost_standard`, `station_stock`; plus hub `open_cache` | `a_quiet_crate`, `deimos_survey` |
| `valles_marineris` | None | `VallesDepth` (depths 1–2): `sediment`, `mineral` | `layer_by_layer`, `daily_vance_core` |
| `olympus_caves` | None | `OlympusDepth` (depths 1–2): `mineral`, `ore` | `three_veins` |
| `polar_caps` | None | `PolarDepth` (depths 1–3): `core`, `dust`, `bubble` | None |
| `asteroid_belt` | `tin_can_drifter` (hub sealed can) | `BeltDepth` (claims 1–6): `metal_sample`, plus belt species | `belt_balance_job` |
| `outer_moons` | `frostline_ember_knee` | `MoonDepth` (depths 1–6): `frost_salt`, `ice_core`, plus prestige species | `core_for_the_lab`, `count_the_dose` |

- **Zones doc check (review fix).** Against `docs/design/zones.md` section 5 (zone table and "Phobos and Deimos as distinct places"), section 10.3 (example quests) and build step 17: met are the shuttle entrance, station-data and robot-parts finds (`PhobosDepth`, depth 1), escaped stock in warm tunnels (`banded_regolith_runner`, found_in phobos, 3 strays a day), Odalys as giver, low gravity, dust with a wipe stop, and the **Strays** personal quest (Husbandry XP, a new species). The band 21-40 is in `zones.json`. Honest answers: (1) depth 1 only matches the doc, which names no depth count for Phobos and calls the station "deep station" (section 10.2 band note); the Larder wing hangs off that deck. (2) `strays` and `larder` use `counter` steps (`reached_phobos`, `catch_stray`), not the section 10.2 checks `zone_visited`, `depth_reached`, `find_in_zone`; the doc requires no particular check, so this is not a gap, but they could be migrated. (3) The `zones.json` finds list is `station_data`, `robot_parts`, `tarantulas`, `gauge_blocks`, which covers the doc's "station data, robot parts, escaped station stock". **Open gaps (not built here):** section 10.3's Phobos **Story** quest *The Station's Last Log* (reach the old research desk, Odalys, quest point and XP certificate) and **Lab** quest *Window Dressing* (field-calibrated gauge before the window, Vance, Lab XP) have no quest record and no research-desk prop. Both are doc examples marked [PLACEHOLDER], so they are content for a later slice. No production bug found.
- **Cleanup & test:** Updated the stale class docstring in [scripts/world/phobos_hub.gd](../scripts/world/phobos_hub.gd) that still said Phobos had no species, find, or quest yet (`NEXT_SLICES.md` was not present in the repo). Added [tests/test_phobos_content.gd](../tests/test_phobos_content.gd) to pin Phobos's playable hub, native species, daily depth finds, and `strays`/`larder` quest coverage.

## 2026-12-05 — Bench score tests (slice 168)

- Added [tests/test_bench_scores.gd](../tests/test_bench_scores.gd) covering:
  - Difficulty tiers (`MinigameSettings.Mode` `RELAXED`, `STANDARD`, `SHARP`, `OFF`): `sweet_factor`/`speed_factor`/`MODE_NAMES` mapping, invariant grade thresholds across modes, and monotonic scoring/band narrowing across `SetTheZero`, `FixedPoints`, `PumpToPoints`, and `HoldTheReading` for the same off-center play.
  - Threshold boundaries (`SKIPPED`, `0`, `59`/`60`, `79`/`80`, `94`/`95`, `100`): `grade_name`, `is_graded`, `residual_factor`, `operator_factor`, `xp_factor`, `quest_bonus`, `job_bonus`, `earns_line`, plus `SetTheZero.score` sweet-spot edge (`SWEET_SCORE`) and `MISS_AT` cut-off.
  - Hand calibration score paths (`SKIPPED`, poor `59`, good `60`, perfect `100`): `record["grade"]`, `next_residual_scale` / `as_left` scaling, disarming after `calibrate()`, `calibration` and `lab_xp` scaling, and `HoldTheReading` (`hygrometer`) `next_operator_scale` arming.
  - Robot-score paths not in `tests/test_robots.gd`: robot on each instrument role (external unit, `HoldTheReading` unit with `operator_scale` forced to `1.0`, robot's own sensor, and bench-calibratable standard `reference_gauge` where `role == "standard"` disables `robot_score` and certificate grading), personal `calibration` XP staying unchanged vs `robotics` XP, and `robot_score` being exactly `ROBOT_SCORE` (Good).
- Review round: exact XP, robot score, residual and certificate-grade assertions now come from the real formulas; added offset sweeps, a MISS_AT just-inside check, the SKIPPED calibration path (`test_skipped_score_calibration_path`), refused and failed calibrations, a second player, a positive certificate grade and a Hold the Reading `calibrate()` test; scene setup frees its nodes and restores `MinigameSettings` path and mode even when a step stops early.
- Gaps/bugs: `GameState.calibrate()` leaves `next_residual_scale` armed after a refusal for a normal player; only `FarmCommands.calibrate_at_bench` disarms it afterwards, so any other caller would carry a stale residual into the next calibration. Not fixed (production code); the refusal test disarms by hand as the host does, and the FarmCommands path is not driven because it needs a running co-op session. The Mode.OFF rule that keeps a game from opening lives in `cal_bench_ui.gd` and `main_farm.gd` (scenes), so only the SKIPPED path it leads to is tested (`test_skipped_score_calibration_path`).

## 2026-12-05 — Quest zone checks (slice 170)

- Added the three `zones.md` §10.2 step checks (`zone_visited`, `depth_reached`, `find_in_zone`) to `QuestEngine` ([scripts/quests/quest_engine.gd](../scripts/quests/quest_engine.gd)): `CHECKS`, `data_problem()`, `check_value()`, and SP811-clean `progress_text()`.
- Recorded per-player visits (`reached_<zone>` for all zones including `lava_tubes` and `colony_mine`), per-player deepest depths (`depth_<zone>`), and per-player finds/species (`find:<zone>:<kind_or_species>`) in `GameState.action_counts` ([scripts/autoload/GameState.gd](../scripts/autoload/GameState.gd)), which is already saved and synced. Farm-scope `zone_visited` and `depth_reached` also read the existing farm-wide `zones_unlocked` and `deepest_depth` (a deliberate bridge for old saves); farm-scope `find_in_zone` reads only the players' `find:` records (a species caught elsewhere, or in an old save, does not count). Player-scope steps read only the owner's `action_counts`. `depth_<zone>` and `reached_<zone>` are written for the acting player by the command (`move_rover`, `fast_travel`, `change_depth`, `use_lift`, `change_belt_depth`) and for every other player by their own `report_place`; one player's descent never credits another. A `report_place` credits only a zone in `zones_unlocked` (shuttle places are judged by the trip checks) and a depth no deeper than `deepest_depth`, so a bare client report writes no record. `reached_<zone>` is a trip count for a driver (`move_rover`, `fast_travel` count every trip) and a once-only flag for a passenger or walk-in (`_note_player_visit`): `zone_visited` reads it as 'at least once', and no shipped `counter` step uses `reached_*` with `at_least` above 1 for a passenger (intended; do not add one). Moon and belt find keys carry the layout's own `kind` (tested). `data_problem()` also refuses a step with both `find` and `species`, and a `depth` that is fractional or deeper than that zone's own maximum (`ZonePresence.place_problem`), or of a zone with no scene. `CoopSession.PROTOCOL` stays unchanged (no new saved or synced fields).
- Added unit tests in [tests/test_quests_zone_checks.gd](../tests/test_quests_zone_checks.gd).

**Decisions for Ryan**

- [PLACEHOLDER] Progress text templates (`"Visit %s"` / `"Visited %s"`, `"%s: depth %s of %s"`, `"Find %s in %s"` / `"Found %s in %s"`) and `action_counts` key prefixes (`depth_`, `find:`) are placeholders until tuned or wired into `QuestLog` rows.
- [ASSUMPTION] No backfill: players who visited, descended or found things before this slice have no `depth_*`, `find:*` or (for Lava Tubes, Colony Mine, Belt, Moon) `reached_*` records, so a player-scope step asks them to do it again. `reached_<zone>` is now also written for passengers and walk-ins (once, by `report_place`), so a quest offer that reads `reached_<zone>` opens for them too. `find` ids are not checked against a kind list in `data_problem()` (kinds come from several layouts).
- [ASSUMPTION] Existing `data/quests.json` quests that use `counter` (`reached_*`, `catch_stray`, `take_*`) were left untouched so no shipped quest behavior or save state changes.

## 2026-12-05 — Quest log UI tests (slice 171)

- Added [tests/test_quest_log_ui.gd](../tests/test_quest_log_ui.gd) covering missing `QuestsUI` ([scripts/ui/quests_ui.gd](../scripts/ui/quests_ui.gd)) and `FieldPhoneHUD` ([scripts/ui/field_phone_hud.gd](../scripts/ui/field_phone_hud.gd)) cases:
  - Building/opening `QuestsUI` with the quests table really emptied (`NONE_OPEN`, no cards, no section headings, no `DoneStop`); the `Heading_*` check has a positive control in the tracking test.
  - Tracking/untracking via `ui_accept` while open, enforcing a single `PinTag` across multiple quests including a personal (`"scope": "player"`) quest, and syncing `FieldPhoneHUD._pinned_label`.
  - Signal-driven refresh (`GameState.quests_changed`) when a quest finishes via `GameState.update_quests()`, moving it out of active cards into `DoneStop` and hiding the HUD pinned label.
  - Phone log ordering: quest offer, progress, completion, and giver lines each appear exactly once, chronologically in `GameState.phone_log` and newest-first in `FieldPhoneHUD._log_label` (the test connects `phone_message` to `push_log` itself, as `main_farm.gd` does).
  - Owner scoping of the quest log: a personal quest held only by the guest is not listed for the host, and is listed once for the guest.
- **Gaps found (not implemented in game code; no game code changed in this tests-only slice):**
  - Accepting an offered quest from the quest log UI is not built yet (`QuestEngine` auto-accepts offered quests, and `QuestsUI` cards only toggle `QuestPin`).
  - Per-owner filtering of personal-quest phone lines is not built yet (`GameState.post_phone` posts to the shared `phone_log` / `phone_message`; `QuestEngine` only deduplicates identical lines per `update()` pass; read from the code, not tested in this slice).

## 2026-12-05 — Halve steering usage drift (slice 133)

- `rover_steering_encoder` `usage_drift_rate` in `data/sensor_drift_config.json` halved from `0.03` to `0.015` degrees per metre driven (playtest #11), giving about 260 m of driving from as-left to the 4.0° tolerance. `daily_drift_rate` and Bram's wide-tread halving are unchanged.
- `rover_steering_encoder` `usage_drift_rate` halved again, from `0.015` to `0.0075` degrees per metre (Ryan, 2026-12-10, slice 292): a Dec 10 playtest left tolerance after about 250 m while a day of driving is about 2,500 m. About 520 m from as-left to the 4.0° limit; wide treads halve it again. `GameState.put_farm` now works the steering rate out from the data file (times the treads multiplier when the save has `has_wide_treads`) instead of trusting the saved number, so old saves and co-op guests get it; the saved steering error is not reset.

## 2026-12-05 — Robot work passes or is a skip (slice 167)

- `MinigameScore.robot_score(oot_sensors: int) -> int` in `scripts/minigames/minigame_score.gd` is pass / fail: `ROBOT_SCORE = 60` (Good) when none of the robot's other sensors is out of tolerance, else `SKIPPED`. This is what a player's poor try becomes, so a robot is never worse than a skip and never better than Good. The earlier per-sensor penalty, floor and cap are gone: under 60 they all gave the same result as a skip.
- `GameState.calibrate()` scores a robot's bench calibration only when its effect applies: a standard is used, the instrument is not itself a standard, and the robot exists. The instrument being calibrated is left out of the count. The factor is a local passed to `zero()`, never written to the sensor, and a factor a player armed is taken back, so nothing leaks into the next calibration. Otherwise the robot's row is a skip with no grade.
- `record["grade"]` (Good) feeds the certificate grade only for a standard, which a robot never earns, so job bonuses are unchanged. The XP multiplier goes to the programming player's lab and Robotics XP. `counts_for()` is unchanged, so quest steps needing a player's hand still ignore robot rows. Only the host runs robot cards (`GameClock.advance` is host only). No new saved or co-op fields; `CoopSession.PROTOCOL` is untouched.

**Decisions for Ryan**

- [DECISION for Ryan] The slice text said the certificate grade would follow the robot's score. As built, a robot never changes a certificate grade or a job bonus: a grade reaches a certificate only for a standard's own calibration, which a robot never grades, so only the residual (and the record row's grade) is delivered. Say if a robot should grade certificates.
- [DECISION for Ryan] A Good robot calibration multiplies the programming player's XP by `xp_factor(60)` (1.15 now), so an unattended robot earns more than a hand calibration that skips the game (1.0). Say if robot work should earn the plain 1.0.

- `MinigameScore.ROBOT_SCORE = 60` [PLACEHOLDER] (Good grade) for a robot with all other sensors in tolerance.

## 2026-12-05 — Shuttle trip rows show the zone soft warning (slice 161)

- `Shuttle.trip_zone(place)` ([scripts/world/shuttle.gd](../scripts/world/shuttle.gd)) maps the moons (`phobos`, `deimos`) to their `ZoneData` id (`&""` otherwise, long-haul places included; hauls keep `Shuttle.haul_warning`).
- `ShuttleUI` ([scripts/ui/shuttle_ui.gd](../scripts/ui/shuttle_ui.gd)) now shows `ZoneData.warning_text(zone, GameState.lab_level())` in the day-trip rows (`lines()`) when licensed, once only (the expedition section on the same panel does not repeat the Deimos warning). `haul_view()` hides the level warning whenever a hard problem already shows but keeps the sitter warning. Book buttons stay enabled, `trip_problem`/`expedition_problem`/`haul_problem` and host checks are unchanged, and `CoopSession.PROTOCOL` stays untouched.
- Tests: [tests/test_shuttle_ui.gd](../tests/test_shuttle_ui.gd).

## 2026-12-05 — Personal-quest phone lines once per pass (slice 163)

- [ASSUMPTION] Within one `QuestEngine.update()` call (all its rounds), an identical phone line of a `"scope": "player"` quest is posted to `farm.post_phone` once: a line is skipped only when a different owner already posted it (a per-quest map of line to first owner). One owner's own repeated lines post as before. Daily asks are not deduplicated: each player is told their own ask and its end. The per-player job line stays raw. A later `update()` call (even the same day) posts its lines again. Farm-scope quests, per-player state and rewards are unchanged. `CoopSession.PROTOCOL` stays 93 with no new saved fields or commands.
- For Ryan: reward lines ("Reward: 100 credits", "OIRM counts ... lab XP") show once while paid to each owner, so they under-report the total.
- If per-player phone display lands (the open question below), the key must become (recipient, line), or a second owner's copy is dropped.
- The existing 1925 open question for Ryan ("should personal lines be shown only to their player?") stays open.

## 2026-12-05 — Polar Caps depths 2-3 (slice 121)

Ryan chose two more depths for each far zone. The Polar Caps gain two wide layered-ice halls with longer sight lines, the same kinds of finds, and way-up beacons. The cold and white-out apply on both floors. Co-op protocol is 93.

**Decisions for Ryan**

- Lab level 66 [ASSUMPTION] uses the Ice Caves depth 2 mechanism, a lab gate on the hatch down from depth 1. The Ice Caves gate's level 35 is below the Polar Caps hub band and would already be open on reaching it. Level 66 sits inside the 60–72 band.
- Depth 3 uses hatches for travel [ASSUMPTION].
- Each depth below 1 adds 25% of the base credits and one crystal ore to finds that already pay ore [PLACEHOLDER]. Cores still go in the cold box when it has room.

## 2026-12-05 · Ice Caves depths 3 and 4 and the lift (slice 120)

Ryan chose four Ice Caves depths [PLACEHOLDER] and a lift. The existing lab level 35 gate [PLACEHOLDER] still governs depths 2 through 4. The shared lift repair at depth 3 costs 100 CR and 2 crystal ore once [PLACEHOLDER], gives free travel both ways, and opens depth 4 [ASSUMPTION]. Cavern credits scale by 25% of the depth-2 reward per level, and minerals add one crystal ore per level [PLACEHOLDER]. The lift and depth records use the existing save fields. Co-op protocol is 92.

## 2026-12-05 — Feel: depth way-up beacon (slice 117)

- WAY UP pads from depth 2 down in the Lava Tubes, Colony Mine, Flooded Aquifer, Olympus Caves and Valles Marineris get a visual-only teal beacon post. The lamp uses emission only (2.8× [PLACEHOLDER]) with no light nodes. The post is offset from the pad centre by 1.15 m in X and 1.0 m in Z, with its base 0.04 m up on the slab [PLACEHOLDER].

## 2026-12-05 — Slice 104: ZoneScatter 3, Polar Caps

- `ZoneScatter` ([scripts/world/zone_scatter.gd](../scripts/world/zone_scatter.gd)) now wires `polar_caps` (`PolarDepth.ZONE`) in `ZONES`, `zone_keep_clear`, and `_plain_layout`, and `PolarHub._build_zone()` calls `_add_scatter()`. Depth 1 stays clear (`_scatters_at_depth` keeps depth 1 empty; `PolarDepth.MAX_DEPTH` is 1, so only the hub scatters). `CoopSession.PROTOCOL` stays at 91; no collision, no `Light3D`, no saved state, and no RPCs.
- **Density [ASSUMPTION] / [PLACEHOLDER]:** Copied `ice_caves`'s `grade: 2` and `deeper: -1` with clutter `ice_column` (2), `ice_block` (2), and `frozen_probe` (1), plus two new voxel-model kinds: `polar_ice_spire` (weight 2, recipe `Vector3i(11, 20, 11)` sixteenths, `Shape.CYLINDER` fallback) and `polar_frost_drift` (weight 1, recipe `Vector3i(18, 8, 11)` sixteenths, `Shape.PRISM` fallback).
- **Model rendering:** `ZoneScatter._model_mesh` caches the first valid `Mesh` from each GLB scene (`res://assets/voxels/polar_ice_spire.glb`, `res://assets/voxels/polar_frost_drift.glb`) per kind in `_model_meshes`, scales its AABB (with the mesh node's transform relative to the GLB root, identity in both current GLBs) to the recipe size in `_drawing`, keeps the GLB's own materials, clears the cache in `reset()`, and falls back to the recipe primitive if the GLB cannot be loaded.
- **Keep-clear [PLACEHOLDER]:** Hub keeps `ZoneDepth.START_CELL`, `ZoneDepth.UP_CELL`, `BEACON_CELL`, `HUB_HATCH_CELL` (+ `Vector2i.DOWN`), `PolarDepth.SIGN_CELL`, `PolarDepth.CENTRE_CELL`, and `Camp.CELLS` (if present) clear with `MARGIN = 1`, plus the `PolarHub.SPIRES` and `PolarHub.LAYERS` cells and the hatch snow drift as plain cells. The decor cells are copied into `POLAR_HUB_DECOR` (a test keeps it equal to `PolarHub`); the drift offset is `PolarHub.DRIFT_OFFSET` and its cell also gets a margin. Depth keep-clear adds nothing: polar depths are clear because depth 1 never scatters.

## 2026-12-05 — Olympus breakdown blocks (slice 111)

- Olympus halls gain up to 3 breakdown blocks per depth starting at depth 2 [PLACEHOLDER]. Each is 2×2 cells on the 24×22 grid of 3 m cells (6×6 m), with a 4.5 m main slab [PLACEHOLDER]. A 1-cell floor margin [PLACEHOLDER] separates each footprint from the hall edge, other blocks, finds, skylight, START/UP/HATCH/LIFT, and the trunk, landing and both connector carves.
- Finds and skylight are picked on the original floor first. Find IDs, cells, kinds and veins are unchanged. Blocks use the integer seed/depth/day stream with tags 500–523 and up to 8 distinct candidate tries per block [PLACEHOLDER]. The flood from START must reach UP, all finds, the skylight and every remaining floor cell. A slot can be skipped if no candidate passes.
- [ASSUMPTION] The large blocks collide, as proposed in slice 93. Their solid grid cells provide player and rover collision and drive the host's footprint checks. The host's existing save-load check re-parks an overlapping rover at START. Saved markers are kept. The slabs replace small breakdown scatter from depth 2 down, while depth 1 and the hub keep their existing behavior.
- `CoopSession.PROTOCOL` moves from 88 to 89 because both peers derive the new collision layout from the seed.

## 2026-12-05 — ZoneScatter 2: moons and far sites (slice 96)

- `ZoneScatter` ([scripts/world/zone_scatter.gd](../scripts/world/zone_scatter.gd)) now covers `phobos`, `deimos`, `valles_marineris`, and `olympus_caves` in `ZONES`, `zone_props`, `zone_keep_clear`, and `_plain_layout`. All props are non-colliding `MultiMeshInstance3D` decoration; nothing is saved or synced, and `CoopSession.PROTOCOL` stays at 88.
- **Moon hub deck grid [PLACEHOLDER]:** Phobos and Deimos hubs use `MOON_GRID_SIZE = Vector2i(22, 22)` at `CELL_M = 3.0` m (`[-33, +33]` m on the 72 m `DeckPlate`, inside `PhobosWalker.EDGE_M = 34.0` m). [ASSUMPTION] `PhobosDeep` and `DeimosDeep` are depth 1 only (so they get no scatter), and `PhobosServiceTunnel` is the cramped conduit to depth 1 (no scatter).
- **Moon keep-clear [PLACEHOLDER]:** Lander pad/shuttle apron at `(-14, 1)` radius 10.2 m, Phobos station rect `[-12, -19.2]..[15.6, -9.0]` and craters (radius 4.5 m), Deimos hab at `(4, -15)` radius 7.6 m, Deimos camp at `(6, 8)` radius 3.8 m, and Deimos craters (radius 4.2 m) are kept clear, plus `MARGIN = 1` cell around `ARRIVE_AT`, consoles, boards, signs, hatches/arrivals, cache, and pod.
- **Valles Marineris & Olympus Mons:** Both reuse the 24x22 `ZoneDepth` grid for hub (depth 0) and depth 2 (depth 1 gets none). Valles uses `area_grades` `"wall_foot"` (grade 4 beside `#`, grade 1 on open floor). Keep-clear adds `VallesDepth.SIGN_CELL`, `OlympusDepth.SIGN_CELL`, `OlympusDepth.HUB_SKYLIGHT_CELL`, `OlympusHub.BLOCKS`, and depth `skylight` with `MARGIN = 1`.
- **New recipes [PLACEHOLDER] / [ASSUMPTION]:** Added `&"fallen_layer"` (`Shape.BOX`, `Vector3i(16, 4, 10)`, `Color(0.68, 0.48, 0.36)`) and `&"breakdown_block"` (`Shape.BOX`, `Vector3i(22, 14, 18)`, `Color(0.24, 0.20, 0.19)`). Both stay non-colliding and within a 3 m cell (`half_ticks <= 23`).
- **Hooks & tests:** `_add_scatter()` called at the end of `PhobosHub._build_world()`, `DeimosHub._build_world()`, `VallesHub._build_zone()`, and `OlympusHub._build_zone()`. Updated `test_only_these_zones_and_generic_roll` in `tests/test_zone_scatter.gd` and added `tests/test_zone_scatter_moons.gd`.

## 2026-12-05 — Zone small clutter (slice 93, ZoneScatter 1)

- `ZoneScatter` (scripts/world/zone_scatter.gd) adds small clutter with no collision to the hubs and the depths from 2 down of the Lava Tubes, the Flooded Aquifer, the Colony Mine and the Ice Caves (layout_density.md §5, §6, §8). Depth 1 of every zone gets none (§5, Ryan's answer to Q4). The props are decoration only: no body or shape, no clicking, no dig interaction, nothing saved or sent. `CoopSession.PROTOCOL` stays at 88 (§6 Co-op: only colliding props bump it).
- Each cell decides on its own from integer hashes (`ZoneDepth.mix`) of the place's stream (`ZoneDepth.stream(seed, zone, depth, day)`, salted) and the cell. There are no Godot random numbers, no running totals, no cap that stops early, and no float tests. A hub uses day 0, because it is not rebuilt at 06:00. A depth uses its layout's day. Drained pools and shored rooms do not change the result, because pools, seals and rockfalls are always kept clear.
- The public API is generic so slice 96 can reuse it for the moons: `props(zone_id, depth, cells, keep_clear, layout_seed, grades)` and `build_scatter(parent, props, grid_size, cell_m)` (one `MultiMeshInstance3D` per kind, primitive meshes), with helpers `stream_seed`, `floor_cells`, `area_grades`, `with_margin`, `chance_for`, `world_position`, `signature`. `zone_props`/`zone_keep_clear` wire the four zones; any other zone gets nothing from `zone_props`. [ASSUMPTION] Recommended: slice 96 calls `props` with its own deck cells and keep-clear list.
- Kinds and weights come from each zone's `density.clutter` list in data/zones.json (all four already had kinds; no JSON change). Each kind maps to a primitive recipe (box, prism, tapered cylinder, or a pipe lying on its side) 0.1 to 1.6 m in size, scaled ×0.75 to ×1.125, with 64 turn steps [PLACEHOLDER]. Moon kinds (service crate, regolith pile, abandoned kit, pod, talus) have recipes ready for slice 96, but nothing uses them yet. The big kinds (`fallen_layer`, `breakdown_block`) have none [ASSUMPTION: they should collide, which would need a PROTOCOL bump].
- Density per 3 m cell [PLACEHOLDER]: chance out of 256 by grade 1–5 is 10/24/44/64/84, and the most props per cell is 1/2/3/3/4 (SurfaceScatter's CHANCE/CLUSTER idea, retuned for cave cells). Sub-areas: the Aquifer `banks` (`beside_water`, grade 4) are floor next to a `w` cell; the Mine `junctions` (grade 3) are floor open on four sides outside the rooms. The density `deeper` field moves the chance by 6/256 per level below depth 1 [PLACEHOLDER]. The Mine fills up and the Ice Caves open out; the Lava Tubes and the Aquifer stay the same. Recommended: keep these until a windowed look.
- Keep clear: only plain floor (`.`) gets props, never rock, water or arches. A 1-cell margin [PLACEHOLDER] surrounds the start, the way up, the tunnels' beacon mast (10, 19), the hatch and lift and the cells a rover comes out at beside them, the finds, rockfalls (Mine) and rockfall rubble (Lava), vents, pools and seals (Aquifer), the camp, and each hub's fixtures (Lava rack, board, beacon spots and pool; Aquifer crate, sign and pump house; Mine crate, sign and winch house; Ice crate, sign and test pod). The cells of the existing decor (pipe runs, racks, probes, timber sets, rails, stencil signs) and slick patches are kept clear without a margin. A prop's footprint stays inside its own cell, 2/16 m [PLACEHOLDER] from the edge.
- Budget: at most 300 small instances in a zone depth or a hub (§6). This is a test ceiling, not a runtime cutoff. Expected counts are well under it (roughly 10–120 a place).
- Hooked at the end of each scene's `_build_zone` (BasaltTunnels, FloodedAquifer, ColonyMine, IceCaves), after the layout is known. The scatter is a child of the world node, so it is freed with the scene whenever a new depth, a new day or a drained pool swaps the scene. It never needs hiding underground.
- `tools/measure_land.gd` is unchanged (it measures the surface only). Tests: tests/test_zone_scatter.gd.

## 2026-12-05 — Belt debris save (slice 91)

- Saves and co-op snapshots carry the last debris pass judged for each player at each Belt claim. The 06:00 rollover and save/load discard past-day entries. Older saves start with an empty record.
- Reloading during an already judged pass preserves the judgment and prevents a second instrument hit. The new synced field raises `CoopSession.PROTOCOL` to 88.

## 2026-12-05 — Aquifer chambers (slice 89, LD7b)

- Slice 89 floods the interiors of the existing rooms on Flooded Aquifer depths 2–6 [PLACEHOLDER]. Each room gets one [PLACEHOLDER] permanent basin, 4–5 by 3 cells [PLACEHOLDER], with a dry rim at least 1 cell wide [PLACEHOLDER]. The existing 2-cell channels [PLACEHOLDER] lead through the pumpable pools to the trunk. The integer stream chooses basin widths and offsets.
- Find IDs, counts, room assignments, and hazard IDs stay the same. The reachability check treats the pumpable pools as drained and checks the landing, exits, lift clearance, and finds. If a layout fails, generation uses the previous carve. The hub and first depth retain their existing layouts.
- Permanent basins use the deep-water tint and solid water cells. Draining a pumpable pool exposes its silt floor. The layout change raises `CoopSession.PROTOCOL` from 86 [PLACEHOLDER] to 87 [PLACEHOLDER].

## 2026-12-05 — Land measure scatter report (slice 75)

- Slice 75 reports scatter milliseconds and their share of the measured 240 m ground build time for information only. The scatter ms vs ground ms comparison is not a gate. The roughly 735 ms headless ground-plus-tint figure in layout_density.md §6 is a historical reference.

## 2026-12-04 — Surface big clutter (slice 74, LD3a)

- `SurfaceScatter` builds `BigScatter` on the farm surface. The big roll uses the existing 4 m cell grid, grade lookup and keep-clear map. A separate hash stream rolls weighted boulders, slabs, ledges, basalt blocks, flow ridges and frost rocks in grades 3–5. Big props take only cells with an empty original small roll, so the small layout and signature remain stable. Cargo rows and vents stay with their dressings.
- The original Basalt lane crossed a road lamp and the hill rock terrace. The [PLACEHOLDER] 6 m strip now follows (35, −23), (44, −24), (51, −26) and (58, −36), with an 8 m turning circle at each end. Big footprints clear the lane by the 1.25 m rover half-width plus 0.5 m margin. The centre-based lane mask adds a conservative 1.5 m for terrain cell corners and uses 16 position ticks per metre [PLACEHOLDER]. The original Basalt strip and post exclusions still determine the small rolls. Posts that would sit inside a bend or crowd the mine approach are omitted. Small instances under relocated posts are hidden when drawn.
- [PLACEHOLDER] Tuning uses grade 3/4/5 chances of 3/5/13 per 256, salts 64–66, quarter-turn box orientations, and a test ceiling of 40 props per biome. Primitive box recipes (width × height × depth in metres) are boulder 3 × 2.5 × 2.5, fallen slab 3.5 × 1 × 2, broken ledge 3.5 × 2 × 2.5, basalt block 2.5 × 2.5 × 3, flow ridge 3.5 × 1.5 × 2, frost boulder 2.5 × 2.5 × 3, and frost slab 3.5 × 1 × 2. Recipe colours are placeholders until dedicated art is available.
- Big bodies use world collision layer 1 with zero mask, preserving the uplink's layer 4 ray. Each prop stays at its natural-ground transform. Terrain and stone changes hide it and disable its shape whenever any indexed 2 m footprint cell is dug or covered. Refilling and clearing stone restores the same body.
- Slice 76 can use `SurfaceScatter.big_props_at(cell)` for candidate indices when implementing the visible-prop refusal in `Terrain.dig_problem` and grade-5 lane dig and stone refusals. Slice 80 will use occupied footprints for the old-save rover/player nudge. Co-op protocol moves from 79 to 80. There are no new save fields or wire fields.
- Surface route, budget and small-layout regressions use seeds 0, 7, 99 and 424242 [PLACEHOLDER]. New farms generate their own seeds, so the test uses the declared initial seed 0 as its baseline. The BFS grows existing obstacles by the rover half-width and uses `Terrain.PAD_STEP_M` for driveability. The surface approaches lead to the zone entrances and lifts below ground. The collision test casts a 4 m world-layer probe [PLACEHOLDER] and checks the uplink with the same ground and rocks before and after adding scatter.
- Review fixes: lane posts are rejected within the 4 m turning circle plus the post's half-diagonal of either lane end [PLACEHOLDER]. Small rolls and the signature stay frozen on the original lane, but at draw time small instances on the live lane strips and turning circles are hidden, like relocated posts. `SurfaceScatter.keep_clear` keeps its fixed + seed-delta contract; `BigScatter.keep_clear` adds the big-prop clearance.
- Godot 4.7.2 headless `tools/measure_land.gd` measured 200.6 ms for a cold scatter build after terrain, with 85 small groups, 395 small instances and 23 big bodies on that run’s startup seed.

## 2026-12-04: Loom remote benches and phone Loom (slice 69c)

- **Remote benches (`LoomUI`, `GameState.bench_problem`):** Added a `BENCHES` section to `LoomUI` (`scripts/ui/loom_ui.gd`) listing `LoomUI.bench_instrument_ids()` (`GameState.bench_unit_ids() + GameState.standard_ids()`, matching `CalBenchUI._rebuild_list()`). `GameState.bench_problem()` exposes the same refusal checks as `calibrate_at_bench` (on a moon, past 06:00 with friends in, OIRM-only standards, missing references, TUR under floor, standard at OIRM). `calibrate()` and `bench_problem()` share one helper (`_calibration_refusal`), so the reasons cannot drift. When `LoomUI.bench_ui` is wired (in `dome_interior.gd`, `main_farm.gd`, and `basalt_tunnels.gd`), pressing `CALIBRATE` hands off to `CalBenchUI.open(id)` (reusing the full bench UI and minigame flow); the Loom hides only once the bench is up and returns (to the same row) when that visit closes. A refused row shows the reason and the Loom stays. Without `bench_ui` the Loom refuses with a note: there is no one-click calibration. Rows update in place (rebuilt only when the instrument list changes) so focus is kept.
- **Contracts:** Remote calibrations go through `FarmCommands.request(&"calibrate_at_bench", ...)` with no bypass beyond standing at the bench, so `cal_log` records have `performed_by = player_id` (including guests via the host connection) and `programmed_by = ""`, counting toward OIRM contracts (`contract_run`, `second_contract`, etc.) identically to bench calibrations.
- **Phone Loom (`FieldPhoneHUD`, `GameState.phone_loom_problem`):** Added a `LOOM` button (`loom_pressed`) to `FieldPhoneHUD` (`scripts/ui/field_phone_hud.gd`), wired in `main_farm.gd` and `basalt_tunnels.gd` (covering all rover zones). It requires both `lab_gate_open("loom")` (lab level 40) and `gossamer_link_unlocked()` (`QuestEngine.is_done(self, "gossamer_link")`, the relay dish quest); while locked, the button is disabled with the lock reason (`"needs lab level 40"` or `"needs The Gossamer Link, the relay dish"`, after `LOOM`). `DRIVE` leaves through the dome airlock, so from the farm or a zone (the phone Loom) it is disabled for every rover with `"Drive from the dome console."` whenever the scene is not the dome (`"Already here."` when already in the target scene); the phone Loom is for the benches and the card editor.
- **`[PLACEHOLDER]`s:** `BENCHES` scroll height (`180` px), phone `LOOM` button height (`40` px before `PHONE_SCALE`), and all lock/status/refusal wording (`"Drive from the dome console."`, `"Already here."`).
- **`CoopSession.PROTOCOL` status:** Unchanged at **79** (no new command, no new synced field, no wire shape change).
- **Tests:** `tests/test_loom_benches.gd` (protocol pin, Benches instrument list and OIRM refusal, remote calibration record and contracts for host and guest, host refusals incl. combined cases, `CalBenchUI` handoff/return in instruments-only mode, phone Loom relay dish + lab gate on the farm and tunnels scenes, Drive off outside the dome for both rovers).

## 2026-12-04 — Larder 3: harvest and export (slice 64)

- **Due rule:** `LarderWing.harvest_waiting(state, day, LARDER_HARVEST_DAYS)` is a pure function of `larder_state` and the day (`stage == 5`, `crate == "consumed"`, `released_day >= 0`, `harvests_taken == 0`, `day >= released_day + 3` [PLACEHOLDER]). No tick needed, so saves before the day work. `GameState._on_day_started` posts Odalys's arrival line once on `day == released_day + LARDER_HARVEST_DAYS` and emits `larder_changed` (`FarmSync.SHOW_THE_DAY` includes `&"larder_changed"`).
- **Harvest (`larder_harvest`):** host command at the harvest crate on the farm landing pad (`LarderWing.crate_near(..., Shuttle.HOST_SLACK_M)`, anchored at `LarderWing.PAD_CRATE_AT`, not the terminal); a miss answers `LarderWing.AT_PAD` ("Go to the farm landing pad first."), which names the pad as a whole. A refusal at the crate shows its own `LARDER:` line and does not fall through to the terminal's "too far" text. Advances `stage` to 6, increments `harvests_taken` (capped by `LARDER_HARVESTS_MAX`), and grants 1 whole `orbital_silk_spinner` spool into the existing silk stock (`_add_spool`, no new top-level state).
- **Export (`larder_export`):** one-time host command at stage 6 at the landing pad terminal (`stage` -> 7). Pays `LARDER_EXPORT_CREDITS` (3 000 CR [PLACEHOLDER], credits only, no zone XP) and sells any crops waiting in `harvest_bin` in the same lump via `sell_harvest_to_lin`, without requiring crops. Logs `Intrinsic silk standard (your conservatory)` and Odalys's Project Sunsetting cancellation call naming Lin and Kestrel.
- **Pad prop & UI:** `LandingDressing` reuses `res://assets/voxels/harvest_crate.glb` at `CRATE_AT = Vector2(9.2, 100.5)` (offset from `TERMINAL_AT` and `RETURN_AT`, off the slab). Pressing `interact` at the pad collects the waiting crate; `ShuttleUI` shows the export button at stage 6.
- **Spool kept:** export neither requires nor consumes the harvested spool: the harvest is the silk, and the export is the one-time Larder lump pay (3 000 CR [PLACEHOLDER]). The crate verb and host check measure from `LarderWing.PAD_CRATE_AT`, not the terminal; export stays at the terminal.
- **Quest chain:** new `larder_export` quest in `data/quests.json` (`scope: "farm"`, `giver: "odalys"`, `gates: { "quest_done": "larder" }`) with `larder_stage_at_least` steps at 6 and 7, no zone XP and no second `intrinsic_standard`.
- **Co-op:** `CoopSession.PROTOCOL` 77 -> 78 for `larder_harvest` and `larder_export`.

## 2026-12-04 — The Larder wing (slice 63)

The fixed bulkhead off Station deck 1 opens once Odalys's quest is on the books and the crate is sealed, at the dock, or consumed. Below lab level 60 the wing shows a warning. The 02:00 recall preserves the docked crate and each completed calibration.

The bed gauge uses the farm's dome atmosphere gauge (kPa), the thermometer uses the terrarium thermometer (°C), and the scale uses the hanging field scale (kg). Each reference must be in service with a current calibration. Releasing the colony completes the quest and pays 1,500 credits and 13,840 lab XP [PLACEHOLDER].

## 2026-12-03: Belt hazards and gear (feat/belt-hazards)

Slice 52 (belt and outer moons design §10 item 6 and §4.4). Every number, price, prop and line is a [PLACEHOLDER]. Copy is in `economy.json` under the `belt_gear_*`, `belt_float_*`, `belt_station_*` and `belt_debris_hit` entries.

- The debris cycle is a function of the clock (`BeltHazards`): a pass crosses a claim every 180 game min and lasts 20, each claim 60 min after the one above. The host judges: each player in a claim (by the place they last reported) is hit once per pass at their claim, through `_judge_debris` on the clock tick, and a pass is never judged twice for a player. `_debris_judged` is saved for the current day, so a reload preserves a pass already judged. A large clock jump counts every pass it crossed as one exposure each [ASSUMPTION].
- A knock wears one pack instrument that is in service (`soil_probe`, `field_hanging_scale`; the pass picks which by a hash) by 0.25 of its MPE through `DriftingSensor.add_wear`. The bench decides what that means. The shelter-behind-a-rock mechanic of the design is not modelled.
- The shielded bag stops a knock outright and cuts a fold's dose wear through `DoseRules.SHIELDED_BAG_FACTOR` (`GameState.bag_factor`, for slice 58). The anchor line caps a miss's clock cost at the first claim's. The suit clip refuses drops.
- Only crystal ore floats (`drop_item`). Quest items, one-use rewards, keepsakes and gauge blocks never do, and the validator refuses them in a save. `miss_belt_catch` itself drops one ore on the host after an accepted miss when the player has no clip, has ore and the floaters are not full; the client sends no second request. Up to 24 floaters a day. A drop rests beside a grip the host picks. `fetch_floater` works from the claim it floats in. `floaters_today` is saved (SAVED_LATER, default `{}`), synced through `floaters_changed` and cleared at 06:00 on load, on save and at the day start.
- Gear lives in the loadout entry (`gear`, a list of ids from `Loadout.GEAR_IDS`), so it is per player and old saves have none. `set_loadout` and `set_lab_coat_color` keep it; `loadout_of` is unchanged. The Belt outpost shop sells it for 10, 40 and 60 CR from the shared wallet (`buy_zone_gear`).
- The tether station at claim 3 is that claim's lift: `repair_lift` at the belt costs 150 CR and 3 crystal ore and records depth 3 in `lifts_repaired`. `ZoneDepth.max_depth_of` now knows the belt so the record validates.
- Protocol 67 -> 68: three commands (`drop_item`, `fetch_floater`, `buy_zone_gear`), one synced field (`floaters_today`).
- Protocol 69 -> 70: one command (`take_moon_find`), one synced field (`moon_finds_taken`); moon depths 1 to 4 (slice 58), dose folded on the host, cleats and the base heater.

## 2026-12-03: Belt claims (feat/belt-depths)

Slice 51 (belt and outer moons design §10 item 5 and §§4.2–4.4, 4.7, 7–8). Every new tuning number, prop dimension, colour and player-facing line is a [PLACEHOLDER]. The new copy is in `economy.json` under the belt claim entries.

- The hub hatch leads to claims 1–3. A farm seed, depth and day lay out four grips with up to 2 m of lateral offset. Grip spacing along the run grows from 5 m to 7 m. The first and last grips carry the hatches. A claim reseeds at 06:00 and the walker starts at the entry grip.
- Click a grip for a half-charge push or hold Shift for a full-charge push. Use the movement keys on the tether. The host charges the existing 15 game min on a reported miss. The guest simulates its own walker and the host derives the cost from the player's claim.
- Each claim has two metal samples at its middle grips. Each sample pays 15 CR times the depth into the shared wallet, once per farm per day. `take_belt_find` checks the traveller's claim, layout day, sample ID, prior take and suit air on the host.
- Six game hours of suit air share `cold_since` across claims. The hub pauses air use during the 0.75 game hour grace and refills the suit after the grace. Spent air blocks samples. The hatches stay usable.
- `belt_finds_taken` validates and syncs with the farm, prunes to today on save/load, and resets on a new farm. Protocol rises from 65 to 66 for the field and the three host commands.
- Review round 2: the client reconciles from the host. A refused belt report makes `BeltClaim.adopt_host_depth` take `GameState.depth_of()` (rebuild the claim, go to the hub for 0 or down to the claim for above 0), and the hub sends no `(belt, 0)` report while its hatch request is pending, so a late report cannot undo an accepted hatch. The claim's miss lockout lasts at least `BELT_MISS_GAP_MS`; the host's miss stamp is dropped when the player leaves or a farm loads.
- Accepted trust gaps (honour system, like the other zones): a guest's walker is its own, so one miss is allowed per `BELT_MISS_GAP_MS` per guest (a looping guest can still spend that clock slowly, each guest separately). The host has no position authority for belt depth: it checks only adjacent hatch steps, and a modified guest can go 3 to 2 to 1 to 0 without a drift. A depth-0 report jumps from claim 3 straight to the hub for the same reason; it uses the same `_set_place` air bookkeeping as the hatch command (the air is set aside and the grace applies), so it gains nothing the hatch does not give. Not worth host-side flight simulation for a co-op farm.
- Review rounds 3 and 4: a refused belt report carries the host's depth as a machine-readable prefix (`BeltDepth.step_refusal` and `depth_in`; `refusal_text` strips it), only while the host has the player in the belt, so a guest with a stale `player_places` still lands in the right claim. The prefix is apart from the display text, so a changed or localised line cannot break it. While a hatch request is pending the hub's `(belt, 0)` report is queued (`ZonePresence.HATCH_WAIT_S` polls) and sent once the request is answered; on an accepted hatch the flag stays set until the hub leaves the tree, so the queued report cannot undo the hatch. A refused, lost or freed request clears the flag. The hold is bounded (`ZonePresence.hatch_hold_max_s`, 5 s) and checks the session; the hub drops its unsent report when it is left for the claim; the sender keeps the refusal prefix-free in `last_refusal`. The client lockout is `BELT_MISS_GAP_MS` plus `MISS_MARGIN_MS` (300 ms).
- A sleeper at the camp bed who clicks the hatch is woken first (the hub is not the farm or dome, so `change_belt_depth` counts as an act); nobody enters a claim asleep. `go_to_bed` from inside a claim says to go up to the hub. Saves hold the taken day as an int (binary saves), so a float day is refused exactly as `PhobosDepth.taken_problem` does.

## 2026-12-03: Merge note, long-haul rules, booking and the belt hub after the dose rules

Merging `main` (with #320, the dose and wear rules) into `feat/long-haul-rules`. Both sides took `CoopSession.PROTOCOL` 64, so the merge is **65** and every test pin moved with it. `GameState`'s saved-field list keeps both new fields (`audit_held_day` and `dose_state`). The zone presence tests now use `outer_moons` as the zone with no hub, since the belt has one.

## 2026-12-02: Frostline Base, the Outer Moons hub (feat/outer-moons-hub)

Slice 56 of the belt and outer moons design. All new geometry, colors, sizes, UI dimensions, and player-facing wording in this entry and the hub data are [PLACEHOLDER].

- Frostline Base shares the Belt's box-built dock, notice board, expedition camp, and paid recovery console. The shelter is a walk-in shielded bay with a dose readout. The ice deck and open roof keep the walker visible.
- The pad terminal draws a section per playable long haul, with its own price, return plan, and lab sitter warning. The scroll area keeps both bookings reachable. Outer Moons bookings, reconnects, and return mornings use the existing shuttle and scene routing. The fast-travel exclusion and moon-only free return and recall still apply.
- The scene-less booking hook (`force_haul_hub`) is removed: no row lacks a hub scene now, and the no-hub tests patch the zone data instead.
- The depth-0 reset (a shelter click sends `report_place(outer_moons, 0)`, and any accepted depth-0 report clears the dose) becomes a shelter-only command in slice 58, once depths exist and a report at depth 0 could otherwise be a free reset. Loading a save or a guest reconnecting while at the hub also re-clears the dose, so slice 58 must gate those the same way. Until then only a traveller booked for that very place can send the report: `report_place` refuses an away place unless the trip's moon is that place.
- The host resets dose with `DoseRules` at Outer Moons hub arrival, at camp sleep, and when the shelter requests a reset through the existing depth-zero place report. The shelter reads at the shielded hub rate. Depth exposure and instrument wear are future slices.
- `camps_open` and `reached_outer_moons` use the existing saved and synced camp and action-count fields. `dose_state` uses its existing validator, new-farm reset, and FarmSync updates. **Protocol 66 -> 67.** The places table now accepts `outer_moons` at depth 0. A build without this slice refuses a clock that carries that entry, so a guest on 66 would drop the host while the host is at Frostline. `main` already ships 66 (belt claims) without this slice, so the slice bumps. No new field, command or message shape; every test pin moved to 67.

## 2026-12-01: Merge note, long-haul rules and booking after the Polar Caps and the Larder

Merging `main` into `feat/long-haul-rules`. Both sides raised `CoopSession.PROTOCOL` from 61 (this branch to 62, `main` to 63), so the merge is **64** and every test pin moved with it. `ZoneExposure` keeps this branch's one-table form, and `main`'s Polar Caps exposure (`PolarDepth` cold, grace, spent-suit block, drive) is now a row in that table instead of an `if` branch; no behaviour changed.

## 2026-11-30: The belt hub (feat/belt-hub)

Slice 49 (`docs/design/belt_and_outer_moons.md` section 10 item 3; sections 3, 5, 8). The asteroid belt gets its hub scene, so the long haul can be booked for real. Every number and line of text below is a [PLACEHOLDER].

- **Scene:** `scenes/belt_hub.tscn` and `scripts/world/belt_hub.gd`, built from boxes on the `PhobosHub` base: a dock where you arrive, a board (the notice and the return day), a camp (sleep and get up) and the return console (`call_recovery_flight`, the paid early flight). No new art.
- **No more hook for the belt:** `zones.json` gives `asteroid_belt` its `hub_scene`, so `haul_problem` stops refusing it. `outer_moons` keeps an empty `hub_scene` and still ends on `no_hub_text`. `force_haul_hub` stays as a test hook for the outer moons only.
- **Booking UI:** the pad terminal has a long-haul section for the belt only: the plan line with the return day, the total, the sitter warning and a Book button that sends `book_long_haul` with the shown total.
- **Sitter warning:** `Shuttle.haul_sitter_warning` counts the days from the morning after leaving to the one before the return that no lab sitter covers (a farm left unattended), and names them. It shows on the terminal only; booking is never blocked by it.
- **Camp opens on booking:** no quest opens the belt camp, so `book_long_haul` calls `open_camp(place)` before `camps_changed`. The belt joins `Camp.MOON_SPOTS`, so the Deimos camp bed path is reused and a night uses a supply and counts as an expedition night.
- **Moon guards widened again:** `is_moon` became `is_away_place` at the rover zone and zones-unlocked validators, `use_airlock`, `fast_travel`, `leave_zone`, `_moon_place_of` and the fast-travel screen, so a playable belt is not treated as a rover zone. The 02:00 recall and `shuttle_home` stay moon-only: a haul camper has no free walk home, only the recovery flight.
- **First visit:** recorded by the existing `_fly_party` as `reached_asteroid_belt`; `camps_open` in the save gains the belt. `PROTOCOL` stays 62 (no new field or command).
- **Home on the return morning:** the hub reuses slice 48's trip end (`_end_due_trips` returns an expedition traveller to the pad); the hub goes to the farm when its row ends, and a reconnecting guest asks the host with `report_place`.
- **Judgement calls:** no gravity or hop for the belt walker (it falls back to farm walking); the board toast carries the return day while the painted board stays short; `PhobosHub` gains `_console_label` and `_console_hint` virtuals.
- **Tests:** `tests/test_belt_hub.gd` (booking with no hook and the outer moons still refusing, arrival, a night in camp, the return morning, the recovery console, a guest, the terminal lines, the hub scene); `test_long_haul_booking.gd`'s no-hub test now uses the outer moons.

## 2026-11-30: Long-haul booking, recovery flight and the audit hold (feat/long-haul-booking)

Slice 48 (`docs/design/belt_and_outer_moons.md` section 10 item 2; sections 3.3, 5.5, 7, 8). Host commands only, no UI. Every number and line of text below is a [PLACEHOLDER].

- **Commands:** `book_long_haul(place, party, shown_total)` and `call_recovery_flight()`, both farm commands (a long-haul traveller may not ride or use other commands; `call_recovery_flight` is allowed away from home). Booking follows `book_expedition`: the party rules, then `Shuttle.haul_problem`, then the shown price must match. It charges the fare plus the supplies short of a night each (added to the camp supplies) once, and writes an expedition row per passenger ending at `Shuttle.haul_end`. No quest, no camp to open.
- **No hub yet:** `haul_problem` still ends on `no_hub_text`, so the real command refuses today. Tests flip `GameState.force_haul_hub` to drive the success path; nothing else sets it.
- **Hauls are not moons, so the moon-only guards were widened** through a new `Shuttle.is_away_place` (moon or haul): `report_place`, the zone place helpers, `ZonePresence.in_zone`, `SaveGame` restore, and the FarmCommands moon check. Without this a haul traveller could go home free by reporting the farm or by the 02:00 recall.
- **Hauls do not count as an Expedition done** (`EXPEDITION_DONE`): that count belongs to Deimos's quest.
- **Recovery flight:** price is `Shuttle.recovery_cost` (twice the fare), a short wallet waived to what it holds, never below 0. It moves the row's end up to the next 06:00 landing; the player stays in camp until then and `_end_due_trips` brings them home. A second call is refused.
- **Dropped guest:** the host keeps their `shuttle_trips` row (`forget_place`, `clear_other_places` and the load keep a haul row that is not yet due). On reconnect (`let_in_guest`) they are back in the hub camp, never at home; a finished haul's row is cleared and they are simply home.
- **Audit hold:** a due audit waits only when every player here is away (a dropped guest does not count as away: they are not present). It is saved in `audit_held_day` (0 = none): save, load, validator, the reset on a new farm and co-op sync (`oirm_changed`). The hold is a signed day: positive = held that day (everyone away); the first morning roll after it with someone home ARMS it (stored as minus that day), and the audit runs on the next morning roll whoever is home, so a landing morning never runs it and a traveller leaving again cannot re-hold it. A held or armed audit absorbs any audit that fell due meanwhile, so each audit is held once. No new field, no PROTOCOL change. Review fixes: `call_recovery_flight` is allowed on foot and riding (CoopWalkers); `_settle_trips_on_load` no longer credits EXPEDITION_DONE for a long haul; `SaveGame.data_problem` refuses a hold dated after the save's day; the `report_place` depth guard uses `is_away_place`.
- **Lab sitter:** `max_days` 3 -> 4 [PLACEHOLDER], so a sitter can cover the longest haul.
- **PROTOCOL 61 -> 62:** the new field and commands change the wire; every test pin was updated.
- **Tests:** `tests/test_long_haul_booking.gd`.

## 2026-11-30: Long-haul rules, the belt and the outer moons (feat/long-haul-rules)

Slice 47, the rules only (`docs/design/belt_and_outer_moons.md`; every section 12 question is Ryan's option (a)). Every number and line of text below is a [PLACEHOLDER].

- **What is in:** `Shuttle` gains the long hauls: `BELT` (`asteroid_belt`) and `OUTER_MOONS` (`outer_moons`), their stay (3 and 4 nights), fare (150 and 300 CR a person), outbound window, return window, the level warning, the early-home flight and the plan and window lines. They are zone ids, not moons: `is_moon` stays the day trips' and Deimos's, so nothing that asks "is this a moon" changes.
- **Windows:** the outbound window is open `window_days` of every `period_days` whole days; the return window is the same one moved on by the stay. All in whole days (the data check enforces it), so a traveller who leaves on any open day is home on a return-window morning: a test sweeps every open hour for both places.
- **Booked at the pad, one instant fade:** `haul_problem` is the booking's one reason list (license, window out, the existing lab-30 expedition permit, the 02:00 to 06:00 shut hours, supplies and fare, and a landing). No transit state and no fast travel after the first visit are rules for the booking slice; nothing here stores them.
- **Level only warns:** `haul_warning` reuses the zones' warning line with the place's own extra words; it never refuses.
- **Recovery flight:** twice the fare each (`recovery_times`), lands at 06:00 the next morning (or the return morning if sooner). A short wallet is waived: it takes what there is and the wallet never goes below 0 (the 02:00 rescue's rule).
- **Nothing is bookable:** the zones have no hub scene, so `haul_problem` ends on `no_hub_text` and the terminal rows stay hidden. No scene, no command, no new save field and no PROTOCOL change (61).
- **Trip rows:** `trip_shape_problem` takes a haul row (`{moon, ends_at, expedition: true}`) when the zone exists (a hub scene is not needed); a haul row with no `expedition` flag, a day trip to a haul, or a bad `ends_at` is refused as before.
- **`ZoneExposure`:** its `if` chains over the three exposure zones are now one table with one entry per zone; behaviour and the public functions are unchanged, and a new place is one entry.
- **Tests:** `tests/test_long_haul.gd`.

## 2026-12-01: Merge note, dose and wear rules after the Polar Caps and the Larder

Merging `main` into `feat/dose-rules`. Both sides raised `CoopSession.PROTOCOL` from 61 (this branch to 62, `main` to 63), so the merge is **64** and every test pin moved with it. `dose_state` and `main`'s new saved fields are both kept in `GameState`'s lists. No behaviour changed.

## 2026-11-30: Dose and wear rules (feat/dose-rules)

Slice 57. Every number below (rates, limit, wear share, bag factor) is a [PLACEHOLDER].

- **Pure rules (`scripts/world/dose_rules.gd`, `DoseRules`):** no scene, no autoload. `dose_state` is player id -> `[dose, stamp]`, stamps in `GameClock.elapsed_days`. The reading is `dose + rate(depth) * (now - stamp)`; a fold sets the dose to the reading and the stamp to now. Rates per game day by depth: 1 = 1200 (about 2 game hours to a full reading), then 400, 240, 120, 60, and 0 at depth 6.
- **Judgement calls:**
  - The dose is capped at `LIMIT` (100). The cap keeps wear bounded and the fold associative (clamping at each step gives the same answer however the folds are split).
  - Depth 0 (the hub camp), an unknown depth and the shelter all have rate 0.
  - Pause is a fold: what was taken is folded, then `resume` moves the stamp to now and adds nothing, so offline time is never dosed.
  - A clock gone backwards adds nothing and keeps the stamp.
  - Wear is expressed as MPE shares (`wear_from(taken, bag_factor)`, 0.5 per limit), with a shielded-bag factor (0.25) as a parameter, not a state.
  - `dose_state` is saved unpruned (stale player ids are kept, like `cold_since`).
  - No `GameState` hooks and no zone yet: the hub, shelter and call sites land in slices 56 and 58. This slice is the rules, the saved field and the sync only.
- **Save and sync:** `dose_state` is a `SAVED_LATER` field (old saves load with an empty dict, `new_farm()` resets it), refused by `farm_dict_problem` through `DoseRules.dose_problem` (modelled on `IceDepth.cold_problem`). New signal `dose_changed`, shown by `FarmSync.SHOWN_BY`, so a late join and updates carry it.
- **Protocol:** `CoopSession.PROTOCOL` 61 -> 62 (new synced field), 64 after the merge with `main` (see the merge note above); every test pin updated.
- **Tests:** `tests/test_dose_rules.gd`.

## 2026-11-30: DriftWalker, the free-float walker (feat/drift-walker)

Slice 50 (`docs/design/belt_and_outer_moons.md` section 10 item 4). Ryan chose option (a) for belt movement: a free-float walker. Every number below is a [PLACEHOLDER].

- **Pure rules (`DriftMotion`):** push-off speed from 1.5 to 5 m/s by charge; a drift with no pull, no drag and no steering; a catch when the path (not just the tick's end, so a fast walker cannot tunnel) comes within 0.6 m of a handhold at 3.5 m/s or slower, so a hard push slips through; the tether gives full flat steering at 3 m/s within 14 m of its anchor; a miss costs 15 game min, 30 at depth 4 and below (the "long coast" row of section 4.4).
- **A miss:** drifting until nothing is ahead but the handhold just left (a handhold behind but within reach does not count as passed), or leaving 40 m from the room's middle, is a miss. A push with nothing ahead is refused outright (review fix), not counted as an instant miss, so the walker never bounces back onto the handhold it just left; a walker with no valid handhold cannot push, `hold_on` ignores a bad index, and `catch_index` picks the nearest handhold along the path. It puts the walker on the tether (as `PhobosWalker`'s tether, but forced by the miss and paid out from the handhold pushed off from) and reports the cost once. Steering back to any handhold catches it and ends the tether.
- **`DriftWalker`** is a plain `Node3D` stepped by `tick(heading, delta)`, so a bare room and tests drive it the same way. It emits `missed(cost_min)` and `caught(index)` and totals `time_lost_min`; the caller applies the cost to the clock later (no hub uses it yet). No input binding, no scene.
- **Saves and co-op:** none; no saved field, no command, `CoopSession.PROTOCOL` unchanged.
- **Tests:** `tests/test_drift_walker.gd`.

## 2026-11-30: Orphaned-rover review notes (fix/rover-orphan-notes)

Slice 45. Follow-ups to the slice 37 review. Wording is [PLACEHOLDER]; no rules, saves or protocol changed.

- **N1:** `bring_rover_home` writes the lent rover's transform before it clears `rover_lent`, so the setter's settle cannot hand the dropped rover a transform back. The orphan test loop now runs `drive_back`, `bring_home` and `continue_on_farm`.
- **N2:** the `continue_on_farm` leg saves mid-trip after the forget, loads into a fresh state (the mark is re-derived in `put_farm`, `_putting_farm` is back to false), then sets `rover_in_tunnels = false`, as `SaveGame.continue_farm` does.
- **N3:** the "later trip end" in the not-lent-save test is now a real lend and return with the owner unknown, so only a mark that survived the load could drop the rover. A new test pins `_putting_farm` itself: set, clearing `rover_lent` does not settle; unset, it does; a load leaves it false.
- **N4:** every new-farm, reset or load path ends in `put_farm` (`new_farm` goes through `farm_from_dict`; `SaveGame.continue_farm` and `start_new` use those), which clears `_orphaned_rover` before anything can clear `rover_lent`. No code change; a test shows a stale mark does not drop the new farm's rover for the same player id.
- **Wording:** refusals and the away prompt said "in the tunnels" for every zone. `GameState.rover_place_phrase()` says "in the tunnels" for the Lava Tubes and "in <zone name>" otherwise (Ice Caves: "in Polar Ice Caves"). Used by the away text on the farm and the wheel-service, ice-stud and ore-survey refusals.
- **Tests:** `tests/test_zone_own_rover.gd`.

## 2026-11-30: The Larder design proposal (docs/larder-design)

Slice 43. `docs/design/larder.md` proposes the level-60 Phobos story beat: fiction, route, beat steps, pay, co-op, saves, a three-slice build plan, and ten questions for Ryan. No code or data changed. Every number and name in it is a [PLACEHOLDER] or [ASSUMPTION].

Ryan answered all 10 the same day with the recommended options (`larder.md` §9.1): settlers first, then the export; a one-off credit and lab XP reward (about one level at 60, not size-scaled) plus a one-time export sale; a checkpointed multi-trip quest so a 02:00 recall costs only that trip; a new sealed wing past Phobos deck 1; one player on site is enough; a soft level-60 warning; the sealed crate keeps its own colony count; the Silk-Spinner check is a size and tolerance band (numbers in slice 44); Odalys makes the call, Lin and Kestrel are the export crew.

## 2026-11-29: Dana feeds the animals (feat/dana-feeds-spiders)

Slice 39. Every line of text below is a [PLACEHOLDER].

- **What "feeding" is:** the game has no feeding for the tank spiders (they molt and give spools by climate alone). The only feeding is the wild animal groups' (`feed_animals`: one feed from the shared `feed_bin`, once a day per group, which feeds trust). Dana feeds those.
- **Her round (`GameState._sitter_feed`):** in the morning of each booked day, after her trim and spool round, every group not fed today (`animal_fed_today`) is fed through `feed_animals(group, MANAGER_ID)`: the players' rule and cost, one feed each, no credits. A group already fed is left alone; the first empty bin ends the round without trying the rest (they stay unfed and trust drops as it does for a player who forgets), and a second phone line (`lab_sitter/unfed_text`) names them. Not at the closing round: it falls after the dawn that clears `fed_today`, so it would feed a day she is not booked. One phone line (`lab_sitter/fed_text`) names who was fed. Host only: `_open_lab_sitter` does nothing on a guest (guests never roll the day anyway). Feeds go through `feed_animals`, whose `animals_changed` FarmSync already carries (`feed_bin`, `animal_groups`), so guests see them as they see a player's feed. A load does not re-run the open, and `fed_today` is saved, so she cannot feed twice. Her booking and the report line are unchanged, so nothing new is saved.
- **Reward:** the held booking already exists: the farm's `lab_sitter` one-use reward (`one_use_held`, spent by `book_lab_sitter` for one free day, placed on a day of the player's choice from the dome console). `old_props` (Bram, lab 12) already pays it; no new reward type was added and no quest changed.
- **Saves and co-op:** no new saved field, no new command or synced field; the protocol is unchanged.
- **Tests:** `tests/test_sitter_spiders.gd`.

## 2026-11-28: OIRM master audit and intrinsic silk standard (feat/master-audit)

Slice 34. Every number, rule tweak, and line of text below is a [PLACEHOLDER].

- **Master audit (`ask_master_audit`, lab 52; Trusted and 3 clean audits in a row since PR #646, Accredited before):** host-run command in `FarmCommands.ACTIONS` (`player_id` supplied by the connection; extra arguments refused). Refused if already passed, below lab level 52 (`lab_gate_problem("master_audit")`), below Accredited credibility, while booked/running, or within 7 d (`MASTER_AUDIT_COOLDOWN_DAYS = 7` [PLACEHOLDER]) of a failed run. Books for the next morning (`today + 1`) at 06:00 and runs over 2 mornings (`MASTER_AUDIT_MORNINGS = 2` [PLACEHOLDER]) in `GameState._run_master_audit(day)` right after Vance's `_run_audit(day)` (Vance's daily audit is unchanged). Checks: every in-service instrument traceable and in date (and units in tolerance), no robot safety interlock override within the last 7 d (`MASTER_AUDIT_INTERLOCK_DAYS = 7` [PLACEHOLDER], tracked via `last_interlock_override_day` plus active/logged override flags), conservatory climate in band (`molt_pause_causes()`), and no overdue robot calibration. Pass (both mornings clean) sets `master_audit_passed = true`, pays 1 500 lab XP (`MASTER_AUDIT_LAB_XP` [PLACEHOLDER]) and 600 CR (`MASTER_AUDIT_CREDITS` [PLACEHOLDER]) once to the shared wallet, and places a certificate on `CertificateWall` (gold border rules from slice 35 unchanged: lab-printed only; OIRM-issued fallback entry never gets `gold_border`). Fail posts one line per finding and starts the 7 d cooldown.
- **Jig-3 self-quarantine beat [PLACEHOLDER rule]:** if a released robot's sensor is out of tolerance (and not overdue) on a master audit morning, `_robot_suspect_cals_since_good` lists every traceable calibration that robot performed since that sensor's last good check as suspect in a credited report line, and that finding does not fail the audit.
- **Co-op auditor flavor:** every morning report assigns `CLADEUS`, `GEMINID`, `CHATTERLY-PT`, and `SPACEFLUX-SI` across connected players in player order (round-robin doubling up when fewer than 4 players are present). Text only.
- **Bench button (`scripts/ui/cal_bench_ui.gd`):** added one Master Audit button beside `send_to_oirm` and `send_ice_core` on the calibration bench, showing the lab gate note (`needs lab level 52`) when shut and hiding once passed. Disabled state keeps `FOCUS_NONE` so gamepad focus traversal between CALIBRATE/SEND and CLOSE is unchanged when shut.
- **Quests and gates:** flipped `built: true` on `master_audit` (52) and `intrinsic_silk_contract` (56) in `data/skills.json`. Added farm lab quests `master_audit` (giver `oirm`, step check `master_audit_passed`, added to `QuestEngine.CHECKS`) and `intrinsic_silk` (giver `oirm`, gated on `intrinsic_silk_contract` and offered when `master_audit_passed`, `any_order: true`: whole `orbital_silk_spinner` spool seated via `relay_spool`, 3 whole `crystal_weaver` spools held via new `silk_stock` check [PLACEHOLDER], and 5 traceable on-time calibrations by a player's own hand after open [PLACEHOLDER]). `intrinsic_silk` pays 2 000 lab XP [PLACEHOLDER], 800 CR [PLACEHOLDER], and sets `intrinsic_standard = true` via `QuestEngine.INTRINSIC_STANDARD`. Dry house-voice offer/done lines added under `npcs/oirm/quests/` in `data/dialogue_dispatches.json` [PLACEHOLDER].
- **Intrinsic traceability chain:** when `intrinsic_standard` is true, `GameState.traceability_chain` ends every traceable chain at `"Intrinsic silk standard (your conservatory)"` instead of `"OIRM"` / `"OIRM time"`, which `CalBenchUI._show_chain` and audit phone lines render automatically.
- **Save, sync, and protocol:** added `master_audit_passed`, `master_audit`, `last_interlock_override_day`, and `intrinsic_standard` to `SAVED_LATER` (old saves load with defaults; `farm_dict_problem` and `master_audit_dict_problem` reject wrong types) and to `FarmSync.SHOWN_BY[&"oirm_changed"]`. Bumped `CoopSession.PROTOCOL` once from 53 to 54 and updated all 33 test files pinning 53.
- **Tests:** `tests/test_master_audit.gd`.

## 2026-11-28: Olympus Mons caves hub, depths and hazards (feat/olympus)

Slice 31, the second far site. Every number, size, colour choice, and line of text below is a [PLACEHOLDER].

   - **Hub and look.** `OlympusHub` (tunnels-scene frame, as `VallesHub`): one huge lava-tube hall (22 by 11 cells, 66 m wide), a see-through shaft of skylight with a warm lamp at its foot, four huge breakdown blocks (visual only), the way down and a notice board. Palette constants only (`OlympusLook`), primitives, no art files. The pad on the farm map is `OLYMPUS_PAD` (52, 0, 76) on the south edge, clear of every other pad; unverified in game. Entrance text: "A long climb up the shield volcano's flank to a collapsed skylight."
   - **Depths by seed.** `MAX_DEPTH` 2, two huge halls and the trunk each, mostly empty, 2 finds per hall. Finds `mineral` (a vein sample: 1 crystal_ore and 10 credits) and `ore` (2 crystal_ore and 4 credits) through the existing `take_find` (host-checked, guest-gated, player id from the connection, once per find per day). Each mineral find is cut from one of 6 vein kinds. Each depth has its own skylight cell.
   - **Heat.** The shared exposure clock (`cold_since`, grace, `_cold_kept`) is generalised as `ZoneExposure`, one lookup per zone for Ice cold, Valles thin air and Olympus heat; Valles and Ice behave as before. Heat: 10 % per game hour, warning at 70 %, spent at 100 % (no more finds, return to the farm), grace 0.75 h; grace never carries between Ice, Valles and Olympus. No new saved field for it. A co-op drop goes the same way as walking out: finds are kept unless heat had already reached 100 % [ASSUMPTION]; re-entry inside the grace keeps the heat and the once-per-trip overload.
   - **Scale and getting lost.** One marker per player per depth per day, left with the `place_stone` key below (host command `place_marker`, saved and synced as `olympus_markers`, pruned to today). Only once a player has a marker on the depth does the field phone show "BACK TO SKYLIGHT: <heading>, <metres>". Nothing else shows the way.
   - **Long drive.** The first trip costs 3 h on the host and reuses the late-drive refusal; fast travel and later trips are free.
   - **Gate.** Soft only, the `zones.json` warning below lab level 55. No hard gate.
   - **Quest.** "Three Veins" (lab, giver Bram, level 55): bring 3 distinct mineral vein kinds, 450 lab_xp. Counts farm-wide and only while open: `_note_valles_band` is generalised as `_note_distinct`, which Valles also uses.
   - **Co-op and save.** New command `move_rover_olympus` and `place_marker` and a synced field, so PROTOCOL goes 50 to 52 (51 left to feat/cosmetics). An old save loads (no `olympus_markers` key).
   - **Tests.** `tests/test_olympus.gd`. `tests/test_zone_presence.gd` no longer uses `olympus_caves` as its unbuilt zone. Protocol pins moved to 52.

## 2026-11-28: Valles Marineris hub, depths and hazards (feat/valles)

Slice 30, the first far site. Every number, size, colour choice, and line of text below is a [PLACEHOLDER].

   - **Hub and look.** `VallesHub` (tunnels-scene frame, as `IceCaves`): an open floor between two banded canyon walls, talus at the wall feet, the way down and a notice board. Palette constants only (`VallesLook`), primitives, no art files. The pad on the farm map is `VALLES_PAD` (76, 0, 16), unverified in game.
   - **Depths by seed.** `MAX_DEPTH` 2. Finds `sediment_samples` (14 credits) and `minerals` (1 crystal_ore and 8 credits) through the existing `take_find`.
   - **Hazards.** Wind: a gust 35 % of the time slows the open floor by 30 % (factor 0.7); the talus is sheltered. Thin air: the cold stamp (`cold_since`) is reused, so no new saved field; 8 %/h times 1.5, warning at 75 %, 1 h grace, then no finds. Long drives: the first drive costs 2 h on the host; fast travel and later drives are free.
   - **Gate.** Soft only, a warning below level 50. No `valles_deep` lab-level row: the existing deep gates need real code, so it is skipped.
   - **Quest.** "Layer by Layer" (lab, giver Vance, level 50): reach 3 distinct wall bands, 400 lab_xp. One-shot, since the engine has no repeat support.
   - **Daily core bounty** (Ryan, 2026-11-28: "Keep one-shot, add a daily core bounty later"). A fifth daily ask, "A Core for Vance" (`daily_vance_core`), offered once Layer by Layer is done and the player has reached the Valles: one layered core (any band) a day, counted by `take_valles_core`, for 50 CR and a 25 XP certificate [PLACEHOLDER].
   - **Co-op and save.** New command `move_rover_valles`, so PROTOCOL goes 48 to 50 (49 skipped). Save and sync reuse existing fields; an old save loads.
   - **Tests.** `tests/test_zone_presence.gd` used `valles_marineris` as its unbuilt zone; it now uses `olympus_caves`. 29 test files had their protocol pins moved to 50.

## 2026-11-28: Phobos deep, depth 1 under the service tunnel (feat/phobos-deep)

Slice 23. Every number, size, colour choice, and line of text below is a [PLACEHOLDER].

- **Hatch and Station deck 1 (`PhobosServiceTunnel`, `PhobosDepth`, `PhobosDeep`, `scenes/phobos_deep.tscn`):** added a clickable deep hatch (`DEEP_HATCH_AT = Vector3(12.4, 0.0, -1.8)`) at the east end of `PhobosServiceTunnel` leading down to Station deck 1 (`scenes/phobos_deep.tscn`). Returning up the hatch sets `PhobosServiceTunnel.arrive_at_deep_hatch = true` and places the walker beside the hatch. Station deck 1 is a 15 × 13 grid at 3.0 m per cell (fitting inside `PhobosWalker.EDGE_M = 34.0 m`) built from boxes using existing `MoonLook` / `TunnelLook` palette constants (no art files, at most 2 `OmniLight3D`s), walked on foot with `PhobosWalker` and low gravity.
- **Deterministic daily layout (`PhobosDepth.layout`):** generated from `ZoneDepth.stream(world_seed, "phobos", 1, day)` and `ZoneDepth.draw` (integer hash only, no Godot RNG), reseeded at 06:00 (and live-rebuilt if 06:00 passes while on the deck). Fixed south-centre hatch room (`HATCH_ROOM`) holding the hatch up, start cell, and dust wipe stop, joined by a central trunk and hash-shifted passages to three 4 × 4 station rooms picked and optionally flipped from 4 hand-made pieces (`PIECES`). Every floor cell, the hatch, the wipe stop, and every find are always reachable.
- **Finds (`take_phobos_find`, `phobos_finds_taken`):** 3 to 5 finds a day (`MIN_FINDS = 3`, `MAX_FINDS = 5`) across the station rooms: `station_data` (24 CR) and `robot_parts` (32 CR; no robot-part inventory item exists yet, so it pays credits as `MineDepth` does). Added dedicated host-run `take_phobos_find` (and `enter_phobos_deep`, `leave_phobos_deep`, `wipe_phobos_dust`) in `FarmCommands.ACTIONS` and `ON_A_MOON`, keeping rover-bound `take_find` and `ZoneDepth.max_depth_of("phobos") == 0` untouched. One take per find per day, gone for everyone, saved in `SAVED_LATER` (`phobos_finds_taken`, `{day, ids}`, pruned to today on save/load/take), synced via `phobos_finds_changed` in `FarmSync.SHOWN_BY`.
- **Deck presence & dust hazard (`enter_phobos_deep`, `leave_phobos_deep`, `wipe_phobos_dust`, `_on_phobos_deck`, `_phobos_wiped`):** host-side `NOT_SAVED` per-player `_on_phobos_deck` flag is set by `enter_phobos_deep` and cleared in `leave_phobos_deep` (fired non-blocking from the way-up hatch), `forget_place`, `_on_day_started`, `farm_from_dict`, and `_return_traveller`; both `take_phobos_find` and `wipe_phobos_dust` require it so neither can be invoked from the hub. Each trip down clogs optics and cuts find credit pay by 25 % (`DUST_CUT_PCT = 25`, integer math, floor 1 CR) until the player uses the wipe stop in the hatch room (`wipe_phobos_dust`, host-run, per-player runtime `_phobos_wiped` in `NOT_SAVED`, also cleared in `forget_place`, `_on_day_started`, `farm_from_dict`, `_return_traveller`, and `leave_phobos_deep`). Entering logs `"Dusty: lens and encoder clogged (25 % less find pay). Use the wipe stop by the hatch."` on the HUD; wiping logs `"Dusty optics wiped. Full find pay restored."`. Leaving up the hatch is never blocked by dust or waiting on a host reply.
- **Protocol:** `CoopSession.PROTOCOL` bumped 45 to 46 once for the new commands (`enter_phobos_deep`, `leave_phobos_deep`, `take_phobos_find`, `wipe_phobos_dust`) and synced field (`phobos_finds_taken`); all protocol-45 test pins and `test_moon_hubs_look2.gd`'s service-tunnel `Area3D` count (4 to 5 for the new hatch) updated.
- **Tests:** `tests/test_phobos_deep.gd`.

## 2026-11-28: Aquifer and Ice Caves camps (feat/camps-aquifer-ice)

Slice 21. Every number and line of text below is a [PLACEHOLDER].

- **Camp cells [PLACEHOLDER]:** `Camp.CELLS` gains `flooded_aquifer` at (9, 12), the south west corner of the hub's room, two cells from the pool and off the hatch, lift, crate and sign, and `ice_caves` at (16, 12), the Lava camp's cell (the Ice hub is the Lava hub's map). Both are dry open floor in the hub (depth 0), which the 06:00 reseed never touches. Both scenes add `CampProps` in the hub, and the rover prompt and E use are the Lava scene's (`_tell_camp`, `_use_camp`).
- **Ice Caves cold rule [PLACEHOLDER: the heater, not one more supply]:** a night at the Ice Caves camp needs the heater cartridge the cold rule already uses: the player's pack must be under `IceDepth.COLD_THRESHOLD` (50 %), which a heater bought at the hub crate gives for the next 5 game hours. A colder pack is refused with "buy a heater cartridge at the hub crate first", before any supply is spent or night counted; a refused player is not in bed, so the 02:00 recall still carries them out. A camper wakes warm (`_warm_cold_campers` restarts the cold at 06:00). No extra supply, so the 30 CR supply price stays the one price.
- **Per-zone night counts:** the Lava Tubes keep `camp_night` (Two Sunsets reads it); every other camp counts `camp_night_<zone>` (`Camp.night_key`), so a night in one zone never counts for another's quest.
- **Quests [PLACEHOLDER: rewards 150 lab XP and a 30 XP certificate]:** Vance's The Sump Sample (`the_sump_sample`, lab, farm scope, zone and camp `flooded_aquifer`, lab level 8, offered after `reached_flooded_aquifer >= 1`; steps in any order: a night at the Aquifer camp and one Aquifer find; 150 lab XP and a phone message). Orin's A Night on the Ice (`a_night_on_the_ice`, personal, player scope, zone and camp `ice_caves`, lab level 12, offered after `reached_ice_caves >= 1`; one night at the Ice camp; a 30 XP certificate). Both are on their zone's notice board (the Aquifer sign now lists its zone's quests too). Their dispatch lines are [PLACEHOLDER] text.
- **Counters:** the Aquifer had none, so entering it now records `reached_flooded_aquifer` (with the Ice Caves, by `_move_rover` and `fast_travel`), and taking an Aquifer find counts `take_aquifer_find`.
- **Paid nights and old saves:** a camper who paid tonight (supply spent, night counted) and got up may lie down again without the heater check. An old save that already visited the Aquifer has no `reached_flooded_aquifer` count, so The Sump Sample is offered after its next trip there. A guest who never drives or fast-travels gets no `reached_*` count, as with the Ice Caves.
- **Protocol:** unchanged at 45. No command or synced field is new: `camps_open`, `camp_supplies`, `cold_since` and `action_counts` are already saved and synced, and a night uses `go_to_bed`, `buy_camp_supplies` and `buy_heater`.
- **Tests:** `tests/test_camps_aquifer_ice.gd`; `tests/test_campouts.gd` now uses `colony_mine` as the zone with no camp.

## 2026-11-28: Ice core samples and Vance's "A Core to Certify" (feat/ice-cores)

Every new number and line of text below is a [PLACEHOLDER].

- **Held stock (`GameState.ice_cores_held`):** taking an Ice Caves `"core"` find in `take_find` now stores it in the farm's cold box (`ice_cores_held`, `int`, saved in `SAVED_LATER` so old saves load as `0`, synced to guests under `oirm_changed`) instead of paying credits on the spot, and replies `"Took an ice core. It goes in the cold box for OIRM."` [PLACEHOLDER]. Cap `ICE_CORES_CAP = 5` [PLACEHOLDER]: at the cap, taking a core pays its old `IceDepth` credits (`10 CR`) and replies that the cold box is full. Minerals and probes pay unchanged.
- **Sending to OIRM (`send_ice_core`):** host-run command in `FarmCommands.ACTIONS` (`player_id` filled from the connection, never the payload). Refuses with none held, without an OIRM account (`has_oirm_account()` or `lab_gate_open("oirm_account")`, matching `send_to_oirm`'s rule and refusal line), or without credits (`ICE_CORE_OIRM_FEE = 50 CR` [PLACEHOLDER] on the drop pod, plus `oirm_courier_surcharge()` when no pod is on the pad), changing nothing on refusal. Uses the pod's/courier's return day (`next_audit_day` or `today + oirm_courier_days()`). Records a trip in `oirm_trips` with `standard_id: ""`, `sample_kind: "ice_core"`, and `returned: false`. Every `oirm_trips` reader (`_excused_units`, `_trip_is_open`, `oirm_calibrate`, `has_oirm_account`, `_excused_until_audit`, and `paperwork_from_orbit`'s `where: { "not_standard_id": "" }`) ignores sample trips so they are never mistaken for standards.
- **OIRM bench button (`scripts/ui/cal_bench_ui.gd`):** added one button `"Send an ice core (N held)"` beside the existing OIRM send button on the calibration bench (visible whenever cores are held), calling `FarmCommands.request(&"send_ice_core", [])`.
- **Certified return (`_receive_ice_core_returns`):** runs in `_receive_oirm_returns(day)` on the same morning pass as standards. Marks `trip["returned"] = true` before paying `ICE_CORE_RETURN_CREDITS = 140 CR` [PLACEHOLDER] and `ICE_CORE_RETURN_LAB_XP = 80` [PLACEHOLDER], posts an OIRM certification phone line, and increments the host-recorded farm counter `ice_core_certified` by 1. Marking `returned = true` keeps returns idempotent across reloads.
- **Vance's quest (`a_core_to_certify`):** `kind: "lab"`, `giver: "vance"`, `scope: "farm"`, `zone: "ice_caves"` in `data/quests.json`, offered once the farm has visited the Ice Caves (`reached_ice_caves >= 1`, recorded on entering the Ice Caves via `_move_rover` or `fast_travel`). Two ordered steps: take an ice core (`take_ice_core`) then get one certified (`ice_core_certified`). Rewards `lab_xp: 300` [PLACEHOLDER], `xp_certificate: 50` [PLACEHOLDER], and Vance's phone lines (`data/dialogue_dispatches.json`). The Ice Caves hub notice board (`scripts/world/ice_caves.gd`) now reads `NoticeBoard.lines(...)` for `zone == "ice_caves"` instead of `"Vance: [later]"`.
- **Protocol:** `CoopSession.PROTOCOL` bumped 44 to 45 once for `send_ice_core` and `ice_cores_held`; all protocol-44 test pins updated.
- **Tests:** `tests/test_ice_cores.gd`.

## 2026-11-28: Ice Caves slick ice, studs and white-out (feat/ice-slick)

Slice 14. Every number and word below is a [PLACEHOLDER].

- **Slick ice [PLACEHOLDER]:** about 1 floor cell in 7 (`IceSlick.SLICK_ONE_IN`) on Ice Caves depth 1 is slick, picked from the layout's own hash (`ZoneDepth.stream`, tags 400 and up). Never on the start, the way up, the hub hatch, a find, or any cell touching one of those. A slick cell is still floor, so the layout stays reachable (tested over 20 days). The hub has no patches (open choice: skipped).
- **Skid [PLACEHOLDER]:** rolling onto a slick cell slides the rover one more cell the way it was going (four sides only, a diagonal does not skid) if that cell is open floor. Never into rock, off the map, onto a find, the start, the way up or the hatch. The target is a pure function of the grid (`IceSlick.skid_target`). The host decides every skid itself (`GameState.ice_rolled`): for a guest driver from the poses it accepts in `CoopRovers._on_driven`, for its own driving from `ice_caves._watch_ice`. A guest sends nothing extra and there is no `ice_skid` command (removed, not kept as a hint). On a skid the host adds 6 m of wear through `add_rover_usage` (the same place the Lava vents and the cold multiply it, so a skid in the drift wears 1.5 times as much), parks the rover at the target and bumps `rover_epoch`, so every PC snaps to it the way a fast travel does; the poses already in flight carry the old epoch and are ignored, so the slide is not also billed as drive distance. Only the current driver, or nobody leased, can cause one (a passenger cannot). It is charged once per cell: `_skid_last` (epoch, day, cell, not saved) stops a repeat until the rover has left that cell. Wear only, no game minutes (open choice). The slide is a teleport with a log line, no animation (open choice).
- **Studs [PLACEHOLDER]:** Bram sells ice studs for 60 credits from the shared wallet, once (`buy_ice_studs`, host-run, refused without credits, when fitted, while the rover is lent to a zone, or when the buyer is not on the farm, as `service_wheels` is). With studs there is no skid and no wear (open choice: no skid at all, not a reduced one). `has_ice_studs` is saved (`SAVED_LATER`, old saves have none) and shown to guests (`FarmSync`, `upgrades_changed`). The studs button has no number key, and the tier-1 note line is not shown while Bram has offers (open choices).
- **White-out [PLACEHOLDER]:** about 1 day in 3 has a spell, starting 08:00 to 16:00, lasting 60 to 120 game minutes (so over by 18:00, far from the 00:00 warning and the 02:00 recall). A pure function of the world seed and the shared clock (`IceSlick.spell_of`, `whiteout_active`), so every PC agrees with nothing synced. Effect: fog on the scene's Environment (density 0.06, pale ice colour), and finds more than 9 m from the rover are not drawn. The hatch, the entry, the way up and every other prop are never hidden. A HUD log line at the start and the end. Recalls and rescues do not read it.
- **Skid parking:** the rover is parked square to the slide (axis-aligned, not at the driver's yaw) and only where `TunnelRock.holds_body_in` says the body fits; otherwise it stays on the slick cell (the wear is still charged, no move). The host sends the farm at once after a skid so guests do not wait for the next tick. `_skid_last` is cleared on load.
- **Open choices:** the standards note is hidden behind the studs row in Bram's panel; a blocked skid (no room to slide) still charges the bump wear. Both left as they are for Ryan to decide.
- **Protocol:** `CoopSession.PROTOCOL` moved once for the studs command and the new synced field: 42 to 43 on this branch, then 43 to 44 after merging the Deimos cache (PR 270), which took 43 first. Test pins updated.
- **Unchanged:** Lava Tubes, Aquifer and Mine (no slick cells, `ice_rolled` ignores them), the cold and heater.
- **Tests:** `tests/test_ice_slick.gd`.

## 2026-11-27: Colony Mine depths 2 to 6 (feat/mine-deep)

Slice 13. Every number and word below is a [PLACEHOLDER].

- **Depths [PLACEHOLDER]:** `MineDepth.MAX_DEPTH` is 6, from the same `ZoneDepth.stream` and `ZoneDepth.draw` hash. Each depth is a fresh daily layout with a hatch down (cell 11,13) and a WAY UP pad. Depth 1 is byte for byte the old layout: the draw tags 300, 301 and 302 are unchanged and every new rule starts at depth 2 or later. A test pins depth 1's layout hash for several seeds and days.
- **Open depths:** 2 and 3 need nothing beyond what depth 1 needs. Depth 3 has the lift to the hub (`LIFT_EVERY`), broken until `repair_lift`.
- **Gate [PLACEHOLDER]:** depths 4 to 6 need lab level 24 (the `mine_deep` row of `lab_gates`, now `built: true`, and `deep_gate: mine_deep` on the Mine row of `data/zones.json`) AND the depth 3 lift repaired. This follows the every-third-depth lift rule (lifts at 3 and 6), not the design's "depth 5 behind a depth-4 lift". `GameState.mine_deep_problem()` says what is missing and charges nothing. It is checked in `change_depth` both ways among deep depths, `use_lift`, `repair_lift` at 6, `take_find` and `shore_room` at depth 4 and below, and a loaded save at a deep depth with the gate shut moves the rover to depth 3's start.
- **Lifts and costs [PLACEHOLDER]:** depth 3: 100 CR and 2 ore; depth 6: 200 CR and 4 ore (`ZoneDepth.lift_cost`, shared with the other zones). The lift at 6 needs the one at 3 first. No find sits on the lift cell at depths 3 and 6, and the nearest find beats the lift prompt.
- **Rockfalls [PLACEHOLDER]:** depths 1 to 3 keep one or two rockfall rooms (depth 1's rule); depths 4 and 5 always have two; depth 6 has all three. `shore_room` clears one, as before.
- **Finds pay more deeper [PLACEHOLDER]:** `take_find` adds 3 CR (ore), 6 CR (lost gear) or 4 CR (robot parts) for every level below 1, and ore finds add 1 crystal ore every second level. The colonist's case stays a gauge-block find.
- **Per-depth state:** `rooms_shored` and the case are keyed by depth. Storage ids are plain at depth 1 and `d<n>_<id>` below (`MineDepth.storage_id`), so old saves load and shoring depth 2 does not shore depth 5. The save shape check accepts only ids that belong to a real depth (1 to 6), so `d7_x` and `d1_x` are refused.
- **Look [PLACEHOLDER]:** existing MineLook primitives only; the Mine decor (timber, rails, lamps, signs' stencils) is 8 % darker each depth than the last, down to a floor of 50 %, by dimming its material colors; the rock walls and floor and the sign labels are not dimmed. Zero new lights, no new art.
- **Old Props:** its steps are unchanged, so a quest in progress does not break. A lift-repair step can be added later (done: slice 216).
- **Co-op:** everything is host-run. Guests see layouts, lifts and the gate state; a late join gets deep state. No new command or synced field, so `CoopSession.PROTOCOL` stays 42.

## 2026-11-27: Aquifer depths 2 to 6 (feat/aquifer-deep)

Slice 12. Every number and word below is a [PLACEHOLDER].

- **Depths [PLACEHOLDER]:** five more floors (2 to 6), made by the same `ZoneDepth.stream` and `ZoneDepth.draw` hash as the Lava Tubes (farm seed, zone, depth, day). `AquiferDepth.MAX_DEPTH` is 6, as `ZoneDepth.max_depth_of` and `ZonePresence` report per zone (the Mine and Ice Caves stay at 1, the moons 0). Every depth but the last has a hatch (cell 11,13) and a WAY UP pad; depth 1 is byte for byte as it was. `change_depth` also got a fix: going up to the hub (depth 0) now lands the rover beside the hub hatch (8,16), not on the Lava hatch cell.
- **Open depths:** 2 and 3 need nothing beyond what depth 1 needs. Depth 3 has the lift back to the hub (`LIFT_EVERY`), broken until `repair_lift`, the Lava pattern.
- **Gate [PLACEHOLDER]:** depths 4 to 6 need lab level 14 (the existing `aquifer_deep` row of `lab_gates`, now `built: true`, and `deep_gate: aquifer_deep` on the Aquifer row of `data/zones.json`), AND the pump (`pump_owned`), AND the depth 3 lift repaired. `GameState.aquifer_deep_problem()` says what is missing and charges nothing; `deep_problem(zone)` picks it or the Lava one. It is checked in `change_depth` for any deep target in either direction among 4 to 6, in `use_lift` to a deep depth, in `repair_lift` at 6, and in `take_find` below 3. A loaded save with the rover at 4 to 6 and the gate shut puts it at depth 3's start (`_hold_deep_rover`, now zone-generic). `max_depth_of` is per zone.
- **Lifts and costs [PLACEHOLDER]:** depth 3: 100 CR and 2 ore; depth 6: 200 CR and 4 ore (`ZoneDepth.lift_cost`, shared with the Lava Tubes). The lift at 6 needs the one at 3 first. `repair_lift` and `use_lift` are zone-aware; `lifts_repaired` already held `{zone: [depths]}`, so no migration.
- **Hazards are keyed by depth:** `pools_drained` and `valves_shut` keep their `{zone: {day, ids}}` shape, but a pool or seal id is stored with `AquiferDepth.storage_id(depth, id)`: the plain id at depth 1 (old saves read as before) and `d<depth>_<id>` below. So draining a pool on depth 2 leaves depth 5 wet, and the old save shape and `CoopSession.PROTOCOL` need no change. The save check (`pools_drained` and `valves_shut` in `AquiferDepth`) accepts the ids of depths 1 to 6. Valves may be shut at any depth below the hub. **Seals stay one open seal a day at every depth [PLACEHOLDER].**
- **Wet pack [PLACEHOLDER, unsure]:** `packs_wet` stays once per player per day across all depths. A second wet find on another depth the same day does not spoil a second ration. Ryan may want it per depth.
- **Water is deeper and more common going down [PLACEHOLDER]:** `AquiferDepth.pool_choices(depth)` adds one more pair of deep depths to the hash's choice for each level below 1 (a passage pool is deep 50 % of the time at depth 1, 67 % at 2, 75 % at 3, up to 86 % at 6), and a deep pool is 0.1 m deeper per level (`DEEP_EXTRA_M_PER_LEVEL`). The first pool in a passage keeps its deep draw. Depth 1 is unchanged. A test over 24 seeds, 25 days and every depth shows every find still reachable once the pools are pumped and the seals shut.
- **Finds pay more the deeper [PLACEHOLDER]:** `AquiferDepth.reward(kind, depth)`: per level below 1, credits +4 on water, +3 on brine, +6 on drowned gear and +10 on a case (`CREDITS_PER_LEVEL`), and a brine sample gives +1 ore every second level. Depths 4 to 6 add a sealed gauge-block case (`KINDS_DEEP`, 2 ore and 40 CR at depth 1 terms) to the kinds. `take_find` pays `reward(kind, rover_depth)`. No new item.
- **Look [PLACEHOLDER]:** only `AquiferLook` and `TunnelLook` primitives, no new art and no new `OmniLight3D`. `FloodedAquifer.lamp_scale(depth)` dims the lamp 8 % a level (`LAMP_DIM_PER_LEVEL = 0.08`) to a floor of 50 % (`LAMP_FLOOR`), and a depth adds one mineral streak every second level below 1 (`(depth - 1) >> 1`), so each floor is slightly darker and wetter.
- **Unchanged:** the 00:00 warning and 02:00 recall, `deepest_depth` (up to 6), the 06:00 reseed of every depth, FastTravel.
- **Protocol:** stays 42. No new command and no new synced field.
- **Tests:** `tests/test_aquifer_deep.gd` (24 cases) and `tests/test_aquifer_deep_coop.gd` (5 cases: a guest's gate and depth checks, the lifts at 3 and 6, the pump kept by depth, a real-session request, a late guest). Old tests that assumed depth 1 was the Aquifer's last, or that its depth 4 was out of range, now use 7 (`test_zone_presence.gd`, `test_flooded_aquifer.gd`, `test_lava_deep.gd`, `test_zone_warning.gd`).

## 2026-11-27: Deep Lava Tubes, depths 4 to 6 (feat/lava-deep)

Slice 11. Every number and word below is a [PLACEHOLDER].

- **Depths [PLACEHOLDER]:** three more floors (4, 5, 6), new `ZoneDepth.PLANS` rows from the same integer hash of (farm seed, zone, depth, day). Depths 1 to 3 are byte for byte as they were; depth 3 gains a hatch (cell 11,13), which no room or landing uses. Depth 6 is last (no hatch). `ZoneDepth.MAX_DEPTH` and the Lava Tubes' `ZonePresence` limit are 6; every other zone has its own most (`ZoneDepth.max_depth_of`: the Aquifer, Mine and Ice Caves 1 each) and the moons have 0, so a moon never reports a depth.
- **Gate [PLACEHOLDER]:** lab level 10 (the existing `lava_tubes_deep` row in `lab_gates`, now `built: true`, so no new `lava_deep` row) AND the depth 3 lift repaired. `GameState.lava_deep_problem()` gives "You can't go below depth 3 yet." plus what is missing (the lab line from `lab_gate_problem`, and "The lift at depth 3 is not repaired."). It is checked first in `change_depth` for any deep target (4 or more) in either direction, so also 4 to 5 and 5 to 4 (going up to 3 stays open), in `use_lift` for any deep target, in `repair_lift` at depth 6, and in `take_find` below depth 3, so nothing moves or pays on a refusal [PLACEHOLDER]. `data/zones.json` gives the Lava Tubes row `deep_gate: lava_tubes_deep`, so the tunnel-mouth warning names the deeper levels' lab level (10) and not just the soft level. The hatch prompt on depth 3 shows the same text. A farm from before the gates that kept the row open is open (the existing `lab_gates_kept` rule). **A saved rover found deep with the gate shut [PLACEHOLDER]:** `farm_from_dict` puts it back at the start of depth 3 (`GameState._hold_deep_rover`) rather than refusing the save, so an old low-level save, or one whose lift was lost, still loads. The lab's XP changing (`lab_xp_changed`) redraws the tunnel mouth's line, and the hub's lift prompt shows the gate's text when its ride would be to a deep depth.
- **Lift at depth 6 [PLACEHOLDER]:** `LIFT_EVERY` puts the lift at 6. Repair is the same host-run `repair_lift`, 200 CR and 4 ore (`ZoneDepth.lift_cost(depth)`; depth 3 stays 100 CR and 2 ore). A saved `lifts_repaired` with a lift at 6 must also have 3 [PLACEHOLDER] (`ZoneDepth.lifts_problem`); in play 6 can only be repaired once 3 is. Once 6 is repaired, the hub's lift goes to 6 (it skips depth 3, as the rule is "the deepest repaired"); the gate is checked on that ride too. No migration: `lifts_repaired` already holds depths.
- **Finds [PLACEHOLDER]:** `ZoneDepth.reward(kind, depth)`: per level below 3 (depth 4 is level 1), ore finds give +1 crystal ore, minerals +8 credits, samples +4 credits and +1 crystal ore every second level. No new item. The host's `take_find` passes the rover's depth.
- **Loose basalt [PLACEHOLDER]:** one rockfall a day on each of depths 4 to 6, from the hash (tag 60), across one side passage (a short cross-section line of cells). I chose BLOCKED over a wear cost: it is part of the layout grid, a pure function, so guests see the same floor and no command or synced field is needed. The first candidate that cuts no floor off wins. If none exists, a **relaxed fallback [PLACEHOLDER]** accepts a line that cuts off only bare passage (no room, carve, hatch, lift, way up or start cell is lost), so every deep floor has a rockfall and the way up, the hatch, the lift and every find stay reachable. The pile is put on the start side (`fall.beside`, a reached floor cell next to the line, off the rooms and pads), and the finds are kept off that cell [PLACEHOLDER]. Drawn as a rubble pile and a "LOOSE BASALT" label. Vents stay on depth 1.
- **Unchanged:** the 00:00 warning and 02:00 recall (depth independent), `deepest_depth` (up to 6, on the phone line), the 06:00 reseed of every depth, FastTravel.
- **Protocol:** stays 42. No new command and no new synced field, so there are no pins to move. Old saves load as they were.
- **Tests:** `tests/test_lava_deep.gd` (18 cases, with per-zone limits, the gate in every direction, the loaded rover, the lift at 6, the pile's side, depth 5 sampling) and `tests/test_lava_deep_coop.gd` (4 cases: a guest's commands, the lift at 6, a real-session request, a late guest); old tests that assumed depth 3 was last or 4 was out of range now use 7.

## Moon hubs look, second pass (2026-11-27, feat/moon-hubs-look2)

Extended `MoonLook` (`scripts/world/moon_look.gd`) and wired a second look-only dressing pass into `PhobosHub` (`scripts/world/phobos_hub.gd`), `DeimosHub` (`scripts/world/deimos_hub.gd`), and the ladder mouth of `PhobosServiceTunnel` (`scripts/world/phobos_service_tunnel.gd`). Moods stay distinct (Phobos dark and cratered; Deimos smoother and dustier). Looks only — zero new `OmniLight3D`s (keeping PhobosHub at 2, DeimosHub at 3 with CampProps' lantern, and PhobosServiceTunnel at 2), zero new colliders or `Area3D`s, and zero edits to `tunnel_look.gd`, `camp.gd`, `camp_props.gd`, shuttle files, `GameState`, `_spots()`, `ARRIVE_AT`, `REACH_M`, walker paths, HUD, or `PROTOCOL`. Every colour, count, size, and seed below is a [PLACEHOLDER]:

- **Sky starfield (`MoonLook.add_starfield`):** local seeded `RandomNumberGenerator` (`STAR_SEED_PHOBOS = 4101`, `STAR_SEED_DEIMOS = 4202`), fixed counts (`STAR_COUNT_PHOBOS = 84`, `STAR_COUNT_DEIMOS = 96`), small unshaded boxes (`STAR_SIZE_MIN_M = 0.24 m` to `STAR_SIZE_MAX_M = 0.52 m`) on the upper hemisphere (`STAR_RADIUS_MIN_M = 98.0 m` to `STAR_RADIUS_MAX_M = 128.0 m`) using `STAR_WHITE = ScopeTheme.INK`, `STAR_WARM = ScopeTheme.ENAMEL_TOP`, and `STAR_COOL = ScopeTheme.INK_MUTED`.
- **Mars horizon glow (`MoonLook.add_mars_horizon_glow`):** three nested translucent unshaded rim shells centered on Mars (`MARS_HALO_SCALES = [1.08, 1.18, 1.30]`, `MARS_HALO_ALPHA_WEIGHTS = [0.85, 0.45, 0.20]`) drawn with `CULL_FRONT`, depth test on (`no_depth_test = false`), and `DEPTH_DRAW_DISABLED` via cached `MoonLook.unshaded_alpha_mat()` (keyed by colour, alpha, and `cull_mode`) using `MARS_GLOW_PHOBOS = Color(0.42, 0.17, 0.11)` (`MARS_GLOW_ALPHA_PHOBOS = 0.22`) and `MARS_GLOW_DEIMOS = Color(0.32, 0.16, 0.12)` (`MARS_GLOW_ALPHA_DEIMOS = 0.16`), so opaque Mars hides the middle and only a soft stepped rim shows. The flat horizon haze box was removed because a translucent rectangle reads as a floating pane from the isometric camera.
- **Pad edge lights (`MoonLook.add_pad_edge_lights`):** alternating amber (`PAD_EDGE_AMBER = ScopeTheme.AMBER`) and teal (`PAD_EDGE_TEAL = ScopeTheme.TEAL`) small emissive bars (`0.30 × 0.05 × 0.12 m`, `PAD_EDGE_LIGHT_ENERGY = 0.85`) in `DARK_METAL` housings at radius `7.95 m` along each pad edge midpoint (8 on Phobos, 6 on Deimos); no new `OmniLight3D`s.
- **Station/hab cables & crates (`MoonLook.add_utility_props`):** low flat cable trunks (`CABLE_SHEATH = ScopeTheme.SHADOW`, `CABLE_STRIPE = ScopeTheme.AMBER`) and stacked/single cargo crates (`CRATE_PHOBOS = Color(0.30, 0.33, 0.38)`, `CRATE_PHOBOS_TRIM = ScopeTheme.TERRA_DARK`; `CRATE_DEIMOS = ScopeTheme.ENAMEL_INSET`, `CRATE_DEIMOS_TRIM = ScopeTheme.TERRA`) tucked on the station/hab flanks clear of every spot.
- **Regolith drifts & small rocks (`MoonLook.add_regolith_scatter`):** local seeded `RandomNumberGenerator` (`SCATTER_SEED_PHOBOS = 5101`, `SCATTER_SEED_DEIMOS = 5202`), counts (`SCATTER_DRIFTS_PHOBOS = 12`, `SCATTER_ROCKS_PHOBOS = 18`, `SCATTER_DRIFTS_DEIMOS = 14`, `SCATTER_ROCKS_DEIMOS = 12`), scattered in `SCATTER_MIN_RADIUS_M = 7.5 m` to `SCATTER_MAX_RADIUS_M = 31.5 m` with `SPOT_CLEARANCE_M = 4.2 m` around every walkable spot, arrival point, camp, pad, and station/hab using `DRIFT_PHOBOS = Color(0.17, 0.18, 0.20)`, `DRIFT_PHOBOS_LIGHT = Color(0.24, 0.25, 0.28)`, `DRIFT_DEIMOS = Color(0.49, 0.45, 0.39)`, and `DRIFT_DEIMOS_LIGHT = Color(0.58, 0.53, 0.46)`.
- **Deimos camp dressing (`MoonLook.add_deimos_camp_dressing`):** flush dust-ground patch (`CampDustPatch`, radii `3.6 m` / `2.9 m`, `CAMP_PATCH_COLOR = Color(0.47, 0.42, 0.36)`, `CAMP_PATCH_RIM = Color(0.56, 0.50, 0.43)`) plus `CampPerimeter` corner stakes (`0.48 m` tall, `CAMP_STAKE_COLOR = ScopeTheme.INK_DIM`) and L-shaped low windbreak (`0.68 m` / `0.62 m` tall, `CAMP_WINDBREAK_FRAME = ScopeTheme.SHADOW`, `CAMP_WINDBREAK_PANEL = ScopeTheme.ENAMEL_LIP`, `CAMP_WINDBREAK_STRIPE = ScopeTheme.TERRA`) placed strictly outside `CampProps` and `CampClick` footprints on the north (`z = -2.25 m`) and west (`x = -2.55 m`) sides.
- **Phobos service tunnel mouth (`MoonLook.add_tunnel_mouth_dressing`, `MoonLook.add_service_tunnel_mouth_detail`):** surface caution stripes, east bollards, warm-conduit vent stack (`MOUTH_CAUTION = ScopeTheme.AMBER`, `MOUTH_VENT_GLOW = ScopeTheme.AMBER`, `MOUTH_PIPE_WARM = ScopeTheme.TERRA`), and short north cable clear of the west ladder arrival spot; inside `PhobosServiceTunnel`, an overhead hatch coaming collar, amber status box, caution rim, conduit riser, and compact tool box beside the ladder.
- **Tests:** `tests/test_moon_hubs_look2.gd` verifies deterministic starfield and prop positions across repeated builds, pinned unchanged `StaticBody3D` / `CollisionShape3D` / `Area3D` counts, `_spots()`, `ARRIVE_AT`, `REACH_M`, and click targets in both hubs and the service tunnel, spot and camp-click clearance, zero overlap between `CampPerimeter` and `CampProps` / `CampClick`, light-budget caps, `CULL_FRONT` depth-tested nested Mars halo shells with cache-key separation by `cull_mode`, and that no glow part is a box wider than `20 m`.

## Flooded Aquifer look (2026-11-27, feat/aquifer-look)

Gave the Flooded Aquifer hub and depth 1 (`scripts/world/flooded_aquifer.gd`, `scripts/world/aquifer_rock.gd`, `scenes/flooded_aquifer.tscn`) their own wet cavern look via a new static helper class `AquiferLook` (`scripts/world/aquifer_look.gd`), matching the `MineLook` / `IceLook` pattern without touching `TunnelRock`, `TunnelLook`, `AquiferDepth`, `GameState`, or any gameplay, pool, valve, find, or collider rules. Every colour, size, roughness, alpha, light, and hash choice below is a [PLACEHOLDER]:

- **Palette & materials (`AquiferLook`):** wet dark teal-grey rock (`ROCK_TINT = Color(0.62, 0.76, 0.74)`, `ROCK_ROUGHNESS = 0.48`, `WET_ROCK_METALLIC = 0.06`, `WET_ROCK_DARK = Color(0.10, 0.16, 0.18)`, `WET_ROCK_MID = Color(0.16, 0.24, 0.26)`, `WET_ROCK_TEAL = Color(0.14, 0.27, 0.29)`, `ARCH_WET_STONE = Color(0.13, 0.21, 0.23)`, `ARCH_TRIM_TEAL = Color(0.20, 0.34, 0.33)`), slick dark floor (`FLOOR_SLICK = Color(0.12, 0.18, 0.20)`, `FLOOR_PUDDLE = Color(0.08, 0.15, 0.18)`, `FLOOR_ROUGHNESS = 0.34`), pale mineral streaks (`MINERAL_STREAK = Color(0.70, 0.78, 0.74)`, `MINERAL_CALCITE = Color(0.79, 0.84, 0.79)`, `MINERAL_ROUGHNESS = 0.78`), pipe-green rusted plumbing (`PIPE_GREEN = Color(0.22, 0.39, 0.33)`, `PIPE_GREEN_DARK = Color(0.15, 0.27, 0.23)`, `RUST_OXIDE = Color(0.46, 0.24, 0.15)`, `VALVE_WHEEL_RUST = Color(0.58, 0.22, 0.16)`, `IRON_DARK = Color(0.13, 0.16, 0.17)`, `BRASS_TARNISHED = Color(0.48, 0.42, 0.24)`, `HOSE_RUBBER = Color(0.17, 0.20, 0.22)`, `GAUGE_FACE = Color(0.78, 0.82, 0.76)`), and still tinted water & damp silt (`WATER_SHALLOW = Color(0.18, 0.49, 0.52)`, `WATER_DEEP = Color(0.06, 0.20, 0.26)`, `WATER_SURFACE_TINT = Color(0.32, 0.64, 0.65)`, `WATER_SHALLOW_ALPHA = 0.66`, `WATER_DEEP_ALPHA = 0.86`, `SEAL_SHEET_ALPHA = 0.44`, `WATER_SHALLOW_ROUGHNESS = 0.22`, `WATER_DEEP_ROUGHNESS = 0.16`, `WATER_METALLIC = 0.08`, `SILT_DAMP = Color(0.22, 0.24, 0.23)`, `SILT_DARK = Color(0.15, 0.17, 0.17)`, `SILT_ROUGHNESS = 0.68`). Cached read-only materials live in `AquiferLook._flat_cache` / `_glow_cache`, isolated from `TunnelLook`; `AquiferLook.water_mat()` and `flat_mat_unique()` allocate fresh materials per pool/sheet/jet so draining or mutating one pool never leaks.
- **Rock & environment (`AquiferRock`, `scenes/flooded_aquifer.tscn`):** `AquiferRock._ready()` runs `super._ready()` and styles `Blocks` with `AquiferLook.ROCK_TINT` / `ROCK_ROUGHNESS` / `WET_ROCK_METALLIC` and deterministic per-instance colours via `AquiferLook.hash_int()` (wet dark teal-grey walls with pale mineral streaks, slick dark wet floor), styles arch lintels/pillars/ribs, and swaps brass rib brackets to `PIPE_GREEN_DARK`. `flooded_aquifer.tscn` cools `WorldEnvironment` (`background_color = Color(0.018, 0.036, 0.042)`, `ambient_light_color = Color(0.68, 0.86, 0.84)`, `ambient_light_energy = 0.48`) and `Lamp` (`Color(0.76, 0.92, 0.90)`).
- **Hub & depth 1 dressing (`FloodedAquifer`):** added a zero-collision `AquiferDecor` node holding dripping stalactite clusters (`add_stalactite_cluster`, `STALACTITE_COUNT_DEFAULT = 5`, `STALACTITE_CORNICE_H = 0.14 m`), rusted pipe-green drainage pipe runs (`add_pipe_run`, `PIPE_RADIUS_M = 0.12 m`, `PIPE_FLANGE_RADIUS_M = 0.17 m`, `PIPE_BRACKET_STEP_M = 2.2 m`), and pale mineral wall streaks (`add_mineral_streak`, `MINERAL_STREAK_THICKNESS_M = 0.035 m`). Restyled `PumpCrate` (`build_pump_crate`), `NoticeSign` trim (`add_sign_trim`), pool rims/beds/seepage (`add_pool_trim`), and open-seal valves/jets (`build_seal_valve`) using `AquiferLook` constants only. Light budget: at most 2 added `OmniLight3D`s per scene (`PoolGlow` + `LandingLamp` in hub, `TrunkLamp` + `NorthChamberLamp` in depth 1; `POOL_GLOW_COLOR = Color(0.34, 0.76, 0.74)`, `HUB_POOL_LIGHT_ENERGY = 0.6`, `HUB_POOL_LIGHT_RANGE_M = 8.0 m`, `CAVERN_LIGHT_COLOR = Color(0.38, 0.72, 0.70)`, `CAVERN_LIGHT_ENERGY = 0.55`, `CAVERN_LIGHT_RANGE_M = 9.0 m`).
- **Tests:** `tests/test_aquifer_look.gd` checks `AquiferLook` builders (zero collision, cached vs fresh materials), deterministic hub & depth 1 builds, per-pool material isolation, unchanged `CollisionShape3D` and `Area3D` counts, unchanged pool/valve/crate/sign/hatch/find positions, <= 2 added lights per scene, palette distinctness from `MineLook` and `IceLook`, and Lava Tubes isolation.

## 2026-11-27: Shuttle parties (feat/shuttle-party)

More than one seat on a moon trip. The fare is per person (zones.md section 8.2), so the booking is now for a party.

- **Who flies:** `GameState.shuttle_party(booker)` is the booker plus every other player in `players_present()` who is on the farm, within `Shuttle.terminal_near` (with `HOST_SLACK_M`) and not on a trip. The host works it out; the client only says how many it expects. A player in the rover at the terminal counts (the rover's pose is theirs).
- **Booking (review round):** `book_shuttle(moon, party_ids, player_id)` takes the player ids the panel last drew (booker first), not a count: a swap (one leaves, one arrives) is refused as well as a change of size. A bad shape is a refusal, never an error. Refusals in order: far, shape, size (`bad_party_text`), crowd, then `party_changed_text` unless the ids are exactly `shuttle_party`. Others count only if on foot near the terminal or the farm rover's driver with the rover there (a guest with no pose, or a rover rider, is left out). Every flyer is got out of bed. A player on a trip cannot lease the rover (`CoopRovers._on_driven`). `SceneSwitcher` asks again after a swap wait and again when a fast-travel wait clears; `CoopWalkers.asking` is cleared when the farm scene is freed.
- **Booking:** `book_shuttle(moon, people)` keeps its refusals in order (far, crowd) and then refuses a count that differs from the party with `party_changed_text` ("The party changed. Look at the terminal again." [PLACEHOLDER]), so nobody flies unasked. Then `trip_problem` (the wallet against `fare * party`; `party_most` 4 [PLACEHOLDER] still caps it). Booked: `fare * party` from the shared wallet; each passenger gets their own `shuttle_trips` entry (same moon and `ends_at`), their own `reached_<moon>` count (never the Manager), the moon as their place, and is out of the rover and off the walkers. One phone line names the party and the total (`booked_text`, reworded [PLACEHOLDER]). `one_seat_text` is gone.
- **Screens:** the booker's screen goes to the hub on the answer, as before. Anyone else follows the synced trip through `SceneSwitcher.reconcile_trip`, which used to run for guests only; it now runs for the host too (a guest can book and fly the host). Coming home is still per player (`shuttle_home`, or the trip's end).
- **Terminal:** `ShuttleUI` shows "Party: 2 (you and PLAYER 2)" [PLACEHOLDER] and the total fare, looks again every 0.5 s while open (`WATCH_S`), and sends the party's size. The `PARTY` constant is gone. Names are `CoopUI.player_name`.
- **Protocol:** 40 to 41, since a guest can now be moved to a moon by someone else's booking and an older guest would stay on the farm.
- **Tests:** `tests/test_shuttle_party.gd` is new (8). Older tests that had a guest book with the host's rover parked at the pad now put the host elsewhere (the host would have joined the party); the "one seat" refusal test became a "party changed" one; every protocol pin says 41.
- **[PLACEHOLDER]s:** `party_changed_text`, `terminal_party`, `terminal_party_alone`, `terminal_total`, the new `booked_text` and `terminal_hint`, the 0.5 s refresh, and (unchanged) `party_most` 4 and the 40 CR fare.

## 2026-11-27: Phobos strays and the Strays quest (feat/phobos-strays)

Phobos part 2: a stray in the service tunnel can be caught, Odalys's `strays` quest is built on it, and the caught spider is marked as station stock.

- **Catch:** `GameState.catch_stray(stray_index, layout_day, player_id)` is a farm command (`FarmCommands`, allowed on a moon). It refuses a player not on Phobos, a stray not placed for today, a screen still drawn from another day, and a stray already caught today. It adds the Banded Regolith Runner through `catch_species` (a new `CATCHABLE` entry), so there is still one tank a species. A later catch takes the stray out and counts for the catcher but adds no second tank; this is so every co-op player can finish their own quest.
- **Marker:** `GameState.enclosure_origins` (species id to `phobos_station`), beside the tank record, because `_is_tank` takes exactly three fields. `enclosure_text` ends "Station stock, caught in a Phobos service tunnel" for a marked tank.
- **Caught today:** `GameState.strays_caught` is `{day, ids}`, pruned to today. Both new fields are in `SAVED_LATER` (old saves load) and in `FarmSync.SHOWN_BY` (`enclosures_changed` and the new `strays_changed`).
- **Quest:** `strays` (personal, Odalys, one step, done by `catch_stray`); offered after a player has reached Phobos (`reached_<moon>` counts, added in `book_shuttle`, no XP). An old save has no such count and is offered the quest after its next trip.
- **Protocol:** 38 to 39, once, for the new command.
- **No dome tank yet:** the Runner's record is kept but sits out the molt and the lab sitter's round (`NO_DOME_TANK`), since nothing could show or collect it. It joins both when its dome tank is built. The station-stock enclosure line waits for that tank too; until then the player sees it in the stray's hover hint, the catch toast and the phone line.
- **Species unlock:** comes only from the first catch (the farm's one Runner tank). A later player who finishes the quest gets the XP and the line, not a second unlock.
- **[PLACEHOLDER] choices:** 100 Husbandry XP for the quest; "being on Phobos" standing in for "being in the service tunnel" (no hub-versus-tunnel presence exists); the three strays a day and the seven spots (from part 1); Odalys's two lines; the station-stock wording; the phone line when the Runner is added.
- **Left out:** smuggler caches, terraform pods, Deimos strays, breeding moon stock, any new look, and a dome tank to look at.

## 2026-11-27: Polar Ice Caves look (feat/ice-look)

Gave the Polar Ice Caves (`scripts/world/ice_caves.gd`, `scripts/world/ice_rock.gd`, `scenes/ice_caves.tscn`) their own frozen polar-cave look by growing `IceLook` (`scripts/world/ice_look.gd`), without touching `TunnelRock`, `TunnelLook`, `IceDepth`, `GameState`, or any gameplay, cold, or collider rules. Every colour, size, placement, and hash choice below is a [PLACEHOLDER]:

- **Palette & fresh materials (`IceLook`):** glossy blue-white ice and glacial strata (`ROCK_TINT = Color(0.76, 0.90, 1.0)`, `ROCK_ROUGHNESS = 0.28`, `ICE_GLOSS_ROUGHNESS = 0.18`, `ICE_METALLIC = 0.08`, `ICE_RIM = 0.45`, `ICE_ALPHA = 0.82`, `FROST_ALPHA = 0.76`, `FROST_WHITE`, `GLACIER_CYAN`, `STRATA_DARK`, `STRATA_SILT`, `ARCH_ICE`, `ARCH_RIB_FROST`), survey probe hardware (`PROBE_HULL`, `PROBE_DARK`, `PROBE_GOLD`, `PROBE_LENS`), ice-core drill rack steel and tubes (`DRILL_STEEL`, `DRILL_DARK`, `DRILL_TUBE`), and frosted heater crate tones (`HEATER_BODY`, `HEATER_STEEL`, `HEATER_GLOW`). `IceLook.ice_mat()`, `matte_mat()`, and `glow_mat()` always allocate fresh `StandardMaterial3D` instances and never mutate `TunnelLook`'s shared cache.
- **Rock & environment (`IceRock`, `scenes/ice_caves.tscn`):** `IceRock._ready()` runs `super._ready()` and styles this scene's `Blocks` material as glossy rim-lit ice with deterministic layered glacial strata along walls and frosted blue-white floor blocks via `IceLook.hash_int()`, replaces the hub's magma visual/amber lights with deep glacial cyan, tints arch lintels/pillars/ribs to ice and frost, and swaps brass arch brackets to fresh frost material. `ice_caves.tscn` cools the `WorldEnvironment` background/ambient (`Color(0.02, 0.04, 0.065)` / `Color(0.72, 0.88, 1.0)`) and directional `Lamp` (`Color(0.78, 0.92, 1.0)`).
- **Hub & depth 1 dressing (`IceCaves`):** added a zero-collision `IceDecor` node holding hanging icicle clusters along wall tops and the north arch (`add_icicle_cluster`), flush glazed floor frost patches (`add_frost_patch`, `FROST_SLAB_H = 0.025 m`), a half-buried frozen survey probe (`add_frozen_probe`), and an ice-core drill rack with layered core tubes (`add_drill_rack`, `DRILL_RACK_W = 1.65 m`, `DRILL_RACK_H = 1.75 m`), all tucked to walls or flat on the floor so rover paths stay clear. Restyled `IceWall` (glossy translucent bands with frost seams while keeping `BANDS.size()` direct children), `NoticeSign` frost trim (`add_sign_trim`), and `HeaterCrate` (frosted casing, glowing front heater coils, three glowing orange cartridges, and a soft warm `HeaterGlow` `OmniLight3D`, `HEATER_LIGHT_ENERGY = 0.9`, `HEATER_LIGHT_RANGE_M = 6.0 m`).
- **Tests:** `tests/test_ice_look.gd` checks `IceLook` builders (zero collision, fresh materials, `IceWall` band count, `HeaterCrate` light/label), full `ice_caves.tscn` hub and depth 1 builds, and verifies `basalt_tunnels.tscn` (Lava Tubes) and `colony_mine.tscn` (Colony Mine) do not receive the ice look or mutated `TunnelLook` materials.

## 2026-11-27: Dome gamepad pointer (feat/dome-pad)

Moved the dome's gamepad selection logic out of `dome_interior.gd` into a dedicated `DomePadPointer` node (`scripts/dome/dome_pad_pointer.gd`) and added additive `set_hover(on)` and `activate()` methods on `Clickable` (`scripts/world/clickable.gd`) shared by both mouse and pad paths so farm and Phobos Clickables are unchanged.

- **Selection rule:** screen-space directional nearest. When nothing is picked, steps to the usable on-screen Clickable closest to the viewport centre; from a picked Clickable, steps to the candidate strictly in the pressed D-pad or left-stick direction (`along > 1.0`) with minimum `along + |perp| * OFF_LINE_COST`.
- **Hover, activate, and pause/restore:** `DomePadPointer` calls `Clickable.set_hover(true/false)` only on selection changes, pause, or resume (no per-frame rebuilds), and `dome_interior.gd` only updates `_hint_label.text` when the text changes. Pad accept (`interact` / `ui_accept`) calls `Clickable.activate()`. Opening any modal panel (`QuestsUI.other_panel_open`) pauses the selection (clears hover and ignores pad input); closing it restores the previous selection and hover if still valid.
- **[PLACEHOLDER] tuning constants (in `DomePadPointer`):** `STICK_STEP = 0.6` (left-stick push threshold), `STICK_REST = 0.35` (return-to-rest hysteresis; one step per push, no auto-repeat delay), `OFF_LINE_COST = 2.0` (perpendicular screen-space penalty), and `MOUSE_TAKEOVER_PX = 6.0` (cumulative mouse travel before mouse reclaims hover/hint).
- **Tests:** added `tests/test_dome_pad.gd` covering `DomePadPointer` creation, D-pad/stick stepping and `Clickable.hovered` sync, pad accept vs mouse click parity through `activate()`, panel open pause and close restore, mouse hover/click compatibility, and idle stability.

## 2026-11-27: Colony Mine look (feat/mine-look)

Gave the Abandoned Colony Mine (`scripts/world/colony_mine.gd`, `scripts/world/mine_rock.gd`, `scenes/colony_mine.tscn`) its own abandoned-mine look via a new static helper class `MineLook` (`scripts/world/mine_look.gd`), without touching `TunnelRock`, `TunnelLook`, `MineDepth`, `GameState`, or any gameplay/collider rules. Every colour, size, placement, and hash choice below is a [PLACEHOLDER]:

- **Palette (`MineLook`):** ore-stained rock tint (`ROCK_TINT = Color(0.96, 0.72, 0.56)`, `ROCK_ROUGHNESS = 0.96`), rust-red and ochre ore veins (`ORE_RUST`, `ORE_OCHRE`, `ORE_DARK`, `ARCH_STONE`), aged mine timber (`TIMBER_OLD`, `TIMBER_AGED`, `TIMBER_SPLIT`), worn rail steel and rusted iron hardware (`RAIL_STEEL`, `RUST_IRON`, `IRON_DARK`), unlit dusty lamp glass and tarnished brass (`LAMP_GLASS`, `LAMP_BRASS`), and faded colony stencil sign colours (`STENCIL_BOARD`, `STENCIL_CREAM`, `STENCIL_BAND`, `CRATE_BODY`). Cached read-only materials live in `MineLook._flat_cache`, isolated from `TunnelLook`.
- **Rock & environment (`MineRock`, `scenes/colony_mine.tscn`):** `MineRock._ready()` runs `super._ready()` and then tints this scene's `Blocks` material and per-instance `MultiMesh` colours deterministically via `MineLook.hash_int()` (rust/ochre wall strata and iron-oxide floor dust), tints arch lintels/pillars/ribs, and swaps arch brass brackets to rusted iron without mutating `TunnelLook`'s cache. `colony_mine.tscn` warms the `WorldEnvironment` background/ambient and directional `Lamp` colours.
- **Hub & depth 1 dressing (`ColonyMine`):** added a zero-collision `MineDecor` node holding old timber sets along the hub passages and depth 1 trunk (`span_m = 7.8` / `5.4`, `height_m = 3.0` / `2.9`), flush abandoned steel rail tracks with timber sleepers and a bent end (`RAIL_GAUGE_M = 0.90`, `SLEEPER_STEP_M = 0.75`), dead unlit hanging lamps on the timber caps (no `OmniLight3D`, no emission), and faded colony stencil signs (`COLONY MINE 01`, `LEVEL 01 DRIFT`) flat against the passage walls. Restyled `PropCrate`, `NoticeSign` trim, unshored rubble piles, and shored timber arches via `MineLook` while preserving all node names, positions, labels, and interaction ranges.
- **Tests:** `tests/test_mine_look.gd` checks `MineLook` builders (zero collision, dead lamp has no light), full `colony_mine.tscn` hub and depth 1 builds, and verifies `basalt_tunnels.tscn` (Lava Tubes) does not receive the mine look or mutated `TunnelLook` materials.

## 2026-11-27: Service tunnel walker follows loadout changes (fix/tunnel-walker-loadout)

Connected `GameState.loadouts_changed` in `PhobosServiceTunnel` (`scripts/world/phobos_service_tunnel.gd`) to `_dress_walker()` (matching `PhobosHub`) so the walker's suit and loadout update live when loadouts change in the tunnel, and disconnected it in `_exit_tree()`. Added a regression test in `tests/test_phobos_service_tunnel.gd`.

## 2026-11-27: UI restyle, part 2 (feat/ui-restyle-2)

Moved `PauseUI` (`scripts/ui/pause_ui.gd`), `TitleMenu` (`scripts/ui/title_menu.gd`), `SkillsUI` (`scripts/ui/skills_ui.gd`), and `XpCertificateUI` (`scripts/ui/xp_certificate_ui.gd`) onto `ScopeTheme` (Meridiani Scope putty shell, terracotta header bar, recessed dark glass, and chunky putty buttons). Looks only — all button order, callbacks, signals, focus handling, node/field names, texts, and open/close rules are unchanged. Every new size and colour choice below is a [PLACEHOLDER]:

- **`ScopeTheme` additions:** added `LineEdit` theme styling (`GLASS_DEEP` normal fill, `GLASS_CARD` read-only fill, `GLASS_LINE` 2 px border, `focus_box(8)` teal focus ring, `INK`/`INK_DIM`/`INK_MUTED` text, `TEAL` caret, `Color(TEAL, 0.3)` selection [PLACEHOLDER]) plus `ScopeTheme.label()` and `ScopeTheme.button()` static helpers. No existing helper return values were changed.
- **`PauseUI`, `SkillsUI`, `XpCertificateUI`:** replaced `PlanBoardUI._panel_style()`, `PlanBoardUI._label()`, `PlanBoardUI._button()`, and `RobotsUI` colours with `ScopeTheme.SHELL`, `ScopeTheme.HEADER`, `ScopeTheme.TITLE`, `ScopeTheme.GLASS`, `ScopeTheme.label()`, `ScopeTheme.button()`, and `ScopeTheme.badge(&"ui_cancel")` on their close/back/resume buttons. `SkillsUI` wraps the lab row (with a `ScopeTheme.TEAL` card edge) and each skill row in `ScopeTheme.CARD` panels while keeping the XP certificate button as a direct child of `_rows`. `SkillsUI` and `XpCertificateUI` keep their `TEAL`/`TEXT`/`DIM` constants mapped to `ScopeTheme` colours so sibling screens keep compiling.
- **`TitleMenu`:** wrapped the title screen in a `ScopeTheme.SHELL` (`SHELL_WIDTH = 780.0` px [PLACEHOLDER]) over a `ScopeTheme.GLASS_DEEP` backdrop, with `OUT OF SPEC` in a `ScopeTheme.HEADER` bar and the note, buttons, and IP `LineEdit` inside `ScopeTheme.GLASS`.
- **Tests:** `tests/test_ui_restyle_2.gd` builds all four screens, verifies `ScopeTheme` panel/button/LineEdit styles, checks all preserved buttons and named nodes, and frees every node while restoring state.

## 2026-11-27: Phobos content, part 1 — warm service tunnel (feat/phobos-service-tunnel)

Opened the Phobos hub's service-tunnel hatch into a new warm station conduit scene (`scenes/phobos_service_tunnel.tscn`, `scripts/world/phobos_service_tunnel.gd`) where players can walk and inspect daily-placed `banded_regolith_runner` strays. Deimos stays sealed, and no autoload, save, co-op, or data files were edited (`PROTOCOL` unchanged). Part 2 (catching a stray and Odalys's "Strays" quest) is intentionally left out until Colony Mine merges. Every number, colour, and hash choice is a [PLACEHOLDER]:

- **Hatch & ladder:** `PhobosHub._on_hatch()` opens `PhobosServiceTunnel.SCENE_PATH` on Phobos when within `REACH_M` (`9.0 m`); Deimos still toasts `Shuttle.text("hub_hatch_text")`. Climbing the tunnel's ladder (`LADDER_AT`, `REACH_M = 6.5 m`) sets `PhobosHub.arrive_at_hatch = true` so the walker re-emerges beside the hub hatch (`HATCH_ARRIVE_OFFSET = (-2, 0, 0)`).
- **Tunnel layout & look:** 28 m × 6.4 m corridor (`HALF_LENGTH_M = 14.0`, `HALF_WIDTH_M = 3.2`, `WALL_HEIGHT_M = 3.6`, well inside `PhobosWalker.EDGE_M = 34.0 m`) with 5 `StaticBody3D` colliders (floor + 4 walls), grating walkway, ribbed bulkhead, overhead insulated pipes, 4 warm glowing vents, old station signage, and 2 warm `OmniLight3D` conduit lamps (`TUNNEL_LIGHT_ENERGY = 1.15`, `TUNNEL_LIGHT_RANGE_M = 15.0`). New `TUNNEL_*` palette constants added to `MoonLook`.
- **Daily strays:** `STRAY_COUNT = 3` `banded_regolith_runner` spiders built via `RareSpiderLook.build()` (`STRAY_SCALE = 1.85`, subtle idle yaw shuffle) placed deterministically from 7 `STRAY_SPOTS` via `MoonLook.hash_int(day, slot, STRAY_HASH_SALT = 407)`. Clicking one shows a `[later]` Odalys toast and changes no `GameState`.
- **Trip end & 02:00 recall:** Because `ZonePresence.for_scene(SCENE_PATH)` returns `[]`, entering the tunnel leaves `GameState.player_places` at `["phobos", 0]`. At 02:00, `TunnelRecall` still ignores the Phobos traveller and the host's shuttle straggler sweep ends the trip for free; `PhobosServiceTunnel` listens to `GameState.shuttle_trips_changed` (with the same `GRACE_S` fallback as `PhobosHub`) and returns the player to `SceneSwitcher.FARM_SCENE`. `_input()` consumes `swap_scene` (Tab) so the player cannot Tab-warp to the dome from the tunnel.
- **Tests:** `tests/test_phobos_service_tunnel.gd` covers Phobos hatch in/out of reach, sealed Deimos hatch, ladder return to hatch, daily deterministic strays, read-only stray click, deterministic build, light/collider counts, and trip-end return home.

## 2026-11-27: Moon hubs look (feat/moon-hubs-look)

Restyled the Phobos and Deimos hubs (`scripts/world/phobos_hub.gd`, `scripts/world/deimos_hub.gd`) via a new static helper class `MoonLook` (`scripts/world/moon_look.gd`) reusing `TunnelLook` builders and `ScopeTheme`-derived named constants. Looks only — zero changes to `_spots()`, `ARRIVE_AT`, `REACH_M`, `phobos_walker.gd`, `_build_hud()`, shuttle rules, collision bodies/layers, node names, or `PROTOCOL`. Every colour, size, and hash choice is a [PLACEHOLDER]:

- **Palette (`MoonLook`):** dark cratered Phobos tones (`PHOBOS_SKY`, `PHOBOS_DECK`, `PHOBOS_CRATER`, `PHOBOS_RIM`, `PHOBOS_BOULDER`, `PHOBOS_HULL`, `PHOBOS_STATION`) vs smoother, dustier Deimos tones (`DEIMOS_SKY`, `DEIMOS_DECK`, `DEIMOS_DUST`, `DEIMOS_DUST_LIGHT`, `DEIMOS_CRATER`, `DEIMOS_RIM`, `DEIMOS_HULL`, `DEIMOS_HAB_*`, `DEIMOS_CACHE`). Cached read-only materials via `TunnelLook.flat_mat`/`glow_mat` and `MoonLook.unshaded_mat`.
- **World & props:** flat-shaded `Mars` with polar cap and equatorial band; deterministic `MoonLook.hash_int()` segmented crater rims and outer perimeter boulder/ridge rings (`OuterRocks`, at 36 to 37 m, just past the walker's 34 m edge, zero collision); lander pad with crosshair markings, corner bollards, and glowing approach tips; shuttle dorsal spine, twin thruster bells, visor strip, and landing skids; ribbed Phobos station facade with lit viewports, rooftop comms mast, and door sconce; ribbed Deimos drum hab with brass skirt band, glowing porthole, awning, dish mast, and porch sconce; glowing-screen console with antenna and soft light (2 `OmniLight3D`s per hub max); framed notice board, detailed escapee grille/shed skin, bolted hatch wheel, strapped cache crates, and ribbed test pod with heater glow.
- **Tests:** `tests/test_moon_hubs_look.gd` verifies deterministic builds for both hubs, all preserved named nodes, exact unchanged collision/Area3D counts and `_spots()`, <= 2 new lights per hub, and distinct Phobos vs Deimos palette constants.

## 2026-11-27: Camp-outs (zones step 12)

One camp, in the Lava Tubes hub: shut until Two Sunsets is taken, supplies from the shared wallet, and a night there is going to bed with no rescue fee. Every number below is a [PLACEHOLDER] for Ryan to tune:

- `Camp.CELLS` `lava_tubes` (16, 12) [PLACEHOLDER], on the hub's depth 0 (never reseeded). The tent, mat, bedroll and heater look is a [PLACEHOLDER].
- `SUPPLY_COST_CREDITS` 30 [PLACEHOLDER] a night, from the shared wallet; `MAX_SUPPLIES` 3 [PLACEHOLDER] nights held.
- `REACH_M` 4.0 [PLACEHOLDER] for the rover at the camp, and `HOST_REACH_SLACK_M` 1.5 [PLACEHOLDER] for what the host's word of the rover lags.
- Two Sunsets: Orin, personal, gate lab level 5 [PLACEHOLDER], one night, a 30 XP certificate [PLACEHOLDER], his two lines [PLACEHOLDER]. Built, because a `camp` quest key (opens the camp when taken) and the counter `camp_night` were all the quest system needed.
- The messages ("The camp is shut: a quest opens it.", "No supplies for the night...") are [PLACEHOLDER] wording.
- Chosen where the brief left it open: a second ask while asleep is not a second night; a camper is exempt only while in bed, and the exemption ends at 06:00; a guest who drops while camped is forgotten (no refund of the supply); a late joiner gets `camps_open` and the supplies with the farm sync; the host now refuses a guest going to bed in any zone but an open camp; the camp is used from the rover.
- PROTOCOL 35 to 36, once, because of the new command (`buy_camp_supplies`) and the synced fields.

## 2026-11-27: Flooded Aquifer look (feat/aquifer-look)

Restyled the Flooded Aquifer's pools, pump crate, and notice sign in `scripts/world/flooded_aquifer.gd` using `TunnelLook` constants and primitive builders (part 3 of the tunnel look; walls came from PR 242). Looks only — no changes to `AquiferDepth` rules, pool boxes, `is_shallow`, `buy_pump`, collision shapes/layers, node names, or `PROTOCOL`. Every colour, size, and hash choice is a [PLACEHOLDER]:

- **Palette (`TunnelLook`):** added `FROST`, `WET_STONE`, `SILT`, `SILT_DARK`, `WATER_SHALLOW`, `WATER_DEEP`, and `HOSE`, plus `TunnelLook.flat_mat_unique()` for per-instance mutable materials.
- **Pools:** each pool slab (`Pool_<id>`) gets its own fresh `StandardMaterial3D` via `flat_mat_unique()` (shallow translucent aqua `SHALLOW_ALPHA = 0.68`, deep dark cavern water `DEEP_ALPHA = 0.88`, drained opaque damp `SILT`) so mutating or draining one pool never leaks into another pool or `TunnelLook`'s shared cache. Deterministic coordinate-hash (`_hash()`) wet-stone & frost rim curbing, submerged stepping stones (shallow), dark basin liner (deep), mud pockets/pebbles (drained), nearby floor frost plates, and one cool `PoolGlow` `OmniLight3D` over the hub pool (`HUB_POOL_LIGHT_ENERGY = 0.6`, `HUB_POOL_LIGHT_RANGE_M = 8.0`).
- **Hub props:** `PumpCrate` rebuilt on pallet skids with steel corner posts, brass trim strip, coiled rubber hose, and a stem-mounted pressure gauge; `NoticeSign` reuses `LavaHubProps.board_node("Vance: [later]")` with a light frost cap and frosted footplates.
- **Tests:** `tests/test_aquifer_look.gd` verifies deterministic pool builds, isolated per-pool materials with zero cache leak, preserved named nodes, and unchanged collision/holds.

## 2026-11-27: The Abandoned Colony Mine (zones step 14)

Gate, Bram's gate-key quest, hub, depth 1 and the collapse hazard, all from primitives. No bad air, old charges, lift, depth 2, camp or Old Props and Colonist's Set quests yet; Bram's notice reads "[later]". Every number and look below is a [PLACEHOLDER] for Ryan to tune:

- Gate: `MINE_PAD` (12, 0, -34) on the plateau road; soft warning under lab level 12. One saved, synced field, `mine_gate_open`, sealed until the quest (or `open_mine_gate()`) opens it.
- Quest: The Gate Key, Bram, kind lab, farm scope, lab level 10, one step (mine two fissures: counter `mine_fissure`, farm, at least 2), reward 80 CR, 150 lab XP and the `mine_gate` key, plus a phone line.
- Shoring: `PROP_COST_ORE` 2 crystal ore per prop, `PROPS_PER_BUY` 1, `PROPS_PER_ROOM` 1, `SHORE_REACH_M` 4.0. Props are one shared farm stock, bought at the hub crate.
- Collapse: `MIN_BLOCKED` 1 and `MAX_BLOCKED` 2 of the 3 rooms blocked each day (never all three), from the hash; `ROCKFALL_IDS` r0 to r2. Shoring lasts the day and resets at 06:00 (`rooms_shored` is pruned on save, load, take and shore; readers filter by day). `MAX_PROPS` 9999 caps a purchase, matching the save check.
- Depth 1 layout: `ROOMS`, `CARVES` and `LANDING` rects, `PER_ROOM` 2, `ON_LANDING` 1, `KINDS`, `REWARDS` and `NAMES`.
- Places: hub cells `HATCH_CELL` (8, 16), `CRATE_CELL` (12, 18) and `SIGN_CELL` (8, 18).
- Looks: the sealed gate, the rubble pile and support arch (`RUBBLE_SCALE`, `ARCH_SPAN_M`, `ARCH_HEIGHT_M`), the prop crate, the sign text and every on-screen word. The hub temporarily uses the Lava hub grid.
- PROTOCOL 36 to 37, once, because of the new commands (`buy_mine_props`, `shore_room`, `move_rover_mine`) and the synced fields (`mine_gate_open`, `mine_props`, `rooms_shored`).

## 2026-11-27: The Flooded Aquifer (zones step 13)

Hub, depth 1, pump and water hazard, all from primitives. No pressure drop, wet-pack spoilage, quests or walkers yet; Vance's notice reads "[later]". Every number and look below is a [PLACEHOLDER] for Ryan to tune:

- Pump: `PUMP_COST_CREDITS` 150 [PLACEHOLDER], `PUMP_REACH_M` 4.0 [PLACEHOLDER]. One pump per farm, bought at the hub crate.
- Water depth: `SHALLOW_M` [0.3, 0.5] [PLACEHOLDER] (slows the rover), `DEEP_M` [0.9, 1.1] [PLACEHOLDER] (blocks it until pumped).
- Depth 1 layout: `ROOMS`, `CARVES` and `LANDING` rects, `PER_ROOM` 2, `ON_LANDING` 1, `KINDS` and `REWARDS` [PLACEHOLDER].
- Places: `AQUIFER_PAD` (-24, 0, -22) [PLACEHOLDER] (moved to (-30, 0, -46) by slice 334, see docs/design/station_layout.md); hub cells `HATCH_CELL`, `CRATE_CELL`, `SIGN_CELL` and `HUB_POOL` [PLACEHOLDER].
- Looks: the wet tint, the sinkhole, the hub props and the sign text [PLACEHOLDER].
- PROTOCOL 34 to 35, once, because of the new commands (`buy_pump`, `use_pump`, `move_rover_aquifer`) and the synced pump fields.

## 2026-11-27: The "Meridiani Scope" look, part 1 (feat/scope-ui)

Ryan's pick from three mockups, applied to the calibration bench and the quest board only. The theme sits on the bench panel, not its root, so the two bench games (Set the Zero, Hold the Reading) keep their own look. The field phone and every other screen are untouched. Every colour and number is a [PLACEHOLDER].

- **One theme, built in code:** `ScopeTheme.theme()` (`scripts/ui/scope_theme.gd`), no `.tres`, so each colour is one const. Shell, header, glass and card as theme type variations; buttons in normal, hover, pressed, focus and disabled; one big teal focus ring (5 px, glow). Godot's default font, no font files. The optional glass shader is skipped.
- **Verdict colours:** teal in tolerance, amber guard band or indeterminate or a broken chain, red only out of tolerance (`DriftingSensor.band_color`). The as-found and as-left cards are reset to the plain edge whenever a standard, a job or a "standard at OIRM" is shown, so no red or teal edge outlives its reading.
- **Bench:** `BandMeter` is a vernier scale (ticks, amber shoulders, needle with diamond ends) with the same API and numbers; the needle settles over 0.3 s. The chain is chips, so `StandardLabel` no longer holds the "Chain" text: the words "Chain: " or "Chain BROKEN: " are the first chip (one traceability test reads the chips now). A standard with no reference on site shows its own chain too. On the pad, left and right walk the visible CALIBRATE, SEND and CLOSE buttons (explicit focus neighbours, rewired each time those buttons show or hide), and down from the pickers lands on the first of them. The panel opens in 0.12 s.
- **Pad glyphs** are a separate badge Label on each button, shown only when the pad is the shown device, so button texts are unchanged.
- **Quest board:** open quests are focusable cards in a scroll list. A NEW tag marks a quest not seen before, from a local-only set (`QuestSeen`, `user://quests_seen.cfg`, keyed by farm seed, quest id and, for a daily ask, the current day from `GameClock`: an open row has no accepted day of its own, and the save is not touched for it). It is not in the farm save, not sent, and no protocol change. Closing the board marks what it showed as seen. Placeholder limits: no player id in the key (two players on one PC share the set), an old farm shows NEW on first run, the file never shrinks, and a failed save is dropped. The DONE list and the KEEPSAKES shelf are focus stops (with the ring), so a pad or the keys can scroll to them in the 520 px list, and a rebuild of the list keeps the focus on the same place or on CLOSE.

## 2026-11-27: The Deimos hub (zones step 17, second half)

Deimos is playable on the same terms as Phobos. Every number, shape and line is a [PLACEHOLDER]. No crates open, no new species, finds or quest, no low gravity: the cache and the test pod are signs to inspect.

- **Shared code:** `DeimosHub` extends `PhobosHub`, so booking, the console, the trip's end and the guest following the host are one code path. `PhobosHub` gained four hooks (`_moon`, `_title`, `_spots`, `_board_text`); no other refactor. `SceneSwitcher.DEIMOS_SCENE` and the Tab-swap guard know the new scene, and a save restored mid-trip opens the traveller's own moon hub.
- **Booking:** unchanged rule. `Shuttle.is_open` decides; Deimos is up 60 h and shut 60 h, so a booking in a shut spell is refused with the window line and charges nothing. The way home stays free at any time, and the 00:00 and 02:00 recall never touches a Deimos traveller (the shuttle ends the trip).
- **Look:** a pale blue-grey deck with tan dust drifts, a hex pad, a cream drum hab with a terracotta skirt, an ochre crate stack with a teal padlock and a pale pod with a fogged window and a warm foot. ScopeTheme constants for every colour, some darkened or lightened (no raw hex).
- **Save and wire:** `shuttle_trips` accepts "deimos"; old saves load. The message shapes are unchanged, but `CoopSession.PROTOCOL` goes 33 to 34 because an older guest would reject a Deimos trip and stay on the farm while the host thinks it is away.
- **Tests:** `tests/test_deimos_hub.gd` is new. The tests that said Deimos has no hub were changed to the new behaviour: `test_zones`, `test_zone_presence`, `test_shuttle`, `test_landing_dressing` and `test_phobos_hub` (the unknown-moon cases now use "mercury"), and every exact-protocol assertion now says 34.

## 2026-11-27: The Phobos hub and the trip (zones step 17, first half)

Phobos is playable; Deimos is the next PR. Every number, shape and line is a [PLACEHOLDER]. No low-gravity physics yet, and no new species, finds or quest: the escapee hook is a station log line and one sign to inspect.

- **The hub is its own scene,** built in code from boxes (a deck slab, craters, a flat-shaded Mars, the parked shuttle, a station module, the console, a board, a torn grille with a shed skin, a hatch). The hatch says "Service tunnels: sealed. [later]". Walking is `PhobosWalker`, a flat-deck copy of the farm walker's controls. Nothing was added to main_farm, so its `_ready` does not change.
- **Booking:** `book_shuttle` takes the fare once from the shared wallet, records `GameState.shuttle_trips` (player id to moon and end time in elapsed days; saved, shown to guests) and sets the player's place to Phobos. Only one person flies for now (a party of two or more gets "one seat" [PLACEHOLDER: parties come later]). The booking player's screen opens the hub when the answer comes (ShuttleUI).
- **The way home** is the return console (`shuttle_home`, a host command allowed in Phobos) or the end of the 6 h trip, run by the host's clock. It ignores the windows and costs nothing [PLACEHOLDER]. The player stands on foot at the Landing pad beside the terminal. The hub sees its trip end (`shuttle_trips_changed`) and opens the farm; there is no new message, so a guest's screen follows the synced trip. A screen that never got its trip goes home after 3 s.
- **The farm's night:** a moon's traveller is never warned, charged or "rescued from the tunnels". `trip_problem` already stops a booking running past 02:00; a straggler there (a forced trip, a clock jump) is sent home free the same way. A guest who drops on Phobos has the trip ended (`forget_place`); a load past the end brings the host home; a load before it continues on Phobos.
- **No other way on or off:** `report_place` refuses a moon without a trip, and a report of anywhere else from a moon with a trip. Fast travel and the dome never list moons. A player on a moon can do only the report, `shuttle_home` and the XP certificate.
- **The rover:** the farm rover stays where it is. Booking from inside it lets go of the player's drive lease (as getting out does), so they leave it on the farm, and they return on foot at the pad.
- **`CoopSession.PROTOCOL` 31 to 32:** a new command and a new synced field.

## 2026-11-27: The Landing Field pad and terminal (biomes step 12)

`LandingDressing` and `ShuttleUI` give the shuttle rules a place. Every number and line is a [PLACEHOLDER].

- **Placement:** the 8 by 8 m slab is at (0, 106), 19 m south of the marker pad, so the marker and its sign did not move. The slab is 0.6 m thick and its top is the highest ground under it: the land there dips about 0.4 m, and the thickness hides that gap. Gantry on the slab's south side, terminal east of it at (7.5, 100).
- **No collision:** the same as the Frost and Basalt dressing and the biome pads. A rover drives over the slab; posts with collision would need digging refused under them. Only the terminal has an Area3D on layer 8 (a click target that blocks nothing).
- **Lights:** eight emissive heads, dark until `BiomeData.is_open` (lab level 20), refreshed on the same signals as `RoadLamps`. No OmniLight.
- **Interact:** the terminal is clicked, or the interact key is pressed within 5 m of it, on foot or in the rover; the key is handled before the on-foot refusal. The panel is a modal like the dome console's and its Esc, focus and controller handling are copied from it.
- **Co-op:** `book_shuttle` joins `CoopWalkers.ON_FOOT`. The host checks, before the hub reason and before any fare, that the sender is on the farm and at the terminal (walker pose, else the farm rover's pose; 5 m, plus 1.5 m for a late guest pose) and that `people` do not exceed `players_present()`. `PROTOCOL` stays 31: the command's arguments are as they were, only the host's checks changed.
- **Not saved:** built from constants on every machine.

## 2026-11-27: The shuttle's rules and the license (zones step 16, rules half)

`Shuttle` (scripts/world/shuttle.gd) holds the rules; every number and word is in `data/economy.json` "shuttle" and a [PLACEHOLDER]. The Landing Field pad and its terminal come next, with biomes step 12.

- **Windows are a pure function of the clock:** nothing stored or sent. Phobos opens every 11 game hours for 1 h (so two or three a day, drifting through the day); Deimos is up 60 h, then down 60 h. Hours count from 06:00 of day 1. `is_open`, `next_window` (the next start after now), `closes_at` and `window_line` ("Phobos: next window 14:20, in 3 h 10 min.").
- **Fare:** 40 CR a person from the shared wallet (Ryan, Nov 26). A party is 1 to 4.
- **`trip_problem` reasons, in order:** not a moon or a bad party, no license, the moon down, the wallet short, the 6 h day trip running past the 02:00 recall, and the moon having no hub. No hub exists (zones step 17), so every trip ends at that last reason for now.
- **The license is the farm's:** `GameState.shuttle_licensed`, saved (SAVED_LATER, so an old save loads unlicensed) and shown to guests (FarmSync SHOWN_BY). Vance's `shuttle_exam` quest grants it through a `shuttle_license` reward; a farm quest only (`QuestEngine.data_problem`).
- **The exam's check:** the engine's `count` of `cal_log` rows that are traceable, on time and not the Manager's: one clean calibration at the bench, by a player. Offered at lab level 20 by the quest's own `lab_level` gate, which a test holds equal to `Shuttle.license_level()`.
- **`lab_gates` row left `built:false`:** the exam reads the quest's own gate and the economy number, not the row, so the row stays a table entry for tuning, as the other zone rows do.
- **`book_shuttle(moon, people)`:** a farm command a guest can send. It runs `trip_problem` on the host's clock and returns the reason. A refused trip takes no fare and posts no booking. It always refuses for now.
- **`CoopSession.PROTOCOL` 30 to 31:** a new command and a new synced field.

## 2026-11-26: The land grows to 240 m (biomes step 2)

`Terrain.SIZE_M` 160 to 240, `HALF_M` 80 to 120; the old edge stays as `OLD_HALF_M` (80) and `OLD_SIZE_M` (160).

- **Ease rule [PLACEHOLDER]:** inside the old 160 m the ground is exactly the old function (rim and all). Outside, it smoothsteps over 40 m from the height at the nearest old-edge point to the same function with its rim at the new edge, rounded to whole 1/256 m parts. Width 40 m is the new edge minus the old edge.
- **Old saves:** dug cells, found blocks and ore pockets are keyed by coordinates, so they stay put. The reference-block and ore-pocket draws, the plants and the roll offset keep the old size, so the new ring holds none of them for now. Tests freeze the old middle's hash, a dug old land's hash, the blocks, pockets and plants.
- **Two hashes:** the whole-grid land hash changed (new `LAND_HASH` in `test_hills`); the old one (`HASH`, `test_ford` `LAND_HASH`) now covers only the old middle.
- **Bounds moved to the new edge:** rover and walker limits, dig grid, pit water, host-side rover and walker clamps, the ground chunks. Hills, props and rocks stay where they are.
- **Co-op:** no new messages; `CoopSession.PROTOCOL` 26 to 27, since an old build would see a different land.

## 2026-11-26: The lab sitter (zones step 11, sections 9 and 14.1)

A new hire tends the lab for one day; a one-use reward books her free. Everything is a [PLACEHOLDER] or an [ASSUMPTION] unless Ryan says otherwise.

- **Who:** a new character (Ryan overrode the doc: not Lin, not Chet). Name "Dana Pike" [PLACEHOLDER], in `data/economy.json`; no art and no body, she is booked from the dome console.
- **Booking:** `book_lab_sitter`, a host-run command guests send via `FarmCommands.ACTIONS`. 40 CR [PLACEHOLDER] from the shared wallet, taken once. Refused away from the dome, when she is already booked, or when the wallet is short. The booked day is always the next one [ASSUMPTION].
- **Her day:** waters (a set-point trim to each plot's target through `adjust_setpoint`, like the robot WATER card) and collects the dome's spool and each tank's spool (as the Manager, so no skill XP; shared lab XP still counts). Done once on the booked morning and once more at the next rollover, then a Dispatch-voice phone line and the booking clears.
- **Never:** she does not calibrate and never reads or changes drift or as-found readings; a bench check is not hers to make.
- **Left out:** feeding the spiders. There is no code path that feeds a spider, and she uses only paths that exist.
- **Reward:** `lab_sitter` in `one_use_rewards` (farm, no percent). Using it books her free and spends it once, only after the checks pass. No quest pays it yet; Beacon Run is not an obvious fit. The data check (`one_use_problem`) learned the kind: farm-held, no percent.
- **Save and sync:** `lab_sitter` is in `SAVED_LATER` (old saves have none) and in `FarmSync.SHOWN_BY`. `CoopSession.PROTOCOL` 24 to 25.
- **Review round 1:** the morning runs tally and growth, robot cards, the sitter, then dawn's soil check (`_note_dawn_soil`), so her trims count for the new day and robots pick spools first. `book_lab_sitter(for_day, ...)` is refused if the day is not the next one as the console showed it, so a booking across 06:00 never books the wrong day. She is booked before the fee or reward moves, and a free fee spends no reward.
- **Out of scope:** camps, sprinklers, paying someone for several days.

## 2026-11-26: Surface biomes proposal (design only)

Ryan after playtesting: the map needs a better layout, with biomes and the farm at the centre. `docs/design/biomes.md` proposes five surface biomes (Lab Quarter, Badlands, Basalt Ridge, Frost Flats, Landing Field) joined to zone entrances, two layouts, one big scene, props moved but ground not. No code or data changed. Ryan answered all 12 the same day (`biomes.md` §7.1): hub and spokes, five biomes, no gates, land grows to about 240 m (the doc keeps the old 160 m middle's ground so old saves are safe), Bram at the farm's edge, parking pads, tint and props only, a farm quest board for first-hour tips, no digging on roads or pads, old saves keep their ground, the Aquifer sinkhole first.

## 2026-11-26: The 02:00 rescue for guests (zones sections 6.1 and 12.4)

The recall now covers every connected guest the host has below. Everything is a [PLACEHOLDER] or an [ASSUMPTION] unless Ryan says otherwise; the numbers and words are still `economy.json` `tunnel_recall`.

- **Who:** each player whose `player_places` entry is in a zone (not the farm, not the dome) while the rover is in the tunnels. The host is judged as before; each guest has their own warned-day and rescued-day marks (`_guest_warned_day`, `_guest_rescued_day`, host-only, NOT_SAVED), so it is once a day per player.
- **Warning:** a guest is warned on their own phone by the host's new `RECALL` message. The shared phone log is everyone's and cannot be aimed, so the guest's screen shows the same `warn_text` from its own data.
- **Rescue:** `rescue_from_tunnels(guest)` then `CoopBeds.recall_to_bed(guest)`, then the host tells the guest `RECALL rescue` and the guest's screen leaves the zone scene for the farm if it is still in one. A guest who left the zone since the hour (or who dropped) is not charged and not carried; the check is made again when the carry-out runs.
- **Fee [PLACEHOLDER]:** 50 CR per rescued player from the shared wallet, so two guests below cost 100. Never below 0, the rest waived, as for the host.
- **Ore [ASSUMPTION]:** ore is never taken twice. A rescue takes a third of the ore gained since the baseline and then moves the baseline to what is left, so the next player carried out of the same trip pays only for ore gained after that. Console arrivals still pay credits only.
- **Rover:** it comes home only when nobody is left on the trip (`_nobody_on_the_trip`). A guest up in the dome who is still on the trip keeps it out, and now keeps the mouth shut too, so a mouth entry cannot take away the rover a guest is still on.
- **Day's end:** a rescued guest counts as in bed, so a host asleep alone on the farm still ends the day when the last guest is carried out.
- **Review round 1:** everyone due at the hour is carried out as one act (every bill and rover move first, then the farm snapshot, then each into bed), so no bed can end the day under a player still below; a player who reports a zone gets up from bed; the last one off the trip reporting the farm brings the rover home; a report below after the hour is carried out at once; a stale tunnel-only command does not wake a carried-out player; a carried-out guest loses the rover's drive lease; a rescue that did not run uses up no day.
- **Protocol:** `CoopSession.PROTOCOL` 23 to 24 (a new `RECALL` message, host to one guest, a step string from `TunnelRecall.STEPS`). A guest that sends one is dropped. No save change.
- **Known limits:** a guest still fading into a zone after their rescue is not rescued again today (fixed 2026-11-28, see below). A guest in the dome with a console request waiting cannot be moved by `go_to` while the swap is blocked. The real two-PC run is still to do.

## 2026-11-26: Zone data (zones step 2)

Built zones.md section 13 item 2: `data/zones.json`, the `ZoneData` reader and a data check. No scene, no rule, no UI; nothing reads it yet.

- **Rows:** the six zones of section 2 and the five far sites of section 11 (11 in all), with the doc's bands (Lava Tubes 5-20, Aquifer 8-24, Colony Mine 12-30, Ice Caves 18-35, Phobos 21-40, Deimos 26-50, far sites 50-99 together). Ids such as `lava_tubes` and `colony_mine` are invented for code [PLACEHOLDER]. The far-site bands are the section 11 ones and the far entrances read "Not designed yet" [PLACEHOLDER].
- **Fields:** id, name, area (underground, moon, far), band, hazards, finds, hub_scene, entrance, tarantula_hook, notes. `hub_scene` is an empty string where there is no scene; only `lava_tubes` has one (`res://scenes/basalt_tunnels.tscn`). Ryan's section 14.1 answers for the moons (station escapees and the Larder exception, caches and test pods, new moon-adapted forms, exotic low-expansion blocks) are short strings in `tarantula_hook` and `notes`.
- **Fixed word lists** for hazards and finds live in `ZoneData.HAZARDS` and `ZoneData.FINDS` [PLACEHOLDER words from sections 4, 5 and 11]; the check refuses anything else, so a new word is a deliberate edit. They carry no rules or numbers yet.
- **Bands overlap** (`zones_for_level` returns every zone whose band holds the level, in table order). A band is what the content is tuned for, never a gate (section 7).
- **Check:** `tests/test_zones.gd` runs `ZoneData.problems` on the table (types, unique ids, band min <= max within 1..99, hazard and find words, existing hub scenes) and checks the bands against the doc. The table is registered in `DataManager` like the others. No save or protocol change (SaveGame.VERSION 1, CoopSession.PROTOCOL 16).

## 2026-11-26: The recall (zones step 1)

Built zones.md section 6.1 in the existing basalt tunnels. Everything below is a [PLACEHOLDER] number or an [ASSUMPTION] unless Ryan says otherwise.

- **Times:** warning at 00:00, rescue at 02:00 [PLACEHOLDER]. Numbers, fee and texts are in `data/economy.json` under `tunnel_recall`; the pure cost function is `TunnelRecall.cost`.
- **Cost:** 50 CR from the shared wallet [PLACEHOLDER] plus a third of the crystal ore gained since the rover went into the tunnels, rounded down [ASSUMPTION]. The farm has one shared pile and no ore can be gathered in the tunnels yet, so today the ore part costs nothing; ore already in the pile is never taken. It starts to bite when a zone has ore. If the wallet is short the crew takes what there is, never below 0, and the rest of the fee is waived (the morning line says so) [ASSUMPTION]. Finds that are not ore are kept. No extra drift hit.
- **Rover:** the crew brings it to the farm pad, so a rescue never strands it. If the rover is not in the tunnels (a guest drove it out), no recall happens: the player walks out with E as today [ASSUMPTION]. The tunnels are closed to the rover from 02:00 to 06:00 with a Dispatch line, so nobody drives in to be charged at once [PLACEHOLDER].
- **Day's end:** the rescued player counts as in bed (`CoopBeds.recall_to_bed`). Alone, the day ends at once and you wake at 06:00 as after sleeping. With friends, the day ends when everyone is in bed. Farm players are unaffected.
- **Morning line:** a Dispatch phone line says what it cost, posted at the 06:00 rollover.
- **Host-authoritative; guest gap [ASSUMPTION]:** the host cannot see a guest's scene (scenes are local, there is no per-player presence), so the rule runs for the host and for solo play only. If the host is rescued while a guest is in the tunnels, the guest presses E to leave and is not rescued (needs the zones step-4 presence model). A guest in the tunnels at 02:00 is not rescued and the day waits for them as it does today. Closing it needs a presence message (a PROTOCOL bump), left for Ryan to decide.
- **Saves:** recall state is runtime-only (NOT_SAVED). SaveGame.VERSION and CoopSession.PROTOCOL are unchanged.

## 2026-11-22: Story path ("The Silk Standard")

Four models drafted a story arc from the same brief without seeing each other's drafts (Claude Opus, Claude Sonnet, Fable, Gemini Hydrogen; GPT skipped under the usage limit to 2026-11-24). The drafts, the brief and the comparison are in [`story/`](story/). Ryan picked one fork at a time over six rounds. The merged story is [`story/story.md`](story/story.md).

Ryan chose:

- **Title:** *The Silk Standard*.
- **Why you are on Mars:** fine-print indenture. A recruitment drive's small print turned your certification into a five-year colony metrology contract (Gemini draft).
- **Corporation:** Brightwell-Nonesuch Habitats (BNH), "Every Sticker Counts" (Sonnet draft).
- **Manager:** a former bench metrologist promoted to orbital dispatch. She rides down in secret the night before the first failing audit, fixes the bench and leaves a mug ring; she never mentions it (Fable draft).
- **Rival rogue lab:** BNH buys Chet's outfit and runs it as a corporate lab that skips calibrations (Fable and Opus drafts).
- **Act III crisis:** a shutdown deadline. BNH will close the colony unless the lab passes the OIRM master audit (Gemini draft).
- **Lin's spider fear:** the greenhouse incident. A hygrometer read fine while a sealed greenhouse dried out, and the conservatory's Curlyhairs came through the vents looking for moisture. Her arc is learning it was the hygrometer (Fable draft).
- **Kestrel:** the contractor before you. She refused to sign off the greenhouse sensors, was overruled, took the blame and lost her certification (Fable draft). Her arc ends with her selling your slings off-world.
- **Off-planet harvest:** proves Mars can export something real.
- **Robot helper:** Jig-1 to Jig-3, then the humanoid Sora-7 (Gemini draft). When Sora-7 asks for its own OIRM credential, the player chooses; either way it never calibrates itself.
- **OIRM auditors:** CLADEUS, GEMINID, CHATTERLY-PT and SPACEFLUX-SI (Sonnet draft).
- **Old Orin:** signed the colony's site survey with an overdue instrument, so the colony sits in the wrong place; the beacons are his penance (Fable draft).
- **Vance:** once a real inspector, he defies BNH by following OIRM rules exactly (Fable draft).
- **Chet, after his lab collapses:** a humbler errand runner, still guessing by eye (Gemini draft).
- **Way back from rogue:** the Long Recal, a multi-day recalibration and a hard audit with no grace, rewarded with a "Returned to Spec" stamp (Opus draft).
- **No band above ACCREDITED.**
- **More tarantulas, throughout.** Ryan rejected every proposed ending set: "not enough tarantula incorporation in general". He then chose:
  - each act's key unlock needs a new morph's silk;
  - the intrinsic standard is made of silk;
  - spiders go off-planet: the off-planet site needs a spider colony to keep its instruments in tolerance.
- **Endings:**
  - **Main:** silk ships first. The first Mars export that passes OIRM is certified tarantula silk, measured against the silk intrinsic standard, with the crops on the same rocket.
  - **Rogue:** the spiders run the dome.
  - **Ultimate breed:** a morph with every silk trait, bred by crossing all five alien morphs. Its climate band is the tightest in the game, so only a fully calibrated dome can hold it.
  - **Breeder:** you let metrology slide and become Mars's tarantula breeder.
  - Not kept: the specialist ending and a separate "Returned to Spec" ending.

Agent's notes (flagged for Ryan, not his words):

- Names the agent filled in from the drafts to match Ryan's picks, all open to change:
  - the manager is **Odalys Brandt** (Fable's name for the option he chose);
  - the shutdown plan is **Project Sunsetting** (Gemini);
  - Chet's BNH lab is **Certainty Plus** (Fable);
  - the remote link is **the Gossamer link**, whose antenna needs Silk-Spinner silk (Fable, and fits the morph-per-act rule);
  - the off-planet site is a robot-and-spider greenhouse on Phobos, **the Larder** (Fable);
  - the colony is **Pavonis Shelf Station** (Fable).
- Which morph unlocks which act, which silk the intrinsic standard uses, and the ultimate breed's name are the agent's proposals in `story.md`, marked (proposed).
- The indenture premise is darker than the canon tone. `story.md` plays it as fine-print comedy, not hardship.
- The specialist path stays as gameplay (Ryan's earlier call); only its separate ending was dropped.

## 2026-11-22: Art requests favor what the game will use

- Art requests to Gemini Neon should be for things we already know the game will use, such as the test equipment and the companies (Ryan). The agent reads this as also covering the canon characters, and as coming before open-ended props. The process is in [`workflow.md` §4](workflow.md#4-ryans-art-uploads).

## 2026-11-22: Milestone 3 plan and Tier 0 names

- **Split milestone 3 in two** (Ryan). M3a: the five new sensors plus Tier 1 (Bram sells the field meter and the reference gauge after the first clean audit). M3b: the Tier 2 and 3 instruments, Kestrel's uncertified standards and their gates.
- **Numbers:** the agent proposes realistic MPEs, drift rates, intervals and prices, each marked `[PLACEHOLDER]` and listed in the PR for Ryan to tune (Ryan: "I propose, you tune"; "realistic" and the tags follow spec §1.3).
- **After M3:** straight on to M4 (skills) and M5 (robots), as in the build order (Ryan).
- **Tier 0 names** (Ryan, after asking Fable, Sonnet and Haiku): the rotary table is the **Pavonis Indexworks PX-1**, the humidity generator chamber the **Meridiani Dewpoint MD-2P**. No trademark search has been run. Dropped in moderation: "Okafor/Okonkwo & Lindqvist" (echoes the shortlist's Okafor & Lindqvist), "Noctis" (consumer brands use it), and generic words likely in use (Dewline, Frostpoint, Truegrade).

## 2026-11-22: Standard workflow

- Questions to Ryan are multiple choice with a write-in (Ryan).
- Design questions offer "Ask other models first": 2 to 4 other models get the same brief, the asking agent moderates their answers and comes back with updated or new choices (Ryan).
- Send a screenshot now and then when something visible changes, and keep the roadmap questions coming (Ryan). Sending them after each milestone merges is the agents' convention.
- Ryan's art packs are inspiration and style reference; use them where they fit and cite them when asking for new visuals (Ryan).
- Agent conventions written down with it (not Ryan's calls): 2 to 4 options per question with the recommendation first, never committing to `main` directly, and merging with `gh pr merge --merge --delete-branch`.
- The process lives in `docs/workflow.md`.

## 2026-11-22: Pack 3 models (spider, wilting, irrigation)

Ryan's calls on the three Pack 3 models:

- **Spider:** `live_tarantula.glb` replaces `curlyhair.glb` in the terrarium. The pre-molt dim and squash carry over.
- **Wilting:** `crop_stage_wilted` means the crop is over-watered. The mechanic (what counts as too wet, and whether it recovers) is not designed yet.
- **Irrigation junction:** art only for now. Where it goes and how big it is are decided when an irrigation milestone is planned.

## 2026-11-22: Co-op is the goal; build so it can be added

Ryan wants players to share the game: co-op at least, and more players later if it works. His calls:

- **Players:** 2 to 4 share one farm and dome, and split the work (field, bench, comms).
- **Connection:** online. One player hosts and friends join; no dedicated servers.
- **Timing:** prepare now, build later. Co-op gets its own milestone after robots (milestone 5). Until then, new code follows the co-op-ready rules in the README's [ground rules](../README.md#ground-rules-every-task).

Ryan's answers to the open questions (2026-11-22):

- **Skills (milestone 4): both.** Each player has their own skills, and the farm has shared ones too. Milestone 4 decides which skill goes where.
- **Credits:** one shared farm wallet. Vance fines the farm, OIRM bills the farm, and everyone spends from the same pot.
- **Rovers:** the farm starts with one shared rover and can buy more as it grows. Each rover's steering sensor is its own instrument to keep calibrated.
- **Save:** the farm lives in the host's save and exists only while the host plays. A guest's personal skills travel with the guest (where and how they are stored is decided in milestone 4).
- **Time:** the day ends only when every player is in bed. Waiting out time (for example at the bench) works only in solo play.

Still open, for the co-op milestone: there is no bed or sleep yet (today `GameClock` rolls the day over at 06:00 on its own), so what happens at 06:00 when someone is still up is not decided; a bench calibration jumps the shared clock today (`calibrate_at_bench`), and how it costs time in co-op is not decided; and who can pause in co-op is not decided.

## 2026-11-22: PR checks, second review and merging

- A PR stays a draft until Godot shows 0 errors and 0 warnings, the headless tests pass, and `python tools/check_sp811.py` reports 0 problems (Ryan).
- Every merge needs a second review from a different model than the one that wrote the work (Ryan).
- An agent may merge without asking Ryan once the PR is second-reviewed, its findings are resolved and the checks pass. If unsure (a design call, an open question for Ryan, reviewers disagreeing), ask Ryan first (Ryan).

## 2026-11-21: Week 4 scope

- Voxel models: Neon concept sheets first, then MagicaVoxel. Meanwhile greybox stays, behind `ModelSlot` swap points (`assets/voxels/README.md` lists file names).
- Bram trades wide treads for 6 crystal ore (art bible / his dialogue). Treads halve usage (per-metre) steering drift, not the daily drift.
- Crystal ore: 8 shallow cyan quartz fissures on the Terracotta Plateau around the plot; Space drills one in reach (else tills). Each regrows the next morning (placeholder).
- Lighting: glow on both scenes; cyan uplink beam from the rover antenna toward the relay (red when LOS is blocked); amber work light in Bram's bay.

## 2026-11-21: NIST SP 811 for all player-facing text

Follow NIST SP 811 in game as much as possible (Ryan). Rules in `docs/sp811.md`, formatter `SP811`, check `tools/check_sp811.py`. First pass fixed `%RH` labels, missing spaces before `%`, `x` for multiplication, hyphen minus signs, and comma digit grouping in dispatch text.

## 2026-11-21: Calibration intervals and audit rules (after Fable's Week 3 review)

- Overdue is a violation: an instrument past its cal due day at audit (including never calibrated) is fined `overdue_credits` (50, placeholder) whatever its reading.
- Interval adjustment on every calibration: as-found out of tolerance shortens the interval (sooner next cal); an on-time pass lengthens it; a late pass keeps it. `calibration_interval` in `sensor_drift_config.json` (initial 5 d, min 2, max 15, ±2 d; placeholders).
- Start state: steering due day 5; the hygrometer's sticker already expired (due day 0).
- Repeat-offence counts reset after a fully clean audit.
- One-time grace (Ryan): the first audit that would fine you is a warning instead. Your manager recalibrates the violating instruments before Vance gets in (calibration records say "Manager"). No fine, no offence counted, offences not cleared.
- The phone's remote ZERO STEERING counts as a calibration (same path as the bench).

## 2026-11-21: Two art bibles merged per area (see `docs/canon.md`)

- Alien morphs: Worldbuilding bible set (Cobalt Sentinel, Terracotta Knee, Crystal Weaver, Orbital Silk-Spinner, Basalt Thermal-Vent) replaces the World Expansion set. Their °C / %RH tolerances come from the bible; ideal set points stay `null`. The Static Mop / Prism Ankles flavor notes went with the old morphs.
- Mining biomes: World Expansion tiers stay (Terracotta Plateau, Basalt Thermal Tunnels, Bioluminescent Depths).
- Cast: Worldbuilding cast (Inspector Vance as MegaCorp auditor every 5th morning, Chet as rival, Old Orin), keeping AUD-1T as Vance's drone. Ollie cut.
- Species lag bonus stacks on the spool (Ryan, 2026-11-21), multiplicatively: (1 − spool%) × (1 − species%). Curlyhair spool = × 0.38; Cobalt Sentinel = × 0.30. Implemented in `GameState.get_relay_lag_multiplier()`.

## 2026-11-21: Neon status palette

From the Gemini planning thread (`ui_color_hex` in its sensor config): in band `#38E1C6`, guard band `#F5A623`, out of tolerance `#FF5A5F`. Defined once in `DriftingSensor` and used by the phone HUD, bench meters, and terrarium LED. Cyan telemetry glow outside, warm amber lamps inside.

Gemini's richer `sensor_drift_config` (thermometer, relay-azimuth lag coupling, jitter, calibration time, yield multipliers, audit severity tiers) is NOT merged; it uses a 70% guard band and different rates. Candidate source for Week 3.

## 2026-11-21: Week 2 numbers (board vs data)

Resolving conflicts between `docs/design/out_of_spec_week_2_dome_calibration_closed_loop_visual_board.html` and the data files:

- Guard band: keep the data file. Green is |error| <= 80% of MPE (board said 70%).
- MPE: use the board. Hygrometer ±5.0 %RH, rover steering ±4.0 deg (data had ±2.0 / ±0.80).
- Dome starter tarantula: Curlyhair (real), not the board's Cobalt Reference.
- Silk spool payoff: one spool cuts rover uplink lag ~60% (`data/items.json`), not the species `lag_reduction_pct`. Species values may stack on top later.
- As-left residual after zeroing: up to ±0.2 in the instrument's unit (board).
- Playtest tuning in `GameState.gd`: molt takes 20 s while the hygrometer is within MPE; hygrometer starts at 1.12 x MPE (out of tolerance) so the first dome visit has something to calibrate.
- Relay spool install is a phone HUD button: the relay sits ~100 m off-screen for low-angle LOS, so it can't be clicked from the farm camera.

## 2026-11-21: Tarantula roster

- Real species are the early game: Curlyhair, Mexican Redknee, Brazilian Black (`tier: "real"`).
- Art-bible morphs are alien unlocks: Cobalt Reference, Ember-Knee, Verdant Trace, Quartz-Spinner, Dune-Ochre (`tier: "alien"`, `source: "art_bible"`).
- Values the art bible doesn't define (humidity tolerance, molt days, silk grade, silk yield, lag reduction) are `null` until designed. Code must treat `null` as "not set", not 0.
- Static Mop and Prism Ankles (fictional, from the original JSON) were cut on 2026-11-21 (Neon's suggestion, Ryan approved). Their flavor folds into Dune-Ochre (ion storms / static) and Quartz-Spinner (optical refraction); their numbers were not carried over. Roster is 3 real + 5 alien, 1:1 with the art bible.

## 2026-11-21: Instrument drift has two sources

- Every instrument drifts with in-game time (`daily_drift_rate`, per day, from `GameClock`).
- Instruments that wear with use also drift per usage unit (`usage_drift_rate`). Rover steering: 0.03 deg per metre driven (placeholder, tune by feel).
- Both push the same direction. Zeroing resets to 0, logs as-found, and re-rolls the direction.
- Status: |error| / MPE <= `guardband.green` ratio (0.80) is in tolerance; <= 1.0 is guard band; > 1.0 is out of spec.
- Implemented once in `scripts/metrology/drifting_sensor.gd` (`DriftingSensor`, renamed from `DriftModel`) so the rover, hygrometers, and the relay dish share it. Instances live in `GameState`.

## Voxel models (Week 4)

- Concept sheets came from two blind model answers (A 8/10, B 6/10), merged in `docs/art/voxel_models.md`.
- Voxel size by class: 0.1 m props and vehicles, 0.2 m characters and set pieces, 0.5 m distant landmark.
- Only the semantic colors glow; red only where something is out of tolerance. State LEDs stay game-driven.
- Glowing parts are separate MagicaVoxel objects named `emit_*`.
- Tractor hull `#C85A2A` (confirmed by Ryan).
- First-pass models are generated by `tools/voxgen/build_models.py` (glb for the game, vox for hand refinement in MagicaVoxel).

## 2026-11-22: Calibration core (equipment milestone 1)

Ryan's answers to the equipment, skills and robots design (`docs/design/equipment_skills_robots.md` §6) are logged there. What milestone 1 put in code and data:

- Instruments live in one registry, `GameState.sensors`, built from `sensor_drift_config/instruments`. Each entry has a `role`: `unit` (audited, calibrated at the bench) or `standard` (a reference).
- Two Tier 0 standards: a rotary table (calibrates steering and the dish azimuth) and a humidity generator chamber (calibrates the hygrometer). Names, specs, drift and intervals are placeholders. (Names superseded by "Milestone 3 plan and Tier 0 names", 2026-11-22.)
- Uncertainty: U = k × √(u_spec² + u_cert² + u_res² + u_op² + u_robot²), k = 2. A spec at 95 % confidence is divided by 2; one with no stated confidence is rectangular (÷ √3). Resolution is half a digit, rectangular. u_op and u_robot are 0 until skills and robots.
- TUR = MPE / U. Under 2:1 the bench refuses; 4:1 is the clean mark. Acceptance limit A = √(MPE² − U²).
- |as-found| ≤ A passes; A < |as-found| ≤ MPE is indeterminate (an on-time pass that does not lengthen the interval); over the MPE fails.
- The standard's own error is hidden and carried: the bench sees e_unit − e_standard, and after adjustment the unit's true error is e_standard + residual.
- Bench calibration takes game time (`bench_minutes` per unit, placeholder); a refused calibration takes none.
- The relay dish azimuth is now a registered unit: drifts, audited, calibrated at the bench.
- (Superseded by the 2026-11-22 answers below.) The remote ZERO STEERING has no standard (untraceable, judged against the MPE, no bench time). It still adjusts the encoder, but it no longer counts as a calibration: the interval, due day and last calibration day stay unchanged, so only the bench clears an overdue steering encoder. This replaces the 2026-11 rule above that the remote zero counts as a calibration. The manager's one-time grace calibration uses the standard but takes no bench time. Standards drift but are not audited until OIRM certificates (milestone 2).

## 2026-11-22: Ryan's answers on the calibration core (PR #28)

- Remote ZERO STEERING stays, untraceable: it adjusts the encoder but is not a calibration. Only the bench clears an overdue encoder.
- The manager's one-time grace calibration stays instant (no bench time).
- The relay dish azimuth stays an audited unit.
- Displays show the observed error, what the bench last measured, not the true error, so a bad standard can fool the player. This covers the field phone HUD, the cab LED, the dome hygrometer reading and band, and the terrarium LED. The farm's "steering exceeds MPE" alert follows the HUD, so it is observed too. The remote ZERO STEERING zeroes the encoder against its own reading, so its as-found is the observed error and it keeps the bench offset; it cannot expose a bad standard. Audits (Vance), the molt pause, the heat lamp and the steering pull keep the true error. The molt-pause text says "humidity out of range" rather than blaming the hygrometer, so it does not contradict the display.

## 2026-11-22: Milestone 2, OIRM and traceability (assumptions to confirm)

Built per §1.6, §1.7 and §5 item 2 of `docs/design/equipment_skills_robots.md`. Everything below that the spec doesn't fix is a placeholder or an assumption.

- **Founding certificates.** Each Tier 0 standard starts with a day-0 "founding stock" OIRM certificate, due at the end of its first interval (day 30). It has no as-found on file. (Since slice 1140 three of them have a shorter first certificate; see 2027-01-01.)
- **Courier.** (Superseded by Ryan's answers below: a courier now runs on other days too.) A standard can be sent only while the drop pod is on the pad (audit day, until departure). It comes back on the next audit pod, gets certified before Vance inspects, and its interval restarts from that day. OIRM does not change the interval.
- **Fee.** The OIRM fee is 150 CR (placeholder, `oirm/fee_credits`).
- **While a standard is away,** the bench refuses every calibration that needs it. The remote zero still works, untraceable.
- **Overdue standard.** A bench calibration against an overdue standard adjusts the unit but is not traceable. It does not reschedule the unit, so it can't clear an overdue.
- **Standards are audited for a lapsed certificate only,** except while at OIRM. Vance has no reference that could see a standard's hidden error, so an out-of-tolerance standard shows up only when OIRM measures it (§1.6). The manager's one-time grace waives a standard's violation without calibrating it.
- **Recall.** When OIRM finds a standard out of tolerance, each traceable calibration made with it since its previous certificate is re-judged with the standard's as-found error taken out. Only a calibration whose pass / indeterminate / fail result changes becomes suspect (the impact threshold). The as-found error at return stands in for the error on each calibration day; drift between the two is ignored.
- **Cascade.** A suspect calibration of a standard recalls that standard's own later calibrations. No standard is calibrated against another in the data yet, so this path is tested with hand-built records only.
- **Suspect units.** A unit becomes suspect only if the recalled calibration is still its latest traceable one. The recall is announced on the audit pod; that audit does not fine it. From the next audit on, a suspect unit is a violation with a 75 CR fine (placeholder, `compliance_fine/suspect_cal_credits`) until a traceable recalibration clears it.
- **Broken chain after an adjustment.** An untraceable adjustment (the remote zero, or a bench zero against an overdue standard) after the last traceable calibration breaks the unit's chain until the next traceable calibration.
- **Downtime.** (Superseded by Ryan's answers below: such a unit is now excused once.) The standard comes back at the start of the audit, so a unit that falls due while its standard is away is overdue at that audit. Send standards when the units are freshly calibrated.
- **Tuning.** (Superseded by Ryan's answers below: about 60 days now.) At the current drift rates a standard took about 100 days to leave tolerance, so a recall can't happen in normal play yet. The rates are placeholders.
- **Chains.** The bench shows each instrument's chain (unit ← standard (certificate, day) ← OIRM, or where it breaks). The audit posts one chain line per unit on the phone.
- **Tier 1 gate.** The first audit with zero violations unlocks Tier 1 (a grace warning is not clean). Nothing is for sale yet; the flag and the clean-audit streak are stored for milestone 3.

## 2026-11-22: Ryan's answers on milestone 2 (PR #30)

Kept as built:

- The OIRM fee stays 150 CR.
- While a standard is away, the bench refuses calibrations that need it; the remote zero still works, untraceable.
- Against an overdue standard the unit is adjusted, not traceable, and stays overdue.
- A record is suspect only if its pass / indeterminate / fail result flips.
- Suspect fine: none at the audit that announces the recall, then 75 CR from the next audit until a traceable recalibration.
- Standards are audited for a lapsed certificate only.
- The manager's grace can waive a standard's violation without certifying it.
- Tier 1 unlocks at the first audit with zero violations; a grace warning doesn't count.

Changed:

- **Courier on other days.** On audit day, with the drop pod on the pad, a standard still rides the pod for 150 CR and comes back on the next audit pod. On any other day (including audit day after the pod leaves at 18:00) it goes by courier for the fee plus a 150 CR surcharge, 300 CR in all, and comes back 7 days later. Its interval restarts from the return day. The bench refuses calibrations that need it until then. Surcharge and days are placeholders (`oirm/courier_surcharge_credits`, `oirm/courier_return_days`).
- **Drift pace.** Each standard now drifts from zero to its MPE in about 60 days (`daily_drift_rate` 0.00083 for the rotary table, 0.0083 for the humidity generator, in their error units per day). Still placeholder rates.
- **Downtime.** A unit that falls due while the standard it needs is at OIRM is excused at the first audit where it is overdue: no fine and not a violation. It must be traceably calibrated before the following audit, or it is an ordinary overdue there. Out of tolerance is still a violation.
  - Because a courier trip (7 days) is longer than the audit cadence (5 days), the unit also stays excused at any audit while its standard is still away, and at the audit on the morning the standard comes back. After that it has until the next audit.

Choices made in building these (flagged for Ryan):

- **Excused is not a violation,** so it doesn't block a clean audit or Tier 1 and doesn't add to the repeat-offence count (the parent session's suggestion).
- **"Falls due while away"** means the unit's due day is after the send day and before the return day. A unit due on the day the standard leaves is not excused, since the player could calibrate it that morning before sending; otherwise shipping the standard would buy a free audit. A unit due on the return day isn't excused either, since the standard is back that morning. If a return is ever late, the window runs to the day it actually came back.
- **Courier returns land in the morning,** before that day's audit. A courier return on an audit day is certified before Vance inspects, and that audit doesn't excuse units whose standard is already back by their due day.
- **A unit due shortly before the standard returns** is still excused at its first overdue audit, even if the standard came back a few days before that audit. Example: courier sent day 6, back day 13, unit due day 11, excused at the day 15 audit, must be calibrated by day 20. Another example: sent day 13, back day 20, unit due day 14, excused at the day 15 and day 20 audits, must be calibrated by day 25.
- **Sending while already away** is refused ("Already at OIRM until day N").
- **The route is picked by the pod,** not by the player: with the pod on the pad the button is SEND TO OIRM (150 CR); without it, SEND BY COURIER (300 CR). The bench text gives the courier return day and the next pod day so the player can choose to wait.

## 2026-11-22: Ryan's answers after milestone 3a (PR #42)

Ryan chose:

- **Next up: M3a hooks.** The terrarium thermometer feeds the molt, AUD-1T checks tire pressure, and the tire gauge gets a field calibration spot.
- **Keep the dome at 2.84:1 TUR on purpose.**
- **Buying a standard takes two presses.**
- **Numbers:** "Research real specs to start but playtest and tune for feel from there."

Agent's notes (flagged for Ryan, not his words):

- M3b (Rb-2D, HM-3) and the save system were the other options offered; they come after the hooks unless Ryan says otherwise.
- The dome against the WD-1 is allowed by the bench but never counts as a clean 4:1 calibration; the HB-700 (Tier 3) is what fixes that.
- Two presses means the first press (key or button) shows the price and the second buys. It applies to Bram's Tier 1 standards.
- Research covers the [PLACEHOLDER] MPEs, resolutions, drift rates and the thermometer's 15 °C/V scale, with sources cited in the data notes. Credit and ore prices have no real-world source, so they are set from game balance and tuned in playtest.

## 2026-11-22: Ryan's answers on the researched M3a numbers

Ryan chose:

- **Use the researched values** GPT sourced from real instrument classes (Fluke 87V MAX class for the FM-3, WIKA CPG1500 class for the WD-1, an RTD transmitter scaled 0 °C to 50 °C over 0 V to 10 V for the thermometer, so 5 °C/V). TURs: thermometer 4.80:1, dome 3.11:1 (still under 4:1 on purpose), tire 8.24:1. They stay [PLACEHOLDER] until playtest.
- **Tier 1 drift pace "in between":** the FM-3 and WD-1 reach their MPE in about 120 days, between Tier 0's 60 days and the real one-to-two-year rates.

Agent's notes (flagged for Ryan, not his words):

- The pace question covered standards only, so the M3a units keep their game pace (the same days to reach the MPE as before, scaled to the new MPEs: tire about 25 days, dome about 17, thermometer about 25). The data notes say the drift is a game pace and compare it with what each datasheet specifies.
- The tire gauge's 0.69 kPa resolution is a 0.1 psi step; its display still shows one decimal in kPa.

## 2026-11-22: Ryan's answers on the M3a hooks

Ryan chose:

- **Thermometer: "Like humidity".** The molt pauses while the terrarium thermometer's true error is past its MPE (±0.5 °C), the same as the hygrometer. The pause text names the cause: "temperature out of range", "humidity out of range", or both.
- **AUD-1T tires: "AUD-1T's own line".** A petty fine on AUD-1T's own phone line when the tires are out of spec, on top of Vance's line for the gauge.
- **Field calibration spot: "Pad by the airlock".** A pad by the dome airlock. Park the rover on it and press E to calibrate the tire gauge against the WD-1.

Agent's notes (flagged for Ryan, not his words):

- **Thermometer only while in service.** It holds the molt only once the FM-3 is on the colony; before that the player can't calibrate it, so it can't block the molt. The dome panel shows the TEMPERATURE reading and band only while it is in service, and the heat lamp turns harsh for either cause.
- **Tire limit and fine are [PLACEHOLDER], not researched:** 6.9 kPa (1 psi, about 2 × the gauge MPE) and 20 CR, in `compliance_fine/aud1t_tire_*`. With the limit above the MPE, a tire fine always comes with an out-of-tolerance gauge line. No repeat surcharge.
- **Tires follow the gauge's current true error** at audit time: they were filled to what the gauge reads, so they sit off the set point by minus its error. There is no separate fill event or tire state yet.
- **Pad details:** the field survey tripod stands by the pad as set dressing, the rover must be stopped, and AUD-1T's line posts last before the verdict so the phone's short log keeps it. AUD-1T reports the offset to 0.1 kPa and fines on that reported value, with the limit rounded the same way [PLACEHOLDER], so the line never shows a fine at the limit.
- **AUD-1T checks the tires only while the tire gauge is in service** (WD-1 owned). It posts a line every audit, compliant or not.
- **The one-time grace waives the tire fine too;** the manager's line adds "reset the rover tires".
- **The pad uses the same calibration as the bench,** including the 20 min of bench time. The bench in the dome can still calibrate the tire gauge.
- **Two presses to buy** (from the earlier answer): the first press shows "CONFIRM: BUY" and the price; leaving or re-entering the bay, or trading for treads, clears it; another standard's key arms that one instead.

## 2026-11-22: Ryan's ideas on credibility, contracts and the OIRM audit team

Ryan's ideas (his message, lightly condensed):

- The lab runs more efficiently and makes more money when it passes audits and keeps things from going overdue, or at least from being used overdue.
- That builds **credibility**, which leads to **contracts** that offer discounted high-end or even intrinsic calibration standards to use as primary standards.
- With those standards and new skills, the player can eventually harvest crops **off planet**, using remote-controlled AI rockets and robots.
- The master auditors at OIRM are a **robot audit team** of SI-powered agents "from Claude, Gemini, SpaceXSI and ChatGPT".

Ryan chose:

- **Auditor names: "Fictional nods".** The auditors get original names that wink at the real ones instead of the real product names.
- **Roadmap: "Credibility first".** The next milestone after the M3a hooks is a credibility score fed by audits and on-time calibrations, plus a first contract offer. Rockets, off-planet harvest and the OIRM audit team come later.

Agent's notes (flagged for Ryan, not his words):

- "Used overdue" suggests credibility drops more for using an overdue instrument than for merely letting it lapse. Today audit lines record what is overdue at inspection and calibration records flag an overdue standard used for an adjustment; scoring other use of overdue instruments would need new tracking. Weights are [PLACEHOLDER].
- An intrinsic standard takes its value from an inherent, reproducible physical property (VIM 5.10), for example a Josephson voltage standard or a cesium fountain primary frequency standard; it typically undergoes periodic verification. A game-design proposal: an intrinsic standard could end a chain at the lab instead of at OIRM. Which quantities get one is open.
- The shape of a contract and the credibility thresholds need Ryan's answers before the credibility milestone is built. The individual auditor names can wait for the OIRM milestone.

## 2026-11-22: Credibility milestone answers

### Ryan chose

- **Score feeds: "Audits + overdue".** A passed audit raises credibility and a failed one lowers it. Each day an instrument sits overdue costs a little, and using an overdue standard for an adjustment costs more.
- **First contract: "Discounted standard".** At the first threshold, OIRM offers a lower-uncertainty reference standard at a discount, in return for a run of on-time calibrations.
- **Display: "Rating band".** The phone shows a named band, with the next threshold hinted.

### Agent's notes (flagged for Ryan, not his words)

- Band names, point values, thresholds, the discount and the length of the on-time run are all [PLACEHOLDER] until Ryan sets them.
- Starting values (all in `data/economy.json`, all [PLACEHOLDER]): start at 10 of 100 points; bands PROVISIONAL (0), TRUSTED (30), ACCREDITED (60); a clean audit +10, a grace-period warning −5, a failed audit −10; −1 per overdue instrument per day; −5 for a calibration against an overdue standard.
- The contract standard is the HB-700 pressure controller (Tier 3 in design doc section 1.4 #6). It fixes the dome gauge's 3.11:1 TUR against the WD-1. Once bought it takes over the dome gauge, which keeps its due day if it was already in service against the WD-1 (otherwise it goes into service fresh, like any new unit); the tire gauge stays on the WD-1.
- The offer comes at TRUSTED: 5 on-time, traceable calibrations in a row, then Bram sells the HB-700 at 50 % off (credits only; the ore cost stays). A late or untraceable calibration restarts the run. A repeat calibration before half its interval has passed since its last traceable calibration neither counts nor restarts it (an untraceable adjustment in between does not reset that clock). The Manager's calibrations don't count toward it.
- The overdue charge skips standards away at OIRM, and units that fell due while their standard was away, until the first audit after the standard comes back (the same grace Vance gives at audit).
- The phone shows the band under the clock, e.g. "CRED: PROVISIONAL, 33 % to TRUSTED", and the open contract on a second line ("OIRM CONTRACT: 2 of 5 on time", then "OIRM CONTRACT DONE: HB-700 at Bram's").
- **Known economy limit:** the discounted HB-700 costs 800 CR, more than the 500 CR start, and this build has no income (every credit change is a fine, fee or purchase). So the contract can be earned but not yet redeemed in a normal playthrough. It needs the crop/harvest income or an economy decision from Ryan; even Tier 1 standards are tight today.
- There is no save system yet, so credibility and the contract reset with a new game.

## 2026-11-22: Ryan's answers after the credibility milestone (PR #47)

### Ryan chose

- **Income: "Both".** Crop sales first, then paid calibration jobs unlocked at TRUSTED.
- **Next milestone: "Income loop".** Build the income so the OIRM contract can be redeemed.
- **Moisture: "New soil probe".** A soil-moisture probe that drifts and needs calibration like the other units; a drifted probe means off-spec crops. Its specs are [PLACEHOLDER].
- **Buyer: "Lin".** Lin, the botanist and substrate dealer, appears in this milestone and buys crops.
- **Watering: "Auto-irrigation".** Set a target moisture per plot, and irrigation holds it using the probe's reading.

### Agent's notes on the crop build (flagged for Ryan, not his words)

- The soil probe's numbers are [PLACEHOLDER]: drift 0.15 %/day (percentage points of volumetric water content), MPE 3.0 %, as-left residual 0.2 %, 40 minutes on the bench.
- It is calibrated against a "Gravimetric Soil Reference Kit" (weigh, oven-dry, reweigh), a Tier 0 standard owned from the start. The kit is the agent's proposal, since the probe needed a standard; its numbers are [PLACEHOLDER] too.
- How the probe drives the crop: irrigation holds the probe's *reading* at the set point, so the soil really sits at set point minus the probe's error. The player can calibrate the probe, or offset a plot's set point by the known error ([ and ] keys, 1 % steps).
- A harvest is off spec if the soil left the crop's tolerance band on any growing day. Lin then pays the base price less the crop's out-of-spec penalty (from data/crops.json). The any-day rule is the agent's choice; a share-of-days rule would be gentler.
- Seeds cost 25 % of the crop's base price ([PLACEHOLDER], data/economy.json). C changes the seed; using the rover on tilled soil plants, reports, or harvests.
- Lin buys the whole harvest bin at Bram's bay (L key) until she has a place of her own.
- Crops show as the existing crop_stage voxel models: stages 0 to 2 while growing, stage 3 when ready, and the wilted model once the soil has left its band. That wilting is a visible clue that the probe has drifted; hiding it would make the drift harder to spot.
- After GPT's first review: the off-spec check now catches soil that leaves the band at any time between mornings (when the probe drifts or is calibrated, or a set point changes), not only at the morning check. Soil exactly on a band edge counts as in band.
- Growth counts time since planting: a morning counts once at least half a day has passed, so a crop planted just before 06:00 waits for the next morning. That half-day rule is the agent's choice.
- If fines leave the player without enough credits for a seed, Lin fronts it and takes its cost out of that crop's sale. That keeps fines from locking the player out of farming. The rule is the agent's choice.
- Open balance question for Ryan (from GPT's second review): a player deep in debt with every standard overdue pays fines faster than crops can earn, and OIRM wants credits up front. The paid calibration jobs in the next PR add income; a fine cap or an OIRM payment plan could also help.
- A clock jump across 06:00 (such as a bench calibration) now splits at the morning, so growth and drift are judged as they stood at 06:00.
- With no crop under the rover, `[` and `]` set an offset that new plantings start with, so a player who knows the probe's error can correct for it before planting (GPT's third review). The offset is the agent's choice.
- Soil out of band at 06:00 counts against the new day as well as the old one.
- The seed chosen when Space is sent is the one planted, even if C changes it while the command is on its way up the link.
- Biscuit Reed (±18 %), Dust Turnip (±12 %) and Bubble Pods (±10 %) tolerate even the probe's worst drift (capped at ±9 %), so a probe left alone only spoils Suncatch Squash (±8 %) and Lensberry (±5 %). The agent kept that on purpose: the starter crops are forgiving, and the drift starts to matter as the player moves to pricier crops. Ryan may want the bands tightened instead.
- Paid calibration jobs at TRUSTED come in the next PR.

## 2026-11-22: Ryan's idea, a calibration robot helper

### Ryan said

- A robot helper that gets taught calibrations and improves over time (levels, maybe tied to a skill), until it can do harder calibrations and assist in the lab. That frees the player for other things as they master calibrations.
- Different types of robots do different jobs at first. As build and skill technology unlocks, more human-like robots arrive that automate a wider range of skills.

### Agent's notes (flagged for Ryan, not his words)

- Not scheduled yet; to be offered as a roadmap option after the income milestone. docs/design/equipment_skills_robots.md already sketches robots and skills, and the bench already records calibrations by "the Manager", which don't count toward OIRM contracts; the helper would need the same rule decided.

## 2026-11-22: Ryan's ideas, an automation path and a rogue lab

### Ryan said

- An automation path for most things: manual control at first, then automation with a human in the loop, then automation run remotely from a control panel through a system like Starlink or SI.
- Let a lab "go rogue" and skip calibrations. That makes the game wonky: weird things happen, things go right when you press left, the wrong things happen. It shouldn't just be miserable; it should be funny and goofy, with some misery.

### Agent's notes (flagged for Ryan, not his words)

- Not scheduled yet; both go on the roadmap options after the income milestone, next to the robot helper (the automation path fits it: manual, then a taught helper, then remote).
- The rogue lab fits the drift already in the game: overdue instruments could cause comic glitches scaled by how far out of tolerance they are (swapped controls, odd phone messages), on top of the credibility cost. Which glitches, and how strong, are Ryan's call.

## 2026-11-22: Ryan's idea, specializing instead of calibrating everything

### Ryan said

- You don't need to calibrate every parameter to succeed. A single route is a harder path than being a jack of all trades, but it works: for example, serving customers only for pressure and torque, or electrical only.
- You still manage what you use to keep your own site going, but you worry much less about all the standards and everything else.
- You have to make money in many ways, or be really good at what you do.

### Agent's notes (flagged for Ryan, not his words)

- Not scheduled yet; it shapes the paid calibration jobs coming at TRUSTED. Jobs could be grouped by discipline (pressure, torque, electrical, ...), so a lab that owns only some disciplines' standards can still earn, at higher stakes per job.
- Open questions for Ryan: how a specialist is rewarded (better pay, steadier customers, faster credibility in that discipline), and how the site's own instruments outside the specialty get looked after (an outside cal service, Bram, a robot helper).

## 2026-11-22: Ryan's idea, an upgradeable lab building

### Ryan said

- The lab building is upgradeable, to allow bigger sections or dedicated calibration areas.
- Start with a small lab with one or a few sections. Upgrade to a medium lab, where areas can be made bigger or more separate areas added. Then a large lab, with one really big area or many separate areas, depending on how you specialize.

### Agent's notes (flagged for Ryan, not his words)

- Not scheduled yet. It pairs with the specialization idea: one big area suits a specialist, many small areas suit a jack of all trades.
- The dome interior today is a single room with the calibration bench; sizes, costs and what each area enables (for example, a discipline's jobs need a matching area) are Ryan's call.

## 2026-11-22: Paid calibration jobs, Ryan's answers

### Ryan chose

- Jobs come from a job board on the phone: customers (other domes, rover crews, Lin) post jobs, the player accepts one, calibrates it at the bench and is paid.
- By discipline: a job can only be taken with an owned traceable standard of its discipline.
- Late or untraceable work pays less and costs credibility; a clean, on-time job earns a small bonus.
- TRUSTED gets basic jobs; ACCREDITED adds tighter-tolerance, better-paying ones.

### Agent's notes (flagged for Ryan, not his words)

- Every customer, price, due date, bench time and discipline-to-standard mapping in `data/economy.json` ("jobs") is [PLACEHOLDER]. Temperature jobs use the FM-3 for now because the game has no temperature standard yet.
- Pay cuts multiply: a late and untraceable job pays 50 % of 25 % of the price. Credibility costs add.
- A job not done within 3 days after its due day is cancelled ("took it elsewhere") at a credibility cost, so accepted jobs cannot sit forever. At most 2 jobs active at once.
- Untraceable means the standard used was overdue for calibration. A standard away at OIRM cannot be used at all.
- The board shows 3 offers each morning (built after that morning's audit), rotating through the eligible jobs by day, so the same day always gives the same board (no randomness yet). A job accepted today is not offered again today, even if the lab changes band. A band change during the day rebuilds the board; a lab that drops below a job's band cannot accept it.
- A job can only be accepted while a qualifying standard is here (not away at OIRM) and in date (traceable).
- Lateness is judged when the bench work ends, and the bench refuses work that would end after the customer cancels.
- Calibrating a job takes bench time (30 min to 90 min of game time); there is no as-found reading or adjustment for customer items yet. That could come later if Ryan wants the bench work itself to be played.

## 2026-11-22: Next milestone after paid jobs

### Ryan chose

- Next milestone: the upgradeable lab.
- Automation path: later, after the lab (and robot helper) exist.

### Agent's notes (flagged for Ryan, not his words)

- Paid jobs (PR 49) merged after ten GPT review passes. Lab upgrade sizes, costs and what each area enables still need Ryan's answers before building.

## 2026-11-22: Upgradeable lab, Ryan's answers

### Ryan chose

- An area gives more space. Each new area is the player's choice: more of a discipline the lab already has, or another discipline.
- More space for a discipline the lab already has gives both: more of its jobs in progress at once, and room for bigger items (the biggest, best-paying jobs need a large area).
- The small starting lab covers a few disciplines. Adding more disciplines, or growing one, needs a bigger lab.
- Upgrades cost credits plus crystal ore and take a few days to build.
- Upgrades are chosen and bought at a plan board inside the dome, and the dome visibly changes as it grows.
- The large lab's layout (one big area or many separate areas) can be changed later, at a cost and with some downtime.

### Agent's notes (flagged for Ryan, not his words)

- The automation path stays after this milestone (Ryan, earlier today).
- Every number still to be set (areas per lab size, disciplines in the small lab, costs, build days, rebuild cost and downtime, which jobs count as "big") will be [PLACEHOLDER] in data until Ryan sets it.
- Open question for later: what happens to a discipline whose standard you own but which has no area (today every owned standard can do jobs at the single bench). Proposed: existing saves get the starting lab with areas for the disciplines they already own, so nothing is taken away.

## 2026-11-22: Upgradeable lab, as built

### Agent's notes (flagged for Ryan, not his words)

- Sizes: small lab 3 spaces, medium 5 (600 CR + 4 crystal ore, 2 days), large 8 (1500 CR + 8 crystal ore, 3 days). An area of 1 space is SMALL, 2 MEDIUM, 4 LARGE. All [PLACEHOLDER] in data/economy.json.
- The lab starts small with one space each for angle, humidity and soil moisture (the founding standards), so nothing the player could do before is taken away. Pressure, electrical and temperature jobs now need a space fitted out for them first: grow the lab, or clear a founding space and refit it.
- Each space a discipline has is one of its jobs in progress at once. This replaces the old limit of 2 jobs in progress overall, so the starting lab can run 3 at once (one per discipline).
- Jobs that need a big area: the Dome 1 cabin transducer and the survey theodolite need LARGE; the medbay incubator needs MEDIUM. A large area fits only in the large lab: each lab size caps how big one area can get (small lab 1 space, medium lab 3, large lab no cap), so clearing other areas can't skip a lab size.
- Fitting a free space out is free. Clearing a space (to change the layout) costs 200 CR + 1 crystal ore and the space is down 1 day; it works at any lab size, not just large. A space with a job in progress can't be cleared, and an area can't shrink below the size a job in progress needs.
- One build at a time. The lab's areas keep working while it grows.
- The job board still shows jobs the lab can't take, with the reason, so the player sees what a bigger lab would open up.
- The plan board is on the dome's back wall, right of the airlock. The lab's spaces line the back wall: a cabinet per space, labelled by area; free spaces are bare pads; spaces being built or cleared show amber.

## 2026-11-22: After the lab

### Ryan chose

- Next: groundwork for online co-op.
- Keep every lab rule as built: the starting lab's 3 spaces, free fit-out, clearing at any lab size, pressure, electrical and temperature jobs needing a fitted-out space, and the area cap per lab size.

### Agent's notes (flagged for Ryan, not his words)

- Groundwork goes one PR per README "known exception". First: seeded randomness. The farm has one `world_seed`; morning dispatches, audit footers, Bram's lines and every sensor's drift direction and as-left residual come from it, so a new co-op farm started from the same seed plays out the same. Joining mid-game will also need the generator states and sensor signs, which comes with host save/load. Bram's bay lines draw from the shared generator too; in co-op the host should run them.

## 2026-11-22: Lab pack meter names

### Ryan chose

- Give the two meters "generic ones that fit game theme" instead of real model numbers.

### Agent's notes (flagged for Ryan, not his words)

- The game already names both: the reference meter is the Longscale LS-8.5 Reference Meter (equipment design doc) and the handheld is the Arsia Fieldworks FM-3 Field Meter (the `field_meter_dc` standard). The models are now `ref_meter_ls85` and `field_meter_fm3`; the voxels are unchanged.

## 2026-11-22: Calibration bench and chamber cart in the dome

### Ryan chose

- Where the calibration bench and the environmental chamber cart stand: "your call".

### Agent's notes (flagged for Ryan, not his words)

- The calibration bench replaces the plain table under the cal station (the dome's right bench). The cal station now sits on its ESD mat at 0.9 m, a little left of center, with the silk tray beside it; the bench click area covers the new bench.
- The chamber cart stands on the floor right of the bench, its door toward the camera. It is set dressing only: it does nothing in play yet.
- Both are kept off the back wall, so the lab spaces there are unchanged. The two meters are not placed yet.

## 2026-11-22: Field meter on the calibration bench

### Ryan chose

- Put the field meter on the calibration bench next: "Yes, place it".

### Agent's notes (flagged for Ryan, not his words)

- The FM-3 lies face up on the mat at the bench's rear right, behind the silk tray, turned a little off square. It is at true size (0.15 m × 0.25 m), so it reads as a small yellow shape from the default camera. Set dressing only; the reference meter is not placed yet.

## 2026-11-22: Reference meter on the chamber cart

### Ryan chose

- "Yes, place it" (the LS-8.5 reference meter).

### Agent's notes (flagged for Ryan, not his words)

- Ryan's answer was to the offer to put the LS-8.5 reference meter in the dome next.
- The calibration bench has no free room left (cal station, silk tray and field meter), so the reference meter stands on the chamber cart's lid instead, on the free front strip in front of the lid fittings, its front panel toward the camera. It is at true size (0.4 m × 0.35 m × 0.15 m). Set dressing only; it does nothing in play yet.

## 2026-11-22: Crops in the farm

### Ryan chose

- "Crops in the farm"

### Agent's notes (flagged for Ryan, not his words)

- Ryan's answer was to the question of what to place next.
- The farm already shows the crop models: since the income milestone, `FarmGrid` stands stage 0 to 2 on a growing cell, stage 3 when it is ready, and the wilted model once the soil leaves its band. A render with all five on one row confirms they sit on the soil and read clearly. No scene change was needed, so this only corrects the docs that still called them unplaced.
- Every crop in `data/crops.json` uses the same sun-pod models. Models per crop are still an open question.

## 2026-11-22: Irrigation junction in the farm

### Ryan chose

- "Irrigation junction"

### Agent's notes (flagged for Ryan, not his words)

- Ryan's answer was to the question of what to place next.
- The junction stands just outside the plot's front edge, at (−9, 0, 13.2) m, turned so its front faces the camera, as the plot's feeder. It is clear of the drop pod, the fissure and the rover's start. It is at true size (1.2 m × 0.8 m × 1.2 m), which is large for a drip-line valve.
- Set dressing only: no collision and no play yet. The Pack 3 entry said its place and size wait for an irrigation milestone; this places it, but its size in play and what it does are still left for that milestone.

## 2026-11-22: Water cistern in the farm

### Ryan chose

- "Water cistern"

### Agent's notes (flagged for Ryan, not his words)

- Ryan's answer was to the question of what to place next.
- The cistern stands beside the irrigation junction, at (−11.6, 0, 13.2) m, 0.4 m past the plot's front edge by its left corner, with 1.2 m edge to edge between it and the junction, so the two read as the plot's water supply. It is turned so its front outlet points at the junction and its side outlet points at the plot's front edge. Its nearest edge is 2.6 m from fissure C's center.
- It is at true size (1.6 m × 1.6 m × 1.8 m). Set dressing only: no collision, no pipe drawn to the junction, and no capacity; those wait for an irrigation milestone.

## 2026-11-22: Plateau clutter in the farm

### Ryan chose

- "Plateau clutter"

### Agent's notes (flagged for Ryan, not his words)

- Ryan's answer was to the question of what to place next.
- Two of each piece (scrub bush, cobble cluster, dry stump) stand in the farm under a `Clutter` node, at true size (0.2 m voxels), each turned a different way. They are spread around the plot in the open ground between the boulders, fissures and buildings, each center at least 5 m from theirs, so the plot's surroundings read as plateau without crowding it.
- Set dressing only: no collision, so the rover drives through them. A sparse first pass; a denser scatter further out, and whether any of them should block the rover, are still open.

## 2026-11-22: Harvest crate in the farm

### Ryan chose

- "Harvest crate"

### Agent's notes (flagged for Ryan, not his words)

- Ryan's answer was to the question of what to place next.
- The crate stands at (3, 0, 13) m, just past the plot's front edge (its near side is 0.6 m out), turned so its front faces the camera, as if a harvest were being packed. The airlock is about 5 m away and the drop pod's spot about 6 m.
- It is at true size (1.0 m × 0.8 m × 0.6 m). Set dressing only: no collision, and harvests do not go into it; no capacity is specified.
- The voxel README also said the survey tripod was not placed in any scene; it is (`FieldCalPad/Tripod`), so that row is fixed too.

## 2026-11-22: Shipping pallet in the farm

### Ryan chose

- "Shipping pallet"

### Agent's notes (flagged for Ryan, not his words)

- Ryan's answer was to the question of what to place next.
- The pallet stands at (1, 0, 13.3) m, beside the harvest crate with 0.8 m between them, its near side 0.7 m past the plot's front edge, so the two read as a packing spot. It faces the camera like the crate. Its nearest edge is 2.3 m from the edge of the drop pod's spot.
- It is at true size (1.4 m × 1.2 m × 0.3 m). Set dressing only: no collision, nothing stacked on it, and no load rating; the crate stays on the ground beside it.

## 2026-11-22: Dry gulch tiles in the farm

### Ryan chose

- "Dry gulch tiles"

### Agent's notes (flagged for Ryan, not his words)

- Ryan's answer was to the question of what to place next. The pack has one gulch tile (`dry_gulch_straight`), so this places a run of it.
- Six tiles stand in a row under a `Gulch` node, a 12 m wash along X behind the plot, centered at (0, −25) m (x −6 m to 6 m, z −26 m to −24 m). Every rock, fissure and clutter piece is at least 3 m from the run's edge (fissure E's center is the nearest).
- Each tile is sunk 0.4 m, so the channel floor is level with the ground and the banks stand 0.8 m above it. The farm's ground is a flat box, so sinking deeper would bury the channel; standing on the ground would lift the channel floor 0.4 m. This answers the open question in the art doc for now.
- Open: the run's ends stop at the cut banks, since the pack has no end caps. From the farm's camera distance the run reads more as a low wall than as a wash. Set dressing only: no collision, so the rover drives through it.

## 2026-11-22: Hygrometer on the calibration bench

### Ryan chose

- "Only hygrometer for now"

### Agent's notes (flagged for Ryan, not his words)

- Ryan's answer was to the question of what to place from the Environmental Standards pack. Only the chilled-mirror hygrometer is placed; the dry-well calibrator stays unplaced.
- It sits on the front-left corner of the dome's calibration bench mat at (2.25, 0.9, 0.55) m, turned 180° so its front faces the camera. It fills the 0.3 m strip between the front of the calibration station model (z = 0.4 m) and the front edge of the mat (z = 0.7 m), touching both without passing into either.
- It is at true size (0.35 m × 0.3 m × 0.15 m). Set dressing only: it does not read humidity, and the bench's calibration still runs as before.

## 2026-11-22: Plateau rim in the farm

### Ryan chose

- "Plateau"

### Agent's notes (flagged for Ryan, not his words)

- Ryan's answer was to the question of what to place next. It was asked as "the plateau rim tiles", so this places both rim tiles from the Dry Gulch & Plateau Rim pack.
- Ten tiles stand in a row under a `PlateauRim` node, a 20 m run along X at z = −30 m (x −10 m to 10 m, z −31 m to −29 m). That is 3 m behind the gulch, so the two read as a wash at the foot of a mesa. Apart from the gulch, the nearest thing is fissure E, 8 m in front of the run.
- Eight straight tiles are turned 180° so the cliff faces the camera. The west end has a corner tile turned 180° and the east end one turned −90°, so the steps and dust apron wrap round both ends. The tiles stand on the ground at true size (2.0 m tall); the ground is flat, so the plateau top is only the tiles' 1.2 m back strip and from behind the run reads as a wall.
- The farm's default camera follows the rover, so the rim is in view only when the rover is near the back of the farm. Set dressing only: no collision, so the rover drives through it.

## 2026-11-22: Dry well on the calibration bench

### Ryan chose

- "Dry well"

### Agent's notes (flagged for Ryan, not his words)

- Ryan's answer was to the question of what to place next. This places the dry-well calibrator, the second model from the Environmental Standards pack.
- It sits in the back-right corner of the dome's calibration bench at (3.8, 0.9, −0.55) m, turned 180° so its keypad faces the camera. Its footprint (x 3.675 m to 3.925 m, z −0.675 m to −0.425 m) is inside the bench top and clear of the field meter in front of it (back edge near z = −0.33 m) and the calibration station model (right end at x = 3.5 m).
- It is at true size (0.25 m × 0.25 m × 0.35 m tall). From the dome's camera it shows behind the field meter. Set dressing only: nothing in the game uses a temperature reference yet, and the bench's calibration still runs as before.

## 2026-11-22: Soil probe in the farm

### Ryan chose

- "Soil probe"

### Agent's notes (flagged for Ryan, not his words)

- Ryan's answer was to the question of what to place next. This places the hand soil-moisture probe from the field props pack.
- It stands just past the plot's front edge at (−7.8, −0.4, 12.5) m, on the irrigation junction's right with 0.45 m edge to edge between them, turned 180° so its dial faces the camera. The story has auto-irrigation trusting a soil-moisture probe, so it stands with the plot's water supply. Its footprint (x −7.95 m to −7.65 m, z 12.35 m to 12.65 m) is outside the soil tiles, so no crop cell holds it.
- Its two spikes (0.4 m) are pushed into the ground, so the casing sits on the ground and it stands 0.6 m above it. It is at true size (0.3 m × 0.3 m footprint).
- Set dressing only: no collision and no reading. The design doc has the probe as a sensor dropped for now, so it does not drift and needs no calibration; its specs stay [PLACEHOLDER].

## 2026-11-22: Encoder jig beside the field calibration pad

### Ryan chose

- "Encoder jig"

### Agent's notes (flagged for Ryan, not his words)

- Ryan's answer was to the question of what to place next. This places the steering encoder jig, the last unplaced voxel model.
- It is a child of the field calibration pad (`FieldCalPad/EncoderJig`) at (10.9, 0, 15) m in the farm, turned 180° so its spirit level faces the camera. Its footprint (x 10.6 m to 11.2 m, z 14.7 m to 15.3 m) is 0.3 m west of the pad's west edge, mirroring the tripod just off the pad's other side. It is clear of the plot (back edge z = 12 m) and fissure H (z from 17.6 m).
- It is at true size (0.6 m × 0.6 m, 0.4 m tall). Set dressing only: no collision and no interaction. The design doc has a rotary table as the Tier 0 angle standard in place of the jig, so the steering calibration still runs as before.

## 2026-11-22: Inspect props on click

### Ryan chose

- "Make it interactive"
- "Inspect on click"

### Agent's notes (flagged for Ryan, not his words)

- Ryan's answers were to what to do now that all voxel models are placed, then to which kind of interaction. Hovering a placed prop shows its name; clicking it adds one line, "Name: description", to the phone log in the farm or to the bottom toast in the dome. No new rules: nothing is measured, bought or changed by a click.
- The names and descriptions live in `data/props.json`, so the SP 811 check scans them. The descriptions hold no specs; any spec one needs stays [PLACEHOLDER].
- Props covered: in the farm the survey tripod, encoder jig, irrigation junction, soil probe, water cistern, harvest crate and shipping pallet; in the dome the environmental chamber and the reference multimeter on its lid. The chamber's click box stops 1.5 m up so it does not cover the meter.
- Left out: the field meter, hygrometer and dry well on the dome bench. They sit inside the bench's click box (which opens the calibration bench), and the picking ray stops at the first box it enters, so they cannot be inspected until that box is shrunk.
- The farm gains a hover name in the world view's bottom-left corner, in teal. The dome already showed hover hints.

## 2026-11-22: Inspect the bench instruments

### Ryan chose

- "Bench instruments too"

### Agent's notes (flagged for Ryan, not his words)

- Ryan's answer was to what to do after props became inspectable. The FM-3 field meter, chilled-mirror hygrometer and dry-well calibrator on the dome's calibration bench now show their names on hover and add "Name: description" to the dome toast on click, like the other props.
- The bench's single click box covered all three, so it is now three boxes fitted to the bench: the left tower with its screen, the deck under the instruments (0.2 m tall, up to the instruments' bases), and the bench body below. Clicking those still opens the calibration bench. The empty space just above the deck between the instruments no longer does.
- Measured by casting a picking ray every 2 px from the dome camera: the dry well is clickable on 639 of the 639 pixels it covers with the bench box removed, the hygrometer on 680 of 680, and the field meter on 215 of 220.
- The station's thin upright strip behind the instruments is left out of the bench boxes so it does not hide the dry well; clicking that strip does nothing.
- The descriptions say what each instrument is and hold no specs.

## 2026-11-22: Keep prop clicks out of the phone log

### Ryan chose

- "both"

### Agent's notes (flagged for Ryan, not his words)

- Ryan's answer was to whether to keep prop clicks from pushing lines off the phone log or to have the encoder jig run the steering calibration; "both" covers this entry and the next.
- The phone log shows only its last 8 lines, so a few prop clicks could push a dispatch or an audit out of view. In the farm, a clicked prop's "Name: description" now shows in the hover label at the world view's bottom-left instead, for 3 s or 0.04 s per character if longer (the dome toast's timing). Hovering resumes after that.
- The hover label now wraps long text. Nothing changes in the dome, which already used its toast.

## 2026-11-22: The encoder jig runs the steering calibration

### Ryan chose

- "both"

### Agent's notes (flagged for Ryan, not his words)

- This is the second half of "both" (the first is the phone-log entry above). Parking on the farm's field calibration pad and pressing E now calibrates the steering encoder on the encoder jig against the PX-1 rotary table, then the tire gauge against the WD-1 if it is owned. Before, the pad did only the tire gauge and steering was calibrated only at the dome bench, which still works.
- It is the same calibration as at the bench: same standard, uncertainty budget, refusals, result and bench time (30 min for steering [PLACEHOLDER], on the game clock). The rover must be stopped on the pad.
- The PX-1 is a Tier 0 standard the colony starts with, so steering is offered from day 1. Instruments without a standard are skipped, and the entry line says the tire gauge still needs the WD-1.
- The list of pad instruments is `GameState.FIELD_CAL_IDS`, with a test that steering is offered alone before the WD-1 and with the tire gauge after.

## 2026-11-22: Make the bench's clamp stand clickable

### Ryan chose

- "both"

### Agent's notes (flagged for Ryan, not his words)

- Ryan answered the agent's question, whether the soil probe should read the plot or the bench's dead upright strip be fixed. This entry covers the strip; the soil probe gets its own entry and PR.
- The strip is the clamp stand in the calibration station model, holding the hygrometer under test. It now has its own box in the bench click area (0.5 m × 0.6 m × 0.2 m, from the deck up to the stand's crossbar), so clicking it opens the calibration bench like the rest of the station. This reverses the inspectable props entry, which left the strip out so it would not hide the dry well; the new box sits at least 0.37 m from the dry well.
- Measured by casting a picking ray every 2 px from the dome camera: the dry well, chilled-mirror hygrometer and field meter keep the same pixel counts with and without the box (288, 309 and 96 at this step, so they differ from the inspectable props entry's counts), so the new box hides none of them. The box is flush with the crossbar's top and back; it reaches 0.1 m in front of it and past its end, where the hygrometer clamp sits.

## 2026-11-22: Clicking the soil probe reads out the plot

### Ryan chose

- "both"

### Agent's notes (flagged for Ryan, not his words)

- This is the soil probe half of "both" (the clamp stand entry above is the other half). Clicking the soil moisture probe on the farm now adds the probe's reading for each planted cell after its description, for example "Reads biscuit reed (0, 2) 40.0 %", then "Cal due day 5." or "CAL OVERDUE (due day 5)." With nothing planted it says "Nothing planted to read."
- The reading is what the probe shows, true moisture plus its error, to its 0.1 % resolution. Irrigation holds that reading at the set point (unless the set point less the error falls outside 0 % to 100 %, where the soil cannot follow), so a drifted probe still reads on target while the soil is off by the error. That is the point: the probe cannot tell you it has drifted; only calibration can. (Superseded by "The soil probe's readout shows its drift" below: the readout now shows the drift.)
- The hover label lists the first 4 cells, then "N more", so a full plot does not run off the screen.

## 2026-11-22: The soil probe's readout shows its drift

### Ryan chose

- "both"

### Agent's notes (flagged for Ryan, not his words)

- Ryan answered the agent's question, whether the probe should flag drift or the art loop's new renders be reviewed; this entry is the probe half.
- Clicking the soil probe now adds "Drift +2.70 %, GUARD BAND." before the due day, the same way the dome's displays and the rover's steering readout show drift: the error as the last reference saw it, with its band (IN TOLERANCE, GUARD BAND or OUT OF TOLERANCE against the probe's MPE).
- This replaces the previous entry's note that only calibration can show the drift. The soil readings still sit on the set point, so the drift line is what tells the player the soil is off. The drift line is the error as the last reference saw it, so if that reference was itself off, the drift line and the soil readings can disagree by that much.
- The hover label stays one color; tinting it by band (teal, amber, red) is left for later.

## 2026-11-22: Bring the art loop's five models into the build

### Ryan chose

- "All five"

### Agent's notes (flagged for Ryan, not his words)

- Ryan answered the agent's question, whether to bring the Gemini art loop's five new models into the model build. Each now has a sheet in tools/voxgen/sheets/ and builds at 0.1 m voxels: the Mexican redknee and Brazilian black tarantulas (7 x 7 x 3, sized like the Curlyhair), the PX-1 rotary table (6 x 6 x 3), the MD-2P humidity generator (7 x 6 x 12, 1.2 m tall) and the FM-3 in its carry case (6 x 4 x 3).
- Built only: none is placed in a scene yet.
- Palettes are Gemini's, with one change: Gemini made the case's meter orange (#E85D25), but the game's FM-3 is Ryan's yellow from his pack, so the case uses that yellow (#E5B53B).
- Glowing tokens are their own emit_* parts: the PX-1 and MD-2P displays and the case screen in teal, the MD-2P standby LED in amber.
- The FM-3 case skips the dark border pass ("Answer A"). The case is small, and the pass around its 2-voxel screen painted 14 of its 43 voxels dark, including half the meter, so the case read as a black box. Gemini already set the screen on dark foam. This is an exception to Ryan's rule, so it is his call: the skip is one line (BORDER_SKIP in build_models.py) and can come out.
- The Brazilian black is very dark (near-black body, blue-grey hairs); it reads in the dome's light but may need a lift if it sits in shadow.

## 2026-11-22: Place the PX-1 and MD-2P

### Ryan chose

- "Yes"

### Agent's notes (flagged for Ryan, not his words)

- Ryan answered the agent's question, whether to place the new models in the scenes: the tarantulas in the terrarium and the instruments in the dome. This entry places the two instruments that have a clear home.
- The PX-1 rotary table sits on the field calibration pad, 1 m in front of the encoder jig, since steering is calibrated on that jig against the PX-1.
- The MD-2P humidity generator stands on the dome floor, left of the calibration bench, since it is the hygrometer's humidity reference.
- Both can be clicked to inspect. New text in data/props.json: the PX-1 is the "Angle reference" and the MD-2P the "Humidity reference".
- The two tarantulas are not placed. The dome keeps one species (the Curlyhair), and tarantulas can't share a tank, so they need either their own small tanks or a later species choice. Left for Ryan.
- The FM-3 carry case is not placed. A loose FM-3 already sits on the bench, so placing the case would show the meter twice. Swapping the loose meter for the case is left for Ryan.

## 2026-11-22: Give the two new tarantulas their own small tanks

### Ryan chose

- "Own small tanks"

### Agent's notes (flagged for Ryan, not his words)

- Ryan answered the agent's question, whether the Mexican redknee and Brazilian black tarantulas should get their own small tanks or stay unplaced (the dome keeps one species, and tarantulas can't share a tank).
- Each small tank is the dome's terrarium model at half size (0.7 m wide), on the left bench either side of the main terrarium: the redknee on the left, the Brazilian black on the right. Each spider is at half size too, so it sits in its tank as the Curlyhair does in the big one.
- The small tanks are decor you can click to inspect. They have no humidity, molt or silk of their own; the game still tracks only the Curlyhair.
- New text in data/props.json names each species with its scientific name from data/tarantula_species.json.
- The Brazilian black is near-black and hard to see at this size; it may need a lighter palette later.

## 2026-11-22: Swap the loose FM-3 for its carry case

### Ryan chose

- "fm3 can replace"

### Agent's notes (flagged for Ryan, not his words)

- Ryan answered the agent's question, whether the FM-3 carry case should replace the loose FM-3 on the calibration bench or stay unplaced.
- The case takes the loose meter's spot and turn on the bench mat, at the rear right. The node is now FieldMeterCaseModel, and clicking it still reads "FM-3 Field Meter", now "in its open carry case".
- The case is built at 0.05 m voxels, half the art loop's 0.1 m, so it is 0.3 m × 0.2 m × 0.15 m. At 0.1 m it would be 0.6 m wide, out of scale with the 0.25 m loose meter. The size is the agent's choice, so it is Ryan's call.
- The loose meter's model (field_meter_fm3.glb) stays in the build, unplaced.

## 2026-11-22: Keep the FM-3 case at half size

### Ryan chose

- "Keep"

### Agent's notes (flagged for Ryan, not his words)

- Ryan answered the agent's question, whether to keep the FM-3 carry case at half size (0.05 m voxels, 0.3 m wide) or build it at the art loop's full 0.1 m (0.6 m wide). It stays at half size, so the previous entry's size is now his call, not only the agent's.

## 2026-11-22: Lighten the Brazilian black

### Ryan chose

- "Lighten"

### Agent's notes (flagged for Ryan, not his words)

- Ryan answered the agent's question, whether to lighten the Brazilian black tarantula's palette so it shows up in its small tank, or leave it dark.
- Gemini's near-black body (#0E1117) read as a dark hole behind the tank's tinted glass. The body is now slate (#4A5468, with #363E4C for the darker cells), and the steel-blue sheen on the legs and back is lighter (#7C90AE and #AABCD4). The colors are the agent's choice, kept cool and grey so it still reads as a black tarantula, not as a grey one.
- The voxel grid is unchanged; only the colors moved. The sheet keeps Gemini's original colors in its header for the record.

## 2026-11-22: Drop the FM-3 case's screen glow

### Ryan chose

- "Drop"

### Agent's notes (flagged for Ryan, not his words)

- Ryan answered the agent's question, whether the FM-3 carry case's screen should stop glowing teal, to match the other metrology props, or keep the glow.
- Gemini had lit the meter's screen teal as its own glowing part. The screen is now the blank, unlit screen of Ryan's metrology pack (#2E3844), like the loose FM-3, the LS-85 reference meter and the hygrometer. The voxel grid is unchanged.

## 2026-11-22: Keep the loose FM-3 model in the build

### Ryan chose

- "Keep"

### Agent's notes (flagged for Ryan, not his words)

- Ryan answered the agent's question, whether to keep the loose FM-3 model (field_meter_fm3.glb) in the build now that its carry case has replaced it on the calibration bench, or remove it.
- It stays in the build, unplaced, so it is ready if the FM-3 is shown out of its case later, for example in the field.

## 2026-11-22: The molt runs on the game clock

### Ryan chose

- "Co-op groundwork (Recommended)"

### Agent's notes (flagged for Ryan, not his words)

- The option was the README's known exceptions, one PR each. This is the last one.
- The molt takes 40 game minutes, the same 20 s at the default pace. `PLAYTEST_MOLT_DAYS` in `GameState` replaces the 20 s constant.
- Time jumps (a bench calibration, the F9 skip) don't advance the molt, as before: the molt follows `GameClock.clock_ran`, not `time_advanced`. The hygrometer's bench job takes 90 min, so counting it would finish a 40 min molt at once. A paused clock now pauses the molt. Open for Ryan: whether jumps should count.

## 2026-11-22: The outdoor and mining sets are placed

### Ryan chose

- "Place Outdoor set (Recommended),Place Mining set"

### Agent's notes (flagged for Ryan, not his words)

- The agent asked which of the new art packs to place. The options were set dressing on the farm with no collision and no readings. The new ore fissure and "Leave them unplaced" were not picked, so the existing fissure stays as it is.
- The spots and the Inspect texts are the agent's. The culvert bridge takes the place of one gulch tile.

## 2026-11-22: The farm saves to one file

### Ryan chose

- "Save and load (Recommended)"

### Agent's notes (flagged for Ryan, not his words)

- The host's game writes one farm file, `user://farm.save`. The save before it is kept beside it as `.bak`, and loading falls back to it if the newer file is missing or won't load. A file the game can't read is set aside as `.unreadable` (numbered if there is one already), not deleted.
- The file is Godot's binary form without objects, not JSON, because Godot's JSON rounds numbers and a loaded farm must continue exactly as the saved one would. It carries a format version and a SHA-256 check of its contents.
- One save slot for now. (Since 2026-12-22 Ryan chose several farms: up to five, each in its own file.)
- This change only adds the save code. Nothing in the game saves or loads yet.

## 2026-11-22: The game opens on a title menu

### Ryan chose

- "Save and load (Recommended)"

### Agent's notes (flagged for Ryan, not his words)

- The menu offers Continue (with the saved day), New farm and Quit. The clock is stopped there. Look and wording are the agent's [PLACEHOLDER].
- The farm saves each morning and when the window closes. There is no manual save and no way back to the menu yet. Open for Ryan: both.
- A new farm asks first when there is a saved one, then keeps that one as `farm.save.old` (one only; an earlier one is replaced). Nothing in the game opens it again.

## 2026-11-22: Tier 2 standards, and calibrating a standard on the bench

### Ryan chose

- "Milestone 3b"
- "Placeholder and go (Recommended)"

### Agent's notes (flagged for Ryan, not his words)

- The HM-3 and TW-6 are in the data. Tier 2 opens with an OIRM account, which sending a bought standard to OIRM opens. The Instrumentation 3 half of the gate comes with skills.
- The HM-3 is Kestrel's to sell, so it can't be bought until Kestrel trades. The TW-6 is Bram's; nothing it calibrates exists yet.
- The FM-3 can now be calibrated on the bench against the HM-3. It gets an in-house certificate (prefix IH), keeps its interval as at OIRM [ASSUMPTION], and an out-of-tolerance as-found starts a recall. Standards don't count toward OIRM's contract run.
- A standard whose certificate is recalled is suspect, and work done with it is not traceable, until it is calibrated again. The same goes for one adjusted against an untraceable reference.
- [PLACEHOLDER]: HM-3 900 CR + 4 ore, U 0.00003 V, 0.00006 V MPE at a 10 V point; TW-6 700 CR + 3 ore, U 0.1 N·m, 0.25 N·m MPE at a 100 N·m point; 30-day intervals; drift to MPE in about 120 days; 60 bench minutes for the FM-3.

## 2026-11-22: Tier 3 standards and the relay lock

### Ryan chose

- "Milestone 3b"
- "Placeholder and go (Recommended)"

### Agent's notes (flagged for Ryan, not his words)

- Tier 3 opens with Vance's traceable lab sign-off (two clean audits in a row, kept for good) and a Tier 2 standard with a current OIRM certificate. The Instrumentation 6 part comes with skills. An HB-700 won by contract still skips the gate.
- The Rb-2D is in the data as Orin's and the HB-700 as Kestrel's [ASSUMPTION]. Neither trades yet, so the Rb-2D can't be had and the timebase stays out of service. Open for Ryan: who sells them.
- The Rb-2D is locked while any rover has line of sight to the relay, by its last report (so also while the farm view is closed) [ASSUMPTION]. Locked: no drift, always in date. In holdover it drifts by aging; after 3 days [PLACEHOLDER] its certificate lapses until it locks again.
- The WD-1 can be calibrated on the bench against the HB-700 (60 min [PLACEHOLDER]).
- Other [PLACEHOLDER]: Rb-2D 2000 CR + 5 ore, U 0.0001 × 10⁻⁶. Its MPE, 0.0003 × 10⁻⁶, is the cited temperature spec.

## 2026-11-22: Kestrel and uncertified standards

### Ryan chose

- "Milestone 3b"
- "Placeholder and go (Recommended)"

### Agent's notes (flagged for Ryan, not his words)

- Kestrel trades at the dome airlock on solar flare nights only: from day 10, every 7 days, 20:00 to 02:00 [PLACEHOLDER]. The schedule follows the clock. Flares do nothing else yet, and the story's dropped uplink is left out.
- Kestrel sells the HM-3 and, outside the contract, the HB-700, at list price behind the same tier gates. A contract HB-700 stays Bram's.
- They read true but have no certificate [ASSUMPTION]. They count as overdue from the next day until sent to OIRM, so the audit flags them and they cost credibility daily. Work done before the first OIRM certificate stays untraceable after it.
- Buying the HB-700 from Kestrel while the OIRM contract is open closes the contract.
- Kestrel shows as a placeholder crate by the airlock.

## 2026-11-22: Skills earn XP and levels

### Ryan chose

- "Milestone 4 skills"
- "Placeholder and go (Recommended)"

### Agent's notes (flagged for Ryan, not his words)

- The six skills, their XP and the level curve are in `data/skills.json`, from §2 of the design; all numbers [PLACEHOLDER]. Levels do nothing yet.
- Which skill goes where ("both", from the co-op direction): Calibration, Uncertainty and Field Ops are each player's own. Instrumentation, Robotics and Husbandry are the farm's, because what they improve is shared [ASSUMPTION]. A clean audit gives its XP to every player the farm's save knows [ASSUMPTION].
- A calibration that is not traceable (the remote zero included) gives no XP, besides the design's rule for one made too soon [ASSUMPTION]. After an untraceable zero, the next traceable calibration still gives XP.
- The farm's save keeps every player's own XP by player id, so a new farm starts at level 1. A guest's skills travel with them (see co-op).
- Paid jobs, crops and OIRM trips give no XP; the design lists none. Open for Ryan.
- Instrumentation is to gate Tier 2 at level 3 (150 XP), and buying the Tier 1 standards gives 15 each. Whether that can be reached in play is open before the gate goes in.

## 2026-11-22: Skills take effect

### Ryan chose

- "Milestone 4 skills"
- "Placeholder and go (Recommended)"

### Agent's notes (flagged for Ryan, not his words)

- Level effects follow §2.3 of the design: bench time, as-left error, operator uncertainty, molt time and steering drift from driving, in `data/skills.json`. Level 1 is the base; all numbers [PLACEHOLDER]. Husbandry 3 shows the molt on the field phone; Uncertainty 5 shows the uncertainty budget on the bench.
- An unskilled operator adds u_op = 5 % of the unit's MPE [PLACEHOLDER]. At Uncertainty 1 no bench TUR can be over 10:1, so very high TURs drop most (steering encoder 47.6 to 9.8, relay timebase 172.9 to 10.0) and the rest by less (dome pressure 3.1 to 3.0, terrarium thermometer 4.8 to 4.3). No unit crosses the 4:1 or 2:1 lines, against its own standard or one that takes it over. The Uncertainty skill raises them again. OIRM's own calibrations are not affected.
- Bench time also applies to paid jobs. The as-left effect needs a standard, so the remote zero is unchanged.
- Not built, because players already have them: TUR on the bench at Uncertainty 2, two instruments per bench visit at Calibration 3, two fissures per drilling trip at Field Ops 4. Taking them away to give them back is Ryan's call.
- Not built: the Instrumentation tier gates (levels 1, 3 and 6). Level 3 needs 150 XP, and the few standards a farm can buy before Tier 2 give 15 each, so the gate could hold a farm back for a long time. Robotics waits for robots.
- K opens the skills view, on the farm and in the dome [PLACEHOLDER key].

## 2026-11-23: Robots, first slice: build and commissioning

### Ryan chose

- "I am awake however keep pressing forward and show me renders whenever time permits"

### Agent's notes (flagged for Ryan, not his words)

- This is the first part of milestone 5. The job cards, robot audits with the interlock fine, and the 3D robot come in later slices, so a released robot does nothing on the farm yet except sit on the audit list.
- T at Bram's bay opens the robots view [PLACEHOLDER key]. A Trellis costs 600 CR, 5 crystal ore and 1 silk spool and takes 1 day to assemble [PLACEHOLDER]. One build at a time [ASSUMPTION].
- The design (§3.2) gates it on Robotics 1, Instrumentation 3 and an in-tolerance TW-6. Instrumentation is gated at 1 here, because nothing else is gated on Instrumentation yet (open question). A second robot needs Robotics 3, a third 5 [PLACEHOLDER]. "In tolerance" means owned, home, certified, not overdue and not recalled.
- Every standard its sensors need (TW-6, PX-1, WD-1 and FM-3) must also be owned before it can be ordered, or it could never be released [ASSUMPTION].
- Its four sensors start uncalibrated, up to half their MPE off. They are on the bench at once, but are audited, count toward credibility and count for the OIRM contract only after release. Release needs each sensor's last calibration to be a traceable, in-date pass that is not suspect. Calibrating one with an overdue standard still costs credibility, because the lapse is the lab's, and the audit's count of calibration records includes commissioning records.
- Calibrating a robot sensor gives Robotics 5 and Calibration 5; the Calibration 5 is in place of the usual 10 (my reading of the table in §2.2). The bonuses for on time, TUR and found out of tolerance still apply.

## 2026-11-23: Robot job cards: WATER

### Ryan chose

- What WATER does, given the auto-irrigation: "Trim set points (Recommended)". The robot checks the plots with its own probe and adjusts each set point to correct for the plot probe's drift. Auto-irrigation stays. If the robot's probe drifts, it trims wrongly.

### Agent's notes (flagged for Ryan, not his words)

- A released robot holds job cards and runs the first one due, one job per clock tick (§3.3). Robotics 1 gives one slot, 2 and up give two (§2.4). Cards added below the first wait their turn.
- Triggers: a clock time every n days, or soil reading more than a quarter of a crop's tolerance band off target [PLACEHOLDER]; a probe's error stops at 3 MPE (9 percentage points), so half a band would never trigger. The robots view offers daily at 06:00 and the soil card; the order is the order added [PLACEHOLDER].
- "All plots" is the only target, and a crop that is ready is left alone.
- With no line of sight a robot runs what it has but takes no new program.
- A job that trims something earns Robotics 1 for whoever added the card. A check that changes nothing earns nothing.
- Not built: COLLECT SPOOL and CALIBRATE cards, the interlock and audit fine, what drift in the other three sensors does, and drift from use. WATER doesn't use the robot's tank.

## 2026-11-23: Robot interlock and drift effects

### Ryan chose

- "Yes, start M5-3" (drift effects and the interlock). Vance fining an overridden interlock was already in the design as an assumption (§6 item 10).

### Agent's notes (flagged for Ryan, not his words)

- A released robot with any sensor out of tolerance (true error) posts once, for example "TR-1: grip torque out of tolerance. Holding.", and runs no cards. A card that came due meanwhile runs once the robot is free.
- The robots view can override the interlock (two presses, needs line of sight). With every sensor back in tolerance the interlock arms itself again.
- Vance reads the interlock log: 100 CR per robot overridden since the last audit [PLACEHOLDER], even if it was armed again in time, on top of the bad sensor's own fine [ASSUMPTION]. The one-time warning covers it too.
- WATER only trims set points, so drift acts on the trim [ASSUMPTION]. A joint encoder out of tolerance sends each trim to the next plot along x, toward its error; if nothing grows there it is lost. The tank gauge scales the trim, 10 % at its MPE [PLACEHOLDER]; reading high, it doses low. The soil probe trims wrongly as before. Grip torque changes no job until COLLECT SPOOL, but still trips the interlock.
- With the encoder out of tolerance the soil card runs once a day [PLACEHOLDER], or it would push the next plot all the way within a few ticks.
- A WATER job with something to trim wears the encoder (0.005°), the tank gauge (0.01 kPa) and the probe (0.02 percentage points) [PLACEHOLDER], even if the water lands on no crop.
- Not built: the CALIBRATE card, its u_robot term, and the recall of what a bad robot calibrated. Next slice.

## 2026-11-23: Tarantula & Optical Silk pack

### Agent's notes (flagged for Ryan, not his words)

- Ryan sent the pack without instructions. The skein stands in for the silk pickup in the dome, at half the size his generator gives (0.05 m voxels, not 0.1 m): at full size it cut into the Brazilian black's tank. The greybox spool is the fallback.
- The winding spool and the mister kit are set dressing on the terrarium bench. What they do in the game is open for Ryan.

## 2026-11-23: Rover Docking Pad & Air Dryer pack

### Agent's notes (flagged for Ryan, not his words)

- Ryan sent the pack without instructions. The pad lies in Bram's bay as the rover's service spot, sunk 0.18 m and without collision, so driving is unchanged. The dryer stands beside the bay as set dressing.
- What they do in the game (docking, charging, dry air) is open for Ryan.

## 2026-11-23: Robot CALIBRATE card

### Ryan chose

- "Yes, start CALIBRATE" (the card, its u_robot term and the recall of what a bad robot calibrated).

### Agent's notes (flagged for Ryan, not his words)

- A CALIBRATE card names one unit and uses the standard that unit always uses. Robots leave the standards to people, and never calibrate themselves [ASSUMPTION].
- It needs Robotics 4 and Calibration 3 [PLACEHOLDER] and a TUR of at least 4:1 counting u_robot, when the card is added and each time it runs. A soil probe at Uncertainty 1 comes out at 3.8:1, so it needs more Uncertainty skill first.
- u_robot = 0.1 MPE ÷ √3 [PLACEHOLDER]. The robot's worst sensor, as a share of its own MPE, times 0.1 goes hidden into the unit [ASSUMPTION]. The programmer's u_op still counts.
- "As it comes due" runs from one day before [PLACEHOLDER], tried once a day. The clock trigger works too, but the screen offers only the first. The design's amber guard-band trigger is not built: it would give away the hidden error.
- A robot won't use a standard that is not traceable; it posts why to the phone. It takes no bench time and wears only the joint encoder [ASSUMPTION].
- XP is Robotics only (the job, and a robot sensor calibrated), and none before the unit has run half its interval. It neither counts toward nor breaks the contract run. A robot may calibrate another robot's sensors; the recall then follows the robot that did the work. Open for Ryan.
- A robot sensor found out of tolerance recalls *every* traceable calibration its robot did since that sensor's last good one (§3.4), not only those a threshold would change (§1.6). Open for Ryan.
- Not built: a recalled standard's effect on a robot's own work, and the COLLECT SPOOL card.

## 2026-11-23: Fiber-Tuber Root Crop pack

### Agent's notes (flagged for Ryan, not his words)

- Ryan sent the pack without instructions. Dust Turnip, the one root crop, shows it; no crop was renamed or added, and growth and prices are unchanged. Whether the Plateau Fiber-Tuber should be a crop of its own is open for Ryan.
- A crop picks its models with `model` in `data/crops.json`; one without it keeps the sun-pods.

## 2026-11-23: Robot COLLECT SPOOL card

### Ryan chose

- "Yes" to the overnight roadmap of 2026-11-23, which lists this card.

### Agent's notes (flagged for Ryan, not his words)

- The card needs Robotics 2 and a grip torque sensor whose last calibration is a traceable, passing one that is neither overdue nor suspect. Both are checked when the card is added. Later the interlock holds a robot whose grip is out of tolerance.
- It has one trigger, "spool ready", and collects each spool as it is ready. The robot and the player share one way to collect, so the next molt starts the same.
- The gates are not checked again while the card runs, as for WATER. Open for Ryan.
- A job wears the grip (0.02 N·m) and the joint encoder [PLACEHOLDER].
- XP is Robotics only, as for the other cards [ASSUMPTION].
- Pacing, flagged for Ryan: a molt is 40 min [PLACEHOLDER, set for playtests], so a robot can collect about 36 spools a day. That puts its grip and encoder out of tolerance in about 5 days, and earns about 36 Robotics XP a day while idle, which undercuts CALIBRATE's Robotics 4 gate. A longer molt fixes all three.
- Collecting isn't posted to the phone, which it would flood.
- Not built: damage to the spool from a bad grip (§3.4).
- Note, 2026-12-22 (slice 452, after #740): a robot collects one spool a tank a day, not each spool as it is ready. The wording above is the first plan.

## 2026-11-23: Damaged silk spools

### Ryan chose

- "Yes, your call" to damaged spools and their numbers.

### Agent's notes (flagged for Ryan, not his words)

- A robot whose grip torque is out of tolerance, which works only with its interlock overridden, has a 50 % chance [PLACEHOLDER] to damage each spool it collects. A player never does.
- A damaged spool gives half [PLACEHOLDER] the base lag cut: 30 % instead of 60 %. The species' own cut is kept [ASSUMPTION].
- The relay takes the oldest whole spool, and a robot's eye the oldest damaged one, if there is one [ASSUMPTION]. A damaged eye has no effect.
- A whole spool may replace a damaged one in the relay, which is thrown away [ASSUMPTION]. Without that the first spool slotted would be final. Each slotting earns the usual Husbandry XP.
- Balance, flagged for Ryan: robots use damaged spools up at no cost and the relay takes a whole one first, so damage matters only when no whole spool is in stock.
- The screens count damaged spools. Old saves load with every spool whole.

## 2026-11-23: Why a unit has no CALIBRATE card

### Ryan chose

- "Yes" to the overnight roadmap, which has the robot screen say why a unit is missing.

### Agent's notes (flagged for Ryan, not his words)

- Under the CALIBRATE cards, one row per reason (a ratio is its own reason) names the units in service the robot can't have a card for. Units the farm doesn't own aren't listed.

## 2026-11-24: Co-op, first slice

### Ryan chose

- "Yes" to starting co-op now.
- "Agree" to a first slice with the shared rover and screens only, and no walking characters.
- "Direct IP first": friends join by IP address, Steam later.
- "yeah lets do wait for now": at 06:00 with someone still up, the day waits for them.
- Guest skills (2026-11-24): kept "On the guest's PC".
- Seeds and starting set points (2026-11-24): "Pick there own!" Each player picks their own.

### Agent's notes (flagged for Ryan, not his words)

- Order, one PR each: player ids, host commands, host clock, joining, syncing, beds, guest skills.
- Every screen and scene now says which player acts, and a test keeps it so. One player notices no change.
- A robot's log keeps who overrode its interlock last, until the audit that clears it [ASSUMPTION]. No screen shows the name: whether one should is open, with no effect on the fine.
- Open: bench calibration time in co-op, who can pause, whether a rover may be taken from its driver, rejoining mid-day, and how names show.
- Host commands: the dome, bench, lab, Kestrel and robot screens change the farm only through FarmCommands, by action name with plain arguments, and a test keeps the listed actions so. The host says who acts. FIT OUT now says only "one more space", as a guest's count may lag. A bench refusal is amber, as nothing was found out of tolerance, and its button stays. Looking at the lab no longer writes its layout. One player notices no change.
- The farm scene, rover and grid go through FarmCommands too, so every screen does. GameState refuses soil off the plot, unknown fissures, and rover distances or places that are not real numbers. ZERO STEERING is its own action, so a guest can't ask for any calibration without a standard. One player notices no change.
- Distance driven, line of sight and parking are not actions: the host counts them (see Rover).
- The seed and starting set point stay saved with the farm and are sent with each planting. Changing them is not a command yet: a guest changes only its own copy, and each player has their own. A guest's spool and set point lines say only what the host's answer holds, and its Bram greetings are not drawn from the farm's generator.
- Open: GameState doesn't check that a guest's rover is at the soil, fissure, stall or pad.
- To settle with syncing: the farm must reach a guest before the answer that changed it, or a bracket pressed at once after PLANTED sets the next crop's starting set point; REMOVE CARD and accepting a job name a card or job by its place, so another player's change in the same moment could move it.
- From Fable's math check: the manager's one-time favor no longer costs credibility for an overdue standard, its records count at the audit it happens in, and the clock no longer shows some exact minutes one early.
- Joining: `CoopSession` hosts or joins by IP address on UDP port 24711 [ASSUMPTION], which the host must forward. It sends its own plain-data messages and the game has no RPCs. A guest can only say hello and ask for FarmCommands actions; a bad, oversized or too-frequent message drops it, and the player comes from the connection. A cut-off guest stays locked until it leaves. Joining needs its own farm closed, so the host's farm never autosaves over it. Messages aren't encrypted and there is no password yet. Limits [PLACEHOLDER]: 4 spare connections, 2 KiB from a guest and 4 MiB from the host per message, 8 arguments, 64 characters, 32 levels deep, 20 messages at once then 10 a second, 10 s to be let in or answered. Bytes are checked before Godot reads them. `send_state()` is the hook for syncing. Alone, nothing is opened.
- Guests are player_2, player_3 and so on in the order they join, and a friend who comes back is the same player. The farm keeps the next number, so a newcomer never gets an earlier guest's skills or records.
- Host clock: a guest gets the farm as a save's bytes, with a save's checks, refused whole if bad. It shows only what changed, never loads mid-play, and never writes a save file. Joining closes the guest's own farm, so leaving can't save over it. A farm over 4 MiB [ASSUMPTION] still saves but can't be sent. A guest keeps its own next seed and starting set point. The phone counts its lines, so a guest sees repeats and audits in the host's order.
- A guest's clock shows the host's time and runs nothing: no drift, molt, morning, bench time or F9 skip. Between updates it runs up to 10 game minutes ahead [PLACEHOLDER], then waits, and it stops one game second short of 06:00 [ASSUMPTION]. A paused host's time is shown exactly. It never passes 06:00 before the host does, and a guest's pause doesn't stop it.
- Syncing: `CoopSync` sends a guest the whole farm when it joins, before the answer to each of its own commands, and each second, and the clock in between [PLACEHOLDER]. The bytes are compressed: in a test farm 100 days took 12 KB and 300 days 24 KB, and the host spent about 10 ms on 300 days. A big farm is sent less often, 64 KiB a second [PLACEHOLDER], not counting the farm each guest's command brings. A guest that can't read the farm, or is told it is too big, hangs up and says why. A guest sees its own change at once, and others' within a second unless the farm is big. Not synced: the drop pod's flight.
- Host and join screens: F7 on the farm or in the dome hosts the farm, stops hosting, or leaves a friend's. JOIN A FRIEND on the title menu takes an IP address; the port is 24711 for now. A farm run outside the title menu can't be hosted. A guest whose connection ends goes to the title menu, which says why and ends the session, so the copy stays locked until its scene is gone. Stopping hosting sends every guest to their title menu. Players are shown as PLAYER 2 until Ryan picks how names show.
- Beds: with friends in, GO TO BED is in the F7 panel (no one walks, so there is no bed to stand at). When everyone is in bed the day ends at once, whatever the hour. At 06:00 with someone up the host's clock stops one game second short [ASSUMPTION], and nothing drifts, molts or grows until everyone is in bed. Doing anything on the farm gets a player up; driving doesn't [ASSUMPTION]. Whoever leaves is no longer waited for. Alone nothing changes: the day goes over at 06:00 on its own.
- With friends in, bench work that would run past 06:00 is refused [ASSUMPTION], so the stopped clock can't give free bench time. Open with Ryan's bench time question.
- Guest skills: `coop_player.json` in the guest's user folder holds a random key and the XP of their own skills. The player may edit it. Joining shows the host both. A farm keeps the key's hash, so a friend who returns is the same player; a new PC, or a lost file, is a new one. The key isn't encrypted on the way, and a host could use it to join another farm as that friend [ASSUMPTION: friends trust each other].
- A joining guest has the better of the farm's XP and their own in each skill, up to the top level, and their file only ever goes up [ASSUMPTION]. What a player earns on their own farm stays there; the file holds what they earned as a guest [ASSUMPTION]. A farm knows 64 guests, then forgets the first. The key is 16 bytes, and the file is at most 8 KiB, 16 skills and 1 000 000 000 XP each [PLACEHOLDER, all].
- Rover: Ryan asked for it ("Rover next!"). One player drives at a time, whoever pressed first, until it has stood still half a second [ASSUMPTION; PLACEHOLDER time]. Nobody can take it from a driver. Everyone else sees it follow and the co-op line says who drives. Space and R still work for everyone, on the ground under the rover they see [ASSUMPTION].
- The driver's own PC moves the rover and says where it is 20 times a second, so it answers as it does alone, with the driver's own uplink lag, and can be driven while the host is in the dome. The host says who drives, refuses moves beyond 15 m at once and 7.5 m/s after, and places over 500 m out, and parks it. It counts the distance to wear, and the driver's Field Ops counts [ASSUMPTION]. With the host in the dome the driver's PC says whether the rover sees the relay [ASSUMPTION]. A lost connection stops a guest's rover for everyone else within about a second. Walls aren't checked: friends trust each other [ASSUMPTION].
- Poses may be lost or late, so only the newest counts. They have their own limit: 100 at once, then 40 a second. All these numbers are [PLACEHOLDER]. Protocol 4. One player notices no change.
- Walking, first slice. F gets out of the stopped rover on the farm and back in
  within 6 m, as near as the tunnel pad wants the rover. All of this is
  [ASSUMPTION]:
  - On foot the player only walks, looks, clicks props, opens the skills and
    co-op panels, goes to bed and gets up. Farm work, stations, Bram, the dome
    and the tunnels need the rover: the host refuses everything else from
    someone on foot, and the screen says "On foot. Get in the rover first."
  - The rover stays where it was left and anyone may drive it, as before. If it
    goes into the tunnels, everyone on foot is back in it.
  - WASD goes by the camera: W is up the screen. The rover's keys are throttle
    and steering, which would not suit a walker.
  - Rocks, boulders, stone walls and deep water stop a walker. Shallow water
    slows it as it slows the rover. The host takes no guest into deep water.
  - Walkers pass through each other, and the rover pushes its own player's
    walker aside on that player's screen. Nobody is hurt.
  - Nothing about walking is saved. Loading, joining again or losing the
    connection puts the player in the rover.
  - Guests send where they walk and the host sends everyone's, as rover poses
    are sent: plain numbers that may be lost. The host takes a guest's if it is
    out, on the land, near the ground and no faster than it could walk.
  - [PLACEHOLDER]: walks 4 m/s, climbs 50°, 1.6 m tall; poses each 50 ms moving
    and 1 s still; a guest may go 12 m at once and 5 m/s after, is put back
    beyond 10 m, and is in the rover again after 5 s of silence; 5 m off the
    ground is too far; its own F holds for 1.5 s against older word.
  - The model is original voxels in code: orange suit, dark boots and pack,
    teal visor. Protocol 13.

- Ready for Steam, with no Steam in it (steps 1 to 3 of
  [steam-plan.md](steam-plan.md)) [ASSUMPTION]:
  - A session runs over any Godot `MultiplayerPeer`. Two functions make the
    ENet one. A fake in-memory peer in the tests stands in for others.
  - host() and join() take a transport: "enet" unless told otherwise. "steam"
    gets "Steam unavailable." and any other is refused; nothing opens. The
    screens don't offer a choice. Protocol unchanged.

## 2026-11-24: Hills, digging, tunnels

Ryan: "Hills then tunnels for growth if we can do digging and destruction in parallel that would be amazing."

- One shaped ground for all of it: the natural land less what was dug, worked out alike on every PC from a point each meter. Digging is by the soil grid's 2 m cells in 0.5 m steps [PLACEHOLDER]. Points between cells are as deep as the shallowest that meet there, so sides slope.
- A cell may be at most one step deeper than any of its eight neighbors, so sides slope at about 27° along the grid and at most about 35° at corners, no hole has a wall, and no one digs the rover into a trap [ASSUMPTION]. The dig command will hold to it.
- The land stays level within 30 m of the farm's middle and 10 m of the relay [PLACEHOLDER].
- The ground blocks the uplink, hills and pit walls alike [ASSUMPTION].
- Tunnels are a scene of their own: the camera can't see under the ground [ASSUMPTION].
- G digs and H fills the cell 2 m ahead of the rover's middle, a step a press, at most 4 steps deep [PLACEHOLDER]. Both ride the uplink, and the rover must stand [ASSUMPTION]. They cost and give nothing [ASSUMPTION]. Level ground and the land's outermost cells are never dug. A teal line shows the cell.
- In co-op anyone may dig where the rules allow; the host doesn't check where their rover is, as with tilling [ASSUMPTION]. A save whose digging breaks the rules is refused, like other bad data. Protocol 5.
- Space drills a fissure first, then a boulder within 0.7 m of the rover's nose [PLACEHOLDER], then tills [ASSUMPTION]. 5 hits break a boulder for good [PLACEHOLDER]; each hit shrinks it 6 % [PLACEHOLDER]. A broken one blocks nothing and gives nothing [ASSUMPTION].
- Open with Ryan: what digging gives or costs, whether dug ground fills back in, what breaking a boulder gives.
- Hills: seven placed by hand, three of them 6 m high, over land that rolls a little. No slope is over 15°, so a dug side on a hill (27°, or at worst 44.3° at a pit's corner) is under the rover's 45° limit. All sizes and places are [PLACEHOLDER]. The level land is now 33 m around the farm, as rim rocks reach 32.6 m, with a level road 10 m wide to the relay [PLACEHOLDER]. Three hills' feet reach that edge, where the ground rises up to 0.23 m in its first meter. A rover loaded within a wheelbase of the land's edge comes back that far in.
- The whole farm and the road see the relay. Three places behind the 6 m hills don't, about 2.5 % of the land [ASSUMPTION].
- High ground is a little warmer and valleys a little cooler in color; level ground is unchanged [PLACEHOLDER].
- The land rises 1.5 m toward its edge [PLACEHOLDER], but the rover can still drive off, as before. A rover parked inside a hill by an older save, or off the land, comes back on the ground [ASSUMPTION].
- Open with Ryan: what should stop the rover at the land's edge.
- Hill plants and rocks are the same on every PC and in no save. Rocks stop rovers and the uplink, as boulders do, but can't be broken; plants stop nothing [ASSUMPTION]. None is on level ground or hides the relay from it. Numbers, sizes and places are [PLACEHOLDER].
- Ground within 0.5 m of a rock can't be dug [PLACEHOLDER; ASSUMPTION]; an older save's digging there loads, and the rock sits lower. A plant is gone while ground under it is dug and back when it is filled [ASSUMPTION]. A rover an older save left inside a rock comes back beside it [ASSUMPTION].
- The gulch's west end has a bend, to look at only [ASSUMPTION].
- Basalt tunnels, first slice: the mouth is at the farm's northeast, its pad at (20.5, -15.5) m [PLACEHOLDER]. Park on the pad and press E, as at the other pads. Entry is open from the start, and nothing in there is unlocked, earned or spent [ASSUMPTION].
- The rover has one parked place on the farm and one in the tunnels, so neither scene's place is taken for the other's. It comes in at the mouth, and comes out where it went in [ASSUMPTION]. The dome's airlock leads back to the tunnels if they were left for it.
- TUNNEL BEACON 01 inside the mouth stands in for the relay, with the same lag, and a silk spool in the relay shortens it as outdoors [ASSUMPTION]. Arches and walls block it, walls drawn low too. A rover in there says nothing of the relay: the farm rover's last word holds, as from the dome [ASSUMPTION]. The mouth's rock on the farm doesn't block the relay [ASSUMPTION].
- Walls on the camera's side are drawn low and an arch near the rover is see-through, so the rover is always seen. Map, sizes, colors and light are [PLACEHOLDER]. The rock takes the gray of Ryan's underground models, lit warm [ASSUMPTION], and a 3 m alcove off the mouth chamber is left open for one.
- The rock there is not tilled, dug or filled [ASSUMPTION].
- In co-op each player goes in and out alone, as with the dome. The rover is in one place, as decided below.
- Open with Ryan: vents that heat sensors, Old Orin, beacons the player places, what is unlocked, earned or spent in the tunnels, and when they open.
- Ryan, on co-op: the rover is in one place. A rover in the tunnels is gone from the farm, and one on the farm is not in the tunnels. The host keeps the place, and it is saved; an older save has the rover on the farm. Protocol 6.
- Whoever drives the rover, or anyone if nobody does, takes it in or out with E from the pad. The host checks that it is within 6 m of the pad's middle, as it hears of a friend's rover late [PLACEHOLDER]. A player in the other scene sees no rover, "NO ROVER HERE" on the phone, and where the rover is. E from anywhere there goes to the rover's scene without one [ASSUMPTION]. If nobody drives it, whoever is there may, so a friend who leaves while inside doesn't keep it.
- The host takes no word from a guest on the rover in the scene it is not in, or in the rock. One loaded in the rock is back at the mouth [ASSUMPTION].
- Ryan: Continue after quitting in the tunnels opens the tunnels, with the rover where it was parked. Anything else opens the farm, as before, also quitting in the dome. If the rover was left inside by then, it is out on the farm where it went in [ASSUMPTION]. A hosted farm is saved by the host, so it opens by where the host was [ASSUMPTION]. A friend who joins starts on the farm, as before.
- Cobalt Sentinel: Ryan approved the plan. A rare morning chance near the sump, a slow and dim approach, and a catch cup whose humidity is matched with a calibrated hygrometer. It gets a tank of its own in the dome, is caught once and kept, and never dies: unhappy, it only gives no silk. Its spool cuts the relay lag to × 0.30. The Mars export will need it later.
- First slice: the tank and the silk. Finding and catching it are below. Only the host's game can record a catch.
- Its ideal is 22 °C and 80 % relative humidity [PLACEHOLDER]. The art bible gives only the tolerances, ±3 °C and ±8 %. A value not set holds the molt; it is never read as 0.
- The dome has one hygrometer and nothing to set humidity with, so the tank's humidity is its ideal plus the hygrometer's error, and is read on the same hygrometer [ASSUMPTION]. Its molt pauses outside its own tolerance, which is wider than the limit that pauses the Curlyhair [ASSUMPTION]. Temperature counts only once the thermometer is in service. Its light is red when paused, else as in band.
- It molts as fast as the Curlyhair, one spool a molt, each on its own [ASSUMPTION]. Collecting gives the same XP [ASSUMPTION].
- Installing takes the whole spool with the biggest cut. A better whole spool may replace a whole one, which goes back into stock. Building a robot uses damaged spools first, then the plainest [ASSUMPTION, all]. With only Curlyhair silk nothing changes but the log's words, "the old one taken out".
- COLLECT SPOOL cards stay with the Curlyhair's spool [ASSUMPTION].
- The tank stands at the dome's left front [PLACEHOLDER]. Protocol 7; the shared-rover work takes 6.
- Open with Ryan: the Sentinel's ideals, molt length and silk grade, whether its tank should have a hygrometer and mister of its own, and whether robots may collect its silk.
- Finding it: each morning, until caught, it is out on the sump's east shore at (-19, -24) m with a 10 % chance, plus 10 % for each morning since it was last scared [PLACEHOLDER]. The host rolls it once a day from the saved generator. Unmet, it is gone or not by the next morning's roll; scared, its chance starts over [ASSUMPTION].
- Within 8 m it bolts from the rover's lights, from more than 3.5 m/s, or from a rover closer than 1.8 m [PLACEHOLDER; the last is an ASSUMPTION]. L turns the rover's lights low or on, in the tunnels only; they are on until turned low, and saved [ASSUMPTION]. Two beams in the model's amber #F5A623: energy 3.0, range 11 m, 28 degrees [PLACEHOLDER].
- The catch cup, with E from a stopped, dim rover within 4 m: it starts at 55 %, MIST adds 5 %, VENT takes 2 %, and closing it is the one try. The cup is read on the dome's hygrometer, the only one there is [ASSUMPTION]. The true humidity must be within ±5 % of its ideal [PLACEHOLDER], so a new farm's hygrometer, out of tolerance, loses it unless allowed for. The panel shows only the reading and the last calibration's state; after a miss the phone says too damp or too dry. It never dies: it hides until another day.
- Only the rover's driver, or anyone if nobody drives, uses the cup and the lights. A friend may catch it, and the host decides. Protocol 11.
- The tank's heat lamp is dimmed from 0.8 to 0.3, as the crib model is brighter inside [PLACEHOLDER].
- Its model is Ryan's body and legs, on our own rig, with the legs set to meet the body and the floor. The wild one is four times the size of his, to be seen [PLACEHOLDER]. Its tank is Ryan's crib with see-through top and front glass; the spider built into the crib's grid is left out, as ours moves. Its size in there is three quarters of his, to fit [PLACEHOLDER].
- Ryan's underground models stand in the tunnels, to look at only: the grotto in the alcove off the mouth chamber, the sump in the northwest chamber's corner, the seam wall and the pillar vault in two dead ends at the magma [PLACEHOLDER]. Each stops the rover and, but for the low sump, the signal, and none hides floor from the camera. The rover parks beside the vault; its passages are too narrow. Their crystal cubes are unlit, as the only small crystal model is the ore fissure, which would look mineable [ASSUMPTION]. The shale tunnel is too narrow for the rover and not placed; there is no stair model.
- The sump's pool: the rover drives the shelf, 0.48 m down, and deep water, 0.96 m down, stops it but not the signal [PLACEHOLDER; ASSUMPTION]. Water does nothing to the rover [ASSUMPTION]. A rover an older save left in the deep or in a model is back at the mouth [ASSUMPTION].
- Water (`VoxelWater`): columns tinted from #2c5e6b to #244858 by their known depth, no glow, a lighter edge and a ripple in steps. It takes an area, a level and a function for the ground, so a pit, a cistern or a ford can use it. It is opaque [ASSUMPTION]; sizes, steps and pace are [PLACEHOLDER].
- No height change, and only the arch's box changes: the ground uses smooth vertex normals, which removes the sawtooth shading along slopes, and a ground shader (assets/shaders/ground.gdshader) draws steep faces, over about 20 degrees [PLACEHOLDER], as strata in Ryan's reds (P1 #a8422b, P2 #8e3522, P3 #6e2617, D1 #c26b4a), a band every 0.25 m [PLACEHOLDER] with a wobble so the layers are not level [ASSUMPTION]. The strata cover 0.8 of the ground color, with a dark seam (0.85 over 0.18 of a band) and a wobble of 0.3 at 1.7 and 2.3 per m [PLACEHOLDER].
- Magma gets an orange glow, the one exception to the no-glow rule that Ryan approved: dark crust plates of about 0.9 m with cracks 0.12 m wide, in 0.125 m steps, drifting every 0.5 s by 0.35 of 0.25 m, crust (0.17, 0.05, 0.03), crack (1.0, 0.45, 0.07), hot (1.0, 0.8, 0.25) [PLACEHOLDER all]. Only the top face glows. No new light spill [ASSUMPTION]; the old amber lights stay.
- Shrubs vary by a position hash, so the random stream and the placement are unchanged: 6 muted green and ochre tints, width 0.8 to 1.0 and height 0.85 to 1.25 of the model [PLACEHOLDER], and 40 % use the looser mesa scrub bush from the pack instead of the bitterberry model [ASSUMPTION].
- The arch is drawn 1.25 times larger, box included [PLACEHOLDER]. Turning it to face the camera was tried at all four diagonals and read worse (a dark slab, or an edge), so it keeps its quarter turn [ASSUMPTION]. The bigger box moved the plants' hash, since shrubs keep clear of rocks.
- Buried reference blocks, the first digging reward (Ryan approved). A gauge block is a length standard and no sensor here measures length, so the blocks are angle blocks: they check the two instruments in degrees, the rover's steering encoder and the relay dish azimuth, and nothing else. Other quantities are refused with the reason [ASSUMPTION].
- The seed and the cell alone say which 2 m cells hold a block, 1 in 30 [PLACEHOLDER], so a reload or another PC rolls nothing. A cell gives its block the first time it is dug and never again, even filled and dug anew. The save lists the cells found and is refused if one holds no block. An older save loads with none, and its already dug cells give theirs on their next dig [ASSUMPTION]. Protocol 8.
- A block is certified at 15, 30 or 45 degrees [PLACEHOLDER], with U = 0.02 degrees at k = 2 [PLACEHOLDER]. Its true value is off the certificate by a hidden amount within that. Blocks belong to the farm and are kept and reusable, not used up [ASSUMPTION]. Nothing is spent or earned.
- Q checks a sensor with a block while the rover stands (an existing key, no input-map entry): the relay dish within 8 m of the mast [PLACEHOLDER], else the rover's steering encoder. A guest's check goes to the host as `check_with_block`. The log line gives the block, what the sensor reads, the error with its uncertainty, and the verdict against the MPE: within only if error plus U is inside it, outside only if error less U is outside, else unclear. U covers the block and the sensor's digit (GUM). The reading is the true angle plus the sensor's true error, so a check can show an error that zeroing against an off standard hid. It changes nothing: not the sensor's error, drift or the calibration log.
- A check uses the last block found [ASSUMPTION]. Finding one posts a log line with the hint, only to a player on the farm at the time [ASSUMPTION]; Q works for everyone. No new HUD and no model: no gauge block exists among the assets.
- Open with Ryan: kept or used up, a length sensor so real gauge blocks fit, and other finds (a temperature fixed point) for the other quantities.
- The ford, the first surface water (Ryan approved the gulch ford and a shallow wash under the arch). Where: a pool 12 m by 7.4 m at (63, 8.0), directly south of the mesa arch. The arch's own solid box covers z 1.75 to 4.25 and the hill it stands on has no room to cut a wash through it, so the pool sits beside it at its foot, not under it [ASSUMPTION]. The gulch on the farm is level ground and in use, so it was left alone. It is a short drive from the farm and clear of the plot, pad, spawn, gate, relay, calibration pad and tunnel mouth (a test checks each).
- A carve [ASSUMPTION]: the pool is cut into the land, by height, with one rule in Terrain. Away from it the land is unchanged (a hash test covers every point outside the cut). The numbers are [PLACEHOLDER]: water at 1.7 m; shallow floor 0.4 m below it, deep floor 1.0 m below it; lip 0.3 m above; deep ellipse (63, 7.9) radii (4.2, 1.2); cut reaches 1.6 widths out; fades in over 3.4 m north of z 4.3. The north bank by the arch is steep, about 37 degrees, so the 15 degree land test skips the cut and a ford test holds banks to 40 degrees.
- The cut moved the land hash (test_hills) and the plants hash (test_hill_dressing): plants and rocks keep out of the cut's reach, so no shrub, block or boulder stands in water. Reference blocks are unchanged: a wet cell cannot be dug, so no block there can be reached. Ore pockets keep out of those cells.
- The rover drives the shallows, at 0.7 of its speed and with no damage [PLACEHOLDER]. Water 0.6 m deep or more stops it with invisible boxes on the world layer, like the sump's, covering the deep cells but for slivers 5 cm wide no rover can reach, and 3.0 m over the water, so the rover cannot drive on from the high north bank [PLACEHOLDER]. The uplink does not see them. A rover put back on land goes south until its whole footprint is clear of the deep; one over it by a corner only is left to the physics [ASSUMPTION]. Row z 9.8 is the ford line: wet in the middle and drivable its whole width, tested and checked live. No swimming, flow or rain.
- Digging is refused in the water and within 1 m of it [PLACEHOLDER], with "Too near the water to dig.", and the dig outline is hidden there. An older save with dug cells there keeps loading and driving: the bed ignores them, so the water holds, and deep digging right beside the zone can leave a side of about 2 m per 1 m, and filling beside it can be refused, since a save with a steep side is refused [ASSUMPTION]. Nothing is added to co-op sync: the pool is constants, so host and guests agree on ground.
- Ore pockets, the second digging reward (Ryan approved: hinted by a survey reading, so a drifted sensor points to the wrong spot). 6 cells on a farm, 2 crystal ore each [PLACEHOLDER], picked by the seed alone from cells that can be dug and hold no reference block. A fissure gives 1 and the 8 fissures come back daily, so all the pockets are a day and a half of fissures, once. A pocket comes up on the cell's first dig, once only, with the same record and older-save rule as the blocks, and gives no XP [ASSUMPTION]. Protocol 10.
- V surveys while the rover stands on the farm. Its coil turns with the steering until the ground answers strongest, and the steering encoder reads the angle [ASSUMPTION]. The bearing is clockwise from north (-Z, up and to the right on the farm view), to the nearest pocket not dug up within 40 m [PLACEHOLDER], plus the encoder's true error. At 40 m the MPE of 4 degrees is 1.4 cells off, the 12 degrees the encoder can drift is 4 cells. The rover's own heading is taken as true [ASSUMPTION].
- The log gives the bearing and says it is good to the MPE if the encoder is within it; the distance, the true spot and the true error are never told. No usable encoder gives a reason and no reading. A survey costs no time or credits and changes nothing [ASSUMPTION].
- A teal line 40 m long shows the reading on the ground for 20 s [PLACEHOLDER], on that screen only. In co-op the host works the survey out with its own encoder and the place it has for the rover. Only the asking screen checks that the rover stands, as for digging [ASSUMPTION]. The line is 0.16 m wide, 0.16 m above the ground, in 0.5 m steps [PLACEHOLDER].
- Changing hills, rocks or the block odds moves the pockets. A save keeps the cells it found, so it still loads, and pockets that moved can be found again [ASSUMPTION].
- Open with Ryan: whether pockets ever come back, ore in each, survey cost, and an icon or sound for a find.
- Stone from boulders, the third digging reward (Ryan approved): the hit that breaks a boulder gives the farm 6 stone [PLACEHOLDER], so the four boulders give 24, once each. The stock is the farm's, like credits: shared in co-op, saved (an older save gets it for each boulder already broken [ASSUMPTION]), checked on load (a whole number from 0 to 100000 [PLACEHOLDER]) and shown to guests by FarmSync. The log says "STONE +6 (total)"; a guest sees no total. No new HUD, and the phone is unchanged. Protocol 12.
- B builds the chosen piece on the 2 m cell in front of the stopped rover (the cell dug and filled), or takes up the piece there for all its stone; N cycles wall, pad, channel and says which in the log [ASSUMPTION: B and N were free]. Costs 2, 1 and 1 stone [PLACEHOLDER]. A guest's press goes to the host as `place_stone`, which also works out where the rovers stand. A press asks to build or to take up, and the host refuses it if the cell is no longer as the screen showed. Taking up never loses stone (below the 100000 cap), and building and taking up on a cell again and again leaves the stock as it was.
- Refused with the reason: no stone; ground that can't be dug (the plot, pads, gates, props, the relay, the spawn, the land's edge) or is by a rock; a piece already there; off the ground. A wall is also refused where a rover stands (a footprint of 1.6 by 2.4 m) and where it would shut a rover in on all four sides [PLACEHOLDER; ASSUMPTION]. A pad or a channel may go under a rover, as it drives over them. A rover in the other place is not counted. A cell with a piece can't be dug or filled; take the piece up first.
- Wall: stone boxes in the boulders' palette (#807a73, #6b665f), 1.1 m over the cell's middle and down to its lowest corner, 95 % of the cell wide [PLACEHOLDER], so a slope hides none of it and nothing floats. It is a StaticBody3D on layer 1, as the rover collides with, and not on layer 3, which the uplink's rays use, so it blocks the signal only as far as the signal's own mask does (it doesn't) [ASSUMPTION].
- Pad: four slabs of 1 m, 0.16 m thick, each tilted to the ground under it, in two greys. The ground's height is unchanged, so the rover may sink about 0.1 m into one [ASSUMPTION]. Channel: dark basalt slabs (#232832) with lips (#495261) 0.3 m high on the sides that don't meet another channel, a groove to drive in. It does nothing else: `GameState.channel_cells()` lists them for the water to come. No water is made.
- Open with Ryan: how much stone, what each costs, whether a pad should level the ground (and so be a place for a pump or a pad), and what runs in a channel.
- Water in dug pits (Ryan approved: pits hold water, a stepped column tint, the rover drives shallow water and deep water blocks it, dug ground stays). It is worked out from the dug steps, the stone pieces and the land alone: nothing is saved, sent or random, so every PC finds the same water. Drawn with `VoxelWater`, in #2c5e6b to #244858, no glow.
- What triggers a recompute: only a change to the dug steps (`GameState.dug`) or to the cells holding a channel piece. The view checks this when `terrain_changed` or `stone_changed` fires, by comparing copies of both with what it last worked from (a plain equality, no hash). A boulder, a wall or a pad changes neither, so it costs nothing, and neither does the second signal of a load. Any number of changes in a frame make one look, put off with `call_deferred` to the end of the frame. `_ready` looks at once, so the water and its blocks exist before the first physics step of a loaded farm [ASSUMPTION]. Nothing runs per frame.
- The ground seeps [ASSUMPTION]. Dug cells joined side to side or corner to corner, each 3 steps or more down (SEEP_STEPS 3 [PLACEHOLDER]), are one pool. Its water level is 1.0 m under the lowest natural ground in it (TABLE_M 1.0 [PLACEHOLDER]), but never above the lowest ground round it, so water lies level, never floats and never spills over a rim; the border between a wet and a dry cell follows the lower of the two, and the test samples it along its length. A pool the level does not rise 2 cm above its floor (MIN_DEPTH_M 0.02 [PLACEHOLDER]) is dry. Changed from 2 steps and 0.5 m after review: a wet 3 step floor was deep, so the rover could not reach the middle to dig the 4th step. Now 2 steps is dry, 3 is shallow (0.5 m) and 4 is deep (1.0 m), and a test digs a 4 step cell on flat wet ground with every 3 step cell round it not blocking.
- Depth follows: a 3 step pit is 0.5 m of water, shallow, and only 4 steps is deep (0.6 m or more, as the ford) [ASSUMPTION]. Shallow water slows the rover to 0.7 as the ford does, from 0.1 m of depth (WADE_MIN_M [PLACEHOLDER]). Deep water stops it, and a walker, with invisible 0.5 m boxes merged along x on the ford's layer, from 1.0 m under to 3.0 m over the water, and `Terrain.is_deep` also counts pit water, so the ford's own rules for a rover that ends up in deep water still apply. The box's depth is worked out once per 0.25 m lattice point, not per box.
- Getting out when a dig turns the ground under someone deep [ASSUMPTION]. Rover: the nearest spot in any direction (24 directions, 0.25 m steps, up to 16 m, 0.1 m clear) where its whole 1.6 by 2.4 m box, nose included, is clear of pit water and ford blocks (an oriented-box test), then rechecked against rocks and stone walls; the ford's `clear_of_deep` and its behaviour are unchanged. Walker: the nearest spot where its 0.3 m capsule is clear (same search), moved at once, speed zeroed, and `CoopWalkers.moved` called so a guest's reset watch does not pull it back. Both run when the deep blocks change, and tests stand a rover and a walker where it turns deep, and dig from all four sides at 1 to 3 m.
- A stretch's water draws only its own cells (the level is -INF elsewhere), so separate water in the same box is not drawn twice or stale. Channels [ASSUMPTION]: a channel in or touching a wet pool carries a film 0.08 m over its floor along its whole run (FILM_M [PLACEHOLDER]), whatever the rims; it rides the ground, so it is not level, and is too shallow to slow a rover. Dimples of exactly 1 step touching a fed channel, lower than it, fill to their own rim; a 2 step cell does not. An unfed channel carries nothing, and taking a stone away stops its film at once.
- Digging and filling stay possible in wet pits, so nobody is trapped: filling a pit down to 2 steps dries it. No new saved state, so no protocol change.
- Cost, measured on 287 dug cells with six pits (work out, blocks, and the view's redraw of its VoxelWater, in the editor's headless run, one machine). Before the review: working out 10.5 ms, blocks 107 ms, full view build 284 ms, one-cell change 147 ms, no change 122 ms. Now, same fixture and old constants: 1.3 ms, 5.6 ms, 74 ms, 21 ms, about 10 ms by one measurement; with the new constants (45 wet cells, 9 blocks, not comparable) 0.7 ms, 1.0 ms, 30 to 87 ms for a full build on load, 7 ms for a one-cell change. The later probe showed a no-change look costs microseconds, as the test proves nothing is recomputed. So a dig is well under 50 ms; the first build on load is 30 to 90 ms, mostly VoxelWater drawing, once. Timings are told by the test, never asserted, as a busy machine says nothing about the code.
- Doubt, not settled: a guest's walker is teleported out of a pit locally. The host judges its next move against the burst budget (12 m) and its land and height checks; a short move is accepted, and one that is refused is tried again each time the host puts the walker back. Only a pit more than 12 m from its shore could still hold a guest.
- Open with Ryan: whether a wet pit should seep slowly after a dig, whether channels should need a downhill run to carry water, and whether deep water should ever be swum.
- Playtest text fixes. Humidity differences (sensor error, MPE, U) print as "percentage points", since SP 811 does not allow "% RH" and a difference of two relative humidities is not a share of the reading [ASSUMPTION]. Soil moisture keeps "%", and the phone HUD is unchanged. tools/check_sp811.py is not taught a rule: it cannot tell an RH difference from an absolute RH by text alone.
- One overdue wording everywhere: "OVERDUE since day N", N being the day after the due day, so never "day 0" [ASSUMPTION]. `DriftingSensor.overdue_text` makes it.
- The Sentinel's rules ("Lights low (L), creep, stop short.") go to the phone log once per sighting, the first time the rover is within its 8 m, before any scare line; no speed readout. A bolt or a catch starts a new sighting. The told flag is not saved [ASSUMPTION]. A failed catch with a reading inside the 5 % cup band adds "The hygrometer read N %. Was it right?" to the host's phone line, so guests get it with the phone log and the protocol is unchanged [ASSUMPTION].
- Terrace models (models only, not placed; Ryan's terrace pack as layer grids in `tools/voxgen/sheets/`): ramp, mid deck, upper bluff, endcap and switchback are built voxel for voxel from his scripts; letters map to the repo's colors (P1..P4 the boulders', D1, K1, F1/F2, EC the teal, S shadow) and O1 is his `#C97A3B`. [ASSUMPTION] The rim overhang shelf had only a summary: its Z=2 cells under the S recess (X=3..6, Y=2..3) are P1, so the recess does not float, and X=0 and X=9 are empty at Y=2..3 as written. Its other layers, Z=0's two rows and the empty cell at Z=1, Y=1, X=9 included, are the summary's. [ASSUMPTION] The upper bluff was built too, as it belongs to the pack. [ASSUMPTION] The switchback follows `build_terrace_switchback_vox.py`, the later of his two scripts by file time (4 s) and the one with EC in it as his summary has (8 voxels; the other has 2). It does not match his summary on every row (Z=0, 1, 3, 6, 7 and 11 differ); the other script matches those rows but not the EC, so neither fits. Open with Ryan: which is final? Ramp: his summary and his grid disagree (the summary's steps rise toward +Y at Y=9-z; the grid's shadow is at Y=z-1 with the mass toward -Y); the grid was built. Open with Ryan. [ASSUMPTION] Part `rock`, EC as `emit_crystal`; the border pass puts S around EC (8 voxels each, under the 9-voxel cutoff). Doubtful: the ramp does not read as a ramp, and the S cracks and recess read near black.
- Cistern. The farm's water cistern holds `GameState.cistern_liters` (saved, so old saves load full; a new farm starts full). It runs down with time and fills again at every 06:00, once per day, by every path that starts a day (they all go through `GameClock.advance`). Time-based, so frame rate and step size do not matter. All [PLACEHOLDER]: capacity 600 L; a draw of 0.16 L per growing plot per hour. 36 growing plots use about 140 L a day, a full plot of 144 about 550 L (92 % of the tank), so with these numbers it cannot run dry in play. [ASSUMPTION] The draw runs around the clock, not only in daylight. [ASSUMPTION] Only plots still growing draw; a ripe crop is not irrigated. [ASSUMPTION] The refill is the whole tank at 06:00, as Ryan said it refills overnight.
- Cistern, what is shown. Inspecting it adds "Cistern: 420 L of 600 L." (with " Empty." at 0) to its line, in SP 811 units. A sight glass on the tank (`CisternGauge`: a steel frame, a dark slot, water in #2c5e6b going to #244858 as it falls, 20 steps [PLACEHOLDER], no glow, the water drawn unshaded so it reads in the tank's shade, and dimmed with the farm's ambient light so it does not glow at night) shows the level. Guests see the host's level through the whole-farm sync that already carries the saved variables, so the protocol is unchanged [ASSUMPTION]. The phone HUD is untouched.
- Open with Ryan: what an empty cistern does to the crops. Nothing does yet: moisture, growth, crops and money ignore the level, and the level stops at 0. Whether crops dry out, irrigation stops, or the player must haul water is his to choose.
- Suit colors in co-op. Each walking character has its own suit, the same on every screen, with no protocol change: the color comes from the roster every screen already has (`CoopSession.players`, the host first, then guests in join order) and the number in a guest's id. The host and solo stay orange #d9772b [ASSUMPTION]. Guests have 4 [PLACEHOLDER] suits: blue #2b4fb0, light lilac #d9b8f2, green #2f7a3a, off-white #e8e6df, apart in lightness as well as hue and none teal, amber or red. A guest prefers the suit for its id number (player_2 the first); if an earlier player in the roster has it, it takes the next free one. So someone leaving recolors no one unless two had shared a preference, and no two present players share a suit, as MAX_PLAYERS leaves at most 3 guests [ASSUMPTION]. A rejoining guest keeps its id and so the color it prefers. Boots, pack and visor are unchanged; shoulder pads are the suit 25 % darker.
- Walker model: the arms hang from the shoulder and swing against the legs, up to 0.45 rad [PLACEHOLDER]; two side tanks and a mast on the pack; the mast stays under the head's top, so the model is still 1.6 m tall. Visual only, no change to the collision.
- Terrace rows on the hills. Ryan's `terrace_mid_deck`, `terrace_upper_bluff`, `rim_overhang_shelf` and `retaining_wall_endcap` stand as 11 rocks in four rows [PLACEHOLDER] (`HillDressing.ROCKS`), seated, solid and undiggable as the other rocks are. In a row they touch, so nothing is caught in a gap; each row's back is to its hill and its front faces downhill toward the camera [ASSUMPTION]. They block the uplink on the hills as the other rocks do; no level ground loses the relay (tested). The plateau's rim has none: it is under 2 m, the least height for rocks [ASSUMPTION]. The ramp and switchback wait for Ryan.
- Plants and hidden ore pockets near the rows moved, as with earlier rocks; a save keeps the pockets it found. A save with a stone piece where a rock now stands loads and the piece can be taken up, but nothing new is built there [ASSUMPTION].
- A reference block whose cell is now under or beside a terrace piece can't be dug up, as beside the other rocks. A rover moved out of a rock now ends clear of every rock, not only the last one.
- Players getting out of the rover each try a side of their own first, by their place in the roster (left, right, behind, in front), so two who press F at once don't stand on one spot unless a side is blocked: the next one tried may be the other's own. A spot someone stands on is used only if no other is clear.
- The edge of the land stops a driving rover, one wheelbase in, where a load already put it. Before, it could drive off and fall, and beyond 500 m down the host's word of it ended every guest's session. The 500 m limit stays.

- Pit seep (Ryan, Nov 25): a pit no longer fills at once. Ground water rises 0.25 m a day [PLACEHOLDER] from the pit floor and stops at the level the pit would reach in the end. The host works it out on its clock (every 0.005 day; a long sleep fills at once) and saves it as `pit_seep`; guests are told. An old save starts with full pits. Review: the water shows in whole centimeters rounded down, never above its end level, and exactly at it once reached; a seep change is sent only when that shown water moves, and a dig sends one only if the numbers changed.

## Cobalt Sentinel: real care numbers (2026-11-25)
- Ryan: the Sentinel (real species Cyriopagopus lividus, formerly Haplopelma lividum) uses real cobalt blue tarantula care figures instead of invented ones. Sources and URLs are in `_source` in `data/tarantula_species.json`.
- Temperature: four sources read 20-26 °C (The Tarantula Collective), 23.9-27.8 °C (Exotics Source, 75-82 °F), 23.3-27.8 °C (The Defiant Forest, 74-82 °F) and 25-30 °C (Bantam Earth). All four overlap at 25-26 °C. The game has one ideal, so it is 25 °C, the low end of that overlap and the midpoint of the 24-26 °C overlap of the first three (was 22 [PLACEHOLDER]).
- Humidity: 75 to 85 % in two sources (The Tarantula Collective's figure is from its breeding section; its general care text gives none), and a third says 70 to 80 %. Ideal is the midpoint, 80 %, unchanged but now sourced.
- Tolerances (±3 °C, ±8 %) and lag_reduction_pct (25) are still the art bible's and are [PLACEHOLDER]; no source gives them.
- Molt: only one source gives an interval, 1 to 7 months, stored as `molt_interval_real_days_range` [30, 210] (real-world days), and it is not used by the game yet. No source gives days by life stage or a premolt length, so `molt_days` and `premolt_days` stay unset [PLACEHOLDER]. The tank still molts on the playtest pace (`GameState.PLAYTEST_MOLT_DAYS`).
- Left for GameState.gd (another PR touches it): the comment on `PLAYTEST_MOLT_DAYS` says to use the species' molt_days; it stays correct until a sourced value exists.
- Ore elsewhere (Ryan, 2026-11-25): a dug ore pocket stays empty for good, and the farm grows a new one somewhere else a few days later (`OrePocket.REGROW_DAYS` = 3 [PLACEHOLDER]), so the live count never passes the original 6. The host draws the cell on the morning it is due, from the seed, the dug pocket's cell and the count of pockets grown so far (`OrePocket.replacement`): at least 10 cells away, diggable, dry, no reference block or stone piece, and never a dug cell, a found pocket or a live one. Growth stops at `OrePocket.MAX_NEW` grown pockets so the save stays loadable. A save from before this change gives each dug pocket a due day three days after it loads. The result is saved (`new_pockets`, `pocket_pending`) and reaches guests with the rest of the farm, so a reload or a guest never re-draws. Survey counts the new pockets like the first.


## Gauge block set (Ryan: found blocks are kept and reusable; "like 81 pieces of different sizes to make a grade 00, 0, or 1 set")
- Every buried reference block is also one piece of the standard 81-piece inch gauge block set, so the angle check (Q) and the collection use the same find. Composition: 9 of 0.1001-0.1009 in, 49 of 0.101-0.149 in, 19 of 0.050-0.950 in, 4 of 1, 2, 3 and 4 in = 81 distinct sizes. Sources: https://www.zoro.com/starrett-gage-block-set-01001-4000-in-81-pcs-rs81b/i/G2756442/ and https://littlemachineshop.com/products/gage-block-set-rectangular-81-pieces (also Fowler's 81-piece set). Code: `scripts/metrology/gauge_set.gd`.
- A block's size and grade come from the farm seed and its cell, drawn after the angle so the angles and true values are unchanged. Grade is 00, 0 or 1 at 15 %, 35 % and 50 % [PLACEHOLDER]. That naming is the game's own (Ryan's choice); ASME B89.1.9 names its grades K, 00, 0, AS-1 and AS-2.
- The size draw is kind, so a full set is reachable [ASSUMPTION]. A plain uniform draw needed about 400 blocks on average to hold all 81 sizes, and on some farms never would. Now each block's drawn size is only a first choice: `GaugeSet.pieces` places the found cells best grade first, then by x, then by y (a fixed order, not the order found). A block whose drawn size is already held takes the next free size up, wrapping round. The first 81 placed blocks, which are the best 81 found, make 81 different sizes; any block after them keeps its drawn size and, being no better than a placed one, adds nothing. It depends only on the seed and the set of cells, so host, guest and a reload agree, and nothing new is saved.
- Why best grade first: with a position-only order a newly dug block could displace others and make a full set's grade worse. With the grade sort, adding a block never lowers the number of sizes held and never lowers a full set's grade (the set is always the best 81 found). Which size a particular block fills can still shift when another is found, so only the grades of the set are guaranteed, not each size's. A find is NEW if the set gains a size, BETTER if the sizes held are the same but the grades are better (more pieces of the best grade where they first differ), else DUPLICATE. The phone log names the size the block actually took.
- So a full set needs 81 blocks, and a grade 00 set still needs luck: every placed piece must be grade 00, so it takes about 81 grade 00 blocks, roughly 540 blocks at 15 % grade 00 (or fewer if the spares are dug on purpose).
- Every block is kept (found_blocks keeps every block). Once the set is full, a further block only helps if it is better than the worst of the best 81, which it then pushes out; this is how a full set's grade improves [ASSUMPTION]. A farm that arrives all at once (a load or a join) logs one summary line, not a line per block.
- The set's grade is that of its worst piece [ASSUMPTION]: one grade 1 block makes a grade 1 set. Only a full 81 has a set grade; short of that the phone shows the count and the worst piece so far.
- Nothing new is saved: the set is worked out from `found_blocks`, which is already in SAVED_LATER and which `farm_dict_problem` already refuses unless every cell holds a block. So an old save loads with an empty set, a made-up piece cannot be loaded, and the host owns it. A guest is told through the farm it is sent, and no guest command names a piece; its dig goes to the host.
- Shown on the phone as one line under the molt row, "GAUGE SET n/81 ..." (hidden until a block is found), and a second log line on each find says the size, grade and whether it is new, better or a duplicate. No restyle.

## 2026-11-25: Four looks fixes (Ryan)
- **Suits:** unchanged. Each player already has a distinct suit by roster place (host orange, guests blue, lilac, green, off-white), the same on every screen through `WalkerModel.suit_for`. A test now pins the host and first guest apart. **Boots** are `BOOT` #6b7686 (were the dark gear #1d222b) [PLACEHOLDER]; gloves and pack stay dark.
- **Basalt:** `TunnelRock.BASALT` and the copy in `stone_pieces_view.gd` go from #232832 to #353c49 [PLACEHOLDER], still darker than the floor (#495261). No basalt color is in `terrain.gd` or `hill_dressing.gd` (the farm's basalt columns are Ryan's models).
- **Tunnel arch:** the flat 2-slab lintel is now two stepped courses (0.7 m in per course, `ARCH_STEP_M`) under a capstone, so the opening reads as an arch. Pillars and the signal box are unchanged, so the rover and walkers pass where they did; nothing is drawn or solid below `ARCH_LOW_M` (2.3 m) between the pillars. The whole lintel still fades when the rover is near [PLACEHOLDER].
- **Cistern glass:** slot 0.5 x 1.2 m (was 0.3 x 1.0) in a 0.62 x 1.32 m frame, and the gauge sits 0.1 m lower on the tank (y 0.2) so it stays under the lid [PLACEHOLDER].

## 2026-11-25: Stone pads level the ground, walls follow the slope (Ryan)
- **Pads:** a group of pads (touching, corners too) is levelled only if the whole group can be: every point of it within 0.75 m of the natural ground (`PAD_SHIFT_M` [PLACEHOLDER]) and no pad on a dug cell or by the water. A group that qualifies is one flat top at the mean of its natural ground, rounded to 1/256 m, so it is worked out again from the saved pieces alone and host, guest and save agree (`Terrain.pad_levels`, set by `GameState` as `Terrain.level_points`); the ground a meter past the edge ramps to the land as it was. A group that does not qualify follows the natural slope: it is never refused on load and never reshaped, so an old save with a long strip up a hill or a pad on a dug cell loads as it was. Steepness is checked per group when a pad is placed ("Too steep to level."), so one steep group never stops a pad elsewhere; a pad next to a group that cannot be levelled is refused. Taking a pad up may leave a group unlevelled, or levelled differently; the ground follows at once and what stands on it is lifted (rovers and players that are in the tunnels are left alone). A pad is refused where a rover, a player on foot or (not checked) a robot stands on any cell of the group, and where its edge would be too steep for the rover to climb (`PAD_STEP_M` 0.9 m, the rover's 45 degree floor [PLACEHOLDER]); digging beside a pad is refused the same way. The edge rule is checked only when placing a pad and when digging beside one, not on take-up or load, so an old save or a take-up can leave a steeper edge. Joining pads that would move an existing pad's top by more than 0.75 m is refused; in practice a guard, since hills rarely reach it. Guests are told through `terrain_changed` when pad levels change (no new saved variable). The ground under a pad still cannot be dug, filled or tilled. Pit water is settled again by the host when a pad moves.
- **Walls:** a wall already stood on the ground cell by cell (base at the lowest of its 9 points, top 1.1 m over its middle, solid box to match), and no rule refused it for slope: what refused a wall straight ahead of the rover was level ground, where nothing is built (the farm's 33 m, the relay and the road), not the hills. Kept: stepped tops, one per cell, so what is drawn is what blocks. New refusals for walls and pads: by the water, and for a wall where the ground rises or falls over 1.5 m across its cell (`WALL_RANGE_M` [PLACEHOLDER]; hills alone come to 0.5 m, so only a dug side or a pad's edge can reach it). **Open with Ryan:** whether pieces may go on the level farm ground itself.

## 2026-11-25: The host checks what a guest says about where it is
- A guest's walker or rover pose, or a command at a cell, is judged by the host before it is taken. No wire change, so the protocol stays 13 [ASSUMPTION]. A pose that is the wrong shape (not 5 or 6 numbers, a number that is not a float) still drops its sender; a well-formed one that is not real (NaN, infinite, beyond 500 m), off the land (a rover on the farm more than 2 m [PLACEHOLDER] past the 80 m edge; a walker off land or in deep water), above a speed (walker 5 m/s, rover 7.5 m/s) or farther than the distance allowed since the last one is only refused: the host keeps the last good place and never drops the guest for one packet. A refused rover pose ends that drive and the guest is told where the rover is. A refused walker pose is held: everyone else sees the walker at its last good place, and the guest's own screen only snaps back once it is more than 17 m (SNAP_M) from it. A refusal is logged at most once every 5 s [PLACEHOLDER] for each guest.
- The jump allowed at once is now 18 m for both a walker and a rover (was 12 and 15) [PLACEHOLDER], because the dig that floods a spot sends either up to 16 m (`PIT_SEARCH_M`) and the host used to refuse that. Other jumps need nothing: getting out is placed by the host, and the rover entering or leaving the tunnels, a join or a loaded farm all clear what the host remembers, so the next pose starts from the new place. The walker snap distance is 17 m, still under the jump.
- A guest's command at a cell (`dig`, `fill`, `till`, `plant_crop`, `harvest_crop`, `place_stone`, `adjust_setpoint`) is refused with "That spot is too far from the rover." if the cell's middle is more than 6 m [PLACEHOLDER] from where the host has the farm's rover (the rover digs 2 m ahead, a cell is 2 m, and the host's word lags a little). A guest on foot can do none of these already. Not judged: the host's own commands, the rover in the tunnels, a rover whose place is not known. Commands that carry no cell (survey, check, collect) already use the host's place for the rover.

## 2026-11-25: Skills go to level 99 (build order step 1 of quests_levels_story.md)
### Ryan chose
- Levels go to 99 on a geometric curve, about 150 hours to 99 in one skill; an old save loses nothing (docs/design/quests_levels_story.md §10, decisions 3 and 5).

### Agent's notes (flagged for Ryan, not his words)
- **The curve** (`data/skills.json` `level_curve`): going from level n to n + 1 costs 50 × 1.10^(n − 1) [PLACEHOLDER], top level 99. Totals: level 2 is 50 XP, 10 is 679, 25 is 4 425, 50 is 52 859, 75 is 577 634, 92 is 2 921 662, 99 is 5 693 968. All three numbers are data; the code reads them.
- **XP sources are today's × 5** [PLACEHOLDER], the table in §2.3: `calibrate_player` 50, `calibrate_found_oot` / `calibrate_on_time` / `calibrate_clean_tur` 25, `clean_audit` 100, `buy_standard` 75, `calibrate_standard` 100, `collect_spool` 50, `slot_spool` 25, `mine_fissure` 10, `till` 5, `build_robot` 250, `commission_robot` 125, `robot_job` 5, `calibrate_robot` / `calibrate_robot_player` 25.
- **Tier multiplier** (`calibration_tier_xp`): every XP source of a calibration is multiplied by 1, 1.5, 2.5 or 4 for a Tier 0, 1, 2 or 3 standard [PLACEHOLDER], rounded to a whole XP. The tier is that of the standard the work was checked against, so a standard on the bench is scaled by the standard above it. Built now because it is a rule about sources that exist and no later step owns it.
- **Open: the hour budget is not met.** §2.3 says so itself: × 5 fits levels 1 to 25 only. Paid jobs, crops and quests give no XP until steps 2 and 5, and the spreadsheet pass has not been done. Until then the high levels are far out of reach by play. That is a gap, not a choice.
- **Effects** (`level_curve/effect_share`): a level has 25 % of an effect's full cut at 10, 50 % at 30, 75 % at 60, 100 % at 99, straight lines between, 0 at level 1 [PLACEHOLDER]. `full` is what old level 10 had: bench time 72 %, as-left residual 45 % (floor 0.5 kept), molt time and steering wear 27 %. Operator uncertainty's `full` is 70 %, not the 90 % that nine old levels of 10 % add up to: its floor of 0.3 was reached at old level 8, so 70 % is what an old level 10 really had, and the floor is reached exactly at 99. The SKILLS view shows effects to 0.1 % because early levels move them by less than 1 %.
- **Unlocks keep their level numbers** (§2.4): `molt_on_phone` at Husbandry 3 (105 XP, was 150) and `budget_view` at Uncertainty 5 (232 XP, was 500). With sources × 5 they open much sooner than before [ASSUMPTION that this is wanted; they are early teaching tools].
- **Robot gates moved, so they cost about what they did** [PLACEHOLDER] (`data/robots.json`). Left alone, building one robot (250 XP, level 5) would have opened the second robot and the CALIBRATE card at once. A second robot needs Robotics 10 (679 XP; was level 3, 150 XP × 5 = 750), each further robot 9 more levels (was 2). The CALIBRATE card needs Robotics 15 and Calibration 10 (was 4 and 3). COLLECT SPOOL stays at Robotics 2 and the second card slot at 2: one built robot opened both before and still does. Known gap: the levels are linear and the curve is not, so a fourth robot (Robotics 28, 6 055 XP) costs a little more than before (old level 7, 5 250 XP after × 5). The design moves robots to the lab level in step 9 anyway.
- **Old saves** (§2.5). `SaveGame.VERSION` stays 1: raising it would refuse every old save. The farm saves a new field, `skill_curve` (2). A save without it is from the 10-level curve and is converted as it loads, farm skills included: XP × `old_curve/xp_factor` (5 [PLACEHOLDER]), which never lowers a level (old level 10, 2 250 XP, becomes 11 250 XP, level 34). A save with any other `skill_curve` is refused.
- **Effect floor.** Conversion also stores `skill_effect_floor`: per owner (a player id, or the farm) and skill, the share of the full effect the save had, 0 to 1. Where a skill has two effects the larger share is kept [ASSUMPTION], which can give the other effect slightly more than it had, never less. An effect uses the larger of the floor and its level's share. Nothing else writes the floor, so it never rises and a new farm has none. A converted save, saved again, is a new save and is not converted twice.
- **A guest's own file** (`user://coop_player.json`) now says `"curve": 2`. A file without it has its XP × 5 when read. **Open:** the effect floor is the host farm's, so a returning guest keeps their floor on a farm that knew them, but a guest's file carries XP only; on a farm that never knew them they get the level's share. A host on this build and a guest on an older one is not handled (the co-op protocol number is unchanged) [ASSUMPTION: everyone updates together].
- **Not built, as told:** no lab level, no quests, Instrumentation stays a farm skill with its XP, jobs and crops give no XP yet.
- Design doc nits folded in: the conversion factor is a placeholder to be set again with the sources; "a second way through every gate" now names the lab-level gate only; the lab-size multiplier does not apply to quest lumps; quest gates apply from step 5, the unlock table's from step 9.

## 2026-11-25: Jobs and crops give XP, and each player's work is counted (build order step 2 of quests_levels_story.md)
### Ryan chose
- A paid job gives the player who finishes it pay ÷ 2 as Calibration XP, plus pay ÷ 4 as Uncertainty XP when it is on time and traceable; the job's discipline is not used. Crops give XP, to Field Ops until Agronomy exists (docs/design/quests_levels_story.md §2.3 and §9 step 2).

### Agent's notes (flagged for Ryan, not his words)
- **Job sources** (`data/skills.json` `xp_sources`, all [PLACEHOLDER]): `job_done`, Calibration, 0.5 XP per credit; `job_clean`, Uncertainty, 0.25 XP per credit, only when the job was on time and traceable. A source with `per` is a rate: the code multiplies it by the credits and rounds to a whole XP.
- **"Pay" is the credits the job paid, after any cut** [ASSUMPTION]. A late job (50 % cut) or an untraceable one (75 % cut) still gives Calibration XP, on the smaller pay, and no Uncertainty XP. A Trusted job (100 to 150 CR) done clean gives 50 to 75 Calibration XP and 25 to 38 Uncertainty XP; an Accredited one (320 to 400 CR) 160 to 200 and 80 to 100. The other reading, XP on the pay offered, would make a botched job worth as much Calibration XP as a clean one.
- **A job the hired manager finishes gives no one XP**, as with every other source.
- **Crop sources**, all to Field Ops and all [PLACEHOLDER]: `plant_crop` 5 XP for a planting that works (the same as `till`); `harvest_in_spec` 0.25 XP per credit of the crop's price, for a harvest in spec only; `sell_crop` 0.25 XP per credit of what Lin pays for the bin, off-spec crops at their lower price, before fronted seed is taken out (a fronted seed is a loan, not a worse crop). A biscuit reed (24 CR) is 5 + 6 + 6 = 17 XP from seed to sale; a 69 CR crop is 5 + 17 + 17 = 39. §4.1 lists these three as Agronomy's ways to earn; the numbers are mine.
- **Who earns:** the player who plants, the player who harvests, the player who sells. The bin is shared, so the seller gets the sale XP for crops someone else harvested [ASSUMPTION]. To name the player on the host, `plant_crop`, `harvest_crop` and `sell_harvest_to_lin` gained a last `player_id` argument, which `FarmCommands` fills in as it does for `till`. Robots do not plant or harvest, so there is no robot case.
- **The counter** (§5.3) is `GameState.action_counts`: player id → source id → `{ "count", "xp" }`, whole numbers. `_award_xp` is its only writer, so every source is counted, old ones too, from this build on; nothing is counted backward from old logs. It counts the acting player for a farm skill's source as well (who bought the standard), with the XP the farm got. It is counted only when XP is given: an off-spec harvest, a job that paid 0 or the manager's work are not in it. Read with `action_count`, `action_xp` and `crop_xp` (the total from sources marked `"crop": true`). `sell_crop` counts sales (bins), not crops, so a quest that needs crops sold must not read it. Sale XP is rounded once per bin and harvest XP once per crop, so at very low prices the two can differ by batching.
- **`till` is not marked as a crop source** [ASSUMPTION]. Step 4 says "`till`, `dig` and the rest move to their new skills from here on", so XP from tilling before step 4 stays Field Ops, and only planting, harvesting and selling move to Agronomy. Tilling is still in the counter by its own id, so this can be changed at step 4 with no loss, for tilling done from this build on.
- **Saved and synced.** `action_counts` is a farm field added after version 1 (`SAVED_LATER`): a save without it loads with nothing counted and keeps its XP, and `SaveGame.VERSION` stays 1. A save whose counter is the wrong shape is refused. The host's farm snapshot carries it to guests like every saved field, so the co-op wire and protocol number are unchanged. A guest the farm forgets (`_forget_a_guest`) loses their count with their XP.
- **Open: the counter is the farm's, not the guest's.** A guest's own file (`user://coop_player.json`) carries XP only, as before. So at step 4 the move to Agronomy can be exact on the farm where the crops were grown, but a guest's file will still hold that XP as Field Ops. Step 4 needs a rule for it (carry the crop XP in the guest's file, or convert only on the farm). Not decided here.
- **Not built, as told:** no lab level, no Agronomy, no quests, no `crops_sold_in_spec` or purchase counters (§5.3 gives those to the quests). XP for buying from Kestrel is not in step 2 either.
- **The hour budget** is still not set: these rates are the design's rule and my first guesses, and wait for the spreadsheet pass with the rest.

## 2026-11-25: The lab has a level (build order step 3 of quests_levels_story.md)

### Ryan chose

- The design (`docs/design/quests_levels_story.md` §3 and §9 step 3): one lab level for the whole farm on the skills' curve, its feeds, the ×1 / ×3 / ×8 multiplier by lab size, shown on the SKILLS view and the phone, no gates yet, and the save conversion that ends Instrumentation.

### Agent's notes (flagged for Ryan, not his words)

- **The feeds** are `lab_xp_sources` in `data/skills.json`, every value a [PLACEHOLDER] from §3.2: a traceable calibration by a player 25 and by a robot 10; a standard bought 75; a standard calibrated on the bench 100; a finished paid job 0.5 per credit paid; a clean audit 250; a certificate back from OIRM 200; a spool collected or slotted 25; a robot built 250, and 250 again when it is commissioned; a lab area fitted 150; the lab grown 500. They are a list of their own, not `xp_sources`, because they name no skill.
- **The multiplier** is `lab_level/size_xp` (small 1, medium 3, large 8) [PLACEHOLDER], read by the lab's size at the moment the XP is given, and applied to every source. Quest lumps are to skip it (§3.2.1); there are no quests yet, so nothing skips it. The XP for growing the lab is given after the lab has grown, so it is multiplied by the new size [ASSUMPTION].
- **Tier counts too** [ASSUMPTION]. The three calibration sources and the standard bought are also multiplied by `calibration_tier_xp`, as the skills' calibration XP is and as Instrumentation's two sources were: by the standard used, or by the standard bought. A player who calibrates a standard gets both the calibration's 25 and the standard's 100.
- **Too soon gives none** [ASSUMPTION]. Lab XP for a calibration follows the skills' rule: traceable, and not within half the interval of the last one. Without that, calibrating one probe over and over would level the lab.
- **Whose work.** Anyone's: a guest's, the manager's and a robot's work all feed the lab. It is counted in `action_counts` for the player who did it (a robot's for who programmed it), never for the manager, and not for what no one player did: a clean audit, a certificate coming back, the lab grown.
- **The conversion** is marked by `skill_curve`, now 3. A save with no marker (10-level curve) gets stage 1 and then stage 2; a save that says 2 gets stage 2; a save that says 3 gets nothing, so re-saving cannot credit twice, and a new farm starts at lab level 1 with 0 XP. `SaveGame.VERSION` stays 1.
- **What stage 2 credits**: each `cal_log` record that is traceable and was not too soon (a robot's at the robot's rate, with the standard's tier), each `job_log` result by its pay, and each `audit_log` report marked clean, all at today's values; then the farm's Instrumentation XP one for one (after its ×5 on a 10-level save). The lab's size is not counted, because the logs do not say how big the lab was when the work was done [ASSUMPTION]. Certificates, spools, robots, areas and growth are not credited backward: step 3 names three logs. So an old large lab starts lower than the same work would earn it now. **Question for Ryan:** credit old logs at the lab's size on the day of loading instead? A log record from before `traceable` was written counts as traceable if it names a standard, and an audit from before reports were marked clean counts as clean if it passed.
- **A robot built or commissioned** [ASSUMPTION]. §3.2 says "A robot built or commissioned, 250". This build gives 250 when the robot is built and 250 again when it is commissioned, 500 for one robot. **Question for Ryan:** did the line mean one event, 250 once?
- **A lab area pays once.** `lab_areas_paid` keeps, for each discipline, the most spaces its area has had; `lab_area` XP is given only for a space past that, so clearing a space and fitting it again gives none. It is saved and synced with the lab's other fields; a save without it marks the spaces it has as paid, and so does a new farm's starting areas. The XP is counted for the player who fitted the space.
- **Instrumentation is gone**: from the skills list, its two sources (`buy_standard`, `calibrate_standard` keep their ids and feed the lab), its saved XP and effect floor, and the robot build check. `data/robots.json` asked for Instrumentation level 1, which every farm met, so no robot is harder or easier to build. The lab level takes that gate over at step 9.
- **Guests' files.** A guest's file (`CoopProfile`) that lists `instrumentation` loads without it, and its curve marker stays 2, since no player's XP changed. A guest running an older build can still bring their file to a newer host. The farm snapshot's `skill_curve` is now 3, so an older build refuses a newer host's farm with "'skill_curve' is not a curve this game knows", and a newer guest converts an older host's snapshot on its own copy only. Both players on one build is the rule anyway.
- **Synced.** `lab_xp` is a saved farm field added after version 1 (`SAVED_LATER`), carried by the host's farm snapshot; guests hear `lab_xp_changed`. The wire and protocol number are unchanged.
- **On screen.** SKILLS (K): a first row "Lab level N (X XP, Y for level N+1) farm", with the size's multiplier under it. Phone: a `LAB: level N` line under `CRED`, in the same label and style; the phone's look is not changed, but that label is one line taller, so the rows under it sit about 20 px lower. A level gained posts "LAB LEVEL UP".
- **Not built, as told:** no gates from the lab level (step 9), no move of Robotics or Husbandry, no Agronomy, no quests or quest lumps.
- **The hour budget** is not set for the lab: the values are §3.2's first numbers. With ×8 in a large lab one 130 CR job is 520 lab XP, which is several early levels at once; that waits for the spreadsheet pass.

## 2026-11-26: Every skill is a player's own; Agronomy and Earthworks (build order step 4 of quests_levels_story.md)

### Ryan chose

- Robotics and Husbandry become personal skills, and Agronomy and Earthworks are added (`docs/design/quests_levels_story.md` §10, 1 and 2, and §9 step 4). Each player gets the farm's old Robotics and Husbandry XP once. Crop XP earned as Field Ops moves to Agronomy by the counter. `till`, `dig` and the rest go to their new skills from here on.

### Agent's notes (flagged for Ryan, not his words)

- **Seven skills, all `scope: player`** in `data/skills.json`: Calibration, Uncertainty, Robotics, Husbandry, Field Ops, Agronomy, Earthworks. No skill is the farm's now. `farm_skill_xp` stays in the save's shape so an older save still loads, and is empty after it does.
- **Whose Robotics a gate reads: the acting player's.** A robot's build check, a job card's gate (`data/robots.json` `skill_gate`) and the card slots read the level of the player who builds or programs. On the host that is the guest `FarmCommands` names. The robots stay shared: a card a level 15 player set keeps running for everyone. So the best builder on the farm does the building, as in the design's "something a person gets good at". Robot XP goes to who ordered, commissioned or programmed, as it was counted before.
- **Molt time reads the best Husbandry on the farm** [ASSUMPTION]. The spiders are shared and nobody "does" a molt, so `molt_days()` uses the best `molt_time` factor of any player the farm knows, present or not. The other readings: the host's only (a guest's Husbandry would do nothing), or whoever last handled the enclosure (hard to see why it changed). **Question for Ryan:** is "best on the farm" right, and should it count only players who are in the session?
- **"Molt progress on the field phone" (Husbandry 3) is each player's own** now, like the budget view.
- **The conversion** is stage 3, marked by `skill_curve`, now 4. A save with no marker runs stage 1 (×5), 2 (lab level) and 3; one that says 2 runs 2 and 3; one that says 3 runs 3; one that says 4 runs nothing, so saving again gives nothing twice. `SaveGame.VERSION` stays 1.
- **Who gets the farm's XP:** every player the save knows: the host (`player_1`), and anyone with XP, a counter, an effect floor or a guest's place in it. Each gets the larger of the farm's XP and their own. They also get the share of the Husbandry effect the farm had kept from the 10-level curve (`skill_effect_floor`), so no molt gets longer. A guest who first joins after the conversion starts Robotics and Husbandry at level 1, or at what their own file brings [ASSUMPTION]. **Question for Ryan:** should a new guest on an old farm be given the farm's old levels too? That would need the old farm XP kept in the save for good.
- **The crop move.** For each player, `crop_xp` (the counter's total for `plant_crop`, `harvest_in_spec` and `sell_crop`) leaves Field Ops and is added to Agronomy, never more than Field Ops holds. The counter itself is not changed. Field Ops keeps the share of its effect (steering drift) it had at its old level, as an `effect_floor`, so driving does not get worse. It would also stay at any level that opens something (an unlock in `data/skills.json` or a robot card gate); nothing is gated on Field Ops today, so that rule does nothing yet.
- **Old `till` XP stays in Field Ops**, as step 2 logged. `till` gives Agronomy XP from this build on. `mine_fissure` stays Field Ops.
- **Earthworks sources** [PLACEHOLDER]: `dig` 5 XP, `find_block` 25 XP. `dig` pays only for a step deeper than that cell has ever been (`GameState.dug_paid`), so digging and filling one cell cannot be looped for XP. A hole in an older save counts as paid. `fill`, `place_stone` and `check_with_block` give none yet: fill and place/take up can be repeated for free, and a block check can be repeated on one unit. **Question for Ryan:** should those three give XP, and with what limit (once per cell, once per unit per day)?
- **Effects** (§4.1, only ones that map to something that exists): Agronomy has `lin_price`: Lin pays the seller up to 10 % more at level 99 [PLACEHOLDER], on the usual spread (2.5 % at 10, 5 % at 30, 7.5 % at 60). It reads the Agronomy of the player who sells; the money goes to the shared wallet. Harvest and sale XP stay by the price without it. An effect with `full` below 0 is a gain. Earthworks has no effect yet: "faster digging" and "more stone per dig" have nothing to scale (a dig is instant and gives no stone), and better odds of a block would change where the seed puts blocks. No new unlock rows: every Agronomy and Earthworks unlock in §4.2 is marked NEW.
- **The wider in-spec band and the soil probe reading** (§4.1, Agronomy) are not built: the band is the crop's own, read by the plot label, the phone and the harvest alike, so a per-player band needs a decision on whose band a shared plot shows.
- **Guests' files** (`CoopProfile`). The file now says curve 3 and holds any of the seven skills; Robotics and Husbandry travel with the guest like the rest. A file that says 2 is still read, as it is. A file with no curve is still ×5. Any other curve is refused, and so is one that is not a whole number.
- **A guest file's crop XP: nothing is moved in the file.** The counter is the farm's, so the file cannot say how much of its Field Ops came from crops. The rule: the move happens only on the farm where the crops were grown. On joining, each skill is still the larger of the farm's and the file's. So a guest who grew crops on a farm before this build has that XP as Agronomy on that farm, and may still hold the same XP as Field Ops in their file, which wins the "larger of" for Field Ops when they join again: their crop XP then counts in both skills. Nobody loses XP; a few players keep some twice. **Question for Ryan:** accept that, or carry the crop counter in the guest's file from now on so a later move can be exact?
- **Crop XP can count twice for a guest: accepted for now.** It can be Field Ops in the guest's file and Agronomy on the farm (the note above). It is small, and nobody loses XP.
- **A guest who first joins after the conversion gets none of the farm's earlier Robotics and Husbandry XP.** Only players the save already knew are given it. Say this in the patch notes.
- **Older builds.** `CoopSession.PROTOCOL` is 14 (was 13), so a host and a guest on different sides of this build refuse each other at the hello with "The host has another version of the game." An older build does not read a guest file that says curve 3, so a player who goes back to one brings nothing from the file. Both players on one build is the rule anyway.
- **A guest's copy converts nothing.** The save conversions for skills (the 10-level curve, the lab level, this one) run only on the host or in a solo game: `GameState.put_farm` skips them when `FarmCommands.guest` is true. A guest also refuses a host's farm whose `skill_curve` is not this build's (`FarmSync`), with the same "another version" message, so a snapshot from an older host cannot run the conversion on the guest's copy and raise the skills the guest takes home.
- **Saved and synced.** `dug_paid` is a farm field added after version 1 (`SAVED_LATER`), checked on load like `dug`, and has no signal of its own (`test_farm_sync` `NO_SIGNAL`): nothing shows it. The wire is unchanged; only the protocol number is raised.
- **On screen.** SKILLS (K) lists the seven skills, each the local player's own; the word "farm" is only on the lab's row. The field phone is not changed.
- **Not built, as told:** no quests, no lab-level gates, no new mechanics for Earthworks, no XP for old digging.
- **The hour budget** is not set for the new sources or for `lin_price`; they wait for the spreadsheet pass.

## 2026-11-26: The quest engine; L1 and L3 (build order step 5 of quests_levels_story.md)

### Ryan chose

- Build step 5 of `docs/design/quests_levels_story.md` §9: `data/quests.json`, `quest_state` in the save, the checks of §5.3, and the plain rewards (credits, skill XP, lab XP, quest points, a phone line). Quest points are kept per player in the host's save, guests included. L1 and L3 ship. Progress goes to the phone as plain lines. A quest's own gates apply. The unlock-table gates (§3.4) wait for step 9.

### Agent's notes (flagged for Ryan, not his words)

- **The engine only watches.** `scripts/quests/quest_engine.gd` (`QuestEngine`) reads what `GameState` already keeps and changes nothing but `quest_state`, `quest_points` and the rewards. With no quests in the data file the game is the same.
- **`data/quests.json` is a list of quests with ids**, not the design's keyed sketch, so it loads like every other table (`DataManager` records) and keeps its order. Every number in it is a [PLACEHOLDER].
- **No accept or turn-in yet** [ASSUMPTION]. There is no quest log until step 7, so an offered quest is accepted at once and is paid the moment its last step holds. Step 7 can add the two commands; the state already keeps the day accepted and the day done apart.
- **When the quests are looked at:** on the host, after every command a player gives (`FarmCommands.execute`) and each morning after the audit and the job board. Never on a guest, and never inside the load itself (`farm_from_dict`), so a farm saved and loaded is the same farm.
- **A new quest is offered only in the morning, or when a farm is started or opened** (`SaveGame.start_new` and `continue_farm`, host only). A command's look ticks steps and pays a finished quest, but offers nothing, so an offer never lands on top of the command's own phone line (review of PR 172). A quest opened by finishing another is therefore offered the next morning. Step and DONE lines still follow the command that earned them.
- **A save from before quests** loads with no quest state. When it is opened L1 is offered. If that save already has a clean audit, or a finished contract, the quest is marked done and its lab XP is paid once, with the DONE line and no offer line [ASSUMPTION]. **Question for Ryan:** pay old saves the lump, or only mark the quest done?
- **L1, Every Sticker Counts** (giver Vance, 250 lab XP): its one step reads `tier1_unlocked`, the flag the first clean audit sets. That is the same fact as "a clean row in `audit_log`", and it is also right for an old save whose audit rows have no `clean` field. The `count` check on a log is built and tested, but no shipped quest uses it yet.
- **L3, The First Contract** (giver OIRM, 400 lab XP): offered when the contract is (`contract_state` active or later), done when the run is finished (complete or fulfilled). It ships with no gates of its own: lab level 15 and Trusted in the design's table are §3.4 (step 9), and the contract already waits for its band. The contract posts its own "n of 5" lines, so the quest adds none. The optional second step (buy the standard) is not built.
- **L3 when the standard was bought first** (review of PR 172). Kestrel sells the contract's standard at full price outside the contract. A lab that buys it before it is Trusted is never offered the contract (`_offer_first_contract` stops when the standard is owned), so L3 could never be offered. Chosen: L3 is then marked done with nothing paid and nothing said, by a new quest field `closed_when` (a step check; here `owns_standard`). It applies only to a quest that was never offered, on an offering look. The other choice, paying L3 for owning the standard, would pay 400 lab XP for a contract that was never run. **Question for Ryan:** all right, or should that lab still get a contract of some kind?
- **Phone lines** (the phone's look is not changed): `VANCE: New quest, <title>. <step>`, `QUEST <title>: 2 of 5. <step>` (only for a counting step that needs more than one), `QUEST <title>: step done. Next: <step>`, `QUEST DONE: <title>. Reward: 250 lab XP.`, then the giver's line from `data/dialogue_dispatches.json` (`npcs/vance/quests/...`, `npcs/oirm/quests/...`). The two givers' lines are first drafts. **Question for Ryan:** are the lines and the wording all right?
- **Took part** [ASSUMPTION]: a player who was on the farm when any step of the quest was ticked (the session's players, or the one player alone). Each of them gets the quest's points once and its skill XP lump. Credits and lab XP are the farm's, and so is the XP of a farm-scope skill: it is paid once for the quest, not once for each player (no shipped skill is farm-scope now). A player who joins after the last step gets nothing.
- **Quest points** are kept as player → quest → points in `quest_points`, so one quest can never pay one player twice, and step 8 can merge a guest's file by quest. Lab and daily quests pay none (a test holds the shipped data to that).
- **A guest the farm forgets loses their points here.** The farm keeps skills for a limited number of guests (`_forget_a_guest`); the points go with them until step 8 puts them in the guest's own file. **Question for Ryan:** all right until step 8? The guest is also taken off every quest's list of who took part, and a quest finished later pays only players the farm still knows.
- **A count never goes back.** A forgotten guest's action counts leave the farm, so a `counter` step could have read less than before. Each counting step keeps the highest count it has reached (in `shown`). What the forgotten guest added still stands; the players left must pass it with their own counts.
- **Quest data is checked.** `QuestEngine.data_problem` names a quest with no steps, a step that is not a dictionary, a step with no id or two steps with one id. The engine leaves such a quest alone, and a test holds the shipped file to it. A quest id and a step id are kept in saves and must never be renamed (said in the file's `_note`).
- **Gates on a player's own level or points, for a farm's quest:** the best among the players on the farm counts (§5.6's [ASSUMPTION]). A gate this build cannot read keeps the quest shut. A player-scope quest is skipped until step 8.
- **Checks built:** `stat_at_least`, `flag`, `band_at_least`, `owns_standard`, `lab_size`, `count`, `state_is` (new: reads `contract_state`), `level` (a skill, `lab` or `total`), `counter`. `count` and `counter` count from the day the quest was accepted unless the step says `ever`. `counter` adds up every player's count for a farm's quest and takes no `where` yet. `minigame` is not built: its step waits.
- **Rewards built:** `credits`, `lab_xp`, `xp_<skill id>`, `quest_points`, `phone`. `xp_certificate` is ignored until step 6; items wait for step 10.
- **A quest's lab XP is not multiplied by the lab's size** (§3.2.1). `GameState.give_lab_xp` and `give_skill_xp` are the plain ends of the two award functions; a quest's lump is not counted as an action.
- **Saved and synced.** `quest_state` and `quest_points` are farm fields added after version 1 (`SAVED_LATER`); `SaveGame.VERSION` stays 1. Both are checked on load. A quest id the data does not have is kept untouched, not refused and not dropped, so its "done" is still there if the quest comes back. A new signal, `quests_changed`, shows both (`FarmSync.SHOWN_BY`).
- **`CoopSession.PROTOCOL` stays 14.** The two fields ride in the farm snapshot that already travels, no message changed, and a guest never runs the engine. A guest on the build before this one ignores the two fields it does not know and still gets the phone lines.
- **One older test changed:** `test_save_state`'s new-farm check now expects the first offer line, since a new farm is offered L1 before its first save. `test_playtest_hints` is as it was.

## 2026-11-26: The XP certificate, its picker, and S1 (build order step 6 of quests_levels_story.md)

### Ryan chose

- Build step 6 of `docs/design/quests_levels_story.md` §9: the XP certificate (§4.4), a pick-a-skill reward with a small picker. S1, The Thirsty Probe, ships here without its mini-game. The field phone's look and layout are not changed.

### Agent's notes (flagged for Ryan, not his words)

- **What a certificate is worth** [PLACEHOLDER]: a fixed lump of XP written on the quest (`"xp_certificate": 200`), the same for every player. Nothing scales it by the holder's level. The curve does that by itself: each level costs 10 % more than the one before, so 200 XP takes a skill from level 1 to level 4 and is less than one level at level 50. This is the simplest reading of §4.4 ("sized to the quest, not the player"), and it needs no second table. **Question for Ryan:** is a plain XP lump right, or should a certificate be worth a share of the next level?
- **Who gets one:** each player who took part in the quest (the same rule as quest points), one each. It is held, not spent, until its player picks a skill. Held certificates are kept as player → certificate → XP in `xp_certificates` on the farm, in the host's save, for guests too. A certificate's id is its quest's id and a number, `thirsty_probe#3`. The number comes from a count the farm keeps of every certificate it has given (`xp_certificates_given`, saved and checked), so an id is never used again, not after a spend either.
- **Spending** is a host-side command, `spend_xp_certificate(certificate_id, skill_id)`, in `FarmCommands.ACTIONS`. The host checks that the asking player holds that certificate and that the skill is one of their own (not a farm-scope skill, not an unknown id). The certificate is removed before the XP is paid through `give_skill_xp`, so it can't be spent twice. The XP is not counted as an action, as a quest's lump is not. A player in bed who spends one stays in bed (`FarmCommands.NO_WAKE`).
- **A skill at the top level takes no certificate** [ASSUMPTION]: the spend is refused and the certificate is kept for another skill. Past that, a certificate may go to any skill, a high one too (the XP is simply worth less there).
- **On foot** [ASSUMPTION]: a player walking outside the rover may still spend one (`CoopWalkers.ON_FOOT`). It is paperwork, not a job at a cell.
- **A guest the farm forgets loses their held certificates**, with their skills and points (`_forget_a_guest`). **Question for Ryan:** all right until step 8 moves a guest's things to their own file?
- **The picker** is a small panel over the SKILLS view, in the same style. While you hold a certificate, SKILLS (K) shows a button, `SPEND AN XP CERTIFICATE (1 held)`. It lists each of your skills as `Calibration: level 1, to level 4`. The first click on a skill asks `Spend on Calibration?  CONFIRM`, and a second click on that row spends it (added after review: a spend can't be undone). Esc, K or BACK takes the question back, then closes the picker. While the picker is open the SKILLS buttons under it take no focus. On a guest, a spent certificate leaves the list at once and does not wait for the host's farm to arrive. No new key. When a quest pays one, the phone says `XP CERTIFICATE: 200 XP in a skill of your choice, for each player who took part. Open SKILLS (K) to spend it.`
- **S1, The Thirsty Probe** (giver Lin, story): no gates, offered the morning of day 2. Reward 150 CR, 1 quest point, an XP certificate of 200 XP [PLACEHOLDER], and Lin's line. Lin's offer line and done line are the design's own words (`npcs/lin/quests/...` in `data/dialogue_dispatches.json`). A quest may now carry `offer_line`, said inside the "New quest" phone line.
- **S1 follows the §5 prose, not the §5.1 sketch**: no gate, and 150 CR, 1 quest point and a certificate. The sketch is there to show the shape of a quest in the file (it gates on a skill level and pays lab XP), and the prose is the newer and fuller word on what S1 is.
- **S1's steps**, in order: own the gravimetric kit (`owns_standard`); calibrate the soil probe against it (`count` on `cal_log`, `instrument_id: soil_probe`, `traceable: true`); sell Lin a crate of in-spec dust turnip.
- **The kit is founding stock**, so the first step is done the moment the quest is accepted and the offer line goes straight to the calibration. It is kept as a step because the design lists it, and it will matter if the kit is ever bought. **Question for Ryan:** keep the step or drop it?
- **The calibration must be done after the quest is accepted.** A soil probe calibrated on day 1 does not count (the design's sketch has no `ever`, and step 11's mini-game will hang on this calibration).
- **A later step counts from when it opened.** In a quest done in order, a `count` or `counter` step now takes its base when the step before it is done, not on the day the quest was accepted (a step marked `ever`, and a quest with `any_order`, are as they were). So in S1 a turnip sold before the probe is calibrated is not the crate. L1 and L3 read the same as before.
- **"A crate" is one in-spec dust turnip sold to Lin** [PLACEHOLDER], counted after the calibration step is done. The game had no record of what was sold, so the farm now keeps `crops_sold_in_spec` (crop → count; `sell_harvest_to_lin` adds to it). The `counter` check reads it when its `counter` is `crops_sold_in_spec`, with `where: { crop_id }` or for every crop. No new check kind. Sales from before this build are not counted. **Question for Ryan:** how many turnips make a crate?
- **The mini-game hook:** S1's calibration step carries `"minigame": "set_the_zero"`, as the design's sketch does. Nothing reads it yet, and the step is done by its check alone. Step 11 can read that field.
- **Saved and synced.** `xp_certificates`, `xp_certificates_given` and `crops_sold_in_spec` are farm fields added after version 1 (`SAVED_LATER`); `SaveGame.VERSION` stays 1. All are checked on load (a wrong shape, an id with no number of its own or a number the farm has not reached, XP that is not a whole number from 1 to the skill XP cap, a count below 0). An old save loads with none held. A new signal, `xp_certificates_changed`, shows the certificates (`FarmSync.SHOWN_BY`); the sold count is bookkeeping with no signal.
- **`CoopSession.PROTOCOL` stays 14.** A guest sees held certificates because they ride in the farm snapshot that already travels. The one new message is a guest asking `spend_xp_certificate`, and a guest only asks when it holds a certificate, which only a host on this build gives. A guest on the build before this one ignores the field, can't spend, and its certificate stays held in the host's save. A new guest on an old host is never given one.
- **Older tests changed:** `test_quests`' reward line now names the certificate; `test_farm_sync` lists the sold count and the count of certificates given under no signal; `test_quests`' shipped-data check now holds `offer_line` paths to the same rule as `rewards.phone`; `test_performed_by` lists the three read-only certificate functions among those that read for the player at this screen.

## 2026-11-26: Dispatch names (build order step 17 of quests_levels_story.md)

- **BNH sends the dispatches, and OmniSpec is gone from `data/dialogue_dispatches.json`** (Ryan's decision 6). Text only: `megacorp_name` is "Brightwell-Nonesuch Habitats", the sender "Orbital Compliance" is "BNH Compliance", `disp_04` and Bram's greeting say BNH, and each of the 22 morning dispatches closes with "Warmly, Dispatch." because Odalys relays them all. The other department names stay, as BNH departments [ASSUMPTION, section 0.2]. No id, key or script changed; `tests/test_dispatch_names.gd` holds the file to this. **Left alone:** the bench's title, "BENCH CALIBRATION // OMNISPEC FORM 88-C" (`ui/cal_bench_ui.tscn`), which is not a dispatch. **Question for Ryan:** should that form be a BNH form too?

## 2026-11-26: Mini-game 1, Set the Zero, part 1 (build order step 11 of quests_levels_story.md)

Part 1 is the game, its scoring, the bench hookup and the co-op path. The S1 quest-step hookup is part 2 and is not built; what it needs is the last note here.

### Agent's notes (flagged for Ryan, not his words)

- **The game** is its own scene and script (`ui/minigames/set_the_zero.tscn`, `scripts/minigames/set_the_zero.gd`). A needle sweeps a scale with a green sweet spot at zero. The first stop is the coarse adjust; the needle then sweeps again, slower, over a scale as wide as the coarse stop was off (held between 15 % and 50 % of the first scale), and the second stop is the fine adjust. Space, Enter, a gamepad's accept button, a click anywhere or the STOP button stops it; Esc, a gamepad's cancel button or the SKIP button skips. It runs 5 to 8 s with the result shown.
- **The score is a pure function**, `SetTheZero.score(coarse_stop, fine_stop, sweet_half)`: 100 dead on zero, 95 at the sweet spot's edge, falling to 0 at 8 half-widths out. The coarse stop only sets how wide the fine scale is. No frames, clock or random number are in it; the sweep's start is seeded from the instrument and the size of the cal log. All of its numbers are [PLACEHOLDER]: sweep periods 1.6 s and 2.6 s, sweet spot half-width 3 % of the scale, the 8 half-widths.
- **Calibration widens the sweet spot**, up to twice at level 99, by the same share the skill's other effects use (and never under the player's kept `effect_floor`).
- **Score to residual is the table of section 7.2**, in steps: 0 to 59 Standard ×1.0, 60 to 79 Good ×0.8, 80 to 94 Fine ×0.6, 95 to 100 Reference ×0.4. So a poor try (under 60) and a skip give exactly today's result: the same random draw, the same record. The factor multiplies the as-left residual and nothing else. **Question for Ryan:** steps as in the table, or a smooth line from 60 to 100?
- **Not built from 7.2: the XP multipliers (×1.15, ×1.3, ×1.5), the quest grade and the job bonus.** They need `GameState.gd` or the quest engine, which this PR may not touch. For now a good score only leaves a smaller residual.
- **When it opens.** At the bench's ZERO / CALIBRATE for a unit, when it is the lab's first calibration by hand of that kind of instrument, or when the player's CAREFUL switch is on. "Kind" is the instrument id before any `@` (so every robot's joint encoder is one kind) [ASSUMPTION]. "First" is read from `cal_log`: no bench record of that kind by a player. Robots' and the manager's calibrations and remote zeros don't count. An old farm has done every kind already, so only CAREFUL shows the game there. Standards are played only with CAREFUL on (section 7.4). Paid jobs have no game yet: they don't go through `calibrate_at_bench`.
- **CAREFUL opens at Calibration 5**, as a new unlock in `data/skills.json` (`careful_bench`), per section 7.4. Until then the switch is shown locked with its level.
- **CAREFUL and the difficulty are local player settings**, kept in `user://player_settings.cfg` on each machine, not in the farm and not sent. Difficulty: Standard; Relaxed (sweet spot half again as wide, 30 % slower, as section 7.5); Sharp (three quarters as wide, 20 % faster) [PLACEHOLDER, not in the design]; Off (no game ever opens). Rewards are the same on every setting. **Question for Ryan:** keep Sharp, or only Standard, Relaxed and Off?
- **Skip and close.** SKIP or Esc in the game calibrates with the Standard result. Closing the bench while the game is open calibrates nothing.
- **Co-op: the score rides in the calibrate command.** `calibrate_at_bench` may carry one more argument, a whole number, after the instrument (`FarmCommands.SCORED`). The host refuses anything that is not a whole number, cuts it to 0 to 100, and counts it only where a game could have been played: the lab's first of the kind, or the sender has the level that opens CAREFUL. Otherwise it counts for nothing and the result is the plain one. The command with no score is unchanged, so one click still works everywhere. The answer to a scored command gains `zero_score` (what the host counted, or -1) for the sender's screen; the farm's own record does not.
- **What the host can't check.** It can't see a guest's CAREFUL switch, only the level that opens it, and it can't see whether the guest played: a changed guest could send 100. Section 7.6 asks for the 0 to 100 cut only; the worst case is a Reference result on that guest's own calibrations. **Question for Ryan:** is that enough, or should the host replay the stops (the guest would send its two stop times and the host would score them)?
- **Nothing new is saved or synced.** No farm field, `SaveGame.VERSION` stays 1, `CoopSession.PROTOCOL` is untouched. The one runtime field is `DriftingSensor.next_residual_scale`, set by the host for one zero and reset; it is not in the sensor's saved state. So the grade is not on the cal record or certificate yet: that would be a saved field, and it waits for Ryan's word. **Question for Ryan:** should the certificate show the grade?
- **A host on an older build refuses a scored command** ("takes 1 arguments, not 2") and nothing is calibrated; the guest sees the refusal and can SKIP or set GAME: OFF. No retry is built, since both players are meant to be on one build.
- **After the second-model review (same day):** a press in the first 0.4 s of the result is not taken, so a double click can't close it unread. The game runs on the real clock, 0.1 s a frame at most, so a faster farm clock or a hitch can't jump the needle. Opening the bench ends a game left open, with nothing calibrated. When a score was sent and the host counted none (another player calibrated the kind first), the bench says "Score not counted (not a key moment)." The clock is mixed into the sweep's seed, so opening the bench again is not the same sweep. The hint under the sweeps says "Esc/Skip calibrates without the game." **Question for Ryan:** Esc in the game skips and calibrates (section 7.5); should it back out with nothing calibrated instead?
- **A guest has what the bench needs to decide.** `cal_log` and each player's skill XP ride in the farm snapshot (`FarmSync`), so a guest's bench reads the same first-of-a-kind and CAREFUL level as the host, a moment late at worst; that late case is the "not counted" line.
- **Not built from section 7:** the practice swing (7.5), other players watching or helping (7.6), a robot's flat score of 60 (7.4).
- **Tests:** `tests/test_set_the_zero.gd` (the scoring, the widening to twice at 99, the table, skip and poor try equal to the plain result, the host's cut and its key-moment check, the game driven with no frames, the settings file, the bench opening the game). No older test changed.
- **What the S1 hookup (part 2) needs.** (1) From the quest engine: whether an accepted step that is not yet done carries `"minigame": "set_the_zero"` for this instrument, readable on the host and, through the synced quest state, on a guest. (2) That answer OR'd into `MinigameScore.is_due` (the bench opens the game) and `MinigameScore.may_count` (the host counts the score). (3) The engine told the score the host counted when the calibration lands, for the quest grade and bonus of 7.2; either passed at command time or kept on the cal record, which would be a saved field. (4) A rule for S1 on an old farm where the hygrometer was calibrated long ago: the step's own flag should open the game even though the kind is no longer new.

## 2026-11-26: Co-op for quests (build order step 8 of quests_levels_story.md)

### Ryan chose

- Build step 8 of `docs/design/quests_levels_story.md` §9: a guest's personal quest state, quest points and held XP certificates also go into the guest's own file so they travel; lab quests join the farm sync. Nothing the player sees on the phone changes, and no new screen.

### Agent's notes (flagged for Ryan, not his words)

- **Who is right about what.** The host is the authority for its own farm. The guest's file (`user://coop_player.json`) is the guest's record of every farm they have been on. They meet when the guest joins (`GameState.let_in_guest` → `_take_guest_record`) and each time the farm reaches the guest afterwards (`CoopProfile.keep`). Both sides only ever take the higher value or the union. Nothing is added together, so joining a second host, or coming back to the first, changes nothing that was already counted.
- **Quest points** are kept by quest (`quest id → points`), in the file as on the farm. On a join the host takes, for each quest, the higher of its own number and the file's, and never more than that quest pays in the host's own data. So a quest done on farm A and again on farm B is one lot of points, not two, and a hand-edited file can't claim more than a quest gives. A quest the host's build does not have is not taken (it stays in the file).
- **XP certificates: one for each quest, on every farm together.** The file keeps the certificates held (`quest id → XP`) and the quests whose certificate is spent. The farm keeps a new list, `xp_certificates_spent` (player → quest ids), filled when a certificate is spent. On a join: a certificate spent anywhere is taken away here and marked spent; one held anywhere is held here (worth no more than the quest gives here), unless this farm already has it held or spent. A quest that finishes does not give a certificate to a player who already holds or has spent that quest's one. So a certificate held on A and brought to B is one certificate; spent on B, it is gone on A at the next visit; an older copy of the file can't bring it back to a farm that has seen it spent.
- **What still can be doubled, and why I left it** [ASSUMPTION]: a host only knows a certificate is spent once the guest has come by with a file that says so. A player who copies the file before spending, spends on B, then takes the old copy to a farm C that never saw them, holds it again there. The file is the player's to edit (the same trust as the skills in it), so this is cheating by hand, not an accident of play. Closing it needs the hosts to talk to each other or a signed file. **Question for Ryan:** is trusting the file, as skills do, enough here?
- **A guest gets one certificate for a quest, however many farms they finish it on.** **Question for Ryan:** is that what you want? The other reading (one per farm) is what made joining two hosts a way to farm certificates.
- **Personal quests now run** (scope `player` in `data/quests.json`; none ships yet). Each player has their own entry in a new farm field, `player_quest_state` (player → quest → entry). It is offered to each player by their own level and points, a `counter` step counts their own actions, and rewards go to them alone. Checks that read the farm as a whole (credits, flags, logs, standards owned) read the same for everyone. **Question for Ryan:** a `count` step (rows of the calibration or job log) of a personal quest counts the whole farm's rows, since the logs do not say who to credit in a form the engine reads. Good enough until a personal quest needs it?
- **How a personal quest travels.** The file keeps, for each one, whether it is done, the steps done, and the count shown for each counting step. On a join: done anywhere is done here; a step done anywhere is done here; a count is the higher of here and there. What was brought is kept apart on the farm (`carried` in the entry) and added to what is done here from then on, so 2 tilled on A and 1 on B is 3, and coming back with the same file adds nothing.
- **A personal quest done on another farm pays nothing here** [ASSUMPTION]: no credits, no lab XP, no line from the giver. The points and the certificate come with the guest's file. §8 of the design says a returning guest's finished quest "gives no second point" and "they get the other rewards"; I read "the other rewards" as what the first farm paid. **Question for Ryan:** should the second farm pay its credits and lab XP for a personal quest the guest finished elsewhere?
- **A personal quest under way comes in whatever the host's gates say** [ASSUMPTION]: if the guest brings real progress in a quest the host's build has, it is taken up there even if that farm would not have offered it yet. One only offered (nothing done) is not brought.
- **Home and away are still two players**, as with skills: a player's own farm keeps their points and quests in its save, and their file keeps what they did as a guest. Nothing carries between the two, so "no second point" holds between friends' farms but not between a friend's farm and home. **Question for Ryan:** should a player's own farm read their file too?
- **The phone.** Nothing changed in how it looks. A personal quest's lines ("New quest", "Quest done") go to the one shared phone log, once for each player who has it, so with two players a personal quest would be offered twice in the log. No personal quest ships, so nobody sees this yet. **Question for Ryan:** when step 7 builds the quest log, should personal lines be shown only to their player?
- **The wire.** The hello gets a fifth part, the record, so `CoopSession.PROTOCOL` is 15: a guest and host on different builds are refused with the usual message. A hello may be up to `MAX_HELLO_BYTES` = 65536 [PLACEHOLDER]; every later guest message keeps the old 2048 limit. A record is never sent or written bigger than `CoopProfile.MAX_RECORD_BYTES` = 49152 [PLACEHOLDER], so it always fits (see "After review" below for what gives way). The host checks the record's whole shape (`CoopProfile.is_record`: exact keys, names up to 64 bytes, whole numbers in range, at most `MOST_QUESTS` = 128 quests in each of points, certificates held and certificates spent, and progress in at most `MOST_PROGRESS` = 64 of the player's own quests with `MOST_STEPS` = 12 steps each [PLACEHOLDER]) and drops the connection otherwise.
- **The file.** `CoopProfile.CURVE` stays 3: the four new keys (`quest_points`, `xp_certificates`, `xp_certificates_spent`, `quests`) are additions, no XP changed, and a file from before loads with an empty record and keeps its key and skills. A file whose record is malformed is set aside whole, like any other bad file. The file may now be up to 131072 bytes [PLACEHOLDER]. The build before this one would read a new file and write it back without the record, so going back a build loses the record but not the skills.
- **Saved and synced.** `player_quest_state` and `xp_certificates_spent` are farm fields added after version 1 (`SAVED_LATER`); `SaveGame.VERSION` stays 1. Both are checked on load. `quests_changed` now also shows `player_quest_state`, and `xp_certificates_changed` shows `xp_certificates_spent` (`FarmSync.SHOWN_BY`). I checked that `quest_state`, `quest_points`, the certificates and the offer lines already reached guests in the farm snapshot; the gap was only that the guest's file did not follow them, and it now keeps on both signals.
- **A guest the farm forgets** (more than 64 known guests) now gets their points, held certificates and own quests back from their file at the next visit. This answers step 6's question about forgotten guests.
- **Between the host's welcome and the first farm snapshot** the guest's `GameState` is still their own farm under the host-given id. `CoopProfile.keep` now does nothing until the host's farm has come (`CoopSync.has_farm()`), for skills as well as the record, so the home farm is never read as a guest's.
- **Older tests changed:** raw hellos in `coop_net`, `test_coop_any_peer` and `test_coop_session` carry the record, and `test_coop_session` tries bad records; three tests that compare a parsed guest file whole now expect the empty record with it; `test_performed_by` lists `has_had_xp_certificate` among the read-only functions.

### After review (2026-11-26, agent's notes, not Ryan's words)

- **A record can't say "not done" and be paid.** A record that brings every step of a personal quest (by step id, or by a count that is full) is taken as done and unpaid, whatever its `done` says. Before, such a record made the host pay the quest on a farm that saw none of it. A count is taken as no more than its step needs (`at_least`). A record that brings some steps still goes on from there, and the farm where the last step is really done pays. That part still trusts the file, as skills do.
- **Spent certificates are never crowded out.** Points, certificates held and certificates spent each have their own room in the file (`MOST_QUESTS` = 128 quest ids each [PLACEHOLDER]), apart from quest progress (`MOST_PROGRESS` = 64). Before, all four shared one cap of 64, and the 65th spent certificate was forgotten and could be handed out again. A test checks that `data/quests.json` has no more quests than the cap, so the cap is only met by data that is not this game's; then a warning is logged.
- **Too big means less quest progress, never fewer points or certificates.** A record over `MAX_RECORD_BYTES` gives up, in order: the steps and counts of quests that are done (nothing reads them), then quests under way, the biggest first (`CoopProfile.fitted`). The same fitted record goes in the hello and in the file, so one that fits the file fits the hello. Points, held and spent certificates at their caps, with 64 quests marked done, are under 40000 bytes, so they always fit. Before, a file too big was silently not written, and a hello too big went with an empty record, which dropped the spent list. Both now log a warning (`push_warning`). Names are counted in bytes (64), so the sizes hold for any text.
- **A hello refused for its version can be said again on the same link** and is then judged like a first one; each try costs a rate token, and a hello from a guest already in is dropped. A test covers it.
- **The file-trust case, spelled out:** a guest who spends a certificate and loses the connection before the host's next snapshot reaches them has a file that still says "held". That host has it as spent and takes it away again at the next visit; a farm that never saw them would take the file's word and let them hold it. The same goes for an old copy of the file put back by hand. It is the trust already flagged above for Ryan.
- **A personal quest's shared rewards are paid once for each player who finishes it** [ASSUMPTION]: its credits go to the shared wallet and its lab XP to the lab each time, and so would XP in a farm-wide skill if there were one again (today every skill is the player's own). That follows from "each player has their own quest" and is how a host and two guests each doing the same personal quest are all paid. **Question for Ryan:** is that right, or should a personal quest pay the wallet and the lab only the first time on a farm?

## 2026-11-26: Set the Zero in quest S1 (build order step 11, part 2, of quests_levels_story.md)

### Ryan chose

- Build the second half of step 11 of `docs/design/quests_levels_story.md` §9: quest S1 (The Thirsty Probe) opens Set the Zero for its calibration step, and the score gives the quest grade of §7.2. A skip or a poor try completes the step exactly as before (Ryan: a poor try gives the same as a skip). Nothing changes in how the phone looks.

### Agent's notes (flagged for Ryan, not his words)

- **The step opens the game.** A quest step may carry `"minigame": "set_the_zero"` (S1's `cal` step already did). While that step is the open step of an accepted quest that is not done, the bench opens the game for the step's instrument (`QuestEngine.has_minigame_step`, OR'd into `MinigameScore.is_due`, so `may_count` has it too and the host counts the score). This holds on an old farm that calibrated its soil probe long ago: the step's own flag is enough. Once the step is done the soil probe is an ordinary calibration again (first of a kind, or CAREFUL).
- **Which instrument.** The game is for the instrument the step counts: a mini-game step must be a `count` of `cal_log` rows whose `where` names one `instrument_id`. `QuestEngine.data_problem` refuses a mini-game step of any other shape, a game this build does not have, and a `minigame_line` on a step with no game. So no new field says which instrument; the step's own check does.
- **A guest sees the same.** The answer reads only `quest_state` and `player_quest_state`, which a guest has as the host's copy (`FarmSync.SHOWN_BY`, `quests_changed`). A farm quest's open step counts for every player; a player's own quest for that player alone.
- **The step is still done by its check alone.** A skip, a poor try (under 60), a calibration by the manager or a robot, and a bench with GAME: OFF all do the step as before. For those the quest's entry, its pay and every phone line are the same as before this change; a test compares a skip, a 0 and a 59 whole.
- **The score kept.** `FarmCommands.execute` tells the quests' look after a scored calibration which game was played, on what, by whom, and the score the host counted (`QuestEngine.played_game`). If that look does a step carrying that game for that instrument, and the score is 60 or more, the entry gets `scores` (`step id -> score`). Only then: `scores` is the one key of an entry that is not always there, so an entry with no graded game is byte for byte what it was. A calibration that does not do the step (not traceable, another instrument) keeps nothing, and the game is due again. A player's own quest keeps only its owner's score.
- **The quest grade (§7.2).** When the quest is paid: Good (60 to 79) is "Done" and pays as written; Fine (80 to 94) adds a bonus; Reference (95 to 100) adds a bonus and a line from the giver. A quest with several mini-game steps is graded by its lowest, and one of them skipped makes it a skip.
- **The size of the quest bonus** [ASSUMPTION]: the design says "a bonus" and gives no number. I took the same shares §7.2 gives a paid job: 10 % of the quest's credits at Fine, 20 % at Reference (`quest_bonus` in `MinigameScore.GRADES`). For S1 that is 15 CR or 30 CR on 150 CR. The quest's own line is unchanged; the bonus is one more phone line: "QUEST BONUS: The Thirsty Probe, played to FINE. 15 CR more." **Question for Ryan:** is 10 % and 20 % of the quest's credits right, or should the bonus be something else (XP, a bigger certificate, a fixed sum)? A quest that pays no credits has no bonus today.
- **Lin's line at Reference** [PLACEHOLDER]: the step's `minigame_line` (`npcs/lin/quests/thirsty_probe_reference` in `data/dialogue_dispatches.json`): "I checked your zero against my own scale, twice, and I could not find anything wrong with it. I did look." It comes after her usual line. **Question for Ryan:** the words are mine; change them as you like.
- **Co-op: whose score.** S1 is the farm's quest, so the score kept is that of whoever did the calibration that did the step, and the bonus goes to the shared wallet. **Question for Ryan:** fine, or should each player get a try and the best count?
- **Saved and synced.** No new farm field: `scores` lives inside a quest's entry in `quest_state` / `player_quest_state`, which are already saved and already shown by `quests_changed`. `SaveGame.VERSION` stays 1. `QuestEngine.state_problem` (read by `farm_dict_problem`) allows the key, holds each score to a whole number from 60 to 100 under a step id, and still refuses any other extra key. Because a build before this one refuses an entry with `scores`, `CoopSession.PROTOCOL` is 16 (was 15): a host and a guest on different builds are refused at the hello as usual. A farm saved with a kept score does not load on an older build, the same as any later field.
- **Not in a guest's own file** [ASSUMPTION]: `CoopProfile` does not carry `scores`. A guest's own quest whose game step was done on another farm is graded as a skip where it is finished. No personal quest with a mini-game ships, so nobody sees this yet.
- **Still not built from §7.2 (built 2026-11-28, see below):** the XP multiplier by grade (×1.0, ×1.15, ×1.3, ×1.5 on the calibration's skill XP) and the paid-job bonus (+10 %, +20 %). **Question for Ryan:** should those come next, and should the grade then be written on the cal record (a saved field, asked in part 1 too)?
- **What the host can't check** is unchanged from part 1: a changed guest could send 100 for the step's calibration and S1 would pay its 30 CR bonus to the shared wallet.
- **The phone and the bench** have no change in how they look: no file under `ui/field_phone_hud*` or the bench UI is touched. The bench already asks `MinigameScore.is_due`.
- **Tests:** `tests/test_quest_minigame.gd` (the open step is a key moment on an old farm, for the host and on a guest's copy; only the open step of an accepted quest counts; a skip, a 0 and a 59 leave the farm the same and pay 150 CR; another instrument's score is not kept; the bonus and Lin's line by grade; the score through a save and a load; bad `scores` refused; the data rule for a mini-game step; the shipped steps name a real instrument). One older test changed: `test_coop_quests` no longer says the protocol is exactly 15.

### After review (2026-11-26, agent's notes, not Ryan's words)

- **The game opens on every try while the step is open**, not only the first: a calibration that does not do the step (the kit overdue, so not traceable) leaves the step open and the game due again. §7.4 says "the first time"; here that means until the step is done.
- **A mini-game step for a standard still needs CAREFUL.** The step's flag opens the game for a unit only. A standard's own calibration opens it with the CAREFUL level and switch, as before, and the host counts a score for it only then.
- **The score kept is the scored calibration's own.** It is kept only if the newest `cal_log` row is that calibration: traceable, by that player's own hand, and a row the step counts. A robot's or the manager's row that does the step is never given a player's grade.
- **One calibration grades one quest** [ASSUMPTION]: if two open quests have a mini-game step for the same instrument, one scored calibration does both steps and its score is kept in the first quest only (the order of `data/quests.json`; the farm's quests before a player's own). The other is done as by a skip.
- **A `minigame_line` on a step with no mini-game** is refused with its own words.
- **Tests added:** a player's own mini-game quest through `FarmCommands.execute` (the guest's entry keeps the score, the host's gets none of it); S1 with the kit overdue and with the kit at OIRM; a guest's snapshot (`FarmSync`) carrying `scores`; a quest done in any order; a standard's step; two quests and one calibration. `CoopSession.PROTOCOL` is pinned at 16 in `test_quest_minigame`, and at 16 or more in `test_coop_quests`.

## 2026-11-26: Quests S2 and L2 (build order step 12, part 1, of quests_levels_story.md)

### Ryan chose

- The first half of step 12: S2 "Warmly, Dispatch" with the mug ring prop, and L2 "Paperwork From Orbit", as section 6 of the design has them. Only reward kinds the engine has. The lab level gate uses the lab level of step 3; step 9's gates for benches stay off. Nothing on the phone HUD changes and there is no quest log.

### Agent's notes (flagged for Ryan, not his words)

- **Endings are new in the engine, and are words only.** A quest may have `endings`: a list of `{ id, when, the check's fields, phone }`. When the quest is paid, the first ending whose check holds gives the giver's closing line; if none holds, the reward's own `phone` is used. The ending is picked before the reward is paid, so the quest's own credits or lab XP are not in what its check reads. An ending's `when` must be `always`, `day_at_least` or a step check the engine knows (`QuestEngine.when_known`), or the quest is refused. Every ending pays the same. Which ending it was is **not kept** [ASSUMPTION]: the line is on the phone and nothing reads it later, so there is no new farm field, no change to the save or the wire, and `CoopSession.PROTOCOL` stays 16. If a later quest must know which ending S2 had, it can ask the farm the same question (`audit_grace_used`).
- **S2 is one step and two endings.** The step is "Go through your first audit" (slice 1070 gave it its day; `audit_log` has a row, counted from the farm's start). The warning is looked at first [ASSUMPTION], because the design calls it the better story: a farm that used the warning and later had a clean audit gets ending B. A new farm cannot have both on its first audit.
- **S2's lab XP is 100** [PLACEHOLDER]. The design says "lab XP" with no number. L1 pays 250 and L2 300; S2 asks for less.
- **S2 is offered when the farm starts.** The first morning dispatch is posted then, so `"offer": "always"` is "with the first morning dispatch". A farm from before this quest with audits on file is done and paid at once, with the ending it has, as L1 and L3 are.
- **The mug ring is kept small.** One voxel model (`mug_ring()` in `tools/voxgen/build_models.py`, 15 voxels, no downloaded asset) on the calibration bench in `scenes/dome_interior.tscn`, with an `Inspectable` (`mug_ring` in `data/props.json`). It is hidden and not clickable until `audit_grace_used` is true, then it stays [ASSUMPTION]. That value is saved and sent to guests already, so a guest sees the host's ring. Inspecting it shows the prop's text and does nothing else; it is not a quest step. "The bench is warm" is in Odalys's note only: there is no heat effect on the bench.
- **L2's account and trip count from the farm's start; the certificate must come after the trip step is done.** The trip step has `"ever": true`; the certificate step does not, so in this in-order quest it counts only certificates issued after the look that did the trip step. Sending a bought standard opens the account and is the trip, so the first two steps are done in one look. A farm that opened its account before lab level 12 and already has a certificate back has the first two steps done when the quest is offered and is **not** paid then: it needs one more OIRM trip to come back.
- **L2's certificate step is narrower than the design's check, and still loose.** The design says "`certificates` has one row", which every farm has from its founding stock. The step counts rows of `certificate_log` with issuer OIRM that are not founding, so a maker's certificate from Bram does not count. A founding standard's OIRM trip that came back before the bought one was sent no longer does this step (every OIRM return is issued with `founding: false`, so with `ever` it paid L2 the moment the bought standard was sent). Still loose [ASSUMPTION]: the step does not check that the certificate is for the standard that was sent, so a founding standard that comes back from OIRM while the bought one is still away does it. Tying it to "its" certificate would need a new kind of check.
- **`oirm_trips` is a log `count` can read**, beside `cal_log`, `job_log`, `audit_log` and `certificates`.
- **Step 10 was not needed.** Neither quest's reward is a one-use reward or a keepsake, so no reward was left out. L2's "100 CR toward the next trip" is paid as 100 CR.
- **Words are placeholders** [PLACEHOLDER]: Odalys's offer and her two closing notes, OIRM's two lines, and the mug ring's inspect text. The closing notes end " Warmly, Dispatch."; the offer does not, because the phone puts the step's text after it. The warning note and the ring's text say only that someone sat up with the paperwork and left a mug: the one-time warning can come from a tire or an interlock alone, so they do not say the bench was used overnight.
- **Two older tests now run on L1 and L3 only** (`test_quests.gd`: the offer of L1, and an old save). They counted every "New quest" line, and S2 is now offered on a new farm.
- **Tests added** (`tests/test_quests_s2_l2.gd`): the two quests' data; Odalys's sign-off; S2's offer; each ending through a real audit morning; paid once and through a save; an old farm; the first ending that holds, and bad endings refused; L2's gate, steps, pay and which certificates count; a founding standard's earlier return not paying L2; an old account needing a new trip; an ending picked before the pay; an unknown or non-text `when` and an empty `phone` refused; every shipped quest mid-quest through the farm's save; the mug ring's text, model, and that it shows only after the warning.
- **Still to come in step 12:** L4, P1, P2.

## 2026-11-26: Quest-issued jobs and S3 (build order step 13 of quests_levels_story.md)

### Ryan chose

- Step 13: a job handed out by a quest and not by the board (Chet's envelope), then S3 "Certified in Three Fonts" as section 6 has it. Gate: credibility 20 or lab level 6. 1 quest point for any finish; on time and traceable pays the full envelope (200 CR) and Chet owes you one; late or untraceable pays half and gets a sour line. An envelope that is dropped or runs out is back the next morning, as often as it takes. The honest-or-quiet as-found choice is not in this slice.

### Agent's notes (flagged for Ryan, not his words)

- **The job is the quest's own data.** A farm's quest may have `job`: a template as `data/economy.json` has them (id, customer, item, discipline, min_tier, pay, due_in_days, bench_minutes), without `min_band` or `area`. `GameState.issue_quest_job` copies it into `active_jobs` with a job number, the day and a due day, as `accept_job` does, and adds `quest` (the quest's id). The row `complete_job` writes to `job_log` carries `quest` too; a board job and its row have no such key. The board is filled from the economy templates only, so the envelope is never on it, never takes one of its places and is not touched by its refresh.
- **No new farm field.** Whether the envelope is out, done or gone is read from `active_jobs` and `job_log`, which are saved and sent to guests already. `SaveGame.VERSION` stays 1 and `CoopSession.PROTOCOL` stays 16 (pinned in `test_quests_s3`). The save check now reads `quest` as text and `flat_cut_pct` as a number on a job when they are there. An older build ignores the two extra keys on a job.
- **It is taken for you** [ASSUMPTION]. There is no quest log or accept button yet (build step 7's log shows quests; accept and turn-in are not built), so the envelope goes into `active_jobs` in the same look that offers S3, and the step "Take the envelope job" is done at once. The lab is not asked whether it can do the job first: the envelope arrives with no pressure standard owned, and the bench refuses it until there is one.
- **Two steps, not the design's three rows.** Rows two and three of the table are one check (a `job_log` row for the job), so the quest has `envelope` and `hand_back`. The ids are in saves from now on.
- **The money is the job's pay, not a quest reward.** The job pays 200 CR through `complete_job`. A job that says `flat_cut_pct` (50 here) is cut once by that much when it is late, untraceable or both, in place of the board's two cuts (50 % late, then 75 % untraceable), so the worst case is 100 CR as the design says, not 25. The quest's own reward is the quest point. The endings stay words only: `clean` when the envelope's row is on time and traceable, else `sour`.
- **The envelope is otherwise a normal job** [ASSUMPTION]: it earns or costs credibility as a board job does (clean +2, late -3, untraceable -5), gives the job XP, and counts for any quest that counts `job_log` rows. Tell me if Chet's work should stay off the lab's record.
- **Running out costs nothing** [ASSUMPTION]. A board job past its grace days costs 5 credibility. The envelope does not: the quest cannot be lost, so it should not be a way to bleed credibility either. The phone says it ran out, then Chet says it is back, then the new job's line, in that order, all in the same morning (the morning that removes it also hands out the next one). The new envelope has a new job number and three more days.
- **"Dropped"** has no command in the game today: a job cannot be given back. The rule is written for any way the job leaves `active_jobs` without a `job_log` row, so a drop command built later needs nothing more here.
- **It comes back on an offering look**, which is every morning and also when a farm is opened. So a save made with the envelope gone has it again when loaded, without waiting for the morning.
- **`any_gate`** is how "or" is said: a list of gates dictionaries beside `gates`, and at least one must hold (all of that one's keys). `gates` must still all hold. S3 has `[{ "credibility": 20 }, { "lab_level": 6 }]`. `credibility` is a new gate key (the farm's points). A new farm starts at 10 and the first clean audit adds 10, so S3 usually arrives the morning after the first clean audit.
- **`quest_job`** is a new check: 1 once the named quest's job is accepted or has its row.
- **The gauge is a pressure gauge** [PLACEHOLDER], Tier 1, so the lab needs the WD-1 (400 CR from Bram, after the first clean audit opens Tier 1). That matches the gate. A lab that reaches S3 by lab level 6 without Tier 1 open cannot do the envelope yet, and it keeps coming back until it can.
- **Not modelled:** the as-found being out of tolerance "by design". A job has no as-found reading today; that and the honest-or-quiet choice wait for the later slice.
- **Chet owes you one is a line only.** Nothing is recorded for it. A later quest can ask the same question of the `job_log` row (`quest`, `on_time`, `traceable`).
- **Words and numbers are placeholders** [PLACEHOLDER]: Chet's four lines (`npcs/chet` in `data/dialogue_dispatches.json`), "Chet's customer", the job's line on the phone, 200 CR, the half, three days, 40 bench minutes.
- **Two older tests changed** (`test_quests.gd`): the list of known checks has `quest_job`, and the L3-closed test runs on L1 and L3 only, because it raises credibility past 20 and S3 now speaks there.
- **Tests added** (`tests/test_quests_s3.gd`, 21): S3's data and Chet's lines; the envelope not being a board template; the offer at credibility 20, at lab level 6, and not after a command; `any_gate`; the job in `active_jobs` with a board job's shape and never on the board through 12 days of refreshes in both bands; refused at the bench with no standard; clean, late, untraceable and both; a board job still cut twice; running out three times and then done clean; dropped three times; a save mid-quest, a finished save, a save with the envelope gone, an old save, a save with a bad mark; a guest's copy and a guest at the bench; bad `job` and `any_gate` data refused.

### After review (2026-11-26, agent's notes, not Ryan's words)

- **The envelope holds no space in the lab** [ASSUMPTION]. It was counted as a pressure job in progress. A lab at lab level 6 with one pressure space and no WD-1 could not do the envelope, had every pressure board job refused as "area is full", and could not clear the space either, while the envelope kept coming back. Now `jobs_in_progress` and `_lab_spaces_in_use` leave out a job with a `quest` mark, so the plan board, `job_area_problem` and `lab_clear_problem` count board jobs only. This matches `complete_job`, which never asked the envelope for an area, and `issue_quest_job`, which never asked the lab for room. So the envelope can be done beside a board job in a one-space area, and with no pressure area at all. Tell me if a quest's job should need an area like any other.
- **The save check is tighter.** A `job_board` entry with `quest` or `flat_cut_pct` is refused (a quest's job is never on the board), and so is a save with two `active_jobs` from one quest.
- **A finished envelope is not put in `_board_taken`.** That list holds the board's jobs off today's board; the envelope was never the board's.
- **The "ran out" line stays where it was.** The board's cancellations go through `_morning_notes`, which are posted after the morning's quest look. Sent that way, "ran out" would land after Chet's line and the new job's line. It is posted at once so the order stays ran out, Chet, new job.
- **Work that would end past the grace days cannot start.** `job_bench_problem` refuses it ("Not enough time") for the envelope as for a board job, so an envelope at the bench never crosses the 06:00 that would take it away. Work that crosses the 06:00 after the due day is late: 100 CR, and the morning in the middle of it hands out no second envelope.
- **Tests added** (3, and two made stricter; 24 in the file): the envelope out in a one-space pressure area (the space can be cleared, a board job is accepted, a second board job is not); bench work across dawn coming out late with 100 CR and no new envelope; work that would end past the grace days refused, then run out and handed out again at no cost; the save check refusing the marks on the board and two jobs from one quest; running out leaving credibility exactly as it was.

## 2026-11-26: Daily asks (build order step 14 of `docs/design/quests_levels_story.md`)

### Ryan chose

- Step 14: D2 as section 6 has it. One small ask a day for each player from lab level 3, picked by the day's seed. Lin: "Could you bring me three Biscuit Reeds? They need to be in spec." Bram: "Could you mine me two ore or stone seams, Doc, if you're out that way?" Odalys: "Could you check the rover's steering encoder against a block for me?" Orin: "Would you till me a row by the beacon?" 30 to 60 CR and a small XP certificate. A missed ask is gone the next morning with no penalty. Daily asks pay no quest points. The phone's look does not change and the quest log is not built here.

### Agent's notes (flagged for Ryan, not his words)

- **A daily ask is a quest of kind `daily`**, a player's own (`scope` player), in `data/quests.json`: `daily_lin_reeds`, `daily_bram_ore`, `daily_odalys_block`, `daily_orin_row`. The ids are in saves from now on. The engine refuses a daily that is not a player's own or that pays quest points.
- **No new farm field.** Today's ask is an entry in `player_quest_state` like any player's own quest, and its `accepted` (the day index) says which day it is of. `SaveGame.VERSION` stays 1 and `CoopSession.PROTOCOL` stays 16 (pinned in `test_quests_d2`). A guest sees their ask through `player_quest_state`, which is sent already; `QuestEngine.daily_ask` and `daily_done` read that alone, for a quest log later.
- **The pick** is `daily_roll(world_seed, day, player)`, the first 28 bits of a SHA-256 of the three, modulo the number of asks that are open to that player now. It draws nothing from the farm's generator, so asking changes nothing else, and the host and a reload agree. Because it is taken among the asks open at that moment, a farm that digs up its first block later in the day would roll differently, but by then the ask is held and is not picked again.
- **When it is given**: on an offering look, which is every morning and when a farm is opened, and for a guest when they come in (so a friend who drops in at noon has an ask). Reaching lab level 3 in the middle of a day gives nothing until the next morning or opening. A player who is away is not asked; their old ask is taken out when they are next present.
- **Missed or done, it goes the next morning.** An entry of an earlier day is erased on the next look. Nothing is said about it, nothing is paid and no credibility moves. The same ask can come again another day, and two players can be asked the same thing on the same day.
- **Counting starts when the ask is given**, as for any quest (the counters' base is taken at the offer).
- **Lin's ask counts the farm's sales** [ASSUMPTION]. `crops_sold_in_spec` is kept for the farm as a whole (Lin buys from the shared bin), so in co-op any player's sale of three in-spec Biscuit Reeds does it for whoever holds the ask. Odalys's counts the player's own checks. Bram's and Orin's were the player's own at first and count the farm's now: see "After review" below.
- **Lin's ask is not held back when no reeds are near ready.** It can come on a day it cannot be done. It costs nothing to miss. Tell me if it should wait for a planted reed.
- **Odalys's ask needs a block**: it is open only when `found_blocks` is not empty (a new check, `found_blocks`). Without one the roll is taken among the others. Blocks are the farm's, so one player's find opens it for all.
- **A check with a block is now counted** (the smallest record there was room for). `GameState.check_with_block(instrument_id, player_id)` adds one to `action_counts[player]["check_with_block:<instrument>"]` with 0 XP when the check gave a result; a refused check and the manager's are not counted. `FarmCommands` passes the player as it does for other actions. The check still changes no sensor, no drift, no log and no block; the older test "the check changes nothing" now leaves `action_counts` out of its comparison and asserts the count instead. An older build ignores the extra key.
- **"By the beacon" is loose** [ASSUMPTION]: Orin's row is six cells of the plot tilled by the player, anywhere. A cell's place is not recorded by `till`, and the plot is beside the beacon already. It is open only while six cells are left to till (a new check, `plot_untilled`), so a fully tilled plot is not asked for a row. If it should mean cells within some distance of the beacon, `till` would need to count those apart.
- **Paid once a day**: the credits (60 Lin, 40 Bram, 30 Odalys, 30 Orin) and one 25 XP certificate, all [PLACEHOLDER]. The certificate's rule "once per quest per player" is lifted for a daily: each day's ask gives its own. Spending one is not written to `xp_certificates_spent` (that list is what stops a second one, and would also grow for ever).
- **Daily asks stay on their farm.** They are left out of what travels in a guest's file (`travelling`, `player_quests`, the profile's held certificates), and a record that names one gives nothing on another farm. Otherwise a certificate earned on one farm could be claimed again on each farm visited. The certificate itself stays in that farm's save for the guest, as any held certificate does.
- **The line on the phone** is the giver's line and then what counts: `LIN: Could you bring me three Biscuit Reeds? They need to be in spec. Today's ask: Sell Lin three in-spec Biscuit Reeds.` A normal quest says "New quest, <title>." there. In co-op the phone is shared and the line does not say which player it is for [ASSUMPTION]; the quest log (step 7) is where that belongs. Progress and "QUEST DONE" lines are the engine's usual ones.
- **Orin is new as a giver**: `npcs/orin` ("Old Orin") in `data/dialogue_dispatches.json`, with two lines. Bram gained a `quests` section. All eight lines are [PLACEHOLDER].
- **Three older tests changed**: `test_quests.gd` (the list of known checks has `found_blocks` and `plot_untilled`), `test_reference_blocks.gd` (above), and `test_quests_s2_l2.gd` (the rule that Odalys's lines end "Warmly, Dispatch." now applies to her S2 notes, not to every line she has; her daily lines are short).
- **Tests added** (`tests/test_quests_d2.gd`, 16): the data; no ask below lab level 3 and none after a command; one ask a day and its line; the pick being the same for the same seed, day and player, covering all four over 40 days, differing between players; the block ask never picked without a block and the row never with under six cells left; each of the four done and paid once with one certificate and no quest points; counting from when given; a missed ask gone with nothing lost and a new one given, also after days with nobody present; the same ask done on three days paying three times; a save mid-ask, a done save, a save loaded on a later day; the pick after a reload; an old save and a save with an unknown daily id; two players with their own asks, the guest's view through `FarmSync`, an away guest; picks apart over 12 days; the guest's file holding none of it and a claiming record paying nothing; a guest's block check.

### After review (2026-11-26, agent's notes, not Ryan's words)

- **An ask about something shared can no longer be put out of reach** [ASSUMPTION]. Orin's row was open while six cells were untilled but needed six of the asker's own tills, so a second player tilling could leave it impossible; Bram's ore had the same hole with the fissures. Now a counter step may say `whose: farm`, and then every player's doing counts, in a player's own quest too. Orin's and Bram's steps say so, as Lin's sale already did in effect. Bram's ask also has an offer: at least two fissures open (`fissures_open`, a new check; `GameState.open_fissures`). So the pool that the offer looks at can only shrink by doing what the ask counts. Each player who holds the ask is still paid once, their own: two players asked for the same row are both paid when six cells are tilled between them. Odalys's check stays the player's own; a check does not run out. Question for Ryan: is "anyone's tilling or mining counts for whoever was asked" right, or should a player have to do their own (and then an ask may sometimes be impossible, at no cost)?
- **Lin's ask is still the one that can be impossible on its day** (no reeds ready). Nothing is lost by it; question 3 in the PR stands.
- **The day of an ask turns at 06:00 only.** `GameClock.get_day_index` changes when `day_started` fires, so an ask worked on at 05:50 and finished before 06:00 pays, and at 06:00 the entry is erased and a new ask given; progress does not carry across. No code change, one test.
- **Certificates build up** [intended, for Ryan to confirm]. A daily certificate is held until its player spends it, so a player who does every ask and spends none holds one more each day (25 XP each, placeholder). Nothing caps the pile; it is in the farm's save under `xp_certificates`. If that should be capped, or the certificate should lapse with its day, say so.
- **The pick depends on what is open when it is made.** A player who comes in later in the day may roll among other asks than one there in the morning (a block dug up since, a row tilled since). An ask once given is held for its day and never picked again, through any look, save or load. Said in a code comment on `pick_daily` and tested.
- **Tests** (`tests/test_quests_d2.gd`, 20 now): four added (a shared ask never out of reach, for the row and the ore, and no ask with under two fissures open; the 06:00 turn; a forged record naming daily asks ignored by `take_brought`, held or not; a held ask kept when the pool changes, through a save and a load). The two-player test now has the row done between the two and both paid once. `test_the_four_asks_are_shipped` checks directly that no id in `player_quests()` is a daily. `test_reference_blocks.gd` now takes only the `check_with_block:` keys out of its comparison, not all of `action_counts`.

## 2026-11-26: Wring the Blocks and P3 (build order step 15 of `docs/design/quests_levels_story.md`)

### Ryan chose

- Step 15 as sections 7 and 5 have it: mini-game 2, Wring the Blocks (slide and turn, hold the slide's speed in the green; Earthworks widens the green), then P3, The Missing Blocks, from Old Orin: Earthworks 5 or two blocks found; find three more gauge blocks, check an instrument with a block, build a length Orin names; Earthworks XP, 1 quest point and a felt-lined case that is for show only. A poor try gives what a skip gives. The phone's look does not change and the quest log is not built here.

### Agent's notes (flagged for Ryan, not his words)

- **The game** (`scripts/minigames/wring_the_blocks.gd`, `ui/minigames/wring_the_blocks.tscn`) follows Set the Zero: one button (Space, E, Enter, a click or a pad's A), Esc skips, `finished(score)` with 0 to 100 or `MinigameScore.SKIPPED`, the motion from a seeded generator, `advance(seconds)` for tests. Three parts: pick the blocks, then for each joint a slide and a quarter turn.
- **The length** (`scripts/metrology/gauge_stack.gd`) is the sum of three pieces the farm holds (two if it holds two) [PLACEHOLDER], shown with a tray of up to six [PLACEHOLDER]. It is worked out from the farm's seed, the day, the player and the pieces held: one length a day for each player [ASSUMPTION], the same on the host and on a guest's screen, and nothing is saved. Any blocks that add up to it are taken, not only the ones it was made from. It is only ever a length; no instrument is named.
- **The slide.** Holding pushes the speed up and letting go eases it down; a drag that changes along the slide (its phase from the seed) makes the same hold push more or less. The score is the share of the slide, after a short lead-in, spent with the speed in the green; 90 % in the green is full marks. **The turn.** Holding turns the block at a speed from the seed (70 to 100 degrees a second); letting go at 90 degrees is 100, at the mark's edge 95, and it falls in a straight line to 0 at eight times the mark's half-width from 90 degrees (`MISS_AT = 8`). A joint is 60 % slide and 40 % turn; the stack's score is the mean of its joints. Every one of these numbers is [PLACEHOLDER].
- **Earthworks widens the green and the turn's mark**, from the base at level 1 to twice as wide at the top [PLACEHOLDER], by the same share Set the Zero takes from Calibration (`MinigameScore.sweet_share`, now with the skill as an argument). The design says "the green"; widening the mark too is mine [ASSUMPTION].
- **Section 7.5 holds here too**: Relaxed (wider, slower), Sharp (narrower), Off (no game; the build goes through as a skip); no hold over 2.5 s (the game lets go); nothing moves until the button is pressed, in the slide and again in the turn. There is no practice swing as Set the Zero has [ASSUMPTION].
- **How it is opened**: J from the stopped rover, with two gauge pieces or more, at any time [ASSUMPTION]. `build_block_stack` is a new host action (a guest asks the host, as for every action; no new message, `CoopSession.PROTOCOL` stays 16). Only P3's last step uses the score. A build outside the quest does nothing but count.
- **A score changes nothing but the quest's bonus.** `GameState.build_block_stack` raises `action_counts[player]["build_block_stack"]` (0 XP) and nothing else: no reading, as-found, verdict, tolerance, audit, log or block. So a skip and a poor try leave the very same farm (tested by comparing the whole saved farm). The manager's build is not counted.
- **P3 is `missing_blocks`**, with steps `find`, `check` and `stack`, in order. The ids are in saves from now on. Gate: `any_gate` of Earthworks 5 or `found_blocks` 2 (the farm's blocks, so in co-op one player's finds open it for all).
- **"Three more" counts the farm's finds after Orin asks** [ASSUMPTION]: a new counter `blocks_found` (the size of `found_blocks`), so any player's dig counts for whoever holds the quest, as blocks are shared. The check and the stack are the player's own. A counter may now end in `*` to add up every count that starts so: `check_with_block:*` is a check of any instrument.
- **The pay**: 150 Earthworks XP [PLACEHOLDER], 1 quest point, the case. P3 pays no credits, and the quest bonus (section 7.2) was a share of credits, so it would have been nothing. Now the same share is added to a quest's skill XP too: Fine 15 XP more, Reference 30 XP more [ASSUMPTION]. S1 pays no skill XP, so it is unchanged. Reference also has a line from Orin.
- **Keepsakes** are a new section `keepsakes` in `data/quests.json` (a name and a text). A quest's `rewards.keepsake` names one. A player holds the keepsakes of their own quests that are done (`QuestEngine.keepsakes_of`), so there is no new farm field (`SaveGame.VERSION` 1), it can't be held twice, it comes with the done quest in a guest's file, and it does nothing. The engine refuses a keepsake on a farm's quest, a daily ask or a quest with `closed_when`. Nothing shows keepsakes yet but the "QUEST DONE" line; a place to look at them belongs to step 10 or the quest log.
- **One older test changed**: `test_quest_minigame.gd` (a shipped mini-game step needed an instrument; a Wring the Blocks step has none).
- **Tests added**: `tests/test_wring_the_blocks.gd` (13) and `tests/test_quests_p3.gd` (16).

### After review (2026-11-26, agent's notes, not Ryan's words)

- **A score counts only where a step is open.** `build_block_stack` is not one of FarmCommands' `SCORED` actions (the host cannot replay the game), so the host now takes the sender's score only when that player has an open step that carries Wring the Blocks (`QuestEngine.has_minigame_step`, which now knows the stack step). Anywhere else the build is a skip, whatever was sent. On the player's own screen a game played with no ask open is shown with its grade and "Practice: nothing is kept."
- **The length played is sent with the score.** `build_block_stack(target, score)`: the host compares the length the screen showed with today's. If they differ (the day turned at 06:00 mid-game, or a find reached the farm), today's length is built, the answer has `changed`, the score is a skip's, and the phone says "the length asked for changed while you worked ... the try is not graded." No new message; `CoopSession.PROTOCOL` stays 16 (the action's arguments changed inside this same unmerged PR).
- **The blocks picked on the screen are not checked by the host.** Picking is part of the game on the player's PC, and is not sent. The host builds the length from the pieces it holds. A changed client could skip the picking; all it could gain is the score, which is bounded as above and pays at most the grade's bonus XP [ASSUMPTION that this is acceptable for co-op with friends].
- **The bonus is the player's who played.** `missing_blocks` is `scope: player`; a guest who finishes at Reference gets the 150 XP and the 30 more, and the host gets nothing (tested).
- **Nits.** The note above on the turn's score was wrong and is corrected (the code was right and is unchanged: 0 at eight times the mark's half-width, `MISS_AT = 8` [PLACEHOLDER]). `GaugeStack.stack_seed` is now a SHA-256 of text, as `QuestEngine.daily_roll` is, so every PC and build gets the same length; a day's length is therefore another than before this commit. A guest's `gauge_pieces()` is tested to equal the host's, order and all (no fix was needed). When the game ends a hold at 2.5 s the screen says "The hold ran out. Press again to go on." A Relaxed turn is tested to reach the mark within one hold (the slowest is 70 x 0.7 x 2.5 = 122.5 degrees).

### Questions for Ryan

1. P3 pays no credits. Is "the grade's bonus goes on the skill XP too" right (Fine +10 %, Reference +20 %), or should P3 pay some credits and keep the bonus there?
2. "Find three more": should any player's find count for whoever holds P3 (as built, since blocks are shared), or only the player's own digs?
3. One length a day for each player, and only a length. Should Orin name a new length on every try, or name an instrument to check with the stack?
4. J from the stopped rover opens the game whenever two blocks are held. Should it be at the lab or bench instead, or only while P3's step is open?
5. Any blocks that add up are accepted; a tray of six, a stack of three. Right sizes?
6. The turn's mark widens with Earthworks as the green does. Keep, or only the green?
7. No practice swing in this game. Add one?
8. The tuning numbers and the 150 XP are placeholders: say if any feels wrong when played.
9. Where should the felt-lined case show before the collection (step 10) exists? Today it is only named on the phone.
10. Orin's three lines are placeholders.
11. The host does not check which blocks were picked on the screen, and takes the player's own score (only where a Wring the Blocks step is open, and only for today's length). Is that enough for co-op with friends, or should the picks be sent and checked?

## 2026-11-26: Hold the Reading (build order step 16 of `docs/design/quests_levels_story.md`, mini-game 3)

### Ryan chose

- Step 16 as section 7 has it: mini-game 3, Hold the Reading (the reading wanders as the standard settles; hold to lift the bracket, let go to drop it; the score is the share of time inside; 10 to 15 s). Its score scales the operator's uncertainty term by Set the Zero's factors and never the standard's own uncertainty. Uncertainty slows the wander, to half speed at 99.

### Agent's notes (flagged for Ryan, not his words)

- **The game** (`scripts/minigames/hold_the_reading.gd`, `ui/minigames/hold_the_reading.tscn`) follows the other two: one button (Space, E, Enter, a click or a pad's A), Esc skips, `finished(score)` with 0 to 100 or `MinigameScore.SKIPPED`, the motion from a seeded generator, `advance(seconds)` for tests, fixed 1/60 s steps so the frame rate does not change a score, and the farm's clock speed does not run it.
- **The wander** is three slow sine waves (0.11, 0.19 and 0.31 Hz, shares 0.5, 0.3, 0.2, phases from the seed) on a chart of -1 to 1, at 0.8 of the chart, calming in a straight line to 35 % by the end of the run [PLACEHOLDER, all of them]. The run is 12 s [PLACEHOLDER], inside the design's 10 to 15 s. The bracket is 0.18 of the chart each side of its middle [PLACEHOLDER]; holding lifts it and letting go drops it, with a little drag. The chart shows the trace of the last 4 s, the bracket, the word IN or OUT (so it does not rest on colour), and a bar of the time left.
- **Uncertainty slows the wander**: the waves run at full speed at level 1 and at half speed at 99, by the same front-loaded share the other games take from their skills (`MinigameScore.sweet_share` with `uncertainty`). It is each player's own skill. It does not change the bracket's height: that is the tolerance band, and only the difficulty sets it.
- **Section 7.5 holds**: Relaxed (bracket 50 % taller, slower wander), Sharp (shorter bracket, faster), Off (no game; one click as before); no hold over 2.5 s [PLACEHOLDER] (the game lets go, says "The hold ran out. Press again to lift.", and only a new press lifts again); nothing moves until the first press. There is no practice swing [ASSUMPTION].
- **Which calibrations get it** [ASSUMPTION]: a unit (not a standard) whose standard today is the humidity generator or the pressure controller (`MinigameScore.SETTLING_STANDARDS`, `MinigameScore.game_for`). Today that is the hygrometer, and the dome pressure sensor once the pressure controller is bought and takes it over from the WD-1 gauge (`takes_over`); until then the dome pressure sensor plays Set the Zero. The WD-1 gauge is calibrated against the pressure controller too, and it is a standard. Every other calibration keeps Set the Zero. A standard's own calibration keeps Set the Zero because the U of that calibration goes on the standard's in-house certificate, and a score must never change a standard's uncertainty.
- **When it appears** is as Set the Zero: the lab's first calibration of a kind, an open quest step that carries a bench game for the instrument, or CAREFUL. The hygrometer is in service on every new farm, so its first calibration opens Hold the Reading, and that may be the first mini-game a new player meets.
- **What a score is worth.** Good, Fine and Reference leave 0.8, 0.6 and 0.4 of the operator's term (`u_op`) in the uncertainty the record states (`MinigameScore.operator_factor`, the same table as the residual's). The factor waits on `DriftingSensor.next_operator_scale` (not saved), is used by the next `GameState.calibrate` of that instrument and is 1.0 again after it, refused or not. The record's `standard_uncertainty` and `tur` come from the budget with that one term scaled. The standard's own terms, the resolution, a robot's term and k are untouched.
- **What it never changes** [ASSUMPTION]: the TUR refusal, the acceptance limit and the pass/fail verdict are worked from the plain budget, so a score cannot pass a calibration a skip would fail or refuse. The as-found and as-left readings, the interval, the due day, audits and the standard's certificate are as a skip leaves them. A Hold the Reading unit takes no smaller as-left residual, and a Set the Zero unit no smaller operator's term: one factor each, never both.
- **No XP from a score** (changed after review): the clean-TUR XP is judged on the plain TUR, which every record now keeps as `plain_tur`. Tests compare the whole farm with and without a score and allow only the record's stated U and TUR to differ.
- **A skip and a poor try** (under 60) leave exactly the same farm, compared whole (`farm_to_dict`) in the tests.
- **Co-op**: the host picks the game from the instrument, so a guest never says which game it played and `calibrate_at_bench` is unchanged (`CoopSession.PROTOCOL` stays 16). The host counts a guest's score only where a game could have been due (`MinigameScore.allowed`) and holds it to 0 to 100. No new farm field; `SaveGame.VERSION` stays 1.
- **Quests**: `hold_the_reading` is a mini-game a step may carry (a count of one instrument's `cal_log` rows, as for Set the Zero). A step that names either bench game is graded by the game its instrument plays (`MinigameScore.grades_step`), so a step on the hygrometer that names `set_the_zero` would be played and graded as Hold the Reading. S1's step is on the soil probe (gravimetric kit) and stays Set the Zero. No quest was added or changed.
- **The bench** shows "Hold score N of 100: GRADE, your share of the uncertainty X % smaller." and the budget view shows the terms with the operator's term at the score's factor. The phone's look is unchanged.
- **One older test changed**: `tests/test_set_the_zero.gd` used the hygrometer; it now uses the rover's steering encoder, a Set the Zero unit that is in service on a new farm.
- **Tests added**: `tests/test_hold_the_reading.gd` (22; 26 after review).

### After review (2026-11-26, agent's notes, not Ryan's words)

A second model (Sonnet) reviewed the PR. What changed:

- **A score earns no XP.** The clean-TUR XP (Uncertainty XP and lab XP) read the record's lifted TUR, so a Reference score could earn XP a skip would not, and that skill feeds back into later operator terms. It is now judged on the plain budget's TUR. Every calibration record keeps that as `plain_tur` beside `tur` (a key in the record, not a farm field; a record without it reads as plain; `SaveGame.VERSION` stays 1). The whole-farm test now allows only the record's `standard_uncertainty` and `tur` to differ, and a new test puts the hygrometer's plain TUR just under the clean line: a Reference score lifts the stated TUR over it and earns nothing more.
- **The frame rate cannot change a score.** `advance()` keeps what is left of a frame and moves only in whole 1/60 s steps. Tests give frames of 1/60, 1/30, 1/144, 0.05 and 0.1 s and uneven mixes: the same run and score.
- **A standard and a robot take no factor**, even if one is left waiting: `GameState.calibrate()` takes the factor back and does not use it when the instrument is a standard or a robot does the calibration.
- **Co-op trust, said plainly** [ASSUMPTION]: the host checks that a game could have been due and holds the score to 0 to 100. It cannot know the game was played, or how well; the score is the sender's word, as for Set the Zero. Among friends that is accepted. A made-up score can gain the record's stated U and TUR (or the smaller as-left residual of Set the Zero) and a quest's bonus, never a verdict, an audit or XP.
- **The bench names the figures.** After a counted score the standard line reads "TUR 4.6:1 (U and TUR with your steady hold)". If the plain TUR is under the clean line it reads "(U and TUR with your steady hold; without it TUR 3.9:1, marginal, under 4:1)". The verdict and the limit are on the plain basis. The phone shows no TUR from a bench calibration, and its look is unchanged.
- **Quest data is checked**: a step must name a bench game its instrument plays by the data (`MinigameScore.games_in_data`), or the quest does not load: `hold_the_reading` on the soil probe or on a standard is refused, and so is `set_the_zero` on the hygrometer. The dome pressure sensor may name either, since buying the pressure controller changes its game; for that one case a step is still graded by the game played (`MinigameScore.grades_step`). S1 loads as before. The fixtures of `tests/test_quest_minigame.gd` named the hygrometer with Set the Zero and now name the steering encoder.
- **Small things**: the hold cap's comment says 2.5 s; the result line is in plain words; the grade test checks the exact factors 0.8, 0.6, 0.4, 0.4; the helper's note in `tests/test_set_the_zero.gd` names the steering encoder. No assertion was lost in that switch (it was a change of id), and the hygrometer's budget is checked in `tests/test_hold_the_reading.gd`.

### Questions for Ryan

1. Which calibrations should get Hold the Reading? As built: units calibrated against the MD-2P humidity generator or the HB-700 pressure controller, so the hygrometer, and the dome pressure sensor once the pressure controller takes it over. Standards keep Set the Zero.
2. The hygrometer is in service on a new farm, so its first calibration opens the 12 s Hold the Reading, and that may be the first mini-game a player meets, before Set the Zero (S1's soil probe step is still Set the Zero). Is that all right, or should the first game always be Set the Zero?
3. The record states the smaller U and the higher TUR, while the acceptance limit, the verdict and the TUR refusal stay on the plain budget. Keep that, or should the limit follow the smaller U (then a score could change a verdict)?
4. The clean-TUR XP is judged on the plain TUR, so a score earns no XP (changed after review). Right, or should a steady hold that lifts the TUR over the clean line earn it?
5. The numbers are placeholders: a 12 s run, a bracket of 0.18, three waves, calming to 35 %, a 2.5 s hold cap. Say if any feels wrong when played.
6. A quest step must name a game its instrument plays, or the quest does not load. The dome pressure sensor may name either bench game and is graded by the one played, because buying the pressure controller changes its game. Right?
7. No practice swing here either. Add one?
8. In co-op the host cannot know a guest played the game; it checks only that a game could have been due and holds the score to 0 to 100 (the same as Set the Zero). Accepted among friends, or should the host replay the guest's presses to check a score (a larger change, and a new protocol)?

## 2026-11-26: Thread the Spool (build order step 16 of `docs/design/quests_levels_story.md`, mini-game 5)

Built from section 7 of the design (7.1 row 5, 7.2 to 7.6). Every number is a placeholder and is a named constant in `scripts/minigames/thread_the_spool.gd` or a row of `MinigameScore.GRADES`.

- **The game**: the spool hangs from the player's hand and sways. The sway is a sum of three slow waves whose starting points come from a seed, so the same seed gives the same sway in a test or a replay. Left and Right push the hand; the first press starts an 8 s lowering. Nothing moves before that press. The game moves in whole steps of 1/60 s, so the frame rate does not change a score.
- **The score**: 0 to 100 from the spool's mean distance from the slot over the last 1.5 s of the lowering. Inside the slot is 95 to 100; it falls in a line to 0 at eight slot half-widths. [ASSUMPTION: the design says "centering at the moment of seating"; one instant would make the score a matter of one frame, so the last 1.5 s is read.]
- **Husbandry** (section 7.3): slows the sway's clock, to half speed at level 99, by `MinigameScore.sweet_share`, the same front-loaded curve the other games use. [ASSUMPTION: the design gives no size.] The difficulty setting widens or narrows the slot and speeds the sway as it does the other games' marks.
- **When it plays** (section 7.4): only while this player has an open quest step that carries `thread_the_spool`. Such a step must be a counter of `slot_spool`, or the quest does not load. The farm screen's relay button opens the game then; Skip, the game switched off, and a farm with no such step all seat the spool as before.
- **The quest**: no quest counted seated spools, so one small quest was added to make the game reachable: `a_clean_line` (Odalys, kind lab, farm-wide), offered on a morning with a spool in stock; one step, seat a spool; 60 CR and 100 lab XP. Its words and pay are placeholders.
- **What a score does**: the host hands its cut of the score to `GameState.slot_spool_into_relay(player_id, score)`, which reads it in one place: the seat's Husbandry XP and lab XP are times 1.15 (Good), 1.3 (Fine) or 1.5 (Reference), as section 7.2's table says. The score is also kept with the quest step, so the quest pays its Fine or Reference bonus and Odalys has a Reference line. Which spool is taken, whether it is damaged, the lag multiplier, the stock and the relay are the same at every score. There is no wear mechanic.
- **Skip and a poor try**: a score under 60 leaves the farm exactly as a skip leaves it. A test compares the whole saved farm.
- **The host's cut**: the score rides as the last argument of `slot_spool_into_relay`, as it does for `calibrate_at_bench`, so the protocol is still 16 and the save version still 1. No farm field was added. With no open step for the sender the score becomes SKIPPED; otherwise it is held to 0 to 100.
- **Not built**: the practice swing (section 7.5). The tunnels' relay button seats a spool with one click and does not open the game.

### Questions for Ryan

1. Should a good seat last longer, once spools wear? Spools do not wear today and no wear was added; the design's "seated spool takes less wear" is waiting on that.
2. This is the first score that is worth XP: times 1.15, 1.3 or 1.5 on one seat's 25 Husbandry XP and its lab XP, and only while the quest step is open. Hold the Reading's review took XP away from a score, because in co-op the score is the sender's word. Keep the multiplier here (at most 13 more Husbandry XP per quest), and should the other games get it?
3. The new quest "A Clean Line": is Odalys the right giver, and are 60 CR, 100 lab XP and her three lines all right? Should it repeat, so the game comes back?
4. The score reads the last 1.5 s of the lowering, not the last instant. Right?
5. The numbers: an 8 s lowering, half-speed sway at Husbandry 99, a slot 4 % of the reach wide each side, a 2.5 s hold cap. A spool nobody steers earned no more than Fine in testing and usually no grade. Say if any feels wrong when played.
6. Three edges: on a farm whose best spool is already seated, the step waits for a better or a replacement spool; a spool collected and seated on the same day never sees the ask; the tunnels' relay button does not open the game. Change any of these?
7. No practice swing here either. Add one?

## 2026-11-26: Bram's wheel service (build order step 16 of `docs/design/quests_levels_story.md`, the repair action for mini-game 4)

Torque to Spec (section 7.1 row 4) needs a rover repair action to plug into, and there was none. This is the smallest one. The game is not built.

- **The action**: Bram re-torques the rover's five wheel nuts, in star order. In his bay, press Y or the new button under his trade. One press does it.
- **When it is due**: after the rover has driven 1500 m since the last service [PLACEHOLDER, `wheel_service/due_m` in `data/items.json`]. The meters are counted where the steering encoder's are, in `GameState.add_rover_usage`, so in co-op the host counts everyone's driving. When they come due Bram posts one line to the phone, and the bay says so on the way in.
- **No penalty**: nothing reads the meters but the service. An overdue rover drives, steers, wears and sells the same. A test compares the whole saved farm with and without overdue nuts.
- **Why a plain odometer and not the tire gauge or the steering encoder**: those are calibrated sensors with due dates and drift. Tying the nuts to one of them would give a bay service a metrology consequence, which is a penalty by another name.
- **What a service gives**: 25 Robotics XP to the player who asked (source `service_wheels`, sized like `slot_spool`) and 10 lab XP to the farm (source `lab_wheels`) [PLACEHOLDER, `data/skills.json`]. It is free. Because it is an XP source it is counted, so a quest step may be a counter of `service_wheels`.
- **Refusals**: on foot (the usual line), the rover in the tunnels, and not due (with the meters driven and the distance). The host does not check that the rover stands in Bram's bay; the screen does, as it does for his wide treads.
- **The score**: `service_wheels(player_id, score)` has the trailing score argument the other scored actions have. Nothing reads it, and `service_wheels` is not in `FarmCommands.SCORED`, so a guest cannot send one. What a good score is worth is left to the game's PR.
- **Co-op and saves**: the action rides the command path, so the protocol is still 16. One farm field was added, `wheel_meters`, as a later field: the save version is still 1 and a save without it loads with nothing driven. A new signal, `wheels_changed`, tells a guest's screen.
- **The phone**: the button is built in code inside Bram's panel. No scene and no look was changed.

### Questions for Ryan

1. Is 1500 m between services about right? It is a guess; say how often a visit to Bram should come up.
2. Section 3.2 says driving does not feed the lab level, and the lab's source list is fixed by a test. A bay service is not driving, so it gives 10 lab XP and the list has one more row. Keep it, or should a service give Robotics XP only?
3. Is 25 Robotics XP right (the same as seating a spool or calibrating a robot)?
4. Should overdue nuts ever matter? Today they never do. Your call if a mild cost is wanted later.
5. The service is free. Should Bram charge credits or ore?
6. The host does not check the rover is in the bay, the same as for wide treads. Tighten both, or leave both?
7. When Torque to Spec is built, what should a good score be worth: more XP on the service (as the spool does), a longer distance to the next one, or only a quest grade?
8. The key is Y and Bram's words are placeholders. Change any?

## 2026-11-26: Torque to Spec (build order step 16 of `docs/design/quests_levels_story.md`, mini-game 4)

Built from section 7 of the design (7.1 row 4, 7.2 to 7.6), on Bram's wheel service. It follows Thread the Spool's pattern throughout. Every number is a placeholder and is a named constant in `scripts/minigames/torque_to_spec.gd` or a row of `MinigameScore.GRADES`.

- **The game**: five wheel nuts, tightened in star order (top, then two places on each time). The wheel shows which nut is next by a ring, a pointer and its number, not by colour alone. For each nut the player presses and holds one button while the torque climbs a bar, and lets go at the click line. The game moves in whole steps of 1/60 s with the remainder carried, so the frame rate does not change a score.
- **Seeded**: the seed sets each nut's click line (60 to 85 % of the bar), how long a steady climb takes to reach it (0.9 to 1.5 s on Standard) and where the climb's surge starts. The climb swells and eases by 30 % but never stops or runs back. The same seed and the same presses give the same score.
- **Nothing moves before a press**: each nut waits for a press of its own, with no clock on the wait. [ASSUMPTION: the design says nothing moves before the first press; waiting before every nut is kinder and costs nothing.]
- **The hold cap**: no hold runs over 2.5 s (section 7.5 allows 3 s). At the cap, or at the bar's end, the game lets go and that nut is a miss (0): by then it is over the line on every difficulty, and the player never let go. (Changed after review: holding every nut to the top used to earn a grade at high Calibration.) A key still held down does not start the next nut.
- **The score**: a nut's closeness is 100 on the line, 95 at the sweet spot's edge, and falls in a line to 0 at a fixed 32 % of the bar from the line [PLACEHOLDER], so Calibration and the difficulty widen only the sweet spot and never move where a miss begins (changed after review); under and over count the same. The score is the mean of the five, 0 to 100.
- **Calibration** (section 7.3): widens the sweet spot, to twice as wide at level 99, by `MinigameScore.sweet_share`, the same front-loaded curve the other games use. The base sweet spot is 4 % of the bar each side. Relaxed is 50 % wider with a climb at 0.7 speed; Sharp is 25 % narrower at 1.2 speed; Off opens no game.
- **When it plays** (section 7.4): only while this player has an open quest step that carries `torque_to_spec`, the nuts are due, the rover is in Bram's bay and stopped, and the player is in it. Such a step must be a counter of `service_wheels`, or the quest does not load. Skip, the game switched off, and a farm with no such step all service the wheels as before.
- **The quest**: `to_the_click` (Bram, kind lab, farm-wide), offered on a morning with the nuts due; one step, a wheel service; 60 CR and 100 lab XP. Kind lab and farm-wide because the rover is the farm's, as the relay is for `a_clean_line`. The offer uses one new check, `wheels_due`, which reads `GameState.wheels_due()`. Its words and pay are placeholders.
- **What a score does**: the host hands its cut of the score to `GameState.service_wheels(player_id, score)`, which reads it in one place: that service's Robotics XP and lab XP are times 1.15 (Good), 1.3 (Fine) or 1.5 (Reference). The score is also kept with the quest step, so the quest pays its Fine or Reference bonus and Bram has a Reference line. The meters reset, the distance to the next service and everything else are the same at every score. A test lists the saved farm fields that may differ (XP, credits, the quest's state, the phone) and fails on any other.
- **Not built, on purpose**: section 7.2 says a repair's score "scales how long the repair lasts". Here the next service is due after the same 1500 m at any score, and no wear or penalty was added.
- **Skip and a poor try**: a score under 60 leaves the farm exactly as a skip leaves it. A test compares the whole saved farm and the phone log.
- **The host's cut**: `service_wheels` is now in `FarmCommands.SCORED`, so the score rides as the command's last argument: the protocol is still 16 and the save version still 1. No farm field was added. With no open step for the sender the score becomes SKIPPED; otherwise it is held to 0 to 100. A refused service (not due, on foot, in the tunnels) takes no score.
- **The phone**: no look was changed. The game is its own overlay scene, copied from Hold the Reading's.
- **Not built**: the practice swing (section 7.5).

### Questions for Ryan

1. Should a good torque make the service last longer (section 7.2)? Today the score changes only XP and the quest's grade; the next service is always 1500 m on. This also answers question 7 of the wheel service: for now, more XP and a quest grade.
2. "To the Click" is offered once, so the game is played once per farm, as with "A Clean Line". Should it come back at every service (a repeating ask from Bram), or play at every service with no quest at all?
3. Quests are offered in the morning. If the nuts come due and are serviced the same day, Bram never asks that time; he asks on the next morning they are due. All right?
4. Each nut waits for its own press, so the player can rest between nuts. Or should the five run on one clock after the first press?
5. Over the line counts the same as under. Should an over-torqued nut score worse (it is the worse fault on a real wheel)?
6. The numbers: click lines at 60 to 85 % of the bar, climbs of 0.9 to 1.5 s, a 30 % surge, a sweet spot of 4 % each side (8 % at Calibration 99), a 2.5 s hold cap. Say if any feels wrong when played.
7. Bram's three lines, 60 CR and 100 lab XP are placeholders. Change any?
8. No practice swing here either. Add one?

## 2026-11-26: Lab-level gates (build order step 9 of `docs/design/quests_levels_story.md`)

Ryan decided to turn on the section 3.4 table with its numbers as they are (all [PLACEHOLDER], to tune after play).

- **The table** is `lab_gates` in `data/skills.json`. A thing opens when the lab level is reached and its old condition holds. Built and gated: daily asks 3 (still in `data/quests.json`, checked equal by a test), Tier 1 at 5, job board 10, OIRM account 12, first contract 15 (offered by its old rule, provisional below the level), Tier 2 at 18, medium lab 20, robot 1 at 25, COLLECT SPOOL cards 30, robot 2 at 35, Tier 3 at 40, CALIBRATE cards 42, large lab and Accredited jobs 45, robot 3 at 65, robot 4 at 75.
- **Not built, so not gated** (rows kept with `built: false`): certificate wall 8, 4th job 28, second contract 35, relay dish 48, master audit 52, intrinsic silk contract 56, the Larder 60, 5th job 65, robot paint 85, plaque 92, gold border 99.
- **Existing saves** keep what they had open: `lab_gates_kept` (new saved field, `SAVED_LATER`, no version bump, no protocol bump, not shown by a signal because it only changes on load) is made once on a load with no such key. A farm that had finished the first contract also keeps Bram's sale of its standard with no tier gate.
- **The contract discount does not bypass the Tier 3 gate** [decided, section 3.4]. The old code did skip the OIRM, sign-off and Tier 2 conditions for the contract's standard; that is changed for new farms. Bram still lists it ("needs lab level 40") and the discount is held.
- **Where it shows**: the reason is in plain words ("Tier 2 equipment needs lab level 18 (the lab is level 9)."), on Bram's and the Kestrel's buttons ("needs lab level 18"), the Plan board's grow button, the job board note, the robot build and job card reasons, and the level-up phone line names what opens. The host enforces; a guest's copy has the same lab XP and kept rows.
- **[ASSUMPTION] The provisional way through**: the first contract's quest pays 75 % of the lab XP still missing to level 15 on top of its 400 (`lab_level/provisional_gap_share`); none if the row is kept. The OIRM account has no quest of its own to be provisional with, so it just waits for its level.
- **Hours** (test prints them; budget 20 at 5 h, 40 at 20 h, 60 at 50 h, log-linear between): level 5 at 2.2 h, 10 at 3.4 h, 12 at 3.8 h, 15 at 4.3 h, 18 at 4.7 h, 20 at 5.0 h, 25 at 9.0 h, 30 at 12.7 h, 35 at 16.4 h, 40 at 20 h, 42 at 23 h, 45 at 27.6 h, 60 at 50 h, 65 at 57 h, 75 at 72 h, 99 at 108 h. The lab XP an hour this asks is 512 (levels 1-20), 1 168 (20-40) and 3 928 (40-60), about 20, 10 and 5 traceable calibrations an hour. Every story beat is at or below 60.

### Ryan decided 2026-11-26

1. The contract's HB-700 may wait for Tier 3 (lab level 40) on a new farm.
2. The first contract is still offered below level 15 by its old Trusted rule (the provisional way through). This settles review finding 4.
3. Robot 2 and COLLECT SPOOL keep both the lab level and Robotics.

### Review follow-up (Opus, 2026-11-26)

- **Seeding order**: `_keep_open_gates()` now runs at the end of `put_farm`, after the calibration records and certificates are rebuilt from their logs, so a boot load or a second load reads the loaded save and nothing else.
- **Seeding keeps every gate the old rule had open at load**: also the next lab size (it needed credits and ore only), `oirm_account` for a save that owns a bought Tier 1 or higher standard, and the contract sale for a contract that is active, complete or fulfilled.
- **The level-up refreshes**: Bram's list, the Kestrel screen and the Plan board redraw on `lab_xp_changed`, so a "needs lab level" button changes at once.
- **Decision line (hours model, unchanged)**: the hours model is self-referential (the budget anchors 20/40/60 at 5/20/50 h and the printed hours come from that same budget, with a +50 offset in the test's curve); it shows the shape of the table, not a measured play time. Left as is.

## 2026-11-26: Quest log on the phone (build order step 7 of `docs/design/quests_levels_story.md`)

Built from Ryan's decision of 2026-11-26: a QUESTS view opened by a key, the same way the SKILLS view opens, in the phone's current look.

- **The key is O, not Q**: Ryan asked for Q, but on the farm Q is already the check with a block (`main_farm.gd`). O was free everywhere (so were I, M, P, U, X and Z). [ASSUMPTION: a free key is better than moving the block check.] It is one constant, `QuestsUI.KEY`.
- **The look**: `QuestsUI` copies `SkillsUI`: the same panel, label and button helpers, and the same three colours, read from `SkillsUI`. No colour, font or frame was added. Like the SKILLS view it is added on the farm, in the dome and in the tunnels, closes with its key or Esc, and lets no key through while open. It does not open over the SKILLS view.
- **What it lists**: the open quests of the player at the keyboard: the farm's (`quest_state`) and their own (`player_quest_state`), with today's daily ask. Each has a line "GIVER: Title  (kind)" and under it the first step not done, in the words `data/quests.json` already had. No word was added to the data. A daily ask says "(today)". Then DONE and the done quests, grey.
- **One list, ordered by kind**: story, lab, personal, daily, then the file's order. Section 5.5 asks for four headed lists; with thirteen quests one list reads well enough. [ASSUMPTION]
- **Counts**: a step that counts to more than one says "2 of 3". The count is the one the host last wrote in the quest's entry (`shown`), the same number the phone line said. The OIRM contract's step shows the farm's `contract_run`. Other steps show no count.
- **Guests**: the list is the pure function `QuestLog.build`, which reads the quests' data, the two quest dictionaries and the contract's run, and no check. A guest has all of those from the host (`quests_changed`, `credibility_changed`), so a guest sees their own list and never runs the quest engine. A test joins a guest, empties what a check would read on the guest's copy, and compares the lists.
- **Closed quests are left out**: a farm quest the engine closed with nothing paid (`closed_when`) was never told to the player, so it is in neither list. [ASSUMPTION] A player's quest that was done on another farm is listed as done.
- **A daily ask of another day** is not listed, done or not.
- **Words** [PLACEHOLDER]: "QUESTS", "DONE", "No open quests. A new one comes with the morning.", "(today)", "2 of 3".
- **Not built**: the pin, the reward in the DONE list, a scroll bar for a long list, and any accepting or handing in from the view. No gates, no reward changes.
- **No save or protocol change**: the save version is still 1 and the protocol still 16.

### Questions for Ryan

1. Q was taken by the block check, so the view is on O. Keep O, or move the block check to another key and give Q to quests?
2. One list ordered by kind, or the four headed lists of section 5.5 (STORY, LAB, PERSONAL, TODAY)?
3. Should the DONE list say what each quest gave (section 5.5)?
4. Do you want the pin (one quest's next step kept on the phone, section 5.5) as its own small job?
5. A quest the game closed without pay (its offer went stale) is hidden. Or should it show as closed?
6. The DONE list will grow. Scroll it, or show only the last few?

## 2026-11-26: One-use rewards and keepsakes (build order step 10 of `docs/design/quests_levels_story.md`)

Ryan's answers: a one-use reward is spent on its own on the next action it is for, with a phone line saying so; the two are Bram's 10 % discount on the next standard (P1) and a free refit of one lab area (L4); a keepsake shelf in the dome shows the keepsakes held, and the QUESTS page lists them.

- **How it is given.** `"one_use": "<id>"` in a quest's `rewards`, an id in `one_use_rewards` of `data/quests.json`. `QuestEngine._finish` gives it with `GameState.give_one_use` (host only) and posts the reward's `held_line`. The data check refuses an unknown id, a daily ask's, a player's reward on a farm quest and a farm's on a player quest.
- **Where it is held.** `one_use_held` (holder -> reward -> count), a saved farm field: in `SAVED_LATER`, checked in `farm_dict_problem` (counts 1 to 9, rewards the data has, the right kind of holder), shown to guests by `FarmSync.SHOWN_BY` (`one_use_changed`). A player's reward is held under their id, the farm's under `_farm`. [ASSUMPTION] The most of one reward a holder keeps is 9.
- **Bram's discount.** [PLACEHOLDER] 10 %. It takes the percent off after the contract's discount, for Bram's stock only; the catalog (`standard_price_text` / `standard_price_credits`) shows the discounted price and "(10 % off, one use)" while one is held. `buy_standard` spends it only after the purchase has gone through, so a refusal (a gate, too little money) keeps it, and the lab-level and old gates are checked first as before. The discount is the buying player's own.
- **The free refit.** [ASSUMPTION] The smallest fitting thing: clearing a lab area (`clear_lab_area`, the "refit") costs nothing while the farm holds one. The day it takes stays and fitting the space out again is as it was. The next clear is paid for.
- **Keepsake shelf.** `scripts/dome/keepsake_shelf.gd` on the dome's back wall: a plank and one object for each keepsake the local player holds (`QuestEngine.keepsakes_of`), rebuilt when quests change or a farm loads; click to read the name and text through the dome's toast, as the mug ring does. [PLACEHOLDER] The objects are a small box (a cylinder for the watch) in the greybox look: there is no voxel model for them yet. `pocket_watch` is a keepsake in the data with a [PLACEHOLDER] text. The QUESTS page gets a short KEEPSAKES list in the present phone style (no new colors, fonts or frames).
- **Co-op.** The host spends rewards; guests see the result with the farm snapshot. A held reward stays on the farm that gave it: it is not in a guest's own file (the file keeps only what travels: quest points and certificates). A keepsake follows section 10 Q7 and what `keepsakes_of` already does.
- **No change** to `SaveGame.VERSION` (1) or `CoopSession.PROTOCOL` (16): a save from before has no `one_use_held` and holds none.

### Questions for Ryan

- Is 10 % right for the discount, and is "the next lab space cleared costs nothing" the right reading of a free refit?
- Should a held reward travel in a guest's own file, so the discount a guest earned goes with them to another farm?

## 2026-11-26: Quests L4, P1 and P2 (build order step 12, part 2, of quests_levels_story.md)

### Ryan chose

- The second half of step 12: L4 "Greenhouse Four" (Bram, lab level 20), P1 "Bram's Ore Run" (Bram, lab level 5) and P2 "On the Dot" (a skill challenge, Uncertainty 5), as section 6 of the design has them, with the smallest stand-in wherever the game lacks the exact check. No new systems.

### Agent's notes (flagged for Ryan, not his words)

- **No favor system exists, so P1 is just Bram's quest.** The design says P1 "introduces favors"; nothing in the game gives or owes a favor. P1 is Bram's own quest for each player: mine five fissures yourself. The first real favor is left for when favors are built.
- **L4 has three steps, in any order** (review fix, same day). Money is no step: the grow takes the 600 CR and 4 ore when it starts, and a player who started it before Bram asked (the medium lab opens at lab level 20 but quests are offered at the next morning) would otherwise be asked for the money again. The steps: `grow` (the `lab_size` check with `with_grow`: a grow under way, or a medium lab already, counts), `move_in` (`lab_size >= 1`, ready two days after the grow starts) and `fit` (the `lab_area` counter). Any order, so the fit counts from the offer and a fit done while the grow runs is not lost to a baseline reset at move-in. A small lab has no free space during a grow, so in practice the fit follows the move-in.
- **"Fit one new area" is the `lab_area` counter.** It counts only a space the area never had before (`lab_areas_paid`), from the offer, so a space cleared and fitted again does not count. Only a player's fit counts; a farm quest sums every known player. [ASSUMPTION] An old save already medium or large with every space fitted has no never-had space: the step text says so, and the way is to clear one space (paid; the free refit is L4's reward, so it is not held yet) and fit it into another area, which is new for that area. Tested.
- **Lab-gate check (review item 4):** the `lab_gates` row for level 20 ("Medium lab") in `data/skills.json` has no `quest` key; only `first_contract` does. So L4 is not circular, and the lab's provisional XP is not involved. No offering `update_quests` was added to `give_lab_xp` (quest rewards call it, so it would re-enter); the three steps make it unnecessary.
- **P1 is gated on lab level 5** [PLACEHOLDER], so a new player is not asked to mine five fissures before the lab has any level; an old save whose `mine_fissure` count is already past 5 does not complete it at once (the count runs from the offer). A guest bringing a done P1 (or 4 of 5) keeps it and gets no second discount (the discount is paid when the quest is paid, not when it is taken in). Tested through the real `FarmCommands` path for the guest's mining: the guest, not the host, gets the Field Ops XP and the discount.
- **L4 pays 500 lab XP** (the design's figure) and the farm's `free_lab_refit` one-use reward, held by the farm. No credits, no quest points (a lab quest).
- **P1 counts the player's own `mine_fissure` counter, from the offer.** A fissure mined before Bram asks, or by a friend, does not count. The ore goes to the shared wallet as always. P1 pays Field Ops XP 100 [PLACEHOLDER], 1 quest point and the player's own `bram_discount_10`.
- **P2's giver is Vance** [ASSUMPTION]. The design does not name one; Vance is the inspector who follows OIRM rules exactly, and the skill is Uncertainty. P2 is the player's own, gated on Uncertainty level 5.
- **P2's step is the `calibrate_on_time` counter, a little stricter than the design's "cal_log rows by you, on_time true".** The counter is the one that pays Uncertainty XP: the calibration must also be traceable, not too soon (half the interval at least), and not by a robot. A late one just does not add; nothing resets. Five count from the offer.
- **P2 pays an XP certificate of 100 XP** [PLACEHOLDER] and the keepsake `pocket_watch` (the data entry already existed). No quest points, as the design has it.
- **Words are placeholders** [PLACEHOLDER]: Bram's offer and done lines for L4 and P1, Vance's offer and done lines for P2.
- **No save or protocol change.** `SaveGame.VERSION` stays 1 and `CoopSession.PROTOCOL` stays 16; no new farm field.
- **Tests added** (`tests/test_quests_l4_p1_p2.gd`): the three quests' data and the wrong holder of a one-use reward refused; each quest offered when its gate holds and not before; L4's steps through a real grow, move-in and fit, paid once with the refit held by the farm; a grow bought before the offer; an already medium lab with every space fitted; old counters past 5 not completing P1 or P2 at once; a guest bringing a done or 4-of-5 P1 getting no second discount; P1's own fissures only, paid once with the discount held by the player alone, and each player's own P1 through a co-op guest; P2's on-time calibrations (a late one and a friend's do not add), the certificate and the watch paid once; and a guest running none of them.

### Questions for Ryan

- Is Vance right as P2's giver?
- Is the grow step (a grow under way counts) fine, is P1's lab level 5 gate right, and is the stricter on-time count (traceable, not too soon) fine?
- Are the numbers right: Field Ops 100 XP for P1, a 100 XP certificate for P2, 500 lab XP for L4?
- Should a real favor system come later, and what should P1's first favor be?

## 2026-11-26: Zones, level-banded areas away from the farm (design `docs/design/zones.md`)

### Ryan chose

Ryan's idea: stage areas almost level specific. Underground for lab levels about 5 to 20; about 21 to 50 on another body (Phobos or Deimos), searching for rare tarantulas and overcoming obstacles, while still coming home to tend the lab. In co-op one can stay and one can go, like mining in Stardew. More than one area may cover the same or overlapping levels; "not one way to do it". His twelve answers:

1. **Getting there:** both. A real entrance the first visit (walk or drive to it), then fast travel from a terminal.
2. **Night away:** you are rescued with a small cost, like passing out in Stardew. Certain quest lines can have camp-out spots where staying the night makes sense.
3. **Co-op split:** anyone, anywhere. Any player, host or guest, may be in any zone. No "host stays home" rule.
4. **Danger:** no death. Hazards cost time, items and instrument wear.
5. **Layout:** fixed hubs (hand-made entry areas with NPCs and landmarks) with changing depths (generated or shuffled deeper sections).
6. **Going early:** a soft gate. You can enter with a warning; some deep parts or the shuttle license need a lab level.
7. **Finds:** all of rare tarantulas, ore and minerals, lost gear and gauge blocks (toward the 81-piece set) and robot parts, and samples and data for OIRM.
8. **Underground areas:** all four: lava tubes, a flooded aquifer, an abandoned colony mine and polar ice caves. The bands overlap.
9. **Moon tarantula hook** (tarantulas cannot live wild on a moon): all three, in different areas: escaped stock from an abandoned research station adapted in warm service tunnels; smuggler caches; terraform test pods.
10. **Shuttle:** both. Day trips with a fee normally (Phobos orbits Mars about three times a day, so launch windows can matter), and longer multi-day expeditions for certain quest lines.
11. **The lab while away:** it drifts as it does now (instruments drift, plants need water). Robots, sprinklers or a friend at home cover it, plus a quest reward or the ability to pay an NPC to tend the lab for a day.
12. **Lab levels 50 to 99:** far Mars sites (Valles Marineris, Olympus Mons caves, the polar caps), the asteroid belt and the outer moons (Europa and Ganymede style ice), all three, sketched lightly.

### Agent's notes (flagged for Ryan, not his words)

- The design PR changes no code and no data. Every band, fee, time and name in it is a [PLACEHOLDER] or [ASSUMPTION]; the eleven open questions are at the end of the design.

### Ryan's answers to the eleven open questions (2026-11-26)

1 depths change every game day; 2 the lab sitter is a new hire (new character); 3 rescue costs 50 CR plus some carried ore, finds kept, rover brought home; 4 the sitter cannot calibrate; 5 lift stations per farm; 6 Flooded Aquifer is the second area; 7 a field rover per zone; 8 new moon-adapted tarantula forms; 9 shuttle day trip about 40 CR a person; 10 the Larder on Phobos is the only story exception (other zone story quests get a non-zone way); 11 zone caches hold only missing gauge-block pieces, and on other planets or moons there are exotic-material blocks with lower thermal expansion that need calibration less often. Full text in `docs/design/zones.md` §14.1.

## 2026-11-26: Zones step 3, the soft-gate warning (`docs/design/zones.md` section 13)

- **What it does.** Driving the rover onto the tunnel pad and pressing E under the Lava Tubes band start (lab level 5) shows "Recommended lab level 5. You are level N. ... Go anyway?" in the phone log; E again goes in, driving off the pad stays out. At or above level 5 nothing changes. Not a wall: `move_rover` has no level check, and hubs are never hard-gated by level.
- **Pure function.** `ZoneData.warning_text(zone_id, lab_level)` returns the line or "". The extra line is the hard-gate one ("Deeper levels need a lab level of N.") when the zone row names a `deep_gate` (a `lab_gates` row id), else the soft one. The tunnels have no depths yet, so `lava_tubes` has no `deep_gate` and gets the soft line [ASSUMPTION]. Words are in `data/zones.json` `warning` [PLACEHOLDER].
- **Confirm style [ASSUMPTION].** The game has no yes/no dialog; its two-press confirm (Bram's buys) is reused: second E is Yes, leaving the pad is No. Guests run the same check on the synced lab level before sending `move_rover`, so `CoopSession.PROTOCOL` stays 16 and the host is unchanged.
- **Rows.** 13 new `lab_gates` rows from section 7.2 (levels 5, 8, 10, 12, 14, 18, 20, 24, 26, 30, 35, 40, 45), all `built:false` so they gate nothing; the level-5 Lava Tubes row is the warning level only. All levels [PLACEHOLDER]. Hours test still passes; the printed list includes them.
- **Not done:** the lift line (no lift yet), saves (VERSION stays 1).

## 2026-11-26: Zones step 4, the zone address and presence model (`docs/design/zones.md` section 13)

- **Rover zone.** `GameState.rover_zone` (String; "" = home on the farm, else a `data/zones.json` id, today only `lava_tubes`) replaces the saved bool. `rover_in_tunnels` is kept as a computed property (get: zone is not ""; set true = "lava_tubes", false = "") and is not saved, so every existing caller and test keeps working. Chosen over renaming all callers because it is the smaller, safer change.
- **Save compatibility.** `SaveGame.VERSION` stays 1. New saves write `rover_zone` and no longer write `rover_in_tunnels`. An old save that has only the bool loads (old true = "lava_tubes"); one with neither has the rover on the farm. `farm_dict_problem` refuses a `rover_zone` that is not "" or a known zone id (and a non-bool old field).
- **Protocol 16 to 17.** The farm dict now carries `rover_zone` (not `rover_in_tunnels`), the host's clock carries `places`, and `report_place` is a new command. A 16 build would misread all three, so the version number stops it at the hello.
- **Presence.** A place is "farm", "dome" or a zone id, plus an int depth (0 = hub or entrance). A guest reports its place with the `report_place` command (the FarmCommands pattern: the connection fills in the player, so a guest can only report itself); `CoopScenes` sends it when `SceneSwitcher.scene_swapped` fires (the host sets its own at once through the same path). The host checks it with the pure `ZonePresence.problem` (sender is a player on the farm, it is about that sender, a known place, depth 0 to `MAX_DEPTH` 12 [PLACEHOLDER], no depth on the farm or dome), keeps `player_places`, and forgets a player on `player_left`. It is allowed on foot and from bed and does not wake the player. A guest whose command is still waiting retries up to 5 times 0.3 s apart [PLACEHOLDER].
- **Not saved [ASSUMPTION].** Presence is never saved; a loaded farm has everyone on the farm (the tunnels scene already opens on the farm). A player the host has not heard from counts as on the farm.
- **Synced the smallest way.** The table rides in the clock the host already sends every 300 ms and with the farm (like `in_bed`), not in the farm dict, so it needs no saved variable. A guest validates the shape and keeps the host's copy; an older clock without `places` leaves it empty.
- **The phone shows it.** The F7 co-op page, the one page that lists the players, adds the place to each player's line in its own capitals and style, for example "PLAYER 2  LAVA TUBES" (zone name from `data/zones.json`; "FARM", "DOME"; ", depth N" below the hub). No restyle, no new colours, fonts or frames.
- **Not done (next PRs).** The recall still rescues host and solo only; presence now lets the host see a guest left in the tunnels at 02:00, so rescuing one is possible. Field rovers per zone, depths and fast travel are also next.

### 2026-11-26: Zones step 4, review fixes

- **Stale places.** Hosting starting, a session closing and a guest leaving now clear every place but this screen's own player's (`GameState.clear_other_places`), so a rejoining guest does not show an old place.
- **Reports have their own lane.** `report_place` has its own wait flag in `FarmCommands`, so it never blocks a gameplay command and one never blocks it. The guest keeps one sender and sends only the newest place (`ZonePresence.next_to_send`), until the host has answered it, so an older trip cannot land after a newer one. A report the host did not answer is retried (5 times, 0.3 s [PLACEHOLDER]); nothing is left unsent once answered. The host runs `report_place` without the quest look.
- **Playable zones only.** The rover zone and presence accept a zone only if it has an existing hub scene (`ZoneData.is_playable`; today only `lava_tubes`), derived from data/zones.json.
- **One validator.** `ZonePresence.place_problem` is the one rule for the host's command and a guest's check of the clock: farm and dome have depth 0, a zone must be playable, and `MAX_DEPTH` is now 0 [PLACEHOLDER], raised by the PR that adds depths.

## 2026-11-26: Zones step 5, the Lava Tubes hub (`docs/design/zones.md` section 13)

- **Where.** In the existing basalt tunnels scene (zone `lava_tubes`); no new scene, no generated depths. `LavaHub` holds the rule, `LavaHubProps` the primitive-mesh props: Orin's beacon rack by the mouth (E takes a beacon), a notice board (E reads the zone's quests), three beacon spots on floor cells of `TunnelRock` (E with a beacon places it; a post, a glowing ball and a small light appear).
- **Placed beacons are farm state.** `GameState.beacons_placed` (spot ids) is saved as a SAVED_LATER field, so an old save loads with none, and is shown to guests through `FarmSync.SHOWN_BY` (`beacons_changed`). `farm_dict_problem` refuses an unknown or doubled spot.
- **One host-run command.** `place_beacon(spot_id)` in `FarmCommands`. The host checks: the spot is real and not taken; the player is in `lava_tubes` by `GameState.place_of`; Beacon Run is taken on the farm and not done (the beacons are Orin's job, so a beacon can never go down before the offer); and the farm's rover is in the tunnels (`rover_zone`) with the host's copy of the tunnel rover within `LavaHub.REACH_M` of the spot. The host does NOT check that the player took a beacon from the rack [PLACEHOLDER]: the rack is a prompt on the player's own screen, and holding is not saved and is lost on leaving the scene. Why: a tracker would be a second saved field for a thing a player can only waste by cheating at their own quest.
- **Beacon Run.** Story, giver Orin, farm scope, gate lab level 5. One step with the new `beacons_placed` check (`at_least` 3). It reads the number of placed beacons (value-based). Because `place_beacon` needs the quest taken, beacons cannot precede the offer. `data_problem` refuses a step wanting more beacons than there are spots, and a `zone` data/zones.json lacks. A saved farm whose Beacon Run step is done with fewer beacons than it needs is refused (`LavaHub.steps_problem`). Rewards 1 quest point and a 50 XP certificate. Offer and done lines are Orin's phone lines (he is not there in person); at the rack with the job not taken he says to take it from the board first.
- **Board is reading only.** Quests accept themselves when offered, so the board shows not offered / accepted with the next step / done and has no accept path.
- **Protocol 17 to 18.** The farm dict gains `beacons_placed` and `place_beacon` is a new command, so a 17 build would misread both; the version number stops it at the hello.
- **Not done.** The rover's uplink and line-of-sight rules are untouched; a beacon only lights its tube. No depths, no fast travel.
- **[PLACEHOLDER].** Lab level 5, three beacons, 1 quest point, 50 XP certificate, spot cells (8,11) (17,9) (5,4), rack cell (13,18), board cell (8,18), reach 4 m, light 7 m at 1.2, and all of Orin's lines.
- **Round 2.** The host allows 1.5 m of slack over the 4 m reach (the reliable place command can beat the guest's latest rover position; [PLACEHOLDER]). A held beacon with an empty spot in reach wins E over the Sentinel's catch (one selector for the prompt and the key). A save with Beacon Run done needs all three beacons down, or the spots could never be filled. The rack's no-job line no longer sends a lagging guest to a board that only shows status.

## 2026-11-26: Zones step 6, the first depth (`docs/design/zones.md` section 13)

- **The layout.** `ZoneDepth.layout(world_seed, zone, depth, day)` is pure and uses only a 32-bit integer mix (`mix`, `fold`, `stream`, `draw`), never Godot's RNG, so every machine draws the same tunnels. Only `lava_tubes` depth 1 has one; anything else is {}. It is the same for every player on a day (open question 1, option a), so only the taken finds are saved.
- **How it is built.** A 24 by 22 grid (the tunnels' size, so the rover's bounds and the scene are unchanged). Three room slots each take one of four hand-made 7x5 pieces, chosen and maybe mirrored by the hash; a landing by the way in, a stem and a trunk, and two side passages whose height the hash moves join them, so all the floor is joined to the start (tested over 60 days).
- **Finds.** Two in each room and one on the landing, on floor, never on the start or each other. Kinds are ore, minerals and samples only (no tarantulas or gauge blocks). Ids are `d1_f0`, `d1_f1`, ... in order.
- **Down and up.** The way down is a "WAY DOWN" hatch in the hub (cell 8,16); the way up is the scene's existing exit pad ("WAY UP" below, cell 11,20). Chosen because it adds no scene, no art and no new input. Both are one host-run command, `change_depth(target_depth)`: the host checks the caller is the one driving the rover (or the host/solo when nobody drives), the rover is in `lava_tubes`, within 4 m plus 1.5 m of the hatch (going down) or the way up on today's layout (going up), and the target is one step away within 0..`ZoneDepth.DEPTH`. Only on accept does the host set `rover_depth` and park the rover (the start cell below, beside the hatch above); screens change nothing before that, and E is ignored while a scene swap is under way.
- **One rover, one depth.** The farm has one tunnel rover, so depth belongs to it: `GameState.rover_depth` (0 is the hub). A host and a guest at different depths is simply impossible, and so is a rover pose from one depth restored into another. Every screen in the tunnels draws `rover_depth` (`ZoneDepth.local_depth` follows it; `SceneSwitcher.swap_to` and `TunnelRock._enter_tree` set it), and a screen reloads the tunnels when `rover_place_changed` says the depth changed. Players on foot are in the tunnels scene with the rover, so they are at its depth. Presence still reports `["lava_tubes", local_depth]` and `MAX_DEPTH` is 1.
- **Saved and sent.** `rover_depth` is a SAVED_LATER field (old saves load as 0), checked by `farm_dict_problem` (0..`ZoneDepth.DEPTH`, and above 0 only with `rover_zone` `lava_tubes`; the `rover_zone` setter resets it to 0 when the rover leaves the tubes) and shown to guests with `rover_zone` on `rover_place_changed`. So a save, a late join or a dome round trip brings the rover back at the depth it was. `settle_rover_depth` (host, on load and at each morning) puts a rover below at the start if its pose is not floor on today's layout.
- **Host-run `take_find(find_id, layout_day)`.** The host checks: `layout_day` is today (a screen still on yesterday's floor after 06:00 sends yesterday's day and is refused, so an id is never read as another find; a screen below rebuilds at the day change so its markers match today), `rover_depth` is 1, the player is in `lava_tubes` at depth 1 (`place_of`/`depth_of`), the find is in today's layout and not taken, and the rover is within 4 m plus 1.5 m of the find's cell on today's grid. Rewards: ore 2 crystal ore, mineral 12 credits, sample 1 ore and 4 credits. A refused take changes nothing. The host never judges a pose by its own screen's scene: it uses explicit grids (`ZoneDepth.grid_for`, `TunnelRock.holds_in`/`at_in`), including `CoopRovers` for a guest driving the rover.
- **Saved finds.** `GameState.finds_taken = { "lava_tubes": { "day": int, "ids": [...] } }`, a SAVED_LATER field, checked by `farm_dict_problem` for shape, for a zone that exists in `ZoneData`, and for ids `d<depth>_f<n>` with `n` below the real number of finds at that depth; pruned to today only (a record dated in the future is dropped too) on save and on load; shown to guests through `FarmSync.SHOWN_BY` (`finds_changed`). A new day brings every find back.
- **Protocol 18 to 19.** The farm dict gains `finds_taken` and `take_find` is a new command, so an 18 build would misread both. The tests that pin the version moved with it.
- **Beacons stay in the hub.** `place_beacon` refuses unless the rover is at depth 0 and the player is in the hub, since the hub's rack and spots do not exist down there. `move_rover(false)` (the dome) is refused while the rover is below.
- **Round two of the review.** (1) `GameState.rover_epoch` counts every host move of the rover (`change_depth`, a re-park); it is saved and sent with `rover_depth`. A guest stamps each rover pose with it (an optional 7th number of the pose) and the host drops a pose from an older epoch, so a pose in flight from the hatch cannot put the rover back after the change. The pose layout changed, so the protocol is 20 (see round three). (2) A screen no longer relies on the `rover_place_changed` edge: every frame, and at the end of a swap, `basalt_tunnels` compares its built depth and day with `rover_depth` and today (`ZoneDepth.needs_rebuild`) and rebuilds if they differ, so a change that arrived during a swap is not lost. (3) When nobody holds the driver lease (it ends 0.5 s after the rover stops), `change_depth` also accepts a player whose presence is the Lava Tubes at the rover's depth, still reach-checked. (4) The morning and load re-park (`settle_rover_depth`) moves a rover only if its footprint (middle and four corners, `TunnelRock.holds_body_in`) is not on today's floor; one on floor stays. A driven rover is never re-parked: the check is kept (`settle_due`) and made when the driver stops. A re-park bumps the epoch. (5) The `rover_zone` setter resets depth only on a real change away from the tubes, so continuing from a save made in the dome keeps a depth-1 rover. (6) A find id is valid only in its canonical spelling (`ZoneDepth.find_id`), so `d01_f00` is refused.
- **Round three of the review.** (1) `CoopSession.PROTOCOL` 19 to 20: the pose packet gained its epoch, so a round-two guest and host must not mix. (2) The host stamps its own rover poses with the epoch too, and a guest drops one older than its `rover_epoch`, so a late hub pose after the descent cannot refill the cache and beat the new parking spot. (3) Continue no longer sends a rover below back to the farm: `continue_farm` only moves a rover home when its depth is 0, so depth is never reset as a side effect of restore or Continue. (4) The morning footprint check now tests every cell the rotated rover rectangle overlaps (separating-axis test against each cell), not the middle and four corners, which can step over rock. Known limit: solo driving does not count as being driven for the morning re-park (a debug morning skip can re-park a moving solo rover); the lease only exists with friends in.
- **Round four of the review.** (1) Under protocol 20 a guest applies a host tunnel-rover pose only if it has an epoch equal to the guest's own `rover_epoch`: no epoch, an older one, or a newer one (the snapshot has not arrived, so the depth may not be loaded) is dropped, and the next pose replaces it. (2) `_lift_to_ground` never lifts the tunnel rover to the farm's ground. (3) `watch_sentinel` does nothing while `rover_depth` is not 0. (4) `TunnelRock.holds_body_in` returns false for a pose off the map by more than two rover lengths or not finite, before any cell arithmetic that could wrap.
- **Known limits (round two).** Presence is self-reported: a guest in the dome can report depth 1 and be credited a find while another player has the rover below (only the log line is affected, since rewards go to the shared stock). Guest rescue at 02:00 is not done here and is the next PR (fixed 2026-11-28, see below).
- **Known gaps (untested in play).** The scene swap, fade and rover re-park, the day-change rebuild below, a guest driving the rover below, and the new props have not been seen in a running game. A guest below is not rescued by the 02:00 recall yet (fixed 2026-11-28, see below).
- **[PLACEHOLDER].** Grid size, the four pieces, the room slots, the landing, passage heights, finds per room (2) and on the landing (1), the kind weights, the three rewards, reach 4 m with 1.5 m slack, the hatch cell (8,16), the start cell (11,18), every name and word, and the look of the hatch and markers.

## Zones step 7: the fast-travel terminal (2026-11-26)

- **Terminal.** The dome console opens `FastTravelUI`, one row per playable zone, with the soft-gate warning shown first and a second press to go. The host runs `fast_travel(zone_id)`; a guest asks through `FarmCommands`.
- **Field rover.** Fast travel starts a field rover (`TUNNEL_ROVER`, `rover_zone` set, `rover_lent` false) and the farm rover stays home. A new saved field `rover_lent` (SAVED_LATER) separates this from the real entrance, which still lends the farm rover. Old saves read `rover_lent` as `rover_zone != ""`. Open question for Ryan: the lent farm rover still leaves the home player without it.
- **Way home.** `leave_zone` goes to the dome; the last one out releases the field rover and bumps `rover_epoch`. Exit pad E calls `move_rover(false)` when the farm rover is lent, else `leave_zone`.
- **Arrival.** None live: start at the hub. Live: join. Live below with nobody below: re-park at the hub (epoch bump). [PLACEHOLDER]
- **Recall.** Host and solo fast-travellers are rescued to bed at 02:00. Guests are not yet (next change; a test pins it) (fixed 2026-11-28, see below).
- **Quit in a zone.** Continue loads in the zone as before.
- **Protocol 20 to 21.** `rover_lent` is sent and two commands are new.
- **Review round one (PR 198).** (1) `zones_unlocked` (SAVED_LATER, sent with the rover's place, checked for unknown or duplicate zones): added by the first real `move_rover(true)`, grandfathered for an old save whose rover is lent; the console lists only these and the host refuses others. (2) Joining a live field rover moves nothing, so it emits nothing; starting or releasing one emits `rover_place_changed` with `rover_place_scope` = the field rover, and `CoopRovers` then clears only that rover's records. (3) A re-park happens only when nobody else is in the zone at any depth (someone in the hub may be descending). I did not change the depth rebuild's pose: with that rule a re-park never happens under a loaded scene. (4) A rescue puts only that player to the farm and brings the rover home only when nobody else is in the zone; the mouth frees an empty field rover and refuses while players are on it. (5) `leave_zone` checks on the host: player and rover at depth 0, rover on the exit pad. (6) The airlock stays shut while a console request is pending (`FastTravel.pending`). (7) `exit_path` sends the airlock to the farm in the closed hours. (8) A field rover's metres do not count toward `wheel_meters` unless it is the farm rover lent. (9) A fast-travel rescue takes credits only and no ore (`_ore_at_entry` stays -1) [PLACEHOLDER].
- **Review round two (PR 198).** Old saves with any sign of a Tubes visit (kept tunnel-rover pose, a find, a beacon, rover out) are grandfathered into `zones_unlocked`. A guest derives the rover scope from what changed (farm rover lent: all; zone fields: the field rover; only the unlock list: none), and a rover controller ignores another rover's scoped change. `leave_zone` fires `saving` first, so a rover driven locally reports its live pose. `SceneSwitcher.swap_to` refuses to leave the dome while a console request is pending. Any console arrival into a live zone clears the ore baseline (credits only [PLACEHOLDER]). The mouth runs every refusal before freeing an empty field rover, then says so (scoped). A guest's depth rebuild puts the rover at the host's told pose when it lies in that depth's rock, else at the hatch. The open console refreshes on the sync signal.
- **Review round three (PR 198).** Every `rover_place_changed` emitter is scoped to the rover that moved (depth change, morning re-park, start, release); only a change of `rover_lent` is all-rover. `leave_zone` no longer fires `saving`: it reads the pose without side effects, from CoopRovers' accepted or heard pose when someone else may be driving, else from the local controller (`live_transform`, in group `live_rovers`), else the parked one. `SceneSwitcher.note_arrival` records the player in the zone at swap commit (the host sets it, a guest reports at swap start). The host's depth rebuild keeps its parked pose when it is inside that depth's rock (`ZoneDepth.rebuild_pose`). The ore baseline is cleared only when the console starts a new field rover, not on a join. The open console rebuilds its rows only when the destination list changed, and keeps focus.
- **Review round four (PR 198).** The recall never releases a field rover (a late guest arrival report would strand them); the mouth, the settle and the next console arrival clean up an empty one. A lent farm rover comes home only with nobody recorded in the zone; a guest still fading in to a lent rover is a known limit. The host keeps a set of console arrivals for the trip; their rescue takes credits only, and only a mouth entrant is billed by the ore baseline. The recall skips a host already recorded at the dome or farm (the scene is still the tunnels during the fade). Migration also reads a saved rescue or recovery-fee phone line as a visit.
- **Review round five (PR 198).** The console-arrival set is cleared whenever a trip ends (the mouth out, releasing the field rover, bringing the rover home, loading a farm) and on any mouth entry, so a stale note cannot waive a later mouth trip ore baseline. A rescue that leaves nobody else recorded in the zone releases a field rover too (its scoped emit), so the farm no longer keeps rover_in_tunnels after a solo 02:00 rescue; it stays only while someone else is recorded below. Continue already takes its scene from the scene saved with the farm, so no scene change was needed.
- **[KNOWN LIMIT] Unacknowledged guest airlock arrivals (PR 198) (fixed 2026-11-28, see below).** A guest return reports its place fire-and-forget; fixing it needs host-acknowledged arrivals (a follow-up PR). (1) Lent farm rover: a guest takes the airlock back just before 02:00, the report is late and the recall bring_rover_home strands them. (2) Field rover: guest A airlocks back while guest B presses E on the pad, leave_zone(B) sees the zone empty and releases the field rover while A fades in. (3) Depth 1: a guest returns by the airlock while another player uses the dome console, the RE_PARK bumps the epoch and clears the told pose, so the guest rebuild spawns at the hatch.

## 2026-11-26: Zones step 8, the hazard system and the vent heat (`docs/design/zones.md` section 13)

- **One hazard: heat near a vent, Lava Tubes depth 1.** `ZoneHazards` is pure. Vents come from the depth's integer hash (`ZoneDepth.stream`, new tags 300 and up), never Godot's RNG, so every machine draws the same ones. Whether a vent is hot is a pure function of the game clock (section 12.2), so it is neither saved nor sent.
- **Placement.** One or two vents a day, on floor in the trunk's two-wide stretch (x 11 to 12, y 7 to 12). Never the start, the way up or a find; two vents are at least 2 rows apart; a vent is kept only if shutting it (and the others) still leaves every floor cell reachable from the start. A vent never blocks the rover, so there is always a way out: wait for the cool half, or drive on and pay.
- **The effect: drift only.** Entering a hot vent sets the host-only `zone_heat_trip`; until the trip ends, `add_rover_usage` feeds the steering encoder and the tire gauge twice the metres. This multiplies the existing wear and nothing else (section 5): no reading is changed after the fact and there is no new instrument. The wheel nuts' count is not wear, so it is not multiplied.
- **Trip end.** The flag clears whenever `rover_zone` changes, which covers the mouth out, `bring_rover_home`, the last one out, a released field rover, the rescue and a new trip, and on a load. It is not saved (NOT_SAVED). A leave or rescue while someone else stays below leaves the flag on, because the rover is still on the same trip.
- **The command.** `enter_vent(vent_id, layout_day)` is a host-run FarmCommands action. The host decides: stale day refused, `place_of`/`depth_of`/`rover_depth` at depth 1, the vent is today's and hot at the HOST's clock, the host's copy of the rover is within the entry reach. A guest's clock can differ by up to 10 game minutes, so a near-edge entry may be refused; that costs nothing. `CoopSession.PROTOCOL` 21 to 22.
- **[KNOWN LIMIT / FOLLOW-UP] The 20 game minute time cost is not built.** The doc allows it only if advancing the shared clock is cleanly host-only. It is not: it meets the 02:00 recall (`_tick_recall`), `waits_within`, and other players' clocks. Only "instruments drift ×2 for the trip" and a phone warning are built. A later PR can add the time cost once the clock rules are settled.
- **[PLACEHOLDER] numbers.** Vent count 1 to 2; hot 40 game min, cool 60 (period 100); a per-vent phase from the hash; warning glow in the last 10 min before heat; minimum row gap 2; entry reach 2.1 m (plus the host's 1.5 m of slack); drift multiplier ×2; glow levels (1.0 hot, 0.45 warning, 0.08 cool) and the prop's size and colours; the phone lines.
- **Not yet.** The time cost, a second hazard, hazards in other depths or zones, and a vent prop with real art.

## 2026-11-26: Zones step 9, depths 2 and 3, the lift and the checkpoint (`docs/design/zones.md` section 13)

- **Generalised depth.** `ZoneDepth.layout(seed, zone, depth, day)` serves depths 1 to 3 from a per-depth plan (`PLANS`): the same hand-made-room approach, different room slots and passages, the same integer hash (`mix`/`fold`/`stream`/`draw`), never Godot's RNG. Depth 1 is pinned to its old output. Finds stay off the start, the hatch and the lift, and stay reachable (a 365-day test per depth).
- **Ids and saves.** Find ids carry the depth (`d2_f0`), so `finds_taken` keeps its shape and needs no migration. `take_find` now requires the player to be at the rover's depth.
- **Moving.** The hatch (11,13) goes down one depth; the WAY UP pad goes up one. `change_depth` is the same host command, now by any step of one; depth 3 has no way down. The rover arrives at the start going down, beside the hatch coming up.
- **The lift (every third depth, so depth 3).** `repair_lift` (host-run, one time, shared wallet and stock) and `use_lift` (host-run, free once repaired, same driver checks as `change_depth`). The hub lift goes to the deepest repaired lift depth. `lifts_repaired` is SAVED_LATER, shown by `lifts_changed` in FarmSync SHOWN_BY.
- **Deepest depth.** `deepest_depth` (zone -> int) is SAVED_LATER and synced, grows only, and shows as "Deepest: Lava Tubes, depth N" under the contract on the phone. An old save counts the rover's own depth.
- **Vents** stay on depth 1 only (a [PLACEHOLDER] choice; `ZoneHazards.vents_for` returns none elsewhere).
- **Protocol** 22 to 23 (two new commands, two new synced fields).
- **[PLACEHOLDER] numbers.** Repair cost 100 CR and 2 crystal ore; lift every 3rd depth; 3 depths; 7 finds per depth; depth 2 and 3 room slots and passage rows (`PLANS`); hatch cell (11,13), hub lift cell (11,16), depth 3 lift cell (9,16); the lift prop's look (primitive plate, posts, a beam, red when broken, cyan when repaired).
- **Not yet.** Real art for the hatches and the lift, hazards on depths 2 and 3, a lift on other zones, a way to see the deepest depth of other zones (only `lava_tubes` has depths).

## 2026-11-26: Zones step 10, co-op hardening (`docs/design/zones.md` section 13)

- **A guest who drops brings the rover home.** When the last player recorded in a zone leaves (a quit or a lost link), the host sends the rover home as a rescue does: the farm's lent rover to the pad, a console field rover released. Before, a lent rover stayed at its depth with nobody able to reach it from the farm, and a field rover stayed live with its heat trip. It costs nothing [PLACEHOLDER]: the guest chose nothing. The 02:00 recall for a guest who is still in the zone is not built (fixed 2026-11-28, see below).
- **The host's word on the rover is the newest word for finds and beacons too.** `take_find` and `place_beacon` read the rover from `_rover_pose_now`, as `enter_vent` and the lift do, and no longer save the host's own rover over a pose a guest drove to.
- **Left as it is.** The host is not held to a place when it runs a rover command (a guest cannot do the same; the host's screen cannot reach it from the farm).
- **Review round 1 (Neon, 15 items).** Fixed: the rover also goes home when the last one on the trip drops from the dome (a trip list, `_trip_players`, holds a player from the moment the rover goes in or the console takes them until they leave the zone or come back to the farm), and when the host stops hosting; `move_rover` is held to the sender's place (in from the farm, out from the hub), notes the guest below at once and counts a new rover epoch, and reads the rover from `_rover_pose_now`; `catch_sentinel` and `set_rover_lights` are held to a guest at the rover's place and depth and no longer save over a told pose; the rover's own poses are only taken with the current epoch; a lent rover coming home counts an epoch; the day no longer ends before the rover is home (CoopBeds loads after CoopScenes); a drop sends the farm to the others after the next frame, and the leaver stops being the told driver; the walkers on foot are left alone when only a field rover changes; the title menu is never held by a console trip that waits; a guest PC's strip names the rover of the scene it is in. Not real: #8 (the permissive reach while the rover is away is meant for players on foot, and is pinned by a test).
- **The rover home on a drop or a stop costs nothing** [PLACEHOLDER], as for a drop in the zone.
- **No protocol change:** `CoopSession.PROTOCOL` stays 23.

## 2026-11-26: Xbox controller play (every control is a named action)

Every verb is now a named InputMap action with the same keyboard key as before; the pad layout below is a **[PLACEHOLDER]** for Ryan to play with. A later controls guide reads the InputMap.

| Pad input | Action | Key it matches |
| --- | --- | --- |
| Left stick | Steer (X) and walk or drive (Y), deadzone 0.2 | WASD / arrows |
| RT / LT | `rover_forward` / `rover_reverse` | W / S |
| A | `interact` | E |
| B | `ui_cancel` (closes a panel; never opens pause) | Esc |
| X | `rover_dig` | G |
| Y | `rover_fill` | H |
| LB / RB | `setpoint_down` / `setpoint_up` | [ / ] |
| D-pad up | `rover_lights` | L |
| D-pad down | `rover_zero_steering` | R |
| D-pad left | `cycle_seed` | C |
| D-pad right | `stone_kind` | N |
| Right stick click | `rover_till` | Space |
| Left stick click | `get_out_in` | F |
| Start | `open_pause` (B or Start closes it) | Esc |
| Back / View | `swap_scene` | Tab |
| LB + RB together | Opens the actions menu **[NEW] [PLACEHOLDER]** | none |

**The actions menu [NEW].** A focusable vertical list in the same style as the other panels. D-pad or stick moves, A picks, B closes. A pick sends the same InputEventAction the key makes, so the refusal messages and checks are the same. It holds the verbs with no pad button: place stone (B), check with block (Q), block stack (J), survey (V), sell to Lin (L), wheel service (Y), robots (T), quests (O), skills (K), co-op (F7) and Bram's buys 1 to 9. In the dome and the tunnels it offers only quests, skills and co-op. Keyboard players never see it.

- **Chord.** LB + RB opens it. The set-point nudge waits 0.12 s so the chord does not move the set point.
- **Menus.** Panels grab focus on open, so the Godot ui_* pad defaults work. `ui_accept` and `ui_cancel` carry A and B explicitly in project.godot.
- **Panels hold the stick.** With a pad connected and a panel open, the stick no longer drives the rover or walker.
- **Left as keys.** F9 (debug morning skip) stays a key.

## The field phone is a little smaller (Ryan: "a little too big")

The phone is scaled by one number, `FieldPhoneHUD.PHONE_SCALE = 0.8` [PLACEHOLDER], to 80 % of its old size (Ryan asked for 20 % smaller; it was 0.85 in PR 203): its width (the phone now starts at 0.744 of the screen, not 0.68), every font, fixed size, gap and the case margins. Only size changed; colours, order, styles and wording are as they were. The scene file still holds the original sizes and the phone scales them when it loads, so "a bit more or less" is a one-number change. The world view, the hover hint and the robots panel end where the phone begins (`FieldPhoneHUD.LEFT_ANCHOR`); a test pins that the farm and tunnel world views agree with it, and the phone sets its own left anchor from it when it loads (the phone scene file holds the same 0.744).

## 2026-11-26: Controls guide and device-aware prompts

Ryan: the keys are not intuitive. Every verb now has a plain-English line in one guide, and every on-screen "press E" names the key or button the player is using.

- **The helper [NEW].** `Controls` (scripts/ui/controls.gd) reads the key and the Xbox button of any action from the InputMap, so the names cannot go stale. `prompt(action)` gives the key, or the pad button when a pad is plugged in and was touched last. A verb that only the actions menu carries reads "LB + RB > NAME" on the pad. With no pad it is always the key.
- **Last device.** A small watcher node (`Controls.Observer`, always running, kept last among the root's children) passes every input event to `Controls.note_event` before anything can eat it, and while paused. A key press or mouse click means the keyboard; a pad button, or a stick pushed past 0.5, means the pad. Stick drift and mouse movement do not switch it. [PLACEHOLDER] the 0.5.
- **The guide [NEW].** `ControlsGuideUI`, mounted wherever the skills view is (farm, tunnels, dome). Groups: Driving, On foot, Farming, Building and stone, Menus, Shopping. Each line: the verb, its key, its pad button ("menu" if the actions menu carries it). The LB + RB chord is the line under the title. It joins the modal group (it never opens over a minigame or another panel), takes the focus, scrolls with the D-pad or stick, and takes keys, pad buttons and stick motion while it is open. [PLACEHOLDER] all the words.
- **How it opens [PLACEHOLDER].** F1 (the new `open_controls` action) and the CONTROLS entry of the LB + RB actions menu, which the dome and tunnel menus carry too. F1 or Esc/B closes it. **No free pad button:** every face button, shoulder, stick click, D-pad direction, View and Start is taken, and the Guide button belongs to the OS, so the actions menu is the pad way. Say if you would rather give up a button.
- **First launch.** One line in the dispatch log when the farm opens: "Press F1 for the controls." with a pad plugged in "Press F1 (or LB + RB > CONTROLS) for the controls.", and on the pad "Press LB + RB > CONTROLS for the controls." Once for each run of the game, kept in a static flag, so the save is unchanged.
- **Saved and sent text stays key-neutral.** The phone log and phone posts are saved and sent to friends, so the Sentinel hint ("Lights low, creep, stop short.") and the XP certificate post ("Open SKILLS to spend it.") no longer name a key. Lines that only show on the local screen (the dispatch log, buttons, hints) are built with the helper when they are shown.
- **Not changed.** The minigame scene files keep their own hint text. Panel close buttons name the key (Esc), not the pad button, and are built once.
- **Fix round after review.** The open guide blocks the rover and the walker (input_blocked, put back on close or removal) and scrolls smoothly from the stick or D-pad. F7, K and the robots panel no longer open over another panel. The phone keeps its old look: only the key text changes, a pad label is the button or "menu" (never the long chord), Bram's trade and wheel buttons follow the device, and unplugging the pad brings the keys back. Bram's number tags show on the keyboard only. Interact is listed under Driving, walking under On foot. Space is the first key shown for accept. Letter keys show what is printed on the player's keyboard (AZERTY, QWERTZ). The XP picker no longer leaves a stale farm_loaded connection behind.

## 2026-11-26: First-day tips as a farm notice board

Ryan: the start of the game needs a few tips and an idea of what you are doing (docs/design/biomes.md section 4, 7.1, Question 9). A FARM NOTICE BOARD at the edge of the farm lists three starter jobs. They use the quest system and add no biome work and no new panel. The phone looks as it did.

- **The giver [PLACEHOLDER]: Lin.** She owns the soil probe and S1 The Thirsty Probe, so her three starter jobs lead straight into her day-2 job. No new NPC.
- **Water the plot** (`first_water`, story): one step, plant a seed in tilled ground (the plot may already be fully tilled). The cistern waters planted ground at dawn, so planting is the watering the player does. Reward 25 CR and 25 lab XP [PLACEHOLDER].
- **Read the probe** (`read_the_probe`, story): click the soil probe in the plot and read it. It counts through a new no-XP counter, `read_probe`. Reward 25 CR and 25 lab XP [PLACEHOLDER].
- **First calibration** (`first_calibration`, lab): a real bench calibration by a player (an existing `count` check on `cal_log`, traceable, not by the Manager; a where key `not_x` means "differs"). Zero steering and the Manager's grace row do not count. Reward 50 CR and 50 lab XP [PLACEHOLDER]. Its done line points to Lin's soil-probe job.
- **Young farms only.** The jobs are offered on day 1 or 2 (`offer.when` `day_at_most`), and never once The Thirsty Probe is taken (`unless_taken`), so an old save is not handed them. They are listed before The Thirsty Probe in quests.json so a day-2 morning offers them first. The board hides a job that can never be offered. A `board` quest must be a farm quest and not a daily ask.
- **Small on purpose:** 100 CR and 100 lab XP in all, under one S1 payout (150 CR), so nobody skips the early economy.
- **Key-neutral.** A step names its action in words and may carry `prompt` (an input action). The key or button is built when the board is read, with `Controls.prompt`, and is never stored or sent. A test scans the stored text for key names.
- **The board [PLACEHOLDER].** A quest says `board: "farm"` to be listed on it. It stands at (1.5, 0, 17.5), south of the plot by the airlock, clear of the plot, Bram's bay, the roads, parking, the crate and pallet and the weather mast. It copies the lava hub board through one shared builder (`LavaHubProps.board_node`) and one shared line writer (`NoticeBoard.lines`). The pad is centred on the board; the host checks the player is on the farm and the rover is parked within 6.5 m of it (the pad corner plus the rover half-diagonal) plus 1.5 m of host slack for a lagging pose. Press interact: the BOARD: lines show and any starter job not yet taken is accepted (only those, never another quest). On foot, interact stays refused, but reading the probe is allowed on foot (`read_probe` is in ON_FOOT). A refusal shows as one plain line.
- **Co-op.** The host decides. A guest's interact and probe read go through FarmCommands (`read_farm_board`, `read_probe`). Quest state reaches guests by `quests_changed` as before. PROTOCOL is 26.
- **First morning.** A new farm posts "Notices are up on the farm board." once, in `_set_up_farm`. It is kept in the saved phone log, so it needs no new field, and an old save never passes through it.

## Biome table [PLACEHOLDER] (2026-11-26, feat/biome-table)

- **The table.** `data/biomes.json` holds the farm hub and five biomes on the 240 m land: Lab Quarter, Badlands, Basalt Ridge, Frost Flats, Landing Field. Every centre, reach, bearing, level band, tint, sign line and marker is a placeholder to tune once Ryan sees the map. Existing places stay put: the tunnel mouth (20.5, -19) is in the Basalt Ridge, the relay (-70, -70) in the Lab Quarter, and the Aquifer sinkhole is new, in the Badlands.
- **The rule.** `BiomeData.biome_at(Vector2)`: inside the farm's reach (24 m) is the farm; else the nearest centre among the spokes whose reach covers the point; else the Badlands, the open land. So the farm wins in the middle and every point has an answer.
- **Self-loading.** `BiomeData` reads the file itself, so `DataManager` is untouched. Wiring it in can come with the paint step.
- **Check.** Ids unique and not blank, names and signs non-empty, centres inside the land, markers 4 m inside the edge, reaches above 0, bands inside 1 to 99 (zone levels), tints real colours, signs key-free, bearings 0 up to 360 (none on the hub), zone ids known and each claimed once, no marker on its own entrance or on another marker. A bad hub or open row reports its own fault and not also "needs exactly one hub".
- **Marker pads (review round 1).** Each marker's 4 by 4 m pad must keep 1 m clear of the plot (middle 15 m out), every built thing in `main_farm.tscn` at its real size, every `HillDressing.ROCKS` rock, the gulch and plateau rim, and the relay road's 5 m level strip (`Terrain.ROAD_LEVEL_M`); and the ground under its 5 by 5 grid of 1 m points (Terrain.height, so a fractional middle is read right) may vary 0.25 m at most [PLACEHOLDER], because old-land heights cannot change. Markers moved to fit: farm (-4, -16), Lab Quarter (-41, -29), Badlands (69, 21), Basalt Ridge (28, -17), Frost Flats (0, -78, round 3, so its pad ends at the old 80 m edge), Landing Field (0, 87). Centres moved: Lab Quarter (-46, -46), reach 42, bearing 315, so the whole relay road is farm then Lab Quarter with no Badlands gap; Basalt Ridge (40, -30), off the shelf rock at (45, -33).
- **Entrances are a list.** `entrances: [{zone, at}]`, so Basalt Ridge holds lava_tubes and colony_mine and Landing Field holds phobos and deimos. Second-entrance positions (colony_mine at (50, -24)) and the unplaced ones are [PLACEHOLDER]. Each zone is claimed by one biome.
- **Loading.** A missing file, a parse error (with its line), a missing "biomes" list or any failed check is `push_error`ed with the file name, and then nothing is cached: readers get an empty table. Cached rows are read-only, nested lists included; `reload()` is for tests.
- **Open risks.** The Badlands "reach" is only used for its centre and sign. Bearings are checked to 20 degrees only. The tunnel has no built road, so the test walks the straight line to the mouth. Nothing in play reads the table yet.

## The lab with a pad [PLACEHOLDER] (2026-11-27, fix/lab-pad)

- **Playtest.** Ryan, with an Xbox pad in the lab: it "freaks out", and the text at the bottom moves very quickly. On the farm the pad is fine. Keyboard and mouse in the lab is fine.
- **Likely cause, not proved for Ryan's PC.** The lab's bottom line is built every frame from `Controls.prompt`, whose wording follows `Controls.last_device`. An input source that sends both pad and key (or mouse-wheel) events flips `last_device` on each event, so the line swapped between two texts of different length every frame. The suspected source is Steam Input's desktop layout (right stick as mouse, left stick as wheel or arrows) or another remapper (DS4Windows, reWASD, Xbox Accessories). The farm shows keys on phone buttons of fixed size, so it never showed it. A pad alone could not reproduce it headless (stick, D-pad and buttons for 120 frames: the line stayed still, focus never moved). The repro is alternating key and pad events: 59 changes in 60 frames on main. **Open question for Ryan: was Steam, or a remapper, running during the playtest?** If the lab still misbehaves after this, the cause is something else.
- **Fix.** `Controls.shown_pad()` is the device the text on screen is written for: it changes only after `using_pad()` has stayed the same for 600 ms (`DEVICE_DWELL_MSEC`), so a flip that goes on never changes the wording, and a real switch shows within 0.6 s. `prompt`, `short_prompt` and `hint_text` use it, and so do the lab's line, the co-op strip (through `prompt`), Bram's tags in `main_farm.gd` and the field phone's refresh check (its look is unchanged; only the device it reads moved). `Controls.settle_text` turns it off (the test runner does, so existing tests read the raw device).
- **The pad's line** is shorter (86 characters against the keyboard's 118) so it stays on one line.
- **Pad selection.** The D-pad or left stick steps a pick through the lab's enabled clickables that are visible and on screen: the first push picks the one nearest the middle of the screen, later pushes the nearest in that screen direction (off-line distance counts twice). The line names it with "<A> to use" and keeps naming it under a toast, so A never uses something the player cannot see is picked. `interact` (A) clicks it. The mouse moving more than 6 px in all clears the pick; a pick that stops being usable is dropped. One stick push steps once (a corner push steps along the first axis only; a flick across and back steps both ways; a stick let go inside a panel does not block the next push). Nothing is picked while a panel is open. Local only: nothing saved or sent.
- **Panels checked, no change.** Bench, plan board, Kestrel, fast-travel, skills, quests, co-op, controls guide all grab focus when opened, close on `ui_cancel` (B) and swallow pad events. Tested: the bench takes focus, D-pad does not move the lab's pick behind it, B closes it. Not changed: the close buttons say "(Esc)", not the pad's B.
- **Not done.** No marker over the picked object (Clickable has no highlight; the line is the only sign). Text built through `Controls.prompt` (the wring minigame's included) is on the settle; the ControlsObserver advances it every frame, so a scene with no per-frame caller cannot leave stale wording. Under a flip that never stops the wording stays where it was (a pad player under Steam's desktop layout may keep the keyboard line) [ASSUMPTION; Ryan's retest decides].
- **Placeholders.** 600 ms dwell, 0.6 stick step, 0.35 stick rest, off-line cost 2, 6 px mouse takeover.

## A test that hits a script error fails (2026-11-27, fix/runner-errors)

- **Bug.** `tests/run_tests.gd` counted a test as a pass when it returned "". A runtime error (a call on null) aborts the method, the log shows "SCRIPT ERROR", a typed `-> String` method then returns "", and the test was reported PASS. (A null return from an untyped test already failed before this change.) Found in PR 227's review by reading the log.
- **Fix.** A `Logger` subclass (`OS.add_logger`, Godot 4.5+, works in 4.7.2) counts `_log_error` calls. The runner snapshots the count before each test and fails the test, with the first message and its file and line, if it rose. A non-String result also fails (a second check). The logger is added in `_init` and removed before every `quit()`, and its state sits behind a mutex because the engine may log from any thread. A failing test says "script error while this test ran", since a test that awaits can be blamed for an error from the same frames.
- **Which errors count.** Only `ERROR_TYPE_SCRIPT` (a runtime error inside GDScript). Plain engine errors, warnings, shader errors and the RID leak lines at exit are other types and are ignored, so tests that exercise a `push_error` path on purpose keep passing.
- **Outside a test.** Suite construction is checked like a test. After the last test the runner awaits two frames and fails the run ("N script error(s) outside any test") if the logger count is above what was pinned on tests, constructions and the probe.
- **Guard probe, every run.** Before the suite the runner runs `crash_on_null` and `plain_pass` from `tests/helpers/crashing_suite.gd` and counts a fault into `failed` if the crash is not caught or the pass fails. It prints one expected SCRIPT ERROR block, announced by a line before it. `RUNNER_SELFTEST=1` adds a null return, a failure message and await-then-crash and await-then-pass cases. The helper sits in `tests/helpers/`, so the runner never picks it up as a suite.
- **Result.** The full suite (1570 tests) still passes, with the probe on every run: no hidden script errors on main and none outside a test.

## The field phone in the Scope family [PLACEHOLDER] (2026-11-27, feat/phone-scope)
Ryan: redo the phone UI to be similar to the Meridian style, not an exact replica.
- Its own device, not a copy of the bench: a rounded putty case with a terracotta edge and a terracotta band across the top, dark #1D222B glass inside, small putty keys. New ScopeTheme variations ScopePhoneCase, ScopePhoneGlass, ScopePhoneBand, ScopePhoneKey; the bench and the quest board look as before.
- Same layout, rows, wording, keys and signals as before (Ryan liked the old phone). The earlier PR 127 look (metal case, needle gauge, message cards) stays out. The drift reading now sits on one Scope card.
- The key hints still follow Controls.shown_pad (the brackets show the pad button on a pad); no separate pad badge was added, since the phone's keys are not focus targets.
- Size is unchanged: PHONE_SCALE 0.8, the phone still starts at LEFT_ANCHOR (0.744, 1428 px of 1920) and the case is the same 460 x 1048 px at 1080p.
- Colours: green terminal text became Scope ink (white), muted captions (INK_MUTED) and teal for good states; amber and red keep their meaning. Nothing is saved or sent.

### Phone round 2: "Mix", cream cards on the dark glass [PLACEHOLDER] (2026-11-27)
Ryan picked "Mix": keep the putty case and terracotta band, and put cream cards on the dark glass (idea from his phone_cards concept, not its exact colours).
- New ScopeTheme variations ScopePhoneCard (cream ENAMEL_TOP, 6 px radius, thin dark edge) and ScopePhoneKeyOutline (clear face, putty edge, dark ink). New named colours CARD_INK, CARD_INK_MUTED and CARD_ALERT: text on cream is never the light INK.
- Three cards: header (day, time, credits), drift (caption, big reading in dark ink, state chip, tolerance, ZERO key) and the dispatch log. The state chip is a dark pill with the band colour as text and edge: teal in band, amber guard band, red only out of tolerance. Credits are dark ink, deep red only when negative.
- Stay on the glass: title, credibility/lab/contract, lights, gauge set, the jobs list and ACCEPT keys, signal, relay, ore, spools, the two putty keys, Bram's shop and standards, the wheel key. Reason: they are keys or status lines that read well on dark, and fewer cards keeps the phone from growing.
- Every row, text, key, signal and order is unchanged; same size (460 x 1048 px at 1080p).

## Field phone round 3: review fixes (PR 227)
- Stale per-node font colours on the Ore, Bram, Credits and Status labels are gone from the scene; the theme and code own the colours. The link label starts muted until the uplink is set.
- Outline key: clear face, muted border, 2 px bottom when disabled or pressed. The state chip restyles only when its band changes, from prebuilt styles.
- Left alone on purpose: amber lights and the amber NO ROVER label stay amber (state colours, not card ink).
- project.godot sets no GDScript warning levels, so unsafe_cast and unsafe_call_argument stay Godot defaults (not errors); the casts are typed anyway.

## Bench games by instrument kind, and a daily pick (2026-11-27, feat/bench-games)

- **Ask.** Ryan's playtest: the bench games feel samey (Set the Zero, Hold the Reading, fixed per instrument).
- **Two new games.** Fixed Points (a thermometer: read the ice point, then the boil point as the swinging reading crosses the green band) and Pump to Points (a pressure gauge: each press is a stroke, pressure leaks, pump to 25, 50 and 75 % of the range and hold each for 1.5 s). Both extend `BenchGame` (one shared script: the Scope panel is built in code, one button on Space, Enter, a click or the pad's accept; Esc, the pad's cancel or SKIP skips). Their score is 0 to 100, the mean of their points. They are ways to play Set the Zero: they use its grades, its as-left residual factor, its skip, Relaxed and Sharp (green width and speed) and the Calibration skill's widening of the green.
- **Rotation.** `MinigameScore.bench_game(farm, id, day)` = `games_for_bench(...)[(day + id_offset(id)) mod n]`. `games_for_bench` is the instrument's `game_for` game, plus the extras of its kind (`KIND_GAMES`: `terrarium_thermometer` has Fixed Points; `rover_tire_pressure` and `dome_pressure` have Pump to Points) when that game is Set the Zero. `id_offset` is an FNV hash of the id (not `String.hash`), so every machine agrees; the day is `GameClock.get_day_index()`, which a guest takes from the host. Each game comes round in n days, and two instruments do not share one pattern. The hygrometer, the standards, the steering encoder, the relay and soil units have one game and keep it. A unit a settling standard takes over keeps Hold the Reading.
- **Scoring is untouched.** `game_for` still names the scoring family (quests, `arm`, the host's answer and `BENCH_GAMES` read it); the rotation only chooses which game is played for it. The host never learns which game was played, as before: the score is the sender's word, cut to 0 to 100 and to key moments. No protocol change (PROTOCOL not bumped), no new save data.
- **The bench shows it.** A "Today: <game>" line beside the game setting. It shows only while a game is due for the selected unit (not for jobs, standards, with the games off, a refused budget, a unit that is not CAREFUL and not first of its kind, or after the calibration) and follows the clock: it is set again when the day changes. The bench's result line names the game played, not the scoring family's. The CAREFUL tooltip says it is today's game.
- **Review fixes (Fable, PR 229).** Fixed Points scores the reading at the press instant (the time since the last frame is added, capped at one frame step), not the last frame's, so a perfect press reaches Reference at 30 and 60 frames a second. Its swings are slower and its green is 1.5 times Set the Zero's (`BAND_SCALE`), so the window is about 100 ms on Standard and about 60 ms on Sharp, as long as Set the Zero's fine stop. The result accepts a press after 0.4 s, after 0.9 s for Pump (its last strokes must not close it). The READ button fires on press, the SKIP prompt follows the device. Quests that name Set the Zero for a thermometer or a pressure gauge would meet another game on some days: such a step should ask for "the bench game" or pin the game (none does today).
- **Placeholders.** Fixed Points: ice point period 6 s, reach 0.5; boil point period 5 s, reach 0.6 with a second wave 0.15 at 1.7 times the rate; the green is 1.5 times Set the Zero's width (`BAND_SCALE`). Pump to Points: stroke 0.05 (plus or minus 20 %), 0.12 s between strokes, leak 0.1 per s, green half-width 0.06 (twice that at Calibration 1), dwell 1.5 s, 10 s a point (not scaled by the difficulty's speed), points 25, 50 and 75 %, result arm 0.9 s.

## In-world "[E] verb" prompt and a bigger, centred hint (2026-11-27, feat/verb-prompt)

- **Ask.** Ryan's playtest: he could not always tell what he could use. A label floats over the thing in reach and says what the interact key does ("[E] Calibrate", "[A] Open"), and the hint line at the foot is bigger and centred.
- **One label, no second reach system.** `VerbPrompt` (a Label in the HUD layer, projected from the target's world point) shows `[key] verb`: the key from `Controls.prompt` at the moment it is shown, so it follows keyboard and pad. The farm picks the target with the same order `_unhandled_input` answers interact in (`verb_target()`: shuttle terminal, then on foot the rover, then the notice board, calibration pad, tunnel mouth and Bram's bay while the rover stands on them). It promises only a verb the key will do: no Calibrate with no standard in service or while the rover rolls, no Enter tunnels after the rescue hour or while another player drives, no Trade with Bram once the wide treads are bought, no Go outside during a fast travel. The dome shows it over the clickable the pad has picked (the mouse clicks, so it has no key to show).
- **Verbs come from the thing.** `Clickable.verb` and `ParkingPad.verb` (empty reads "Use"). Farm: Open terminal, Get in rover (the get_out_in key), Read notices, Calibrate, Enter tunnels, Trade with Bram. Dome: Calibrate (bench), Go outside (airlock), Plan the lab, Pick up (both spools), Open Loom (Loom console, as before), Fast travel (fast-travel console), Inspect (terrarium and tanks), Talk to Kestrel, Read (certificate wall, keepsakes), Look (props, mug ring, Odalys's mug, triple-point cell); no dome clickable reads "Use".
- **Hidden** when nothing is in reach, behind the camera, while any panel, menu or mini-game holds the screen (`QuestsUI.other_panel_open`) or the game is paused (the label runs while paused and hides itself). It rebuilds its text only when the verb, key or device changes. Local only: nothing saved, no protocol change.
- **Hint line.** Farm HoverHint is centred, 30 px (was 22, left), Scope INK from `ScopeTheme` (no hex in the scene), 8 px outline.
- **Not covered yet.** No prompt for joining an away rover in the tunnels, nor for the farm airlock. Every dome clickable now names its verb (slice 77). The rover-zone scenes (tunnels, mine, aquifer, ice, Olympus, Valles) show the prompt too (slice 82): `verb_target()` in `basalt_tunnels.gd` follows the order E answers (away rover, exit pad, catch cup, hub target), `_hub_verb()` is overridden per zone for its own kinds, and a shut way down shows no verb.
- **Placeholders.** Label 28 px, 8 px outline, 56 px above the point, 24 px from the edge, 2.2 m above the spot's ground; the verb words above; hint 30 px.
- **Slice 77 (feat/dome-verbs), 2026-12-04.** The dome's other clickables get plain verbs, all [PLACEHOLDER]: "Open Loom" (Loom console, unchanged, now `LoomConsole.VERB`), "Fast travel" (`FastTravelConsole.VERB`), "Inspect" (%TerrariumClick, %SentinelClick, the Terracotta tank's Inspect; `VERB_INSPECT`), "Talk to Kestrel" (`VERB_KESTREL`), "Read" (every certificate-wall frame and plaque, `CertificateWall.VERB`; keepsakes, `KeepsakeShelf.VERB`), "Look" (the triple-point cell, `TriplePointCell.VERB`; every Inspectable prop in the dome, the mug ring and Odalys's mug, `VERB_LOOK`). The wall, shelf and cell set the verb where they build each clickable, so rebuilt frames keep it; `inspectable.gd` is untouched (the dome sets the verb on its own props). Hints, save, signals and `CoopSession.PROTOCOL` (79) are unchanged. Tests in `tests/test_verb_prompt.gd` walk every Clickable in the dome with the cell, the mug, a keepsake and certificates present, and check both consoles.
- **Slice 92 (feat/moon-hub-verbs).** Phobos, Deimos, the Belt and Outer Moons share the dome's pad pointer and show the verb over its pick. The bottom line keeps the selected target's hint and gives action feedback priority. Hub verbs are [PLACEHOLDER], including the camp's Camp, Sleep and Get up states. Mouse clicks still work.

## Digging: always light the cell that will be dug (2026-11-27, feat/dig-highlight)

- **Ask.** Ryan's playtest: he could not tell which cell a dig would hit, and the outline vanished in places, which read as "can't dig".
- **One cell, one rule.** `RoverController.dig_target()` is the cell a dig acts on: the cell a dig in flight was pressed for, else the one 2 m ahead (`dig_cell()`). The DIG command records it when the key is pressed and digs that cell when it lands; `DigOutline` lights the same call. No second picker. Keys, mouse and pad all press the same action, so the cell is the same for each.
- **Two states, hidden only when no dig can be aimed.** `GameState.dig_problem(cell)` is the host's own rule, now shared: `dig()` answers with it and the outline asks it. Teal (`ScopeTheme.TEAL`) when it says "", amber (`ScopeTheme.AMBER`) when it gives a reason (stone built, pad, road, rock, water, full depth, dig around first, steep beside a pad) or the rover rolls faster than the allowance. Hidden only when the rover is out of view, away, has no ground, or the player is on foot. Red is not used: nothing here is a failed action.
- **Small movement keeps the dig.** A dig in flight holds while the rover is within `dig_drift_m` of where the key was pressed and rolls no faster than `dig_drift_speed_mps` when it lands; farther, it is dropped at once with "You moved away. Dig cancelled." A dig on landing is still the host's call (`FarmCommands` `dig`), with its usual reach check. Fill and stone still need a full stop.
- **Not done.** No "[key] Dig" in the verb prompt: the rover would be offered a dig nearly everywhere it stands, which is noise, and `verb_target()` tests expect no verb on open ground.
- **Save and protocol.** None changed.
- **Placeholders.** Drift 0.75 m, landing speed 0.6 m/s (was: full stop, 0.05 m/s), outline lift 6 cm, width 8 cm (as before).
- **Review fixes (Fable, PR 231).** Each press records the cell in front and the rover's place at that press (no chaining of a stale cell with a fresh origin); the outline shows the dig that lands first. Several digs drifting out together say "You moved away" once. The outline's beside-the-pad answer is cached by cell and cleared on terrain, stone, pocket and farm-load changes (`GameState._pad_problems`, not saved), so no per-frame copy of the dug cells. The keys-and-pad test was dropped: the cell does not read the device, so it could not fail.

## Tool Roll inventory panel (2026-11-27, feat/inventory)

Ryan's playtest asked "how do I know I have blocks?". There was no inventory, and gauge-set progress was only a phone row. The Tool Roll is a read-only, tabbed, cream panel of item slots (icon or a placeholder chip with initials, name, count). It adds no item and no save data and changes no protocol; it reads GameState and updates live from its signals. A co-op guest sees what the host synced.

- Tabs: Tools (soil probe, reference standards, wide treads), Crops and Seeds (next seed with its cost, harvest bin by crop), Blocks ("Set n / 81" from gauge_pieces(), blocks dug up from found_blocks), Supplies (credits, stone, crystal ore, optical silk spools; zero is left out). An empty tab says so.
- Seeds have no held count in GameState (they are bought as planted), so the seed slot shows "NEXT" and the cost rather than an invented number.
- Key: I opens and closes it; Esc or B also close it. Back is already the scene swap and Start the pause menu, so the pad reaches it through the actions menu (LB + RB), as with Quests and Skills. tests/test_controller.gd lists "inventory" as menu-only for that reason.
- It does not open while another modal panel (phone, bench, quest board) is open, and holds the rover's input while open.
- Icons: 10 PNGs from Ryan's sheet copied into assets/icons/; items without one show a chip.
- [PLACEHOLDER] key, tab names and order, slot size, texts, which items show.

## Character and tractor picker (2026-11-27, feat/picker)

Ryan asked for a picker: name the character and choose 6 slots of 4 parts (Head Wear, Upper Body, Lower Body, Chassis, Power Unit, Wheel Type), with Gemini's part names. Option 1 of each slot is the default and everyone starts there.

- **One table.** `scripts/player/loadout.gd` (`Loadout`): slots, part ids (snake_case), names, one-line trade-off text, drive multipliers and placeholder looks. An unknown id is the default; `decode` rejects any text that is not six in-range indexes.
- **State and save.** `GameState.player_loadouts` (player id to name and parts) is in `SAVED_LATER`, so an old save loads with no entries, which read as the defaults. `SaveGame.VERSION` stays 1. A saved part this build does not know loads as the default; a damaged entry (not a table, name over 16 letters, more parts than slots) is refused like other farm data. A name over 16 characters is refused by `set_loadout`, not cut. `Loadout.clean_name` drops control characters (including C1), direction overrides, zero-width marks and "[". Guests are forgotten with their other state.
- **Co-op.** A guest sends `set_loadout(name, choice)`; guest commands only carry bool, int, float, String and Vector3i and strings are limited to 64 characters, so `choice` is six part indexes as text ("0,2,0,1,0,3"). The host fills in the sender from the connection, so a player can only change their own loadout (an extra argument naming another player is refused: the host checks the exact argument count). The host validates, stores and syncs it through `FarmSync` (`loadouts_changed`). `CoopSession.PROTOCOL` 32 to 33: the farm snapshot gained `player_loadouts` and there is a new command, so builds must not mix.
- **Looks.** Placeholder boxes from `ScopeTheme` colours on the walker (head, upper, lower, per player, seen by all) and on the rover (chassis, power, wheels). The default parts add nothing, so today's look is unchanged.
- **Drive.** Only Wheel Type and Power Unit. `RoverController` multiplies speed, acceleration, braking, turning and the wading speed by the factors of the owner's parts (the driver, else the host's own). There is no slope tuning in `_drive`, so wheels use speed, turn and wading instead of slope. Defaults are exactly 1.0. The host accepts rover poses up to `CoopRovers.REACH_MPS` 7.5 m/s against the 6 m/s base, so the total top-speed factor is capped at `Loadout.MAX_SPEED_FACTOR` 1.21 (the best pair, Folding Solar Array with Six-Wheel Survey Bogie, is exactly that, and `Loadout.drive` clamps to it, so 7.26 m/s along the ground). The steepest ground a rover can drive is about 45 degrees (the dug pit's worst corner is 44, a stone pad's edge 42, the rover's own floor limit 45; natural hills are under 15 and tunnels are flat). The rover reports its speed along the ground, so at 7.26 m/s up a 45 degree slope the 3D distance is 10.3 m/s, over the host's 7.5 budget (even the base 6 m/s is 8.5 there). `CoopRovers` therefore charges the budget the horizontal distance, plus only the rise beyond 1.2 per metre run (`CLIMB_PER_M`), so a teleport up is still charged in full. The margin on the steepest grade is 0.24 m/s (7.5 against 7.26). While nobody drives, the rover keeps the last driver's parts as long as that player is in the game (else the host's).
- **Picker.** `PickerUI`: name field, six rows with arrows, the part name and a trade-off line (a look-only part says so). P, or CHARACTER AND TRACTOR in the actions menu for a pad. Modal group, holds the rover's input while open. Offered once when a new farm starts (a local flag set only after the new farm began, nothing saved). P is ignored while the name field has the focus (Esc still closes). Phobos dresses its walker with the same parts. A guest joining a farm is not offered the picker, and a pad cannot type a name yet (no on-screen keyboard); both are noted for Ryan.
- **Multipliers [PLACEHOLDER].** Twin-Cell Battery Pack accel 1.2, speed 0.95; Folding Solar Array speed 1.1, accel 0.7; Silk-Coil Harmonic Cell accel 1.3, brake 1.3, speed 0.9; Wide Crawler Tracks wade 1.25, speed 0.85, turn 0.8; Rock-Climber Wheels wade 1.15, turn 1.1, speed 0.9; Six-Wheel Survey Bogie speed 1.1, turn 0.85.
- **[PLACEHOLDER].** Key P, name limit 16, "Operator" for the unnamed, all shapes, colours, sizes and words, the once-on-new-game offer.

## Rare moon tarantulas: species table and dome looks (2026-11-27, feat/rare-tarantulas)

Added the four rare moon/pod tarantula rows to `data/tarantula_species.json` (`tier: "rare"`) matching Ryan's concept art in `art_inbox/tarantulas_rare/parts/`, plus primitive-mesh dome terrarium looks (`scripts/dome/rare_spider_look.gd`):

- **Species & zones (`docs/design/zones.md` §2 "the hook is one rule"):**
  - `banded_regolith_runner` (Banded Regolith Runner, *Phobopelma vittata*): `found_in: "phobos"`, hook `colour_band` (amber/cream chevron band).
  - `rime_carapace_spinner` (Rime Carapace Spinner, *Cryopelma pruinosa*): `found_in: "ice_caves"` (heated terraform test pod), hook `frost` (pale frost-rime dorsal ridge).
  - `brass_glint_reticle` (Brass Glint Reticle, *Deimopelma aurichalcum*): `found_in: "deimos"` (warm smuggler crate), hook `glint` (amber/cream dorsal glint facets).
  - `low_g_titan_carapace` (Low-G Titan Carapace, *Baropelma gigas*): `found_in: "deimos"`, hook `size` (larger scale + terracotta carapace plate).
- **Zero live-game impact while uncaught:** Audited every reader of `tarantula_species` (`DataManager.gd`, `GameState.gd`, `dome_interior.gd`, `catch_cup_ui.gd`, `FarmSync.gd`, `terrarium.gd`). Every reader uses single-record lookup (`DataManager.get_record`); none enumerates all rows. Uncaught rare species add no enclosure, quest, robot, save field, or network change.
- **Dome look:** `RareSpiderLook` builds a primitive-mesh spider using `ScopeTheme` colours only (no raw hex literals) and attaches inside `Terrarium` when `species_id` is a rare species, inheriting existing empty/pre-molt/exuvia visibility and dim overlay rules.
- **Numbers [PLACEHOLDER]:** Wider moon-adapted climate bands (`zones.md` §10): Banded Regolith Runner 23 °C (±5.5 °C), 58 % (±18 %), 10 d, grade 3, yield 3, 15 % lag cut; Rime Carapace Spinner 20 °C (±5.0 °C), 74 % (±16 %), 11 d, grade 3, yield 3, 18 % lag cut; Brass Glint Reticle 24 °C (±6.0 °C), 52 % (±20 %), 12 d, grade 4, yield 3, 20 % lag cut; Low-G Titan Carapace 22 °C (±6.5 °C), 60 % (±20 %), 14 d, grade 4, yield 4, 22 % lag cut; Titan scale 1.38×.

## On-screen pad keyboard for the picker (2026-11-27, feat/pad-keyboard)

Added a reusable Meridiani Scope on-screen keyboard (`scripts/ui/pad_keyboard.gd`, `PadKeyboard`) wired into `PickerUI` so controller players can type a character name without leaving the Xbox pad:

- **Keys & navigation:** 5-row layout (`0`–`9`, `A`–`Z`, `-`, `'`, `SHIFT`, `SPACE`, `BACKSPACE`, `DONE`). D-pad or left stick moves the highlighted key with wrap-around at edges; `A` presses the key, `B` deletes (and closes when the buffer is empty), `Start` or `DONE` finishes; mouse clicks on keys also work. Button prompts are built live with `Controls.prompt(...)`.
- **Picker integration:** Pressing `A` on the focused name field or pressing the `PAD` button beside it opens `PadKeyboard`. Typed text updates `_name_field` respecting `Loadout.MAX_NAME`. While the keyboard is open (in `QuestsUI.MODAL_GROUP`), `PickerUI`'s `P`/`Esc` handling and row arrow cycling are blocked; closing returns focus to the picker rows. Keyboard-and-mouse typing directly into `_name_field` is unchanged.
- **Local-only UI:** Uses `ScopeTheme` colours only (no raw hex literals); no save or network protocol change.
- **[PLACEHOLDER]:** Key layout, panel width (820 px), key sizes (64×48 px, action keys 180×48 px), font sizes, stick thresholds (0.6 / 0.35), and button wording (`ENTER NAME`, `PAD`, `SHIFT`, `SPACE`, `BACKSPACE`, `DONE`).

## Lava Tubes props look, part 1 (2026-11-27, feat/tunnel-props-look)

Restyled the primitive-mesh props in `scripts/world/lava_hub_props.gd` and `scripts/world/zone_depth_props.gd` using a new shared `scripts/world/tunnel_look.gd` (`TunnelLook`, static helpers with cached materials) inspired by Ryan's tunnel concept art in `art_inbox/tunnels/`. Look-only PR: positions, collision, node names, rules, save format and protocol are unchanged.

- **Palette (`TunnelLook`, derived from `ScopeTheme`, no raw hex):** `BASALT_DARK` (`SHADOW`), `BASALT_MID` (`GLASS_LINE`), `STEEL` (`INK_DIM`), `TIMBER` (`CARD_INK_MUTED`), `TIMBER_LIGHT` (`ENAMEL_LIP`), `BRASS` (`AMBER`), `REGOLITH` (`TERRA`), `REGOLITH_DARK` (`TERRA_DARK`), `ICE` (`INK`), `CREAM` (`ENAMEL_TOP`), `CRYSTAL` (`TEAL`), `BROKEN_RED` (`RED`), plus `quartz_base_color()` and `vent_hot_color()`.
- **Hub props (`LavaHubProps`):** Stepped basalt plinths, timber top beams and brass gussets on the beacon rack and notice board (`board_node` also dresses the farm notice board), brass-lugged beacon sockets, a `SupportArch` framing the hub board, and a small `RubblePile` beside the rack.
- **Depth props (`ZoneDepthProps`):** Ribbed hatch framed by a `SupportArch`, timber-and-steel lift gantry (with a `RubblePile` when broken), ore-vein / ice-seam / sample-canister find markers, and cracked basalt + scorched-regolith slatted vents (shared cached materials; per-vent glow material updated in place by `show_heat`, zero per-frame allocation, no extra lights).
- **[PLACEHOLDER]:** All colours, mesh dimensions, arch spans/heights, rubble scale, roughness (`0.9`), and `VENT_GLOW_SCALE` (`3.0`).

## Lava Tubes rock walls look, part 2 (2026-11-27, feat/tunnel-walls-look)

Restyled `scripts/world/tunnel_rock.gd` using `TunnelLook` and `ScopeTheme` constants (removing all raw `Color("#...")` literals from `tunnel_rock.gd`), inspired by Ryan's tunnel concept art in `art_inbox/tunnels/`. Look-only PR: `MAP`, `CELL_M`, `holds`/`holds_in`/`in_deep`/`is_floor`, pool/sump numbers, collision bodies/layers, and node names are unchanged.

- **Palette:** Added `TunnelLook.WALL_BASALT` and `TunnelLook.FLOOR_BASALT` (derived to satisfy `test_tunnels.gd`'s arch < wall < floor luminance invariants and `StonePiecesView` sharing); `TunnelRock.TEAL` and `AMBER` point to `ScopeTheme`.
- **Deterministic variety:** Wall sub-blocks stack banded basalt strata (dark base, mid banded course, subtle cap) with occasional ice-seam (`TunnelLook.ICE`) or ore-vein (`quartz_base_color()` + `TEAL`) wall stripes, and floor sub-blocks blend warm packed regolith with scattered scree chips in Lava Tubes (kept cool/icy in the Flooded Aquifer). Driven purely by `_hash(x, y)` integer coordinates, never `randf()`.
- **Arch ribs & fade:** Each arch keeps its exact `Pillar` and stepped `lintel` geometry/colliders and adds an overhead timber `ArchRib` with brass pillar brackets above `ARCH_LOW_M`; the timber rib fades smoothly alongside its lintel via `FADE_NEAR_M` / `FADE_ALPHA` with zero per-frame allocation and no new lights.
- **[PLACEHOLDER]:** `WALL_BASALT`, `FLOOR_BASALT`, `REGOLITH_BLEND_MAX` (`0.24`), scree threshold/size (`0.76`, `0.05 m`), seam hash thresholds (`0.90` / `0.84` / `0.78`), band/rib/gusset heights, and `ARCH_FADE_SPEED` (`3.0`).





## Polar Ice Caves hub, depth 1 and the cold (2026-11-27, feat/ice-caves)

Zones step 15. The Ice Caves are now playable: a ramp on the farm, a hub (`scenes/ice_caves.tscn`, `IceCaves`), one depth (`IceDepth`, `IceRock`) and one hazard, the cold. The Lava Tubes, the Aquifer and the Mine are unchanged; `tunnel_look.gd` is not edited (new colours are in `scripts/world/ice_look.gd`).

- **Cold:** per player, host-run, a pure function of a saved stamp (`GameState.cold_since`). 10 % per game hour, clamped to 0 to 100 %. Past 50 % the instruments drift: steering-encoder and tire-gauge wear on a rover driven in the caves is x1.5, and nothing else changes. A HUD log line says so. A heater cartridge (40 credits from the shared wallet, bought at the hub crate) resets it; leaving the caves or the 02:00 recall also resets it.
- **Protocol:** `CoopSession.PROTOCOL` 37 to 38, once, for the new commands `buy_heater` and `move_rover_ice` and the new synced field `cold_since`.
- **Test change beyond protocol pins:** `tests/test_zone_presence.gd` pinned the Ice Caves as not playable; they now are, so those expectations moved.
- **[PLACEHOLDER]:** soft warning below lab level 18 (the band start in `data/zones.json`); ramp spot (-12, 0, -76) and its trigger box (`GameState.ICE_PAD`, `ICE_TRIGGER_OFFSET`, `ICE_TRIGGER_SIZE`); cold rate 10 % per hour (`COLD_PER_HOUR`); threshold 50 % (`COLD_THRESHOLD`); drift x1.5 (`DRIFT_MULTIPLIER`); heater 40 credits (`HEATER_COST_CREDITS`); finds (two ice cores, two minerals, a frozen probe) and rewards (core 10 credits; mineral 1 crystal ore and 6 credits; probe 24 credits); the hub grid (the Lava hub's) and hatch, crate and sign cells; the look (all colours, wall bands, crate and ramp meshes); the notice text "Vance: [later]"; every log line.
- **Left out on purpose:** slick ice, white-out, the lift, depth 2 and below, the terraform test pod, A Core to Certify, an Ice camp, and the real look.


## Guest picker offer on first join (2026-11-27, feat/picker-guest-offer)

Guests joining a host's farm are now offered `PickerUI` once on arrival when the host's synced `GameState.player_loadouts` has no entry for this guest's `local_player_id`.

- **Hook:** `title_menu.gd` already listens to `CoopSync.farm_ready`, which fires right after `FarmSync.join` applies the host's first farm snapshot to `GameState`. `_on_farm_ready()` sets `PickerUI.offer_next = PickerUI.should_offer_for_guest()`, and `PickerUI._ready()` consumes `offer_next` once when the farm scene opens, identical to the new-farm offer. Returning to the title menu clears `PickerUI.offer_next = false` so an aborted join cannot leak an offer into a later session.
- **Rule:** `PickerUI.should_offer_for_guest()` returns `true` only when `FarmCommands.guest` is `true`, `GameState.local_player_id != ""`, and `not GameState.player_loadouts.has(GameState.local_player_id)`. Host and solo paths are unchanged; reconnecting to a host that already stores the guest's loadout does not offer the picker again. No commands, wire fields, saved fields or `CoopSession.PROTOCOL` changed.
- **[PLACEHOLDER]:** Uses the same immediate-open behaviour as the new-farm offer (`PickerUI.offer_next`, closing without applying keeps defaults and leaves no saved entry so the guest is asked again on a future join until they apply).


## Flooded Aquifer pressure drop and wet pack [PLACEHOLDER] (2026-11-27, feat/aquifer-pressure)

Built the remaining two Flooded Aquifer hazards from `docs/design/zones.md` §2 and §5 on depth 1, following the Colony Mine's `rockfalls` / `shore_room` / `rooms_shored` pattern:

- **Pressure drop (open seal & `shut_valve`):** Each day depth 1 places one open seal (`AquiferDepth.SEALS_PER_DAY = 1` [PLACEHOLDER]) in one of the three side rooms (`AquiferDepth.ROOMS`, hash tag `300`), in `"seals"` as `{ id: "s0".."s2", room, cell, shut }` at the room's doorway floor cell. While open, `GameState.take_find` checks reach and deep water first, then refuses finds in that room with `"Water is hissing from an open seal in that room. Shut the valve first."` Host-run `GameState.shut_valve(seal_id, layout_day, player_id)` costs nothing, refuses guests calling the host path directly, stale `layout_day`, wrong zone/depth, unknown or already-shut seals, and rovers beyond `VALVE_REACH_M` (`4.0` m [PLACEHOLDER], plus `1.5` m `ZoneDepth.HOST_REACH_SLACK_M` [PLACEHOLDER]), records the seal in `valves_shut` (`SAVED_LATER`, pruned to today on save, load, take and shut, validated by `AquiferDepth.shut_problem`), and syncs through `FarmSync`'s `pump_changed` group (and on late join). `FloodedAquifer` draws open seals from `TunnelLook` primitives only (pipe stub, small red valve wheel, thin water jet, and a shallow translucent floor sheet across that room, zero colliders), prefers the valve prompt when a blocked room's find is also in reach, and clears the meshes once shut.
- **Wet pack (`wades_to` & `packs_wet`):** Pure `AquiferDepth.wades_to(layout_data, from_cell, find_cell)` returns `true` when `find_cell` is reachable on today's grid as it stands and not reachable when undrained shallow pools count as walls (so pumping a shallow pool dry counters it). On a wading `take_find` in the Aquifer, the first time a player's pack gets wet on a given day (`GameState.packs_wet`, `player_id -> day` in `SAVED_LATER`, pruned to today on save, load and take, validated by `AquiferDepth.packs_wet_problem`, host-only / `NO_SIGNAL` in `test_farm_sync.gd`) spoils `RATIONS_SPOILED = 1` [PLACEHOLDER] shared `camp_supplies` ration if `camp_supplies > 0` and replies `"Your pack got wet wading. One camp ration spoiled."` (or `"Your pack got wet wading."` with 0 rations held; later wet takes by that player the same day spoil nothing more and return `""`).
- **Protocol:** `CoopSession.PROTOCOL` bumped once from 39 to 40 for the `shut_valve` command and synced `valves_shut`.
- **[PLACEHOLDER]:** One open seal per day (`SEALS_PER_DAY = 1`, hash tag `300`), valve reach `4.0` m (`VALVE_REACH_M`) + `1.5` m host slack (`HOST_REACH_SLACK_M`), one camp ration spoiled per player per day (`RATIONS_SPOILED = 1`), all valve/jet/floor-sheet primitive dimensions, colours and alpha (`SEAL_SHEET_ALPHA = 0.45`), and all refusal/log/reply wording.
- **Left out on purpose:** Vance's quests, depth 2 and below, a lift, an Aquifer camp, walkers in the Aquifer, and a find drifting to the floor or clock-advancing time cost.

## Ice Caves cold: a grace on leaving and a heater floor (2026-11-27, feat/ice-cold-grace)

Ryan said yes to both. Back in the caves within `IceDepth.COLD_GRACE_HOURS` (1 game hour [PLACEHOLDER]) of leaving keeps the old cold stamp, so a quick hop out to the farm no longer resets the cold; later than that, the cold starts from 0 as before. The crate refuses a heater below `IceDepth.HEATER_MIN_COLD` (10 % [PLACEHOLDER]). The kept stamp is host-only (`GameState._cold_kept`): not saved, not synced, dropped on load and when a guest is forgotten. `cold_since` keeps its shape, so the protocol stays at 40.

The old stamp comes back as it was, so time spent outside still counts toward the cold (never worse than staying in). Freezing the cold while away is the alternative if Ryan prefers it. The 02:00 rescue and the new day both drop the kept stamp, so yesterday's cold never returns whatever the grace is tuned to.


## Colony Mine quests: Old Props and The Colonist's Set (2026-11-27, feat/mine-quests)

Built the Abandoned Colony Mine's two quests from `docs/design/zones.md` §10.3 and the colonist's case find from §4 and §10.1:

- **Old Props (`old_props`):** Lab quest from Bram (`scope: "farm"`, `zone: "colony_mine"`), gated on `lab_level: 12` [PLACEHOLDER] and `quest_done: "the_gate_key"` (reusing the existing `quest_done` gate so `QuestEngine` needed no new offer check). One `counter` step (`shore_room`, `whose: "farm"`, `at_least: 2` [PLACEHOLDER]), ticked by `GameState.shore_room` recording `shore_room` in `action_counts` (no skill XP) only when shoring succeeds. Pays `lab_xp: 300` [PLACEHOLDER], `one_use: "lab_sitter"` (the free helper day), and Bram's phone line. **Left out on purpose:** "repair the lift", because the Mine has only depth 1 and no lift yet (added by slice 216, below).
- **Colonist's case find (`MineDepth.CASE`):** At depth 1 of the Mine, `MineDepth._finds` converts one side-room find (`room` 0..2, never the landing, so rockfalls can bury it) into `"colonist_case"` on 1 day in `CASE_ODDS = 2` [PLACEHOLDER] from the integer hash (`CASE_DAY_TAG = 400`, `CASE_SLOT_TAG = 401`, at most one case per day). Drawn in `ColonyMine` from `TunnelLook` and `MineLook` primitives as a small weathered crate with a brass latch and zero colliders; the Mine hub's notice sign now lists `colony_mine` quests via `NoticeBoard.lines`.
- **Block award & fallback:** Taken through `GameState.take_find`, a case picks the first farm cell with `ReferenceBlock.at(world_seed, cell)` non-empty that is not yet in `found_blocks` in deterministic sorted `(x, y)` cell order (`MineDepth.next_block_cell`), and records it through `_find_block_at` (shared with `GameState.dig`: sets `found_blocks[at] = true`, awards `find_block` Earthworks XP, emits `blocks_changed`, and advances `blocks_found`). When every block cell on the farm is already in `found_blocks`, the case pays `CASE_FALLBACK_CREDITS = 15` [PLACEHOLDER] and replies so (`MineDepth.case_fallback_reply()`). Either outcome increments `open_colonist_case` in the taker's `action_counts` (no extra XP).
- **The Colonist's Set (`colonists_set`):** Personal quest from Bram (`scope: "player"`, `zone: "colony_mine"`), gated with `any_gate` on Earthworks level 5 [PLACEHOLDER] or `quest_done: "the_gate_key"`. One `counter` step (`open_colonist_case`, `at_least: 3` [PLACEHOLDER], per-player) worded honestly ("Open three colonist's cases in the Colony Mine yourself.") so fallback cases still count cleanly. Pays `xp_earthworks: 150` [PLACEHOLDER], the `colonists_case` keepsake ("Colonist's case" [PLACEHOLDER]), and Bram's phone line.
- **Protocol:** `CoopSession.PROTOCOL` stays at 40 (no new commands and no new saved or synced fields).
- **[PLACEHOLDER]:** `old_props` gate lab level `12`, shoring count `2`, reward `300` lab XP and `lab_sitter`; `colonists_set` `any_gate` Earthworks level `5`, case count `3`, reward `150` Earthworks XP, and `colonists_case` keepsake name/text; case spawn odds `1` day in `2` (`CASE_ODDS = 2`, hash tags `400` and `401`), at most `1` per day, fallback `15` credits (`CASE_FALLBACK_CREDITS`) and reply wording; crate/latch primitive dimensions and colours; Bram's four offer/done lines.


## Ice Caves cold pauses outside (2026-11-27, feat/cold-pause)

Ryan chose the alternative left open in the cold grace entry: the cold pauses while you are out of the caves. Back within the grace (1 game hour [PLACEHOLDER]), the cold picks up from the value it had when you left; `GameState._track_cold` moves the kept stamp on by the time away (`since = now - (left_at - since)`). Past the grace, after the 02:00 rescue, or on a new day it still starts from 0, as before. Host-run, nothing new is saved or sent (the synced `cold_since` stamp already carries it), so PROTOCOL is unchanged.


## Expeditions: a multi-day Deimos trip with a camp (zones step 18) (2026-11-27, feat/expeditions)

An expedition is a trip to Deimos that lasts nights, not a day, with a second camp in the Deimos hub to sleep at. Everything is host-run. Every number below is a [PLACEHOLDER] unless it says Ryan chose it.

- **The permit:** `expedition_permit` is built at lab level 30 [PLACEHOLDER] (`data/skills.json`, `"built": true`) and read like other lab gates (`lab_gate_open`). It is the farm's, because the lab level is shared.
- **The Deimos camp:** `Camp.MOON_SPOTS` puts it at (6, 0, 8) in the hub, over 5 m from the Console, Board, Cache and Pod spots, and reuses `CampProps` and the `Camp` class. It is shut until a quest with `camp: "deimos"` is taken (Deimos Survey), as Two Sunsets opens the Lava Tubes camp. Reach is 5 m [PLACEHOLDER]. The host cannot know where a moon walker stands, so the reach is checked on the player's own screen in the hub (`DeimosHub._on_camp`), not by the host. The camp's click is a fifth `Area3D` and its lantern a third light in the hub, so `test_moon_hubs_look` now pins 5 and 3 for Deimos (Phobos unchanged).
- **Sleeping there:** going to bed at the camp is going to bed for the day's end, as at the Lava Tubes camp: one shared supply a night (`_campers`, paid once per night however many sleep), no rescue fee. It needs an expedition trip, the camp open and a supply held. A day-trip traveller has no bed on a moon and gets "There is no camp here." (`ON_A_MOON` now lets `go_to_bed` and `get_up` through to `GameState`, which refuses a day tripper). Moon nights count under `expedition_night`, not `camp_night`, so Two Sunsets is not fed by them.
- **Booking (`book_expedition(moon, party_ids, shown_total)`, host-run):** only Deimos has one. Refusals, in order: the existing `shuttle_party` and `trip_problem` ones first (license, lab level, window open, party, wallet rules), then no permit, quest not taken, between 02:00 and 06:00, the window shutting before the return, then the wallet. Nothing is charged on a refusal. `shown_total` is what the terminal showed, and a different host price is refused, so the price is never a surprise.
- **Quest taken** means the booker has an entry for `deimos_survey` in `player_quest_state`, done or not, so it can be repeated.
- **Length and return:** 2 nights [PLACEHOLDER] (`expedition_nights` in `economy.json`). `ends_at = floor(elapsed) + N`, the 06:00 of the Nth morning. The Deimos window is open about 2.5 days of 5, so only booking on the first day of a spell fits, and the window refusal says so.
- **Supplies are bought at booking.** Only the shortfall is bought: nights x people at 30 CR each [PLACEHOLDER, the existing price], less what the shared `camp_supplies` already holds, added to the shared supply (it can pass the usual cap of 3 for this). Fare is one flat 30 CR [PLACEHOLDER, the day-trip fare] per person. Total = fare x people + supplies, all charged once from the shared wallet, and the terminal shows the length, return day, going party, and the total before Book.
- **The party:** the existing `shuttle_party` rules; each gets a `shuttle_trips` row `{moon, ends_at, expedition: true}`. A guest who drops mid-trip ends their trip (the existing rule).
- **Nights away:** `_end_due_trips` never sends an expedition home at the day's end or the 02:00 closing. It ends at `ends_at`, free, and counts as done for the quest. All-in-bed still ends the day (CoopBeds treats the camp as a bed), so one in a farm bed and one at the camp ends it.
- **Awake at 02:00 [chosen]:** a sleeper at the camp is never warned, rescued or sent home. An awake traveller is warned once a day at 00:00 (phone line "go to the camp"). At 02:00 they are put to bed at the camp with a night's supplies if the camp is open and a supply is held; otherwise they are flown home with the normal rescue fee (`TunnelRecall.cost`, credits only), the trip ends, and it does not count as done.
- **Going home early:** `shuttle_home` abandons the expedition, free, and does not count as done. The 02:00 flight home does not count either. A saved expedition loaded past its end ends silently without counting.
- **The quest, Deimos Survey (Vance, personal, OIRM flavour):** gated on `lab_gate: expedition_permit`. Steps: book an expedition (`expedition_booked`), spend 2 nights [PLACEHOLDER] at the camp (`expedition_night`, counted since the step opens), come home (`expedition_done`, `ever: true`, so it only counts a trip run to its end). Reward [PLACEHOLDER]: an XP certificate of 40 and Vance's done line. The quest counts only for the player who took it.
- **Gate key:** `QuestEngine` gains the `lab_gate` gate key (a named lab gate is open), and `data/quests.json` is checked for it.
- **Save and protocol:** `shuttle_trips` rows may carry `expedition: true` (a row is 2 keys, or 3 with that flag; `Shuttle.trip_shape_problem`). Old saves have two-key rows and load unchanged. Nothing new is saved: the nights counters are `action_counts`, the supplies and open camp already existed. `CoopSession.PROTOCOL` 41 to 42, once, for the new `book_expedition` command and the changed trip row shape; the 19 test pins moved. Guests see the open camp (`camps_changed`) and the trip rows (`shuttle_trips_changed`) through the existing sync, and the pad terminal's expedition row on their own screen.
- **Terminal:** the shuttle panel gets an Expedition block (title, plan, cost lines, one Book button) built from `ShuttleUI.expedition_view`, which reads the same `Shuttle.expedition_problem` the host does.
- **Review fixes (2026-11-27):**
  - **Recall is per player:** `_expedition_warned_day` / `_expedition_rescued_day` are player -> day dictionaries, marked only when that player is warned or put to bed or flown home, and cleared in `farm_from_dict`. A sleeper-only midnight posts nothing; one who gets up after the hour is still recalled.
  - **A paid camper is put back to bed free:** one who turned in at the camp earlier tonight (`_campers`) and got up is put back to bed at 02:00 with no second supply, no second night counted and no fee (phone line `expedition_bedded_text`).
  - **Quest `home` step has no `ever`:** it takes a base when it opens, so an `expedition_done` from before the quest was taken never completes it; only a trip run to its end after the quest opens does.
  - **Camp opens at booking:** `book_expedition` opens the Deimos camp whenever the booker holds the quest (done or brought one too), so a booking is never to a shut camp.
  - **Reach in the UI:** CoopUI's GO TO BED on Deimos applies the 5 m camp reach (`Camp.moon_reach_refusal`, called from `CoopBeds.here_refusal`).
  - **Nights carry through an abandon and rebook [PLACEHOLDER]:** the nights step counts from when it opened, so 1 night, abandon, rebook and 1 more night completes it. Accepted for now.
  - **HELD_MOST vs MAX_SUPPLIES:** the hub's Buy refuses above MAX_SUPPLIES (3); HELD_MOST (24) is only the validation cap for saved or synced supplies, as a party stocks nights at booking.
  - **Words and shape:** the window text says day numbers and the close day; the short-wallet text gives the real supplies, bought and needed numbers; `trip_shape_problem` refuses an expedition to any moon but Deimos; `Camp.zones()` includes the moon camps; DeimosHub rewords its hint on `camps_changed` and bed changes, not every frame.
- **Left out on purpose:** more expedition quests, a second moon with a camp, low gravity, a real camp look, camp-specific finds, and a long stay on a moon with a depth.
- **Known edge:** a bed refusal after a quest update could let a quest step advance ahead of its count; the next update corrects it.

## Certificate wall (2026-11-27, feat/cert-wall)

Built the dome's `CertificateWall` (`scripts/dome/certificate_wall.gd`), turning the `certificate_wall` lab-gate row in `data/skills.json` (lab level 8) from `"built": false` to `"built": true`, following `KeepsakeShelf`'s pattern.

- **Placement (`scenes/dome_interior.tscn`):** Stands free on two posts at `(5.05, 2.25, -2.05)`, turned -75° about Y (review fix: the first spot, `(6.7, 2.2, -1.8)`, sat inside the vault ribs of `dome_room.glb`), clear of `KeepsakeShelf` (left wall), `EnvChamberCartModel`, `RightBench`, `PlanBoard`, `LabFloor`, and `Airlock`, and inside the dome camera frustum without colliding with the top-left `StatusPanel`. Wired `CertificateWall.inspected` to `dome_interior.gd`'s `_toast`.
- **What earns a certificate [PLACEHOLDER]:** Each clean passed audit in `GameState.audit_log` (`passed == true` and `warning != true`, titled `"Clean Audit"` with a `ScopeTheme.TEAL` seal) and each completed farm-wide `lab` quest in `GameState.quest_state` (`kind == "lab"`, `scope == "farm"`, `done >= 0`, and `steps_done` non-empty so quests closed by `closed_when` without pay do not hang; titled with the quest's `title` and a `ScopeTheme.AMBER` seal). Personal quests (keepsakes) and story/daily quests are excluded.
- **Ordering and cap [PLACEHOLDER]:** Sorted oldest-to-newest (newest last) by earned day, then audits before lab quests, then log/data order. Displayed in a 4 × 3 grid (`COLS = 4`, `ROWS = 3`, `MAX_SHOWN = 12`). When more than 12 are earned, the newest 12 are displayed (newest last), each frame's hover/click text appends `"(+N more)"`, and a bottom-right `Label3D` reads `"+N more"`.
- **Gate behavior:** Uses `GameState.lab_gate_open("certificate_wall")` (the same check all built gates use). Below lab level 8, shows only a bare plaque (`"CERTIFICATE WALL"`) with hover/click text `"Certificate wall: lab level 8"` [PLACEHOLDER]. At level 8 and up, shows the backing board and earned frames (or `"Certificate wall: no certificates yet"` when empty). Rebuilds on `quests_changed`, `farm_loaded`, `lab_xp_changed`, and `audit_completed`, clearing `Clickable.hovered` before freeing old clickables.
- **Look & palette:** Built in code from `BoxMesh` primitives and `Label3D` (no new art or font files), using `ScopeTheme` constants only (`SHADOW`, `ENAMEL_INSET`, `TERRA_DARK`, `ENAMEL_TOP`, `TEAL`, `AMBER`, `CARD_INK`, `INK_MUTED`; no raw hex).
- **Read-only:** No new save fields, no new commands, no `CoopSession.PROTOCOL` change. Guests see the same wall from the synced `audit_log`, `quest_state`, and `lab_xp`.
- **[PLACEHOLDER]:** Earned criteria (clean audits + done farm lab quests), `COLS = 4` / `ROWS = 3` / `MAX_SHOWN = 12`, showing the newest 12 when over cap, all mesh dimensions and spacing (`BOARD_SIZE`, `PLAQUE_SIZE`, `FRAME_SIZE`, `PAPER_SIZE`, `SEAL_SIZE`, `COL_STEP`, `ROW_STEP`), wall position `(5.05, 2.25, -2.05)`, `ScopeTheme` colour assignments, and all hover/plaque/label wording (`"Certificate wall: lab level 8"`, `"Certificate wall: no certificates yet"`, `"Clean Audit"`, `"<Title> (Day N)"`, `"+N more"`).

## Fourth and fifth board job (2026-11-28, feat/board-jobs)

Turned on the `board_4_jobs` (lab level 28) and `board_5_jobs` (lab level 65) rows of `lab_gates` in `data/skills.json` (`built: true`). Both levels are [PLACEHOLDER].

- **The rule:** `GameState.job_board_size()` is `jobs/board_size` in `data/economy.json` (3), plus 1 when `board_4_jobs` is open, plus 1 when `board_5_jobs` is open, both through `lab_gate_open` (a kept row counts). A row missing from the table or not built adds nothing. `refresh_job_board` still caps it by the eligible templates and picks by the same deterministic rotation (day times count; no `randf`), so the same day gives the same board.
- **When:** the extra jobs appear at the next board refresh (the morning, or a band change), never mid-day. The lab-level-up refresh in `give_lab_xp` still names only `job_board` and `accredited_jobs`; the new rows are not added to it. A board of 3 stays 3 until then.
- **The phone:** the job list is the existing scroll box (`JOBS_MAX_HEIGHT` 130, offers wrap), so five offers scroll and nothing clips. `show_jobs` takes a fourth, optional `slot_note`; `GameState.job_board_slot_note()` gives a muted caption under the offers when a slot is still shut: "A fourth job at lab level 28." then "A fifth job at lab level 65." It is empty when the board itself is shut or both slots are open. The existing board note is as it was.
- **Old saves and co-op:** a save from before the rows does not keep them (`_keep_open_gates` only keeps what the old conditions had), so it waits for level 28 like any new farm, and its saved board of 3 loads as it was. Host-run as before; a guest sees the same board through `job_board` in the farm snapshot. No new field, command or message: `SaveGame.VERSION` 1, `CoopSession.PROTOCOL` stays 42.
- **Tests:** `tests/test_board_jobs.gd`. `tests/test_jobs.gd`'s helper drops the two new rows from the kept set so its day-rotation tests keep a board of 3.
- **Open [PLACEHOLDER]:** the levels, and whether five jobs should pay or crowd the lab's spaces differently (the lab's space limit still caps what can be accepted).


## Deimos smuggler cache and Kestrel's "A Quiet Crate" (2026-11-28, feat/deimos-cache)

Built the Deimos smuggler cache interaction and Kestrel's personal quest `a_quiet_crate` (docs/design/zones.md §2, §5, §10.3). Every new number and line of text is a [PLACEHOLDER].

- **Kestrel's quest & proof (`data/quests.json`, `data/dialogue_dispatches.json`):** `a_quiet_crate` (kind `personal`, giver `kestrel`, scope `player`, zone `deimos`, offered once `reached_deimos >= 1`, one step counting `open_cache`, reward 150 Husbandry XP [PLACEHOLDER] and Kestrel's phone line). Reused `player_quest_state` for Kestrel's proof (`GameState.has_kestrel_proof(player_id)` checks whether the player has accepted `a_quiet_crate`, done or not, just like `expedition_quest_taken`), so no second synced field is needed and the proof travels with the player's quest state. Because the quest is offered at the next quest offer (dawn), a first day trip to Deimos finds the cache locked, matching "A wasted trip".
- **Host-run `open_cache` (`FarmCommands`, `GameState`):** Allowed on a moon (`ON_A_MOON`), zero client arguments (`player_id` comes from the connection). Requires the player to be on Deimos, to hold Kestrel's proof (refusal: `"Locked. Kestrel would know who has the proof."` [PLACEHOLDER]), and today's cache not yet opened (one cache a day for the farm [PLACEHOLDER]; in co-op, each player finishes `a_quiet_crate` on a separate day). Opened state `GameState.deimos_cache` (`{ "day": int, "opened": true }`, plus optional `"fallback_paid": true` once the one-time credit fallback is paid, or `{}`) is saved (`SAVED_LATER`, old saves load `{}`), pruned to today's opened state on save and load while retaining `fallback_paid`, synced to guests via `FarmSync` (`deimos_cache_changed`), and counts `open_cache` per player with no XP.
- **Species selection & fallback:** `pick_deimos_cache_species` iterates `DEIMOS_CACHE_SPECIES` (`[&"low_g_titan_carapace", &"brass_glint_reticle"]`, both in `CATCHABLE` and `NO_DOME_TANK`; no species data modified) in its listed order so the picker and the save check (`_stray_problem`) can never disagree. Caught through `catch_species` with `enclosure_origins[id] = "deimos_cache"` and enclosure line `"Smuggled stock, found in a warm crate on Deimos"`. When every eligible Deimos species is already held, the first all-held opening pays 30 CR [PLACEHOLDER] once per farm (`fallback_paid: true` in `deimos_cache`); later all-held openings pay nothing, return `"Empty but for straw and a forged manifest."` [PLACEHOLDER], and still count `open_cache`.
- **Wrong labels (light):** Pure integer hash `GameState.deimos_cache_wrong_label(world_seed, day)` (`tag = 701`, 1 day in 3 [PLACEHOLDER]). On mislabeled days, the cache's hover hint and click text note the wrong label (`"DRILL SPARES"` [PLACEHOLDER]), while opening still works normally.
- **Look (`scripts/world/deimos_hub.gd`):** Kept `CacheSign` (`Inspectable`) and all existing named/solid nodes intact; moved `CrateC` (and its `CacheTrim` band) onto the floor beside `CrateB` so nothing sits on the opened crate; raised and pushed back `CacheLidOpen` so its lower edge sits on `CrateA`'s back top edge with zero overlap; added non-solid primitive shut lid (`CacheLidShut`) and opened group (`CacheOpened`: propped lid, warm amber liner `MoonLook.WINDOW_GLOW`, unlatched padlock on deck `MoonLook.DARK_METAL`) using `MoonLook` palette constants only; hid `CacheTrim`'s glowing lock block together with `CachePadlock` when open, toggled on `deimos_cache_changed` and day rollover; toasted `"The crate is open. Something warm inside."` [PLACEHOLDER] on a `""` success reply. The terraform test pod stays a sign.
- **Protocol:** `CoopSession.PROTOCOL` bumped 42 to 43 once for the new command (`open_cache`) and synced field (`deimos_cache`).
- **Left out:** the terraform test pod and The Test Pod story quest (open design question), Deimos low gravity, Deimos deep, and dome tanks for the new species.

## Low gravity on Phobos and Deimos (2026-11-28, feat/low-gravity)

On foot at the Phobos hub, the Deimos hub and the Phobos service tunnel the walker has the moon's low gravity (docs/design/zones.md section 2 and the hazard table). Pure numbers are in `MoonGravity`; `PhobosWalker` uses them. Every number is a [PLACEHOLDER].

- **Numbers:** fall Phobos 1.6 m/s2, Deimos 2.0 (the farm's 9.8 is unchanged). Walk speed Phobos 4.0 m/s (the farm's), Deimos 3.4 ("as Phobos, slower"). Hop (body lift per step, a look only, the collider never moves) 0.12 m every 0.5 s on Phobos, 0.14 m every 0.65 s on Deimos. Jump 2.0 m/s up on Phobos (2.5 s in the air, about 10 m at a run), 2.2 m/s on Deimos (2.2 s, about 7.5 m).
- **Jump key:** reuses `rover_till` (Space, the pad's right-stick press): a rover verb that has no meaning on foot on a moon. Added to the controls guide under ON FOOT.
- **Overshoot:** in the air the sideways velocity keeps its momentum and turns toward the keys by at most 1.5 m/s per second (`AIR_STEER_MPS2`), so a run-and-jump lands past the mark. At the deck's edge (`EDGE_M`) the sideways speed is zeroed so a jump does not press on; walls stop it as before (`move_and_slide`).
- **Tether:** every player has one, no purchase. New action `moon_tether` (T, pad D-pad left, which the farm's next-seed verb also uses, and T is open_robots on the farm; none of them meets the moon screens). On: no jump, flat steps (it does not shorten them), full steering once on the floor (switched on mid-air it waits for the landing). The jump and the toggle are ignored while another panel (Skills, Quests, Co-op) is open. A static flag that lasts while the game runs; not saved, not sent. The hub hint (`hub_low_gravity`, with `hub_tether_on` and `hub_tether_off`) names the jump key, the tether key and its state.
- **Co-op:** unchanged. The moon walker is still local to this screen and not sent to the farm; nothing here is host-run because nothing is decided. No new command, no synced or saved field, no `CoopSession.PROTOCOL` change.
- **Low solids:** a jump can land on low solids (console, crates, shuttle wings); accepted [PLACEHOLDER].
- **Not done / open:** a tether bought from Bram (shared wallet, saved) instead of a free toggle; a dropped item floating off a step (the hazard table's [ASSUMPTION], no items are dropped on foot yet); a time cost for the long jump; whether the tunnel should hop at all (it does, as Phobos); the real 1/1700 pull.
- **Tests:** `tests/test_low_gravity.gd`.

## 2026-11-28: The lab sitter for several days (feat/sitter-days)

Ryan's slice 22: the lab sitter can be booked for 1 to 3 days in a row. Pays the "Out of scope: paying someone for several days" line of the 2026-11-26 entry.

- **Booking:** `book_lab_sitter(for_day, days, player_id)`. `days` is 1 to `LabSitter.max_days()` (3 [PLACEHOLDER], `data/economy.json` `lab_sitter.max_days`). She still starts the next day only. The fee is 40 CR [PLACEHOLDER] a day, all taken once at booking from the shared wallet; refused if short (the refusal names the total), if the days are out of range, if she is already booked (cancel first), or away from the dome. **No discount for a longer run [PLACEHOLDER]**: three days is 120 CR.
- **State:** `lab_sitter` is now `{ day, days, paid, watered, spools }`: the first day, how many days, the credits paid for each day (0 for a free reward day), and the running counts. An old save's `{ day, watered, spools }` still loads and means one day with nothing known to be paid (`LabSitter.day_count` and `paid_each` default to 1 and 0). She tends at 06:00 on each booked day. At 06:00 after the last day she does a last round, the one Dispatch line names the days ("days 4-6"), and the booking clears, so past days are pruned there (a booking slept past also closes at the next morning).
- **Cancel:** `cancel_lab_sitter(player_id)`, host-run, from the console in the dome. It ends the days that have not started (a day starts at its 06:00) and refunds `paid` for each of them to the shared wallet, in full [PLACEHOLDER]. A day already worked is never refunded: the booking is cut to the worked days and still reports. Her last day under way, or no booking, is refused with a reason. A free reward day refunds no credits, and the reward is not given back.
- **Reward day:** the `lab_sitter` one-use reward is still one free day. It is used only for a 1-day booking, never stretched over several days, and cannot stack onto a booked day (the "already booked" refusal comes first). Two or three days are always paid in credits and keep the reward.
- **Console and phone:** the console row has a day picker (1 to 3), shows the days and the total ("days 4-6, 120 CR in all"), and a Cancel button while any day has not started. The booking line on the phone says "Sitter booked: days 4-6" (or "day 4").
- **Sync:** `lab_sitter` is the same synced variable, so guests and late joiners get the days with no new field. **`CoopSession.PROTOCOL` 45 to 47**: `book_lab_sitter` takes a new argument and `cancel_lab_sitter` is a new command. PR 275 (Phobos deep) takes 46 and lands first, so this one skips to 47 and the pins in the tests (`PROTOCOL != 45`) say 47.
- **[PLACEHOLDER]:** the 3-day most, the 40 CR a day, no discount, full refund on cancel, and every new word in `lab_sitter` (days, total, cancel, refund, bad days).
- **Tests:** `tests/test_sitter_days.gd`; `tests/test_lab_sitter.gd` moved to the new booking shape.

## Deimos deep stores (depth 1 under the Deimos hub) (2026-11-28, feat/deimos-deep)

Built Deimos depth 1 ("Deep stores", `docs/design/zones.md` §2, §5, §13 step 17, slice 24), modelled on Phobos depth 1 (`feat/phobos-deep`). Every number, size, colour assignment, and line of text is a [PLACEHOLDER].

- **Hub hatch (`scripts/world/deimos_hub.gd`):** Placed at `DEEP_HATCH_AT = (15, 0, 6)` [PLACEHOLDER], clear of the camp `(6, 0, 8)`, cache `(10, 0, -8)`, pod `(16, 0, -2.5)`, console, board, and shuttle pad `(-14, 0, 1)`. Built from boxes and a collar drum using `MoonLook` palette constants (zero `StaticBody3D`, one layer-8 `Clickable` `DeepHatch`). Climbing back up sets `DeimosHub.arrive_at_deep_hatch = true` and places the walker at `DEEP_HATCH_AT + (-2, 0, 0)`. `RegolithScatter` keeps clear of both spots. `test_moon_hubs_look.gd` and `test_moon_hubs_look2.gd` updated for the 6th `Area3D` (17th `CollisionShape3D`) on DeimosHub.
- **Layout (`scripts/world/deimos_depth.gd`, `scripts/world/deimos_deep.gd`, `scenes/deimos_deep.tscn`):** A 15 × 12 grid at 3.0 m per cell (wall height 3.2 m) [PLACEHOLDER]: a fixed south-centre hatch room (`Rect2i(5, 8, 5, 3)`) with hatch up, walker start, and wipe stop; a central trunk (`Rect2i(6, 4, 3, 5)`); and three 4 × 3 store bays (`(1, 3)`, `(5, 1)`, `(10, 3)`) filled from four hand-made pieces and hash-shifted passages via `ZoneDepth.stream` / `ZoneDepth.draw` (pure integer hash of farm seed, `"deimos"`, depth 1, and day; reseeded at 06:00; always 100 % reachable). Built from boxes and drums with `MoonLook` palette constants only, at most 2 `OmniLight3D` lamps, on foot with `PhobosWalker` (`moon = Shuttle.DEIMOS`) and Deimos low gravity.
- **Crates & proof:** 2 to 4 crates per day [PLACEHOLDER] (`lost_standard` 32 CR, `station_stock` 24 CR [PLACEHOLDER]). Every day has at least one locked crate and at least one unlocked crate (up to two locked crates when 3+ spawn); locked crates carry a +12 CR bonus [PLACEHOLDER] and require Kestrel's proof (`GameState.has_kestrel_proof(who)` from `a_quiet_crate`, reusing existing quest state rather than a separate daily manifest terminal).
- **Wrong labels:** On 1 day in 2 (`MISLABEL_MOD = 2`) [PLACEHOLDER], one crate is mislabelled and pays 50 % (`MISLABELED_PAY_PCT = 50`) [PLACEHOLDER] of its labelled value. Hover hints and props never spoil the wrong label; it is revealed only in the toast after `open_deimos_crate` succeeds.
- **Deck presence & dust:** Host-side `NOT_SAVED` flags `_on_deimos_deck` and `_deimos_wiped` on `GameState`, set by `enter_deimos_deep`, cleared by `leave_deimos_deep`, `forget_place`, `_on_day_started`, `_return_traveller`, and `farm_from_dict`. Dust ("as Phobos, slower") cuts crate pay by 15 % (`DUST_CUT_PCT = 15`) [PLACEHOLDER] until cleared at the wipe stop (`wipe_deimos_dust`). Leaving up the hatch fires `leave_deimos_deep` without waiting and is never blocked.
- **Co-op, save & protocol:** `open_deimos_crate`, `enter_deimos_deep`, `leave_deimos_deep`, and `wipe_deimos_dust` are host-run (`FarmCommands.ACTIONS` and `ON_A_MOON`, player id from connection). `deimos_crates_opened` (`{ "day", "ids" }` or `{}`) is in `SAVED_LATER`, pruned to today on save/load, validated by `DeimosDepth.opened_problem`, and synced via `deimos_crates_changed` (`FarmSync.SHOWN_BY`). `CoopSession.PROTOCOL` bumped 46 -> 48 (47 was taken by the sitter days) and all protocol test pins updated.
- **[PLACEHOLDER]:** `DEEP_HATCH_AT`, grid `15 × 12` / `3.0 m` / `3.2 m` wall height / `6.0 m` reach, room sizes/pieces, `2..4` crates, `32 CR` / `24 CR` / `+12 CR` locked bonus, `1` in `2` mislabel odds and `50 %` mislabelled payout, `15 %` dust cut, all HUD/toast/refusal/hint strings, and primitive box/drum dimensions.
- **Tests:** `tests/test_deimos_deep.gd`.

## 2026-11-28: The second OIRM contract (feat/second-contract)

Slice 28: the second OIRM contract at lab level 35 (`docs/design/quests_levels_story.md` §3.4, §5.7, step 9).

- **Data-only lab quest (§5.7):** added `second_contract` to `data/quests.json` (`kind: "lab"`, `giver: "oirm"`, `scope: "farm"`) and flipped the `second_contract` row in `data/skills.json` `lab_gates` (level 35, `beat: true`) to `built: true` with `needs: "the first contract complete"`. No new code in `GameState.gd` or `QuestEngine.gd`.
- **Offer rule:** gated on `lab_gate: "second_contract"` (lab level 35) and `offer: state_is contract_state in ["complete", "fulfilled"]`. Because `QuestEngine.update()` only offers on morning/load looks (`offers = true`), it is never offered mid-day after a command, never below level 35, and never before the first contract is complete or fulfilled (fulfilled includes buying the HB-700 from Kestrel during the first contract, which also ends it). An old save past level 35 with the first contract complete or fulfilled gets it offered on the next morning and nothing pays twice.
- **Ask [chosen, PLACEHOLDER]:** 8 traceable, on-time calibrations by a player's own hand (`count` on `cal_log` with `where: { traceable: true, on_time: true, interval_evidence: true, not_performed_by: "Manager", programmed_by: "" }`, `at_least: 8`). Chosen over a mix with an Accredited job because Accredited jobs do not open until lab level 45 and `job_log` does not carry tier/band metadata. Using `interval_evidence: true` is stricter than the first contract's rule: a calibration counts only when the unit had run at least half its interval since its last calibration of any kind (so a traceable calibration right after an untraceable one does not count), and calibrating a standard counts too. Unlike the first contract, a late or untraceable calibration simply does not count rather than resetting progress.
- **Reward [chosen, PLACEHOLDER]:** 900 lab XP and 400 CR to the shared wallet (matching §5.1 lab quest rewards and `paperwork_from_orbit`, opening no tier early). OIRM offer and done phone lines live in `data/dialogue_dispatches.json` under `npcs/oirm/quests/second_contract_offer` and `second_contract_done` [PLACEHOLDER].
- **Phone, quest log, co-op, save:** `QuestEngine` posts `"QUEST The Second Contract: n of 8."` as progress grows, and `QuestLog` shows `"n of 8"` from `quest_state.shown`, which already syncs to guests and late joiners and saves in `SAVED_FIELDS`. No new command, no new synced field, **`CoopSession.PROTOCOL` stays 48**.
- **[PLACEHOLDER]:** the lab level 35 gate, the count of 8 calibrations, the 900 lab XP and 400 CR rewards, and the OIRM offer/done phone lines.
- **Known limit [question for Ryan]:** a farm that bought the HB-700 before the first contract was offered never gets the first contract (`_offer_first_contract` skips an owned standard), so `contract_state` stays `""` and the second contract is never offered. Left as is for now (`tests/test_kestrel.gd` expects `""`); one fix would be to set `contract_state` to `"fulfilled"` in that case.
- **Tests:** `tests/test_second_contract.gd`.

## 2026-11-28: The relay dish and the Gossamer link (feat/relay-dish)

Slice 29: the relay dish lab gate (level 48) and The Gossamer Link lab quest (`docs/design/quests_levels_story.md` §3.4, §5.7, step 9; `docs/story/story.md` §3 Act III, §7).

- **Gate (`data/skills.json`):** flipped the `relay_dish` row in `lab_gates` (level 48 [PLACEHOLDER], `beat: true`) to `built: true` with `needs: "Orbital Silk-Spinner reticle silk"`.
- **Lab quest (`data/quests.json`, `scripts/quests/quest_engine.gd`):** added `gossamer_link` (`kind: "lab"`, `giver: "odalys"`, `scope: "farm"`, `gates: { "lab_gate": "relay_dish" }`, `offer: { "when": "always" }`), offered in the morning once lab level 48 is reached.
  - Step 1 (`seat_silk`): added the smallest new `QuestEngine` check, `relay_spool` (validating `species` in `data_problem`, reading `GameState.has_relay_spool(species_id)`), which holds only while `relay_slotted and not slotted_spool_damaged and slotted_spool_species == species_id` (`"orbital_silk_spinner"`). None of the existing checks (`flag`, `counter`, `stat_at_least`, `count`) inspect both the seated species and its undamaged state. Step 1 records the seat once (it stays done in `steps_done` even if the spool is later removed or damaged); the Gossamer link effect itself requires a whole Silk-Spinner spool to stay seated.
  - Step 2 (`calibrate_dish`): `count` on `cal_log` with `where: { "instrument_id": "relay_dish_azimuth", "traceable": true, "on_time": true }`, `at_least: 1` [PLACEHOLDER], counting only calibrations after the quest was offered (and after step 1 opens step 2).
  - Rewards [PLACEHOLDER]: 1000 lab XP and 500 CR to the shared wallet (no quest points); Odalys offer and done phone lines in `data/dialogue_dispatches.json` under `npcs/odalys/quests/gossamer_link_offer` and `gossamer_link_done` [PLACEHOLDER].
- **Link effect and status (`scripts/autoload/GameState.gd`, `scripts/ui/field_phone_hud.gd`, `scripts/main_farm.gd`, `scripts/basalt_tunnels.gd`, `scripts/dome/dome_interior.gd`):** derived entirely from `quest_state` (`QuestEngine.is_done(self, "gossamer_link")`) plus the existing relay fields (`relay_slotted`, `slotted_spool_species`, `slotted_spool_damaged`) with no new saved or synced field.
  - While `gossamer_link` is done AND a whole `orbital_silk_spinner` spool is seated (`gossamer_link_up()`), `get_relay_lag_multiplier()` stacks an extra 20 % cut [PLACEHOLDER] multiplicatively (`* 0.80`, clamped to `[0.0, 1.0]`). Before the quest is done, all existing relay lag multipliers are unchanged.
  - If the spool is swapped out or damaged, the extra cut stops and `gossamer_status_text()` reports `"Gossamer link: stuttering"` (amber on the field phone via `gossamer_up: bool`); when a whole Silk-Spinner spool is seated again, the cut returns and status reads `"Gossamer link: up"` (teal).
  - **Swap rule:** `_wants_gossamer_spool()` allows seating a whole `orbital_silk_spinner` spool from stock only while `gossamer_link` is open (offered, not done) and its `seat_silk` step is not done yet. Otherwise, `can_slot_spool()` and `_is_taken_before()` compare the resulting relay lag multiplier via `_lag_mult_for(species, damaged)` (which includes the Gossamer 20 % cut once `gossamer_link` is done) and allow a whole-for-whole swap only when the resulting multiplier is strictly lower. Before the quest is offered the old rule is unchanged; once done, Silk-Spinner (0.32) beats Curlyhair (0.38) and loses only to Cobalt Sentinel (0.30), so swaps are strictly monotonic and cannot loop.
- **Left out:** the Loom / multi-rover remote control panel (`story.md` §3: "From the control panel you run rovers and benches you aren't standing at") is not built in this slice.
- **Co-op, save & protocol:** host-run; guests and late joiners see progress, the lag cut, and the phone status through `quest_state` and the existing relay fields in the farm snapshot. Old saves past level 48 load cleanly and receive the offer next morning; nothing pays twice. No new command, no new saved field, no new synced field: **`CoopSession.PROTOCOL` stays 48**.
- **[PLACEHOLDER]:** lab level 48 gate, calibration count of 1, 1000 lab XP and 500 CR rewards, 20 % extra multiplicative lag cut, Odalys offer/done lines, and `"Gossamer link: up"` / `"Gossamer link: stuttering"` status wording.
- **Tests:** `tests/test_relay_dish.gd` (and `"relay_spool"` added to `known` in `tests/test_quests.gd`).

## The terraform test pod and The Test Pod (2026-11-28, feat/test-pod)

The last moon-tarantula hook: a sealed, heated test pod under the polar ice gives the Rime Carapace Spinner.

- **Where:** the Ice Caves hub (not depth 1), cell (5, 12), the west corner of the big room, clear of the hatch, crate, sign, camp, the frozen probe and the drill rack [PLACEHOLDER]. Built from primitives and existing `IceLook` palette constants (steel skids, hull cylinder with two sphere ends, frost cap, port frame, glacier-cyan port, heater-glow strip, a small light and a "TEST POD" label); no collision, no art files [PLACEHOLDER dimensions and look].
- **Inspect line:** "A sealed terraform trial pod, still warm and wet inside. A panel says one opening a day." [PLACEHOLDER]. Opening toast: "The pod unseals with a breath of warm air." [PLACEHOLDER].
- **`open_test_pod`:** host-run, guest-gated, player id taken from the connection (`FarmCommands.PLAYER_ARGUMENTS`), in `FarmCommands.ACTIONS` and `BELOW_ONLY` (not `ON_A_MOON`), and refused unless that player is in the Ice Caves. It opens once a day for the whole farm [PLACEHOLDER]. If the farm does not hold the Spinner it is given through `catch_species` with the `enclosure_origins` entry "A heated terraform test pod under the polar ice" [PLACEHOLDER] and a phone post. If it is held, a one-time per-farm fallback of 30 CR [PLACEHOLDER] is paid, then the empty line "Empty but for a warm film of condensation." [PLACEHOLDER], as the Deimos cache does.
- **State:** `test_pod` (`{ day, opened, fallback_paid }` or `{}`), in `SAVED_LATER`, pruned to today on save and load, validated like the cache, synced by `test_pod_changed` (`FarmSync.SHOWN_BY`). Old saves without the key load clean. `CoopSession.PROTOCOL` bumped 48 -> 49 once; every test pin updated.
- **The Test Pod (story quest):** giver Kestrel, kind story, scope farm, zone `ice_caves`, 1 quest point [PLACEHOLDER], offered once the farm has reached the Ice Caves (`reached_ice_caves >= 1`). Quest and phone lines are [PLACEHOLDER], placed after `a_core_to_certify` in `data/quests.json` (so Vance's core quest stays first on the Ice Caves notice board) and under Kestrel's quests in `data/dialogue_dispatches.json`, away from the `feat/second-contract` spots.
- **Non-zone way (decision 10):** buying a standard from Kestrel. `buy_from_kestrel` bumps a per-player counter `test_pod:kestrel`; the quest step reads the wildcard `test_pod:*`, which also sums `test_pod:open`. Chosen because it needs no engine change and does not count Bram's purchases (unlike `buy_standard`). Ryan decides later whether to keep it.
- **Deimos hub sign:** `data/props.json` `deimos_test_pod` text now says it is an empty frame and that Kestrel says the working one is under the polar ice [PLACEHOLDER]. No Deimos code touched.
- **Tests:** `tests/test_test_pod.gd`.
- **Review follow-ups (feat/test-pod):** the Spinner joins `NO_DOME_TANK` (the dome has no tank for it yet, so it neither molts nor gives silk); `open_test_pod` also refuses below the hub ("The test pod is in the hub." [PLACEHOLDER]); the pod line says "Opened today." once used.
- **Question for Ryan (the non-zone way can close for good):** Kestrel sells only two standards, an owned standard cannot be bought again, and the quest counts from acceptance. A farm that bought both from Kestrel before reaching the Ice Caves therefore has no non-zone way left to finish The Test Pod; it must open the pod. Keep it, or pick another non-zone way?

## 2026-11-28: Late-level cosmetics and titles (feat/cosmetics)

Slice 35: late-level lab cosmetics (§3.4 rows 85, 92, 99), personal skill cosmetics (§4.2 rows 50, 75, 99), and total-level milestone titles (§4.3). Pure rules and palette lookups live in `scripts/player/cosmetics.gd` (`Cosmetics`).

- **Lab 85 — Robot paint and nameplates (`robot_paint`, `built: true`):** Host-run `GameState.set_robot_cosmetic(robot_id, paint_id, nameplate, player_id)` registered in `FarmCommands.ACTIONS`. Refused below lab level 85, on unknown robot/paint, or when a guest tries to spoof another player. Stored as optional `"paint"` and `"nameplate"` fields inside existing `GameState.robots[id]` (synced via `robots_changed`; old saves default to `""`). Nameplate is sanitized (strips C0/DEL/C1, `[`, bidi/zero-width marks) and capped at 12 characters. Shown on `RobotStand` (`scripts/world/robot_stand.gd`, primitive meshes beside Bram's bay with `ScopeTheme` paint colors and `Label3D` nameplate) and in `RobotsUI`.
- **Lab 92 — HALFWAY THERE plaque (`halfway_plaque`, `built: true`):** `CertificateWall` mounts a `HalfwayPlaque` (`BoxMesh` in `ScopeTheme.AMBER` + `Label3D` `"HALFWAY THERE"` + `Clickable`) above the board once `halfway_plaque` opens.
- **Lab 99 — Gold border and Odalys's mug (`gold_border`, `built: true`):** Added `ScopeTheme.GOLD` (`#D9A83B`). Every in-house bench certificate (`_issue_certificate` when `issuer == IN_HOUSE`), audit (`audit_log`), and farm lab quest (`quest_state`) issued after `gold_border` opens is stamped `gold_border: true` and rendered with `ScopeTheme.GOLD` on `CertificateWall` and `CalBenchUI` (pre-99, OIRM, and maker certificates keep their standard border). Once lab level reaches 99, `GameState._deliver_odalys_mug_if_due()` posts Odalys's phone line once (`odalys_mug_sent: bool` at the end of `SAVED_LATER`, polled by `dome_interior._show_mug_ring()` like `audit_grace_used`), pays nothing, and shows Odalys's ceramic mug prop on the dome bench at the `MugRing` spot (`dome_interior.gd`, primitives + `ScopeTheme` constants), disabling `MugRingInspect` while the mug is present.
- **Personal cosmetics (§4.2):**
  - **Any skill 50 — Lab coat color:** Host-run `GameState.set_lab_coat_color(color_id, player_id)` (`FarmCommands.ACTIONS`, `NO_WAKE`, `ON_A_MOON`, `CoopWalkers.ON_FOOT`), saved per player inside `player_loadouts[id]["coat_color"]` (preserved by `set_loadout`, old saves default `""`), shown on `WalkerModel` as an open-front `LabCoatColor` (back + side/front panels leaving a vertical chest stripe of the player's suit color visible) and selectable in `PickerUI`.
  - **Calibration 75 — Initials:** `GameState.calibrate()` stamps `cal_initials` (2-letter uppercase initials from character name or player id) on `cal_log` and in-house certificates only when the calibrating player (not a robot/Manager) has Calibration 75+; shown in `CalBenchUI`.
  - **Any skill 99 — Certificate title:** `_certify_on_bench()` stamps `cert_title` (`"<Skill> 99"`) on in-house certificates for players with any skill at 99 (`Cosmetics.skill_99_title` picks the first 99 skill in `skill_ids()` order); shown in `CalBenchUI`.
- **Total-level milestone titles (§4.3):** Highest reached milestone (50 Apprentice, 150 Technician, 300 Metrologist, 500 Principal, 693 In Spec) shown in `SkillsUI`, `CoopUI.players_text`, and `WalkerModel` floating co-op `NameTag` (`FarmWalkers`).
- **Protocol:** `CoopSession.PROTOCOL` bumped `52 -> 53` (51 was reserved but Olympus merged first at 52) for the two new host-run commands (`set_robot_cosmetic`, `set_lab_coat_color`) and `odalys_mug_sent`; all test protocol pins updated.
- **[PLACEHOLDER]:** `ScopeTheme.GOLD` (`#D9A83B`), 4 robot paint colors (`terra`, `teal`, `amber`, `slate` + stock), 12-char nameplate cap, 3 lab coat colors (`teal`, `amber`, `terra` + standard), `"<Skill> 99"` certificate title format, total-level milestone thresholds/names (`50/150/300/500/693`), Odalys's mug phone line and bench prop dimensions/text, `HalfwayPlaque` dimensions/hint, and `RobotStand` dimensions/spacing.
- **Tests:** `tests/test_cosmetics.gd`.

## 2026-11-28: grade XP, job bonus and grade on the certificate

### Ryan chose

- The bench grade also multiplies the calibration's XP, adds a bonus to a paid job, and is written on the calibration record and its certificate.

### What was built (agent's notes; every number is a [PLACEHOLDER])

- **XP by grade.** A scored bench calibration's XP, the player's own skill XP and the lab's, is times `MinigameScore.xp_factor(score)`: x1.0 Standard, x1.15 Good, x1.3 Fine, x1.5 Reference [PLACEHOLDER]. `MinigameScore.arm` also leaves the counted score on the sensor (`next_score`, not saved), and `GameState.calibrate` takes it back, as it does the operator factor, and passes the factor to `_xp_after_calibration`. A skip, a score under 60, and a manager's or a robot's calibration stay x1.0.
- **Job bonus.** `job_bonus` in each `GRADES` row (Reference 0.2, Fine 0.1, Good 0.0 [PLACEHOLDER]) and `MinigameScore.job_bonus(score)`. **Applied (2026-11-28, feat/job-grade-bonus):** Ryan chose the last calibration. `complete_job` reads the grade on the current certificate of the standard the job uses (`job_standard_grade`), which is there only when that standard's last calibration was a graded bench calibration. A certificate from OIRM has no grade, so the bonus stops when OIRM recalibrates it. The bonus is `roundi(offered × job_bonus_for_grade(grade))` added after the late and untraceable cuts. It is paid only on a traceable job, since an overdue standard's grade vouches for nothing [ASSUMPTION], and a late job still gets it. The row gets `grade` and `grade_bonus`, and the phone line says "(+N CR for a Fine standard)". Job XP is by the credits paid, so it includes the bonus [ASSUMPTION]. No protocol change: jobs are done on the host and job_log rows are not key-checked. Tests: `tests/test_job_grade_bonus.gd`.
- **The grade on the record.** A `cal_log` row gets `grade` ("Good", "Fine" or "Reference") only when the grade is Good or better, so a skipped or ungraded row is byte for byte what it was. A standard's in-house certificate copies it. `farm_dict_problem` refuses a `grade` that is not one of the three names, on a row and on a certificate. The bench shows "Grade: Fine" in the result, in the last-calibration line and on the standard's certificate line. `SaveGame.VERSION` stays; an old save with no key loads.
- **Protocol.** `CoopSession.PROTOCOL` is 55 (was 54): a build before this refuses a row with `grade`. Tests that pinned 54 now ask for 54 or more.
- **Tests:** `tests/test_grade_rewards.gd`.

## 2026-11-28: Animal gifts get the Agronomy price bonus (feat/gift-agronomy)

- **Ryan's answer:** wild animal gifts (eggs, cashmere, fur) get the same `lin_price` bonus as crops. `GameState.lin_pays` no longer skips gift entries: Lin pays the gift price times the seller's `skill_factor("lin_price")`, up to 10 % more at Agronomy 99 [PLACEHOLDER].
- **Unchanged:** a gift still gives no `sell_crop` XP and never counts in `crops_sold_in_spec`; collecting gifts still gives `collect_animal_gift` XP. The money goes to the shared wallet, as for crops.
- No new command or synced field, so `CoopSession.PROTOCOL` is unchanged. Test: `tests/test_wild_animals.gd` `test_gifts_get_the_sellers_agronomy_bonus`.

## 2026-11-28: Zone gate rows marked built

Checked the nine `built: false` zone/shuttle rows in `data/skills.json` -> `lab_gates` against the code and data that enforce or warn on them today:

- **Marked `built: true` (6 rows):**
  - `lava_tubes_warning` (5), `aquifer_hub` (8), `colony_mine_hub` (12), `ice_caves_hub` (18), `deimos_hub` (26): each hub scene exists (`ZoneData.is_playable`) and its level matches `ZoneData.band(zone)[0]` (`5, 8, 12, 18, 26`) used by `ZoneData.warning_text`. Hubs remain soft-warned only, never hard-gated by lab level (`ShuttleUI` / `Shuttle.trip_problem` does not currently show the `ZoneData.warning_text` soft warning for Deimos, though `ZoneData.band(&"deimos")[0]` and `ZoneData.warning_text(&"deimos", ...)` use 26).
  - `shuttle_license` (20): matches `Shuttle.license_level()` (`data/economy.json` `shuttle/license_level`: 20, checked by `Shuttle.trip_problem` / `Shuttle.expedition_problem`) and `shuttle_exam` in `data/quests.json` (`gates.lab_level`: 20).
- **Left `built: false` (3 of the 9, plus `larder` at 60):**
  - `ice_caves_cores` (35): `IceDepth` only has depth 1 (`MAX_DEPTH = 1`), `data/zones.json` `ice_caves` has no `deep_gate`, taking/sending ice cores (`_take_ice_core`, `send_ice_core`, `take_find`) has no level-35 check, and Vance's `a_core_to_certify` quest is gated at `lab_level: 12`.
  - `phobos_deep` (40): `PhobosDepth` (`MAX_DEPTH = 1`), `PhobosDeep`, `PhobosServiceTunnel`, and `GameState.enter_phobos_deep` do not check `lab_level()` or `lab_gate_open` at level 40 (`data/zones.json` `phobos` has no `deep_gate`; Station deck 1 opens with `shuttle_license` at 20).
  - `deimos_deep` (45): `DeimosDepth` (`MAX_DEPTH = 1`), `DeimosDeep`, `DeimosHub`, and `GameState.enter_deimos_deep` do not check `lab_level()` or `lab_gate_open` at level 45 (`data/zones.json` `deimos` has no `deep_gate`; Deep stores opens with `shuttle_license` at 20).
  - `larder` (60): not built yet.
- **Old saves & protocol:** `_keep_open_gates()` in `GameState.gd` never populates any of these zone/shuttle rows into `lab_gates_kept`, so loading an old save without `lab_gates_kept` cannot skip any real gate. No new saved field, no new command: `CoopSession.PROTOCOL` stays 55.
- **Tests:** Added `test_built_zone_rows_match_code_levels_and_only_unbuilt_remain` to `tests/test_lab_gates.gd` and updated `tests/test_zone_warning.gd` for the newly `built: true` hub/shuttle rows.

## 2026-11-28: Practice swing

- **Per-machine tracking:** `MinigameSettings.practiced(game_id)` and `mark_practiced(game_id)` store the practiced game IDs under `[minigames] practiced` in `player_settings.cfg` (not the farm save). Missing or wrong-typed values read as none practiced.
- **Text-only practice mode:** Every mini-game (`SetTheZero`, `HoldTheReading`, `BenchGame` subclasses `FixedPoints` and `PumpToPoints`, `WringTheBlocks`, `TorqueToSpec`, `ThreadTheSpool`) has `var practice: bool = false`. Shared helpers on `MinigameScore` (`practice_title`, `practice_hint`, `practice_result`) prefix the title with `"PRACTICE: "`, explain in the hint that the practice round has no score, and show the grade followed by `"(practice, no score)"` at the result; motion, timing, and the emitted score are unchanged.
- **Call sites:** Before the real round in `CalBenchUI._play_bench_game` (zero, hold, fixed, pump) and `MainFarm._play_farm_minigame` (spool, wring, torque), an unpracticed game runs once with `practice = true`, discards the practice score (including skips), marks the game practiced, and immediately runs the real round with a fresh motion seed (`hash([motion_seed, 1])`). Skipping practice skips only practice; closing the bench, leaving the tree, or leaving Bram's bay during practice aborts cleanly without calibrating or servicing. When `MinigameSettings.mode()` is `OFF`, neither practice nor the real round opens.
- **Protocol & saves:** No new saved farm field and no new command; `CoopSession.PROTOCOL` stays 55. Guests practice locally on their own machine.
- **Tests:** `tests/test_practice_swing.gd` (plus updated `tests/test_bench_games.gd`).

## 2026-11-28: Quest log pin and rewards

- **Local-only pin (`QuestPin`):** `scripts/quests/quest_pin.gd` stores at most one pinned quest ID per `GameState.world_seed` in `user://quests_pin.cfg` (same pattern as `QuestSeen`, with `reset()`, `add_listener`/`remove_listener`, and garbage/non-string values reading as `""`). Never saved in the farm and never sent over the network, so `CoopSession.PROTOCOL` stays 55 and `SaveGame.VERSION` stays 1.
- **QuestsUI (`scripts/ui/quests_ui.gd`):** Adds a dim hint line (`[PLACEHOLDER]`, `"Press %s on a quest to pin it."` via `Controls.key_label(&"ui_accept")`) at the top of the list, moves the pinned open quest first with a teal `PINNED` chip (`PinTag`), toggles pin on `ui_accept` on a focused card or left-click while keeping focus restoration working across rebuilds, sets `SCROLL_MODE_SHOW_ALWAYS` with a minimal teal `VScrollBar` style in `ScopeTheme`, and appends `"  -  <reward>"` to `DONE` lines when non-empty.
- **FieldPhoneHUD (`scripts/ui/field_phone_hud.gd`):** Adds a label under the clock row (`PinnedQuestLabel`, matching `CredibilityLabel`) showing `"PINNED: <title> - <step_text>"` for a pinned open quest. Refreshes on `GameState.quests_changed`, `credibility_changed`, `farm_loaded`, and `QuestPin` changes; hides when nothing is pinned or the pinned quest is not in `OPEN` (done or another farm), without auto-unpinning a done quest.
- **Rewards (`QuestLog.reward_text`):** Pure formatter in `scripts/quests/quest_log.gd` populating `"reward"` on done rows (`""` on open rows) for `credits`, `lab_xp`, `xp_<skill>` (using `skills` `display_name`), `quest_points`, `keepsake`, `one_use` (`"a one-use token"` [PLACEHOLDER]), and `xp_certificate` (`"a certificate"` [PLACEHOLDER]), ignoring `"phone"` and unknown keys.
- **Tests:** `tests/test_quest_log_pin.gd` (and updated `tests/test_quest_log.gd` for the new `"reward"` key).

## 2026-11-28: Spinner dome tank

- **Position (`scenes/dome_interior.tscn`):** `SpinnerStand` at `(3.8, 0.3, 2)` and `%SpinnerTank` (`species_id = "rime_carapace_spinner"`) at `(3.55, 0.6, 2)`, mirroring `SentinelStand` / `%SentinelTank` across the dome floor, clear of `RightBench`, `EnvChamberCartModel`, `LabFloor`, and the center walk area. Wired `_spinner_tank.spool_pickup` in `scripts/dome/dome_interior.gd` to `collect_enclosure_spool`.
- **Look:** Reuses `res://assets/voxels/terrarium.glb` at `model_scale = 0.05` (the half-size terrarium model used by `RedkneeTank` and `BrazilianBlackTank`) and `Tarantula/Rig` (`scripts/world/tarantula_rig.gd`). `TarantulaRig` has no `visual_hook` or species tint property, so the rig keeps its default look (note: `Terrarium._ready()` also attaches `RareSpiderLook.build("rime_carapace_spinner")` because `rime_carapace_spinner` is in `RareSpiderLook.IDS`). Added `Inspect` Area3D with `prop_id = "spinner_tank"` and entry in `data/props.json`.
- **Molt, sitter, robots, and old saves (`scripts/autoload/GameState.gd`):** Removed `&"rime_carapace_spinner"` from `NO_DOME_TANK`. Enclosures store `{ molt_progress, molt_stage, exuvia_until_day }` with no wall-clock timestamp and tick only on live `GameClock.clock_ran` deltas, so old saves that caught the Spinner while it was in `NO_DOME_TANK` load with `molt_progress == 0.0` and start molting normally from load without owing retroactive molts. Robots only collect from the main terrarium (`is_spool_ready()`), not enclosures, so no robot change was needed. No new saved field or command; `CoopSession.PROTOCOL` stays `55`.
- **[PLACEHOLDER]:** Stand/tank coordinates `(3.8, 0.3, 2)` / `(3.55, 0.6, 2)`, `spinner_tank` inspect text in `data/props.json`, and `TarantulaRig` default look without frost tint.
- **Tests:** `tests/test_spinner_tank.gd` (and updated `tests/test_test_pod.gd`).

## 2026-11-28: Mini-game watching

- **State (`scripts/autoload/CoopWatch.gd`, autoload next to `CoopWalkers`):** `entries`, player -> `[game_id, place, meter 0..1, grade text or "", practice]`. Never saved, no `FarmCommands` command, never touches a score or XP. Each game gets a read-only `watch_meter() -> float` (needle position for Set the Zero, hold progress, points done for Fixed Points and Pump to Points, how far down the spool, nuts done, joints done). `CoopWatch.begin(game, game_id)` is called right after `play` in `CalBenchUI._play_bench_game` and `MainFarm._play_farm_minigame`. On `finished(score)` the entry becomes the grade (`MinigameScore.grade_name(score).to_upper()`, or `skipped`) and clears after `CLEAR_MS`.
- **Messages (`CoopSession.PROTOCOL` 55 -> 56):** `WATCH` (guest -> host, `[WATCH, entry]`) and `WATCHERS` (host -> every guest, `[WATCHERS, {player: entry}]`), appended after `RECALL`. A clear is an entry whose game id is `""`. The host takes `WATCH` reliable or not (a grade goes reliably), checks `CoopWatch.is_shape`, then `is_sane` (game id one of the seven, place one of four, finite meter, grade within `MAX_TEXT`), clamps the meter to 0..1, and uses the link's player as the id, so a guest cannot speak for another player; an id the host does not have is refused through `note_refusal`. A leaving player (`player_left`), a player not in `players` and a guest silent for `SILENT_MS` are dropped. A guest ignores the host's word about its own entry.
- **Rates:** a changed meter goes at most every `MOVING_MS` (100 ms, ten a second), a still one every `STILL_MS` (1 s). The meter moves in 1/16 steps. Grades and clears go reliably and at once. Alone, or a host with nobody else, nothing is sent, and nothing is sent when there is nothing to say.
- **Display (`scripts/world/watch_board.gd`):** a pooled billboard `Label3D` per other player (own entry never shown), text `SAM  [####----]` while playing, `SAM  FINE` when graded, rebuilt only when the text changes, fading over the last `FADE_MS` of the grade. Teal while playing, gold for a grade, muted for `skipped` (Scope colours), black outline, drawn over what is in front. Places: `cal_bench` over `%BenchClick` in the dome (Thread the Spool is `relay` over `SatelliteRelay`, Wring is `rover` over `%Rover`, Torque is `bram_bay` over `%BramBay`, on the farm). A place with no node on the viewer's screen shows nothing. Labels sit above the node, clear of the verb prompt, which is on the 2D HUD.
- **Practice choice:** a practice round is shown to watchers, marked `practice` after the bar, but never gets a grade and its entry goes the moment the round ends.
- **[PLACEHOLDER]:** `MOVING_MS` 100, `STILL_MS` 1000, `CLEAR_MS` 4000, `SILENT_MS` 5000, `FADE_MS` 1000, label heights (bench 0.9 m, rover 3 m, Bram bay 4 m, relay 6 m), pixel sizes (dome 0.004, farm 0.012), the 8-cell `#`/`-` bar (plain ASCII, so no font has to carry block glyphs).
- **Tests:** `tests/test_coop_watch.gd`. Tests that pinned `PROTOCOL == 55` now say 56.

## 2026-11-28: WATER card gauge gate

- **Data (`data/robots.json`):** added `{ "id": "water", "skill_gate": { "robotics": 1 }, "required_standard": "reference_gauge" }` to `jobs`, and documented `required_standard` in `_note` [PLACEHOLDER: ownership of the gauge only, not its tolerance].
- **Gate (`GameState.gd`):** `robot_job_gate(job, player_id)` now also checks `required_standard` against `owned_standards` and returns `"The WATER card needs a <display_name> to check the tank."` [PLACEHOLDER] when missing. `add_robot_card` calls `robot_job_gate(JOB_WATER, player_id)` so both local calls and host-executed guest `add_robot_card` commands enforce it.
- **Old saves:** the gate is checked only when adding a card; a robot that already has a WATER card keeps it and keeps running it without a reference gauge.
- **UI (`scripts/ui/robots_ui.gd`):** `_add_card_rows` checks `GameState.robot_job_gate(GameState.JOB_WATER)` and shows the problem text in place of the WATER card buttons when blocked, matching `COLLECT SPOOL` and `CALIBRATE`.
- **Protocol & saves:** no new command or saved field; `CoopSession.PROTOCOL` stays 55.
- **Tests & docs:** added `tests/test_water_card_gate.gd`, updated `docs/design/zones.md` and `docs/design/equipment_skills_robots.md` §3.5.

## 2026-11-28: Mini-game helper

- **Helper rule (`scripts/minigames/minigame_helper.gd`, `MinigameHelper.pick_helper`):** decided once when a real round starts (nothing per frame; alone / no active session with 2+ players never has a helper). A candidate must be another player in `CoopSession.players`, in the same scene as the game's `CoopWatch` place (`dome` for `cal_bench`, `farm` for `relay`, `rover`, `bram_bay`), and not currently playing a mini-game themselves (active `CoopWatch.entries` entry with no grade yet; a lingering grade means their round is over). In the dome (a click room with no walking), same-scene is enough. On the farm, their last known position (on foot via `CoopWalkers.spot`, or in the farm rover via `CoopRovers.place` when the rover is on the farm and known) must be within `HELP_RADIUS = 4.0` m [PLACEHOLDER] of the place node; an unknown position does not count. At most one helper counts: on the farm the nearest candidate to the place node (exact distance ties broken by smallest player id), and in the dome the smallest player id.
- **Widening & hint (`MinigameHelper.sweet_factor`, `MinigameHelper.with_hint`):** all seven mini-games (`SetTheZero`, `HoldTheReading`, `FixedPoints`, `PumpToPoints` via `BenchGame`, `WringTheBlocks`, `TorqueToSpec`, `ThreadTheSpool`) read a `helper_name` field set before `play(...)` through one shared path, multiplying difficulty's sweet-spot / band / tolerance factor by `1.0 + HELP_WIDENING` (`0.15` [PLACEHOLDER]) on top of skill and difficulty. During a helped real round the hint line prefixes `"<NAME> holds the standard steady."` (using `CoopUI.player_name`). The helper's own screen uses existing `WatchBoard` output with no extra per-frame work.
- **Practice choice:** practice rounds do not use a helper (no widening, no helper hint, no command helper id), keeping practice un-scored and solo.
- **Host check & XP share (`FarmCommands`, `MinigameHelper.host_allows`, `MinigameHelper.award_helper_xp`):** scored mini-game commands (`calibrate_at_bench`, `slot_spool_into_relay`, `service_wheels`, and `build_block_stack`) accept an optional trailing `helper_id: String` (`""` when none; existing calls without it stay valid). When a real round's score is accepted by the host (`!= SKIPPED`), the host re-checks `helper_id` against its own view (`CoopSession.players`, `GameState.place_of`, `CoopWatch.entries`, and on the farm `CoopWalkers`/`CoopRovers` within `HELP_RADIUS + HOST_SLACK` = `6.0` m [PLACEHOLDER]). If valid, the helper receives `floor(gained * HELPER_SHARE)` (`0.25` [PLACEHOLDER]) of every personal skill XP the player earned during that round, in the same skill, via `GameState.give_skill_xp`. The player's XP and `lab_xp` are unchanged. A refused helper (or any solo call) is ignored and the round still counts for the player.
- **Protocol & saves:** `CoopSession.PROTOCOL` bumped `56 -> 57` because the command argument shapes gained the optional `helper_id` string. No new saved field (`SaveGame.VERSION` unchanged; old saves unaffected).
- **[PLACEHOLDER]:** `HELP_RADIUS = 4.0` m, `HOST_SLACK = 2.0` m, `HELP_WIDENING = 0.15`, `HELPER_SHARE = 0.25`.
- **Tests:** `tests/test_minigame_helper.gd` (plus existing tests that pinned protocol 56 updated to 57).

## 2026-11-28: Host-acknowledged airlock arrivals

Fixes the PR 198 known limit on unacknowledged guest airlock arrivals (lent-rover 02:00 recall race, field-rover `leave_zone` release race, and depth-1 dome-console `RE_PARK` race).

- **Host command (`GameState.use_airlock`, registered in `FarmCommands.ACTIONS`):** Takes `place: String` (`player_id` supplied by `FarmCommands` from the link). Rejects unknown places, moons (`Shuttle.text("by_shuttle_text")`), leaving a moon (`Shuttle.text("home_by_console_text")`), closed hours into a zone (`TunnelRecall.text("closed_text")`), and a zone where no rover is live (`rover_zone != place`, `AIRLOCK_NO_ROVER`). On accept, records `_in_transit[who] = [place, rover_depth]` (0 for farm/dome) immediately before replying (and before `CoopSession` sends the farm snapshot ahead of the answer). Runs without the quest look, matching `report_place`.
- **In-transit accounting (`GameState._in_transit`, `NOT_SAVED`):** No save format change (`SaveGame.VERSION` unchanged). `_places_in`, `_guests_below`, `_host_below`, and `_carry_out_due` consult `_in_transit` ahead of `player_places`, so a guest fading into a zone counts as present at the rover's depth for zone-empty checks (`_nobody_on_the_trip`, `leave_zone`), the 02:00 recall (`_tick_recall`, `rescue_from_tunnels`, `bring_rover_home`), and dome-console `FastTravel.arrival_plan` (`JOIN` instead of `RE_PARK`), while a guest fading out of a zone to the dome is not recalled during the fade.
- **Cleanup:** `_in_transit` clears on arrival report (`report_place`, which also marks `_trip_players[player_id] = true` on zone arrival), on `player_left` (`forget_place`, which also brings/releases the rover if the dropping in-transit guest was the last one heading to `rover_zone`), on `clear_other_places`, on `farm_loaded` (`farm_from_dict`), on day change (`_on_day_started`), and on explicit host-run moves (`rescue_from_tunnels`, `leave_zone`, `fast_travel`, `_move_rover`, `book_shuttle`, `_return_traveller`).
- **Client flow (`ZonePresence.request_airlock`, `SceneSwitcher.airlock_to`):** Airlock and unacknowledged swap call sites (`SceneSwitcher.toggle_farm_dome`, `dome_interior` airlock click, `main_farm` dome button and away-rover join, `basalt_tunnels` dome button and away-rover exit) call `SceneSwitcher.airlock_to`. Solo/host acks synchronously via `ZonePresence.request_airlock_sync` with unchanged behaviour. A guest awaits the host reply (bounded by `ZonePresence.AIRLOCK_TIMEOUT_S = 5.0` s [PLACEHOLDER]; on timeout `FarmCommands.cancel_wait()` releases `_waiting` using `_waiting_id` so a late answer cannot clobber a newer wait), holds the dome via `SceneSwitcher.trip_holds_dome` while pending, and only fades/swaps on `""`; any refusal or timeout leaves the guest where they were and emits a local phone line (`"AIRLOCK: " + problem`).
- **Protocol:** `CoopSession.PROTOCOL` bumped `57 -> 58` for the new `use_airlock` command; all test protocol pins updated.
- **[PLACEHOLDER]:** `ZonePresence.AIRLOCK_TIMEOUT_S = 5.0` s and `GameState.AIRLOCK_NO_ROVER` (`"The rover is not in that zone."`).
- **Tests:** `tests/test_airlock_ack.gd` (all three races, refusals, timeout, solo/host sync path, cleanup on report/`player_left`/`farm_loaded`/day change, and ENet loopback).
- **Timeout re-report (review fix):** on a timed-out airlock request the guest forgets what the host acknowledged and re-reports its current scene, so a late host acceptance cannot leave the guest recorded in transit to a place they never went.
- **Behaviour change:** the dome airlock into a zone is now refused during the closed hours (02:00 to 06:00) like the tunnel mouth, for the host too.

## 2026-11-28: Guest 02:00 recall

Closes the remaining gaps on the 02:00 recall for guests across all rover zones, depths, and late fade-ins.

- **What already worked:** `_guests_below`, `_is_zone_place`, `_effective_place`, `ZonePresence.in_zone`, `bring_rover_home`/`_mouth_of`, `CoopSession.tell_recall`, and `CoopScenes._on_recalled` already covered guests in all six rover zones (`lava_tubes`, `flooded_aquifer`, `colony_mine`, `ice_caves`, `valles_marineris`, `olympus_caves`) at any depth and while in transit into one via `use_airlock`, while keeping campers (`is_camping`) exempt and moons (`phobos`, `deimos`) out of scope.
- **Late fade-in & post-rover guest recall (`GameState._tick_recall`, `_carry_out_due`, `_carry_out`, `_evict_late_guest`):** At or after 02:00 (`TunnelRecall.closed`), any non-camping guest recorded in (or in transit into) a rover zone is carried out even if `_guest_rescued_day` is already marked for today or an earlier rescue already brought the rover home (`not rover_in_tunnels`). A guest already rescued today is moved back to the farm, cleared of in-transit/trip/exposure/lease state, put back in bed (`recall_to_bed`), and sent `RECALL rescue` again so their screen swaps to the farm, without billing a second recovery fee or posting duplicate notes. An unrescued guest reporting a zone after another player's rescue brought the rover home is rescued and billed once normally. Host behavior when `not rover_in_tunnels` is unchanged.
- **Closed-hours zone reports do not wake rescued guests (`GameState.report_place`):** A guest reporting a rover zone during closed hours does not call `get_up` before `_tick_recall`, so a stale zone report arriving just ahead of a farm report (or before deferred `_carry_out`) cannot wake an already-rescued guest out of bed.
- **Swap wait (`CoopScenes._swap_done`):** Always awaits `SceneSwitcher.scene_swapped` while `SceneSwitcher.is_busy()` (even when `go_to_farm` is hooked in tests), ensuring `RECALL rescue` during a fade waits for the swap to finish before leaving the zone.
- **Protocol & saves:** No new message, command, or saved field; `CoopSession.PROTOCOL` stays 58 and `SaveGame.VERSION` stays 1.
- **Tests:** `tests/test_guest_recall.gd` (late fade-in with rover home and with a camper keeping the rover, unrescued late guest after host rescue, all six rover zones at depths > 0, in-transit warn/rescue/leaving, guest screen across all rover zones + fade wait + moons ignored, next-day reset, stale closed-hours report race, and ENet loopback).

## 2026-11-28: A rover per player

Ryan's decision: each player gets their own farm rover when they start; on old saves the existing farm rover (`rover_1`) goes to the host and every other player gets a new one on first join.

- **Ownership & persistence (`GameState.rover_owners`, `SAVED_LATER`):** maps farm rover id -> owner player id. The host/solo player (`player_1`) keeps `rover_1` (`GameState.ROVER`) so old saves and existing tests stay compatible; every other player gets `rover_<player_id>` (`GameState.rover_id_for`, `rover_for`, `owner_of_rover`, `can_drive_rover`, `farm_rover_ids`, `ensure_player_rover`). Created in `_set_up_farm` for `player_1` and in `let_in_guest` on a guest's first join; returning guests keep their rover and saved parked transform. Cleaned up in `_forget_a_guest` when an inactive guest is evicted past `MAX_KNOWN_GUESTS`. Synced to guests via `rovers_changed` in `FarmSync.SHOWN_BY`.
- **Spawn offsets [PLACEHOLDER]:** new farm rovers spawn near `ROVER_START_ORIGIN = Vector3(0.0, 0.05, 2.0)` at X offsets `[0.0, 3.5, -3.5, 7.0]` (additional rows spaced by `ROVER_ROW_STEP_M = 4.5` m in Z if needed), skipping any candidate within `ROVER_MIN_GAP_M = 3.0` m of an already-parked farm rover, deep water, or rocks, so rovers never overlap.
- **Old saves:** `SaveGame.VERSION` stays `1`; `rover_owners` lives in `SAVED_LATER`. Loading a save without `rover_owners` assigns `rover_owners["rover_1"] = "player_1"` in `put_farm`, leaving `rover_transforms` intact; guests receive their own rover the first time they join.
- **Per-player driving & farm actions:**
  - `CoopRovers._on_driven` (host-authoritative) and `CoopRovers.moves_here` enforce `farm.can_drive_rover(player_id, rover_id)` so each player can drive only their own farm rover; a forged `DRIVE` packet for another player's rover is refused via `note_refusal` without clearing the owner's active lease. `_in_bounds` checks all farm rovers (everything except `TUNNEL_ROVER`), and `_local_sim_at` separates locally simulated rovers from visible peer rovers on the host so peer rovers broadcast their initial pose immediately.
  - `CoopWalkers` (`get_out`, `get_in`, `_near_rover`), `FarmCommands.is_within_reach`, `GameState.standing_at`, `_at_terminal_for_party`, `_stand_at_pad`, `read_farm_board`, `survey_ore`, `service_wheels` (away check), and `MinigameHelper.farm_positions` all resolve the acting player's own rover via `rover_for(player_id)`.
  - `rover_transforms` and `rover_uplinks` remain keyed by `rover_id` (any farm rover with relay LOS holds the relay lock).
- **Farm scene visuals (`MainFarm`, `RoverController`, `ParkingPad`, `WatchBoard`):** `%Rover` switches via `set_rover_id` to the local player's rover so camera, dig outline, HUD, walkers, and pit water follow it; `MainFarm._sync_other_rovers` spawns a peer `RoverController` (`RoverController.spawn_peer_from`) for every other known farm rover in `farm_rover_ids()` and refreshes on `rovers_changed` / `farm_loaded`. Non-local rovers ignore local input and `ParkingPad` triggers, wear their owner's loadout (`loadout_owner`), and carry a colored cab trim bar (`OwnerTrim`, `0.9 × 0.1 × 0.25` m at `(0, 1.56, 0.45)` [PLACEHOLDER]) from `WalkerModel.GUEST_SUITS`. `WatchBoard` hangs `CoopWatch.ROVER` labels over the playing player's own rover node.
- **Stayed shared / farm-wide:**
  - Metrology instruments (`GameState.sensors`: `rover_steering_encoder`, `rover_tire_pressure`, `zero_steering`, calibration logs, audits, AUD-1T tire checks) remain farm-wide; driving any farm rover wears them.
  - Wheel service counter (`wheel_meters`, `wheels_due`, `to_the_click` quest), rover upgrades (`has_wide_treads`, `has_ice_studs`), and robot jobs / robot cards (`robots`) remain farm-wide.
  - Headlights (`rover_lights`, `set_rover_lights`, `RoverLights`) exist only on zone scenes (`TUNNEL_ROVER`) and stay shared with the zone trip rover.
- **[KNOWN LIMIT] Zone trips:** `rover_zone`, `rover_lent`, `rover_depth`, `TUNNEL_ROVER`, `move_rover*`, `fast_travel`, `bring_rover_home`, and `leave_zone` are unchanged and remain on the single trip rover (`ROVER` / `TUNNEL_ROVER`). Lending a guest's own rover into a zone from a farm entrance pad is deferred to a follow-up slice (guests can still join zone trips via the dome fast-travel console / airlock and drive `TUNNEL_ROVER` in zones).
- **Protocol:** `CoopSession.PROTOCOL` bumped `58 -> 59` for `rover_owners` and per-player rover ownership enforcement; all test protocol pins updated.
- **Tests:** `tests/test_rover_per_player.gd` (plus updated `tests/test_coop_rovers.gd`, `tests/test_coop_walkers.gd`, `tests/test_farm_commands.gd`, `tests/test_shuttle_party.gd`, and `tests/test_minigame_helper.gd`).

## 2026-11-28: Crew seats

Ryan's decision: a crew vehicle that carries more than one person (not a rider trailer).

- **Passenger seats (`CoopWalkers`):** Every farm rover carries `CREW_SEATS = 3` [PLACEHOLDER] passenger seats alongside its owner-only driver. `CoopWalkers.riding` maps passenger `player_id -> rover_id` (session-only, never saved; on load everyone starts in their own rover as before). A player on foot (`CoopWalkers.out`) within `REACH_M` (6.0 m) of another player's farm rover on the farm may board it via `GameState.ride_rover` (`FarmCommands` action `&"ride_rover"`, allowed in `CoopWalkers.ON_FOOT`). The host checks that the player is on foot, not already riding, targeting another player's farm rover (not their own, not `TUNNEL_ROVER`), that the rover is on the farm and within `REACH_M`, and that a seat is free (`free_seats > 0`), returning a short refusal string otherwise.
- **Riding & driving lock:** While riding, the passenger is removed from `CoopWalkers.out`, cannot drive either the ridden rover or their own parked rover (`CoopRovers._on_driven` and `CoopRovers.moves_here`, `RoverController`, `SceneSwitcher`), and cannot run rover farm work (`FarmCommands.execute` restricts riding players to `CoopWalkers.WHILE_RIDING`). `GameState.standing_at` and `MinigameHelper.farm_positions` follow the ridden rover. `FarmWalkers` renders each passenger as a seated `WalkerModel` on the rover at `SEAT_OFFSETS` (`(0.65, 0.9, 0.45)`, `(-0.65, 0.9, 0.45)`, `(0.0, 0.9, 1.15)` [PLACEHOLDER]) and aims the local passenger's `IsoCamera` at their seated pose.
- **Hop off & leaving the farm:** A passenger hops off via `GameState.hop_off_rover` (`&"hop_off_rover"`) when the rover is stopped (`STOPPED_MPS`, 0.05 m/s) onto clear land within `REACH_M` (`_on_land`), standing on foot beside the rover. When a rover leaves the farm (zone trip via `_move_rover` / `rover_place_changed`, shuttle via `_fly_party`, day end via `_on_day_started`, owner leaving via `player_left`, or the 02:00 recall via `_tick_recall` / `rescue_from_tunnels` / `_evict_late_guest`), `CoopWalkers.drop_passengers` puts every passenger on foot at a clear spot beside the rover. A disconnecting passenger is simply removed from `riding`, freeing their seat.
- **Input & prompts (`MainFarm`, `FarmWalkers`):** Reuses `&"get_out_in"`: near your own rover it still gets in; near another player's rover it boards as a passenger (`"Ride with <name>"`, or `"No free seat"` when full); while riding it hops off (`"Hop off"`), shown in both the bottom hint line and the floating `VerbPrompt`.
- **Sync & protocol (`CoopSession.PROTOCOL` 59 -> 60):** Host-authoritative commands (`ride_rover`, `hop_off_rover`) plus a new `CoopSession.CREW` message (`tell_crew` / `crew_told`) broadcasting `riding` (`player_id -> rover_id`) with strict guest validation (`MAX_PLAYERS`, valid ids, never `TUNNEL_ROVER`). `SaveGame.VERSION` stays `1`; riding is not saved.
- **[PLACEHOLDER]:** `CREW_SEATS = 3`, `SEAT_OFFSETS` (`(±0.65, 0.9, 0.45)`, `(0.0, 0.9, 1.15)`).
- **Seated pose:** The seat offset marks the hips. Legs rotate forward 90 degrees [PLACEHOLDER] from the hips and arms rest forward and down at 0.35 rad [PLACEHOLDER]. The upper body is lowered by the standing hip height of three voxels [PLACEHOLDER], and the walking animation is paused.
- **Slice 86:** Added the seated passenger pose and tests for pose transitions and seat clearance in `tests/test_seated_pose.gd`.
- **[KNOWN LIMITS]:** Passengers are dropped on foot when a farm rover leaves for a zone. Rider trailers and seat-specific animations remain out of scope.
- **Tests:** `tests/test_crew_seats.gd` (plus protocol pin updates from 59 to 60).

## 2026-11-29: Lava Tubes vents on depths 2 and 3

- **Vents below depth 1 [PLACEHOLDER]:** `ZoneHazards.vents_for` now draws vents on Lava Tubes depths 1 to 3 (`VENT_DEPTHS`), 1 to 2 a day on each (the same `MIN_VENTS` / `MAX_VENTS`), from the same world-seed hash and the same `leaves_a_way` check against that depth's grid. Depth 1 is unchanged for every seed. Depths 2 and 3 have a longer trunk, so their vents lie in `DEEP_TRUNK` (`Rect2i(11, 5, 2, 7)`), clear of the hatch and landing. Depths 4 to 6 stay without vents.
- **Host rule:** `GameState.enter_vent` and `ZoneHazards.entry_problem` use the player's own depth (it must match the rover's) instead of depth 1. `BasaltTunnels` already built and watched vents for any depth below.
- **Protocol & saves:** No new message or saved field; `CoopSession.PROTOCOL` and `SaveGame.VERSION` are unchanged.
- **Tests:** `tests/test_zone_hazards.gd` (counts, determinism, way through on many seeds, hot/cool by the clock, depth 1 trunk) and `tests/test_zone_depths.gd`.

## 2026-11-29: Lend the trip starter's own rover into a zone

Follow-up to per-player farm rovers (closes that entry's zone-trip known limit).

- **Lent rover id (`GameState.rover_lent_from`):** When a player drives their own farm rover onto the tunnel pad (`_move_rover`), the lent rover is that player's (`lender_rover_of`: `rover_<id>`, or `ROVER` for the host and for a player the farm knows no rover of). `rover_lent_from` holds it, `""` when nothing is lent. `lent_rover()` reads it; `rover_is_away`, the hot rover (`add_rover_usage`), `bring_rover_home` (recall/rescue/return) and the ice-stud check use it instead of assuming `ROVER`. The host's `rover_1` stays on the farm and drivable while a guest's rover is lent. A guest may only lend their own rover. `TUNNEL_ROVER` rules are unchanged.
- **Save:** `rover_lent_from` is in `SAVED_LATER`. On load it must be `""` or a known farm rover (`ROVER`, in `rover_owners` or `rover_transforms`), never `TUNNEL_ROVER`, and must match `rover_lent` when the save has it. An older save with `rover_lent` true (or derived from `rover_zone`) and no `rover_lent_from` loads as `ROVER`.
- **Sync & protocol (`CoopSession.PROTOCOL` 60 -> 61):** `rover_lent_from` rides `rover_place_changed` (`FarmSync`). `SaveGame.VERSION` stays `1`.
- **Tests:** `tests/test_zone_own_rover.gd` (plus protocol pin updates from 60 to 61; `test_zone_coop` and `test_tunnels` now park the joined guest's own rover on the pad).
- **Review fixes:** (1) A lender who leaves mid-trip: `_forget_a_guest` keeps their rover registered while it is the lent one (`_orphaned_rover`, not saved) and `_settle_orphaned_rover` drops it when the trip ends (`_move_rover` out, `bring_rover_home`), so recall/rescue parks a registered rover and a save made meanwhile validates. (2) `put_farm` derives `rover_lent_from` from `rover_lent` when the save lacks it, so an old save never keeps a previous farm's guest id. (3) `buy_ice_studs` is refused while any rover is lent (`has_ice_studs` is one farm-wide flag), and resolves the player like `_move_rover`. (4) Validation refuses non-Dictionary `rover_owners`/`rover_transforms`; `bring_rover_home` treats a lent state with no id as a field rover. `ensure_player_rover` runs in `let_in_guest` before the guest can act, so their rover is registered and parked before they can reach a pad.

## 2026-11-30: Ice Caves depth 2 and deep ice cores

Ryan's gate row `ice_caves_cores` (lab level 35 [PLACEHOLDER]) is now built.

- **The way down:** a hatch at depth 1, at the trunk's hatch cell (11, 13) like the Lava tubes, goes down to depth 2. `GameState.ice_deep_problem()` returns "" or plain words ("You can't go below depth 1 yet. Depth 2 needs lab level 35 (the lab is level N)."), from `lab_gate_problem("ice_caves_cores")`, so `lab_gates_kept` opens it too. `change_depth` (the host) refuses with that line and the player does not move; the hatch prompt shows it as "WAY DOWN: ...". `take_find` and a rover loaded below depth 1 are held by the same check (`_hold_deep_rover` drops it to depth 1).
- **Layout:** `IceDepth.layout(depth)` at depth 2 is drawn from the same integer hash as depth 1 (deterministic for a farm seed), with three rooms joined by passages and the trunk hatch cell and the way up (start and up cells) always clear. It reuses the zone-wide cold rules (`IceSlick` keeps the hatch cell off the skid targets). One depth, no lift [PLACEHOLDER]. `IceDepth.MAX_DEPTH` is 2.
- **Deep ice cores:** `deep_core` finds at depth 2 (`finds_taken`, once a day each, host-authoritative through `take_find`). A deep core is held apart in `deep_ice_cores_held` (same cap as ice cores, `ICE_CORES_CAP`; when full it sells for 30 CR [PLACEHOLDER]). `send_ice_core` sends a deep core first, with sample kind `deep_ice_core`; it pays 320 CR and 200 lab XP on return [PLACEHOLDER] (a plain core pays 80 XP and its old credits). Depth 2 also holds minerals (2 crystal ore and 12 CR [PLACEHOLDER]) and a probe (48 CR [PLACEHOLDER]).
- **Old saves:** no migration. An old save could not reach depth 2, so it holds no depth 2 find ids and `deep_ice_cores_held` loads as 0 when missing. `SaveGame.VERSION` stays 1.
- **New saved field:** `deep_ice_cores_held` (in `SAVED_LATER`; load rejects a value under 0 or over `ICE_CORES_CAP`; in the `oirm_changed` sync group, so guests see it).
- **Protocol:** `CoopSession.PROTOCOL` 60 -> 61 for the new synced field; every test pin is updated.
- **Phone and bench:** the Cal Bench send-core button counts both kinds ("Send an ice core (N held, M deep)").
- **Left out:** no lift from depth 2, no deeper depths, no new art. Vance's `a_core_to_certify` is still gated at lab level 12.
- **Tests:** `tests/test_ice_deep.gd` (gate shut, open at 35, open through `lab_gates_kept`, layout deterministic and clear, once a day, sending pays, save round-trip, bad values, guest sync); `tests/test_lab_gates.gd` now lists `ice_caves_cores` as built.

## 2026-11-30: Polar Caps hub and depth 1 (slice 44, the third far site)

The `polar_caps` zone (lab band 60 to 72) is built: a spiral-trough hub cut in layered ice and one depth below. Every number is a [PLACEHOLDER].

- **Entrance:** a polar track at the farm's west edge (`GameState.POLAR_PAD`), a long first drive (4 game hours, refused if it would end after closing), then fast travel. The hub is never hard-gated: a lab level under 60 warns. `lab_gates` row `polar_caps_hub` (60, warning, built).
- **Hub and depth:** `PolarDepth` (pure rules), `PolarHub`, `PolarLook`, `PolarRock`, `scenes/polar_caps.tscn`. The hub is a spiral of two-cell troughs, a notice board and a core rack at the centre. Depth 1 is three flat ice halls joined by a trunk and crevasses, two finds a hall, same seed and day give the same floor.
- **Finds:** old-climate ice cores (the Ice Caves' cold box, `ice_cores_held`, credits only when it is full), dust layer samples and air-bubble samples. Once a day each, host-run through `take_find`.
- **Cold:** the shared `cold_since` stamp, read through `cold_of` (`ZoneExposure`), 12 % an hour. A spent pack refuses finds. There is no trip ledger or loss on overload, as Olympus has; leaving and coming back within 45 minutes keeps the cold.
- **White-out:** a pure function of the world seed and the shared clock (`PolarDepth.whiteout_active`), so every PC agrees. Fog on, finds beyond 6 m are not drawn; they can still be taken. No saved or synced state.
- **Co-op:** one new host command, `move_rover_polar`, in `FarmCommands.ACTIONS`. `CoopSession.PROTOCOL` 61 -> 62; every test pin moved. No new saved fields.
- **Left out:** no heater, markers, deeper depths, quest or art. The pad location and the look are placeholders.
- **Tests:** `tests/test_polar_caps.gd`; `test_lab_gates`, `test_zone_warning` and `test_zone_presence` know the zone.

## 2026-11-30: Merge note, Ice Caves depth 2 and Polar Caps after the lent rover

Main took `CoopSession.PROTOCOL` 60 -> 61 for `rover_lent_from` while the Ice Caves depth 2 (61) and Polar Caps (62) work was open. On merge `PROTOCOL` is 63, every test pin moved to 63, and `SAVED_LATER` keeps both `deep_ice_cores_held` and `rover_lent_from`.
- **Slice 54: tin-can farm (`catch_belt_spider`, `belt_spider_day`).** Host-run, no arguments, at the belt hub (on a belt trip, depth 0); one Tin-Can Drifter a day for the farm. Species row `tin_can_drifter` copies `curlyhair`'s climate, silk and lag numbers (no stat edge); goes into a dome tank through `catch_species`, origin `belt_can` (`enclosure_origins` check extended). Once the farm holds it the can refuses and the day is not spent. `belt_spider_day` is saved (`SAVED_LATER`, default 0) and synced via `belt_spider_changed`. `CoopSession.PROTOCOL` 68 to 69.

## 2026-12-04: Larder 1, quest shell and sync (slice 62)

- **Colony proxy.** A colony is 6 whole Orbital Silk-Spinner spools (`GameState.LARDER_COLONY_SIZE`); the spool stock stands in for the animals until slice 63. Climate is judged by `enclosure_pause_reason`. Silk-Spinner set point 14 C, 45 % [PLACEHOLDER], tolerances unchanged.
- **Crate keeps its own count (7a/8a).** `larder_crate` (host-run, no args, at the farm) seals `larder_state.crate = "sealed"`, `crate_count = 6`, and removes nothing from the farm. Lin logs it.
- **`larder_state`** is in SAVED_LATER (old saves load the defaults), validated by `larder_dict_problem`, shown to guests by `FarmSync.SHOWN_BY[larder_changed]`. SaveGame.VERSION stays 1. `CoopSession.PROTOCOL` 73 -> 74.
- **Quest `larder`** (Odalys, farm scope, lab gate soft warning): colony, tolerance, crate, fly (`reached_phobos` counter), dock. The `dock` step needs `crate` at_dock, which only slice 63 sets, so the quest cannot finish yet. Reward 13840 lab XP, 1500 credits [PLACEHOLDER].
- **Gate row** `larder` is `built: true` (soft warning only). The Larder has no zone XP (zones.md 10.2).
- **Soft gate.** No lab-level lock: lab 60 only offers the quest. `larder_crate` and the bench button need Odalys's quest on the books (`GameState.larder_crate_open`), which is the story order (larder.md section 3 failure states). The tolerance check also needs the 6 spools held (the Silk-Spinner has no tank, so spools are the only colony sign).

## 2026-12-04: Quest log headed lists (slice 67)

The open quests on the QUESTS view are the four headed lists of `quests_levels_story.md` section 5.5, in this order: STORY, LAB, PERSONAL, TODAY (daily asks). DONE and KEEPSAKES follow as before.

- **Grouping is pure:** `QuestLog.sections(open_rows, pinned_id)` returns the pinned row and the sections (`key`, `title`, `rows`) in `KIND_ORDER`; `QuestsUI` only renders. `QuestLog.build` is unchanged, so a guest, who reads the host's state, gets the same sections.
- **[PLACEHOLDER]** The heading words (`QuestLog.SECTION_TITLES`), drawn as dim 20 px labels like DONE and KEEPSAKES. No new colours, fonts or frames.
- **[ASSUMPTION]** A heading with no open quest is left out. With nothing open the "No open quests..." line stays.
- **[ASSUMPTION]** The pinned card stays first, above the headings, with its PINNED chip, and is not repeated in its section; a section whose only quest is pinned has no heading.
- **[ASSUMPTION]** An open row whose kind is missing or not in `KIND_ORDER` is never dropped: it goes in a last section, key `other`, titled OTHER [PLACEHOLDER].
- **Kept:** pin, focus restore across rebuilds, pad and keyboard walk, scroll bar, NEW tag, counts, reward text. Headings are not focus stops.
- **Not built, waits on Ryan:** accepting a quest from the view. It needs an OFFERED state in `quest_state` / `player_quest_state` and a new host command `accept_quest` (`CoopSession.PROTOCOL` +1), because quests accept themselves when offered today.
- **No save, data or network change.** `SaveGame.VERSION` and `CoopSession.PROTOCOL` stay as they are.
- **Tests:** `tests/test_quest_log.gd` (section order, empty sections omitted, daily under TODAY, personal under PERSONAL, pin interplay, guest builds the same); `tests/test_quest_log_pin.gd` (heading count with a pin).

## 2026-12-04: Story leftovers, Kestrel's first flare night and AUD-1T's gauge (slice 65)

- **First flare night.** `GameState._note_flare_start` (host only, guests follow the clock) counts `flare_night` for the host on every flare start and posts "The link drops and the sky goes green." on the first one the farm experiences (no `flare_night` count yet, so a sleep or a save past `flares/first_day` still gets it; guests count nothing and read the synced counts), folded into the one flare notice line. Quest `first_flare_night` (Kestrel, farm, `band` Provisional) offers on `flare_night` >= 1 (the next morning), and a purchase from Kestrel counts under its own source id `flare_night:buy` (`buy_from_kestrel`); the step is `ever`, so a first-night purchase counts. Reward: 1 quest point, 50 lab XP [PLACEHOLDER]. The design's "buy anything or decline" is the buy only: no honest check exists for declining.
- **AUD-1T's gauge.** Quest `aud1t_gauge` (giver `aud1t`, shown as AUD-1T on the phone via `QuestEngine.GIVER_NAMES`, farm, Trusted, offered once the farm has two audits in `audit_log`, so it never lands on a morning's first audit flood) uses the existing quest-job mechanism (`job`, as `certified_in_three_fonts`), not a board template: a quest job has no `min_band`, so the Trusted gate is the quest's `band`. Job `aud1t_tire_gauge`: pressure, tier 1, 160 CR, 3 days, 40 min bench, `flat_cut_pct` 50 [PLACEHOLDER]. Done when delivered (any result), 1 quest point.
- **The bias.** `compliance_fine/aud1t_gauge_bias_kpa` 3.0 [PLACEHOLDER], read by `GameState.aud1t_gauge_bias_kpa()` and passed to `AuditEngine.tire_check(error, bias_kpa)`, which shrinks the magnitude of the true gauge error by the bias (never past 0). So until the quest is done AUD-1T's offset and fine are lenient; after, they are correct, which is worse. `aud1t_gauge_calibrated()` is `QuestEngine.is_done`, so no new saved field. This changes audits for every farm that has not done the quest.
- **Co-op and saves:** action counts and `quest_state` are already saved and synced. No new host command, no saved field, `CoopSession.PROTOCOL` unchanged.
- **Tests:** `tests/test_story_flare_gauge.gd`.

## 2026-12-04: Amber guard-band trigger for CALIBRATE cards

### Agent's notes (flagged for Ryan, not his words)

- CALIBRATE cards can run when the target's record nears the guard band. They try once per card day, as due cards do.
- [ASSUMPTION] Project the last recorded as-left error by adding published daily drift for each whole day since calibration. Drift follows the record's sign. With zero as-left error, use the drift magnitude. The projected magnitude trips the trigger at or above the configured green limit (0.8 × MPE). A unit with no record calls for a check. The trigger uses only the record and published specs.
- Co-op protocol goes from 74 to 75 so peers agree on the amber trigger. The same save format holds both old and amber cards.
- The “Damaged silk spools” entry already covers grip damage. The existing COLLECT test checks the overridden bad grip and hand collection.

## 2026-12-04: The Terracotta Knee (slice 66)

- Old Orin gives the dome one Terracotta Knee at Trusted. Its tank reuses the existing terrarium art. The climate set points are 27 C and 40% RH [PLACEHOLDER].
- Collect a spool from its tank, then use Wrap Encoder on the farm phone. The host spends one whole spool. The quest pays 1 quest point and 50 lab XP [PLACEHOLDER].
- The finished quest cuts steering usage drift by 30% [PLACEHOLDER] while the rover drives in the Basalt Thermal Tunnels. The tunnels stay open throughout.
- The wrap uses existing saved quest state. The guest command moves co-op PROTOCOL from 75 to 76.

## 2026-12-04: The Loom, remote control panel design (slice 69)

The user's answers to the open Loom calls (`story.md` §3 Act III: "From the control panel you run rovers and benches you aren't standing at"; left out of slice 29, see above):

- **What it runs:** remote rover driving, multi-rover autopilot routes, remote bench calibrations, and changing or setting a robot's automation task (its cards) from the panel.
- **Where:** it starts as a console in the lab (the dome interior). A phone version unlocks later, when the relay dish is in place.
- **Contracts:** a calibration started from the panel counts as done by the player's own hand (`performed_by` the player, `programmed_by` ""), so it counts for contracts.
- **Split:** 69a is the lab console with the rover roster, remote drive and robot task changes. 69b is multi-rover autopilot routes (the Orbital Silk-Spinner flare-day unlock). 69c is remote benches and the phone Loom behind the relay dish.

## 2026-12-04: The Loom console (slice 69a)

- The dome console opens at lab level 40 [PLACEHOLDER]. Its position next to Fast Travel and its desk and screen geometry are [PLACEHOLDER].
- The rover roster shows zone, availability, driver and relay lag. Drive opens the available rover's scene. Guests can use the Loom for their own rover.
- The Robots section opens the existing card editor with its host programming checks, including relay line of sight.
- Co-op PROTOCOL stays at 76. There are no new commands or synced fields.

## 2026-12-04: Loom autopilot routes (slice 69b)

- **Named farm stops & pure rules (`data/farm_stops.json`, `DataManager`, `RoverAutopilot`):** Added 5 fixed farm stops (`dome_door`, `bram_bay`, `crop_fields`, `relay_dish`, `tunnel_mouth`) with positions from the farm layout [PLACEHOLDER]. `RoverAutopilot` (`scripts/rover/rover_autopilot.gd`) holds `MIN_STOPS = 2`, `MAX_STOPS = 4`, `SPEED_MPS = 4.0` [PLACEHOLDER], `ARRIVE_M = 0.5` [PLACEHOLDER], `routes_problem`, and `step_toward`.
- **Host-run autopilot & clearing (`GameState`, `CoopRovers`):** `CoopRovers.tick` steps `GameState.step_autopilot` on the host (and solo) while nobody drives, moving each routed farm rover through `GameState.park_rover` and broadcasting poses (`MOVING_MS`) so guests and late joiners see it move. Taking the wheel (`CoopRovers.moves_here` with `wants = true` or `CoopRovers._on_driven`) or the rover becoming lent/away (`rover_lent`) clears the route instead of pausing it.
- **Flare days:** On `GameState.is_flare_day`, `GameState.autopilot_holding()` stops routed rovers in place (route stays set) unless a whole `orbital_silk_spinner` spool is seated in the relay (`GameState.has_relay_spool("orbital_silk_spinner")`).
- **Command, save, sync, and protocol:** Added `set_rover_route(rover_id, stops, player_id)` to `FarmCommands.ACTIONS` (enforcing `can_drive_rover`, farm-only rovers, 2–4 known stops, empty list to clear; `Array` of `String`s within `CoopSession.plain_arguments`). Added `rover_routes` to `GameState.SAVED_FIELDS` (validated in `farm_dict_problem`) and synced via `routes_changed` in `FarmSync.SHOWN_BY`. Raised `CoopSession.PROTOCOL` from **78 to 79** (rebased after slice 64 took 78) and updated test protocol pins.
- **Loom UI (`scripts/ui/loom_ui.gd`):** Added per-farm-rover stop picker buttons, `START` / `CLEAR` controls, and roster status showing the current stop and flare reason (`"Flare: autopilot holding"` / `"Silk-Spinner link: autopilot on"`) [PLACEHOLDER].
- **Tests:** Added `tests/test_loom_autopilot.gd` and tightened `tests/test_loom.gd` (`test_cancel_returns_to_loom` via `push_input`, `first.has_focus()`, `robots.visible`, consistent `"loom_ready "` prefix).

## Layout density: Ryan's answers and density data (slice 71, LD1)

Ryan approved the six recommended answers on 2026-12-04.

1. Keep the grades as written in §§4 and 5 of the layout density design.
2. Keep Frost Flats open with one probe pocket.
3. Keep Basalt Ridge packed beyond the pad apron, with one marked rover lane.
4. Keep depth 1 unchanged in every zone.
5. Keep all clutter fixed, with no physics clutter.
6. Build surface scatter first.

- [PLACEHOLDER] The shipped core grades, local overrides, lane dimensions, and clutter weights are listed below. Surface coordinates use metres in (x, z) order. Farm and Landing Field use hand-placed rows. Zone depth directions use −1 for more open, 0 for steady, and +1 for more cluttered. `DensityData.ZONE_WHERE` allows `beside_water`, `wall_foot`, `junction`, and `hub`. `grade_at` has no blending or outer-ring falloff yet. Those are part of LD2.

| Biome | Core grade | Local grades and lanes | Clutter kinds and weights |
|---|---:|---|---|
| farm | 3 | — | `crate` 3, `hose` 2, `tool_rack` 2, `robot_bay` 1 |
| lab_quarter | 2 | — | `cable_run` 3, `survey_stake` 3, `instrument_case` 2, `low_fence` 1 |
| badlands | 4 | `wash` at (63, 8), radius 16 m, grade 2. `fan` at (70, 0), radius 10 m, grade 2. `dig_flat` at (88, 22), radius 8 m, grade 1 | `boulder` 4, `fallen_slab` 3, `scrub` 3, `broken_ledge` 2, `dig_spoil` 1 |
| basalt_ridge | 5 | `pad_apron` at (24, -18), radius 12 m, grade 3. `cooled_flow` at (52, -38), radius 7 m, grade 1. `rover_lane` through (28, -20), (38, -26), (48, -32), (58, -38), half-width 3 m | `basalt_block` 4, `flow_ridge` 2, `vent` 1, `glass_shard` 3 |
| frost_flats | 1 | `probe_pocket` at (12, -110), radius 9 m, grade 4 | `frost_boulder` 3, `frost_slab` 2, `ice_chip` 4 |
| landing_field | 2 | `scrapyard` at (18, 112), radius 7 m, grade 4 | `cargo_pod` 3, `fuel_tank` 2, `light_post` 1, `scrap` 2 |

| Zone | Core grade | Local grades | Deeper | Clutter kinds and weights |
|---|---:|---|---:|---|
| lava_tubes | 3 | — | 0 | `breakdown_rubble` 3, `lava_drip` 2, `glass_wall` 1 |
| flooded_aquifer | 2 | `banks` at `beside_water`, grade 4 | 0 | `pipe` 3, `old_pump` 1, `mineral_crust` 2 |
| colony_mine | 5 | `junctions` at `junction`, grade 3 | +1 | `prop_beam` 3, `ore_cart` 2, `old_crate` 3, `cable` 2, `collapsed_timber` 2 |
| ice_caves | 2 | — | -1 | `ice_column` 2, `ice_block` 2, `frozen_probe` 1 |
| phobos | 3 | — | 0 (default) | `service_crate` 3, `cable` 2, `regolith_pile` 2 |
| deimos | 2 | — | 0 (default) | `abandoned_kit` 2, `pod` 1 |
| valles_marineris | 1 | `walls` at `wall_foot`, grade 4 | 0 (default) | `talus` 3, `fallen_layer` 2 |
| olympus_caves | 2 | — | 0 (default) | `breakdown_block` 1 |

## Surface scatter, small clutter (slice 72, LD2)

- SurfaceScatter reads the biome density blocks and rolls fixed small clusters from the farm seed and each grid cell. It skips the Farm and leaves big clutter and hand-placed rows to later slices. MultiMeshes share a primitive mesh per kind and group instances by chunk. The voxel library has no suitable small clutter (pebbles, scrub, ice chips or cable), so this pass uses primitives.
- [PLACEHOLDER] Cells are 4 m and chunks are 32 m. Visibility ends at 90 m with a 12 m fade margin. A 10 m blend band averages the local grades across biome boundaries. Beyond 100 m Chebyshev distance, grades drop by one, down to grade 1. Pockets and clearings keep their grade against the outer-ring falloff. Position steps are 1/16 m, yaw steps are 1/64 turn, and scale choices are 12, 14, 16 or 18 sixteenths.
- [PLACEHOLDER] Grades 1 through 5 use chances of 6, 18, 36, 60 and 90 out of 256, with respective cluster maxima of 1, 2, 3, 3 and 4. The test budget is 600 per biome.
- A scatter cell stays empty if any of its 2 m terrain cells is reserved. Keep clear of roads and all density lanes (1 m beyond the half-width), the farm and plot (3 m plot margin), marker pads (2 m margin) and signs, built things and fissures (1 m margin), entrances (4 m), road lamps (1.5 m), hill plant footprints and rock cells, Landing parts and lights, Frost rocks and Basalt vents (1 m beyond their footprints), and the relay (10 m). Also reserve all initial ore pocket cells, all old-land gauge block cells, natural deep water and steep ground. The slope threshold is HillDressing's 0.08, checked from quantized natural heights. Distances are [PLACEHOLDER].
- Dug cells and stone pieces hide every prop whose footprint touches them. Clearing the cells shows the same transforms at the same natural ground height. Scatter adds no collision, clicking, lights, physics or uplink obstruction. Nothing is saved or sent, and co-op protocol stays at 79.

| Small kind | Primitive | Size in 1/16 m (x, height, z) [PLACEHOLDER] |
|---|---|---|
| cable_run | Box | 20 × 2 × 3 |
| survey_stake | Cylinder | 3 × 12 × 3 |
| instrument_case | Box | 9 × 5 × 6 |
| low_fence | Box | 18 × 6 × 2 |
| scrub | Cylinder | 10 × 7 × 10 |
| dig_spoil | Prism | 15 × 4 × 11 |
| glass_shard | Prism | 5 × 8 × 4 |
| ice_chip | Prism | 8 × 4 × 5 |
| scrap | Box | 11 × 3 × 8 |

## 2026-12-04: Slice 73 (LD4) landmarks and hand-placed rows

- [PLACEHOLDER] Frost Flats has one probe pocket at (12, -110). A half-buried `drop_pod.glb` stands in for crashed-probe art. Split primitive boulders ring the pocket. The tilted 9.5 m primitive mast has an emissive cap and no distance cutoff. The normal farm camera still frames the rover and its immediate surroundings.
- [PLACEHOLDER] Landing Field has the new `woodlands_generator.glb` and `city_farm_pumping_engine.glb` in the scrapyard at (18, 112), with loose scrap, a cargo pod and a tank. Painted taxi dashes run over the approach and slab. Two rows of cargo pods stand west of the slab. Fuel tanks and light posts stand off the approach. Cargo pods, tanks, posts and paint use primitives pending dedicated art.
- [PLACEHOLDER] Basalt Ridge has dark cooled-flow plates at (52, -38) and primitive posts on both edges of the rover lane. The vent at (46, -41) is inside the clearing, and the vent at (34, -26) is on the lane. Both stay in place. The plates are inset to leave the clearing vent exposed.
- [ASSUMPTION] The farm supplies stand in rows west of the plot. The rows reuse `harvest_crate.glb` and `shipping_pallet.glb` beside primitive hoses and tool racks. The robot bay is a painted floor rectangle.
- The additions are visual only. They sit on natural ground and hide under stone or digging. They add no collision, save fields or network state. Co-op protocol stays at 79.
- SurfaceScatter reserves each authored footprint with a 1 m margin [PLACEHOLDER]. LD3 big colliding clutter must skip these footprints through the same keep-clear.

## Colony Mine head-frame yard

- [PLACEHOLDER] The Mine hub has its own packed yard grid with interior rock blocks, a shaft-top head-frame, and a winch house. The gate approach, lift, hatch, Bram's crate and notice board keep their positions. Yard dressing is visual only. All layout and prop numbers are [PLACEHOLDER].

## Colony Mine shafts (slice 83, LD5b)

- [PLACEHOLDER] Depths 2 to 6 use two-cell shafts on the 3 m grid: a cross-cut in the trunk and drifts off the landing, west and east, each with a branch shaft down, with a hash-chosen offset. Rock stays between the shafts and every room, so rooms are still reached only through their rockfall mouths. The rooms gain depth + 1 single-cell pillars in total (3 at depth 2), one more per level.
- The floor check starts at the landing and falls back to the original carve for the same depth and day if the shafts cut off a room, access cell, rockfall mouth or find. Depth 1 and the head-frame yard keep their layouts. Co-op protocol is 83.

## Polar Ice Caves hall (slice 81, LD6a)

- [PLACEHOLDER] A broad hall with layered ice walls and blocks opens at the ramp foot. The hatch, heater crate, test pod, camp and notice board keep their cells. Old saves with the Ice hub rover off the new floor return it to the ramp landing. All layout and prop numbers are [PLACEHOLDER]. Co-op protocol is 84.

## Polar Ice Caves caverns (slice 87, LD6b)

- [PLACEHOLDER] Ice Caves depth 2 (`IceDepth.DEEP_DEPTH`) replaces the narrow room-and-passage carve with broad overlapping cavern carves from the integer hash and a handful of single-cell rock columns so sight lines stay long. Depth 1 and `IceDepth.hub_grid()` are unchanged, and the 3 `DEEP_ROOMS` ids, `START_CELL`, `UP_CELL`, `LANDING` and find placements stay valid and verified reachable by a BFS flood fill (falling back to the old depth-2 carve if disconnected). All layout and column numbers are [PLACEHOLDER]. Co-op protocol is 85.


## Flooded Aquifer pump house (slice 85, LD7a)

- [PLACEHOLDER] A pump house stands at the gallery around a broad flooded hall. The hatch, pump crate, notice board, camp, lift and sinkhole keep their cells. Old saves with the Aquifer hub rover off the new floor return it to the landing. All layout and prop numbers are [PLACEHOLDER]. Co-op protocol is 86.

## 2026-12-05: Slice 103 Lab Quarter antennas and pads

- [PLACEHOLDER] Four pale equipment pads alternate sides of the relay road in the Lab Quarter, about 6 m off its center line. The `lab_quarter_pad.glb` model uses 0.1 m voxels and doubles in width and depth for a 4.8 m square. Each far corner carries a `lab_quarter_antenna.glb` model at 1.5 times its original scale for 5.4 m of height.
- The pieces are visual only. Dig and stone hide them at their fixed seats. SurfaceScatter keeps small props clear of their footprints. BigScatter placement is unchanged and co-op protocol stays 91.

## Frost Flats wind (slice 110)

- Open grade-1 Frost Flats has camera-local ice and dust drift. The grade-4 probe pocket stays calm. The effect uses one CPUParticles3D with a budget of at most 40 quads. It is visual only. Co-op protocol stays at 91.
- [PLACEHOLDER] Wind comes from the northwest at 3–5 m/s. The emitter uses 24 quads with a 3 s lifetime in a 24 × 24 m footprint and checks the camera focus every 0.25 s.

## 2026-12-05: Story Acts II to IV decisions

- The story Acts II to IV path follows Fable's concept with Neon's additions (`docs/design/story-acts/`).
- The OIRM master audit awards ACCREDITED instead of requiring it, as in `story.md` Act III. [PLACEHOLDER] It is gated on TRUSTED plus a clean-audit streak. This changes built code (slice 13 of the story-acts path).
- Default, not final: once Odalys has arrived, she hands over her mug in person and only the lab-99 reward text changes.

## 2026-12-05: Zippier tractor

- **Drive.** `RoverController` top speed 7.5 m/s (was 6), reverse 4 (was 3), acceleration 14 m/s2 (was 8, so it tops out in about 0.54 s), braking 20 (was 12), steering lock 34 degrees (was 32). [PLACEHOLDER] numbers, tuned for feel.
- **Steering.** The wheels swing toward the stick at 5 full locks per second instead of snapping, and keep 60% of their lock at top speed (full lock when slow), so fast turns carve instead of spinning.
- **Body lean.** The visual rolls into turns and pitches on throttle and brake, from how the body actually moved, so another player's rover leans the same way. A look only; the collider and the synced pose are unchanged.
- **Co-op.** The host's `CoopRovers.REACH_MPS` is 9.5 m/s (was 7.5) against the new loadout cap of 7.5 x 1.21 = 9.075 m/s, the same rule as before with a 0.425 m/s margin on the steepest grade. `Loadout.MAX_SPEED_FACTOR` stays 1.21. PROTOCOL 94, because an older host would refuse a newer guest's faster poses.

## 2026-12-06: Structured find replies (slice 196)

- The Aquifer screen no longer reads the wording of a take. `GameState.take_find_result` answers `{ok, block, wet, text}` (`AquiferDepth.find_result`; readers `result_ok`, `result_block`, `result_wet`, `result_text`) and `flooded_aquifer.gd` logs from the fields. A refusal is `ok` false with its words in `text`; a refusal FarmCommands makes itself has `ok` unset, so it reads as not taken.
- `take_find` stays as a thin String wrapper (`result_text`) because every other zone's screen and the tests read its String; it keeps the same words. `AquiferDepth.is_success_reply` is removed.
- Co-op PROTOCOL 100: a new command `take_find_result`, so a mixed 99/100 pair is refused instead of misreading a reply. Save data is unchanged.

## 2026-12-06: Pad data truth (slice 204)

- **The pads win.** `GameState.AQUIFER_PAD` (-24, -22; (-30, -46) since slice 334) and `MINE_PAD` (12, -34) are where the ways in are built; `data/biomes.json` listed (80, 35) and (50, -24). The data now matches the pads.
- **Biomes.** By `BiomeData.biome_at` the Aquifer pad is in the Lab Quarter, so its entry moved there from the Badlands (this overrides the place in biomes.md Question 12). The Mine pad stays in the Basalt Ridge.
- **Lab Quarter road.** Its first waypoint moved from (-27, -19) to (-31, -13), so the road runs over 10 m from the sinkhole's pad and its lamps stay beyond the pad's 6 m reach. Ground height is unchanged.
- **Co-op and saves.** PROTOCOL 101: the road, lamps and scatter are worked out on each machine, so a mixed 100/101 pair is refused. Save data is unchanged, but an existing farm will see small props and clutter move: they return round the old spots (80, 35) and (50, -24) and clear round the pads and the new road.
- **Guard.** `tests/test_entrance_pads.gd` holds each placed entrance to its pad. Not changed: the Ice Caves entrance is still unplaced (`ICE_PAD` is built), and Valles, Olympus and the Polar Caps have pads but no biomes.json entry.

## 2026-12-06: Quest check `lift_repaired` (slice 215)

- `lift_repaired {zone, depth}` reads `GameState.lifts_repaired`, which `repair_lift` writes on success only. There is no new event or counter, so old saves and lifts repaired before the step opened count at the next quest look (load, morning or any command). It is farm-wide in a player's own quest too.
- `data_problem()` accepts only lifts `repair_lift` can repair (`QuestEngine.has_repairable_lift`): Lava Tubes, Flooded Aquifer, Colony Mine, Ice Caves, the moons' depth 3 and the belt tether station.
- Co-op PROTOCOL stays 101 (no bump): `lifts_repaired` and the quest state were already saved and synced.

## 2026-12-06: Old Props lift step (slice 216)

- `old_props` has a second step after `shore`: id `lift`, `lift_repaired` at `colony_mine` depth 3. Rewards are unchanged. The quest is ordered, so it pays only when both are done; a lift repaired earlier counts as soon as `shore` is done.
- Saves: an unfinished quest keeps its `shore` progress and now also needs the lift. A finished one stays finished and is not paid again.
- Co-op PROTOCOL stays 101: quest data changes alone have not bumped it, and nothing new is saved or sent. A guest reads step text from its own `data/quests.json`, so a guest on an older 101 build sees no next step once `shore` is done.

## 2026-12-06: Probe at depth, Cold Calibration (slice 217)

- A new command, `read_cave_probe`, reads the soil probe below ground in the Ice Caves (`read_probe` stays farm-only, so a read in flight at the 02:00 rescue is refused). Its answer says what the host recorded. It counts `probe_depth:<zone>:<depth>`, and `probe_lift:<zone>:<depth>` with the rover in reach of the repaired lift, in `action_counts` (already saved and synced). A cave read never counts as the farm's `read_probe`.
- The action is `survey` (V; SURVEY in the pad's actions menu), so E keeps the lift and finds.
- `cold_calibration` (Odalys, personal, per player): offered after a visit to the Ice Caves, gated on `ice_caves_cores`; 150 Calibration XP [PLACEHOLDER].
- Co-op PROTOCOL 103: `read_cave_probe` is a new command on the wire.

## 2026-12-06: Field calibration, Window Dressing (slice 218)

- Ryan's reading of zones.md section 10.3: **field-calibrated** is any calibration finished while the acting player is in a zone (not the farm or the dome). **Before the window** is the next Phobos shuttle window.
- What can happen in a zone: `calibrate_at_bench` through the Loom in a zone's hub (any zone but a moon or a long haul, which refuse the bench), and `larder_calibrate` in the Larder wing on Phobos. The field pad and the dome bench are the farm's and the dome's, so they do not count. A robot's calibration, the Manager's and the remote steering zero (no standard) do not count either.
- `GameState.field_calibrations`: player id -> zone id -> `{ depth, at }` (`at` is `GameClock.elapsed_days`), the latest in each zone only. Saved (SAVED_LATER). Rules and checks are in `FieldCalibration`.
- Check `field_calibrated` (`zone` optional, `before_window` a moon): passes when the player has a calibration (in `zone` if given) and no window of that moon has started between then and now. A window opening makes it stale, so the player calibrates again. There is no failure state: a step already done stays done. A farm quest counts any player's.
- Saves: an old save has none, and the times are unknown, so nothing is back-filled. A save with a bad entry (not a dictionary, a wrong type, NaN or infinite time, a zone nobody can calibrate in, too many players) is refused as the other records are, and the check skips a bad entry it meets.
- Quest `window_dressing` (Vance, lab, farm scope, offered after reaching Phobos, lab level 12): 300 lab XP [PLACEHOLDER]. The quest text says "before the next Phobos shuttle window"; the quest log has no dynamic text, so `progress_text` carries the window line for tests and later use.
- Co-op PROTOCOL stays 104: no command or message changed. The new saved table travels in the farm bytes as `action_counts` does, and an older build ignores or lacks it.

## 2026-12-06: Rover battery sensor (slice 219)

- `GameState.rover_battery`: rover id -> charge 0..1; a rover with no entry is full. Saved (SAVED_LATER), synced (`battery_changed` in FarmSync). Old saves load empty (all full); a bad entry (not a dictionary, empty or non-text id, non-number or non-finite charge, too many rovers) refuses the save, and a charge outside 0..1 is clamped.
- Drain is the host's only: `add_rover_usage` (local and guest-driven metres) and the autopilot step take `RoverBattery.DRAIN_PER_M` = 0.0002 per metre, so a full pack is 5 km [PLACEHOLDER]. The farm hears of it only when the 0.1 V display step changes, so driving does not spam the net. The 02:00 to 06:00 day rollover recharges every rover.
- `RoverBattery` (pure): 6S Li-ion, 21.0 V empty and 25.2 V full [PLACEHOLDER], amber under 25 % and red under 10 % [PLACEHOLDER]. The phone row is `BATTERY  24.6 V` (`--` when the rover is away), on the farm and in the tunnels.
- An empty battery does NOT stop the rover. Follow-up ideas: a flat pack slows or stops it, and the FM-3 multimeter checks the voltage (see equipment_skills_robots.md section 1.4).
- Co-op PROTOCOL 105: the farm bytes gain `rover_battery`. No new command; a guest cannot set it.

## 2026-12-07: Road edge dressing (slice 212)

- `RoadEdges` stands the terrace switchback, ramp and endcap pieces beside roads at bends (10 degrees or more) and where the natural ground's grade along a road is 0.08 or more [PLACEHOLDER], at 0.07 m voxels [ASSUMPTION], 3.7 to 4.7 m from the center line.
- Visual only, no collision. Layout is from the world seed, so host and guest match with no sync and no PROTOCOL change. A piece on dug or stone ground is hidden.

## Slice 213: wayfinding audit

- Co-op PROTOCOL 106: scatter keeps clear of exit signposts, so prop layouts differ from 105.
- Every depth now has a way-up beacon (Ice Caves, moons, outer moons and belt had none).

## 2026-12-07: Cal-log readers (slice 229)

- A partial `cal_log` entry is now skipped, as in slice 221's `recall()`, by the load rebuild of `last_cal_records` (which also needs `as_left` and `as_found_in_tolerance`, read by the bench and the CALIBRATE cards), `_recall_after_robot_failure` and `_robot_suspect_cals_since_good`. `traceability_chain` was already covered through `_last_traceable_record`; it only gained a test.
- The load validation (`farm_from_dict`) already refuses entries with the required fields missing, so this is a second line of defence. A skipped newest row leaves the unit's older whole record as its latest.
- Slice 194's robot check in `test_guest_refusal_disarms_residual_scale` could not fail; it now compares a robot's as-left with and without an armed score.
- `CoopSession.PROTOCOL` and save format are unchanged.

## 2026-12-07: Zone entrance data (slice 225)

- `data/biomes.json` now places all six pad zones at their `GameState` pads: Ice Caves (-12, -76) in the Frost Flats; Valles (76, 16), Olympus (52, 76) and Polar Caps (-76, 28) in the Badlands row, where `BiomeData.biome_at` puts them.
- Co-op PROTOCOL 107: each machine builds small scatter clear of placed ways in, so the layout differs from 106 on some seeds (of the pinned four, 0 and 424242 moved; 7 and 99 did not). Dressing also avoids ways in, but no listed dressing moved; big clutter already kept off these pads. Save data is unchanged.

## 2026-12-07: Valles pad lamps (slice 233)

- Valles' pad corner lamps stand outside the pad's use reach (`GameState.TUNNEL_PAD_REACH_M`), as the Aquifer's and Mine's do: (80.5, 11.5) and (80.5, 20.5). The north-west corner stays unlit, so the fork signpost keeps its one legal spot; the south-west one is within BRANCH_SIDE_M of the branch road.
- Co-op PROTOCOL 108: scatter keeps clear of lamps, so small and big props near the pad differ from 107 on some seeds.

## 2026-12-08: Larder calibration depth (slice 234)

- A Larder wing calibration records `PhobosDepth.DEPTH`, and a saved field calibration may hold that depth on Phobos. Old depth 0 entries still load.
- Co-op PROTOCOL 109: a 108 build refuses a farm with Phobos depth 1.

## 2026-12-08: Lava Tubes pad lamps (slice 240)

- No road lamp stands within `GameState.TUNNEL_PAD_REACH_M` of the Lava Tubes pad. The Basalt Ridge's south way lamp moved from (23.5, -14.5) to (26.4, -13.6), and the ridge's south-west corner lamp (25.2, -14.2) is gone. The pad audit now covers every surface pad.
- Co-op PROTOCOL 110: scatter keeps clear of lamps, so the layout near the ridge can differ from 109 on some seeds.

## 2026-12-08: Runner exit-code tests (slice 243)

- `tests/test_runner_exit_code.gd` starts the running Godot binary headless on the runner and checks the process exit code for a pass, a failure, an unmatched pattern and a bad argument.
- `RUNNER_FIXTURES=1` makes the runner take its suites from `tests/helpers/runner_fixtures/` instead of `tests/`. That folder holds a passing and a deliberately failing suite, so a normal run never sees them, a child run cannot start the exit-code test again, and the variable left set by mistake makes a full run fail.

## 2026-12-09: Power Unit capacity (slice 256)

- Each Power Unit part in `Loadout` (`scripts/player/loadout.gd`) carries a battery capacity factor separate from `DRIVE_KEYS` and outside the speed clamp: `thermal_diesel_block` 1.0, `twin_cell_battery_pack` 1.5, `folding_solar_array` 1.2, `silk_coil_harmonic_cell` 0.8 [PLACEHOLDER]. `Loadout.capacity(parts)` uses `clean(parts)`, defaults unknown/missing parts to 1.0, and clamps to `[0.5, 2.0]`. Power Unit `trade_off` lines now mention range.
- `RoverBattery.drained(charge, metres, capacity := 1.0)` divides drain by `capacity` (non-finite or `<= 0` counts as 1.0). Charge stays a `0..1` fraction of the current pack, so `voltage()`, `band()`, saves and sync are unchanged.
- `GameState.rover_capacity(rover_id, player_id := "")` matches `RoverController.loadout_owner()`: a guest's own farm rover uses its owner's pack; otherwise `player_id`, else `CoopRovers.driver(rover_id)`, else the host's own. Swapping drivers applies the new pack's capacity to the same `0..1` fraction (accepted).
- Host-only drain (`add_rover_usage` passes `player_id`; autopilot passes none). No save format change; `CoopSession.PROTOCOL` stays 111.

## 2026-12-09: FM-3 battery check (slice 258)

- `RoverBattery.fm3_reading(charge, fm3_error)` returns `RoverBattery.voltage(charge)` plus `fm3_error` (non-finite treated as `0.0`), snapped to `0.01 V` (`FM3_STEP_V`); `RoverBattery.fm3_text(volts)` formats it with `SP811.number(volts, 2) + " V"`.
- `GameState.check_rover_battery(player_id := "") -> Dictionary` is farm-only (`place_of(who) == ZonePresence.FARM`), refuses with `{ refused: true, reason }` when `"field_meter_dc"` is not in service, the player is off the farm, or `rover_for(who)` is away. Otherwise it reads the FM-3's true `error`, returns `{ refused: false, volts, phone_volts, text, band }` (`"FM-3 reads 24.63 V (phone 24.6 V)"`), and counts `BATTERY_CHECK_COUNT` (`"battery_check"`) in `action_counts` via `_count_quest_action` with no XP. Not owning the FM-3 (`owned_standards` lacks `"field_meter_dc"`) and owning it but not in service refuse with different reasons. `action_counts` gains a `"battery_check"` key, saved with the other counts; nothing else is new. Any player on the farm can meter their own parked rover (no proximity check) [ASSUMPTION].
- Registered `&"check_rover_battery"` in `FarmCommands.ACTIONS`, `CoopWalkers.ON_FOOT`, and `CoopWalkers.WHILE_RIDING` (following `read_probe`). No UI trigger in this slice (tracked in `test_farm_commands.gd` `NO_SCREEN_YET` as a follow-up); `test_rover_battery.gd` excludes `&"check_rover_battery"` from the battery-mutator guard.
- `CoopSession.PROTOCOL` stays 111: commands travel by name (`ACTIONS` is alphabetical and earlier slices inserted commands mid-array without a bump). The UI slice that adds a caller must decide on a bump and remove the `NO_SCREEN_YET` entry.

## Slice 251: bend switchback

- A bend whose switchback is blocked on both sides (road 5, near (65.5, 16.5)) now slides the piece along the road legs (`RoadEdges.BEND_SLIDE_M`, 1.5 then 3.0 m, back then onward, outer then inner side), placed before that bend's own endcaps. A last-pass slide was tried and failed: the bend's own endcaps then leave no room. Only bends that were blocked change; a neighbouring endcap may be lost where the slid piece takes its room (tested). Same `_try` clearance rules.
- `test_pieces_stand_at_bends_and_slopes_only` requires a switchback of the same road within 6 m of every bend (strict, every seed); `test_bend_slide_only_adds` checks pieces are lost only next to a slid switchback, and the slid piece's clearance and road line.
- `CoopSession.PROTOCOL` stays 111: visual only.

## 2026-12-09 Slice 261: The Station's Last Log

- Built the Phobos story quest `stations_last_log` (Odalys, kind story, scope farm, zone phobos) that the slice 172 audit ("Phobos content check") listed as never built. Offered once a player has reached Phobos (`reached_phobos`); one step `read`, counter `read_station_log` with `ever` true. Pays 1 quest point and 150 lab XP. Odalys's offer and done lines are in `data/dialogue_dispatches.json`.
- [PLACEHOLDER] numbers: 150 lab XP (about a third of a level in the 21 to 40 band on the 99-level curve) and the 1 quest point. Slice 260 rebalances other placeholders. No XP certificate: only `beacon_run`, `two_sunsets` and `a_core_to_certify` pay one, and a Phobos story read is not sized for one.
- The research desk is in the Phobos hub at `SPOTS["Desk"]` (5 m or more from every other hub prop): a body and a dark screen, verb "Read", hover "Old research desk". A click goes through `FarmCommands.request(&"read_station_log")` and shows the log's last entry, which stops mid-sentence.
- `GameState.read_station_log(player_id := "") -> String` refuses (returns a reason) unless `place_of(who) == Shuttle.PHOBOS` (the check `catch_stray` uses), otherwise counts `read_station_log` for the reader (no XP) and returns "". Registered in `FarmCommands.ACTIONS` and `ON_A_MOON`, and in `CoopWalkers.ON_FOOT` (it is in `ON_FOOT` because the research desk is read standing at the desk, as `read_probe` is, and not in `WHILE_RIDING` because a rider cannot stand at the desk; `catch_stray`'s absence from both lists is not the reason). `CoopSession.PROTOCOL` stays 111 (commands travel by name).
- Window Dressing, the Phobos lab quest, was already built by slice 218; it is not part of this slice. No doc pins a quest count in README or docs, so none changed.
- Tests: `tests/test_phobos_last_log.gd`. The hub pins in `test_moon_hubs_look.gd` and `test_moon_hubs_look2.gd` now count the desk (9 solid bodies, 5 areas, 14 collision shapes, one more spot).

## Slice 271: battery check UI

- The farm now asks for `check_rover_battery`: new input action `check_battery`, key M (menu-only on the pad: "CHECK ROVER BATTERY (FM-3)" in the actions menu, LB + RB), listed in the controls guide under SHOPPING. It works on foot and riding (handled before the on-foot refusal). `main_farm.gd` `_check_battery()` awaits `FarmCommands.request(&"check_rover_battery")` and pushes `BATTERY: <reading>` or `BATTERY: <refusal reason>` to the phone log.
- `&"check_rover_battery"` is removed from `NO_SCREEN_YET` (now empty). No new co-op message: `CoopSession.PROTOCOL` stays 111.
- Tests added in `test_fm3_battery_check.gd`: `battery_check` count survives a save round trip; a NAN, INF or -INF charge still reads finite volts (`rover_charge` treats any non-finite charge as full, 1.0).

## Slice 270: Phobos depth 2

- Station deck 2 is a second Phobos deck under deck 1: `PhobosDepth2` (pure layout, `ZoneDepth.stream(seed, "phobos", 2, day)`) and `PhobosDeep2` (boxes only). Fixed north arrival room (lift up, start), a small trunk, and three hash-picked 4 x 4 side rooms joined by hash-shifted passages; every floor cell is reachable. [PLACEHOLDER] sizes and text.
- It is walkable and lit only: one omni lamp per room, no finds, dust, or rewards, and no new save state. Deck 2 never calls `enter_phobos_deep` or `leave_phobos_deep`; presence stays at depth 1, so a lost trip still sends the walker home.
- Deck 1 gained a lift down at `PhobosDepth.LIFT_DOWN_CELL` (trunk centre, never a find, start, hatch, wipe, or Larder cell). It is gated by `GameState.phobos_deep_problem()`, the same lab gate as deck 1. `PhobosDeep.arrive_at_lift` puts the walker beside the lift on return (as `arrive_at_deep_hatch` does) and skips the enter call, so returning does not re-dust the optics.
- `PhobosDepth.MAX_DEPTH` stays 1 and find ids stay `d1_*`. The layout sweep (zone scatter) is not extended. `CoopSession.PROTOCOL` stays 111.

## 2026-12-09 - Polar caps quest (slice 269)
- Added Vance's lab quest `under_the_cap` (zone `polar_caps`, lab level 60, the band's start; scope farm). It is offered at the gate with no visit needed, so it is what sends a player to the caps. One `find_in_zone` step (find `core`, the kind `PolarDepth.is_core` takes); pays 400 lab XP. XP, step text and Vance's two lines are [PLACEHOLDER]. `CoopSession.PROTOCOL` unchanged (111).

## 2026-12-11 - Basalt Ridge road and sign (slice 302)
- `data/biomes.json`: the Basalt Ridge row gains a road `[[33,-5],[30.5,-10],[28,-15]]` (about 12 m, [PLACEHOLDER]) from the farm circle to the north edge of its pad. It comes in from the north so it never crosses the sign (east edge) or the tunnel way lamps (west of the pad).
- It is a normal road: `ExitSignposts` now builds the Basalt Ridge exit sign, `RoadLamps` lights it with the standard `_along` placement (the old padless pad-corner lamps are gone; the three tunnel-way lamps stay a separate trio), and `WayfindingAudit.AT_THE_FARM` no longer exempts the Basalt marker (only the Lava Tubes pad).
- `HillDressing._layout` rejects any shift that would put a rock within a rover's width of a road (`_off_roads`); today no base is within 30 m of the new road so the ring is unchanged, and a seed-sweep test pins it.
- Basalt small scatter is sparser (road and lamp cells blocked); the scatter test now needs a prop on at least 4 of its 5 seeds instead of every one.
- `CoopSession.PROTOCOL` stays 113: no message or save field changed, and the layout comes from shared data.
- Review follow-ups (not in this slice): a probe found many seeds where `BiomeData.problems` reports "road touches the thing" for the Landing Field and Olympus roads (hill rocks, from slice 300), and `HillDressing._off_roads` guards only the Basalt road. Basalt small scatter is empty on about 11 % of seeds.

## 2026-12-23: Burrow End: any lab may sign as Breeder (slice 519)

Ryan's pick: the Dealer Agreement no longer asks for a Trusted lab. It asks for five kinds hatched and 40 young sold [PLACEHOLDER], and a lab of any standing may sign, before or after the big audit.

## 2026-12-16 Slice 338: pause and controls

Playtest fixes to quitting, pad buttons that clashed, and the controls guide. The control table of 2026-11-26 above stays as it was; these rows change it.

| Input | Action | Was |
| --- | --- | --- |
| D-pad up | `get_out_in` (F stays) | Left stick click |
| Left stick click | `walk_run` only (Shift stays) | `walk_run` and `get_out_in` |
| F6 | `open_pets` | U (U is build mode only now) |
| F2 [NEW] | `open_actions`: opens and closes the actions menu, with the chord's guards | none |

- **Quit needs two presses.** The first press of SAVE AND QUIT (or QUIT for a guest) only arms it and says what the second does: "Press again to save and quit.", with guests "Guests will be dropped. Press again to save and quit.", for a guest "Press again to leave. The farm runs on at the host's." Opening or closing the panel, a change in the player list, or moving focus off the button disarms it. A failed save keeps its message and stays armed, so the next press tries again.
- **Get out or in.** D-pad up also carries `rover_lights`, but `get_out_in` comes first on the farm, and the farm's headlights are automatic, so nothing is lost. It does nothing while another panel is open.
- **Farm lines [PLACEHOLDER words].** In your own rover on the farm, E with nothing in range is now the last case: "Nothing to use here. Drive up to a pad or a building." L on the farm (outside Bram's bay with the rover in it, where L still sells to Lin) says "The rover's headlights are automatic here: on at night and in storms."; on foot it says the same instead of the on-foot refusal unless the rover is in the bay. Each line is said again only after the rover has moved more than 5 m or 30 s have passed. Riding and on-foot refusals are as they were.
- **Actions menu.** Its "A picks, B closes." and CLOSE button name the keys of the device that opened it, so on a keyboard they read Space and Esc. The guide has a MENUS line "Actions menu" (F2, pad LB + RB), and the chord line reads "F2, or LB + RB together on a pad, opens the actions menu: the verbs that have no button of their own." The menu's INVENTORY entry reads "INVENTORY (tool roll)".
- **Guide wording.** "Inventory (your tool roll)", "Run (tires you only in caves and other on-foot areas)" (the farm walker has no stamina), "Lights low or on (tunnels; automatic on the farm)".
- **Guide rows.** Every row is 30 px high with no gap, the list shows 15 whole rows, and at rest the scroll snaps to a row (in the way it was moving, so a short tap always moves), so no row is cut at the top or the bottom. After the wheel, a touchpad or the scrollbar it waits until the list has been still for 0.2 s [PLACEHOLDER], so small steps add up. No snap while the mouse holds the scrollbar.
- **Tests.** Two guard tests: no two actions usable on foot on the farm share a pad button, and no two farm actions share a key, except listed place-dependent pairs (L and T in the bay, B and N kept from before) each with its reason.
- `CoopSession.PROTOCOL` and the save are unchanged.

## 2026-12-16 - Ground and lamps (slice 341)

Plaza lamps follow the road lamps at night and in storms, with no unlock needed. The ground uses the blurred biome grid for subtle square patches, specks and cracks [PLACEHOLDER]. Vertex alpha keeps detail off roads and plazas. F8 sets biome_map on the ground shader, so level ground skips the season tint and the surface detail and shows the vertex colour times the base. F8 names the colours and darkens the apron so the land's edge stays clear.

## 2026-12-23 - One look (slice 559)

The game has one look, the cute one. The "Classic look" switch is gone from the settings, and a choice saved in an older settings file is ignored. The first reason is quality: every new model, ground and room was made for the cute look, and the plain one no longer showed the same game. The second is time: each change was built and tested twice.

- Nothing new is made or tested for the plain look. Tests run once, in the cute look.
- The plain look's code is gone (slice 665). `cute_look` on the command line does nothing in the game, and the test runner refuses it.
- "Reduced effects" stays. It is about comfort and speed, not style.

## 2026-12-24 - Pucker Lake's words are finished (slice 673)

The Pucker Lake quest line is the first to lose its draft tags. Lines that were already good kept every word; 42 were made shorter, clearer or funnier.

- No key, field, number or fact changed, and the story is the same.
- `tests/test_pucker_words.gd` keeps the tag out, checks each line's fields, and checks that no hint gives its answer.
- Notes about tuning numbers in `data/pucker.json` keep the tag, because those numbers are still open. The player never sees them.
- Odile's everyday talk in `data/character_odile.json` is still a draft, for a later slice.

## 2026-12-24 - Everyday talk is finished (slice 674)

The everyday lines of all fifteen people with a `data/character_*.json` file have lost their draft tags, Odile's too. Lines that were already good kept every word; 61 were made clearer, funnier or more like the person who says them.

- No key, number, mood, reward or story fact changed, and nobody says a line at a new time.
- `tests/test_character_words.gd` keeps the tag out, checks the fields and percent signs in each line, and lets no two people share a spoken line.
- Six `_note` lines about writing and tuning keep the tag, because those numbers are still open. The player never sees them.

## 2026-12-24 - Dispatches are finished (slice 675)

All 175 draft lines in `data/dialogue_dispatches.json` have lost their draft tags: job offers, thank-yous, reminders, the export launch and the long recalibration. Lines that were already good kept every word; 31 were made clearer, funnier or more like the person who says them.

- Five offers now say what their quest asks for: calibrations that are traceable, on time and not made before half the interval has run (two offers), balance samples on three different days, supplies for a night at the ice camp (and a heat cartridge only once the pack runs cold), and moving in and fitting out for the bigger lab.
- `tests/test_dispatch_words.gd` keeps the tag out, checks the marks the code fills in, lets no two people share a line, and holds the counts, pay, depths and lab levels in the lines to those in the game's data.
- The Pucker Lake entries in `docs/canon.md` lost their tags too, because Odile's lines were finished in slice 674.

## 2026-12-24 - Quest text is finished (slice 676)

All 157 draft lines players see in `data/quests.json` have lost their draft tags: offers, step texts, thank-yous, two titles and the keepsake cards. Lines that were already good kept every word; 26 were made clearer, funnier or more like the person who says them. Nine finished step texts changed too, because they left out a rule.

- The seven steps that ask for a night at a camp now say that it uses up one night's supplies. The nights at Deimos are booked with their supplies, so that step stayed as it was.
- "On the Dot" and "Intrinsic Silk" now say which calibrations count: traceable, on time, and only once half the instrument's interval has passed.
- BIG LOUD's thank-you comes to the phone from Bunting, so she now quotes it.
- `tests/test_quest_words.gd` keeps the tag out, lets no two lines be the same, and holds the counts, distances and times in the lines to the game's own numbers.
- Numbers and pay that are still being tuned keep their tag in the notes.

## 2026-12-24 - The handbook and the skills list are finished (slice 677)

All 114 draft lines of the lab handbook (`data/lab_handbook.json`) and all 89 draft milestones of the skills list (`data/skills.json`) have lost their draft tags. In the handbook 106 lines kept every word and 8 were made clearer.

- A milestone is a promise, so it now says only what the game does at that level today, with the game's own numbers. A level that does nothing says "Nothing new yet." When a slice gives such a level something to do, it changes the line too.
- `tests/test_handbook_words.gd` keeps the tag out, checks the {fields} of every handbook line, lets no two lines be the same, and holds every number in a milestone, and the things it names, to the rules and data behind them.
- Three notes in `data/skills.json` keep the tag, because the numbers they explain are still being tuned.

## 2026-12-24 - "Somewhere to Be" and the curio boxes are finished (slice 678)

All 188 draft lines in `data/somewhere_to_be.json` and `data/curios.json` have lost their draft tags. Lines that were already good kept every word; 23 were made clearer.

- The Prove-It Bench now says three rules it had left out: only the first dip in the third bath counts, a clock's gain is the average of its two runs, and a minus sign means the clock lost time.
- Refusals say what to do next, and the hint for the total with the stars alone says plainly why the total must be bigger.
- `tests/test_somewhere_curio_words.gd` keeps the tag out, checks the marks the code fills in, lets no two lines be the same, and holds the numbers in the lines to the game's own.
- Numbers that are still being tuned keep their tag in the two notes.

## 2026-12-24 - The words of Hullabaloo are finished (slice 679)

All 138 draft lines in `data/loudest.json`, `data/hullabaloo.json`, `data/hullabaloo_run.json` and `data/slam_cards.json` have lost their draft tags. Lines that were already good kept every word; 14 were made clearer or more like the person who says them.

- Refusals in the duel and at the bench now point to the quest list, or say what is missing.
- Fizz and Bunting end their duel lines with exclamation marks, as they do everywhere else.
- `tests/test_hullabaloo_words.gd` keeps the tag out, checks the marks the code fills in, lets no two lines be the same, and holds the numbers in the lines, in digits or words, to the game's own.
- Numbers that are still being tuned keep their tag in the notes of the run and the duel.

## 2026-12-25 - The words of the Umbra Society, the knob and the claim are finished (slice 680)

The draft tag is gone from every line a player reads in `data/umbra.json`, `data/knob.json` and `data/claim_case.json`. Most lines were good and stay word for word; 23 were reworded.

- The tag stays only on six notes, for numbers that are still being tuned. No player sees a note.
- A hint has to hold for every wrong answer that brings it up, and may not hand over the answer. Roz's hint about adding the empty hook was false for a hook that reads below zero, so it changed.
- `tests/test_umbra_knob_words.gd` holds the lines to the fields and percent marks the code fills in, to the numbers in the case scripts, and to one line per place. A line with a new number has to be listed.

## 2026-12-25 - The last draft lines in the data files are finished (slice 682)

The draft tag is gone from every line a player reads in the last eight data files that had one: the shuttle and its notice boards, the wax seal, the elevator's last rooms, Kestrel's Long List, two rats, a tortoise and a robot vacuum. Nearly all of the 106 lines were good and stay word for word; seven were reworded.

- The tag stays on notes about numbers that are still being tuned, and on eight design notes in `data/zones.json` that no screen shows.
- The two refusals at the seal now say what is missing: the silk crate comes with the first Larder harvest, and the wax from selling Bram a marmalade drum.
- `tests/test_last_draft_words.gd` keeps the tag out, holds the lines to the fields and percent marks the code fills in and to the game's own numbers, and lets no two lines be the same unless they are listed.

## 2026-12-25 - Two players on one PC are two linked copies of the game (slice 700)

PLAY TOGETHER ON THIS PC on the title screen starts a second copy on another monitor. The first copy hosts for this PC alone and the second joins it like any friend. A split screen would have needed two cameras, two sets of panels and two players in every scene.

- It needs two monitors and a controller. With two controllers each player has one; with one, player 1 uses the keyboard and mouse.
- The second copy keeps its files in `second_player`, a folder inside the first one's user folder. It gets that folder through `APPDATA`, checks it before any other script of the game runs, and closes if its files would be anywhere else.
- `scripts/ui/pads.gd` is the only place that decides which controller, keys and mouse a copy hears. A script that asks `Input` for one directly would hear both players, and a test finds it.
- Two controllers of a kind have the same name, and may have other numbers in the other copy. So a player claims one by pressing a button on it. The first copy alone says whose it is, and in doubt nobody gets it.
- A controller that is unplugged is asked for again with a press. Swapping lets go of both before either is taken.
- The second copy has effects but no music or background sounds. A new looping sound has to be listed in `scripts/autoload/TwoScreens.gd` as one or the other.
- The two copies talk about controllers and closing over a small line of their own. The co-op messages, `PROTOCOL` and the save format did not change.

## 2026-12-26 - The people and places of the side quests are canon (slice 627)

The side quests can add people and places of their own. `docs/canon.md` now names six more neighbors and the places in the fifteen quests, and says what stays there after the players go home. Where the players get a choice, the book leaves it to them.

## 2026-12-27 - The remaining skill rewards (slice 807)

All 18 quiet milestones now have rewards. The host uses the acting player's steps in `data/skills.json`. A step replaces the earlier value for that perk. The vent map at level 5 and both brush shortcuts still work.

- The maze map already shows every passage on arrival. Navigation widens the trail dots so it is easier to retrace a walk. Stray cases have no timer. Bypass gives more presses for both clean and tidy, rounded to whole presses. The host replays a lamp string or case and grades it at its own level for that player. It ignores the grade the guest sends, so a level-up on the way never loses finished work.
- Electrics adds slots to the same daily box. Tidy repairs count as neat from level 30. Archaeology keeps every rare patch and adds one more winning face out of six for the same day's patch.
- A chat gives only 2 friendship points. To make small gains count, Relationships spreads tenths across ten farm days. A higher level keeps each earlier bonus day. Only positive chat and gift gains and chime XP grow. The daily friendship cap stays in place.
- Piloting uses the person booking for every seat. The terminal and host round each seat before adding supplies. The voucher still covers the party. Recovery flights keep their own price.
- The Belt table marks some true weights at the start. The host checks the proof with the same marks. Each set keeps its own answer, including the third set at level 60, which steps by 7 a day so it matches the easy set only one day in nine. The existing daily stamps and lamp mask have room for the extra work. No new fields or commands.

## 2026-12-31 - The first days always name a next thing (slice 1070)

- On days 1 to 4, when no quest, pin, errand or map target leads, the phone's NEXT line and the arrow show the top WHAT NOW? idea. Nothing is chosen for the player. From day 5 on, slice 1142 (below) replaces "it works as before": the newest open story quest leads. The number of days is `early_days` in `data/quest_places.json` [PLACEHOLDER]; slice 1141 (below) gives the idea on the NEXT line its own number, `idea_days`.
- The first clothes picker and the "Your first days" sheet stop the clock while they are open, for solo and host. A guest never stops the host's clock.
- Days 1 to 3 have no dust storm (`Weather.CALM_DAYS`) [PLACEHOLDER]. Later storms stay on the same days as before.
- WHAT NOW? is a row in the actions menu. Until the first calibration is on file, the dome's line names the calibration bench.

## 2026-12-31 - A fair first audit (slice 1071)

- MASA offers Audit Eve on the morning of day 3, not day 4, so there are two days before Vance's first audit on day 5. The message says what traceable means. Calibrations done before the offer count. The 100 CR reward is the same. The Sticky Catch moves from day 2 to day 4, so a morning still brings at most two new things to do.
- The first failed audit costs no trust. `warning_audit_points` in `data/economy.json` goes from -5 to 0 [PLACEHOLDER]. It stays a one-time warning with no fine, and it is still not a clean audit. Later audits are as before.
- In the dome, a tool that has never been calibrated on this farm says it arrived out of date and that this is normal. A tool that goes overdue later keeps the OUT OF TOLERANCE line.

## 2026-12-31 - A guest's own first days (slice 1071)

- The host writes down the farm day when a new guest first joins. It goes in `action_counts` under `joined_farm`, which is saved and sent already, because `SAVED_LATER` may not grow. As with `today:lay_substrate`, its "count" is a day.
- `FirstDays.is_new(farm, player)` answers whether a player is in their first days: the farm is that young, or they came as a guest in the last four days. Help for a person asks it. Storms, audits, prices and quests keep to the farm's day.
- A guest the farm already knew has no day written down, so they count as an old hand. A new name on an old farm counts as new.
- On the phone's NEXT line, an opening quest only leads a new guest on the farm while its step can be done right now. This goes for a guest who joins on days 1 to 4 too. The Long Recal leads them unless its next step is a wait. Its steps that earn credits or levels still lead. When neither leads, the line names their first idea.
- A new guest's phone rings at most twice at wake-up on their first three mornings here, as on a new farm. The ideas that wait for day 5 wait for them too. The late rows of the actions menu keep to the farm: they ask what the farm has done, and two players on one farm should find the same menu.
- On a farm they have not been to, a new guest gets one sheet about what is shared and what is their own. It waits until they are on foot, nothing is open and no key is down. Each PC remembers which farms have shown it.

## 2026-12-31 - Late rows wait until they are close (slice 1071)

On the first morning the actions menu listed 21 rows a new player can't use yet, such as the Loom and the wheel service. Such a row now shows once the farm is near it, has an open quest for it or has used it before, whichever player did that. `scripts/systems/within_reach.gd` has the rules and `data/within_reach.json` the numbers, all placeholders.

- **Only the showing changes.** Keys and controller buttons work as before, and the rows keep their order.
- **A new menu row that only matters later** goes into `WithinReach.GROUPS`. `tests/test_within_reach.gd` then asks for a way that brings it out.

## 2027-01-01 - A late press never counts for the next question (slice 1160)

Two players can have the same side quest page open. When one of them moved the quest on, the other's press used to be judged in the next stage, so a right answer could cost an hour there. Now a guest's `side_step`, `side_read`, `side_answer` and `side_choose` also carry the stage in its synced `side_state`. `FarmCommands.request` adds it, so no page has to. If the host's quest is in another stage, `SideCase.act` changes nothing and answers with the quest's own line, such as the result of the solved question, or with `card/moved_on`.

- **New side quests get this for free.** They no longer need their own number for every answer across stages, or a "together" window to stay safe. Steps repeated inside one stage, such as swings and cuts, still need their own numbers.
- **The stage is optional.** The host's own presses and direct calls leave it out (`SideCase.ANY_STAGE`).
- `tests/test_late_press.gd` walks every registered side quest.

## 2027-01-01 - New customers between the big lab levels (slice 1145)

Eight lab levels from 19 to 37 opened nothing. Each now brings one new customer to the job board. The level-up line on the phone names the customer and the item.

- **`lab_level` on a job** in `data/economy.json` is the lab level that brings it. Levels, pay and minutes are placeholders. All eight need the Trusted band.
- **Three of them need a Tier 2 standard.** One is a voltmeter for the multi-source calibrator and two are torque wrenches for the torque standard. Before this, a Tier 2 standard opened no job. Torque is a new work area, so a lab has to give it a space.
- **The multi-source calibrator is for electrical jobs only.** The temperature jobs on the board are thermometers that need heat at the probe, and the calibrator can't give that.
- **A new customer has a sure place on the board** at that lab level and the next one, until the lab has done the job once. This counts only on days when the lab could take the job, so a missing standard never blocks a place.

## 2027-01-01 - The moons, Hullabaloo and the Belt claim with a controller (slice 1221)

- **The left stick only walks.** In the moon hubs and Hullabaloo it used to step the selection as well, so walking up to a person changed what A would use. The dome keeps its stick, because nobody walks there with it.
- **A uses the nearest thing in reach**, with the usual prompt. The D-pad can still select something farther away. Walking lets go of that selection. The mouse pointer has no say while the controller is in use. The keyboard and mouse work as before.
- **The tether is on X.** It was on D-pad left, which then could not select. X digs on the farm and in the Basalt Tunnels and does nothing on a moon, so no moon button had to move. Holding D-pad left for the tether was the other choice, but a button that does two things depending on how long it is held is harder to explain. The D-pad is now refused for the tether in the key settings, and a saved D-pad button for it goes back to X. If a player had put another action on X that can't share with the tether, that one change goes back to its default.
- **The Belt claim and the Moon's cave had no controller selection or prompt at all.** They have both now. At the claim A never pushes off by itself: the D-pad chooses the grip and A pushes off toward it. What is at the grip in hand, such as the hatch or ore, is used with A alone.
- **A hard push reads the run button** (Shift or L3), not the Shift key. The lines name the button of the device in use.

## 2027-01-01 - The first certificates run out one at a time (slice 1140)

- On a new farm the certificates of the rotary table, the gravimetric kit and the humidity generator run out on days 20, 25 and 30, which are pod days (`first_due_day` in `data/sensor_drift_config.json` [PLACEHOLDER]). Before, all three ran out on day 30. Every later certificate lasts the usual 30 days.
- The calibrated mass set and the radiation dose source are left alone. They do not age until their instruments are in service, so they never ran out together with the other three.
- On a pod morning OIRM sends one phone note that names every standard whose certificate runs out before the next pod. Sending a standard on its due day is in time. The note comes again on later pod mornings while one is still overdue.
- WHAT NOW? has a row for the most urgent one. It comes first while the pod is here. Without a pod it comes only when a certificate has already run out, and it names the courier and the next pod day. It is left out when the farm cannot pay for the trip and during the Long Recal, which has steps of its own.
- An older save keeps its saved due days and gets the note and the row. Nothing new is saved or sent.

## 2027-01-01 - Late lab prizes open sooner (slice 1180)

- At about 2,000 lab XP a day, the levels past 65 take months, so few farms would see the prizes there. Three of them move into the quiet levels between 42 and 60: robot paint 85 to 43, the third robot 65 to 50 and the fourth robot 68 to 58. All of them stay [PLACEHOLDER]. Old saves only gain.
- **Robots don't pay more for coming sooner.** All robots share one round of the tanks, one spool a tank a day, so a third or fourth robot brings in no extra silk.
- **The audit load stays small.** Each robot adds four sensors to the audit list, 130 minutes of bench time a round. New sensors come due after 5 days and settle at 15, so that is about 26 minutes a day in the first week and 9 later. CALIBRATE cards, open since level 42, can take some of it.
- A fifth and later robots use the fourth robot's row, so they open at level 58 too, with Robotics 37 and up. The Robotics lines for levels 60 and 99 now name that lab level.
- The deep belt (78), the deep ice on the outer moons (94) and the recommended levels for both places stay as they are. The recommended levels are Ryan's numbers, and a deep part should not open below them.

## 2027-01-01 - Something for a finished collection (slice 1182)

- The game counts five sets of little things: outpost finds (belt, Frostline, Hullabaloo, Phobos and Deimos), mug puzzles, star pictures, fish and gems. Finishing one used to give nothing. Now a finished set puts a piece on a new shelf in the dome, and one evening three people the farm knows come by with a cake. Halfway there is a phone message.
- **The counts are the farm's**, so what any player found counts once. The shelf says who helped.
- **Fish are a set for each place.** All fish in the game is too much for one goal, so the place closest to done counts, if at least six kinds live there and the farm has caught one that lives nowhere else. Small fry are left out, because the Notebook keeps them a secret until one is caught.
- **The four legendary mug puzzles (a tiny mug inside a big one) are left out.** Somebody who plays all four stands every day has the other 20 after about 25 days, but all 24 only after about 63, and one farm in ten needs more than 130.
- **The shelf leaves outpost finds out** until somebody has been to an outpost, and only sends players to outposts they know.
- **No money and no XP.** The pieces already paid when they were found.
- A set with three or fewer things missing can be one of the ideas on WHAT NOW?, every second day.
- **Old saves get their pieces quietly**, without messages or visits. The mug puzzles are the exception: older saves never kept which ones were solved, so they count from now on, and the shelf says so on a farm where it matters.
- The evening waits for a day without a storm, and only one set is visited in an evening. That day the three visitors aren't in the caves. Everybody else stays where they are. If two sets are finished on one stormy morning, only the first is promised the next clear evening.

## 2027-01-01 - The quests of lab 12 and lab 20 take turns (slice 1146)

Lab level 12 used to open up to four quests on one morning, and level 20 three. Now at most two new ones come a morning, as in the first weeks.

- **Five quests wait in the morning queue** (`"queue": true` in `data/quests.json`): Old Props, Something Knocks Back, Going Up, Bring a Poncho and Someone Stays Down. None of them has a last day.
- **The others at those levels come at once, as before**: Paperwork from Orbit at 12, and Greenhouse Four and the shuttle exam at 20.
- **The next quest of a line never waits in the queue.** Floor by Floor still comes the morning after Going Up is done.
- A farm with five or more quests open gets one from the queue every three days, as the queue always did. A farm that already has these quests keeps them.

## 2027-01-01 - A small skill step at level 20 (slice 1147)

Between level 10 and level 30 most skills gave nothing new. Eight skills whose reward is a percentage now have a small step at level 20 as well.

| Skill | Level 10 | Level 20 | Level 30 |
|---|---|---|---|
| Piloting, shuttle fares | 5 % less | 7.5 % less | 10 % less |
| Relationships, friendship and chime XP | 10 % more | 15 % more | 20 % more |
| Bypass, presses on a stray case | 15 % more | 22 % more | 30 % more |
| Spelunking, lamp reach | 15 % farther | 22 % farther | 30 % farther |
| Climbing, tiring | 10 % slower | 15 % slower | 20 % slower |
| Stamina, tiring when running | 10 % slower | 15 % slower | the same |
| Suit Ops, air | 10 % less | 15 % less | 20 % less |
| Scavenging, chance of an extra item | 10 % | 12 % | 15 % |

- **Levels 10, 30, 60 and 99 give what they gave.** A saved player over level 20 has the step at once: it is worked out from the level, and nothing new is saved.
- **Rewards counted in whole things have no step here**, such as extra lamp strings and the extra weight set.
- The numbers are placeholders in `data/skills.json`.

## 2027-01-01 - Bigger jobs for a big lab (slice 1148)

A large lab had six Accredited jobs among 23 others, so most mornings its big areas had nothing to do. Now there are fourteen, and one offer in three is Accredited.

- **Eight new Accredited jobs**, 290 to 480 CR, at eight lab levels from 46 to 61 that opened nothing. They work like the new customers of slice 1145: the level-up line names them, and they have a sure place on the board at first.
- **Two need a Tier 2 standard**: a voltmeter for the multi-source calibrator and a torque wrench for the torque standard.
- **Two need the rubidium reference.** They are oscillators, in a new work area called frequency. The reference can judge them because it compares frequencies. It can't judge a stopwatch or a clock face, so there is no such job.
- **Nobody sells the rubidium reference.** One is in the last cache of the Olympus Mons vents, and the phone and the offer say so while the lab has none.
- **One offer in three** (`accredited_one_in` in `data/economy.json`) counts from the day the large lab stands. The Accredited jobs take turns among themselves. They don't take the first place, which a new customer may need, or the last, which a recovery job may need.
- A small or medium lab has the board in the old order. All numbers are placeholders.

## 2027-01-01 - The newest open story quest leads the player (slice 1142)

From day 5 the phone named no quest step and showed no arrow unless the player pinned a quest. Now something leads on every day, in this order: an errand, a place picked on the map, a chosen WHAT NOW? idea, the pinned quest, the opening quests and the Long Recal, the newest open story quest, and then the first days' top idea. This replaces the last part of the slice 1070 entry ("from day 5 it works as before").

- **It is worked out each time** (`scripts/quests/quest_lead.gd`). Nothing is pinned, saved or sent for it, so an older save and a guest get it too, and each player has their own. The player's own pin always wins, "Not now" on a quest passes it over, and "Show the way" off hides it.
- **Which one:** story quests come before side quests, lab quests and personal quests. Among those the newest comes first. When two came on the same day, the one that goes on from the quest finished last comes first.
- **A step with nothing to do yet is passed over** and the next quest leads. `waits` in `data/quest_places.json` lists the steps that wait for a day, an hour or Kestrel. A step behind a shut gate or at a pad the farm can't use yet is found from the farm itself. A new quest step that only waits needs a row there.
- **A guest in their first days** (slice 1071) is still not led to an opening quest they can't do right now. The newest open story quest comes next for them too, and then their first idea.
- WHAT NOW? has the same step as its one "Goal" row. The farm map marks its place with a star and the quest's title, also when the map doesn't list that place otherwise.

## 2027-01-01 - The phone says what is next at the lab (slice 1141)

- The phone's lab card has a second line: what the next lab level that opens something opens, the XP left, and what a clean audit gives. Levels that open nothing are skipped, at most two things are named, and the line goes away after the last one. The words are `next` on each row of `lab_gates` in `data/skills.json`. A new row that opens something needs them, and a secret says "something new". A row that only takes a warning away has none.
- When no quest leads, the top WHAT NOW? idea now stands in through day 40 of the farm instead of day 4 (`idea_days` in `data/quest_places.json`) [PLACEHOLDER]. A new guest on an older farm still gets it in their own first days. `early_days` stays 4: it is how long anyone's first days are (`FirstDays`), with their sheet and quiet mornings. "Show the way" off hides the idea. The lab line stays, because it reports progress and points nowhere.
- The ideas are still worked out at most once a second, and no longer while a quest or anything else leads.
- Nothing new is saved or sent. A guest and an older save get both.

## 2027-01-01 - The same for the chapter quests and shared work (slice 1161)

The chapter quests, the pumps, the well, the marmalade table and the turning pieces in the caves are not side quests, so the guard of slice 1160 does not cover them. Most already refuse a second press by themselves. Those that did not (they judged it in the next stage, worked the same half hour twice, turned a valve on, or replaced a new bed) are listed in `LatePress.TAKES`. A guest's press on one of them carries a short key made from its synced farm, and the host refuses it when its own farm gives another key.

- **A new shared press** that is judged, costs something, or turns something on goes into `LatePress.TAKES` if a second one is not already refused, with what it depends on in `key()`. Work that adds to an `hours` count needs no key of its own.
- **Left alone:** presses that are free and only add one more reading or move a mark (both players may listen to one row of Nana's, until one more could send her off), a player's own signature, and a second calibration at the bench, which is a real calibration again.
- **Accepted:** the same wrong answer to Chet from both players costs its quarter of an hour twice. It changes nothing that is saved, so the key can't tell the two apart, and it is not worth a new saved field.
- **Not in a key:** a number that moves by itself, like the dial of the barrel while the pump runs. A guest sees it a second late, so an honest press would be refused.
- `tests/late_walk.gd` plays a story with the other player always one page behind. A new chapter quest gets a walk in `tests/test_late_press_chapters.gd`.

## 2027-01-01 - Dr. Lin's big basket (slice 1181)

- A basket at the end of Bram's stall asks for three or four different things at once, for somebody Lin knows. It starts when the farm has sold 30 crops in spec and gets a new list every 4 days. All numbers are [PLACEHOLDER] in `data/lin_baskets.json`.
- **The next list can be read ahead**, so a player can plant for it. For that reason the farm saves both lists: what they ask for depends on the field, the recipes and the catches of the day they were written.
- **It only asks for things the farm can get:** crops that are open and grow in the time there is, dishes the farm can cook, any fish once somebody has caught one, and a cut gem once the farm has cut one.
- **Lin pays half as much again as her normal price** for each thing, right away. There is no extra prize for filling the basket, and nothing is lost when the time runs out.
- **The host decides.** A press names the list, the line and what the player saw, so a late or second press takes and pays nothing.
- Crops in the basket count as sold in spec and give the same XP as at Lin's. The basket is not a board job and does not count as one.

## 2027-01-01 - The last chapter at 56, and bought goods count half (slice 1230)

Ryan's two answers from the late-game study.

- **The Larder opens at lab level 56**, not 60: about day 100 of the model farm instead of day 120. The row moved up in `lab_gates` (`data/skills.json`), and the quest, the chapter and the phone's "next at the lab" line follow it. The reward stays the same. A farm already between 56 and 60 gets Odalys's call the next time the quests are checked.
- **A purchase earns half its Trading XP.** `xp_buy_share` in `data/trade_rates.json` is 0.5 [PLACEHOLDER]. A sale or a swap earns all of it, because the player gives up goods of their own. The XP of a deal in `data/skills.json` is unchanged, and so is every price. Trading XP already earned stays.
- Nothing new is saved or sent. The host counts the XP.

## 2027-01-01 - Skills that keep growing after level 30 (slice 1187)

After about level 30 the fieldwork and place skills earned the same small XP as on day 1, while each level cost more. Level 45 was months away. Seventeen skills now have two bigger ways to train that open at level 30, and a small reward at level 45.

- **Each new way pays 250 XP, once a day for each player** (Piloting: 300 to Deimos, 400 to the belt or the outer moons). Each belongs to a place met later, so it takes a real trip.
- **Level 45 comes around day 100** for a player who uses the skill. Level 30 is 7,432 XP and level 45 is 32,632. With 150 XP a day from the old ways, level 30 comes near day 50. Both new ways on two days of three add about 330 a day, which makes level 45 near day 102. Skills whose ways can't be used that often take longer: Piloting (flights have open days), Building (stages and upgrades run out), Husbandry (a pair takes over a week) and Metrology Theory (both ways are on the moons).

| Skill | New ways to train | Level 45 |
|---|---|---|
| Field Ops | probe the Ice Caves; water samples in the Flooded Aquifer | the rover's battery drains 5 % slower |
| Earthworks | shore a Colony Mine room; clear loose basalt in the lava tubes | digging wears the rover 10 % less |
| Driving | Olympus Mons caves level 2; Colony Mine level 4 | 5 % less fuel |
| Piloting | Deimos; the belt or the outer moons | fares 12.5 % less |
| Building | a stage of a station project; a big structure or an upgrade | repairs cost 25 % less |
| Spelunking | lava tubes level 4; Valles Marineris level 2 | lamp reaches 40 % farther |
| Climbing | the lower Olympus vent; the Valles crawl | climbing tires 25 % slower |
| Navigation | a marker in the Olympus caves; the Flooded Aquifer level 4 | vent map dots 1.75 times as wide |
| Suit Ops | finds in the Olympus caves; ice cores | 25 % less air |
| Bypass | Deimos crates; cases in the Flooded Aquifer | 40 % more presses on a stray case |
| Electrics | old charges in the Colony Mine; the aquifer pump | 1 more touch on a lamp string is still neat |
| Scavenging | gear in the Flooded Aquifer; scrap in the Colony Mine | 20 % chance of an extra item |
| Archaeology | Valles sediment; colonist cases in the Colony Mine | rare shapes 1.25 times as often |
| Stamina | lava tubes level 3; the stone seam in the mine crawl | running tires 20 % slower |
| Relationships | the people of the Hullabaloo; a friend | 25 % more friendship and chime XP |
| Husbandry | silk from a caught spider's tank; starting a pair | tank beds cost 10 % less |
| Metrology Theory | lost standards on Deimos; station data on Phobos | 3/5 fewer possible weights |

- **Fifteen skills are as they were**, because their jobs already grow with the level: Trading, Prospecting, Hydroponics, Mechanics, Fabrication, Hand Mining, Taming, Cooking, Fishing, Decorating, Smithing, Agronomy, Calibration, Uncertainty and Robotics.
- **Nothing else changed.** Every old way pays what it paid. Suit Ops at level 60 now keeps the 25 % of level 45 instead of 20 %.
- **How it works.** A row of `xp_sources` in `data/skills.json` may name the events that pay it (`on`). The host pays the player who did it (`FieldXp`). The day it last paid is in that player's action counts, so the save has no new part.
- All numbers are placeholders.

## 2027-01-01 - A home that fits each tarantula (slice 1246)

Most of the 17 kinds lived in the same tank, whatever they do in the wild. Each tank in the dome is now one of three homes, furnished for her climate. Ryan approved the look from concept pictures.

- **Her habit picks the shape** (`TankRoom.habit_of`): a low home with a sliding lid for kinds on the ground, a tall one with a front door and a sheet of bark for climbers, and one with deep soil for burrowers, cut open at the glass so the tunnel and the bedroom show.
- **Her own care numbers pick the inside**, by one rule for all kinds: 20 °C or less as her best temperature is frost; otherwise a humidity of 55 % or less is desert, and the rest is jungle. The two limits are `cold_to_c` and `dry_to_pct` in `data/spider_care.json`. A new kind gets its home from its numbers.
- **Burrowers use the burrow.** By day she sits in the bedroom, and from dusk she is half out of the hole. Climbers sleep in a silk tube high on the bark and come down it at dusk. Ground kinds have half a log of cork.
- **Every home keeps the rule of 3 leg spans inside**, and every tank stays on its shelf or cart. The tall homes fit where the climbers already were.
- **The pairing tank** has room for two and no tunnel, so a burrower's pair gets the ground home there.
- The Cobalt Sentinel's own crib is gone; she has the burrow home.
- Nothing new is saved or sent. An old save keeps each animal with her silk, her molt and her bed.
- Decorating choices (slice 1247) and the baby shelf (slice 1248) are not in this slice. Hide, plants and decor are separate parts of each model, so they can be swapped.
