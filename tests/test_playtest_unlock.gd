extends RefCounted
## The playtest unlock (slice 239): every travel and zone gate opens on the host,
## twice is harmless, the farm still saves and loads, `--playtest` picks its own
## save file, and a guest or a release build does nothing.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")

const LIFT_ZONES: Array[String] = ["lava_tubes", "flooded_aquifer", "colony_mine", "ice_caves"]


func _farm() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	gs.credits = 50
	return gs


func _unlocked() -> GameStateScript:
	var gs: GameStateScript = _farm()
	var problem: String = PlaytestUnlock.apply(gs)
	if problem != "":
		gs.free()
		return null
	return gs


func _count_lines(gs: GameStateScript) -> int:
	return gs.phone_log.count(PlaytestUnlock.PHONE_LINE)


func test_a_fresh_farm_is_gated() -> String:
	var gs: GameStateScript = _farm()
	var problem: String = ""
	if gs.lab_level() >= gs.max_skill_level() or gs.shuttle_licensed or not gs.lifts_repaired.is_empty():
		problem = "The test farm must start gated."
	elif gs.lab_gate_open("lava_tubes_deep") or gs.lava_deep_problem() == "":
		problem = "The deep Lava Tubes must start shut."
	gs.free()
	return problem


func test_every_lab_gate_and_deep_depth_opens() -> String:
	var gs: GameStateScript = _unlocked()
	if gs == null:
		return "The unlock refused the host."
	var problem: String = ""
	if gs.lab_level() != gs.max_skill_level():
		problem = "The lab level must be the top level."
	for gate: String in gs.all_lab_gate_ids():
		if problem == "" and not gs.lab_gate_open(gate):
			problem = "Lab gate %s is still shut." % gate
	for reason: String in [gs.lava_deep_problem(), gs.aquifer_deep_problem(), gs.mine_deep_problem(), gs.ice_depth_problem(IceDepth.MAX_DEPTH),
			gs.polar_depth_problem(PolarDepth.MAX_DEPTH), gs.valles_depth_problem(VallesDepth.MAX_DEPTH)]:
		if problem == "" and reason != "":
			problem = "A deep depth is shut: " + reason
	if problem == "" and BeltDepth.deep_gate_problem(BeltDepth.MAX_DEPTH, gs.lab_level(), gs.is_lift_repaired(BeltDepth.ZONE, BeltHazards.STATION_DEPTH)) != "":
		problem = "The deep belt is shut."
	if problem == "" and MoonDepth.deep_gate_problem(MoonDepth.MAX_DEPTH, gs.lab_level(), gs.is_lift_repaired(MoonDepth.ZONE, MoonDepth.LIFT_DEPTH)) != "":
		problem = "The deep moons are shut."
	if problem == "" and gs.lab_gate_problem(PhobosDepth.DEEP_GATE) + gs.lab_gate_problem(DeimosDepth.DEEP_GATE) != "":
		problem = "A moon's deep gate is shut."
	gs.free()
	return problem


func test_biomes_open_by_lab_level() -> String:
	var gs: GameStateScript = _unlocked()
	var problem: String = ""
	for id: StringName in BiomeData.ids():
		var need: Dictionary = BiomeData.opens(id)
		if problem == "" and need.has("lab_level") and not BiomeData.is_open(id, gs.lab_level(), int(need.get("audits", 0))):
			problem = "Biome %s is not open at the top level." % id
	gs.free()
	return problem


func test_shuttle_license_opens() -> String:
	var gs: GameStateScript = _unlocked()
	var problem: String = ""
	if Shuttle.license_problem(gs.lab_level(), gs.shuttle_licensed) != "":
		problem = "The shuttle license is still missing."
	gs.free()
	return problem


func test_every_lift_is_repaired_from_the_zone_data() -> String:
	var gs: GameStateScript = _unlocked()
	var problem: String = ""
	for zone: String in LIFT_ZONES:
		var found: int = 0
		for depth: int in range(ZoneDepth.DEPTH, ZoneDepth.max_depth_of(zone) + 1):
			if ZoneDepth.is_lift_depth(depth, zone):
				found += 1
				if problem == "" and not gs.is_lift_repaired(zone, depth):
					problem = "The %s lift at depth %d is not repaired." % [zone, depth]
		if problem == "" and found == 0:
			problem = "%s has no lift depth in the data." % zone
	if problem == "" and not gs.is_lift_repaired(BeltDepth.ZONE, BeltHazards.STATION_DEPTH):
		problem = "The belt station is not repaired."
	if problem == "" and not gs.is_lift_repaired(MoonDepth.ZONE, MoonDepth.LIFT_DEPTH):
		problem = "The moons' lift is not repaired."
	if problem == "" and (not gs.pump_owned or not gs.mine_gate_open or gs.credits < PlaytestUnlock.CREDITS):
		problem = "The pump, the mine gate and the money must be in place."
	if problem == "" and ZoneDepth.lifts_problem(gs.lifts_repaired) != "":
		problem = ZoneDepth.lifts_problem(gs.lifts_repaired)
	gs.free()
	return problem


func test_every_hub_zone_is_on_the_console() -> String:
	var gs: GameStateScript = _unlocked()
	var problem: String = ""
	var open: int = 0
	for id: StringName in ZoneData.ids():
		if ZoneData.is_playable(id) and not Shuttle.is_away_place(String(id)):
			open += 1
			if problem == "" and not gs.zones_unlocked.has(String(id)):
				problem = "%s is not on the console." % id
	if problem == "" and (open < 2 or FastTravel.destinations(gs.lab_level(), gs.zones_unlocked).size() != open):
		problem = "The console must list every hub zone."
	gs.free()
	return problem


func test_applying_twice_changes_nothing() -> String:
	var gs: GameStateScript = _unlocked()
	var once: Dictionary = gs.farm_to_dict().duplicate(true)
	var credits: int = gs.credits
	var problem: String = PlaytestUnlock.apply(gs)
	if problem == "" and (gs.credits != credits or _count_lines(gs) != 1):
		problem = "A second unlock must not add money or a second phone line."
	if problem == "" and gs.farm_to_dict() != once:
		problem = "A second unlock must change nothing."
	gs.free()
	return problem


func test_it_keeps_what_the_farm_had() -> String:
	var gs: GameStateScript = _farm()
	gs.lab_xp = gs.MOST_SKILL_XP
	gs.credits = 5000000
	gs.lifts_repaired["lava_tubes"] = [3]
	PlaytestUnlock.apply(gs)
	var problem: String = ""
	if gs.lab_xp != gs.MOST_SKILL_XP or gs.credits != 5000000:
		problem = "Money and XP above the unlock must stay."
	gs.free()
	return problem


func test_unlocked_farm_validates_and_survives_save_and_reload() -> String:
	var gs: GameStateScript = _unlocked()
	var saved: Dictionary = gs.farm_to_dict()
	var data: Dictionary = { "clock": { "elapsed_days": 0.0 }, "farm": saved }
	var problem: String = SaveGame.data_problem(data)
	if problem == "":
		var result: Dictionary = SaveGame.from_bytes(SaveGame.to_bytes(data), "playtest")
		problem = str(result.get("problem", "")) if not result.has("data") else ""
	if problem == "":
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		problem = other.farm_from_dict(saved)
		if problem == "" and (other.lab_level() != gs.lab_level() or other.lifts_repaired != gs.lifts_repaired or not other.shuttle_licensed
				or other.zones_unlocked != gs.zones_unlocked or other.credits != gs.credits or not other.mine_gate_open or not other.pump_owned):
			problem = "The unlocked state did not come back from a save."
		other.free()
	gs.free()
	return problem


func test_playtest_argument_selects_its_own_save() -> String:
	var real: String = "user://farm.save"
	if PlaytestUnlock.save_path(real, PackedStringArray(["--playtest"])) != "user://playtest.save":
		return "--playtest must use playtest.save."
	if PlaytestUnlock.save_path(real, PackedStringArray(["--other"])) != real or PlaytestUnlock.save_path(real, PackedStringArray()) != real:
		return "Without --playtest the real save is used."
	if not PlaytestUnlock.requested(PackedStringArray(["--x", "--playtest"])) or PlaytestUnlock.requested(PackedStringArray(["--playtests"])):
		return "Only the exact argument counts."
	if SaveGame.farm_path("user://other.save") != "user://other.save":
		return "An explicit path must be kept."
	if not PlaytestUnlock.requested() and SaveGame.farm_path() != SaveGame.DEFAULT_PATH:
		return "A normal launch must use farm.save."
	return ""


func test_unlock_never_touches_farm_save() -> String:
	var path: String = SaveGame.DEFAULT_PATH
	var before: PackedByteArray = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	var gs: GameStateScript = _unlocked()
	gs.free()
	var after: PackedByteArray = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	return "" if before == after else "The unlock changed farm.save."


func test_a_guest_does_nothing() -> String:
	var gs: GameStateScript = _farm()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = true
	var refused: String = PlaytestUnlock.apply(gs)
	FarmCommands.guest = held
	var problem: String = ""
	if refused == "" or gs.credits != 50 or gs.shuttle_licensed or not gs.lifts_repaired.is_empty() or _count_lines(gs) != 0:
		problem = "A guest's unlock must change nothing."
	gs.free()
	return problem


func test_f10_only_in_a_debug_build() -> String:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F10
	key.pressed = true
	if not PlaytestUnlock.is_key(key, true):
		return "F10 must apply in a debug build."
	if PlaytestUnlock.is_key(key, false):
		return "F10 must do nothing in a release build."
	key.echo = true
	if PlaytestUnlock.is_key(key, true):
		return "A held key must not repeat the unlock."
	key.echo = false
	key.physical_keycode = KEY_F9
	return "" if not PlaytestUnlock.is_key(key, true) else "Only F10 unlocks."
