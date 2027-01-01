extends RefCounted
## A kit can share the points of its faces while it draws. Every shape must still come out as it does with three points of
## its own for each face, in the same order: where two faces lie on one another, the later one shows.


const SHAPES: Array[String] = ["ball", "can", "two tints", "box", "square box", "glass ring", "tube", "leaf", "patch", "cloth", "inside", "turned over"]


func _draw(kit: RoundKit, shape: String) -> void:
	var red := Color("#c0523a")
	var sand := Color("#e0b77d")
	kit.frame = Transform3D(Basis(Vector3(0.3, 1, 0.1).normalized(), 0.7).scaled(Vector3(1.2, 0.8, 1.0)), Vector3(2, -1, 0.5))
	match shape:
		"ball": kit.ball(Vector3(1, 0.7, 0.9), red, Vector3(0, 1, 0))
		"can": kit.can(0.5, 0.4, 1.0, sand)
		"two tints": kit.lathe([Vector2(0, 0), Vector2(0.5, 0.1), Vector2(0.6, 0.5), Vector2(0.3, 0.9), Vector2(0, 1)], [red, sand])
		"box": kit.box(Vector3(1, 0.5, 0.8), red, Vector3.ZERO, Vector3(0, 30, 0))
		"square box": kit.square_box(Vector3(1, 0.5, 0.8), sand)
		"glass ring": kit.ring(0.6, 0.1, red, Vector3.ZERO, Vector3.ZERO, 20, RoundKit.GLASS)
		"tube": kit.tube([Vector3.ZERO, Vector3(0.2, 0.5, 0), Vector3(0.6, 0.8, 0.3)], 0.1, sand, 6, 0.3)
		"leaf": kit.leaf(0.6, 0.2, red, Vector3.UP)
		"patch": kit.patch(0.8, Vector3(0.2, 0.3, 1), Vector2(0.4, 0.3), red, sand)
		"inside": kit.lathe([Vector2(0.5, 0), Vector2(0.6, 0.6)], [red], Vector3.ZERO, Vector3.ZERO, 16, RoundKit.MATTE, true)
		"turned over":
			kit.frame = Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
			kit.ball(Vector3.ONE, red)
			kit.can(0.3, 0.3, 0.4, sand, Vector3(0, 0.5, 0), Vector3.ZERO, 14, -1.0, RoundKit.GLOW)
		"cloth":
			var rows: Array[PackedVector3Array] = []
			for i: int in 5:
				var row := PackedVector3Array()
				for j: int in 6:
					row.append(Vector3(j * 0.2, sin(i + j) * 0.08, i * 0.2))
				rows.append(row)
			kit.cloth(rows, func(i: int, j: int) -> Color: return red if (i + j) % 2 == 0 else sand)


func test_shared_points_draw_the_same_faces_in_the_same_order() -> String:
	for shape: String in SHAPES:
		var drawn := RoundKit.new()
		drawn.shares = true
		var plain := RoundKit.new()
		_draw(drawn, shape)
		_draw(plain, shape)
		var mesh: ArrayMesh = drawn.mesh()
		var wanted: ArrayMesh = plain.mesh()
		if mesh.get_surface_count() != wanted.get_surface_count():
			return "%s has %d surfaces, not %d." % [shape, mesh.get_surface_count(), wanted.get_surface_count()]
		for n: int in mesh.get_surface_count():
			if mesh.surface_get_material(n) != wanted.surface_get_material(n):
				return "%s has the wrong finish." % shape
			var is_now: Array = mesh.surface_get_arrays(n)
			var was: Array = wanted.surface_get_arrays(n)
			var corners: PackedInt32Array = is_now[Mesh.ARRAY_INDEX]
			var old: PackedInt32Array = was[Mesh.ARRAY_INDEX]
			if corners.size() != old.size() or corners.is_empty():
				return "%s has %d corners, not %d." % [shape, corners.size(), old.size()]
			for k: int in corners.size():
				for what: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
					if not (is_now[what][corners[k]] as Vector3).is_equal_approx(was[what][old[k]]):
						return "%s, corner %d: %s, not %s." % [shape, k, is_now[what][corners[k]], was[what][old[k]]]
				if is_now[Mesh.ARRAY_COLOR][corners[k]] != was[Mesh.ARRAY_COLOR][old[k]]:
					return "%s, corner %d has the wrong tint." % [shape, k]
	return ""


func test_round_shapes_share_their_points() -> String:
	for shape: String in ["ball", "can", "tube", "two tints", "glass ring"]:
		var kit := RoundKit.new()
		kit.shares = true
		_draw(kit, shape)
		var arrays: Array = kit.mesh().surface_get_arrays(0)
		var points: int = arrays[Mesh.ARRAY_VERTEX].size()
		var corners: int = arrays[Mesh.ARRAY_INDEX].size()
		if points * 2 > corners:
			return "%s uses %d points for %d corners." % [shape, points, corners]
	return ""


func test_a_shape_with_no_face_adds_no_surface() -> String:
	var kit := RoundKit.new()
	kit.shares = true
	kit.ball(Vector3.ONE * 0.0003, Color.WHITE)  # Its points count, but every face is too small to draw.
	if kit.mesh() != null:
		return "A mesh was made with nothing to show."
	kit.ball(Vector3.ONE, Color.WHITE, Vector3.ZERO, Vector3.ZERO, 12, RoundKit.GLASS)
	var mesh: ArrayMesh = kit.mesh()
	return "" if mesh.get_surface_count() == 1 and mesh.surface_get_material(0) == RoundKit._material(RoundKit.GLASS) else "%d surfaces." % mesh.get_surface_count()
