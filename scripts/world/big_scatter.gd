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

var _bodies: Array[StaticBody3D] = []
var _shapes: Array[CollisionShape3D] = []
var _props_at: Dictionary[Vector2i, PackedInt32Array] = {}
var _hidden: Dictionary[int, bool] = {}


## `raw` leaves out the two checks that read small scatter or the env props (the small-prop veto and
## the mast/beacon reservation): the basalt anchor asks which cells a big prop could take, and must not loop back.
static func props(world_seed: int, raw: bool = false) -> Array[Dictionary]:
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
			if clearance.has(terrain_cell):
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
	var meshes: Dictionary[String, Mesh] = {}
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
		# One voxel mesh per recipe and orientation, shared by instances; it fills the collision box exactly.
		var mesh_key := Vector3(size.x, size.y, size.z)
		var cache_key: String = "%s:%s" % [kind, mesh_key]
		if not meshes.has(cache_key):
			meshes[cache_key] = VoxelLook.block_mesh(size, RECIPES[kind][1], kind, kind == &"frost_boulder" or kind == &"frost_slab")
			OccluderFade.convert_mesh(meshes[cache_key])
		drawing.mesh = meshes[cache_key]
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
	for edits: Dictionary in [GameState.dug, GameState.stone_pieces]:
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
