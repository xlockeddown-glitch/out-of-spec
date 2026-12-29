extends "res://tests/coop_net.gd"
## Slice 58, the Outer Moons' depths 1 to 4: the seeded layout, the host's finds, a spent suit, the
## shielded bag's wear, the saved `moon_finds_taken`, the dose and cold by depth, and the cleats.

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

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


func test_the_open_floor_has_todays_finds_after_dawn() -> String:
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		# Just before dawn: hours underground would fill the suit, which is not what this is about.
		GameClock.elapsed_days = 6.999
		_arrive(farm)
		if _descend(farm, commands, 1) != "":
			return "Could not reach the cave."
		var held: int = MoonCave.local_depth
		MoonCave.local_depth = 1
		var cave := MoonCave.new()
		cave._clock = Label.new()
		cave.add_child(cave._clock)
		cave._toast_left = 1.0
		cave._build_depth()
		var floor_before: Node = cave._cave
		GameClock.elapsed_days = 7.0
		cave._process(0.0)
		var id: String = ZoneDepth.find_id(0, 1)
		var rebuilt: bool = cave._cave != floor_before and cave._finds.has(id)
		var answer: String = commands.execute(HOST, &"take_moon_find", [id, cave._day])
		cave.free()
		MoonCave.local_depth = held
		return "" if rebuilt and answer == "" else "The new floor must let us take a find: " + answer)




func test_clicking_the_flat_find_cannot_pay_for_the_lift() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var held := SaveGame.snapshot()
	var depth := MoonCave.local_depth
	var picking := tree.root.physics_object_picking
	var paused := GameClock.paused
	GameClock.paused = true
	# This draw put the salt at (4, 0, 4.5), behind the broken lift.
	GameState.set_world_seed(865)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(76, 10.0)
	MoonCave.local_depth = MoonDepth.LIFT_DEPTH
	_arrive(GameState)
	GameState._set_place(HOST, MOON, MoonDepth.LIFT_DEPTH)
	GameState.lifts_repaired.erase(MOON)
	GameState.moon_finds_taken.clear()
	var cost := MoonDepth.lift_cost()
	GameState.credits = cost.x
	GameState.crystal_ore = cost.y
	var cave := (load(MoonCave.SCENE_PATH) as PackedScene).instantiate() as MoonCave
	tree.root.add_child(cave)
	var id := ZoneDepth.find_id(0, MoonDepth.LIFT_DEPTH)
	var find: Clickable = cave._finds[id]
	cave.walker.global_position = MoonDepth.LIFT_AT + Vector3.BACK * 2.0
	cave.camera.global_position = cave.camera._desired_position()
	await tree.physics_frame
	await tree.physics_frame
	var pixel := cave.camera.unproject_position(find.global_position)
	var origin := cave.camera.project_ray_origin(pixel)
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + cave.camera.project_ray_normal(pixel) * 100.0, 8)
	ray.collide_with_areas = true
	var hit := cave.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") as Clickable
	if hit != null:
		hit.activate()
	var problem := ""
	if hit != find or id not in GameState.moon_finds_taken_today() or GameState.crystal_ore != cost.y or GameState.is_lift_repaired(MOON, MoonDepth.LIFT_DEPTH):
		problem = "The camera ray must collect the salt without spending ore on the lift."
	cave.free()
	tree.root.physics_object_picking = picking
	MoonCave.local_depth = depth
	GameClock.paused = paused
	var back := SaveGame.restore(held)
	return problem if problem != "" else back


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
			for bad: Array in [[fid, fid], ["not_a_find"], [5], [ZoneDepth.find_id(0, MoonDepth.MAX_DEPTH + 1)]]:
				saved["moon_finds_taken"]["ids"] = bad
				if SaveGame.data_problem({ "farm": saved, "clock": { "elapsed_days": GameClock.elapsed_days } }) == "":
					problem = "The save validator must reject %s." % str(bad)
					break
		if problem == "":
			var shapes: Array = ["not a dictionary", { "day": -1, "ids": [] }, { "day": day, "ids": [], "extra": 1 }, { "day": day }]
			for shape: Variant in shapes:
				saved["moon_finds_taken"] = shape
				if SaveGame.data_problem({ "farm": saved, "clock": { "elapsed_days": GameClock.elapsed_days } }) == "":
					problem = "The save validator must reject %s." % str(shape)
					break
		if problem == "":
			saved["moon_finds_taken"] = { "day": day, "ids": [fid] }
			saved["player_loadouts"] = { HOST: { "name": "", "parts": {}, "gear": ["ice_cleats"] } }
			if SaveGame.data_problem({ "farm": saved, "clock": { "elapsed_days": GameClock.elapsed_days } }) != "":
				problem = "A save holding the ice cleats in a loadout must be valid."
			elif other.farm_from_dict(saved) != "" or not other.has_gear("ice_cleats", HOST):
				problem = "The ice cleats must survive a save and load."
		other.free()
		return problem
	)


func test_the_dose_falls_with_depth_and_the_moon_has_cold() -> String:
	var last: float = INF
	for depth: int in range(1, MoonDepth.MAX_DEPTH + 1):
		var rate: float = DoseRules.rate(depth)
		# It falls every step and is zero at the bottom, the sealed window (slice 59).
		if rate >= last or (rate <= 0.0 and depth != MoonDepth.WINDOW_DEPTH):
			return "The dose at depth %d (%f) must be positive (zero only at the window) and below the depth above (%f)." % [depth, rate, last]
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


func test_a_slide_waits_when_the_clock_would_stop_at_dawn() -> String:
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		GameClock.elapsed_days = 7.0 - 1.0 / 1440.0
		_arrive(farm)
		if _descend(farm, commands, 1) != "":
			return "The hatch must lead to depth 1."
		var slick := ZoneDepth.find_id(MoonDepth.SLICK_FIND, 1)
		var before := GameClock.elapsed_days
		var held := GameClock.morning_waits
		GameClock.morning_waits = true
		var reply: String = commands.execute(HOST, &"take_moon_find", [slick, GameClock.get_day_index()])
		GameClock.morning_waits = held
		if reply != farm.NO_TIME_TONIGHT or GameClock.elapsed_days != before or not farm.moon_finds_taken.is_empty():
			return "A held morning cannot pay for a slide: " + reply
		return "")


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
	if SessionScript.PROTOCOL != ProtocolPin.EXPECTED:
		return "Expected CoopSession.PROTOCOL == %d, got %d." % [ProtocolPin.EXPECTED, SessionScript.PROTOCOL]
	if not &"take_moon_find" in FarmCommands.ACTIONS or not &"take_moon_find" in FarmCommands.ON_A_MOON:
		return "take_moon_find must be a farm command allowed on a moon."
	return ""


func _wear_sum(farm: GameStateScript, before: Dictionary) -> float:
	var total: float = 0.0
	for id: Variant in farm.sensors:
		total += absf((farm.sensors[id] as DriftingSensor).error - float(before[id]))
	return total


func test_the_dose_folds_once_per_depth_change_with_exact_numbers() -> String:
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		var before: Dictionary = {}
		for id: Variant in farm.sensors:
			var sensor: DriftingSensor = farm.sensors[id]
			if sensor.calibrated_by != "":
				farm.owned_standards[sensor.calibrated_by] = 0
			before[id] = sensor.error
		_arrive(farm)
		GameClock.elapsed_days += 0.3  # a long stay at the hub: no dose, no wear
		if _descend(farm, commands, 1) != "" or farm.dose_of(HOST) != 0.0 or _wear_sum(farm, before) != 0.0:
			return "Hub time must not count toward the dose or the wear."
		var dt1: float = 0.01
		var dt2: float = 0.05
		var dt3: float = 0.005
		GameClock.elapsed_days += dt1
		if _descend(farm, commands, 2) != "":
			return "The hatch must lead to depth 2."
		var want1: float = dt1 * DoseRules.rate(1)
		if absf(float(farm.dose_state[HOST][0]) - want1) > 0.0001 or absf(farm.dose_of(HOST) - want1) > 0.0001:
			return "The first fold must hold dt1 * rate(1) = %f (got %f)." % [want1, float(farm.dose_state[HOST][0])]
		var wear1: float = _wear_sum(farm, before)
		if wear1 <= 0.0:
			return "The first fold must wear a pack instrument."
		if commands.execute(HOST, &"report_place", [MOON, 2]) != "" or absf(float(farm.dose_state[HOST][0]) - want1) > 0.0001 or not is_equal_approx(_wear_sum(farm, before), wear1):
			return "Re-reporting the same depth must not fold or wear again."
		GameClock.elapsed_days += dt2
		if commands.execute(HOST, &"report_place", [MOON, 1]) != "":
			return "The hatch must lead back up to depth 1."
		var want2: float = want1 + dt2 * DoseRules.rate(2)
		if absf(float(farm.dose_state[HOST][0]) - want2) > 0.0001:
			return "The second fold must add dt2 * rate(2): want %f (got %f)." % [want2, float(farm.dose_state[HOST][0])]
		var wear2: float = _wear_sum(farm, before)
		if absf(wear2 - wear1 * want2 / want1) > wear2 * 0.001:
			return "Wear must follow the dose of each fold once (%f after %f of dose, %f after %f)." % [wear1, want1, wear2, want2]
		GameClock.elapsed_days += dt3
		if commands.execute(HOST, &"report_place", [MOON, 0]) != "":
			return "The hatch must lead back to the hub."
		var want3: float = want2 + dt3 * DoseRules.rate(1)
		var wear3: float = _wear_sum(farm, before)
		if absf(wear3 - wear1 * want3 / want1) > wear3 * 0.001:
			return "The last fold must wear once before the hub (%f for %f of dose)." % [wear3, want3]
		if farm.dose_of(HOST) != 0.0 or float(farm.dose_state[HOST][0]) != 0.0:
			return "The hub must clear the dose."
		GameClock.elapsed_days += 0.2
		if farm.dose_of(HOST) != 0.0 or not is_equal_approx(_wear_sum(farm, before), wear3):
			return "Time at the hub must add neither dose nor wear."
		return ""
	)


func test_a_hatch_timeout_follows_the_depth_in_the_hosts_next_clock() -> String:
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(func() -> String:
		var root := GameState.get_tree().root
		var picking := root.physics_object_picking
		var saved := FarmCommands.remote
		var depth := MoonCave.local_depth
		var arrival := MoonHub.arrive_at_cave_hatch
		var paths: Array[String] = []
		var change := func(path: String) -> void: paths.append(path)
		var who := GameState.local_player_id
		GameState.player_places[who] = [MOON, 0]
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return null
		var hub := MoonHub.new()
		hub.change_scene = change
		root.add_child(hub)
		hub.walker.position = hub._spots()["Hatch"]
		hub._on_hatch()
		hub._process(0.0)
		var waited := paths.is_empty()
		FarmSync._follow_places({"places": {who: [MOON, 1]}}, GameState)
		hub._process(0.0)
		hub.free()
		var entered := paths == [MoonCave.SCENE_PATH] and MoonCave.local_depth == 1
		MoonCave.local_depth = 1
		var cave := MoonCave.new()
		cave.change_scene = change
		root.add_child(cave)
		var followed := true
		for target: int in [2, 1, 0]:
			cave.walker.position = MoonDepth.HATCH_DOWN_AT if target == 2 else MoonDepth.HATCH_UP_AT
			cave._move(target)
			FarmSync._follow_places({"places": {who: [MOON, target]}}, GameState)
			cave._process(0.0)
			if target > 0 and MoonCave.local_depth != target:
				followed = false
		cave.free()
		MoonCave.local_depth = depth
		MoonHub.arrive_at_cave_hatch = arrival
		FarmCommands.remote = saved
		root.physics_object_picking = picking
		return "" if waited and entered and followed and paths == [MoonCave.SCENE_PATH, SceneSwitcher.MOON_HUB_SCENE] else "Lost hatch: %s" % [paths])


func test_the_hatches_go_one_depth_at_a_time_and_stay_inside_the_depths() -> String:
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		var step: String = Shuttle.text("moon_depth_step")
		if commands.execute(HOST, &"report_place", [MOON, 1]) == "":
			return "The depths cannot be entered from the farm."
		_arrive(farm)
		if commands.execute(HOST, &"report_place", [MOON, 2]) == "" or farm.depth_of(HOST) != 0:
			return "The hub leads only to depth 1."
		if _descend(farm, commands, 1) != "":
			return "The hatch must lead to depth 1."
		if commands.execute(HOST, &"report_place", [MOON, 0]) != "":
			return "Depth 1 must lead back to the hub."
		# Depths 5 and 6 are the hard gate (slice 59): a farm with the level and the lift goes all the way.
		farm.lab_xp = farm.xp_for_level(MoonDepth.DEEP_LAB_LEVEL)
		farm.lifts_repaired[MOON] = [MoonDepth.LIFT_DEPTH]
		for depth: int in range(1, MoonDepth.MAX_DEPTH + 1):
			if _descend(farm, commands, depth) != "":
				return "The hatch must lead to depth %d." % depth
			if depth >= 2 and (commands.execute(HOST, &"report_place", [MOON, 0]) != step or farm.depth_of(HOST) != depth):
				return "Depth %d must not jump to the hub." % depth
		for depth: int in [MoonDepth.MAX_DEPTH + 1, MoonDepth.MAX_DEPTH + 2]:
			if commands.execute(HOST, &"report_place", [MOON, depth]) == "" or farm.depth_of(HOST) != MoonDepth.MAX_DEPTH:
				return "Depth %d does not exist." % depth
		# Another zone at the same depth does not open the moon's depth.
		farm._set_place(HOST, IceDepth.ZONE, 2)
		if commands.execute(HOST, &"report_place", [MOON, 2]) != Shuttle.text("moon_depth_wrong") or farm.place_of(HOST) != IceDepth.ZONE:
			return "Another zone's depth 2 must not lead to the moon's depth 2."
		if commands.execute(HOST, &"report_place", [MOON, 0]) != "" or farm.place_of(HOST) != MOON or farm.depth_of(HOST) != 0:
			return "The hub must stay reachable from another zone."
		return ""
	)


func test_the_moon_hub_sells_the_heater_and_clears_the_kept_cold() -> String:
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		farm.credits = 500
		_arrive(farm)
		if _descend(farm, commands, 1) != "":
			return "The hatch must lead to depth 1."
		var before: int = farm.credits
		if commands.execute(HOST, &"buy_heater", []) == "" or farm.credits != before:
			return "No heater is sold at depth 1."
		GameClock.elapsed_days += 0.5 * HOUR
		if commands.execute(HOST, &"report_place", [MOON, 0]) != "" or not farm._cold_kept.has(HOST):
			return "Leaving the cold must keep it aside."
		farm.credits = IceDepth.HEATER_COST_CREDITS - 1
		if commands.execute(HOST, &"buy_heater", []) == "" or farm.credits != IceDepth.HEATER_COST_CREDITS - 1 or not farm._cold_kept.has(HOST):
			return "Too few credits must refuse the heater."
		farm.credits = 500
		var was_guest: bool = FarmCommands.guest
		FarmCommands.guest = true
		var as_guest: String = farm.buy_heater(HOST)
		FarmCommands.guest = was_guest
		if as_guest == "" or farm.credits != 500:
			return "A guest cannot buy the heater."
		var reply: String = commands.execute(HOST, &"buy_heater", [])
		if reply != "" or farm.credits != 500 - IceDepth.HEATER_COST_CREDITS or farm._cold_kept.has(HOST):
			return "The heater must cost its credits and clear the kept cold (%s)." % reply
		if _descend(farm, commands, 1) != "" or farm.cold_of(HOST) != 0.0:
			return "Going back down after the heater must start at no cold."
		return ""
	)


func test_a_guest_or_another_player_cannot_take_finds_or_buy_at_the_hub() -> String:
	return _with_moon(func(farm: GameStateScript, commands: Node) -> String:
		var day: int = GameClock.get_day_index()
		var fid: String = ZoneDepth.find_id(0, 1)
		farm.credits = 500
		_arrive(farm)
		if _descend(farm, commands, 1) != "":
			return "The hatch must lead to depth 1."
		var was_guest: bool = FarmCommands.guest
		FarmCommands.guest = true
		var find_reply: String = farm.take_moon_find(fid, day, HOST)
		farm._set_place(HOST, MOON, 0)
		var gear_reply: String = farm.buy_zone_gear("ice_cleats", HOST)
		var heater_reply: String = farm.buy_heater(HOST)
		FarmCommands.guest = was_guest
		if find_reply == "" or gear_reply == "" or heater_reply == "":
			return "A guest must be refused the find, the gear and the heater."
		if not farm.moon_finds_taken.is_empty() or farm.has_gear("ice_cleats", HOST) or farm.credits != 500:
			return "A refused guest must change nothing."
		var other: String = "player_2"
		if farm.take_moon_find(fid, day, other) == "" or farm.buy_zone_gear("ice_cleats", other) == "" or farm.buy_heater(other) == "":
			return "A player who is not on the moon trip must be refused."
		if not farm.moon_finds_taken.is_empty() or farm.has_gear("ice_cleats", other) or farm.credits != 500:
			return "A refused player must change nothing."
		return ""
	)


func test_a_late_join_gets_the_finds_and_the_dose_with_their_signals() -> String:
	return _with_moon(func(farm: GameStateScript, _commands: Node) -> String:
		var day: int = GameClock.get_day_index()
		var fid: String = ZoneDepth.find_id(0, 2)
		farm.moon_finds_taken = { "day": day, "ids": [fid] }
		farm.dose_state[HOST] = [37.0, GameClock.elapsed_days]
		var late: GameStateScript = GameStateScript.new()
		late.build_registry()
		var finds: Array = []
		var doses: Array = []
		late.moon_finds_changed.connect(func() -> void: finds.append(true))
		late.dose_changed.connect(func() -> void: doses.append(true))
		var problem: String = late.farm_from_dict(farm.farm_to_dict())
		if problem == "" and (finds.is_empty() or doses.is_empty()):
			problem = "A late join must announce the finds and the dose."
		if problem == "" and (late.moon_finds_taken_today() != [fid] or absf(float(late.dose_state[HOST][0]) - 37.0) > 0.0001):
			problem = "A late join must carry the taken find and the folded dose."
		late.free()
		return problem
	)
