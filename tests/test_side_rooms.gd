extends RefCounted
## Slice 601: side-room table validation, solo door traversal, hint line,
## failed swap, double press, farm arrival priority, save/load, and existing-area invariants.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")

const ROOM_A: String = "test_side_a"
const ROOM_B: String = "test_side_b"
const DOOR_BSHIFT_A: String = "test_bshift_to_a"
const DOOR_A_B: String = "test_a_to_b"
const DOOR_B_FARM: String = "test_b_to_farm"
const FARM_SPOT := Vector3(12.0, 0.0, -8.0)

var _open_flag: bool = true


func _make_room(id: String) -> WalkArea:
	var area := WalkArea.new()
	area.id = id
	area.title = id.to_upper()
	area.rows = PackedStringArray([
		"#######",
		"#.....#",
		"#.....#",
		"#.....#",
		"#######",
	])
	area.spawn_cell = Vector2i(1, 2)
	area.hatch_cell = Vector2i(1, 2)
	area.no_hatch = true
	return area


func _register_test_world() -> void:
	_open_flag = true
	WalkArea.register(_make_room(ROOM_A))
	WalkArea.register(_make_room(ROOM_B))
	SideRooms.register({
		"id": DOOR_BSHIFT_A,
		"ends": [
			{ "area": BShift.ID, "cell": Vector2i(5, 2), "land": Vector2i(5, 2), "text": "Into side A" },
			{ "area": ROOM_A, "cell": Vector2i(1, 2), "land": Vector2i(1, 2), "text": "Back to B Shift" },
		],
		"open": func(_farm: Node) -> bool: return _open_flag,
	})
	SideRooms.register({
		"id": DOOR_A_B,
		"ends": [
			{ "area": ROOM_A, "cell": Vector2i(5, 2), "land": Vector2i(4, 2), "text": "Into side B" },
			{ "area": ROOM_B, "cell": Vector2i(1, 2), "land": Vector2i(2, 2), "text": "Back to side A" },
		],
	})
	SideRooms.register({
		"id": DOOR_B_FARM,
		"ends": [
			{ "area": ROOM_B, "cell": Vector2i(5, 2), "land": Vector2i(5, 2), "text": "Out to the farm" },
			{ "area": "", "spot": func(_farm: Node) -> Vector3: return FARM_SPOT, "text": "Into side B" },
		],
	})


func _unregister_test_world() -> void:
	SideRooms.unregister(DOOR_BSHIFT_A)
	SideRooms.unregister(DOOR_A_B)
	SideRooms.unregister(DOOR_B_FARM)
	SideRooms.clear_arrival()
	WalkArea._registry.erase(ROOM_A)
	WalkArea._registry.erase(ROOM_B)


func test_side_rooms_table_validation() -> String:
	_register_test_world()
	var problem: String = ""
	if SideRooms.problem({ "id": "bad_area", "ends": [{ "area": "missing", "cell": Vector2i(1, 1), "land": Vector2i(1, 1) }, { "area": ROOM_A, "cell": Vector2i(1, 1), "land": Vector2i(1, 1) }] }) == "":
		problem = "Unknown area must fail validation."
	elif SideRooms.problem({ "id": "bad_wall", "ends": [{ "area": ROOM_A, "cell": Vector2i(0, 0), "land": Vector2i(1, 1) }, { "area": ROOM_B, "cell": Vector2i(1, 1), "land": Vector2i(1, 1) }] }) == "":
		problem = "Cell in wall must fail validation."
	elif SideRooms.problem({ "id": "bad_reach", "ends": [{ "area": ROOM_A, "cell": Vector2i(1, 2), "land": Vector2i(5, 2) }, { "area": ROOM_B, "cell": Vector2i(1, 2), "land": Vector2i(1, 2) }] }) == "":
		problem = "Landing out of reach must fail validation."
	elif SideRooms.problem({ "id": "bad_same", "ends": [{ "area": ROOM_A, "cell": Vector2i(1, 2), "land": Vector2i(1, 2) }, { "area": ROOM_A, "cell": Vector2i(2, 2), "land": Vector2i(2, 2) }] }) == "":
		problem = "Both ends in one area must fail validation."
	elif SideRooms.problem({ "id": "bad_elev", "ends": [{ "area": ElevatorRooms.LOBBY_ID, "cell": Vector2i(1, 1), "land": Vector2i(1, 1) }, { "area": ROOM_A, "cell": Vector2i(1, 1), "land": Vector2i(1, 1) }] }) == "":
		problem = "Elevator room at either end must fail validation."
	elif SideRooms.problem({ "id": DOOR_A_B, "ends": [{ "area": ROOM_A, "cell": Vector2i(1, 2), "land": Vector2i(1, 2) }, { "area": ROOM_B, "cell": Vector2i(1, 2), "land": Vector2i(1, 2) }] }) == "":
		problem = "Duplicate door id must fail validation."
	elif SideRooms.problem({ "id": "second_a_to_b", "ends": [{ "area": ROOM_A, "cell": Vector2i(5, 1), "land": Vector2i(4, 1) }, { "area": ROOM_B, "cell": Vector2i(1, 1), "land": Vector2i(2, 1) }] }) != "":
		problem = "Two doors between the same two rooms must be allowed."
	_unregister_test_world()
	return problem


func test_solo_doors_hint_failed_swap_double_press_and_farm_arrival() -> String:
	_register_test_world()
	var held_arrival: Array = [ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from]
	var held_area: Array = [WalkAreaScene.area_id, WalkAreaScene.arrive_cell]
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var swaps: Array[String] = []
	var problem: String = ""

	WalkAreaScene.begin(BShift.ID, Transform3D.IDENTITY)
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	scene.change_scene = func(path: String) -> void: swaps.append(path)
	root.add_child(scene)

	# Only one HintLabel, no STAIRS label for side doors, and hint names the door when in reach.
	var hint_labels: Array = scene.find_children("HintLabel", "Label", true, false)
	if hint_labels.size() != 1:
		problem = "Expected exactly one HintLabel, got %d." % hint_labels.size()
	if problem == "":
		for lbl: Node in scene.find_children("*", "Label3D", true, false):
			if (lbl as Label3D).text.begins_with("STAIRS"):
				problem = "Side doors must not draw STAIRS labels."
				break

	# Move to BShift -> Room A door and check hint + failed swap + double press.
	if problem == "":
		scene.walker.position = scene.area.cell_to_world(Vector2i(5, 2))
		scene._update_hint(0.2)
		if not scene._hint.text.contains("Into side A"):
			problem = "Hint line must name the side door: %s" % scene._hint.text
	if problem == "":
		scene.use_nearest()
		scene.use_nearest()  # double press must pass once
		if swaps.size() != 1 or WalkAreaScene.area_id != ROOM_A or WalkAreaScene.arrive_cell != Vector2i(1, 2):
			problem = "Double press or target mismatch: swaps=%s area=%s cell=%s" % [swaps, WalkAreaScene.area_id, WalkAreaScene.arrive_cell]
	if problem == "":
		# Failed swap restores previous area/cell and door works again.
		scene._cancel_stairs(scene._leave_undo[0], scene._leave_undo[1])
		if WalkAreaScene.area_id != BShift.ID or scene._leaving:
			problem = "Failed swap must restore previous area and clear _leaving."
	if problem == "":
		swaps.clear()
		scene.use_nearest()
		if swaps != [WalkAreaScene.SCENE_PATH] or WalkAreaScene.area_id != ROOM_A:
			problem = "Door must work again after failed swap."
	scene.free()

	# Open Room A, walk to Room B door, then back to Room A, then to Room B, then to Farm.
	if problem == "":
		var scene_a: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
		scene_a.change_scene = func(path: String) -> void: swaps.append(path)
		root.add_child(scene_a)
		if scene_a.area.has_exit():
			problem = "Side room must have has_exit() == false."
		elif scene_a.area.world_to_cell(scene_a.walker.position) != Vector2i(1, 2):
			problem = "Did not land on Room A landing cell."
		else:
			scene_a.walker.position = scene_a.area.cell_to_world(Vector2i(5, 2))
			scene_a.use_nearest()
			if WalkAreaScene.area_id != ROOM_B or WalkAreaScene.arrive_cell != Vector2i(2, 2):
				problem = "Room A -> Room B failed: area=%s cell=%s" % [WalkAreaScene.area_id, WalkAreaScene.arrive_cell]
		scene_a.free()

	if problem == "":
		var scene_b: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
		scene_b.change_scene = func(path: String) -> void: swaps.append(path)
		root.add_child(scene_b)
		if scene_b.area.world_to_cell(scene_b.walker.position) != Vector2i(2, 2):
			problem = "Did not land on Room B landing cell (2,2)."
		else:
			# Back to A, then again to B, then out to farm.
			swaps.clear()
			scene_b.walker.position = scene_b.area.cell_to_world(Vector2i(1, 2))
			scene_b.use_nearest()
			if WalkAreaScene.area_id != ROOM_A or WalkAreaScene.arrive_cell != Vector2i(4, 2):
				problem = "Room B -> Room A failed: area=%s cell=%s" % [WalkAreaScene.area_id, WalkAreaScene.arrive_cell]
		scene_b.free()

	if problem == "":
		WalkAreaScene.area_id = ROOM_B
		WalkAreaScene.arrive_cell = Vector2i(2, 2)
		var scene_b2: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
		scene_b2.change_scene = func(path: String) -> void: swaps.append(path)
		root.add_child(scene_b2)
		swaps.clear()
		scene_b2.walker.position = scene_b2.area.cell_to_world(Vector2i(5, 2))
		scene_b2.use_nearest()
		if swaps != [SceneSwitcher.FARM_SCENE]:
			problem = "Farm door must exit to FARM_SCENE, got %s" % [swaps]
		elif SideRooms.take_arrival(GameState) != FARM_SPOT:
			problem = "SideRooms.take_arrival() must return the farm door's spot."
		elif ZoneDepth.arrive_pending or ZoneDepth.arrive_from != "":
			problem = "SideRooms.take_arrival() must clear parent's ZoneDepth arrival."
		scene_b2.free()

	_unregister_test_world()
	ZoneDepth.arrive_at = held_arrival[0]
	ZoneDepth.arrive_pending = held_arrival[1]
	ZoneDepth.arrive_from = held_arrival[2]
	WalkAreaScene.area_id = held_area[0]
	WalkAreaScene.arrive_cell = held_area[1]
	CoopWalkers.forget()
	return problem


func test_save_inside_side_room_loads_on_farm() -> String:
	_register_test_world()
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	var saved: Dictionary = farm.farm_to_dict()
	var loaded: Node = GameStateScript.new()
	loaded.build_registry()
	var err: String = loaded.farm_from_dict(saved)
	var problem: String = ""
	if err != "":
		problem = "Save failed to load: %s" % err
	elif loaded.place_of(loaded.local_player_id) != ZonePresence.FARM:
		problem = "Loaded save must be on the farm."
	loaded.free()
	farm.free()
	_unregister_test_world()
	return problem


func test_existing_areas_keep_has_exit_and_entry_cells() -> String:
	var expected_no_exit: Array[String] = [
		ColonyRuin.UPPER_ID,
		ElevatorRooms.CAR_ID, "elevator_f1", "elevator_f2", "elevator_f3", "elevator_f4", "elevator_f5", "elevator_top",
	]
	var all_ids: Array[String] = [
		MineCrawl.ID, MaybeShed.ID, BShift.ID, QuietHouse.ID, BurrowEnd.ID, SingingCave.ID,
		ColonyRuin.ID, ColonyRuin.UPPER_ID, LavaCrawl.ID, AquiferCrawl.ID, VentMaze.ID,
		IceCrawl.ID, VallesCrawl.ID, OlympusCrawl.ID, PolarCrawl.ID,
		ElevatorRooms.LOBBY_ID, ElevatorRooms.CAR_ID, "elevator_f1", "elevator_f2",
		"elevator_f3", "elevator_f4", "elevator_f5", "elevator_top",
	]
	for id: String in all_ids:
		var area: WalkArea = WalkArea.get_area(id)
		if area == null:
			return "Missing existing area: %s" % id
		var want_exit: bool = not (id in expected_no_exit)
		if area.has_exit() != want_exit:
			return "has_exit() changed for %s: got %s, want %s" % [id, area.has_exit(), want_exit]
		var cells: Array[Vector2i] = WalkersScript._entry_cells(area)
		if want_exit and not (area.spawn_cell in cells):
			return "_entry_cells(%s) missing spawn_cell %s" % [id, area.spawn_cell]
		if not want_exit and (area.spawn_cell in cells) and area.stairs.is_empty():
			return "_entry_cells(%s) unexpectedly has spawn_cell" % id
	return ""
