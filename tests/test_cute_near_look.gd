extends RefCounted
## The soft stand-ins near the farm: drawn in the cute look only, and nothing solid.

const LookHelper: GDScript = preload("res://tests/helpers/look.gd")
const CUTE_SCATTER: Array[StringName] = [&"scrub", &"dig_spoil", &"low_fence", &"survey_stake", &"instrument_case", &"cable_run", &"scrap"]
## Built from cubes in the plain look (test_playtest_looks.gd checks them).
const CUBED_SCATTER: Array[StringName] = [&"scrub", &"dig_spoil", &"ice_chip"]


## Runs `check` in one look, with the caches dropped on the way in and out.
func _with_look(cute: bool, check: Callable) -> Variant:
	return LookHelper.with_look(cute, check)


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
	var ford: Ford = _with_look(true, _ford)
	var bank := ford.get_node("Bank") as MeshInstance3D
	var cell: Vector2i = Terrain.cell_at(Terrain.WASH_AT + Vector2(0.0, Terrain.WASH_RADII.y + 3.0))
	var middle: Vector2 = Vector2(cell * Terrain.CELL_M) + Vector2.ONE * Terrain.CELL_M * 0.5
	var was: Dictionary[Vector2i, int] = GameState.dug
	var before: float = _sand_over(bank, middle)
	GameState.dug = {cell: 1} as Dictionary[Vector2i, int]
	GameState.terrain_changed.emit()
	var dug: float = _sand_over(bank, middle)
	var late: Ford = _with_look(true, _ford)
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
	return "" if _with_look(true, check) else "A missing model must give no mesh"


func test_posts_follow_the_look() -> String:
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
	for kind: StringName in SurfaceScatter.SMALL:
		var plain: Mesh = _with_look(false, _scatter_mesh.bind(kind))
		var cute: Mesh = _with_look(true, _scatter_mesh.bind(kind))
		if not plain is PrimitiveMesh and not kind in CUBED_SCATTER:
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
	for cute: bool in [false, true]:
		var world := Node3D.new()
		for called: String in ["SinkholeRim", "SinkholeHollow"]:
			var disc := CSGCylinder3D.new()
			disc.name = called
			world.add_child(disc)
		_with_look(cute, CuteNearLook.dress_sinkhole.bind(world))
		_with_look(cute, CuteNearLook.dress_sinkhole.bind(world))
		var hidden: bool = not (world.get_node("SinkholeRim") as Node3D).visible
		var problem: String = "" if hidden == cute and world.has_node("SoftSinkhole") == cute else "The sinkhole does not follow the look (%s)" % cute
		if world.get_child_count() != (3 if cute else 2):
			problem = "Dressing the sinkhole again added another"
		if world.find_children("*", "CollisionObject3D", true, false).size() > 0:
			problem = "The soft sinkhole is solid"
		world.free()
		if problem != "":
			return problem
	return ""
