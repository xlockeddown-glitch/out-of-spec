extends RefCounted

const CAMERA := Vector3(0, 0.7071, 1)
const PAINT := ["Star", "Tower", "Pole", "Written", "Scrawled", "Booth", "Hats", "Bowl",
	"Rim0", "Rim1", "Rim2", "Terraces", "Shelves", "Craters"]


func _check(probe: Callable) -> String:
	var town := HullabalooTown.new()
	# These normally attach when the town builds its field house.
	town.add_child(town.window)
	town.window.add_child(town.window._pointer)
	town.window.add_child(town.window._labels)
	Footnotes.build(town)
	var result: String = probe.call(town.get_node("Footnotes"))
	town.free()
	return result


func _mesh(field: Footnotes, key: String) -> Mesh:
	return field.get_node(key + "/Paint").multimesh.mesh


func _ray(mesh: Mesh) -> TriangleMesh:
	var surface := TriangleMesh.new()
	surface.create_from_faces(mesh.get_faces())
	return surface


# Test both ends of each edge within each height band. The limits only change at the cuts.
const CUTS := [0.17, 0.43, 0.87, 1.13, 5.87, 6.13, 7.26, 8.74, 9.57, 9.83, 9.9, 11.58, 11.82]


func _inside_tower(p: Vector3, y: float) -> bool:
	var trim := absf(y - 0.3) <= 0.13 or absf(y - 1) <= 0.13 or absf(y - 6) <= 0.13 or absf(y - 9.7) <= 0.13
	var width := 1.8 if trim or absf(y - 11.7) <= 0.12 else 1.78
	var sign := absf(y - 8) <= 0.74 and absf(p.x) <= 1.77001
	if y > 9.90001 and p.x < -0.00001:
		return false
	return absf(p.x) <= width + 0.00001 and p.z >= -width - 0.00001 and p.z <= (1.80001 if sign else width + 0.00001)


func _inside_edge(a: Vector3, b: Vector3) -> bool:
	var low := a if a.y < b.y else b
	var high := b if a.y < b.y else a
	var first := low
	for y: float in CUTS:
		if y <= low.y + 0.00001 or y >= high.y - 0.00001:
			continue
		var last := low.lerp(high, (y - low.y) / (high.y - low.y))
		var mid := (first.y + y) / 2
		if not _inside_tower(first, mid) or not _inside_tower(last, mid):
			return false
		first = last
	var middle := (first.y + high.y) / 2
	return _inside_tower(first, middle) and _inside_tower(high, middle)


func test_shadow_outline_and_lettering() -> String:
	return _check(func(field: Footnotes) -> String:
		var pole := _mesh(field, "Pole").get_aabb()
		if not is_zero_approx(pole.position.y) or not is_equal_approx(pole.end.y, 1.5):
			return "The painted pole lost its measuring height."
		var tower := _mesh(field, "Tower")
		var bounds := tower.get_aabb()
		if not bounds.position.is_equal_approx(Vector3(-1.8, 0, -1.8)) or not bounds.end.is_equal_approx(Vector3(1.8, 12, 1.8)):
			return "The tower lost its base, roof or trim."
		var points := tower.get_faces()
		for i: int in range(0, points.size(), 3):
			for j: int in 3:
				if not _inside_edge(points[i + j], points[i + (j + 1) % 3]):
					return "The tower sticks out near %s." % points[i + j]
		var plaque := false
		for label: Label3D in field.find_children("*", "Label3D", true, false):
			var local: Transform3D = field.copies.Tower[0].inverse() * label.transform
			if local.origin.is_equal_approx(Vector3(0, 8, 1.81)) and local.basis.is_equal_approx(Basis.IDENTITY):
				plaque = true
		if not plaque:
			return "The tower lettering moved off its plaque."
		var wall := _ray(tower)
		for y: float in [0.6, 2.5, 3.7, 4.9, 6.57, 7.52, 8, 8.48]:
			for x: float in [-1.25, -0.6, 0, 0.6, 1.25]:
				var from := Vector3(x, y, 2.1)
				var hit := wall.intersect_segment(from, from + Vector3.FORWARD)
				if hit.is_empty() or not Vector3.BACK.is_equal_approx(hit.normal) or hit.position.z >= 1.81:
					return "The label or seal has no clear face at %s." % from
				if y >= 7.52 and not is_equal_approx(hit.position.z, 1.78):
					return "The plaque is missing or uneven at %s." % from
		return "")


# Pair directed edges and measure signed volume separately for each connected shell.
func _shells(mesh: Mesh) -> int:
	var a := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var edges := {}
	var volume := {}
	var neighbors := {}
	for i: int in range(0, indices.size(), 3):
		var p := points[indices[i]]
		var q := points[indices[i + 1]]
		var r := points[indices[i + 2]]
		var n := (r - p).cross(q - p)
		if not n.is_finite() or n.length_squared() < 1e-16:
			return 0
		volume[i] = n.dot(p)
		neighbors[i] = []
		for j: int in 3:
			var normal := normals[indices[i + j]]
			if not normal.is_finite() or normal.dot(n) <= 0:
				return 0
			var edge := [points[indices[i + j]], points[indices[i + (j + 1) % 3]]]
			if edges.has(edge):
				return 0
			edges[edge] = i
	for edge: Array in edges:
		var reverse := [edge[1], edge[0]]
		if not edges.has(reverse):
			return 0
		neighbors[edges[edge]].append(edges[reverse])
	var count := 0
	for start: int in neighbors:
		if not volume.has(start):
			continue
		var open: Array[int] = [start]
		var sum := 0.0
		while not open.is_empty():
			var at: int = open.pop_back()
			if volume.has(at):
				sum += volume[at]
				volume.erase(at)
				open.append_array(neighbors[at])
		if sum <= 0:
			return 0
		count += 1
	return count


func test_sealed_paint_and_budget() -> String:
	return _check(func(field: Footnotes) -> String:
		var triangles := 0
		for key: String in PAINT:
			if not field.copies.has(key):
				return "Missing %s." % key
		for key: String in field.copies:
			var paint: MultiMesh = field.get_node(key + "/Paint").multimesh
			triangles += MoonKit.triangles(paint.mesh) * paint.instance_count
			if key in PAINT and _shells(paint.mesh) == 0:
				return "%s has an open edge, bad number or inward face." % key
		for label: Label3D in field.find_children("*", "Label3D", true, false):
			triangles += label.text.length() * 2
		return "" if triangles < 40000 else "The field costs %d triangles." % triangles)


func test_the_same_paint_twice() -> String:
	return _check(func(field: Footnotes) -> String:
		Footnotes._painted.clear()
		return _check(func(other: Footnotes) -> String:
			if field.copies != other.copies:
				return "The field moved between builds."
			for key: String in field.copies:
				if _mesh(field, key).surface_get_arrays(0) != _mesh(other, key).surface_get_arrays(0):
					return "%s changed between builds." % key
			return ""))


func test_raised_star_and_unbroken_lip() -> String:
	return _check(func(field: Footnotes) -> String:
		var star := _mesh(field, "Star")
		if _shells(star) != 1 or star.get_aabb().size.z < 0.46:
			return "The star needs one solid relief."
		var front := _ray(star)
		for i: int in 12:
			var p := Vector3.UP * 1.5 + Vector3.UP.rotated(Vector3.BACK, i * PI / 6)
			if front.intersect_segment(p + Vector3.BACK, p + Vector3.FORWARD).is_empty() == (i % 2 == 0):
				return "The asterisk lost a tip or a notch."
		var bowl := _mesh(field, "Bowl")
		if _shells(bowl) != 1:
			return "The bowl and its rim must join."
		var surface := _ray(bowl)
		var low := INF
		var high := 0.0
		for i: int in 144:
			var p := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 144) * 4.1
			var hit := surface.intersect_segment(p + Vector3.UP, p)
			if hit.is_empty() or hit.position.y <= 0.0315:
				return "A gap in the rolled lip at %s." % p
			low = minf(low, hit.position.y)
			high = maxf(high, hit.position.y)
		if high - low < 0.12:
			return "The lip has no low crossings."
		# Every stone that lies over the lip shows its whole top.
		var stone := _mesh(field, "Trail").get_faces()
		var top := 0.0
		for v: Vector3 in stone:
			top = maxf(top, v.y)
		var into: Transform3D = field.copies.Bowl[0].inverse()
		var sides := {}
		for place: Transform3D in field.copies.Trail:
			for v: Vector3 in stone:
				var p := into * place * v
				var out := Vector2(p.x, p.z).length()
				if v.y < top - 0.001 or out < 3.2 or out > 4.7:
					continue
				sides["west" if p.x < -absf(p.z) else "south" if p.z > absf(p.x) else "other"] = true
				var hit := surface.intersect_segment(Vector3(p.x, 1, p.z), Vector3(p.x, 0, p.z))
				if not hit.is_empty() and hit.position.y > p.y - 0.005:
					return "The lip covers a trail stone at %s: %.3f m." % [p, hit.position.y]
		return "" if sides.size() == 2 and not sides.has("other") else "The trails cross the lip at %s." % [sides.keys()])


func test_quest_signs_sit_on_the_tower() -> String:
	return _check(func(field: Footnotes) -> String:
		var wall := _ray(_mesh(field, "Tower"))
		var home: Transform3D = field.copies.Tower[0].inverse()
		# The heights each choice covers: the round seal, then its own sign.
		var bands := {"paint": [Vector2(2.3, 5.1), Vector2(5.9, 7.2)], "footnote": [Vector2(2.3, 5.1), Vector2(-0.1, 1.3)]}
		for pick: String in bands:
			var parent := Node3D.new()
			var kit := MoonKit.new(HullabalooTown.CREAM)
			var labels := field.inscription(parent, kit, pick, Vector2.ZERO)
			var fronts: Array[float] = []
			for label: Label3D in labels:
				fronts.append((home * label.position).z)
			var points := kit.finish().get_faces()
			parent.free()
			if fronts.size() != 2:
				return "%s shows %d texts." % [pick, fronts.size()]
			for i: int in 2:
				var back := INF
				var front := -INF
				for v: Vector3 in points:
					var p := home * v
					if p.y > bands[pick][i].x and p.y < bands[pick][i].y:
						back = minf(back, p.z)
						front = maxf(front, p.z)
				var y: float = (bands[pick][i].x + bands[pick][i].y) / 2
				var hit := wall.intersect_segment(Vector3(0, y, 3), Vector3(0, y, 0))
				if hit.is_empty() or back > hit.position.z + 0.001:
					return "%s: a sign floats off the tower at %.2f m." % [pick, y]
				if fronts[i] < front + 0.005 or fronts[i] > front + 0.06:
					return "%s: a text is not on its sign at %.2f m." % [pick, y]
		return "")


# Everything a player can see or bump into, apart from the text.
func _picture(field: Footnotes) -> Dictionary:
	var all := {}
	for key: String in field.copies:
		var frames := []
		for hull: CollisionShape3D in field.get_node(key).find_children("*", "CollisionShape3D", false, false):
			frames.append([hull.transform, hull.shape.get_debug_mesh().get_faces()])
		all[key] = [field.copies[key], _mesh(field, key).get_faces(), frames]
	return all


func test_a_second_visit_reuses_the_paint() -> String:
	Footnotes._painted.clear()
	return _check(func(first: Footnotes) -> String:
		var kept := Footnotes._painted.duplicate()
		return _check(func(second: Footnotes) -> String:
			if kept.is_empty() or Footnotes._painted != kept:
				return "The second visit painted again."
			var before := _picture(first)
			var after := _picture(second)
			if before.keys() != after.keys():
				return "The second visit has other pieces."
			for key: String in before:
				if before[key] != after[key]:
					return "%s changed on the second visit." % key
				if kept.has(key) and _mesh(second, key) != kept[key]:
					return "%s was not reused." % key
			return ""))


func test_boards_and_clear_letters() -> String:
	return _check(func(field: Footnotes) -> String:
		var boards: Dictionary[String, TriangleMesh] = {}
		var corners: Array[int] = []
		for key: String in ["Written", "Scrawled"]:
			var mesh := _mesh(field, key)
			var a := mesh.surface_get_arrays(0)
			var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var colors: PackedColorArray = a[Mesh.ARRAY_COLOR]
			var ink := AABB()
			var found := false
			var back := INF
			var corner := INF
			for i: int in points.size():
				var p := points[i]
				if p.y < 0.46:
					continue
				back = minf(back, p.z)
				if p.z > 0.111:
					return "A board reaches through its letters."
				if p.z > 0.05 and colors[i].r < 0.15:
					ink = ink.expand(p) if found else AABB(p, Vector3.ZERO)
					found = true
				corner = minf(corner, Vector2(mesh.get_aabb().end.x - p.x, mesh.get_aabb().end.y - p.y).length())
			if back > -0.07 or ink.size.x < 1.6 or ink.size.y < 0.59 or corner < 0.02:
				return "%s lost its thickness, ink frame or cut corners." % key
			corners.append(roundi(corner * 100))
			boards[key] = _ray(mesh)
		if corners[0] == corners[1]:
			return "The two signs have the same corner cut."
		for label: Label3D in field.find_children("*", "Label3D", true, false):
			if label.text == "1200 TALL*":
				continue
			for key: String in boards:
				for place: Transform3D in field.copies[key]:
					var inverse := place.inverse()
					for x: float in [-0.84, 0, 0.84]:
						for y: float in [-0.29, 0, 0.29]:
							var p := label.position + Vector3(x, y, 0)
							if not boards[key].intersect_segment(inverse * p, inverse * (p + CAMERA * 3)).is_empty():
								return "Another board hides %s." % label.text
		return "")


func test_nine_visible_hats() -> String:
	return _check(func(field: Footnotes) -> String:
		var hut := _ray(_mesh(field, "Booth"))
		var rack := _mesh(field, "Hats")
		var hats := _ray(rack)
		var styles := {}
		for peg: CollisionShape3D in field.get_node("Hats").find_children("*", "CollisionShape3D", false, false):
			var center: Vector3 = field.copies.Hats[0].inverse() * peg.position
			var size := Vector2.ZERO
			for v: Vector3 in rack.get_faces():
				var p := v - center
				if absf(p.x) < 0.48 and absf(p.y) < 0.32:
					size = size.max(Vector2(absf(p.x), p.y))
			styles[Vector2i((size * 100).round())] = true
			for offset: Vector2 in [Vector2(-0.19, -0.12), Vector2(0.19, -0.12), Vector2(0, 0.07), Vector2(0, size.y - 0.035)]:
				var at := center + Vector3(offset.x, offset.y, 0)
				var eye := at + CAMERA * 4
				var hit := hats.intersect_segment(eye, at - CAMERA * 0.3)
				if hit.is_empty() or absf(hit.position.y - center.y) > 0.32 or not hut.intersect_segment(eye, hit.position).is_empty():
					return "A brim or crown is hidden at %s." % center
		return "" if styles.size() == 9 else "The hat shapes repeat.")


func test_level_full_terraces_with_cut_sides() -> String:
	return _check(func(field: Footnotes) -> String:
		var mesh := _mesh(field, "Terraces")
		var points := mesh.get_faces()
		var area := 0.0
		var heights := {}
		var offsets := {}
		for p: Vector3 in points:
			if p.y > 0.40001 or absf(p.x) > 1.09501 or absf(p.z) > 0.91001:
				return "A terrace grew past its old edges."
			if p.y > 0.01 and p.y < 0.35:
				heights[roundi(p.y * 100)] = true
				offsets[roundi(p.z * 100)] = true
		for i: int in range(0, points.size(), 3):
			var p := points[i]
			if p.y > 0.39999 and points[i + 1].y > 0.39999 and points[i + 2].y > 0.39999:
				area += (points[i + 2] - p).cross(points[i + 1] - p).y / 2
		if area < (2.19 - 0.036) * (1.82 - 0.036):
			return "The level terrace top shrank."
		return "" if heights.size() >= 4 and offsets.size() >= 6 else "The step has straight slab walls.")


# Before the art pass. The triples are town X, Z and yaw in degrees.
const WRITTEN := [Vector3(7, 41.5, 0), Vector3(15, 43.5, 0), Vector3(9, 44, 0), Vector3(17, 45.5, 0),
	Vector3(11, 46.5, 0), Vector3(19, 47.5, 0), Vector3(9, 49, 0), Vector3(15, 49.5, 0)]
const SCRAWLED := [Vector3(9, 41.298047, 13), Vector3(11, 41.281769, 13), Vector3(17, 43.681633, 13),
	Vector3(19, 44.3, 13), Vector3(7, 43.798047, 13), Vector3(11, 43.966131, 1.670825),
	Vector3(15, 45.681633, -2.919940), Vector3(19, 45.567060, 7.269297), Vector3(7, 46.281769, 13),
	Vector3(9, 46.466131, 1.670825), Vector3(15, 47.730142, 12.681362), Vector3(17, 47.567060, 3.836),
	Vector3(7, 48.966131, 13), Vector3(11, 49.230142, 12.681362), Vector3(17, 49.342323, 11.750832),
	Vector3(19, 49.262554, -1.077503)]


func _around(center: Vector3, radius: float, degrees: float, yaw: float, scale := 1.0) -> Transform3D:
	var at := center + Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(degrees)) * radius
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled(Vector3.ONE * scale), at)


func _original() -> Dictionary:
	var old := {}
	var center := Vector3(18.6, 0, 39.9)
	var add := func(key: String, pose: Transform3D, offset: Vector3, size: Vector3) -> void:
		if not old.has(key):
			old[key] = []
		old[key].append([pose.translated_local(offset), size])
	var tower := Transform3D(Basis(Vector3.UP, deg_to_rad(-27)), Vector3(23.5, 0, 44))
	add.call("Tower", tower, Vector3(0, 4.95, 0), Vector3(3.56, 9.9, 3.56))
	add.call("Tower", tower, Vector3(0.89, 10.95, 0), Vector3(1.78, 2.1, 3.56))
	add.call("Pole", Transform3D.IDENTITY, Vector3(19, 0.75, 36), Vector3(0.12, 1.5, 0.12))
	for angle: float in [-60, 60, 0]:
		add.call("Star", Transform3D(Basis(Vector3.BACK, deg_to_rad(angle)), Vector3(15, 1.5, 33)), Vector3.ZERO, Vector3(0.46, 3, 0.38))
	for wide: bool in [true, false]:
		var key := "Written" if wide else "Scrawled"
		for v: Vector3 in WRITTEN if wide else SCRAWLED:
			var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(v.z)), Vector3(v.x, 0, v.y))
			add.call(key, pose, Vector3.UP * 0.28, Vector3(0.14, 0.56, 0.14))
			add.call(key, pose, Vector3.UP * (0.9 if wide else 0.79), Vector3(1.94, 0.86, 0.16) if wide else Vector3(1.66, 0.64, 0.16))
	var booth := Transform3D(Basis.IDENTITY, Vector3(8, 0, 34))
	add.call("Booth", booth, Vector3(0, 1.6, -0.8), Vector3(4.4, 3.2, 0.2))
	add.call("Booth", booth, Vector3(0, 3.12, 0), Vector3(4.6, 0.24, 2.1))
	for x: float in [-2.1, 2.1]:
		add.call("Booth", booth, Vector3(x, 1.5, 0), Vector3(0.2, 3, 1.8))
	add.call("Booth", booth, Vector3(0, 0.25, 0), Vector3(3.2, 0.5, 0.72))
	for y: float in [1, 1.66, 2.32]:
		for x: float in [-1.25, 0, 1.25]:
			add.call("Hats", booth, Vector3(x, y, -0.34), Vector3(0.24, 0.32, 0.24))
	for i: int in 13:
		if i != 6:
			var a := -121 + 7.5 * i
			add.call("Terraces", _around(center, 15, a, a + 90), Vector3.UP * 0.2, Vector3(2.18, 0.4, 1.8))
	for i: int in [0, 1, 2, 3, 4, 5, 6, 9, 10, 13, 14, 15]:
		var a := 11.25 + 22.5 * i
		var h: float = [0.54, 0.71, 0.88][i % 3]
		var pose := _around(Vector3(28, 0, 32), 4.1 + 0.08 * (i % 3), a, a + 90)
		add.call("Rim%d" % (i % 3), pose, Vector3.UP * h / 2, Vector3(1.92, h, 1.14))
	for i: int in 6:
		var angle: float = [-124, -164, -60, -92, -9, 157][i]
		var scale: float = [0.82, 1.25, 0.95, 0.72, 1.2, 1.15][i]
		add.call("Crags%d" % (i % 3), _around(center, 16.2, angle, angle * 3, scale), Vector3.ZERO, Vector3.ZERO)
	return old


func test_every_original_solid() -> String:
	return _check(func(field: Footnotes) -> String:
		var old := _original()
		var rocks := HullabalooTown.model("rocks")
		for hull: CollisionShape3D in field.find_children("*", "CollisionShape3D", true, false):
			var key := String(hull.get_parent().name)
			if not old.has(key) or old[key].is_empty():
				return "Extra solid on %s." % key
			var prior: Array = old[key].pop_front()
			var pose: Transform3D = prior[0]
			var size: Vector3 = prior[1]
			var actual: Transform3D = hull.get_parent().transform * hull.transform
			if hull.disabled or pose.origin.distance_to(actual.origin) > 0.00002 or not pose.basis.is_equal_approx(actual.basis):
				return "A solid moved on %s." % key
			if key.begins_with("Crags"):
				var source: String = ["far_spire", "crag_spire", "crag_mesa"][key.to_int()]
				if not hull.shape is ConcavePolygonShape3D or hull.shape.get_faces() != rocks[source].mesh.get_faces():
					return "The crag walls changed on %s." % key
			elif key == "Hats":
				if not hull.shape is CylinderShape3D or not is_equal_approx(hull.shape.radius, size.x) or not is_equal_approx(hull.shape.height, size.y):
					return "A hat cylinder changed."
			elif not hull.shape is BoxShape3D or not hull.shape.size.is_equal_approx(size):
				return "A box changed size on %s." % key
		for key: String in old:
			if not old[key].is_empty():
				return "A solid vanished from %s." % key
		return "")


func test_raised_crater_rims_and_stepped_shelves() -> String:
	return _check(func(field: Footnotes) -> String:
		var crater := _mesh(field, "Craters")
		var a := crater.surface_get_arrays(0)
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var middle := INF
		var crest := 0.0
		for i: int in points.size():
			if points[i].y > 0 and Vector2(points[i].x, points[i].z).length() < 0.1:
				middle = minf(middle, colors[i].get_luminance())
			if points[i].y > 0.08:
				crest = maxf(crest, colors[i].get_luminance())
		if not crest > middle + 0.12:
			return "The crater lost its light rim or dark center."
		var shelf := _mesh(field, "Shelves")
		var heights := {}
		for p: Vector3 in shelf.get_faces():
			heights[roundi(p.y * 100)] = true
		if heights.size() < 12 or _shells(shelf) <= 3:
			return "The outer shelves run flat."
		if shelf.get_aabb().end.y > 1.16:
			return "The outer shelves grew taller."
		# The open front of the lowest shelf: whole blocks step down, not just chipped corners.
		var surface := _ray(shelf)
		var low := INF
		var high := 0.0
		for degree: int in range(180, 410, 2):
			var p := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(degree)) * 18.95
			var hit := surface.intersect_segment(p + Vector3.UP * 2, p)
			if not hit.is_empty():
				low = minf(low, hit.position.y)
				high = maxf(high, hit.position.y)
		return "" if low < 0.38 and high > 0.47 else "The lowest shelf has no steps: %.3f to %.3f m." % [low, high])
