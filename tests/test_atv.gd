extends RefCounted

const Stall := preload("res://tests/test_bram_stall.gd")
const Net := preload("res://tests/test_coop_walkers.gd")
const Electric := preload("res://tests/test_electric_wheels.gd")
const Built := preload("res://tests/test_built_wheels.gd")
const Saves := preload("res://tests/test_save_state.gd")
const Miner: GDScript = preload("res://tests/helpers/miner.gd")
const JobCrop := preload("res://tests/test_job_crop_xp.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CELL := Vector3i(1, 0, 2)
const HOST := "player_1"
const PAL := "player_2"
const T := BuiltWheels.TRAIL
const A := BuiltWheels.ATV
const E := FirstWheels.ELECTRIC
const BUILD := &"build_ride"
const TUNE := &"calibrate_ride"


func _atv_parts(farm: Node, who: String) -> void:
	farm.quest_state["beacon_run"] = {"accepted": 0, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": 0}
	var counts: Dictionary = farm.action_counts.get_or_add(who, {})
	counts["mine_stone_seam"] = {"count": 6, "xp": 0}
	counts["mine_basalt_nodule"] = {"count": 4, "xp": 0}
	counts["dig"] = {"count": 60, "xp": 0}
	counts["calibrate_player"] = {"count": 15, "xp": 0}
	counts["harvest_in_spec"] = {"count": 20, "xp": 0}


func _own_trail(farm: Node, who: String) -> void:
	farm.built_rides.get_or_add(who, {})[T] = [0, 0.0]
	if not FirstWheels.owns(farm.rides, who, T):
		farm._give_ride(who, T)


func _own_atv(farm: Node, who: String) -> void:
	_own_trail(farm, who)
	farm.built_rides[who][A] = [0, 0.0]
	if not FirstWheels.owns(farm.rides, who, A):
		farm._give_ride(who, A)


func test_parts_counts_and_hints() -> String:
	var farm := Saves.new()._make_state()
	var parts: Array = BuiltWheels.RIDES[A].parts
	if parts.size() < 4 or parts.size() > 5:
		farm.free()
		return "ATV should have 4 or 5 parts."
	# Fresh farm: zero progress and every part has a plain hint.
	var empty_have: Dictionary = BuiltWheels.progress(farm, HOST, A)
	if BuiltWheels.earned(empty_have, A) != 0:
		farm.free()
		return "Fresh farm should have 0 ATV parts."
	for part: Dictionary in parts:
		if BuiltWheels.hint(farm, HOST, part).strip_edges() == "":
			farm.free()
			return "Missing hint for " + str(part.id)
	if "lab level" not in BuiltWheels.hint(farm, HOST, parts[0]):
		farm.free()
		return "Low lab level should hint Beacon Run's lab level."
	# Each source counts independently, and away_mining ignores farm-only fissures.
	farm.action_counts[HOST] = {"mine_fissure": {"count": 20, "xp": 0}}
	if BuiltWheels.count(farm, HOST, "away_mining") != 0:
		farm.free()
		return "Farm fissures counted as away mining."
	_atv_parts(farm, HOST)
	farm.action_counts[HOST]["dig"].count = 59
	var before: Dictionary = BuiltWheels.progress(farm, HOST, A)
	var ok: bool = before == {"frame": 1, "axles": 10, "suspension": 59, "steering": 15, "battery": 20}
	ok = ok and BuiltWheels.earned(before, A) == 4
	farm.action_counts[HOST]["dig"].count = 60
	var after: Dictionary = BuiltWheels.progress(farm, HOST, A)
	ok = ok and BuiltWheels.earned(after, A) == 5
	ok = ok and BuiltWheels.news(before, after, A) == ["Suspension earned. 5 of 5 parts for the ATV."]
	# Trail board counts remain intact.
	var trail_have: Dictionary = BuiltWheels.progress(farm, HOST, T)
	ok = ok and trail_have.size() == 4
	farm.free()
	return "" if ok else "ATV part counts, hints, or news failed."


## The counts come from the same calls play uses, per player.
func test_real_work_counts_toward_parts() -> String:
	var jobs := JobCrop.new()
	return jobs._run(func(gs: GameStateScript) -> String:
		var count := func(source: String, who: String) -> int: return BuiltWheels.count(gs, who, source)
		var why: String = Miner.mine(gs, MineCrawl.ID, "stone_seam", PAL)
		if why != "" or count.call("away_mining", PAL) != 1 or count.call("away_mining", HOST) != 0:
			return "Away mining by hand should count for the guest only: " + why
		var counted: int = 1
		for area: String in HandMining.NODES:
			if area != MineCrawl.ID:
				var key: String = "mine_" + str(HandMining.NODES[area][0].id)
				gs.action_counts[PAL].get_or_add(key, {"count": 0, "xp": 0}).count += 1
				counted += 1
				if count.call("away_mining", PAL) != counted:
					return "Mining in %s did not count." % area
		why = gs.dig(Vector3i(12, 0, 12), PAL)
		if why != "" or count.call("dig", PAL) != 1:
			return "Digging new ground did not count: " + why
		jobs._grow(gs, PAL)
		if gs.harvest_crop(CELL, PAL).is_empty() or count.call("harvest_in_spec", PAL) != 1:
			return "An in-spec harvest did not count."
		GameClock.elapsed_days = float(gs.get_sensor(gs.SOIL_PROBE_ID).cal_due_day)
		gs.calibrate(gs.SOIL_PROBE_ID, PAL)
		if count.call("calibrate_player", PAL) != 1:
			return "A due calibration by hand did not count."
		gs.calibrate(gs.SOIL_PROBE_ID, PAL)
		return "" if count.call("calibrate_player", PAL) == 1 else "Calibrating again at once should not count.")


## The frame through placed beacons, the axles through mining rounds.
func test_beacon_run_and_mining_earn_parts() -> String:
	var jobs := JobCrop.new()
	return jobs._run(func(gs: GameStateScript) -> String:
		gs.quest_state["beacon_run"] = {"accepted": 0, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
		for spot: String in LavaHub.SPOTS:
			gs.player_places[HOST] = ["lava_tubes", 0]
			gs.rover_zone = "lava_tubes"
			gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, LavaHub.spot_position(spot))
			var why: String = gs.place_beacon(spot, HOST)
			if why != "":
				return "Could not place %s: %s" % [spot, why]
			QuestEngine.update(gs, [HOST] as Array[String], false)
		gs.player_places[HOST] = [ZonePresence.FARM, 0]
		if BuiltWheels.progress(gs, PAL, A).frame != 1:
			return "Beacon Run did not earn the frame."
		for round_number: int in 10:
			GameClock.elapsed_days += 1.0
			var why: String = Miner.mine(gs, MineCrawl.ID, "stone_seam", PAL)
			if why != "":
				return "Mining round %d failed: %s" % [round_number, why]
		var have: Dictionary = BuiltWheels.progress(gs, PAL, A)
		return "" if have.axles == 10 and BuiltWheels.progress(gs, HOST, A).axles == 0 else "Mining rounds did not earn the axles: %s" % have)


func test_an_unanswered_build_opens_again() -> String:
	var stall := Stall.new()
	return await stall._at_stall(func(ui: BramStallUI) -> String:
		_atv_parts(GameState, HOST)
		_own_trail(GameState, HOST)
		stall._press(ui, "bench")
		return await stall._as_guest(func() -> String:
			# Dropped on the way: the host never built it.
			if not stall._lose(ui, A):
				return "A lost build must lock the row."
			ui.refresh()
			if stall._press(ui, A):
				return "Pressed again at once."
			ui._unknown[A]["since"] = Time.get_ticks_msec() - BramStallUI.BUILD_RETRY_MS
			ui.refresh()
			if not ui._uncertain.is_empty() or ui.hint != "":
				return "A dropped build stayed shut."
			if not stall._lose(ui, A):
				return "The second press did not go out."
			# Built, reply lost: the farm arriving settles it and the row is gone.
			_own_atv(GameState, HOST)
			ui.refresh()
			return "" if ui._unknown.is_empty() and ui._uncertain.is_empty() and not stall._press(ui, A) else "Ownership did not settle the build."))


func test_a_digger_idea_does_not_hide_the_atv() -> String:
	var farm := Saves.new()._make_state()
	_atv_parts(farm, HOST)
	_own_trail(farm, HOST)
	var unfinished: bool = not WhatNow._digger(farm, HOST).is_empty()
	var row: Dictionary = WhatNow._little(farm, HOST, 1, ["atv/build"] as Array[String], "")
	farm.free()
	if not unfinished:
		return "The digger should be unfinished here."
	return "" if row.get("id") == "atv/build" and row.text == "Build your ATV" else "The digger hid the ATV: %s" % row


func test_cannot_build_early_and_build_calibrate_solo_and_guest() -> String:
	return await Stall.new()._at_stall(func(ui: BramStallUI) -> String:
		var stall := Stall.new()
		var bay: Vector3 = BramBay.pose().origin
		CoopWalkers.out[PAL] = [bay.x, bay.y, bay.z, 0.0, 0.0]
		_atv_parts(GameState, HOST)
		_atv_parts(GameState, PAL)
		# Without Trail board: ATV cannot be built, and workbench hides ATV parts.
		if FarmCommands.execute(HOST, BUILD, [A]) == "" or FarmCommands.execute(PAL, BUILD, [A]) == "":
			return "Built ATV without owning the Trail board."
		if not stall._press(ui, "bench"):
			return "Could not open workbench."
		if ui._shown.any(func(row: Dictionary) -> bool: return "ATV" in row.text):
			return "New player saw ATV on workbench before Trail board."
		# Own Trail board, remove one ATV part: still refused.
		_own_trail(GameState, HOST)
		_own_trail(GameState, PAL)
		GameState.action_counts[HOST]["dig"].count = 59
		if FarmCommands.execute(HOST, BUILD, [A]) == "":
			return "Built ATV while short a part."
		GameState.action_counts[HOST]["dig"].count = 60
		# Each player's own parts count: a ready host does not open the guest's build.
		GameState.action_counts[PAL]["dig"].count = 59
		if FarmCommands.execute(PAL, BUILD, [A]) == "":
			return "A guest short a part built on the host's parts."
		GameState.action_counts[PAL]["dig"].count = 60
		# Away from Bram's bay: refused.
		CoopWalkers.out[PAL][0] += 60.0
		if FarmCommands.execute(PAL, BUILD, [A]) == "":
			return "Built ATV away from the bench."
		CoopWalkers.out[PAL][0] = bay.x
		# Build and calibrate solo (HOST) through BramStallUI, and as guest (PAL) via commands.
		var credits_before: int = GameState.credits
		var ore_before: int = GameState.crystal_ore
		ui.refresh()
		if not stall._press(ui, A) or not FirstWheels.owns(GameState.rides, HOST, A):
			return "Host could not build ATV at workbench."
		if FarmCommands.execute(HOST, BUILD, [A]) == "":
			return "Built ATV twice."
		var mode: int = MinigameSettings.mode()
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		var played: Array[String] = []
		ui.calibrate = func(kind: String) -> Array:
			played.append(kind)
			return [80]
		ui.turn()
		var tuned: bool = stall._press(ui, "calibrate_" + A)
		MinigameSettings.set_mode(mode)
		if not tuned or played != [A] or GameState.built_rides[HOST][A][0] != 2 or GameState.built_rides[HOST][T][0] != 0:
			return "The stall did not calibrate the ATV alone: %s %s" % [played, GameState.built_rides[HOST]]
		GameState.built_rides[HOST][A] = [0, 0.0]
		if FarmCommands.execute(PAL, BUILD, [A]) != "" or not FirstWheels.owns(GameState.rides, PAL, A):
			return "Guest could not build ATV."
		for who: String in [HOST, PAL]:
			GameState.drain_ride(who, 600.0, A)
			for grade: int in 4:
				var score: int = [0, 60, 80, 95][grade]
				if FarmCommands.execute(who, TUNE, [A, score]) != "" or GameState.built_rides[who][A] != [grade, 600.0]:
					return "Grade %d failed for %s." % [grade, who]
				var expected_range: float = BuiltWheels.RIDES[A].ranges[grade]
				if not is_equal_approx(GameState.ride_charge(who, A), 1.0 - 600.0 / expected_range):
					return "Wrong ATV range at grade %d." % grade
			for low: int in [60, -1]:
				if FarmCommands.execute(who, TUNE, [A, low]) != "" or GameState.built_rides[who][A][0] != 3:
					return "Lower or skipped round lowered ATV grade."
		return "" if GameState.credits == credits_before and GameState.crystal_ore == ore_before else "ATV cost credits or ore.")


func test_speeds_and_hill_loss_vs_other_rides() -> String:
	var atv_path: float = FirstWheels.speed(A, true, 0.0)
	var atv_open: float = FirstWheels.speed(A, false, 0.0)
	var elec_path: float = FirstWheels.speed(E, true, 0.0)
	var elec_open: float = FirstWheels.speed(E, false, 0.0)
	var trail_path: float = FirstWheels.speed(T, true, 0.0)
	var trail_open: float = FirstWheels.speed(T, false, 0.0)
	if not (elec_path > atv_path and atv_path > trail_path):
		return "Smooth path order wrong: electric=%s atv=%s trail=%s" % [elec_path, atv_path, trail_path]
	if not (atv_open > trail_open and atv_open > elec_open and absf(atv_path - atv_open) <= 0.6):
		return "Open ground speed wrong: atv=%s path=%s trail=%s electric=%s" % [atv_open, atv_path, trail_open, elec_open]
	# Steep hill (35 deg): ATV loses much less speed than every other ride.
	var atv_hill_ratio: float = FirstWheels.speed(A, false, 35.0) / atv_open
	var trail_hill_ratio: float = FirstWheels.speed(T, false, 35.0) / trail_open
	var elec_hill_ratio: float = FirstWheels.speed(E, true, 35.0) / elec_path
	if not (atv_hill_ratio > 0.75 and trail_hill_ratio <= 0.55 and elec_hill_ratio <= 0.55):
		return "Hill loss wrong: atv=%.2f trail=%.2f elec=%.2f" % [atv_hill_ratio, trail_hill_ratio, elec_hill_ratio]
	if FirstWheels.speed(A, false, 35.0) <= FirstWheels.speed(E, true, 35.0):
		return "ATV should climb faster than electric scooter."
	if FirstWheels.speed(A, true, 0.0, true) != 4.0:
		return "Empty ATV should slow to 4.0 m/s."
	# Longer range than Trail board at every grade.
	for grade: int in 4:
		if BuiltWheels.RIDES[A].ranges[grade] <= BuiltWheels.RIDES[T].ranges[grade]:
			return "ATV range should exceed Trail board at grade %d." % grade
	return ""


func test_host_refuses_too_fast_swaps_and_late_joiner() -> String:
	var net := Net.new()
	var helper := Electric.new()
	var w: Node = helper._rider(net)
	# Unowned @atv is refused.
	if helper._say(w, 1.0, 12.0, "@atv", 10):
		return net._end_with("Accepted unowned @atv pose.")
	w.farm.guest_ids["guest"] = PAL
	w.farm.next_player_number = 3
	_own_atv(w.farm, PAL)
	# Valid ATV speed accepted; too-fast (> limit 13.0) refused.
	if not helper._say(w, 1.2, 12.0, "@atv", 100):
		return net._end_with("Rejected valid @atv pose.")
	if helper._say(w, 2.5, 13.5, "@atv", 200):
		return net._end_with("Accepted too-fast @atv pose.")
	# Swap between ATV, Trail board, and Electric scooter: separate batteries.
	var atv_used: float = w.farm.built_rides[PAL][A][1]
	if not helper._say(w, 2.1, 9.5, "@trail", 300):
		return net._end_with("Swap from ATV to Trail board failed.")
	if w.farm.built_rides[PAL][A][1] != atv_used or w.farm.built_rides[PAL][T][1] <= 0.0:
		return net._end_with("Swapping mixed ATV and Trail board batteries.")
	if not helper._say(w, 3.3, 12.0, "@electric", 400):
		return net._end_with("Swap from Trail board to Electric failed.")
	# Empty ATV refuses full speed, accepts push speed (4.0).
	w.farm.drain_ride(PAL, 2400.0, A)
	if helper._say(w, 4.5, 12.0, "@atv", 500) or not helper._say(w, 3.7, 4.0, "@atv", 510):
		return net._end_with("Empty ATV speed check failed.")
	# A late joiner's synced farm has the ATV.
	var bytes: PackedByteArray = FarmSync.capture(w.farm)
	var late: Node = Saves.new()._make_state(7)
	FarmCommands.guest = true
	var join_err: String = FarmSync.join(bytes, late)
	FarmCommands.guest = false
	var sees_atv: bool = join_err == "" and FirstWheels.owns(late.rides, PAL, A) and late.built_rides[PAL].has(A)
	late.free()
	if not sees_atv:
		return net._end_with("Late joiner did not see ATV: " + join_err)
	return net._end_with("")


func test_a_late_joiner_and_their_walker() -> String:
	var net := Net.new()
	var host: Node = net._host()
	var mine: Node = net._walkers(host)
	_own_atv(mine.farm, HOST)
	mine.get_out(HOST, -2.0, 0.0)
	mine.toggle_ride(HOST, A)
	if mine.rolling.get(HOST) != A:
		return net._end_with("The host did not mount.")
	var guest: Node = net._guest(host)
	host.commands.state.rover_transforms[net.GUEST_ID] = Transform3D.IDENTITY
	guest.commands.state.rover_owners[net.GUEST_ID] = PAL
	guest.commands.state.rover_transforms[net.GUEST_ID] = Transform3D.IDENTITY
	var theirs: Node = net._walkers(guest)
	var tell := func(done: Callable) -> bool:
		return net._until(func() -> bool:
			mine.tick(Time.get_ticks_msec())
			return done.call())
	if not tell.call(func() -> bool: return theirs.rolling.get(HOST) == A):
		return net._end_with("The joiner does not see the host riding.")
	mine.toggle_ride(HOST, A)
	if not tell.call(func() -> bool: return not theirs.rolling.has(HOST)):
		return net._end_with("The joiner still sees the host riding after step-off.")
	# The joiner's own walker.
	_own_atv(mine.farm, PAL)
	_own_atv(theirs.farm, PAL)
	mine.get_out(PAL, 2.0, 0.0)
	theirs.went_out(2.0, 0.0)
	# The joiner walks on until the host has heard it.
	var say := func(x: float, done: Callable) -> bool:
		return net._until(func() -> bool:
			theirs.moved(Vector3(x, 0.0, 0.0), 0.0, 4.0)
			return done.call())
	theirs.toggle_ride(PAL, A)
	if theirs.rolling.get(PAL) != A or not say.call(2.5, func() -> bool: return mine.rolling.get(PAL) == A):
		return net._end_with("The joiner's walker is not riding.")
	theirs.toggle_ride(PAL, A)
	if theirs.rolling.has(PAL) or not say.call(3.0, func() -> bool: return not mine.rolling.has(PAL)):
		return net._end_with("Stepping off did not clear the joiner's ride.")
	theirs.toggle_ride(PAL, A)
	if not say.call(3.5, func() -> bool: return mine.rolling.get(PAL) == A):
		return net._end_with("The joiner could not ride again.")
	guest.leave()
	if theirs.rolling.has(PAL) or not net._until(func() -> bool: return not mine.rolling.has(PAL)):
		return net._end_with("Leaving did not clear the joiner's ride.")
	return net._end_with("")


func test_controller_and_real_input_with_every_ride() -> String:
	return preload("res://tests/test_earn_tractor.gd").new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		for kind: String in ["board", "scooter", E]:
			GameState._give_ride(HOST, kind)
		_own_atv(GameState, HOST)
		var bar: FarmToolbar = farm._toolbar
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		bar.sync(false)
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_RIGHT_X
		var push := func(direction: float) -> void:
			for value: float in [direction, 0.0]:
				stick.axis_value = value
				root.push_input(stick.duplicate())
		bar.tools.pick(FarmTools.Tool.HANDS)
		# Back from the hands: the shovel is last, the ATV just before it.
		for tool: FarmTools.Tool in [FarmTools.Tool.SHOVEL, FarmTools.Tool.ATV, FarmTools.Tool.TRAIL]:
			push.call(-0.9)
			if bar.tools.picked() != tool:
				return "The stick missed the %s." % FarmTools.NAMES[tool]
		var seen: Array[int] = []
		for step: int in bar.tools.slots.size():
			push.call(0.9)
			seen.append(bar.tools.picked())
		for tool: int in bar.tools.slots:
			if tool not in seen:
				return "A full turn of the stick missed a slot."
		# Mount by key, dismount by pad: the real events the farm reads.
		var spot := Vector3(4.0, 0.05, 2.0)
		CoopWalkers.out[HOST] = [spot.x, spot.y, spot.z, 0.0, 0.0]
		farm._walkers._own.position = spot
		bar.tools.pick(FarmTools.Tool.ATV)
		for kind: String in ["InputEventKey", "InputEventJoypadButton"]:
			var found: Array = InputMap.action_get_events(&"interact").filter(func(event: InputEvent) -> bool: return event.is_class(kind))
			if found.is_empty():
				return "No %s for the tool." % kind
			var press: InputEvent = found[0].duplicate()
			press.pressed = true
			root.push_input(press)
			var release: InputEvent = press.duplicate()
			release.pressed = false
			root.push_input(release)
			if CoopWalkers.rolling.has(HOST) != (kind == "InputEventKey"):
				return "%s did not %s the ATV: %s" % [kind, "mount" if kind == "InputEventKey" else "leave", farm.verb_target()]
		return "")


func test_charge_range_overnight_and_toolbar() -> String:
	return preload("res://tests/test_earn_tractor.gd").new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		_own_atv(GameState, HOST)
		var bar: FarmToolbar = farm._toolbar
		bar.sync(false)
		if FarmTools.Tool.ATV not in bar.tools.slots:
			return "ATV missing from on-foot toolbar."
		var area := Rect2(0, 0, 640, 576)
		var off: Dictionary[FarmTools.Tool, String] = {}
		bar.present(area, "", off)
		var keys := preload("res://tests/test_toolbar.gd").new()
		# No key of its own: "-" still dips the fuel tank, and the right stick's step reaches it.
		if FarmToolbar._slot_number(FarmTools.Tool.ATV) != "" or FarmToolbar._slot_number(FarmTools.Tool.TRAIL) != "10":
			return "Ride slot numbers wrong."
		var guide := ControlsGuideUI.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(guide)
		guide.open()
		var row: String = ""
		for cell: Dictionary in guide._cells:
			if (cell["keys"] as Label).text == FarmToolbar.ride_hint():
				row = ((cell["keys"] as Label).text + " " + (cell["pads"] as Label).text).to_lower()
		guide.free()
		# "RS" is the guide's short name for the right stick.
		for word: String in ["wheel", "click", "rs left or right"]:
			if word not in row:
				return "The ride row does not name %s: %s" % [word, row]
		if bar.switch(keys._key(KEY_MINUS), area, false) or bar.tools.picked() == FarmTools.Tool.ATV:
			return "Minus key was taken from the fuel tank."
		bar.tools.pick(FarmTools.Tool.TRAIL)
		bar.tools.step(1)
		if bar.tools.picked() != FarmTools.Tool.ATV:
			return "Stepping past the Trail board did not reach the ATV."
		# Click picks ATV.
		bar.tools.pick(FarmTools.Tool.HANDS)
		var at: Vector2 = bar.get_global_transform() * bar.slot_rect(bar._slots.find(FarmTools.Tool.ATV)).get_center()
		if not bar.switch(keys._wheel(MOUSE_BUTTON_LEFT, at), area, false) or bar.tools.picked() != FarmTools.Tool.ATV:
			return "Click did not pick ATV."
		# Driving hides ATV from toolbar.
		bar.sync(true)
		if FarmTools.Tool.ATV in bar.tools.slots:
			return "ATV stayed on toolbar while driving."
		bar.sync(false)
		# Charge drains and recharges overnight.
		GameState.drain_ride(HOST, 1200.0, A)
		if GameState.ride_percent(HOST, A) != 50:
			return "Expected 50%% ATV charge, got %d%%." % GameState.ride_percent(HOST, A)
		GameState._on_day_started(GameClock.get_day_index() + 1)
		if GameState.ride_charge(HOST, A) != 1.0:
			return "ATV did not recharge overnight."
		# Stand-in model and seated pose work without errors.
		CoopWalkers.toggle_ride(HOST, A)
		var walker: Walker = farm._walkers._own
		walker.model.show_gear(HOST)
		walker.model._motion.ride(walker.model, A, 0.05)
		if WalkerModel.RIDE_MODELS[A] != WalkerModel.ATV_MODEL or walker.model._legs[0].rotation.x <= 0.5:
			return "ATV stand-in model or seated pose not applied."
		CoopWalkers.step_off(HOST)
		return "")


func test_save_reload_old_save_and_bad_values() -> String:
	var farm := Saves.new()._make_state()
	farm.guest_ids["guest"] = PAL
	farm.next_player_number = 3
	_atv_parts(farm, PAL)
	farm.beacons_placed.assign(LavaHub.SPOTS.keys())
	var old: Dictionary = farm.farm_to_dict().duplicate(true)
	old.erase("built_rides")
	_own_trail(farm, PAL)
	farm.built_rides[PAL][T] = [2, 100.0]
	var before_atv: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	_own_atv(farm, PAL)
	farm.built_rides[PAL][A] = [3, 2879.5]
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	# Old save loads and credits all 5 ATV parts from existing counts.
	var ok: bool = farm.farm_from_dict(old) == "" and farm.built_rides.is_empty()
	ok = ok and BuiltWheels.earned(BuiltWheels.progress(farm, PAL, A), A) == 5
	if not ok:
		var why: String = "Old save did not load with its ATV parts: %s %s" % [farm.farm_dict_problem(old), BuiltWheels.progress(farm, PAL, A)]
		farm.free()
		return why
	ok = farm.farm_from_dict(before_atv) == "" and farm.built_rides[PAL] == {T: [2, 100.0]} and not FirstWheels.owns(farm.rides, PAL, A)
	ok = ok and BuiltWheels.unlocked(farm, PAL, A)
	if not ok:
		var why: String = "A save from before the ATV did not load: %s" % farm.farm_dict_problem(before_atv)
		farm.free()
		return why
	# Round-trip save restores ATV grade and used meters.
	ok = ok and farm.farm_from_dict(saved) == "" and farm.built_rides[PAL][A] == [3, 2879.5]
	if not ok:
		var why: String = "Round trip lost the ATV: %s" % farm.farm_dict_problem(saved)
		farm.free()
		return why
	# Bad values refused: over-range, negative, NaN, INF, bad grade, ATV without Trail board.
	for pair: Variant in [null, [], [4, 0.0], [-1, 0.0], [0, -1.0], [0, NAN], [0, INF], [0, 2400.1], [3, 2880.1]]:
		ok = ok and farm.farm_dict_problem(saved.merged({"built_rides": {PAL: {T: [0, 0.0], A: pair}}}, true)) != ""
	var no_trail_rides: Dictionary = saved.rides.duplicate(true)
	no_trail_rides[PAL].owned = [A]
	ok = ok and farm.farm_dict_problem(saved.merged({"rides": no_trail_rides, "built_rides": {PAL: {A: [0, 0.0]}}}, true)) != ""
	farm.guest_ids["other"] = "player_3"
	farm.next_player_number = 4
	_own_atv(farm, "player_3")
	farm._forget_a_guest([HOST, PAL] as Array[String])
	ok = ok and FirstWheels.owns(farm.rides, PAL, A) and farm.built_rides[PAL][A] == [3, 2879.5]
	ok = ok and not farm.rides.has("player_3") and not farm.built_rides.has("player_3")
	farm.free()
	return "" if ok else "ATV save, old save credit, bad-value refusal, or guest cleanup failed."
