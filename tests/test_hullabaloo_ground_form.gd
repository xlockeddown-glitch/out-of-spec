extends RefCounted
## Probe the triangles and retained transforms, even with the dummy renderer.

const TownTest := preload("res://tests/test_hullabaloo_town.gd")
const LandTest := preload("res://tests/test_hullabaloo_land.gd")


func _outline(mesh: Mesh) -> PackedVector2Array:
	var points := PackedVector2Array()
	for v: Vector3 in mesh.get_faces():
		points.append(Vector2(v.x, v.z))
	return Geometry2D.convex_hull(points)


func _closed(mesh: Mesh) -> bool:
	var faces := mesh.get_faces()
	var edges := {}
	for i: int in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		if not a.is_finite() or not b.is_finite() or not c.is_finite() or (c - a).cross(b - a).dot(a) <= 0:
			return false
		for edge: Array in [[a, b], [b, c], [c, a]]:
			if edges.has(edge):
				return false
			edges[edge] = true
	for edge: Array in edges:
		if not edges.has([edge[1], edge[0]]):
			return false
	return not edges.is_empty()


func test_worn_outlines() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var land: HullabalooLand = hub.get_node("Town/Land")
		var cuts := {}
		for key: String in land.crowds:
			var batch: MultiMesh = land.get_node(key).multimesh
			if batch.instance_count != land.crowds[key].size() or batch.instance_count == 0 or not _closed(batch.mesh):
				return "%s is missing, open or faces inward." % key
			cuts[_outline(batch.mesh).size()] = true
		return "" if cuts.size() >= 3 else "Fewer than three distinct outlines.")


func _rim(land: HullabalooLand, pit: Transform3D) -> String:
	var center := Vector2(pit.origin.x, pit.origin.z)
	var size := pit.basis.x.length()
	var covered := PackedByteArray()
	covered.resize(120)
	var north := 0.0
	var south := 0.0
	for key: String in land.crowds:
		var mesh: Mesh = land.get_node(key).multimesh.mesh
		for pose: Transform3D in land.crowds[key]:
			var delta := Vector2(pose.origin.x, pose.origin.z) - center
			if pose.basis.x.length() > size * 0.55 or absf(delta.length() - size) > size * 0.15:
				continue
			var low := 0.0
			var high := 0.0
			var top := 0.0
			var projected := PackedVector2Array()
			for v: Vector3 in pose * mesh.get_faces():
				var p := Vector2(v.x, v.z) - center
				var angle := delta.angle_to(p)
				low = minf(low, angle)
				high = maxf(high, angle)
				top = maxf(top, v.y - pose.origin.y)
				# Project the exposed part onto the floor along the camera ray.
				projected.append(p - Vector2.DOWN * maxf(0, v.y - pit.basis.y.length() * 0.012) / tan(deg_to_rad(35)))
			var hull := Geometry2D.convex_hull(projected)
			for j: int in range(1, hull.size()):
				if Geometry2D.get_closest_point_to_segment(Vector2.ZERO, hull[j - 1], hull[j]).length() < size * 0.63:
					return "A slab hides the floor at %s." % center
			for i: int in covered.size():
				var angle := angle_difference(delta.angle(), TAU * i / covered.size())
				if low <= angle and angle <= high:
					covered[i] = 1
			if delta.y < 0:
				north = maxf(north, top)
			else:
				south = maxf(south, top)
	if center.length() > HullabalooTown.WALK_M:
		if covered.count(1) < 90 or not covered.has(0):
			return "Rim at %s covers %d of 120 directions." % [center, covered.count(1)]
		if north <= south or south <= 0:
			return "The far rim at %s should stand higher than the near rim." % center
	return ""


func test_broken_rims() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var town: HullabalooTown = hub.get_node("Town")
		for pit: Transform3D in town.crowds["Craterlet"]:
			var problem := _rim(town.get_node("Land"), pit)
			if problem != "":
				return problem
		return "")


func _old(town: HullabalooTown) -> String:
	var samples := {
		"LandStones": [
			[0, Vector3(-34.49342, 0.003134, -16.40306), Vector3(0.514012, 0, -0.817777)],
			[57, Vector3(-14.70496, 0.029954, 58.40689), Vector3(-0.881363, 0, 0.755753)],
			[168, Vector3(52.80506, 1.503054, 7.850267), Vector3(-0.010384, 0, 0.229765)]],
		# The chime stand reserves ground, which drops the Craterlet at (3.8, -5.0): later indexes shift down by one, poses are unchanged.
		"Craterlet": [
			[6, Vector3(-34, 0, 9), Vector3(0.764048, 0, -4.333155)],
			[13, Vector3(-23.37456, 0, -20.15652), Vector3(-0.650459, 0, -0.375543)],
			[28, Vector3(-32.53591, 0, 4.412032), Vector3(-0.407947, 0, -0.071932)]]}
	for key: String in samples:
		for sample: Array in samples[key]:
			var pose: Transform3D = town.crowds[key][sample[0]]
			if pose.origin.distance_to(sample[1]) > 0.0001 or pose.basis.x.distance_to(sample[2]) > 0.0001:
				return "%s moved from %s." % [key, sample[1]]
	return ""


func test_old_and_new_poses() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var town: HullabalooTown = hub.get_node("Town")
		var problem := _old(town)
		if problem != "":
			return problem
		var other := LandTest.new()._before()
		HullabalooLand.build(other)
		var first: HullabalooLand = town.get_node("Land")
		var second: HullabalooLand = other.get_node("Land")
		var same := first.crowds == second.crowds
		other.free()
		return "" if same else "The second town has different ground pieces.")


func _rocks(town: HullabalooTown) -> Array[PackedVector2Array]:
	var rocks: Array[PackedVector2Array] = []
	var field: Footnotes = town.get_node("Footnotes")
	for key: String in ["FarMesa", "FarSpire", "Stone", "CragMesa", "CragSpire", "CragTwin", "LandStones"]:
		var outline := _outline(town.get_node(key).multimesh.mesh)
		var places: Array = town.crowds[key].duplicate()
		places.append_array(field.copies.get(key, []))
		for pose: Transform3D in places:
			var edge := PackedVector2Array()
			for point: Vector2 in outline:
				var v := pose * Vector3(point.x, 0, point.y)
				edge.append(Vector2(v.x, v.z))
			rocks.append(edge)
	return rocks


func _clear(p: Vector2, cliffs: TriangleMesh, kept: Array[Vector3]) -> bool:
	var at := Vector2(p.x, -p.y)
	if absf(p.x - HullabalooLand._channel(p.y)) < HullabalooLand._lip(p.y):
		return false
	if not HullabalooTown._is_clear(at, 0, kept):
		return false
	if at.distance_to(Geometry2D.get_closest_point_to_segment(at, Footnotes.LAUNCH, Footnotes.LANDING)) < 0.5:
		return false
	for gate: float in HullabalooTown.GATES:
		var way := Vector2.from_angle(deg_to_rad(gate))
		if at.dot(way) > 0 and at.dot(way) < 24 and absf(at.cross(way)) < 1.4:
			return false
	return cliffs.intersect_segment(Vector3(p.x, 5, p.y), Vector3(p.x, -5, p.y)).is_empty()


func _seated(town: HullabalooTown) -> String:
	var probe := LandTest.new()
	var surface := probe._ground(town)
	var rocks := _rocks(town)
	var kept := HullabalooTown._keep_off()
	var land: HullabalooLand = town.get_node("Land")
	var cliffs := TriangleMesh.new()
	var field: Footnotes = town.get_node("Footnotes")
	var terraces: PackedVector3Array = land.get_node("Sandstone").mesh.get_faces()
	for pose: Transform3D in field.copies["Shelves"]:
		terraces.append_array(pose * field.get_node("Shelves/Paint").multimesh.mesh.get_faces())
	cliffs.create_from_faces(terraces)
	for key: String in land.crowds:
		var mesh: Mesh = land.get_node(key).multimesh.mesh
		var corners := {}
		for v: Vector3 in mesh.get_faces():
			corners[v] = true
		for pose: Transform3D in land.crowds[key]:
			if not pose.is_finite() or pose.basis.determinant() <= 0:
				return "Invalid pose for %s." % key
			var points := PackedVector2Array()
			var top := -INF
			var base := PackedVector3Array()
			for v: Vector3 in corners:
				var world := pose * v
				points.append(Vector2(world.x, world.z))
				top = maxf(top, world.y - pose.origin.y)
				if v.y == mesh.get_aabb().position.y:
					base.append(world)
			var edge := Geometry2D.convex_hull(points)
			for rock: PackedVector2Array in rocks:
				if rock[0].distance_squared_to(points[0]) < 100 and not Geometry2D.intersect_polygons(edge, rock).is_empty():
					return "A slab at %s cuts into a rock." % pose.origin
			if base.size() < 3:
				return "No flat foot at %s." % pose.origin
			for i: int in base.size():
				for t: float in [0, 0.25, 0.5, 0.75]:
					var v := base[i].lerp(base[(i + 1) % base.size()], t)
					var y := probe._down(surface, Vector2(v.x, v.z))
					if not is_finite(y) or v.y > y + 0.0001 or y - v.y > mesh.get_aabb().size.y * pose.basis.y.length() * 2 / 3.0:
						return "Foot at %s is loose or buried." % v
			for i: int in edge.size() - 1:
				for p: Vector2 in [edge[i], edge[i].lerp(edge[i + 1], 0.5)]:
					if not _clear(p, cliffs, kept):
						return "A ground piece enters a reserved area at %s." % p
					var protected := p.length() <= HullabalooTown.WALK_M or p.distance_to(LandTest.PAD) <= MoonLook.CUTE_PAD_RADIUS_M + 1.5 \
						or p.distance_to(LandTest.FIELD) <= Footnotes.RADIUS_M + 1.5
					if protected and top > 0.05001:
						return "A piece rises %f m near the walk at %s." % [top, p]
	return ""


func test_feet_and_clearances() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		return _seated(hub.get_node("Town")))


func test_outer_groups_and_aprons() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var town: HullabalooTown = hub.get_node("Town")
		var land: HullabalooLand = town.get_node("Land")
		var field: Footnotes = town.get_node("Footnotes")
		var aprons := {}
		var ribs := 0
		var plates := 0
		for key: String in land.crowds:
			for pose: Transform3D in land.crowds[key]:
				var at := Vector2(pose.origin.x, pose.origin.z)
				if pose.basis.x.length() > 1.5 and pose.basis.x.length() > 3 * pose.basis.z.length():
					ribs += 1
					if not land._room(at, 1.5, []):
						return "A long rib at %s enters the quiet ground." % at
				if pose.basis.z.length() > 0.6 and pose.basis.y.length() < 0.28 and at.length() > 40:
					plates += 1
				for kind: String in ["FarMesa", "FarSpire"]:
					for rock: Transform3D in town.crowds[kind] + field.copies[kind]:
						var p := Vector2(rock.origin.x, rock.origin.z)
						if p.y > -10 and at.distance_to(p) < 1.8 * rock.basis.y.length():
							aprons[p] = true
		if aprons.size() < 20:
			return "Too few free rocks have rubble at their feet."
		return "" if ribs >= 3 and plates >= 6 else "Missing long ribs or cracked earth.")


func _middles(mesh: Mesh) -> Dictionary[Vector3, bool]:
	var middles: Dictionary[Vector3, bool] = {}
	var points := mesh.get_faces()
	for i: int in range(0, points.size(), 3):
		middles[((points[i] + points[i + 1] + points[i + 2]) / 3.0).snappedf(0.0001)] = true
	return middles


# Mars is drawn without its far half: the camera must still see all of the near one.
func test_mars_keeps_the_side_the_camera_sees() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var mars: MeshInstance3D = hub.get_node("Town/Mars")
		var whole := SphereMesh.new()
		whole.radius = 0.5
		whole.height = 1.0
		whole.radial_segments = 64
		whole.rings = 32
		var kept := _middles(mars.mesh)
		var toward: Vector3 = (mars.global_basis.inverse() * (hub.get("camera") as Camera3D).global_basis.z).normalized()
		var seen: int = 0
		for middle: Vector3 in _middles(whole):
			if middle.normalized().dot(toward) > 0.02:
				seen += 1
				if not kept.has(middle):
					return "Mars has a hole at %s." % middle
		return "" if seen > 1500 else "Only %d faces looked at." % seen)
