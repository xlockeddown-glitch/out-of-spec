extends RefCounted
## The show ring and bunting as the walker sees them, including the two printed editions.

const Pop := preload("res://tests/test_tadah_pop.gd")
const Visit := preload("res://tests/test_hullabaloo_town.gd")
const GoatTrip := preload("res://tests/test_goat_boards.gd")
## About a tenth above what the changed pieces and the dial's dots draw (35042 triangles, or 24062 when the wall
## has no model and the flags hang low). The whole town has its own limit in test_tadah_pop.
const MOST_NEW := 38500
const MOST_NEW_LOW := 26500
const EDITIONS: Array[String] = ["", "plain", "festival"]
const PIECES: Array[String] = [
	"GoatPen/Mat", "GoatPen/Fence", "GoatPen/Prize", "Flags0", "Flags1", "Flags2", "Flags3", "FlagCords",
	"ParcelMarket/Parcels", "LampCrate/Crate", "LampTag/Board"]

# Town axes, except for the mat and fence which are measured from the center of the pen.
const LOW: Array[Vector3] = [
	Vector3(-10.94165, 1.7, -14.49402), Vector3(-10.59984, 1.71235, -14.42267),
	Vector3(-10.64844, 1.74938, -14.44646), Vector3(-10.73918, 1.71235, -14.47024),
	Vector3(-10.84604, 2.17309, -14.52591)]
const HIGH: Array[Vector3] = [
	Vector3(13.7375, 6.73704, 10.82604), Vector3(13.31458, 6.63333, 10.65221),
	Vector3(12.89166, 6.55926, 10.47839), Vector3(12.46874, 6.63333, 10.3242),
	Vector3(13.68406, 6.77956, 10.89295)]
const MARGIN_M := 0.03
## The yard pieces, each in its own axes: no bigger than the plain shapes they took the place of.
const YARD: Dictionary[String, AABB] = {
	"ParcelMarket": AABB(Vector3(-1.2, 0, -0.36), Vector3(2.4, 1.35, 0.72)),
	"LampCrate": AABB(Vector3(-0.62, 0, -0.45), Vector3(1.24, 1.0, 0.92)),
	"LampTag": AABB(Vector3(-1.87, 0, -0.07), Vector3(3.74, 2.3, 0.18))}

var _old := Pop.new()


func test_the_ring_and_each_cut_of_cloth() -> String:
	for ribs: bool in [true, false]:
		var town: HullabalooTown = _old._town() if ribs else _old._without_models(_old._town) as HullabalooTown
		var why := _visit(town, ribs)
		town.get_parent().free()
		if why != "":
			return why
	return ""


func _visit(town: HullabalooTown, ribs: bool) -> String:
	var why := _dial(town)
	if why != "":
		return why
	var cuts: Dictionary[String, Dictionary] = {}
	for edition: String in EDITIONS:
		_print(town, edition)
		why = _measure(town, ribs)
		if why != "":
			return "Edition '%s', wall %s. %s" % [edition, ribs, why]
		var flags := PackedVector3Array()
		for flag: MeshInstance3D in town.window._banners:
			flags.append_array(_old._points(flag))
		var ink := _outline(flags)
		if ink.is_empty():
			return "No flags in '%s'." % edition
		for earlier: String in cuts:
			if _alike(cuts[earlier], ink):
				return "The flags of '%s' and '%s' have the same outline." % [earlier, edition]
		cuts[edition] = ink
	return ""


func _print(town: HullabalooTown, edition: String) -> void:
	var state: Dictionary = {"knob": {"stage": "chosen", "edition": edition}} if edition != "" else {}
	town.window.refresh(state, 0.0, false)


func _measure(town: HullabalooTown, ribs: bool) -> String:
	var why := _old._solids_amiss(_old._solids(town))
	if why != "":
		return why
	if not town.find_children("*", "Clickable", true, false).is_empty():
		return "Only the hub should add picks."
	var art := PackedVector3Array()
	for path: String in PIECES:
		var piece := town.get_node_or_null(path) as MeshInstance3D
		if piece == null or not piece.visible or piece.mesh == null:
			return "Missing %s." % path
		why = _surface(piece.mesh)
		if why != "":
			return "%s. %s" % [path, why]
		# Without this the colors on the points are never drawn.
		var paint := piece.material_override as StandardMaterial3D
		if paint == null or not paint.vertex_color_use_as_albedo:
			return "%s does not show its own colors." % path
		# The window dyes the four flag batches. Everything else is drawn just as it was painted.
		var dyed := path.begins_with("Flags")
		if dyed == (paint.albedo_color == Color.WHITE):
			return "%s has the wrong dye over its colors." % path
		if paint.roughness < 1 or paint.metallic_specular > 0:
			return "%s shines, unlike the rest of the town." % path
		art.append_array(_old._points(piece))
	for dot: MeshInstance3D in _dots(town):
		art.append_array(_old._points(dot))
	var most := MOST_NEW if ribs else MOST_NEW_LOW
	if art.size() / 3 > most:
		return "The changed pieces draw %d triangles, over %d." % [art.size() / 3, most]
	if ribs:
		var whole := _triangles(town)
		if whole > Pop.TOWN_TRIANGLES:
			return "Ta-Dah draws %d triangles, over %d." % [whole, Pop.TOWN_TRIANGLES]
	why = _sizes(town, ribs)
	if why != "":
		return why
	return _signs(town, art)


## Include every copy and even hidden tiers, as in the original town count.
func _triangles(town: HullabalooTown) -> int:
	var triangles := 0
	for piece: GeometryInstance3D in town.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = _old._mesh(piece)
		if mesh == null:
			continue
		var many := (piece as MultiMeshInstance3D).multimesh.instance_count if piece is MultiMeshInstance3D else 1
		triangles += many * mesh.get_faces().size() / 3
	return triangles


## Follow directed edges across color boundaries. The other face must walk each edge backwards.
func _surface(mesh: Mesh) -> String:
	var why := _normals(mesh)
	if why != "":
		return why
	var faces := mesh.get_faces()
	if faces.is_empty():
		return "No faces."
	var edges: Dictionary[PackedVector3Array, bool] = {}
	for i: int in range(0, faces.size(), 3):
		var area := (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i])
		if not area.is_finite() or area.length_squared() < 1e-14:
			return "Flat triangle at %s." % faces[i]
		for j: int in 3:
			var edge := PackedVector3Array([faces[i + j], faces[i + (j + 1) % 3]])
			if edges.has(edge):
				return "Repeated edge at %s." % edge[0]
			edges[edge] = true
	for edge: PackedVector3Array in edges:
		if not edges.has(PackedVector3Array([edge[1], edge[0]])):
			return "Open seam at %s." % edge[0]
	return ""


func _normals(mesh: Mesh) -> String:
	if mesh == null or mesh.get_surface_count() == 0:
		return "Empty mesh."
	for i: int in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		if arrays[Mesh.ARRAY_VERTEX] == null or arrays[Mesh.ARRAY_NORMAL] == null:
			return "No points or normals."
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		if points.is_empty() or points.size() != normals.size():
			return "Found %d vertices and %d normals." % [points.size(), normals.size()]
		for n: Vector3 in normals:
			if not n.is_finite() or absf(n.length() - 1) > 0.001:
				return "Bad normal %s." % n
	return ""


func _sizes(town: HullabalooTown, ribs: bool) -> String:
	var pen := town.get_node("GoatPen") as Node3D
	if not pen.position.is_equal_approx(Vector3(9, 0, 11)) or not pen.basis.is_equal_approx(Basis.IDENTITY):
		return "The goat pen moved."
	var mat := _old._points(pen.get_node("Mat") as MeshInstance3D, pen)
	if not _fits(mat, Vector3(-2.4, 0, -2.4), Vector3(2.4, 0.08, 2.4)):
		return "The mat changed size."
	var fence := _old._points(pen.get_node("Fence") as MeshInstance3D, pen)
	fence.append_array(_old._points(pen.get_node("Prize") as MeshInstance3D, pen))
	if not _fits(fence, Vector3(-2.65, 0, -2.58607), Vector3(2.65, 0.9, 2.58607)):
		return "The fence changed size."
	for point: Vector3 in fence:
		if Vector2(point.x, point.z).length() > 2.7:
			return "A rail reaches the walker at %s." % point
	var flags := PackedVector3Array()
	for i: int in 5:
		var points := _old._points(town.get_node(PIECES[i + 3]) as MeshInstance3D)
		if ribs and not _fits(points, LOW[i], HIGH[i]):
			return "The size of %s changed." % PIECES[i + 3]
		if i < 4:
			flags.append_array(points)
	if not ribs and not _fits(flags, Vector3(-10.95165, 1.715, -10.80604), Vector3(10.42426, 2.4913, 10.80604)):
		return "The low flags changed size."
	for place: String in YARD:
		var at := town.get_node(place) as Node3D
		for child: Node in at.get_children():
			if child is MeshInstance3D:
				for p: Vector3 in _old._points(child as MeshInstance3D, at):
					if not YARD[place].grow(MARGIN_M).has_point(p):
						return "%s reaches out to %s." % [place, p]
	return ""


func _fits(points: PackedVector3Array, low: Vector3, high: Vector3) -> bool:
	if points.is_empty():
		return false
	var bounds := AABB(points[0], Vector3.ZERO)
	for p: Vector3 in points:
		bounds = bounds.expand(p)
	for axis: int in 3:
		if absf(bounds.position[axis] - low[axis]) > MARGIN_M or absf(bounds.end[axis] - high[axis]) > MARGIN_M:
			return false
		if absf(bounds.size[axis] - (high[axis] - low[axis])) > MARGIN_M:
			return false
	return true


func _dots(town: HullabalooTown) -> Array[MeshInstance3D]:
	var dots: Array[MeshInstance3D] = []
	for child: Node in town.window._labels.get_parent().get_children():
		var piece := child as MeshInstance3D
		if piece != null and piece.mesh is SphereMesh and piece.scale.x < 0.1:
			dots.append(piece)
	return dots


func _dial(town: HullabalooTown) -> String:
	var dots := _dots(town)
	if dots.size() != 7:
		return "The dial has %d dots." % dots.size()
	for i: int in dots.size():
		var dot := dots[i]
		var why := _normals(dot.mesh)
		if why != "":
			return why
		var angle := PI - lerpf(-0.75 * PI, 0.75 * PI, i / 6.0)
		var at := Vector3.BACK.rotated(Vector3.UP, angle) * 0.4 + Vector3.UP * 0.09
		if not dot.position.is_equal_approx(at) or not dot.visible:
			return "Missing dial mark at %s." % at
		var points := _old._points(dot, dot.get_parent())
		if points.is_empty():
			return "No dial mark at %s." % at
		for p: Vector3 in points:
			if absf(p.distance_to(at) - 0.0375) > 0.0002:
				return "Dial mark %d changed radius." % i
	return ""


## Paint the actual triangles on a 4 cm grid, without material or vertex colors.
func _outline(faces: PackedVector3Array) -> Dictionary[Vector2i, bool]:
	var ink: Dictionary[Vector2i, bool] = {}
	var flat := PackedVector2Array()
	var up := Vector3.UP.rotated(Vector3.RIGHT, -deg_to_rad(40))
	for p: Vector3 in faces:
		flat.append(Vector2(p.x, p.dot(up)) / 0.04)
	for i: int in range(0, flat.size(), 3):
		var a := flat[i]
		var b := flat[i + 1]
		var c := flat[i + 2]
		var low := a.min(b).min(c)
		var high := a.max(b).max(c)
		for y: int in range(ceili(low.y), floori(high.y) + 1):
			for x: int in range(ceili(low.x), floori(high.x) + 1):
				var p := Vector2(x, y)
				var ab := (b - a).cross(p - a)
				var bc := (c - b).cross(p - b)
				var ca := (a - c).cross(p - c)
				if minf(ab, minf(bc, ca)) >= 0 or maxf(ab, maxf(bc, ca)) <= 0:
					ink[Vector2i(x, y)] = true
	return ink


func _alike(first: Dictionary, second: Dictionary) -> bool:
	var both := 0
	for cell: Vector2i in first:
		if second.has(cell):
			both += 1
	return first.size() + second.size() - 2 * both < 0.1 * maxi(first.size(), second.size())


## Cast from the writing, including the dial before it is labeled and the two blank nameplates.
func _signs(town: HullabalooTown, faces: PackedVector3Array) -> String:
	var surface := TriangleMesh.new()
	surface.create_from_faces(faces)
	var dial := 0
	for label: Label3D in town.find_children("*", "Label3D", true, false):
		var at := label.transform
		var parent := label.get_parent() as Node3D
		while parent != town:
			if parent == null:
				return "Missing parent for '%s'." % label.text
			at = parent.transform * at
			parent = parent.get_parent() as Node3D
		var half := Vector2(1.15, 0.45)
		if label.get_parent() == town.window._labels:
			# Up to two digits at 22 px, including the full height of the em.
			half = Vector2(0.1, label.font_size * label.pixel_size * 0.5)
			dial += 1
		elif label == town.menders:
			half = Vector2(1.7, 0.65)
		elif label == town.musicians:
			half = Vector2(1.5, 0.68)
		elif label.name == &"PlaySign":
			half = Vector2(1.56, 0.32)
		elif label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			half = Vector2(1.25, 0.36) if label.width < 275 else Vector2(1.5, 1.12)
		elif label.font_size >= 100:
			half = Vector2(2.2, 0.7)
		if _covered(surface, at, half):
			return "The new art covers '%s' at %s." % [label.text, at.origin]
	return "" if dial == 7 else "Only %d labels on the dial." % dial


func _covered(surface: TriangleMesh, at: Transform3D, half: Vector2, billboard := false) -> bool:
	var across := ceili(half.x / 0.02)
	var high := ceili(half.y / 0.02)
	for angle: float in [35.264, 40.0]:
		var camera := Basis(Vector3.RIGHT, -deg_to_rad(angle))
		var plane := Transform3D(camera, at.origin) if billboard else at
		for i: int in across + 1:
			for j: int in high + 1:
				var p := plane * Vector3(half.x * (2.0 * i / across - 1), half.y * (2.0 * j / high - 1), 0)
				if not surface.intersect_segment(p, p + camera.z * 40).is_empty():
					return true
	return false


func test_a_return_visit_reuses_each_mesh() -> String:
	var kept: Dictionary[String, Mesh] = {}
	for ribs: bool in [true, false, true, false]:
		var town: HullabalooTown = _old._town() if ribs else _old._without_models(_old._town) as HullabalooTown
		var why := _reuse(town, ribs, kept)
		town.get_parent().free()
		if why != "":
			return why
	return ""


func _reuse(town: HullabalooTown, ribs: bool, kept: Dictionary[String, Mesh]) -> String:
	for edition: String in ["", "festival", "plain", "", "plain", "festival"]:
		_print(town, edition)
		for path: String in PIECES:
			var piece := town.get_node_or_null(path) as MeshInstance3D
			var key := path
			if path.begins_with("Flag"):
				key += str(ribs)
				if path != "FlagCords":
					key += edition
			if piece == null or piece.mesh == null:
				return "Missing %s." % key
			if kept.has(key) and kept[key] != piece.mesh:
				return "%s was built again." % key
			kept[key] = piece.mesh
	return ""


# Before the turn into hub coordinates.
const CLICKS: Dictionary[String, Vector3] = {
	"Bench": Vector3(-13, 1.6, 2.4), "Junk": Vector3(-8.25, 2.7, 10.25), "FieldHouse": Vector3(4.6, 1.2, -8.8),
	"Gantry": Vector3(0, 1.2, 0), "Goat": Vector3(9, 1.2, 11), "Homes": Vector3(-7, 1.2, -9.6),
	"FreeA": Vector3(9.4, 1.2, 23), "FreeB": Vector3(-5.5, 1.2, -26), "FreeC": Vector3(-23, 1.2, -1.5),
	"LampCrate": Vector3(-15.25, 0.52, 6), "Chime": Vector3(4.55, 1, 4.45)}
const SIZES: Dictionary[String, Vector3] = {
	"Bench": Vector3(3.4, 3.2, 1.4), "Junk": Vector3(2.8, 3.2, 1.2),
	"LampCrate": Vector3(1.3, 1.04, 0.95), "Chime": Vector3(2.36, 2, 0.9)}
const SIGNS: Dictionary[String, Vector3] = {
	"Bench": Vector3(-13, 3.7, 2.4), "Junk": Vector3(-8.25, 4.2, 10.25), "FieldHouse": Vector3(4.6, 6.1, -13),
	"Gantry": Vector3(0, 8.6, 0), "Goat": Vector3(9, 3, 11)}


func test_the_places_and_the_empty_pen() -> String:
	return await Visit.new()._on(_places)


func _places(hub: HullabalooHub, _left: Array[String]) -> String:
	var town := hub.get_node("Town") as HullabalooTown
	var before := _picks(hub)
	for edition: String in EDITIONS:
		_print(town, edition)
		if _picks(hub) != before:
			return "A click or solid moved when the edition changed."
		var why := _clicks(hub)
		if why != "":
			return why
		var faces := PackedVector3Array()
		for path: String in PIECES:
			faces.append_array(_old._points(town.get_node(path) as MeshInstance3D))
		var surface := TriangleMesh.new()
		surface.create_from_faces(faces)
		for key: String in SIGNS:
			var found := false
			for child: Node in hub.get_children():
				var label := child as Label3D
				if label != null and label.text == Hullabaloo.place(key).sign:
					var at := town.transform.affine_inverse() * label.transform
					if not at.origin.is_equal_approx(SIGNS[key]):
						return "%s sign moved." % key
					if _covered(surface, at, Vector2(2.6, 0.4), true):
						return "Something hangs over %s." % key
					found = true
			if not found:
				return "Missing sign for %s." % key
	var goat := town.get_node("GoatPen/Goat") as Node3D
	if not goat.transform.is_equal_approx(RoundKit.pose(Vector3(0, 0.08, 0), Vector3(0, -35, 0))):
		return "Asterisk moved."
	if not _in_ring(goat) or not GoatTrip.new()._start(hub) or _in_ring(goat):
		return "The ring must be occupied before Pru's errand and empty after it starts."
	return _clicks(hub, true)


func _in_ring(goat: Node3D) -> bool:
	for piece: MeshInstance3D in goat.find_children("*", "MeshInstance3D", true, false):
		if piece.is_visible_in_tree():
			for p: Vector3 in _old._points(piece, goat.get_parent()):
				if p.y > 0.93 and Vector2(p.x, p.z).length() < 2:
					return true
	return false


## The hub also owns picks outside the town. Follow every shape through the reprint.
func _picks(hub: HullabalooHub) -> Dictionary[CollisionShape3D, Dictionary]:
	var all: Dictionary[CollisionShape3D, Dictionary] = {}
	for hull: CollisionShape3D in hub.find_children("*", "CollisionShape3D", true, false):
		var body := hull.get_parent() as CollisionObject3D
		if body != null:
			all[hull] = {"at": hull.global_transform, "shape": hull.shape, "disabled": hull.disabled,
				"layer": body.collision_layer, "mask": body.collision_mask, "pickable": body.input_ray_pickable}
			if body is Clickable:
				var click := body as Clickable
				all[hull]["pick"] = {"enabled": click.enabled, "hint": click.hint, "verb": click.verb}
			if hull.shape is BoxShape3D:
				all[hull]["size"] = (hull.shape as BoxShape3D).size
			elif hull.shape is CylinderShape3D:
				var cylinder := hull.shape as CylinderShape3D
				all[hull]["size"] = Vector2(cylinder.radius, cylinder.height)
	return all


func _clicks(hub: HullabalooHub, away := false) -> String:
	if hub.place_clicks.size() != 9:
		return "Unexpected places to read."
	for key: String in CLICKS:
		var click := hub.get_node_or_null(key + "Click") as Clickable
		if click == null or not click.enabled or not click.input_ray_pickable or click.get_child_count() != 1:
			return "Missing pick for %s." % key
		var hull := click.get_child(0) as CollisionShape3D
		if hull == null or hull.disabled or not hull.shape is BoxShape3D or click.collision_layer != 8 or click.collision_mask != 0:
			return "Bad pick for %s." % key
		var yaw := PI / 4 if SIZES.has(key) or key == "FieldHouse" else 0.0
		var at := Transform3D(Basis(Vector3.UP, yaw), CLICKS[key].rotated(Vector3.UP, PI / 4))
		var size: Vector3 = SIZES.get(key, Vector3(2.6, 2.4, 2.6))
		if not (click.transform * hull.transform).is_equal_approx(at) or not (hull.shape as BoxShape3D).size.is_equal_approx(size):
			return "Pick moved or resized for %s." % key
		var verb := ""
		var hint := ""
		if key in ["LampCrate", "Chime"]:
			verb = HullabalooTown.Lamps.VERB if key == "LampCrate" else HullabalooTown.Chimes.VERB
			hint = verb
		else:
			if hub.place_clicks.get(key) != click:
				return "Wrong pick for %s." % key
			var words := Hullabaloo.place(key)
			verb = str(words.get("verb", "Read"))
			hint = PlayerText.clean(str(words.hint))
			if key == "FieldHouse":
				verb = PlayerText.clean(KnobCase.line("verb"))
				hint = PlayerText.clean(KnobCase.line("window"))
			elif key == "Goat" and away:
				hint = GoatBoards.G.line("away")
		if click.verb != verb or click.hint != hint:
			return "Wrong prompt for %s." % key
	return ""
