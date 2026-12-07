class_name ZoneTrails
extends RefCounted
## Slice 210: the faint trail in the four rock zones (Lava Tubes, Aquifer, Mine, Ice Caves), from the
## way in (the exit pad's cell) to the lift, the way down and each chamber, so the way reads from the
## ground (the world signs say where; this says how). Only the grid, the rooms and the seed are read,
## never synced state (pools drained, rockfalls shored, loose basalt cleared), so a host and a guest
## build the same trail. The drawing is ZoneTrail's; this picks the waypoints.

const ZONES: Array[String] = [ZoneDepth.ZONE, AquiferDepth.ZONE, MineDepth.ZONE, IceDepth.ZONE]
const FLOOR_TILES := ".AB"


## The layout the trail is planned on: the zone's own generator with its defaults (nothing drained,
## shored or cleared). {} at the hub (depth 0), which has no layout.
static func layout_of(zone: String, depth: int, world_seed: int, day: int) -> Dictionary:
	if depth < 1:
		return {}
	match zone:
		AquiferDepth.ZONE:
			return AquiferDepth.layout(world_seed, depth, day)
		MineDepth.ZONE:
			return MineDepth.layout(world_seed, depth, day)
		IceDepth.ZONE:
			return IceDepth.layout(world_seed, depth, day)
	return ZoneDepth.layout(world_seed, zone, depth, day)


static func grid_of(zone: String, depth: int, layout_data: Dictionary) -> PackedStringArray:
	if depth > 0 and not layout_data.is_empty():
		return layout_data["grid"]
	return ZoneDepth.grid_for(0, 0, 0, zone)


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
static func target_cells(zone: String, depth: int, grid: PackedStringArray, layout_data: Dictionary, reached: Dictionary) -> Array[Vector2i]:
	var wanted: Array[Vector2i] = []
	if depth == 0 or ZoneDepth.is_lift_depth(depth, zone):
		wanted.append(ZoneDepth.HUB_LIFT_CELL if depth <= 0 else ZoneDepth.LIFT_CELL)
	if ZoneDepth.has_way_down(depth):
		wanted.append(ZoneDepth.hatch_cell(depth))
	for room: Variant in layout_data.get("rooms", []):
		if room is Rect2i:
			wanted.append(_room_target(room, reached))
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
static func tree_from(grid: PackedStringArray, from: Vector2i) -> Dictionary:
	var parents: Dictionary = {}
	if not is_floor(grid, from):
		return parents
	parents[from] = from
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for side: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var next: Vector2i = cell + side
			if not parents.has(next) and is_floor(grid, next):
				parents[next] = cell
				queue.append(next)
	return parents


## The cells from the tree's root to `to`, root first.
static func cells_to(parents: Dictionary, to: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var cell: Vector2i = to
	while true:
		out.push_front(cell)
		var back: Vector2i = parents[cell]
		if back == cell:
			break
		cell = back
	return out


## The routes as world points: one per target, each from the entrance.
static func routes(zone: String, depth: int, world_seed: int, day: int) -> Array:
	var layout_data: Dictionary = layout_of(zone, depth, world_seed, day)
	var grid: PackedStringArray = grid_of(zone, depth, layout_data)
	var parents: Dictionary = tree_from(grid, entrance_cell(grid))
	var out: Array = []
	for target: Vector2i in target_cells(zone, depth, grid, layout_data, parents):
		var route: Array[Vector3] = []
		for cell: Vector2i in cells_to(parents, target):
			route.append(TunnelRock.at_in(grid, cell))
		out.append(route)
	return out


## Points the dashes keep clear of: the way in, the lift, the way down, finds, vents, rockfalls and the
## hub's crate, sign and winch. Cells, so from the same layout as the routes.
static func avoid_points(zone: String, depth: int, world_seed: int, day: int) -> Array[Vector3]:
	var layout_data: Dictionary = layout_of(zone, depth, world_seed, day)
	var grid: PackedStringArray = grid_of(zone, depth, layout_data)
	var cells: Array[Vector2i] = [entrance_cell(grid), ZoneDepth.hatch_cell(depth)]
	if depth == 0 or ZoneDepth.is_lift_depth(depth, zone):
		cells.append(ZoneDepth.HUB_LIFT_CELL if depth <= 0 else ZoneDepth.LIFT_CELL)
	for find: Dictionary in layout_data.get("finds", []):
		cells.append(find["cell"])
	for fall: Dictionary in layout_data.get("rockfalls", []):
		cells.append(fall["cell"])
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
	var out: Array[Vector3] = []
	for cell: Vector2i in cells:
		out.append(TunnelRock.at_in(grid, cell))
		if depth == 0 or ZoneDepth.is_lift_depth(depth, zone):
			if cell == (ZoneDepth.HUB_LIFT_CELL if depth <= 0 else ZoneDepth.LIFT_CELL):
				out.append(out.back() + LiftBeacon.LIFT_OFFSET)  # slice 209's amber post
	return out


## The dashes for one place: what peers compare and the scene draws.
static func markers(zone: String, depth: int, world_seed: int, day: int) -> Array[Dictionary]:
	if not zone in ZONES:
		return []
	return ZoneTrail.plan(routes(zone, depth, world_seed, day), ZoneDepth.stream(world_seed, zone, depth, day),
			avoid_points(zone, depth, world_seed, day))


## Draws the trail under `parent` (the scene's world); null where the zone has none.
static func add(parent: Node3D, zone: String, depth: int, world_seed: int, day: int) -> MultiMeshInstance3D:
	if not zone in ZONES:
		return null
	return ZoneTrail.build(parent, markers(zone, depth, world_seed, day))
