class_name ZoneTrails
extends RefCounted
## Slice 210: the faint trail in the four rock zones (Lava Tubes, Aquifer, Mine, Ice Caves), from the
## way in (the exit pad's cell) to the lift, the way down and each chamber, so the way reads from the
## ground (the world signs say where; this says how). The grid, the rooms, the seed and, for a depth,
## the synced state that opens or seals ground (pools drained, rockfalls shored, loose basalt cleared:
## the `state` argument, see state_today) are read, so a host and a guest build the same trail. No
## route enters a room behind an unshored rockfall. The drawing is ZoneTrail's; this picks the waypoints.

## The rock zones, then (slice 211) the open far sites, which share their grid. The moons' and the
## Belt's flat hub decks are ZoneTrailsOpen's.
const ZONES: Array[String] = [ZoneDepth.ZONE, AquiferDepth.ZONE, MineDepth.ZONE, IceDepth.ZONE,
		VallesDepth.ZONE, OlympusDepth.ZONE, PolarDepth.ZONE]
const FLOOR_TILES := ".AB"
## Half the width a step between cells keeps clear of decor.
const STEP_HALF_M := 0.2
const SIDES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]


## Today's synced state that changes where the trail may go: { "drained" (pool storage ids) },
## { "shored" (plain rockfall ids) } or { "cleared" (loose basalt) }; {} where there is none.
static func state_today(zone: String, depth: int, day: int) -> Dictionary:
	if depth < 1:
		return {}
	match zone:
		AquiferDepth.ZONE:
			return {"drained": AquiferDepth.drained_today(GameState.pools_drained, day)}
		MineDepth.ZONE:
			return {"shored": MineDepth.shored_today(GameState.rooms_shored, day, depth)}
		ZoneDepth.ZONE:
			return {"cleared": ZoneDepth.basalt_cleared_today(GameState.basalt_cleared, day, depth)}
	return {}


## The layout the trail is planned on: the zone's own generator with `state` (empty: nothing drained,
## shored or cleared). {} at the hub (depth 0), which has no layout.
static func layout_of(zone: String, depth: int, world_seed: int, day: int, state: Dictionary = {}) -> Dictionary:
	if depth < 1:
		return {}
	match zone:
		AquiferDepth.ZONE:
			return AquiferDepth.layout(world_seed, depth, day, state.get("drained", []))
		MineDepth.ZONE:
			return MineDepth.layout(world_seed, depth, day, state.get("shored", []))
		IceDepth.ZONE:
			return IceDepth.layout(world_seed, depth, day)
		VallesDepth.ZONE:
			return VallesDepth.layout(world_seed, depth, day)
		OlympusDepth.ZONE:
			return OlympusDepth.layout(world_seed, depth, day)
		PolarDepth.ZONE:
			return PolarDepth.layout(world_seed, depth, day)
	return ZoneDepth.layout(world_seed, zone, depth, day, bool(state.get("cleared", false)))


static func grid_of(zone: String, depth: int, layout_data: Dictionary, world_seed: int) -> PackedStringArray:
	if depth > 0 and not layout_data.is_empty():
		return layout_data["grid"]
	return ZoneDepth.grid_for(0, world_seed, 0, zone)


## True if `depth` of `zone` has a lift station. The far sites' scenes build none at their hubs.
static func has_lift(zone: String, depth: int) -> bool:
	if depth <= 0:
		return ZoneDepth.is_lift_depth(ZoneDepth.LIFT_EVERY, zone)
	return ZoneDepth.is_lift_depth(depth, zone)


## The far sites' own places at their hubs (depth 0).
static func site_cells(zone: String, depth: int, world_seed: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if depth > 0:
		return out
	match zone:
		VallesDepth.ZONE:
			out.append(VallesDepth.plan_for(world_seed)["sign"])
		OlympusDepth.ZONE:
			var olympus: Dictionary = OlympusDepth.plan_for(world_seed)
			out.append_array([olympus["sign"], olympus["skylight"]])
		PolarDepth.ZONE:
			var polar: Dictionary = PolarDepth.plan_for(world_seed)
			out.append_array([polar["sign"], polar["centre"]])
	return out


## World footprints (x, z) of the big decor the far sites' scenes draw on floor cells, mostly with no
## collision: Valles' talus heaps, Olympus' hub breakdown blocks, Polar's spires, ice layers and camp.
## (Olympus' depth blocks are already rock in the grid.)
static func decor_footprints(zone: String, depth: int, layout_data: Dictionary, grid: PackedStringArray, world_seed: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	match zone:
		VallesDepth.ZONE:
			if depth <= 0:
				for spot: Array in VallesHub.talus_spots(VallesDepth.plan_for(world_seed)):
					var width: float = spot[1]
					out.append(_footprint(spot[0], Vector2(width + 0.8, 1.8)))
		OlympusDepth.ZONE:
			if depth <= 0:
				for entry: Array in OlympusDepth.plan_for(world_seed)["blocks"]:
					var size: Vector3 = entry[1]
					out.append(_footprint(TunnelRock.at_in(grid, entry[0]), Vector2(size.x, size.z)))
		PolarDepth.ZONE:
			if depth <= 0:
				for entry: Array in PolarDepth.plan_for(world_seed)["spires"]:
					out.append(_footprint(TunnelRock.at_in(grid, entry[0]), PolarLook.SPIRE_FOOTPRINT_M))
				for entry: Array in PolarDepth.plan_for(world_seed)["layers"]:
					out.append(_footprint(TunnelRock.at_in(grid, entry[0]), entry[1]))
				out.append(_footprint(TunnelRock.at_in(grid, Camp.CELLS[PolarDepth.ZONE]), CampProps.FOOTPRINT_M))
			else:
				for room: Rect2i in layout_data.get("rooms", []):
					out.append(_footprint(TunnelRock.at_in(grid, room.position), PolarLook.SPIRE_FOOTPRINT_M))
	return out


static func _footprint(at: Vector3, size: Vector2) -> Rect2:
	return Rect2(Vector2(at.x, at.z) - size * 0.5, size)


## The chambers of a layout that are behind a rockfall not yet shored.
static func sealed_rooms(layout_data: Dictionary) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for fall: Dictionary in layout_data.get("rockfalls", []):
		if not bool(fall["shored"]):
			out.append(layout_data["rooms"][int(fall["room"])])
	return out


## `grid` with every floor cell a footprint reaches the middle of, and every cell of a sealed
## chamber, turned to rock, for routing only.
static func open_grid(zone: String, depth: int, layout_data: Dictionary, grid: PackedStringArray, world_seed: int) -> PackedStringArray:
	var blocks: Array[Rect2] = decor_footprints(zone, depth, layout_data, grid, world_seed)
	var sealed: Array[Rect2i] = sealed_rooms(layout_data)
	if blocks.is_empty() and sealed.is_empty():
		return grid
	var out: PackedStringArray = grid.duplicate()
	var way_in: Vector2i = entrance_cell(grid)
	for room: Rect2i in sealed:
		for y: int in range(room.position.y, room.end.y):
			for x: int in range(room.position.x, room.end.x):
				out[y] = out[y].substr(0, x) + "#" + out[y].substr(x + 1)
	for y: int in out.size():
		for x: int in out[y].length():
			if Vector2i(x, y) == way_in:
				continue
			var centre: Vector3 = TunnelRock.at_in(grid, Vector2i(x, y))
			var middle: Rect2 = _footprint(centre, Vector2(1.6, 1.6))
			for block: Rect2 in blocks:
				if block.intersects(middle):
					out[y] = out[y].substr(0, x) + "#" + out[y].substr(x + 1)
					break
	return out


## The routing tree from the way in: round the decor's cells, and never stepping through a footprint
## that lies between two cells' middles.
static func tree_of(zone: String, depth: int, layout_data: Dictionary, grid: PackedStringArray, world_seed: int) -> Dictionary:
	return tree_from(open_grid(zone, depth, layout_data, grid, world_seed), entrance_cell(grid),
			decor_footprints(zone, depth, layout_data, grid, world_seed))


## True if the straight step between two cells' middles (a dash wide) runs into a footprint.
static func step_hits(grid: PackedStringArray, from: Vector2i, to: Vector2i, blocks: Array[Rect2]) -> bool:
	var a: Vector3 = TunnelRock.at_in(grid, from)
	var b: Vector3 = TunnelRock.at_in(grid, to)
	var swept: Rect2 = Rect2(a.x, a.z, 0.0, 0.0).expand(Vector2(b.x, b.z)).grow(STEP_HALF_M)
	return blocks.any(func(block: Rect2) -> bool: return block.intersects(swept))


## True if `depth` of `zone` has a way down: every depth but the zone's deepest. (ZoneDepth.has_way_down
## reads the Lava Tubes' depth count, so it is wrong for the Ice Caves, which stop at depth 4.)
static func has_way_down(zone: String, depth: int) -> bool:
	return depth >= 0 and depth < ZoneDepth.max_depth_of(zone)


static func is_floor(grid: PackedStringArray, cell: Vector2i) -> bool:
	return cell.y >= 0 and cell.y < grid.size() and cell.x >= 0 and cell.x < grid[cell.y].length() \
			and grid[cell.y][cell.x] in FLOOR_TILES


## The cell of `grid` that a world point lies in.
static func cell_at(grid: PackedStringArray, place: Vector3) -> Vector2i:
	return Vector2i(roundi(place.x / TunnelRock.CELL_M + (grid[0].length() - 1) * 0.5), roundi(place.z / TunnelRock.CELL_M + (grid.size() - 1) * 0.5))


## The way in: the exit pad's cell (the start cell if that is not floor).
static func entrance_cell(grid: PackedStringArray) -> Vector2i:
	return ZoneDepth.UP_CELL if is_floor(grid, ZoneDepth.UP_CELL) else ZoneDepth.START_CELL


## Where the trail goes, in order: the lift (hub and lift depths), the way down, then the middle of
## each chamber. Targets that are not floor reachable from the entrance are left out.
static func target_cells(zone: String, depth: int, grid: PackedStringArray, layout_data: Dictionary, reached: Dictionary, world_seed: int) -> Array[Vector2i]:
	var wanted: Array[Vector2i] = []
	if has_lift(zone, depth):
		wanted.append(ZoneDepth.HUB_LIFT_CELL if depth <= 0 else ZoneDepth.LIFT_CELL)
	if has_way_down(zone, depth):
		wanted.append(ZoneDepth.hatch_cell_for(depth, zone, world_seed))
	for room: Variant in layout_data.get("rooms", []):
		if room is Rect2i:
			wanted.append(_room_target(room, reached))
	wanted.append_array(site_cells(zone, depth, world_seed))
	var out: Array[Vector2i] = []
	for cell: Vector2i in wanted:
		if reached.has(cell) and not cell in out:
			out.append(cell)
	return out


## The reachable floor cell of `room` nearest its middle (first in row order on a tie).
static func _room_target(room: Rect2i, reached: Dictionary) -> Vector2i:
	var middle: Vector2i = room.position + room.size / 2
	var best := Vector2i(-1, -1)
	var best_cost := 1 << 30
	for y: int in range(room.position.y, room.end.y):
		for x: int in range(room.position.x, room.end.x):
			var cell := Vector2i(x, y)
			var cost: int = absi(cell.x - middle.x) + absi(cell.y - middle.y)
			if reached.has(cell) and cost < best_cost:
				best = cell
				best_cost = cost
	return best


## Breadth-first from `from` over floor: { cell: the cell it was reached from }. Fixed side order, so
## the same grid always gives the same tree.
static func tree_from(grid: PackedStringArray, from: Vector2i, blocks: Array[Rect2] = []) -> Dictionary:
	var parents: Dictionary = {}
	if not is_floor(grid, from):
		return parents
	parents[from] = from
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for side: Vector2i in SIDES:
			var next: Vector2i = cell + side
			if not parents.has(next) and is_floor(grid, next) and (blocks.is_empty() or not step_hits(grid, cell, next, blocks)):
				parents[next] = cell
				queue.append(next)
	return parents


## The cells from the tree's root to `to`, root first; [] if `to` is not in the tree.
static func cells_to(parents: Dictionary, to: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not parents.has(to):
		return out
	var cell: Vector2i = to
	while true:
		out.append(cell)
		var back: Vector2i = parents[cell]
		if back == cell:
			break
		cell = back
	out.reverse()
	return out


## The routes as world points: one per target, each from the entrance.
static func routes(zone: String, depth: int, world_seed: int, day: int, state: Dictionary = {}) -> Array:
	var layout_data: Dictionary = layout_of(zone, depth, world_seed, day, state)
	return _routes(zone, depth, layout_data, grid_of(zone, depth, layout_data, world_seed), world_seed)


static func _routes(zone: String, depth: int, layout_data: Dictionary, grid: PackedStringArray, world_seed: int) -> Array:
	var parents: Dictionary = tree_of(zone, depth, layout_data, grid, world_seed)
	var out: Array = []
	for target: Vector2i in target_cells(zone, depth, grid, layout_data, parents, world_seed):
		var route: Array[Vector3] = []
		for cell: Vector2i in cells_to(parents, target):
			route.append(TunnelRock.at_in(grid, cell))
		if not route.is_empty():
			out.append(route)
	return out


## Points the dashes keep CLEAR_M off: the way in, the lift (and its beacon post), the way down, finds,
## vents, rockfalls and the hub's crate, sign, winch and pod.
static func avoid_points(zone: String, depth: int, world_seed: int, day: int, state: Dictionary = {}) -> Array[Vector3]:
	var layout_data: Dictionary = layout_of(zone, depth, world_seed, day, state)
	return _avoid_points(zone, depth, world_seed, day, layout_data, grid_of(zone, depth, layout_data, world_seed))


static func _avoid_points(zone: String, depth: int, world_seed: int, day: int, layout_data: Dictionary, grid: PackedStringArray) -> Array[Vector3]:
	var cells: Array[Vector2i] = [entrance_cell(grid)]
	if has_way_down(zone, depth):
		cells.append(ZoneDepth.hatch_cell_for(depth, zone, world_seed))
	var lift_cell := Vector2i(-1, -1)
	if has_lift(zone, depth):
		lift_cell = ZoneDepth.HUB_LIFT_CELL if depth <= 0 else ZoneDepth.LIFT_CELL
		cells.append(lift_cell)
	for find: Dictionary in layout_data.get("finds", []):
		cells.append(find["cell"])
	for fall: Dictionary in layout_data.get("rockfalls", []):
		cells.append(fall["cell"])
	for seal: Variant in layout_data.get("seals", []):  # slice 248: the open seal's standpipe and valve
		if seal is Dictionary:
			cells.append(seal["cell"])
	for vent: Dictionary in ZoneHazards.vents_for(world_seed, zone, depth, day):
		cells.append(vent["cell"])
	if depth == 0:
		match zone:
			AquiferDepth.ZONE:
				cells.append_array([AquiferDepth.CRATE_CELL, AquiferDepth.SIGN_CELL])
			MineDepth.ZONE:
				cells.append_array([MineDepth.CRATE_CELL, MineDepth.SIGN_CELL, MineDepth.WINCH_CELL])
			IceDepth.ZONE:
				cells.append_array([IceDepth.CRATE_CELL, IceDepth.SIGN_CELL, IceDepth.POD_CELL])
			VallesDepth.ZONE:
				cells.append(VallesDepth.plan_for(world_seed)["sign"])
			OlympusDepth.ZONE:
				cells.append(OlympusDepth.plan_for(world_seed)["sign"])
			PolarDepth.ZONE:
				var polar_plan: Dictionary = PolarDepth.plan_for(world_seed)
				cells.append_array([polar_plan["sign"], polar_plan["centre"]])
	elif zone == PolarDepth.ZONE:
		cells.append(PolarHub.DEPTH_DRIFT_CELL)
	var out: Array[Vector3] = []
	for cell: Vector2i in cells:
		out.append(TunnelRock.at_in(grid, cell))
		if cell == lift_cell:
			out.append(out.back() + LiftBeacon.LIFT_OFFSET)  # slice 209's amber post
	# The far sites' small posts beside the way down, Valles' cores and Polar's drift.
	if depth == 0 and zone in [VallesDepth.ZONE, OlympusDepth.ZONE, PolarDepth.ZONE]:
		var hatch: Vector3 = TunnelRock.at_in(grid, ZoneDepth.hub_hatch_cell_for(zone, world_seed))
		if zone == PolarDepth.ZONE:
			out.append(hatch + PolarHub.DRIFT_OFFSET)
		else:
			var post: Vector3 = VallesHub.POST_OFFSET if zone == VallesDepth.ZONE else OlympusHub.POST_OFFSET
			out.append_array([hatch + post, hatch + post * Vector3(-1.0, 1.0, 1.0)])
	return out


## The small clutter the scene draws (ZoneScatter), from the same layout, so dashes keep off it.
static func scatter_points(zone: String, depth: int, world_seed: int, day: int, layout_data: Dictionary) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for prop: Dictionary in ZoneScatter.zone_props(zone, depth, world_seed, day, layout_data):
		out.append(ZoneScatter.world_position(prop))
	return out


## The dashes for one place: what peers compare and the scene draws.
static func markers(zone: String, depth: int, world_seed: int, day: int, state: Dictionary = {}) -> Array[Dictionary]:
	if not zone in ZONES:
		return []
	var layout_data: Dictionary = layout_of(zone, depth, world_seed, day, state)
	var grid: PackedStringArray = grid_of(zone, depth, layout_data, world_seed)
	return ZoneTrail.plan(_routes(zone, depth, layout_data, grid, world_seed), ZoneDepth.stream(world_seed, zone, depth, day),
			_avoid_points(zone, depth, world_seed, day, layout_data, grid), ZoneTrail.CLEAR_M,
			scatter_points(zone, depth, world_seed, day, layout_data))


## Draws the trail under `parent` (the scene's world), in place of one already there; null where the
## zone has none.
static func add(parent: Node3D, zone: String, depth: int, world_seed: int, day: int, state: Dictionary = {}) -> MultiMeshInstance3D:
	if not zone in ZONES:
		return null
	var old: Node = parent.get_node_or_null("ZoneTrail")
	if old != null:
		parent.remove_child(old)
		old.free()
	return ZoneTrail.build(parent, markers(zone, depth, world_seed, day, state))
