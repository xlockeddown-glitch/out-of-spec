extends RefCounted

const Panels: GDScript = preload("res://tests/test_panel_pad.gd")
const Stall: GDScript = preload("res://tests/test_bram_stall.gd")


func _setup(holder: Node) -> BramBay:
	var bay := BramBay.new()
	bay.position = RoverAutopilot.stop_position("bram_bay")
	holder.add_child(bay)
	GameState.player_places[GameState.local_player_id] = [ZonePresence.FARM, 0]
	GameState.park_rover(GameState.ROVER, Transform3D(Basis.IDENTITY, bay.board.global_position + Vector3.BACK * 2.0))
	CoopWalkers.out.clear()
	GameState.lab_gates_kept = GameState.all_lab_gate_ids()
	GameState.credibility = 60
	GameState.lab_size = GameState.lab_sizes().size() - 1
	for discipline: Variant in GameState.job_disciplines():
		GameState.lab_areas[str(discipline)] = GameState.lab_area_spaces_needed("large")
	GameState.job_board.clear()
	return bay


func test_friend_took_the_pressed_offer() -> String:
	return await Panels.new()._on_a_farm(func(holder: Node) -> String:
		_setup(holder)
		var first: Dictionary = preload("res://tests/test_jobs.gd").new()._template(GameState, "lin_soil_probe")
		var second: Dictionary = first.duplicate()
		second.id = "other"
		GameState.job_board.assign([first, second])
		var ui := JobBoardUI.new()
		holder.add_child(ui)
		if not ui.open() or not ui.message.has_focus():
			return "Driver must open on safe focus."
		var pressed: Button = ui.rows.find_children("*", "Button", true, false)[0]
		if pressed.disabled or FarmCommands.execute("player_2", &"accept_job", [0, first.id]) != "":
			return "Friend could not take the first job."
		pressed.pressed.emit()
		if ui.message.text != "That job is gone." or GameState.job_board != [second]:
			return "The host must refuse the stale id and leave the next job alone."
		if not Stall.new()._press(ui, second.id) or not GameState.job_board.is_empty() or GameState.active_jobs.back().id != second.id:
			return "The new card must take its own job."
		GameState.farm_loaded.emit()
		return "Loading left the board open." if ui.visible else "")


func test_papers_and_board_clearance() -> String:
	return await Panels.new()._on_a_farm(func(holder: Node) -> String:
		var bay: BramBay = _setup(holder)
		for count: int in 7:
			GameState.jobs_changed.emit()
			var pinned: int = bay.papers.filter(func(note: Node3D) -> bool: return note.visible).size()
			if pinned != mini(5, count):
				return "Saw %d papers for %d jobs." % [pinned, count]
			GameState.job_board.append(GameState._job_templates()[0])
		for pose: Transform3D in [bay.transform, Transform3D(Basis(Vector3.UP, PI / 2.0), bay.position + Vector3.LEFT)]:
			bay.transform = pose
			if bay.board.global_position != pose * BramBay.BOARD:
				return "The board stayed behind."
			var error: String = _clear(bay)
			if error != "":
				return error
		var at: Vector3 = bay.board.global_position
		CoopWalkers.out[GameState.local_player_id] = [at.x, 0.0, at.z + 1.0, 0.0, 0.0]
		var ui := JobBoardUI.new()
		holder.add_child(ui)
		if not ui.open():
			return "Walker could not read the moved board."
		CoopWalkers.out[GameState.local_player_id][0] += 30.0
		ui._process(0.3)
		return "Walker took the board along." if ui.visible else "")


func _clear(bay: BramBay) -> String:
	for x: int in range(-11, 12):
		for z: float in [-0.2, 0.0, 0.2]:
			var world: Vector3 = bay.board.to_global(Vector3(x * 0.1, 0, z))
			var local: Vector3 = bay.to_local(world)
			var at := Vector2(world.x, world.z)
			if absf(local.x) <= 2.5 and absf(local.z) <= 2.5 or Rect2(4.5, 0, 1.4, 0.8).has_point(Vector2(local.x, local.z)):
				return "Pad or fuel stand blocked at %s." % world
			if DrawnPaths.on_drawn_path(at, 0.1) or absf(Terrain.height(at, GameState.dug) - world.y) > 0.1:
				return "Board crosses a path or misses the ground at %s." % world
			for id: String in NpcRounds.ids():
				var route: Array[Dictionary] = NpcRounds.route_points(id)
				for i: int in route.size():
					if route[i].zone == "farm" and route[i - 1].zone == "farm" and at.distance_to(
							Geometry2D.get_closest_point_to_segment(at, route[i - 1].at, route[i].at)) < 0.45:
						return "Board blocks %s at %s." % [id, world]
	return ""
