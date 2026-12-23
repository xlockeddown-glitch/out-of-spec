class_name BasaltDressing
extends Node3D
## Steam vents on the Basalt Ridge (docs/design/biomes.md section 6, step 10): a few
## low dark rings that breathe a slow, thin puff. Scene dressing only: no collision,
## nothing to click, nothing saved or sent, no light nodes. Lane post caps glow
## when the ridge opens (docs/design/layout_density.md section 3). Every machine builds the same
## vents from the same list. A vent keeps off roads, the plot, pads and signs, every
## way in (4 m), fissures, rocks, built things and the ridge's lamps, and sits on the
## ground as dug leaves it. Every number is a stand-in [PLACEHOLDER].

## Where the vents are (x, z), all inside the ridge [PLACEHOLDER].
const VENTS: Array[Vector2] = [
	Vector2(36.0, -38.0),
	Vector2(46.0, -41.0),
	Vector2(52.0, -29.0),
	Vector2(44.0, -16.0),
	Vector2(34.0, -26.0),
]
## A vent's ring, in metres: how wide at the foot and the lip, and how tall.
const FOOT_RADIUS_M: float = 0.65
const LIP_RADIUS_M: float = 0.38
const RING_HEIGHT_M: float = 0.28
## A vent's footprint half-width for the clearance checks.
const VENT_HALF_M: float = 0.7
## A vent keeps this far from a built thing, rock or fissure edge, from a lamp, and
## from a way in.
const SPOT_CLEAR_M: float = 1.0
const LAMP_CLEAR_M: float = 1.5
const ENTRANCE_CLEAR_M: float = 4.0
## The puff: few, small and slow (CPU particles, no light).
const PUFF_COUNT: int = 8
const PUFF_LIFETIME_S: float = 3.0
const PUFF_RISE_M_S: float = 0.9
const PUFF_SIZE_M: float = 0.5
## Steam colour, neutral grey (Ryan Nov 27: "a bit greyer"; was 0.85/0.88/0.92) [PLACEHOLDER].
const PUFF_GREY: Color = Color(0.66, 0.66, 0.66)

static var _spots: Array[Vector2] = []
static var _spots_ready: bool = false
## The hill's natural plants, kept for the latest seed: HillDressing.plants() rebuilds the
## whole list on every call, and `clear` runs once per vent.
static var _plants: Array[HillDressing.Placed] = []
static var _plants_ready: bool = false
static var _plants_seed: int = 0
static var _spots_seed: int = 0

var _landmarks: LandmarkDressing

var _vents: Array[Node3D] = []
var _lane_caps: Array[MeshInstance3D] = []
var _lane_unlit_material: StandardMaterial3D
var _lane_lit_material: StandardMaterial3D
var _flow: MeshInstance3D
var _flow_extras: Array[Node3D] = []
var _flow_day: int = -1
static var _flow_texture: ImageTexture
static var _cobbles: ImageTexture
var _lane_lit: bool = false


## The vents that pass the clearance rules, in list order. Kept for the latest seed.
static func spots(world_seed: int = GameState.world_seed) -> Array[Vector2]:
	if not _spots_ready or _spots_seed != world_seed:
		_spots = []  # not cleared: a caller may still hold the last seed's list
		for at: Vector2 in VENTS:
			if clear(at, world_seed):
				_spots.append(at)
		_spots_seed = world_seed
		_spots_ready = true
	return _spots


## Forget the worked-out spots (for tests that reload the table).
static func reset() -> void:
	_spots_ready = false
	_plants_ready = false


## The natural hill plants (shrubs and poppies), cached.
static func plants(world_seed: int = GameState.world_seed) -> Array[HillDressing.Placed]:
	if not _plants_ready or _plants_seed != world_seed:
		_plants = HillDressing.plants(world_seed)
		_plants_seed = world_seed
		_plants_ready = true
	return _plants


## Whether a vent may stand at `at`: inside the Basalt Ridge, off the plot, roads,
## pads and signs, a way in, a built thing, rock or fissure, and a lamp.
static func clear(at: Vector2, world_seed: int = GameState.world_seed) -> bool:
	if absf(at.x) > Terrain.HALF_M - 2.0 or absf(at.y) > Terrain.HALF_M - 2.0:
		return false
	if BiomeData.biome_at(at) != &"basalt_ridge":
		return false
	if absf(at.x) < BiomeData.PLOT_HALF_M + VENT_HALF_M and absf(at.y) < BiomeData.PLOT_HALF_M + VENT_HALF_M:
		return false
	if BiomeData.on_road(at):
		return false
	# Off the plazas (slice 335).
	if StationPlazas.near(at, VENT_HALF_M):
		return false
	for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1), Vector2.ZERO]:
		var point: Vector2 = at + corner * VENT_HALF_M
		var cell := Vector2i(floori(point.x / Terrain.CELL_M), floori(point.y / Terrain.CELL_M))
		if BiomeData.is_road_cell(cell) or BiomeMarkers.is_blocked_cell(cell):
			return false
	for box: Vector4 in BiomeData.spots(world_seed):
		if absf(at.x - box.x) < box.z + VENT_HALF_M + SPOT_CLEAR_M and absf(at.y - box.y) < box.w + VENT_HALF_M + SPOT_CLEAR_M:
			return false
	for id: StringName in BiomeData.ids():
		for zone: StringName in BiomeData.zones(id):
			var way: Variant = BiomeData.entrance_at(id, zone)
			if way is Vector2 and at.distance_to(way as Vector2) < ENTRANCE_CLEAR_M:
				return false
	for plant: HillDressing.Placed in plants(world_seed):
		if absf(at.x - plant.at.x) < plant.half_m() + VENT_HALF_M and absf(at.y - plant.at.z) < plant.half_m() + VENT_HALF_M:
			return false
	for lamp: Vector2 in RoadLamps.spots(&"basalt_ridge"):
		if at.distance_to(lamp) < LAMP_CLEAR_M:
			return false
	return true


func _ready() -> void:
	name = "BasaltDressing"
	build(GameState.dug)
	cover(GameState.stone_pieces)
	GameState.terrain_changed.connect(_on_terrain_changed)
	GameState.stone_changed.connect(_on_stone_changed)
	GameState.lab_xp_changed.connect(refresh)
	GameState.audit_completed.connect(_on_audit_completed)
	GameState.farm_loaded.connect(refresh)


func _on_audit_completed(_report: Dictionary) -> void:
	refresh()


## Lights the lane caps when the Basalt Ridge is open.
func refresh() -> void:
	_lane_lit = BiomeData.is_open(&"basalt_ridge", GameState.lab_level(), GameState.audit_log.size())
	for cap: MeshInstance3D in _lane_caps:
		cap.material_override = _lane_lit_material if _lane_lit else _lane_unlit_material


## Whether the lane caps are glowing.
func is_lane_lit() -> bool:
	return _lane_lit


## How many lane caps there are.
func lane_cap_count() -> int:
	return _lane_caps.size()


func _on_terrain_changed() -> void:
	settle(GameState.dug)


func _on_stone_changed() -> void:
	cover(GameState.stone_pieces)


func _process(_delta: float) -> void:
	var day: int = GameClock.get_day_index()
	if day == _flow_day:
		return
	_flow_day = day
	_apply_flow_season()


static func _vent_mesh(cute: bool) -> PrimitiveMesh:
	var ring_material := StandardMaterial3D.new()
	ring_material.roughness = 1.0
	if cute:
		ring_material.albedo_color = Color("#654654")
		var mound := SphereMesh.new()
		mound.radius = FOOT_RADIUS_M
		mound.height = RING_HEIGHT_M * 2.0
		mound.radial_segments = 24
		mound.rings = 12
		mound.material = ring_material
		return mound
	ring_material.albedo_color = Color(0.1, 0.1, 0.12)
	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = LIP_RADIUS_M
	ring_mesh.bottom_radius = FOOT_RADIUS_M
	ring_mesh.height = RING_HEIGHT_M
	ring_mesh.radial_segments = 8
	ring_mesh.rings = 1
	ring_mesh.material = ring_material
	return ring_mesh


## A raised clay lip leaves the darker centre visible under the steam.
static func _vent_lip() -> TorusMesh:
	var lip := TorusMesh.new()
	lip.inner_radius = 0.17
	lip.outer_radius = LIP_RADIUS_M
	lip.rings = 24
	lip.ring_segments = 10
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color("#AD7063")
	clay.roughness = 0.9
	lip.material = clay
	return lip


## Puts the vents in on the ground as `dug` leaves it.
func build(dug: Dictionary[Vector2i, int]) -> void:
	for child: Node in get_children():
		LandmarkDressing.release_hover(child)
		remove_child(child)
		child.queue_free()
	_vents.clear()
	_flow = null
	_flow_extras.clear()
	var cute := CuteLook.enabled()
	var ring_mesh := _vent_mesh(cute)
	var lip_mesh := _vent_lip() if cute else null
	var puff_material := StandardMaterial3D.new()
	puff_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	puff_material.billboard_keep_scale = true
	puff_material.vertex_color_use_as_albedo = true
	puff_material.albedo_color = Color("#F5EAE0") if cute else PUFF_GREY
	if cute:
		puff_material.albedo_texture = CuteLook._blob_texture()
		puff_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var puff_mesh := QuadMesh.new()
	puff_mesh.size = Vector2.ONE * (0.65 if cute else PUFF_SIZE_M)
	puff_mesh.material = puff_material
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	fade.add_point(0.2, Color(1, 1, 1, 0.55 if cute else 0.35))
	var index: int = 0
	for at: Vector2 in spots():
		var vent := Node3D.new()
		vent.name = "Vent_%d" % index
		vent.position = Vector3(at.x, ground_y(at, dug), at.y)
		var ring := MeshInstance3D.new()
		ring.name = "Ring"
		ring.mesh = ring_mesh
		vent.add_child(ring)
		if cute:
			var lip := MeshInstance3D.new()
			lip.mesh = lip_mesh
			lip.position.y = RING_HEIGHT_M - 0.03
			ring.add_child(lip)
		var puff := CPUParticles3D.new()
		if cute:
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.name = "Puff"
		puff.amount = PUFF_COUNT
		puff.lifetime = PUFF_LIFETIME_S
		puff.preprocess = PUFF_LIFETIME_S
		puff.mesh = puff_mesh
		puff.direction = Vector3.UP
		puff.spread = 12.0
		puff.gravity = Vector3.ZERO
		puff.initial_velocity_min = PUFF_RISE_M_S * 0.8
		puff.initial_velocity_max = PUFF_RISE_M_S * 1.2
		puff.scale_amount_min = 0.6
		puff.scale_amount_max = 1.8
		puff.color_ramp = fade
		puff.local_coords = false
		vent.add_child(puff)
		add_child(vent)
		_seat(vent, dug)
		_vents.append(vent)
		index += 1
	_build_landmarks()
	_landmarks.settle(dug)


## The lowest ground under a vent's ring at `at`, so no edge hangs in the air.
static func ground_y(at: Vector2, dug: Dictionary[Vector2i, int]) -> float:
	return HillDressing.lowest_under(at, Vector2.ONE * FOOT_RADIUS_M, dug)


## Where the lip of a vent at `at` is: RING_HEIGHT_M over the highest ground under the
## lip (and the middle), so a slope or a dug neighbour cannot bury the lip or the puff.
static func top_y(at: Vector2, dug: Dictionary[Vector2i, int]) -> float:
	var high: float = Terrain.height(at, dug)
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			high = maxf(high, Terrain.height(at + Vector2(x, z) * LIP_RADIUS_M, dug))
	return high + RING_HEIGHT_M


## Whether stone covers any cell under a vent's foot at `at`.
static func covered_by(at: Vector2, pieces: Dictionary[Vector2i, int]) -> bool:
	var first: Vector2i = Terrain.cell_at(at - Vector2.ONE * FOOT_RADIUS_M)
	var last: Vector2i = Terrain.cell_at(at + Vector2.ONE * FOOT_RADIUS_M)
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			if pieces.has(Vector2i(x, z)):
				return true
	return false


## How many vents there are.
func vent_count() -> int:
	return _vents.size()


## Re-seats every vent on the ground as `dug` leaves it.
func settle(dug: Dictionary[Vector2i, int]) -> void:
	_landmarks.settle(dug)
	for vent: Node3D in _vents:
		_seat(vent, dug)


## Hides a vent, and stops its puff, while a stone piece covers its foot; shows it again
## when the stone is taken up.
func cover(pieces: Dictionary[Vector2i, int]) -> void:
	_landmarks.cover(pieces)
	for vent: Node3D in _vents:
		var shown: bool = not covered_by(Vector2(vent.position.x, vent.position.z), pieces)
		vent.visible = shown
		(vent.get_node("Puff") as CPUParticles3D).emitting = shown


## Whether a vent is showing (not under stone).
func is_shown(index: int) -> bool:
	return _vents[index].visible


## Sets a vent's foot on the lowest ground, its ring up to the lip, and its puff at the lip.
func _seat(vent: Node3D, dug: Dictionary[Vector2i, int]) -> void:
	var at := Vector2(vent.position.x, vent.position.z)
	var foot: float = ground_y(at, dug)
	var height: float = maxf(top_y(at, dug) - foot, RING_HEIGHT_M)
	vent.position.y = foot
	var ring := vent.get_node("Ring") as MeshInstance3D
	ring.scale = Vector3(1.0, height / RING_HEIGHT_M, 1.0)
	# Bury the lower half of the mound so its widest part meets the ground.
	ring.position = Vector3.ZERO if ring.mesh is SphereMesh else Vector3(0.0, height * 0.5, 0.0)
	(vent.get_node("Puff") as Node3D).position = Vector3(0.0, height, 0.0)


# [PLACEHOLDER] Hover names for the clearing and the rover lane's posts.
const COOLED_FLOW_HINT: String = "Cooled lava flow"
const LANE_POST_HINT: String = "Lane post: the rover lane to the Basalt field"

# [PLACEHOLDER] The plates are inset from the clearing edge to leave the existing vents exposed.
const FLOW_RADIUS_M: float = 5.5
const LANE_MARK_HALF_M: float = 0.23
const LANE_MARK_SPACING_M: float = 5.0
const LANE_MARK_START_M: float = 7.0


static func landmark_footprints(lane_override: Dictionary = {}) -> Dictionary[String, Rect2]:
	var density: Dictionary = BiomeData.density(&"basalt_ridge")
	var clearing: Dictionary = DensityData.clearings(density)[0]
	var lane: Dictionary = DensityData.lanes(density)[0] if lane_override.is_empty() else lane_override
	var out: Dictionary[String, Rect2] = {
		"CooledFlow": LandmarkDressing.footprint(clearing["at"], Vector2.ONE * FLOW_RADIUS_M),
	}
	var points: Array = lane["points"]
	var half: float = lane["half_m"]
	var distance: float = LANE_MARK_START_M
	var index: int = 0
	for i: int in range(points.size() - 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var forward: Vector2 = a.direction_to(b)
		var edge: Vector2 = forward.orthogonal() * half
		var length: float = a.distance_to(b)
		while distance <= length:
			for side: int in [-1, 1]:
				var at: Vector2 = a + forward * distance + edge * side
				# Posts that would stand on the cooled-flow plates are left out.
				if at.distance_to(clearing["at"]) <= FLOW_RADIUS_M + LANE_MARK_HALF_M + 1.0:
					continue
				var foot: Rect2 = LandmarkDressing.footprint(at, Vector2.ONE * LANE_MARK_HALF_M)
				if lane_override.is_empty() and not _lane_marker_clear(foot, points, half):
					continue
				out["LaneMarker_%d_%d" % [index, side]] = foot
			index += 1
			distance += LANE_MARK_SPACING_M
		distance -= length
	return out


## Bends can put a marker inside another segment, and the new lane passes a way in.
static func _lane_marker_clear(foot: Rect2, points: Array, half: float) -> bool:
	var at: Vector2 = foot.get_center()
	# Posts stay out of the turning circle at each lane end, by the post's half-diagonal.
	var circle: float = BigScatter.TURN_RADIUS_M + LANE_MARK_HALF_M * sqrt(2.0)
	for end: Vector2 in [points.front(), points.back()]:
		if at.distance_to(end) < circle:
			return false
	for i: int in range(points.size() - 1):
		var gap: float = BiomeData.segment_gap(at, points[i], points[i + 1])
		if gap < half and not is_equal_approx(gap, half):
			return false
	for zone: StringName in BiomeData.zones(&"basalt_ridge"):
		var entrance: Variant = BiomeData.entrance_at(&"basalt_ridge", zone)
		if entrance is Vector2 and foot.grow(ENTRANCE_CLEAR_M).has_point(entrance):
			return false
	return true


func _build_landmarks() -> void:
	_lane_caps.clear()
	var cute := CuteLook.enabled()
	var globe: SphereMesh
	if cute:
		globe = SphereMesh.new()
		globe.radius = 0.165
		globe.height = 0.24
		globe.radial_segments = 16
		globe.rings = 8
	if _lane_unlit_material == null:
		# Lane cap colours and glow strength [PLACEHOLDER].
		_lane_unlit_material = StandardMaterial3D.new()
		_lane_lit_material = StandardMaterial3D.new()
		_lane_lit_material.albedo_color = Color(0.92, 0.62, 0.27)
		_lane_lit_material.emission_enabled = true
		_lane_lit_material.emission = Color(1.0, 0.7, 0.3)
		_lane_lit_material.emission_energy_multiplier = 2.0
	_lane_unlit_material.albedo_color = Color("#ED8750") if cute else Color(0.32, 0.21, 0.10)
	_landmarks = LandmarkDressing.new()
	_landmarks.name = "Landmarks"
	add_child(_landmarks)
	var feet: Dictionary[String, Rect2] = landmark_footprints()
	for label: String in feet:
		var piece: Node3D = _landmarks.place(label, feet[label])
		if label == "CooledFlow":
			_flow_surface(piece)
		elif label.begins_with("LaneMarker_"):
			var cap: MeshInstance3D
			if cute:
				LandmarkDressing.primitive(piece, "cylinder", Vector3(0.28, 0.17, 0.28),
					Vector3.UP * 0.02, Color("#664653"))
				LandmarkDressing.primitive(piece, "cylinder", Vector3(0.21, 0.29, 0.21),
					Vector3.UP * 0.24, CuteLook.CLAY)
				LandmarkDressing.primitive(piece, "cylinder", Vector3(0.32, 0.07, 0.32),
					Vector3.UP * 0.37, Color("#F1B553"))
				cap = MeshInstance3D.new()
				cap.mesh = globe
				cap.position.y = 0.46
				cap.visibility_range_end = LandmarkDressing.RANGE_M
				piece.add_child(cap)
			else:
				LandmarkDressing.primitive(piece, "box", Vector3(0.23, 0.55, 0.23),
					Vector3.UP * 0.21, Color(0.27, 0.28, 0.32))
				cap = LandmarkDressing.primitive(piece, "box", Vector3(0.33, 0.12, 0.33),
					Vector3.UP * 0.52, _lane_unlit_material.albedo_color)
			cap.name = "Cap"
			_lane_caps.append(cap)
			LandmarkDressing.add_hint(piece, LANE_POST_HINT,
				AABB(Vector3(-0.165, -0.065, -0.165), Vector3(0.33, 0.645, 0.33)))
	refresh()


# [PLACEHOLDER] Cooled crust with a lighter rim and dark cracks.
const FLOW_CRUST := Color(0.20, 0.21, 0.24)
const FLOW_RIM := Color(0.40, 0.42, 0.46)
const FLOW_ROUGHNESS: float = 0.86
const FLOW_TEXELS: int = 128
const FLOW_GRAIN_SALT: int = 313
const FLOW_GRAIN_DARKNESS: float = 0.30
const FLOW_CRACK_WIDTH: float = 0.065
const FLOW_CRACK_SWEEP := Vector2(0.09, 0.12)
const FLOW_CRACK_WARP: float = 0.16
const FLOW_CRACK_WARP_AMPLITUDE: float = 0.55
const FLOW_CRACK_DARKNESS: float = 0.52
const FLOW_HINT_HEIGHT_M: float = 1.6
## Rubble and a column sitting on the crust. Offsets are metres from the clearing centre.
const FLOW_BITS: Array[Dictionary] = [
	{"file": "env_basalt_rubble_variant", "at": Vector2(1.8, -1.1), "voxel_m": 0.14, "yaw": 18.0},
	{"file": "basalt_column_cluster", "at": Vector2(-2.4, 1.2), "voxel_m": 0.11, "yaw": -24.0},
	{"file": "env_basalt_rubble_variant", "at": Vector2(-0.6, 2.6), "voxel_m": 0.12, "yaw": 40.0},
	{"file": "zone_basalt_pillar_stub", "at": Vector2(0.9, 1.0), "voxel_m": 0.16, "yaw": 7.0},
]


## Match the ground's metre grid and triangle edges so the plates never form a
## visual step across the rover lane on the sloped ridge.
func _flow_surface(piece: Node3D) -> void:
	_flow_extras.clear()
	var at := Vector2(piece.position.x, piece.position.z)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cute := CuteLook.enabled()
	if cute:
		_rounded_flow(surface, at, piece.position.y)
		_flow_stones(surface, at, piece.position.y)
	else:
		_crust_tiles(surface, at, piece.position.y)
	surface.index()
	surface.generate_normals()
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = not cute
	material.roughness = FLOW_ROUGHNESS
	material.albedo_texture = _cobble_texture() if cute else _crust_texture()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if cute else BaseMaterial3D.TEXTURE_FILTER_NEAREST
	floor_mesh.material_override = material
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_mesh.visibility_range_end = LandmarkDressing.RANGE_M
	piece.add_child(floor_mesh)
	_flow = floor_mesh
	for bit: Dictionary in FLOW_BITS:
		var spot: Vector2 = bit["at"]
		var model: Node3D = LandmarkDressing.model(piece, bit["file"], bit["voxel_m"])
		if model == null:
			continue
		var ground: float = Terrain.height(at + spot, {}, true) - piece.position.y
		model.position = Vector3(spot.x, ground, spot.y)
		model.rotation_degrees.y = bit["yaw"]
		_flow_extras.append(model)
	_apply_flow_season()
	# The hover box is solid, so its footprint must not follow the drawn outline.
	var footprint: Mesh = floor_mesh.mesh
	if cute:
		var plain := SurfaceTool.new()
		plain.begin(Mesh.PRIMITIVE_TRIANGLES)
		_crust_tiles(plain, at, piece.position.y)
		footprint = plain.commit()
	var bounds: AABB = floor_mesh.transform * footprint.get_aabb()
	bounds.size.y += FLOW_HINT_HEIGHT_M
	LandmarkDressing.add_hint(piece, COOLED_FLOW_HINT, bounds)


static func _crust_tiles(surface: SurfaceTool, at: Vector2, base_y: float) -> void:
	var limit: int = floori(FLOW_RADIUS_M)
	for z: int in range(-limit, limit):
		for x: int in range(-limit, limit):
			var tile := Vector2(x, z)
			if (tile + Vector2.ONE * 0.5).length() > FLOW_RADIUS_M - 0.5:
				continue
			for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				var offset: Vector2 = tile + corner
				var height: float = Terrain.height(at + offset, {}, true) - base_y
				surface.set_color(FLOW_CRUST.lerp(FLOW_RIM, clampf(offset.length() / FLOW_RADIUS_M, 0.0, 1.0)))
				surface.set_uv(Vector2.ONE * 0.5 + offset / (ceilf(FLOW_RADIUS_M) * 2.0))
				surface.add_vertex(Vector3(offset.x, height + LandmarkDressing.PAINT_LIFT_M, offset.y))


static func _flow_radius(angle: float) -> float:
	return FLOW_RADIUS_M - 0.5 + 0.29 * sin(5.0 * angle) + 0.16 * cos(9.0 * angle)


## Clip each ground triangle to the same scalloped outline. Interpolate on its
## plane so even the cut edges keep exactly the paint lift above the slope.
static func _rounded_flow(surface: SurfaceTool, at: Vector2, base_y: float) -> void:
	var outline := PackedVector2Array()
	for i: int in 96:
		var angle := TAU * i / 96.0
		# Short of the stones, so that they and not the dark bed end the flow.
		outline.append(Vector2.from_angle(angle) * (_flow_radius(angle) - 0.55))
	var limit := ceili(FLOW_RADIUS_M)
	for z: int in range(-limit, limit):
		for x: int in range(-limit, limit):
			for step: float in [1.0, -1.0]:
				var origin := Vector2(x, z) if step > 0 else Vector2(x + 1, z + 1)
				var right := origin + Vector2.RIGHT * step
				var down := origin + Vector2.DOWN * step
				var tri := PackedVector2Array([origin, right, down])
				for patch: PackedVector2Array in Geometry2D.intersect_polygons(tri, outline):
					var h := Terrain.height(at + origin, {}, true)
					var slope := Vector2(Terrain.height(at + right, {}, true) - h,
							Terrain.height(at + down, {}, true) - h) * step
					for index: int in Geometry2D.triangulate_polygon(patch):
						var offset := patch[index]
						var y := h + slope.dot(offset - origin) - base_y
						surface.set_uv(Vector2.ONE * 0.5 + offset / (limit * 2.0))
						surface.add_vertex(Vector3(offset.x, y + LandmarkDressing.PAINT_LIFT_M, offset.y))


const COBBLE_PERIOD := Vector2(1.0, 1.73205)
## [PLACEHOLDER] Rings of a cobble: how much of its cell each spans, and how high it stands, m.
const COBBLE_RINGS: Array[Vector2] = [Vector2(0.485, -0.12), Vector2(0.475, 0.07), Vector2(0.39, 0.15), Vector2(0.22, 0.20)]


static func _cobble_warp(p: Vector2) -> Vector2:
	return Vector2(sin(p.y * 2.1 + p.x), cos(p.x * 2.4 - p.y)) * 0.105


## A domed stone on every cell of the cobble texture, so the flow has real tops and real gaps (slice 470).
static func _flow_stones(surface: SurfaceTool, at: Vector2, base_y: float) -> void:
	const SIDES := 10
	var width: float = ceilf(FLOW_RADIUS_M) * 2.0
	for i: int in range(-2, 22):
		for j: int in range(-2, 14):
			var cell := Vector2(i, j) * 0.5 * COBBLE_PERIOD
			if (i + j) % 2 != 0:
				continue
			var ring_points: Array[PackedVector2Array] = []
			var roll: int = VoxelRock.hash_int(i, 1, j, 357)
			var tall: float = 0.75 + (roll % 100) * 0.0065
			var middle: Vector2 = _cobble_offset(cell, width)
			var inset: float = _flow_radius(middle.angle()) - middle.length()
			# The edge is broken: some of its stones are gone.
			if inset < 0.25 or (inset < 1.1 and roll % 7 == 0):
				continue
			for ring: Vector2 in COBBLE_RINGS:
				var points := PackedVector2Array()
				for k: int in SIDES:
					var way := Vector2.from_angle(TAU * k / SIDES)
					# Between a hexagon and a circle, as the texture is.
					var hex: float = 1.0 / maxf(absf(way.x), way.abs().dot(Vector2(0.5, 0.866025)))
					points.append(_cobble_offset(cell + way * ring.x * lerpf(1.0, hex, 0.6), width))
				ring_points.append(points)
			for k: int in SIDES:
				var next: int = (k + 1) % SIDES
				for r: int in COBBLE_RINGS.size() - 1:
					for corner: Vector2i in [Vector2i(r, k), Vector2i(r, next), Vector2i(r + 1, k), Vector2i(r, next), Vector2i(r + 1, next), Vector2i(r + 1, k)]:
						_cobble_point(surface, at, base_y, ring_points[corner.x][corner.y], COBBLE_RINGS[corner.x].y * tall, width)
				_cobble_point(surface, at, base_y, ring_points[-1][k], COBBLE_RINGS[-1].y * tall, width)
				_cobble_point(surface, at, base_y, ring_points[-1][next], COBBLE_RINGS[-1].y * tall, width)
				_cobble_point(surface, at, base_y, middle, 0.215 * tall, width)


## Where the texture shows the point `p` of its unwarped cells, in metres from the flow's middle.
static func _cobble_offset(p: Vector2, width: float) -> Vector2:
	var at := p
	for i: int in 5:
		at = p - _cobble_warp(at)
	return (at / 8.0 - Vector2.ONE * 0.5) * width


static func _cobble_point(surface: SurfaceTool, at: Vector2, base_y: float, offset: Vector2, lift: float, width: float) -> void:
	surface.set_uv(Vector2.ONE * 0.5 + offset / width)
	surface.add_vertex(Vector3(offset.x, Terrain.height(at + offset, {}, true) - base_y + lift, offset.y))


## Warp a staggered hex grid, then soften each column's corners towards a circle.
## All relief is painted into the texture, including the sunward bevel.
static func _cobble_texture() -> ImageTexture:
	if _cobbles != null:
		return _cobbles
	const SIZE := 384
	const PERIOD := COBBLE_PERIOD
	const SEAM := Color8(52, 53, 74)
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for z: int in SIZE:
		for x: int in SIZE:
			var uv := (Vector2(x, z) + Vector2.ONE * 0.5) / SIZE
			var offset := (uv - Vector2.ONE * 0.5) * (ceilf(FLOW_RADIUS_M) * 2.0)
			var inset := _flow_radius(offset.angle()) - offset.length()
			var p := uv * 8.0
			p += _cobble_warp(p)
			var a := p.posmodv(PERIOD) - PERIOD * 0.5
			var b := (p + PERIOD * 0.5).posmodv(PERIOD) - PERIOD * 0.5
			var local := a if a.length_squared() < b.length_squared() else b
			var cell := (p - local) * 2.0
			var tone := VoxelRock.hash_int(roundi(cell.x), 0, roundi(cell.y), 357) % 100
			var top := Color("#464B62").lerp(Color("#62647C"), tone / 100.0)
			var hex := maxf(absf(local.x), local.abs().dot(Vector2(0.5, 0.866025)))
			var radius := lerpf(hex, local.length(), 0.45)
			var light := 0.5 - local.dot(Vector2(0.45, 0.8))
			var bevel := top.darkened(0.10).lerp(top.lightened(0.16), light)
			var stone := top.lerp(bevel, smoothstep(0.29, 0.43, radius))
			var seam := smoothstep(0.435, 0.51, radius)
			image.set_pixel(x, z, SEAM.lerp(stone, (1.0 - seam) * smoothstep(0.0, 0.15, inset)))
	image.generate_mipmaps()
	_cobbles = ImageTexture.create_from_image(image)
	return _cobbles


static func _crust_texture() -> ImageTexture:
	if _flow_texture == null:
		var image := Image.create(FLOW_TEXELS, FLOW_TEXELS, false, Image.FORMAT_RGB8)
		for z: int in FLOW_TEXELS:
			for x: int in FLOW_TEXELS:
				var grain: float = float(VoxelRock.hash_int(x, 0, z, FLOW_GRAIN_SALT) % 256) / 255.0
				var tone: Color = Color.WHITE.darkened(grain * FLOW_GRAIN_DARKNESS)
				var fissure: float = sin(x * FLOW_CRACK_SWEEP.x + z * FLOW_CRACK_SWEEP.y) + sin(z * FLOW_CRACK_WARP) * FLOW_CRACK_WARP_AMPLITUDE
				if absf(fissure) < FLOW_CRACK_WIDTH:
					tone = tone.darkened(FLOW_CRACK_DARKNESS)
				image.set_pixel(x, z, tone)
		_flow_texture = ImageTexture.create_from_image(image)
	return _flow_texture


func _apply_flow_season() -> void:
	if not is_instance_valid(_flow):
		return
	var season: StringName = EnvScatter.season_for_day(GameClock.get_day_index())
	var tint: Color = HillDressing.SEASON_TINT.get(season, Color(0.0, 0.0, 0.0, 0.0))
	var overlay: Material = OccluderFade.overlay_material(tint) if tint.a > 0.001 else null
	_flow.material_overlay = overlay
	for extra: Node3D in _flow_extras:
		if not is_instance_valid(extra):
			continue
		for node: Node in extra.find_children("*", "MeshInstance3D", true, false):
			(node as GeometryInstance3D).material_overlay = overlay
