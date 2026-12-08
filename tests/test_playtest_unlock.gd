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
	elif not gs.is_lift_repaired("lava_tubes", 3):
		problem = "A lift the farm had repaired must stay repaired."
	elif not gs.is_lift_repaired(BeltDepth.ZONE, BeltHazards.STATION_DEPTH):
		problem = "The unlock must add the other lifts beside it."
	gs.free()
	return problem


func test_unlocked_farm_validates_and_survives_save_and_reload() -> String:
	return _with_live(_save_and_reload)


func _save_and_reload() -> String:
	GameState.credits = 50
	var before: Dictionary = GameState.farm_to_dict().duplicate(true)
	if PlaytestUnlock.apply(GameState) != "":
		return "The unlock refused the host."
	var data: Dictionary = SaveGame.snapshot()
	var problem: String = SaveGame.data_problem(data)
	if problem == "":
		var result: Dictionary = SaveGame.from_bytes(SaveGame.to_bytes(data), "playtest")
		problem = str(result.get("problem", "")) if not result.has("data") else ""
		if problem == "":
			data = result["data"]
	var unlocked: Dictionary = GameState.farm_to_dict().duplicate(true)
	if problem == "":
		GameState.farm_from_dict(before)
		problem = SaveGame.restore(data)
	if problem == "" and GameState.farm_to_dict() != unlocked:
		problem = "The unlocked state did not come back from a save."
	if problem == "" and (GameState.lab_level() != GameState.max_skill_level() or not GameState.shuttle_licensed or not GameState.mine_gate_open):
		problem = "The restored farm is not unlocked."
	return problem


## Runs `body` on the live autoloads and puts them back.
func _with_live(body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var open: bool = SaveGame.farm_open
	var scene: String = SaveGame.open_scene
	var args: PackedStringArray = SaveGame.user_args
	# A body that stops on a script error returns null, which must not pass.
	var out: Variant = body.call()
	var problem: String = out if out is String else "The test stopped early or did not return a String."
	SaveGame.user_args = args
	SaveGame.farm_open = open
	SaveGame.open_scene = scene
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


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


const FARM_FILES: Array[String] = ["", ".new", ".old", ".bak", ".tmp", ".unreadable"]


func _bytes_of(base: String) -> Dictionary:
	var held: Dictionary = {}
	for tail: String in FARM_FILES:
		held[tail] = FileAccess.get_file_as_bytes(base + tail) if FileAccess.file_exists(base + tail) else null
	return held


func _remove_playtest_files() -> void:
	for tail: String in FARM_FILES + [".old.1", ".bak.1"]:
		if FileAccess.file_exists(PlaytestUnlock.PLAYTEST_PATH + tail):
			DirAccess.remove_absolute(PlaytestUnlock.PLAYTEST_PATH + tail)


func test_playtest_launch_never_touches_farm_save() -> String:
	return _with_live(_playtest_launch)


func _playtest_launch() -> String:
	var before: Dictionary = _bytes_of(SaveGame.DEFAULT_PATH)
	_remove_playtest_files()
	SaveGame.user_args = PackedStringArray(["--playtest"])
	var problem: String = ""
	if SaveGame.farm_path() != PlaytestUnlock.PLAYTEST_PATH or SaveGame.farm_path(SaveGame.DEFAULT_PATH) != PlaytestUnlock.PLAYTEST_PATH:
		problem = "Both no path and DEFAULT_PATH must become the playtest save."
	elif SaveGame.farm_path(SaveGame.DEFAULT_PATH + ".bak") != PlaytestUnlock.PLAYTEST_PATH + ".bak":
		problem = "A sibling of farm.save must become a sibling of the playtest save."
	elif SaveGame.farm_path("user://other.save") != "user://other.save":
		problem = "Another explicit path must be kept."
	if problem == "":
		problem = SaveGame.start_new(SaveGame.DEFAULT_PATH)
	if problem == "" and (not FileAccess.file_exists(PlaytestUnlock.PLAYTEST_PATH) or SaveGame.exists(SaveGame.DEFAULT_PATH) != true):
		problem = "A playtest start must save to the playtest file."
	if problem == "" and (GameState.lab_level() != GameState.max_skill_level() or not GameState.shuttle_licensed):
		problem = "A playtest start must open the gates."
	if problem == "":
		GameState.credits = 7
		problem = SaveGame.write(SaveGame.DEFAULT_PATH)
	if problem == "":
		problem = SaveGame.write()
	if problem == "":
		SaveGame._autosave_queued = true
		SaveGame._autosave()
		problem = SaveGame.continue_farm(SaveGame.DEFAULT_PATH)
	if problem == "" and (GameState.credits != PlaytestUnlock.CREDITS or not SaveGame.farm_open):
		problem = "Continue must load the playtest save, topped up."
	if problem == "" and _bytes_of(SaveGame.DEFAULT_PATH) != before:
		problem = "--playtest changed or moved farm.save or its files."
	if problem == "":
		SaveGame.user_args = PackedStringArray()
		if SaveGame.farm_path() != SaveGame.DEFAULT_PATH:
			problem = "A normal launch must use farm.save."
	_remove_playtest_files()
	return problem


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


func _f10() -> InputEventKey:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F10
	key.pressed = true
	return key


## Runs `body` with the guest flag and the open-farm flag set, then puts them back.
func _with_flags(guest: bool, open: bool, body: Callable) -> String:
	var held_guest: bool = FarmCommands.guest
	var held_open: bool = SaveGame.farm_open
	FarmCommands.guest = guest
	SaveGame.farm_open = open
	var out: Variant = body.call()
	FarmCommands.guest = held_guest
	SaveGame.farm_open = held_open
	return out if out is String else "The test stopped early or did not return a String."


func test_f10_needs_an_open_farm_and_a_host() -> String:
	var gs: GameStateScript = _farm()
	var problem: String = _with_flags(false, false, func() -> String:
		if PlaytestUnlock.on_key(_f10(), gs, true) or gs.shuttle_licensed or _count_lines(gs) != 0:
			return "F10 with no farm open must do nothing and stay unhandled."
		return "")
	if problem == "":
		problem = _with_flags(true, true, func() -> String:
			if PlaytestUnlock.on_key(_f10(), gs, true) or gs.shuttle_licensed or gs.credits != 50:
				return "F10 as a guest must do nothing and stay unhandled."
			return "")
	if problem == "":
		problem = _with_flags(false, true, func() -> String:
			if PlaytestUnlock.on_key(_f10(), gs, false) or gs.shuttle_licensed:
				return "F10 in a release build must do nothing."
			var up := _f10()
			up.pressed = false
			if PlaytestUnlock.on_key(up, gs, true) or gs.shuttle_licensed:
				return "Releasing F10 must do nothing."
			if not PlaytestUnlock.on_key(_f10(), gs, true):
				return "F10 on the host's open farm must apply and be handled."
			if not gs.shuttle_licensed or gs.credits < PlaytestUnlock.CREDITS or _count_lines(gs) != 1:
				return "F10 on the host must unlock the farm."
			return "")
	gs.free()
	return problem


func test_the_hosts_unlock_reaches_a_guest_through_the_farm_sync() -> String:
	var host: GameStateScript = _unlocked()
	var guest: GameStateScript = _farm()
	var bytes: PackedByteArray = FarmSync.capture(host)
	var problem: String = "The farm was too big to share." if bytes.is_empty() else ""
	if problem == "":
		problem = _with_flags(true, false, func() -> String:
			return FarmSync.update(bytes, guest))
	if problem == "" and (guest.lab_level() != host.lab_level() or guest.lifts_repaired != host.lifts_repaired or not guest.shuttle_licensed
			or guest.zones_unlocked != host.zones_unlocked or not guest.mine_gate_open or not guest.pump_owned or guest.credits != host.credits):
		problem = "The guest did not receive the unlocked farm."
	host.free()
	guest.free()
	return problem
