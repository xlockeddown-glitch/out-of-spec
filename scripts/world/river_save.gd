class_name RiverSave
extends RefCounted
## Settles a farm saved before the west river was cut (slice 388), on the host as it
## loads. The digging a save holds is kept as it is: the ground of a cell in or by the
## river just isn't lowered by it (Terrain.dug_steps). What was built there is taken up
## for all it cost, and a live ore pocket there is grown elsewhere. A rover in the deep
## water is put on the bank. Nothing of the kind can be made there now, so a farm
## already settled is left alone.

const PHONE_TEXT: String = "COLONY WORKS: The west river is running again. What you had built in its bed was taken up, and all of its stone and credits are back in your stock."


## Returns how many things were taken up or moved.
static func settle(gs: Node) -> int:
	if FarmCommands.guest:
		return 0
	var taken: int = _take_up_structures(gs) + _take_up_stone(gs)
	var moved: int = _move_pockets(gs) + _move_rovers(gs)
	if taken > 0 and gs.is_inside_tree():
		gs.post_phone(PHONE_TEXT)
	return taken + moved


static func _take_up_structures(gs: Node) -> int:
	var count: int = 0
	for origin: Vector2i in gs.structures.keys():
		var record: Dictionary = gs.structures[origin]
		var kind: String = str(record.get("kind", ""))
		if not Structures.footprint(origin, kind, int(record.get("rot", 0))).any(WestRiver.is_near):
			continue
		var cost: Dictionary = Structures.cost_of(kind)
		gs.structures.erase(origin)
		gs.stone = mini(gs.stone + int(cost.get("stone", 0)), StonePieces.MAX_STONE)
		gs.credits += int(cost.get("credits", 0))
		count += 1
	return count


## Walls and pads. A channel may lie by the water, so only one under deep water goes.
static func _take_up_stone(gs: Node) -> int:
	var count: int = 0
	for cell: Vector2i in gs.stone_pieces.keys():
		if not WestRiver.is_near(cell):
			continue
		var kind: int = gs.stone_pieces[cell]
		if kind == StonePieces.CHANNEL and not Terrain.is_deep((Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M):
			continue
		gs.stone_pieces.erase(cell)
		gs.stone = mini(gs.stone + StonePieces.cost(kind), StonePieces.MAX_STONE)
		count += 1
	if count > 0:
		gs._level_pads()
	return count


## The pockets a farm starts with are drawn round the river (OrePocket.cells). One
## grown since keeps its place in the list, so later ones grow where they would have.
static func _move_pockets(gs: Node) -> int:
	var count: int = 0
	# One drawn on ground already dug to the bottom could never be found: count it as
	# found, with nothing given, and grow another.
	for cell: Vector2i in OrePocket.cells(gs.world_seed):
		if not gs.found_pockets.has(cell) and int(gs.dug.get(cell, 0)) >= Terrain.MAX_DIG_STEPS:
			gs.found_pockets[cell] = true
			gs.pocket_pending[cell] = GameClock.get_day_index()
			count += 1
	for i: int in gs.new_pockets.size():
		var cell: Vector2i = gs.new_pockets[i]
		if gs.found_pockets.has(cell) or not WestRiver.is_near(cell):
			continue
		var grown: Vector2i = OrePocket.replacement(gs.world_seed, cell, gs.dug, gs.found_pockets, gs.new_pockets, gs.stone_pieces)
		if grown != OrePocket.NONE:
			gs.new_pockets[i] = grown
			count += 1
	return count


static func _move_rovers(gs: Node) -> int:
	var count: int = 0
	for id: Variant in gs.rover_transforms:
		if id == GameState.TUNNEL_ROVER or gs.rover_is_away(id):
			continue
		var pose: Transform3D = gs.rover_transforms[id]
		var at := Vector2(pose.origin.x, pose.origin.z)
		if WestRiver.shore_m(at) > WestRiver.REACH_M:
			continue
		var clear: Vector2 = Terrain.clear_of_deep(at)
		var ground_m: float = Terrain.height(clear, gs.dug)
		if clear == at and absf(pose.origin.y - ground_m) < 0.5:
			continue
		pose.origin = Vector3(clear.x, ground_m + 0.05, clear.y)
		gs.rover_transforms[id] = pose
		count += 1
	return count
