extends RefCounted
## Small wrongs, part five (slice 442): a giver with two quests, a friend who
## left, the walk-in zones' once-a-day pay, a postcard file far too big, and notebook pages for a late joiner.

const Long: GDScript = preload("res://tests/test_long_recal.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID


# --- 5: a giver with two quests ---------------------------------------------------------------

func test_bram_offers_one_story_quest_at_a_time_the_older_first() -> String:
	return Long.new()._first._with_farm(func(farm: Node, _walkers: Node) -> String:
		farm.marmalade_state = { "sheet": { "cloudy_grade": "A" }, "phase": "rest", "round": 2 }
		if farm.door_stage != "ask" or farm.short_stage != "ready":
			return "Both should be waiting to be asked about, not %s and %s." % [farm.door_stage, farm.short_stage]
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


## Asking Bram about the meter while his door errand is open: that story is under way, and its quest
## is what tells the player how it goes on.
func test_a_story_the_player_began_brings_its_quest_at_once() -> String:
	return Long.new()._first._with_farm(func(farm: Node, _walkers: Node) -> String:
		farm.marmalade_state = { "sheet": { "cloudy_grade": "A" }, "phase": "rest", "round": 2 }
		QuestEngine.update(farm, [HOST])
		if not farm.quest_state.has("door_grease") or farm.quest_state.has("short_measure"):
			return "Only the door errand should be open before the player asks about the meter."
		farm.short_state["heard"] = true
		QuestEngine.update(farm, [HOST])
		return "" if farm.quest_state.has("short_measure") else "The player asked about the meter and its quest never came.")


# --- 6: a friend who left ---------------------------------------------------------------------

func test_a_record_keeps_the_name_of_a_friend_who_left() -> String:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.local_player_id = "player_1"
	gs.player_loadouts["player_2"] = { "name": "Odile", "parts": {}, "gear": [] }
	var record: Dictionary = gs.calibrate(gs.STEERING_ID, "player_2", false)
	gs.player_loadouts["player_2"] = { "name": "Wren", "parts": {}, "gear": [] }  # goes by another name now
	var shown: String = gs.record_performer_name(record)
	gs.player_loadouts.erase("player_2")
	var forgotten: String = gs.record_performer_name(record)
	gs.player_loadouts["player_2"] = { "name": "Wren", "parts": {}, "gear": [] }
	var old: Dictionary = record.duplicate()
	old.erase("performed_name")
	var unnamed: String = gs.record_performer_name(old)
	var mine: String = gs.record_performer_name({ "performed_by": "player_1" })
	# Picking a name later, or having shared it with a friend, leaves the player's own records "You".
	gs.player_loadouts["player_1"] = { "name": "Ryan", "parts": {}, "gear": [] }
	var host_old: String = gs.record_performer_name({ "performed_by": "player_1", "performed_name": "PLAYER 1" })
	var host_shared: String = gs.record_performer_name({ "performed_by": "player_1", "performed_name": "Ryan (1)" })
	var unchosen: String = gs.record_performer_name({ "performed_by": "player_2", "performed_name": "PLAYER 2" })
	gs.local_player_id = "player_2"
	var guest_shared: String = gs.record_performer_name({ "performed_by": "player_2", "performed_name": "Wren (2)" })
	var guest_other: String = gs.record_performer_name(record)
	var host_seen: String = gs.record_performer_name({ "performed_by": "player_1" })
	gs.local_player_id = "player_1"
	var bad: Dictionary = gs.farm_to_dict()
	var problem: String = gs.farm_dict_problem(bad)
	(bad["cal_log"] as Array)[0]["performed_name"] = 5
	var refused: String = gs.farm_dict_problem(bad)
	gs.free()
	if str(record.get("performed_name", "")) != "Odile" or shown != "Odile":
		return "The record names %s and shows %s." % [record.get("performed_name"), shown]
	if forgotten != "Odile":
		return "A friend the farm has forgotten is shown as %s." % forgotten
	if unnamed != "Wren":
		return "A record with no name written shows %s." % unnamed
	if [host_old, host_shared, unchosen, guest_shared, guest_other, host_seen] != ["You", "You", "Wren", "You", "You", "Ryan"]:
		return "Names shown: %s." % [[host_old, host_shared, unchosen, guest_shared, guest_other, host_seen]]
	if mine != "You":
		return "The local player's own record shows %s." % mine
	if problem != "" or refused == "":
		return "A save with the name should load (%s) and a number for a name should not (%s)." % [problem, refused]
	return ""


# --- 8: the walk-in zones, once a day for the host ---------------------------------------------

func test_the_host_is_paid_for_a_level_and_for_map_cells_once_a_day_per_place() -> String:
	var farm: Node = GameStateScript.new()
	var first: Array[String] = WalkAreaXp.host_level(OlympusCrawl.ID, 1, 5, farm)
	var again: Array[String] = WalkAreaXp.host_level(OlympusCrawl.ID, 1, 5, farm)
	var deeper: Array[String] = WalkAreaXp.host_level(OlympusCrawl.ID, 2, 5, farm)
	var next_day: Array[String] = WalkAreaXp.host_level(OlympusCrawl.ID, 1, 6, farm)
	var cells: Array[bool] = [WalkAreaXp.host_explored(VentMaze.ID, WalkAreaXp.EXPLORE_CELLS, 5, farm),
		WalkAreaXp.host_explored(VentMaze.ID, WalkAreaXp.EXPLORE_CELLS, 5, farm),
		WalkAreaXp.host_explored(VentMaze.ID, 2 * WalkAreaXp.EXPLORE_CELLS, 5, farm),
		WalkAreaXp.host_explored(VentMaze.ID, WalkAreaXp.EXPLORE_CELLS, 6, farm)]
	farm.free()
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
	var said: Dictionary = {}
	for section: Dictionary in Notebook.sections(Notebook.RECIPES, gs, "player_3") + Notebook.sections(Notebook.ANIMALS, gs, "player_3"):
		for row: Dictionary in section["rows"]:
			found[row["id"]] = row["found"]
			said[row["id"]] = row["text"]
	gs.free()
	if said.get("colony_stew") != Notebook.FARM_KNOWS or said.get("crystal_weaver") != Notebook.FARM_GIVEN:
		return "The page speaks as if they were this player's own: %s, %s." % [said.get("colony_stew"), said.get("crystal_weaver")]
	if not found.get("colony_stew", false) or not found.get("crystal_weaver", false):
		return "A cache recipe or the gift pet is still blank for a friend who joined later: %s." % [found]
	return "" if not found.get("berry_broth", true) else "A recipe found by experiment should stay the player's own."
