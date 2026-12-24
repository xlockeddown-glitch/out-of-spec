extends RefCounted
## Probe the rendered triangles in town-local XZ, independently of the flat collision slab.

const TownTest := preload("res://tests/test_hullabaloo_town.gd")
const FieldTest := preload("res://tests/test_footnotes.gd")
const FIELD := Vector2(Footnotes.MIDDLE.x, -Footnotes.MIDDLE.y)
const PAD := Vector2(HullabalooHub.PAD_AT.x, -HullabalooHub.PAD_AT.y)


func _ground(town: HullabalooTown) -> TriangleMesh:
	var ground: MeshInstance3D = town.get_node("Ground")
	var surface := TriangleMesh.new()
	surface.create_from_faces(ground.transform * ground.mesh.get_faces())
	return surface


func _down(surface: TriangleMesh, p: Vector2) -> float:
	var hit := surface.intersect_segment(Vector3(p.x, 5, p.y), Vector3(p.x, -5, p.y))
	return INF if hit.is_empty() else hit["position"].y


func _distance(p: Vector2) -> float:
	return minf(p.length() - HullabalooTown.WALK_M, minf(p.distance_to(FIELD) - Footnotes.RADIUS_M,
		p.distance_to(PAD) - MoonLook.CUTE_PAD_RADIUS_M))


func test_level_walk_and_apron() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var surface := _ground(hub.get_node("Town"))
		var outline := _outline()
		for x: int in range(-68, 83):
			for z: int in range(-68, 119):
				var p := Vector2(x, z) * 0.5
				# The old disc also stops at z = -32, a hair inside the apron's northern tip.
				if not Geometry2D.is_point_in_polygon(p, outline):
					continue
				if _distance(p) <= 1.5 and absf(_down(surface, p)) > 0.001:
					return "The level ground moved at %s." % p
		return "")


# Reconstruct the old outline from its 96 corners. Beyond the northern rim the camera sees Mars.
func _outline() -> PackedVector2Array:
	var points := PackedVector2Array()
	for i: int in 96:
		var p: Vector2 = HullabalooTown.GROUND_AT + Vector2.from_angle(i * TAU / 96) * HullabalooTown.GROUND_M
		p.x *= 1 + 0.4 * clampf(p.y / 16, 0, 1)
		p.y += 0.3 * maxf(0, p.y - HullabalooTown.GROUND_AT.y)
		points.append(p)
	return points


func test_camera_corners_and_unbroken_ground() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var surface := _ground(hub.get_node("Town"))
		var outline := _outline()
		var half := hub.camera.size / 2
		var reach := half / sin(deg_to_rad(-hub.camera.pitch_deg))
		for aspect: float in [16.0 / 9, 21.0 / 9]:
			var corner := Vector2(half * aspect, reach)
			for center: Vector2 in [Vector2.ZERO, FIELD]:
				var radius: float = Footnotes.RADIUS_M if center == FIELD else HullabalooTown.WALK_M
				for i: int in 360:
					var at: Vector2 = center + Vector2.from_angle(deg_to_rad(i)) * radius
					for side: Vector2 in [Vector2.ONE, Vector2(-1, 1), Vector2(1, -1), -Vector2.ONE]:
						var p: Vector2 = at + corner * side
						if p.y < -8 and not Geometry2D.is_point_in_polygon(p, outline):
							continue
						if not is_finite(_down(surface, p)):
							return "Ground runs out at %s from %s." % [p, at]
		for z: int in range(-32, 107):
			var previous := -100
			for x: int in range(-84, 85):
				var p := Vector2(x, z)
				if is_finite(_down(surface, p)):
					if previous >= -84 and previous + 1 != x:
						return "Gap in row %d between %d and %d." % [z, previous, x]
					previous = x
				elif Geometry2D.is_point_in_polygon(p, outline):
					return "Hole in the old footprint at %s." % p
		return "")


func test_swells_across_the_outer_ground() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var surface := _ground(hub.get_node("Town"))
		var heights: Dictionary[Vector2i, float] = {}
		var low := INF
		var high := -INF
		for z: int in range(-32, 107):
			for x: int in range(-84, 85):
				var p := Vector2(x, z)
				var h := _down(surface, p)
				if not is_finite(h):
					continue
				if minf(p.distance_to(FIELD) - Footnotes.RADIUS_M, p.distance_to(PAD) - MoonLook.CUTE_PAD_RADIUS_M) <= 6 and h > 0.35:
					return "High ground in the quiet zone at %s." % p
				if _distance(p) > 8:
					heights[Vector2i(x, z)] = h
					low = minf(low, h)
					high = maxf(high, h)
		if high - low < 1.5 or heights.is_empty():
			return "Only %f meters of relief." % (high - low)
		for start: Vector2i in heights:
			if _flat(heights, start):
				return "Flat eight-meter square at %s." % start
		return "")


func _flat(heights: Dictionary[Vector2i, float], start: Vector2i) -> bool:
	var low := INF
	var high := -INF
	for z: int in 9:
		for x: int in 9:
			var p := start + Vector2i(x, z)
			if not heights.has(p):
				return false
			low = minf(low, heights[p])
			high = maxf(high, heights[p])
			if high - low > 0.1:
				return false
	return true


func _feet(surface: TriangleMesh, mesh: Mesh, places: Array) -> String:
	var box := mesh.get_aabb()
	var sole: Dictionary[Vector3, bool] = {}
	for corner: Vector3 in mesh.get_faces():
		if corner.y < box.position.y + 0.02 * box.size.y:
			sole[corner] = true
	for pose: Transform3D in places:
		var point := pose.origin
		var y := _down(surface, Vector2(point.x, point.z))
		var foot := point.y + box.position.y * pose.basis.y.length()
		var depth := point.y - foot
		if not is_finite(y) or foot > y + 0.002 or y - foot > box.size.y * pose.basis.y.length() * 0.5 or absf(point.y - y) > depth + 0.002:
			return "Rock at %s has foot %f and ground %f." % [point, foot, y]
		# The middle can stand firm while a side hangs over the wash, so try the whole sole.
		for corner: Vector3 in sole:
			var under: Vector3 = pose * corner
			var ground := _down(surface, Vector2(under.x, under.z))
			if is_finite(ground) and under.y > ground + 0.03:
				return "Rock at %s hangs %f m over the ground at %s." % [point, under.y - ground, under]
	return ""


## A crater's edge is a thin brim: it has to lie on the ground all the way round.
func _rims(surface: TriangleMesh, mesh: Mesh, places: Array) -> String:
	var brim: Dictionary[Vector3, bool] = {}
	var wide := mesh.get_aabb().end.x
	for corner: Vector3 in mesh.get_faces():
		if Vector2(corner.x, corner.z).length() > wide * 0.97:
			brim[corner] = true
	if brim.size() < 6 or places.size() < 10:
		return "Only %d brim corners on %d craters." % [brim.size(), places.size()]
	for pose: Transform3D in places:
		for corner: Vector3 in brim:
			var at: Vector3 = pose * corner
			var ground := _down(surface, Vector2(at.x, at.z))
			if is_finite(ground) and absf(at.y - ground) > 0.05:
				return "The crater at %s lies at %f where the ground is %f, at %s." % [pose.origin, at.y, ground, at]
	return ""


func test_every_rock_is_seated() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var town: HullabalooTown = hub.get_node("Town")
		var surface := _ground(town)
		var field: Footnotes = town.get_node("Footnotes")
		var land: HullabalooLand = town.get_node("Land")
		var stones: MultiMesh = town.get_node("LandStones").multimesh
		if land.stones.size() < 80 or stones.instance_count != land.stones.size():
			return "Missing companions or pebbles."
		for kind: String in ["FarMesa", "FarSpire"]:
			var places: Array = town.crowds[kind].duplicate()
			places.append_array(field.copies[kind])
			var problem := _feet(surface, town.get_node(kind).multimesh.mesh, places)
			if problem != "":
				return kind + " " + problem
		var rim := _rims(surface, town.get_node("Craterlet").multimesh.mesh, town.crowds["Craterlet"])
		if rim != "":
			return rim
		var ground: MeshInstance3D = town.get_node("Ground")
		var cliffs: MeshInstance3D = land.get_node("Sandstone")
		var seats := TriangleMesh.new()
		seats.create_from_faces(ground.transform * ground.mesh.get_faces() + cliffs.transform * cliffs.mesh.get_faces())
		return _feet(seats, stones.mesh, land.stones))


func test_camera_sees_feet_and_head() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var town: HullabalooTown = hub.get_node("Town")
		var land: HullabalooLand = town.get_node("Land")
		var pieces := TriangleMesh.new()
		var ground: MeshInstance3D = town.get_node("Ground")
		var faces := ground.transform * ground.mesh.get_faces()
		var cliffs: MeshInstance3D = land.get_node("Sandstone")
		faces.append_array(cliffs.transform * cliffs.mesh.get_faces())
		var chip: PackedVector3Array = town.get_node("LandStones").multimesh.mesh.get_faces()
		for pose: Transform3D in land.stones:
			faces.append_array(pose * chip)
		pieces.create_from_faces(faces)
		var toward := town.global_basis.inverse() * hub.camera.global_basis.z * hub.camera.distance_m
		var checked := 0
		for center: Vector2 in [Vector2.ZERO, FIELD]:
			var radius: float = Footnotes.RADIUS_M if center == FIELD else HullabalooTown.WALK_M
			for i: int in 40:
				var p: Vector2 = center + Vector2.from_angle(TAU * i / 40) * radius
				if p.length() < HullabalooTown.WALK_M - 0.001 or p.distance_to(FIELD) < Footnotes.RADIUS_M - 0.001:
					continue
				for y: float in [0.005, Walker.TALL_M]:
					var mark := Vector3(p.x, y, p.y)
					if not pieces.intersect_segment(mark + toward, mark).is_empty():
						return "A new piece hides the walker at %s." % mark
				checked += 1
		return "" if checked >= 40 else "Too few exposed edge samples.")


# Build the placement passes separately, before the land gets a chance to touch any of them.
func _before() -> HullabalooTown:
	var town := HullabalooTown.new()
	town._ground()
	town._wall()
	town._field_house(HullabalooHub.PLACES["FieldHouse"])
	town._lamps()
	town._outside()
	Footnotes.build(town)
	return town


func _placements(town: HullabalooTown, before: HullabalooTown) -> String:
	for key: String in before.crowds:
		var places: Array = before.crowds[key]
		if not town.crowds.has(key) or town.crowds[key].size() != places.size():
			return "Changed count of %s." % key
		for i: int in places.size():
			var pose: Transform3D = town.crowds[key][i]
			if not pose.is_equal_approx(places[i]):
				return "%s moved at %s." % [key, pose.origin]
	# A draw inserted inside a town pass would change both builds. Check its original stream too.
	for key: String in FieldTest.BEFORE:
		var old: Array = FieldTest.BEFORE[key]
		if town.crowds[key].size() != old.size():
			return "Changed stream for %s." % key
		for i: int in old.size():
			var pose: Transform3D = town.crowds[key][i]
			var row: Array = old[i]
			if pose.origin.distance_to(Vector3(row[0], 0, -row[1])) > 0.0002 or pose.basis.x.distance_to(Vector3(row[2], 0, row[3])) > 0.0002:
				return "The town's random sequence changed for %s at %s." % [key, pose.origin]
	return ""


func _same_mesh(a: Mesh, b: Mesh) -> bool:
	if a.get_surface_count() != b.get_surface_count():
		return false
	for i: int in a.get_surface_count():
		var first := a.surface_get_arrays(i)
		var second := b.surface_get_arrays(i)
		if first[Mesh.ARRAY_INDEX] != second[Mesh.ARRAY_INDEX]:
			return false
		for key: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR]:
			if first[key].size() != second[key].size():
				return false
			for j: int in first[key].size():
				if not first[key][j].is_equal_approx(second[key][j]):
					return false
	return true


func _twice(town: HullabalooTown, other: HullabalooTown) -> String:
	var problem := _placements(town, other)
	if problem != "":
		return problem
	var start := Time.get_ticks_usec()
	HullabalooLand.build(other)
	print("Hullabaloo land build in milliseconds: ", (Time.get_ticks_usec() - start) / 1000.0)
	var land: HullabalooLand = town.get_node("Land")
	var again: HullabalooLand = other.get_node("Land")
	if land.stones.size() != again.stones.size():
		return "Different cluster sizes."
	for i: int in land.stones.size():
		if not land.stones[i].is_equal_approx(again.stones[i]):
			return "Different cluster at %s." % land.stones[i].origin
	for path: String in ["Ground", "Land/Sandstone"]:
		if not _same_mesh(town.get_node(path).mesh, other.get_node(path).mesh):
			return "Different %s on the second build." % path
	if not _same_mesh(town.get_node("LandStones").multimesh.mesh, other.get_node("LandStones").multimesh.mesh):
		return "Different stones on the second build."
	if not land.find_children("*", "CollisionObject3D", true, false).is_empty():
		return "The new land has a collider."
	var drawn := land.find_children("*", "GeometryInstance3D", true, false)
	drawn.append(town.get_node("Ground"))
	drawn.append(town.get_node("LandStones"))
	var triangles := 0
	var draws := 0
	for piece: GeometryInstance3D in drawn:
		var mesh: Mesh
		var count := 1
		if piece is MultiMeshInstance3D:
			mesh = piece.multimesh.mesh
			count = piece.multimesh.instance_count
		elif piece is MeshInstance3D:
			mesh = piece.mesh
		else:
			return "Uncounted geometry in the land."
		draws += mesh.get_surface_count()
		triangles += count * MoonKit.triangles(mesh)
	print("Hullabaloo land including replacement ground: ", triangles, " triangles, ", draws, " draws.")
	return "" if triangles <= 26000 and draws <= 8 else "Over the land budget."


func test_town_stream_repeatability_and_budget() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var before := _before()
		var problem := _twice(hub.get_node("Town"), before)
		before.free()
		return problem)
