extends RefCounted
## Save and load: the farm goes to plain data and a file and comes back exactly.
## The live GameState and GameClock are put back after each test.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const PATH: String = "user://test_farm.save"


func _make_state(seed_value: int = 424242) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(seed_value)
	gs.credits = 100000
	gs.crystal_ore = 50
	gs.tier1_unlocked = true
	gs.reset_credibility()
	gs.credibility = 60
	return gs


## Plays mornings so every kind of state has something in it.
func _play(gs: GameStateScript, from_day: int, days: int) -> void:
	for day: int in range(from_day, from_day + days):
		GameClock.elapsed_days = float(day)
		gs._on_time_advanced(1.0)
		gs._on_day_started(GameClock.get_day_index())
		gs._on_day_started_regrow()
		gs._tick_molt(0.001)
		gs.calibrate(gs.unit_ids()[day % gs.unit_ids().size()])
		gs.add_tire_usage(1000.0 / 3.0)
		var cell := Vector3i(day % 12 - 6, 0, 0 if day < 12 else 1)
		if gs.till(cell):
			gs.plant_crop(cell)
		if not gs.job_board.is_empty():
			gs.accept_job(0)


func _worn() -> GameStateScript:
	var gs: GameStateScript = _make_state()
	Fishing._set_landed(gs, "player_1", "west_river_lake", GameClock.get_day_index(), 6)
	gs.buy_standard("reference_gauge")
	gs.park_rover("rover_1", Transform3D(Basis(Vector3.UP, 0.1 + 0.2), Vector3(1.1, 2.2, 3.3)))
	gs.mined_fissures[&"FissureA"] = 2
	gs.dig(Vector3i(20, 0, 20))
	gs.hit_boulder(&"RockA")
	gs._spool_species.append(&"curlyhair")
	gs._spool_damaged.append(true)
	gs.slotted_spool_damaged = true
	gs.optical_silk_spools = 1
	gs.substrate_stock = { "frontier_moss": 2 }
	gs.tank_substrates = { "main": "rust_sand" }
	NpcMoods.bond(gs, "bram", "player_1", true).merge({"waved": 0, "joked": 1, "heard": {"horn": 0}, "groan": 1})
	NpcMoods.bond(gs, "bram", "player_1", true)["shown"] = {"tarantulas:curlyhair": 0}
	_play(gs, 1, 6)
	return gs


func _clean_files() -> void:
	for suffix: String in ["", ".bak", ".tmp", ".unreadable", ".unreadable2", ".old", ".old.prev", ".new", ".new.tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _differs(a: Dictionary, b: Dictionary, when: String) -> String:
	for key: Variant in a:
		if var_to_bytes(a[key]) != var_to_bytes(b.get(key)):
			return "'%s' differs %s: %s vs %s" % [key, when, a[key], b.get(key)]
	return ""


func test_every_variable_is_saved_or_named_as_not() -> String:
	var gs: GameStateScript = GameStateScript.new()
	var problems: PackedStringArray = []
	if "umbra_watch" not in gs.NOT_SAVED or gs.umbra_watch != "" or gs.farm_to_dict().umbra_state.audience != {}:
		return "A new farm has already seen the eclipse."
	if "umbra_side" not in gs.NOT_SAVED or gs.umbra_side != "" or gs.farm_to_dict().umbra_state.angles != []:
		problems.append("An old farm starts without a camp choice or staff readings.")
	if "trip_on_foot" not in gs.SAVED_LATER or gs.trip_on_foot or "_ore_at_entry" not in gs.SAVED_LATER or gs._ore_at_entry != -1:
		problems.append("An old farm starts without a walking trip or ore bill.")
	if "built_rides" not in gs.SAVED_LATER or gs.farm_to_dict().get("built_rides") != {}:
		return "Built rides must start empty."
	if "rover_grades" not in gs.SAVED_LATER or gs.farm_to_dict().get("rover_grades") != {}:
		problems.append("Every tractor starts ungraded, including those in older books.")
	if "snow_play" not in gs.SAVED_LATER or gs.farm_to_dict().get("snow_play") != {}:
		problems.append("Old farms need clear snow.")
	if "old_shapes" not in gs.SAVED_LATER or gs.farm_to_dict().get("old_shapes") != {}:
		problems.append("Old farms need an empty sand bed.")
	if "core_halves" not in gs.SAVED_LATER or gs.farm_to_dict().get("core_halves") != {}:
		problems.append("Old farms start with no cores joined.")
	if "frost_zippers" not in gs.SAVED_LATER or gs.farm_to_dict().get("frost_zippers") != {}:
		problems.append("Old farms need fresh frost.")
	if "asterisk_says" not in gs.SAVED_LATER or gs.farm_to_dict().get("asterisk_says") != {}:
		problems.append("Old farms need an empty goat record.")
	if "lins_display" not in gs.SAVED_LATER or gs.farm_to_dict().get("lins_display") != {}:
		problems.append("Old farms start with no baskets packed.")
	if "grit_sieve" not in gs.SAVED_LATER or gs.farm_to_dict().get("grit_sieve") != {}:
		problems.append("Old farms start with no grit sifted.")
	if "say_again_chet" not in gs.SAVED_LATER or gs.farm_to_dict().get("say_again_chet") != {}:
		problems.append("Old farms start without answered calls.")
	if "rabbit_crossings" not in gs.SAVED_LATER or gs.farm_to_dict().get("rabbit_crossings") != {}:
		return "A new farm starts with no rabbit crossings finished."
	if "tortoise_days" not in gs.SAVED_LATER or gs.farm_to_dict().get("tortoise_days") != {}:
		return "A new farm starts with no tortoises warmed."
	if "dew_trays" not in gs.SAVED_LATER or gs.farm_to_dict().get("dew_trays") != {}:
		problems.append("Old farms start with empty dew trays.")
	if "pollen_puffs" not in gs.SAVED_LATER or gs.farm_to_dict().get("pollen_puffs") != {}:
		return "Missing empty pollen pots."
	if "bot_baths" not in gs.SAVED_LATER or gs.farm_to_dict().get("bot_baths") != {}:
		problems.append("Old farms start with no bots washed.")
	if "wash_lines" not in gs.SAVED_LATER or gs.farm_to_dict().get("wash_lines") != {}:
		return "Old farms need empty washing lines."
	if "wobble_stacks" not in gs.SAVED_LATER or gs.farm_to_dict().get("wobble_stacks") != {}:
		problems.append("Old farms start with no stacks.")
	if "puff_boats" not in gs.SAVED_LATER or gs.farm_to_dict().get("puff_boats") != {}:
		problems.append("Missing empty boat record.")
	if "egg_runs" not in gs.SAVED_LATER or gs.farm_to_dict().get("egg_runs") != {}:
		return "Missing empty egg runs."
	if "mug_trays" not in gs.SAVED_LATER or gs.farm_to_dict().get("mug_trays") != {}:
		problems.append("Old farms start with no mugs returned.")
	if "marble_days" not in gs.SAVED_LATER or gs.farm_to_dict().get("marble_days") != {}:
		problems.append("Old farms start with no bowls finished.")
	if "knock_stones" not in gs.SAVED_LATER or gs.farm_to_dict().get("knock_stones") != {}:
		problems.append("Old farms start with no knock-knock stones opened.")
	if "crockery" not in gs.SAVED_LATER or gs.farm_to_dict().get("crockery") != {}:
		problems.append("Old farms need an empty crockery shelf.")
	if not "animals_met" in gs.SAVED_LATER or gs.farm_to_dict().get("animals_met") != {}:
		problems.append("A fresh book needs an empty, backward-compatible meeting record.")
	for field: String in ["star_finds", "star_night", "star_board"]:
		if field not in gs.SAVED_LATER or not gs.farm_to_dict()[field].is_empty():
			problems.append("An older farm needs an empty " + field)
	if "suit_rows" not in gs.SAVED_LATER or "suits_mended" not in gs.SAVED_LATER or gs.farm_to_dict().get("suit_rows") != {} or gs.farm_to_dict().get("suits_mended") != 0:
		problems.append("An older farm needs empty suit records.")
	if not "shopping_lists" in gs.SAVED_LATER or gs.farm_to_dict().get("shopping_lists") != []:
		problems.append("An older farm starts with no shopping lists.")
	for key: String in ["skip_day", "skip_records", "bottle_post", "sand_castles", "fetch_books", "pitch_book"]:
		if key not in gs.SAVED_LATER or gs.farm_to_dict().get(key) != {}:
			problems.append("An older farm needs an empty " + key + ".")
	if "chimes" not in gs.SAVED_LATER or gs.farm_to_dict().get("chimes") != {}:
		problems.append("Old books need an empty chimes record.")
	if "lamp_strings" not in gs.SAVED_LATER or gs.farm_to_dict().get("lamp_strings") != {}:
		problems.append("A fresh book needs an empty, backward-compatible lamp record.")
	if "stray_cases" not in gs.SAVED_LATER or gs.farm_to_dict().get("stray_cases") != {}:
		problems.append("Older books must start with no stray cases.")
	if "false_weights" not in gs.SAVED_LATER or gs.farm_to_dict().get("false_weights") != {}:
		problems.append("A fresh book needs an empty false weight record.")
	if "survey_rows" not in gs.SAVED_LATER or "survey_total" not in gs.SAVED_LATER or gs.farm_to_dict().survey_rows != {} or gs.farm_to_dict().survey_total != 0:
		return "An older farm needs an empty survey."
	if not "forage_taken" in gs.SAVED_LATER or gs.farm_to_dict().get("forage_taken") != {}:
		problems.append("A fresh book needs an empty, backward-compatible forage record.")
	for field: String in ["kite_books", "kite_best"]:
		if field not in gs.SAVED_LATER or gs.farm_to_dict().get(field) != {}:
			problems.append("Older books start with an empty " + field)
	if "kite_air" not in gs.NOT_SAVED or gs.farm_to_dict().has("kite_air"):
		problems.append("Flights cannot resume from a save.")
	for key: String in ["slab_climbs", "slab_total", "echo_charts", "echo_total", "skill_picks"]:
		if key not in gs.SAVED_LATER or gs.farm_to_dict().get(key) != ({} if key in ["slab_climbs", "echo_charts", "skill_picks"] else 0):
			problems.append("Missing optional on-foot record " + key)
	if "gnat_jars" not in gs.NOT_SAVED or gs.farm_to_dict().has("gnat_jars"):
		problems.append("A jar goes back on load.")
	for key: String in ["gnat_books", "gnat_total"]:
		if key not in gs.SAVED_LATER or gs.farm_to_dict().get(key) != ({} if key == "gnat_books" else 0):
			problems.append("Missing optional record " + key)
	var known: Array[String] = gs.SAVED_FIELDS + gs.SAVED_LATER + gs.NOT_SAVED
	var found: Array[String] = []
	for property: Dictionary in GameStateScript.get_script_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			found.append(property["name"])
			if not property["name"] in known:
				problems.append("'%s' is in neither SAVED_FIELDS, SAVED_LATER nor NOT_SAVED." % property["name"])
	for field: String in known:
		if not field in found:
			problems.append("'%s' is listed but is not a GameState variable." % field)
		if known.count(field) != 1:
			problems.append("'%s' is listed twice." % field)
	gs.free()
	return "\n".join(problems)


func test_round_trip_is_exact_and_play_continues_the_same() -> String:
	var elapsed: float = GameClock.elapsed_days
	var source: GameStateScript = _worn()
	source.umbra_state = UmbraCase.with_press(UmbraCase.clean(), 7, 1, false, 2.0, "guest_2")
	source.umbra_state.stage = "blinked"
	source.umbra_state.line_seconds = 21.25
	var saved_day: float = GameClock.elapsed_days
	var data: Dictionary = bytes_to_var(var_to_bytes(source.farm_to_dict()))
	var target: GameStateScript = _make_state(7)
	_play(target, 1, 2)
	var old_steering: DriftingSensor = target.steering
	GameClock.elapsed_days = saved_day
	var problem: String = target.farm_from_dict(data)
	if target.umbra_state.now_owner[1] != "guest_2" or not is_equal_approx(target.umbra_state.line_seconds, 21.25):
		problem += "Lost a stopwatch owner or camp time."
	for list: String in ["cal_log", "plantings", "audit_log", "certificate_log", "active_jobs", "owned_standards"]:
		if problem == "" and data[list].is_empty():
			problem = "The test farm must have something in %s." % list
	if problem == "":
		problem = _differs(source.farm_to_dict(), target.farm_to_dict(), "after load")
	if problem == "" and (source.certificates != target.certificates or source.last_cal_records != target.last_cal_records):
		problem = "Certificates and last records must rebuild from the logs."
	if problem == "" and target.steering != old_steering:
		problem = "Sensors must be restored in place."
	for pair: Array in [[target.last_cal_records, target.cal_log], [target.certificates, target.certificate_log]]:
		for id: String in pair[0]:
			if problem == "" and not (pair[1] as Array).any(func(r: Dictionary) -> bool: return is_same(r, pair[0][id])):
				problem = "The latest record must be the log's own entry (%s)." % id
	if problem == "":
		_play(source, int(saved_day) + 1, 12)
		_play(target, int(saved_day) + 1, 12)
		problem = _differs(source.farm_to_dict(), target.farm_to_dict(), "12 days later")
	GameClock.elapsed_days = elapsed
	source.free()
	target.free()
	return problem


class CountCopies extends "res://scripts/autoload/GameState.gd":
	var copied: Array[String] = []

	func _copy_saved(field: String) -> Variant:
		copied.append(field)
		return super(field)


func test_daily_maps_are_pruned_without_copying_first() -> String:
	var gs := CountCopies.new()
	gs.finds_taken["old"] = {"day": -1}
	gs.finds_taken["new"] = {"day": GameClock.get_day_index()}
	var saved := gs.farm_to_dict()
	var copied := gs.copied
	gs.free()
	for field: String in ["finds_taken", "pools_drained", "valves_shut", "packs_wet", "rooms_shored", "air_cleared", "charges_safe", "basalt_cleared", "basalt_knocked"]:
		if not saved.has(field) or copied.count(field) != 0:
			return "Only the pruned copy of %s should be made." % field
	return "" if copied.count("plantings") == 1 and saved.finds_taken.keys() == ["new"] else "Keep today's finds and one copy of the crops."


func test_saved_data_is_a_copy() -> String:
	var gs: GameStateScript = _make_state()
	gs.tilled_cells[Vector3i(1, 0, 1)] = true
	var data: Dictionary = gs.farm_to_dict()
	gs.tilled_cells[Vector3i(2, 0, 2)] = true
	var ok: bool = data["tilled_cells"].size() == 1
	var other: GameStateScript = _make_state(9)
	other.farm_from_dict(data)
	other.tilled_cells.clear()
	ok = ok and data["tilled_cells"].size() == 1
	gs.free()
	other.free()
	return "" if ok else "Saved data must not share with the farm."


func test_an_instrument_the_save_lacks_starts_new() -> String:
	var gs: GameStateScript = _make_state()
	var data: Dictionary = gs.farm_to_dict()
	var before: Dictionary = gs.steering.to_dict()
	data["sensors"].erase(gs.STEERING_ID)
	gs.steering.add_usage(1.0e6)
	var problem: String = gs.farm_from_dict(data)
	if problem == "" and gs.steering.to_dict() != before:
		problem = "A sensor missing from the save must not keep the old farm's state."
	gs.free()
	return problem


func test_bad_data_is_refused_whole() -> String:
	var gs: GameStateScript = _make_state()
	var good: Dictionary = gs.farm_to_dict()
	var before: PackedByteArray = var_to_bytes(good)
	var sensor_id: String = good["sensors"].keys()[0]
	var bads: Array[Dictionary] = []
	for change: Array in [["built_rides", {"player_1": {}}], ["carts", {"player_1": {}}], ["rides", {"player_1": {}}], ["_ride_m_left", {"player_1": -1.0}], ["ride_used", {"player_1": 1.0}],
		["action_counts", {"player_1": {"fish_cast": {"count": "many", "xp": 0}}}],
		["action_counts", {"player_1": {"fish_last_escape": {"count": 7, "xp": 0}}}],
		["action_counts", {"player_1": {"fish_cast": {"count": 1000000001, "xp": 0}}}],
		["fishing_poles", {"player_1": {"kind": 1}}], ["credits", "many"], ["credits", null], ["plantings", []], ["cal_log", [1]],
			["cal_log", [{}]], ["certificate_log", [{ "standard_id": 4 }]], ["phone_log", [{}]],
			["molt_progress", NAN], ["cal_log", [{ "instrument_id": "x", "mpe": NAN }]],
			["plantings", { Vector3i.ZERO: { "deep": [NAN] } }], ["rng_state", 1.5], ["sensors", []],
			["player_skill_xp", { "player_1": 5 }], ["player_skill_xp", { "player_1": { "calibration": "many" } }],
			["farm_skill_xp", { "husbandry": [] }], ["action_counts", { "player_1": { "till": 1 } }], ["sensors", { sensor_id: { "error": NAN } }], ["sensors", { sensor_id: 3 }]]:
		var bad: Dictionary = good.duplicate(true)
		bad[change[0]] = change[1]
		bads.append(bad)
	var missing: Dictionary = good.duplicate(true)
	missing.erase("owned_standards")
	bads.append(missing)
	var problem: String = ""
	for i: int in bads.size():
		if gs.farm_from_dict(bads[i]) == "":
			problem = "Bad data %d loaded." % i
		elif var_to_bytes(gs.farm_to_dict()) != before:
			problem = "Refused data %d changed the farm." % i
	gs.free()
	return problem


## Runs `body` on the live autoloads and puts them back.
func _with_live(body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	_clean_files()
	# A body that stops on a script error returns null, which must not pass.
	var out: Variant = body.call()
	var problem: String = out if out is String else "The test stopped early or did not return a String."
	_clean_files()
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


class CountReads extends "res://scripts/autoload/SaveGame.gd":
	var checks: int = 0

	func data_problem(data: Dictionary) -> String:
		checks += 1
		return super(data)


func test_continue_checks_the_file_once() -> String:
	return _with_live(func() -> String:
		GameState.credits = 876
		var problem := SaveGame.write(PATH)
		if problem != "":
			return problem
		GameState.credits = 123
		var reader := CountReads.new()
		reader.user_args = PackedStringArray()
		problem = reader.continue_farm(PATH)
		var checks := reader.checks
		reader.farm_open = false
		if problem == "" and GameState.credits == 876 and DirAccess.rename_absolute(PATH, PATH + ".tmp") == OK:
			GameState.credits = 123
			problem = reader.continue_farm(PATH)
		var recovered := reader.checks - checks
		reader.free()
		if problem != "" or GameState.credits != 876:
			return "Continue did not restore the checked farm. " + problem
		return "" if checks == 1 and recovered == 1 else "Continue made %d checks normally and %d after recovery." % [checks, recovered])


func test_file_round_trip_and_backup() -> String:
	return _with_live(_file_round_trip)


func _file_round_trip() -> String:
	for day: int in [1, 2, 3]:
		GameState.credits = 111 * day
		GameClock.elapsed_days = day + 1.0 / 3.0
		var problem: String = SaveGame.write(PATH)
		if problem != "":
			return problem
	GameState.credits = 999
	if SaveGame.read(PATH) != "" or GameState.credits != 333 or GameClock.elapsed_days != 3 + 1.0 / 3.0:
		return "The file must load what was saved last, exactly."
	DirAccess.remove_absolute(PATH)
	if not SaveGame.exists(PATH):
		return "A backup alone must count as a save."
	if SaveGame.read(PATH) != "" or GameState.credits != 222 or GameClock.elapsed_days != 2 + 1.0 / 3.0:
		return "With the save gone, the backup must load the save before."
	return ""


func test_damaged_foreign_and_newer_files_are_refused() -> String:
	return _with_live(_bad_files)


func _bad_files() -> String:
	if SaveGame.exists(PATH) or SaveGame.read(PATH) == "":
		return "A missing file must be refused."
	SaveGame.write(PATH)
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(PATH)
	var flipped: PackedByteArray = bytes.duplicate()
	flipped[flipped.size() - 20] ^= 0xFF
	var newer: PackedByteArray = bytes.duplicate()
	newer.encode_u32(SaveGame.MAGIC.length(), SaveGame.PACKED_VERSION + 1)
	var cases: Array[PackedByteArray] = [flipped, newer, bytes.slice(0, bytes.size() - 1), bytes.slice(0, 10),
		"not a save file, but a long enough piece of text to pass".to_utf8_buffer(), PackedByteArray()]
	GameState.credits = 777
	for i: int in cases.size():
		var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
		file.store_buffer(cases[i])
		file.close()
		if SaveGame.read(PATH) == "" or GameState.credits != 777:
			return "Bad file %d must be refused." % i
	SaveGame.write(PATH)
	if FileAccess.file_exists(PATH + ".bak") or not FileAccess.file_exists(PATH + ".unreadable"):
		return "A file that won't load must be set aside, not become the backup."
	_damage(PATH)
	SaveGame.write(PATH)
	if not FileAccess.file_exists(PATH + ".unreadable2"):
		return "A second file that won't load must not replace the first."
	return ""


func test_new_farm_starts_over_and_sets_the_old_one_aside() -> String:
	return _with_live(_new_farm)


func _new_farm() -> String:
	GameClock.elapsed_days = 8.5
	GameState.credits = -1234
	GameState.tilled_cells[Vector3i(1, 0, 1)] = true
	GameState.steering.add_usage(1.0e5)
	var old_seed: int = GameState.world_seed
	SaveGame.write(PATH)
	SaveGame.write(PATH)
	var problem: String = SaveGame.start_new(PATH)
	SaveGame.farm_open = false
	if problem != "":
		return problem
	var expected: GameStateScript = _first_morning(GameState.world_seed)
	# The small games are shown one by one from day 2 on (slice 1238).
	ShownFirst.begin(expected)
	problem = _differs(expected.farm_to_dict(), GameState.farm_to_dict(), "in a new farm")
	expected.free()
	if problem != "":
		return problem
	if GameState.world_seed == old_seed or GameClock.elapsed_days != 0.0:
		return "A new farm needs its own seed and day 1."
	var old: Dictionary = SaveGame.read_file(PATH + ".old")
	if not old.has("data") or old["data"]["farm"]["credits"] != -1234 or SaveGame.day_of(old["data"]) != 9:
		return "The old farm must be kept."
	if FileAccess.file_exists(PATH + ".bak"):
		return "The old farm's backup must not back up the new farm."
	return ""


## What a new game should hold for this seed.
func _first_morning(seed_value: int) -> GameStateScript:
	var farm: GameStateScript = GameStateScript.new()
	farm._set_up_farm(seed_value)
	# Loading moves ore that lies under the diner's counter (slice 833), and a new farm is loaded.
	farm._clear_counter_ore()
	# The real new game (start_new) also begins the tractor job (slice 336).
	farm.begin_tractor_job()
	# A new farm is offered its first quests before its first save.
	farm.update_quests()
	return farm


## Seed 6 draws a pocket where the counter stands; a random seed does about once in 800.
func test_a_new_farm_with_ore_under_the_counter_has_it_moved() -> String:
	var fresh: GameStateScript = GameStateScript.new()
	fresh._set_up_farm(6)
	var made: GameStateScript = GameStateScript.new()
	made.build_registry()
	var problem: String = made.farm_from_dict(fresh.farm_to_dict())
	made.begin_tractor_job()
	made.update_quests()
	var expected: GameStateScript = _first_morning(6)
	if problem == "":
		problem = _differs(expected.farm_to_dict(), made.farm_to_dict(), "in a new farm with ore under the counter")
	if problem == "" and (made.found_pockets.size() != 1 or made.new_pockets.size() != 1):
		problem = "The ore under the counter did not move."
	fresh.free()
	made.free()
	expected.free()
	return problem


func test_the_menu_hears_about_a_save_that_does_not_load() -> String:
	return _with_live(_menu_check)


func _menu_check() -> String:
	if not SaveGame.check(PATH).is_empty():
		return "No save, nothing to check."
	GameState.credits = 5
	SaveGame.write(PATH)
	SaveGame.write(PATH)
	if SaveGame.check(PATH).has("problem"):
		return "A good save has no problem."
	# Whole and undamaged, but not a farm that can load.
	var data: Dictionary = SaveGame.snapshot()
	data["farm"].erase("credits")
	SaveGame._write_data(data, PATH)
	SaveGame._write_data(data, PATH)
	var found: Dictionary = SaveGame.check(PATH)
	if not found.has("data") or not found.has("problem") or found["data"]["farm"]["credits"] != 5:
		return "The backup must be offered, with the problem."
	var menu: Control = preload("res://scripts/ui/title_menu.gd").new()
	var previous: String = SaveGame.open_path
	SaveGame.open_path = PATH
	menu._check_save()
	SaveGame.open_path = previous
	var summary: Dictionary = menu._save
	menu.free()
	if summary != {"day": SaveGame.day_of(found["data"]), "problem": found["problem"]}:
		return "The title must keep just the backup day and warning."
	if not preload("res://scripts/ui/title_menu.gd").note_for(summary).contains("Continue"):
		return "The title lost its backup warning."
	DirAccess.remove_absolute(PATH + ".bak")
	found = SaveGame.check(PATH)
	if found.has("data") or not found.has("problem"):
		return "With no backup there is only the problem."
	GameState.credits = 6
	if SaveGame.continue_farm(PATH) == "" or SaveGame.farm_open or GameState.credits != 6:
		return "A farm that can't load must not open."
	return ""


func _damage(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("damaged")
	file.close()


func test_another_short_write_keeps_the_recovered_morning() -> String:
	return _with_live(func() -> String:
		for credits: int in [10, 20]:
			GameState.credits = credits
			if SaveGame.write(PATH) != "":
				return "Could not set up the two mornings."
		var newest: PackedByteArray = FileAccess.get_file_as_bytes(PATH)
		var backup: PackedByteArray = FileAccess.get_file_as_bytes(PATH + ".bak")
		if DirAccess.rename_absolute(PATH, PATH + ".tmp") != OK:
			return "Could not leave the newest morning between renames."
		if not SaveGame.check(PATH).has("data") or FileAccess.file_exists(PATH):
			return "Looking at the shelf must leave the files alone."
		GameState.credits = 0
		var opened: bool = SaveGame.continue_farm(PATH) == "" and GameState.credits == 20
		var promoted: bool = FileAccess.file_exists(PATH) and FileAccess.get_file_as_bytes(PATH) == newest
		var held: Callable = SaveGame.read_back
		SaveGame.read_back = func(path: String) -> PackedByteArray:
			_damage(path)
			return FileAccess.get_file_as_bytes(path)
		GameState.credits = 30
		var refused: bool = SaveGame.write(PATH) != ""
		SaveGame.read_back = held
		SaveGame.farm_open = false
		if not opened or not promoted or not refused or FileAccess.get_file_as_bytes(PATH + ".bak") != backup:
			return "Continue must protect the recovered morning and leave its backup alone."
		return "" if SaveGame.read(PATH) == "" and GameState.credits == 20 else "The recovered morning must still load.")


func test_interrupted_and_damaged_saves_fall_back() -> String:
	return _with_live(_fall_back)


func _fall_back() -> String:
	for credits: int in [10, 20]:
		GameState.credits = credits
		SaveGame.write(PATH)
	# Stopped between the two renames: the newest farm is in the temporary file.
	DirAccess.rename_absolute(PATH, PATH + ".tmp")
	GameState.credits = 0
	if not SaveGame.exists(PATH) or SaveGame.read(PATH) != "" or GameState.credits != 20:
		return "A finished temporary file must load when the save is missing."
	DirAccess.rename_absolute(PATH + ".tmp", PATH)
	_damage(PATH)
	if SaveGame.read(PATH) != "" or GameState.credits != 10:
		return "With the save damaged, the backup must load."
	# Whole and undamaged, but not a farm that can load: it must not become the backup.
	var data: Dictionary = SaveGame.snapshot()
	data["farm"]["cal_log"] = [{ "instrument_id": "x", "mpe": NAN }]
	SaveGame._write_data(data, PATH)
	GameState.credits = 30
	if SaveGame.write(PATH) != "" or SaveGame.read_file(PATH + ".bak")["data"]["farm"]["credits"] != 10:
		return "A save that can't load must not replace the backup."
	var log_size: int = GameState.cal_log.size()
	GameState.cal_log.append({ "instrument_id": "x", "mpe": NAN })
	var refused: String = SaveGame.write(PATH)
	GameState.cal_log.resize(log_size)
	if refused == "" or SaveGame.read_file(PATH)["data"]["farm"]["credits"] != 30:
		return "A farm that could not load again must not be written."
	return ""


func test_a_load_moves_a_live_rover() -> String:
	return _with_live(_rover_load)


func _rover_load() -> String:
	var spot := Transform3D(Basis.IDENTITY, Vector3(5, 0, 0))
	var rover: Node3D = (load("res://scripts/rover/rover_controller.gd") as GDScript).new()
	GameState.park_rover(rover.rover_id, spot)
	var data: Dictionary = SaveGame.snapshot()
	rover.transform = Transform3D(Basis.IDENTITY, Vector3(9, 0, 9))
	GameState.farm_loaded.connect(rover._unpark)
	SaveGame.restore(data)
	var at: Vector3 = rover.position
	var parked: Vector3 = GameState.parked_rover_transform(rover.rover_id).origin
	rover.free()
	return "" if at == spot.origin and parked == at else "A load must move the rover and keep the place it is parked (%s, %s)." % [at, parked]


func test_a_new_farm_that_fails_leaves_the_saved_one_alone() -> String:
	return _with_live(_new_farm_fails)


func _new_farm_fails() -> String:
	for credits: int in [10, 20]:
		GameState.credits = credits
		SaveGame.write(PATH)
	# A folder in the way stops the write (.new.tmp) or the move aside (.old).
	for blocked: String in [PATH + ".new.tmp", PATH + ".old"]:
		DirAccess.make_dir_absolute(blocked)
		var problem: String = SaveGame.start_new(PATH)
		DirAccess.remove_absolute(blocked)
		if problem == "" or SaveGame.farm_open:
			return "A new farm must not open with %s blocked." % blocked
		if SaveGame.read_file(PATH).get("data", {}).get("farm", {}).get("credits") != 20:
			return "The saved farm must stay, with %s blocked." % blocked
		if SaveGame.read_file(PATH + ".bak").get("data", {}).get("farm", {}).get("credits") != 10:
			return "The backup must stay, with %s blocked." % blocked
	# The second move fails: the first one is undone.
	_damage(PATH)
	DirAccess.make_dir_absolute(PATH + ".old")
	var problem: String = SaveGame.start_new(PATH)
	DirAccess.remove_absolute(PATH + ".old")
	if problem == "" or not FileAccess.file_exists(PATH) or FileAccess.file_exists(PATH + ".unreadable"):
		return "A move aside must be undone when a later one fails."
	return ""


func test_only_an_open_farm_autosaves_each_morning() -> String:
	var queued: Array[bool] = []
	for open: bool in [false, true]:
		SaveGame.farm_open = open
		SaveGame._on_day_started()
		queued.append(SaveGame._autosave_queued)
	# The queued call runs later, when no farm is open: it must write nothing.
	SaveGame.farm_open = false
	return "" if queued == [false, true] else "Only an open farm may queue an autosave: %s" % [queued]


func test_a_failed_new_farm_keeps_the_older_one() -> String:
	return _with_live(_failed_new_farm)


func _failed_new_farm() -> String:
	GameState.credits = 1
	SaveGame.write(PATH)
	DirAccess.rename_absolute(PATH, PATH + ".old")
	GameState.credits = 2
	SaveGame.write(PATH)
	DirAccess.rename_absolute(PATH, PATH + ".bak")
	# A folder in the save's place: the last step, placing the new farm, fails.
	DirAccess.make_dir_absolute(PATH)
	var problem: String = SaveGame.start_new(PATH)
	var opened: bool = SaveGame.farm_open
	SaveGame.farm_open = false
	DirAccess.remove_absolute(PATH)
	if problem == "" or opened:
		return "The new farm must not open."
	for pair: Array in [[".old", 1], [".bak", 2]]:
		if SaveGame.read_file(PATH + pair[0]).get("data", {}).get("farm", {}).get("credits") != pair[1]:
			return "The %s file must be put back." % pair[0]
	for suffix: String in [".old.prev", ".new", ".new.tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			return "A %s file is left behind." % suffix
	problem = SaveGame.start_new(PATH)
	SaveGame.farm_open = false
	if problem != "" or FileAccess.file_exists(PATH + ".old.prev"):
		return "Started for real, the older farm makes way: " + problem
	return "" if SaveGame.read_file(PATH + ".old")["data"]["farm"]["credits"] == 2 else "The last farm must be the one kept."


func test_the_title_menu_note() -> String:
	var menu: GDScript = preload("res://scripts/ui/title_menu.gd")
	if menu.note_for({}) != "" or menu.note_for({ "data": {} }) != "":
		return "Nothing to say without a problem."
	var with_backup: String = menu.note_for({ "data": {}, "problem": "Bad." })
	var without: String = menu.note_for({ "problem": "Bad." })
	if not with_backup.contains("Bad.") or not with_backup.contains("Continue") or not without.contains("Bad.") or without.contains("Continue"):
		return "%s / %s" % [with_backup, without]
	return ""


func test_belt_finds_survive_a_file_round_trip_and_a_new_farm_forgets_misses() -> String:
	return _with_live(func() -> String:
		var fid: String = ZoneDepth.find_id(0, 3)
		GameState.belt_finds_taken = { "day": GameClock.get_day_index(), "ids": [fid] }
		var problem: String = SaveGame.write(PATH)
		if problem != "":
			return problem
		GameState.belt_finds_taken = {}
		GameState._belt_miss_at[GameState.local_player_id] = 777
		if SaveGame.read(PATH) != "" or GameState.belt_finds_taken_today() != [fid]:
			return "The taken belt finds must come back from the save file."
		if not GameState._belt_miss_at.is_empty():
			return "Loading a farm must drop the belt miss stamps."
		GameState._belt_miss_at[GameState.local_player_id] = 12345
		GameState.new_farm()
		if not GameState._belt_miss_at.is_empty() or not GameState.belt_finds_taken.is_empty():
			return "A new farm must forget belt misses and taken finds."
		return ""
	)


func test_daily_job_days_travel_with_their_books() -> String:
	var farm: GameStateScript = _make_state()
	farm.sticks_state = preload("res://tests/test_bridge.gd").GREETED.duplicate()
	farm.sticks_state.logged_day = 1
	farm.odd_socks = {"found": AiringCupboard.order(farm.world_seed).slice(0, 1), "day": 0}
	farm.dial_days = {farm.HOST_PLAYER_ID: {"camp_glass": 0}}
	farm.burrow_end_state = preload("res://tests/test_burrow_book.gd").new()._counted()
	farm.burrow_end_state.doors_day = 17
	farm.boasts = {"total": 2, "today": 1, "day": 17, "featured_day": 16}
	farm.cave_cores = {"day": GameClock.get_day_index(), "done": {farm.HOST_PLAYER_ID: [0]}}
	farm.cave_sieve = {"day": GameClock.get_day_index(), "done": {farm.HOST_PLAYER_ID: [0]}}
	farm.cave_frost = {"day": GameClock.get_day_index(), "done": {farm.HOST_PLAYER_ID: [1]}}
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	var other: GameStateScript = _make_state()
	var why: String = other.farm_from_dict(saved)
	if other.odd_socks != farm.odd_socks or other.dial_days != farm.dial_days or other.sticks_state != farm.sticks_state or other.burrow_end_state != farm.burrow_end_state or other.boasts != farm.boasts or other.cave_cores != farm.cave_cores or other.cave_frost != farm.cave_frost or other.cave_sieve != farm.cave_sieve:
		why += " A daily entry was lost."
	farm.free()
	other.free()
	return why


class _HoldBeds extends RefCounted:
	var in_bed: Array[String] = []
	func go_to_bed(who: String) -> String:
		if not who in in_bed:
			in_bed.append(who)
		return ""
	func get_up(who: String) -> void:
		in_bed.erase(who)


func test_paid_camp_night_survives_same_day_save_and_drops_next_day() -> String:
	var held_days: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 21.0)
	var farm: GameStateScript = _make_state()
	var beds := _HoldBeds.new()
	farm.recall_beds = beds
	farm.camps_open = [ZoneDepth.ZONE]
	farm.camp_supplies = 2
	var host: String = farm.HOST_PLAYER_ID
	# Lie down while a friend is still up, then get up before saving.
	var problem: String = farm._camp_night(host, Camp.NIGHT_COUNT, farm.camp_paid(host))
	beds.get_up(host)
	var count_before: int = int(farm.action_counts.get(host, {}).get(Camp.NIGHT_COUNT, {}).get("count", 0))
	if problem != "" or farm.camp_supplies != 1 or count_before != 1 or not farm.camp_paid(host):
		GameClock.elapsed_days = held_days
		farm.free()
		return "Setup failed: %s (supplies=%d, count=%d, paid=%s)" % [problem, farm.camp_supplies, count_before, farm.camp_paid(host)]
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	# Same-day reload keeps the paid mark and uses no second supply or quest count.
	var same_day: GameStateScript = _make_state()
	same_day.recall_beds = _HoldBeds.new()
	problem = same_day.farm_from_dict(saved)
	if problem == "" and (not same_day.camp_paid(host) or same_day.gem_state.has(Camp.PAID_KEY)):
		problem = "Same-day reload lost the paid camp mark or left %s in live gem_state." % Camp.PAID_KEY
	if problem == "":
		problem = same_day._camp_night(host, Camp.NIGHT_COUNT, same_day.camp_paid(host))
	var count_after: int = int(same_day.action_counts.get(host, {}).get(Camp.NIGHT_COUNT, {}).get("count", 0))
	if problem == "" and (same_day.camp_supplies != 1 or count_after != 1):
		problem = "Re-lying down after reload spent or counted twice (supplies=%d, count=%d)." % [same_day.camp_supplies, count_after]
	# Next-day reload drops the mark.
	GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 8.0)
	var next_day: GameStateScript = _make_state()
	if problem == "":
		problem = next_day.farm_from_dict(saved)
	if problem == "" and next_day.camp_paid(host):
		problem = "A reload on a new day must drop the previous night's paid camp mark."
	# Old saves without Camp.PAID_KEY still load cleanly.
	var old_save: Dictionary = saved.duplicate(true)
	old_save["gem_state"].erase(Camp.PAID_KEY)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 21.0)
	var old_farm: GameStateScript = _make_state()
	if problem == "":
		problem = old_farm.farm_from_dict(old_save)
	if problem == "" and old_farm.camp_paid(host):
		problem = "An old save without %s must load with no paid campers." % Camp.PAID_KEY
	GameClock.elapsed_days = held_days
	farm.free()
	same_day.free()
	next_day.free()
	old_farm.free()
	return problem


class _SoloSession extends Node:
	signal player_joined(who: String)
	signal player_left(who: String)
	var players: Array[String] = []
	func is_guest() -> bool:
		return false
	func is_hosting() -> bool:
		return true
	func someone_joining() -> bool:
		return false


class _FakeClock extends Node:
	var paused: bool = false
	var morning_waits: bool = false
	var skips: int = 0
	func skip_to_next_morning() -> void:
		skips += 1


func test_guest_expedition_survives_reload_while_day_trip_drops_and_day_ends() -> String:
	var held_days: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(6, 12.0)
	var farm: GameStateScript = _make_state()
	var host: String = farm.HOST_PLAYER_ID
	var guest_exp: String = "player_2"
	var guest_day: String = "player_3"
	var exp_end: float = Shuttle.expedition_end(GameClock.elapsed_days)
	farm.shuttle_trips[guest_exp] = { "moon": Shuttle.DEIMOS, "ends_at": exp_end, "expedition": true }
	farm.shuttle_trips[guest_day] = { "moon": Shuttle.PHOBOS, "ends_at": GameClock.elapsed_days + 0.25 }
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	var loaded: GameStateScript = _make_state()
	var problem: String = loaded.farm_from_dict(saved)
	if problem == "" and not loaded.shuttle_trips.has(guest_exp):
		problem = "An unfinished guest expedition must survive a host reload."
	if problem == "" and loaded.shuttle_trips.has(guest_day):
		problem = "A guest day trip must still drop on reload."
	# Absent guest must not block the day from ending or trigger expedition recall while away.
	var beds: Node = preload("res://scripts/autoload/CoopBeds.gd").new()
	var session := _SoloSession.new()
	session.players = [host]
	var clock := _FakeClock.new()
	beds.start(session, clock)
	beds.cooldown_ms = 0
	if problem == "":
		var bed_err: String = beds.go_to_bed(host)
		if bed_err != "" or clock.skips != 1:
			problem = "An absent guest's expedition blocked the day from ending (%s, skips=%d)." % [bed_err, clock.skips]
	# At 02:00 with the guest still absent, expedition recall must not charge or recall them.
	if problem == "":
		GameClock.elapsed_days = GameClock.elapsed_at_hour(6, 26.0)
		var credits_before: int = loaded.credits
		loaded.recall_beds = _HoldBeds.new()
		loaded._tick_expeditions()
		if loaded.credits != credits_before or not loaded.shuttle_trips.has(guest_exp):
			problem = "An absent guest was recalled or charged while away."
	# Returning before ends_at puts the guest back at the Deimos hub.
	if problem == "":
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 9.0)
		loaded._restore_trip_on_return(guest_exp)
		if loaded.place_of(guest_exp) != Shuttle.DEIMOS or not loaded.shuttle_trips.has(guest_exp):
			problem = "A returning guest with an open expedition must return to the Deimos hub."
	# After ends_at passes, the expedition drops cleanly.
	if problem == "":
		GameClock.elapsed_days = exp_end + 0.1
		loaded._restore_trip_on_return(guest_exp)
		if loaded.shuttle_trips.has(guest_exp):
			problem = "A finished guest expedition must drop once its end has passed."
	GameClock.elapsed_days = held_days
	beds.free()
	session.free()
	clock.free()
	farm.free()
	loaded.free()
	return problem



func test_unit_grade_legacy_and_day_zero() -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	var gs: GameStateScript = _make_state()
	var other: GameStateScript = _make_state()
	gs.lab_gates_kept = gs.all_lab_gate_ids()
	gs.buy_standard("reference_gauge")
	var id: String = gs.SOIL_PROBE_ID
	MinigameScore.arm(gs, id, 80)
	gs.calibrate(id)
	gs.overhaul_unit(id)
	gs.calibrate(gs.TIRE_ID, "", false)
	var book: Dictionary = gs.farm_to_dict()
	# Elapsed zero is normally day one. Exercise an explicit day-zero record too.
	book.cal_log[0].day = 0
	book.sensors[id].last_cal_day = 0
	var problem: String = other.farm_from_dict(book)
	var state: Dictionary = book.sensors[id]
	if other.get_sensor(id).first_grade != "Fine" or state.graded_by != gs.local_player_id or state.graded_name == "":
		problem += "Missing grade or signer."
	if state.overhaul != "pending" or not other.get_sensor(id).grade_due():
		problem += "The paid chance was lost on load."
	state.first_grade = "Deluxe"
	if other.farm_from_dict(book) == "" or other.get_sensor(id).first_grade != "Fine":
		problem += "A corrupt book landed."
	for unit: Dictionary in book.sensors.values():
		for key: String in ["first_grade", "graded_by", "graded_name", "overhaul"]:
			unit.erase(key)
	problem += other.farm_from_dict(book)
	if other.get_sensor(id).first_grade != "Standard" or other.get_sensor(id).graded_name != "" or other.get_sensor(id).overhaul != "":
		problem += "A legacy calibration needs Standard without an invented signer."
	if other.get_sensor(gs.TIRE_ID).last_cal_day < 0 or not other.get_sensor(gs.TIRE_ID).grade_due():
		problem += "Buying the standard alone should leave a fresh unit ungraded."
	other.free()
	gs.free()
	GameClock.elapsed_days = held
	return problem


func test_joint_setup_lives_on_the_robot() -> String:
	var gs: GameStateScript = _make_state()
	var record: Dictionary = {
		"frame": "trellis", "name": "TR-1", "state": "commissioning", "done_day": 0, "ordered_by": GameState.HOST_PLAYER_ID,
		"first_grade": "Fine", "graded_by": GameState.HOST_PLAYER_ID, "graded_name": "Fern", "overhaul": "pending",
	}
	gs.robots["TR-1"] = record.duplicate()
	gs._sync_robot_sensors(gs.robots)
	var saved: Dictionary = gs.farm_to_dict()
	gs.robots["TR-1"].overhaul = "used"
	var problem: String = gs.farm_from_dict(saved)
	if problem == "" and gs.robots["TR-1"] != record:
		problem = "Lost or aliased a robot's paid setup."
	gs.free()
	return problem


## A copy of `gs` as a later load would read it, or null when the file is refused.
func _reloaded(gs: GameStateScript) -> GameStateScript:
	var back: GameStateScript = _make_state()
	if back.farm_from_dict(bytes_to_var(var_to_bytes(gs.farm_to_dict()))) == "":
		return back
	back.free()
	return null


func test_a_load_caps_waiting_animal_gifts() -> String:
	var problems: PackedStringArray = []
	for held: Array in [[6, 6], [7, 6], [2000000000, 6], [-3, 0]]:
		var gs: GameStateScript = _make_state()
		gs.animal_groups["dome_hen"] = { "trust": 0, "fed_today": false, "unfed_streak": 0, "gifts": held[0], "find_pending": false }
		var back: GameStateScript = _reloaded(gs)
		if back == null or back.animal_gifts_waiting("dome_hen") != held[1]:
			problems.append("%d gifts should load as %d." % held)
		if back != null:
			back.free()
		gs.free()
	return " ".join(problems)


func test_a_load_leaves_no_job_at_the_bench() -> String:
	var gs: GameStateScript = _make_state()
	gs.active_jobs.append({ "job_id": "JOB-0001", "due_day": 3, "at_bench": true })
	var back: GameStateScript = _reloaded(gs)
	gs.free()
	if back == null:
		return "The farm should load."
	var held: bool = back.active_jobs.size() != 1 or back.active_jobs[0].has("at_bench")
	back.free()
	return "The job should be kept, with nobody at the bench." if held else ""


func test_a_load_gives_an_unknown_standard_back_the_data_one() -> String:
	var gs: GameStateScript = _make_state()
	var real: String = gs.hygrometer.calibrated_by
	gs.hygrometer.calibrated_by = "a_standard_long_gone"
	var back: GameStateScript = _reloaded(gs)
	gs.free()
	if back == null:
		return "The farm should load."
	var got: String = back.hygrometer.calibrated_by
	back.free()
	return "" if got == real else "The hygrometer should answer to %s again, not '%s'." % [real, got]


func test_a_load_keeps_a_lab_expansion_one_size_up() -> String:
	var problems: PackedStringArray = []
	for wanted: Dictionary in [{}, { "size": 0 }, { "size": 2 }]:
		var gs: GameStateScript = _make_state()
		gs.reset_lab()
		gs.lab_size = 1
		gs.lab_build = { "kind": "grow", "done_day": 9 }
		gs.lab_build.merge(wanted)
		var back: GameStateScript = _reloaded(gs)
		if back == null or back.lab_build.get("size") != 2:
			problems.append("A medium lab's expansion saved as %s should load as size 2." % wanted)
		if back != null:
			back.free()
		gs.free()
	return " ".join(problems)


func test_a_load_drops_a_backwards_seed_advance() -> String:
	var gs: GameStateScript = _make_state()
	var cell := Vector3i(1, 0, 1)
	if not gs.till(cell) or gs.plant_crop(cell) != "":
		gs.free()
		return "The test needs a planted cell."
	var crop: Variant = gs.plantings[cell]["crop_id"]
	gs.plantings[cell]["advance"] = -1000
	gs.harvest_bin.append({ "crop_id": crop, "advance": -1000 })
	gs.harvest_bin.append({ "crop_id": crop, "advance": 9 })
	var back: GameStateScript = _reloaded(gs)
	gs.free()
	if back == null:
		return "The farm should load."
	var got: Array = [back.plantings[cell]["advance"], back.harvest_bin[0]["advance"], back.harvest_bin[1]["advance"]]
	back.free()
	return "" if got == [0, 0, 9] else "The advances loaded as %s." % [got]


func test_a_load_drops_what_never_left_for_oirm() -> String:
	var gs: GameStateScript = _make_state()
	gs.at_oirm["humidity_generator"] = 5
	gs.oirm_trips.append({ "standard_id": "humidity_generator", "sent_day": 1, "return_day": 5, "courier": true })
	gs.at_oirm["rotary_table"] = 5
	gs.at_oirm[GameState.HYGROMETER_ID] = 5
	var back: GameStateScript = _reloaded(gs)
	gs.free()
	if back == null:
		return "The farm should load."
	var away: Array = back.at_oirm.keys()
	back.free()
	return "" if away == ["humidity_generator"] else "Only the standard with a trip should be away: %s" % [away]


func test_only_a_standard_comes_back_from_oirm_certified() -> String:
	var gs: GameStateScript = _make_state()
	gs.at_oirm[GameState.HYGROMETER_ID] = 1
	gs.at_oirm["a_standard_long_gone"] = 1
	gs._receive_oirm_returns(2)
	var wrong: bool = not gs.at_oirm.is_empty() or gs.certificates.has(GameState.HYGROMETER_ID)
	gs.free()
	return "A unit or a missing name should be dropped, not certified." if wrong else ""


func test_a_load_never_lists_more_spools_than_are_in_stock() -> String:
	var problems: PackedStringArray = []
	# [ spools in stock, listed, listed after the load ]
	for held: Array in [[0, 1, 0], [1, 0, 0], [1, 1, 1], [1, 2, 1], [-1, 1, 0]]:
		var gs: GameStateScript = _make_state()
		for i: int in held[1]:
			gs._spool_species.append(&"curlyhair")
		gs.optical_silk_spools = held[0]
		var back: GameStateScript = _reloaded(gs)
		if back == null or back.optical_silk_spools != maxi(0, held[0]) or back._spool_species.size() != held[2]:
			problems.append("%d in stock with %d listed should list %d." % held)
		if back != null:
			back.free()
		gs.free()
	return " ".join(problems)


func test_a_load_makes_the_main_tank_match_its_progress() -> String:
	var problems: PackedStringArray = []
	for held: Array in [[0.0, GameStateScript.MoltStage.ACTIVE], [1.0, GameStateScript.MoltStage.MOLTED]]:
		var gs: GameStateScript = _make_state()
		gs.molt_progress = held[0]
		gs.molt_stage = GameStateScript.MoltStage.MOLTED
		var back: GameStateScript = _reloaded(gs)
		if back == null or back.molt_stage != held[1]:
			problems.append("Silk at %s loaded as ready or not the wrong way." % held[0])
		if back != null:
			back.free()
		gs.free()
	return " ".join(problems)


func test_a_load_trims_the_damage_marks_with_the_spools() -> String:
	var gs: GameStateScript = _make_state()
	for i: int in 2:
		gs._spool_species.append(&"curlyhair")
		gs._spool_damaged.append(true)
	gs.optical_silk_spools = 1
	var back: GameStateScript = _reloaded(gs)
	gs.free()
	if back == null:
		return "The farm should load."
	var got: Array = [back._spool_species.size(), back._spool_damaged.size()]
	back.free()
	return "" if got == [1, 1] else "Species and damage marks loaded as %s." % [got]


func test_a_load_holds_the_main_tank_between_empty_and_ready() -> String:
	var problems: PackedStringArray = []
	for held: Array in [[-0.5, 0.0], [1.5, 1.0]]:
		var gs: GameStateScript = _make_state()
		gs.molt_progress = held[0]
		var back: GameStateScript = _reloaded(gs)
		if back == null or back.molt_progress != held[1]:
			problems.append("Silk at %s should load at %s." % held)
		if back != null:
			back.free()
		gs.free()
	return " ".join(problems)


func test_only_an_open_trip_or_the_crate_keeps_a_standard_at_oirm() -> String:
	var gs: GameStateScript = _make_state()
	# A trip that ended: it was closed on day 3, and nothing is waited for on day 5.
	gs.at_oirm["humidity_generator"] = 5
	gs.oirm_trips.append({ "standard_id": "humidity_generator", "sent_day": 1, "return_day": 3, "courier": true })
	# A unit is no standard, whatever the trips say.
	gs.at_oirm[GameState.HYGROMETER_ID] = 5
	gs.oirm_trips.append({ "standard_id": GameState.HYGROMETER_ID, "sent_day": 1, "return_day": 5, "courier": true })
	# Chet's crate is left alone, trip or none.
	gs.at_oirm["rotary_table"] = 5
	gs.certainty_state[ChetErrands.KEY] = { "day": 1, "sent": 1, "out": "rotary_table", "log": [], "done": 0 }
	# put_farm(): the same repair, without the check on the made-up errands.
	var back: GameStateScript = _make_state()
	back.put_farm(gs.farm_to_dict())
	var away: Array = back.at_oirm.keys()
	gs.free()
	back.free()
	return "" if away == ["rotary_table"] else "Only Chet's crate should be away: %s" % [away]


func test_a_part_or_a_guest_load_repairs_nothing() -> String:
	var gs: GameStateScript = _make_state()
	gs.molt_progress = 1.5
	var problems: PackedStringArray = []
	var part: GameStateScript = _make_state()
	part.put_farm(gs.farm_to_dict(), { "molt_progress": 0 })
	if part.molt_progress != 1.5:
		problems.append("A part was repaired: %s." % part.molt_progress)
	var held: bool = FarmCommands.guest
	var guest: GameStateScript = _make_state()
	FarmCommands.guest = true
	guest.put_farm(gs.farm_to_dict())
	FarmCommands.guest = held
	if guest.molt_progress != 1.5:
		problems.append("A guest repaired the host's farm: %s." % guest.molt_progress)
	var host: GameStateScript = _make_state()
	host.put_farm(gs.farm_to_dict())
	if host.molt_progress != 1.0:
		problems.append("A whole load on the host should repair: %s." % host.molt_progress)
	for state: GameStateScript in [gs, part, guest, host]:
		state.free()
	return " ".join(problems)


func test_a_load_tells_an_open_oirm_trip_from_a_finished_one() -> String:
	var problems: PackedStringArray = []
	for finished: bool in [true, false]:
		var gs: GameStateScript = _make_state()
		gs.at_oirm["humidity_generator"] = 5
		gs.oirm_trips.append({ "standard_id": "humidity_generator", "sent_day": 1, "return_day": 5, "courier": true })
		if finished:
			# It came home on the day waited for, and the entry was left behind.
			gs._receive_oirm_returns(5)
			gs.at_oirm["humidity_generator"] = 5
		var back: GameStateScript = _reloaded(gs)
		if back == null or back.at_oirm.has("humidity_generator") == finished:
			problems.append("A finished trip should be dropped and an open one kept (finished: %s)." % finished)
		if back != null:
			back.free()
		gs.free()
	return " ".join(problems)


const SAVED_LATER_CAP: int = 282
## Names on this branch when the cap was set. Used only to name a new entry.
const SAVED_LATER_BASE: Array[String] = [
	"gnat_books", "gnat_total", "star_finds", "star_night",
	"star_board", "kite_books", "kite_best", "echo_charts",
	"echo_total", "slab_climbs", "slab_total", "false_weights",
	"skill_picks", "traceable_lab", "rover_uplinks", "player_skill_xp",
	"farm_skill_xp", "robots", "short_state", "chet_state",
	"chet_secret", "hut_state", "hut_secret", "recal_state",
	"transfer_state", "credential_state", "credential_secret", "certainty_state",
	"downstream_state", "pucker_state", "elevator_state", "burrow_end_state",
	"maybe_state", "maybe_invited", "maybe_ending", "claim_state",
	"claim_secret", "survey_state", "survey_secret", "second_state",
	"second_secret", "breakfast_stage", "well_state", "well_secret",
	"barrel_state", "barrel_secret", "marmalade_state", "marmalade_secret",
	"door_state", "door_secret", "river_state", "river_secret",
	"groundfall_state", "old_std_state", "old_std_secret", "sticks_state",
	"quiet_state", "side_state", "umbra_state", "slotted_spool_fade_pct",
	"_spool_damaged", "slotted_spool_damaged", "phone_count", "next_player_number",
	"guest_ids", "dial_days", "odd_socks", "dug",
	"hygro_state", "hygro_secret", "boulder_hits", "found_blocks",
	"found_pockets", "rover_zone", "enclosures", "substrate_stock",
	"tank_substrates", "stone", "stone_pieces", "structures",
	"sentinel_out", "sentinel_days_unseen", "rover_lights", "cistern_liters",
	"pit_seep", "new_pockets", "pocket_pending", "robot_proposals",
	"rejection_paid", "fish_market", "fish_tired", "fishing_poles",
	"rides", "_ride_m_left", "ride_used", "built_rides",
	"diggers", "carts", "skip_day", "skip_records",
	"fetch_books", "pitch_book", "bottle_post", "sand_castles",
	"skill_effect_floor", "skill_curve", "action_counts", "_talked_on",
	"npc_moods", "npc_bonds", "_built_paid", "_travel_m_left",
	"lab_xp", "lab_areas_paid", "dug_paid", "quest_state",
	"quest_points", "xp_certificates", "xp_certificates_given", "crops_sold_in_spec",
	"player_quest_state", "xp_certificates_spent", "wheel_meters", "lab_gates_kept",
	"one_use_held", "beacons_placed", "finds_taken", "rover_depth",
	"rover_epoch", "rover_lent", "trip_on_foot", "_ore_at_entry",
	"zones_unlocked", "exposure_tier", "exposure_calm_mornings", "tagged_instruments",
	"coffee_book", "coffee_truck", "pairing_state", "last_molts",
	"line_state", "line_secret", "spider_care", "own_moon",
	"lamp_strings", "chimes", "hullabaloo_voucher", "hullabaloo_finds_taken",
	"curios", "boasts", "gem_state", "hullabaloo_state",
	"lifts_repaired", "deepest_depth", "lab_sitter", "shuttle_licensed",
	"shuttle_trips", "player_loadouts", "pump_owned", "pools_drained",
	"valves_shut", "packs_wet", "camps_open", "camp_supplies",
	"mine_gate_open", "mine_props", "rooms_shored", "mine_fans",
	"air_cleared", "charges_safe", "basalt_cleared", "basalt_knocked",
	"cold_since", "olympus_markers", "enclosure_origins", "strays_caught",
	"has_ice_studs", "deimos_cache", "test_pod", "ice_cores_held",
	"deep_ice_cores_held", "phobos_finds_taken", "belt_finds_taken", "moon_finds_taken",
	"suit_rows", "suits_mended", "forage_taken", "survey_rows",
	"survey_total", "shopping_lists", "animals_met", "deimos_crates_opened",
	"odalys_mug_sent", "master_audit_passed", "master_audit", "last_interlock_override_day",
	"audit_held_day", "intrinsic_standard", "feed_bin", "animal_groups",
	"survey_weighings", "animal_weighed_day", "rover_owners", "rover_routes",
	"rover_battery", "rover_fuel", "_fuel_clues", "fuel_in_hand",
	"rover_cans", "_fuel_kind_day", "rover_lent_from", "dose_state",
	"floaters_today", "_debris_judged", "belt_spider_day", "belt_weigh_day",
	"badge_dose", "prestige_cell_owned", "larder_state", "field_calibrations",
	"quests_known", "walk_areas", "walk_collectibles", "decor_found",
	"showpieces", "parts", "tools", "gear_condition",
	"rover_condition", "rover_repairs", "rover_grades", "upgrades_done",
	"recipes_known", "dishes_held", "fish_log", "fish_bags",
	"fish_paid", "fish_next_id", "player_pets", "hydro_trays",
	"trade_day", "trade_log", "prospect_log", "house_state",
	"layout_version", "tractor_job", "npc_rounds", "farm_fuel_tank",
	"farm_fuel_pending", "farm_fuel_book", "farm_fuel_proving", "show_tarantulas",
	"stray_cases", "vent_spider_lost_day", "pack_wrapped", "letters",
	"marble_days", "cave_cores", "cave_frost", "cave_sieve",
	"snow_play", "knock_stones", "mug_trays", "egg_runs",
	"core_halves", "frost_zippers", "asterisk_says", "lins_display",
	"grit_sieve", "say_again_chet", "rabbit_crossings", "tortoise_days",
	"dew_trays", "pollen_puffs", "bot_baths", "wash_lines",
	"wobble_stacks", "puff_boats", "old_shapes", "crockery",
	"station_gifts", "dome_on_foot",
]


func test_saved_later_does_not_grow() -> String:
	var names: Array[String] = GameState.SAVED_LATER
	var seen: Dictionary = {}
	for name: String in names:
		if seen.has(name):
			return "%s is listed twice. A new entry needs an old one folded away first, and the number may only go down." % name
		seen[name] = true
	if names.size() > SAVED_LATER_CAP:
		var extra: PackedStringArray = []
		for name: String in names:
			if not SAVED_LATER_BASE.has(name):
				extra.append(name)
		if extra.is_empty():
			return "A new entry needs an old one folded away first, and the number may only go down."
		return "%s: a new entry needs an old one folded away first, and the number may only go down." % ", ".join(extra)
	return ""
