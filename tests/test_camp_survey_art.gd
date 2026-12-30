extends RefCounted
## Measurements in the original mounting frames, including both ends of each painted stroke.

const World := preload("res://tests/test_collapse_world.gd")
const Case := preload("res://tests/test_on_behalf.gd")

var _errors: Array[String] = []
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
		var board := spot.find_children("*", "Label3D", true, false)[0] as Label3D
		_check(spot.position == Camp.position(zone) and board.text == "CAMP" and board.position == Vector3(0.8, 2.1, -0.8), zone)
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
		for opened: bool in [false, true]:
			camp.show_open(opened)
			await tree.process_frame
			await tree.process_frame
			if not deck:
				_box(camp._tent_body, Vector3(0, 0.7, 0), Vector3(2, 1.4, 2.2), 16 if opened else 0)
			var count := 0
			for i: int in gear.size():
				var part := gear[i] as MeshInstance3D
				_check(part.is_visible_in_tree() == opened, zone)
				if not part.is_visible_in_tree():
					continue
				var key := str(i) + str(deimos and i < 2) + str(deck and i == 0)
				var points := _mesh(part, key)
				_bounds(points, limits[i], zone)
				for p: Vector3 in points:
					if p.y >= board.position.y - 0.3:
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
		var points := asset.transform * _mesh(piece, str(root.name) + "/" + str(piece.name))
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
	for i: int in range(0, points.size(), 3):
		if (points[i + 2] - points[i]).cross(points[i + 1] - points[i]).y <= 0.0:
			_errors.append("Paint faces down on " + path)
			break
	return points


## Look straight down at the shaft, its first gap, the ring, a miss and the last dig.
func _outline(pins: SurveyPins, at: Vector2) -> int:
	var samples: Array[Vector2] = [Vector2(2.2, 0), Vector2(3.45, 0), Vector2(3, 0),
			Vector2(0.24, 8.17), Vector2(0.54, 0.13)]
	var mask := 0
	for part: MeshInstance3D in pins.find_children("*", "MeshInstance3D", true, false):
		var pose := part.transform
		var parent := part.get_parent() as Node3D
		while parent != pins:
			pose = parent.transform * pose
			parent = parent.get_parent() as Node3D
		var faces := pose * part.mesh.get_faces()
		for i: int in samples.size():
			var p := at + samples[i]
			var top := Vector3(p.x, 512, p.y)
			for j: int in range(0, faces.size(), 3):
				if Geometry3D.segment_intersects_triangle(top, top + Vector3.DOWN * 1024,
						faces[j], faces[j + 1], faces[j + 2]) != null:
					mask |= 1 << i
					break
	return mask


func test_survey_outlines() -> String:
	_errors.clear()
	var seen: Array[int] = []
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
				var again := SurveyPins.new()
				again._tin(at)
				_mesh(again.get_node("Tin/OpenTin"), "tin")
				again.free()
			var rims := pins.find_children("Rim", "MeshInstance3D", true, false)
			_check(rims.size() == (7 if state == "found" else 6), "Lost a hole")
			for rim: MeshInstance3D in rims:
				var soil := _mesh(rim, "hole")
				_bounds(soil, AABB(Vector3(-1.452, -0.026, -1.245), Vector3(3.032, 0.26, 2.86)), "hole")
				for p: Vector3 in soil:
					if Vector2(p.x, p.z).length() < 1.0 and p.y >= 0.16:
						_errors.append("Hole hides the paint over it")
						break
				total += soil.size()
		var outline := _outline(pins, at)
		if sighted:
			_check((outline & 2 == 0) == (state == "omitted"), "Only a pin left out has a broken shaft")
		_check(outline not in seen, "Indistinguishable survey outline at " + state)
		seen.append(outline)
		_check(total / 3 <= 3000, state + " field triangles " + str(total / 3))
		_check(pins.find_children("*", "CollisionObject3D", true, false).is_empty(), "Solid survey")
		pins.free()
	return ", ".join(_errors)


func _paper_at(points: PackedVector3Array, x: float, y: float) -> bool:
	for i: int in range(0, points.size(), 3):
		if Geometry3D.segment_intersects_triangle(Vector3(x, y, 0.1), Vector3(x, y, -0.1),
				points[i], points[i + 1], points[i + 2]) != null:
			return true
	return false


func _card(card: Node3D, expected: Vector3) -> void:
	var words := card.get_node("Words") as Label3D
	_check(card.is_visible_in_tree() and card.position.is_equal_approx(expected)
			and is_equal_approx(card.rotation.y, PI / 4), "Moved card")
	_check(words.text == OnBehalfCase.line(GameState, "card")
			and words.position.is_equal_approx(Vector3(0, 0, 0.025)), "Moved words")
	var paper := _mesh(card.get_node("Tag"), "tag")
	_bounds(paper, AABB(Vector3(-0.525, -0.28, -0.015), Vector3(1.05, 0.56, 0.03)), "card")
	_check(paper.size() / 3 <= 1200 and _paper_at(paper, 0, 0) and not _paper_at(paper, -0.447, 0.194), "Tag or eyelet")
	var bent := false
	for p: Vector3 in paper:
		if p.z > words.position.z - 0.003:
			_errors.append("String over the words")
			break
		bent = bent or (p.x > 0.39 and p.y < -0.15 and p.z < -0.03)
	_check(bent, "Flat dog-ear")
	var post := _mesh(card.get_node("Post"), "post " + card.name)
	var foot := INF
	var top := -INF
	for p: Vector3 in post:
		foot = minf(foot, p.y)
		top = maxf(top, p.y)
		if p.z > -0.015 and p.y > -0.28:
			_errors.append("Post through the paper")
			break
	var ground := ClaimPatch.ground(Vector2(card.position.x, card.position.z)).y - card.position.y
	_check(foot < ground and top > 0.28, "Card hangs in the air")
	_check(post.size() / 3 <= 1200, "Post budget")


func test_wonky_parts() -> String:
	_errors.clear()
	var world := World.new()
	return await world._with_state(func() -> void:
		var town := WonkyColony.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(town)
		var after := town.after
		var second := WonkyColony.new()
		_mesh(second.after.flag.get_node("Pennant"), "flag")
		_mesh(second.after.body._figure.get_node("PocketTin"), "pocket")
		second.free()
		Case.folded(GameState)
		_check(not after.dot.enabled and not after.flag.is_visible_in_tree(), "Early visitor or flag")
		Case.offered(GameState)
		var airlock := CollapseCase.spot(GameState)
		var here := Vector3(airlock.x, Terrain.height(airlock, GameState.dug), airlock.y)
		_box(after.dot, here + Vector3.UP * 0.95, Vector3(1.4, 1.9, 1.2), 8)
		_check(after.dot.enabled and after.dot.hint == OnBehalfCase.line(GameState, "who")
				and after.dot.verb == OnBehalfCase.line(GameState, "verb_talk"), "Dot's prompt")
		var tin := _mesh(after.body._figure.get_node("PocketTin"), "pocket")
		_bounds(tin, AABB(Vector3(-0.185, 0.94, -0.555), Vector3(0.37, 0.195, 0.27)), "pocket tin")
		_check(tin.size() / 3 <= 1200, "Tin budget")
		Case.go(GameState, "hear")
		Case.go(GameState, "ref", "lab")
		var sizes: Dictionary[String, Vector3] = {"scale": Vector3(0.8, 1.6, 0.6),
				"door": Vector3(1.96, 2.24, 1.68), "rover": Vector3(1.92, 1, 1.92)}
		var offsets: Dictionary[String, Vector2] = {"scale": Vector2(0.5, 1), "door": Vector2(1, 1.15), "rover": Vector2(1.15, 0.75)}
		for id: String in sizes:
			var base := OnBehalfCase.spot(GameState, id)
			if id == "rover":
				base.x += 1.3
			var prop: WonkyColony.Look = town.props[id]
			_box(prop, ClaimPatch.ground(base) + Vector3.UP * sizes[id].y * 0.5, sizes[id], 8)
			_check(prop.enabled and prop.verb == OnBehalfCase.line(GameState, "verb_work"), id)
			_card(after.cards[id], ClaimPatch.ground(base + Vector2.from_angle(PI / 4) * offsets[id].x) + Vector3.UP * offsets[id].y)
			_check(not after.flag.is_visible_in_tree(), "Early flag")
			Case.do_stop(GameState, id)
			_check(not after.cards[id].is_visible_in_tree() and prop.enabled and prop.verb == "", id + " still waiting")
		_check(after.flag.is_visible_in_tree() and after.flag.position == Vector3(0.42, 0.36, 0.36), "Flag mount")
		var flag := _mesh(after.flag.get_node("Pennant"), "flag")
		_bounds(flag, AABB(Vector3(-0.02, 0, -0.02), Vector3(0.04, 1.1, 0.48)), "flag")
		_check(flag.size() / 3 <= 1200, "Flag budget")
		_check(town.find_children("*", "CollisionObject3D", true, false).size() == 5, "Extra collider")
		town.free()
		world._ui._problems.append_array(_errors))
