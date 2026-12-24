class_name AquiferLook
extends RefCounted
## The Flooded Aquifer's look (feat/aquifer-look): wet dark teal-grey rock
## palette, slick dark floor, pale mineral streaks, pipe-green rusted pumps and
## valves, still tinted water with named alpha constants, deterministic
## coordinate hash, cached read-only materials isolated from TunnelLook, fresh
## unique materials for per-pool water, and primitive-mesh builders (boxes and
## cylinders only). Every colour, size, roughness, alpha, and hash choice is a
## [PLACEHOLDER].

## Wet dark teal-grey rock, slick dark floor, and pale mineral streak palette [PLACEHOLDER].
const ROCK_TINT := Color(0.62, 0.76, 0.74)
const ROCK_ROUGHNESS: float = 0.48
const WET_ROCK_METALLIC: float = 0.06
const WET_ROCK_DARK := Color(0.10, 0.16, 0.18)
const WET_ROCK_MID := Color(0.16, 0.24, 0.26)
const WET_ROCK_TEAL := Color(0.14, 0.27, 0.29)
const ARCH_WET_STONE := Color(0.13, 0.21, 0.23)
const ARCH_TRIM_TEAL := Color(0.20, 0.34, 0.33)
const ARCH_TRIM_ROUGHNESS: float = 0.56
const BRACKET_ROUGHNESS: float = 0.62

const FLOOR_SLICK := Color(0.26, 0.35, 0.36)
const FLOOR_PUDDLE := Color(0.19, 0.28, 0.30)
## Pale band around each pool, and pool label colour [PLACEHOLDER].
const POOL_SHORE := Color(0.62, 0.76, 0.72)
## The pool's shore: wet rock, darker rock, paler rock and a stone with mineral crust. And its shelf.
const POOL_ROCK_TONES: Array[Color] = [Color(0.29, 0.41, 0.42), Color(0.19, 0.29, 0.32), Color(0.36, 0.48, 0.47), Color(0.25, 0.36, 0.38), Color(0.56, 0.66, 0.62)]
const POOL_SHELF := Color(0.30, 0.61, 0.61)
const POOL_LABEL := Color(0.86, 1.0, 0.96)
const POOL_LABEL_OUTLINE := Color(0.02, 0.07, 0.08)
const FLOOR_ROUGHNESS: float = 0.34

const MINERAL_STREAK := Color(0.70, 0.78, 0.74)
const MINERAL_CALCITE := Color(0.79, 0.84, 0.79)
const MINERAL_ROUGHNESS: float = 0.78

## Pipe-green rusted pumps, valves, and industrial plumbing palette [PLACEHOLDER].
const PIPE_GREEN := Color(0.22, 0.39, 0.33)
const PIPE_GREEN_DARK := Color(0.15, 0.27, 0.23)
const RUST_OXIDE := Color(0.46, 0.24, 0.15)
const VALVE_WHEEL_RUST := Color(0.58, 0.22, 0.16)
const IRON_DARK := Color(0.13, 0.16, 0.17)
const BRASS_TARNISHED := Color(0.48, 0.42, 0.24)
const HOSE_RUBBER := Color(0.17, 0.20, 0.22)
const GAUGE_FACE := Color(0.78, 0.82, 0.76)
const LABEL_TEAL: Color = ScopeTheme.TEAL
const LABEL_WARN: Color = ScopeTheme.RED

## Still water with faint teal surface tint, alphas, roughness, and damp silt [PLACEHOLDER].
const WATER_SHALLOW := Color(0.18, 0.49, 0.52)
const WATER_DEEP := Color(0.06, 0.20, 0.26)
const WATER_SURFACE_TINT := Color(0.32, 0.64, 0.65)
const WATER_SHALLOW_ALPHA: float = 0.66
const WATER_DEEP_ALPHA: float = 0.86
const SEAL_SHEET_ALPHA: float = 0.44
const WATER_SHALLOW_ROUGHNESS: float = 0.22
const WATER_DEEP_ROUGHNESS: float = 0.16
const WATER_METALLIC: float = 0.08
const SILT_DAMP := Color(0.22, 0.24, 0.23)
const SILT_DARK := Color(0.15, 0.17, 0.17)
const SILT_ROUGHNESS: float = 0.68

## Cavern & pool accent light tuning (at most 2 new lights per scene) [PLACEHOLDER].
const POOL_GLOW_COLOR := Color(0.34, 0.76, 0.74)
const HUB_POOL_LIGHT_ENERGY: float = 0.6
const HUB_POOL_LIGHT_RANGE_M: float = 8.0
const CAVERN_LIGHT_COLOR := Color(0.38, 0.72, 0.70)
const CAVERN_LIGHT_ENERGY: float = 0.55
const CAVERN_LIGHT_RANGE_M: float = 9.0

## Default prop proportions, in metres [PLACEHOLDER].
const STALACTITE_COUNT_DEFAULT: int = 5
const STALACTITE_CORNICE_H: float = 0.14
const PIPE_RADIUS_M: float = 0.12
const PIPE_FLANGE_RADIUS_M: float = 0.17
const PIPE_BRACKET_STEP_M: float = 2.2
const MINERAL_STREAK_THICKNESS_M: float = 0.035

## Cached read-only materials isolated from TunnelLook's caches.
static var _flat_cache: Dictionary = {}
static var _pool_rock_mat: StandardMaterial3D
static var _pool_tint_mat: StandardMaterial3D
static var _glow_cache: Dictionary = {}


## Deterministic integer hash from coordinates and salt (no global RNG) [PLACEHOLDER].
static func hash_int(x: int, y: int, salt: int = 0) -> int:
	var h: int = (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
	h = ((h >> 16) ^ h) * 0x45d9f3b
	return absi((h >> 16) ^ h)


## Cached read-only StandardMaterial3D for `color` and `roughness` [PLACEHOLDER].
static func flat_mat(color: Color, roughness: float = TunnelLook.MATTE_ROUGHNESS) -> StandardMaterial3D:
	var key: String = "%s|%.2f" % [color.to_html(true), roughness]
	if _flat_cache.has(key):
		return _flat_cache[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	_flat_cache[key] = material
	return material


## Fresh (uncached) StandardMaterial3D for callers that need per-instance isolation
## (e.g. drained silt slabs) [PLACEHOLDER].
static func flat_mat_unique(color: Color, roughness: float = TunnelLook.MATTE_ROUGHNESS) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


## The sheet of water an open seal lets over a room's floor: `box` is all it may cover, x and z. Its edge wanders
## inside the box and thins out to nothing, paler where the water is shallow, so it lies like water and not like a card.
static func seal_sheet(box: Rect2, salt: int) -> MeshInstance3D:
	# How far in from the edge each ring lies, m, and its color.
	const RINGS: Array[float] = [0.0, 0.16, 0.5, 1.3]
	const THICK: Array[float] = [0.0, 1.35, 1.1, 1.0]
	const AROUND: int = 96
	var half: Vector2 = box.size * 0.5
	var bend: float = minf(4.0, minf(half.x, half.y) * 0.75)
	var wander: float = minf(1.9, bend * 0.5)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var index := PackedInt32Array()
	for i: int in AROUND:
		var turn: float = TAU * i / AROUND
		# A box with round corners: the direction out, pushed to the corner arc it belongs to.
		var out := Vector2(cos(turn), sin(turn))
		var reach := Vector2(half.x * clampf(out.x * 1.45, -1.0, 1.0), half.y * clampf(out.y * 1.45, -1.0, 1.0))
		var heart: Vector2 = reach.clamp(-half + Vector2.ONE * bend, half - Vector2.ONE * bend)
		var way: Vector2 = (reach - heart).normalized()
		var wave: float = 0.5 + 0.27 * sin(turn * 7.0 + salt * 1.7) + 0.17 * sin(turn * 12.0 - salt) + 0.06 * sin(turn * 23.0 + 2.0)
		for ring: int in RINGS.size():
			var at: Vector2 = heart + way * (bend - wander * wave - RINGS[ring])
			points.append(Vector3(at.x, 0.0, at.y))
			normals.append(Vector3.UP)
			var tint: Color = POOL_SHORE.lerp(WATER_SHALLOW, [0.0, 0.25, 0.8, 1.0][ring])
			tints.append(Color(tint, SEAL_SHEET_ALPHA * THICK[ring]))
			if ring > 0:
				var a: int = i * 4 + ring - 1
				var b: int = (i + 1) % AROUND * 4 + ring - 1
				index.append_array([a, b, b + 1, a, b + 1, a + 1])
		index.append_array([i * 4 + 3, (i + 1) % AROUND * 4 + 3, AROUND * 4])
	points.append(Vector3.ZERO)
	normals.append(Vector3.UP)
	tints.append(Color(WATER_SHALLOW, SEAL_SHEET_ALPHA))
	var parts: Array = []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = points
	parts[Mesh.ARRAY_NORMAL] = normals
	parts[Mesh.ARRAY_COLOR] = tints
	parts[Mesh.ARRAY_INDEX] = index
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	var water: StandardMaterial3D = water_mat(Color.WHITE, WATER_SHALLOW_ROUGHNESS, 1.0)
	water.vertex_color_use_as_albedo = true
	water.vertex_color_is_srgb = true
	var middle: Vector2 = box.get_center()
	return TunnelLook.part(made, Vector3(middle.x, 0.0275, middle.y), water)


## Fresh (uncached) translucent still-water StandardMaterial3D with faint surface
## tint so draining or mutating one pool never leaks into another [PLACEHOLDER].
static func water_mat(color: Color, roughness: float, alpha: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color.r, color.g, color.b, alpha)
	material.roughness = roughness
	material.metallic = WATER_METALLIC
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


## Cached emissive StandardMaterial3D isolated from TunnelLook's cache [PLACEHOLDER].
static func glow_mat(color: Color, energy: float) -> StandardMaterial3D:
	var key: String = "%s|%.3f" % [color.to_html(true), energy]
	if _glow_cache.has(key):
		return _glow_cache[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color.darkened(0.45)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	_glow_cache[key] = material
	return material


static func _tapered_cylinder(top_radius: float, bottom_radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 8
	return mesh


## Dripping wet-rock and pale-mineral stalactite cluster anchored at `at`
## (hanging downward in -Y), built from boxes and tapered cylinders (visual only,
## no collision) [PLACEHOLDER].
static func add_stalactite_cluster(parent: Node3D, at: Vector3, width_m: float = 2.8, max_drop_m: float = 0.95, rot_y_deg: float = 0.0) -> Node3D:
	var cluster := Node3D.new()
	cluster.name = &"StalactiteCluster"
	cluster.position = at
	cluster.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	var rock_mat: Material = flat_mat(WET_ROCK_MID, ROCK_ROUGHNESS)
	var dark_mat: Material = flat_mat(WET_ROCK_DARK, ROCK_ROUGHNESS)
	var mineral_mat: Material = flat_mat(MINERAL_STREAK, MINERAL_ROUGHNESS)
	var drip_mat: Material = flat_mat(WATER_SURFACE_TINT, WATER_SHALLOW_ROUGHNESS)

	# Wet rock ceiling shelf + mineral crust lip.
	cluster.add_child(TunnelLook.part(
		TunnelLook.box(Vector3(width_m, STALACTITE_CORNICE_H, 0.30)),
		Vector3(0.0, -STALACTITE_CORNICE_H * 0.5, 0.0),
		dark_mat
	))
	cluster.add_child(TunnelLook.part(
		TunnelLook.box(Vector3(width_m * 0.86, 0.04, 0.34)),
		Vector3(0.0, -STALACTITE_CORNICE_H - 0.01, 0.0),
		mineral_mat
	))

	var count: int = maxi(STALACTITE_COUNT_DEFAULT, int(round(width_m / 0.48)))
	var span: float = maxf(width_m - 0.32, 0.4)
	for i: int in count:
		var h: int = hash_int(i + roundi(at.x * 3.0), roundi(at.z * 3.0), 61 + i)
		var frac: float = float(h % 100) / 100.0
		var t: float = float(i) / float(maxi(count - 1, 1)) - 0.5
		var x: float = t * span
		var z_off: float = ((float((h / 7) % 11) / 10.0) - 0.5) * 0.14
		var drop: float = max_drop_m * (0.40 + 0.60 * frac)
		var top_r: float = 0.055 + 0.05 * frac
		var body_mat: Material = mineral_mat if (i % 3 == 0) else rock_mat
		cluster.add_child(TunnelLook.part(
			_tapered_cylinder(top_r, 0.014, drop),
			Vector3(x, -STALACTITE_CORNICE_H - drop * 0.5, z_off),
			body_mat
		))
		if i % 2 == 0:
			# Mineral drip tip at the bottom of alternating stalactites.
			cluster.add_child(TunnelLook.part(
				TunnelLook.cylinder(0.018, 0.08),
				Vector3(x, -STALACTITE_CORNICE_H - drop - 0.03, z_off),
				drip_mat
			))

	parent.add_child(cluster, true)
	return cluster


## Sheet-metal pump house on piers over the basin [PLACEHOLDER].
static func build_pump_house(at: Vector3) -> Node3D:
	var house := Node3D.new()
	house.name = "PumpHouse"
	house.position = at
	var iron: Material = flat_mat(IRON_DARK)
	for x: float in [-0.9, 0.9]:
		for z: float in [-0.65, 0.65]:
			house.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.24, 0.65, 0.24)),
					Vector3(x, 0.1, z), iron))
	house.add_child(TunnelLook.part(TunnelLook.box(Vector3(2.4, 1.65, 1.8)),
			Vector3(0.0, 1.2, 0.0), flat_mat(PIPE_GREEN_DARK)))
	house.add_child(TunnelLook.part(TunnelLook.box(Vector3(2.7, 0.18, 2.1)),
			Vector3(0.0, 2.1, 0.0), flat_mat(RUST_OXIDE)))
	house.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.75, 1.35, 0.08)),
			Vector3(-0.5, 1.1, 0.93), iron))
	house.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.34, 0.16, 0.12)),
			Vector3(-0.5, 1.9, 0.98), flat_mat(LABEL_TEAL)))
	add_pipe_run(house, Vector3(0.0, 0.0, 1.05), 2.2, 1.35)
	return house


## Rusted pipe-green drainage pipe run mounted along a tunnel wall: twin
## horizontal pipes, bolted flanges, iron wall brackets, rust collars, and a
## vertical standpipe elbow (visual only, no collision) [PLACEHOLDER].
static func add_pipe_run(parent: Node3D, at: Vector3, length_m: float = 5.4, height_m: float = 1.65, rot_y_deg: float = 0.0) -> Node3D:
	var run := Node3D.new()
	run.name = &"PipeRun"
	run.position = at
	run.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	var pipe_mat: Material = flat_mat(PIPE_GREEN, 0.56)
	var dark_pipe_mat: Material = flat_mat(PIPE_GREEN_DARK, 0.62)
	var rust_mat: Material = flat_mat(RUST_OXIDE, 0.84)
	var iron_mat: Material = flat_mat(IRON_DARK, 0.68)
	var brass_mat: Material = flat_mat(BRASS_TARNISHED, 0.52)

	# Upper main drainage pipe & lower return pipe running along local X.
	run.add_child(TunnelLook.part(
		TunnelLook.cylinder(PIPE_RADIUS_M, length_m),
		Vector3(0.0, height_m, 0.0),
		pipe_mat,
		Vector3(0.0, 0.0, 90.0)
	))
	run.add_child(TunnelLook.part(
		TunnelLook.cylinder(PIPE_RADIUS_M * 0.68, length_m),
		Vector3(0.0, height_m - 0.42, 0.04),
		dark_pipe_mat,
		Vector3(0.0, 0.0, 90.0)
	))

	# Vertical drop leg & rusted floor shoe at one end.
	var drop_x: float = -length_m * 0.44
	run.add_child(TunnelLook.part(
		TunnelLook.cylinder(PIPE_RADIUS_M * 0.92, height_m),
		Vector3(drop_x, height_m * 0.5, 0.0),
		pipe_mat
	))
	run.add_child(TunnelLook.part(
		TunnelLook.cylinder(PIPE_FLANGE_RADIUS_M + 0.05, 0.08),
		Vector3(drop_x, 0.04, 0.0),
		rust_mat
	))

	# Mounting brackets, bolted flanges, and oxidized rust collars along the span.
	var brackets: int = maxi(int(floor(length_m / PIPE_BRACKET_STEP_M)) + 1, 2)
	var span: float = maxf(length_m - 0.6, 0.6)
	for i: int in brackets:
		var t: float = float(i) / float(maxi(brackets - 1, 1)) - 0.5
		var bx: float = t * span
		var flange_mat: Material = rust_mat if (i % 2 == 0) else brass_mat
		run.add_child(TunnelLook.part(
			TunnelLook.cylinder(PIPE_FLANGE_RADIUS_M, 0.09),
			Vector3(bx, height_m, 0.0),
			flange_mat,
			Vector3(0.0, 0.0, 90.0)
		))
		run.add_child(TunnelLook.part(
			TunnelLook.box(Vector3(0.10, 0.72, 0.24)),
			Vector3(bx, height_m - 0.20, -0.10),
			iron_mat
		))

	parent.add_child(run, true)
	return run


## Vertical pale mineral seepage streak clinging to a wet rock wall (visual
## only, no collision) [PLACEHOLDER].
static func add_mineral_streak(parent: Node3D, at: Vector3, width_m: float = 1.4, height_m: float = 2.4, rot_y_deg: float = 0.0) -> Node3D:
	var streak := Node3D.new()
	streak.name = &"MineralStreak"
	streak.position = at
	streak.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	var pale_mat: Material = flat_mat(MINERAL_STREAK, MINERAL_ROUGHNESS)
	var calcite_mat: Material = flat_mat(MINERAL_CALCITE, MINERAL_ROUGHNESS)

	for i: int in 4:
		var h: int = hash_int(i + roundi(at.x * 2.0), roundi(at.z * 2.0), 149 + i)
		var ox: float = ((float(i) / 3.0) - 0.5) * (width_m * 0.78)
		var sh: float = height_m * (0.48 + 0.45 * (float(h % 100) / 100.0))
		var sw: float = 0.14 + 0.12 * (float((h / 11) % 10) / 10.0)
		var mat: Material = calcite_mat if (i % 2 == 0) else pale_mat
		streak.add_child(TunnelLook.part(
			TunnelLook.box(Vector3(sw, sh, MINERAL_STREAK_THICKNESS_M)),
			Vector3(ox, height_m - sh * 0.5, 0.0),
			mat
		))

	parent.add_child(streak, true)
	return streak


## The hub's walkway: four 1.6 m tiles end to end on the dry east rim of the basin
## (x 10.5, east of the pool's x 9 edge), long side along z. [x, z, rot_y_deg] each,
## fixed, no seed [PLACEHOLDER].
const WALKWAY_PATH: String = "res://assets/voxels/zone_aquifer_walkway.glb"
const WALKWAY_SIZE_M := Vector3(1.6, 0.8, 0.8)
const WALKWAY_SPOTS: Array[Vector3] = [
	Vector3(10.5, -10.2, 90.0),
	Vector3(10.5, -8.6, 90.0),
	Vector3(10.5, -7.0, 90.0),
	Vector3(10.5, -5.4, 90.0),
]


## One walkway tile on the floor at `at` (x, z used; y is 0), turned `rot_y_deg`. The model is
## scaled to WALKWAY_SIZE_M and its base sits on y 0. Null (nothing added) if the model is
## missing. Visual only, no collision [PLACEHOLDER].
static func add_walkway(parent: Node3D, at: Vector3, rot_y_deg: float, index: int = 0) -> Node3D:
	if not ResourceLoader.exists(WALKWAY_PATH, "PackedScene"):
		return null
	var scene := load(WALKWAY_PATH) as PackedScene
	if scene == null:
		return null
	var model: Node = scene.instantiate()
	var bounds := AABB()
	var found := false
	for instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if instance.mesh != null and instance.mesh.get_aabb().size.x > 0.0 and instance.mesh.get_aabb().size.y > 0.0 and instance.mesh.get_aabb().size.z > 0.0:
			bounds = instance.mesh.get_aabb()
			found = true
			break
	if not found or not (model is Node3D):
		model.free()
		return null
	var fit: Vector3 = WALKWAY_SIZE_M / bounds.size
	var holder := Node3D.new()
	holder.name = "AquiferWalkway%d" % index
	holder.position = Vector3(at.x, 0.0, at.z)
	holder.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	var centre: Vector3 = bounds.get_center()
	var inner := model as Node3D
	inner.scale = fit
	inner.position = Vector3(-centre.x * fit.x, -bounds.position.y * fit.y, -centre.z * fit.z)
	holder.add_child(inner)
	parent.add_child(holder, true)
	return holder


## The shore of a pool: broken wet rock that slopes under the water, a pale shelf seen through it, a
## damp margin on the floor, and stones on the bed of a shallow or drained one (visual only).
static func add_pool_trim(parent: Node3D, box: Rect2, rect: Rect2i, drained: bool, shallow: bool) -> void:
	# The top of the water slab; `parent` hangs three centimeters under the slab's middle.
	var water: float = parent.position.y + 0.03 + 0.025
	var clear: Array[Vector2] = []
	if parent.position.y < -0.1:  # the hub's pool, with the walkway along its edge
		for spot: Vector3 in WALKWAY_SPOTS:
			clear.append(Vector2(spot.x, spot.y))
	_add_shore(parent, [rect], water, not drained, clear, [])
	if not drained and not shallow:
		return
	var bed := CaveRocks.Pile.new(SILT_DAMP)
	for i: int in 9:
		var h: int = hash_int(rect.position.x, rect.position.y, 300 + i)
		var at := Vector3(lerpf(box.position.x + 1.0, box.end.x - 1.0, float(h % 97) / 96.0), water - 0.02,
				lerpf(box.position.y + 1.0, box.end.y - 1.0, float((h >> 5) % 89) / 88.0))
		var big: float = 0.24 + 0.09 * float(i % 4)
		CaveRocks._lay(bed, h % 997, at, Vector3(big * 1.3, big * 0.36, big), POOL_ROCK_TONES[i % 3], CaveRocks.ROUGH)
	var stones: ArrayMesh = bed.broken()
	stones.surface_set_material(0, _pool_rock())
	parent.add_child(TunnelLook.part(stones, Vector3(0, -parent.position.y, 0), null))


## One shore round the depth's standing water, which is laid out in many slabs. The pools have their own.
static func add_basin_shore(parent: Node3D, basins: Array, pools: Array) -> void:
	var rects: Array[Rect2i] = []
	rects.assign(basins)
	var taken: Array[Rect2i] = []
	for pool: Dictionary in pools:
		taken.append(pool["rect"])
	var shore := Node3D.new()
	shore.name = "BasinShore"
	parent.add_child(shore)
	_add_shore(shore, rects, 0.055, true, [], taken)


static func _add_shore(parent: Node3D, rects: Array[Rect2i], water: float, wet: bool, clear: Array[Vector2], taken: Array[Rect2i]) -> void:
	var cells: Array[Vector2i] = _cells_of(rects)
	var rocky: Array[Vector2i] = []
	var map: PackedStringArray = ZoneDepth.local_layout.get("grid", PackedStringArray()) if ZoneDepth.local_depth > 0 else PackedStringArray()
	for y: int in map.size():
		for x: int in map[y].length():
			if map[y][x] == "#":
				rocky.append(Vector2i(x, y))
	var corner: Vector2 = AquiferDepth.pool_metres({ "rect": Rect2i(0, 0, 1, 1) }).position
	var mesh: ArrayMesh = CaveRocks.shore(cells, corner, water, POOL_ROCK_TONES, POOL_SHELF, wet, rocky, _cells_of(taken), clear,
			_pool_rock(), _pool_tint())
	parent.add_child(TunnelLook.part(mesh, Vector3(0, -parent.position.y, 0), null))


static func _cells_of(rects: Array[Rect2i]) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for rect: Rect2i in rects:
		for y: int in range(rect.position.y, rect.end.y):
			for x: int in range(rect.position.x, rect.end.x):
				cells.append(Vector2i(x, y))
	return cells


## Wet rock that takes its color from the vertices.
static func _pool_rock() -> StandardMaterial3D:
	if _pool_rock_mat == null:
		_pool_rock_mat = StandardMaterial3D.new()
		_pool_rock_mat.vertex_color_use_as_albedo = true
		_pool_rock_mat.vertex_color_is_srgb = true
		_pool_rock_mat.roughness = ROCK_ROUGHNESS
	return _pool_rock_mat


## The shelf and the damp margin: a tint that fades with the vertices, drawn after the water.
static func _pool_tint() -> StandardMaterial3D:
	if _pool_tint_mat == null:
		_pool_tint_mat = StandardMaterial3D.new()
		_pool_tint_mat.vertex_color_use_as_albedo = true
		_pool_tint_mat.vertex_color_is_srgb = true
		_pool_tint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_pool_tint_mat.roughness = FLOOR_ROUGHNESS
		_pool_tint_mat.render_priority = 1
	return _pool_tint_mat


## Restyled PumpCrate: dark iron pallet skids, pipe-green rusted pump housing,
## rusted iron corner posts, tarnished brass collar, coiled rubber hose,
## pressure gauge, and PUMP CRATE label (visual only, no collision) [PLACEHOLDER].
static func build_pump_crate(at: Vector3) -> Node3D:
	var crate := Node3D.new()
	crate.name = "PumpCrate"
	crate.position = at
	var art: Node3D = CaveProps.model("pump_crate")
	if art != null:
		crate.add_child(art)
		crate.add_child(TunnelLook.label("PUMP CRATE", Vector3(0.0, 1.65, 0.0), LABEL_TEAL))
		return crate
	var iron_mat: Material = flat_mat(IRON_DARK, 0.68)
	var pipe_mat: Material = flat_mat(PIPE_GREEN, 0.56)
	var pipe_dark_mat: Material = flat_mat(PIPE_GREEN_DARK, 0.64)
	var rust_mat: Material = flat_mat(RUST_OXIDE, 0.84)
	var brass_mat: Material = flat_mat(BRASS_TARNISHED, 0.52)
	var hose_mat: Material = flat_mat(HOSE_RUBBER, 0.72)
	var gauge_mat: Material = flat_mat(GAUGE_FACE, 0.55)
	var needle_mat: Material = flat_mat(VALVE_WHEEL_RUST, 0.65)

	# Pallet runners & deck.
	for z_off: float in [-0.36, 0.36]:
		crate.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.38, 0.08, 0.16)), Vector3(0.0, 0.04, z_off), iron_mat))
	crate.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.42, 0.06, 1.04)), Vector3(0.0, 0.11, 0.0), pipe_dark_mat))

	# Pipe-green pump housing + rusted iron corner posts + tarnished brass trim band.
	crate.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.16, 0.78, 0.84)), Vector3(0.0, 0.53, 0.0), pipe_mat))
	for sx: float in [-0.57, 0.57]:
		for sz: float in [-0.41, 0.41]:
			crate.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.10, 0.84, 0.10)), Vector3(sx, 0.54, sz), rust_mat))
	crate.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.26, 0.10, 0.94)), Vector3(0.0, 0.62, 0.0), glow_mat(BRASS_TARNISHED, 0.45)))
	crate.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.22, 0.08, 0.90)), Vector3(0.0, 0.96, 0.0), pipe_dark_mat))

	# Coiled rubber pump hose with tarnished brass coupling.
	crate.add_child(TunnelLook.part(TunnelLook.cylinder(0.28, 0.08), Vector3(-0.22, 1.04, 0.0), hose_mat))
	crate.add_child(TunnelLook.part(TunnelLook.cylinder(0.24, 0.08), Vector3(-0.22, 1.11, 0.0), hose_mat))
	crate.add_child(TunnelLook.part(TunnelLook.cylinder(0.12, 0.16), Vector3(-0.22, 1.08, 0.0), iron_mat))
	crate.add_child(TunnelLook.part(TunnelLook.cylinder(0.06, 0.18), Vector3(0.04, 1.08, 0.16), brass_mat, Vector3(0.0, 0.0, 90.0)))

	# Pressure gauge on brass stem.
	crate.add_child(TunnelLook.part(TunnelLook.cylinder(0.04, 0.22), Vector3(0.34, 1.10, 0.18), brass_mat))
	crate.add_child(TunnelLook.part(TunnelLook.cylinder(0.13, 0.06), Vector3(0.34, 1.24, 0.18), brass_mat, Vector3(90.0, 0.0, 0.0)))
	crate.add_child(TunnelLook.part(TunnelLook.cylinder(0.10, 0.07), Vector3(0.34, 1.24, 0.18), gauge_mat, Vector3(90.0, 0.0, 0.0)))
	crate.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.03, 0.09, 0.08)), Vector3(0.35, 1.26, 0.18), needle_mat, Vector3(0.0, 0.0, -28.0)))

	crate.add_child(TunnelLook.label("PUMP CRATE", Vector3(0.0, 1.65, 0.0), LABEL_TEAL))
	return crate


## Builds an open-seal valve standpipe, rusted valve wheel, tarnished brass
## nozzle, translucent water jet (`WaterJet`), and label (visual only, no
## collision) [PLACEHOLDER].
static func build_seal_valve(at: Vector3, seal_id: String, room_centre: Vector2) -> Node3D:
	var valve := Node3D.new()
	valve.name = "Valve_" + seal_id
	valve.position = at

	var iron_mat: Material = flat_mat(IRON_DARK, 0.68)
	var pipe_mat: Material = flat_mat(PIPE_GREEN, 0.56)
	var rust_mat: Material = flat_mat(RUST_OXIDE, 0.84)
	var brass_mat: Material = flat_mat(BRASS_TARNISHED, 0.52)
	var wheel_mat: Material = flat_mat(VALVE_WHEEL_RUST, 0.68)
	var splash_mat: Material = flat_mat(WATER_SURFACE_TINT, WATER_SHALLOW_ROUGHNESS)

	var art: Node3D = CaveProps.model("seal_valve")
	var wheel := Node3D.new()
	wheel.name = "ValveWheel"
	wheel.position = Vector3(0.0, 0.88, 0.0)
	wheel.rotation_degrees = Vector3(18.0, 0.0, 0.0)
	valve.add_child(wheel)
	if art != null:
		valve.add_child(art)
		var turned := art.get_node(^"Wheel") as Node3D
		art.remove_child(turned)
		turned.transform = Transform3D.IDENTITY
		wheel.add_child(turned)
	else:
		valve.add_child(TunnelLook.part(TunnelLook.cylinder(0.24, 0.08), Vector3(0.0, 0.04, 0.0), iron_mat))
		valve.add_child(TunnelLook.part(TunnelLook.cylinder(0.11, 0.72), Vector3(0.0, 0.40, 0.0), pipe_mat))
		valve.add_child(TunnelLook.part(TunnelLook.cylinder(0.155, 0.10), Vector3(0.0, 0.24, 0.0), rust_mat))
		valve.add_child(TunnelLook.part(TunnelLook.cylinder(0.15, 0.10), Vector3(0.0, 0.62, 0.0), brass_mat))
		valve.add_child(TunnelLook.part(TunnelLook.cylinder(0.04, 0.16), Vector3(0.0, 0.80, 0.0), brass_mat))
		# Small rusted valve wheel: central hub, crossed spokes, and rim segments.
		wheel.add_child(TunnelLook.part(TunnelLook.cylinder(0.07, 0.06), Vector3.ZERO, brass_mat))
		wheel.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.44, 0.04, 0.04)), Vector3.ZERO, wheel_mat))
		wheel.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.04, 0.04, 0.44)), Vector3.ZERO, wheel_mat))
		for off: float in [-0.21, 0.21]:
			wheel.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.26, 0.045, 0.05)), Vector3(0.0, 0.0, off), wheel_mat))
			wheel.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.05, 0.045, 0.26)), Vector3(off, 0.0, 0.0), wheel_mat))

	# Side nozzle and thin translucent water jet spraying toward the room's interior.
	var inward := Vector2(room_centre.x - at.x, room_centre.y - at.z).normalized()
	if inward.length_squared() < 0.01:
		inward = Vector2(0.0, -1.0)
	var yaw_deg: float = rad_to_deg(atan2(inward.x, inward.y))
	var spray := Node3D.new()
	spray.name = "WaterJet"
	spray.position = Vector3(0.0, 0.48, 0.0)
	spray.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	valve.add_child(spray)
	if art != null:
		(art.get_node(^"Spout") as Node3D).rotation.y = deg_to_rad(yaw_deg)
	else:
		spray.add_child(TunnelLook.part(TunnelLook.cylinder(0.065, 0.24), Vector3(0.0, 0.0, 0.14), brass_mat, Vector3(90.0, 0.0, 0.0)))
	var jet_mat: StandardMaterial3D = water_mat(WATER_SURFACE_TINT, WATER_SHALLOW_ROUGHNESS, WATER_SHALLOW_ALPHA)
	spray.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.09, 0.07, 1.25)), Vector3(0.0, -0.14, 0.82), jet_mat, Vector3(14.0, 0.0, 0.0)))
	spray.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.28, 0.03, 0.34)), Vector3(0.0, -0.44, 1.42), splash_mat))

	valve.add_child(TunnelLook.warning("%s OPEN SEAL" % seal_id.to_upper(), Vector3(0.0, 1.55, 0.0), LABEL_WARN))
	return valve


## Adds pipe-green cap trim, mineral crust, and rusted iron footplates to
## NoticeSign without altering its base structure, position, or label [PLACEHOLDER].
static func add_sign_trim(board: Node3D) -> void:
	var pipe_mat: Material = flat_mat(PIPE_GREEN_DARK, 0.62)
	var rust_mat: Material = flat_mat(RUST_OXIDE, 0.84)
	var mineral_mat: Material = flat_mat(MINERAL_STREAK, MINERAL_ROUGHNESS)
	board.add_child(TunnelLook.part(TunnelLook.box(Vector3(2.08, 0.05, 0.20)), Vector3(0.0, 1.74, 0.0), pipe_mat))
	board.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.42, 0.025, 0.22)), Vector3(-0.18, 1.77, 0.0), mineral_mat))
	for x: float in [-0.82, 0.82]:
		board.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.34, 0.035, 0.34)), Vector3(x, 0.02, 0.0), rust_mat))
