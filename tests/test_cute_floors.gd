extends RefCounted
## In the cute look no outdoor floor may lie within a centimetre of the ground or of another floor
## over it, or the two flicker. Worked out from the meshes the farm scene really shows.

const GRID_M: float = 0.1
const CLOSE_M: float = 0.01
## Ground that climbs more than this for each metre along is a bank, not a floor. Kept under
## WestRiver.LIP_SLOPE, so the river's lip always counts as one.
const STEEP: float = 0.3
## A patch smaller than this is a voxel's edge, not a floor.
const PATCH_M2: float = 0.08
## Things that stand this high off the ground are not floors.
const FLOOR_TOP_M: float = 1.0
const WORLD_SEED: int = 1234


func _swept(node: Node) -> bool:
	return not (node is TerrainGround or node is RoadSurface or node is CharacterBody3D or node is GPUParticles3D or node is GridMap)


func _collect(node: Node, out: Array[Array]) -> void:
	if not _swept(node) or (node is Node3D and not (node as Node3D).visible):
		return
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append([node, (node as MeshInstance3D).mesh])
	elif node is CSGShape3D and (node as CSGShape3D).is_root_shape():
		out.append([node, (node as CSGShape3D).bake_static_mesh()])
		return
	for child: Node in node.get_children():
		_collect(child, out)


## [grid square] -> [[height, mesh path], ...] for every level face that looks up.
func _floors(farm: Node) -> Dictionary[Vector2i, Array]:
	var world: Node = farm.get_node("WorldView/WorldViewport/World")
	var meshes: Array[Array] = []
	_collect(world, meshes)
	var cache: Dictionary[Vector2i, float] = {}
	var out: Dictionary[Vector2i, Array] = {}
	for entry: Array in meshes:
		var node: Node3D = entry[0]
		var mesh: Mesh = entry[1]
		if mesh == null:
			continue
		var place: Transform3D = node.global_transform
		var box: AABB = place * mesh.get_aabb()
		var ground: float = RoadSurface.ground_m(Vector2(box.get_center().x, box.get_center().z), {}, cache)
		if box.position.y > ground + 2.0 or box.size.x * box.size.z < PATCH_M2:
			continue
		var label: String = str(world.get_path_to(node))
		for surface: int in mesh.get_surface_count():
			if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arrays: Array = mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = place * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
			for i: int in range(0, order.size() - 2, 3):
				_rasterise(points[order[i]], points[order[i + 1]], points[order[i + 2]], label, cache, out)
	return out


func _rasterise(a: Vector3, b: Vector3, c: Vector3, label: String, cache: Dictionary[Vector2i, float], out: Dictionary[Vector2i, Array]) -> void:
	# Godot winds front faces clockwise, so an upward face has a cross product that points down.
	if maxf(absf(a.y - b.y), absf(a.y - c.y)) > 0.002 or (b - a).cross(c - a).y >= 0.0:
		return
	var flat: Array[Vector2] = [Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)]
	var ground: float = RoadSurface.ground_m(flat[0], {}, cache)
	if a.y > ground + FLOOR_TOP_M or a.y < ground - FLOOR_TOP_M:
		return
	var low := Vector2i((flat[0].min(flat[1]).min(flat[2]) / GRID_M).floor())
	var high := Vector2i((flat[0].max(flat[1]).max(flat[2]) / GRID_M).ceil())
	for z: int in range(low.y, high.y):
		for x: int in range(low.x, high.x):
			var square := Vector2i(x, z)
			if not Geometry2D.point_is_inside_triangle((Vector2(square) + Vector2.ONE * 0.503) * GRID_M, flat[0], flat[1], flat[2]):
				continue
			if not out.has(square):
				out[square] = []
			out[square].append([a.y, label])


## Whether the ground slopes so much here that a level face crosses it in one clean line, as
## the river does at its banks. Only faces that run along each other flicker.
func _steep(square: Vector2i, cache: Dictionary[Vector2i, float]) -> bool:
	var at: Vector2 = (Vector2(square) + Vector2.ONE * 0.5) * GRID_M
	var rise := Vector2(
		RoadSurface.ground_m(at + Vector2(0.2, 0.0), {}, cache) - RoadSurface.ground_m(at - Vector2(0.2, 0.0), {}, cache),
		RoadSurface.ground_m(at + Vector2(0.0, 0.2), {}, cache) - RoadSurface.ground_m(at - Vector2(0.0, 0.2), {}, cache))
	return rise.length() / 0.4 > STEEP


## Whether this is only the river's water meeting its own bank. Nothing else gets the leave.
func _is_waterline(names: Array[String], square: Vector2i, cache: Dictionary[Vector2i, float]) -> bool:
	return names[0].contains("WestRiver/SoftWater") and names[1] == "ground" and (_steep(square, cache) or _under_bank(square))


## Whether the river's solid bank strip lies over this spot. The strip slopes with the land, so
## it is no floor itself, but nothing shows through it.
func _under_bank(square: Vector2i) -> bool:
	var at: Vector2 = (Vector2(square) + Vector2.ONE * 0.5) * GRID_M
	return RiverLook.bank_cover(at, WestRiver.shore_m(at)) >= 0.95


## "what over what" -> the area in square metres that lies too close to call.
func _clashes(farm: Node) -> Dictionary[String, float]:
	var cache: Dictionary[Vector2i, float] = {}
	var found: Dictionary[String, float] = {}
	var floors: Dictionary[Vector2i, Array] = _floors(farm)
	for square: Vector2i in floors:
		var ground: float = RoadSurface.ground_m((Vector2(square) + Vector2.ONE * 0.5) * GRID_M, {}, cache)
		var levels: Array = floors[square] + [[ground, "ground"]]
		levels.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])
		# Only what shows from above can flicker.
		if levels[0][0] - levels[1][0] < CLOSE_M and levels[0][1] != levels[1][1]:
			var names: Array[String] = [levels[0][1], levels[1][1]]
			names.sort()
			if _is_waterline(names, square, cache):
				continue
			var key: String = "%s / %s" % names
			found[key] = found.get(key, 0.0) + GRID_M * GRID_M
	return found


## Other slices' rocks, ice and clutter. They are not floors, though a chunk may have a level top.
const SCATTER: Array[String] = ["HillDressing", "BigScatter", "RoadEdges", "SurfaceScatter", "PolarTrack/",
	"BasaltDressing", "FrostDressing", "EnvDressing"]


## The farm scene with the look on or off, kept only while `check` runs.
func _with_farm(cute: bool, check: Callable) -> Variant:
	var was: int = CuteLook._forced
	CuteLook._forced = int(cute)
	GameState.new_farm()
	# A new farm rolls its own seed, and the rocks move with it.
	GameState.world_seed = WORLD_SEED
	var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	var result: Variant = check.call(farm)
	farm.free()
	GameState.new_farm()
	CuteLook._forced = was
	return result


func test_no_floor_flickers() -> String:
	var found: Variant = _with_farm(true, _clashes)
	if not found is Dictionary:
		return "The sweep did not finish"
	for pair: String in found:
		# A patch of scatter over anything but a floor is that slice's own business.
		if found[pair] >= PATCH_M2 and not SCATTER.any(func(part: String) -> bool: return pair.contains(part)):
			return "%s share %.2f m2 of one height" % [pair, found[pair]]
	return ""


## The sweep has to be able to see the fault it guards against: the plain look still has it.
func test_the_sweep_sees_the_old_fault() -> String:
	var found: Dictionary = _with_farm(false, _clashes)
	var bay: float = 0.0
	for pair: String in found:
		if pair.contains("BramBay") or pair.contains("RoverPadModel"):
			bay += found[pair]
	return "" if bay > 5.0 else "Expected the old bay floor clash, found %.2f m2" % bay


func _solids(farm: Node) -> Array:
	var out: Array = []
	for node: Node in farm.find_children("*", "", true, false):
		if node is CollisionObject3D or node is CollisionShape3D:
			out.append([node.get_class(), (node as Node3D).global_transform])
	return out


func test_nothing_solid_moves_with_the_look() -> String:
	var plain: Array = _with_farm(false, _solids)
	var cute: Array = _with_farm(true, _solids)
	if plain.size() < 20 or plain.size() != cute.size():
		return "The look changed the solid things: %d and %d" % [plain.size(), cute.size()]
	for i: int in plain.size():
		if plain[i][0] != cute[i][0] or not (plain[i][1] as Transform3D).is_equal_approx(cute[i][1]):
			return "%s moved from %s to %s" % [plain[i][0], plain[i][1].origin, cute[i][1].origin]
	return ""


func _posts(farm: Node) -> Dictionary:
	var world: Node = farm.get_node("WorldView/WorldViewport/World")
	var out: Dictionary = {}
	for node: Node in world.find_children("*", "Node3D", true, false):
		if node.get_parent() is RoadLamps or node.get_parent() is StationPlazas or node.get_parent() is ExitSignposts:
			var at: Vector3 = (node as Node3D).position
			out[str(world.get_path_to(node))] = Vector2(at.x, at.z)
	return out


## With the look off every lamp and sign stands on its gameplay spot; with it on, on its drawn one.
func test_posts_follow_the_look() -> String:
	for cute: bool in [false, true]:
		var posts: Dictionary = _with_farm(cute, _posts)
		var places: Array = posts.values()
		var expected: Array[Vector2] = []
		for id: StringName in RoadLamps.lamp_ids():
			expected.append_array(DrawnPosts.lamps(id) if cute else RoadLamps.spots(id))
		for plaza: Dictionary in StationLayout.plazas():
			expected.append_array(DrawnPosts.plaza_lamps(plaza) if cute else StationPlazas.lamp_spots(plaza))
			expected.append(DrawnPosts.plaza_sign(plaza) if cute else StationPlazas.sign_at(plaza))
		for entry: Dictionary in ExitSignposts.signs():
			expected.append(DrawnPosts.exit_sign(entry) if cute else entry["at"])
		if places.size() != expected.size():
			return "cute %s: %d posts stand, expected %d" % [cute, places.size(), expected.size()]
		for at: Vector2 in expected:
			if not places.any(func(place: Vector2) -> bool: return place.distance_to(at) < 0.001):
				return "cute %s: no post at %s" % [cute, at]
	return ""


## Only the river's water is let off, and only at its own bank.
func test_only_the_waterline_is_let_off() -> String:
	return _with_farm(true, func(_farm: Node) -> String:
		var cache: Dictionary[Vector2i, float] = {}
		var bank := Vector2i.MAX
		for x: int in range(-900, -600):
			if _under_bank(Vector2i(x, 500)):
				bank = Vector2i(x, 500)
				break
		if bank == Vector2i.MAX:
			return "no bank strip found on the river's west side"
		if not _is_waterline(["WestRiver/SoftWater", "ground"], bank, cache):
			return "the river's own waterline still counts"
		if _is_waterline(["Dock", "ground"], bank, cache):
			return "a floor beside the river is let off"
		if _is_waterline(["WestRiver/SoftWater", "ground"], Vector2i.ZERO, cache):
			return "water on level ground is let off"
		return "")
