extends RefCounted
## Measurements in the original mounting frames, including both ends of each painted stroke.

var _errors: PackedStringArray = []
var _shared: Dictionary[String, Mesh] = {}


func _check(ok: bool, why: String) -> void:
	if not ok:
		_errors.append(why)


func _box(body: CollisionObject3D, at: Vector3, size: Vector3, layer: int) -> void:
	var shapes := body.find_children("*", "CollisionShape3D", true, false)
	_check(shapes.size() == 1 and body.collision_layer == layer and body.collision_mask == 0, str(body.name))
	if shapes.size() == 1:
		var shape := shapes[0] as CollisionShape3D
		_check(shape.shape is BoxShape3D and (shape.shape as BoxShape3D).size.is_equal_approx(size)
				and (body.transform * shape.transform).origin.is_equal_approx(at), "Moved box on " + str(body.name))


func _mesh(piece: MeshInstance3D, key: String = "") -> PackedVector3Array:
	var mesh := piece.mesh
	if mesh == null or mesh.get_surface_count() == 0:
		_errors.append("Missing mesh on " + str(piece.name))
		return PackedVector3Array()
	if key != "":
		_check(_shared.get(key, mesh) == mesh, "Unshared " + key)
		_shared[key] = mesh
	for i: int in mesh.get_surface_count():
		var data := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		_check(points.size() > 0 and points.size() == normals.size(), "Empty surface on " + str(piece.name))
		for n: Vector3 in normals:
			if not n.is_finite() or absf(n.length() - 1.0) > 0.001:
				_errors.append("Bad normal on " + str(piece.name))
				break
	var faces := mesh.get_faces()
	_check(not faces.is_empty(), "No triangles on " + str(piece.name))
	return piece.transform * faces


func _bounds(points: PackedVector3Array, old: AABB, what: String) -> void:
	var limit := old.grow(0.03)
	for p: Vector3 in points:
		if not p.is_finite() or not limit.has_point(p):
			_errors.append("Outside " + what)
			break


func test_all_camps() -> String:
	_errors.clear()
	var tree := Engine.get_main_loop() as SceneTree
	for zone: String in Camp.zones():
		var camp := CampProps.new(zone)
		tree.root.add_child(camp)
		var spot := camp.get_node("CampSpot") as Node3D
		var deck := Camp.is_moon_camp(zone)
		var deimos := zone == Shuttle.DEIMOS
		var sign := spot.find_children("*", "Label3D", true, false)[0] as Label3D
		_check(spot.position == Camp.position(zone) and sign.text == "CAMP" and sign.position == Vector3(0.8, 2.1, -0.8), zone)
		_check(spot.find_children("*", "CollisionObject3D", true, false).size() == (0 if deck else 1), zone)
		var gear := spot.find_children("*", "MeshInstance3D", true, false)
		_check(gear.size() == 5, zone)
		var limits: Array[AABB] = [
			AABB(Vector3(-0.99, 0, -1.05), Vector3(1.98, 0.98 if deck else 1.39, 2.13)),
			AABB(Vector3(-1, 0, -1.12), Vector3(2, 0.055, 2.24)),
			AABB(Vector3(1.01, 0, -0.79), Vector3(0.48, 0.273, 1.58)),
			AABB(Vector3(-1.467, 0, 0.683), Vector3(0.434, 0.862, 0.434)),
			AABB(Vector3(-1.44, 0.495, 0.71), Vector3(0.38, 0.05, 0.38))]
		if deimos:
			limits[0] = AABB(Vector3(-1, 0, -1.1), Vector3(2, 1.4, 2.2))
			limits[1] = AABB(Vector3(-1, 0, -1.2), Vector3(2, 0.04, 2.4))
			limits[2] = AABB(Vector3(1, 0, -0.8), Vector3(0.5, 0.14, 1.6))
		for opened: bool in [false, true]:
			camp.show_open(opened)
			await tree.process_frame
			if not deck:
				_box(camp._tent_body, Vector3(0, 0.7, 0), Vector3(2, 1.4, 2.2), 16 if opened else 0)
			var count := 0
			for i: int in gear.size():
				var part := gear[i] as MeshInstance3D
				_check(part.is_visible_in_tree() == opened, zone)
				if not part.is_visible_in_tree():
					continue
				var key := str(i) + str(deimos and i < 3) + str(deck and i == 0)
				var points := _mesh(part, key)
				_bounds(points, limits[i], zone)
				for p: Vector3 in points:
					if p.y >= sign.position.y - 0.3:
						_errors.append("Camp sign covered in " + zone)
						break
				count += points.size() / 3
			_check(count > 0 and count <= 5000 if opened else count == 0, zone + " triangles " + str(count))
		camp.free()
	return ", ".join(_errors)


func test_deck_targets() -> String:
	_errors.clear()
	for deck: String in ["deimos_hub", "belt_hub", "moon_hub"]:
		var hub := (load("res://scenes/%s.tscn" % deck) as PackedScene).instantiate()
		(Engine.get_main_loop() as SceneTree).root.add_child(hub)
		var target := hub.get_node("CampClick") as Clickable
		var spot := hub.get_node("Camp/CampSpot") as Node3D
		_box(target, spot.position + Vector3.UP * 0.6, Vector3(4, 1.4, 3), 8)
		var asleep := CoopBeds.in_bed.has(GameState.local_player_id)
		var verb := ("Get up" if asleep else "Sleep") if spot.visible else "Camp"
		var hint := ("camp_hint_up" if asleep else "camp_hint") if spot.visible else "camp_shut_hint"
		_check(target.enabled and target.verb == verb and target.hint == Shuttle.text(hint), deck)
		hub.free()
	return ", ".join(_errors)
