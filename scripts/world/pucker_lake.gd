class_name PuckerLake
extends Node3D
## Slice 480: the still, clear bowl in the north-east ground. [PLACEHOLDER]

const CENTER := Vector2(92.0, -92.0)
const RADII := Vector2(11.0, 8.0)
const DEPTH_M: float = 2.4
const WATER_LEVEL_M: float = 0.0
const SHELF_M: float = 1.5
const REACH_M: float = 6.0
const CLEAR_M: float = 6.0
const GROOVE_HALF_M: float = 0.6
const PAD_SOUTH := Rect2(88.0, -77.0, 5.0, 5.0)
const PAD_WEST := Rect2(77.0, -96.0, 4.0, 3.0)
const GROOVE_WEST_A := Vector2(75.0, -92.2)
const GROOVE_WEST_B := Vector2(82.0, -92.1)
const GROOVE_NORTH_A := Vector2(92.2, -77.5)
const GROOVE_NORTH_B := Vector2(92.1, -84.0)
const GROOVE_EAST_A := Vector2(109.0, -92.0)
const GROOVE_EAST_B := Vector2(101.5, -91.8)
const LIP_Z: float = -1.0
const DIG_REFUSAL: String = "Leave the pucker's shore clear."

static func _norm(at: Vector2) -> float:
	var local := at - CENTER
	return Vector2(local.x / RADII.x, local.y / RADII.y).length()


static func depth_m(at: Vector2) -> float:
	if not Terrain.pucker_cut:
		return 0.0
	if absf(at.x - CENTER.x) > RADII.x or absf(at.y - CENTER.y) > RADII.y:
		return 0.0
	var n: float = _norm(at)
	if n >= 1.0:
		return 0.0
	return DEPTH_M * (1.0 - n * n)


static func groove_depth_m(at: Vector2) -> float:
	var along: float = INF
	for pair: PackedVector2Array in [PackedVector2Array([GROOVE_WEST_A, GROOVE_WEST_B]), PackedVector2Array([GROOVE_NORTH_A, GROOVE_NORTH_B]), PackedVector2Array([GROOVE_EAST_A, GROOVE_EAST_B])]:
		var a: Vector2 = pair[0]
		var b: Vector2 = pair[1]
		var way: Vector2 = b - a
		var t: float = clampf((at - a).dot(way) / way.length_squared(), 0.0, 1.0)
		var point: Vector2 = a + way * t
		var local_depth: float = 0.2 * sin(PI * t) * clampf(1.0 - absf(at.distance_to(point)) / GROOVE_HALF_M, 0.0, 1.0)
		along = minf(along, local_depth)
	return along if along < INF else 0.0


static func shore_m(at: Vector2) -> float:
	if not Terrain.pucker_cut:
		return INF
	if absf(at.x - CENTER.x) > RADII.x + REACH_M or absf(at.y - CENTER.y) > RADII.y + REACH_M:
		return INF
	return (_norm(at) - 1.0) * minf(RADII.x, RADII.y)


static func groove_gap_m(at: Vector2) -> float:
	return minf(_segment_gap(at, GROOVE_WEST_A, GROOVE_WEST_B), minf(_segment_gap(at, GROOVE_NORTH_A, GROOVE_NORTH_B), _segment_gap(at, GROOVE_EAST_A, GROOVE_EAST_B)))


static func _segment_gap(at: Vector2, a: Vector2, b: Vector2) -> float:
	var way: Vector2 = b - a
	return at.distance_to(a + way * clampf((at - a).dot(way) / way.length_squared(), 0.0, 1.0))


static func in_groove(at: Vector2, margin: float = 0.0) -> bool:
	return groove_gap_m(at) <= GROOVE_HALF_M + margin


static func blocks_walk(at: Vector2) -> bool:
	return depth_m(at) > 0.5


static func level_m(at: Vector2) -> float:
	return WATER_LEVEL_M if depth_m(at) > 0.0 else -INF


static func in_pad(at: Vector2) -> bool:
	return PAD_SOUTH.has_point(at) or PAD_WEST.has_point(at)


static func reserved(at: Vector2, margin: float = 0.0) -> bool:
	if not Terrain.pucker_cut:
		return false
	return shore_m(at) <= margin or in_groove(at, margin) or _in_grown_rect(at, PAD_SOUTH, margin) or _in_grown_rect(at, PAD_WEST, margin)


static func _in_grown_rect(at: Vector2, rect: Rect2, margin: float) -> bool:
	return at.x >= rect.position.x - margin and at.x <= rect.end.x + margin and at.y >= rect.position.y - margin and at.y <= rect.end.y + margin


static func is_near(cell: Vector2i) -> bool:
	if not Terrain.pucker_cut:
		return false
	var low := Vector2(cell * Terrain.CELL_M)
	for x: int in Terrain.CELL_M + 1:
		for z: int in Terrain.CELL_M + 1:
			if reserved(low + Vector2(x, z), 0.0):
				return true
	return false


static func cut(x: int, z: int, land: float) -> float:
	if not Terrain.pucker_cut:
		return land
	var at := Vector2(x, z)
	var shore: float = shore_m(at)
	if shore == INF or shore >= REACH_M:
		return land
	if shore < 0.0:
		return minf(land, WATER_LEVEL_M - depth_m(at))
	var t: float = clampf(shore / SHELF_M, 0.0, 1.0)
	var cut_m: float = lerpf(-0.05, land, Terrain._ease(t))
	var lip: float = 0.12 * (1.0 - Terrain._ease(clampf((shore - SHELF_M) / (REACH_M - SHELF_M), 0.0, 1.0)))
	cut_m = minf(land, cut_m + lip)
	# A broad gentle beach to the south; a low stone lip to the north.
	if at.y > CENTER.y + RADII.y * 0.55:
		cut_m = lerpf(land, cut_m, 0.68)
	if in_groove(at):
		cut_m = minf(cut_m, land - groove_depth_m(at))
	return cut_m


static func gap_m(at: Vector2) -> float:
	var gap: float = INF
	for box: Rect2 in blocks():
		gap = minf(gap, at.distance_to(at.clamp(box.position, box.end)))
	return gap


static func blocks() -> Array[Rect2]:
	if not Terrain.pucker_cut:
		return []
	var out: Array[Rect2] = []
	var block_m: float = Ford.BLOCK_M
	var left: int = floori((CENTER.x - RADII.x) / block_m)
	var right: int = ceili((CENTER.x + RADII.x) / block_m)
	var top: int = floori((CENTER.y - RADII.y) / block_m)
	var bottom: int = ceili((CENTER.y + RADII.y) / block_m)
	for z: int in range(top, bottom):
		for x: int in range(left, right):
			var at := Vector2((float(x) + 0.5) * block_m, (float(z) + 0.5) * block_m)
			if depth_m(at) > 0.5:
				out.append(Rect2(Vector2(x, z) * block_m, Vector2.ONE * block_m))
	return out


func _ready() -> void:
	RiverLook.add_pucker_water(self, RiverLook.soft())
	for box: Rect2 in blocks():
		var shape := BoxShape3D.new()
		shape.size = Vector3(box.size.x, Ford.BLOCK_BELOW_M + Ford.BLOCK_ABOVE_M, box.size.y)
		var body := StaticBody3D.new()
		body.name = "PuckerDeep"
		body.collision_layer = Ford.LAYER_WORLD
		body.collision_mask = 0
		var hull := CollisionShape3D.new()
		hull.shape = shape
		body.add_child(hull)
		var middle: Vector2 = box.get_center()
		body.position = Vector3(middle.x, WATER_LEVEL_M + (Ford.BLOCK_ABOVE_M - Ford.BLOCK_BELOW_M) * 0.5, middle.y)
		add_child(body, true)
