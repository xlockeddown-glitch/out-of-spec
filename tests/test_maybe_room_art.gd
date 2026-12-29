extends RefCounted
## The Maybe's new art, including the hidden portrait and the beans. Test the
## packed yard, since its loose construction meshes are gone by the first visit.

const Yard := preload("res://tests/test_maybe_yard.gd")
const SHED: Array[String] = ["CaseBoardArt", "WorkshopTimbers", "PaintBox", "Beans"]
const YARD: Array[String] = ["MachineHeap", "CloudOven", "DipBaths", "plan_umbrella",
	"plan_ladder", "plan_silence", "Thimbles"]
const MARGIN: float = 0.001


func test_the_workshop_art() -> String:
	return await _twice(MaybeShed.ID)


func test_the_yard_art() -> String:
	return await _twice(MaybeYard.ID)


func _twice(id: String) -> String:
	var yard := Yard.new()
	return await yard._held(func() -> String:
		var saved: Dictionary[String, Mesh] = {}
		var places: Dictionary[String, Transform3D] = {}
		for visit: int in 2:
			var scene: WalkAreaScene = yard._scene(id)
			var problem: String = _visit(scene, saved, places, visit)
			scene.free()
			if problem != "":
				return problem
		return "")


func _visit(scene: WalkAreaScene, saved: Dictionary[String, Mesh], places: Dictionary[String, Transform3D], visit: int) -> String:
	var shed: bool = scene.area.id == MaybeShed.ID
	var room := scene._root.get_node("MaybeRoom" if shed else "MaybeYardRoom") as Node3D
	var lights: int = 2 if shed else 4
	var solids: int = 0 if shed else 17
	if room.find_children("*", "Light3D", true, false).size() != lights:
		return "The room's lights changed."
	if room.find_children("*", "CollisionObject3D", true, false).size() != solids \
			or room.find_children("*", "CollisionShape3D", true, false).size() != solids:
		return "The art changed the room's solids."
	var clicks: Array[AABB] = []
	for shape: CollisionShape3D in scene._root.find_children("*", "CollisionShape3D", true, false):
		if shape.get_parent() is Clickable:
			var box := shape.shape as BoxShape3D
			if box == null or not box.size.is_equal_approx(Vector3(1.6, 2, 1.6)):
				return "Unexpected click shape."
			clicks.append(shape.global_transform * AABB(-box.size * 0.5, box.size))
	# Six stations plus hatch and back door, or nine spots plus two doors.
	if clicks.size() != (8 if shed else 11):
		return "%d click boxes in %s." % [clicks.size(), scene.area.id]
	# A second instance can have an automatic name. Count the mesh itself too.
	var copies: Dictionary[Mesh, int] = {}
	for part: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
		if part.mesh != null:
			copies[part.mesh] = copies.get(part.mesh, 0) + 1
	var triangles: int = 0
	var names: Array[String] = SHED if shed else YARD
	for key: String in names:
		var matches: Array[Node] = room.find_children(key, "Node3D", true, false)
		if matches.size() != 1:
			return "%d copies of %s." % [matches.size(), key]
		var holder := matches[0] as Node3D
		var art := holder as MeshInstance3D
		if not shed and key != "Thimbles":
			art = holder.get_node_or_null("Solid") as MeshInstance3D
		if art == null or not art.mesh is ArrayMesh or art.mesh.get_surface_count() != 1 \
				or art.material_override != null or art.mesh.surface_get_material(0) == null or art.get_child_count() != 0:
			return "%s needs one painted mesh and no attachments." % key
		if copies[art.mesh] != 1:
			return "%d instances of the %s mesh." % [copies[art.mesh], key]
		if visit == 0:
			saved[key] = art.mesh
			places[key] = art.global_transform
		elif saved[key] != art.mesh or not places[key].is_equal_approx(art.global_transform):
			return "%s changed on the second visit." % key
		var arrays: Array = art.mesh.surface_get_arrays(0)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty() or indices.size() % 3 != 0:
			return "Missing triangles in " + key
		@warning_ignore("integer_division")
		triangles += indices.size() / 3
		if visit == 0:
			var problem: String = _geometry(scene, holder, art, arrays, clicks)
			if problem != "":
				return key + " " + problem
	if triangles >= 40000:
		return "%s has %d new triangles." % [scene.area.id, triangles]
	return ""


func _geometry(scene: WalkAreaScene, holder: Node3D, art: MeshInstance3D, arrays: Array, clicks: Array[AABB]) -> String:
	var local: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var points: PackedVector3Array = art.global_transform * local
	if points.is_empty() or normals.size() != points.size():
		return "has no vertices or lacks normals."
	var feet: Array[CollisionShape3D] = []
	for shape: CollisionShape3D in holder.find_children("*", "CollisionShape3D", true, false):
		feet.append(shape)
	var touched: Dictionary[CollisionShape3D, bool] = {}
	var eye: Vector3 = scene.camera.global_basis.z
	for i: int in points.size():
		var p: Vector3 = points[i]
		if not p.is_finite() or not normals[i].is_finite() or absf(normals[i].length() - 1.0) > MARGIN:
			return "has a bad vertex or normal at %s." % p
		if not _inside(scene.area, p, feet, touched):
			return "crosses a wall or the walking floor at %s." % p
		for click: AABB in clicks:
			# Also catch an overhang between the camera and the box, above its top.
			if click.has_point(p) or click.intersects_ray(p, -eye) != null:
				return "covers the click at %s from %s." % [click.get_center(), p]
	if touched.size() != feet.size():
		return "does not stand on every foot."
	for i: int in range(0, indices.size(), 3):
		var a: int = indices[i]
		var b: int = indices[i + 1]
		var c: int = indices[i + 2]
		var face: Vector3 = (local[c] - local[a]).cross(local[b] - local[a])
		if face.dot(normals[a] + normals[b] + normals[c]) <= 0.0:
			return "has a flat or reversed triangle at %s." % points[a]
		# A wide face could straddle a box without a single corner in it.
		var bounds: AABB = AABB(points[a], Vector3.ZERO).expand(points[b]).expand(points[c])
		for click: AABB in clicks:
			if bounds.intersects(click):
				return "cuts through the click at %s." % click.get_center()
	return ""


func _inside(area: WalkArea, p: Vector3, feet: Array[CollisionShape3D], touched: Dictionary[CollisionShape3D, bool]) -> bool:
	if area.id == MaybeShed.ID:
		# The two rectangles of the cutaway. Below head height only the
		# west and north wall strips (including the little return) are free.
		if not ((absf(p.x) <= 7 + MARGIN and absf(p.z) <= 4 + MARGIN) \
				or (absf(p.x) <= 5 + MARGIN and absf(p.z) <= 6 + MARGIN)):
			return false
		return p.y >= 2.0 or (p.y > 0.1 and (p.x <= -6.7 or p.z <= -5.7 or (p.x < -5 and p.z <= -3.7)))
	if area.char_at(area.world_to_cell(p)) != WalkArea.FLOOR or p.y < -CrawlGround.RELIEF_M - MARGIN:
		return false
	if p.y >= 2.0 or (p.x <= -16.8 and p.y > 0.7):
		return true
	# The only low art in the open yard has to fit its own original solid.
	for foot: CollisionShape3D in feet:
		var off: Vector3 = foot.to_local(p).abs()
		if foot.shape is BoxShape3D:
			var half: Vector3 = (foot.shape as BoxShape3D).size * 0.5
			if off.x > half.x + MARGIN or off.z > half.z + MARGIN:
				continue
		elif foot.shape is CylinderShape3D:
			if Vector2(off.x, off.z).length() > (foot.shape as CylinderShape3D).radius + MARGIN:
				continue
		else:
			return false
		if p.y <= MaybeYardFloor.TOP_M:
			touched[foot] = true
		return true
	return false
