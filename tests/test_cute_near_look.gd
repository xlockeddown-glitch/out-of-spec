extends RefCounted
## The soft shapes near the farm: the right ones are drawn, where they belong, and nothing is solid.

const LookHelper: GDScript = preload("res://tests/helpers/look.gd")
const CUTE_SCATTER: Array[StringName] = [&"scrub", &"dig_spoil", &"low_fence", &"survey_stake", &"instrument_case", &"cable_run", &"scrap"]
const SPRING_AT := Vector3(-30.0, 0.297031, -46.0)


## Runs `check` with the caches dropped on the way in and out.
func _with_fresh_models(check: Callable) -> Variant:
	return LookHelper.with_fresh_models(check)


func _bodies(ford: Ford) -> Array:
	var out: Array = []
	for body: Node in ford.get_children():
		if body is StaticBody3D:
			out.append([(body as Node3D).position, ((body.get_child(0) as CollisionShape3D).shape as BoxShape3D).size])
	return out


func _ford() -> Ford:
	var ford := Ford.new()
	ford._ready()
	return ford


func test_pool_is_soft_and_stops_a_rover_where_it_did() -> String:
	var ford: Ford = _with_fresh_models(_ford)
	var blocks: Array = [
		[Vector3(63.0, 2.7, 7.55), Vector3(5.0, 4.0, 0.5)],
		[Vector3(63.0, 2.7, 8.05), Vector3(6.0, 4.0, 0.5)],
		[Vector3(63.0, 2.7, 8.55), Vector3(6.0, 4.0, 0.5)],
	]
	var found: Array = _bodies(ford)
	var problem: String = ""
	if ford.get_node("Water") is VoxelWater or not ford.has_node("Bank"):
		problem = "The pool needs smooth water and a bank"
	elif found.size() != blocks.size() or ford.find_children("*", "CollisionObject3D", true, false).size() != blocks.size():
		problem = "The soft pool has another number of solid things"
	else:
		for index: int in blocks.size():
			if found[index][0].distance_to(blocks[index][0]) > 0.001 or found[index][1].distance_to(blocks[index][1]) > 0.001:
				problem = "What stops a rover is at %s" % [found[index]]
	ford.free()
	return problem


func test_shoreline_is_round_and_wet() -> String:
	var shore: PackedFloat32Array = CuteNearLook.shoreline()
	for turn: int in shore.size():
		var next: float = shore[(turn + 1) % shore.size()]
		if shore[turn] < 0.4 or shore[turn] > 1.05:
			return "The water reaches %.2f of the wash at turn %d" % [shore[turn], turn]
		if absf(next - shore[turn]) > 0.03:
			return "The shoreline has a corner at turn %d" % turn
	return ""


func test_bank_covers_the_drawn_ground() -> String:
	var holder := Node3D.new()
	CuteNearLook.add_pool(holder)
	var bank: Mesh = (holder.get_node("Bank") as MeshInstance3D).mesh
	var points: PackedVector3Array = bank.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	holder.free()
	for point: Vector3 in points:
		if point.y < CuteNearLook._ground_m(Vector2(point.x, point.z)) + 0.03:
			return "The bank is under the ground at %s" % point
	return ""


func _sand_over(bank: MeshInstance3D, middle: Vector2) -> float:
	var arrays: Array = (bank.mesh as ArrayMesh).surface_get_arrays(0)
	var most: float = -1.0
	for index: int in arrays[Mesh.ARRAY_VERTEX].size():
		var point: Vector3 = arrays[Mesh.ARRAY_VERTEX][index]
		if absf(point.x - middle.x) < 1.2 and absf(point.z - middle.y) < 1.2:
			most = maxf(most, arrays[Mesh.ARRAY_COLOR][index].a)
	return most


func test_no_sand_hangs_over_a_dug_hole() -> String:
	var holder := Node3D.new()
	CuteNearLook.add_pool(holder)
	var bank := holder.get_node("Bank") as MeshInstance3D
	var none: Dictionary[Vector2i, int] = {}
	var problem: String = ""
	var tried: int = 0
	for x: int in range(-6, 7):
		for z: int in range(-4, 5):
			var cell: Vector2i = Terrain.cell_at(Terrain.WASH_AT) + Vector2i(x, z)
			var middle: Vector2 = Vector2(cell * Terrain.CELL_M) + Vector2.ONE * Terrain.CELL_M * 0.5
			if problem != "" or Terrain.is_near_water(cell) or not Terrain.can_dig(cell) or _sand_over(bank, middle) < 0.1:
				continue
			tried += 1
			var before: float = _sand_over(bank, middle)
			CuteNearLook.settle_bank(bank, {cell: 1} as Dictionary[Vector2i, int])
			if _sand_over(bank, middle) > 0.0:
				problem = "Sand hangs over the hole at %s" % cell
			CuteNearLook.settle_bank(bank, none)
			if not is_equal_approx(_sand_over(bank, middle), before):
				problem = "The sand did not come back at %s" % cell
	holder.free()
	return problem if problem != "" or tried > 0 else "No cell by the bank could be dug, so nothing was checked"


func test_digging_by_the_pool_reaches_the_bank() -> String:
	var ford: Ford = _with_fresh_models(_ford)
	var bank := ford.get_node("Bank") as MeshInstance3D
	var cell: Vector2i = Terrain.cell_at(Terrain.WASH_AT + Vector2(0.0, Terrain.WASH_RADII.y + 3.0))
	var middle: Vector2 = Vector2(cell * Terrain.CELL_M) + Vector2.ONE * Terrain.CELL_M * 0.5
	var was: Dictionary[Vector2i, int] = GameState.dug
	var before: float = _sand_over(bank, middle)
	GameState.dug = {cell: 1} as Dictionary[Vector2i, int]
	GameState.terrain_changed.emit()
	var dug: float = _sand_over(bank, middle)
	var late: Ford = _with_fresh_models(_ford)
	var loaded: float = _sand_over(late.get_node("Bank") as MeshInstance3D, middle)
	GameState.dug = was
	GameState.terrain_changed.emit()
	var after: float = _sand_over(bank, middle)
	ford.free()
	late.free()
	if before <= 0.0:
		return "There must be sand at %s to clear" % cell
	if dug > 0.0 or loaded > 0.0:
		return "Sand hangs over a hole dug now (%.2f) or before the farm loaded (%.2f)" % [dug, loaded]
	return "" if is_equal_approx(after, before) else "The sand did not come back"


func test_a_missing_model_keeps_the_plain_look() -> String:
	var check := func() -> bool: return CuteNearLook.mesh_of(&"no_such_model") == null and CuteNearLook.scatter_mesh(&"no_such_kind", 1.0) == null
	return "" if _with_fresh_models(check) else "A missing model must give no mesh"


func test_post_is_one_soft_pillar() -> String:
	var parent := Node3D.new()
	var build := func() -> Node3D: return VallesLook.add_banded_post(parent, Vector3(2.0, 0.5, -3.0), 1.6)
	var post: Node3D = _with_fresh_models(build)
	var pillar := post.get_child(0) as MeshInstance3D
	var box: AABB = pillar.transform * pillar.mesh.get_aabb()
	var problem: String = ""
	if post.get_child_count() != 1 or pillar.name != &"SoftPost":
		problem = "The post is not one soft pillar"
	elif post.position != Vector3(2.0, 0.5, -3.0) or absf(box.position.y) > 0.05:
		problem = "The post stands at %s, its foot at %.2f" % [post.position, box.position.y]
	elif absf(box.size.y - 1.6) > 0.1:
		problem = "The post is %.2f m tall" % box.size.y
	parent.free()
	return problem


## With no model for it, the gate post is a stack of boxes, one for each band.
func test_bands_of_boxes_stand_in_when_the_posts_model_is_missing() -> String:
	var held: Mesh = CuteNearLook.mesh_of(&"cute_banded_post")
	CuteNearLook._meshes[&"cute_banded_post"] = null
	var parent := Node3D.new()
	var post: Node3D = VallesLook.add_banded_post(parent, Vector3(2.0, 0.5, -3.0), 1.8)
	CuteNearLook._meshes[&"cute_banded_post"] = held
	var problem: String = ""
	if held == null or post.get_child_count() != 6 or post.position != Vector3(2.0, 0.5, -3.0):
		problem = "The stand-in post has %d parts at %s" % [post.get_child_count(), post.position]
	else:
		for i: int in 6:
			var band := post.get_child(i) as MeshInstance3D
			if not band.mesh is BoxMesh or not (band.mesh as BoxMesh).size.is_equal_approx(Vector3(0.5, 0.3, 0.5)) or not band.position.is_equal_approx(Vector3(0.0, 0.15 + 0.3 * i, 0.0)):
				problem = "Band %d is wrong, at %s" % [i, band.position]
	parent.free()
	return problem


func _scatter_mesh(kind: StringName) -> Mesh:
	var scatter := SurfaceScatter.new()
	var mesh: Mesh = scatter._mesh_of(kind)
	scatter.free()
	return mesh


## How big each kind was made to be, in meters. Its middle is its origin, so its foot is half its height down.
func test_small_clutter_keeps_its_place_and_size() -> String:
	var sizes: Dictionary[StringName, Vector3] = {
		&"cable_run": Vector3(1.25, 0.125, 0.1875), &"survey_stake": Vector3(0.1624, 0.75, 0.1875),
		&"instrument_case": Vector3(0.5625, 0.3125, 0.375), &"low_fence": Vector3(1.125, 0.375, 0.125),
		&"scrub": Vector3(0.625, 0.4375, 0.625), &"dig_spoil": Vector3(0.9375, 0.25, 0.6875),
		&"glass_shard": Vector3(0.3125, 0.5, 0.25), &"ice_chip": Vector3(0.5, 0.25, 0.3125),
		&"scrap": Vector3(0.6875, 0.1875, 0.5),
	}
	if sizes.size() != SurfaceScatter.SMALL.size():
		return "There are %d kinds, not %d" % [SurfaceScatter.SMALL.size(), sizes.size()]
	for kind: StringName in sizes:
		var mesh: Mesh = _with_fresh_models(_scatter_mesh.bind(kind))
		var model: Mesh = _with_fresh_models(CuteNearLook.mesh_of.bind(StringName("cute_scatter_" + kind)))
		if (model != null) != (kind in CUTE_SCATTER):
			return "%s has a soft model: %s" % [kind, model != null]
		if model != null and mesh.get_faces().size() != model.get_faces().size():
			return "%s is not drawn with its soft model" % kind
		if (mesh is PrimitiveMesh) == (kind in CUTE_SCATTER):
			return "%s is a %s" % [kind, mesh.get_class()]
		var box: AABB = mesh.get_aabb()
		if absf(box.position.y + sizes[kind].y * 0.5) > 0.04:
			return "%s does not stand on the ground" % kind
		for axis: int in 3:
			if box.size[axis] > sizes[kind][axis] * 1.25 + 0.05:
				return "%s grew from %s to %s" % [kind, sizes[kind], box.size]
	return ""


func test_sinkhole_is_dressed_once() -> String:
	var world := Node3D.new()
	for called: String in ["SinkholeRim", "SinkholeHollow"]:
		var disc := CSGCylinder3D.new()
		disc.name = called
		world.add_child(disc)
	_with_fresh_models(CuteNearLook.dress_sinkhole.bind(world))
	_with_fresh_models(CuteNearLook.dress_sinkhole.bind(world))
	var problem: String = ""
	var spring := world.get_node_or_null("SoftSinkhole") as MeshInstance3D
	if spring == null or (world.get_node("SinkholeRim") as Node3D).visible or (world.get_node("SinkholeHollow") as Node3D).visible:
		problem = "The spring is missing, or a flat disc still shows"
	elif world.get_child_count() != 3:
		problem = "Dressing the sinkhole again added another"
	elif world.find_children("*", "CollisionObject3D", true, false).size() > 0:
		problem = "The soft sinkhole is solid"
	elif spring.position.distance_to(SPRING_AT) > 0.001:
		problem = "The spring is at %s" % spring.position
	world.free()
	return problem
