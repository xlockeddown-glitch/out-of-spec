class_name WestRiver
extends Node3D
## Slice 388: the river on the west side of the farm map. A spring by the Flooded
## Aquifer, a broad shallow ford, a channel past the western hills under one bridge,
## and a lake in the south-west. The bed is cut into the land by Terrain._work_out, as
## the wash is, so it is the same on every PC and in every save. An older save's
## digging, pieces and rovers in it are settled by RiverSave.
## All the lines, widths and depths here are [PLACEHOLDER].

## The middle line, from the spring to the lake: x and z in meters, and half the
## water's width.
const LINE: Array[Vector3] = [
	Vector3(-50.0, -31.0, 3.0), Vector3(-51.0, -24.0, 2.4), Vector3(-54.0, -16.5, 3.4), Vector3(-56.5, -9.0, 6.6),
	Vector3(-51.5, -1.0, 3.2), Vector3(-46.5, 7.5, 2.5), Vector3(-43.6, 14.0, 2.4), Vector3(-44.6, 21.5, 2.5),
	Vector3(-52.0, 27.2, 2.5), Vector3(-60.0, 33.2, 2.5), Vector3(-67.0, 40.8, 2.7), Vector3(-71.0, 49.0, 3.2),
	Vector3(-71.5, 58.0, 5.3), Vector3(-70.5, 66.0, 7.2),
]
## Down the same line: the water's level and how deep its middle is, in meters.
const WATER: Array[Vector2] = [
	Vector2(-0.1, 0.8), Vector2(-0.15, 0.9), Vector2(-0.3, 0.8), Vector2(-0.35, 0.4),
	Vector2(-0.36, 0.8), Vector2(-0.37, 0.9), Vector2(-0.38, 0.9), Vector2(-0.4, 0.9),
	Vector2(-0.42, 0.9), Vector2(-0.44, 0.9), Vector2(-0.46, 0.9), Vector2(-0.48, 0.9),
	Vector2(-0.5, 0.9), Vector2(-0.5, 0.9),
]
## Short straight pieces between two points of the line.
const PIECES: int = 8
## The land the river may touch, in whole meters.
const AREA := Rect2i(-88, -44, 60, 126)
## How far from the shore the bed takes to reach its depth, and the banks' slopes: a
## gentle lip, then up to the land around.
const SHELF_M: float = 1.6
const LIP_M: float = 0.8
const LIP_SLOPE: float = 0.35
const BANK_SLOPE: float = 0.62
## The farthest from the shore the land is touched.
const REACH_M: float = 8.0
## Low ground by the shore is lifted this far over the water, back to itself at LEVEE_M.
const LEVEE_LIFT_M: float = 0.15
const LEVEE_FLAT_M: float = 1.5
const LEVEE_M: float = 5.0
## The road to the polar gate goes over on a hump of land that isn't cut. BridgeWalls
## stand at BRIDGE_WALL_M from the road's middle, on both sides.
const BRIDGE_UNCUT_M: float = 4.35
const BRIDGE_CUT_M: float = 5.15
const BRIDGE_WALL_M: float = 4.65
const BRIDGE_WALL_LONG_M: float = 11.0
const BRIDGE_WALL_THICK_M: float = 0.5
## The walls' feet, and the road's height beside them at each end, where road and hump
## meet. They stand this far over the road; the model is drawn to the same numbers.
const BRIDGE_WALL_FOOT_Y: float = -1.85
const BRIDGE_WALL_ROAD_Y := Vector2(0.15, 1.05)
const BRIDGE_WALL_OVER_M: float = 0.9
const BRIDGE_WALL_PARTS: int = 4
const BRIDGE_WALL_MODEL: String = "river_bridge_wall"
const BRIDGE_HUMP_M: float = 0.7
const BRIDGE_HUMP_LONG_M: float = 8.0
## No digging or building this near the shore.
const NEAR_M: float = 1.0
## Nor on a bank of the river that rises more than this in a meter.
const DIG_SLOPE: float = 0.35
## Nothing grows or lies closer to the water's edge than this.
const PLANTS_M: float = 1.0
## Nor on a bank steeper than this, which would bury it.
const PLANTS_SLOPE: float = 0.5
## Nor does a lamp, a kerb stone or a big prop stand closer.
const PROPS_M: float = 1.5
## The lake is south of this line, across the map.
const LAKE_Z: float = 53.0
const FAR: float = 99.0

static var _shore: PackedFloat32Array = PackedFloat32Array()
static var _level: PackedFloat32Array = PackedFloat32Array()
static var _depth: PackedFloat32Array = PackedFloat32Array()
static var _along: PackedFloat32Array = PackedFloat32Array()
static var _deep: PackedByteArray = PackedByteArray()
static var _blocks: Array[Rect2] = []
static var _bridge := Vector2.INF
static var _caps: Dictionary[Vector2i, int] = {}
static var _caps_ready: bool = false


# --- The line ------------------------------------------------------------------

## The line's points, PIECES to each stretch: x, z, half the width, and beside them
## the level and depth. A Catmull-Rom curve: only adds and multiplies.
static func line_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i: int in LINE.size() - 1:
		var a: Vector3 = LINE[maxi(i - 1, 0)]
		var b: Vector3 = LINE[i]
		var c: Vector3 = LINE[i + 1]
		var d: Vector3 = LINE[mini(i + 2, LINE.size() - 1)]
		for piece: int in PIECES:
			var t: float = float(piece) / PIECES
			var curved: Vector3 = (b * 2.0 + (c - a) * t + (a * 2.0 - b * 5.0 + c * 4.0 - d) * (t * t) + (b * 3.0 - a - c * 3.0 + d) * (t * t * t)) * 0.5
			curved.z = lerpf(b.z, c.z, Terrain._ease(t))
			out.append(curved)
	out.append(LINE[LINE.size() - 1])
	return out


static func _water_at(index: int) -> Vector2:
	@warning_ignore("integer_division")
	var i: int = mini(index / PIECES, WATER.size() - 2)
	return WATER[i].lerp(WATER[i + 1], float(index - i * PIECES) / PIECES)


static func _build() -> void:
	var width: int = AREA.size.x + 1
	var count: int = width * (AREA.size.y + 1)
	var shore := PackedFloat32Array()
	shore.resize(count)
	shore.fill(FAR)
	var level := PackedFloat32Array()
	level.resize(count)
	var depth := PackedFloat32Array()
	depth.resize(count)
	var down := PackedFloat32Array()
	down.resize(count)
	var line: Array[Vector3] = line_points()
	var gone: float = 0.0
	for i: int in line.size() - 1:
		var from := Vector2(line[i].x, line[i].y)
		var along: Vector2 = Vector2(line[i + 1].x, line[i + 1].y) - from
		var long_2: float = maxf(along.length_squared(), 0.0001)
		var reach: float = maxf(line[i].z, line[i + 1].z) + REACH_M
		var box: Rect2 = Rect2(from, Vector2.ZERO).expand(from + along).grow(reach)
		var low: Vector2i = Vector2i(box.position.floor()).max(AREA.position)
		var high: Vector2i = Vector2i(box.end.ceil()).min(AREA.end)
		var start: Vector2 = _water_at(i)
		var stop: Vector2 = _water_at(i + 1)
		for z: int in range(low.y, high.y + 1):
			for x: int in range(low.x, high.x + 1):
				var at := Vector2(x, z)
				var t: float = clampf((at - from).dot(along) / long_2, 0.0, 1.0)
				var gap: float = at.distance_to(from + along * t) - lerpf(line[i].z, line[i + 1].z, t)
				var slot: int = (z - AREA.position.y) * width + x - AREA.position.x
				if gap < shore[slot]:
					shore[slot] = gap
					level[slot] = lerpf(start.x, stop.x, t)
					depth[slot] = lerpf(start.y, stop.y, t)
					down[slot] = gone + sqrt(long_2) * t
		gone += sqrt(long_2)
	_level = level
	_depth = depth
	_along = down
	_shore = shore


## A slot of the grids for a point in whole meters, or -1 off the river's land.
static func _slot(x: int, z: int) -> int:
	if x < AREA.position.x or x > AREA.end.x or z < AREA.position.y or z > AREA.end.y:
		return -1
	if _shore.is_empty():
		_build()
	return (z - AREA.position.y) * (AREA.size.x + 1) + x - AREA.position.x


static func _blend(grid: PackedFloat32Array, slot: int, t: Vector2) -> float:
	var width: int = AREA.size.x + 1
	return lerpf(lerpf(grid[slot], grid[slot + 1], t.x), lerpf(grid[slot + width], grid[slot + width + 1], t.x), t.y)


static func _in_area(at: Vector2) -> bool:
	return at.x >= AREA.position.x and at.x < AREA.end.x and at.y >= AREA.position.y and at.y < AREA.end.y


## Meters from the shore line: below 0 in the river, FAR when it is nowhere near.
static func shore_m(at: Vector2) -> float:
	if not _in_area(at) or not Terrain.river_cut:
		return FAR
	var low := Vector2i(at.floor())
	var slot: int = _slot(low.x, low.y)
	return _blend(_shore, slot, at - Vector2(low))


## The water's level by a point near the river. -INF where it is nowhere near.
static func level_m(at: Vector2) -> float:
	if not _in_area(at):
		return -INF
	var low := Vector2i(at.floor())
	return _blend(_level, _slot(low.x, low.y), at - Vector2(low))


## Meters down the river from the spring, by a point near it. 0 where it is nowhere near.
static func along_m(at: Vector2) -> float:
	if not _in_area(at):
		return 0.0
	var low := Vector2i(at.floor())
	return _blend(_along, _slot(low.x, low.y), at - Vector2(low))


## How much of the current shows at a point: 1 in the river, down to 0 in the still lake.
static func current(at: Vector2) -> float:
	return clampf((LAKE_Z + 5.0 - at.y) / 8.0, 0.0, 1.0)


## Whether a point by the river is at the lake.
static func is_lake(at: Vector2) -> bool:
	return at.y >= LAKE_Z and shore_m(at) < REACH_M


# --- The land --------------------------------------------------------------------

## The road that goes over the bridge: its two ends.
static func bridge_road() -> PackedVector2Array:
	return PackedVector2Array([Vector2(-38.0, 2.0), Vector2(-70.0, 28.0)])


## The bridge's middle: where the road meets the river's middle line.
static func bridge_at() -> Vector2:
	if _bridge == Vector2.INF:
		_bridge = _find_bridge()
	return _bridge


static func _find_bridge() -> Vector2:
	var road: PackedVector2Array = bridge_road()
	var line: Array[Vector3] = line_points()
	for i: int in line.size() - 1:
		var hit: Variant = Geometry2D.segment_intersects_segment(road[0], road[1], Vector2(line[i].x, line[i].y), Vector2(line[i + 1].x, line[i + 1].y))
		if hit != null:
			return hit
	return Vector2.INF


## Whether a point is on the bridge between its walls, or up to `over_m` past them.
static func on_bridge(at: Vector2, over_m: float = 0.0) -> bool:
	if not Terrain.river_cut:
		return false
	var road: PackedVector2Array = bridge_road()
	var way: Vector2 = (road[1] - road[0]).normalized()
	var from: Vector2 = at - bridge_at()
	return absf(from.cross(way)) < BRIDGE_WALL_M + over_m and absf(from.dot(way)) < BRIDGE_WALL_LONG_M * 0.5


## The two walls along the bridge's sides: their middles, along the road's way.
static func bridge_walls() -> PackedVector2Array:
	var road: PackedVector2Array = bridge_road()
	var side: Vector2 = (road[1] - road[0]).normalized().orthogonal() * BRIDGE_WALL_M
	return PackedVector2Array([bridge_at() + side, bridge_at() - side])


## Points along both walls, closer together than they are thick.
static func bridge_wall_points() -> PackedVector2Array:
	var road: PackedVector2Array = bridge_road()
	var way: Vector2 = (road[1] - road[0]).normalized()
	var out := PackedVector2Array()
	for middle: Vector2 in bridge_walls():
		for step: int in range(-12, 13):
			out.append(middle + way * (step * BRIDGE_WALL_LONG_M / 24.0))
	return out


## `land` with the river cut into it, at a point in whole meters.
static func cut(x: int, z: int, land: float) -> float:
	var slot: int = _slot(x, z)
	if slot < 0:
		return land
	var shore: float = _shore[slot]
	if shore >= REACH_M:
		return land
	var level: float = _level[slot]
	var out: float = land
	if shore <= 0.0:
		out = level - _depth[slot] * minf(-shore / SHELF_M, 1.0)
	else:
		var bank: float = level + LIP_SLOPE * minf(shore, LIP_M) + BANK_SLOPE * maxf(shore - LIP_M, 0.0)
		var levee: float = minf(level + LEVEE_LIFT_M, bank)
		if land < levee:
			out = lerpf(levee, land, Terrain._ease(clampf((shore - LEVEE_FLAT_M) / (LEVEE_M - LEVEE_FLAT_M), 0.0, 1.0)))
		else:
			out = minf(land, bank)
	# The bridge: the land under the road stays, and humps a little.
	var road: PackedVector2Array = bridge_road()
	var way: Vector2 = (road[1] - road[0]).normalized()
	var from_road: Vector2 = Vector2(x, z) - road[0]
	var side: float = absf(from_road.cross(way))
	if side >= BRIDGE_CUT_M:
		return out
	var middle: float = (bridge_at() - road[0]).dot(way)
	var hump: float = BRIDGE_HUMP_M * (1.0 - Terrain._ease(clampf(absf(from_road.dot(way) - middle) / BRIDGE_HUMP_LONG_M, 0.0, 1.0)))
	return lerpf(land + hump, out, clampf((side - BRIDGE_UNCUT_M) / (BRIDGE_CUT_M - BRIDGE_UNCUT_M), 0.0, 1.0))


# --- The water ---------------------------------------------------------------------

## How deep the river is at a point; 0 on dry land.
static func depth_m(at: Vector2) -> float:
	if shore_m(at) >= 0.0:
		return 0.0
	var none: Dictionary[Vector2i, int] = {}
	return maxf(level_m(at) - Terrain.height(at, none, true), 0.0)


## How many of the Ford's squares the area is wide and long.
static func _deep_size() -> Vector2i:
	return Vector2i((Vector2(AREA.size) / Ford.BLOCK_M).round())


## The 0.5 m squares of deep water, as Ford's blocks: a square stands where its middle
## or a corner is deep.
static func _deep_grid() -> PackedByteArray:
	if _deep.is_empty():
		var wide: Vector2i = _deep_size()
		var corners := PackedByteArray()
		corners.resize((wide.x + 1) * (wide.y + 1))
		var out := PackedByteArray()
		out.resize(wide.x * wide.y)
		for z: int in wide.y:
			for x: int in wide.x:
				var at: Vector2 = Vector2(AREA.position) + Vector2(x, z) * Ford.BLOCK_M
				if shore_m(at) > 2.0:
					continue
				if depth_m(at) >= Terrain.WASH_BLOCK_M:
					corners[z * (wide.x + 1) + x] = 1
				if depth_m(at + Vector2.ONE * Ford.BLOCK_M * 0.5) >= Terrain.WASH_BLOCK_M:
					out[z * wide.x + x] = 1
		for z: int in wide.y:
			for x: int in wide.x:
				var slot: int = z * (wide.x + 1) + x
				if corners[slot] + corners[slot + 1] + corners[slot + wide.x + 1] + corners[slot + wide.x + 2] > 0:
					out[z * wide.x + x] = 1
		_deep = out
	return _deep


## The deep water as rows of squares along x, one box to a run. Worked out once, as a
## rover by the river asks every tick: callers must not change it.
static func blocks() -> Array[Rect2]:
	if not Terrain.river_cut:
		return []
	if not _blocks.is_empty():
		return _blocks
	var grid: PackedByteArray = _deep_grid()
	var wide: Vector2i = _deep_size()
	var out: Array[Rect2] = []
	for z: int in wide.y:
		var from: int = -1
		for x: int in wide.x + 1:
			var full: bool = x < wide.x and grid[z * wide.x + x] == 1
			if full and from < 0:
				from = x
			elif not full and from >= 0:
				out.append(Rect2(Vector2(AREA.position) + Vector2(from, z) * Ford.BLOCK_M, Vector2(x - from, 1) * Ford.BLOCK_M))
				from = -1
	_blocks = out
	return out


## How far a point is from the river's deep water, up to 3 m: 0 in it, INF past that.
static func gap_m(at: Vector2) -> float:
	if shore_m(at) > 3.0:
		return INF
	var grid: PackedByteArray = _deep_grid()
	var wide: Vector2i = _deep_size()
	var local: Vector2 = (at - Vector2(AREA.position)) / Ford.BLOCK_M
	var middle := Vector2i(local.floor())
	var best: float = INF
	for z: int in range(maxi(middle.y - 6, 0), mini(middle.y + 7, wide.y)):
		for x: int in range(maxi(middle.x - 6, 0), mini(middle.x + 7, wide.x)):
			if grid[z * wide.x + x] == 1:
				best = minf(best, local.distance_squared_to(local.clamp(Vector2(x, z), Vector2(x + 1, z + 1))))
	return INF if best == INF else sqrt(best) * Ford.BLOCK_M


## Whether a cell of the land is in or by the river.
static func is_near(cell: Vector2i) -> bool:
	return cap(cell) == 0


## How many steps deep the ground of a cell may be dug: none in or by the river, one
## in the cells beside those, and so on, so no pit's side is a cliff over the bed.
static func cap(cell: Vector2i) -> int:
	if not Terrain.river_cut:
		return Terrain.MAX_DIG_STEPS
	if not _caps_ready:
		_build_caps()
	return _caps.get(cell, Terrain.MAX_DIG_STEPS)


static func _build_caps() -> void:
	var caps: Dictionary[Vector2i, int] = {}
	var edge: Array[Vector2i] = []
	var first: Vector2i = Terrain.cell_at(Vector2(AREA.position))
	var last: Vector2i = Terrain.cell_at(Vector2(AREA.end - Vector2i.ONE))
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var cell := Vector2i(x, z)
			for corner: int in 9:
				@warning_ignore("integer_division")
				var point: Vector2i = cell * Terrain.CELL_M + Vector2i(corner % 3, corner / 3)
				var slot: int = _slot(point.x, point.y)
				if slot >= 0 and (_shore[slot] < NEAR_M or (_shore[slot] < REACH_M and _rise(point) > DIG_SLOPE)):
					caps[cell] = 0
					edge.append(cell)
					break
	for steps: int in range(1, Terrain.MAX_DIG_STEPS):
		var next: Array[Vector2i] = []
		for cell: Vector2i in edge:
			for neighbor: Vector2i in Terrain.neighbors(cell):
				if not caps.has(neighbor):
					caps[neighbor] = steps
					next.append(neighbor)
		edge = next
	_caps = caps
	_caps_ready = true


## How much the bare land rises over a meter from a point.
static func _rise(point: Vector2i) -> float:
	var here: float = Terrain.natural(point)
	return Vector2(Terrain.natural(point + Vector2i.RIGHT) - here, Terrain.natural(point + Vector2i.DOWN) - here).length()


# --- The node ----------------------------------------------------------------------

## From the highest foot to the middle of the bench top.
const BENCH_TOP_M: float = 0.92

var _bench: MeshInstance3D
var _feet: Array[MeshInstance3D] = []


func _build_bench() -> void:
	_bench = RoundKit.node(self, "RodBench", "rod_bench", RiverLook.rod_bench)
	for x: float in [-0.55, 0.55]:
		for z: float in [-0.22, 0.22]:
			_feet.append(RoundKit.node(_bench, "Leg", "rod_leg", func(kit: RoundKit) -> void:
				kit.can(0.075, 0.11, 1.0, RiverLook.MINT, Vector3.ZERO, Vector3.ZERO, 10), Vector3(x, 0, z)))
	ClaimPatch.solid(_bench, Vector3(Fishing.BENCH_SIZE.x, BENCH_TOP_M + 0.06, Fishing.BENCH_SIZE.y), Vector3(0, -BENCH_TOP_M, 0))
	_seat_bench()
	GameState.terrain_changed.connect(_seat_bench)
	GameState.farm_loaded.connect(_seat_bench)


## Keep the top level and seat each foot on the actual bank, including older digs.
func _seat_bench() -> void:
	var high: float = -INF
	for foot: MeshInstance3D in _feet:
		var at: Vector2 = Fishing.BENCH + Vector2(foot.position.x, foot.position.z)
		foot.position.y = Terrain.height(at, GameState.dug) - 0.08
		high = maxf(high, foot.position.y)
	_bench.position = Vector3(Fishing.BENCH.x, high + BENCH_TOP_M, Fishing.BENCH.y)
	for foot: MeshInstance3D in _feet:
		foot.scale.y = _bench.position.y - foot.position.y
		foot.position.y -= _bench.position.y


func _ready() -> void:
	if not Terrain.river_cut:
		return
	RiverLook.add_water(self)
	RiverLook.add_plants(self)
	var rack := RiverLook.fishing_gear("rack")
	rack.name = "SparePoles"
	rack.position = ClaimPatch.ground(Fishing.RACK)
	rack.basis = ClaimPatch.lean(Fishing.RACK, 0.4) * Basis(Vector3.UP, -PI * 0.5)
	add_child(rack)
	_build_bench()
	add_child(RiverLeaper.new())
	for middle: Vector2 in bridge_walls():
		_add_wall(middle)
	for box: Rect2 in blocks():
		_add_block(box)


## One wall of the bridge: the model, and boxes that climb with the road.
## The model has a material for each stone's colour. Painted into the corners, a wall costs one draw.
static func _wall_mesh() -> Mesh:
	var model: Mesh = RiverLook.mesh_of(BRIDGE_WALL_MODEL)
	if model == null:
		return null
	var corners := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var faces := PackedInt32Array()
	for i: int in model.get_surface_count():
		var arrays: Array = model.surface_get_arrays(i)
		var first: int = corners.size()
		corners.append_array(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		normals.append_array(arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		var paint := PackedColorArray()
		paint.resize(corners.size() - first)
		paint.fill((model.surface_get_material(i) as BaseMaterial3D).albedo_color)
		colors.append_array(paint)
		for corner: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
			faces.append(first + corner)
	var made: Array = []
	made.resize(Mesh.ARRAY_MAX)
	made[Mesh.ARRAY_VERTEX] = corners
	made[Mesh.ARRAY_NORMAL] = normals
	made[Mesh.ARRAY_COLOR] = colors
	made[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
	mesh.surface_set_material(0, VoxelRock.material())
	return mesh


func _add_wall(middle: Vector2) -> void:
	var road: PackedVector2Array = bridge_road()
	var way: Vector2 = (road[1] - road[0]).normalized()
	var along := Vector3(way.x, 0.0, way.y)
	var body := StaticBody3D.new()
	body.name = "BridgeWall"
	body.collision_layer = Ford.LAYER_WORLD
	body.collision_mask = 0
	body.transform = Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), Vector3(middle.x, BRIDGE_WALL_FOOT_Y, middle.y))
	var part_m: float = BRIDGE_WALL_LONG_M / BRIDGE_WALL_PARTS
	for part: int in BRIDGE_WALL_PARTS:
		var road_y: float = lerpf(BRIDGE_WALL_ROAD_Y.x, BRIDGE_WALL_ROAD_Y.y, (part + 0.5) / BRIDGE_WALL_PARTS)
		var shape := BoxShape3D.new()
		shape.size = Vector3(part_m, road_y + BRIDGE_WALL_OVER_M - BRIDGE_WALL_FOOT_Y, BRIDGE_WALL_THICK_M)
		var hull := CollisionShape3D.new()
		hull.shape = shape
		hull.position = Vector3((part + 0.5) * part_m - BRIDGE_WALL_LONG_M * 0.5, shape.size.y * 0.5, 0.0)
		body.add_child(hull)
	var drawing := MeshInstance3D.new()
	drawing.mesh = _wall_mesh()
	drawing.scale = Vector3.ONE * RiverLook.WALL_VOXEL_M
	drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(drawing)
	add_child(body, true)


func _add_block(box: Rect2) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(box.size.x, Ford.BLOCK_BELOW_M + Ford.BLOCK_ABOVE_M, box.size.y)
	var body := StaticBody3D.new()
	body.name = "Deep"
	body.collision_layer = Ford.LAYER_WORLD
	body.collision_mask = 0
	var hull := CollisionShape3D.new()
	hull.shape = shape
	body.add_child(hull)
	var middle: Vector2 = box.get_center()
	body.position = Vector3(middle.x, level_m(middle) + (Ford.BLOCK_ABOVE_M - Ford.BLOCK_BELOW_M) * 0.5, middle.y)
	add_child(body, true)
