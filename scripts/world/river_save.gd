class_name RiverSave
extends RefCounted
## Settles a farm saved before the west river (slice 388) or the river pump and
## future plant pad (slice 389), on the host as it loads. For the river, digging
## is kept as it is (Terrain.dug_steps ignores it). For the pump and plant ground,
## holes are filled. On both, what was built there is taken up for all it cost,
## live ore pockets grow elsewhere, and parked rovers are moved clear.
## The coffee truck's way (slice 425) is cleared like the pump's ground, but its ore
## pockets stay, dug or not (as on a road), and so do rovers: the truck stops for those.
## The pucker bowl (slice 480) follows the river and also clears the two pads and grooves.

const PHONE_TEXT: String = "COLONY WORKS: The west river is running again. What you had built in its bed was taken up, and all of its stone and credits are back in your stock."
const PUCKER_PHONE_TEXT: String = "COLONY WORKS: Water filled the basin in the northeast. We returned the stone and credits for what you built there."  # [PLACEHOLDER]
const PUMP_PHONE_TEXT: String = "COLONY WORKS: We put a pump house on the west bank and cleared the ground round it. Holes there were filled in, and what you had built there is back in your stock."  # [PLACEHOLDER]
const TRUCK_PHONE_TEXT: String = "COLONY WORKS: An iced coffee truck now drives round the station. We filled in the holes on its way, and what you had built there is back in your stock."  # [PLACEHOLDER]
const CAMP_PHONE_TEXT: String = "COLONY WORKS: We are keeping a patch of ground west of the farm clear. Holes there were filled in, and what you had built there is back in your stock."  # [PLACEHOLDER]
const B_SHIFT_PHONE_TEXT: String = "COLONY WORKS: We are keeping some ground east of the farm clear, round an old hatch and north of it. Holes there were filled in, and what you had built there is back in your stock."  # [PLACEHOLDER]
const QUIET_HOUSE_PHONE_TEXT: String = "COLONY WORKS: We are keeping a patch of ground north of the farm clear. Holes there were filled in, and what you had built there is back in your stock."  # [PLACEHOLDER]


## A pose this far from the ground, up or down, was left by land that has changed since.
const OFF_GROUND_M: float = 0.5


## Returns how many things were taken up or moved.
static func settle(gs: Node) -> int:
	if FarmCommands.guest:
		return 0
	var off_lots: int = _settle_lot_pockets(gs)
	var taken: int = _take_up_structures(gs, WestRiver.is_near) + _take_up_stone(gs, WestRiver.is_near, true)
	var moved: int = _move_pockets(gs, WestRiver.is_near) + _move_rovers(gs) + _move_bay_rovers(gs)
	var pucker: int = _settle_pucker(gs)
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
	return taken + moved + pucker + pump_taken + pump_moved + _settle_camp(gs) + _settle_b_shift(gs) \
		+ _settle_quiet_house(gs) + _settle_quill_ship(gs) + _settle_zero_stone(gs) + _settle_burrow_end(gs) + _settle_umbra_camp(gs) + _settle_crack(gs) + _settle_snow_bank(gs) + _settle_circus(gs) + _settle_dome(gs) + way_taken + off_lots + _settle_counter(gs) + clear_sand_ore(gs)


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


## Burrow End's ground and the footpath to it (slice 510), kept free on every farm the same way.
static func _settle_burrow_end(gs: Node) -> int:
	var mine: Callable = BurrowEndDoor.on_footprint
	var taken: int = _take_up_structures(gs, mine) + _take_up_stone(gs, mine, false) + _fill_holes(gs, mine)
	if taken > 0 and gs.is_inside_tree():
		gs.post_phone(BurrowCase.line("settle_phone"))
	return taken


## The Umbra Society's ground behind the radio mast (slice 561), kept free on every farm the same way.
static func _settle_umbra_camp(gs: Node) -> int:
	var mine: Callable = UmbraCamp.on_footprint
	var taken: int = _take_up_structures(gs, mine) + _take_up_stone(gs, mine, false) + _fill_holes(gs, mine)
	if taken > 0:
		gs._lift_to_ground()  # a rover parked in a hole there stands on the filled ground
	if taken > 0 and gs.is_inside_tree():
		gs.post_phone(UmbraCamp.SETTLE_PHONE)
	return taken + _move_pockets(gs, mine)  # ore grown there since could never be dug


## The same for the rock with the crack by the camp (slice 606).
static func _settle_crack(gs: Node) -> int:
	var mine: Callable = CupboardCrack.on_footprint
	var taken: int = _take_up_structures(gs, mine) + _take_up_stone(gs, mine, false) + _fill_holes(gs, mine)
	if taken > 0:
		gs._lift_to_ground()
		if gs.is_inside_tree():
			gs.post_phone(AiringCupboard.line("phone"))
	return taken + _move_pockets(gs, mine)


static func _settle_snow_bank(gs: Node) -> int:
	var mine: Callable = SnowBank.on_footprint
	var taken: int = _take_up_structures(gs, mine) + _take_up_stone(gs, mine, false) + _fill_holes(gs, mine)
	if taken > 0:
		gs._lift_to_ground()
		if gs.is_inside_tree():
			gs.post_phone(WhiteWalk.line("phone"))
	return taken + _rovers_off(gs, SnowBank.plan(), SnowBank.FRONT) + _move_pockets(gs, mine)


## The circus tank (slice 1030) stands on ground that was free before.
static func _settle_circus(gs: Node) -> int:
	var mine: Callable = CircusFront.on_footprint
	var built: int = _take_up_structures(gs, mine) + _take_up_stone(gs, mine, false)
	var filled: int = _fill_holes(gs, mine)
	if built + filled > 0:
		gs._lift_to_ground()
	var moved: int = _rovers_off(gs, CircusFront.plan(), CircusFront.FRONT)
	if gs.is_inside_tree():
		if built > 0:
			gs.post_phone(CircusTank.line("cleared"))
		if moved > 0:
			gs.post_phone(CircusTank.line("moved"))
	return built + filled + moved + _move_pockets(gs, mine)


## The lab dome grew (slice 1239), over ground that was free before. Nothing can be dug or laid in
## stone this near the farm, so there are no holes, walls or ore there. What is built on the new spot
## of the gnats' tree stays: they take their other tree.
static func _settle_dome(gs: Node) -> int:
	var mine: Callable = LabDome.on_footprint
	var built: int = _take_up_structures(gs, mine)
	var moved: int = 0
	# A hand inside the walls, so a rover parked up against them later on stays where it is.
	for plan: PackedVector2Array in [LabDome.circle(-0.2), LabDome.porch(-0.2)]:
		moved += _rovers_off(gs, plan, LabDome.DOOR) + _walkers_off(gs, plan)
	# The gnats' jar shelf had to move for it, and stands in one of two places.
	var shelf: Vector2 = GameState.Gnats.shelf(gs)
	for solid: Array in RoverAutopilot.solids(shelf):
		if solid[0] == shelf:
			var plan: PackedVector2Array = RoverAutopilot._outline(shelf, solid[1], solid[2], -0.15)
			moved += _rovers_off(gs, plan) + _walkers_off(gs, plan)
	# After them, so its new pad is clear of where they stand now.
	moved += _move_well_rig(gs, mine)
	if gs.is_inside_tree():
		if built > 0:
			gs.post_phone(LabDome.CLEARED)
		if moved > 0:
			gs.post_phone(LabDome.MOVED)
	return built + moved


## The search goes outward and stops at the first clear pad, so this only counts on a farm built full.
const FAR_PAD: int = 60


## A well rig whose pad is under the dome goes to the nearest clear pad, with its work kept.
static func _move_well_rig(gs: Node, is_cell_mine: Callable) -> int:
	if not gs.well_state.has("cell0"):
		return 0
	var old := Vector2i(int(gs.well_state.cell0[0]), int(gs.well_state.cell0[1]))
	if not WellRig.pad_cells(old).any(is_cell_mine):
		return 0
	var rovers: Array = []
	for id: Variant in gs.rover_transforms:
		if id != GameState.TUNNEL_ROVER and not gs.rover_is_away(id):
			rovers.append(gs.rover_transforms[id])
	var pad: Dictionary = WellRig.pad_near(gs, WellRig.site_of(old), rovers, WellRig.on_foot(gs), FAR_PAD)
	if pad.is_empty():
		return 0
	gs.well_state["cell0"] = [pad.cell0.x, pad.cell0.y]
	gs.well_state["site"] = [pad.site.x, pad.site.y]
	return 1


## The diner's counter (slice 833) is solid, and stands where a save from before it can have ore,
## a rover or somebody on foot. A cart is moved by GolfCart.parking. Goes last: what else was
## cleared here decides which of its two spots it takes.
static func _settle_counter(gs: Node) -> int:
	var plan: PackedVector2Array = _box_plan(Fishing.counter_box(Fishing.counter(gs)))
	return clear_counter_ore(gs) + _rovers_off(gs, plan) + _walkers_off(gs, plan)


## Ore under the counter in use counts as found, with nothing given, and lies elsewhere at once.
## This is farm state and not the seed's draw (OrePocket.cells): ore on the spot not in use stays,
## no other pocket moves, and a guest hears of it like of any pocket.
static func clear_counter_ore(gs: Node) -> int:
	return _clear_ore(gs, Fishing.counter_cells(Fishing.counter(gs)))


## The same for the sand of the castle and the horseshoe pit, which can't be dug (slice 1237). Every
## place either can have is cleared, so it doesn't matter which one this farm uses.
static func clear_sand_ore(gs: Node) -> int:
	return _clear_ore(gs, KeptSpots.sand().keys())


static func _clear_ore(gs: Node, under: Array[Vector2i]) -> int:
	var count: int = _move_grown(gs, func(cell: Vector2i) -> bool: return cell in under)
	for cell: Vector2i in OrePocket.cells(gs.world_seed):
		if gs.found_pockets.has(cell) or not cell in under:
			continue
		gs.found_pockets[cell] = true
		gs.pocket_pending[cell] = GameClock.get_day_index()
		count += 1
		if gs.new_pockets.size() >= OrePocket.MAX_NEW:
			continue
		var grown: Vector2i = OrePocket.replacement(gs.world_seed, cell, gs.dug, gs.found_pockets, gs.new_pockets, gs.stone_pieces)
		if grown != OrePocket.NONE:
			gs.new_pockets.append(grown)
			gs.pocket_pending.erase(cell)
	return count


static func _box_plan(box: Rect2) -> PackedVector2Array:
	return PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])


## Whether what stands at `at` would be against a lamp, a sign or anything else fixed on this farm.
static func _by_solid(solids: Array[Rect2], at: Vector2, rover_basis: Variant) -> bool:
	return solids.any(func(box: Rect2) -> bool: return box.grow(Terrain.ROVER_REACH_M + 0.1).has_point(at) and _touches(_box_plan(box), at, 0.1, rover_basis))


## Rovers standing in a new solid go to the nearest free ground beside it, and off its `front`.
static func _rovers_off(gs: Node, plan: PackedVector2Array, front: Vector2 = Vector2.INF) -> int:
	var count: int = 0
	var solids: Array[Rect2] = GolfCart.solids_for(gs)
	for id: Variant in gs.rover_transforms:
		if id == GameState.TUNNEL_ROVER or gs.rover_is_away(id):
			continue
		var pose: Transform3D = gs.rover_transforms[id]
		var at := Vector2(pose.origin.x, pose.origin.z)
		if not _touches(plan, at, 0.1, pose.basis):
			continue
		SurfaceScatter._ensure_big_table(gs.world_seed)
		for step: int in range(1, 321):
			var out: Vector2 = at + Vector2.from_angle(TAU * step / 16) * (0.2 + step * 0.04)
			if out.distance_to(front) < Terrain.ROVER_REACH_M + Walker.RADIUS_M:
				continue
			if _touches(plan, out, 0.3, pose.basis) or _by_solid(solids, out, pose.basis) or not _room(gs, out, Terrain.ROVER_REACH_M, id):
				continue
			var cells: Dictionary[Vector2i, bool] = {}
			SurfaceScatter._mark_circle(cells, out, Terrain.ROVER_REACH_M)
			if cells.keys().any(func(cell: Vector2i) -> bool: return SurfaceScatter._has_visible_big_prop(cell, gs.dug, gs.stone_pieces)):
				continue
			pose.origin = Vector3(out.x, 0, out.y)
			pose.origin.y = Terrain.highest_under(pose, gs.dug) + 0.05
			if SurfaceScatter.nudge_saved_pose(pose, gs.world_seed, gs.dug, gs.stone_pieces) == pose:
				gs.rover_transforms[id] = pose
				count += 1
				break
	return count


## The same for whoever is on foot on this farm just now. Nobody's place on foot is saved.
static func _walkers_off(gs: Node, plan: PackedVector2Array) -> int:
	var count: int = 0
	for id: Variant in CoopWalkers.out:
		var pose: Array = CoopWalkers.out[id]
		if pose.size() != 5 or not _touches(plan, Vector2(pose[0], pose[2]), 0.0, null):
			continue
		var solids: Array[Rect2] = GolfCart.solids_for(gs)
		for step: int in range(1, 321):
			var out: Vector2 = Vector2(pose[0], pose[2]) + Vector2.from_angle(TAU * step / 16) * (0.2 + step * 0.04)
			if _touches(plan, out, 0.1, null) or _by_solid(solids, out, null) or not _room(gs, out, Walker.RADIUS_M, id):
				continue
			pose[0] = out.x
			pose[1] = Terrain.height(out, gs.dug)
			pose[2] = out.y
			pose[4] = 0.0
			count += 1
			break
	return count


## Where the Quills' ship lands (slice 408), kept free on every farm the same way.
static func _settle_quill_ship(gs: Node) -> int:
	var mine: Callable = QuillShip.on_ship
	var taken: int = _take_up_structures(gs, mine) + _take_up_stone(gs, mine, false) + _fill_holes(gs, mine)
	if taken > 0 and gs.is_inside_tree():
		gs.post_phone(SecondCase.line("settle_phone"))
	return taken


## Where the Zero Stone goes (slice 473), kept free on every farm the same way.
static func _settle_zero_stone(gs: Node) -> int:
	var mine: Callable = QuillShip.on_stone
	var taken: int = _take_up_structures(gs, mine) + _take_up_stone(gs, mine, false) + _fill_holes(gs, mine)
	if taken > 0 and gs.is_inside_tree():
		gs.post_phone(SomewhereCase.line("stone_settle_phone"))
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
	return count + _move_grown(gs, is_cell_mine)


static func _move_grown(gs: Node, is_cell_mine: Callable) -> int:
	var count: int = 0
	for i: int in gs.new_pockets.size():
		var cell: Vector2i = gs.new_pockets[i]
		if gs.found_pockets.has(cell) or not is_cell_mine.call(cell):
			continue
		var grown: Vector2i = OrePocket.replacement(gs.world_seed, cell, gs.dug, gs.found_pockets, gs.new_pockets, gs.stone_pieces)
		if grown != OrePocket.NONE:
			gs.new_pockets[i] = grown
			count += 1
	return count


## Ore under the lots (slice 776) lies elsewhere now. A pocket already dug there stays found where it
## moved to, with nothing given again. This goes first: the farm's pockets must be settled before
## any grown one is moved among them.
static func _settle_lot_pockets(gs: Node) -> int:
	var count: int = 0
	var moved: Dictionary[Vector2i, Vector2i] = OrePocket.moved(gs.world_seed)
	# One grown where a moved pocket now lies goes elsewhere, or one dig would pay for both.
	for i: int in gs.new_pockets.size():
		var cell: Vector2i = gs.new_pockets[i]
		if gs.found_pockets.has(cell) or not cell in moved.values():
			continue
		var grown: Vector2i = OrePocket.replacement(gs.world_seed, cell, gs.dug, gs.found_pockets, gs.new_pockets, gs.stone_pieces)
		if grown != OrePocket.NONE:
			gs.new_pockets[i] = grown
			count += 1
	for from: Vector2i in moved:
		if gs.found_pockets.has(from) and not gs.found_pockets.has(moved[from]):
			gs.found_pockets[moved[from]] = true
			count += 1
	return count + _move_pockets(gs, func(cell: Vector2i) -> bool: return Structures.Lots.cells().has(cell))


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
		var ground_pose := Transform3D(pose.basis, Vector3(clear.x, pose.origin.y, clear.y))
		var ground_m: float = Terrain.highest_under(ground_pose, gs.dug)
		if clear == at and absf(pose.origin.y - ground_m) < OFF_GROUND_M:
			continue
		pose.origin = Vector3(clear.x, ground_m + 0.05, clear.y)
		gs.rover_transforms[id] = pose
		count += 1
	return count


## The pucker's bowl (slice 480), settled the same way. Holes there are only ignored.
static func _settle_pucker(gs: Node) -> int:
	var mine: Callable = PuckerLake.is_near
	var taken: int = _take_up_structures(gs, mine) + _take_up_stone(gs, mine, false)
	if taken > 0 and gs.is_inside_tree():
		gs.post_phone(PUCKER_PHONE_TEXT)
	return taken + _move_pockets(gs, mine) + _move_pucker_rovers(gs) + _move_pucker_walkers(gs)


static func _move_pucker_rovers(gs: Node) -> int:
	var count: int = 0
	for id: Variant in gs.rover_transforms:
		if id == GameState.TUNNEL_ROVER or gs.rover_is_away(id):
			continue
		var pose: Transform3D = gs.rover_transforms[id]
		var moved: Variant = _off_pucker(pose.origin, Terrain.ROVER_HALF_WIDTH_M - 0.05, Terrain.ROVER_REACH_M, gs, id, pose.basis)
		if moved == null:
			continue
		pose.origin = moved + Vector3.UP * 0.05
		gs.rover_transforms[id] = pose
		count += 1
	return count


## Farm walk poses are live. Saved passengers arrive with their rovers.
static func _move_pucker_walkers(gs: Node) -> int:
	var count: int = 0
	for id: Variant in CoopWalkers.out:
		var pose: Array = CoopWalkers.out[id]
		if pose.size() != 5:
			continue
		var moved: Variant = _off_pucker(CoopWalkers.spot(pose), Walker.INSIDE_M, Walker.RADIUS_M, gs, id)
		if moved == null:
			continue
		pose[0] = moved.x
		pose[1] = moved.y
		pose[2] = moved.z
		pose[4] = 0.0
		count += 1
	return count


## Whether what stands at `at` comes within `more` meters of a shape on the ground: a rover with
## its body as it is turned, or somebody on foot.
static func _touches(plan: PackedVector2Array, at: Vector2, more: float, rover_basis: Variant) -> bool:
	if rover_basis == null:
		return PuckerLook.plan_gap_m(plan, at) < Walker.RADIUS_M + more
	var turned: Basis = rover_basis
	var across: Vector2 = Vector2(turned.x.x, turned.x.z).normalized() * (Terrain.ROVER_HALF_WIDTH_M + more)
	var along: Vector2 = Vector2(turned.z.x, turned.z.z).normalized() * (Terrain.ROVER_HALF_LENGTH_M + more)
	var body := PackedVector2Array([at - across - along, at + across - along, at + across + along, at - across + along])
	return not Geometry2D.intersect_polygons(body, plan).is_empty()


## The same for the North Drain's headwall, which grew (slice 550), with its door as this farm shows it.
static func _by_headwall(gs: Node, at: Vector2, more: float, rover_basis: Variant) -> bool:
	for plan: PackedVector2Array in PuckerLook.headwall_plan(PuckerLook.door_is_open(PuckerCase.features(gs.pucker_state))):
		if _touches(plan, at, more, rover_basis):
			return true
	return false


## The nearest free ground beside the headwall, clear of its pan and of deep water too. `own` is
## who or what moves there, turned as before.
static func _beside_headwall(at: Vector3, reach_m: float, gs: Node, own: Variant, rover_basis: Variant) -> Variant:
	for ring: int in range(1, 81):
		for i: int in 16:
			var out: Vector2 = Vector2(at.x, at.z) + Vector2.from_angle(TAU * i / 16.0) * (0.1 * ring)
			if _by_headwall(gs, out, 0.1, rover_basis) or _touches(PuckerLook.pan_plan(), out, 0.1, rover_basis):
				continue
			if PuckerLake.gap_m(out) < reach_m + 0.1 or not _room(gs, out, reach_m, own):
				continue
			var pose := Transform3D(Basis.IDENTITY if rover_basis == null else rover_basis, Vector3(out.x, at.y, out.y))
			# Not where a rock or a boulder stands.
			if SurfaceScatter.nudge_saved_pose(pose, gs.world_seed, gs.dug, gs.stone_pieces) != pose:
				continue
			return Vector3(out.x, Terrain.height(out, gs.dug) if rover_basis == null else Terrain.highest_under(pose, gs.dug), out.y)
	return null


## The ground to move what stands at `at` to, or null when it can stay. As by the river,
## the shore, grooves and pads are fine to stand on: only what is nearer the deep water
## than `half_m`, in the headwall, or left above or under the new land, moves. Out of the water it goes
## clear of the whole bowl by `reach_m`, out of the headwall only to the ground beside it.
static func _off_pucker(at: Vector3, half_m: float, reach_m: float, gs: Node, own: Variant, rover_basis: Variant = null) -> Variant:
	var spot := Vector2(at.x, at.z)
	# Its west end is outside the bare ring.
	if Terrain.pucker_cut and _by_headwall(gs, spot, -0.05, rover_basis):
		return _beside_headwall(at, reach_m, gs, own, rover_basis)
	if not PuckerLake.barren(spot):
		return null
	if PuckerLake.gap_m(spot) >= half_m:
		var y: float = Terrain.height(spot, gs.dug) if rover_basis == null else Terrain.highest_under(Transform3D(rover_basis, at), gs.dug)
		return null if absf(at.y - y) < OFF_GROUND_M else Vector3(at.x, y, at.z)
	for ring: int in range(1, 121):
		for way: Vector2i in Terrain.neighbors(Vector2i.ZERO):
			var out: Vector2 = spot + Vector2(way).normalized() * (0.25 * ring)
			if PuckerLake.reserved(out, reach_m) or _by_headwall(gs, out, 0.1, rover_basis) or not _room(gs, out, reach_m):
				continue
			var y: float = Terrain.height(out, gs.dug) if rover_basis == null else Terrain.highest_under(Transform3D(rover_basis, Vector3(out.x, at.y, out.y)), gs.dug)
			return Vector3(out.x, y, out.y)
	return null


## Another rover may already have moved to the nearest bank. Leave space
## for its full body, and for walls, buildings and holes that stayed put. `own` is who or what moves there.
static func _room(gs: Node, at: Vector2, reach: float, own: Variant = null) -> bool:
	if maxf(absf(at.x), absf(at.y)) + reach >= Terrain.HALF_M:
		return false
	for id: Variant in gs.rover_transforms:
		if id == GameState.TUNNEL_ROVER or id == own or gs.rover_is_away(id):
			continue
		var parked: Vector3 = gs.rover_transforms[id].origin
		if at.distance_to(Vector2(parked.x, parked.z)) < reach + Terrain.ROVER_REACH_M:
			return false
	for id: Variant in CoopWalkers.out:
		var pose: Array = CoopWalkers.out[id]
		if id != own and pose.size() == 5 and at.distance_to(Vector2(pose[0], pose[2])) < reach + Walker.RADIUS_M:
			return false
	var first: Vector2i = Terrain.cell_at(at - Vector2.ONE * reach)
	var last: Vector2i = Terrain.cell_at(at + Vector2.ONE * reach)
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var cell := Vector2i(x, z)
			if gs.stone_pieces.has(cell) or gs.dug.has(cell) or Structures.covers_cell(cell, gs.structures):
				return false
	return true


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
		var ground_m: float = Terrain.highest_under(Transform3D(pose.basis, Vector3(clear.x, pose.origin.y, clear.y)), gs.dug)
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


## Only the new solids can trap an old tractor. Leave every clear pose alone.
static func _move_bay_rovers(gs: Node) -> int:
	var moved: int = 0
	for id: String in gs.rover_transforms:
		if id == GameState.TUNNEL_ROVER or gs.rover_is_away(id):
			continue
		var pose: Transform3D = gs.rover_transforms[id]
		var at := Vector2(pose.origin.x, pose.origin.z)
		if not _in_frame(at, pose.basis):
			continue
		for step: int in 320:
			var out: Vector2 = at + Vector2.from_angle(TAU * step / 16) * (0.2 + step * 0.03)
			if out.distance_to(LabDome.CENTER) < LabDome.R + 1.6 or out.x > 23 or out.y < -12:
				continue
			if _in_frame(out, pose.basis) or not _room(gs, out, Terrain.ROVER_REACH_M, id):
				continue
			var ground_m: float = Terrain.highest_under(Transform3D(pose.basis, Vector3(out.x, pose.origin.y, out.y)), gs.dug)
			pose.origin = Vector3(out.x, ground_m + 0.05, out.y)
			if SurfaceScatter.nudge_saved_pose(pose, gs.world_seed, gs.dug, gs.stone_pieces) == pose:
				gs.rover_transforms[id] = pose
				moved += 1
				break
	return moved


static func _in_frame(at: Vector2, turn: Basis) -> bool:
	if not Rect2(11, -8, 12, 11).has_point(at):
		return false
	# The bay's frame and the fuel stand, and the air dryer's spot and Lin's basket beside them.
	for box: Rect2 in [Rect2(13.5, -4, 0.2, 4), Rect2(19, -5.5, 1.4, 0.8), Rect2(14, -5.5, 1, 0.8),
			Rect2(13.5, -4.4, 0.6, 0.6), Rect2(13.5, -0.2, 0.6, 0.6),
			Rect2(15.3, -4.4, 0.2, 0.2), Rect2(15.3, 0.2, 0.2, 0.2),
			Rect2(16.9, -4.4, 0.6, 0.6), Rect2(16.9, -0.2, 0.6, 0.6), LinBasketProp.footprint()]:
		var plan := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
		if _touches(plan, at, 0.01, turn):
			return true
	return false
