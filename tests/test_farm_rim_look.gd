extends RefCounted
## The silhouette of the bank and the pieces drawn beyond the farm (slice 641).

const SEEDS: Array[int] = [0, 7, 357]
const NAMES: Array[String] = ["Bank", "Slabs", "Plates"]
## Seed 357 before the new cuts, in layout order.
const SAMPLES: Array = [
	[0, Vector2(-118.5890503, -124.4652176), Vector3(1.9670906, 1.5290219, 1.8643188), 0.9551757825, 1.0882375084, &"badlands"],
	[401, Vector2(124.5927353, -19.7539577), Vector3(1.2385688, 1.3298359, 0.9451381), 2.1573318243, 0.8883811512, &"badlands"],
	[870, Vector2(-124.4252014, 100.4272919), Vector3(0.4693884, 0.6020910, 0.3753310), 0.9297903064, 0.8979003291, &"badlands"],
]


static func _meshes() -> Array[ArrayMesh]:
	return [FarmEdges.boulder_mesh(), FarmEdges.slab_mesh(), FarmEdges.plate_mesh()]


static func _camera() -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(-35.264), deg_to_rad(45.0), 0.0))


## Each shared edge runs both ways exactly once. Clockwise faces enclose positive volume.
static func _shell(mesh: ArrayMesh) -> String:
	var arrays: Array = mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var edges: Dictionary[Vector2i, bool] = {}
	var volume: float = 0.0
	var low: float = INF
	var high: float = -INF
	for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
		if not normal.is_finite() or not normal.is_normalized():
			return "A rock has a broken normal."
	for point: Vector3 in points:
		if not point.is_finite() or Vector2(point.x, point.z).length() > FarmEdges.boulder_reach():
			return "A rock reaches too far at %s." % point
		low = minf(low, point.y)
		high = maxf(high, point.y)
	if low >= 0.0 or high < 0.3 or high > 1.001:
		return "A rock has no buried foot or its crown is outside the shading range."
	for i: int in range(0, indices.size(), 3):
		var a: Vector3 = points[indices[i]]
		var b: Vector3 = points[indices[i + 1]]
		var c: Vector3 = points[indices[i + 2]]
		var face: Vector3 = (c - a).cross(b - a)
		if face.length_squared() < 0.00000001:
			return "A rock has a collapsed face."
		volume += a.dot(face)
		for j: int in 3:
			var edge := Vector2i(indices[i + j], indices[i + (j + 1) % 3])
			if edges.has(edge):
				return "Two faces run the same way on %s." % edge
			edges[edge] = true
	for edge: Vector2i in edges:
		if not edges.has(Vector2i(edge.y, edge.x)):
			return "A rock is open along %s." % edge
	return "" if volume > 0.0 else "The faces point into the stone."


## Trace the upper outline across the same strip of screen, interpolating on triangle edges.
static func _profile(mesh: ArrayMesh, turn: Basis) -> PackedFloat32Array:
	var line := PackedFloat32Array()
	var faces: PackedVector3Array = mesh.get_faces()
	for column: int in range(-8, 9):
		var x: float = column * 0.08
		var top: float = 0.0
		for i: int in range(0, faces.size(), 3):
			for j: int in 3:
				var a: Vector3 = faces[i + j] * turn
				var b: Vector3 = faces[i + (j + 1) % 3] * turn
				if a.x <= x and x < b.x:
					top = maxf(top, lerpf(a.y, b.y, inverse_lerp(a.x, b.x, x)))
		line.append(top)
	return line


func test_three_closed_outlines() -> String:
	var meshes: Array[ArrayMesh] = _meshes()
	if meshes != _meshes():
		return "A rock was built twice."
	for mesh: ArrayMesh in meshes:
		var problem: String = _shell(mesh)
		if problem != "":
			return problem
	for turn: Basis in [Basis.IDENTITY, _camera()]:
		var profiles: Array[PackedFloat32Array] = []
		for mesh: ArrayMesh in meshes:
			var line: PackedFloat32Array = _profile(mesh, turn)
			for other: PackedFloat32Array in profiles:
				var change: float = 0.0
				for i: int in line.size():
					change += absf(other[i] - line[i])
				if change < 1.0:
					return "Two cuts have the same height profile or camera outline."
			profiles.append(line)
	return ""


## Each copy's color is brightened by PALEST, so the mesh has to carry the same factor the other way.
func test_dust_as_bright_as_the_ground() -> String:
	for mesh: ArrayMesh in _meshes():
		var arrays: Array = mesh.surface_get_arrays(0)
		if arrays[Mesh.ARRAY_COLOR] == null:
			return "A rock has no colors, so its dust glows."
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i: int in points.size():
			var bright: float = colors[i].r * FarmEdges.PALEST
			if absf(bright - (0.72 if points[i].y < 0.0 else 1.0)) > 0.02:
				return "The dust at %s is %.2f times the ground's color." % [points[i], bright]
	return ""


func test_original_boulders() -> String:
	var rocks: Array[Dictionary] = FarmEdges.layout_boulders(357)
	for sample: Array in SAMPLES:
		var rock: Dictionary = rocks[sample[0]]
		if rock["at"].distance_to(sample[1]) > 0.0001 or rock["size"].distance_to(sample[2]) > 0.00001 \
				or absf(rock["turn"] - sample[3]) > 0.000001 or absf(rock["tone"] - sample[4]) > 0.000001 or rock["kind"] != sample[5]:
			return "Boulder %d of seed 357 changed." % sample[0]
	return ""


func test_shapes_round_the_land() -> String:
	for world_seed: int in SEEDS:
		var sides: Array[int] = [0, 0, 0, 0]
		var kinds: Dictionary[StringName, int] = {}
		for rock: Dictionary in FarmEdges.layout_boulders(world_seed):
			var at: Vector2 = rock["at"]
			var side: int = int(at.x > 0.0) if absf(at.x) > absf(at.y) else 2 + int(at.y > 0.0)
			var kind: StringName = rock["kind"]
			var shape: int = rock["shape"]
			if shape < 0 or shape >= 3:
				return "Unknown shape at %s." % at
			sides[side] |= 1 << shape
			kinds[kind] = kinds.get(kind, 0) | (1 << shape)
		for mask: int in sides:
			if mask != 7:
				return "Seed %d is missing a cut on one side." % world_seed
		for kind: StringName in kinds:
			if kinds[kind] in [1, 2, 4]:
				return "Only one cut of %s on seed %d." % [kind, world_seed]
	return ""


## Compare the share of each cut across the same farms.
func test_shape_preferences() -> String:
	var kinds: Dictionary[StringName, Vector3i] = {}
	var ordinary := Vector3i.ZERO
	var small := Vector2i.ZERO
	var large := Vector2i.ZERO
	for world_seed: int in SEEDS:
		for rock: Dictionary in FarmEdges.layout_boulders(world_seed):
			var kind: StringName = rock["kind"]
			var slab: int = int(rock["shape"] == 1)
			var plate: int = int(rock["shape"] == 2)
			var sample := Vector3i(slab, plate, 1)
			if kind in [&"basalt_ridge", &"badlands", &"frost_flats"]:
				kinds[kind] = kinds.get(kind, Vector3i.ZERO) + sample
			else:
				ordinary += sample
			# [PLACEHOLDER] The half width where small flakes become more common.
			if rock["size"].x < 0.8:
				small += Vector2i(plate, 1)
			else:
				large += Vector2i(plate, 1)
	if small.x * large.y <= large.x * small.y:
		return "Small stones have too few plates."
	for kind: StringName in kinds:
		var count: Vector3i = kinds[kind]
		if kind == &"frost_flats":
			if count.y * ordinary.z <= ordinary.y * count.z:
				return "The frost has too few plates."
		elif count.x * ordinary.z <= ordinary.x * count.z:
			return "Too few standing slabs in %s." % kind
	return ""


## A different patch of dust at every position.
class Tint extends TerrainGround:
	func _apron_colour(at: Vector2) -> Color:
		return Color(0.25 + at.x * 0.001, 0.25 + at.y * 0.001, 0.32)


## Headless MultiMeshes discard the values written to their slots.
class Capture extends FarmEdges:
	var written: Dictionary[MultiMesh, Array] = {}

	func _write_copy(multi: MultiMesh, slot: int, pose: Transform3D, tint: Color, stone: Color) -> void:
		super._write_copy(multi, slot, pose, tint, stone)
		written.get_or_add(multi, []).append([slot, pose, tint, stone])


static func _outside(piece: Dictionary, mesh: ArrayMesh, rib: bool) -> String:
	var pose: Transform3D = piece["pose"]
	var at: Vector2 = piece["at"]
	if not pose.is_finite() or pose.origin.distance_to(Vector3(at.x, FarmEdges.bank_y(at), at.y)) > 0.03:
		return "A piece floats off the bank at %s." % at
	var buried: bool = false
	var visible: bool = false
	for vertex: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var point: Vector3 = pose * vertex
		var here := Vector2(point.x, point.z)
		var out_m: float = maxf(absf(point.x), absf(point.z)) - Terrain.HALF_M
		if out_m <= 0.0 or (rib and (out_m < 6.0 or out_m > 27.0)):
			return "A piece reaches outside its strip at %s." % point
		var height: float = point.y - FarmEdges.bank_y(here)
		if height > 0.7 * out_m:
			return "A piece hides the land at %s." % point
		buried = buried or height < 0.0
		visible = visible or height > 0.0
	return "" if buried and visible else "A piece at %s misses the surface." % at


static func _bank_problem(edges: FarmEdges) -> String:
	var meshes: Array[ArrayMesh] = _meshes()
	if edges.ribs.size() < 4 or edges.ribs.size() > 48:
		return "There are %d ribs on the bank." % edges.ribs.size()
	for rib: Dictionary in edges.ribs:
		var problem: String = _outside(rib, meshes[rib["shape"]], true)
		if problem != "":
			return problem
		if rib["size"].x < 2.0 or rib["size"].x < 3.0 * rib["size"].z or rib["size"].y > 1.0:
			return "A rib at %s is not long and low." % rib["at"]
	for rock: Dictionary in edges.boulders:
		if rock["size"].x < 1.4:
			continue
		var close: bool = false
		for skirt: Dictionary in edges.skirts:
			if skirt["at"].distance_to(rock["at"]) <= rock["size"].x * 1.01:
				close = true
				break
		if not close:
			return "No loose rubble at %s." % rock["at"]
	for skirt: Dictionary in edges.skirts:
		var problem: String = _outside(skirt, FarmEdges.foot_mesh(), false)
		if problem != "":
			return problem
		if skirt.has("cells") or skirt["colour"] != edges._colour(skirt["at"], 1.0):
			return "A skirt claims cells or has the wrong ground tint."
	for indices: PackedInt32Array in edges._by_cell.values():
		for index: int in indices:
			if index >= edges.feet.size():
				return "A bank piece was indexed for digging."
	return ""


static func _in_view(view: Array, pose: Transform3D) -> bool:
	if view.is_empty():
		return true
	var point: Vector3 = pose.origin * (view[2] as Basis)
	var delta: Vector2 = (Vector2(point.x, point.y) - view[0]).abs()
	var half: Vector2 = view[1] * 0.5 + Vector2.ONE * (FarmEdges.VIEW_MARGIN_M + 0.75 * FarmEdges.VIEW_STEP_M)
	return delta.x <= half.x and delta.y <= half.y


static func _packed(edges: Capture, view: Array) -> String:
	edges.written.clear()
	edges._seen = view
	edges._pack()
	var meshes: Array[ArrayMesh] = _meshes()
	var all: Array[Dictionary] = edges.boulders + edges.ribs
	for shape: int in 3:
		var drawing := edges.get_node(NAMES[shape]) as MultiMeshInstance3D
		var multi: MultiMesh = drawing.multimesh
		if multi.mesh != meshes[shape] or not multi.use_colors or not multi.use_custom_data or drawing.material_override != FarmEdges.rock_material():
			return "The %s drawing lost its cut or its colors." % drawing.name
		var copies: Array = edges.written.get(multi, [])
		var slot: int = 0
		for rock: Dictionary in all:
			if rock["shape"] != shape or not _in_view(view, rock["pose"]):
				continue
			var tint: Color = edges._ground._apron_colour(rock["at"]) * FarmEdges.PALEST
			var stone: Color = FarmEdges.rock_colour(rock["kind"], rock["tone"])
			if slot >= copies.size() or copies[slot] != [slot, rock["pose"], tint, stone]:
				return "The %s copy at %s is missing or has the wrong colors." % [drawing.name, rock["at"]]
			if DisplayServer.get_name() != "headless" and (not multi.get_instance_transform(slot).is_equal_approx(rock["pose"]) \
					or not multi.get_instance_color(slot).is_equal_approx(tint) or not multi.get_instance_custom_data(slot).is_equal_approx(stone)):
				return "The %s drawing lost the data at slot %d." % [drawing.name, slot]
			slot += 1
		if slot != copies.size() or slot != multi.visible_instance_count:
			return "The %s drawing shows the wrong number of rocks." % drawing.name
	var feet: MultiMesh = edges._feet_drawn
	var drifts: Array = edges.written.get(feet, [])
	var count: int = 0
	for i: int in edges.feet.size():
		var foot: Dictionary = edges.feet[i]
		if not edges._hidden.has(i) and _in_view(view, foot["pose"]):
			if count >= drifts.size() or drifts[count][1] != foot["pose"] or drifts[count][2] != foot["colour"]:
				return "The drift %d is missing from Feet, or another one took its place." % i
			count += 1
	for skirt: Dictionary in edges.skirts:
		if _in_view(view, skirt["pose"]):
			if count >= drifts.size() or drifts[count][1] != skirt["pose"] or drifts[count][2] != skirt["colour"]:
				return "The skirt at %s is missing from Feet." % skirt["at"]
			count += 1
	return "" if count == feet.visible_instance_count and feet.mesh == FarmEdges.foot_mesh() else "Feet lost a drift."


## A dug cell takes away its own drifts and no others.
static func _dug(edges: Capture) -> String:
	var before: Dictionary[int, bool] = edges._hidden.duplicate()
	for cell: Vector2i in edges._by_cell:
		var gone: Dictionary[int, bool] = {}
		for i: int in edges._by_cell[cell]:
			gone[i] = true
		# Not the first drift, and none that a story piece has hidden already.
		if gone.has(0) or gone.keys().any(func(i: int) -> bool: return before.has(i)):
			continue
		var problem: String = _packed(edges, [])
		var shown: int = edges._feet_drawn.visible_instance_count
		edges._hidden.merge(gone)
		if problem == "":
			problem = _packed(edges, [])
		if problem == "" and edges._feet_drawn.visible_instance_count != shown - gone.size():
			problem = "Digging a cell hid the wrong number of drifts."
		edges._hidden = before
		return problem if problem != "" else _packed(edges, [])
	return "No drift lies on a cell that can be dug."


static func _visit(edges: Capture) -> String:
	for world_seed: int in SEEDS:
		edges.build(world_seed)
		var problem: String = _bank_problem(edges)
		if problem != "":
			return problem
		var before: Array = [edges.boulders, edges.skirts, edges.ribs].duplicate(true)
		edges.build(world_seed)
		if edges.get_child_count() != 4 or before != [edges.boulders, edges.skirts, edges.ribs]:
			return "The rim changed on rebuilding seed %d." % world_seed
		for view: Array in [[], [Vector2(0, 108), Vector2(72, 42), _camera()], [Vector2(96, -60), Vector2(72, 42), _camera()],
				[Vector2(96, -60), Vector2(72, 42), Basis.from_euler(Vector3(deg_to_rad(-35.264), deg_to_rad(135.0), 0.0))], []]:
			problem = _packed(edges, view)
			if problem != "":
				return problem
		problem = _dug(edges)
		if problem != "":
			return problem
	return ""


func test_bank_and_moving_view() -> String:
	var edges := Capture.new()
	var ground := Tint.new()
	edges._ground = ground
	(Engine.get_main_loop() as SceneTree).root.add_child(edges)
	var problem: String = _visit(edges)
	edges.free()
	ground.free()
	return problem
