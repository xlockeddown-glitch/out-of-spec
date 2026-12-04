extends "res://tests/coop_net.gd"
## Slice 58, the Outer Moons' depths 1 to 4: the seeded layout, the host's finds, a spent suit, the
## shielded bag's wear, the saved `moon_finds_taken`, the dose and cold by depth, and the cleats.

const HOST: String = GameState.HOST_PLAYER_ID
const MOON: String = MoonDepth.ZONE
const HOUR: float = 1.0 / 24.0


func _with_moon(body: Callable) -> String:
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


func _arrive(farm: GameStateScript) -> void:
	farm.shuttle_trips[HOST] = { "moon": MOON, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
	farm._set_place(HOST, MOON, 0)


func _descend(farm: GameStateScript, commands: Node, depth: int) -> String:
	var problem: String = ""
	for step: int in range(farm.depth_of(HOST) + 1, depth + 1):
		problem = commands.execute(HOST, &"report_place", [MOON, step])
		if problem != "":
			return problem
	return problem


func test_the_layout_is_seeded_and_every_depth_differs() -> String:
	var seen: Array[Array] = []
	for depth: int in range(1, MoonDepth.MAX_DEPTH + 1):
		var a: Dictionary = MoonDepth.layout(424242, depth, 5)
		if a.is_empty() or a != MoonDepth.layout(424242, depth, 5):
			return "Same seed, depth and day must give the same layout."
		var key: Array = [a["foot"], a["finds"]]
		if seen.has(key):
			return "Depth %d repeats another depth's layout." % depth
		seen.append(key)
		if a["finds"] == MoonDepth.layout(424242, depth, 6)["finds"] and a["foot"] == MoonDepth.layout(424242, depth, 6)["foot"]:
			return "The layout should reseed at dawn."
	if not MoonDepth.layout(424242, 0, 5).is_empty() or not MoonDepth.layout(424242, MoonDepth.MAX_DEPTH + 1, 5).is_empty():
		return "Only depths 1 to %d have a layout." % MoonDepth.MAX_DEPTH
	return ""


func test_the_host_refuses_extra_args_the_wrong_place_a_missing_find_and_a_duplicate() -> String:
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		var day: int = GameClock.get_day_index()
		var fid: String = ZoneDepth.find_id(0, 1)
		if commands.execute(HOST, &"take_moon_find", [fid, day]) != Shuttle.text("moon_find_wrong"):
			return "A find from the farm must be refused."
		_arrive(farm)
		if commands.execute(HOST, &"take_moon_find", [fid, day]) != Shuttle.text("moon_find_wrong"):
			return "A find from the hub must be refused."
		if _descend(farm, commands, 1) != "":
			return "The hatch must lead from the hub to depth 1."
		if commands.execute(HOST, &"take_moon_find", [fid, day, "extra"]) == "" or not farm.moon_finds_taken.is_empty():
			return "Extra arguments must be refused and take nothing."
		if commands.execute(HOST, &"take_moon_find", [fid, day - 1]) != Shuttle.text("moon_find_stale"):
			return "Yesterday's layout must be refused."
		if commands.execute(HOST, &"take_moon_find", [ZoneDepth.find_id(0, 2), day]) != Shuttle.text("moon_find_missing"):
			return "A find from another depth must be refused."
		var before: int = farm.credits
		if commands.execute(HOST, &"take_moon_find", [fid, day]) != "":
			return "A flat find at depth 1 should be taken."
		if farm.credits != before + MoonDepth.reward_credits(1) or farm.moon_finds_taken_today() != [fid]:
			return "The find must pay its reward and be recorded."
		if commands.execute(HOST, &"take_moon_find", [fid, day]) != Shuttle.text("moon_find_taken") or farm.credits != before + MoonDepth.reward_credits(1):
			return "A find is taken once."
		if commands.execute(HOST, &"report_place", [MOON, 3]) == "":
			return "The hatches go one depth at a time."
		return ""
	)


func test_a_spent_suit_stops_finds() -> String:
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		var day: int = GameClock.get_day_index()
		_arrive(farm)
		if _descend(farm, commands, 1) != "":
			return "The hatch must lead to depth 1."
		farm.cold_since[HOST] = GameClock.elapsed_days - 1.0  # a day down: the cold is out
		if commands.execute(HOST, &"take_moon_find", [ZoneDepth.find_id(0, 1), day]) != MoonDepth.cold_out_reply():
			return "A suit out of heat must stop finds."
		farm.cold_since[HOST] = GameClock.elapsed_days
		GameClock.elapsed_days += 3.0 * HOUR  # three hours on the surface: far past the limit
		if not DoseRules.is_spent(farm.dose_of(HOST)):
			return "Three hours at depth 1 should read as spent."
		if commands.execute(HOST, &"take_moon_find", [ZoneDepth.find_id(0, 1), day]) != MoonDepth.dose_out_reply():
			return "A suit at the dose limit must stop finds."
		if not farm.moon_finds_taken.is_empty():
			return "A spent suit takes nothing."
		return ""
	)


func _wear_after_half_an_hour(bagged: bool) -> float:
	var out: Array[float] = [0.0]
	var problem: String = _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		var before: Dictionary = {}
		for id: Variant in farm.sensors:
			var sensor: DriftingSensor = farm.sensors[id]
			if sensor.calibrated_by != "":
				farm.owned_standards[sensor.calibrated_by] = 0
			before[id] = sensor.error
		if bagged:
			farm.player_loadouts[HOST] = { "name": "", "parts": {}, "gear": ["shielded_bag"] }
		_arrive(farm)
		if _descend(farm, commands, 1) != "":
			return "The hatch must lead to depth 1."
		GameClock.elapsed_days += 0.5 * HOUR
		if commands.execute(HOST, &"report_place", [MOON, 0]) != "":
			return "The hatch must lead back to the hub."
		for id: Variant in farm.sensors:
			out[0] += absf((farm.sensors[id] as DriftingSensor).error - float(before[id]))
		return ""
	)
	return out[0] if problem == "" else -1.0


func test_the_shielded_bag_lowers_the_wear_from_a_fold() -> String:
	var bare: float = _wear_after_half_an_hour(false)
	var bagged: float = _wear_after_half_an_hour(true)
	if bare <= 0.0:
		return "A half hour on the surface must drift a pack instrument."
	if bagged < 0.0 or not is_equal_approx(bagged, bare * DoseRules.SHIELDED_BAG_FACTOR):
		return "The bag must leave %f of the wear (got %f of %f)." % [DoseRules.SHIELDED_BAG_FACTOR, bagged, bare]
	return ""


func test_the_finds_taken_round_trip_prune_sync_and_validate() -> String:
	return _with_moon(func(farm: GameStateScript, _commands: Node) -> String:
		var day: int = GameClock.get_day_index()
		var fid: String = ZoneDepth.find_id(0, 3)
		farm.moon_finds_taken = { "day": day, "ids": [fid] }
		var saved: Dictionary = farm.farm_to_dict()
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var problem: String = other.farm_from_dict(saved)
		if problem == "" and other.moon_finds_taken_today() != [fid]:
			problem = "The saved find should round-trip."
		if problem == "":
			other.moon_finds_taken.clear()
			var shown: Array = []
			other.moon_finds_changed.connect(func() -> void: shown.append(true))
			var bytes: PackedByteArray = FarmSync.capture(farm)
			var was_guest: bool = FarmCommands.guest
			FarmCommands.guest = true
			var sync_error: String = FarmSync.update(bytes, other)
			FarmCommands.guest = was_guest
			if sync_error != "" or shown.is_empty() or other.moon_finds_taken_today() != [fid]:
				problem = "FarmSync must deliver the taken find and say so. " + sync_error
		if problem == "":
			var old: Dictionary = saved.duplicate(true)
			old.erase("moon_finds_taken")
			if other.farm_from_dict(old) != "" or not other.moon_finds_taken.is_empty():
				problem = "A save from before the moon depths must load with nothing taken."
		if problem == "":
			GameClock.elapsed_days += 1.0
			var load_error: String = other.farm_from_dict(saved)
			if load_error != "" or not other.moon_finds_taken.is_empty() or not farm.farm_to_dict()["moon_finds_taken"].is_empty():
				problem = "Both save and load must prune yesterday's finds. " + load_error
			GameClock.elapsed_days -= 1.0
		if problem == "":
			for bad: Array in [[fid, fid], ["not_a_find"], [5]]:
				saved["moon_finds_taken"]["ids"] = bad
				if SaveGame.data_problem({ "farm": saved, "clock": { "elapsed_days": GameClock.elapsed_days } }) == "":
					problem = "The save validator must reject %s." % str(bad)
					break
		other.free()
		return problem
	)


func test_the_dose_falls_with_depth_and_the_moon_has_cold() -> String:
	var last: float = INF
	for depth: int in range(1, MoonDepth.MAX_DEPTH + 1):
		var rate: float = DoseRules.rate(depth)
		if rate >= last or rate <= 0.0:
			return "The dose at depth %d (%f) must be positive and below the depth above (%f)." % [depth, rate, last]
		last = rate
	if not ZoneExposure.is_place(MOON):
		return "The Outer Moons must run on the exposure clock."
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		_arrive(farm)
		if farm.cold_of(HOST) != 0.0 or farm.cold_since.has(HOST):
			return "The hub is warm."
		if _descend(farm, commands, 1) != "":
			return "The hatch must lead to depth 1."
		GameClock.elapsed_days += 8.0 * HOUR
		var cold: float = farm.cold_of(HOST)
		if not is_equal_approx(cold, MoonDepth.cold_used(float(farm.cold_since[HOST]), GameClock.elapsed_days)) or cold < 49.0 or cold > 51.0:
			return "Eight of sixteen hours down should read near half cold (got %f)." % cold
		if _descend(farm, commands, 2) != "" or farm.dose_of(HOST) <= 0.0:
			return "The fold must keep the dose taken at depth 1."
		return ""
	)


func test_cleats_stop_the_slide_on_slick_ice() -> String:
	if not MoonDepth.slides(true, false) or MoonDepth.slides(true, true) or MoonDepth.slides(false, false):
		return "Only slick ice without cleats slides."
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		var day: int = GameClock.get_day_index()
		var slick: String = ZoneDepth.find_id(MoonDepth.SLICK_FIND, 1)
		farm.credits = 500
		_arrive(farm)
		if _descend(farm, commands, 1) != "":
			return "The hatch must lead to depth 1."
		var before: float = GameClock.elapsed_days
		var slid: String = commands.execute(HOST, &"take_moon_find", [slick, day])
		if slid != Shuttle.text("moon_find_slid") % SP811.integer(MoonDepth.slide_cost_min()) or not farm.moon_finds_taken.is_empty():
			return "Without cleats the climb must slide back and take nothing."
		if not is_equal_approx((GameClock.elapsed_days - before) * 1440.0, float(MoonDepth.slide_cost_min())):
			return "A slide must cost the climb again."
		if commands.execute(HOST, &"report_place", [MOON, 0]) != "":
			return "The hatch must lead back to the hub."
		if commands.execute(HOST, &"buy_zone_gear", ["ice_cleats"]) != "" or not farm.has_gear("ice_cleats", HOST):
			return "The base shop must sell the cleats."
		if commands.execute(HOST, &"buy_zone_gear", ["suit_clip"]) == "":
			return "The base shop sells no belt gear."
		if _descend(farm, commands, 1) != "":
			return "The hatch must lead to depth 1 again."
		if commands.execute(HOST, &"take_moon_find", [slick, day]) != "" or farm.moon_finds_taken_today() != [slick]:
			return "With cleats the slick find must be taken."
		return ""
	)


func test_the_protocol_is_69_and_the_command_is_listed() -> String:
	if SessionScript.PROTOCOL != 69:
		return "Expected CoopSession.PROTOCOL == 69, got %d." % SessionScript.PROTOCOL
	if not &"take_moon_find" in FarmCommands.ACTIONS or not &"take_moon_find" in FarmCommands.ON_A_MOON:
		return "take_moon_find must be a farm command allowed on a moon."
	return ""
