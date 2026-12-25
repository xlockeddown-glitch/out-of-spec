extends RefCounted
## Slice 554. Measure the meshes the hub draws, including the loose stones.

const HEIGHT: float = VallesLook.WALL_HEIGHT_M
const THICKNESS: float = 1.2
const EPS: float = 0.002
const RESERVED: Array[String] = ["Plate", "Tube", "Port", "Gauge", "Call", "Bell", "Rack", "Card", "Car", "Landing"]


func _seeds(plan: Dictionary) -> Array[int]:
	var result: Array[int] = []
	var value: int = 77
	while result.size() < 3:
		if VallesDepth.plan_for(value) == plan:
			result.append(value)
		value += 1
	return result


func _walls(plan: Dictionary) -> Array[Array]:
	var edges: Dictionary = VallesHub.floor_edges(plan)
	var west: float = edges.west
	var east: float = edges.east
	var north: float = edges.north - THICKNESS * 0.5
	var south: float = edges.south + THICKNESS * 0.5
	var stem: Vector2 = VallesHub.STEM_X
	return [
		[Vector3((west + east) * 0.5, 0, north), Vector2(east - west, THICKNESS), 1, 1.0],
		[Vector3((west + stem.x) * 0.5, 0, south), Vector2(stem.x - west, THICKNESS), 2, -1.0],
		[Vector3((stem.y + east) * 0.5, 0, south), Vector2(east - stem.y, THICKNESS), 3, -1.0],
	]


func _build(parent: Node3D, w: Array, value: int) -> Node3D:
	return VallesLook.add_band_wall(parent, w[0], w[1], HEIGHT, value, w[2], w[3], VallesHub.wall_foot_allows(value))


func _drawing(w: Array, value: int) -> Array:
	var parent := Node3D.new()
	var wall: Node3D = _build(parent, w, value)
	var result: Array = []
	for node: MeshInstance3D in wall.find_children("*", "MeshInstance3D", true, false):
		result.append(node.transform)
		for surface: int in node.mesh.get_surface_count():
			result.append(node.mesh.surface_get_arrays(surface))
	parent.free()
	return result


func test_strata_repeat_only_for_the_same_seed() -> String:
	for plan: Dictionary in VallesDepth.HUB_PLANS:
		for w: Array in _walls(plan):
			var previous: Array = []
			for value: int in _seeds(plan):
				var drawing: Array = _drawing(w, value)
				if drawing != _drawing(w, value):
					return "Seed %d changed wall %d on the second build." % [value, w[2]]
				if drawing.size() < 2:
					return "Missing cliff mesh."
				if not previous.is_empty() and previous[1] == drawing[1]:
					return "Changing the seed left the cliff face unchanged."
				previous = drawing
	return ""


func test_walls_cover_the_floor_in_every_plan() -> String:
	for plan: Dictionary in VallesDepth.HUB_PLANS:
		for value: int in _seeds(plan):
			var total: int = 0
			var counts: Array[int] = []
			for w: Array in _walls(plan):
				var parent := Node3D.new()
				var wall: Node3D = _build(parent, w, value)
				var problem: String = _wall_problem(wall, w, value, counts)
				parent.free()
				if problem != "":
					return "Seed %d, wall %d. %s" % [value, w[2], problem]
				total += counts[-1]
			print("Valles seed %d. Wall triangles %s, total %d." % [value, counts, total])
			if total > 30000:
				return "The three walls exceed 30,000 triangles."
	return ""


func _wall_problem(wall: Node3D, w: Array, value: int, counts: Array[int]) -> String:
	if wall.name != &"BandWall" or not wall.has_node("Run0") or not wall.has_node("Fallen"):
		return "The wall lost its face or fallen rocks."
	var size: Vector2 = w[1]
	var side: float = w[3]
	var blocks: Array[Dictionary] = VallesLook.fallen_plan(w[0], size, value, w[2], side, VallesHub.wall_foot_allows(value))
	var fallen := wall.get_node("Fallen") as Node3D
	if fallen.get_child_count() != blocks.size():
		return "Wrong fallen rock count."
	for i: int in blocks.size():
		var stone := fallen.get_node_or_null("FallenBlock%d" % i) as MeshInstance3D
		var dims: Vector3 = Vector3(blocks[i].cells) * VallesLook.WALL_VOXEL_M
		if stone == null:
			return "Missing fallen rock %d." % i
		var bounds: AABB = fallen.transform * stone.transform * stone.get_aabb()
		if not bounds.get_center().is_equal_approx(blocks[i].at) or not bounds.size.is_equal_approx(dims):
			return "Fallen rock %d moved or changed size." % i
	var triangles: int = 0
	var draws: int = 0
	var material: Material = null
	var face := wall.get_node("Run0") as MeshInstance3D
	for node: MeshInstance3D in wall.find_children("*", "MeshInstance3D", true, false):
		var pose: Transform3D = node.transform
		if node.get_parent() == fallen:
			pose = fallen.transform * pose
		triangles += node.mesh.get_faces().size() / 3
		draws += node.mesh.get_surface_count()
		for surface: int in node.mesh.get_surface_count():
			if material == null:
				material = node.get_active_material(surface)
			if material == null or node.get_active_material(surface) != material:
				return "A rock uses a separate material."
			var arrays: Array = node.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = pose * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			for p: Vector3 in points:
				if absf(p.x) > size.x * 0.5 + EPS or p.y < -EPS or p.y > HEIGHT + 0.4 + EPS:
					return "Outside the wall ends or height at %s." % p
				if p.z * side > size.y * 0.5 + VallesLook.WALL_OFFSET_M + EPS or p.z * side < -size.y * 0.5 - EPS:
					return "Outside the wall depth at %s." % p
				if node == face and p.y < 2.0 and p.z * side > size.y * 0.5 + 0.05 + EPS:
					return "Rock past the walking line at %s." % p
			if node == face:
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				for i: int in range(0, indices.size(), 3):
					var a: Vector3 = points[indices[i]]
					var winding: Vector3 = (points[indices[i + 1]] - a).cross(points[indices[i + 2]] - a)
					if winding.z * side > 0.00001 or winding.length_squared() < 1e-12:
						return "Reversed or collapsed front at %s." % a
	counts.append(triangles)
	if triangles > 14000 or draws > 2 + blocks.size():
		return "Over budget at %d triangles and %d draws." % [triangles, draws]
	var surface_data: Array = face.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = face.transform * (surface_data[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var problem: String = _deposits(vertices, surface_data[Mesh.ARRAY_COLOR])
	if problem != "":
		return problem
	problem = _coverage(face, vertices, size, side)
	return _seen_back(wall.get_node("Run1") as MeshInstance3D, size, side) if problem == "" and side < 0.0 else problem


# The camera never turns, so players see the south walls from behind.
func _seen_back(back: MeshInstance3D, size: Vector2, side: float) -> String:
	var arrays: Array = back.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = back.transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var problem: String = _deposits(points, arrays[Mesh.ARRAY_COLOR])
	if problem != "":
		return "Seen from behind. " + problem
	var depths := Vector2(INF, -INF)
	var lowest: float = HEIGHT
	for p: Vector3 in points:
		if absf(p.x) < size.x * 0.5 - 0.1:
			if p.y > 1.0 and p.y < 5.0:
				depths = Vector2(minf(depths.x, p.z), maxf(depths.y, p.z))
			if p.y > HEIGHT - 0.6 and absf(p.z) < 0.2:
				lowest = minf(lowest, p.y)
	if depths.y - depths.x < 0.3:
		return "The back is flat, %.2f meters deep." % (depths.y - depths.x)
	return _daylight(back, size, -side, lowest)


# Follow the narrow color transitions up each cross section. Compare the
# direction of each RGB vector so shading can vary along a shelf.
func _deposits(points: PackedVector3Array, colors: PackedColorArray) -> String:
	var columns: Dictionary[int, Dictionary] = {}
	for i: int in points.size():
		var x: int = roundi(points[i].x * 1000.0)
		if not columns.has(x):
			columns[x] = {}
		columns[x][roundi(points[i].y * 1000.0)] = colors[i]
	var visible: Dictionary[int, bool] = {}
	for column: Dictionary in columns.values():
		var levels: Array = column.keys()
		levels.sort()
		var band: int = 0
		var last: float = 0.0
		for i: int in range(1, levels.size()):
			var high: int = levels[i]
			var low: int = levels[i - 1]
			if band == VallesLook.BANDS.size():
				break
			if high - low > 75:
				continue
			var below: Color = column[low]
			var above: Color = column[high]
			var y: float = (high + low) * 0.0005
			if y - last < 0.35 - EPS or y - last > 1.4 + EPS:
				return "Shelf thickness out of range at %.2f meters." % y
			var expected: Color = VallesLook.BANDS[band]
			var next: Color = VallesLook.BANDS[band + 1] if band + 1 < VallesLook.BANDS.size() else VallesLook.WALL_CAP
			if _tone(below, above) or not _tone(below, expected) or not _tone(above, next):
				return "Missing or repeated color at shelf %d." % band
			if below.v > expected.v * 0.65:
				visible[band] = true
			band += 1
			last = y
		if band != VallesLook.BANDS.size():
			return "Expected all six deposits, found %d." % band
	return "" if visible.size() >= 5 else "Fewer than five band colors visible."


func _tone(actual: Color, expected: Color) -> bool:
	var a := Vector3(actual.r, actual.g, actual.b)
	var b := Vector3(expected.r, expected.g, expected.b)
	return a.normalized().distance_to(b.normalized()) < 0.022


func _coverage(face: MeshInstance3D, points: PackedVector3Array, size: Vector2, side: float) -> String:
	var tops: Dictionary[int, float] = {}
	var feet: Dictionary[int, float] = {}
	for p: Vector3 in points:
		var x: int = roundi(p.x * 1000.0)
		tops[x] = maxf(tops.get(x, -INF), p.y)
		feet[x] = minf(feet.get(x, INF), p.y)
	# A narrow gully could fall between sample rays. The crest alone
	# should ever touch the rear plane.
	for p: Vector3 in points:
		if p.z * side <= -size.y * 0.5 + EPS and p.y < tops[roundi(p.x * 1000.0)] - EPS:
			return "A gully cut all the way through at %s." % p
	var lowest: float = tops.values().min()
	if lowest < HEIGHT - 0.51 or float(tops.values().max()) - lowest < 0.20 or float(feet.values().max()) > EPS:
		return "The crest is low or flat, or the foot leaves the ground."
	return _daylight(face, size, side, lowest)


func _daylight(face: MeshInstance3D, size: Vector2, side: float, lowest: float) -> String:
	# Only the continuous face can stop a ray. The backing and loose stones
	# must never mask a hole. Aim just inside the back of the rock.
	var mesh := TriangleMesh.new()
	mesh.create_from_faces(face.transform * face.mesh.get_faces())
	for spot: int in 8:
		var x: float = size.x * ((spot + 0.5) / 8.0 - 0.5)
		var distance: float = 5.0 + (spot * 7) % 11
		var eye := Vector3(x, 3.5 + distance * tan(deg_to_rad(35.0)), side * (distance + size.y * 0.5))
		for i: int in ceili(size.x * 2.0) + 1:
			var along: float = clampf(i * 0.5, 0.01, size.x - 0.01) - size.x * 0.5
			for row: int in ceili((lowest - 0.4) * 2.0) + 1:
				var target := Vector3(along, minf(0.05 + row * 0.5, lowest - 0.4), side * (0.03 - size.y * 0.5))
				if mesh.intersect_segment(eye, target).is_empty():
					return "Daylight through the wall from %s toward %s." % [eye, target]
	return ""


## The voxel wall the strata replaced, kept here only as the yardstick for the build time.
func _voxel_plan(size: Vector2, height: float, world_seed: int, salt: int) -> Array[Dictionary]:
	# floori, so the cells never pass the footprint (roundi could add half a cell).
	var nx: int = maxi(8, floori((size.x + 1e-4) / VallesLook.WALL_VOXEL_M.x))
	var nz: int = maxi(2, floori((size.y + 1e-4) / VallesLook.WALL_VOXEL_M.z))
	var ny: int = maxi(VallesLook.WALL_BAND_CELLS * 2, floori((height + 1e-4) / VallesLook.WALL_VOXEL_M.y))
	var s: int = world_seed * 31 + salt
	var runs: Array[Dictionary] = []
	var count: int = 2 + VoxelRock.hash_int(s, 1, 0, 296) % 2
	var jitter_max: int = maxi(1, nx / (count * 5))
	var cut: int = 0
	for r: int in count:
		var next_cut: int = nx
		if r < count - 1:
			next_cut = nx * (r + 1) / count + VoxelRock.hash_int(s, r, 2, 296) % (jitter_max * 2 + 1) - jitter_max
		# One cell of z shift, so the runs stand out of line.
		var z_shift: int = VoxelRock.hash_int(s, r, 3, 296) % 2
		var voxels: Dictionary[Vector3i, Color] = {}
		for x: int in range(cut, next_cut):
			var chunk: int = x / 4
			var top: int = ny - VoxelRock.hash_int(s, chunk, 4, 296) % 4
			if VoxelRock.hash_int(s, x, 5, 296) % 4 == 0:
				top -= 1
			for zl: int in nz:
				var column: int = maxi(VallesLook.WALL_BAND_CELLS, top)
				var face: bool = zl == 0 or zl == nz - 1
				if face:
					# The faces step in by up to two cells, and notch deeper now and then.
					column -= 1 + VoxelRock.hash_int(s, x / 2, zl + 6, 296) % 3
					if VoxelRock.hash_int(s, x, zl + 9, 296) % 9 == 0:
						column -= 2 + VoxelRock.hash_int(s, x, zl + 12, 296) % 2
				column = clampi(column, 2, ny)
				var jitter: int = VoxelRock.hash_int(s, x / 3, zl / 2 + 15, 296) % 3 - 1
				for y: int in column:
					voxels[Vector3i(x, y, zl + z_shift)] = _voxel_tone(y, jitter, y == column - 1, s, x, zl)
		runs.append({ "voxels": voxels })
		cut = next_cut
	return runs


func _voxel_tone(y: int, jitter: int, is_top: bool, s: int, x: int, z: int) -> Color:
	var band: int = VallesLook.wall_band(y, jitter)
	var base: Color = VallesLook.BANDS[band]
	if band == VallesLook.BANDS.size() - 1 or is_top:
		base = VallesLook.WALL_CAP.lerp(VallesLook.BANDS[band], 0.25 if VoxelRock.hash_int(s, x, z, 17) % 10 == 0 else 0.0)
	var f: float = 0.92 + float(VoxelRock.hash_int(s, x * 7 + y, z, 18) % 17) * 0.01
	return Color(clampf(base.r * f, 0.0, 1.0), clampf(base.g * f, 0.0, 1.0), clampf(base.b * f, 0.0, 1.0), 1.0)


func test_build_time_against_the_voxel_mesh_builder() -> String:
	var walls: Array[Array] = _walls(VallesDepth.HUB_PLANS[0])
	var old_us: int = 0
	var new_us: int = 0
	for value: int in _seeds(VallesDepth.HUB_PLANS[0]):
		var parent := Node3D.new()
		var started: int = Time.get_ticks_usec()
		for w: Array in walls:
			_build(parent, w, value)
		new_us += Time.get_ticks_usec() - started
		parent.free()
		# Conservative baseline. The original builder also carved and drew loose stones.
		started = Time.get_ticks_usec()
		for w: Array in walls:
			for run: Dictionary in _voxel_plan(w[1], HEIGHT, value, w[2]):
				VoxelRock.mesh_from(run.voxels, VallesLook.WALL_VOXEL_M)
		old_us += Time.get_ticks_usec() - started
	print("Valles average build, three walls. Strata %d us, voxel meshes %d us." % [new_us / 3, old_us / 3])
	return "" if new_us <= old_us * 1.35 else "Strata took substantially longer than the original walls."


func test_door_fits_the_north_wall_and_keeps_its_reach() -> String:
	var saved: int = GameState.world_seed
	var problem: String = ""
	for plan: Dictionary in VallesDepth.HUB_PLANS:
		GameState.world_seed = _seeds(plan)[0]
		var door: Node3D = ElevatorDoor.model()
		problem = _door_problem(door)
		door.free()
		if problem != "":
			break
	GameState.world_seed = saved
	return problem


func _door_problem(door: Node3D) -> String:
	var spot: Vector3 = ElevatorDoor.hub_position()
	var expected: Vector3 = spot + Vector3.FORWARD * (TunnelRock.CELL_M - ElevatorDoor.DEEP_M) * 0.5
	if door.name != &"Door" or not door.position.is_equal_approx(expected) or not door.basis.is_equal_approx(Basis.IDENTITY):
		return "The door moved or turned away from the south."
	for dir: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD]:
		if not ElevatorDoor.near_hub(spot + dir * (ZoneDepth.REACH_M - 0.01) + Vector3.UP * 9.0):
			return "The door lost part of its reach."
		if ElevatorDoor.near_hub(spot + dir * (ZoneDepth.REACH_M + 0.01)):
			return "The door gained reach."
	var draws: int = 0
	var tris: int = 0
	var frame := door.get_node_or_null("ArchedFrameAndSill") as MeshInstance3D
	var leaves := door.get_node_or_null("RibbedLeaves") as MeshInstance3D
	if frame == null or leaves == null:
		return "Missing frame or leaves."
	var box: AABB = frame.transform * frame.get_aabb()
	var half: float = ElevatorDoor.WIDE_M * 0.5
	var depth: float = ElevatorDoor.DEEP_M * 0.5
	if not box.position.is_equal_approx(Vector3(-half, 0.0, -depth)) or absf(box.size.x - 2.0 * half) > EPS or absf(box.size.y - ElevatorDoor.TALL_M) > EPS:
		return "The outer frame changed size."
	var frame_mesh := TriangleMesh.new()
	frame_mesh.create_from_faces(frame.transform * frame.mesh.get_faces())
	for side: float in [-1.0, 1.0]:
		var width: float = half - 0.25
		for y: float in [0.5, 1.5, 2.0]:
			var start := Vector3(0.0, y, 0.0)
			var inner := Vector3(side * (width - EPS), y, 0.0)
			var outer := Vector3(side * (width + EPS), y, 0.0)
			if not frame_mesh.intersect_segment(start, inner).is_empty() or frame_mesh.intersect_segment(start, outer).is_empty():
				return "The clear width changed."
		# Midway up the stile, just inside its rounded outside edge.
		var front := Vector3(side * (half - 0.049), 1.52, depth)
		if frame_mesh.intersect_segment(front + Vector3.BACK * EPS, front - Vector3.BACK * EPS).is_empty():
			return "The jamb depth changed."
	var fronts: int = 0
	var faces: PackedVector3Array = leaves.transform * leaves.mesh.get_faces()
	for i: int in range(0, faces.size(), 3):
		var a: Vector3 = faces[i]
		var winding: Vector3 = (faces[i + 1] - a).cross(faces[i + 2] - a)
		if winding.z < -0.10:
			fronts += 1
	if fronts < 2:
		return "The leaves do not face south."
	for child: Node in door.find_children("*", "", true, false):
		for suffix: String in RESERVED:
			if String(child.name).ends_with(suffix):
				return "Reserved room name %s." % child.name
		if not child is MeshInstance3D:
			continue
		var node := child as MeshInstance3D
		var mesh: Mesh = node.mesh
		draws += mesh.get_surface_count()
		tris += mesh.get_faces().size() / 3
		for p: Vector3 in node.transform * mesh.get_faces():
			var lantern: bool = absf(p.x) > half - 0.25 and p.y > 1.60 and p.y < 2.04
			var handle: bool = absf(p.x) < 0.27 and p.y > 0.84 and p.y < 1.49
			var limit: float = ElevatorDoor.LEAF_Z_M + 0.05 + (0.35 if lantern or handle else 0.25)
			if p.z > limit + EPS or p.z < -depth - EPS or absf(p.x) > half + EPS or p.y < -EPS or p.y > ElevatorDoor.TALL_M + EPS:
				return "Door part %s outside its envelope at %s." % [child.name, p]
	print("Valles door. %d triangles, %d draws." % [tris, draws])
	return "" if tris <= 9000 and draws <= 6 else "Door exceeds the mesh budget."
