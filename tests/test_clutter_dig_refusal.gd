extends RefCounted

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

# [PLACEHOLDER] Fixed regression seed and refusal text.
const SEED: int = 0
const BOULDER_TEXT: String = "A boulder is in the way."
const LANE_TEXT: String = "Keep the rover lane clear."


func test_big_prop_refusal_follows_visibility() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var gs: Node = load("res://scripts/autoload/GameState.gd").new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.stone = 1
	var saved_dug: Dictionary[Vector2i, int] = GameState.dug
	var saved_stone: Dictionary[Vector2i, int] = GameState.stone_pieces
	var saved_seed: int = GameState.world_seed
	GameState.dug = gs.dug
	GameState.stone_pieces = gs.stone_pieces
	var footprint: Array[Vector2i] = _clear_footprint()
	GameState.world_seed = SEED
	var scatter := SurfaceScatter.new()
	tree.root.add_child(scatter)
	gs.terrain_changed.connect(scatter._refresh)
	gs.stone_changed.connect(scatter._refresh)
	var result: String = _visibility_problem(gs, scatter, footprint)
	scatter.free()
	if result == "" and gs.dig_problem(footprint[0]) != BOULDER_TEXT:
		result = "A freed scatter stopped refusing digging"
	gs.free()
	GameState.dug = saved_dug
	GameState.stone_pieces = saved_stone
	GameState.world_seed = saved_seed
	return result


## A big prop footprint where nothing but the prop itself would refuse a dig or stone.
func _clear_footprint() -> Array[Vector2i]:
	var lanes: Dictionary = BigScatter.lane_cells()
	for prop: Dictionary in BigScatter.props(SEED):
		var cells: Array[Vector2i] = prop["cells"]
		var clear: bool = true
		for cell: Vector2i in cells:
			if not Terrain.can_dig(cell) or HillDressing.is_at_rock(cell) or BiomeMarkers.is_blocked_cell(cell) 					or BiomeData.is_road_cell(cell) or Terrain.is_near_water(cell) or cell in lanes:
				clear = false
				break
		if clear:
			return cells
	return []


func _own_stones_problem(gs: Node, footprint: Array[Vector2i]) -> String:
	var pit: Vector2i = footprint[0]
	var other: Vector2i = footprint[1]
	GameState.stone_pieces[pit] = StonePieces.CHANNEL
	if gs.dig_problem(other) != BOULDER_TEXT or gs.dig_problem(pit) != BOULDER_TEXT:
		return "A stone only the autoload has changed another farm's answer"
	GameState.stone_pieces.clear()
	gs.stone_pieces[pit] = StonePieces.CHANNEL
	if gs.dig_problem(pit) != gs.STONE_IN_THE_WAY or gs.dig_problem(other) != "":
		return "The farm's own stone was not the one checked: %s" % gs.dig_problem(other)
	return ""


func _visibility_problem(gs: Node, scatter: SurfaceScatter, footprint: Array[Vector2i]) -> String:
	if footprint.is_empty():
		return "No clear big prop footprint to test"
	if footprint.size() < 2:
		return "The footprint needs at least two cells"
	var pit: Vector2i = footprint[0]
	var other: Vector2i = footprint[1]
	var at := Vector3i(pit.x, 0, pit.y)
	var beside := Vector3i(other.x, 0, other.y)
	scatter.build(SEED)
	var indices: PackedInt32Array = scatter.big_props_at(pit)
	scatter.build(SEED)
	if indices.is_empty() or scatter.big_props_at(pit) != indices:
		return "The same seed changed the footprint lookup"
	for cell: Vector2i in footprint:
		if not Terrain.can_dig(cell) or gs.dig_problem(cell, true) != BOULDER_TEXT:
			return "The outline or can_dig disagrees at %s" % cell
		if gs.dig(Vector3i(cell.x, 0, cell.y)) != BOULDER_TEXT or gs.place_stone(Vector3i(cell.x, 0, cell.y), StonePieces.CHANNEL) != BOULDER_TEXT:
			return "The visible big prop failed to refuse an edit at %s" % cell
	# Load an old pit with enough clearance to dig another step.
	gs.dug[pit] = 1
	for neighbor: Vector2i in Terrain.neighbors(pit):
		gs.dug[neighbor] = 1
	scatter.build(SEED)
	if gs.dig_problem(pit, true) != "":
		return "The hidden prop still blocks deepening the old pit"
	for neighbor: Vector2i in Terrain.neighbors(pit):
		gs.dug.erase(neighbor)
	if gs.dig_problem(other, true) != "" or gs.place_stone(beside, StonePieces.CHANNEL) != "":
		return "The old pit failed to clear the rest of the footprint"
	if gs.fill(at) != "" or gs.dig_problem(pit, true) != "":
		return "The prop refused while stone still covered part of its footprint"
	if gs.place_stone(beside, StonePieces.TAKE_UP) != "":
		return "The old stone couldn't be removed"
	if gs.dig_problem(pit, true) != BOULDER_TEXT or gs.place_stone(at, StonePieces.CHANNEL) != BOULDER_TEXT:
		return "Clearing the last edit failed to restore refusal"
	gs.dug[pit] = 1
	gs.terrain_changed.emit()
	if gs.fill(at) != "" or gs.dig_problem(pit, true) != BOULDER_TEXT or not Terrain.can_dig(pit):
		return "Refilling the pit failed to restore refusal with can_dig unchanged"
	return ""


func test_marked_lane_refuses_dig_and_stone_but_a_pocket_stays_diggable() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var gs: Node = load("res://scripts/autoload/GameState.gd").new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	var scatter := SurfaceScatter.new()
	tree.root.add_child(scatter)
	var result: String = "No clear marked lane cell to test"
	for cell: Vector2i in BigScatter.lane_cells():
		if not Terrain.can_dig(cell) or HillDressing.is_at_rock(cell) or BiomeMarkers.is_blocked_cell(cell) or BiomeData.is_road_cell(cell):
			continue
		var at := Vector3i(cell.x, 0, cell.y)
		result = ""
		if gs.dig_problem(cell, true) != LANE_TEXT or gs.dig(at) != LANE_TEXT or gs.place_stone(at, StonePieces.CHANNEL) != LANE_TEXT:
			result = "The marked lane failed to refuse digging or stone at %s" % cell
		gs.new_pockets.append(cell)
		if gs.dig_problem(cell, true) == LANE_TEXT or gs.place_stone(at, StonePieces.CHANNEL) != LANE_TEXT:
			result = "An ore pocket on a lane must stay diggable but take no stone at %s" % cell
		break
	scatter.free()
	gs.free()
	return result


func test_refusal_needs_no_scene_node() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var scatter := SurfaceScatter.new()
	tree.root.add_child(scatter)
	scatter.free()
	var none: Dictionary[Vector2i, int] = {}
	var result: String = ""
	var footprint: Array[Vector2i] = []
	for prop: Dictionary in BigScatter.props(SEED):
		footprint = prop["cells"]
		break
	if footprint.size() < 2:
		result = "No big prop footprint to test"
	elif SurfaceScatter.ground_edit_problem(footprint[1], none, none, SEED) != BOULDER_TEXT:
		result = "A freed scatter stopped refusing under a visible prop"
	else:
		var dug: Dictionary[Vector2i, int] = {footprint[0]: 1}
		var pieces: Dictionary[Vector2i, int] = {footprint[0]: StonePieces.CHANNEL}
		if SurfaceScatter.ground_edit_problem(footprint[1], dug, none, SEED) != "" or SurfaceScatter.ground_edit_problem(footprint[1], none, pieces, SEED) != "":
			result = "A hidden prop still refuses"
	for cell: Vector2i in BigScatter.lane_cells():
		if SurfaceScatter.ground_edit_problem(cell, none, none, SEED) != LANE_TEXT:
			result = "A lane cell stopped refusing without a scene"
		break
	return result


func test_stone_refuses_on_a_lane_cell() -> String:
	var gs: Node = load("res://scripts/autoload/GameState.gd").new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.stone = 1
	var result: String = "No clear marked lane cell to test"
	for cell: Vector2i in BigScatter.lane_cells():
		if not Terrain.can_dig(cell) or HillDressing.is_at_rock(cell) or BiomeMarkers.is_blocked_cell(cell) or BiomeData.is_road_cell(cell):
			continue
		result = ""
		if gs.place_stone(Vector3i(cell.x, 0, cell.y), StonePieces.CHANNEL) != LANE_TEXT:
			result = "Stone on a lane cell was not refused"
		break
	gs.free()
	return result


## A farm that is not the autoload is checked against its own seed and stones.
func test_a_farms_own_stones_are_the_ones_checked() -> String:
	var gs: Node = load("res://scripts/autoload/GameState.gd").new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	var saved_stone: Dictionary[Vector2i, int] = GameState.stone_pieces
	var saved_seed: int = GameState.world_seed
	GameState.world_seed = SEED + 1
	GameState.stone_pieces = {}
	var footprint: Array[Vector2i] = _clear_footprint()
	var result: String = "No clear big prop footprint to test"
	if footprint.size() >= 2:
		result = _own_stones_problem(gs, footprint)
	GameState.world_seed = saved_seed
	GameState.stone_pieces = saved_stone
	gs.free()
	return result


## A farm that is not the autoload places stone against its own seed for boulders.
func test_place_stone_uses_farms_own_seed_for_boulders() -> String:
	var gs: Node = load("res://scripts/autoload/GameState.gd").new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.stone = 1
	var saved_seed: int = GameState.world_seed
	GameState.world_seed = SEED + 1
	var none: Dictionary[Vector2i, int] = {}
	var result: String = "No seed-specific boulder cell to test"
	for cell: Vector2i in _clear_footprint():
		if SurfaceScatter.ground_edit_problem(cell, none, none, SEED + 1) == BOULDER_TEXT:
			continue
		var got: String = gs.place_stone(Vector3i(cell.x, 0, cell.y), StonePieces.CHANNEL)
		result = "" if got == BOULDER_TEXT else "Stone on a boulder cell for the farm's own seed returned '%s'" % got
		break
	GameState.world_seed = saved_seed
	gs.free()
	return result


func test_protocol_pin() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "PROTOCOL is %d" % CoopSession.PROTOCOL
