extends RefCounted
## Read the triangles that draw, in the display's own axes, even off the tree.

const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
var _bad := PackedStringArray()


func _need(ok: bool, why: String) -> void:
	if not ok and not _bad.has(why):
		_bad.append(why)


func _relative(node: Node3D, root: Node3D) -> Transform3D:
	var pose := Transform3D.IDENTITY
	while node != root:
		pose = node.transform * pose
		node = node.get_parent() as Node3D
	return pose


func _shown(node: Node3D, root: Node3D) -> bool:
	while node != root:
		if not node.visible:
			return false
		node = node.get_parent() as Node3D
	return root.visible


func _reuse(a: Node3D, b: Node3D) -> void:
	var first := a.find_children("*", "MeshInstance3D", true, false)
	var second := b.find_children("*", "MeshInstance3D", true, false)
	_need(first.size() == second.size() and not first.is_empty(), "Different builds of the same piece.")
	for i: int in mini(first.size(), second.size()):
		_need((first[i] as MeshInstance3D).mesh == (second[i] as MeshInstance3D).mesh, "Uncached %s" % first[i].name)


func _draw(root: Node3D, limit: int, low: Vector3, high: Vector3) -> PackedVector3Array:
	var drawn := PackedVector3Array()
	var finishes: Dictionary = {}
	var parts := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		parts.append(root)
	for node: Node in parts:
		var part := node as MeshInstance3D
		if not _shown(part, root):
			continue
		if part.mesh == null or part.mesh.get_surface_count() == 0:
			_bad.append("Empty %s" % part.name)
			continue
		for i: int in part.mesh.get_surface_count():
			finishes[part.get_active_material(i)] = true
			var data: Array = part.mesh.surface_get_arrays(i)
			var points: PackedVector3Array = _relative(part, root) * (data[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL] if data[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
			_need(not indices.is_empty() and indices.size() % 3 == 0 and normals.size() == points.size(), "Incomplete %s" % part.name)
			for j: int in indices:
				if j >= normals.size() or not normals[j].is_finite() or absf(normals[j].length() - 1.0) > 0.001:
					_need(false, "Bad normal on %s" % part.name)
				drawn.append(points[j])
	_need(finishes.size() <= 3 and not finishes.has(null), "Check the materials on %s" % root.name)
	_need(drawn.size() <= limit * 3 and root.visible == (not drawn.is_empty()), "%s draws %d triangles" % [root.name, drawn.size() / 3.0])
	if drawn.is_empty():
		return drawn
	var box := AABB(drawn[0], Vector3.ZERO)
	for p: Vector3 in drawn:
		box = box.expand(p)
	_need(AABB(low, high - low).grow(0.02).encloses(box), "Outside %s: %s" % [root.name, box])
	for axis: int in 3:
		_need(box.size[axis] <= high[axis] - low[axis] + 0.02, "Oversized %s: %s" % [root.name, box])
	for node: Node in root.find_children("*", "Label3D", true, false):
		var label := node as Label3D
		if not _shown(label, root):
			continue
		var font: Font = label.font if label.font != null else ThemeDB.fallback_font
		var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, -1, label.font_size).x * label.pixel_size
		var height := label.font_size * label.pixel_size * 0.7
		var start := _relative(label, root).origin - Vector3(width, height, 0) * 0.5
		var clear := AABB(start, Vector3(width, height, 1))
		for i: int in range(0, drawn.size(), 3):
			if clear.intersects(AABB(drawn[i], Vector3.ZERO).expand(drawn[i + 1]).expand(drawn[i + 2])):
				_bad.append("In front of %s" % label.text)
				break
	return drawn


func _click(root: Node3D, part: Node3D, size: Vector3, at: Vector3, enabled: bool = true) -> void:
	var areas := part.find_children("*", "Area3D", true, false)
	var shapes := part.find_children("*", "CollisionShape3D", true, false)
	if areas.size() != 1 or not areas[0] is Clickable or shapes.size() != 1:
		_bad.append("Expected one Clickable on %s" % part.name)
		return
	var click := areas[0] as Clickable
	var shape := shapes[0] as CollisionShape3D
	_need(click.enabled == enabled and click.collision_layer == (8 if enabled else 0) and click.collision_mask == 0, "Layer on %s" % part.name)
	_need(shape.get_parent() == click and shape.shape is BoxShape3D and (shape.shape as BoxShape3D).size.is_equal_approx(size)
		and _relative(shape, root).is_equal_approx(Transform3D(Basis.IDENTITY, at)), "Hit box on %s" % part.name)


## Measure the vertices in a small window seen from the front.
func _detail(points: PackedVector3Array, at: Vector3, radius: float) -> AABB:
	var box := AABB()
	var found := false
	for p: Vector3 in points:
		if Vector2(p.x - at.x, p.y - at.y).length() <= radius:
			box = box.expand(p) if found else AABB(p, Vector3.ZERO)
			found = true
	_need(found, "Missing detail at %s" % at)
	return box


func test_round_wall_details() -> String:
	_bad.clear()
	var kit := RoundKit.new()
	DomeWallArt.form(kit)
	var pin := _detail(kit._points[RoundKit.GLASS], Vector3.UP * 0.255, 0.024)
	_need(pin.size.y > 0.039 and absf(pin.size.x - pin.size.y) < 0.003 and pin.size.z < 0.034, "Flattened pin head")
	kit = RoundKit.new()
	DomeWallArt.tag(kit)
	var dot := _detail(kit.frame.inverse() * kit._points[RoundKit.MATTE], Vector3.DOWN * 0.165, 0.013)
	_need(dot.size.y > 0.02 and dot.size.z < 0.015, "Misshapen tag dot")
	kit = RoundKit.new()
	DomeWallArt._brochure(kit)
	var picture: PackedVector3Array = kit.frame.inverse() * kit._points[RoundKit.MATTE]
	for i: int in 3:
		var blob := _detail(picture, Vector3(-0.042 + 0.041 * i, -0.013, 0), 0.02)
		_need(blob.size.y > 0.035 and blob.end.z < 0.021, "Picture %d should fit under the rim" % i)
	return ", ".join(_bad)


func test_form_and_ink() -> String:
	_bad.clear()
	var saved: Dictionary = GameState.credential_state
	var board := CorkBoard.new()
	var again := CorkBoard.new()
	board._ready()
	again._ready()
	_reuse(board, again)
	for stage: String in FormC1.STAGES:
		GameState.credential_state = {"stage": stage}
		board.refresh()
		_need(_shown(board.form, board) == (stage != "") and _shown(board._stamp, board) == (stage == "sponsored"), "Form at " + stage)
		_click(board, board, Vector3(0.84, 0.94, 0.24), Vector3.ZERO, stage != "")
		_draw(board, 5000, Vector3(-0.41, -0.46, -0.015), Vector3(0.41, 0.46, 0.07))
	GameState.credential_state = saved
	board.free()
	again.free()
	return ", ".join(_bad)


func _on_glass(kit: RoundKit, glass: TriangleMesh, at: Vector3, radius: float, part: String) -> void:
	var box := _detail(kit._points[RoundKit.MATTE], at, radius)
	var hit := glass.intersect_ray(at + Vector3.BACK, Vector3.FORWARD)
	_need(not hit.is_empty() and box.position.z <= hit.position.z and box.end.z > hit.position.z, "Check glass contact at " + part)


func test_meter_details_touch_glass() -> String:
	_bad.clear()
	var kit := RoundKit.new()
	DomeWallArt.meter(kit)
	var glass := TriangleMesh.new()
	glass.create_from_faces(kit._points[RoundKit.GLASS])
	var dial := DomeWallArt.DIAL
	_on_glass(kit, glass, dial + Vector3.RIGHT * 0.001, 0.023, "hub")
	_on_glass(kit, glass, dial + Vector3(0.085, 0.068, 0), 0.004, "needle tip")
	for i: int in 13:
		var mark := Vector3.UP.rotated(Vector3.BACK, (i - 6) * 0.36)
		_on_glass(kit, glass, dial + mark * 0.113, 0.006, "tick %d" % i)
	return ", ".join(_bad)


func test_loose_cover_to_red_tag() -> String:
	_bad.clear()
	var quests: Dictionary = GameState.quest_state
	var state: Dictionary = GameState.hygro_state
	var panel := HygrometerPanel.new()
	var again := HygrometerPanel.new()
	panel._ready()
	again._ready()
	_reuse(panel, again)
	for stage: String in ["", "ready", "open", "clues", "tied", "fixed", "named", "done"]:
		GameState.quest_state = {} if stage == "" else {"greenhouse_four": {"done": 1}}
		GameState.hygro_state = HygrometerCase.clean()
		match stage:
			"open": GameState.hygro_state.opened = true
			"clues": GameState.hygro_state.door = [1]
			"tied": GameState.hygro_state.tied = true
			"fixed": GameState.hygro_state.fixed = true
			"named": GameState.hygro_state.cause = "high"
			"done": GameState.hygro_state.filed = 2
		panel.refresh()
		var open := stage not in ["", "ready"]
		_need(panel.visible == (stage != "") and _shown(panel._cover, panel) == (stage == "ready")
			and _shown(panel._behind, panel) == open and _shown(panel._sticker, panel) == (open and stage != "done")
			and _shown(panel._tag, panel) == (stage == "done"), "Meter at " + stage)
		_click(panel, panel, Vector3(0.72, 0.6, 0.25), Vector3.ZERO, stage != "")
		_draw(panel, 4000, Vector3(-0.35, -0.29, -0.015), Vector3(0.35, 0.29, 0.1455 if open else 0.075))
	GameState.quest_state = quests
	GameState.hygro_state = state
	panel.free()
	again.free()
	return ", ".join(_bad)


func _outline(points: PackedVector3Array, region: AABB = AABB()) -> PackedVector2Array:
	var front := PackedVector2Array()
	for p: Vector3 in points:
		if not region.has_volume() or region.has_point(p):
			front.append(Vector2(p.x, p.y))
	_need(not front.is_empty(), "Missing outline in %s" % region)
	return Geometry2D.convex_hull(front)


func test_twelve_frames_and_both_plaques() -> String:
	_bad.clear()
	var farm: Farm = Farm.new()
	farm.build_registry()
	var wall := CertificateWall.new()
	var again := CertificateWall.new()
	for copy: CertificateWall in [wall, again]:
		copy.position.y = 2.25
		copy.set_farm(farm)
	for level: int in [7, 8, 92, 99]:
		farm.lab_xp = farm.xp_for_level(level)
		if level == 99:
			for day: int in range(1, 12):
				farm.audit_log.append({"day": day, "passed": true, "warning": false, "lines": [], "gold_border": day % 2 == 0})
			farm.quest_state["first_calibration"] = {"done": 12, "steps_done": ["calibrate"]}
			farm.quest_state["every_sticker_counts"] = {"done": 13, "steps_done": ["collect"], "gold_border": true}
		wall.refresh()
		again.refresh()
		_reuse(wall, again)
		var width := 0.475 if level == 7 else 0.9
		var top := 0.815 if level >= 92 else (0.13 if level == 7 else 0.575)
		_draw(wall, 10999, Vector3(-width, -2.25, -0.03), Vector3(width, top, 0.0655 if level == 99 else 0.06))
		if level >= 8:
			_draw(wall.get_node("Board") as Node3D, 10999, Vector3(-0.9, -0.575, -0.02), Vector3(0.9, 0.575, 0.02))
		if level < 99:
			_draw(wall.get_node("Plaque") as Node3D, 10999, Vector3(-0.475, -0.13, -0.02), Vector3(0.475, 0.13, 0.02))
			_click(wall, wall.get_node("Plaque") as Node3D, Vector3(0.95, 0.26, 0.04), Vector3(0, 0, 0.04))
		if level >= 92:
			_draw(wall.get_node("HalfwayPlaque") as Node3D, 10999, Vector3(-0.44, -0.1, -0.0175), Vector3(0.44, 0.1, 0.0175))
			_click(wall, wall.get_node("HalfwayPlaque") as Node3D, Vector3(0.88, 0.2, 0.035), Vector3(0, 0.715, 0.0375))
	var kinds: Dictionary[String, Mesh] = {}
	var seals: Dictionary[String, PackedVector2Array] = {}
	var rims: Dictionary[String, PackedVector2Array] = {}
	var shown := wall.shown_certificates()
	_need(shown.size() == 12 and wall.hidden_count() == 1 and (wall.get_node("More") as Label3D).text == "+1 more", "Full wall")
	for i: int in shown.size():
		var cert: Dictionary = shown[i]
		var item := wall.get_node("Certificate_" + str(cert.id)) as Node3D
		_click(wall, item, Vector3(0.32, 0.24, 0.03), Vector3((i % 4 - 1.5) * 0.4, (1 - floori(i / 4.0)) * 0.32, 0.035))
		var mesh := (item.get_node("Frame") as MeshInstance3D).mesh
		var key := str(cert.kind) + ("_gold" if cert.get("gold_border", false) else "")
		_need(item.find_children("*", "MeshInstance3D", true, false).size() == 1 and kinds.get(key, mesh) == mesh, "Mesh per kind: " + key)
		kinds[key] = mesh
		var points := _draw(item, 700, Vector3(-0.16, -0.12, -0.015), Vector3(0.16, 0.12, 0.0305))
		seals[key] = _outline(points, AABB(Vector3(0.03, -0.084, 0.029), Vector3(0.085, 0.084, 0.02)))
		rims[key] = _outline(points, AABB(Vector3(-0.17, 0.095, -0.02), Vector3(0.34, 0.04, 0.07)))
	_need(kinds.size() == 4, "Expected four combinations of rim and seal.")
	for suffix: String in ["", "_gold"]:
		_need(seals.get("audit" + suffix) != seals.get("lab_quest" + suffix), "Wax outlines match" + suffix)
	for kind: String in ["audit", "lab_quest"]:
		_need(rims.get(kind) != rims.get(kind + "_gold"), "Gold outline matches plain " + kind)
	wall.free()
	again.free()
	farm.free()
	return ", ".join(_bad)


## A bare box, even with rounded edges, lies on one side of each face's plane.
## A rim, handle or raised detail leaves vertices on both sides of some face.
func _has_relief(points: PackedVector3Array) -> bool:
	for i: int in range(0, points.size(), 3):
		var plane := Plane(points[i], points[i + 1], points[i + 2])
		var low := 0.0
		var high := 0.0
		for p: Vector3 in points:
			var distance := plane.distance_to(p)
			low = minf(low, distance)
			high = maxf(high, distance)
			if low < -0.002 and high > 0.002:
				return true
	return false


## Both loops rise above the knot. Even a rounded box has a level or higher middle.
func _parcel_bow(points: PackedVector3Array) -> void:
	var parcel := TriangleMesh.new()
	parcel.create_from_faces(points)
	var knot := parcel.intersect_ray(Vector3(0.001, 1, 0.001), Vector3.DOWN)
	for side: int in [-1, 1]:
		var bow := parcel.intersect_ray(Vector3(side * 0.032, 1, 0.001), Vector3.DOWN)
		_need(not knot.is_empty() and not bow.is_empty() and bow.position.y > knot.position.y + 0.015, "Missing bow loop %d" % side)


func test_keepsakes_and_full_shelf() -> String:
	_bad.clear()
	var shelf := KeepsakeShelf.new()
	var again := KeepsakeShelf.new()
	shelf._add_plank()
	again._add_plank()
	_reuse(shelf, again)
	_draw(shelf, 6000, Vector3(-0.8, -0.12, -0.15), Vector3(0.8, -0.07, 0.15))
	var ids: Array[String] = ["unknown"]
	for id: StringName in DataManager.get_ids(QuestEngine.TABLE, QuestEngine.KEEPSAKES):
		ids.append(String(id))
	_need(ids.size() >= 13, "Missing keepsakes in data.")
	var outlines: Array[PackedVector2Array] = []
	var cost: Dictionary[String, int] = {}
	for id: String in ids:
		shelf._add_item(id, 0)
		again._add_item(id, 0)
		_reuse(shelf, again)
		var item := shelf.get_node("Keepsake_" + id) as Node3D
		_click(shelf, item, Vector3(0.2, 0.14, 0.14), Vector3.ZERO)
		var half: Vector3 = Vector3(0.07, 0.07, 0.02) if id in ["pocket_watch", "dial_plate"] else Vector3(0.1, 0.07, 0.07)
		var low: Vector3 = -half
		var points := _draw(item, 6000, low, half)
		cost[id] = points.size()
		var hull := _outline(points)
		_need(not outlines.has(hull), "Repeated keepsake outline: " + id)
		outlines.append(hull)
		_need(hull.size() > 5 and _has_relief(points), "Bare block: " + id)
		if id == "unknown":
			_parcel_bow(points)
		var bottom := INF
		for p: Vector2 in hull:
			bottom = minf(bottom, p.y)
		_need(absf(bottom + 0.07) <= 0.003, "Off the plank: " + id)
		shelf._clear_items()
		again._clear_items()
	ids.sort_custom(func(a: String, b: String) -> bool: return cost[a] > cost[b])
	for i: int in mini(5, ids.size()):
		var x := (i - 2) * 0.3
		shelf._add_item(ids[i], x)
		var item := shelf.get_node("Keepsake_" + ids[i]) as Node3D
		_click(shelf, item, Vector3(0.2, 0.14, 0.14), Vector3(x, 0, 0))
	shelf._add_more_note(1)
	_draw(shelf, 6000, Vector3(-0.8, -0.12, -0.15), Vector3(0.8, 0.07, 0.15))
	shelf.free()
	again.free()
	return ", ".join(_bad)


## From the room's own camera, no rib of the vault stands before the keepsakes.
func test_keepsake_shelf_clear_of_the_ribs() -> String:
	var dome: Node = (load("res://scenes/dome_interior.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(dome)
	var lens: Vector3 = (dome.get_node("Camera3D") as Camera3D).global_position
	var item := dome.get_node("KeepsakeShelf") as Node3D
	var problem: String = ""
	for corner: int in 8:
		var box := AABB(Vector3(-0.8, -0.12, -0.15), Vector3(1.6, 0.19, 0.3))
		var at: Vector3 = item.global_transform * box.get_endpoint(corner)
		if at.z < -3.8:
			problem = "Sunk in the back wall at %s." % at
		for rib: float in [-4.0, -2.0, 0.0, 2.0, 4.0]:
			var seen: Vector3 = lens.lerp(at, minf((lens.z - rib) / (lens.z - at.z), 1.0))
			# The ribs' inner line is an ellipse, 6.7 m by 5.2 m.
			if absf(seen.x) > 6.7 * sqrt(1.0 - pow(minf(seen.y / 5.2, 1.0), 2.0)) - 0.05:
				problem = "Behind the rib at z %.0f: %s." % [rib, at]
	# On the wall it keeps its own place, whichever of its neighbours are up.
	var mine := Rect2(item.position.x - 0.8 * item.scale.x, item.position.y - 0.12 * item.scale.y, 1.6 * item.scale.x, 0.19 * item.scale.y)
	var cell := dome.get_node("TriplePointCell") as Node3D
	var meter := dome.get_node("HygrometerPanel") as Node3D
	if mine.intersects(Rect2(cell.position.x - 0.375, cell.position.y - 0.39, 0.75, 0.55)) \
			or mine.intersects(Rect2(meter.position.x - 0.35, meter.position.y - 0.29, 0.7, 0.58)):
		problem = "The shelf runs into the cell or the loose panel."
	dome.free()
	return problem
