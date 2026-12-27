class_name RiverLook
extends RefCounted
## Slice 388: how the West River is drawn: a smooth sheet, a sand bank, reeds and stones
## along them, and a fish that leaps now and then. Only drawn, and the same on every PC
## but for the fish: what stops a rover is WestRiver's.
## Every number and color here is a [PLACEHOLDER].

const Shore = preload("res://scripts/world/water_edges.gd")
const Banks = preload("res://scripts/world/water_banks.gd")

## The river is drawn in tiles this long, so those out of sight are not drawn.
const TILE_M: int = 21
## The smooth sheet's squares.
const SHEET_M: float = 0.5
const WATER_LIFT_M: float = 0.03
const BANK_LIFT_M: float = 0.06
const SAND := Color("#CBA77C")
const WET := Color("#9C6A50")
const GROUND := Color("#AB6950")
const SHALLOW := Color("#5FA3A3")
const DEEP := Color("#2F7482")
const SOFT: Shader = preload("res://scripts/world/river_soft.gdshader")

const VOXEL_M: float = 0.05
const WALL_VOXEL_M: float = 0.1
const PLANT_SEED: int = 388
const CLUMPS: int = 96
const CLUMP_PLANTS := Vector2i(4, 8)
const CLUMP_WIDE_M: float = 2.2
## Model -> how far from the shore it may stand, and how many of ten in a clump are it.
const PLANTS: Dictionary[String, Vector3] = {
	"river_reeds": Vector3(-0.8, 0.2, 4.5),
	"river_sedge": Vector3(0.15, 1.1, 3.5),
	"river_pebbles": Vector3(-0.35, 0.7, 2.0),
}


static func _ground(at: Vector2) -> float:
	var none: Dictionary[Vector2i, int] = {}
	return Terrain.height(at, none, true)


## How plainly the bed shows at a point: 1 where a rover can wade, 0 in deep water, so
## the ford is seen from afar.
static func shallow(at: Vector2) -> float:
	return 1.0 - smoothstep(Terrain.WASH_BLOCK_M - 0.12, Terrain.WASH_BLOCK_M + 0.02, WestRiver.depth_m(at))


# --- The water ----------------------------------------------------------------------

static func add_water(parent: Node3D) -> void:
	# What is drawn once is kept for the next farm, so nothing is kept from land without the river.
	if not Terrain.river_cut:
		return
	var parts: Array[Rect2i] = _parts()
	for part: Rect2i in parts:
		_tile(parent, part, "SoftWater", _sheet.bind(part))
		_tile(parent, part, "Bank", _bank.bind(part))

	if not _tiles.has("ShoreEdge 0"):
		var plants: Array[Vector2] = []
		for places: Array in plant_places().values():
			for pose: Transform3D in places:
				plants.append(Vector2(pose.origin.x, pose.origin.z))
		var edges: Array[ArrayMesh] = Banks.meshes(parts, _lake_height, _bank_color, plants)
		for i: int in edges.size():
			_tiles["ShoreEdge %d" % i] = edges[i]
	for i: int in parts.size():
		_drawn(parent, _tiles["ShoreEdge %d" % i], "ShoreEdge")
	if not _tiles.has("LakeStones"):
		_tiles["LakeStones"] = _lake_stones()
	_drawn(parent, _tiles["LakeStones"], "LakeStones")


static func _parts() -> Array[Rect2i]:
	var area: Rect2i = WestRiver.AREA
	var out: Array[Rect2i] = []
	@warning_ignore("integer_division")
	for tile: int in area.size.y / TILE_M:
		out.append(Rect2i(area.position.x, area.position.y + tile * TILE_M, area.size.x, TILE_M))
	return out


## The one look of all this water: the river, its lake, the pond and the spring. It holds still
## while the player asks for reduced effects.
static func water_look() -> ShaderMaterial:
	if _soft == null:
		_soft = ShaderMaterial.new()
		_soft.shader = SOFT
		_settle_water()
		GameSettings.bus().reduced_effects_changed.connect(_settle_water.unbind(1))
	return _soft


static func _settle_water() -> void:
	_soft.set_shader_parameter(&"moving", 0.0 if GameSettings.reduced_effects() else 1.0)


static var _soft: ShaderMaterial
const ROUND: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1)]
static var _kink: Dictionary[Vector2i, float] = {}


## The river's drawn tiles, kept: the river is the same on every farm, digging or not.
static var _tiles: Dictionary[String, ArrayMesh] = {}


## Draws the tile `part`, making its mesh and its material the first time only.
static func _tile(parent: Node3D, part: Rect2i, called: String, make: Callable) -> void:
	var key: String = "%s %s" % [called, part]
	if not _tiles.has(key):
		_tiles[key] = make.call()
	_drawn(parent, _tiles[key], called)


## One mesh of the squares of `part` with a corner nearer the shore than `out_m` and one
## past `in_m`. `point` gives a corner's height and sets its color and UVs.
static func _grid(part: Rect2i, in_m: float, out_m: float, point: Callable) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if in_m == -INF:
		tool.set_custom_format(0, SurfaceTool.CUSTOM_RG_FLOAT)
	var wide: Vector2i = Vector2i(Vector2(part.size) / SHEET_M)
	var near := PackedFloat32Array()
	near.resize((wide.x + 1) * (wide.y + 1))
	for z: int in wide.y + 1:
		for x: int in wide.x + 1:
			near[z * (wide.x + 1) + x] = WestRiver.shore_m(Vector2(part.position) + Vector2(x, z) * SHEET_M)
	var index_of: Dictionary[int, int] = {}
	for z: int in wide.y:
		for x: int in wide.x:
			var first: int = z * (wide.x + 1) + x
			var corners: Array[int] = [first, first + 1, first + wide.x + 2, first + wide.x + 1]
			var low: float = INF
			var high: float = -INF
			for corner: int in corners:
				low = minf(low, near[corner])
				high = maxf(high, near[corner])
			if low >= out_m or high <= in_m:
				continue
			for corner: int in corners:
				if index_of.has(corner):
					continue
				@warning_ignore("integer_division")
				var at: Vector2 = Vector2(part.position) + Vector2(corner % (wide.x + 1), corner / (wide.x + 1)) * SHEET_M
				index_of[corner] = index_of.size()
				tool.set_normal(Vector3.UP)
				var y: float = point.call(tool, at, near[corner])
				tool.add_vertex(Vector3(at.x, y, at.y))
			# Cut along the shore, not across it: the other way the sand's edge comes out in teeth.
			var turns: Array[int] = [0, 1, 2, 0, 2, 3]
			if absf(near[corners[1]] - near[corners[3]]) < absf(near[corners[0]] - near[corners[2]]):
				turns = [1, 2, 3, 1, 3, 0]
			for turn: int in turns:
				tool.add_index(index_of[corners[turn]])
	return tool.commit() if not index_of.is_empty() else null


static func _with_material(mesh: ArrayMesh, look: Material) -> ArrayMesh:
	if mesh != null:
		mesh.surface_set_material(0, look)
	return mesh


static func _drawn(parent: Node3D, mesh: ArrayMesh, called: String) -> void:
	if mesh == null:
		return
	var drawing := MeshInstance3D.new()
	drawing.name = called
	drawing.mesh = mesh
	drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(drawing, true)


## Where the river's own measure turns sharply, as in the ford's bend, or where the line of equal
## distance from the shore runs across the flow: a stroke there would be a hook. 1 there and 0
## along an even reach, for each whole meter of the river's area.
static func _kinks() -> Dictionary[Vector2i, float]:
	var ways: Dictionary[Vector2i, Vector2] = {}
	var closed: Dictionary[Vector2i, float] = {}
	var area: Rect2i = WestRiver.AREA
	for x: int in range(area.position.x, area.end.x):
		for z: int in range(area.position.y, area.end.y):
			var at := Vector2(x, z)
			var shore: float = WestRiver.shore_m(at)
			if shore < 1.5:
				var here: float = WestRiver.along_m(at)
				ways[Vector2i(x, z)] = Vector2(WestRiver.along_m(at + Vector2.RIGHT) - here, WestRiver.along_m(at + Vector2.DOWN) - here)
				var fall := Vector2(WestRiver.shore_m(at + Vector2.RIGHT) - shore, WestRiver.shore_m(at + Vector2.DOWN) - shore)
				var slant: float = inverse_lerp(0.22, 0.5, absf(fall.dot(ways[Vector2i(x, z)])) / maxf(fall.length(), 0.03))
				# And over the river's flat middle, where a stroke would smear.
				closed[Vector2i(x, z)] = clampf(maxf(slant, inverse_lerp(0.4, 0.15, fall.length())), 0.0, 1.0)
	var out: Dictionary[Vector2i, float] = {}
	for cell: Vector2i in ways:
		var way: Vector2 = ways[cell]
		var even: float = 1.0 - absf(way.length() - 1.0)
		var shut: float = closed[cell]
		for by: Vector2i in [Vector2i.LEFT, Vector2i.UP, Vector2i(-1, -1)]:
			even = minf(even, way.dot(ways.get(cell + by, way)))
			shut = maxf(shut, closed.get(cell + by, 0.0))
			shut = maxf(shut, closed.get(cell - by, 0.0))
		out[cell] = maxf(clampf(inverse_lerp(0.93, 0.8, even), 0.0, 1.0), shut)
	# Round each spot that is farther from the shore than all about it, a stroke would close on itself.
	for cell: Vector2i in ways:
		var here: float = WestRiver.shore_m(Vector2(cell))
		var top: bool = here < -0.6
		for by: Vector2i in ROUND:
			if not top:
				break
			top = WestRiver.shore_m(Vector2(cell + by)) >= here
		if top:
			out[cell] = 1.0
			for by: Vector2i in ROUND:
				out[cell + by] = 1.0
	return out


static func _sheet(part: Rect2i) -> ArrayMesh:
	if _kink.is_empty():
		_kink = _kinks()
	# It runs on under the banks, which hide its square edge.
	return _with_material(_grid(part, -INF, 0.6, func(tool: SurfaceTool, at: Vector2, shore: float) -> float:
		tool.set_color(SHALLOW.lerp(DEEP, smoothstep(0.2, 2.2, -shore)).srgb_to_linear())
		tool.set_uv(Vector2(-shore, WestRiver.along_m(at)))
		tool.set_uv2(Vector2(WestRiver.current(at), shallow(at)))
		# Only the lap line near the shore asks how far the bank reaches in.
		tool.set_custom(0, Color(Banks.reach_m(at) if shore > -2.0 else 0.0, _kink.get(Vector2i(at.round()), 0.0) if shore < 0.5 else 0.0, 0.0))
		return WestRiver.level_m(at) + WATER_LIFT_M), water_look())


## How solid the bank's strip is at a point: 1 where it hides the water's edge under it.
static func bank_cover(at: Vector2, shore: float) -> float:
	return 0.0 if WestRiver.on_bridge(at, 0.8) else smoothstep(-1.0, -0.6, shore) * (1.0 - smoothstep(0.8, 1.5, shore))


## The leading edge washes away first. Sample the neighboring slopes in world
## space so the two tiles sharing a row shade it exactly alike.
static func _lake_height(at: Vector2) -> float:
	var shore := WestRiver.shore_m(at)
	var old := _ground(at) + BANK_LIFT_M
	var gust := Shore.wind(at * 0.66)
	var crest := shore + 0.16 - 0.56 * gust
	var ridge := smoothstep(-0.73, -0.03, crest) * (1.0 - smoothstep(0.0, 0.96, crest))
	var raised := maxf(CuteNearLook._ground_m(at) + BANK_LIFT_M, old + 0.16 * gust * ridge)
	return lerpf(old, raised, smoothstep(53.0, 56.0, at.y))


static func _lake_stones() -> ArrayMesh:
	var stones := Shore.new()
	stones.bank = _lake_height
	var plants: Array[Vector2] = []
	for places: Array in plant_places().values():
		for pose: Transform3D in places:
			if pose.origin.z > 53.0:
				plants.append(Vector2(pose.origin.x, pose.origin.z))
	var groups: Array[Vector2] = []
	# Probe from the tip and each side of the mouth, leaving room for whole groups.
	for i: int in 56:
		var out := Vector2.from_angle(i * 2.4)
		var at := Vector2(-70.5, 66.0) + out * 7.2
		if out.y < -0.4:
			at = Vector2(-71.5 + signf(out.x) * 5.3, 54.7 + fmod(i * 1.47, 10.0))
			out = Vector2(signf(out.x), -0.18).normalized()
		at -= out * (WestRiver.shore_m(at) + 0.15)
		if at.distance_to(StationLayout.LAKE_SHORE_AT) < 2.1 or absf(WestRiver.shore_m(at) + 0.15) > 0.12:
			continue
		if groups.any(func(p: Vector2) -> bool: return p.distance_to(at) < 4.5):
			continue
		if plants.any(func(p: Vector2) -> bool: return p.distance_to(at) < 1.55):
			continue
		groups.append(at)
		stones.group(at, out, 0.36 + 0.085 * cos(i * 1.9), WestRiver.level_m(at) + WATER_LIFT_M, i)
		if groups.size() == 9:
			break
	return stones.mesh()


## The flat bank's color. The sand runs out into the ground sooner here and later there.
static func _bank_color(at: Vector2, shore: float) -> Color:
	var spread: float = 0.5 + 0.3 * sin(at.x * 0.53 - at.y * 0.79) + 0.2 * sin(at.x * 1.3 + at.y * 0.9 + 1.7)
	var color: Color = WET.lerp(SAND, smoothstep(0.0, 0.4, shore)).lerp(GROUND, smoothstep(0.25 + 0.4 * spread, 0.75 + 0.7 * spread, shore))
	if at.y > WestRiver.LAKE_Z and WestRiver.is_lake(at):
		var shelter := Shore.wind(at * 0.46 + Vector2(3, 5))
		var wet := 0.12 + 0.26 * Shore.wind(at * 0.77)
		var sand := SAND.lerp(Color("#dd9141"), Shore.wind(at * 2.6) * 0.45)
		var rim := WET.darkened(0.19).lerp(sand, smoothstep(0.02, wet + 0.22, shore))
		rim = rim.lerp(GROUND, smoothstep(0.21 + shelter * 0.54, 0.74 + shelter * 0.72, shore))
		return color.lerp(rim, smoothstep(53.0, 56.0, at.y))
	# The sand runs out before the bridge's walls instead of ending in a cut edge there.
	return color.lerp(GROUND, 1.0 - Banks.open_shore(at))


static func _bank(part: Rect2i) -> ArrayMesh:
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.roughness = 1.0
	return _with_material(_grid(part, -1.0, 1.6, func(tool: SurfaceTool, at: Vector2, shore: float) -> float:
		var color: Color = _bank_color(at, shore)
		var y := _ground(at) + BANK_LIFT_M
		if at.y > WestRiver.LAKE_Z and WestRiver.is_lake(at):
			y = _lake_height(at)
			var dx := _lake_height(at + Vector2.LEFT * 0.25) - _lake_height(at + Vector2.RIGHT * 0.25)
			var dz := _lake_height(at + Vector2.UP * 0.25) - _lake_height(at + Vector2.DOWN * 0.25)
			tool.set_normal(Vector3.UP.slerp(Vector3(dx, 0.5, dz).normalized(), smoothstep(53.0, 56.0, at.y)))
		color.a = bank_cover(at, shore)
		tool.set_color(color)
		return y), look)


# --- Reeds and stones ------------------------------------------------------------------

## Where each model stands: model -> places on the ground, the size in the basis. Clumps
## beside the deep water, so the ford and the bridge stay open.
static func plant_places() -> Dictionary[String, Array]:
	var out: Dictionary[String, Array] = {}
	for model: String in PLANTS:
		out[model] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = PLANT_SEED
	var line: Array[Vector3] = WestRiver.line_points()
	for clump: int in CLUMPS:
		var mark: Vector3 = line[rng.randi_range(0, line.size() - 1)]
		var middle: Vector2 = Vector2(mark.x, mark.y) + Vector2.from_angle(rng.randf() * TAU) * mark.z
		for plant: int in rng.randi_range(CLUMP_PLANTS.x, CLUMP_PLANTS.y):
			var roll: float = rng.randf() * 10.0
			var at: Vector2 = middle + Vector2.from_angle(rng.randf() * TAU) * CLUMP_WIDE_M * sqrt(rng.randf())
			var turn: float = rng.randf() * TAU
			var size: float = rng.randf_range(0.75, 1.15)
			var model: String = ""
			for each: String in PLANTS:
				model = each
				roll -= PLANTS[each].z
				if roll <= 0.0:
					break
			var shore: float = WestRiver.shore_m(at)
			if at.distance_to(Fishing.BENCH) < 1.4:
				continue
			if at.distance_to(Fishing.RACK) < 1.1 or shore < PLANTS[model].x or shore > PLANTS[model].y or WestRiver.gap_m(at) > 2.6 or WestRiver.on_bridge(at, 1.2):
				continue
			(out[model] as Array).append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), Vector3(at.x, _ground(at), at.y)))
	return out


static func add_plants(parent: Node3D) -> void:
	var places: Dictionary[String, Array] = plant_places()
	for model: String in places:
		var mesh: Mesh = mesh_of(model)
		if mesh == null or places[model].is_empty():
			continue
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = places[model].size()
		for i: int in places[model].size():
			var place: Transform3D = places[model][i]
			multi.set_instance_transform(i, Transform3D(place.basis * VOXEL_M, place.origin))
		var drawing := MultiMeshInstance3D.new()
		drawing.name = model.to_pascal_case()
		drawing.multimesh = multi
		parent.add_child(drawing)


const BENCH_SIZE: Vector2 = Fishing.BENCH_SIZE
const CORK := Color("#edb773")
const BRASS := Color("#f6cd71")
const SLATE := Color("#414158")
const OAK := Color("#98514a")
const MINT := Color("#58ac9a")


static func rod_bench(kit: RoundKit) -> void:
	# A rounded lip, a ruler along the front and a blank cradled above the table.
	kit.box(Vector3(1.5, 0.17, 0.72), OAK, Vector3(0, -0.10, 0), Vector3.ZERO, 0.18)
	kit.box(Vector3(BENCH_SIZE.x, 0.12, BENCH_SIZE.y), CORK, Vector3.ZERO, Vector3.ZERO, 0.2)
	kit.box(Vector3(1.1, 0.04, 0.11), BRASS, Vector3(0, 0.07, 0.28))
	for i: int in range(-5, 6):
		kit.rod(Vector3(i * 0.1, 0.09, 0.24), Vector3(i * 0.1, 0.09, 0.3 if i % 2 == 0 else 0.27), 0.009, OAK)
	for side: int in [-1, 1]:
		kit.can(0.09, 0.06, 0.22, MINT, Vector3(side * 0.55, 0.05, -0.15))
		kit.ball(Vector3(0.16, 0.12, 0.16), SLATE, Vector3(side * 0.55, 0.27, -0.15))
	kit.tube([Vector3(-0.73, 0.31, -0.15), Vector3(0, 0.39, -0.15), Vector3(0.75, 0.31, -0.15)], 0.048, Color("#c44757"), 10, 0.55)
	# A spool, a weight and a round dial with a brass needle.
	kit.can(0.14, 0.14, 0.22, MINT, Vector3(-0.41, 0.06, 0.08))
	for y: float in [0.08, 0.27]:
		kit.ring(0.13, 0.028, SLATE, Vector3(-0.41, y, 0.08))
	kit.can(0.105, 0.09, 0.13, BRASS, Vector3(0.48, 0.06, 0.07))
	kit.ball(Vector3(0.11, 0.11, 0.11), BRASS, Vector3(0.48, 0.21, 0.07))
	kit.can(0.2, 0.2, 0.08, SLATE, Vector3(0, 0.06, 0))
	kit.can(0.17, 0.17, 0.04, Color("#fff2cd"), Vector3(0, 0.14, 0))
	kit.rod(Vector3(0, 0.19, 0), Vector3(0.1, 0.19, -0.09), 0.022, OAK)


static func own_pole(kit: RoundKit, paint: Color, rings: int) -> void:
	kit.can(0.05, 0.022, 2.06, paint, Vector3.ZERO, Vector3.ZERO, 10)
	kit.can(0.07, 0.06, 0.41, CORK, Vector3.ZERO, Vector3.ZERO, 10)
	for y: float in [0.02, 0.38, 0.57]:
		kit.can(0.074, 0.074, 0.038, SLATE, Vector3.UP * y, Vector3.ZERO, 10)
	kit.can(0.135, 0.135, 0.12, paint, Vector3(-0.06, 0.49, -0.13), Vector3(0, 0, -90))
	kit.can(0.09, 0.09, 0.15, BRASS, Vector3(-0.075, 0.49, -0.13), Vector3(0, 0, -90))
	kit.ball(Vector3(0.10, 0.10, 0.10), SLATE, Vector3(0.10, 0.46, -0.13))
	for i: int in rings:
		var y: float = 1.9 - i * 0.49
		kit.can(0.047, 0.047, 0.055, BRASS, Vector3.UP * (y - 0.025), Vector3.ZERO, 8)
		kit.ring(0.063, 0.018, BRASS, Vector3(0, y, -0.086), Vector3.ZERO, 10)


## The rack and pole are painted at their vertices and already built in meters.
static func fishing_gear(kind: String) -> Node3D:
	var model := (load("res://assets/voxels_cute/fishing_%s.glb" % kind) as PackedScene).instantiate() as Node3D
	for piece: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		piece.material_override = StoryClay.matte()
	return model


## The single mesh of a voxel model, or null when the file is missing.
static func mesh_of(model: String) -> Mesh:
	var path: String = CuteLook.model_path("res://assets/voxels/%s.glb" % model)
	var scene: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path) else null
	if scene == null:
		return null
	var root: Node = scene.instantiate()
	var found: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = null if found.is_empty() else (found[0] as MeshInstance3D).mesh
	root.free()
	return mesh
