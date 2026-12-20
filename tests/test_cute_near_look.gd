extends RefCounted
## The soft stand-ins near the farm: drawn in the cute look only, and nothing solid.

const CUTE_SCATTER: Array[StringName] = [&"scrub", &"dig_spoil", &"low_fence", &"survey_stake", &"instrument_case", &"cable_run", &"scrap"]


func _with_look(cute: bool, check: Callable) -> Variant:
	var was: bool = CuteLook._command_line
	CuteLook._command_line = cute
	var result: Variant = check.call()
	CuteLook._command_line = was
	return result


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


func test_pool_changes_only_what_is_drawn() -> String:
	if GameSettings.cute_look():
		return ""
	var plain: Ford = _with_look(false, _ford)
	var cute: Ford = _with_look(true, _ford)
	var problem: String = ""
	if not plain.get_node("Water") is VoxelWater or plain.has_node("Bank"):
		problem = "The plain look must keep its voxel water and no bank"
	elif cute.get_node("Water") is VoxelWater or not cute.has_node("Bank"):
		problem = "The cute look needs smooth water and a bank"
	elif _bodies(plain).is_empty() or _bodies(plain) != _bodies(cute):
		problem = "The look moved what stops a rover"
	elif not cute.find_children("*", "CollisionObject3D", true, false).size() == _bodies(plain).size():
		problem = "The soft pool added something solid"
	plain.free()
	cute.free()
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


func test_posts_follow_the_look() -> String:
	if GameSettings.cute_look():
		return ""
	var parent := Node3D.new()
	var build := func() -> Node3D: return VallesLook.add_banded_post(parent, Vector3.ZERO, 1.6)
	var plain: Node3D = _with_look(false, build)
	var cute: Node3D = _with_look(true, build)
	var problem: String = ""
	if plain.get_child_count() != VallesLook.BANDS.size():
		problem = "The plain post must keep one box a band"
	elif cute.get_child_count() != 1:
		problem = "The cute post is one soft pillar"
	else:
		var pillar := cute.get_child(0) as MeshInstance3D
		var tall: float = pillar.mesh.get_aabb().size.y * pillar.scale.y
		if absf(tall - 1.6) > 0.1:
			problem = "The cute post is %.2f m tall" % tall
	parent.free()
	return problem


func _scatter_mesh(kind: StringName) -> Mesh:
	var scatter := SurfaceScatter.new()
	var mesh: Mesh = scatter._mesh_of(kind)
	scatter.free()
	return mesh


func test_small_clutter_keeps_its_place_and_size() -> String:
	if GameSettings.cute_look():
		return ""
	for kind: StringName in SurfaceScatter.SMALL:
		var plain: Mesh = _with_look(false, _scatter_mesh.bind(kind))
		var cute: Mesh = _with_look(true, _scatter_mesh.bind(kind))
		if not plain is PrimitiveMesh:
			return "%s changed in the plain look" % kind
		if cute is PrimitiveMesh:
			if kind in CUTE_SCATTER:
				return "%s is still a plain shape in the cute look" % kind
			continue
		var old: AABB = plain.get_aabb()
		var new: AABB = cute.get_aabb()
		if absf(new.position.y - old.position.y) > 0.04:
			return "%s does not stand on the ground" % kind
		for axis: int in 3:
			if new.size[axis] > old.size[axis] * 1.25 + 0.05:
				return "%s grew from %s to %s" % [kind, old.size, new.size]
	return ""


func test_sinkhole_is_only_dressed_in_the_cute_look() -> String:
	if GameSettings.cute_look():
		return ""
	for cute: bool in [false, true]:
		var world := Node3D.new()
		for called: String in ["SinkholeRim", "SinkholeHollow"]:
			var disc := CSGCylinder3D.new()
			disc.name = called
			world.add_child(disc)
		_with_look(cute, CuteNearLook.dress_sinkhole.bind(world))
		var hidden: bool = not (world.get_node("SinkholeRim") as Node3D).visible
		var problem: String = "" if hidden == cute and world.has_node("SoftSinkhole") == cute else "The sinkhole does not follow the look (%s)" % cute
		if world.find_children("*", "CollisionObject3D", true, false).size() > 0:
			problem = "The soft sinkhole is solid"
		world.free()
		if problem != "":
			return problem
	return ""
