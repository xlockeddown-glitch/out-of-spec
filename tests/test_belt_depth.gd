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
		commands.execute(HOST, &"change_belt_depth", [1])
		if commands.execute(HOST, &"change_belt_depth", [1]) != "" or farm.depth_of(HOST) != 1:
			return "A repeated depth change must be a harmless no-op."
		var before: float = GameClock.elapsed_days
		if commands.execute(HOST, &"miss_belt_catch", []) != "":
			return "The first miss in a claim must be accepted."
		if commands.execute(HOST, &"miss_belt_catch", []) != Shuttle.text("belt_claim_miss_wait"):
			return "A second miss straight after the first must be refused."
		var cost: float = (GameClock.elapsed_days - before) * 24.0 * 60.0
		if not is_equal_approx(cost, float(DriftMotion.miss_cost_min(1))):
			return "Only the accepted miss may charge the clock."
		if farm.report_place(BeltDepth.ZONE, 2, HOST) != Shuttle.text("belt_claim_step"):
			return "A report may not move a traveller deeper."
		if farm.report_place(BeltDepth.ZONE, 0, HOST) != "" or farm.depth_of(HOST) != 0:
			return "A depth-0 report must resync the traveller to the hub."
		return ""
	)
