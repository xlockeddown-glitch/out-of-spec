class_name FrostDressing
extends Node3D
## Seeded surface dressing for Frost Flats. Placement and visuals are [PLACEHOLDER].
## Everything here is visual. The seed is enough to reconstruct the layout.

## Where the rocks are and how big: x, z, radius across, height above the ground
## (metres), all inside the Frost Flats, none on the road's line or in front of the pad.
const ROCKS: Array[Vector4] = [
	Vector4(-5.5, -81.0, 0.9, 0.55),
	Vector4(-15.5, -79.5, 0.6, 0.35),
	Vector4(-11.5, -83.5, 1.1, 0.6),
	Vector4(6.5, -83.0, 0.8, 0.5),
	Vector4(10.0, -77.0, 0.55, 0.3),
	Vector4(12.5, -85.5, 1.0, 0.55),
	Vector4(-2.5, -88.0, 0.7, 0.4),
]
## A rock's sphere is 2 high at scale 1; this share of its stretched upper half is
## under the ground on level ground (with the lower half, 67.5 % of it is buried).
const BURIED_SHARE: float = 0.35
## A rock keeps this far (plus its own radius) from a built thing, a rock or a
## fissure, and from a lamp. Plants only need their own size.
const SPOT_CLEAR_M: float = 1.0
const LAMP_CLEAR_M: float = 1.0
## The pad's approach: this far to each side of the road line, from the pad's far
## edge to this many metres south of the pad's middle, stays open.
const APPROACH_HALF_M: float = 3.5
const APPROACH_LENGTH_M: float = 12.0
## Kept open to each side of where a player stands before the Quiet House's door, m [PLACEHOLDER].
const DOOR_CLEAR_M: float = 4.0
const ROCK_COLOR := Color(0.82, 0.9, 0.96)
## The classic look's cubes: across a rock, and the side of a pool's or heave's square in metres [PLACEHOLDER].
const ROCK_CELLS: int = 12
const PATCH_CELL_M: float = 0.2
## How far down the edge squares reach, into the ground.
const PATCH_SKIRT_M: float = 0.3

enum Kind { ROCK, HEAVE, RIDGE, POOL, VENT, BOULDERS }

const LAYOUT_SALT: int = 316
const FEATURE_COUNT: int = 5
const TRIES_PER_FEATURE: int = 96
const KIND_NAMES: Array[String] = ["Rock", "FrostHeave", "IceRidge", "FrozenPool", "CO2Vent", "BoulderField"]
const RADII: Array[Vector2] = [
	Vector2(0.55, 1.15), Vector2(1.4, 2.9), Vector2(1.9, 3.3),
	Vector2(1.5, 2.8), Vector2(0.7, 1.2), Vector2(1.6, 2.6),
]
const BOULDER_MODELS: Array[String] = ["boulder_a", "boulder_b", "boulder_c", "boulder_d"]

class Layout:
	var rocks: Array[Vector4] = []
	var features: Array[Dictionary] = []
	var feet: Dictionary[String, Rect2] = {}

## [PLACEHOLDER] The cute patches from the middle out: share of the outline, height, m, dullness, and how lumpy.
const POOL_RINGS: Array[Vector4] = [
	Vector4(0.0, 0.03, 0.0, 0.0), Vector4(0.42, 0.03, 0.0, 0.0), Vector4(0.66, 0.035, 0.0, 0.0), Vector4(0.70, 0.05, 1.0, 0.5),
	Vector4(0.76, 0.17, 1.0, 1.0), Vector4(0.84, 0.22, 1.0, 1.0), Vector4(0.92, 0.13, 1.0, 1.0), Vector4(0.98, -0.06, 1.0, 0.0),
]
const POOL_TINTS: Array[Color] = [
	Color("#6FC3DC"), Color("#64B8D6"), Color("#4C9FC4"), Color("#A9D3E6"),
	Color("#E4F3FA"), Color("#F4FBFF"), Color("#D6DDED"), Color("#ADADC8"),
]
const HEAVE_RINGS: Array[Vector4] = [
	Vector4(0.0, 0.23, 1.0, 0.0), Vector4(0.34, 0.215, 1.0, 0.3), Vector4(0.60, 0.18, 1.0, 0.7), Vector4(0.78, 0.13, 1.0, 1.0),
	Vector4(0.90, 0.06, 1.0, 1.0), Vector4(0.98, -0.06, 1.0, 0.0),
]
const HEAVE_TINTS: Array[Color] = [
	Color("#F4FBFF"), Color("#F0F8FD"), Color("#E9F4FB"), Color("#DAE4F0"), Color("#C6CBE0"), Color("#ADADC8"),
]

static var _dullness: ImageTexture
static var _layouts: Dictionary[int, Layout] = {}
static var _rolls: Dictionary[int, Layout] = {}

var _landmarks: LandmarkDressing
var _rocks: Array[MeshInstance3D] = []
var _feature_nodes: Array[Node3D] = []
var _built: Layout
var _built_seed: int


static func spots(world_seed: int = GameState.world_seed) -> Array[Vector4]:
	return _layout(world_seed).rocks


## The footprint of every seeded or base feature, in surface x/z metres.
static func feature_footprints(world_seed: int = GameState.world_seed) -> Dictionary[String, Rect2]:
	return _layout(world_seed).feet


## Slice 326: the frozen pool (a feature of Kind.POOL) within `reach` m of the edge, or {}.
static func pool_near(at: Vector2, reach: float, world_seed: int = GameState.world_seed) -> Dictionary:
	for feature: Dictionary in _layout(world_seed).features:
		if feature["kind"] != Kind.POOL:
			continue
		var shape: Vector4 = feature["shape"]
		if Vector2(shape.x, shape.y).distance_to(at) <= shape.z + reach:
			return feature
	return {}


static func reset() -> void:
	_layouts.clear()
	_rolls.clear()
	# Scatter's frost reservation is built from these layouts.
	SurfaceScatter._frost_clear.clear()


## Scatter rolls against the finished Quiet House pass. It never asks for the bank pass.
static func rolled_footprints(world_seed: int) -> Dictionary[String, Rect2]:
	return _rolled(world_seed).feet


static func _rolled(world_seed: int) -> Layout:
	if _rolls.has(world_seed):
		return _rolls[world_seed]
	# A slot is kind * 16 + i, so more than 16 of a kind would collide with the next kind.
	assert(ROCKS.size() <= 16 and FEATURE_COUNT <= 16, "FrostDressing slots hold 16 per kind")
	var layout := Layout.new()
	var blockers: Dictionary = _blockers(world_seed)
	if world_seed == 0:
		layout.rocks.assign(ROCKS)
		for i: int in ROCKS.size():
			layout.feet["Rock_%d" % i] = _footprint(ROCKS[i])
	var moving: Array[Dictionary] = []
	# Place the largest shapes first. Try independent positions for each slot.
	for kind: int in [Kind.RIDGE, Kind.HEAVE, Kind.POOL, Kind.BOULDERS, Kind.VENT, Kind.ROCK]:
		if kind == Kind.ROCK and world_seed == 0:
			continue
		var count: int = ROCKS.size() if kind == Kind.ROCK else FEATURE_COUNT
		for i: int in count:
			var slot: int = kind * 16 + i
			var found: Dictionary = _first_clear(world_seed, slot, 0, blockers, layout.feet)
			if found.is_empty():
				continue
			var shape: Vector4 = found["shape"]
			var label: String = "%s_%d" % [KIND_NAMES[kind], i]
			layout.feet[label] = _footprint(shape)
			if on_quiet_ground(layout.feet[label]):
				moving.append({"label": label, "slot": slot, "attempt": found["attempt"],
					"at": layout.rocks.size() if kind == Kind.ROCK else layout.features.size()})
			if kind == Kind.ROCK:
				layout.rocks.append(shape)
			else:
				layout.features.append({"label": label, "kind": kind, "shape": shape, "roll": found["roll"]})
	# What lies on the Quiet House's ground goes on to its next clear spot once all the rest
	# lies where it always did, so nothing else on the farm moves.
	for one: Dictionary in moving:
		var label: String = one["label"]
		var others: Dictionary[String, Rect2] = layout.feet.duplicate()
		others.erase(label)
		var found: Dictionary = _first_clear(world_seed, one["slot"], one["attempt"] + 1, blockers, others, true)
		if found.is_empty():
			continue  # No other place on this farm: it stays, as before.
		layout.feet[label] = _footprint(found["shape"])
		if int(one["slot"]) >> 4 == Kind.ROCK:
			layout.rocks[one["at"]] = found["shape"]
		else:
			layout.features[one["at"]].merge({"shape": found["shape"], "roll": found["roll"]}, true)
	_rolls[world_seed] = layout
	return layout


static func _layout(world_seed: int) -> Layout:
	if _layouts.has(world_seed):
		return _layouts[world_seed]
	var layout: Layout = _rolled(world_seed)
	var bank: Rect2 = SnowBank.footprint()
	if layout.feet.values().any(bank.intersects):
		var copy := Layout.new()
		copy.feet = layout.feet.duplicate()
		copy.features = layout.features.duplicate(true)
		copy.rocks = layout.rocks.duplicate()
		layout = copy
		var blockers: Dictionary = _blockers(world_seed)
		blockers.feet.append(bank)
		# A cell set, not one rectangle per prop. The search tries thousands of spots.
		var busy: Dictionary[Vector2i, bool] = {}
		var centre: Vector2 = BiomeData.centre(&"frost_flats")
		var reach: float = BiomeData.reach(&"frost_flats") + 8.0
		for piece: Dictionary in SurfaceScatter.props(world_seed) + BigScatter.props(world_seed):
			for cell: Vector2i in piece.cells:
				var mid: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
				if mid.distance_to(centre) <= reach:
					busy[cell] = true
		var outer := OuterFill.new()
		outer.layout(world_seed)
		var clear: Dictionary[Vector2i, bool] = FarmEdges.keep_clear(world_seed)
		var anchors: Array[Dictionary] = FarmEdges.anchors(world_seed, outer.pieces)
		var border: Dictionary = FarmBorders.layout(world_seed, clear, outer, anchors)
		for group: Array in [EnvScatter.permanent_props(world_seed), MapFillNear.rolled_layout(world_seed),
				outer.pieces, FarmEdges.layout_feet(world_seed, outer.pieces, clear, anchors), border.stones, border.drifts]:
			for piece: Dictionary in group:
				if (piece.at as Vector2).distance_to(BiomeData.centre(&"frost_flats")) < BiomeData.reach(&"frost_flats") + 4:
					blockers.feet.append(LandmarkDressing.footprint(piece.at, Vector2.ONE * float(piece.get("radius", 1.0))))
		outer.free()
		for piece: Dictionary in RoadEdges.pieces(world_seed):
			blockers.feet.append(piece.foot)
		var rock: int = -1
		for label: String in layout.feet:
			var kind: int = KIND_NAMES.find(label.get_slice("_", 0))
			if kind == Kind.ROCK:
				rock += 1
			if not bank.intersects(layout.feet[label]):
				continue
			var slot: int = kind * 16 + int(label.get_slice("_", 1))
			var found: Dictionary = _first_clear(world_seed, slot, 0, blockers, layout.feet, true, true, busy)
			if found.is_empty():
				push_error("No clear ground for %s on seed %d" % [label, world_seed])
				continue
			var shape: Vector4 = found["shape"]
			layout.feet[label] = _footprint(shape)
			if kind == Kind.ROCK:
				layout.rocks[rock] = shape
			else:
				for piece: Dictionary in layout.features:
					if piece.label == label:
						piece.merge({"shape": shape, "roll": int(found["roll"])}, true)
	for feature: Dictionary in layout.features:
		feature.make_read_only()
	layout.rocks.make_read_only()
	layout.features.make_read_only()
	layout.feet.make_read_only()
	_layouts[world_seed] = layout
	return layout


## The first of a slot's places, from try `attempt` on, that is clear: { shape, roll, attempt }, or {}.
static func _first_clear(world_seed: int, slot: int, attempt: int, blockers: Dictionary, placed: Dictionary, off_the_house: bool = false, relocating: bool = false, busy: Dictionary = {}) -> Dictionary:
	var kind: int = slot >> 4
	var centre: Vector2 = BiomeData.centre(&"frost_flats")
	var ticks: int = maxi(1, floori(BiomeData.reach(&"frost_flats") * 4.0))
	# A displaced feature has to fit around the entire finished layout, including
	# the Zero Stone. Keep the original draw unchanged and search farther only
	# when moving a feature off the Quiet House (e.g. the pool on seed 2043).
	var limit: int = TRIES_PER_FEATURE * (4 if off_the_house else 1)
	# If the random sequence misses a narrow gap, scan every quarter meter with
	# the smallest member of this kind. No other slot consumes these attempts.
	var span: int = ticks * 2 + 1
	while attempt < limit + (span * span if relocating else 0):
		var hash_x: int = SurfaceScatter.cell_hash(world_seed, slot, attempt, LAYOUT_SALT)
		var hash_z: int = SurfaceScatter.cell_hash(world_seed, slot, attempt, LAYOUT_SALT + 1)
		var roll: int = SurfaceScatter.cell_hash(world_seed, slot, attempt, LAYOUT_SALT + 2)
		var at := centre + Vector2(hash_x % (ticks * 2 + 1) - ticks, hash_z % (ticks * 2 + 1) - ticks) * 0.25
		var radius: float = lerpf(RADII[kind].x, RADII[kind].y, float(roll & 255) / 255.0)
		if attempt >= limit:
			var cell: int = attempt - limit
			at = centre + Vector2(cell % span - ticks, floori(float(cell) / span) - ticks) * 0.25
			radius = RADII[kind].x
		var shape := Vector4(at.x, at.y, radius, lerpf(0.28, 0.65, float((roll >> 8) & 255) / 255.0))
		if not (off_the_house and on_quiet_ground(_footprint(shape))) and _clear(shape, blockers, placed, busy):
			return {"shape": shape, "roll": roll, "attempt": attempt}
		attempt += 1
	return {}


## Whether `foot` lies on the Quiet House's ground (slice 422) or before its door.
static func on_quiet_ground(foot: Rect2) -> bool:
	return foot.intersects(QuietHouseDoor.footprint()) \
		or foot.intersects(LandmarkDressing.footprint(QuietCase.DOOR_AT, Vector2.ONE * DOOR_CLEAR_M))


static func _footprint(shape: Vector4) -> Rect2:
	return LandmarkDressing.footprint(Vector2(shape.x, shape.y), Vector2.ONE * shape.z)


static func _blockers(world_seed: int) -> Dictionary:
	var feet: Array[Rect2] = []
	for box: Vector4 in BiomeData.spots(world_seed):
		feet.append(LandmarkDressing.footprint(Vector2(box.x, box.y), Vector2(box.z, box.w)).grow(SPOT_CLEAR_M))
	for plant: HillDressing.Placed in HillDressing.plants(world_seed):
		feet.append(LandmarkDressing.footprint(Vector2(plant.at.x, plant.at.z), Vector2.ONE * plant.half_m()))
	feet.append_array(landmark_footprints().values())
	feet.append_array(QuillShip.landmark_footprints().values())  # The ship and the Zero Stone.
	for signpost: Dictionary in ExitSignposts.signs():
		var half: float = maxf(ExitSignposts.FOOTPRINT_HALF_M, ExitSignposts.BOARD_SIZE.x * 0.5)
		feet.append(LandmarkDressing.footprint(signpost["at"], Vector2.ONE * half))
	var entrances: Array[Vector2] = []
	for id: StringName in BiomeData.ids():
		for zone: StringName in BiomeData.zones(id):
			var way: Variant = BiomeData.entrance_at(id, zone)
			if way is Vector2:
				entrances.append(way)
	for way: Vector3 in BigScatter.surface_ways_in():
		entrances.append(Vector2(way.x, way.z))
	return {"feet": feet, "entrances": entrances, "lamps": RoadLamps.spots(&"frost_flats")}


## Whether a rock (x, z, radius, height) may stand: inside the Frost Flats, on the
## land, off the plot, roads, the pad's approach, pads and signs, built things,
## rocks, plants and lamps, and off the Quiet House's ground.
static func clear(rock: Vector4, world_seed: int = GameState.world_seed) -> bool:
	return not on_quiet_ground(_footprint(rock)) and _clear(rock, _blockers(world_seed), {})


static func _clear(rock: Vector4, blockers: Dictionary, placed: Dictionary, busy: Dictionary = {}) -> bool:
	var at := Vector2(rock.x, rock.y)
	var half: float = rock.z
	if maxf(absf(at.x), absf(at.y)) + half > Terrain.HALF_M - 2.0:
		return false
	var foot: Rect2 = _footprint(rock)
	for point: Vector2 in [at, foot.position, foot.end, Vector2(foot.position.x, foot.end.y), Vector2(foot.end.x, foot.position.y)]:
		if BiomeData.biome_at(point) != &"frost_flats":
			return false
	if absf(at.x) < BiomeData.PLOT_HALF_M + half and absf(at.y) < BiomeData.PLOT_HALF_M + half:
		return false
	if BiomeData.road_gap(at) <= BiomeData.ROAD_HALF_M + half:
		return false
	# Off the plazas (slice 335).
	if StationPlazas.near(at, half):
		return false
	var first: Vector2i = Terrain.cell_at(at - Vector2.ONE * half)
	var last: Vector2i = Terrain.cell_at(at + Vector2.ONE * half)
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			if BiomeData.is_road_cell(Vector2i(x, z)) or BiomeMarkers.is_blocked_cell(Vector2i(x, z)) or busy.has(Vector2i(x, z)):
				return false
	var pad: Vector2 = BiomeData.marker(&"frost_flats")
	if absf(at.x - pad.x) < APPROACH_HALF_M + half and at.y + half > pad.y - BiomeData.PAD_HALF_M and at.y - half < pad.y + APPROACH_LENGTH_M:
		return false
	for other: Rect2 in blockers["feet"]:
		if foot.intersects(other):
			return false
	for other: Rect2 in placed.values():
		if foot.grow(SPOT_CLEAR_M).intersects(other):
			return false
	for way: Vector2 in blockers["entrances"]:
		if way.distance_to(way.clamp(foot.position, foot.end)) < SurfaceScatter.ENTRANCE_CLEAR_M:
			return false
	for lamp: Vector2 in blockers["lamps"]:
		if lamp.distance_to(lamp.clamp(foot.position, foot.end)) < LAMP_CLEAR_M:
			return false
	return true


func _ready() -> void:
	name = "FrostDressing"
	build(GameState.dug)
	cover(GameState.stone_pieces)
	var wind := FrostWind.new()
	wind.name = "Wind"
	add_child(wind)
	GameState.terrain_changed.connect(_on_terrain_changed)
	GameState.stone_changed.connect(_on_stone_changed)
	GameState.world_seed_changed.connect(_rebuild_on_seed, CONNECT_DEFERRED)


func _on_terrain_changed() -> void:
	settle(GameState.dug)


func _on_stone_changed() -> void:
	cover(GameState.stone_pieces)


func _rebuild_on_seed() -> void:
	if _built_seed != GameState.world_seed:
		build(GameState.dug)
		cover(GameState.stone_pieces)


## Puts the features on the ground as `dug` leaves it.
func build(dug: Dictionary[Vector2i, int]) -> void:
	var mine: Array[Node3D] = []
	mine.append_array(_rocks)
	mine.append_array(_feature_nodes)
	for child: Node3D in mine:
		child.queue_free()
		if child.get_parent() == self:
			remove_child(child)
	_rocks.clear()
	_feature_nodes.clear()
	_built_seed = GameState.world_seed
	_built = _layout(_built_seed)
	var material := StandardMaterial3D.new()
	material.albedo_color = ROCK_COLOR
	material.roughness = 0.85
	var mesh: Mesh = _rock_mesh()
	var index: int = 0
	for rock: Vector4 in _built.rocks:
		var node := MeshInstance3D.new()
		node.name = "Rock_%d" % index
		node.mesh = mesh
		node.material_override = material
		# A different turn for each, so they do not look stamped.
		node.rotation.y = float(index) * 1.7
		node.position = Vector3(rock.x, 0.0, rock.y)
		add_child(node)
		_rocks.append(node)
		_seat(node, rock, dug)
		index += 1
	for feature: Dictionary in _built.features:
		_add_feature(feature, dug)
	if _landmarks == null:
		_build_landmarks()
	else:
		LandmarkDressing.release_hover(_landmarks)
	_landmarks.settle(dug)


## A ball 2 m across: cubes in the classic look, round in the cute one.
static func _rock_mesh() -> Mesh:
	if not CuteLook.enabled():
		return VoxelShapes.ball(2.0, ROCK_CELLS)
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	return mesh


func _add_feature(feature: Dictionary, dug: Dictionary[Vector2i, int]) -> void:
	var shape: Vector4 = feature["shape"]
	var roll: int = feature["roll"]
	var node := Node3D.new()
	node.name = feature["label"]
	node.position = Vector3(shape.x, 0.0, shape.y)
	add_child(node)
	_feature_nodes.append(node)
	var angle: float = float((roll >> 16) & 255) * TAU / 256.0
	match int(feature["kind"]):
		Kind.HEAVE, Kind.POOL:
			var patch := MeshInstance3D.new()
			patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var material := StandardMaterial3D.new()
			var pool: bool = feature["kind"] == Kind.POOL
			material.roughness = 0.16 if pool else 0.92
			material.vertex_color_use_as_albedo = true
			material.vertex_color_is_srgb = true
			if CuteLook.enabled():
				# Smooth ice, dull snow: the patch's own mesh says which is which.
				material.roughness = 1.0
				material.roughness_texture = _wet_to_dull()
			patch.material_override = material
			node.add_child(patch)
		Kind.RIDGE:
			for i: int in range(-1, 2):
				var offset := Vector2(float(i) * shape.z * 0.52, float(i * i) * shape.z * 0.08)
				var chunk: Node3D = LandmarkDressing.model(node, "env_ice_cliff_chunk", 1.0)
				chunk.position = _offset(offset.rotated(angle))
				chunk.rotation.y = -angle + float(i) * 0.16
				chunk.scale = Vector3(shape.z * 0.042, shape.w * (0.075 - absf(i) * 0.016), shape.z * 0.031)
		Kind.VENT:
			var mound: Node3D = LandmarkDressing.model(node, "zone_polar_co2_slab", shape.z * 0.09)
			var puffs := CPUParticles3D.new()
			puffs.amount = 5
			puffs.lifetime = 2.8
			puffs.direction = Vector3.UP
			puffs.spread = 12.0
			puffs.gravity = Vector3.ZERO
			puffs.initial_velocity_min = 0.18
			puffs.initial_velocity_max = 0.34
			puffs.scale_amount_min = 0.7
			puffs.scale_amount_max = 1.5
			var fade := Gradient.new()
			fade.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
			fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.65), Color(1, 1, 1, 0)])
			puffs.color_ramp = fade
			var mesh := SphereMesh.new()
			mesh.radius = 0.12
			mesh.height = 0.22
			mesh.radial_segments = 8
			mesh.rings = 4
			var material := StandardMaterial3D.new()
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.vertex_color_use_as_albedo = true
			mesh.material = material
			puffs.mesh = mesh
			puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(puffs)
			puffs.position.y = mound.scale.y * 5.0
		Kind.BOULDERS:
			var count: int = 4 + roll % 5
			var cute := CuteLook.enabled()
			for i: int in count:
				var variation: int = SurfaceScatter.cell_hash(roll, i, 0, LAYOUT_SALT)
				var distance: float = shape.z * lerpf(0.44, 0.73, float(variation & 255) / 255.0)
				var offset := Vector2.from_angle(angle + TAU * float(i) / float(count)) * distance
				var size_roll := float((variation >> 16) & 255) / 255.0
				var boulder: Node3D
				if cute:
					var size := shape.z * lerpf(0.15, 0.24, size_roll)
					var snow := Color("#E7F6FF") if variation & 256 else Color("#C4E4EF")
					boulder = LandmarkDressing.primitive(node, "sphere", Vector3(1.0, 0.83, 0.78) * size,
						Vector3.ZERO, snow)
				else:
					var file: String = BOULDER_MODELS[(variation >> 8) % BOULDER_MODELS.size()]
					boulder = LandmarkDressing.model(node, file, shape.z * lerpf(0.009, 0.014, size_roll))
				boulder.position = _offset(offset)
				boulder.rotation.y = float(variation % 32) * TAU / 32.0
	_seat_feature(node, feature, dug)


static func _offset(at: Vector2) -> Vector3:
	return Vector3(at.x, 0, at.y)


func _seat_feature(node: Node3D, feature: Dictionary, dug: Dictionary[Vector2i, int]) -> void:
	var shape: Vector4 = feature["shape"]
	var at := Vector2(shape.x, shape.y)
	var kind: int = feature["kind"]
	if kind == Kind.HEAVE or kind == Kind.POOL:
		var patch := node.get_child(0) as MeshInstance3D
		# Shaping one takes milliseconds, so digging elsewhere leaves it alone.
		var under: PackedInt32Array = _dug_under(shape, dug)
		if patch.mesh != null and patch.get_meta(&"dug_under") == under:
			return
		patch.set_meta(&"dug_under", under)
		patch.mesh = _ground_patch(shape, feature["roll"], kind == Kind.POOL, dug)
		return
	if kind == Kind.VENT:
		node.position.y = Terrain.height(at, dug) - 0.11
		return
	var sink := 0.025 if kind == Kind.BOULDERS and CuteLook.enabled() else 0.11
	for prop: Node3D in node.get_children():
		var point := at + Vector2(prop.position.x, prop.position.z)
		prop.position.y = Terrain.height(point, dug) - sink


## How deep each cell under a patch is dug, and the cells next to them, which slope its edge.
static func _dug_under(shape: Vector4, dug: Dictionary[Vector2i, int]) -> PackedInt32Array:
	var out := PackedInt32Array()
	var reach: Vector2 = Vector2.ONE * (shape.z + Terrain.CELL_M)
	var first: Vector2i = Terrain.cell_at(Vector2(shape.x, shape.y) - reach)
	var last: Vector2i = Terrain.cell_at(Vector2(shape.x, shape.y) + reach)
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			out.append(dug.get(Vector2i(x, z), 0))
	return out


## A shallow polygon sampled against the terrain, including any digging.
static func _ground_patch(shape: Vector4, roll: int, pool: bool, dug: Dictionary[Vector2i, int]) -> ArrayMesh:
	const SIDES: int = 12
	var outline := PackedVector2Array()
	for i: int in SIDES:
		var noise: int = SurfaceScatter.cell_hash(roll, i, 0, LAYOUT_SALT)
		var radius: float = shape.z * lerpf(0.64, 0.98, float(noise & 255) / 255.0)
		outline.append(Vector2.from_angle(TAU * float(i) / SIDES) * radius)
	var at := Vector2(shape.x, shape.y)
	if CuteLook.enabled():
		return _soft_patch(at, outline, pool, dug)
	return _stepped_patch(at, outline, pool, dug)


## The same outline in square steps: a heave rises in three, and a pool lies inside a white rim.
static func _stepped_patch(at: Vector2, outline: PackedVector2Array, pool: bool, dug: Dictionary[Vector2i, int]) -> ArrayMesh:
	const ICE := Color(0.33, 0.58, 0.69)
	const PALE_ICE := Color(0.45, 0.69, 0.79)
	const SNOW := Color(0.87, 0.94, 0.97)
	const SHADED_SNOW := Color(0.77, 0.86, 0.92)
	var tops: Dictionary[Vector2i, float] = {}
	var tints: Dictionary[Vector2i, Color] = {}
	var cache: Dictionary[Vector2i, float] = {}
	var reach: float = 0.0
	for corner: Vector2 in outline:
		reach = maxf(reach, corner.length())
	var cells: int = ceili(reach / PATCH_CELL_M)
	for x: int in range(-cells, cells):
		for z: int in range(-cells, cells):
			var middle: Vector2 = (Vector2(x, z) + Vector2.ONE * 0.5) * PATCH_CELL_M
			# How far out this square is, as a share of the way to the edge.
			var turn: float = fposmod(middle.angle(), TAU) / TAU * outline.size()
			var side: int = int(turn) % outline.size()
			var edge: float = lerpf(outline[side].length(), outline[(side + 1) % outline.size()].length(), turn - floorf(turn))
			var share: float = middle.length() / edge
			if share > 1.0:
				continue
			var cell := Vector2i(x, z)
			var lift: float
			if pool:
				var rim: bool = share > 0.82
				lift = 0.12 if rim else 0.06
				tints[cell] = SNOW if rim else (PALE_ICE if SurfaceScatter.cell_hash(0, x, z, LAYOUT_SALT) % 8 == 0 else ICE)
			else:
				lift = 0.18 if share < 0.45 else (0.12 if share < 0.76 else 0.06)
				tints[cell] = SNOW if share < 0.76 else SHADED_SNOW
			tops[cell] = RoadSurface.ground_m(at + middle, dug, cache) + lift
	return VoxelShapes.columns(tops, tints, PATCH_CELL_M, PATCH_SKIRT_M)


## Round each seeded corner with a quadratic arc between the adjacent midpoints.
## A pool is ice lying low inside a heaped rim of snow; a heave is a mound of it. Both run into the ground.
static func _soft_patch(at: Vector2, outline: PackedVector2Array, pool: bool, dug: Dictionary[Vector2i, int]) -> ArrayMesh:
	var rim := PackedVector2Array()
	for i: int in outline.size():
		var corner := outline[i]
		var start := corner.lerp(outline[i - 1], 0.5)
		var end := corner.lerp(outline[(i + 1) % outline.size()], 0.5)
		for step: int in 5:
			var t := step / 5.0
			rim.append(start.lerp(corner, t).lerp(corner.lerp(end, t), t))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cache: Dictionary[Vector2i, float] = {}
	var profile: Array[Vector4] = POOL_RINGS if pool else HEAVE_RINGS
	var tints: Array[Color] = POOL_TINTS if pool else HEAVE_TINTS
	surface.set_color(tints[0])
	surface.set_uv(Vector2(profile[0].z, 0.5))
	surface.add_vertex(Vector3.UP * (RoadSurface.ground_m(at, dug, cache) + profile[0].y))
	var count := rim.size()
	var first := 1
	for ring: int in range(1, profile.size()):
		var spec: Vector4 = profile[ring]
		for i: int in count:
			var angle: float = TAU * i / count
			# Snow heaps up unevenly: lumps along the rim, each patch with its own.
			var lump: float = 0.6 * sin(3.0 * angle + at.x) + 0.4 * sin(7.0 * angle + at.y)
			var point: Vector2 = rim[i] * (spec.x + 0.035 * spec.w * sin(5.0 * angle + at.y))
			var tint: Color = tints[ring]
			surface.set_color(tint.lightened(0.10 * maxf(lump, 0.0)).darkened(0.06 * maxf(-lump, 0.0)))
			surface.set_uv(Vector2(spec.z, 0.5))
			surface.add_vertex(_offset(point) + Vector3.UP * (RoadSurface.ground_m(at + point, dug, cache) + spec.y * (1.0 + 0.45 * spec.w * lump)))
		for i: int in count:
			var a := first + i
			var b := first + (i + 1) % count
			if first > 1:
				surface.add_index(a - count)
				surface.add_index(b)
				surface.add_index(b - count)
			surface.add_index(0 if first == 1 else a - count)
			surface.add_index(a)
			surface.add_index(b)
		first += count
	surface.generate_normals()
	return surface.commit()


## Left smooth as ice, right dull as snow.
static func _wet_to_dull() -> ImageTexture:
	if _dullness == null:
		var image := Image.create(2, 1, false, Image.FORMAT_RGB8)
		image.set_pixel(0, 0, Color.WHITE * 0.2)
		image.set_pixel(1, 0, Color.WHITE * 0.92)
		_dullness = ImageTexture.create_from_image(image)
	return _dullness


## The lowest ground under a rock's footprint at `at`.
static func ground_y(rock: Vector4, dug: Dictionary[Vector2i, int]) -> float:
	return HillDressing.lowest_under(Vector2(rock.x, rock.y), Vector2.ONE * rock.z, dug)


## Whether stone covers any cell under a rock's footprint.
static func covered_by(rock: Vector4, pieces: Dictionary[Vector2i, int]) -> bool:
	var first: Vector2i = Terrain.cell_at(Vector2(rock.x, rock.y) - Vector2.ONE * rock.z)
	var last: Vector2i = Terrain.cell_at(Vector2(rock.x, rock.y) + Vector2.ONE * rock.z)
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			if pieces.has(Vector2i(x, z)):
				return true
	return false


## How many rocks there are.
func rock_count() -> int:
	return _rocks.size()


## Re-seats every rock on the ground as `dug` leaves it.
func settle(dug: Dictionary[Vector2i, int]) -> void:
	_landmarks.settle(dug)
	for i: int in _rocks.size():
		_seat(_rocks[i], _built.rocks[i], dug)
	for i: int in _feature_nodes.size():
		_seat_feature(_feature_nodes[i], _built.features[i], dug)


## Hides a rock while a stone piece covers its footprint.
func cover(pieces: Dictionary[Vector2i, int]) -> void:
	_landmarks.cover(pieces)
	for i: int in _rocks.size():
		_rocks[i].visible = not covered_by(_built.rocks[i], pieces)
	for i: int in _feature_nodes.size():
		_feature_nodes[i].visible = not covered_by(_built.features[i]["shape"], pieces)


## Whether a rock is showing (not under stone).
func is_shown(index: int) -> bool:
	return _rocks[index].visible


## The top of a rock: its height over the highest ground under its footprint, so a
## slope or a dug neighbour cannot bury it.
static func top_y(rock: Vector4, dug: Dictionary[Vector2i, int]) -> float:
	var at := Vector2(rock.x, rock.y)
	var high: float = Terrain.height(at, dug)
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			high = maxf(high, Terrain.height(at + Vector2(x, z) * rock.z, dug))
	return high + rock.w


## Stretches the sphere so its top stands at `top_y` and it still reaches below the
## lowest ground (BURIED_SHARE of the span is under the foot), so no edge hangs.
func _seat(node: Node3D, rock: Vector4, dug: Dictionary[Vector2i, int]) -> void:
	var foot: float = ground_y(rock, dug)
	var top: float = top_y(rock, dug)
	var span: float = maxf(top - foot, rock.w) / (1.0 - BURIED_SHARE)
	node.scale = Vector3(rock.z, span, rock.z * 0.85)
	node.position.y = top - span


# [PLACEHOLDER] Hover name for the crashed probe's mast.
const PROBE_MAST_HINT: String = "Crashed probe mast"

# [PLACEHOLDER] A tipped pod and one ring of split rocks around the pocket.
const PROBE_MAST_HEIGHT_M: float = 9.5
const PROBE_ROCK_OFFSETS: Array[Vector2] = [
	Vector2(-6.4, -1.8), Vector2(-4.5, -5.2), Vector2(0.8, -6.6),
	Vector2(5.5, -4.6), Vector2(7.0, 0.5), Vector2(4.4, 5.1),
	Vector2(0.1, 6.7), Vector2(-4.9, 4.5),
]


static func landmark_footprints() -> Dictionary[String, Rect2]:
	var pocket: Dictionary = DensityData.pockets(BiomeData.density(&"frost_flats"))[0]
	var at: Vector2 = pocket["at"]
	var out: Dictionary[String, Rect2] = {
		"ProbeMast": LandmarkDressing.footprint(at, Vector2(2.4, 0.9)),
		"CrashedProbe": LandmarkDressing.footprint(at + Vector2(-3.5, 0), Vector2(2.4, 1.85)),
	}
	for i: int in PROBE_ROCK_OFFSETS.size():
		out["SplitBoulder_%d" % i] = LandmarkDressing.footprint(at + PROBE_ROCK_OFFSETS[i], Vector2.ONE * 1.3)
	return out


func _build_landmarks() -> void:
	_landmarks = LandmarkDressing.new()
	_landmarks.name = "Landmarks"
	add_child(_landmarks)
	var feet: Dictionary[String, Rect2] = landmark_footprints()
	var pod: Node3D = _landmarks.place("CrashedProbe", feet["CrashedProbe"])
	var hull: Node3D = LandmarkDressing.model(pod, "drop_pod", 0.2)
	hull.rotation_degrees.z = 67.0
	hull.position = Vector3(1.6, -0.55, 0.0)
	var mast: Node3D = _landmarks.place("ProbeMast", feet["ProbeMast"])
	var pole := Node3D.new()
	pole.rotation_degrees.z = -12.0
	mast.add_child(pole)
	var cap: MeshInstance3D
	if CuteLook.enabled():
		cap = _cute_mast(pole)
	else:
		LandmarkDressing.primitive(pole, "box", Vector3(0.4, PROBE_MAST_HEIGHT_M, 0.4),
			Vector3.UP * (PROBE_MAST_HEIGHT_M * 0.5), Color(0.27, 0.31, 0.34), 0.0)
		cap = LandmarkDressing.primitive(pole, "box", Vector3(0.65, 0.36, 0.65),
			Vector3.UP * PROBE_MAST_HEIGHT_M, Color(0.95, 0.48, 0.19), 0.0)
	cap.name = "Cap"
	var glow := cap.material_override.duplicate() as StandardMaterial3D
	glow.emission_enabled = true
	glow.emission = glow.albedo_color
	glow.emission_energy_multiplier = 0.75
	cap.material_override = glow
	var mast_bounds := AABB(Vector3(-0.325, 0.0, -0.325),
		Vector3(0.65, PROBE_MAST_HEIGHT_M + 0.18, 0.65))
	LandmarkDressing.add_hint(mast, PROBE_MAST_HINT, mast_bounds, pole.transform)
	for i: int in PROBE_ROCK_OFFSETS.size():
		var label: String = "SplitBoulder_%d" % i
		var rock: Node3D = _landmarks.place(label, feet[label])
		rock.rotation.y = float(i) * 1.7
		var height: float = 1.2 + float(i % 3) * 0.23
		LandmarkDressing.primitive(rock, "rock", Vector3(1.25, height, 1.6),
			Vector3(-0.49, 0.22, 0.0), ROCK_COLOR)
		LandmarkDressing.primitive(rock, "rock", Vector3(1.0, height * 0.76, 1.45),
			Vector3(0.55, 0.16, -0.12), Color(0.67, 0.77, 0.83))


static func _cute_mast(pole: Node3D) -> MeshInstance3D:
	const CORAL := Color("#F4874C")
	const TEAL := Color("#46757B")
	LandmarkDressing.primitive(pole, "cylinder", Vector3(0.46, PROBE_MAST_HEIGHT_M - 0.3, 0.46),
		Vector3.UP * ((PROBE_MAST_HEIGHT_M - 0.3) * 0.5), Color("#FFE8B4"), 0.0)
	LandmarkDressing.primitive(pole, "cylinder", Vector3(0.62, 0.92, 0.62),
		Vector3.UP * 0.38, TEAL, 0.0)
	for height: float in [0.86, 3.6, 6.34, 8.82]:
		LandmarkDressing.primitive(pole, "cylinder", Vector3(0.56, 0.36, 0.56),
			Vector3.UP * height, CORAL, 0.0)
		LandmarkDressing.primitive(pole, "sphere", Vector3(0.64, 0.24, 0.64),
			Vector3.UP * (height + 0.16), Color("#FFC35D"), 0.0)
	LandmarkDressing.primitive(pole, "cylinder", Vector3(0.56, 0.2, 0.56),
		Vector3.UP * (PROBE_MAST_HEIGHT_M - 0.39), TEAL, 0.0)
	return LandmarkDressing.primitive(pole, "sphere", Vector3(0.65, 0.72, 0.65),
		Vector3.UP * (PROBE_MAST_HEIGHT_M - 0.18), CORAL, 0.0)
