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
	for door: Dictionary in area.doors:
		blocked[door.cell] = true
	for lever: Dictionary in area.levers:
		blocked[lever.cell] = true
	for cache: Dictionary in area.caches:
		blocked[cache.cell] = true
	for node: Dictionary in area.nodes:
		blocked[node.cell] = true
	for cell: Vector2i in DripMarbles.SITES.get(area.id, []):
		blocked[cell] = true
	return blocked


func test_placement_many_seeds_and_days() -> String:
	var gs := _fresh()
	var area := WalkArea.get_area(CaveCores.AREA)
	var blocked := _blocked_cells(area)
	var saw_back := false
	for open_door: bool in [false, true]:
		if open_door:
			var st := gs.walk_area_state(CaveCores.AREA)
			st.levers.append("l0")
			gs.save_walk_area(CaveCores.AREA, st)
		var state := gs.walk_area_state(CaveCores.AREA)
		var reach := state.reachable(area.spawn_cell)
		for seed_value: int in [1, 42, 777, 1984, 99999]:
			gs.set_world_seed(seed_value)
			for day: int in [0, 1, 2, 5, 17, 40]:
				var cells := CaveCores.place_all(gs, day)
				var again := CaveCores.place_all(gs, day)
				if cells != again:
					gs.free()
					return "Cave core placement must be deterministic."
				var placed: Array[Vector2i] = []
				var meetings: Array = Meetings.rooms_for_day(seed_value, day)
				for cell: Vector2i in cells:
					if cell == CaveCores.NONE:
						continue
					if area.is_solid(cell) or not reach.has(cell):
						gs.free()
						return "Placed core %s is blocked or unreachable." % cell
					if blocked.has(cell):
						gs.free()
						return "Placed core %s overlaps a mine prop." % cell
					for m: Dictionary in meetings:
						if m.area == CaveCores.AREA and area.world_to_cell(m.at) == cell:
							gs.free()
							return "Placed core %s overlaps a cave meeting." % cell
					for other: Vector2i in placed:
						var dist := absi(cell.x - other.x) + absi(cell.y - other.y)
						if dist < 2:
							gs.free()
							return "Two cave cores are too close: %s and %s." % [cell, other]
					if open_door and cell.x >= 6 and cell.y >= 1 and cell != Vector2i(6, 3):
						saw_back = true
					if not open_door and cell.x >= 6 and cell != Vector2i(6, 3):
						gs.free()
						return "Core %s placed behind closed door d0." % cell
					placed.append(cell)
				if placed.size() < 2 or placed.size() > CaveCores.COUNT:
					gs.free()
					return "Expected 2 to %d cores, got %d." % [CaveCores.COUNT, placed.size()]
	gs.free()
	return "" if saw_back else "Expected at least one core behind open door d0 across seeds/days."


func test_solo_full_job_and_farm_book_untouched() -> String:
	var old_day := GameClock.elapsed_days
	var old_walkers := CoopWalkers.in_area.duplicate(true)
	var old_place := GameState.player_places.duplicate(true)
	var gs := _fresh(4242)
	var day := 3
	GameClock.elapsed_days = float(day)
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
	GameClock.elapsed_days = float(day + 1)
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
	GameClock.elapsed_days = float(day)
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
	GameClock.elapsed_days = float(day)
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
	loaded._cave_core_turns[GameState.HOST_PLAYER_ID] = {"ticket": 1}
	loaded._cave_core_answers[GameState.HOST_PLAYER_ID] = {"ok": true, "ticket": 1}
	loaded.set_world_seed(9876)
	if not loaded.cave_cores.is_empty() or not loaded._cave_core_turns.is_empty() or not loaded._cave_core_answers.is_empty():
		problems.append("set_world_seed must reset cave_cores and active turns.")
	GameClock.elapsed_days = float(day + 1)
	gs.cave_cores = {"day": day, "done": {GameState.HOST_PLAYER_ID: [0]}}
	var pruned: Dictionary = gs.saved_to_dict(["cave_cores"])
	if not pruned.cave_cores.is_empty():
		problems.append("saved_to_dict must prune yesterday's cave_cores.")
	GameClock.elapsed_days = old_day
	gs.free()
	loaded.free()
	return " ".join(problems)
