extends RefCounted
## Work in model units. The cut stones face +Z and stand on their bottom edges.

const MODELS := "res://assets/voxels_cute/%s.glb"
const PARTS := {
	"smith_forge": ["Needle", "Bellows", "BellowsLeather", "Coals"],
	"smith_anvil": ["Hammer"],
	"hardness_tester": ["Needle", "Lever", "Handwheel", "ScrewTable"],
}
const POINTS := {"Coals": "coal_bed", "Needle": "dial_center", "ScrewTable": "table_top"}
const TOOLS := ["smith_pickaxe", "smith_hoe", "smith_watering_can", "smith_lantern"]
const CLAW_ANGLES := [70, 110, -77, -103]
const TIP := 32  # Hundredths of a stone unit from the center.


func _layout() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/smith_models.json"))


func _point(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


func test_moving_parts() -> String:
	var layout := _layout()
	for model: String in PARTS:
		var scene := load(MODELS % model) as PackedScene
		if scene == null:
			return "Missing %s." % model
		var root := scene.instantiate()
		for part: String in PARTS[model]:
			var node := root.find_child(part, true, false) as MeshInstance3D
			if node == null or node.mesh == null or node.position.is_zero_approx():
				root.free()
				return "Check %s and its pivot on %s." % [part, model]
			if POINTS.has(part) and not node.position.is_equal_approx(_point(layout[model][POINTS[part]])):
				root.free()
				return "%s no longer matches %s on %s." % [POINTS[part], part, model]
		root.free()
	return ""


func test_emission() -> String:
	for model: String in ["smith_forge", "smith_lantern"]:
		var root := (load(MODELS % model) as PackedScene).instantiate()
		var part := "Coals" if model == "smith_forge" else "body"
		var node := root.find_child(part, true, false) as MeshInstance3D
		if node == null or node.mesh == null:
			root.free()
			return "Missing %s on %s." % [part, model]
		var strength := 2.1 if part == "Coals" else 1.0
		var glowing := false
		for i: int in node.mesh.get_surface_count():
			var look := node.mesh.surface_get_material(i) as BaseMaterial3D
			if look == null or not look.emission_enabled or look.emission_texture == null:
				continue
			if not look.emission.is_equal_approx(Color.WHITE) or not is_equal_approx(look.emission_energy_multiplier, strength):
				continue
			if model == "smith_lantern":
				# Only the glass runs from the foot to the underside of the cap.
				var vertices: PackedVector3Array = node.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
				var bounds := AABB(vertices[0], Vector3.ZERO)
				for p: Vector3 in vertices:
					bounds = bounds.expand(p)
				if absf(bounds.position.y - 0.58) > 0.01 or absf(bounds.end.y - 2.22) > 0.01:
					continue
			glowing = true
			break
		root.free()
		if not glowing:
			return "Check the glow texture and strength on %s." % model
	return ""


# Back and front intersections along Z. Ignore the cup behind the claws.
func _depth(faces: PackedVector3Array, xy: Vector2, floor_z: float = -INF) -> Vector2:
	var span := Vector2(INF, -INF)
	var origin := Vector3(xy.x, xy.y, 6.0)
	for i: int in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(origin, Vector3.FORWARD, faces[i], faces[i + 1], faces[i + 2])
		if hit != null and hit.z > floor_z:
			span.x = minf(span.x, hit.z)
			span.y = maxf(span.y, hit.z)
	return span


func test_bellows_seams() -> String:
	var root := (load(MODELS % "smith_forge") as PackedScene).instantiate()
	var board := root.find_child("Bellows", true, false) as MeshInstance3D
	var folds := root.find_child("BellowsLeather", true, false) as MeshInstance3D
	var base := root.find_child("body", true, false) as MeshInstance3D
	var motion: Dictionary = _layout().smith_forge.bellows
	var h: float = motion.open_half_angle
	if board == null or folds == null or not folds.position.is_equal_approx(board.position):
		root.free()
		return "The leather and board must share the nozzle hinge."
	var stroke: float = motion.stroke_radians
	if not is_equal_approx(folds.rotation.z, motion.open_mid_angle) or stroke <= 0.0 or stroke >= 2.0 * h:
		root.free()
		return "Check the opening angle and stroke of the bellows."
	var leather: PackedVector3Array = folds.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var lower := base.transform * base.mesh.get_faces()
	var upper := board.mesh.get_faces()
	var hinge := board.position
	root.free()
	for a: float in [0.0, stroke * 0.5, stroke]:
		var b := h - a / 2.0
		var scale := Vector3(cos(b) / cos(h), sin(b) / sin(h), 1.0)
		var turn := Basis(Vector3.BACK, motion.open_mid_angle + a / 2.0)
		var top := Transform3D(Basis(Vector3.BACK, a), hinge) * upper
		# Check both seams at the wide end and along the sides of the boards.
		var seams := Vector2i.ZERO
		for p: Vector3 in leather:
			if p.x > -1.0 or absf(absf(p.y) + p.x * tan(h)) > 0.001:
				continue
			var q := hinge + turn * (p * scale)
			var wood := top if p.y > 0.0 else lower
			seams += Vector2i.RIGHT if p.y > 0.0 else Vector2i.DOWN
			var depth := _depth(wood, Vector2(q.x, q.y))
			if q.z < depth.x or q.z > depth.y:
				return "Leather left a board at %.2f radians." % a
		if seams.x == 0 or seams.y == 0:
			return "Missing a leather seam."
	return ""


func test_stones_fit_the_settings() -> String:
	var layout := _layout()
	var ids: Array = Gems.data().gems.keys()
	if ids.size() != 14:
		return "Expected fourteen cut stones."
	var stones: Dictionary[String, PackedVector3Array] = {}
	var widest := 0.0
	for id: String in ids:
		var scene := load(MODELS % ("gem_cut_" + id)) as PackedScene
		if scene == null:
			return "Missing cut stone for %s." % id
		var root := scene.instantiate()
		var body := root.find_child("body", true, false) as MeshInstance3D
		if body == null or not body.get_aabb().has_volume():
			root.free()
			return "Check the cut stone for %s." % id
		var center := body.get_aabb().get_center()
		stones[id] = Transform3D(Basis.IDENTITY, -center) * body.mesh.get_faces()
		for p: Vector3 in stones[id]:
			widest = maxf(widest, Vector2(p.x, p.y).length())
		root.free()
	for tool: String in TOOLS:
		var scene := load(MODELS % tool) as PackedScene
		if scene == null or not layout.has(tool):
			return "Missing model or settings for %s." % tool
		var root := scene.instantiate()
		var body := root.find_child("body", true, false) as MeshInstance3D
		var bounds: AABB = body.transform * body.get_aabb() if body != null else AABB()
		var spec: Dictionary = layout[tool]
		var at := _point(spec.setting)
		if not bounds.has_point(at) or not bounds.has_point(_point(spec.grip)) or spec.stone_scale <= 0:
			root.free()
			return "Check the setting and grip on %s." % tool
		var faces := body.transform * body.mesh.get_faces()
		root.free()
		# Read the inner edge of the flat brass lip, including room for step-cut corners.
		var radius := INF
		for p: Vector3 in faces:
			if absf(p.z - at.z - 0.014 * spec.stone_scale) < 0.001:
				radius = minf(radius, Vector2(p.x - at.x, p.y - at.y).length())
		if absf(2.0 * radius - spec.setting_width) > 0.002 or widest * spec.stone_scale > radius:
			return "Check the measured opening on %s." % tool
		var problem := _check_claws(tool, faces, at, spec.stone_scale, stones)
		if not problem.is_empty():
			return problem
	return ""


func _check_claws(tool: String, faces: PackedVector3Array, at: Vector3, scale: float, stones: Dictionary) -> String:
	for angle: int in CLAW_ANGLES:
		var direction := Vector2.from_angle(deg_to_rad(angle))
		# Trace each hook from its turned-down tip out past the stone's edge.
		for step: int in range(TIP, 57, 2):
			var xy := direction * (step * 0.01)
			var probe := Vector2(at.x, at.y) + xy * scale
			var claw := _depth(faces, probe, at.z + 0.025)
			if claw.y == -INF:
				return "Missing or short claw at %d degrees on %s." % [angle, tool]
			for id: String in stones:
				var crown := _depth(stones[id], xy).y
				if crown == -INF and step > TIP:
					continue
				var z: float = at.z + crown * scale
				if claw.y < z + 0.01 or (step == TIP and claw.x > z):
					return "Claw at %d degrees on %s misses the crown of %s." % [angle, tool, id]
	return ""
