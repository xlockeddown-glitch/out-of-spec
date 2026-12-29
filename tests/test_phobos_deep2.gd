extends "res://tests/coop_net.gd"
## Phobos deep, depth 2 (slice 270): a pure deterministic layout that is always
## reachable, a lit box-built scene with a lift up to deck 1, a lift down in deck 1
## under the same lab gate, and no trip or presence set by deck 2. Its finds are tested in
## test_phobos_deck2_finds.gd.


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


func _grid_problem(data: Dictionary, label: String) -> String:
	var grid: PackedStringArray = data["grid"]
	if grid.size() != PhobosDepth2.HEIGHT:
		return "Grid must be %d rows." % PhobosDepth2.HEIGHT
	var lift: Vector2i = data["lift"]
	if grid[lift.y][lift.x] != ".":
		return "Lift cell must be floor (%s)." % label
	var reached: Array[Vector2i] = ZoneDepth.reachable(grid, PhobosDepth2.START_CELL)
	if not lift in reached:
		return "Lift unreachable (%s)." % label
	var floors: int = 0
	for line: String in grid:
		if line.length() != PhobosDepth2.WIDTH:
			return "Grid must be %d columns." % PhobosDepth2.WIDTH
		floors += line.count(".")
	if reached.size() != floors:
		return "Unreachable floor (%s): %d of %d." % [label, reached.size(), floors]
	return ""


func test_layout_is_deterministic_and_reachable_on_sampled_seeds() -> String:
	var a: Dictionary = PhobosDepth2.layout(424242, 5)
	var b: Dictionary = PhobosDepth2.layout(424242, 5)
	if a["grid"] != b["grid"] or a["start"] != b["start"] or a["lift"] != b["lift"]:
		return "Same seed and day must produce the exact same layout."
	if a["depth"] != 2 or PhobosDepth2.ZONE != Shuttle.PHOBOS:
		return "Deck 2 is Phobos depth 2."
	for seed_index: int in 40:
		var world_seed: int = 1000 + seed_index * 7919
		for day: int in range(1, 31):
			var problem: String = _grid_problem(PhobosDepth2.layout(world_seed, day), "seed %d day %d" % [world_seed, day])
			if problem != "":
				return problem
	return ""


## layout() only depends on 4^3 pieces x 2^3 flips x 2 x 2 draws; check every one of them.
func test_every_draw_combination_is_fully_reachable() -> String:
	var rooms: int = PhobosDepth2.ROOM_SLOTS.size()
	var pieces: int = PhobosDepth2.PIECES.size()
	var total: int = int(pow(float(pieces * 2), float(rooms))) * 4
	var checked: int = 0
	for code: int in total:
		var rest: int = code
		var picks: Array[int] = []
		var flips: Array[int] = []
		for _slot: int in rooms:
			picks.append(rest % pieces)
			rest /= pieces
			flips.append(rest % 2)
			rest /= 2
		var data: Dictionary = PhobosDepth2.layout_from(1, picks, flips, rest % 2, (rest / 2) % 2)
		var problem: String = _grid_problem(data, "draws %s %s %d" % [picks, flips, rest])
		if problem != "":
			return problem
		checked += 1
	if checked != 2048:
		return "Expected 2048 combinations, checked %d." % checked
	return ""


func test_every_piece_connects_all_edges_in_both_flips() -> String:
	for index: int in PhobosDepth2.PIECES.size():
		var piece: Array = PhobosDepth2.PIECES[index]
		for flipped: bool in [false, true]:
			var grid := PackedStringArray()
			for y: int in 4:
				var line: String = piece[y]
				grid.append(line.reverse() if flipped else line)
			var start := Vector2i(-1, -1)
			var floors: int = 0
			for y: int in 4:
				for x: int in 4:
					if grid[y][x] == ".":
						floors += 1
						if start.x < 0:
							start = Vector2i(x, y)
			if ZoneDepth.reachable(grid, start).size() != floors:
				return "Piece %d (flipped %s) has a cut-off floor cell." % [index, flipped]
			for edge: Array in [[0, 0, 1, 0], [0, 3, 1, 0], [0, 0, 0, 1], [3, 0, 0, 1]]:
				var open: bool = false
				for i: int in 4:
					if grid[int(edge[1]) + int(edge[3]) * i][int(edge[0]) + int(edge[2]) * i] == ".":
						open = true
				if not open:
					return "Piece %d (flipped %s) has a walled edge." % [index, flipped]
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
	if deck.lamps.size() != 2 + PhobosDepth2.ROOM_SLOTS.size():
		problem = "Deck 2 needs one lamp per room, got %d." % deck.lamps.size()
	elif deck.lift_up_click == null:
		problem = "Deck 2 needs a lift up clickable."
	else:
		var grid: PackedStringArray = deck.layout_data["grid"]
		for y: int in PhobosDepth2.HEIGHT:
			for x: int in PhobosDepth2.WIDTH:
				if grid[y][x] == "." and not _lit(deck, PhobosDepth2.cell_to_world(Vector2i(x, y))):
					problem = "Floor cell (%d, %d) is not lit." % [x, y]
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
		var deck_before_swap: Dictionary = GameState._on_phobos_deck.duplicate(true)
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
		if problem == "" and GameState._on_phobos_deck != deck_before_swap:
			problem = "Dropping deck 1 for deck 2 must not clear the deck flag."
		deep = null
	if deep != null:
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


## Runs a deck 1 -> deck 2 -> deck 1 round trip after a wipe; returns "" or the problem.
func _round_trip(as_guest: bool) -> String:
	var held_gates: Array[String] = GameState.lab_gates_kept
	var held_xp: int = GameState.lab_xp
	var held_trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var held_places: Dictionary = GameState.player_places.duplicate(true)
	var held_deck: Dictionary = GameState._on_phobos_deck.duplicate(true)
	var held_wiped: Dictionary = GameState._phobos_wiped.duplicate(true)
	var held_clock: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	GameClock.elapsed_days = 6.25
	var me: String = GameState.local_player_id
	GameState.shuttle_trips[me] = { "moon": Shuttle.PHOBOS, "ends_at": 1.0e9 }
	GameState.player_places[me] = [Shuttle.PHOBOS, 0]
	GameState.lab_gates_kept = [PhobosDepth.DEEP_GATE]
	var problem: String = ""
	# As in the game: opening deck 1 enters it and dusts the optics, so the wipe comes after.
	var deep: PhobosDeep = _open(PhobosDeep.SCENE_PATH) as PhobosDeep
	GameState.enter_phobos_deep()
	GameState.wipe_phobos_dust()
	if GameState.is_phobos_dusty(me):
		problem = "Setup: the wipe should have cleaned the optics."
	var seen: Array[String] = []
	deep.change_scene = func(path: String) -> void: seen.append(path)
	deep.dusty = false
	deep.walker.position = PhobosDepth.cell_to_world(PhobosDepth.LIFT_DOWN_CELL)
	var deck_before: Dictionary = GameState._on_phobos_deck.duplicate(true)
	var wiped_before: Dictionary = GameState._phobos_wiped.duplicate(true)
	if as_guest:
		FarmCommands.guest = true
		# A guest's own lab state is not the host's: the lift must not refuse on it.
		GameState.lab_gates_kept.clear()
		GameState.lab_xp = 0
	deep._on_lift_down()
	if problem == "" and seen != [PhobosDeep2.SCENE_PATH]:
		problem = "The lift down must go to deck 2, got %s (guest %s)." % [seen, as_guest]
	_drop(deep)
	if problem == "":
		var deck: PhobosDeep2 = _open(PhobosDeep2.SCENE_PATH) as PhobosDeep2
		if deck.dusty:
			problem = "The wipe must follow the player down to deck 2."
		deck.change_scene = func(_path: String) -> void: pass
		deck.walker.position = PhobosDepth2.cell_to_world(PhobosDepth2.LIFT_CELL)
		deck._on_lift_up()
		_drop(deck)
		var back: PhobosDeep = _open(PhobosDeep.SCENE_PATH) as PhobosDeep
		if back.dusty:
			problem = "Coming back from deck 2 must not re-dust the optics (guest %s)." % as_guest
		elif back._dust_tip != "":
			problem = "Coming back from deck 2 must not show the dust tip."
		elif GameState._on_phobos_deck != deck_before or GameState._phobos_wiped != wiped_before:
			problem = "The round trip must not touch deck or wipe state (enter/leave_phobos_deep)."
		elif GameState.is_phobos_dusty(me):
			problem = "The host's wipe must survive the round trip."
		_drop(back)
	PhobosDeep.arrive_at_lift = false
	FarmCommands.guest = held_guest
	GameState._on_phobos_deck = held_deck
	GameState._phobos_wiped = held_wiped
	GameState.player_places = held_places
	GameState.shuttle_trips = held_trips
	GameState.lab_gates_kept = held_gates
	GameState.lab_xp = held_xp
	GameClock.elapsed_days = held_clock
	return problem


func test_round_trip_keeps_the_wipe_and_presence() -> String:
	return _round_trip(false)


func test_guest_round_trip_keeps_its_wipe_and_ignores_local_lab_state() -> String:
	return _round_trip(true)


func test_recall_on_deck_2_goes_home_by_signal_and_by_grace() -> String:
	var held_trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var me: String = GameState.local_player_id
	var problem: String = ""
	GameState.shuttle_trips[me] = { "moon": Shuttle.PHOBOS, "ends_at": 1.0e9 }
	var deck: PhobosDeep2 = _open(PhobosDeep2.SCENE_PATH) as PhobosDeep2
	var seen: Array[String] = []
	deck.change_scene = func(path: String) -> void: seen.append(path)
	GameState.shuttle_trips.erase(me)
	GameState.shuttle_trips_changed.emit()
	if seen != [SceneSwitcher.FARM_SCENE]:
		problem = "A recall while on deck 2 must go to the farm, got %s." % [seen]
	_drop(deck)
	if problem == "":
		# No trip at all: after the grace period the host walks home.
		var late: PhobosDeep2 = _open(PhobosDeep2.SCENE_PATH) as PhobosDeep2
		var late_seen: Array[String] = []
		late.change_scene = func(path: String) -> void: late_seen.append(path)
		late._since_s = PhobosDeep2.GRACE_S + 1.0
		late._process(0.1)
		if late_seen != [SceneSwitcher.FARM_SCENE]:
			problem = "No trip past the grace period must go to the farm, got %s." % [late_seen]
		_drop(late)
	GameState.shuttle_trips = held_trips
	return problem


## A guest whose trip sync is late reports exactly what deck 1 does: Phobos depth 0, and the
## host takes that as no change (presence stays on the moon, the deck flag is untouched).
func test_deck_2_grace_report_matches_deck_1_and_leaves_host_presence_alone() -> String:
	for path: String in ["res://scripts/world/phobos_deep.gd", "res://scripts/world/phobos_deep2.gd"]:
		if not FileAccess.get_file_as_string(path).contains("&\"report_place\", [Shuttle.PHOBOS, 0])"):
			return "%s must report [Shuttle.PHOBOS, 0] on its grace path." % path
	var held_trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var held_places: Dictionary = GameState.player_places.duplicate(true)
	var held_deck: Dictionary = GameState._on_phobos_deck.duplicate(true)
	var me: String = GameState.local_player_id
	GameState.shuttle_trips[me] = { "moon": Shuttle.PHOBOS, "ends_at": 1.0e9 }
	GameState.player_places[me] = [Shuttle.PHOBOS, 0]
	GameState._on_phobos_deck[me] = PhobosDepth.DEPTH
	var reply: String = GameState.report_place(Shuttle.PHOBOS, 0, me)
	var problem: String = ""
	if reply != "":
		problem = "The grace report must be accepted for a player on a trip: %s" % reply
	elif GameState.place_of(me) != Shuttle.PHOBOS or GameState.depth_of(me) != 0 or not bool(GameState._on_phobos_deck.get(me, false)):
		problem = "The grace report must not move presence or clear the deck flag."
	GameState._on_phobos_deck = held_deck
	GameState.player_places = held_places
	GameState.shuttle_trips = held_trips
	return problem


func test_deck_2_does_not_broadcast_or_place_peers() -> String:
	# Walking is keys only and PhobosWalker never sends its position, so deck 2 adds no ghosts.
	var source: String = FileAccess.get_file_as_string("res://scripts/world/phobos_walker.gd")
	for word: String in ["CoopSession", "CoopWalkers", "rpc"]:
		if source.contains(word):
			return "PhobosWalker must not broadcast its position (found %s)." % word
	return ""
