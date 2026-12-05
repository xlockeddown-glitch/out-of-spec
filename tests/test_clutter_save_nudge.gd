extends RefCounted

const SEED: int = 0
const PLAYER: String = "player_2"


func test_old_surface_save_nudge() -> String:
	var layout: Array[Dictionary] = BigScatter.props(SEED)
	var footprint: Array[Vector2i] = []
	var blocked: Dictionary[Vector2i, bool] = BigScatter.keep_clear(SEED)
	for prop: Dictionary in layout:
		var cells: Array[Vector2i] = prop["cells"]
		for cell: Vector2i in cells:
			blocked[cell] = true
		if footprint.is_empty() and cells.size() >= 2 and Terrain.can_dig(cells[1]) and prop["kind"] in [&"boulder", &"frost_boulder"]:
			footprint = cells
	if footprint.size() < 2:
		return "No boulder footprint to test"
	var gs: Node = load("res://scripts/autoload/GameState.gd").new()
	gs._set_up_farm(SEED)
	var player_rover: String = gs.ensure_player_rover(PLAYER)
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var result: String = _check_loads(gs, player_rover, footprint, blocked)
	FarmCommands.guest = held_guest
	gs.free()
	return result


func _check_loads(gs: Node, player_rover: String, footprint: Array[Vector2i], blocked: Dictionary[Vector2i, bool]) -> String:
	var save: Dictionary = gs.farm_to_dict()
	var poses: Dictionary = save["rover_transforms"]
	var clear_pose: Transform3D = poses[GameState.ROVER]
	var boulder_pose := Transform3D(Basis(Vector3.UP, 0.5), _centre(footprint[0]))
	poses[GameState.ROVER] = boulder_pose
	poses[player_rover] = boulder_pose
	poses[GameState.TUNNEL_ROVER] = boulder_pose
	var problem: String = gs.farm_from_dict(save)
	if problem != "":
		return problem
	var moved: Transform3D = gs.parked_rover_transform(GameState.ROVER)
	var destination: Vector2i = Terrain.cell_at(Vector2(moved.origin.x, moved.origin.z))
	if blocked.has(destination) or moved.basis != boulder_pose.basis:
		return "The nudge did not preserve orientation or clear the visible clutter and keep-clear cells"
	var distance: int = (destination - footprint[0]).length_squared()
	var edge: int = floori(float(Terrain.HALF_M) / Terrain.CELL_M)
	for z: int in range(-edge, edge):
		for x: int in range(-edge, edge):
			var cell := Vector2i(x, z)
			if not blocked.has(cell) and (cell - footprint[0]).length_squared() < distance:
				return "A closer clear cell was available"
	if gs.parked_rover_transform(gs.rover_for(PLAYER)) != moved:
		return "The saved player spawn did not move"
	if gs.parked_rover_transform(GameState.TUNNEL_ROVER) != boulder_pose:
		return "The zone rover pose moved"
	problem = gs.farm_from_dict(save)
	if problem != "" or gs.parked_rover_transform(GameState.ROVER) != moved:
		return "Loading the same old pose gave a different result: " + problem

	problem = _check_height(gs, save, boulder_pose)
	if problem != "":
		return problem
	problem = _check_blocked_destination(gs, save, destination, distance, blocked, footprint[0])
	if problem != "":
		return problem

	FarmCommands.guest = true
	problem = _expect_unchanged(gs, save, "guest")
	FarmCommands.guest = false
	if problem != "":
		return problem
	save["dug"][footprint[1]] = 1
	problem = _expect_unchanged(gs, save, "prop hidden by an old pit")
	if problem != "":
		return problem
	save["dug"].clear()
	save["stone_pieces"][footprint[1]] = StonePieces.CHANNEL
	problem = _expect_unchanged(gs, save, "prop hidden by old stone")
	if problem != "":
		return problem
	save["stone_pieces"].clear()
	poses[GameState.ROVER] = clear_pose
	poses[player_rover] = clear_pose
	return _expect_unchanged(gs, save, "clear poses")


func _check_height(gs: Node, save: Dictionary, boulder_pose: Transform3D) -> String:
	var poses: Dictionary = save["rover_transforms"]
	var raised := Transform3D(boulder_pose.basis, boulder_pose.origin + Vector3(0.0, 0.5, 0.0))
	poses[GameState.ROVER] = raised
	var problem: String = gs.farm_from_dict(save)
	poses[GameState.ROVER] = boulder_pose
	if problem != "":
		return problem
	var moved: Transform3D = gs.parked_rover_transform(GameState.ROVER)
	var dug: Dictionary[Vector2i, int] = {}
	var old_at := Vector2(raised.origin.x, raised.origin.z)
	var new_centre := Vector2(moved.origin.x, moved.origin.z)
	var expected: float = raised.origin.y + Terrain.height(new_centre, dug) - Terrain.height(old_at, dug)
	if not is_equal_approx(moved.origin.y, expected):
		return "The nudge did not keep the rover's offset above the terrain"
	return ""


func _check_blocked_destination(gs: Node, save: Dictionary, first: Vector2i, first_distance: int, blocked: Dictionary[Vector2i, bool], start: Vector2i) -> String:
	for scenario: String in ["pit", "stone"]:
		save["dug"].clear()
		save["stone_pieces"].clear()
		if scenario == "pit":
			save["dug"][first] = 1
		else:
			save["stone_pieces"][first] = StonePieces.CHANNEL
		var problem: String = gs.farm_from_dict(save)
		if problem != "":
			save["dug"].clear()
			save["stone_pieces"].clear()
			return problem
		var moved: Transform3D = gs.parked_rover_transform(GameState.ROVER)
		var cell: Vector2i = Terrain.cell_at(Vector2(moved.origin.x, moved.origin.z))
		save["dug"].clear()
		save["stone_pieces"].clear()
		if cell == first or cell == start or blocked.has(cell):
			return "The nudge landed on a %s-blocked or occupied cell" % scenario
		if (cell - start).length_squared() < first_distance:
			return "The %s case picked a cell closer than the original nearest" % scenario
	return ""


func test_nearest_clear_cell_bounds_and_ties() -> String:
	var edge: int = floori(float(Terrain.HALF_M) / Terrain.CELL_M)
	var start := Vector2i(0, 0)
	var all_blocked: Dictionary[Vector2i, bool] = {}
	for z: int in range(-edge - 1, edge + 2):
		for x: int in range(-edge - 1, edge + 2):
			all_blocked[Vector2i(x, z)] = true
	if SurfaceScatter.nearest_clear_cell(start, all_blocked) != start:
		return "All-blocked surface did not fall back to the start cell"
	var open: Dictionary[Vector2i, bool] = {}
	var first: Vector2i = SurfaceScatter.nearest_clear_cell(start, open)
	if first != SurfaceScatter.nearest_clear_cell(start, open):
		return "Tie-breaking was not deterministic"
	if first != Vector2i(0, -1):
		return "Ties were not decided by ring and row order"
	return ""


func _expect_unchanged(gs: Node, save: Dictionary, scenario: String) -> String:
	var problem: String = gs.farm_from_dict(save)
	if problem != "":
		return problem
	return "" if gs.rover_transforms == save["rover_transforms"] else "Poses moved for %s" % scenario


func _centre(cell: Vector2i) -> Vector3:
	var at: Vector2 = (Vector2(cell) + Vector2(0.5, 0.5)) * Terrain.CELL_M
	var dug: Dictionary[Vector2i, int] = {}
	return Vector3(at.x, Terrain.height(at, dug), at.y)
