extends RefCounted
## Fixed camera, old footprints and closed skins for the two store rooms.

const D := preload("res://scripts/world/deep_lockers.gd")
const A := preload("res://scripts/world/airing_cupboard.gd")
const P := preload("res://scripts/world/b_shift_props.gd")
var yard := preload("res://tests/test_maybe_yard.gd").new()
var floors := preload("res://tests/test_cave_floor_form.gd").new()


func _check(id: String, check: Callable) -> String:
	return await yard._held(func() -> String:
		var scene: WalkAreaScene = yard._scene(id)
		var why: String = check.call(scene)
		scene.free()
		return why)


func test_six_doors_and_a_hook() -> String:
	return await _check(D.ID, _lockers)


func _lockers(scene: WalkAreaScene) -> String:
	var store := scene.find_child("Store", true, false) as MeshInstance3D
	var arrays: Array = store.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var shell: TriangleMesh = store.mesh.generate_triangle_mesh()
	var opened: int = 0
	for key: String in ["3", "rows"]:
		for index: int in 3:
			var at: Vector3 = scene.area.cell_to_world(D.CELLS[key]) + Vector3.RIGHT * (index - 1) * 0.62
			var feet: Dictionary = {}
			var handle := AABB()
			var door := AABB()
			var back: float = -1.0
			var hook: bool = false
			var visible_hook: bool = false
			for i: int in points.size():
				var p: Vector3 = points[i] - at
				if absf(p.x) > 0.3 or absf(p.z) > 0.45:
					continue
				var color: Color = colors[i]
				if color.is_equal_approx(P.STEEL_DARK) and p.y < 0:
					feet[Vector2(signf(p.x), signf(p.z))] = true
				if color.is_equal_approx(P.STEEL) and p.x > 0.06 and p.y > 0.84 and p.y < 1.23:
					handle = AABB(p, Vector3.ZERO) if handle.position == Vector3.ZERO else handle.expand(p)
				if color.is_equal_approx(P.DARK) and p.y < 1.5:
					back = maxf(back, p.z)
				if color.is_equal_approx(P.LOCKER_TINTS[index]) and p.y > 0.24 and p.y < 2.03 and p.z > 0.128:
					door = AABB(p, Vector3.ZERO) if door.position == Vector3.ZERO else door.expand(p)
				if color.is_equal_approx(P.MUSTARD) and p.y > 1.45 and p.y < 1.7:
					hook = true
					var ray: Vector3 = scene.camera.global_basis.z
					var hit: Dictionary = shell.intersect_ray(points[i] + ray * 6, -ray)
					if not hit.is_empty() and hit.position.distance_to(points[i]) < 0.012:
						visible_hook = true
			if not hook:
				return "Missing coat hook at %s." % at
			if feet.size() != 4 or handle.size.y < 0.19 or handle.size.z < 0.04:
				return "Missing feet or pull at %s." % at
			if back < 0 or door.size.x < 0.42 or door.size.y < 1.7 or door.position.z <= back + 0.006:
				return "No separate door at %s." % at
			if door.size.z > 0.14:
				if not visible_hook:
					return "The open door hides its hook at %s." % at
				opened += 1
	return "" if opened in [1, 2] else "Expected a visible hook through an open door."


func test_clear_readings_and_tracks() -> String:
	return await _check(D.ID, _readings)


func _readings(scene: WalkAreaScene) -> String:
	var store := scene.find_child("Store", true, false) as MeshInstance3D
	var mesh: TriangleMesh = store.mesh.generate_triangle_mesh()
	var eye: Vector3 = scene.camera.global_basis.z
	var chart: Vector3 = scene.area.cell_to_world(D.CELLS.chart)
	var arrays: Array = store.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var numbers: Array[String] = ["730", "2920", "5110", "5111"]
	var signs: Dictionary = {D.line("chart_note").get_slice(".", 0): chart + Vector3(-0.61, 1.87, 0)}
	for i: int in 4:
		var y: float = [0.87, 1.29, 1.6, 1.6][i]
		signs[numbers[i]] = chart + Vector3(-0.61, y + (0.14 if i == 3 else 0.0), 0.1)
		var mark: Vector3 = chart + Vector3(-0.661, y, -0.265 if i == 3 else -0.04)
		var cut: bool = false
		for j: int in points.size():
			if points[j].distance_to(mark) < 0.001 and colors[j].is_equal_approx(P.CREAM):
				cut = true
		if not cut or not mesh.intersect_ray(mark + eye * 0.033, eye).is_empty():
			return "Missing or hidden cut for %s." % numbers[i]
	for sign: Label3D in scene._root.find_children("*", "Label3D", true, false):
		if str(sign.get_parent().name).begins_with("Parcel"):
			if not sign.no_depth_test or sign.billboard != BaseMaterial3D.BILLBOARD_ENABLED:
				return "The parcel number can be hidden."
		elif signs.has(sign.text):
			if not sign.global_position.is_equal_approx(signs[sign.text]) or not sign.visible:
				return "Moved or hidden sign " + sign.text
			signs.erase(sign.text)
		var cover: Dictionary = mesh.intersect_ray(sign.global_position, eye)
		if not cover.is_empty():
			# The bell parcel draws its number over the old skirt.
			var offset: Vector3 = cover.position - scene.area.cell_to_world(D.CELLS["8"])
			if sign.get_parent().name != &"Parcel8" or Vector2(offset.x, offset.z).length() > 0.86 or offset.y > 1.89:
				return "Covered sign %s at %s by %s." % [sign.text, sign.global_position, cover.position]
	if not signs.is_empty():
		return "Missing signs " + str(signs.keys())
	for i: int in range(3, 9):
		var parcel := scene.find_child("Parcel%d" % i, true, false) as MeshInstance3D
		var spot: Vector3 = scene.area.cell_to_world(D.CELLS[str(i)])
		if not parcel.position.is_equal_approx(spot + Vector3.UP * (2.16 if i == 3 else -0.018)):
			return "Moved parcel %d." % i
		var tag := parcel.get_child(0) as Label3D
		if tag.text != str(i - 2) or tag.position != Vector3.UP * 0.59:
			return "Missing tag %d." % i
		if i in [4, 5, 6]:
			for j: int in 5:
				var foot := spot + Vector3(0.13 * cos(j * PI), 0.03, -0.5 - j * 0.29)
				var hit: Dictionary = mesh.intersect_ray(foot + Vector3(0.002, 0, 0.003) + eye * 6, -eye)
				if hit.is_empty() or hit.position.distance_to(foot) > 0.01:
					return "Covered or missing footprint at %s (%s)." % [foot, hit]
	return ""


## RoundKit writes each shell in order. Opposite edges cancel, then the signed volume must be positive.
func _closed(part: MeshInstance3D) -> String:
	var faces: PackedVector3Array = part.mesh.get_faces()
	var edges: Dictionary = {}
	var volume: float = 0
	var origin := Vector3.ZERO
	for i: int in range(0, faces.size(), 3):
		if edges.is_empty():
			origin = faces[i]
			volume = 0
		for j: int in 3:
			var a: Vector3 = faces[i + j]
			var b: Vector3 = faces[i + (j + 1) % 3]
			if not a.is_finite() or not b.is_finite():
				return "Nonfinite vertex in " + str(part.name)
			var start := Vector3i((a * 100000).round())
			var end := Vector3i((b * 100000).round())
			if start == end or edges.has([start, end]):
				return "Bad edge at %s in %s." % [a, part.name]
			if not edges.erase([end, start]):
				edges[[start, end]] = true
		volume += (faces[i] - origin).dot((faces[i + 2] - origin).cross(faces[i + 1] - origin))
		if edges.is_empty() and volume <= 0:
			return "Inward shell at %s in %s." % [origin, part.name]
	return "" if edges.is_empty() else "Open shell in %s at %s." % [part.name, edges.keys()[0]]


func test_finished_meshes_and_walkways() -> String:
	for id: String in [D.ID, A.ID]:
		var why: String = await _check(id, _forms)
		if why != "":
			return why
	return ""


func test_rim_when_the_plate_is_up() -> String:
	var saved: Dictionary = GameState.side_state[HillQuests.ID]
	GameState.side_state[HillQuests.ID] = SideCase.EMPTY.merged({"stage": "measured", "found": HillQuests.ALL_READ}, true)
	var why: String = await _check(A.ID, _forms)
	GameState.side_state[HillQuests.ID] = saved
	return why


func _forms(scene: WalkAreaScene) -> String:
	var area: WalkArea = scene.area
	var deep: bool = area.id == D.ID
	var parts: Array = ["Store", "Parcel3", "Parcel4", "Parcel5", "Parcel6", "Parcel7", "Parcel8"] if deep else ["Trim", "PlateRim"]
	for called: String in parts:
		var part := scene.find_child(called, true, false) as MeshInstance3D
		if not part:
			return "Missing " + called
		if not deep:
			var plate := scene.find_child("Plate", true, false) as MeshInstance3D
			if called == "PlateRim" and GameState.side_state[HillQuests.ID].stage == "measured" and not part.is_visible_in_tree():
				return "The measured plate has no visible rim."
			var words := plate.get_child(0) as Label3D
			var mesh: TriangleMesh = part.mesh.generate_triangle_mesh()
			for x: float in [-0.55, 0, 0.55]:
				var start: Vector3 = part.to_local(words.global_position + Vector3.RIGHT * x)
				if not mesh.intersect_ray(start, scene.camera.global_basis.z).is_empty():
					return "The trim covers the plate."
		var why: String = _closed(part)
		if why != "":
			return why
		for p: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var at: Vector3 = part.to_global(p)
			var cell: Vector2i = area.world_to_cell(at)
			if at.y <= 0.03001 or area.is_solid(cell):
				continue
			if deep:
				if cell in D.CELLS.values() or cell == D.SHAFT:
					continue
			elif _cupboard_spot(scene, at):
				continue
			return "%s crosses the path at %s." % [called, at]
	return ""


func _cupboard_spot(scene: WalkAreaScene, at: Vector3) -> bool:
	for called: String in ["Bench", "PeaTrough"]:
		var part := scene.find_child(called, true, false) as MeshInstance3D
		if part.mesh.get_aabb().grow(0.001).has_point(at):
			return true
	for i: int in 5:
		var gap := scene.find_child("Gap%d" % i, true, false) as MeshInstance3D
		if gap.mesh.get_aabb().grow(0.02).has_point(gap.to_local(at)):
			return true
	var plate := scene.find_child("Plate", true, false) as MeshInstance3D
	return plate.mesh.get_aabb().grow(0.02).has_point(plate.to_local(at))


func test_original_colliders() -> String:
	for id: String in [D.ID, A.ID]:
		var why: String = await _check(id, _colliders)
		if why != "":
			return why
	return ""


## The floor suite records the old boxes, drums and ledge bounds in FITTINGS, plus every wall.
## Include the click boxes and the walker too.
func _colliders(scene: WalkAreaScene) -> String:
	var deep: bool = scene.area.id == D.ID
	var shapes: Array[Node] = scene.find_children("*", "CollisionShape3D", true, false)
	if shapes.size() != 82:
		return "Changed collider count in %s." % scene.area.id
	var clicks: Array[Vector2] = [Vector2(-10, 4), Vector2(4, -8), Vector2(-12, -2), Vector2(-4, -6),
			Vector2(10, 0), Vector2(-8, -8), Vector2(10, 4), Vector2(2, 0), Vector2(2, 8), Vector2(-6, 8), Vector2(2, -4),
			Vector2(-4, 2), Vector2(0, 4), Vector2(6, 8), Vector2(10, -4)]
	if not deep:
		clicks = [Vector2(2, 9), Vector2(-6, -1), Vector2(2, 7), Vector2(4, 1), Vector2(2, -9), Vector2(-8, -9), Vector2(-14, 1)]
	for part: CollisionShape3D in shapes:
		var p: Vector3 = part.global_position
		if part.get_parent() == scene._sock_click:
			# The day's odd sock, which moves; test_greens_and_socks checks where.
			if deep or part.shape.size != Vector3(1.3, 0.4, 1.3):
				return "Changed sock click box."
		elif part.get_parent() is Area3D:
			var xz := Vector2(p.x, p.z)
			var high: float = 3 if deep and xz == Vector2(-8, -8) else 2
			if not clicks.has(xz) or p.y != high * 0.5 or not part.shape is BoxShape3D or part.shape.size != Vector3(1.6, high, 1.6):
				return "Changed click box at %s." % p
			clicks.erase(xz)
		elif part.get_parent() == scene.walker:
			var body := part.shape as CapsuleShape3D
			var spawn := Vector3(-8, 0.8, 4) if deep else Vector3(2, 0.8, 7)
			if not body or not is_equal_approx(body.height, 1.6) or not is_equal_approx(body.radius, 0.3) or p != spawn:
				return "The walker's capsule changed."
	if not clicks.is_empty():
		return "Missing click targets."
	return floors._solids_problem(scene, scene.area, false)


func test_repeatable_rooms_and_costs() -> String:
	for id: String in [D.ID, A.ID]:
		var why: String = await _check(id, _cost)
		if why != "":
			return why
	return ""


func _cost(scene: WalkAreaScene) -> String:
	var deep: bool = scene.area.id == D.ID
	var triangles: int = 0
	var draws: int = 0
	var lights: Array[Node] = scene._root.find_children("*", "Light3D", true, false)
	var shadows: int = lights.filter(func(lamp: Light3D) -> bool: return lamp.shadow_enabled).size()
	var original: Dictionary = RoundKit._made.duplicate()
	for key: String in ["deep_store", "deep_parcel", "cupboard_trim", "plate_rim"]:
		RoundKit._made.erase(key)
	var second: WalkAreaScene = yard._scene(scene.area.id)
	var meshes: Array[Node] = scene._root.find_children("*", "MeshInstance3D", true, false)
	var again: Array[Node] = second._root.find_children("*", "MeshInstance3D", true, false)
	var same: bool = meshes.size() == again.size()
	for i: int in meshes.size():
		var part: MeshInstance3D = meshes[i]
		@warning_ignore("integer_division")
		triangles += part.mesh.get_faces().size() / 3
		draws += part.mesh.get_surface_count()
		if same:
			var other: MeshInstance3D = again[i]
			same = part.transform == other.transform and part.mesh.get_faces() == other.mesh.get_faces()
			if same and part.mesh is ArrayMesh:
				same = part.mesh.surface_get_arrays(0) == other.mesh.surface_get_arrays(0)
	for many: MultiMeshInstance3D in scene._root.find_children("*", "MultiMeshInstance3D", true, false):
		@warning_ignore("integer_division")
		triangles += many.multimesh.mesh.get_faces().size() / 3 * many.multimesh.instance_count
		draws += many.multimesh.mesh.get_surface_count()
	second.free()
	RoundKit._made.assign(original)
	print("%s has %d triangles, %d draws and %d lights." % [scene.area.id, triangles, draws, lights.size()])
	if not same:
		return "Different second build of " + scene.area.id
	# A deposit that shines today carries one more draw, its glowing mark.
	var shines: int = scene._root.find_children("Shine", "", true, false).size()
	if deep and (scene.deposit_clicks.size() != 4 or draws != 14 + shines):
		return "Expected ten room surfaces and four deposits."
	# The cupboard carries two more draws than its room: the ring and the spark of the pickup marks.
	if triangles > 60000 or draws > (14 + shines if deep else 37):
		return "Mesh budget exceeded in " + scene.area.id
	if (deep and (lights.size() != 4 or shadows != 1)) or (not deep and lights.size() > 2):
		return "Light budget exceeded in " + scene.area.id
	return ""
