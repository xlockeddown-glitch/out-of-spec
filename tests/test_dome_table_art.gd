extends RefCounted
## Measure the triangles in each stand's own axes. The bench has its own model in the dome.

var _problems: Array[String] = []


func _need(ok: bool, what: String) -> void:
	if not ok:
		_problems.append(what)


func _mount(node: Node3D, twin: Node3D) -> void:
	_problems.clear()
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(node)
	root.add_child(twin)


func _faces(home: Node3D, item: Node3D) -> PackedVector3Array:
	var nodes: Array[Node] = item.find_children("*", "MeshInstance3D", true, false)
	if item is MeshInstance3D:
		nodes.append(item)
	var faces := PackedVector3Array()
	var local := home.global_transform.affine_inverse()
	for piece: MeshInstance3D in nodes:
		if piece.is_visible_in_tree() and piece.layers and piece.mesh != null:
			faces.append_array((local * piece.global_transform) * piece.mesh.get_faces())
	return faces


func _bounds(points: PackedVector3Array) -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for point: Vector3 in points:
		box = box.expand(point)
	return box


func _size(home: Node3D, item: Node3D, was: AABB, feet: int = 0) -> void:
	var faces := _faces(home, item)
	if faces.is_empty():
		_problems.append("Nothing drawn at " + str(item.name))
		return
	var box := _bounds(faces)
	_need(was.grow(0.02).encloses(box), "%s outside its old space at %s" % [item.name, box])
	var change := (box.size - was.size).abs()
	_need(change[change.max_axis_index()] <= 0.02, "%s changed size to %s" % [item.name, box.size])
	if feet == 0:
		return
	var footprints: Array[Vector3] = []
	for p: Vector3 in faces:
		if p.y > 0.005:
			continue
		var separate := true
		for foot: Vector3 in footprints:
			if foot.distance_to(p) < 0.11:
				separate = false
		if separate:
			footprints.append(p)
	_need(box.position.y >= 0 and footprints.size() == feet, "%s feet at %s" % [item.name, footprints])


func _drawing(home: Node3D, twin: Node3D, limit: int, glass: bool = false) -> void:
	var paints: Dictionary[Material, bool] = {}
	var total := 0
	var drawn := 0
	var clear := false
	for part: MeshInstance3D in home.find_children("*", "MeshInstance3D", true, false):
		var other := twin.find_child(part.name, true, false) as MeshInstance3D
		var mesh := part.mesh
		var tag := str(part.name)
		if mesh == null or mesh.get_surface_count() == 0 or mesh.get_faces().is_empty():
			_problems.append("Empty mesh on " + tag)
			continue
		_need(other != null and mesh == other.mesh, "Uncached mesh on " + tag)
		_need(part.layers != 0, "No drawing layer on " + tag)
		var count := mesh.get_faces().size() / 3
		total += count
		if part.is_visible_in_tree():
			drawn += count
		for i: int in mesh.get_surface_count():
			var data: Array = mesh.surface_get_arrays(i)
			var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
			_need(not points.is_empty() and normals.size() == points.size(), "Missing vertices or normals on " + tag)
			for normal: Vector3 in normals:
				if not normal.is_finite() or absf(normal.length() - 1.0) > 0.001:
					_problems.append("Bad normal on " + tag)
					break
			var paint := part.get_active_material(i) as StandardMaterial3D
			_need(paint != null and paint.vertex_color_use_as_albedo, "Missing vertex paint on " + tag)
			if paint == null:
				continue
			paints[paint] = true
			if paint.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				clear = true
				var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
				_need(i == 1 and paint.render_priority > part.get_active_material(0).render_priority, "Glass order on " + tag)
				for color: Color in colors:
					if color.a <= 0 or color.a >= 1:
						_problems.append("Bad glass alpha on " + tag)
						break
	_need(clear == glass and paints.size() <= (4 if glass else 3), "Wrong finishes on " + str(home.name))
	# Count the form and case together too, even though they take turns.
	_need(total <= limit and drawn <= limit and (drawn > 0) == home.is_visible_in_tree(),
		"%s draws %d of %d triangles, limit %d" % [home.name, drawn, total, limit])


func _rests(home: Node3D, support: Node3D, item: Node3D) -> void:
	var faces := _faces(home, item)
	var top := _faces(home, support)
	if faces.is_empty() or top.is_empty():
		_problems.append("Missing support or item at " + str(item.name))
		return
	var surface := TriangleMesh.new()
	surface.create_from_faces(top)
	var box := _bounds(faces)
	var feet: Array[Vector3] = [Vector3(box.get_center().x, box.position.y, box.get_center().z)]
	for p: Vector3 in faces:
		if p.y < box.position.y + 0.001 and not feet.has(p):
			feet.append(p)
	for foot: Vector3 in feet:
		var hit: Dictionary = surface.intersect_ray(foot + Vector3.UP * 2, Vector3.DOWN)
		var gap: float = INF if hit.is_empty() else foot.y - (hit.position as Vector3).y
		if gap >= 0.005 or gap < -0.02:
			_problems.append("%s misses %s by %.5f m at %s" % [item.name, support.name, gap, foot])
			break


func _label(home: Node3D, label: Label3D, at: Vector3) -> void:
	_need(home.to_local(label.global_position).is_equal_approx(at), "Moved label on " + str(home.name))
	var points := _faces(home, home)
	for i: int in range(0, points.size(), 3):
		var a := points[i]
		var b := points[i + 1]
		var c := points[i + 2]
		if maxf(a.y, maxf(b.y, c.y)) < at.y - 0.025 or minf(a.y, minf(b.y, c.y)) > at.y + 0.025:
			continue
		if maxf(a.z, maxf(b.z, c.z)) >= at.z:
			_problems.append("In front of " + label.text)
			break


func _click(owner: Node3D, click: Clickable, size: Vector3, at: Vector3, enabled: bool, layer: int) -> void:
	_need(click.enabled == enabled and click.collision_layer == layer and click.collision_mask == 0, "Wrong layer on " + str(click.name))
	var shape := click.get_child(0) as CollisionShape3D
	_need(click.get_parent() == owner and click.get_child_count() == 1 and click.transform == Transform3D.IDENTITY and shape != null
		and shape.transform.is_equal_approx(Transform3D(Basis.IDENTITY, at)) and shape.shape is BoxShape3D
		and (shape.shape as BoxShape3D).size.is_equal_approx(size), "Changed target on " + str(click.name))


func test_dial_clears_grille_knob_and_lamp() -> String:
	var dial := RoundKit.new()
	var neighbors := RoundKit.new()
	DomeTableArt._dial(dial)
	DomeTableArt._grille(neighbors)
	DomeTableArt._controls(neighbors)
	var points := dial.mesh().get_faces()
	var center := _bounds(points).get_center()
	var hub := Vector2(center.x, center.y)
	var radius := 0.0
	for p: Vector3 in points:
		radius = maxf(radius, hub.distance_to(Vector2(p.x, p.y)))
	var faces := neighbors.mesh().get_faces()
	for i: int in range(0, faces.size(), 3):
		for j: int in 3:
			var a := faces[i + j]
			var b := faces[i + (j + 1) % 3]
			var near := Geometry2D.get_closest_point_to_segment(hub, Vector2(a.x, a.y), Vector2(b.x, b.y))
			if hub.distance_to(near) < radius + 0.003:
				return "Too little space around the radio dial at %s" % near
	return ""


func test_radio_and_tripod() -> String:
	var state := GameState.chet_state
	var quests := GameState.quest_state
	GameState.chet_state = ChetCase.clean()
	GameState.quest_state = {}
	var radio := ChetRadio.new()
	var twin := ChetRadio.new()
	_mount(radio, twin)
	for step: String in ["", "heard", "done"]:
		GameState.chet_state.heard = step != ""
		GameState.chet_state.done = 3 if step == "done" else -1
		radio.refresh()
		_need(radio.visible == (step != ""), "Radio at " + step)
		_click(radio, radio.click, Vector3(0.5, 0.8, 0.4), Vector3(0, 0.4, 0), step != "", 8 if step != "" else 0)
		_drawing(radio, twin, 5000)
		if step != "":
			_size(radio, radio, AABB(Vector3(-0.25, 0, -0.2), Vector3(0.5, 1.05, 0.4)), 3)
			_rests(radio, radio.get_node("Tripod"), radio.get_node("Radio"))
			_label(radio, radio._title, Vector3(0, 1.16, 0))
	radio.free()
	twin.free()
	GameState.chet_state = state
	GameState.quest_state = quests
	return "\n".join(_problems)


func test_every_combination_of_old_standards() -> String:
	var held := GameState.walk_collectibles
	var state := GameState.old_std_state
	GameState.walk_collectibles = {}
	GameState.old_std_state = OldStandards.clean()
	var stand := OldStandardsStand.new()
	var twin := OldStandardsStand.new()
	_mount(stand, twin)
	_need(not stand.visible, "Stand before the find")
	_click(stand, stand.click, Vector3(0.8, 0.75, 0.5), Vector3(0, 0.375, 0), false, 0)
	_drawing(stand, twin, 4500, true)
	GameState.old_std_state.heard = true
	var sizes: Dictionary[String, AABB] = {
		"mass": AABB(Vector3(-0.295, 0.52, -0.075), Vector3(0.15, 0.16, 0.15)),
		"block": AABB(Vector3(-0.06, 0.52, -0.03), Vector3(0.16, 0.08, 0.06)),
		"thermometer": AABB(Vector3(0.235, 0.525, -0.17), Vector3(0.03, 0.03, 0.34)),
	}
	var ids: Array[String] = ["old_standard_mass", "old_standard_gauge_block", "old_standard_thermometer"]
	for mask: int in 8:
		for i: int in ids.size():
			GameState.walk_collectibles[ids[i]] = (mask >> i) & 1
		stand.refresh()
		_need(stand.visible, "Stand hidden after the story started")
		_click(stand, stand.click, Vector3(0.8, 0.75, 0.5), Vector3(0, 0.375, 0), true, 8)
		_drawing(stand, twin, 4500, true)
		_size(stand, stand, AABB(Vector3(-0.4, 0, -0.25), Vector3(0.8, 0.68, 0.5)), 4)
		_label(stand, stand._title, Vector3(0, 0.86, 0))
		for item: String in OldStandards.ITEMS:
			var piece: MeshInstance3D = stand._shapes[item]
			var rest := stand.get_node(item.capitalize() + "Rest") as Node3D
			_need(not _faces(stand, rest).is_empty(), "Missing rest for " + item)
			_rests(stand, stand.get_node("Table"), rest)
			_need(piece.is_visible_in_tree() == OldStandards.holds(GameState, item), "Wrong find at %s, mask %d" % [item, mask])
			if piece.visible:
				_size(stand, piece, sizes[item])
				_rests(stand, rest, piece)
	stand.free()
	twin.free()
	GameState.walk_collectibles = held
	GameState.old_std_state = state
	return "\n".join(_problems)


func test_tray_and_mug_from_draft_to_night_bench() -> String:
	var state := GameState.transfer_state
	GameState.transfer_state = {}
	var spot := TransferSpot.new()
	var twin := TransferSpot.new()
	_mount(spot, twin)
	var bench := MeshInstance3D.new()
	bench.mesh = DomePropArt.mesh("calibration_bench")
	bench.position = Vector3(3, 0, 0)
	bench.rotation.y = PI
	spot.add_child(bench)
	var tree := Engine.get_main_loop() as SceneTree
	var rest := Vector3(2.8, 0.942, 0.58)
	_need(spot._tray.position.is_equal_approx(Vector3(1.68, 0, 0.58)), "Moved tray")
	for stage: String in ["", "draft", "signed", "case", "certified", "arrived", "resident", "tonight", ""]:
		GameState.transfer_state = {} if stage == "" else TransferCase.begin()
		if stage != "":
			GameState.transfer_state.stage = "resident" if stage == "tonight" else stage
		if stage == "tonight":
			GameState.transfer_state.tonight = GameState.HYGROMETER_ID
		var before := tree.get_processed_tweens()
		spot.refresh()
		var form: bool = stage in ["draft", "signed"]
		var luggage: bool = stage in ["case", "certified", "tonight"]
		var here: bool = stage in ["arrived", "resident", "tonight"]
		var tray_on: bool = stage != "" and stage != "arrived"
		var mug_on: bool = stage in ["resident", "tonight"]
		_need(spot._tray.visible == (stage != "") and spot._form.visible == form and spot._case.visible == luggage
			and spot.mug.visible == here and spot._title.visible == (stage != "arrived"), "Wrong display at " + stage)
		_click(spot._tray, spot.tray_click, Vector3(0.56, 0.95, 0.42), Vector3(0, 0.475, 0), tray_on, 8 if tray_on else 0)
		_click(spot.mug, spot._mug_click, Vector3(0.16, 0.14, 0.14), Vector3.ZERO, mug_on, 8 if mug_on else 0)
		if here or spot.odalys != null:
			_need(spot.odalys.position.is_equal_approx(Vector3(1.4, 0, -0.15)) and is_equal_approx(spot.odalys.rotation.y, -2.0),
				"Moved Odalys")
			_click(spot.odalys, spot.odalys_click, Vector3(0.7, 1.9, 0.6), Vector3(0, 0.95, 0), here, 8 if here else 0)
		_drawing(spot._tray, twin._tray, 5000)
		_drawing(spot.mug, twin.mug, 800)
		if stage == "":
			continue
		var height := 0.84 if luggage else 0.743 if form else 0.72
		_size(spot._tray, spot._tray, AABB(Vector3(-0.28, 0, -0.21), Vector3(0.56, height, 0.42)), 4)
		_label(spot._tray, spot._title, Vector3(0, 0.98, 0))
		if form:
			_size(spot._tray, spot._form, AABB(Vector3(-0.15, 0.7225, -0.18), Vector3(0.3, 0.0205, 0.36)))
		if luggage:
			_size(spot._tray, spot._case, AABB(Vector3(-0.215, 0.72, -0.115), Vector3(0.43, 0.12, 0.24)))
		if form or luggage:
			_rests(spot._tray, spot._tray.get_node("Stand"), spot._form if form else spot._case)
		if stage == "arrived":
			var lift := Vector3(-0.35, 0.4, -0.1)
			_need(spot.mug.position.is_equal_approx(rest + lift), "Wrong starting height")
			for tween: Tween in tree.get_processed_tweens():
				if not before.has(tween):
					tween.custom_step(1.75)
					_need(spot.mug.position.is_equal_approx(rest + lift * 0.5), "Wrong put-down timing")
					tween.custom_step(0.56)
		if here:
			_need(spot.mug.position.is_equal_approx(rest), "Wrong mug rest at " + stage)
			_size(spot.mug, spot.mug, AABB(Vector3(-0.05, -0.05, -0.05), Vector3(0.1275, 0.104, 0.1)))
			_rests(spot, bench, spot.mug)
	spot.free()
	twin.free()
	GameState.transfer_state = state
	return "\n".join(_problems)


func test_cradle_clears_glass_at_both_ends_of_the_cone() -> String:
	var kit := RoundKit.new()
	DomeTableArt._bulb(kit)
	for y: float in [-0.064, -0.081]:
		var glass := 0.0
		var cup := INF
		for p: Vector3 in kit._points[RoundKit.GLASS]:
			if is_equal_approx(p.y, y):
				glass = maxf(glass, Vector2(p.x, p.z).length())
		for p: Vector3 in kit._points[RoundKit.MATTE]:
			var radius := Vector2(p.x, p.z).length()
			if is_equal_approx(p.y, y) and radius > 0.014:  # Skip the central well.
				cup = minf(cup, radius)
		if glass == 0.0 or cup == INF or cup - glass < 0.003 - 0.000001:
			return "Cradle radius %.5f too close to glass radius %.5f at %.3f" % [cup, glass, y]
	return ""


func test_glass_cell_on_its_plank() -> String:
	var owned := GameState.prestige_cell_owned
	GameState.prestige_cell_owned = false
	var cell := TriplePointCell.new()
	var twin := TriplePointCell.new()
	_mount(cell, twin)
	for shown: bool in [false, true, false]:
		GameState.prestige_cell_owned = shown
		cell.refresh()
		_need(cell.is_shown() == shown, "Wrong ownership on cell")
		_click(cell, cell._click, Vector3(0.12, 0.2, 0.12), Vector3.ZERO, shown, 8)
		_drawing(cell, twin, 3000, true)
		if shown:
			_size(cell, cell, AABB(Vector3(-0.25, -0.26, -0.15), Vector3(0.5, 0.36, 0.3)))
			_size(cell, cell.get_node("Cell"), AABB(Vector3(-0.06, -0.1, -0.06), Vector3(0.12, 0.2, 0.12)))
			_size(cell, cell.get_node("Plank"), AABB(Vector3(-0.25, -0.15, -0.15), Vector3(0.5, 0.05, 0.3)))
			_size(cell, cell.get_node("Plaque"), AABB(Vector3(-0.24, -0.26, 0.11), Vector3(0.48, 0.11, 0.02)))
			_rests(cell, cell.get_node("Plank"), cell.get_node("Cell"))
			_label(cell, cell.get_node("PlaqueText"), Vector3(0, -0.205, 0.135))
			# Measured from the font: the label builds its own mesh only when a frame is drawn.
			var text := cell.get_node("PlaqueText") as Label3D
			var font: Font = text.font if text.font != null else ThemeDB.fallback_font
			var words: Vector2 = font.get_multiline_string_size(text.text, HORIZONTAL_ALIGNMENT_CENTER, -1, text.font_size) * text.pixel_size
			words.y += text.line_spacing * text.pixel_size
			_need(words.x > 0.2 and words.x < TriplePointCell.PLAQUE_SIZE.x - 0.04 and words.y < TriplePointCell.PLAQUE_SIZE.y, "The words run off the plate: %s" % words)
	cell.free()
	twin.free()
	GameState.prestige_cell_owned = owned
	return "\n".join(_problems)


## From the room's own camera, no rib of the vault stands before the glass cell or its plate.
func test_glass_cell_clear_of_the_ribs() -> String:
	var dome: Node = (load("res://scenes/dome_interior.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(dome)
	var lens: Vector3 = (dome.get_node("Camera3D") as Camera3D).global_position
	var item := dome.get_node("TriplePointCell") as Node3D
	var problem: String = ""
	for corner: int in 8:
		var box := AABB(Vector3(-0.25, -0.26, -0.15), Vector3(0.5, 0.36, 0.3))
		var at: Vector3 = item.global_transform * box.get_endpoint(corner)
		if at.z < -3.8:
			problem = "Sunk in the back wall at %s." % at
		for rib: float in [-4.0, -2.0, 0.0, 2.0, 4.0]:
			var seen: Vector3 = lens.lerp(at, minf((lens.z - rib) / (lens.z - at.z), 1.0))
			# The ribs' inner line is an ellipse, 6.7 m by 5.2 m.
			if absf(seen.x) > 6.7 * sqrt(1.0 - pow(minf(seen.y / 5.2, 1.0), 2.0)) - 0.05:
				problem = "Behind the rib at z %.0f: %s." % [rib, at]
	dome.free()
	return problem
