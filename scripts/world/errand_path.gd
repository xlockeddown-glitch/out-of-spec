class_name ErrandPath
extends RefCounted
## Slice 443: the shortest way someone on foot can walk between two spots (x, z). It asks the
## world itself: a body of the walker's size is stood along the way, against everything that
## stops a walker. A straight line where that is free, else round what is in the way.

## A little wider than the walker, and off the ground by what a walker steps over (m).
const WIDE_M: float = Walker.RADIUS_M + 0.1
const LIFT_M: float = 0.2
const LOOK_STEP_M: float = 0.25
## The search looks this far outside the box round both ends, in cells of this size (m).
const MARGIN_M: float = 14.0
const CELL_M: float = 1.0
## Slice 452: a search asks the world about every cell within a margin of the straight line, so
## its cost grows with the distance. First a narrow one (NARROW_M); only for ends WIDE_SEARCH_M or
## less apart, and only when the narrow one found nothing, the wide one (MARGIN_M). Past
## MAX_SEARCH_M (m) no search is made and the way is the straight line, as when no way is found.
## This keeps one search to a few ms (numbers in the PR).
const NARROW_M: float = 5.0
const WIDE_SEARCH_M: float = 16.0
const MAX_SEARCH_M: float = 25.0

## One body and one question, made once and moved for each cell, not made again for each.
static var _body: CapsuleShape3D
static var _query: PhysicsShapeQueryParameters3D


## The way from `from` to `to`, corners included. When no way is found (or there is no world to
## ask yet) it is the straight line. `space` is the farm's World3D space, or null.
static func find(space: PhysicsDirectSpaceState3D, from: Vector2, to: Vector2) -> Array[Vector2]:
	var straight: Array[Vector2] = [from, to]
	if space == null or from.distance_to(to) > MAX_SEARCH_M or is_clear(space, from, to):
		return straight
	var way: Array[Vector2] = _search(space, from, to, NARROW_M)
	if way.is_empty() and from.distance_to(to) <= WIDE_SEARCH_M:
		way = _search(space, from, to, MARGIN_M)
	return straight if way.is_empty() else way


## The way found by looking at the cells within `margin` of the straight line, or [] for none.
static func _search(space: PhysicsDirectSpaceState3D, from: Vector2, to: Vector2, margin: float) -> Array[Vector2]:
	var corner: Vector2 = from.min(to) - Vector2.ONE * margin
	var far: Vector2 = from.max(to) + Vector2.ONE * margin
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, ceili((far.x - corner.x) / CELL_M), ceili((far.y - corner.y) / CELL_M))
	grid.cell_size = Vector2.ONE * CELL_M
	grid.offset = corner
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for x: int in grid.region.size.x:
		for z: int in grid.region.size.y:
			var cell := Vector2i(x, z)
			var at: Vector2 = grid.get_point_position(cell)
			var near: bool = at.distance_to(Geometry2D.get_closest_point_to_segment(at, from, to)) <= margin
			grid.set_point_solid(cell, not near or not is_free(space, at))
	var start: Vector2i = _open_cell(grid, from)
	var end: Vector2i = _open_cell(grid, to)
	if start.x < 0 or end.x < 0:
		return []
	var way: Array[Vector2] = [from]
	way.append_array(grid.get_point_path(start, end))
	if way.size() < 2:
		return []
	way.append(to)
	return _pulled(space, way)


## Whether someone could stand at `at`: nothing that stops a walker is there, nor deep water.
static func is_free(space: PhysicsDirectSpaceState3D, at: Vector2) -> bool:
	if maxf(absf(at.x), absf(at.y)) > Terrain.HALF_M - WIDE_M or Terrain.is_deep(at):
		return false
	if _query == null:
		_body = CapsuleShape3D.new()
		_body.radius = WIDE_M
		_body.height = Walker.TALL_M
		_query = PhysicsShapeQueryParameters3D.new()
		_query.shape = _body
		_query.collision_mask = Walker.MASK
	_query.transform.origin = Vector3(at.x, Terrain.height(at, GameState.dug) + LIFT_M + Walker.TALL_M * 0.5, at.y)
	return space.intersect_shape(_query, 1).is_empty()


## Whether the straight line between the two can be walked. The ends themselves are not asked:
## someone already stands at one, and the thing they are sent to may stand at the other.
static func is_clear(space: PhysicsDirectSpaceState3D, from: Vector2, to: Vector2) -> bool:
	var long_m: float = from.distance_to(to)
	var along: float = LOOK_STEP_M
	while along < long_m - WIDE_M:
		if not is_free(space, from.move_toward(to, along)):
			return false
		along += LOOK_STEP_M
	return true


## How far `at` is from the nearest point of the way.
static func off_way_m(way: Array[Vector2], at: Vector2) -> float:
	var best: float = INF
	for i: int in range(way.size() - 1):
		best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, way[i], way[i + 1])))
	return best


## The open cell nearest to `at`, or (-1, -1).
static func _open_cell(grid: AStarGrid2D, at: Vector2) -> Vector2i:
	var middle := Vector2i(((at - grid.offset) / CELL_M).round())
	var best := Vector2i(-1, -1)
	var best_m: float = INF
	for x: int in range(-3, 4):
		for z: int in range(-3, 4):
			var cell: Vector2i = middle + Vector2i(x, z)
			if grid.is_in_boundsv(cell) and not grid.is_point_solid(cell) and at.distance_to(grid.get_point_position(cell)) < best_m:
				best = cell
				best_m = at.distance_to(grid.get_point_position(cell))
	return best


## The same way with every corner left out that can be cut.
static func _pulled(space: PhysicsDirectSpaceState3D, way: Array[Vector2]) -> Array[Vector2]:
	var out: Array[Vector2] = [way[0]]
	var at: int = 0
	while at < way.size() - 1:
		var next: int = way.size() - 1
		while next > at + 1 and not is_clear(space, way[at], way[next]):
			next -= 1
		out.append(way[next])
		at = next
	return out
