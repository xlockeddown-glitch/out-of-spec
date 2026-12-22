extends RefCounted
## Small wrongs, part five (slice 442): the long recal's lost evidence, a giver with two quests, a friend who
## left, the walk-in zones' once-a-day pay, a postcard file far too big, and notebook pages for a late joiner.

const Long: GDScript = preload("res://tests/test_long_recal.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID


# --- 4: zeroing a standard against an overdue one ---------------------------------------------

## The Long Recal finds what rests on such a standard suspect when it starts. A standard that goes to OIRM
## on its own does the same when it comes back, before that certificate clears the mark.
func test_oirm_returning_a_standard_zeroed_against_an_overdue_one_marks_what_rests_on_it() -> String:
	return Long.new()._with_farm(func(farm: Node) -> String:
		var meter: String = "field_meter_dc"
		var top: String = farm.get_sensor(meter).calibrated_by
		var unit: String = "terrarium_thermometer"
		for id: String in [top, meter]:
			farm.owned_standards[id] = Long.today()
		Long.in_order(farm)
		farm.calibrate(unit)
		farm.get_sensor(meter).error = farm.get_sensor(meter).mpe * 2.0
		farm.get_sensor(top).cal_due_day = Long.today() - 1
		if farm.calibrate(meter).traceable or not farm._untraceable_since_cal.has(meter):
			return "The meter should be adjusted, not calibrated."
		if farm.suspect_units.has(unit):
			return "Nothing is recalled by the adjustment itself."
		farm.oirm_calibrate(meter, Long.today())
		if not farm.suspect_units.has(unit):
			return "OIRM cleared the mark and what rests on the meter kept no as-found evidence."
		return "")


# --- 5: a giver with two quests ---------------------------------------------------------------

func test_bram_offers_one_story_quest_at_a_time_the_older_first() -> String:
	return Long.new()._first._with_farm(func(farm: Node, _walkers: Node) -> String:
		farm.marmalade_state["sheet"] = { "cloudy_grade": "A" }
		farm.short_state["heard"] = true
		QuestEngine.update(farm, [HOST])
		var taken: Array[String] = []
		for id: String in ["door_grease", "short_measure"]:
			if farm.quest_state.has(id):
				taken.append(id)
		if taken != ["door_grease"]:
			return "Both were eligible and the farm took %s." % [taken]
		farm.quest_state["door_grease"]["done"] = 1
		QuestEngine.update(farm, [HOST])
		return "" if farm.quest_state.has("short_measure") else "The second one never came after the first was done.")


# --- 6: a friend who left ---------------------------------------------------------------------

func test_a_record_keeps_the_name_of_a_friend_who_left() -> String:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.local_player_id = "player_1"
	gs.player_loadouts["player_2"] = { "name": "Odile", "parts": {}, "gear": [] }
	var record: Dictionary = gs.calibrate(gs.STEERING_ID, "player_2", false)
	gs.player_loadouts["player_2"] = { "name": "Wren", "parts": {}, "gear": [] }  # someone else, the same id
	var shown: String = gs.record_performer_name(record)
	var old: Dictionary = record.duplicate()
	old.erase("performed_name")
	var unnamed: String = gs.record_performer_name(old)
	var mine: String = gs.record_performer_name({ "performed_by": "player_1" })
	var bad: Dictionary = gs.farm_to_dict()
	var problem: String = gs.farm_dict_problem(bad)
	(bad["cal_log"] as Array)[0]["performed_name"] = 5
	var refused: String = gs.farm_dict_problem(bad)
	gs.free()
	if str(record.get("performed_name", "")) != "Odile" or shown != "Odile":
		return "The record names %s and shows %s." % [record.get("performed_name"), shown]
	if unnamed != GameStateScript.UNNAMED_PERFORMER:
		return "A record with no name written shows %s." % unnamed
	if mine != "You":
		return "The local player's own record shows %s." % mine
	if problem != "" or refused == "":
		return "A save with the name should load (%s) and a number for a name should not (%s)." % [problem, refused]
	return ""


# --- 8: the walk-in zones, once a day for the host ---------------------------------------------

func test_the_host_is_paid_for_a_level_and_for_map_cells_once_a_day_per_place() -> String:
	WalkAreaXp.forget()
	var first: Array[String] = WalkAreaXp.host_level("a_place", 1, 5)
	var again: Array[String] = WalkAreaXp.host_level("a_place", 1, 5)
	var deeper: Array[String] = WalkAreaXp.host_level("a_place", 2, 5)
	var next_day: Array[String] = WalkAreaXp.host_level("a_place", 1, 6)
	var cells: Array[bool] = [WalkAreaXp.host_explored("a_place", WalkAreaXp.EXPLORE_CELLS, 5),
		WalkAreaXp.host_explored("a_place", WalkAreaXp.EXPLORE_CELLS, 5),
		WalkAreaXp.host_explored("a_place", 2 * WalkAreaXp.EXPLORE_CELLS, 5),
		WalkAreaXp.host_explored("a_place", WalkAreaXp.EXPLORE_CELLS, 6)]
	WalkAreaXp.forget()
	if first != ["level"] or not again.is_empty() or deeper != ["level", "next_level"] or next_day != ["level"]:
		return "Levels paid %s, %s, %s, %s." % [first, again, deeper, next_day]
	return "" if cells == [true, false, true, true] else "Map cells paid %s." % [cells]


# --- 9: a postcard file far too big ------------------------------------------------------------

func test_a_postcard_file_far_too_big_is_left_unread() -> String:
	var folder: String = "user://test_small_wrongs_5"
	DirAccess.make_dir_recursive_absolute(folder)
	var small := Image.create(8, 8, false, Image.FORMAT_RGB8)
	var bytes: PackedByteArray = small.save_png_to_buffer()
	var path: String = folder.path_join("small.png")
	FileAccess.open(path, FileAccess.WRITE).store_buffer(bytes)
	var fine: Image = Postcard.read(path)
	# The same picture whose header says it is 60000 wide and high.
	var wide: PackedByteArray = bytes.duplicate()
	for at: int in [16, 17, 18, 19, 20, 21, 22, 23]:
		wide[at] = 0
	wide[18] = 0xEA
	wide[19] = 0x60
	wide[22] = 0xEA
	wide[23] = 0x60
	var wide_path: String = folder.path_join("wide.png")
	FileAccess.open(wide_path, FileAccess.WRITE).store_buffer(wide)
	var heavy: PackedByteArray = bytes.duplicate()
	heavy.resize(Postcard.MAX_FILE_BYTES + 1)
	var heavy_path: String = folder.path_join("heavy.png")
	var file: FileAccess = FileAccess.open(heavy_path, FileAccess.WRITE)
	file.store_buffer(heavy)
	file.close()
	var wide_read: Image = Postcard.read(wide_path)
	var heavy_read: Image = Postcard.read(heavy_path)
	for name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
	if fine == null:
		return "A small postcard should still read."
	return "" if wide_read == null and heavy_read == null else "A file far too big was read."


# --- 10: notebook pages for a friend who joins late ---------------------------------------------

func test_a_late_friend_sees_the_cache_recipes_and_gift_pets_the_farm_has() -> String:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.recipes_known["player_2"] = { "colony_stew": 1, "berry_broth": 1 }
	gs.player_pets["player_2"] = { "owned": { "crystal_weaver": "gift" }, "active": "", "help": false, "days": {} }
	var found: Dictionary = {}
	for section: Dictionary in Notebook.sections(Notebook.RECIPES, gs, "player_3") + Notebook.sections(Notebook.ANIMALS, gs, "player_3"):
		for row: Dictionary in section["rows"]:
			found[row["id"]] = row["found"]
	gs.free()
	if not found.get("colony_stew", false) or not found.get("crystal_weaver", false):
		return "A cache recipe or the gift pet is still blank for a friend who joined later: %s." % [found]
	return "" if not found.get("berry_broth", true) else "A recipe found by experiment should stay the player's own."
