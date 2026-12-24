class_name CuteNearLook
extends RefCounted
## Soft stand-ins for the last stepped shapes near the farm: the arch hill's pool, the
## flooded cave hole, the canyon gate posts and the smallest clutter. Cute look only, and
## only drawn: what stops a rover, the pads and the scatter's places stay as they are.

const MODELS: String = "res://assets/voxels_cute/%s.glb"
const POST_HEIGHT_M: float = 3.0

const Shore = preload("res://scripts/world/water_edges.gd")

## The pool's outline is worked out in this many directions.
const TURNS: int = 96
const WATER_RINGS: int = 10
const BANK_RINGS: int = 28
const WATER_LIFT_M: float = 0.03
## The bank lies this far over the ground, so the ground's own bands stay under it.
const BANK_LIFT_M: float = 0.06
const BEACH_M: float = 0.9
## How far round a dug or levelled point the bank is cleared: the metre its ground slopes over, and a vertex more.
const CLEAR_M: float = 1.75
const SAND := Color("#D39F60")
const WET := Color("#94583B")
const GROUND := Color("#AD6346")
const SHALLOW := Color("#459FA2")
const DEEP := Color("#236C80")

const WATER_CODE: String = """
shader_type spatial;
render_mode specular_disabled;
varying float shore_m;
varying vec2 spot;
void vertex() {
	shore_m = UV.x;
	spot = VERTEX.xz;
}
void fragment() {
	float wobble = 0.05 * sin(spot.x * 2.1 + TIME * 0.5) + 0.05 * sin(spot.y * 2.7 - TIME * 0.4);
	float foam = 1.0 - smoothstep(0.10, 0.17, shore_m + wobble * 0.6);
	float swell = sin(spot.x * 0.9 + spot.y * 1.7 + 0.6 * sin(spot.x * 0.7 - TIME * 0.2) + TIME * 0.25);
	float glint = smoothstep(0.965, 0.99, swell) * smoothstep(0.4, 1.0, shore_m);
	ALBEDO = mix(COLOR.rgb * (1.0 + 0.05 * swell), vec3(0.78, 0.9, 0.86), max(foam * 0.85, glint * 0.14));
	ROUGHNESS = 1.0;
}
"""

static var _meshes: Dictionary[StringName, Mesh] = {}


## The single mesh of one of this look's own models, or null when it is missing.
static func mesh_of(model: StringName) -> Mesh:
	if not _meshes.has(model):
		var found: Mesh = null
		var path: String = MODELS % model
		var scene: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path) else null
		if scene != null:
			var source: Node = scene.instantiate()
			for node: Node in source.find_children("*", "MeshInstance3D", true, false):
				if (node as MeshInstance3D).mesh != null:
					found = _tinted((node as MeshInstance3D).mesh)
					break
			source.free()
		_meshes[model] = found
	return _meshes[model]


## Its own copy of `mesh`, drawn in the colours its points carry.
static func _tinted(mesh: Mesh) -> Mesh:
	var copy: Mesh = mesh.duplicate()
	for surface: int in copy.get_surface_count():
		var look := StandardMaterial3D.new()
		look.vertex_color_use_as_albedo = true
		look.roughness = 1.0
		copy.surface_set_material(surface, look)
	return copy


## The soft mesh for a kind of small clutter, middle at the origin as the scatter's plain
## shapes are; null where the plain shape stays.
static func scatter_mesh(kind: StringName, height_m: float) -> Mesh:
	if not CuteLook.enabled():
		return null
	var key := StringName("scatter_%s_%.3f" % [kind, height_m])
	if _meshes.has(key):
		return _meshes[key]
	var source: Mesh = mesh_of(StringName("cute_scatter_" + kind))
	var moved: ArrayMesh = null
	if source != null:
		moved = ArrayMesh.new()
		for surface: int in source.get_surface_count():
			var arrays: Array = source.surface_get_arrays(surface)
			arrays[Mesh.ARRAY_VERTEX] = Transform3D(Basis.IDENTITY, Vector3.DOWN * height_m * 0.5) * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			moved.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			moved.surface_set_material(surface, source.surface_get_material(surface))
	_meshes[key] = moved
	return moved


static func _drawn(mesh: Mesh, called: String) -> MeshInstance3D:
	var drawing := MeshInstance3D.new()
	drawing.name = called
	drawing.mesh = mesh
	return drawing


## Dresses `post` as one soft pillar. False when the plain look's boxes are wanted.
static func add_post(post: Node3D, height: float) -> bool:
	var mesh: Mesh = mesh_of(&"cute_banded_post") if CuteLook.enabled() else null
	if mesh == null:
		return false
	var drawing: MeshInstance3D = _drawn(mesh, "SoftPost")
	drawing.scale = Vector3(1.0, height / POST_HEIGHT_M, 1.0)
	post.add_child(drawing)
	return true


## Hides the sinkhole's two flat discs under one soft ring with water in it.
static func dress_sinkhole(world: Node3D) -> void:
	var rim := world.get_node_or_null("SinkholeRim") as Node3D
	var hollow := world.get_node_or_null("SinkholeHollow") as Node3D
	if rim == null or hollow == null or world.has_node("SoftSinkhole") or not CuteLook.enabled():
		return
	var mesh: Mesh = mesh_of(&"cute_sinkhole")
	if mesh == null:
		return
	rim.visible = false
	hollow.visible = false
	var drawing: MeshInstance3D = _drawn(mesh, "SoftSinkhole")
	var at: Vector3 = GameState.AQUIFER_PAD
	drawing.position = Vector3(at.x, LandingDressing.highest_under(Vector4(at.x, at.z, 2.6, 2.6), {}, true), at.z)
	world.add_child(drawing)


## The height of the drawn ground: the same triangles as TerrainGround's.
static func _ground_m(at: Vector2) -> float:
	var low := Vector2i(at.floor())
	var t: Vector2 = at - Vector2(low)
	var east: float = Terrain.natural(low + Vector2i(1, 0))
	var south: float = Terrain.natural(low + Vector2i(0, 1))
	if t.x + t.y <= 1.0:
		var here: float = Terrain.natural(low)
		return here + (east - here) * t.x + (south - here) * t.y
	var far: float = Terrain.natural(low + Vector2i.ONE)
	return far + (south - far) * (1.0 - t.x) + (east - far) * (1.0 - t.y)


static func _way(turn: int) -> Vector2:
	var angle: float = TAU * turn / TURNS
	return Vector2(cos(angle), sin(angle)) * Terrain.WASH_RADII


## How far out the water reaches in each direction, as a share of the wash's ellipse, with
## the ground's corners smoothed away.
static func shoreline() -> PackedFloat32Array:
	var raw := PackedFloat32Array()
	for turn: int in TURNS:
		var out: float = 0.4
		while out < 1.0 and _ground_m(Terrain.WASH_AT + _way(turn) * out) < Terrain.WASH_LEVEL_M:
			out += 0.01
		raw.append(out)
	# Never past the real edge, or the ground would show between the water and the bank.
	var shore := PackedFloat32Array()
	for turn: int in TURNS:
		var least: float = INF
		for side: int in range(-5, 6):
			least = minf(least, raw[posmod(turn + side, TURNS)])
		shore.append(least)
	for step: int in 6:
		var next := PackedFloat32Array()
		for turn: int in TURNS:
			var sum: float = 0.0
			for side: int in range(-3, 4):
				sum += shore[posmod(turn + side, TURNS)]
			next.append(sum / 7.0)
		shore = next
	return shore


static func _rings(rings: int, point: Callable) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in rings + 1:
		for turn: int in TURNS:
			point.call(tool, ring, turn)
	for ring: int in rings:
		for turn: int in TURNS:
			var here: int = ring * TURNS + turn
			var next: int = ring * TURNS + (turn + 1) % TURNS
			for index: int in [here, here + TURNS, next, next, here + TURNS, next + TURNS]:
				tool.add_index(index)
	tool.generate_normals()
	return tool.commit()


## The height of the pond's bank at a point `from_m` out from the water's edge, in the wind
## `gust` of that spoke. The bank is drawn from this and the loose stones sit on it.
static func _bank_m(at: Vector2, from_m: float, gust: Vector2) -> float:
	# The highest ground close by, so no fold in it pokes through between two points.
	var lie: float = _ground_m(at)
	for side: int in 8 if from_m < BEACH_M else 0:
		lie = maxf(lie, _ground_m(at + Vector2.from_angle(TAU * side / 8.0) * 0.1))
	lie += BANK_LIFT_M
	# Close the gap under the sheet before its last edge, even on the low stretches.
	var level := Terrain.WASH_LEVEL_M + WATER_LIFT_M + 0.017 + minf(from_m, 0.5) * 0.29
	lie = maxf(lie, lerpf(level, lie, smoothstep(0.34, 1.0, from_m)))
	var ridge := from_m - 0.23 * gust.y
	var tongue := lerpf(0.22, 1.75, gust.y * gust.y)
	return lie + 0.14 * gust.x * smoothstep(-0.56, 0.03, ridge) * (1.0 - smoothstep(0.05, tongue, ridge))


## Smooth water and the sandy bank round it, for Ford in the cute look.
static func add_pool(parent: Node3D) -> void:
	var shore: PackedFloat32Array = shoreline()
	var water: ArrayMesh = _rings(WATER_RINGS, func(tool: SurfaceTool, ring: int, turn: int) -> void:
		var share: float = float(ring) / WATER_RINGS
		var reach: Vector2 = _way(turn) * shore[turn]
		var at: Vector2 = Terrain.WASH_AT + reach * share
		var shore_m: float = reach.length() * (1.0 - share)
		tool.set_uv(Vector2(shore_m, 0.0))
		tool.set_color(SHALLOW.lerp(DEEP, smoothstep(0.2, 2.2, shore_m)).srgb_to_linear())
		tool.add_vertex(Vector3(at.x, Terrain.WASH_LEVEL_M + WATER_LIFT_M, at.y)))
	var ripple := Shader.new()
	ripple.code = WATER_CODE
	var water_look := ShaderMaterial.new()
	water_look.shader = ripple
	water.surface_set_material(0, water_look)
	var pool: MeshInstance3D = _drawn(water, "Water")
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pool)

	# Both ends of the wrap sample the same wind field. Hold it along each spoke.
	var wind: Array[Vector2] = []
	for turn: int in TURNS:
		var edge := Terrain.WASH_AT + _way(turn) * shore[turn]
		wind.append(Vector2(Shore.wind(edge * 0.79), Shore.wind(edge * 0.57 + Vector2(9, 4))))
	var bank: ArrayMesh = _rings(BANK_RINGS, func(tool: SurfaceTool, ring: int, turn: int) -> void:
		var share: float = float(ring) / BANK_RINGS
		var way: Vector2 = _way(turn)
		# The sand starts under the water and follows the ground up out of it.
		var out: float = lerpf(shore[turn] * 0.75, Terrain.WASH_REACH + 0.25, pow(share, 1.5))
		var at: Vector2 = Terrain.WASH_AT + way * out
		var from_m: float = way.length() * (out - shore[turn])
		var gust: Vector2 = wind[turn]
		var wet := lerpf(0.12, 0.38, gust.x)
		var tongue := lerpf(0.22, 1.75, gust.y * gust.y)
		var colour := WET.lerp(SAND, smoothstep(-0.07, wet, from_m))
		# Sand thins out in patches, not in an even glow.
		var worn := from_m + 1.1 * (Shore.wind(at * 1.3) - 0.5) * smoothstep(0.1, 0.5, from_m)
		colour = colour.lerp(GROUND, smoothstep(tongue - 0.15, tongue + 0.3, worn))
		colour = colour.darkened(0.16 * Shore.wind(at * 2.1 + Vector2(5, 1)) * smoothstep(0.2, 0.5, from_m))
		colour.a = 1.0 - smoothstep(0.75, 1.0, share)
		tool.set_color(colour)
		# Kept for settle_bank, which clears and restores the colour's own.
		tool.set_uv(Vector2(colour.a, 0.0))
		tool.add_vertex(Vector3(at.x, _bank_m(at, from_m, gust), at.y)))
	var sand := StandardMaterial3D.new()
	sand.vertex_color_use_as_albedo = true
	sand.vertex_color_is_srgb = true
	sand.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sand.roughness = 1.0
	bank.surface_set_material(0, sand)
	var beach: MeshInstance3D = _drawn(bank, "Bank")
	beach.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(beach)

	# Stay on the protected shelf. The wide southern ford passes between these outcrops.
	var stones := Shore.new()
	stones.bank = func(at: Vector2) -> float:
		var way := (at - Terrain.WASH_AT) / Terrain.WASH_RADII
		var turn := fposmod(way.angle(), TAU) / TAU * TURNS
		var here := int(turn) % TURNS
		var next := (here + 1) % TURNS
		var part := turn - floorf(turn)
		var from_m := (at - Terrain.WASH_AT).length() * (1.0 - lerpf(shore[here], shore[next], part) / way.length())
		return _bank_m(at, from_m, wind[here].lerp(wind[next], part))
	var turns: Array[int] = [0, 25, 48, 55, 71, 87]
	for i: int in turns.size():
		var turn := turns[i]
		var out := _way(turn).normalized()
		var at := Terrain.WASH_AT + _way(turn) * shore[turn] - out * (0.12 if i in [0, 2] else 0.025)
		stones.group(at, out, [0.44, 0.36, 0.42, 0.27, 0.40, 0.33][i], Terrain.WASH_LEVEL_M + WATER_LIFT_M, i)
	var drawing := _drawn(stones.mesh(), "PondStones")
	drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(drawing)


## Clears the bank where the ground under it has been dug or levelled, so no sand hangs over a
## hole, and brings it back once the ground is as it was. The water's own cells can't be dug.
static func settle_bank(bank: MeshInstance3D, dug: Dictionary[Vector2i, int]) -> void:
	var reach: Vector2 = Terrain.WASH_RADII * (Terrain.WASH_REACH + 0.25) + Vector2.ONE * CLEAR_M
	var low := Vector2i((Terrain.WASH_AT - reach).floor())
	var high := Vector2i((Terrain.WASH_AT + reach).ceil())
	var moved: Array[Vector2] = []
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			var point := Vector2i(x, z)
			if not is_equal_approx(Terrain.point_height(point, dug), Terrain.natural(point)):
				moved.append(Vector2(point))
	if moved == bank.get_meta(&"moved", [] as Array[Vector2]):
		return
	var mesh := bank.mesh as ArrayMesh
	if mesh == null or mesh.get_surface_count() == 0:
		return
	bank.set_meta(&"moved", moved)
	var arrays: Array = mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var kept: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for index: int in points.size():
		var at := Vector2(points[index].x, points[index].z)
		colours[index].a = kept[index].x
		for point: Vector2 in moved:
			if absf(point.x - at.x) < CLEAR_M and absf(point.y - at.y) < CLEAR_M:
				colours[index].a = 0.0
				break
	arrays[Mesh.ARRAY_COLOR] = colours
	var look: Material = mesh.surface_get_material(0)
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, look)
