class_name BigScatter
extends Node3D
## Fixed surface obstacles. Each recipe fits wholly inside its own scatter cell.

# [PLACEHOLDER] Roll thresholds out of 256, indexed by grade.
const CHANCE: Array[int] = [0, 0, 0, 3, 5, 13]
const ROLL_SALT: int = 64 # [PLACEHOLDER] Separate from the small scatter salts.
# [PLACEHOLDER] Each 3 × 3 block of scatter cells shares a patch roll.
const PATCH_CELLS: int = 3
const PATCH_SALT: int = 67
const PATCH_THRESHOLD: int = 150
const PATCH_CHANCE: int = 112
const WORLD_LAYER: int = 1
# [PLACEHOLDER] Metres, and position ticks (sixteenths of a metre) for lane rasterization.
const ROVER_HALF_M: float = 1.25
const TURN_RADIUS_M: float = 4.0
const LANE_MARGIN_M: float = 0.5
const CELL_CORNER_M: float = 1.5 # Upper bound on centre-to-corner distance.
## Half of a branch road's clutter-free strip (layout_density.md: lanes at least 6 m wide).
const BRANCH_HALF_M: float = 3.0
const TICKS_PER_M: int = 16

# [PLACEHOLDER] Box dimensions in half-metres (width, height, depth) and primitive tint.
const SIGN_CLEAR_M: float = 1.5  # [PLACEHOLDER]
const RECIPES: Dictionary[StringName, Array] = {
	&"boulder": [Vector3i(6, 5, 5), Color(0.50, 0.32, 0.24)],
	&"fallen_slab": [Vector3i(7, 2, 4), Color(0.55, 0.39, 0.31)],
	&"broken_ledge": [Vector3i(7, 4, 5), Color(0.57, 0.36, 0.28)],
	&"basalt_block": [Vector3i(5, 5, 6), Color(0.23, 0.22, 0.25)],
	&"flow_ridge": [Vector3i(7, 3, 4), Color(0.31, 0.28, 0.30)],
	&"frost_boulder": [Vector3i(5, 5, 6), Color(0.65, 0.78, 0.87)],
	&"frost_slab": [Vector3i(7, 2, 4), Color(0.66, 0.82, 0.93)],
}
## Irregular stone for each recipe. A block picks one file and a quarter-turn from its cell.
## [PLACEHOLDER] The collision box stays the recipe size; the mesh is fitted into it.
const STONE_MODELS: Dictionary[StringName, Array] = {
	&"boulder": ["boulder_a", "boulder_b", "boulder_c", "boulder_d"],
	&"fallen_slab": ["env_layered_outcrop", "zone_valles_layered_slab", "env_ventifact_rock_b"],
	&"broken_ledge": ["env_ventifact_rock", "env_ventifact_rock_b", "env_layered_outcrop"],
	&"basalt_block": ["basalt_column_cluster", "env_basalt_rubble_variant", "zone_basalt_pillar_stub"],
	&"flow_ridge": ["env_basalt_rubble_variant", "env_layered_outcrop", "basalt_column_cluster"],
	&"frost_boulder": ["boulder_a_snow", "boulder_b_snow", "boulder_c_snow", "env_frost_rock", "env_ice_cliff_chunk"],
	&"frost_slab": ["polar_frost_drift", "env_frost_rock", "boulder_d_snow"],
}
const STONE_YAW_STEPS: int = 4 # [PLACEHOLDER] Quarter-turns baked into the mesh.
const STONE_SALT: int = 91 # [PLACEHOLDER] Separate from the placement salts.
const STONE_ROUGHNESS: float = 0.85 # [PLACEHOLDER]
const STONE_DEFAULT_COLOR := Color(0.45, 0.32, 0.24) # [PLACEHOLDER]
const FALLBACK_HIGHLIGHT: float = 0.15 # [PLACEHOLDER]
const FALLBACK_SHADOW: float = 0.20 # [PLACEHOLDER]

static var _stone_scenes: Dictionary[String, PackedScene] = {}
static var _stone_meshes: Dictionary[String, ArrayMesh] = {}

## props() for the latest seed only, by `raw`. SurfaceScatter.reset() and EnvScatter.reset()
## forget it with the masks it is worked out from.
static var _kept: Dictionary[bool, Array] = {}
static var _kept_seed: int = 0

var _bodies: Array[StaticBody3D] = []
var _shapes: Array[CollisionShape3D] = []
var _props_at: Dictionary[Vector2i, PackedInt32Array] = {}
var _hidden: Dictionary[int, bool] = {}


## `raw` leaves out the two checks that read small scatter or the env props (the small-prop veto and
## the mast/beacon reservation): the basalt anchor asks which cells a big prop could take, and must not loop back.
## The props are shared by every caller and read-only; the list is the caller's own.
static func props(world_seed: int, raw: bool = false) -> Array[Dictionary]:
	if _kept_seed != world_seed:
		_kept.clear()
		_kept_seed = world_seed
	if not _kept.has(raw):
		var found: Array[Dictionary] = _work_out(world_seed, raw)
		for prop: Dictionary in found:
			(prop["cells"] as Array).make_read_only()
			prop.make_read_only()
		_kept[raw] = found
	return _kept[raw].duplicate()


static func reset() -> void:
	_kept.clear()


static func _work_out(world_seed: int, raw: bool) -> Array[Dictionary]:
	var blocked: Dictionary[Vector2i, bool] = keep_clear(world_seed, false, not raw)
	var packed_blocked: Dictionary[Vector2i, bool] = keep_clear(world_seed, true, not raw)
	var weights: Dictionary[StringName, Dictionary] = {}
	for biome: StringName in BiomeData.ids():
		var ends: Dictionary[StringName, int] = {}
		var total: int = 0
		for entry: Dictionary in DensityData.clutter(BiomeData.density(biome)):
			var kind := StringName(entry["kind"])
			if RECIPES.has(kind):
				total += maxi(1, roundi(float(entry["weight"]) * 1024.0)) # Same weight precision as small scatter.
				ends[kind] = total
		if not ends.is_empty():
			weights[biome] = ends
	var out: Array[Dictionary] = []
	var edge: int = SurfaceScatter._floor_div(Terrain.HALF_M, SurfaceScatter.CELL_M)
	for z: int in range(-edge, edge):
		for x: int in range(-edge, edge):
			var roll: int = SurfaceScatter.cell_hash(world_seed, x, z, ROLL_SALT) & 255
			if roll >= PATCH_CHANCE:
				continue
			var packed: bool = _packed_patch(world_seed, x, z)
			if roll >= CHANCE[5] and not packed:
				continue
			var prop: Dictionary = _cell_prop(world_seed, Vector2i(x, z), roll, packed, weights, blocked, packed_blocked, raw)
			if not prop.is_empty():
				var size: Vector3 = prop.size
				if raw or not DrawnPaths.on_dealt_path(prop.at, Vector2(size.x, size.z).length() * 0.5):
					out.append(prop)
	return out


static func _packed_patch(world_seed: int, cx: int, cz: int) -> bool:
	var patch_x: int = SurfaceScatter._floor_div(cx, PATCH_CELLS)
	var patch_z: int = SurfaceScatter._floor_div(cz, PATCH_CELLS)
	return (SurfaceScatter.cell_hash(world_seed, patch_x, patch_z, PATCH_SALT) & 255) < PATCH_THRESHOLD


static func _cell_prop(world_seed: int, cell: Vector2i, roll: int, packed: bool, weights: Dictionary,
		blocked: Dictionary[Vector2i, bool], packed_blocked: Dictionary[Vector2i, bool], raw: bool = false) -> Dictionary:
	var corner: Vector2i = cell * SurfaceScatter.CELL_M
	var at: Vector2i = corner + Vector2i.ONE * (SurfaceScatter.CELL_M >> 1)
	var grade: int = SurfaceScatter.grade_for(Vector2(at))
	var chance: int = PATCH_CHANCE if grade == 5 and packed else CHANCE[grade]
	if roll >= chance:
		return {}
	var biome: StringName = BiomeData.biome_at(Vector2(at))
	if not weights.has(biome):
		return {}
	var clearance: Dictionary[Vector2i, bool] = packed_blocked if grade == 5 else blocked
	# The centred recipes overlap every terrain cell in this scatter cell.
	var cells: Array[Vector2i] = []
	var first := Vector2i(SurfaceScatter._floor_div(corner.x, Terrain.CELL_M), SurfaceScatter._floor_div(corner.y, Terrain.CELL_M))
	var across: int = SurfaceScatter._floor_div(SurfaceScatter.CELL_M, Terrain.CELL_M)
	for z: int in across:
		for x: int in across:
			var terrain_cell: Vector2i = first + Vector2i(x, z)
			if GolfCart.SITE.has_point(terrain_cell) or clearance.has(terrain_cell):
				return {}
			var centre: Vector2 = (Vector2(terrain_cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
			if SurfaceScatter.in_open_band(centre, BiomeData.biome_at(centre)):
				return {}
			cells.append(terrain_cell)
	# Keep the original small-scatter veto so visual pads cannot open new big placements.
	if not raw and not SurfaceScatter.cell_props(world_seed, cell.x, cell.y, false).is_empty():
		return {}
	var ends: Dictionary = weights[biome]
	var pick: int = SurfaceScatter.cell_hash(world_seed, cell.x, cell.y, ROLL_SALT + 1) % int(ends.values().back())
	var turn: int = SurfaceScatter.cell_hash(world_seed, cell.x, cell.y, ROLL_SALT + 2) & 1
	for kind: StringName in ends:
		if pick < int(ends[kind]):
			var size: Vector3i = RECIPES[kind][0]
			if turn != 0:
				size = Vector3i(size.z, size.y, size.x)
			return {"kind": kind, "at": Vector2(at), "size": Vector3(size) * 0.5, "cells": cells, "biome": biome}
	return {}


## Placement clearance, also used with the default slope for save nudge destinations.
static func keep_clear(world_seed: int, use_drive_limit: bool = false, reserve_env: bool = false) -> Dictionary[Vector2i, bool]:
	var blocked: Dictionary[Vector2i, bool] = SurfaceScatter.shared_keep_clear(world_seed, use_drive_limit)
	mark_keep_clear(blocked)
	SurfaceScatter._mark_footprints(blocked, Fishing.landmark_footprints())
	# Slice 310: no block stands against the wind sock mast or a storm beacon. EnvScatter works
	# its spots out from the clearance without this, so the two never wait on each other.
	if reserve_env:
		blocked.merge(EnvScatter.reserved_cells(world_seed))
	return blocked


## Extra clearance for big bodies and their rover approaches.
static func mark_keep_clear(blocked: Dictionary[Vector2i, bool]) -> void:
	blocked.merge(lane_cells(ROVER_HALF_M + LANE_MARGIN_M + CELL_CORNER_M))
	blocked.merge(branch_cells(ROVER_HALF_M + LANE_MARGIN_M + CELL_CORNER_M))
	SurfaceScatter._mark_footprints(blocked, BasaltDressing.landmark_footprints())
	# The live surface also has gates and tracks beyond the biome table's waypoints.
	for entry: Vector3 in surface_ways_in():
		SurfaceScatter._mark_circle(blocked, Vector2(entry.x, entry.z), SurfaceScatter.ENTRANCE_CLEAR_M)
	# No clutter in front of or inside an exit signpost (slice 213).
	for entry: Dictionary in ExitSignposts.signs():
		SurfaceScatter._mark_circle(blocked, entry["at"], SIGN_CLEAR_M)
	# Mark every cell touching plaza paint. Each prop fits wholly in its own cell.
	for plaza: Dictionary in StationLayout.plazas():
		SurfaceScatter._mark_circle(blocked, StationLayout.point(plaza.get("at")), StationLayout.plaza_radius(plaza) + BiomeData.ROAD_EDGE_M)


static func surface_ways_in() -> Array[Vector3]:
	return [
		GameState.TUNNEL_PAD, GameState.AQUIFER_PAD, GameState.MINE_PAD,
		GameState.MINE_PAD + GameState.MINE_TRIGGER_OFFSET, GameState.ICE_PAD,
		GameState.ICE_PAD + GameState.ICE_TRIGGER_OFFSET, GameState.VALLES_PAD,
		GameState.VALLES_PAD + GameState.ICE_TRIGGER_OFFSET, GameState.OLYMPUS_PAD,
		GameState.OLYMPUS_PAD + GameState.ICE_TRIGGER_OFFSET, GameState.POLAR_PAD,
		GameState.POLAR_PAD + GameState.ICE_TRIGGER_OFFSET,
	]


## The branch roads' clear strips, with a turning circle at the pad end (the other end
## joins a road or the farm). Clutter keeps off them; digging is refused on the road
## cells alone (BiomeData.is_road_cell), so these are not part of lane_cells.
static func branch_cells(extra_m: float = 0.0) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for points: Array in BiomeData.branches().values():
		if points.size() < 2:
			continue
		for i: int in range(points.size() - 1):
			_mark_strip(out, points[i], points[i + 1], BRANCH_HALF_M + extra_m)
		_mark_strip(out, points.back(), points.back(), TURN_RADIUS_M + extra_m)
	return out


## Both ends get a turning circle. The extra clearance applies to the strip and circles.
static func lane_cells(extra_m: float = 0.0) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for biome: StringName in BiomeData.ids():
		for lane: Dictionary in DensityData.lanes(BiomeData.density(biome)):
			var points: Array[Vector2] = lane["points"]
			for i: int in range(points.size() - 1):
				_mark_strip(out, points[i], points[i + 1], float(lane["half_m"]) + extra_m)
			for end: Vector2 in [points.front(), points.back()]:
				_mark_strip(out, end, end, TURN_RADIUS_M + extra_m)
	return out


static func _mark_strip(out: Dictionary[Vector2i, bool], from: Vector2, to: Vector2, half_m: float) -> void:
	var a := Vector2i((from * TICKS_PER_M).round())
	var b := Vector2i((to * TICKS_PER_M).round())
	var radius: int = ceili(half_m * TICKS_PER_M)
	var step: int = Terrain.CELL_M * TICKS_PER_M
	var low: Vector2i = a.min(b) - Vector2i.ONE * radius
	var high: Vector2i = a.max(b) + Vector2i.ONE * radius
	for z: int in range(SurfaceScatter._floor_div(low.y, step), SurfaceScatter._floor_div(high.y, step) + 1):
		for x: int in range(SurfaceScatter._floor_div(low.x, step), SurfaceScatter._floor_div(high.x, step) + 1):
			var cell := Vector2i(x, z)
			var centre: Vector2i = cell * step + Vector2i.ONE * (step >> 1)
			if _within_strip(centre, a, b, radius * radius):
				out[cell] = true


static func _within_strip(at: Vector2i, a: Vector2i, b: Vector2i, radius_squared: int) -> bool:
	var along: Vector2i = b - a
	var offset: Vector2i = at - a
	var projection: int = offset.x * along.x + offset.y * along.y
	if projection <= 0:
		return offset.length_squared() <= radius_squared
	var length_squared: int = along.length_squared()
	if projection >= length_squared:
		return (at - b).length_squared() <= radius_squared
	var cross: int = along.x * offset.y - along.y * offset.x
	return cross * cross <= radius_squared * length_squared


func build(world_seed: int) -> void:
	for child: Node in get_children():
		child.free()
	_bodies.clear()
	_shapes.clear()
	_props_at.clear()
	_hidden.clear()
	for prop: Dictionary in props(world_seed):
		var kind: StringName = prop["kind"]
		var at: Vector2 = prop["at"]
		var size: Vector3 = prop["size"]
		var body := StaticBody3D.new()
		body.collision_layer = WORLD_LAYER
		body.collision_mask = 0
		body.position = Vector3(at.x, Terrain.height(at, {}, true) + size.y * 0.5, at.y)
		var box := BoxShape3D.new()
		box.size = size
		var shape := CollisionShape3D.new()
		shape.shape = box
		body.add_child(shape)
		var drawing := MeshInstance3D.new()
		# One fitted stone per file, box and quarter-turn, shared by every block that picks it.
		var salt: int = SurfaceScatter.cell_hash(world_seed, int(round(at.x)), int(round(at.y)), STONE_SALT)
		drawing.mesh = stone_mesh(kind, size, salt)
		drawing.position.y = -size.y * 0.5
		body.add_child(drawing)
		var index: int = _bodies.size()
		for cell: Vector2i in prop["cells"]:
			var indices: PackedInt32Array = big_props_at(cell)
			indices.append(index)
			_props_at[cell] = indices
		_bodies.append(body)
		_shapes.append(shape)
		add_child(body)
	refresh()


func big_props_at(cell: Vector2i) -> PackedInt32Array:
	return _props_at.get(cell, PackedInt32Array())


func is_hidden(index: int) -> bool:
	return _hidden.has(index)


func refresh() -> void:
	var hidden_now: Dictionary[int, bool] = {}
	for edits: Dictionary in [GameState.dug, GameState.stone_pieces, Structures.Lots.cells(), UmbraCamp.cells(), CupboardCrack.cells(), SnowBank.cells(), SnowPlay.cells(), GameState.Castles.clearing(), GameState.Shoes.clearing()]:
		for cell: Vector2i in edits:
			for index: int in big_props_at(cell):
				hidden_now[index] = true
	for index: int in _hidden:
		if not hidden_now.has(index):
			_set_hidden(index, false)
	for index: int in hidden_now:
		if not _hidden.has(index):
			_set_hidden(index, true)
	_hidden = hidden_now


func _set_hidden(index: int, hidden: bool) -> void:
	_bodies[index].visible = not hidden
	if is_inside_tree():
		_shapes[index].set_deferred(&"disabled", hidden)
	else:
		_shapes[index].disabled = hidden


## Irregular stone fitted to `size` (base at y = 0, centred on x/z). Same salt, same mesh.
static func stone_mesh(kind: StringName, size: Vector3, salt: int) -> ArrayMesh:
	var files: Array = STONE_MODELS[kind]
	var pick: int = absi(salt)
	var file: String = files[pick % files.size()]
	var yaw: int = (pick >> 4) & (STONE_YAW_STEPS - 1)
	var key := "%s|%s|%s|%d" % [kind, file, size, yaw]
	if _stone_path(file) != _shipped_stone_path(file):
		key += "|cute"
	if _stone_meshes.has(key):
		return _stone_meshes[key]
	var baked: ArrayMesh = _bake_stone(file, size, yaw)
	if baked == null or baked.get_surface_count() == 0:
		baked = _fallback_stone(kind, size, hash(key))
	OccluderFade.convert_mesh(baked)
	_stone_meshes[key] = baked
	return baked


## Drops the baked stone meshes so a reset starts clean.
static func clear_stone_cache() -> void:
	_stone_meshes.clear()
	_stone_scenes.clear()


static func _shipped_stone_path(file: String) -> String:
	return "res://assets/voxels/%s.glb" % file


## The stone glb actually loaded (the cute copy when that look is on and has one).
static func _stone_path(file: String) -> String:
	return CuteLook.model_path(_shipped_stone_path(file))


static func _stone_scene(file: String) -> PackedScene:
	# Keyed by the loaded path, so toggling the cute look never reuses the other scene.
	var path := _stone_path(file)
	if _stone_scenes.has(path):
		return _stone_scenes[path]
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	if scene != null:
		_stone_scenes[path] = scene
	return scene


## Copies the glb into a box of `size`. Yaw is baked so the mesh stays axis-aligned with the collision box.
static func _bake_stone(file: String, size: Vector3, yaw_steps: int) -> ArrayMesh:
	var scene: PackedScene = _stone_scene(file)
	if scene == null:
		return null
	var inst: Node = scene.instantiate()
	var parts: Array[Dictionary] = []
	_gather_stone(inst, Transform3D.IDENTITY, parts)
	inst.free()
	if parts.is_empty():
		return null
	var vmin := Vector3(INF, INF, INF)
	var vmax := Vector3(-INF, -INF, -INF)
	for part: Dictionary in parts:
		for v: Vector3 in (part["verts"] as PackedVector3Array):
			vmin = vmin.min(v)
			vmax = vmax.max(v)
	var centre := (vmin + vmax) * 0.5
	var yaw := Basis(Vector3.UP, float(yaw_steps) * TAU / float(STONE_YAW_STEPS))
	vmin = Vector3(INF, INF, INF)
	vmax = Vector3(-INF, -INF, -INF)
	for part: Dictionary in parts:
		var verts: PackedVector3Array = part["verts"]
		var norms: PackedVector3Array = part["norms"]
		for i: int in verts.size():
			var spun: Vector3 = yaw * (verts[i] - centre) + centre
			verts[i] = spun
			norms[i] = (yaw * norms[i]).normalized()
			vmin = vmin.min(spun)
			vmax = vmax.max(spun)
		part["verts"] = verts
		part["norms"] = norms
	var span := vmax - vmin
	span.x = maxf(span.x, 0.001)
	span.y = maxf(span.y, 0.001)
	span.z = maxf(span.z, 0.001)
	var mesh := ArrayMesh.new()
	for part: Dictionary in parts:
		var src: PackedVector3Array = part["verts"]
		var src_n: PackedVector3Array = part["norms"]
		var fitted := PackedVector3Array()
		var fitted_n := PackedVector3Array()
		fitted.resize(src.size())
		fitted_n.resize(src.size())
		for i: int in src.size():
			var v: Vector3 = src[i]
			fitted[i] = Vector3(
				(v.x - vmin.x) / span.x * size.x - size.x * 0.5,
				(v.y - vmin.y) / span.y * size.y,
				(v.z - vmin.z) / span.z * size.z - size.z * 0.5)
			var n: Vector3 = src_n[i]
			fitted_n[i] = Vector3(n.x * span.x / size.x, n.y * span.y / size.y, n.z * span.z / size.z).normalized()
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = fitted
		arrays[Mesh.ARRAY_NORMAL] = fitted_n
		var indices: PackedInt32Array = part["indices"]
		if not indices.is_empty():
			arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var material := StandardMaterial3D.new()
		material.albedo_color = part["color"]
		material.roughness = STONE_ROUGHNESS
		material.metallic = 0.0
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh


static func _gather_stone(node: Node, parent: Transform3D, parts: Array[Dictionary]) -> void:
	var here := parent
	var spatial := node as Node3D
	if spatial != null:
		here = parent * spatial.transform
	var drawn := node as MeshInstance3D
	if drawn != null and drawn.mesh != null:
		var rot := here.basis.inverse().transposed()
		for surface: int in drawn.mesh.get_surface_count():
			var src: Array = drawn.mesh.surface_get_arrays(surface)
			var local: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
			if local.is_empty():
				continue
			var verts := PackedVector3Array()
			var norms := PackedVector3Array()
			verts.resize(local.size())
			norms.resize(local.size())
			var src_norms := PackedVector3Array()
			var raw_norms: Variant = src[Mesh.ARRAY_NORMAL]
			if raw_norms is PackedVector3Array:
				src_norms = raw_norms
			for i: int in local.size():
				verts[i] = here * local[i]
				var n := Vector3.UP
				if i < src_norms.size():
					n = src_norms[i]
				norms[i] = (rot * n).normalized()
			var indices := PackedInt32Array()
			var raw_index: Variant = src[Mesh.ARRAY_INDEX]
			if raw_index is PackedInt32Array:
				indices = (raw_index as PackedInt32Array).duplicate()
			var color := STONE_DEFAULT_COLOR
			var mat := drawn.mesh.surface_get_material(surface) as StandardMaterial3D
			if mat != null:
				color = mat.albedo_color
			parts.append({
				"verts": verts,
				"norms": norms,
				"indices": indices,
				"color": color,
			})
	for child: Node in node.get_children():
		_gather_stone(child, here, parts)


static func _fallback_stone(kind: StringName, size: Vector3, salt: int) -> ArrayMesh:
	var tint: Color = RECIPES[kind][1]
	var src: ArrayMesh = VoxelRock.rock_mesh(size, [tint, tint.lightened(FALLBACK_HIGHLIGHT), tint.darkened(FALLBACK_SHADOW)], salt, VoxelRock.Style.ASTEROID)
	var mesh := ArrayMesh.new()
	for surface: int in src.get_surface_count():
		var arrays: Array = src.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i: int in verts.size():
			verts[i] = verts[i] + Vector3(0.0, size.y * 0.5, 0.0)
		arrays[Mesh.ARRAY_VERTEX] = verts
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(surface, VoxelRock.material())
	return mesh
