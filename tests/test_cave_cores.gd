extends RefCounted
## Focused tests for CaveCores placement, solo flow, save/load, and CaveJobs seam.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const Mode := MinigameSettings.Mode


func _fresh(seed_value: int = 4242) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(seed_value)
	return gs


func _solve_picks(row: Dictionary) -> int:
	var picks := 0
	var steps: int = row.bands.size()
	for start: int in row.starts:
		picks = picks * 10 + posmod(-start, steps)
	return picks


func _stand_at(gs: GameStateScript, area_id: String, cell: Vector2i) -> void:
	var area := WalkArea.get_area(area_id)
	var at := area.cell_to_world(cell)
	gs._walkers().in_area[gs.local_player_id] = {"area": area_id, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


func _blocked_cells(area: WalkArea) -> Dictionary:
	var blocked: Dictionary = {}
	blocked[area.spawn_cell] = true
	blocked[area.hatch_cell] = true
	for group: Array in [area.doors, area.levers, area.caches, area.nodes, area.fishing_spots, area.ladders]:
		for part: Dictionary in group:
			blocked[part.cell] = true
	blocked[Fishing.AREA_SPOT_CELLS[area.id][1]] = true
	for group: Dictionary in [Meetings.CAVES, Meetings.ROOMS]:
		for spec: Dictionary in group.values():
			if spec.area == area.id:
				for cell: Vector2i in spec.cells:
					blocked[cell] = true
	for cell: Vector2i in DripMarbles.SITES[DripMarbles.AREAS.find(area.id)]:
		blocked[cell] = true
	return blocked


func test_placement_many_seeds_and_days() -> String:
	var gs := _fresh()
	var area := WalkArea.get_area(CaveCores.AREA)
	var blocked := _blocked_cells(area)
	var shut := WalkAreaState.new(area).reachable(area.spawn_cell)
	var lever := WalkAreaState.new(area)
	lever.levers.append("l0")
	var opened := lever.reachable(area.spawn_cell)
	var problems: PackedStringArray = []
	for cell: Vector2i in CaveCores.SHALLOW + CaveCores.DEEP:
		if area.char_at(cell) != WalkArea.FLOOR or blocked.has(cell) or not opened.has(cell) \
				or shut.has(cell) != (cell in CaveCores.SHALLOW):
			problems.append("Bad site %s." % cell)
	var seen: Dictionary = {}
	for seed_value: int in 60:
		gs.set_world_seed(seed_value * 977 + 1)
		for day: int in 40:
			gs.walk_area_state(CaveCores.AREA).levers.erase("l0")
			var before := CaveCores.place_all(gs, day)
			var state := gs.walk_area_state(CaveCores.AREA)
			state.levers.append("l0")
			gs.save_walk_area(CaveCores.AREA, state)
			var after := CaveCores.place_all(gs, day)
			for cells: Array[Vector2i] in [before, after]:
				var placed: Array = cells.filter(func(c: Vector2i) -> bool: return c != CaveCores.NONE)
				if placed.size() < 2 or placed.size() > CaveCores.COUNT:
					problems.append("Seed %d day %d placed %d." % [seed_value, day, placed.size()])
				for i: int in placed.size():
					for other: Vector2i in placed.slice(i + 1):
						if absi(placed[i].x - other.x) + absi(placed[i].y - other.y) < 2:
							problems.append("Crowded cores %s %s." % [placed[i], other])
			for slot: int in CaveCores.COUNT:
				if before[slot] != CaveCores.NONE and (not shut.has(before[slot]) or before[slot] != after[slot]):
					problems.append("Seed %d day %d: the door moved or hid core %d." % [seed_value, day, slot])
				if after[slot] != CaveCores.NONE:
					seen[after[slot]] = true
			state = gs.walk_area_state(CaveCores.AREA)
			state.levers.erase("l0")
			gs.save_walk_area(CaveCores.AREA, state)
			if not problems.is_empty():
				gs.free()
				return problems[0]
	if seen.size() != CaveCores.SHALLOW.size() + CaveCores.DEEP.size():
		problems.append("Some core sites never come up: %s" % [seen.keys()])
	gs.free()
	return " ".join(problems)


func test_forgotten_guest_keeps_cores_joined() -> String:
	var gs := _fresh()
	var day := GameClock.get_day_index()
	gs.guest_ids = {"abc": "guest_abc"}
	gs.cave_cores = {"day": day, "done": {"guest_abc": [1], GameState.HOST_PLAYER_ID: [0]}}
	gs._cave_core_turns["guest_abc"] = {"ticket": 3}
	gs._forget_a_guest([GameState.HOST_PLAYER_ID])
	var problems: PackedStringArray = []
	if "guest_abc" in gs.guest_ids.values() or gs._cave_core_turns.has("guest_abc") or gs.cave_cores.done.has("guest_abc"):
		problems.append("The forgotten guest stayed.")
	if not CaveCores.done(gs, 0, day) or not CaveCores.done(gs, 1, day):
		problems.append("A forgotten guest reopened a core.")
	var loaded := _fresh(1)
	if loaded.farm_from_dict(gs.farm_to_dict()) != "" or loaded.cave_cores != gs.cave_cores:
		problems.append("The book did not reload after forgetting a guest.")
	gs.free()
	loaded.free()
	return " ".join(problems)


func test_solo_full_job_and_farm_book_untouched() -> String:
	var old_day := GameClock.elapsed_days
	var old_walkers := CoopWalkers.in_area.duplicate(true)
	var old_place := GameState.player_places.duplicate(true)
	var gs := _fresh(4242)
	var day := 3
	GameClock.elapsed_days = float(day - 1)
	gs.player_places[gs.local_player_id] = [ZonePresence.FARM, 0]
	gs.walkers_node = CoopWalkers
	var cell := CaveCores.place(gs, 0, day)
	_stand_at(gs, CaveCores.AREA, cell)
	var xp_before := gs.skill_xp("earthworks", gs.local_player_id)
	var started := gs.cave_core_start(0, day, Mode.STANDARD, gs.local_player_id, -11)
	if not started.ok or not gs.holding_turn(gs.local_player_id):
		CoopWalkers.in_area = old_walkers
		GameClock.elapsed_days = old_day
		gs.free()
		return "Solo cave core start failed: %s" % started
	var turn: Dictionary = gs._cave_core_turns[gs.local_player_id]
	turn.from = Time.get_ticks_msec() - 1
	var row := CoreRoll.deal(gs.world_seed, day, 0, started.level, Mode.STANDARD)
	var picks := _solve_picks(row)
	var wrong := gs.cave_core_finish(started.ticket, picks + 1, gs.local_player_id)
	if wrong.ok:
		CoopWalkers.in_area = old_walkers
		GameClock.elapsed_days = old_day
		gs.free()
		return "Wrong alignment must be refused."
	var finished := gs.cave_core_finish(started.ticket, picks, gs.local_player_id)
	var source := DataManager.get_record(GameState.SKILLS_TABLE, "core_" + row.rarity, "xp_sources")
	var expected_xp := roundi(float(source.xp) * SkillPaths.xp(gs, source, gs.local_player_id))
	var xp_after := gs.skill_xp("earthworks", gs.local_player_id)
	var problems: PackedStringArray = []
	if not finished.ok:
		problems.append("Finish failed: %s" % finished)
	if xp_after - xp_before != expected_xp:
		problems.append("Expected %d earthworks XP, got %d." % [expected_xp, xp_after - xp_before])
	if not CaveCores.done(gs, 0, day):
		problems.append("Finished slot should be marked done.")
	if not gs.core_halves.is_empty():
		problems.append("Farm core_halves book must stay untouched.")
	var replay := gs.cave_core_finish(started.ticket, picks, gs.local_player_id)
	if not replay.ok or gs.skill_xp("earthworks", gs.local_player_id) != xp_after:
		problems.append("Replay must return cached answer with no double XP.")
	var again := gs.cave_core_start(0, day, Mode.OFF, gs.local_player_id, -12)
	if again.ok or again.reason != CaveCores.TAKEN:
		problems.append("Done slot must refuse restart with TAKEN.")
	GameClock.elapsed_days = float(day)
	if CaveCores.done(gs, 0, day + 1):
		problems.append("Next day must clear done state.")
	CoopWalkers.in_area = old_walkers
	GameState.player_places = old_place
	GameClock.elapsed_days = old_day
	gs.free()
	return " ".join(problems)


func test_cancel_costs_nothing() -> String:
	var old_day := GameClock.elapsed_days
	var old_walkers := CoopWalkers.in_area.duplicate(true)
	var gs := _fresh(4242)
	var day := 4
	GameClock.elapsed_days = float(day - 1)
	gs.player_places[gs.local_player_id] = [ZonePresence.FARM, 0]
	gs.walkers_node = CoopWalkers
	var cell := CaveCores.place(gs, 0, day)
	_stand_at(gs, CaveCores.AREA, cell)
	var xp_before := gs.skill_xp("earthworks", gs.local_player_id)
	var started := gs.cave_core_start(0, day, Mode.STANDARD, gs.local_player_id, -21)
	if not started.ok:
		CoopWalkers.in_area = old_walkers
		GameClock.elapsed_days = old_day
		gs.free()
		return "Start failed: %s" % started
	gs.cancel_turn(gs.local_player_id)
	var problems: PackedStringArray = []
	if gs.holding_turn(gs.local_player_id):
		problems.append("cancel_turn must release cave core turn.")
	if CaveCores.done(gs, 0, day) or gs.skill_xp("earthworks", gs.local_player_id) != xp_before:
		problems.append("Cancel must cost nothing and leave core open.")
	CoopWalkers.in_area = old_walkers
	GameClock.elapsed_days = old_day
	gs.free()
	return " ".join(problems)


func test_save_reload_old_save_bad_values_and_reset() -> String:
	var old_day := GameClock.elapsed_days
	var gs := _fresh(4242)
	var day := 6
	GameClock.elapsed_days = float(day - 1)
	gs.cave_cores = {"day": day, "done": {GameState.HOST_PLAYER_ID: [0, 1]}}
	var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var loaded := _fresh(1)
	var err := loaded.farm_from_dict(saved)
	var problems: PackedStringArray = []
	if err != "" or loaded.cave_cores != gs.cave_cores:
		problems.append("Saved cave_cores did not survive reload: %s" % err)
	saved.erase("cave_cores")
	err = loaded.farm_from_dict(saved)
	if err != "" or not loaded.cave_cores.is_empty():
		problems.append("Old save without cave_cores must load empty.")
	saved["cave_cores"] = {"day": -5, "done": {"nobody": [99]}}
	err = loaded.farm_from_dict(saved)
	if err != "" or not loaded.cave_cores.is_empty():
		problems.append("Bad cave_cores must be cleaned to {} instead of refusing the save.")
	loaded.cave_cores = {"day": day, "done": {GameState.HOST_PLAYER_ID: [0]}}
	loaded._cave_core_turns[GameState.HOST_PLAYER_ID] = {"ticket": 1, "area": CaveCores.AREA, "answer": {"mode": Mode.OFF}}
	loaded._cave_core_answers[GameState.HOST_PLAYER_ID] = {"ok": true, "ticket": 1}
	loaded.set_world_seed(9876)
	if not loaded._cave_core_turns.is_empty() or not loaded._cave_core_answers.is_empty():
		problems.append("A new world seed must drop active turns.")
	loaded.new_farm()
	if not loaded.cave_cores.is_empty():
		problems.append("A new farm kept the old cores.")
	GameClock.elapsed_days = float(day)
	gs.cave_cores = {"day": day, "done": {GameState.HOST_PLAYER_ID: [0]}}
	var pruned: Dictionary = gs.saved_to_dict(["cave_cores"])
	if not pruned.cave_cores.done.is_empty():
		problems.append("saved_to_dict must prune yesterday's cave_cores.")
	GameClock.elapsed_days = old_day
	gs.free()
	loaded.free()
	return " ".join(problems)
