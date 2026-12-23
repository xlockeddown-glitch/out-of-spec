class_name RiverSave
extends RefCounted
## Settles a farm saved before the west river (slice 388) or the river pump and
## future plant pad (slice 389), on the host as it loads. For the river, digging
## is kept as it is (Terrain.dug_steps ignores it). For the pump and plant ground,
## holes are filled. On both, what was built there is taken up for all it cost,
## live ore pockets grow elsewhere, and parked rovers are moved clear.
## The coffee truck's way (slice 425) is cleared like the pump's ground, but its ore
## pockets stay, dug or not (as on a road), and so do rovers: the truck stops for those.

const PHONE_TEXT: String = "COLONY WORKS: The west river is running again. What you had built in its bed was taken up, and all of its stone and credits are back in your stock."
const PUMP_PHONE_TEXT: String = "COLONY WORKS: We put a pump house on the west bank and cleared the ground round it. Holes there were filled in, and what you had built there is back in your stock."  # [PLACEHOLDER]
const TRUCK_PHONE_TEXT: String = "COLONY WORKS: An iced coffee truck now drives round the station. We filled in the holes on its way, and what you had built there is back in your stock."  # [PLACEHOLDER]
const CAMP_PHONE_TEXT: String = "COLONY WORKS: We are keeping a patch of ground west of the farm clear. Holes there were filled in, and what you had built there is back in your stock."  # [PLACEHOLDER]
const B_SHIFT_PHONE_TEXT: String = "COLONY WORKS: We are keeping some ground east of the farm clear, round an old hatch and north of it. Holes there were filled in, and what you had built there is back in your stock."  # [PLACEHOLDER]
const QUIET_HOUSE_PHONE_TEXT: String = "COLONY WORKS: We are keeping a patch of ground north of the farm clear. Holes there were filled in, and what you had built there is back in your stock."  # [PLACEHOLDER]


## Returns how many things were taken up or moved.
static func settle(gs: Node) -> int:
	if FarmCommands.guest:
		return 0
	var taken: int = _take_up_structures(gs, WestRiver.is_near) + _take_up_stone(gs, WestRiver.is_near, true)
	var moved: int = _move_pockets(gs, WestRiver.is_near) + _move_rovers(gs)
	var pucker_taken: int = _take_up_structures(gs, PuckerLake.is_near) + _take_up_stone(gs, PuckerLake.is_near, false)
	pucker_taken += _fill_holes(gs, PuckerLake.is_near)
	var pucker_moved: int = _move_pockets(gs, PuckerLake.is_near) + _move_pucker_rovers(gs)
	if pucker_taken > 0 and gs.is_inside_tree():
		gs.post_phone("COLONY WORKS: We kept the pucker's shore clear. What you had built there is back in your stock, and holes there were filled in.")
	if pucker_taken > 0:
		gs._level_pads()
	if pucker_taken > 0 and gs.is_inside_tree():
		gs.terrain_changed.emit()
	if taken > 0 and gs.is_inside_tree():
		gs.post_phone(PHONE_TEXT)
	var cleared: Callable = _pump_ground(gs)
	var pump_taken: int = _take_up_structures(gs, cleared) + _take_up_stone(gs, cleared, false)
	pump_taken += _fill_holes(gs, cleared)
	var pump_moved: int = _move_pockets(gs, cleared)
	# Only a save from before the pump can have a rover standing in it. Later on, one
	# parked by the station was driven there and stays.
	if gs.river_state.is_empty():
		pump_moved += _move_pump_rovers(gs)
	if pump_taken > 0 and gs.is_inside_tree():
		gs.post_phone(PUMP_PHONE_TEXT)
	var way_taken: int = _take_up_structures(gs, CoffeeTruck.on_lane) + _take_up_stone(gs, CoffeeTruck.on_lane, false)
	way_taken += _fill_holes(gs, _truck_hole(gs))
	if way_taken > 0 and gs.is_inside_tree():
		gs.post_phone(TRUCK_PHONE_TEXT)
	return taken + moved + pucker_taken + pucker_moved + pump_taken + pump_moved + _settle_camp(gs) + _settle_b_shift(gs) \
		+ _settle_quiet_house(gs) + _settle_quill_ship(gs) + way_taken


## Whether a hole on a cell is one to fill for the coffee truck: on its way and not an ore pocket's.
static func _truck_hole(gs: Node) -> Callable:
	var pockets: Array[Vector2i] = OrePocket.cells(gs.world_seed) + gs.new_pockets
	return func(cell: Vector2i) -> bool: return CoffeeTruck.on_lane(cell) and not gs.found_pockets.has(cell) and not pockets.has(cell)


## The laundry pod's ground (slice 416), kept free on every farm before it lands. A rover
## parked there stays: GroundfallCamp turns no solid on round one.
static func _settle_camp(gs: Node) -> int:
	var mine: Callable = GroundfallCamp.on_footprint
	var camp_taken: int = _take_up_structures(gs, mine) + _take_up_stone(gs, mine, false) + _fill_holes(gs, mine)
	if camp_taken > 0 and gs.is_inside_tree():
		gs.post_phone(CAMP_PHONE_TEXT)
	return camp_taken


## The ground round the B Shift hatch (slice 420), kept free on every farm the same way.
static func _settle_b_shift(gs: Node) -> int:
	var mine: Callable = BShiftHatch.on_footprint
	var taken: int = _take_up_structures(gs, mine) + _take_up_stone(gs, mine, false) + _fill_holes(gs, mine)
	if taken > 0 and gs.is_inside_tree():
		gs.post_phone(B_SHIFT_PHONE_TEXT)
	return taken


## The Quiet House's ground (slice 422), kept free on every farm the same way.
static func _settle_quiet_house(gs: Node) -> int:
	var mine: Callable = QuietHouseDoor.on_footprint
	var taken: int = _take_up_structures(gs, mine) + _take_up_stone(gs, mine, false) + _fill_holes(gs, mine)
	if taken > 0 and gs.is_inside_tree():
		gs.post_phone(QUIET_HOUSE_PHONE_TEXT)
	return taken


## Where the Quills' ship lands (slice 408), kept free on every farm the same way.
static func _settle_quill_ship(gs: Node) -> int:
	var mine: Callable = QuillShip.on_footprint
	var taken: int = _take_up_structures(gs, mine) + _take_up_stone(gs, mine, false) + _fill_holes(gs, mine)
	if taken > 0 and gs.is_inside_tree():
		gs.post_phone(SecondCase.line("settle_phone"))
	return taken


## Whether a cell is the pump's. In a save from before the pump it is also one under a
## farm boulder: a boulder that stood where the pump is now stands somewhere else
## (FarmBoulders), perhaps on something built there.
static func _pump_ground(gs: Node) -> Callable:
	if not gs.river_state.is_empty():
		return RiverPumpSite.on_footprint
	var boulders: Array[Rect2] = []
	var laid: Dictionary[StringName, Vector2] = FarmBoulders.layout(gs.world_seed)
	for id: StringName in laid:
		if not gs.is_boulder_broken(id):
			var half: Vector2 = FarmBoulders.half_size(id)
			boulders.append(Rect2(laid[id] - half, half * 2.0))
	return func(cell: Vector2i) -> bool:
		var square := Rect2(Vector2(cell) * Terrain.CELL_M, Vector2.ONE * Terrain.CELL_M)
		return RiverPumpSite.on_footprint(cell) or boulders.any(func(box: Rect2) -> bool: return box.intersects(square))


static func _take_up_structures(gs: Node, is_cell_mine: Callable) -> int:
	var count: int = 0
	for origin: Vector2i in gs.structures.keys():
		var record: Dictionary = gs.structures[origin]
		var kind: String = str(record.get("kind", ""))
		if not Structures.footprint(origin, kind, int(record.get("rot", 0))).any(is_cell_mine):
			continue
		var cost: Dictionary = Structures.cost_of(kind)
		gs.structures.erase(origin)
		gs.stone = mini(gs.stone + int(cost.get("stone", 0)), StonePieces.MAX_STONE)
		gs.credits += int(cost.get("credits", 0))
		count += 1
	return count


## Walls and pads. For the river, a channel may lie by the water, so only one under deep water goes.
static func _take_up_stone(gs: Node, is_cell_mine: Callable, keep_shallow_channel: bool) -> int:
	var count: int = 0
	for cell: Vector2i in gs.stone_pieces.keys():
		if not is_cell_mine.call(cell):
			continue
		var kind: int = gs.stone_pieces[cell]
		if keep_shallow_channel and kind == StonePieces.CHANNEL and not Terrain.is_deep((Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M):
			continue
		gs.stone_pieces.erase(cell)
		gs.stone = mini(gs.stone + StonePieces.cost(kind), StonePieces.MAX_STONE)
		count += 1
	if count > 0:
		gs._level_pads()
	return count


static func _fill_holes(gs: Node, is_cell_mine: Callable) -> int:
	var count: int = 0
	for cell: Vector2i in gs.dug.keys():
		if not is_cell_mine.call(cell):
			continue
		gs.dug.erase(cell)
		gs.pit_seep.erase(cell)
		count += 1
	if count > 0:
		_ease_sides(gs.dug)
	return count


## A hole left beside one just filled can be more than a step below it, and a farm like that
## can't be saved or joined (Terrain.dug_problem). It is filled up as far as it has to be, and
## so are the holes beside it in turn.
static func _ease_sides(dug: Dictionary[Vector2i, int]) -> void:
	var queue: Array[Vector2i] = []
	queue.assign(dug.keys())
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		var steps: int = dug.get(cell, 0)
		var most: int = steps
		for side: Vector2i in Terrain.neighbors(cell):
			most = mini(most, dug.get(side, 0) + 1)
		if most < steps:
			dug[cell] = most
			queue.append_array(Terrain.neighbors(cell))


## The pockets a farm starts with are drawn round the river and pump (OrePocket.cells).
## One grown since keeps its place in the list, so later ones grow where they would have.
static func _move_pockets(gs: Node, is_cell_mine: Callable) -> int:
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
		if gs.found_pockets.has(cell) or not is_cell_mine.call(cell):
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


static func _move_pucker_rovers(gs: Node) -> int:
	var count: int = 0
	for id: Variant in gs.rover_transforms:
		if id == GameState.TUNNEL_ROVER or gs.rover_is_away(id):
			continue
		var pose: Transform3D = gs.rover_transforms[id]
		var at := Vector2(pose.origin.x, pose.origin.z)
		if not PuckerLake.reserved(at, Terrain.ROVER_REACH_M):
			continue
		var clear: Vector2 = _clear_of_pucker(at)
		pose.origin = Vector3(clear.x, Terrain.height(clear, gs.dug) + 0.05, clear.y)
		gs.rover_transforms[id] = pose
		count += 1
	for id: Variant in CoopWalkers.out:
		var pose: Array = CoopWalkers.out[id]
		var at := Vector2(float(pose[0]), float(pose[2]))
		if PuckerLake.reserved(at):
			var clear: Vector2 = _clear_of_pucker(at)
			pose[0] = clear.x
			pose[1] = Terrain.height(clear, gs.dug)
			pose[2] = clear.y
			CoopWalkers.out[id] = pose
			count += 1
	return count


static func _clear_of_pucker(at: Vector2) -> Vector2:
	for ring: int in range(1, 61):
		for way: Vector2i in Terrain.neighbors(Vector2i.ZERO):
			var cand: Vector2 = at + Vector2(way).normalized() * (0.5 * ring)
			if not PuckerLake.reserved(cand, Terrain.ROVER_REACH_M) and not Terrain.is_deep(cand):
				return cand
	return at


static func _move_pump_rovers(gs: Node) -> int:
	var count: int = 0
	for id: Variant in gs.rover_transforms:
		if id == GameState.TUNNEL_ROVER or gs.rover_is_away(id):
			continue
		var pose: Transform3D = gs.rover_transforms[id]
		var at := Vector2(pose.origin.x, pose.origin.z)
		if not RiverPumpSite.covers(at, Terrain.ROVER_REACH_M):
			continue
		var clear: Vector2 = _clear_of_pump(at, gs.dug, gs.stone_pieces)
		var ground_m: float = Terrain.height(clear, gs.dug)
		pose.origin = Vector3(clear.x, ground_m + 0.05, clear.y)
		gs.rover_transforms[id] = pose
		count += 1
	return count


static func _clear_of_pump(at: Vector2, dug: Dictionary[Vector2i, int], stones: Dictionary[Vector2i, int]) -> Vector2:
	for ring: int in range(1, 61):
		for way: Vector2i in Terrain.neighbors(Vector2i.ZERO):
			var cand: Vector2 = at + Vector2(way).normalized() * (0.5 * ring)
			if RiverPumpSite.covers(cand, Terrain.ROVER_REACH_M):
				continue
			if WestRiver.gap_m(cand) < Terrain.ROVER_REACH_M + 0.1:
				continue
			var cell: Vector2i = Terrain.cell_at(cand)
			if dug.get(cell, 0) > 0 or stones.has(cell):
				continue
			return cand
	return at
