extends RefCounted
## Measure the indexed art at its placed position, including the separate foot.

const Masks := preload("res://tests/test_crop_models.gd")
const CELL := Vector2i(2, 3)
const EPS := 0.0001


func _limit(kind: String) -> int:
	match kind:
		"path", "wide_path":
			return 400
		"long_fence", "windbreak", "wind_wall_long":
			return 2500
		"shed", "small_greenhouse":
			return 4000
		"tool_barn", "workshop_shed", "big_greenhouse", "lookout_tower":
			return 7000
	return 1200


func _faces(built: Node3D, part: String) -> PackedVector3Array:
	var drawn: MeshInstance3D = built.get_node(part)
	return built.transform * drawn.transform * drawn.mesh.get_faces()


func _check(built: Node3D, copy: Node3D, kind: String, rot: int, joined: bool) -> String:
	var count := 0
	var height := Structures.height_of(kind)
	var half := Vector2(Structures.footprint_size(kind, rot)) * (Terrain.CELL_M * 0.46)
	var reach := Vector2(Structures.footprint_size(kind, rot)) if joined else half
	var base := built.position - Vector3.UP * height * 0.5
	var high := -INF
	var materials: Dictionary[Material, bool] = {}
	var glowing := 0
	var body := built.get_node_or_null("Body") as StaticBody3D
	if (body != null) != Structures.blocks(kind):
		return "Wrong solid."
	if body != null:
		var block := body.get_child(0) as CollisionShape3D
		var size := Vector3(half.x * 2, height, half.y * 2)
		if body.collision_layer != 1 or body.collision_mask != 0 or not (body.transform * block.transform).is_equal_approx(Transform3D.IDENTITY):
			return "Moved or relayered solid."
		if not (block.shape as BoxShape3D).size.is_equal_approx(size):
			return "Resized solid."
	if built.find_children("*", "MeshInstance3D", true, false).size() != 2:
		return "Expected one shape and one foot."
	for part: String in ["Shape", "Foot"]:
		var draw: MeshInstance3D = built.get_node(part)
		var pose := built.transform * draw.transform
		if draw.mesh == null or draw.mesh.get_surface_count() == 0:
			return "Empty " + part
		if draw.mesh != (copy.get_node(part) as MeshInstance3D).mesh:
			return "Unshared " + part
		var low := Vector2(INF, INF)
		var far := -low
		for s: int in draw.mesh.get_surface_count():
			var mat := draw.get_active_material(s) as StandardMaterial3D
			if mat == null:
				return "Missing finish."
			materials[mat] = true
			var arrays: Array = draw.mesh.surface_get_arrays(s)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if points.is_empty() or points.size() != normals.size():
				return "Missing vertices or normals."
			count += indices.size() if not indices.is_empty() else points.size()
			for i: int in points.size():
				var world := pose * points[i]
				var p := world - base
				if not world.is_finite() or not is_equal_approx((pose.basis * normals[i]).length(), 1.0):
					return "Bad position or normal."
				var extra := 0.15 if p.y > 2.0 and kind in ["shed", "tool_barn", "workshop_shed", "lookout_tower", "big_greenhouse"] else 0.0
				if absf(p.x) > reach.x + extra + EPS or absf(p.z) > reach.y + extra + EPS:
					return "Outside at %s." % p
				high = maxf(high, p.y)
				if p.y <= 0.15:
					low = low.min(Vector2(p.x, p.z))
					far = far.max(Vector2(p.x, p.z))
				if mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
					var lamp := built.get_node_or_null("Lamp") as OmniLight3D
					if lamp == null or world.distance_to(built.transform * lamp.position) > 0.25:
						return "Glow away from Lamp."
					glowing += 1
		if part == "Foot" and (low.x > -half.x + 0.15 or low.y > -half.y + 0.15 or far.x < half.x - 0.15 or far.y < half.y - 0.15):
			return "Foot too small."
	if materials.size() > 3 or count > 3 * _limit(kind):
		return "%d finishes and %d triangles." % [materials.size(), count / 3]
	if absf(high - height) > 0.15:
		return "Top at %s." % high
	if Structures.is_light(kind) and (glowing == 0 or absf((built.get_node("Lamp") as Node3D).position.y - height * 0.5) > 0.3):
		return "Missing or displaced glow."
	return ""


func test_drawn_vertices_at_each_turn_and_stage() -> String:
	var view := StructuresView.new()
	var errors := PackedStringArray()
	var masks := Masks.new()
	# Turn slightly so an end view still shows the length of a fence or a path.
	var side := Basis(Vector3.UP, deg_to_rad(20)).scaled(Vector3.ONE * 32)
	for rot: int in 2:
		var seen: Dictionary[String, Dictionary] = {}
		for kind: String in Structures.kinds():
			var fresh: Dictionary[Vector3i, bool] = {}
			var previous: Dictionary[Vector3i, bool] = {}
			for wear: int in [0, 25, 50, 75, 100]:
				var built := view._build(CELL, kind, rot, wear, false, true)
				var copy := view._build(CELL, kind, rot, wear, false, true)
				var problem := _check(built, copy, kind, rot, false)
				if problem != "":
					errors.append("%s turn %d wear %d. %s" % [kind, rot, wear, problem])
				elif wear == 0 or Structures.weathers(kind):
					var faces := _faces(built, "Shape")
					var points: Dictionary[Vector3i, bool] = {}
					for p: Vector3 in faces:
						points[Vector3i((p * 1000).round())] = true
					if wear == 0:
						fresh = points
						var base := built.position - Vector3.UP * Structures.height_of(kind) * 0.5
						var centered := Transform3D(Basis.IDENTITY, -base) * faces
						var outline := masks._outline(centered, side)
						if outline.is_empty():
							errors.append("Empty side view of " + kind)
						for other: String in seen:
							var difference := masks._difference(outline, seen[other])
							if difference < 0.1:
								errors.append("Outlines of %s and %s differ by only %.3f." % [kind, other, difference])
						seen[kind] = outline
					elif fresh == points or previous == points:
						errors.append("Only the color changed on %s at %d." % [kind, wear])
					previous = points
				built.free()
				copy.free()
	view.free()
	return "\n".join(errors)


func test_real_preview_in_both_colors() -> String:
	var view := StructuresView.new()
	var errors := PackedStringArray()
	for kind: String in Structures.kinds():
		for rot: int in 2:
			var built := view._build(CELL, kind, rot, 0, false, true)
			for ok: bool in [false, true]:
				view.set_ghost(CELL, kind, rot, ok, true)
				var ghost := view.get_node("Ghost") as Node3D
				if ghost.has_node("Lamp") or ghost.has_node("Body"):
					errors.append("Active preview of " + kind)
				for part: String in ["Shape", "Foot"]:
					var mesh := ghost.get_node(part) as MeshInstance3D
					var tint := StructuresView.GHOST_OK if ok else StructuresView.GHOST_BAD
					var mat := mesh.material_override as StandardMaterial3D
					if mat == null or mat.albedo_color != tint or mat.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA:
						errors.append("Wrong preview color for " + kind)
					if _faces(ghost, part) != _faces(built, part):
						errors.append("Wrong preview of " + kind)
			built.free()
	view.free()
	return "\n".join(errors)


func test_visible_preview_follows_neighbor_changes() -> String:
	var saved := GameState.structures
	GameState.structures = {}
	var view := StructuresView.new()
	view.set_ghost(CELL, "fence", 0, true, true)
	var alone := _faces(view._ghost, "Shape")
	GameState.structures[CELL + Vector2i.RIGHT] = {"kind": "fence"}
	view.refresh()
	view.set_ghost(CELL, "fence", 0, true, true)
	var joined := _faces(view._ghost, "Shape")
	GameState.structures[CELL] = {"kind": "fence"}
	view.refresh()
	var placed := _faces(view._nodes[CELL], "Shape")
	view.free()
	GameState.structures = saved
	return "" if joined != alone and joined == placed else "Preview missed the new fence join."


func test_four_hundred_fences_share_their_meshes() -> String:
	var saved := GameState.structures
	var levels := Terrain.level_points
	# Count only join patterns and wear, without downhill cleat lengths.
	Terrain.level_points = {}
	for x: int in 20 * Terrain.CELL_M + 1:
		for z: int in 20 * Terrain.CELL_M + 1:
			Terrain.level_points[Vector2i(x, z)] = 0.0
	GameState.structures = {}
	for i: int in 400:
		GameState.structures[Vector2i(i % 20, i / 20)] = {"kind": "fence", "rot": i % 2, "wear": (i % 5) * 25}
	var view := StructuresView.new()
	view.refresh()
	var meshes: Dictionary[Mesh, bool] = {}
	var flat := true
	for at: Vector2i in view._nodes:
		if not is_zero_approx(view._fence_ground[at]):
			flat = false
		meshes[(view._nodes[at].get_node("Shape") as MeshInstance3D).mesh] = true
	var good := view.get_child_count() == 400 and meshes.size() <= 16 * 5
	view.free()
	GameState.structures = saved
	Terrain.level_points = levels
	if not flat:
		return "Mesh sharing needs flat ground."
	return "" if good else "400 fences used %d shapes." % meshes.size()


## The six rail vertices are within 0.08 of the center. The cleat rings are outside.
func _rail_end(faces: PackedVector3Array, edge: Vector3, axis: Vector3, y: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for p: Vector3 in faces:
		if absf((p - edge).dot(axis)) <= 0.001 and absf(p.y - y) <= 0.08 and not ring.has(p):
			ring.append(p)
	return ring


func _meet(a: Node3D, b: Node3D, edge: Vector3, axis: Vector3) -> bool:
	var near := _faces(a, "Shape")
	var far := _faces(b, "Shape")
	for y: float in [0.401, 0.694]:
		var first := _rail_end(near, edge, axis, y)
		var second := _rail_end(far, edge, axis, y)
		if first.size() != 6 or second.size() != 6:
			return false
		for p: Vector3 in first:
			var gap := INF
			for q: Vector3 in second:
				gap = minf(gap, p.distance_to(q))
			if gap > 0.03:
				return false
	return true


## Only count the cleat face set back from the edge, excluding the rail ends.
func _edge_low(built: Node3D, edge: Vector3, axis: Vector3) -> float:
	var low := INF
	for p: Vector3 in _faces(built, "Shape"):
		var inset := (edge - p).dot(axis)
		if inset >= 0.0015 - EPS and inset <= 0.002:
			low = minf(low, p.y)
	return low


func test_join_and_remove_only_touching_pieces_change() -> String:
	var saved := GameState.structures
	var dug := GameState.dug
	var levels := Terrain.level_points
	GameState.dug = {}
	Terrain.level_points = {}
	GameState.structures = {}
	for x: int in [0, 1, 2, 7]:
		GameState.structures[Vector2i(x, 0)] = {"kind": "fence", "rot": x % 2}
	var view := StructuresView.new()
	view.refresh()
	var left := view._nodes[Vector2i.ZERO]
	var middle := view._nodes[Vector2i.RIGHT]
	var right := view._nodes[Vector2i(2, 0)]
	var far := view._nodes[Vector2i(7, 0)]
	var errors := PackedStringArray()
	if not _meet(left, middle, Vector3(2, 0, 1), Vector3.RIGHT) or not _meet(middle, right, Vector3(4, 0, 1), Vector3.RIGHT):
		errors.append("Gap in the run.")
	GameState.structures[Vector2i.ZERO]["wear"] = 24
	view.refresh()
	if not is_instance_valid(left):
		errors.append("Rebuilt inside one wear step.")
	GameState.structures.erase(Vector2i.RIGHT)
	view.refresh()
	if is_instance_valid(left) or is_instance_valid(middle) or is_instance_valid(right) or not is_instance_valid(far):
		errors.append("Wrong neighbors redrawn.")
	if view.get_child_count() != 3 or view._cap_left != 0:
		errors.append("Bad refresh after removal.")
	GameState.structures[Vector2i(1, 0)] = {"kind": "fence"}
	GameState.structures[Vector2i(1, 1)] = {"kind": "long_fence", "rot": 1}
	GameState.structures[Vector2i(2, 2)] = {"kind": "fence"}
	view.refresh()
	var long_run := view._nodes[Vector2i(1, 1)]
	if not _meet(view._nodes[Vector2i.RIGHT], long_run, Vector3(3, 0, 2), Vector3.BACK):
		errors.append("Missing turn.")
	if not _meet(long_run, view._nodes[Vector2i(2, 2)], Vector3(4, 0, 5), Vector3.RIGHT):
		errors.append("Missing side join.")
	# The rotated run is downhill from its end neighbor and uphill from its side neighbor.
	Terrain.level_points[Vector2i(3, 1)] = 1.5
	Terrain.level_points[Vector2i(3, 5)] = 0.9
	view.refresh(true)
	long_run = view._nodes[Vector2i(1, 1)]
	if not is_equal_approx(_edge_low(view._nodes[Vector2i.RIGHT], Vector3(3, 0, 2), Vector3.BACK), 1.5 + 0.288 - 0.5):
		errors.append("End cleat missed the long fence's center height.")
	if not is_equal_approx(_edge_low(long_run, Vector3(4, 0, 5), Vector3.RIGHT), 0.9 + 0.288 - 1.0):
		errors.append("Side cleat missed the downhill fence.")
	if not is_equal_approx(_edge_low(long_run, Vector3(3, 0, 2), Vector3.FORWARD), 0.9 + 0.288):
		errors.append("Extended the uphill end too.")
	var mesh := (long_run.get_node("Shape") as MeshInstance3D).mesh
	Terrain.level_points[Vector2i(3, 5)] = 0.85
	view.refresh(true)
	if (view._nodes[Vector2i(1, 1)].get_node("Shape") as MeshInstance3D).mesh != mesh:
		errors.append("Small slope change used a new fence mesh.")
	view.free()
	GameState.structures = saved
	GameState.dug = dug
	Terrain.level_points = levels
	return "\n".join(errors)


func test_fully_joined_budgets_and_path_edges() -> String:
	var saved := GameState.structures
	var errors := PackedStringArray()
	for kind: String in ["fence", "long_fence", "path", "wide_path"]:
		for rot: int in 2:
			GameState.structures = {CELL: {"kind": kind, "rot": rot, "wear": 100}}
			var size := Structures.footprint_size(kind, rot)
			for x: int in range(-1, size.x + 1):
				for z: int in range(-1, size.y + 1):
					if (x < 0 or x == size.x) != (z < 0 or z == size.y):
						GameState.structures[CELL + Vector2i(x, z)] = {"kind": Structures.family_of(kind)}
			var view := StructuresView.new()
			view.refresh()
			var built := view._nodes[CELL]
			var copy := view._build(CELL, kind, rot, 100, false, true)
			var problem := _check(built, copy, kind, rot, true)
			if problem != "":
				errors.append("Joined %s. %s" % [kind, problem])
			if Structures.family_of(kind) == "path":
				for axis: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
					var edge := -INF
					for p: Vector3 in _faces(built, "Shape"):
						edge = maxf(edge, (p - built.position).dot(axis))
					if edge < (size.x if axis.x != 0 else size.y) - EPS:
						errors.append("Open edge on " + kind)
			copy.free()
			view.free()
	GameState.structures = saved
	return "\n".join(errors)


func test_dig_under_just_one_corner_reaches_the_low_ground() -> String:
	var saved := GameState.structures
	var dug := GameState.dug
	var levels := Terrain.level_points
	GameState.dug = {}
	GameState.structures = {CELL: {"kind": "shed"}}
	# Leave just the low corner on natural ground for the dig.
	Terrain.level_points = {}
	for x: int in 5:
		for z: int in 5:
			if x + z > 0:
				Terrain.level_points[CELL * Terrain.CELL_M + Vector2i(x, z)] = (x + z) * 0.08
	var view := StructuresView.new()
	view.refresh()
	var errors := PackedStringArray()
	var before := view._nodes[CELL].position.y
	var bottom := INF
	for step: int in 2:
		if step == 1:
			for dx: int in [-1, 0]:
				for dz: int in [-1, 0]:
					GameState.dug[CELL + Vector2i(dx, dz)] = 1
			view.refresh(true)
		var node := view._nodes[CELL]
		var fall := view._low_and_high(CELL, Vector2i(2, 2))
		var corners: Dictionary[Vector2i, bool] = {}
		var low := INF
		for p: Vector3 in _faces(node, "Foot"):
			var delta := p - node.position
			low = minf(low, p.y)
			if p.y <= fall.x + EPS and minf(absf(delta.x), absf(delta.z)) > 1.6:
				corners[Vector2i(1 if delta.x > 0 else -1, 1 if delta.z > 0 else -1)] = true
		var depth := before - Structures.height_of("shed") * 0.5 - low
		if not is_equal_approx(depth, 0.5 + step * Terrain.DIG_STEP_M):
			errors.append("Foot did not round up to the next quarter meter.")
		if corners.size() != 4 or not is_equal_approx(node.position.y, before) or low >= bottom - EPS:
			errors.append("Foot missed the slope at step %d." % step)
		bottom = low
	view.free()
	GameState.structures = saved
	GameState.dug = dug
	Terrain.level_points = levels
	return "\n".join(errors)
