extends "res://tests/coop_net.gd"

const HOST: String = GameState.HOST_PLAYER_ID
const OTHER: String = "player_2"


func _with_claims(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.25
	var commands: Node = CommandsScript.new()
	var farm: GameStateScript = GameStateScript.new()
	commands.state = farm
	farm.build_registry()
	farm.local_player_id = HOST
	farm.set_world_seed(717171)
	var result: String = body.call(farm, commands)
	CoopWalkers.out.clear()
	commands.free()
	farm.free()
	GameClock.elapsed_days = held
	return result


func _arrive(farm: GameStateScript, who: String) -> void:
	farm.shuttle_trips[who] = { "moon": BeltDepth.ZONE, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
	farm._set_place(who, BeltDepth.ZONE, 0)


func test_seeded_claims_and_reachable_grips() -> String:
	for depth: int in range(1, BeltDepth.MAX_DEPTH + 1):
		var a: Dictionary = BeltDepth.layout(424242, depth, 5)
		if a.is_empty() or a != BeltDepth.layout(424242, depth, 5):
			return "Same seed, claim and day must produce the same layout."
		var holds: Array[Vector3] = a["holds"]
		if holds == BeltDepth.layout(424242, depth, 6)["holds"]:
			return "The handhold layout should reseed at dawn."
		for index: int in range(1, holds.size()):
			if holds[index - 1].distance_to(holds[index]) > DriftMotion.TETHER_LEN_M:
				return "A neighbouring grip must be within tether range."
	return ""


func test_host_refuses_outside_stale_duplicate_and_taken_finds() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		var day: int = GameClock.get_day_index()
		var fid: String = ZoneDepth.find_id(0, 1)
		var take: Array = [fid, day]
		var outside: String = Shuttle.text("belt_claim_wrong")
		if commands.execute(HOST, &"take_belt_find", take) != outside:
			return "The host must refuse finds claimed from the farm."
		_arrive(farm, HOST)
		if commands.execute(HOST, &"take_belt_find", take) != outside:
			return "The host must refuse finds claimed from the hub."
		if commands.execute(HOST, &"change_belt_depth", [2]) == "":
			return "The hub hatch must enter the first claim."
		if commands.execute(HOST, &"change_belt_depth", [1]) != "":
			return "The first claim should be reachable from the hub."
		if commands.execute(HOST, &"take_belt_find", [fid, day - 1]) != Shuttle.text("belt_claim_stale"):
			return "The host must refuse a request from yesterday's layout."
		if commands.execute(HOST, &"take_belt_find", [ZoneDepth.find_id(0, 2), day]) != Shuttle.text("belt_claim_missing"):
			return "The host must refuse a sample from another claim."
		if commands.execute(HOST, &"take_belt_find", [fid, day, OTHER]) == "":
			return "The connection must supply the player identity."
		var before: int = farm.credits
		var already: String = Shuttle.text("belt_claim_taken")
		if commands.execute(HOST, &"take_belt_find", take) != "" or commands.execute(HOST, &"take_belt_find", take) != already:
			return "A duplicate pickup must pay only once."
		_arrive(farm, OTHER)
		if commands.execute(OTHER, &"change_belt_depth", [1]) != "" or commands.execute(OTHER, &"take_belt_find", take) != already:
			return "A second traveller must see the same taken sample."
		if farm.credits != before + BeltDepth.reward_credits(1):
			return "The shared wallet should receive exactly one reward."
		return ""
	)


func test_air_carries_between_claims_and_spent_suit_stops_finds() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		_arrive(farm, HOST)
		if farm.cold_since.has(HOST) or commands.execute(HOST, &"change_belt_depth", [1]) != "":
			return "Air should start at claim entry, with none used at the hub."
		var entered: float = farm.cold_since.get(HOST, -1.0)
		var day: int = GameClock.get_day_index()
		GameClock.elapsed_days += Shuttle.number("belt_air_hours", 6.0) / 24.0
		if commands.execute(HOST, &"change_belt_depth", [2]) != "" or farm.cold_since.get(HOST) != entered:
			return "Changing claims should keep the air stamp."
		if commands.execute(HOST, &"take_belt_find", [ZoneDepth.find_id(0, 2), day]) != BeltDepth.air_out_reply():
			return "A spent suit must stop finds."
		commands.execute(HOST, &"change_belt_depth", [1])
		commands.execute(HOST, &"change_belt_depth", [0])
		if farm.cold_since.has(HOST):
			return "The hub should pause air usage."
		commands.execute(HOST, &"change_belt_depth", [1])
		if not BeltDepth.air_is_out(farm.cold_of(HOST)):
			return "A quick return must preserve used air."
		commands.execute(HOST, &"change_belt_depth", [0])
		GameClock.elapsed_days += Shuttle.number("belt_air_grace_hours", 0.75) / 24.0 + 0.01
		commands.execute(HOST, &"change_belt_depth", [1])
		return "" if is_zero_approx(farm.cold_of(HOST)) else "The hub should refill air after the grace."
	)


## The wait that an empty suit asks for is the one the game uses, also after the number is tuned.
func test_an_empty_suit_says_how_long_to_wait() -> String:
	var shuttle: Dictionary = DataManager.get_value(Shuttle.TABLE, Shuttle.PATH.trim_suffix("/"))
	var problem: String = ""
	for case: Array in [["belt_air_grace_hours", BeltDepth.air_out_reply, BeltDepth.within_grace], ["moon_cold_grace_hours", MoonDepth.cold_out_reply, MoonDepth.within_grace]]:
		var held: float = shuttle[case[0]]
		for hours: float in [held, 2.5]:
			shuttle[case[0]] = hours
			var said: String = case[1].call()
			if not said.contains("just over %s of game time" % Shuttle.span_text(hours)) or said.contains("%"):
				problem = "With %s h it says: %s" % [hours, said]
			elif not case[2].call(1.0, 1.0 + (hours - 0.01) / 24.0) or case[2].call(1.0, 1.0 + (hours + 0.01) / 24.0):
				problem = "%s h isn't the wait." % hours
		shuttle[case[0]] = held
	return problem


func test_saved_finds_round_trip_prune_reset_and_sync() -> String:
	return _with_claims(func(farm: GameStateScript, _commands: Node) -> String:
		var day: int = GameClock.get_day_index()
		var fid: String = ZoneDepth.find_id(0, 3)
		farm.belt_finds_taken = { "day": day, "ids": [fid] }
		var saved: Dictionary = farm.farm_to_dict()
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var problem: String = other.farm_from_dict(saved)
		if problem == "" and other.belt_finds_taken_today() != [fid]:
			problem = "The saved find should round-trip."
		if problem == "":
			other.belt_finds_taken.clear()
			var shown: Array = []
			other.belt_finds_changed.connect(func() -> void: shown.append(true))
			var bytes: PackedByteArray = FarmSync.capture(farm)
			var was_guest: bool = FarmCommands.guest
			FarmCommands.guest = true
			var sync_error: String = FarmSync.update(bytes, other)
			FarmCommands.guest = was_guest
			if sync_error != "" or shown.is_empty() or other.belt_finds_taken_today() != [fid]:
				problem = "FarmSync must deliver the taken find and notify the claim. " + sync_error
		if problem == "":
			var old: Dictionary = saved.duplicate(true)
			old.erase("belt_finds_taken")
			if other.farm_from_dict(old) != "" or not other.belt_finds_taken.is_empty():
				problem = "A save from before belt finds must load with an empty taken list."
		if problem == "":
			other.belt_finds_taken = saved["belt_finds_taken"].duplicate(true)
			other.new_farm()
			if not other.belt_finds_taken.is_empty():
				problem = "A new farm must start with no taken finds."
		if problem == "":
			GameClock.elapsed_days += 1.0
			var load_error: String = other.farm_from_dict(saved)
			if load_error != "" or not other.belt_finds_taken.is_empty() or not farm.farm_to_dict()["belt_finds_taken"].is_empty():
				problem = "Both save and load must prune yesterday's finds. " + load_error
		if problem == "":
			saved["belt_finds_taken"]["ids"] = [fid, fid]
			if SaveGame.data_problem({ "farm": saved, "clock": { "elapsed_days": GameClock.elapsed_days } }) == "":
				problem = "The save validator must reject duplicated find IDs."
		other.free()
		return problem
	)


func test_drift_miss_charges_the_host_clock() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		_arrive(farm, HOST)
		commands.execute(HOST, &"change_belt_depth", [1])
		var drift := DriftWalker.new()
		drift.holds.assign(BeltDepth.layout(farm.world_seed, 1, GameClock.get_day_index())["holds"])
		drift.hold_on(0)
		drift.missed.connect(func(_cost: int) -> void: commands.execute(HOST, &"miss_belt_catch", []))
		var before: float = GameClock.elapsed_days
		drift.push_off(drift.holds[1] - drift.position, 1.0)
		drift.tick(Vector3.ZERO, 10.0)
		var cost: float = (GameClock.elapsed_days - before) * 24.0 * 60.0
		drift.free()
		return "" if is_equal_approx(cost, float(DriftMotion.miss_cost_min(1))) else "A missed grip must cost game time once."
	)


func test_hub_hatch_and_claim_scene_follow_host_depth() -> String:
	var who: String = GameState.local_player_id
	var places: Dictionary = GameState.player_places.duplicate(true)
	var trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var cold: Dictionary = GameState.cold_since.duplicate(true)
	var kept: Dictionary = GameState._cold_kept.duplicate(true)
	var depth: int = BeltClaim.local_depth
	var arrive: bool = BeltHub.arrive_at_claim_hatch
	var tree: SceneTree = Engine.get_main_loop()
	_arrive(GameState, who)
	var hub: BeltHub = (load(SceneSwitcher.BELT_SCENE) as PackedScene).instantiate()
	BeltHub.arrive_at_claim_hatch = true
	tree.root.add_child(hub)
	var paths: Array[String] = []
	hub.change_scene = func(path: String) -> void: paths.append(path)
	hub._on_hatch()
	var problem: String = ""
	if paths != [BeltClaim.SCENE_PATH] or GameState.depth_of(who) != 1:
		problem = "The hub hatch must authorize entry and open the claim scene."
	else:
		var claim: BeltClaim = (load(BeltClaim.SCENE_PATH) as PackedScene).instantiate()
		claim.change_scene = hub.change_scene
		tree.root.add_child(claim)
		claim.drift.hold_on(claim.drift.holds.size() - 1)
		claim._move_claim(2, claim.drift.anchor)
		if GameState.depth_of(who) != 2 or ZonePresence.for_scene(BeltClaim.SCENE_PATH) != [BeltDepth.ZONE, 2]:
			problem = "The down hatch must synchronize depth and the scene's place."
		else:
			claim._move_claim(1, 0)
			claim.drift.hold_on(0)
			claim._move_claim(0, 0)
			if GameState.depth_of(who) != 0 or paths.back() != SceneSwitcher.BELT_SCENE:
				problem = "The up hatch must lead back to the pressurized hub."
		claim.free()
	hub.free()
	GameState.player_places = places
	GameState.shuttle_trips = trips
	GameState.cold_since = cold
	GameState._cold_kept = kept
	BeltClaim.local_depth = depth
	BeltHub.arrive_at_claim_hatch = arrive
	return problem


func test_review_guards_for_misses_repeats_and_resync() -> String:
	for action: StringName in [&"take_belt_find", &"change_belt_depth", &"miss_belt_catch"]:
		if not action in FarmCommands.ACTIONS or not action in FarmCommands.ON_A_MOON or action in FarmCommands.NO_WAKE:
			return "Belt commands must be registered, moon-only and wake sleepers."
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		if commands.execute(HOST, &"miss_belt_catch", []) != Shuttle.text("belt_claim_wrong"):
			return "A miss without a belt trip must be refused."
		_arrive(farm, HOST)
		if commands.execute(HOST, &"miss_belt_catch", []) != Shuttle.text("belt_claim_wrong"):
			return "A miss at the pressurized hub must be refused."
		if commands.execute(HOST, &"change_belt_depth", [1]) != "":
			return "The first hatch from the hub must be accepted."
		if commands.execute(HOST, &"change_belt_depth", [1]) != "" or farm.depth_of(HOST) != 1:
			return "A repeated depth change must be a harmless no-op."
		var now: Array[int] = [5000]
		farm.belt_clock = func() -> int: return now[0]
		var before: float = GameClock.elapsed_days
		if commands.execute(HOST, &"miss_belt_catch", []) != "":
			return "The first miss in a claim must be accepted."
		if commands.execute(HOST, &"miss_belt_catch", []) != Shuttle.text("belt_claim_miss_wait"):
			return "A second miss straight after the first must be refused."
		var cost: float = (GameClock.elapsed_days - before) * 24.0 * 60.0
		if not is_equal_approx(cost, float(DriftMotion.miss_cost_min(1))):
			return "Only the accepted miss may charge the clock."
		now[0] += GameStateScript.BELT_MISS_GAP_MS - 1
		if commands.execute(HOST, &"miss_belt_catch", []) != Shuttle.text("belt_claim_miss_wait"):
			return "A miss just inside the gap must still be refused."
		now[0] += 1
		if commands.execute(HOST, &"miss_belt_catch", []) != "":
			return "A miss after the gap must be accepted again."
		_arrive(farm, OTHER)
		commands.execute(OTHER, &"change_belt_depth", [1])
		if commands.execute(OTHER, &"miss_belt_catch", []) != "":
			return "The gap is per player: a second traveller's first miss is accepted."
		farm.forget_place(HOST)
		if farm._belt_miss_at.has(HOST):
			return "A player who leaves must lose their miss stamp."
		_arrive(farm, HOST)
		commands.execute(HOST, &"change_belt_depth", [1])
		if commands.execute(HOST, &"miss_belt_catch", []) != "":
			return "A fresh arrival carries no stamp from before."
		if BeltDepth.depth_in(commands.execute(HOST, &"report_place", [BeltDepth.ZONE, 2])) != 1:
			return "A report may not move a traveller deeper."
		if commands.execute(HOST, &"report_place", [BeltDepth.ZONE, 0]) != "" or farm.depth_of(HOST) != 0:
			return "A depth-0 report must resync the traveller to the hub."
		return ""
	)


func test_day_zero_is_valid_and_a_float_day_matches_the_phobos_rule() -> String:
	if BeltDepth.taken_problem({ "day": 0, "ids": [] }) != "":
		return "Day 0 must be accepted."
	var as_float: Dictionary = { "day": 3.0, "ids": [] }
	if BeltDepth.taken_problem(as_float) == "":
		return "A float day is refused, as the Phobos list refuses it."
	# Saves are binary (var_to_bytes), so a day stays an int; belt and Phobos must agree.
	if (BeltDepth.taken_problem(as_float) == "") != (PhobosDepth.taken_problem(as_float) == ""):
		return "A float day must be treated as the Phobos list treats it."
	if BeltDepth.taken_problem({ "day": -1, "ids": [] }) == "":
		return "A negative day must be refused."
	return ""


func test_the_02_rescue_and_return_morning_in_a_claim_leave_no_free_way_home() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		var day: int = GameClock.get_day_index()
		_arrive(farm, HOST)
		commands.execute(HOST, &"change_belt_depth", [1])
		commands.execute(HOST, &"change_belt_depth", [2])
		var wallet: int = farm.credits
		if farm.report_place(ZonePresence.FARM, 0, HOST) == "" or farm.place_of(HOST) != BeltDepth.ZONE:
			return "A report must not be a free way home from a claim."
		if farm.go_to_bed(HOST) != Shuttle.text("belt_claim_hub"):
			return "A claim is no bed: the traveller must go up to the hub first."
		GameClock.elapsed_days = TunnelRecall.at_hour(day + 1, 2.0)
		farm._end_due_trips()
		farm._tick_recall()
		farm._tick_expeditions()
		if farm.place_of(HOST) != BeltDepth.ZONE or farm.depth_of(HOST) != 2 or not farm.shuttle_trips.has(HOST) or farm.credits != wallet:
			return "02:00 must neither rescue nor charge a traveller in a claim: %s, %d CR" % [farm.player_places.get(HOST), farm.credits]
		GameClock.elapsed_days = float(farm.shuttle_trips[HOST]["ends_at"])
		farm._end_due_trips()
		if farm.shuttle_trips.has(HOST) or farm.place_of(HOST) != ZonePresence.FARM or farm.depth_of(HOST) != 0 or farm.credits != wallet:
			return "The return morning brings a claim's traveller home, free, at depth 0: %s" % [farm.player_places.get(HOST)]
		if farm.cold_since.has(HOST):
			return "Home, the suit's air stamp must be gone."
		return ""
	)


func test_the_camp_bed_wakes_a_sleeper_before_the_hatch_and_no_one_enters_a_claim_asleep() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		if not &"change_belt_depth" in FarmCommands.BELOW_ONLY:
			return "The hatch is a below-only command (a stale one from the farm must not wake anyone)."
		_arrive(farm, HOST)
		farm._campers[HOST] = true
		CoopBeds.in_bed.append(HOST)
		var asleep: bool = farm.is_camping(HOST)
		# The hub is the belt place, not the farm or dome, so the hatch counts as an act: it
		# gets the sleeper up first, then moves them. Nobody enters a claim asleep.
		var result: Variant = commands.execute(HOST, &"change_belt_depth", [1])
		var woke: bool = not HOST in CoopBeds.in_bed and not farm.is_camping(HOST)
		CoopBeds.in_bed.erase(HOST)
		farm._campers.erase(HOST)
		if not asleep or result != "" or not woke or farm.depth_of(HOST) != 1:
			return "A sleeper at the camp is woken by the hatch and then enters: %s, asleep %s, woke %s" % [result, asleep, woke]
		return ""
	)


func test_the_hub_pauses_air_and_a_return_inside_the_grace_is_not_charged() -> String:
	return _with_claims(func(farm: GameStateScript, commands: Node) -> String:
		var hub_h: float = 0.5 / 24.0  # half an hour at the hub, inside the 0.75 h grace
		for use_report: bool in [false, true]:
			farm.forget_place(HOST)
			_arrive(farm, HOST)
			commands.execute(HOST, &"change_belt_depth", [1])
			GameClock.elapsed_days += 2.0 / 24.0
			var used: float = farm.cold_of(HOST)
			if used <= 0.0:
				return "Two hours in a claim must use some air: %s %s %s." % [use_report, farm.player_places.get(HOST), farm.cold_since.get(HOST)]
			# Up to the hub by the hatch command or by the scene's depth-0 report: the same books.
			if use_report:
				commands.execute(HOST, &"report_place", [BeltDepth.ZONE, 0])
			else:
				commands.execute(HOST, &"change_belt_depth", [0])
			if farm.cold_since.has(HOST) or not farm._cold_kept.has(HOST):
				return "Leaving a claim must set the air aside (report %s)." % use_report
			GameClock.elapsed_days += hub_h
			if farm.cold_of(HOST) != 0.0:
				return "The hub must show no air in use."
			commands.execute(HOST, &"change_belt_depth", [1])
			if not is_equal_approx(farm.cold_of(HOST), used):
				return "Time at the hub must not be charged on return: %f then %f (report %s)." % [used, farm.cold_of(HOST), use_report]
		return ""
	)


func _scene_state() -> Dictionary:
	return {
		"places": GameState.player_places.duplicate(true), "trips": GameState.shuttle_trips.duplicate(true),
		"cold": GameState.cold_since.duplicate(true), "kept": GameState._cold_kept.duplicate(true),
		"depth": BeltClaim.local_depth, "arrive": BeltHub.arrive_at_claim_hatch, "pending": BeltHub.hatch_pending,
	}


func _restore_scene_state(held: Dictionary) -> void:
	GameState.player_places = held["places"]
	GameState.shuttle_trips = held["trips"]
	GameState.cold_since = held["cold"]
	GameState._cold_kept = held["kept"]
	BeltClaim.local_depth = held["depth"]
	BeltHub.arrive_at_claim_hatch = held["arrive"]
	BeltHub.hatch_pending = held["pending"]
	ZonePresence.reset_reports()


func test_both_scenes_build_and_run_a_frame() -> String:
	var held: Dictionary = _scene_state()
	var who: String = GameState.local_player_id
	var tree: SceneTree = Engine.get_main_loop()
	_arrive(GameState, who)
	var problem: String = ""
	BeltHub.arrive_at_claim_hatch = true
	var hub: BeltHub = (load(SceneSwitcher.BELT_SCENE) as PackedScene).instantiate()
	tree.root.add_child(hub)
	hub._process(0.016)
	hub._process(0.016)
	var expected: Vector3 = BeltHub.BELT_SPOTS["Hatch"] + BeltHub.HATCH_ARRIVE_OFFSET
	if hub.hatch_click == null or hub.walker == null or hub.walker.position.distance_to(expected) > 0.01:
		problem = "The hub must build its hatch and stand the walker at the hatch after a claim."
	elif BeltHub.arrive_at_claim_hatch:
		problem = "The arrive-at-hatch flag must be spent."
	BeltClaim.local_depth = 2
	var claim: BeltClaim = (load(BeltClaim.SCENE_PATH) as PackedScene).instantiate()
	tree.root.add_child(claim)
	if problem == "":
		claim._process(0.016)
		var once: String = claim._clock.text
		claim._process(0.016)
		claim._physics_process(0.016)
		if claim.drift == null or claim.camera == null or claim.drift.depth != 2 or claim.drift.holds.is_empty():
			problem = "The claim must build its walker, camera and grips."
		elif claim._clock.text != once or not once.contains(Shuttle.text("belt_claim_title") % [2, "0 %"]):
			problem = "The claim's clock line must be rebuilt each frame, not grow: '%s' then '%s'" % [once, claim._clock.text]
	claim.free()
	hub.free()
	_restore_scene_state(held)
	return problem


func test_a_refused_report_makes_the_scene_adopt_the_host_depth() -> String:
	var held: Dictionary = _scene_state()
	var who: String = GameState.local_player_id
	var tree: SceneTree = Engine.get_main_loop()
	_arrive(GameState, who)
	var paths: Array[String] = []
	var go: Callable = func(path: String) -> void: paths.append(path)
	var problem: String = ""
	# The host puts the player in claim 2 (a hatch reply was lost); the claim scene thinks 1.
	GameState.change_belt_depth(1, who)
	GameState.change_belt_depth(2, who)
	BeltClaim.local_depth = 1
	var claim: BeltClaim = (load(BeltClaim.SCENE_PATH) as PackedScene).instantiate()
	claim.change_scene = go
	tree.root.add_child(claim)
	if BeltDepth.depth_in(GameState.report_place(BeltDepth.ZONE, 1, who)) != 2:
		problem = "A stale depth report must be refused."
	else:
		BeltClaim.adopt_host_depth(claim)
		if BeltClaim.local_depth != 2 or claim.drift.depth != 2 or not paths.is_empty():
			problem = "The claim must rebuild at the host's depth and stay in the scene."
	if problem == "":
		# A refusal seen by the report sender repairs the static depth (the scene is not the tree's here).
		BeltClaim.local_depth = 1
		ZonePresence.reset_reports()
		await ZonePresence.report_scene(BeltClaim.SCENE_PATH, tree, 0, 0.0)
		if BeltClaim.local_depth != 2:
			problem = "A refused report must make the client adopt the host's depth."
	if problem == "":
		# The host says the hub: the claim leaves for it.
		GameState.change_belt_depth(1, who)
		GameState.change_belt_depth(0, who)
		BeltClaim.adopt_host_depth(claim)
		if paths != [SceneSwitcher.BELT_SCENE]:
			problem = "A claim whose host depth is 0 must go back to the hub: %s" % [paths]
	claim.free()
	if problem == "":
		# The hub, with the host in claim 3: it goes down to the claim.
		GameState.change_belt_depth(1, who)
		GameState.change_belt_depth(2, who)
		GameState.change_belt_depth(3, who)
		var hub: BeltHub = (load(SceneSwitcher.BELT_SCENE) as PackedScene).instantiate()
		hub.change_scene = go
		tree.root.add_child(hub)
		paths.clear()
		BeltClaim.adopt_host_depth(hub)
		if paths != [BeltClaim.SCENE_PATH] or BeltClaim.local_depth != 3:
			problem = "A hub whose host depth is 3 must open claim 3: %s, %d" % [paths, BeltClaim.local_depth]
		hub.free()
	_restore_scene_state(held)
	return problem


func test_a_late_hub_report_waits_for_the_hatch_then_is_sent() -> String:
	var held: Dictionary = _scene_state()
	var who: String = GameState.local_player_id
	var tree: SceneTree = Engine.get_main_loop()
	_arrive(GameState, who)
	GameState.change_belt_depth(1, who)
	# The hatch request was accepted; the hub scene's (belt, 0) report is still waiting.
	BeltHub.hatch_pending = true
	ZonePresence.reset_reports()
	var says: Array = ZonePresence.for_scene(SceneSwitcher.BELT_SCENE)
	ZonePresence.report_scene(SceneSwitcher.BELT_SCENE, tree, 0, 0.0)
	await tree.create_timer(ZonePresence.HATCH_WAIT_S * 2.5).timeout
	var held_at: int = GameState.depth_of(who)
	# The hatch is refused or lost: the pending flag clears and the held report goes out by itself.
	BeltHub.hatch_pending = false
	await tree.create_timer(ZonePresence.HATCH_WAIT_S * 2.5).timeout
	var after: int = GameState.depth_of(who)
	_restore_scene_state(held)
	if says != [BeltDepth.ZONE, 0]:
		return "The hub scene must report (belt, 0): %s" % [says]
	if held_at != 1:
		return "A hub report must wait while the hatch request is pending (host depth %d)." % held_at
	return "" if after == 0 else "Once the hatch is answered the held hub report must be sent (host depth %d)." % after


func test_a_hub_freed_mid_request_does_not_leave_the_pending_flag_set() -> String:
	var held: Dictionary = _scene_state()
	var tree: SceneTree = Engine.get_main_loop()
	_arrive(GameState, GameState.local_player_id)
	var hub: BeltHub = (load(SceneSwitcher.BELT_SCENE) as PackedScene).instantiate()
	tree.root.add_child(hub)
	BeltHub.hatch_pending = true  # a request in flight that the freed hub will never finish
	tree.root.remove_child(hub)
	var cleared: bool = not BeltHub.hatch_pending
	hub.free()
	_restore_scene_state(held)
	return "" if cleared else "Leaving the tree must clear the pending hatch flag."


func test_the_refusal_carries_the_host_depth_so_a_stale_table_does_not_matter() -> String:
	var held: Dictionary = _scene_state()
	var who: String = GameState.local_player_id
	var tree: SceneTree = Engine.get_main_loop()
	if BeltDepth.depth_in(BeltDepth.step_refusal(2)) != 2 or BeltDepth.depth_in(Shuttle.text("belt_claim_step")) != -1 or BeltDepth.depth_in("nope") != -1:
		return "The refusal must carry its depth and nothing else must parse as one."
	BeltClaim.local_depth = 1
	var claim: BeltClaim = (load(BeltClaim.SCENE_PATH) as PackedScene).instantiate()
	tree.root.add_child(claim)
	# This machine's table is stale (it still says the farm): the refusal's depth is used.
	GameState.player_places[who] = [ZonePresence.FARM, 0]
	BeltClaim.adopt_host_depth(claim, 2)
	var problem: String = ""
	if BeltClaim.local_depth != 2 or claim.drift.depth != 2:
		problem = "The claim must adopt the depth the refusal carried."
	else:
		# And the scene is found through the tree when none is passed.
		var was: Node = tree.current_scene
		tree.current_scene = claim
		BeltClaim.adopt_host_depth(null, 3)
		tree.current_scene = was
		if claim.drift.depth != 3:
			problem = "With no scene passed the tree's current scene must be rebuilt."
	claim.free()
	_restore_scene_state(held)
	return problem


func test_a_claim_stays_locked_past_the_host_gap_after_a_miss() -> String:
	var held: Dictionary = _scene_state()
	var who: String = GameState.local_player_id
	var tree: SceneTree = Engine.get_main_loop()
	var clock: float = GameClock.elapsed_days
	_arrive(GameState, who)
	GameState.change_belt_depth(1, who)
	BeltClaim.local_depth = 1
	var claim: BeltClaim = (load(BeltClaim.SCENE_PATH) as PackedScene).instantiate()
	tree.root.add_child(claim)
	claim._on_missed(15)
	var problem: String = ""
	if not claim._busy:
		problem = "The claim must be locked while a miss is reported."
	await tree.create_timer(float(GameState.BELT_MISS_GAP_MS) / 1000.0).timeout
	if problem == "" and not claim._busy:
		problem = "The lockout must outlast the host's gap."
	await tree.create_timer(float(BeltClaim.MISS_MARGIN_MS + 200) / 1000.0).timeout
	if problem == "" and claim._busy:
		problem = "The lockout must end after the gap and its margin."
	claim.free()
	GameClock.elapsed_days = clock
	_restore_scene_state(held)
	return problem


func test_a_refusal_off_the_belt_carries_no_depth_and_the_prefix_is_not_display_text() -> String:
	var held: Dictionary = _scene_state()
	var who: String = GameState.local_player_id
	var plain: String = Shuttle.text("belt_claim_step")
	_arrive(GameState, who)
	GameState.change_belt_depth(1, who)
	var on_belt: String = GameState.report_place(BeltDepth.ZONE, 2, who)
	GameState.player_places[who] = [ZonePresence.FARM, 0]
	var refused: String = GameState.report_place(BeltDepth.ZONE, 2, who)
	var problem: String = ""
	if BeltDepth.depth_in(on_belt) != 1:
		problem = "On the belt at depth 1 a report for 2 must be refused with depth 1 (got '%s')." % on_belt
	elif refused != plain:
		problem = "A player the host has off the belt must get the plain refusal (got '%s')." % refused
	elif BeltDepth.refusal_text(on_belt) != plain or BeltDepth.refusal_text(plain) != plain:
		problem = "The depth prefix must strip back to the plain display text."
	_restore_scene_state(held)
	return problem


func test_the_sender_keeps_a_refusal_as_plain_display_text() -> String:
	var held: Dictionary = _scene_state()
	var who: String = GameState.local_player_id
	var tree: SceneTree = Engine.get_main_loop()
	_arrive(GameState, who)
	GameState.change_belt_depth(1, who)
	ZonePresence.reset_reports()
	ZonePresence.last_refusal = ""
	BeltClaim.local_depth = 2
	await ZonePresence.report_scene(BeltClaim.SCENE_PATH, tree, 0, 0.0)
	var shown: String = ZonePresence.last_refusal
	_restore_scene_state(held)
	return "" if shown == Shuttle.text("belt_claim_step") else "A refusal must be kept without its prefix (got '%s')." % shown


## The hub's accepted hatch: the hub leaves first (flag clears), then the claim reports.
func _accepted_hatch_depth(wait_between: bool) -> int:
	var who: String = GameState.local_player_id
	var tree: SceneTree = Engine.get_main_loop()
	_arrive(GameState, who)
	ZonePresence.reset_reports()
	var hub: BeltHub = (load(SceneSwitcher.BELT_SCENE) as PackedScene).instantiate()
	BeltHub.arrive_at_claim_hatch = true
	tree.root.add_child(hub)
	hub.change_scene = func(_path: String) -> void: pass
	await hub._on_hatch()
	ZonePresence.report_scene(SceneSwitcher.BELT_SCENE, tree, 0, 0.0)  # held: the hatch flag is set
	await tree.create_timer(ZonePresence.HATCH_WAIT_S * 2.5).timeout
	hub.free()  # the scene swap: the flag clears
	if wait_between:
		await tree.create_timer(ZonePresence.HATCH_WAIT_S * 2.5).timeout
	ZonePresence.report_scene(BeltClaim.SCENE_PATH, tree, 0, 0.0)
	await tree.create_timer(ZonePresence.HATCH_WAIT_S * 2.5).timeout
	return GameState.depth_of(who)


func test_an_accepted_hatch_keeps_the_hub_quiet_until_the_claim_reports() -> String:
	var held: Dictionary = _scene_state()
	var depth: int = await _accepted_hatch_depth(false)
	var cleared: bool = not BeltHub.hatch_pending
	_restore_scene_state(held)
	if depth != 1:
		return "A held hub report must not undo an accepted hatch (host depth %d)." % depth
	return "" if cleared else "Leaving the hub must clear the pending flag."


func test_a_held_hub_report_is_dropped_when_the_hub_leaves_for_the_claim() -> String:
	# A fade or async load between the hub leaving and the claim reporting: the hub's held
	# report is dropped on leaving, so it cannot undo the hatch while the claim is not up yet.
	var held: Dictionary = _scene_state()
	var depth: int = await _accepted_hatch_depth(true)
	_restore_scene_state(held)
	return "" if depth == 1 else "The claim's report must win after a slow swap (host depth %d)." % depth


func test_a_hold_is_bounded_when_the_scene_never_changes() -> String:
	var held: Dictionary = _scene_state()
	var who: String = GameState.local_player_id
	var tree: SceneTree = Engine.get_main_loop()
	var bound: float = ZonePresence.hatch_hold_max_s
	ZonePresence.hatch_hold_max_s = ZonePresence.HATCH_WAIT_S * 2.0
	_arrive(GameState, who)
	GameState.change_belt_depth(1, who)
	ZonePresence.reset_reports()
	BeltHub.hatch_pending = true  # an accepted hatch whose scene change never happened
	ZonePresence.report_scene(SceneSwitcher.BELT_SCENE, tree, 0, 0.0)
	await tree.create_timer(ZonePresence.HATCH_WAIT_S * 6.0).timeout
	var after: int = GameState.depth_of(who)
	ZonePresence.hatch_hold_max_s = bound
	_restore_scene_state(held)
	return "" if after == 0 else "A hub report held past the bound must be sent (host depth %d)." % after


## A hard push is on the run key: Shift, or L3 on a pad. The hints name the one in use.
func test_the_hard_push_works_on_both_devices_and_the_hint_names_it() -> String:
	var held: Dictionary = _scene_state()
	var device: Array = [Controls.last_device, Controls.pad_present_override]
	_arrive(GameState, GameState.local_player_id)
	BeltClaim.local_depth = 1
	var claim: BeltClaim = (load(BeltClaim.SCENE_PATH) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(claim)
	claim._seen_trip = true
	var problem: String = ""
	for pad: bool in [false, true]:
		Controls.last_device = Controls.Device.PAD if pad else Controls.Device.KEY
		Controls.pad_present_override = pad
		claim._process(0.016)
		var wanted: String = "Push off toward this grip. Hold %s for a hard push." % ("L3" if pad else "Shift")
		if problem == "" and (claim._grips.size() != claim.drift.holds.size() or claim._grips[1].hint != wanted):
			problem = "The grip says '%s'." % claim._grips[1].hint
		var about: String = claim._idle_hint()
		if problem == "" and ("D-pad and press A" in about and "the left stick" in about) != pad or ("Click" in about) == pad:
			problem = "The claim's hint says '%s'." % about
		var speeds: Array[float] = []
		for hard: bool in [false, true]:
			claim.drift.hold_on(0)
			claim.drift.velocity = Vector3.ZERO
			var press: InputEvent = InputEventJoypadButton.new() if pad else InputEventKey.new()
			if pad:
				press.button_index = JOY_BUTTON_LEFT_STICK
			else:
				press.physical_keycode = KEY_SHIFT
				press.keycode = KEY_SHIFT
			press.pressed = hard
			Input.parse_input_event(press)
			Input.flush_buffered_events()
			claim._push_to(1)
			speeds.append(claim.drift.velocity.length())
			press = press.duplicate()
			press.pressed = false
			Input.parse_input_event(press)
			Input.flush_buffered_events()
		if problem == "" and (speeds[0] <= 0.0 or speeds[1] <= speeds[0]):
			problem = "%s: the pushes are %s." % ["Pad" if pad else "Keys", speeds]
	claim.free()
	Controls.last_device = device[0]
	Controls.pad_present_override = device[1]
	_restore_scene_state(held)
	return problem
