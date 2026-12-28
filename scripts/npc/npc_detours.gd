class_name NpcDetours
extends RefCounted
## Ways round what players built, for the walking figures (slice 383).
##
## A figure's `s` stays a distance along its authored loop, so nothing here is saved or
## sent: host, guest and a loaded farm each work out the same detour from the same
## buildings. A detour is {} (walk as authored) or
##   "legs":   { leg index: PackedVector2Array }, the ground line walked for that leg,
##   "solids": Array[Rect2], what a figure stepping aside must keep out of,
##   "faces":  { point index: Vector2 }, only where a stop looks somewhere else than authored.
## Only farm legs that a building touches change. A stop with a building on it moves to
## the nearest free ground, and so does one walled in: the figure stands outside.

## Kept between a figure's middle and a solid.
const BODY_M: float = 0.35
const GRID_M: float = 0.5
## Free ground looked at round a route, and how often: 12, 24, then 48 m for a long wall.
const MARGIN_M: float = 12.0
const TRIES: int = 3
const WALL_CELL := Vector2(Terrain.CELL_M, Terrain.CELL_M)


## The solid cells players built, as ground rects, in a fixed order.
static func built_rects(structures: Dictionary, stone_pieces: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for cell: Vector2i in built_cells(structures, stone_pieces):
		out.append(Rect2(Vector2(cell) * Terrain.CELL_M, WALL_CELL))
	return out


static func built_cells(structures: Dictionary, stone_pieces: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for origin: Vector2i in structures:
		var kind: String = str(structures[origin].get("kind", ""))
		if Structures.has_kind(kind) and Structures.blocks(kind):
			out.append_array(Structures.footprint(origin, kind, int(structures[origin].get("rot", 0))))
	for cell: Vector2i in stone_pieces:
		if int(stone_pieces[cell]) == StonePieces.WALL:
			out.append(cell)
	out.sort()
	return out


## The detour for one route (NpcRounds.route_points). `built` and `fixed` are ground
## rects: what players built, and the scenery a way round has to miss as well.
static func compute(points: Array[Dictionary], built: Array[Rect2], fixed: Array[Rect2]) -> Dictionary:
	var ours: Array[Rect2] = _grown(built)
	var beside: bool = false
	var touched: bool = false
	for i: int in points.size():
		var j: int = (i + 1) % points.size()
		if not _on_farm(points, i) or not _on_farm(points, j):
			continue
		touched = touched or hits_any(points[i]["at"], points[j]["at"], ours)
		beside = beside or not _within(ours, points[i]["at"], points[j]["at"], NpcRounds.SIDE_MAX_M).is_empty()
	if not beside:
		return {}
	var solids: Array[Rect2] = ours + _grown(fixed)
	var legs: Dictionary = {}
	if touched:
		for run: Array[int] in _runs(points):
			legs.merge(_run_legs(points, run, ours, solids))
	# Only what a side step could reach matters while walking.
	var near: Dictionary = {}
	for i: int in points.size():
		var j: int = (i + 1) % points.size()
		if not _on_farm(points, i) or not _on_farm(points, j):
			continue
		var line: PackedVector2Array = legs.get(i, PackedVector2Array([points[i]["at"], points[j]["at"]]))
		for k: int in line.size() - 1:
			for rect: Rect2 in _within(solids, line[k], line[k + 1], NpcRounds.SIDE_MAX_M):
				near[rect] = true
	var kept: Array[Rect2] = []
	kept.assign(near.keys())
	return { "legs": legs, "solids": kept }


## True when the straight line a-b goes through (or touches) any of the rects.
static func hits_any(a: Vector2, b: Vector2, rects: Array[Rect2]) -> bool:
	for rect: Rect2 in rects:
		if _hits(a, b, rect):
			return true
	return false


static func length_of(line: PackedVector2Array) -> float:
	var total: float = 0.0
	for i: int in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	return total


## The place `ground` metres along a line: { "at", "dir" }; dir is ZERO on a line with no length.
static func along(line: PackedVector2Array, ground: float) -> Dictionary:
	var at: Vector2 = line[0]
	var dir: Vector2 = Vector2.ZERO
	var left: float = maxf(ground, 0.0)
	for i: int in line.size() - 1:
		var span: float = line[i].distance_to(line[i + 1])
		if span < 1.0e-5:
			continue
		dir = (line[i + 1] - line[i]) / span
		at = line[i] + dir * minf(left, span)
		if left < span:
			break
		left -= span
	return { "at": at, "dir": dir }


# ---- inside ----

static func _on_farm(points: Array[Dictionary], i: int) -> bool:
	return points[i]["zone"] == NpcRounds.FARM


static func _grown(rects: Array[Rect2]) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for rect: Rect2 in rects:
		out.append(rect.grow(BODY_M))
	return out


static func _within(rects: Array[Rect2], a: Vector2, b: Vector2, by: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for rect: Rect2 in rects:
		if _hits(a, b, rect.grow(by)):
			out.append(rect)
	return out


static func _inside_any(rects: Array[Rect2], at: Vector2) -> bool:
	return hits_any(at, at, rects)


static func _hits(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	var low: Vector2 = rect.position
	var high: Vector2 = rect.end
	if maxf(a.x, b.x) < low.x or minf(a.x, b.x) > high.x or maxf(a.y, b.y) < low.y or minf(a.y, b.y) > high.y:
		return false
	var from: float = 0.0
	var to: float = 1.0
	for axis: int in 2:
		var way: float = b[axis] - a[axis]
		if absf(way) < 1.0e-9:
			continue  # level with the rect on this axis: the box test above passed
		var one: float = (low[axis] - a[axis]) / way
		var two: float = (high[axis] - a[axis]) / way
		from = maxf(from, minf(one, two))
		to = minf(to, maxf(one, two))
	return from <= to


## Stretches of farm points joined by farm legs, as point indices; a loop that never
## leaves the farm is one stretch that ends on its first point.
static func _runs(points: Array[Dictionary]) -> Array[Array]:
	var out: Array[Array] = []
	var count: int = points.size()
	var whole: bool = true
	for start: int in count:
		if _on_farm(points, start) and _on_farm(points, (start - 1 + count) % count):
			continue
		whole = false
		var run: Array[int] = []
		var at: int = start
		while _on_farm(points, at) and run.size() < count:
			run.append(at)
			at = (at + 1) % count
		if run.size() > 1:
			out.append(run)
	if whole:
		var loop: Array[int] = []
		for i: int in count + 1:
			loop.append(i % count)
		out.append(loop)
	return out


## The lines of one stretch's changed legs. {} (as authored) only with no free ground at all.
static func _run_legs(points: Array[Dictionary], run: Array[int], ours: Array[Rect2], solids: Array[Rect2]) -> Dictionary:
	var margin: float = MARGIN_M
	for attempt: int in TRIES:
		var made: Dictionary = _try_run(points, run, ours, solids, margin)
		# Cut in two by a wall: look further out for its end before giving a side up.
		if made["whole"] or attempt == TRIES - 1:
			return made["legs"]
		margin *= 2.0
	return {}


static func _try_run(points: Array[Dictionary], run: Array[int], ours: Array[Rect2], solids: Array[Rect2], margin: float) -> Dictionary:
	var box := Rect2(points[run[0]]["at"], Vector2.ZERO)
	for index: int in run:
		box = box.expand(points[index]["at"])
	box = box.grow(margin)
	var near: Array[Rect2] = []
	for rect: Rect2 in solids:
		if rect.intersects(box):
			near.append(rect)
	near.append_array(_wet(box))
	var grid: AStarGrid2D = _grid(box, near)
	# Which points can reach each other; the first is each group's sample.
	var groups: Array[Array] = []
	var cells: Dictionary = {}
	for index: int in run:
		if cells.has(index):
			continue
		cells[index] = Vector2i.MAX
		if _inside_any(ours, points[index]["at"]):
			continue
		var cell: Vector2i = _free_cell(grid, points[index]["at"], ours, near)
		if cell == Vector2i.MAX:
			continue
		cells[index] = cell
		var home: Array = []
		for group: Array in groups:
			if not grid.get_id_path(cell, cells[group[0]]).is_empty():
				home = group
				break
		if home.is_empty():
			groups.append([index])
		else:
			home.append(index)
	# The others move to the biggest group, but never into a walled-in one while another is open.
	var most: Array = []
	var most_open: bool = false
	# Further out only helps groups that both reach the edge; one walled in stays walled in.
	var open: int = 0
	for group: Array in groups:
		var is_open: bool = groups.size() > 1 and _reaches_edge(grid, cells[group[0]])
		open += 1 if is_open else 0
		if most.is_empty() or (is_open and not most_open) or (is_open == most_open and group.size() > most.size()):
			most = group
			most_open = is_open
	# Built over at every point: they all move, to ground open to the land outside.
	var sample: Vector2i = _outside(grid) if most.is_empty() else cells[most[0]]
	if sample == Vector2i.MAX:
		return { "whole": false, "legs": {} }
	# Where each point stands: its own place, or the nearest ground the others can reach.
	var places: Dictionary = {}
	for index: int in cells:
		places[index] = points[index]["at"]
		if index in most:
			continue
		var reach: Array[Vector2i] = grid.get_id_path(sample, _cell_in(grid, points[index]["at"]), true)
		cells[index] = reach[-1] if not reach.is_empty() else sample
		places[index] = _middle(cells[index])
	var legs: Dictionary = {}
	for k: int in run.size() - 1:
		var i: int = run[k]
		var j: int = run[k + 1]
		var moved: bool = places[i] != points[i]["at"] or places[j] != points[j]["at"]
		if not moved and not hits_any(points[i]["at"], points[j]["at"], ours):
			continue
		var line: PackedVector2Array = [places[i]]
		for cell: Vector2i in grid.get_id_path(cells[i], cells[j]):
			line.append(_middle(cell))
		line.append(places[j])
		legs[i] = _pulled(line, near)
	return { "whole": open < 2, "legs": legs }


## Ground at the water, as rects (a figure walks no nearer than a rover may build).
static func _wet(box: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var from: Vector2i = Terrain.cell_at(box.position)
	var to: Vector2i = Terrain.cell_at(box.end)
	for x: int in range(from.x, to.x + 1):
		for z: int in range(from.y, to.y + 1):
			if Terrain.is_near_water(Vector2i(x, z)):
				out.append(Rect2(Vector2(x, z) * Terrain.CELL_M, WALL_CELL))
	return out


static func _grid(box: Rect2, near: Array[Rect2]) -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	var from := Vector2i((box.position / GRID_M).floor())
	var to := Vector2i((box.end / GRID_M).floor())
	grid.region = Rect2i(from, to - from + Vector2i.ONE)
	grid.cell_size = Vector2(GRID_M, GRID_M)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for rect: Rect2 in near:
		# Every cell whose middle is in the rect.
		var low := Vector2i((rect.position / GRID_M - Vector2.ONE * 0.5).ceil())
		var high := Vector2i((rect.end / GRID_M - Vector2.ONE * 0.5).floor())
		grid.fill_solid_region(Rect2i(low, high - low + Vector2i.ONE).intersection(grid.region))
	return grid


static func _middle(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * 0.5) * GRID_M


static func _cell_in(grid: AStarGrid2D, at: Vector2) -> Vector2i:
	return Vector2i((at / GRID_M).floor()).clamp(grid.region.position, grid.region.end - Vector2i.ONE)


## The free cell nearest `at` with a clear line to it, or Vector2i.MAX. A point authored
## hard by the scenery may cross that, but never a building.
static func _free_cell(grid: AStarGrid2D, at: Vector2, ours: Array[Rect2], near: Array[Rect2]) -> Vector2i:
	var middle: Vector2i = _cell_in(grid, at)
	var best: Vector2i = Vector2i.MAX
	var best_cost: float = INF
	for x: int in range(-3, 4):
		for z: int in range(-3, 4):
			var cell: Vector2i = middle + Vector2i(x, z)
			if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):
				continue
			var cost: float = at.distance_to(_middle(cell)) + (100.0 if hits_any(at, _middle(cell), near) else 0.0)
			if cost < best_cost and not hits_any(at, _middle(cell), ours):
				best_cost = cost
				best = cell
	return best


## A free cell on the edge of the ground looked at (any side), or Vector2i.MAX.
static func _outside(grid: AStarGrid2D) -> Vector2i:
	var low: Vector2i = grid.region.position
	var high: Vector2i = grid.region.end - Vector2i.ONE
	for x: int in range(low.x, high.x + 1):
		for z: int in [low.y, high.y]:
			if not grid.is_point_solid(Vector2i(x, z)):
				return Vector2i(x, z)
	for z: int in range(low.y, high.y + 1):
		for x: int in [low.x, high.x]:
			if not grid.is_point_solid(Vector2i(x, z)):
				return Vector2i(x, z)
	return Vector2i.MAX


## True when free ground leads from this cell to the edge of the ground looked at.
static func _reaches_edge(grid: AStarGrid2D, from: Vector2i) -> bool:
	var inner: Rect2i = grid.region.grow(-1)
	var seen: Dictionary[Vector2i, bool] = { from: true }
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var cell: Vector2i = open.pop_back()  # depth first: straight out, when nothing is in the way
		if not inner.has_point(cell):
			return true
		for way: Vector2i in [Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT]:
			var next: Vector2i = cell + way
			if not seen.has(next) and not grid.is_point_solid(next):
				seen[next] = true
				open.append(next)
	return false


## The line pulled straight: from each corner on to the last point before the view is lost.
static func _pulled(line: PackedVector2Array, solids: Array[Rect2]) -> PackedVector2Array:
	var out: PackedVector2Array = [line[0]]
	var at: int = 0
	while at < line.size() - 1:
		var far: int = at + 1
		while far < line.size() - 1 and not hits_any(line[at], line[far + 1], solids):
			far += 1
		out.append(line[far])
		at = far
	return out
