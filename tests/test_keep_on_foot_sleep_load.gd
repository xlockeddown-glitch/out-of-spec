extends RefCounted
## Slice 1283 (#18): sleeping or loading keeps the player on foot if they were on foot,
## while old saves without an on-foot pose still load in the rover.

const PATH: String = "user://test_keep_on_foot_sleep_load.save"
const HOST: String = GameState.HOST_PLAYER_ID


func _clean_files() -> void:
	for suffix: String in ["", ".bak", ".tmp", ".unreadable", ".unreadable2", ".old", ".old.prev", ".new", ".new.tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _with_live(body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	_clean_files()
	var out: Variant = body.call()
	var problem: String = out if out is String else "Test exited early."
	_clean_files()
	SaveGame.farm_open = false
	SaveGame.pending_foot.clear()
	var back: String = SaveGame.restore(held)
	CoopWalkers.forget()
	return problem if problem != "" else back


func test_sleep_and_load_on_farm_keeps_player_on_foot() -> String:
	return _with_live(func() -> String:
		GameState.new_farm()
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		GameState.player_places[HOST] = [ZonePresence.FARM, 0]
		GameState.ensure_player_rover(HOST)
		var spot := Vector3(6.0, Terrain.height(Vector2(6.0, 4.0), GameState.dug), 4.0)
		CoopWalkers.stand(HOST, spot)
		CoopWalkers.out[HOST][3] = 1.25
		# Sleep through to morning on the farm.
		GameClock.skip_to_next_morning()
		if not CoopWalkers.is_out_on_farm(HOST):
			return "Sleeping on foot on the farm put the player back in the rover."
		var problem: String = SaveGame.write(PATH)
		if problem != "":
			return "Save failed: %s" % problem
		CoopWalkers.forget()
		problem = SaveGame.continue_farm(PATH)
		if problem != "":
			return "Load failed: %s" % problem
		if not CoopWalkers.is_out_on_farm(HOST):
			return "Loading a farm saved on foot must keep the player on foot."
		# Simulate FarmWalkers._exit_tree() clearing out before main_farm._ready() runs.
		CoopWalkers.out.erase(HOST)
		if not SaveGame.apply_pending_foot(SceneSwitcher.FARM_SCENE) or not CoopWalkers.is_out_on_farm(HOST):
			return "Opening the farm scene after load must restore the saved on-foot pose."
		var loaded: Array = CoopWalkers.out[HOST]
		if absf(float(loaded[0]) - 6.0) > 0.01 or absf(float(loaded[2]) - 4.0) > 0.01 or absf(float(loaded[3]) - 1.25) > 0.01:
			return "Restored pose did not match saved on-foot pose: %s" % [loaded]
		return "")


func test_sleep_on_foot_at_zone_camp_keeps_player_on_foot() -> String:
	return _with_live(func() -> String:
		GameState.new_farm()
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		GameState.rover_in_tunnels = true
		GameState.rover_zone = ZoneDepth.ZONE
		GameState.rover_depth = 0
		GameState.player_places[HOST] = [ZoneDepth.ZONE, 0]
		var start: Vector3 = GameState.parked_rover_transform(GameState.TUNNEL_ROVER, GameState.TUNNEL_START).origin
		CoopWalkers._put_in_zone(HOST, ZoneDepth.ZONE, 0, [start.x, 0.0, start.z, 0.5, 0.0])
		GameClock.skip_to_next_morning()
		CoopWalkers.prune_zone()
		if not CoopWalkers.is_in_zone(HOST, ZoneDepth.ZONE):
			return "Sleeping on foot at a zone hub camp must keep the player on foot."
		return "")


func test_old_save_without_foot_pose_loads_in_rover() -> String:
	return _with_live(func() -> String:
		GameState.new_farm()
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		CoopWalkers.forget()
		var old_data: Dictionary = SaveGame.snapshot()
		old_data.erase("foot_pose")
		old_data.erase("zone_foot")
		var problem: String = SaveGame.restore(old_data)
		if problem != "":
			return "Old save failed to load: %s" % problem
		if CoopWalkers.is_out(HOST):
			return "An old save without foot_pose must still load in the rover."
		if not SaveGame.pending_foot.is_empty():
			return "An old save must not leave a pending on-foot pose."
		return "")


## A farm saved on foot at (x, z), as the file's data.
func _saved_on_foot(x: float, z: float) -> Dictionary:
	GameState.new_farm()
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	GameState.player_places[HOST] = [ZonePresence.FARM, 0]
	CoopWalkers.forget()
	var data: Dictionary = SaveGame.snapshot()
	data["foot_pose"] = [x, Terrain.height(Vector2(x, z), GameState.dug), z, 0.0]
	return data


func test_bad_saved_pose_never_stops_a_farm_loading() -> String:
	return _with_live(func() -> String:
		var data: Dictionary = _saved_on_foot(6.0, 4.0)
		for bad: Variant in ["here", [1.0], ["a", {}, [], null], [INF, 0.0, NAN, 0.0], [99999.0, 0.0, 0.0, 0.0]]:
			data["foot_pose"] = bad
			data["zone_foot"] = "yes"
			var problem: String = SaveGame.restore(data)
			if problem != "":
				return "A farm with the pose %s did not load: %s" % [bad, problem]
			if CoopWalkers.is_out(HOST):
				return "The pose %s was used." % [bad]
		return "")


func test_spot_dug_since_falls_back_to_the_normal_start() -> String:
	return _with_live(func() -> String:
		GameState.new_farm()
		var cell := Vector2i.MAX
		for x: int in range(-12, 13):
			for z: int in range(-12, 13):
				var here := Vector2i(x, z)
				if cell == Vector2i.MAX and Terrain.dig_problem(here, GameState.dug, GameState.world_seed, GameState.stone_pieces) == "" \
						and GolfCart.clear(GameState, "", Transform3D(Basis.IDENTITY, GolfCart.ground(GameState, (Vector2(here) + Vector2.ONE * 0.5) * Terrain.CELL_M)), GolfCart.solids_for(GameState), true):
					cell = here
		if cell == Vector2i.MAX:
			return "Setup: no open diggable cell."
		var at: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
		var data: Dictionary = _saved_on_foot(at.x, at.y)
		if SaveGame.restore(data) != "" or not CoopWalkers.is_out_on_farm(HOST):
			return "Setup: the open spot was refused."
		CoopWalkers.forget()
		var farm: Dictionary = data["farm"]
		GameState.dug[cell] = 1
		data["farm"] = GameState.farm_to_dict()
		var problem: String = SaveGame.restore(data)
		data["farm"] = farm
		if problem != "":
			return "Setup: the dug farm did not load: %s" % problem
		if CoopWalkers.is_out(HOST) or SaveGame.apply_pending_foot(SceneSwitcher.FARM_SCENE):
			return "A walker was stood in a dug hole."
		return "")


func test_loaded_pose_is_used_once_by_the_first_scene() -> String:
	return _with_live(func() -> String:
		var data: Dictionary = _saved_on_foot(6.0, 4.0)
		if SaveGame.restore(data) != "":
			return "Setup: the farm did not load."
		CoopWalkers.forget()
		if SaveGame.apply_pending_foot("res://elsewhere.tscn") or not SaveGame.pending_foot.is_empty():
			return "Another scene opening must drop the pose, not keep it for later."
		if SaveGame.apply_pending_foot(SceneSwitcher.FARM_SCENE):
			return "A later visit to the farm used an old load's pose."
		return "")
