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
		if ui.message.text != "That offer has changed. Check the job board again." or GameState.job_board != [second]:
			return "The host must refuse the stale id and leave the next job alone."
		if not Stall.new()._press(ui, second.id) or not GameState.job_board.is_empty() or GameState.active_jobs.back().id != second.id:
			return "The new card must take its own job."
		GameState.farm_loaded.emit()
		return "Loading left the board open." if ui.visible else "")


## The offer is still there, only at another place on the board: the refusal claims no reason, and nothing is accepted.
func test_an_offer_that_moved_is_not_called_taken() -> String:
	return await Panels.new()._on_a_farm(func(holder: Node) -> String:
		_setup(holder)
		var first: Dictionary = preload("res://tests/test_jobs.gd").new()._template(GameState, "lin_soil_probe")
		var second: Dictionary = first.duplicate()
		second.id = "other"
		GameState.job_board.assign([first, second])
		var ui := JobBoardUI.new()
		holder.add_child(ui)
		if not ui.open():
			return "The board should open."
		var pressed: Button = ui.rows.find_children("*", "Button", true, false)[0]
		GameState.job_board.assign([second, first])
		pressed.pressed.emit()
		var said: String = ui.message.text.to_lower()
		if said != "that offer has changed. check the job board again." or said.contains("took") or said.contains("taken") or said.contains("expired"):
			return "A moved offer should only be called changed: '%s'" % ui.message.text
		if GameState.job_board != [second, first] or not GameState.active_jobs.is_empty():
			return "A moved offer should leave the board and the jobs alone."
		return "")


func test_papers_and_board_clearance() -> String:
	return await Panels.new()._on_a_farm(func(holder: Node) -> String:
		var bay: BramBay = _setup(holder)
		for count: int in 7:
			GameState.jobs_changed.emit()
			var pinned: int = bay.papers.filter(func(note: Node3D) -> bool: return note.visible).size()
			if pinned != mini(5, count):
				return "Saw %d papers for %d jobs." % [pinned, count]
			GameState.job_board.append(GameState._job_templates()[0])
		var home: Transform3D = bay.transform
		for pose: Transform3D in [home, Transform3D(Basis(Vector3.UP, PI / 2.0), bay.position + Vector3.LEFT)]:
			bay.transform = pose
			if bay.board.global_position != pose * BramBay.BOARD:
				return "The board stayed behind."
			# Only the bay's real place has to be clear: the second pose just checks the board follows.
			var error: String = _clear(bay) if pose == home else ""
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


func test_job_cards_fit_and_refresh_keeps_place() -> String:
	return await Panels.new()._on_a_farm(func(holder: Node) -> String:
		_setup(holder)
		var offers: Array[Dictionary] = GameState._job_templates()
		offers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return (a.item + a.customer).length() > (b.item + b.customer).length())
		GameState.job_board.assign(offers.slice(0, 5))
		var ui := JobBoardUI.new()
		holder.add_child(ui)
		if not ui.open():
			return "Board did not open."
		return await Stall.new().check_layout(ui))


func test_host_checks_accept_job_for_a_walker() -> String:
	return await Panels.new()._on_a_farm(func(holder: Node) -> String:
		var bay: BramBay = _setup(holder)
		var first: Dictionary = preload("res://tests/test_jobs.gd").new()._template(GameState, "lin_soil_probe")
		GameState.job_board.assign([first])
		var who: String = "player_2"
		GameState.player_places[who] = [ZonePresence.FARM, 0]
		var near: Vector3 = bay.board.global_position
		CoopWalkers.out[who] = [near.x + 60.0, 0.0, near.z, 0.0, 0.0]
		var far: Variant = FarmCommands.execute(who, &"accept_job", [0, first.id])
		var short: Variant = FarmCommands.execute(who, &"accept_job", [0])
		var empty: Variant = FarmCommands.execute(who, &"accept_job", [0, ""])
		var typed: Variant = FarmCommands.execute(who, &"accept_job", [0, 7])
		var index: Variant = FarmCommands.execute(who, &"accept_job", ["0", first.id])
		CoopWalkers.out[who] = [near.x, 0.0, near.z, 0.0, 0.0]
		var short_near: Variant = FarmCommands.execute(who, &"accept_job", [0])
		var kept: bool = GameState.job_board == [first] and GameState.active_jobs.is_empty()
		var bad: PackedStringArray = []
		if far != FarmCommands.JOB_BOARD_WALK:
			bad.append("a walker away from the board: '%s'" % [far])
		for line: Variant in [short, empty, typed, index, short_near]:
			if not line is String or line == "":
				bad.append("a bad ask was taken: '%s'" % [line])
		if empty != "That offer has changed. Check the job board again.":
			bad.append("the empty id: '%s'" % [empty])
		if not kept:
			bad.append("the board changed")
		CoopWalkers.out.erase(who)
		return ", ".join(bad))


func test_interact_opens_the_nearer_sheet_on_foot_and_driving() -> String:
	var prior: Dictionary = CoopWalkers.out.duplicate(true)
	var result: String = await preload("res://tests/test_photo_mode.gd").new()._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
		var bay: BramBay = farm._bram_bay
		var press := InputEventAction.new()
		press.action = &"interact"
		press.pressed = true
		for walking: bool in [false, true]:
			for board: bool in [false, true]:
				var at: Vector3 = bay.global_position.lerp(bay.board.global_position, 0.62 if board else 0.38)
				CoopWalkers.out.clear()
				farm._rover.global_position = at
				bay.rover_inside = true
				if walking:
					CoopWalkers.out[GameState.local_player_id] = [at.x, at.y, at.z, 0.0, 0.0]
				var expected: OfferSheet = farm._job_board if board else farm._stall
				var target: Dictionary = farm.verb_target()
				farm._unhandled_input(press)
				if target.get("sheet") != expected or not expected.visible:
					return "Walker %s, board %s: E and prompt must agree, saw %s." % [walking, board, target]
				var before: float = GameState.fuel_can_in_hand()
				press.action = &"fuel_can"
				farm._unhandled_input(press)
				if GameState.fuel_can_in_hand() != before:
					return "The phone bought a can behind the paper."
				press.action = &"interact"
				expected.close()
		return "")
	CoopWalkers.out = prior
	return result
