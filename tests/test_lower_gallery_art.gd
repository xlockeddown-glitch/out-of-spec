extends RefCounted

const G := preload("res://scripts/world/lower_gallery.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")
const Shells := preload("res://tests/test_cupboard_lockers_look.gd")
const PITS: Dictionary[String, Vector3] = {
	"Pit10_6": Vector3(2, 0.8, 0), "Pit9_6": Vector3(0, 0.8, 0), "Pit9_7": Vector3(0, 0.8, 2),
}
const CLICK_SIZE := Vector3(1.6, 2.0, 1.6)


func test_one_drawing_shared_and_repeatable() -> String:
	var area: WalkArea = WalkArea.get_area(G.ID)
	var kept: PackedScene = LowerGalleryRoom._scenery
	var before: Array = []
	var why: String = ""
	for pass_index: int in 2:
		LowerGalleryRoom._scenery = null
		var root := LowerGalleryRoom._fixed_scenery(area)
		var copy := LowerGalleryRoom._fixed_scenery(area)
		why = _structure(root)
		if why == "":
			why = _structure(copy)
		if why == "":
			var part := root.get_node("Solid") as MeshInstance3D
			var arrays: Array = part.mesh.surface_get_arrays(0)
			if part.mesh != (copy.get_node("Solid") as MeshInstance3D).mesh:
				why = "A second visit rebuilt the gallery mesh."
			elif pass_index == 1 and before != arrays:
				why = "The gallery changed when drawn from scratch."
			elif pass_index == 0:
				why = _faces(arrays)
				if why == "":
					why = Shells.new()._closed(part)
			before = arrays
		copy.free()
		root.free()
		if why != "":
			break
	LowerGalleryRoom._scenery = kept
	return why


func _structure(root: Node3D) -> String:
	var part := root.get_node_or_null("Solid") as MeshInstance3D
	if part == null or part.mesh == null or part.mesh.get_surface_count() != 1 or not part.visible:
		return "Missing the single gallery surface."
	if root.find_children("*", "MeshInstance3D", true, false).size() != 1:
		return "The gallery props must share one drawing."
	if not root.find_children("*", "Light3D", true, false).is_empty():
		return "The scenery added a light."
	for kind: String in ["CollisionObject3D", "CollisionShape3D"]:
		if root.find_children("*", kind, true, false).size() != PITS.size():
			return "Only the three old pit boxes belong in Scenery."
	for pit: String in PITS:
		var body := root.get_node_or_null(pit + "/Solid") as StaticBody3D
		if body == null or body.get_child_count() != 1:
			return "Lost the barrier at " + pit
		var shape := body.get_child(0) as CollisionShape3D
		if shape == null or not shape.shape is BoxShape3D or (shape.shape as BoxShape3D).size != Vector3(2, 1.6, 2):
			return "Changed the barrier at " + pit
		if JoinedParts._from(root, shape).origin != PITS[pit]:
			return "Moved the barrier at " + pit
	return ""


func _faces(arrays: Array) -> String:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if points.is_empty() or normals.size() != points.size() or order.is_empty() or order.size() % 3 != 0:
		return "Missing gallery faces or normals."
	if order.size() >= 40000 * 3:
		return "The gallery drawing must stay under 40000 triangles."
	for i: int in points.size():
		if not points[i].is_finite() or not normals[i].is_finite() or absf(normals[i].length() - 1.0) > 0.001:
			return "Bad gallery vertex or normal at %s." % points[i]
	for i: int in range(0, order.size(), 3):
		var a: int = order[i]
		var b: int = order[i + 1]
		var c: int = order[i + 2]
		var outward: Vector3 = (points[c] - points[a]).cross(points[b] - points[a])
		if outward.dot(normals[a] + normals[b] + normals[c]) <= 0:
			return "Flat or reversed gallery face at %s." % points[a]
	@warning_ignore("integer_division")
	print("Lower gallery scenery has %d triangles." % (order.size() / 3))
	return ""


func test_real_vertices_clear_the_floor_and_clicks() -> String:
	var yard := Yard.new()
	return await yard._held(func() -> String:
		var hall: WalkAreaScene = yard._scene(G.ID)
		await yard._physics()
		var why := _clear(hall)
		hall.free()
		return why)


func _clear(hall: WalkAreaScene) -> String:
	var root := hall._root.get_node("LowerGalleryRoom/Scenery") as Node3D
	var why := _structure(root)
	if why != "":
		return why
	var boxes: Dictionary[String, AABB] = {}
	for key: String in hall._interactions:
		var click: Clickable = hall._interactions[key][1]
		var shape := click.get_child(0) as CollisionShape3D
		var box := shape.shape as BoxShape3D
		if box == null or box.size != CLICK_SIZE:
			return "Changed click box for " + key
		var place := JoinedParts._from(hall._root, shape)
		boxes[key] = place * AABB(-box.size * 0.5, box.size)
	if boxes.size() != 23: # Sixteen props, two doors, four deposits and the Listening pool.
		return "Missing gallery clicks."
	var owners: Dictionary[Vector2i, String] = {G.UP: "door:" + G.SLOPE, G.OUT: "door:" + G.SLIDE}
	for key: String in G.CELLS:
		owners[G.CELLS[key]] = "gallery:" + key
	var part := root.get_node("Solid") as MeshInstance3D
	var copies: int = 0
	for other: MeshInstance3D in hall._root.find_children("*", "MeshInstance3D", true, false):
		if other.mesh == part.mesh:
			copies += 1
	if copies != 1:
		return "The room needs exactly one copy of the scenery."
	var faces: PackedVector3Array = JoinedParts._from(hall._root, part) * part.mesh.get_faces()
	var seen: Dictionary[String, bool] = {}
	var eye: Vector3 = hall.camera.global_basis.z
	for i: int in range(0, faces.size(), 3):
		var bounds := AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2])
		var low := hall.area.world_to_cell(bounds.position)
		var high := hall.area.world_to_cell(bounds.end)
		if low.x < 0 or low.y < 0 or high.x >= hall.area.width() or high.y >= hall.area.height():
			return "Gallery face outside the walls at %s." % faces[i]
		var own: String = ""
		for y: int in range(low.y, high.y + 1):
			for x: int in range(low.x, high.x + 1):
				var cell := Vector2i(x, y)
				if hall.area.char_at(cell) in [WalkArea.WALL, WalkArea.LEDGE]:
					continue
				if low != high or not owners.has(cell):
					return "Gallery art over a walking route at %s." % faces[i]
				own = owners[cell]
				var back: Vector3 = bounds.end - hall.area.cell_to_world(cell)
				if own.get_slice(":", 1).is_valid_int() and (back.x if own in ["gallery:6", "gallery:7"] else back.z) >= -0.49:
					return "A curtain crossed its hiding strip at " + own
				seen[own] = true
		# A prop belongs inside its own click. No other face may meet the box or
		# pass between any part of it and the orthographic camera.
		for key: String in boxes:
			if key != own and _covers(bounds, boxes[key], eye):
				return "Gallery art at %s hides %s." % [faces[i], key]
	if seen.size() != owners.size():
		return "An old prop or a way out has lost its drawing."
	why = _keepsakes(faces)
	return why if why != "" else _slate(hall, faces, eye)


# The interval of distances along the view at which the two boxes overlap on
# each axis. The gallery camera is on the positive side of all three axes.
func _covers(face: AABB, box: AABB, eye: Vector3) -> bool:
	var near: Vector3 = (face.position - box.end) / eye
	var far: Vector3 = (face.end - box.position) / eye
	return maxf(0.0, near[near.max_axis_index()]) <= far[far.min_axis_index()]


# Project the clasp, trim and chalk back onto the actual tilted sprite along the camera ray.
func _slate(hall: WalkAreaScene, faces: PackedVector3Array, eye: Vector3) -> String:
	var room := hall._root.get_node("LowerGalleryRoom") as LowerGalleryRoom
	for child: Node in room.get_children():
		if not child is Sprite3D:
			continue
		var face := child as Sprite3D
		var local := JoinedParts._from(hall._root, face).affine_inverse()
		var view := local.basis * eye
		var half := Vector2(room.slate.size) * face.pixel_size * 0.5
		for point: Vector3 in faces:
			var p: Vector3 = local * point
			if p.z < 0.0:
				continue
			var on_map: Vector3 = p - view * (p.z / view.z)
			if absf(on_map.x) < half.x + 0.003 and absf(on_map.y) < half.y + 0.003:
				return "Gallery trim covers the map at %s." % point
		return ""
	return "Missing map slate."


func _keepsakes(faces: PackedVector3Array) -> String:
	# One fish in each arch and a bell over the steps. Look below the vaults,
	# away from the posts, so a bare crossbar cannot stand in for the toy.
	for at: Vector3 in [Vector3(-13, 1.85, -9.2), Vector3(-2.26, 2.19, -9.2),
			Vector3(5.43, 1.96, -9.2), Vector3(-15.36, 1.98, -8)]:
		var region := AABB(at - Vector3.ONE * 0.4, Vector3.ONE * 0.8)
		var bounds := AABB(at, Vector3.ZERO)
		for p: Vector3 in faces:
			if region.has_point(p):
				bounds = bounds.expand(p)
		if bounds.size.x < 0.24 or bounds.size.y < 0.4 or bounds.size.z < 0.21:
			return "Missing hanging keepsake at %s." % at
	return ""
