extends RefCounted
## Slice 848. Check the meshes mounted by the real builders, including the camp's hidden parts.

const Visit := preload("res://tests/test_umbra_ledge.gd")
const Crawl := preload("res://tests/test_crawl_water_look.gd")
const LEDGE: Array[String] = ["BrokenRim", "Rail", "BenchWest", "BenchEast", "Staff", "Hoods", "Beads"]
const CAMP: Array[String] = ["Desk", "Board", "PonchoLine", "Tent1", "Tent2", "Tent3", "MeterRack", "SunCard", "SocietyRover", "Pegs"]
const TOL: float = 0.0001

var _visit := Visit.new()
var _crawl := Crawl.new()


func test_the_ledge_and_camp_redraw_the_same_vertices() -> String:
	return await _visit._visit(_redraw)


## Keep the cache reuse checks in _whole separate from two fresh draws.
func _redraw() -> String:
	var saved := RoundKit._made.duplicate()
	var first := _draw()
	var second := _draw()
	RoundKit._made.assign(saved)
	var checked := 0
	for key: String in first:
		if not key.begins_with("umbra_"):
			continue
		if not second.has(key) or first[key] == second[key]:
			return "Did not redraw " + key
		if first[key].surface_get_arrays(0) != second[key].surface_get_arrays(0):
			return "Different mesh on redraw for " + key
		checked += 1
	return "" if checked == LEDGE.size() + CAMP.size() + 11 + 3 else "Missing Umbra meshes on redraw."


func _draw() -> Dictionary[String, ArrayMesh]:
	RoundKit._made.clear()
	_visit._ledge().free()
	UmbraCamp.build().free()
	return RoundKit._made.duplicate()


func _whole(node: MeshInstance3D, previous: Mesh) -> String:
	if node == null or previous == null:
		return "A named part is missing."
	var mesh := node.mesh as ArrayMesh
	if mesh == null or mesh.get_surface_count() != 1 or mesh.surface_get_array_len(0) == 0:
		return "%s needs one nonempty batch." % node.name
	if mesh != previous:
		return "%s made a second mesh." % node.name
	if node.get_child_count() != 0:
		return "%s brought extra nodes." % node.name
	var problem: String = _crawl._broken(mesh)
	return "" if problem == "" else "%s: %s" % [node.name, problem]


func _vertices(node: MeshInstance3D) -> PackedVector3Array:
	var points: PackedVector3Array = node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	return node.transform * points


func _structure(root: Node3D, meshes: int, bodies: int, shapes: int) -> String:
	if root.find_children("*", "MeshInstance3D", true, false).size() != meshes:
		return "Missing or duplicate art under %s." % root.name
	if (root.find_children("*", "CollisionObject3D", true, false).size() != bodies or
			root.find_children("*", "CollisionShape3D", true, false).size() != shapes):
		return "The art changed collision under %s." % root.name
	if not root.find_children("*", "Light3D", true, false).is_empty():
		return "Extra light under %s." % root.name
	return ""


func test_the_ledge_keeps_the_walk_and_the_rope_clear() -> String:
	return await _visit._visit(_ledge)


func _ledge() -> String:
	var previous: Dictionary[String, Mesh] = {}
	var first: WalkAreaScene = _visit._ledge()
	for key: String in LEDGE:
		var original := first.ledge.get_node_or_null(key) as MeshInstance3D
		if original == null:
			return "Missing " + key
		previous[key] = original.mesh
	first.free()
	var room: WalkAreaScene = _visit._ledge()
	var ledge: UmbraLedge = room.ledge
	# One shelf and two click areas, the rope and the staff. The shelf has the slope, 36 rocks, 2 seats,
	# 8 rail spans, the staff, 3 posts and 20 lamps. The rope takes two boxes, the staff's click one.
	var issue := _structure(ledge, LEDGE.size() + 2, 3, 74)
	if issue != "":
		return issue
	var boxes: Array[AABB] = []
	var rope: Clickable = room._side_door_clicks[UmbraLedge.DOOR]
	for holder: CollisionShape3D in rope.find_children("*", "CollisionShape3D", true, false):
		var size: Vector3 = (holder.shape as BoxShape3D).size
		boxes.append(rope.transform * holder.transform * AABB(-size * 0.5, size))
	if boxes.size() != 2:
		return "Check both the post and the slanted run of rope."
	if _visit._count(room) > 40000:
		return "The whole ledge is over budget."
	var floor_tris: int = (ledge.get_node("CrawlGround") as MeshInstance3D).mesh.get_faces().size() / 3
	for key: String in LEDGE:
		var part := ledge.get_node_or_null(key) as MeshInstance3D
		issue = _whole(part, previous[key])
		if issue != "":
			return "%s: %s" % [key, issue]
		var tris := part.mesh.get_faces().size() / 3
		if key == "BrokenRim":
			issue = _rim_seams(ledge, part.mesh.get_faces())
			if issue != "":
				return issue
		if key in ["BrokenRim", "Rail"]:
			floor_tris += tris
		if key in ["BenchEast", "BenchWest", "Staff"] and tris > 3000:
			return "%s has %d triangles." % [key, tris]
		for p: Vector3 in _vertices(part):
			if not _on_fitting(ledge, key, p):
				return "%s strays onto the walk or off the shelf at %s." % [key, p]
			for box: AABB in boxes:
				if _in_front(p, box, room.camera.basis.z):
					return "%s hides the rope at %s." % [key, p]
	return "" if floor_tris <= 14000 else "Floor, rocks and rail have %d triangles." % floor_tris


## At each shared edge the lower cap must still sit above the higher root.
func _rim_seams(ledge: UmbraLedge, faces: PackedVector3Array) -> String:
	var centers: Array[Vector3] = []
	for holder: CollisionShape3D in ledge.body.get_children():
		if holder.shape is BoxShape3D and (holder.shape as BoxShape3D).size == Vector3(2, 1.5, 2):
			centers.append(holder.position.slide(Vector3.UP))
	if centers.size() != 36:
		return "Missing rim stones."
	for center: Vector3 in centers:
		for step: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			var neighbor := center + step * WalkArea.CELL_M
			if neighbor not in centers:
				continue
			var seam := center.lerp(neighbor, 0.5)
			var hits := 0
			var cap := INF
			var root := -INF
			for i: int in range(0, faces.size(), 3):
				var a := faces[i]
				var b := faces[i + 1]
				var c := faces[i + 2]
				var hit: Variant = Geometry3D.ray_intersects_triangle(seam + Vector3.UP * 4, Vector3.DOWN, a, b, c)
				if hit == null:
					continue
				hits += 1
				if (c - a).cross(b - a).y > 0:
					cap = minf(cap, hit.y)
				else:
					root = maxf(root, hit.y)
			if hits < 4 or root >= cap:
				return "Open rim at %s." % seam
	return ""


## The camera looks straight north. Continue the bottom of the box toward the eye.
## Taking the enclosing box of the rotated span also protects its outer corners.
func _in_front(p: Vector3, box: AABB, eye: Vector3) -> bool:
	if p.x < box.position.x or p.x > box.end.x or p.z < box.position.z:
		return false
	return p.y >= box.position.y + maxf(0, p.z - box.end.z) * eye.y / eye.z


func _on_fitting(ledge: UmbraLedge, key: String, p: Vector3) -> bool:
	var at := Vector2(p.x, p.z)
	match key:
		"BrokenRim":
			var area: WalkArea = ledge.scene.area
			var cell := area.world_to_cell(p)
			return cell.x >= 0 and cell.x < area.width() and cell.y >= 0 and cell.y < area.height() and area.is_solid(cell)
		"BenchEast", "BenchWest":
			return absf(p.x - (3.35 if key == "BenchEast" else -3.35)) <= 1.69 and absf(p.z - 2.05) <= 0.38
		"Rail":
			# The post caps extend 0.11 m from the curved centerline.
			return absf(p.x) <= 6.59 and absf(p.z + 6.5 - p.x * p.x * 0.009) <= 0.11
		"Staff":
			return absf(p.x - 4) <= 0.11 and absf(p.z + 4) <= 0.11
		"Hoods", "Beads":
			for lamp: Vector3 in ledge.lamps:
				if at.distance_to(Vector2(lamp.x, lamp.z)) <= 0.165 + TOL:
					return true
	return false


func test_the_rover_arch_clears_the_treads_between_knots() -> String:
	var wheel := RoundKit.new()
	var arch := RoundKit.new()
	UmbraLedgeArt._wheel(wheel, Vector3.ZERO, 1)
	UmbraLedgeArt._arch(arch, Vector3.ZERO, 1)
	var radius := 0.0
	for p: Vector3 in wheel.mesh().get_faces():
		radius = maxf(radius, Vector2(p.y, p.z).length())
	var faces := arch.mesh().get_faces()
	for i: int in range(0, faces.size(), 3):
		for j: int in 3:
			var a := faces[i + j]
			var b := faces[i + (j + 1) % 3]
			var near := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, Vector2(a.y, a.z), Vector2(b.y, b.z))
			if near.length() <= radius:
				return "The wheel arch cuts into the treads at %s." % near
	return ""


func test_the_camp_has_one_set_of_gear_clear_of_the_paths() -> String:
	var first := UmbraCamp.build()
	var second := UmbraCamp.build()
	first.set_open(true)
	var problem := _camp(first, second)
	first.free()
	second.free()
	return problem


func _camp(first: UmbraCamp, second: UmbraCamp) -> String:
	var paths: Array[String] = []
	for key: String in CAMP:
		paths.append(key + "/Shape")
	for i: int in 11:
		paths.append("PonchoLine/Poncho%d" % (i + 1))
	for i: int in 3:
		paths.append("Tent%d/Floor" % (i + 1))
	var issue := _structure(first, paths.size() + 1, 8, 8)
	if issue != "":
		return issue
	var lamp := first.get_node_or_null("Tent2/DesmondLamp") as MeshInstance3D
	if lamp == null or lamp.mesh == null:
		return "Missing tent lamp."
	var tris := lamp.mesh.get_faces().size() / 3
	for path: String in paths:
		var node := first.get_node_or_null(path) as MeshInstance3D
		var other := second.get_node_or_null(path) as MeshInstance3D
		if other == null or node == null or not node.transform.is_equal_approx(other.transform):
			return "Moved or missing " + path
		issue = _whole(node, other.mesh)
		if issue != "":
			return "%s: %s" % [path, issue]
		tris += node.mesh.get_faces().size() / 3
		var part := node.get_parent() as Node3D
		for p: Vector3 in _vertices(node):
			var world := part.transform * p
			var at := Vector2(world.x, world.z) - UmbraCamp.CENTER
			if at.length() >= UmbraCamp.CLEAR_M or not _inside_part(str(part.name), p):
				return "%s leaves its place at %s." % [path, p]
			if part.name != &"Pegs":
				# Farm interactions use proximity. Keep the four approaches and every speaker clear.
				for stop: Vector2 in [Vector2(0, 1.2), Vector2(3, 2), Vector2(3, 4.8), UmbraCamp.RIDE_AT]:
					if at.distance_to(stop) < 0.6:
						return "%s crowds the approach at %s." % [path, stop]
				for speaker: Vector2 in UmbraQuests.PLACES:
					if at.distance_to(speaker) < 1.05:
						return "%s reaches a member at %s." % [path, speaker]
	var draws := paths.size() + lamp.mesh.get_surface_count() + first.find_children("*", "Label3D", true, false).size()
	if draws > 40 or tris > 25000:
		return "The camp has %d triangles in %d draws." % [tris, draws]
	return ""


## Local bounds of the original solids. The board shares the desk's solid. The tripod,
## tape and hanging laundry have no solid, so check their feet separately.
func _inside_part(key: String, p: Vector3) -> bool:
	match key:
		"Desk", "Board":
			var z := p.z + (UmbraCamp.BOARD_AT.y if key == "Board" else 0.0)
			return absf(p.x) <= 0.8 and absf(z + 0.125) <= 0.5
		"PonchoLine":
			return absf(p.x) <= 4.1 and absf(p.z) <= 0.14 and (p.y > 0.7 or absf(p.x) >= 3.9)
		"Tent1", "Tent2":
			return absf(p.x) <= 1.1 and absf(p.z) <= 1
		"Tent3":
			return absf(p.x) <= 1 and absf(p.z) <= 1.1
		"MeterRack":
			return absf(p.x) <= 0.5 and absf(p.z) <= 0.2
		"SocietyRover":
			return absf(p.x) <= 0.875 and absf(p.z) <= 1.2
		"SunCard":
			if p.y < 0.6:
				return (absf(absf(p.x) - 0.33) < 0.06 and absf(p.z - 0.03) < 0.025) or (absf(p.x) < 0.025 and p.z >= -0.475 and p.z < -0.17)
			return absf(p.x) < 0.38 and p.z >= -0.475 and p.z <= 0.14
		"Pegs":
			return absf(absf(p.x) - UmbraCamp.PEG_M) <= 0.1 or absf(absf(p.z) - UmbraCamp.PEG_M) <= 0.15
	return false
