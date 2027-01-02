class_name SurfaceScatter
extends Node3D
## Seeded, fixed decoration over natural ground. The layout never reads live farm state.

const CELL_M: int = 4
const CHUNK_M: int = 32
const VISIBLE_M: float = 90.0
const FADE_M: float = 12.0
const BLEND_M: float = 10.0
const OUTER_RING_M: float = 80.0 # Section 4 outer ring, measured by Chebyshev distance.
const OPEN_BAND_M: float = 5.0 # [ASSUMPTION] Half the ~10 m blend band.
const RING_FADE_M: float = 100.0
const RELAY_CLEAR_M: float = 10.0
const ENTRANCE_CLEAR_M: float = 4.0
# [PLACEHOLDER] Freeze the original Basalt strip and marker exclusions for the small layout.
const SMALL_BASALT_LANE := {
	"id": "rover_lane", "points": [Vector2(28, -20), Vector2(38, -26), Vector2(48, -32), Vector2(58, -38)],
	"half_m": 3.0,
}
const CHANCE: Array[int] = [0, 6, 18, 36, 60, 90]
const CLUSTER: Array[int] = [0, 1, 2, 3, 3, 4]

const _MASK: int = 0xffffffff
const _PARTS: int = 16
const _TURN_STEPS: int = 64
const _SCALES: Array[int] = [12, 14, 16, 18]
# Sine in 1/1024 parts, rounded up, for the 17 steps in a quarter turn.
const _QUARTER_SINE: Array[int] = [0, 101, 200, 298, 392, 483, 569, 650, 725, 792, 852, 904, 947, 980, 1005, 1020, 1024]
const _BLEND_STEPS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
const _DIAGONAL_STEPS: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]

enum Shape { BOX, PRISM, CYLINDER }

## Recipes are shape, size in sixteenths of a metre (x, height, z), and tint.
const SMALL: Dictionary[StringName, Array] = {
	&"cable_run": [Shape.BOX, Vector3i(20, 2, 3), Color(0.24, 0.23, 0.21)],
	&"survey_stake": [Shape.CYLINDER, Vector3i(3, 12, 3), Color(0.84, 0.62, 0.22)],
	&"instrument_case": [Shape.BOX, Vector3i(9, 5, 6), Color(0.34, 0.41, 0.43)],
	&"low_fence": [Shape.BOX, Vector3i(18, 6, 2), Color(0.48, 0.38, 0.29)],
	&"scrub": [Shape.CYLINDER, Vector3i(10, 7, 10), Color(0.39, 0.42, 0.23)],
	&"dig_spoil": [Shape.PRISM, Vector3i(15, 4, 11), Color(0.54, 0.34, 0.23)],
	&"glass_shard": [Shape.PRISM, Vector3i(5, 8, 4), Color(0.27, 0.30, 0.34)],
	&"ice_chip": [Shape.PRISM, Vector3i(8, 4, 5), Color(0.62, 0.84, 0.93)],
	&"scrap": [Shape.BOX, Vector3i(11, 3, 8), Color(0.57, 0.32, 0.24)],
}

static var _big_table_ready: bool = false
static var _big_table_seed: int = 0
static var _big_cells: Dictionary[Vector2i, PackedInt32Array] = {}
static var _big_footprints: Array[Array] = []
static var _lane_table: Dictionary[Vector2i, bool] = {}
static var _lab_quarter_clear: Dictionary[Vector2i, bool] = {}
static var _frost_clear: Dictionary[Vector2i, bool] = {}
static var _frost_seed: int
static var _static_clear: Dictionary[Vector2i, bool] = {}
static var _drive_clear: Dictionary[Vector2i, bool] = {}
static var _layout_clear: Dictionary[Vector2i, bool] = {}
static var _layout_seed: int = 0
static var _delta: Dictionary[Vector2i, bool] = {}
static var _delta_seed: int = 0
static var _delta_ready: bool = false
static var _weights_by_biome: Dictionary[StringName, Dictionary] = {}
## props() for the latest seed only, forgotten with the masks it is worked out from.
static var _kept: Array[Dictionary] = []
static var _kept_seed: int = 0
static var _kept_ready: bool = false

var _meshes: Dictionary[StringName, Mesh] = {}
var _props_at: Dictionary[Vector2i, PackedInt32Array] = {}
var _transforms: Array[Transform3D] = []
var _groups: Dictionary[Vector3i, PackedInt32Array] = {}
var _drawings: Dictionary[Vector3i, MultiMesh] = {}
var _prop_groups: Array[Vector3i] = []
var _hidden: Dictionary[int, bool] = {}
var _landmark_hidden: Dictionary[int, bool] = {}
var _built_seed: int
var _lane_cells: Dictionary[Vector2i, bool] = {}
var big: BigScatter


static func is_small(kind: StringName) -> bool:
	return SMALL.has(kind)


static func cell_hash(world_seed: int, cx: int, cz: int, salt: int) -> int:
	var mixed: int = ((world_seed & _MASK) ^ _mix((world_seed >> 32) & _MASK)) & _MASK
	mixed ^= (cx * 0x9e3779b1) & _MASK
	mixed ^= (cz * 0x85ebca77) & _MASK
	mixed ^= (salt * 0xc2b2ae3d) & _MASK
	return _mix(mixed)


static func _mix(value: int) -> int:
	value = ((value ^ (value >> 16)) * 0x45d9f3b) & _MASK
	value = ((value ^ (value >> 16)) * 0x45d9f3b) & _MASK
	return (value ^ (value >> 16)) & _MASK


static func grade_for(at: Vector2) -> int:
	return _grade_for(at, _biome_at(at))


static func _biome_at(at: Vector2) -> StringName:
	if maxf(absf(at.x), absf(at.y)) > Terrain.HALF_M:
		return &""
	return BiomeData.biome_at(at)


static func _grade_for(at: Vector2, biome: StringName) -> int:
	if biome == BiomeData.FARM or biome == &"":
		return 0
	var density: Dictionary = BiomeData.density(biome)
	var grade: int = DensityData.grade_at(density, at)
	if grade == 0:
		return 0
	var neighbours: Array[StringName] = []
	var blends: bool = false
	for direction: Vector2 in _BLEND_STEPS:
		var other: StringName = _biome_at(at + direction * (BLEND_M * 0.5))
		neighbours.append(other)
		blends = blends or (other != biome and other != BiomeData.FARM and other != &"")
	if blends:
		grade = _blended_grade(at, grade, neighbours)
	if maxf(absf(at.x), absf(at.y)) > RING_FADE_M and not DensityData.in_pocket_or_clearing(density, at):
		grade = maxi(1, grade - 1)
	if in_open_band(at, biome):
		grade = mini(grade, 1)
	return grade


static func in_open_band(at: Vector2, biome: StringName) -> bool:
	var radius: float = maxf(absf(at.x), absf(at.y))
	if radius <= OUTER_RING_M or radius > Terrain.HALF_M or biome == BiomeData.FARM or biome == &"":
		return false
	if DensityData.in_pocket_or_clearing(BiomeData.density(biome), at):
		return false
	for direction: Vector2 in _BLEND_STEPS:
		var other: StringName = _biome_at(at + direction * OPEN_BAND_M)
		if other != biome and other != BiomeData.FARM and other != &"":
			return true
	for direction: Vector2 in _DIAGONAL_STEPS:
		var other: StringName = _biome_at(at + direction.normalized() * OPEN_BAND_M)
		if other != biome and other != BiomeData.FARM and other != &"":
			return true
	return false


static func _blended_grade(at: Vector2, grade: int, neighbours: Array[StringName]) -> int:
	var total: int = grade
	var count: int = 1
	for i: int in neighbours.size():
		var id: StringName = neighbours[i]
		if id == BiomeData.FARM or id == &"":
			continue
		var sample: Vector2 = at + _BLEND_STEPS[i] * (BLEND_M * 0.5)
		var nearby: int = DensityData.grade_at(BiomeData.density(id), sample)
		if nearby > 0:
			total += nearby
			count += 1
	@warning_ignore("integer_division")
	return (total + (count >> 1)) / count


static func _floor_div(value: int, divisor: int) -> int:
	@warning_ignore("integer_division")
	return (value - posmod(value, divisor)) / divisor


static func reset() -> void:
	_lab_quarter_clear.clear()
	_frost_clear.clear()
	_static_clear.clear()
	_drive_clear.clear()
	_layout_clear.clear()
	_delta.clear()
	_delta_ready = false
	_weights_by_biome.clear()
	_anchor_ready = false
	forget_props()


## Drops every list worked out from the masks. EnvScatter.reset() asks for it too, as big props
## keep off its spots and road edges keep off big props.
static func forget_props() -> void:
	_kept = []
	_kept_ready = false
	BigScatter.reset()
	RoadEdges.reset()
	OuterFill.forget()
	FarmBorders.forget_layout()


## Small scatter clearance, including the Lab Quarter's visual dressing.
static func keep_clear(world_seed: int, use_drive_limit: bool = false) -> Dictionary[Vector2i, bool]:
	var blocked: Dictionary[Vector2i, bool] = shared_keep_clear(world_seed, use_drive_limit)
	blocked.merge(lab_quarter_blocked())
	# Not in the shared clearance: MapFillNear rolls in order there, so one more cell would move its other props.
	_mark_footprints(blocked, Fishing.landmark_footprints())
	return blocked


## The original fixed and seed-dependent clearance shared by small and big scatter.
static func shared_keep_clear(world_seed: int, use_drive_limit: bool) -> Dictionary[Vector2i, bool]:
	var fixed: Dictionary[Vector2i, bool] = _fixed_for_driving() if use_drive_limit else _fixed()
	var blocked: Dictionary[Vector2i, bool] = fixed.duplicate()
	blocked.merge(_layout_cells(world_seed))
	blocked.merge(_seed_delta(world_seed))
	blocked.merge(_frost_cells(world_seed))
	return blocked


static func _is_blocked(world_seed: int, cell: Vector2i) -> bool:
	return _fixed().has(cell) or _layout_cells(world_seed).has(cell) or _seed_delta(world_seed).has(cell) or _frost_cells(world_seed).has(cell)


## Seeded frost dressing reserves scatter space without affecting reference-block clearance.
static func _frost_cells(world_seed: int) -> Dictionary[Vector2i, bool]:
	if _frost_seed != world_seed or _frost_clear.is_empty():
		_frost_clear.clear()
		for foot: Rect2 in FrostDressing.rolled_footprints(world_seed).values():
			_mark_box(_frost_clear, foot.get_center(), foot.size * 0.5 + Vector2.ONE)
		_frost_seed = world_seed
	return _frost_clear


## Cells the Lab Quarter's pads and antennas reserve from small scatter only (BigScatter ignores them).
static func lab_quarter_blocked() -> Dictionary[Vector2i, bool]:
	if _lab_quarter_clear.is_empty():
		_mark_footprints(_lab_quarter_clear, LabQuarterDressing.landmark_footprints())
	return _lab_quarter_clear


static func _fixed() -> Dictionary[Vector2i, bool]:
	if _static_clear.is_empty():
		_build_fixed()
	return _static_clear


static func _fixed_for_driving() -> Dictionary[Vector2i, bool]:
	if _static_clear.is_empty():
		_build_fixed()
	return _drive_clear


## What stands by the seed's rock layout (rocks, plants, vents), kept for the latest seed
## only. Apart from `_static_clear`, whose full pass over the land is slow and seed-free.
static func _layout_cells(world_seed: int) -> Dictionary[Vector2i, bool]:
	if _layout_seed != world_seed or _layout_clear.is_empty():
		var blocked: Dictionary[Vector2i, bool] = {}
		for box: Vector4 in BiomeData.first_spots(world_seed):
			_mark_box(blocked, Vector2(box.x, box.y), Vector2(box.z, box.w) + Vector2.ONE)
		for plant: HillDressing.Placed in LandingDressing.plants(world_seed):
			_mark_box(blocked, Vector2(plant.at.x, plant.at.z), Vector2.ONE * plant.half_m())
		for vent: Vector2 in BasaltDressing.spots(world_seed):
			_mark_circle(blocked, vent, BasaltDressing.VENT_HALF_M + 1.0)
		_mark_hill_rocks(blocked, world_seed)
		_layout_clear = blocked
		_layout_seed = world_seed
	return _layout_clear


## Ore pockets and reference blocks, kept for the latest seed only.
static func _seed_delta(world_seed: int) -> Dictionary[Vector2i, bool]:
	if _delta_seed != world_seed or not _delta_ready:
		# Include blocks on ground that only packed big clutter can use.
		var fixed: Dictionary[Vector2i, bool] = _fixed_for_driving().duplicate()
		fixed.merge(_layout_cells(world_seed))
		# Preserve reference-block clearance from the original frost rock layout.
		for rock: Vector4 in FrostDressing.ROCKS:
			_mark_box(fixed, Vector2(rock.x, rock.y), Vector2.ONE * (rock.z + 1.0))
		var delta: Dictionary[Vector2i, bool] = {}
		for cell: Vector2i in OrePocket.cells(world_seed):
			delta[cell] = true
		var edge: int = _floor_div(Terrain.OLD_HALF_M, Terrain.CELL_M)
		for z: int in range(-edge, edge):
			for x: int in range(-edge, edge):
				var cell := Vector2i(x, z)
				if not fixed.has(cell) and not delta.has(cell) and not ReferenceBlock.at(world_seed, cell).is_empty():
					delta[cell] = true
		if world_seed != 0:
			var rocks: Dictionary[StringName, Vector2] = FarmBoulders.layout(world_seed)
			for id: StringName in rocks:
				# [PLACEHOLDER] Leave a metre around the drillable footprint.
				_mark_box(delta, rocks[id], FarmBoulders.half_size(id) + Vector2.ONE)
		_delta = delta
		_delta_seed = world_seed
		_delta_ready = true
	return _delta


## One pass fills both fixed sets: `_static_clear` treats ground past the plant slope as
## rough, `_drive_clear` only ground past the rover drive limit (a subset of it).
## Nothing here may read a world seed: the sets are built once (see `_layout_cells`).
static func _build_fixed() -> void:
	var truck_way: Dictionary[Vector2i, bool] = CoffeeTruck.lane_cells()  # slice 425
	var blocked: Dictionary[Vector2i, bool] = {}
	var plot: float = BiomeData.PLOT_HALF_M + BiomeData.PLOT_CLEAR_M
	_mark_box(blocked, Vector2.ZERO, Vector2.ONE * plot)
	_mark_circle(blocked, BiomeData.centre(BiomeData.FARM), BiomeData.reach(BiomeData.FARM))
	_mark_circle(blocked, Terrain.RELAY, RELAY_CLEAR_M)
	_mark_biomes(blocked)
	_mark_branches(blocked)
	_mark_dressings(blocked)
	var drive: Dictionary[Vector2i, bool] = blocked.duplicate()
	var edge: int = _floor_div(Terrain.HALF_M, Terrain.CELL_M)
	for z: int in range(-edge, edge):
		for x: int in range(-edge, edge):
			var cell := Vector2i(x, z)
			if blocked.has(cell):
				continue
			# Slice 334: a station plaza is kept clear of props like a road.
			# So are the river, its ford and the banks beside them, and the coffee truck's way.
			if truck_way.has(cell) or BiomeData.is_road_cell(cell) or BiomeData.is_plaza_cell(cell) or BiomeMarkers.is_blocked_cell(cell) or WestRiver.is_near(cell) or PuckerLake.clear_cell(cell):
				blocked[cell] = true
				drive[cell] = true
			elif _rough_ground(cell):
				blocked[cell] = true
				if _rough_ground(cell, Terrain.PAD_STEP_M):
					drive[cell] = true
	_static_clear = blocked
	_drive_clear = drive


static func _mark_biomes(blocked: Dictionary[Vector2i, bool]) -> void:
	for id: StringName in BiomeData.ids():
		_mark_box(blocked, BiomeData.marker(id), Vector2.ONE * (BiomeData.PAD_HALF_M + 2.0))
		for lane: Dictionary in small_lanes(id):
			var points: Array = lane["points"]
			for i: int in range(points.size() - 1):
				_mark_lane(blocked, points[i], points[i + 1], float(lane["half_m"]) + 1.0)
		for zone: StringName in BiomeData.zones(id):
			var entrance: Variant = BiomeData.entrance_at(id, zone)
			if entrance is Vector2:
				_mark_circle(blocked, entrance, ENTRANCE_CLEAR_M)
		for lamp: Vector2 in RoadLamps.spots(id):
			_mark_circle(blocked, lamp, 1.5)


## Small clutter keeps off the branch roads' strips and their lamps.
static func _mark_branches(blocked: Dictionary[Vector2i, bool]) -> void:
	for zone: StringName in BiomeData.branches():
		var points: Array = BiomeData.branches()[zone]
		if points.size() < 2:
			continue
		for i: int in range(points.size() - 1):
			_mark_lane(blocked, points[i], points[i + 1], BigScatter.BRANCH_HALF_M + 1.0)
		_mark_circle(blocked, points.back(), BigScatter.TURN_RADIUS_M + 1.0)
		for lamp: Vector2 in RoadLamps.spots(zone):
			_mark_circle(blocked, lamp, 1.5)


static func small_lanes(biome: StringName) -> Array[Dictionary]:
	if biome != &"basalt_ridge":
		return DensityData.lanes(BiomeData.density(biome))
	var lanes: Array[Dictionary] = []
	for lane: Dictionary in DensityData.lanes(BiomeData.density(biome)):
		lanes.append(SMALL_BASALT_LANE if lane["id"] == SMALL_BASALT_LANE["id"] else lane)
	return lanes


static func _mark_dressings(blocked: Dictionary[Vector2i, bool]) -> void:
	for feet: Dictionary in [FrostDressing.landmark_footprints(), LandingDressing.landmark_footprints(),
			BasaltDressing.landmark_footprints(SMALL_BASALT_LANE), FarmYard.landmark_footprints(),
			RelayArchLandmarks.landmark_footprints(), ColonyRuin.landmark_footprints(), MaybeShed.landmark_footprints(),
			ClaimPatch.landmark_footprints(), RiverPumpSite.landmark_footprints(), SurveyPins.landmark_footprints(), GroundfallCamp.landmark_footprints(), BShiftHatch.landmark_footprints(),
			QuietHouseDoor.landmark_footprints(), QuillShip.landmark_footprints(), BurrowEndDoor.landmark_footprints()]:
		_mark_footprints(blocked, feet)
	for box: Vector4 in LandingDressing.parts().values():
		_mark_box(blocked, Vector2(box.x, box.y), Vector2(box.z, box.w) + Vector2.ONE)
	for lamp: Vector2 in LandingDressing.light_spots():
		_mark_circle(blocked, lamp, LandingDressing.LIGHT_SIZE_M * 0.5 + 1.0)


## Only cells near an authored rock can pass HillDressing's rock-cell test.
static func _mark_hill_rocks(blocked: Dictionary[Vector2i, bool], world_seed: int) -> void:
	var margin: float = HillDressing.ROCK_MARGIN_M + Terrain.CELL_M * 0.5
	for rock: Vector2i in HillDressing.rocks(world_seed):
		var half: Vector2 = HillDressing.rock_half_m(rock, world_seed) + Vector2.ONE * margin
		var first: Vector2i = Terrain.cell_at(Vector2(rock) - half)
		var last: Vector2i = Terrain.cell_at(Vector2(rock) + half)
		for z: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				var cell := Vector2i(x, z)
				if not blocked.has(cell) and HillDressing.is_at_rock(cell, world_seed):
					blocked[cell] = true


static func _mark_footprints(blocked: Dictionary[Vector2i, bool], feet: Dictionary) -> void:
	for foot: Rect2 in feet.values():
		_mark_box(blocked, foot.get_center(), foot.size * 0.5 + Vector2.ONE)


static func _mark_box(blocked: Dictionary[Vector2i, bool], at: Vector2, half: Vector2) -> void:
	var first: Vector2i = Terrain.cell_at(at - half)
	var last: Vector2i = Terrain.cell_at(at + half)
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			blocked[Vector2i(x, z)] = true


static func _mark_circle(blocked: Dictionary[Vector2i, bool], at: Vector2, radius: float) -> void:
	var first: Vector2i = Terrain.cell_at(at - Vector2.ONE * radius)
	var last: Vector2i = Terrain.cell_at(at + Vector2.ONE * radius)
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var cell := Vector2i(x, z)
			var corner := Vector2(cell * Terrain.CELL_M)
			var closest: Vector2 = at.clamp(corner, corner + Vector2.ONE * Terrain.CELL_M)
			if at.distance_squared_to(closest) <= radius * radius:
				blocked[cell] = true


static func _mark_lane(blocked: Dictionary[Vector2i, bool], a: Vector2, b: Vector2, half: float) -> void:
	var first: Vector2i = Terrain.cell_at(a.min(b) - Vector2.ONE * half)
	var last: Vector2i = Terrain.cell_at(a.max(b) + Vector2.ONE * half)
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var cell := Vector2i(x, z)
			var middle: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
			if BiomeData.segment_gap(middle, a, b) < half:
				blocked[cell] = true


static func _rough_ground(cell: Vector2i, max_slope: float = HillDressing.SLOPE) -> bool:
	var corner: Vector2i = cell * Terrain.CELL_M
	# Check the 1 m samples over the 2 m cell. Central differences span 2 m,
	# so the threshold is expressed in squared 1/256 m height parts.
	var limit: float = max_slope * 2.0 * Terrain.HEIGHT_PARTS
	var limit_squared: int = ceili(limit * limit)
	for z: int in Terrain.CELL_M + 1:
		for x: int in Terrain.CELL_M + 1:
			var at: Vector2i = corner + Vector2i(x, z)
			var dx: int = int((Terrain.natural(at + Vector2i.RIGHT) - Terrain.natural(at + Vector2i.LEFT)) * Terrain.HEIGHT_PARTS)
			var dz: int = int((Terrain.natural(at + Vector2i.DOWN) - Terrain.natural(at + Vector2i.UP)) * Terrain.HEIGHT_PARTS)
			if dx * dx + dz * dz >= limit_squared or Terrain.is_deep(Vector2(at), true):
				return true
	return false


static func cell_props(world_seed: int, cx: int, cz: int,
		include_lab_quarter_clearance: bool = true) -> Array[Dictionary]:
	return _cell_props(world_seed, cx, cz, include_lab_quarter_clearance, Vector2i(cx, cz) == _basalt_anchor(world_seed))


## Slice 304: the Basalt Ridge has few free cells and one prop kind (glass shards), so about 11 %
## of seeds rolled none. On such a seed one cell, picked from the seed, keeps its roll-free prop
## so the ridge is never bare. Seeds whose ridge already has a prop are untouched.
const ANCHOR_SALT: int = 91
const ANCHOR_BIOME: StringName = &"basalt_ridge"
const NO_ANCHOR := Vector2i(1 << 30, 1 << 30)
static var _anchor_seed: int = 0
static var _anchor: Vector2i = NO_ANCHOR
static var _anchor_ready: bool = false


static func _basalt_anchor(world_seed: int) -> Vector2i:
	if _anchor_ready and _anchor_seed == world_seed:
		return _anchor
	var centre: Vector2 = BiomeData.centre(ANCHOR_BIOME)
	var reach: float = BiomeData.reach(ANCHOR_BIOME)
	var first := Vector2i(_floor_div(floori(centre.x - reach), CELL_M), _floor_div(floori(centre.y - reach), CELL_M))
	var last := Vector2i(_floor_div(ceili(centre.x + reach), CELL_M), _floor_div(ceili(centre.y + reach), CELL_M))
	var best: Vector2i = NO_ANCHOR
	var best_rank: int = 0x7fffffff
	var natural: bool = false
	var big_cells: Dictionary[Vector2i, bool] = {}
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			if BiomeData.biome_at(Vector2(x, z) * CELL_M + Vector2.ONE * (CELL_M * 0.5)) != ANCHOR_BIOME:
				continue
			if not _cell_props(world_seed, x, z, true, false).is_empty():
				natural = true
			elif not natural:
				var rank: int = cell_hash(world_seed, x, z, ANCHOR_SALT) & 0x7fffffff
				if rank < best_rank and not _big_cell_taken(world_seed, Vector2i(x, z), big_cells) and not _cell_props(world_seed, x, z, true, true).is_empty():
					best = Vector2i(x, z)
					best_rank = rank
			if natural:
				break
		if natural:
			break
	_anchor = NO_ANCHOR if natural else best
	_anchor_seed = world_seed
	_anchor_ready = true
	return _anchor


## Slice 310: a cell a big prop could take is not an anchor (the forced shards would veto the block).
## `cells` is filled from BigScatter.props on the first ask and kept for the rest of the search.
static func _big_cell_taken(world_seed: int, cell: Vector2i, cells: Dictionary[Vector2i, bool]) -> bool:
	if cells.is_empty():
		for big_prop: Dictionary in BigScatter.props(world_seed, true):
			cells[Vector2i(_floor_div(floori(big_prop["at"].x), CELL_M), _floor_div(floori(big_prop["at"].y), CELL_M))] = true
		cells[Vector2i(0x7fffffff, 0)] = true # Marks the set as read even when no block is placed.
	return cells.has(cell)


static func _cell_props(world_seed: int, cx: int, cz: int,
		include_lab_quarter_clearance: bool, forced: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var roll: int = cell_hash(world_seed, cx, cz, 0) & 255
	if roll >= CHANCE[5] and not forced:
		return out
	var corner := Vector2i(cx * CELL_M, cz * CELL_M)
	if corner.x < -Terrain.HALF_M or corner.x >= Terrain.HALF_M or corner.y < -Terrain.HALF_M or corner.y >= Terrain.HALF_M:
		return out
	var first := Vector2i(_floor_div(corner.x, Terrain.CELL_M), _floor_div(corner.y, Terrain.CELL_M))
	var across: int = _floor_div(CELL_M, Terrain.CELL_M)
	for z: int in across:
		for x: int in across:
			var cell: Vector2i = first + Vector2i(x, z)
			if GolfCart.SITE.has_point(cell) or _is_blocked(world_seed, cell) or (include_lab_quarter_clearance and lab_quarter_blocked().has(cell)):
				return out
	var middle: Vector2 = Vector2(corner) + Vector2.ONE * (CELL_M * 0.5)
	var biome: StringName = BiomeData.biome_at(middle)
	var grade: int = _grade_for(middle, biome)
	if forced and grade == 0:
		return out
	if roll >= CHANCE[grade] and not forced:
		return out
	var weights: Dictionary = _small_weights(biome)
	if weights.is_empty():
		return out
	var count: int = 1 + cell_hash(world_seed, cx, cz, 1) % CLUSTER[grade]
	for i: int in count:
		out.append(_cell_prop(world_seed, Vector2i(cx, cz), i, biome, weights))
	return out


static func _small_weights(biome: StringName) -> Dictionary:
	if not _weights_by_biome.has(biome):
		var ends: Dictionary[StringName, int] = {}
		var total: int = 0
		for entry: Dictionary in DensityData.clutter(BiomeData.density(biome)):
			var kind := StringName(entry["kind"])
			if is_small(kind):
				total += maxi(1, roundi(float(entry["weight"]) * 1024.0))
				ends[kind] = total
		_weights_by_biome[biome] = ends
	return _weights_by_biome[biome]


static func _cell_prop(world_seed: int, cell: Vector2i, index: int, biome: StringName, weights: Dictionary) -> Dictionary:
	var salt: int = 2 + index * 5
	var kinds: Array = weights.keys()
	var pick: int = cell_hash(world_seed, cell.x, cell.y, salt) % int(weights[kinds.back()])
	var kind: StringName = kinds.back()
	for candidate: StringName in weights:
		if pick < int(weights[candidate]):
			kind = candidate
			break
	var turn: int = cell_hash(world_seed, cell.x, cell.y, salt + 1) % _TURN_STEPS
	var scale_parts: int = _SCALES[cell_hash(world_seed, cell.x, cell.y, salt + 2) % _SCALES.size()]
	var half: Vector2i = _footprint_half(kind, turn, scale_parts)
	var span: Vector2i = Vector2i.ONE * CELL_M * _PARTS - half * 2
	var offset := Vector2i(
		half.x + cell_hash(world_seed, cell.x, cell.y, salt + 3) % span.x,
		half.y + cell_hash(world_seed, cell.x, cell.y, salt + 4) % span.y)
	var ticks: Vector2i = cell * CELL_M * _PARTS + offset
	return {
		"kind": kind, "at": Vector2(ticks) / _PARTS, "yaw": turn * TAU / _TURN_STEPS,
		"scale": float(scale_parts) / _PARTS, "biome": biome, "cells": _footprint_cells(ticks, half),
	}


## The enclosing footprint box, rounded out to position ticks.
static func _footprint_half(kind: StringName, turn: int, scale_parts: int) -> Vector2i:
	var recipe: Array = SMALL[kind]
	var size: Vector3i = recipe[1]
	if recipe[0] == Shape.CYLINDER:
		return Vector2i.ONE * ((size.x * scale_parts + 31) >> 5)
	var angle: int = turn & 31
	angle = mini(angle, 32 - angle)
	var sine: int = _QUARTER_SINE[angle]
	var cosine: int = _QUARTER_SINE[16 - angle]
	# Divide by 1024 for the sine, 16 for the scale and 2 for the half extent.
	return Vector2i(
		((size.x * cosine + size.z * sine) * scale_parts + 32767) >> 15,
		((size.x * sine + size.z * cosine) * scale_parts + 32767) >> 15)


static func _footprint_cells(ticks: Vector2i, half: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	# The upper edge is exclusive.
	var step: int = Terrain.CELL_M * _PARTS
	for z: int in range(_floor_div(ticks.y - half.y, step), _floor_div(ticks.y + half.y - 1, step) + 1):
		for x: int in range(_floor_div(ticks.x - half.x, step), _floor_div(ticks.x + half.x - 1, step) + 1):
			cells.append(Vector2i(x, z))
	return cells


## The props are shared by every caller and read-only; the list is the caller's own.
static func props(world_seed: int) -> Array[Dictionary]:
	if not _kept_ready or _kept_seed != world_seed:
		var out: Array[Dictionary] = []
		var edge: int = _floor_div(Terrain.HALF_M, CELL_M)
		for z: int in range(-edge, edge):
			for x: int in range(-edge, edge):
				out.append_array(cell_props(world_seed, x, z))
		for prop: Dictionary in out:
			(prop["cells"] as Array).make_read_only()
			prop.make_read_only()
		_kept = out
		_kept_seed = world_seed
		_kept_ready = true
	return _kept.duplicate()


static func signature(list: Array[Dictionary]) -> int:
	var result: int = 17
	for prop: Dictionary in list:
		var kind: StringName = prop["kind"]
		var label := String(kind)
		for i: int in label.length():
			result = (result * 31 + label.unicode_at(i)) & _MASK
		var at: Vector2i = Vector2i(Vector2(prop["at"]) * _PARTS)
		result = cell_hash(result, at.x, at.y, roundi(float(prop["yaw"]) * _TURN_STEPS / TAU))
		result = (result * 31 + roundi(float(prop["scale"]) * _PARTS)) & _MASK
	return result


## Why surface clutter or a marked lane keeps this cell clear of digging and stone. It reads
## only the given world seed and edits, so a host off the farm refuses the same as on it.
static func ground_edit_problem(cell: Vector2i, dug: Dictionary[Vector2i, int], pieces: Dictionary[Vector2i, int], world_seed: int) -> String:
	_ensure_big_table(world_seed)
	if _lane_table.has(cell):
		return "Keep the rover lane clear." # [PLACEHOLDER]
	return "A boulder is in the way." if _has_visible_big_prop(cell, dug, pieces) else "" # [PLACEHOLDER]


static func _has_visible_big_prop(cell: Vector2i, dug: Dictionary[Vector2i, int], pieces: Dictionary[Vector2i, int]) -> bool:
	for index: int in _big_cells.get(cell, PackedInt32Array()):
		if not _big_prop_hidden(index, dug, pieces):
			return true
	return false


## Keep an old pose unless a visible big prop now occupies its cell.
static func nudge_saved_pose(pose: Transform3D, world_seed: int, dug: Dictionary[Vector2i, int], pieces: Dictionary[Vector2i, int]) -> Transform3D:
	var at := Vector2(pose.origin.x, pose.origin.z)
	# Slice 304: an old save may have parked the rover where a ring rock now stands.
	var out_of_rock: Vector2 = HillDressing.clear_of_rocks(at, world_seed)
	out_of_rock = RoadLandmarks.clear_of_canyon(out_of_rock)
	out_of_rock = FarmBoulders.clear_of_rocks(out_of_rock, world_seed)
	if out_of_rock != at:
		pose.origin.y += Terrain.height(out_of_rock, dug) - Terrain.height(at, dug)
		pose.origin.x = out_of_rock.x
		pose.origin.z = out_of_rock.y
		at = out_of_rock
	var cell: Vector2i = Terrain.cell_at(at)
	_ensure_big_table(world_seed)
	if not _has_visible_big_prop(cell, dug, pieces):
		return pose
	var blocked: Dictionary[Vector2i, bool] = BigScatter.keep_clear(world_seed)
	for covered: Vector2i in _big_cells:
		if _has_visible_big_prop(covered, dug, pieces):
			blocked[covered] = true
	for pit: Vector2i in dug:
		if dug[pit] > 0:
			blocked[pit] = true
	for piece: Vector2i in pieces:
		blocked[piece] = true
	var clear: Vector2i = nearest_clear_cell(cell, blocked)
	if clear != cell:
		var centre: Vector2 = (Vector2(clear) + Vector2(0.5, 0.5)) * Terrain.CELL_M
		pose.origin.y += Terrain.height(centre, dug) - Terrain.height(at, dug)
		pose.origin.x = centre.x
		pose.origin.z = centre.y
	return pose


## Nearest by squared cell distance, with ties decided by ring and row order.
## Return the original cell if there is no destination on the surface.
static func nearest_clear_cell(start: Vector2i, blocked: Dictionary[Vector2i, bool]) -> Vector2i:
	var edge: int = _floor_div(Terrain.HALF_M, Terrain.CELL_M)
	var best: Vector2i = start
	var best_distance: int = 8 * edge * edge
	for radius: int in range(1, 2 * edge):
		if radius * radius >= best_distance:
			break
		for z: int in range(maxi(-edge, start.y - radius), mini(edge, start.y + radius + 1)):
			for x: int in range(maxi(-edge, start.x - radius), mini(edge, start.x + radius + 1)):
				var cell := Vector2i(x, z)
				var offset: Vector2i = cell - start
				if maxi(absi(offset.x), absi(offset.y)) != radius:
					continue
				var distance: int = offset.length_squared()
				if distance < best_distance and not blocked.has(cell):
					best = cell
					best_distance = distance
	return best


## Mirrors BigScatter.refresh: any edit on a footprint cell hides the prop.
static func _big_prop_hidden(index: int, dug: Dictionary[Vector2i, int], pieces: Dictionary[Vector2i, int]) -> bool:
	for cell: Vector2i in _big_footprints[index]:
		if dug.get(cell, 0) > 0 or pieces.has(cell) or Structures.Lots.cells().has(cell) or UmbraCamp.on_footprint(cell) or CupboardCrack.on_footprint(cell) or SnowBank.on_footprint(cell) or cell in SnowPlay.cells():
			return true
	return false


static func _ensure_big_table(world_seed: int) -> void:
	if _big_table_ready and _big_table_seed == world_seed:
		return
	_big_cells.clear()
	_big_footprints.clear()
	for prop: Dictionary in BigScatter.props(world_seed):
		var cells: Array[Vector2i] = prop["cells"]
		var index: int = _big_footprints.size()
		_big_footprints.append(cells)
		for cell: Vector2i in cells:
			var indices: PackedInt32Array = _big_cells.get(cell, PackedInt32Array())
			indices.append(index)
			_big_cells[cell] = indices
	_lane_table = BigScatter.lane_cells()
	_big_table_seed = world_seed
	_big_table_ready = true


func _ready() -> void:
	build(GameState.world_seed)
	GameState.terrain_changed.connect(_refresh)
	GameState.stone_changed.connect(_refresh)
	GameState.structures_changed.connect(_refresh)
	# Loading puts the seed in before the farm fields. Read both after that update.
	GameState.world_seed_changed.connect(_rebuild_on_seed, CONNECT_DEFERRED)


func _rebuild_on_seed() -> void:
	if _built_seed != GameState.world_seed:
		build(GameState.world_seed)


func build(world_seed: int) -> void:
	for child: Node in get_children():
		child.free()
	_built_seed = world_seed
	_props_at.clear()
	_transforms.clear()
	_groups.clear()
	_drawings.clear()
	_prop_groups.clear()
	_hidden.clear()
	_landmark_hidden.clear()
	var kinds: Array[StringName] = SMALL.keys()
	for prop: Dictionary in props(world_seed):
		_index_prop(prop, kinds)
	# The rerouted lane's live posts can cover an otherwise valid original roll.
	var landmark_cells: Dictionary[Vector2i, bool] = {}
	_mark_footprints(landmark_cells, BasaltDressing.landmark_footprints())
	# Small rolls stay on the original lane, so hide any that sit on the live lanes and turning circles.
	_lane_cells = BigScatter.lane_cells()
	landmark_cells.merge(_lane_cells)
	landmark_cells.merge(UmbraCamp.cells())
	landmark_cells.merge(CupboardCrack.cells())
	landmark_cells.merge(SnowBank.cells())
	landmark_cells.merge(SnowPlay.cells())
	landmark_cells.merge(Structures.Lots.cells())
	for cell: Vector2i in landmark_cells:
		for index: int in props_at(cell):
			_landmark_hidden[index] = true
	# _hidden stays empty here, so the first _refresh() hides these in the MultiMesh.
	for group: Vector3i in _groups:
		_add_group(group, kinds[group.y])
	big = BigScatter.new()
	big.name = "BigScatter"
	big.build(world_seed)
	add_child(big)
	_refresh()


func big_props_at(cell: Vector2i) -> PackedInt32Array:
	return big.big_props_at(cell) if is_instance_valid(big) else PackedInt32Array()


func _index_prop(prop: Dictionary, kinds: Array[StringName]) -> void:
	var at: Vector2 = prop["at"]
	var chunk := Vector2i((at / CHUNK_M).floor())
	var group := Vector3i(chunk.x, kinds.find(prop["kind"]), chunk.y)
	var index: int = _transforms.size()
	var scale_m: float = prop["scale"]
	var size: Vector3i = SMALL[prop["kind"]][1]
	# A turned cable can reach well past its centre. Keep the roll and its index.
	var reach: float = Vector2(size.x, size.z).length() * scale_m / (_PARTS * 2.0)
	if DrawnPaths.on_dealt_path(at, maxf(0.4, reach + 0.1)):
		_landmark_hidden[index] = true
	var y: float = Terrain.height(at, {}, true) + float(size.y) * scale_m / (_PARTS * 2.0)
	var orientation := Basis(Vector3.UP, prop["yaw"])
	_transforms.append(Transform3D(orientation.scaled(Vector3.ONE * scale_m), Vector3(at.x, y, at.y)))
	_prop_groups.append(group)
	_groups[group] = _with_index(_groups.get(group, PackedInt32Array()), index)
	for cell: Vector2i in prop["cells"]:
		_props_at[cell] = _with_index(props_at(cell), index)


static func _with_index(indices: PackedInt32Array, index: int) -> PackedInt32Array:
	indices.append(index)
	return indices


func props_at(cell: Vector2i) -> PackedInt32Array:
	return _props_at.get(cell, PackedInt32Array())


func _add_group(group: Vector3i, kind: StringName) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = _mesh_of(kind)
	multi.instance_count = _groups[group].size()
	var drawing := MultiMeshInstance3D.new()
	drawing.name = "%s_%d_%d" % [kind, group.x, group.z]
	drawing.position = Vector3(group.x * CHUNK_M, 0, group.z * CHUNK_M)
	drawing.multimesh = multi
	drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drawing.visibility_range_end = VISIBLE_M
	drawing.visibility_range_end_margin = FADE_M
	drawing.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(drawing)
	_drawings[group] = multi
	_pack_group(group)


func _mesh_of(kind: StringName) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var recipe: Array = SMALL[kind]
	var size: Vector3 = Vector3(recipe[1]) / _PARTS
	var soft: Mesh = CuteNearLook.scatter_mesh(kind, size.y)
	if soft != null:
		_meshes[kind] = soft
		return soft
	var mesh: Mesh
	var is_glass: bool = kind == &"glass_shard"
	match recipe[0]:
		# Glass is a pebble worn smooth. The other kinds get here only when their model is missing.
		Shape.PRISM when is_glass:
			var pebble := SphereMesh.new()
			pebble.radius = minf(size.x, size.z) * 0.5
			pebble.height = size.y
			pebble.radial_segments = 12
			pebble.rings = 6
			mesh = pebble
		Shape.PRISM:
			var prism := PrismMesh.new()
			prism.size = size
			mesh = prism
		Shape.CYLINDER:
			var cylinder := CylinderMesh.new()
			cylinder.radial_segments = 6
			cylinder.rings = 0
			cylinder.top_radius = size.x * 0.3
			cylinder.bottom_radius = size.x * 0.5
			cylinder.height = size.y
			mesh = cylinder
		_:
			var box := BoxMesh.new()
			box.size = size
			mesh = box
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = not is_glass
	if is_glass:
		material.albedo_color = Color("#A094C6")
	mesh.surface_set_material(0, material)
	_meshes[kind] = mesh
	return mesh


func _refresh() -> void:
	if is_instance_valid(big):
		big.refresh()
	var hidden_now: Dictionary[int, bool] = _landmark_hidden.duplicate()
	for edits: Dictionary in [GameState.dug, GameState.stone_pieces, GameState.Castles.clearing(), GameState.Shoes.clearing(), TownFronts.shown_cells()]:
		for cell: Vector2i in edits:
			for index: int in props_at(cell):
				hidden_now[index] = true
	for origin: Vector2i in GameState.structures:
		var row: Dictionary = GameState.structures[origin]
		for cell: Vector2i in Structures.footprint(origin, row.kind, row.get("rot", 0)):
			for index: int in props_at(cell):
				hidden_now[index] = true
	var dirty: Dictionary[Vector3i, bool] = {}
	for index: int in _hidden:
		if not hidden_now.has(index):
			dirty[_prop_groups[index]] = true
	for index: int in hidden_now:
		if not _hidden.has(index):
			dirty[_prop_groups[index]] = true
	_hidden = hidden_now
	for group: Vector3i in dirty:
		_pack_group(group)


func _pack_group(group: Vector3i) -> void:
	var multi: MultiMesh = _drawings[group]
	var kind: StringName = SMALL.keys()[group.y]
	# The soft models bring their own colours.
	var soft: bool = CuteNearLook.scatter_mesh(kind, float(SMALL[kind][1].y) / _PARTS) != null
	var tint: Color = Color.WHITE if soft else SMALL[kind][2]
	var origin := Vector3(group.x * CHUNK_M, 0, group.z * CHUNK_M)
	var shown: int = 0
	for index: int in _groups[group]:
		if not _hidden.has(index):
			multi.set_instance_transform(shown, _transforms[index].translated(-origin))
			multi.set_instance_color(shown, tint)
			shown += 1
	multi.visible_instance_count = shown
