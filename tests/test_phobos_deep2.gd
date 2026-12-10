extends "res://tests/coop_net.gd"
## Phobos deep, depth 2 (slice 270): a pure deterministic layout that is always
## reachable, a lit box-built scene with a lift up to deck 1, a lift down in deck 1
## under the same lab gate, and no trip, presence, or save state set by deck 2.


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _open(scene_path: String) -> Node:
	var node: Node = (load(scene_path) as PackedScene).instantiate()
	_root().add_child(node)
	return node


func _drop(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func test_layout_is_deterministic_and_fully_reachable() -> String:
	var a: Dictionary = PhobosDepth2.layout(424242, 5)
	var b: Dictionary = PhobosDepth2.layout(424242, 5)
	if a["grid"] != b["grid"] or a["start"] != b["start"] or a["lift"] != b["lift"]:
		return "Same seed and day must produce the exact same layout."
	if a["depth"] != 2 or PhobosDepth2.ZONE != Shuttle.PHOBOS:
		return "Deck 2 is Phobos depth 2."
	for seed_index: int in 40:
		var world_seed: int = 1000 + seed_index * 7919
		for day: int in range(1, 31):
			var data: Dictionary = PhobosDepth2.layout(world_seed, day)
			var grid: PackedStringArray = data["grid"]
			if grid.size() != PhobosDepth2.HEIGHT:
				return "Grid must be %d rows." % PhobosDepth2.HEIGHT
			var lift: Vector2i = data["lift"]
			if grid[lift.y][lift.x] != ".":
				return "Lift cell must be floor (seed %d day %d)." % [world_seed, day]
			var reached: Array[Vector2i] = ZoneDepth.reachable(grid, PhobosDepth2.START_CELL)
			if not lift in reached:
				return "Lift unreachable on seed %d day %d." % [world_seed, day]
			var floors: int = 0
			for line: String in grid:
				if line.length() != PhobosDepth2.WIDTH:
					return "Grid must be %d columns." % PhobosDepth2.WIDTH
				floors += line.count(".")
			if reached.size() != floors:
				return "Unreachable floor on seed %d day %d (%d of %d)." % [world_seed, day, reached.size(), floors]
			if data.has("finds"):
				return "Deck 2 has no finds."
	return ""


func test_lift_down_cell_is_a_clear_trunk_floor_cell_in_deck_1() -> String:
	var cell: Vector2i = PhobosDepth.LIFT_DOWN_CELL
	if not PhobosDepth.TRUNK.has_point(cell) or LarderWing.ROOM.has_point(cell):
		return "Lift down must stand in the trunk, outside the Larder wing."
	for seed_val: int in [101, 424242, 999999]:
		for day: int in range(1, 16):
			var data: Dictionary = PhobosDepth.layout(seed_val, day)
			var grid: PackedStringArray = data["grid"]
			if grid[cell.y][cell.x] != ".":
				return "Lift down must be floor."
			if cell in [PhobosDepth.START_CELL, PhobosDepth.HATCH_CELL, PhobosDepth.WIPE_CELL, LarderWing.BULKHEAD, LarderWing.DOCK]:
				return "Lift down overlaps a fixed cell."
			for find: Dictionary in data["finds"]:
				if find["cell"] == cell:
					return "Lift down overlaps a find."
	return ""


func test_scene_is_lit_and_has_a_lift_up_that_returns_to_deck_1() -> String:
	var held_trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	GameState.shuttle_trips[GameState.local_player_id] = { "moon": Shuttle.PHOBOS, "ends_at": 1.0e9 }
	var deck: PhobosDeep2 = _open(PhobosDeep2.SCENE_PATH) as PhobosDeep2
	var problem: String = ""
	if deck.lamps.size() < 3:
		problem = "Deck 2 needs lamps over its rooms, got %d." % deck.lamps.size()
	elif deck.lift_up_click == null:
		problem = "Deck 2 needs a lift up clickable."
	else:
		for room: Rect2i in [PhobosDepth2.ARRIVAL_ROOM, PhobosDepth2.TRUNK]:
			if not _lit(deck, PhobosDepth2.cell_to_world(room.position + room.size / 2)):
				problem = "Room %s is not lit." % [room]
		for slot: Vector2i in PhobosDepth2.ROOM_SLOTS:
			if not _lit(deck, PhobosDepth2.cell_to_world(slot + PhobosDepth2.ROOM_SIZE / 2)):
				problem = "Room at %s is not lit." % [slot]
	if problem == "":
		var seen: Array[String] = []
		deck.change_scene = func(path: String) -> void: seen.append(path)
		deck.walker.position = PhobosDepth2.cell_to_world(PhobosDepth2.START_CELL)
		deck._on_lift_up()
		if seen != [PhobosDeep.SCENE_PATH] or not PhobosDeep.arrive_at_lift:
			problem = "The lift up must go to deck 1 and set PhobosDeep.arrive_at_lift: %s" % [seen]
	PhobosDeep.arrive_at_lift = false
	_drop(deck)
	GameState.shuttle_trips = held_trips
	return problem


func _lit(deck: PhobosDeep2, at: Vector3) -> bool:
	for lamp: OmniLight3D in deck.lamps:
		if Vector2(lamp.position.x - at.x, lamp.position.z - at.z).length() < lamp.omni_range:
			return true
	return false


func test_deck_1_lift_down_reaches_deck_2_under_the_same_gate() -> String:
	var held_gates: Array[String] = GameState.lab_gates_kept
	var held_xp: int = GameState.lab_xp
	var held_trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var held_places: Dictionary = GameState.player_places.duplicate(true)
	var held_deck: Dictionary = GameState._on_phobos_deck.duplicate(true)
	var held_clock: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.25
	GameState.shuttle_trips[GameState.local_player_id] = { "moon": Shuttle.PHOBOS, "ends_at": 1.0e9 }
	GameState.player_places[GameState.local_player_id] = [Shuttle.PHOBOS, 0]
	GameState.lab_gates_kept = [PhobosDepth.DEEP_GATE]
	GameState.enter_phobos_deep()
	var deep: PhobosDeep = _open(PhobosDeep.SCENE_PATH) as PhobosDeep
	var problem: String = ""
	if deep.lift_down_click == null:
		problem = "Deck 1 needs a lift down clickable."
	else:
		var seen: Array[String] = []
		deep.change_scene = func(path: String) -> void: seen.append(path)
		deep.walker.position = PhobosDepth.cell_to_world(PhobosDepth.LIFT_DOWN_CELL)
		# Closed gate: refused, stays put.
		GameState.lab_gates_kept.clear()
		GameState.lab_xp = 0
		deep._on_lift_down()
		if not seen.is_empty():
			problem = "A closed lab gate must keep the lift down shut."
		GameState.lab_gates_kept.append(PhobosDepth.DEEP_GATE)
		deep._on_lift_down()
		if problem == "" and seen != [PhobosDeep2.SCENE_PATH]:
			problem = "The lift down must reach deck 2, got %s." % [seen]
	_drop(deep)

	# Deck 2 sets no trip or deck state, and coming back arrives at the lift.
	if problem == "":
		var before_trips: Dictionary = GameState.shuttle_trips.duplicate(true)
		var before_deck: Dictionary = GameState._on_phobos_deck.duplicate(true)
		var deck: PhobosDeep2 = _open(PhobosDeep2.SCENE_PATH) as PhobosDeep2
		deck.change_scene = func(_path: String) -> void: pass
		deck.walker.position = PhobosDepth2.cell_to_world(PhobosDepth2.LIFT_CELL)
		deck._on_lift_up()
		_drop(deck)
		if GameState.shuttle_trips != before_trips or GameState._on_phobos_deck != before_deck:
			problem = "Deck 2 must not change trip or deck state."
		elif not PhobosDeep.arrive_at_lift:
			problem = "Deck 2 must flag the lift arrival."
		else:
			var back: PhobosDeep = _open(PhobosDeep.SCENE_PATH) as PhobosDeep
			var lift_at: Vector3 = PhobosDepth.cell_to_world(PhobosDepth.LIFT_DOWN_CELL)
			if PhobosDeep.arrive_at_lift or Vector2(back.walker.position.x - lift_at.x, back.walker.position.z - lift_at.z).length() > 3.0:
				problem = "Deck 1 must put the walker by the lift when returning."
			_drop(back)
	PhobosDeep.arrive_at_lift = false
	GameState._on_phobos_deck = held_deck
	GameState.player_places = held_places
	GameState.shuttle_trips = held_trips
	GameState.lab_gates_kept = held_gates
	GameState.lab_xp = held_xp
	GameClock.elapsed_days = held_clock
	return problem
