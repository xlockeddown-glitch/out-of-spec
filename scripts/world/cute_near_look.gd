class_name CuteNearLook
extends RefCounted
## Soft stand-ins for the last stepped shapes near the farm: the arch hill's pool, the
## flooded cave hole, the canyon gate posts and the smallest clutter. Cute look only, and
## only drawn: what stops a rover, the pads and the scatter's places stay as they are.

const MODELS: String = "res://assets/voxels_cute/%s.glb"
const POST_HEIGHT_M: float = 3.0

const Shore = preload("res://scripts/world/water_edges.gd")
const Banks = preload("res://scripts/world/water_banks.gd")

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
## The pond's lip of earth: how high at most, and how far it reaches in over the water at most.
const POND_LIP_M: float = 0.27
const POND_REACH_M: float = 0.5
const POND_LIP := Color("#DDB283")
const POND_BACK := Color("#8A4C3A")
const POND_DAMP := Color("#7F4335")
const SHALLOW := Color("#459FA2")
const DEEP := Color("#236C80")

## The spring in the sinkhole: its water over the highest ground under it, how far its bank may
## reach, and the spokes its stones stand on.
const SPRING_LIFT_M: float = 0.06
const SPRING_REACH_M: float = 2.6
const SPRING_RINGS: int = 11
const SPRING_WATER_RINGS: int = 4
const SPRING_STONES: Array[int] = [8, 37, 62, 80]

static var _meshes: Dictionary[StringName, Mesh] = {}
static var _sand_look: StandardMaterial3D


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


## Hides the sinkhole's two flat discs under a spring: water in an uneven, sloping bank.
static func dress_sinkhole(world: Node3D) -> void:
	var rim := world.get_node_or_null("SinkholeRim") as Node3D
	var hollow := world.get_node_or_null("SinkholeHollow") as Node3D
	if rim == null or hollow == null or world.has_node("SoftSinkhole") or not CuteLook.enabled():
		return
	rim.visible = false
	hollow.visible = false
	var at: Vector3 = GameState.AQUIFER_PAD
	var spring: MeshInstance3D = _spring(Vector3(at.x, LandingDressing.highest_under(Vector4(at.x, at.z, 2.6, 2.6), {}, true), at.z))
	spring.name = "SoftSinkhole"
	world.add_child(spring)


## How far the spring's water reaches, on each spoke.
static func spring_shore() -> PackedFloat32Array:
	var shore := PackedFloat32Array()
	for turn: int in TURNS:
		var angle: float = TAU * turn / TURNS
		var wander: float = 0.52 * Shore.wind(Vector2.from_angle(angle) * 1.5 + Vector2(31, 7)) + 0.11 * sin(angle * 3.0 + 1.0)
		# The small, quick waves keep any stretch from running straight.
		shore.append(1.24 + wander + 0.07 * sin(angle * 7.0) + 0.03 * sin(angle * 11.0 + 2.0))
	return shore


## The height of the spring's bank, `share` of the way from under the water (0) to its thin end (1).
static func _spring_m(at: Vector2, share: float, sheet: float, gust: float) -> float:
	var crest: float = sheet + lerpf(0.09, 0.2, gust)
	if share < 0.42:
		return lerpf(sheet - 0.02, crest, smoothstep(0.0, 0.42, share))
	return lerpf(crest, _ground_m(at) + 0.02, smoothstep(0.42, 1.0, share))


static func _spring(at: Vector3) -> MeshInstance3D:
	var shore: PackedFloat32Array = spring_shore()
	var middle := Vector2(at.x, at.z)
	var sheet: float = at.y + SPRING_LIFT_M
	var gusts := PackedFloat32Array()
	var ends := PackedFloat32Array()
	for turn: int in TURNS:
		gusts.append(Shore.wind(Vector2.from_angle(TAU * turn / TURNS) * 2.2 + Vector2(3, 18)))
		ends.append(lerpf(2.25, SPRING_REACH_M - 0.18, gusts[turn]) + 0.09 * (1.0 + sin(TAU * turn / TURNS * 13.0)))
	var bank: ArrayMesh = _rings(SPRING_RINGS, func(tool: SurfaceTool, ring: int, turn: int) -> void:
		var share: float = float(ring) / SPRING_RINGS
		var way := Vector2.from_angle(TAU * turn / TURNS)
		var out: float = lerpf(shore[turn] - 0.2, ends[turn], share)
		var spot: Vector2 = way * out
		var from_m: float = out - shore[turn]
		var tint: Color = WET.lerp(SAND.lerp(GROUND, 0.22), smoothstep(-0.05, lerpf(0.14, 0.34, gusts[turn]), from_m))
		tint = tint.darkened(0.14 * Shore.wind(spot * 2.6 + middle))
		# The sand thins out in patches, and all of it is gone at the outer edge.
		var patchy: float = smoothstep(0.4, 0.8, share) * (1.0 - smoothstep(0.8, 1.0, share))
		tint.a = 1.0 - smoothstep(0.62, 1.0, share + 0.3 * (Shore.wind(spot * 2.0 + Vector2(8, 2)) - 0.5) * patchy)
		tool.set_color(tint)
		tool.add_vertex(Vector3(spot.x, _spring_m(middle + spot, share, sheet, gusts[turn]) - at.y, spot.y)))
	bank.surface_set_material(0, _sand())
	var spring := MeshInstance3D.new()
	spring.mesh = bank
	spring.position = at
	spring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var water: ArrayMesh = _rings(SPRING_WATER_RINGS, func(tool: SurfaceTool, ring: int, turn: int) -> void:
		var share: float = float(ring) / SPRING_WATER_RINGS
		var spot: Vector2 = Vector2.from_angle(TAU * turn / TURNS) * shore[turn] * share
		var shore_m: float = shore[turn] * (1.0 - share)
		tool.set_uv(Vector2(shore_m, 0.0))
		tool.set_color(SHALLOW.lerp(DEEP, smoothstep(0.1, 0.9, shore_m)).srgb_to_linear())
		tool.add_vertex(Vector3(spot.x, SPRING_LIFT_M, spot.y)))
	water.surface_set_material(0, _water())
	var pool: MeshInstance3D = _drawn(water, "Water")
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spring.add_child(pool)

	var stones := Shore.new()
	stones.bank = func(spot: Vector2) -> float:
		var way: Vector2 = spot - middle
		var turn: int = int(fposmod(way.angle(), TAU) / TAU * TURNS) % TURNS
		var start: float = shore[turn] - 0.2
		return _spring_m(spot, clampf((way.length() - start) / (ends[turn] - start), 0.0, 1.0), sheet, gusts[turn])
	for i: int in SPRING_STONES.size():
		var turn: int = SPRING_STONES[i]
		var out := Vector2.from_angle(TAU * turn / TURNS)
		var size: float = [0.34, 0.27, 0.38, 0.24][i]
		var foot: Vector2 = middle + out * (shore[turn] + 0.05)
		var along: Vector2 = out.orthogonal() * (1.0 if i % 2 else -1.0)
		# No loose chips farther out: the ground is lower there, and their dark feet would stand clear.
		stones._stone(foot, size, along.angle(), sheet)
		stones._stone(foot + size * (along * 1.2 + out * 0.3), size * 0.62, along.angle() + 0.6, sheet)
		stones._stone(foot + size * (out * 0.35 - along * 1.15), size * 0.45, along.angle() - 0.8, sheet)
	var drawing: MeshInstance3D = _drawn(stones.mesh(), "SpringStones")
	# The stones are laid out in the farm's own coordinates.
	drawing.position = -at
	drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spring.add_child(drawing)
	return spring


## The look of still water, one for the ford and the spring, and the river's own.
static func _water() -> ShaderMaterial:
	return RiverLook.water_look()


## A bank's sand, which thins out into the ground. Both banks share it.
static func _sand() -> StandardMaterial3D:
	if _sand_look == null:
		_sand_look = StandardMaterial3D.new()
		_sand_look.vertex_color_use_as_albedo = true
		_sand_look.vertex_color_is_srgb = true
		_sand_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_sand_look.roughness = 1.0
	return _sand_look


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


static func _rings(rings: int, point: Callable, lapped: bool = false) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if lapped:
		tool.set_custom_format(0, SurfaceTool.CUSTOM_R_FLOAT)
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
	var level := Terrain.WASH_LEVEL_M + WATER_LIFT_M + 0.017 + minf(from_m + pond_reach_m(gust), 0.5) * 0.29
	lie = maxf(lie, lerpf(level, lie, smoothstep(0.34, 1.0, from_m)))
	# Up from the water in a round slope, then down again behind in a short steep one.
	var crest := _pond_crest_m(gust)
	if from_m > crest + 0.5:
		return lie
	var high := lerpf(0.07, POND_LIP_M, gust.x)
	return lie + high * smoothstep(-pond_reach_m(gust), crest, from_m) * (1.0 - smoothstep(crest + 0.08, crest + 0.5, from_m))


## How far the pond's bank reaches in over the water on a spoke: small bars and bites.
static func pond_reach_m(gust: Vector2) -> float:
	return POND_REACH_M * smoothstep(0.3, 1.0, gust.y)


static func _pond_crest_m(gust: Vector2) -> float:
	return 0.36 + 0.3 * gust.y


## Smooth water and the sandy bank round it, for Ford in the cute look.
static func add_pool(parent: Node3D) -> void:
	var shore: PackedFloat32Array = shoreline()
	# Both ends of the wrap sample the same wind field. Hold it along each spoke.
	var wind: Array[Vector2] = []
	for turn: int in TURNS:
		var edge := Terrain.WASH_AT + _way(turn) * shore[turn]
		wind.append(Vector2(Shore.wind(edge * 0.79), Shore.wind(edge * 0.57 + Vector2(9, 4))))
	var water: ArrayMesh = _rings(WATER_RINGS, func(tool: SurfaceTool, ring: int, turn: int) -> void:
		var share: float = float(ring) / WATER_RINGS
		var reach: Vector2 = _way(turn) * shore[turn]
		var at: Vector2 = Terrain.WASH_AT + reach * share
		var shore_m: float = reach.length() * (1.0 - share)
		tool.set_uv(Vector2(shore_m, 0.0))
		tool.set_color(SHALLOW.lerp(DEEP, smoothstep(0.2, 2.2, shore_m)).srgb_to_linear())
		tool.set_custom(0, Color(pond_reach_m(wind[turn]) if shore_m < 2.0 else 0.0, 0.0, 0.0))
		tool.add_vertex(Vector3(at.x, Terrain.WASH_LEVEL_M + WATER_LIFT_M, at.y)), true)
	water.surface_set_material(0, _water())
	var pool: MeshInstance3D = _drawn(water, "Water")
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pool)

	var bank: ArrayMesh = _rings(BANK_RINGS, func(tool: SurfaceTool, ring: int, turn: int) -> void:
		var share: float = float(ring) / BANK_RINGS
		var way: Vector2 = _way(turn)
		# The sand starts under the water, also where it reaches in, and follows the ground up out of it.
		var start: float = minf(shore[turn] * 0.75, shore[turn] - (pond_reach_m(wind[turn]) + 0.35) / way.length())
		var out: float = lerpf(start, Terrain.WASH_REACH + 0.25, pow(share, 1.5))
		var at: Vector2 = Terrain.WASH_AT + way * out
		var from_m: float = way.length() * (out - shore[turn])
		var gust: Vector2 = wind[turn]
		var reach := pond_reach_m(gust)
		var crest := _pond_crest_m(gust)
		var colour := WET
		if from_m < crest + 0.7:
			var lip := POND_LIP.darkened(0.12 * Shore.wind(at * 2.1 + Vector2(5, 1)))
			colour = WET.darkened(0.12).lerp(lip, smoothstep(-reach + 0.03, lerpf(-reach, crest, 0.7), from_m))
			# The back of the lip lies in its own shade, and the ground round it is damp in uneven patches.
			colour = colour.lerp(POND_BACK, smoothstep(crest + 0.04, crest + 0.34, from_m))
		if from_m > crest + 0.36:
			var worn := from_m - crest + 1.3 * (Shore.wind(at * 1.1) - 0.5)
			var damp := POND_DAMP.lerp(GROUND, smoothstep(0.35, 2.0, worn))
			colour = colour.lerp(damp, smoothstep(crest + 0.36, crest + 0.7, from_m))
		colour.a = 1.0 - smoothstep(0.75, 1.0, share)
		tool.set_color(colour)
		# Kept for settle_bank, which clears and restores the colour's own.
		tool.set_uv(Vector2(colour.a, 0.0))
		tool.add_vertex(Vector3(at.x, _bank_m(at, from_m, gust), at.y)))
	bank.surface_set_material(0, _sand())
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

	var growth: ArrayMesh = Banks.growth([4, 14, 33, 37, 52, 63, 67, 78, 91], func(turn: int, from_m: float) -> Vector3:
		var way: Vector2 = _way(turn)
		var at: Vector2 = Terrain.WASH_AT + way * (shore[turn] + from_m / way.length())
		return Vector3(at.x, _bank_m(at, from_m, wind[turn]), at.y))
	parent.add_child(_drawn(growth, "PondGrass"))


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
