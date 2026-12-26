extends RefCounted
## Worn slabs in town-local XZ. Sizes, spacing and tints are [PLACEHOLDER].

# Alternating high and low corners give a broad shoulder with a short, sloping crown.
const CUTS := {
	"Shale": [Vector3(-1, -0.34, -0.4), Vector3(-0.46, 0.76, -0.91), Vector3(0.73, -0.34, -0.87),
		Vector3(0.96, 0.61, -0.06), Vector3(0.76, -0.34, 0.68), Vector3(-0.49, 0.48, 0.84), Vector3(-0.9, -0.34, 0.54)],
	"Clay": [Vector3(-1, -0.34, -0.12), Vector3(-0.68, 0.74, -0.81), Vector3(0.31, -0.34, -1),
		Vector3(0.97, 0.67, -0.13), Vector3(0.58, -0.34, 0.92), Vector3(-0.4, 0.49, 0.8)],
	"Flake": [Vector3(-0.95, -0.34, 0.59), Vector3(-0.82, 0.62, -0.31), Vector3(0.06, -0.34, -0.97),
		Vector3(0.94, 0.66, -0.1), Vector3(0.68, -0.34, 0.89)],
}
var feet: Dictionary[Vector3, PackedVector2Array] = {}
var rng := RandomNumberGenerator.new()
var sheet: HullabalooLand.Sheet
var crowds: Dictionary[String, Array] = {}


func _slab(outline: Array, side: Color, cap: Color) -> ArrayMesh:
	var kit := MoonKit.new(HullabalooTown.GROUND)
	var n := outline.size()
	var faces := [[0, 2, 4], [0, 1, 2], [1, 2, 3], [2, 3, 4]]
	if n == 5:
		faces.append_array([[0, 1, 3], [0, 3, 4]])
	else:
		faces.append_array([[3, 4, 5], [1, 3, 5], [0, 1, 5]])
		if n == 6:
			faces.append([0, 4, 5])
		else:
			faces.append_array([[0, 4, 6], [4, 5, 6], [0, 5, 6]])
	for face: Array in faces:
		var points: Array[Vector3] = []
		var normals: Array[Vector3] = []
		var high := 0
		for i: int in face:
			var p: Vector3 = outline[i]
			points.append(p)
			normals.append(Vector3(p.x, maxf(0, p.y * 1.6), p.z).normalized())
			high += int(p.y > 0)
		if high == 0:
			normals.fill(Vector3.DOWN)
		kit._tri(kit._matte, points, normals, cap if high >= 2 else side, false, 0)
	return kit.finish()


func build(land: HullabalooLand, town: HullabalooTown, ground: HullabalooLand.Sheet, rocks: Array[Transform3D], ledges: Array[Vector3]) -> void:
	sheet = ground
	rng.seed = 642
	crowds = land.crowds
	for key: String in CUTS:
		crowds[key] = []
	var spots := ledges
	# The ends of each terrace taper to a third of its width.
	for path: Array in HullabalooLand.SPINES:
		for tip: Vector2 in [path.front(), path.back()]:
			for i: int in spots.size():
				if Vector2(spots[i].x, spots[i].y).is_equal_approx(tip):
					spots[i].z *= 0.4
	for ring: Vector3 in HullabalooTown._keep_off():
		spots.append(Vector3(ring.x, -ring.y, ring.z))
	for key: String in ["CragMesa", "CragSpire", "CragTwin", "Stone", "LandStones"]:
		for pose: Transform3D in town.crowds.get(key, []):
			var radius := 1.5 if key.begins_with("Crag") else 0.69 if key == "Stone" else 1.0
			spots.append(Vector3(pose.origin.x, pose.origin.z, pose.basis.x.length() * radius))
	var start := 0
	for key: String in ["FarMesa", "FarSpire"]:
		if not town.has_node(key):
			continue
		var points := PackedVector2Array()
		for v: Vector3 in town.get_node(key).multimesh.mesh.get_faces():
			points.append(Vector2(v.x, v.z))
		var hull := Geometry2D.convex_hull(points)
		var end: int = start + town.crowds[key].size() + town.get_node("Footnotes").copies[key].size()
		for rock: Transform3D in rocks.slice(start, end):
			var spot := Vector3(rock.origin.x, rock.origin.z, rock.basis.y.length() * 1.52)
			var edge := PackedVector2Array()
			for point: Vector2 in hull:
				var v := rock * Vector3(point.x, 0, point.y)
				edge.append(Vector2(v.x, v.z))
			feet[spot] = edge
			spots.append(spot)
		start = end
	for pit: Transform3D in town.crowds.get("Craterlet", []):
		_rim(pit, spots)
	for pit: Transform3D in town.crowds.get("Craterlet", []):
		spots.append(Vector3(pit.origin.x, pit.origin.z, pit.basis.x.length() * 1.08))
	_skirts(spots)
	_outer(land, spots)
	_draw(land, "Shale", HullabalooTown.FLOOR_ROSE, HullabalooTown.GROUND_HIGH)
	_draw(land, "Clay", HullabalooTown.RUST, HullabalooTown.GROUND)
	_draw(land, "Flake", HullabalooLand.BED, HullabalooTown.ORANGE)


func _draw(land: HullabalooLand, key: String, side: Color, cap: Color) -> void:
	var poses: Array = crowds[key]
	if poses.is_empty():
		return
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.mesh = _slab(CUTS[key], side, cap)
	crowd.instance_count = poses.size()
	for i: int in poses.size():
		crowd.set_instance_transform(i, poses[i])
	var drawn := MultiMeshInstance3D.new()
	drawn.name = key
	drawn.multimesh = crowd
	land.add_child(drawn)


func _place(key: String, at: Vector2, out: Vector2, wide: float, deep: float, rise: float, lift: float = 0) -> void:
	var y := sheet.height(at)
	if not is_finite(y):
		return
	var along := out.orthogonal() * wide
	var across := out * deep
	var x := Vector3(along.x, 0, along.y)
	var z := Vector3(across.x, 0, across.y)
	if at.length() > HullabalooTown.WALK_M + 1.5:
		x.y = (sheet.height(at + along) - sheet.height(at - along)) * 0.5
		z.y = (sheet.height(at + across) - sheet.height(at - across)) * 0.5
	var pose := Transform3D(Basis(x, Vector3.UP * rise, z), Vector3(at.x, y + lift, at.y))
	if pose.is_finite():
		crowds[key].append(pose)


func _flat(at: Vector2, reach: float) -> bool:
	return at.length() < HullabalooTown.WALK_M + reach or at.distance_to(HullabalooLand.PAD) < MoonLook.CUTE_PAD_RADIUS_M + 1.5 + reach \
		or at.distance_to(HullabalooLand.FIELD) < Footnotes.RADIUS_M + 1.5 + reach


func _clear(at: Vector2, reach: float, near: Array[Vector3]) -> bool:
	var p := Vector2(at.x, -at.y)
	if absf(at.x - HullabalooLand._channel(at.y)) < HullabalooLand._lip(at.y) + 0.14 + reach:
		return false
	if p.distance_to(Geometry2D.get_closest_point_to_segment(p, Footnotes.LAUNCH, Footnotes.LANDING)) < 0.6 + reach:
		return false
	for gate: float in HullabalooTown.GATES:
		var way := Vector2.from_angle(deg_to_rad(gate))
		if p.dot(way) > 0 and p.dot(way) < 24 + reach and absf(p.cross(way)) < 1.4 + reach:
			return false
	for spot: Vector3 in near:
		if at.distance_squared_to(Vector2(spot.x, spot.y)) >= (reach + spot.z) ** 2:
			continue
		if not feet.has(spot) or Geometry2D.is_point_in_polygon(at, feet[spot]):
			return false
		var edge := feet[spot]
		for i: int in edge.size() - 1:
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, edge[i], edge[i + 1])) < reach:
				return false
	return true


func _near(at: Vector2, radius: float, spots: Array[Vector3]) -> Array[Vector3]:
	var near: Array[Vector3] = []
	for spot: Vector3 in spots:
		if absf(at.y - spot.y) < radius + spot.z and absf(at.x - spot.x) < radius + spot.z:
			near.append(spot)
	return near


func _rim(pit: Transform3D, spots: Array[Vector3]) -> void:
	var center := Vector2(pit.origin.x, pit.origin.z)
	var size := pit.basis.x.length()
	var outer := center.length() > HullabalooTown.WALK_M
	var near := _near(center, size * 1.8, spots)
	var count := (15 if size > 1 else 8) if outer else (6 if size > 1 else 3)
	var phase := rng.randf_range(0, TAU)
	for i: int in count:
		var angle := phase + TAU * (i + rng.randf_range(-0.07, 0.07)) / count
		angle -= 0.1 * cos(angle)
		var out := Vector2.from_angle(angle)
		var north := (1 - out.y) * 0.5
		var wide := size * minf(0.44, PI / count) * rng.randf_range(0.93, 1.16)
		var depth := size * rng.randf_range(0.115, 0.158)
		var at := center + out * size * rng.randf_range(0.978, 1.035)
		var reach := Vector2(wide, depth).length()
		if not _clear(at, reach, near):
			if not outer:
				continue
			depth = size * 0.065
			var found := false
			for radius: float in [0.91, 1.04, 0.86]:
				at = center + out * size * radius
				var along := out.orthogonal() * wide * 0.9
				if _clear(at, depth, near) and _clear(at + along, depth, near) and _clear(at - along, depth, near):
					found = true
					break
			if not found:
				continue
		var rise := minf(0.65, size * 0.16) * (0.22 + north * 0.78) * rng.randf_range(0.76, 1)
		if not outer or _flat(at, reach):
			rise = 0.036 + 0.028 * north
		_place("Shale" if outer and i % 2 == 0 else "Clay" if i % 2 else "Flake", at, out, wide, depth, rise)
	for i: int in (3 if outer and size > 1 else 1 if size > 1 else 0):
		var out := Vector2.from_angle(phase + i * 2.4)
		var at := center + out * size * rng.randf_range(1.29, 1.48)
		var width := size * rng.randf_range(0.08, 0.14)
		if _clear(at, width * 1.2, near):
			var flat := not outer or _flat(at, width * 1.2)
			_place("Flake", at, out.orthogonal(), width, width * (0.18 if flat else 0.7), 0.045 if flat else width * 0.68)


# Follow the faces along the front of each foot, leaving the skyline as it was.
func _skirts(spots: Array[Vector3]) -> void:
	for spot: Vector3 in feet:
		var center := Vector2(spot.x, spot.y)
		if center.y < -10:
			continue
		var near := _near(center, spot.z * 2.5, spots)
		near.erase(spot)
		var hull := feet[spot]
		var placed := 0
		for j: int in 2 * (hull.size() - 1):
			var i := j % (hull.size() - 1)
			var edge := hull[i + 1] - hull[i]
			var out := edge.orthogonal().normalized()
			if j >= hull.size() - 1 and placed > 0:
				break
			if (out.y < -0.55) != (j >= hull.size() - 1):
				continue
			var wide := edge.length() * rng.randf_range(0.38, 0.57)
			var depth := spot.z * rng.randf_range(0.16, 0.245)
			var p := hull[i].lerp(hull[i + 1], 0.5) + out * depth * 1.04
			var reach := Vector2(wide, depth).length()
			var clear := _clear(p, reach, near)
			if not clear:
				wide *= 0.53
				depth *= 0.58
				reach = Vector2(wide, depth).length()
			var field := p - HullabalooLand.FIELD
			if (not clear and not _clear(p, reach, near)) or (field.length() < 24.6 + reach and field.y > -21.5):
				continue
			var rise := 0.06 if _flat(p, reach) else spot.z * rng.randf_range(0.16, 0.26)
			_place("Clay" if placed == 0 else "Flake", p, out, wide, depth, rise)
			placed += 1
			if placed == 3:
				break


# Long ribs in pairs. Across the grain, leave narrow cracks between the plates.
func _outer(land: HullabalooLand, spots: Array[Vector3]) -> void:
	var kept := HullabalooTown._keep_off()
	for group: Vector3 in [Vector3(-46, 9, 1.36), Vector3(43, 23, -0.36), Vector3(-17, 47, 0.55),
			Vector3(-43, 38, -0.42), Vector3(31, 67, -0.27), Vector3(54, 49, 1.26)]:
		var at := Vector2(group.x, group.y)
		var along := Vector2.from_angle(group.z)
		var out := -along.orthogonal()
		var near := _near(at, 8, spots)
		for i: int in 5:
			var offset: Vector2 = [Vector2.ZERO, Vector2(-1.1, 0.95), Vector2(1.4, -1.5),
				Vector2(2.94, -1.74), Vector2(2.2, -2.87)][i]
			var p := at + along * offset.x + out * offset.y
			var wide: float = [2.18, 1.49, 0.87, 0.79, 0.93][i]
			var depth: float = [0.57, 0.36, 0.75, 0.71, 0.72][i]
			var reach := Vector2(wide, depth).length()
			if not land._room(p, reach, near) or not _clear(p, reach, near) or not HullabalooTown._is_clear(Vector2(p.x, -p.y), reach, kept):
				continue
			var rise: float = [0.53, 0.32, 0.2, 0.17, 0.24][i]
			_place("Clay" if i % 2 else "Shale", p, out.rotated(rng.randf_range(-0.14, 0.14)), wide, depth, rise, rise * 0.08 if i % 2 == 0 else 0.0)
