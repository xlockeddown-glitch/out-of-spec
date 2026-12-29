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


## The imported tripod and stake keep their own meshes, measured at 0.1 m per voxel.
func _model(root: Node3D, old: AABB, limit: int) -> void:
	var faces := 0
	var asset := root.get_child(0) as Node3D
	for piece: MeshInstance3D in asset.find_children("*", "MeshInstance3D", true, false):
		var points := asset.transform * _mesh(piece, str(asset.name) + "/" + str(piece.name))
		_bounds(points, old, str(root.name))
		faces += points.size() / 3
	_check(faces > 0 and faces <= limit, str(root.name) + " imported triangles " + str(faces))


func _paint(pins: SurveyPins, path: String, at: Vector2, half: Vector2) -> PackedVector3Array:
	var points := _mesh(pins.get_node(path) as MeshInstance3D)
	for p: Vector3 in points:
		var d := (Vector2(p.x, p.z) - at).abs() - half
		var lift := p.y - Terrain.height(Vector2(p.x, p.z), GameState.dug)
		if d.x > 0.03 or d.y > 0.03 or absf(lift - 0.16) > 0.03:
			_errors.append("Paint off ground or outside " + path)
			break
	return points


func test_survey_outlines() -> String:
	_errors.clear()
	for state: String in ["cross", "sighted", "omitted", "mark", "miss", "found"]:
		var pins := SurveyPins.new()
		var sighted := state in ["sighted", "omitted"]
		var pin := 3 if sighted else 5
		var at := SurveyCase.cross_at(pin)
		var row := {"pin": pin, "cross": at, "at": at + Vector2(67, 0), "sighted": sighted, "left_out": state == "omitted"}
		pins._cross(row)
		var post := pins.get_node("Post%d" % pin) as Node3D
		var number := post.get_node("Number") as Label3D
		_check(number.text == str(pin) and number.position.is_equal_approx(Vector3(0, 2, -0.06))
				and number.basis.z.is_equal_approx(Vector3.FORWARD), "Post number moved")
		var points := _mesh(post.get_node("Stake") as MeshInstance3D, "post")
		for p: Vector3 in points:
			var low := p.y < 1.62
			if absf(p.x) > (0.09 if low else 0.43) or absf(p.z) > (0.09 if low else 0.07) or p.y < -0.03 or p.y > 2.38:
				_errors.append("Stake or plate too big")
				break
			if not low and p.z < number.position.z + 0.003:
				_errors.append("Number covered")
				break
		var total := points.size() + _paint(pins, "Cross%d" % pin, at, Vector2.ONE * 1.026).size()
		if sighted:
			pins._pin(row)
			_model(pins.get_node("Tripod3"), AABB(Vector3(-0.35, 0, -0.35), Vector3(0.7, 1.4, 0.7)), 14256)
			_model(pins.get_node("Pin3"), AABB(Vector3(-0.3, 0, -0.3), Vector3(0.6, 1.8, 0.6)), 10232)
			var arrow := _paint(pins, "Arrow3", at + Vector2(33.65, 0), Vector2(31.95, 1.14))
			var gap := true
			for i: int in range(0, arrow.size(), 3):
				var x := at.x + 3.45
				if minf(arrow[i].x, arrow[i + 2].x) <= x and maxf(arrow[i].x, arrow[i + 2].x) >= x:
					gap = false
			_check(gap == (state == "omitted"), "Only a pin left out has a broken shaft")
			var dirt := _mesh(pins.get_node("Dirt3/Rim"), "fresh")
			_bounds(dirt, AABB(Vector3(-0.938, -0.026, -1.263), Vector3(1.838, 0.26, 2.352)), "fresh dirt")
			total += arrow.size() + dirt.size()
		if state in ["miss", "mark", "found"]:
			for i: int in 6:
				pins._hole("Hole%d" % i, at + Vector2(i * 4, 8))
			if state == "mark":
				pins._mark(at)
				total += _paint(pins, "Mark", at, Vector2.ONE * 3.12).size()
			if state == "found":
				pins._tin(at)
				var tin := _mesh(pins.get_node("Tin/OpenTin"), "tin")
				_bounds(tin, AABB(Vector3(-0.35, 0.08, -0.25), Vector3(1.418, 0.42, 0.847)), "tin")
				total += tin.size()
			var rims := pins.find_children("Rim", "MeshInstance3D", true, false)
			_check(rims.size() == (7 if state == "found" else 6), "Lost a hole")
			for rim: MeshInstance3D in rims:
				var soil := _mesh(rim, "hole")
				_bounds(soil, AABB(Vector3(-1.452, -0.026, -1.245), Vector3(3.032, 0.26, 2.86)), "hole")
				total += soil.size()
		_check(total / 3 <= 3000, state + " field triangles " + str(total / 3))
		_check(pins.find_children("*", "CollisionObject3D", true, false).is_empty(), "Solid survey")
		pins.free()
	return ", ".join(_errors)
