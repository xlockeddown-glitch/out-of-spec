class_name FarmBoulders
extends RefCounted
## Scene names stay stable across seeds and saves. Boxes store x, z and half sizes.

const ROCKS: Dictionary[StringName, Vector4] = {
	&"RockA": Vector4(-17, -10, 2.5, 2),
	&"RockB": Vector4(-9, -17, 2, 2.5),
	&"RockC": Vector4(27, 3, 2, 2),
	&"RockD": Vector4(5, -16, 1.5, 1.5),
}
## [PLACEHOLDER] Sampling range, salts and clearance distances.
const RADIUS_M: int = 30
const MIN_AXIS_M: int = 18
const ATTEMPTS: int = 40
## Slice 389: how many more draws a boulder gets that must leave the river pump's ground.
const PUMP_ATTEMPTS: int = 4000
const SALT_X: int = 3181
const SALT_Z: int = 3182
const MARGIN_M: float = 2.5
const APART_M: float = 8.0
const POST_M: float = 3.0
const BRANCH_CLEAR_M: float = 1.0

static var _layouts: Dictionary[int, Dictionary] = {}


static func reset() -> void:
	_layouts.clear()


static func half_size(id: StringName) -> Vector2:
	var box: Vector4 = ROCKS[id]
	return Vector2(box.z, box.w)


static func position_of(id: StringName, world_seed: int = GameState.world_seed) -> Vector2:
	return layout(world_seed)[id]


static func layout(world_seed: int) -> Dictionary[StringName, Vector2]:
	if _layouts.has(world_seed):
		return _layouts[world_seed]
	var result: Dictionary[StringName, Vector2] = {}
	for id: StringName in ROCKS:
		var box: Vector4 = ROCKS[id]
		result[id] = Vector2(box.x, box.y)
	if world_seed != 0:
		_place(world_seed, result)
	result.make_read_only()
	_layouts[world_seed] = result
	return result


static func _place(world_seed: int, result: Dictionary[StringName, Vector2]) -> void:
	var boxes: Array[Vector4] = BiomeData.first_spots(0)
	for box: Vector4 in ROCKS.values():
		boxes.erase(box)
	var posts: Array[Vector2] = []
	for sign_data: Dictionary in ExitSignposts.signs():
		posts.append(sign_data["at"])
	for biome: StringName in BiomeData.ids():
		posts.append_array(RoadLamps.spots(biome))

	var slot: int = 0
	for id: StringName in ROCKS:
		for attempt: int in ATTEMPTS:
			var at: Vector2 = _draw(world_seed, slot, attempt)
			if _in_range(at) and _clear(at, id, result, boxes, posts):
				result[id] = at
				break
		slot += 1
	# Slice 389: the river pump came later, so only a boulder on its ground is drawn again.
	# Every other one stays where it is on the farms already saved.
	slot = 0
	for id: StringName in ROCKS:
		var reach: float = half_size(id).length()
		if near_pump(result[id], id) or DrawnPaths.on_drawn_path(result[id], reach):
			for attempt: int in range(ATTEMPTS, ATTEMPTS + PUMP_ATTEMPTS):
				var at: Vector2 = _draw(world_seed, slot, attempt)
				if _in_range(at) and not near_pump(at, id) and not DrawnPaths.on_drawn_path(at, reach) and _clear(at, id, result, boxes, posts):
					result[id] = at
					break
		slot += 1


static func _draw(world_seed: int, slot: int, attempt: int) -> Vector2:
	const WIDTH: int = RADIUS_M * 2 + 1
	return Vector2(
		SurfaceScatter.cell_hash(world_seed, slot, attempt, SALT_X) % WIDTH - RADIUS_M,
		SurfaceScatter.cell_hash(world_seed, slot, attempt, SALT_Z) % WIDTH - RADIUS_M)


static func _in_range(at: Vector2) -> bool:
	return at.length() <= RADIUS_M and maxf(absf(at.x), absf(at.y)) >= MIN_AXIS_M


## Whether a boulder at `at` stands on the river pump's or the plant's ground, or too near
## to drive between.
static func near_pump(at: Vector2, id: StringName) -> bool:
	var padded: Vector2 = half_size(id) + Vector2.ONE * MARGIN_M
	for foot: Rect2 in RiverPumpSite.footprints():
		if Rect2(at - padded, padded * 2.0).intersects(foot):
			return true
	return false


static func _clear(at: Vector2, id: StringName, result: Dictionary[StringName, Vector2],
		boxes: Array[Vector4], posts: Array[Vector2]) -> bool:
	var half: Vector2 = half_size(id)
	var reach: float = maxf(half.x, half.y)
	if BiomeData.segment_gap(at, Vector2.ZERO, Terrain.RELAY) < Terrain.ROAD_LEVEL_M + reach:
		return false
	var padded: Vector2 = half + Vector2.ONE * MARGIN_M
	# Later slots still hold their fallback positions.
	for other: StringName in result:
		if other == id:
			continue
		var gap: Vector2 = (at - result[other]).abs()
		var limit: Vector2 = padded + half_size(other)
		if gap.length() < APART_M or (gap.x <= limit.x and gap.y <= limit.y):
			return false
	for box: Vector4 in boxes:
		if absf(at.x - box.x) <= padded.x + box.z and absf(at.y - box.y) <= padded.y + box.w:
			return false
	for post: Vector2 in posts:
		if at.distance_to(post) <= POST_M:
			return false
	if BiomeData.on_road(at) or BiomeData.branch_gap(at) < BigScatter.BRANCH_HALF_M + BRANCH_CLEAR_M + reach:
		return false
	# Off the plazas (slice 335).
	if StationPlazas.near(at, reach):
		return false
	var first: Vector2i = Terrain.cell_at(at - half)
	var last: Vector2i = Terrain.cell_at(at + half)
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			var cell := Vector2i(x, z)
			# Road cells include on_road at the cell centre plus half a cell.
			if BiomeData.is_road_cell(cell) or BiomeMarkers.is_blocked_cell(cell):
				return false
	return BiomeData.pad_spread_m(at) <= BiomeData.PAD_SPREAD_MAX_M

## Slice 318: push an old saved pose out of a seeded boulder (seed 0 keeps the authored rocks).
static func clear_of_rocks(at: Vector2, world_seed: int) -> Vector2:
	if world_seed == 0:
		return at
	var laid: Dictionary[StringName, Vector2] = layout(world_seed)
	for id: StringName in laid:
		var half: Vector2 = half_size(id) + Vector2.ONE
		var d: Vector2 = at - laid[id]
		if absf(d.x) >= half.x or absf(d.y) >= half.y:
			continue
		if half.x - absf(d.x) < half.y - absf(d.y):
			return Vector2(laid[id].x + signf(d.x if d.x != 0.0 else 1.0) * (half.x + 0.5), at.y)
		return Vector2(at.x, laid[id].y + signf(d.y if d.y != 0.0 else 1.0) * (half.y + 0.5))
	return at
