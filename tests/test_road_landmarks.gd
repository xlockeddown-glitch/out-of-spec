extends RefCounted
## Exercise the drawings in farm coordinates, including every parent transform.

const FARM: PackedScene = preload("res://scenes/main_farm.tscn")
const WORLD: String = "WorldView/WorldViewport/World"
const PADS: Array[Vector3] = [GameState.VALLES_PAD, GameState.OLYMPUS_PAD, GameState.POLAR_PAD]
const GATES: Array[String] = ["CanyonRoad", "ClimbTrack", "PolarTrack"]
## 297 pushes the polar rock right up to the kept lane.
const SEEDS: Array[int] = [0, 7, 99, 297]


func _gate(i: int) -> Node3D:
	var parent := Node3D.new()
	parent.position = PADS[i]
	match i:
		0:
			parent.add_child(RoadLandmarks.valles())
		1:
			parent.add_child(RoadLandmarks.olympus())
		2:
			parent.add_child(RoadLandmarks.polar())
	return parent


func _pose(node: Node3D) -> Transform3D:
	var pose: Transform3D = node.transform
	while node.get_parent() is Node3D:
		node = node.get_parent() as Node3D
		pose = node.transform * pose
	return pose


func _xz(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _ground(p: Vector3) -> float:
	return Terrain.height(_xz(p), {}, true)


func _faces(root: Node3D) -> PackedVector3Array:
	var result := PackedVector3Array()
	for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		result.append_array(_pose(node) * node.mesh.get_faces())
	return result


func _solids(root: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for shape: CollisionShape3D in root.find_children("*", "CollisionShape3D", true, false):
		var body := shape.get_parent() as StaticBody3D
		if body == null or not (body.collision_layer & BigScatter.WORLD_LAYER) or shape.disabled:
			continue
		out.append_array(_pose(shape) * (shape.shape as ConcavePolygonShape3D).get_faces())
	return out


func test_feet_follow_the_ground() -> String:
	var saved: int = GameState.world_seed
	for value: int in SEEDS:
		GameState.world_seed = value
		for i: int in PADS.size():
			var gate: Node3D = _gate(i)
			# The uncapped bottom of each rock or marker leaves an open outline.
			var mesh: MeshInstance3D = gate.find_child("Stonework", true, false)
			var arrays: Array = mesh.mesh.surface_get_arrays(mesh.mesh.get_surface_count() - 1)
			var vertices: PackedVector3Array = _pose(mesh) * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var problem: String = _feet(vertices)
			gate.free()
			if problem != "":
				GameState.world_seed = saved
				return "%s seed %d. %s" % [GATES[i], value, problem]
	GameState.world_seed = saved
	return ""


func _feet(points: PackedVector3Array) -> String:
	var edges: Dictionary = {}
	for i: int in range(0, points.size(), 3):
		for corner: int in 3:
			var a: Vector3 = points[i + corner]
			var b: Vector3 = points[i + (corner + 1) % 3]
			if a.y - _ground(a) < -0.301:
				return "Buried at %s" % a
			var edge: Array = [a, b] if a < b else [b, a]
			edges[edge] = int(edges.get(edge, 0)) + 1
	var measured: int = 0
	for edge: Array in edges:
		if edges[edge] != 1:
			continue
		var a: Vector3 = edge[0]
		var b: Vector3 = edge[1]
		# Open rims high above the ground include the lip of the crater.
		if minf(a.y - _ground(a), b.y - _ground(b)) > 0.8:
			continue
		for j: int in 9:
			var p: Vector3 = a.lerp(b, j / 8.0)
			var above: float = p.y - _ground(p)
			if above > 0.001 or above < -0.301:
				return "Foot %.3f m off the ground at %s" % [above, p]
			measured += 1
	return "" if measured > 300 else "Missing foot outlines"


func test_road_and_parking_clearance() -> String:
	var kept: Dictionary[Vector2i, bool] = {}
	BigScatter.mark_keep_clear(kept)
	var saved: int = GameState.world_seed
	for value: int in SEEDS:
		GameState.world_seed = value
		for i: int in PADS.size():
			var gate: Node3D = _gate(i)
			var problem: String = _clearance(gate, PADS[i], kept)
			gate.free()
			if problem != "":
				GameState.world_seed = saved
				return "%s seed %d. %s" % [GATES[i], value, problem]
	GameState.world_seed = saved
	return ""


func _clearance(gate: Node3D, pad: Vector3, kept: Dictionary[Vector2i, bool]) -> String:
	for p: Vector3 in _faces(gate):
		var delta: Vector3 = p - pad
		if absf(delta.x) < 1.2 and delta.z > 0 and delta.z < 5 and p.y - _ground(p) > 1.2:
			return "Hides the driver at %s" % p
	var solid: PackedVector3Array = _solids(gate)
	if solid.is_empty() or gate.find_children("*", "CollisionShape3D", true, false).size() > 2:
		return "Expected one or two solid shapes"
	var trigger: Vector2 = _xz(pad + GameState.ICE_TRIGGER_OFFSET)
	var half: Vector2 = _xz(GameState.ICE_TRIGGER_SIZE) * 0.5
	var seen: Dictionary[Vector2, bool] = {}
	for p: Vector3 in solid:
		var at: Vector2 = _xz(p)
		if seen.has(at):
			continue
		seen[at] = true
		if at.distance_to(at.clamp(trigger - half, trigger + half)) < 1.2:
			return "Inside the parking margin at %s" % at
		if DrawnPaths.on_drawn_path(at, 1.2) or BiomeData.road_gap(at) < BiomeData.ROAD_HALF_M + 1.2:
			return "Too close to the road at %s" % at
		for entry: Vector3 in BigScatter.surface_ways_in():
			if at.distance_to(_xz(entry)) < SurfaceScatter.ENTRANCE_CLEAR_M + 1.2:
				return "Inside the approach at %s" % at
		for x: int in range(-1, 2):
			for z: int in range(-1, 2):
				var cell: Vector2i = Terrain.cell_at(at) + Vector2i(x, z)
				var low := Vector2(cell * Terrain.CELL_M)
				if kept.has(cell) and at.distance_to(at.clamp(low, low + Vector2.ONE * Terrain.CELL_M)) < 1.2:
					return "Within the margin of clear cell %s at %s" % [cell, at]
	return ""


func test_four_snow_poles_along_the_approach() -> String:
	var gate: Node3D = _gate(2)
	var marks: Array[Vector2] = []
	for point: Vector3 in _faces(gate):
		var at: Vector2 = _xz(point)
		# Gather the pole feet on the roadside, beyond the pair at the gate.
		if at.x < GameState.POLAR_PAD.x + 2.9 or point.y >= _ground(point) or BiomeData.road_gap(at) > 3.0:
			continue
		var found: bool = false
		for mark: Vector2 in marks:
			if mark.distance_to(at) < 0.3:
				found = true
		if not found:
			marks.append(at)
	gate.free()
	marks.sort()
	if marks.size() != 4:
		return "Found %d snow poles" % marks.size()
	for i: int in range(1, marks.size()):
		if absf(marks[i].distance_to(marks[i - 1]) - 3.0) > 0.1:
			return "Snow pole spacing at %s" % marks[i]
	return ""


func test_no_buildable_footprint() -> String:
	var saved: int = GameState.world_seed
	for value: int in SEEDS:
		GameState.world_seed = value
		for i: int in PADS.size():
			var gate: Node3D = _gate(i)
			var cells: Dictionary[Vector2i, bool] = {}
			for p: Vector3 in _solids(gate):
				cells[Terrain.cell_at(_xz(p))] = true
			# Include the flexible snow poles as well as all solid feet.
			for p: Vector3 in _faces(gate):
				if p.y >= _ground(p):
					continue
				var delta: Vector2 = (_xz(p) - _xz(PADS[i])).abs()
				if delta.distance_to(Vector2(2.4, 0)) < 0.4:
					continue
				cells[Terrain.cell_at(_xz(p))] = true
			gate.free()
			for cell: Vector2i in cells:
				var problem: String = Structures.bare_ground_problem(cell, value)
				# GameState checks the old colony before asking StonePieces.
				if not ColonyRuin.on_footprint(cell):
					for kind: int in [StonePieces.WALL, StonePieces.PAD, StonePieces.CHANNEL]:
						if StonePieces.problem(cell, kind, {}, [], {}, value) == "":
							problem = ""
				if problem == "":
					GameState.world_seed = saved
					return "%s seed %d on buildable cell %s" % [GATES[i], value, cell]
	GameState.world_seed = saved
	return ""


## A parked local rover with the scene's own shape and the real Pad callbacks.
class TestRover:
	extends RoverController

	func _ready() -> void:
		keep_parked_on_exit = true
		set_physics_process(false)
		set_process(false)


func test_walk_in_and_out_and_park() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var farm: Node = FARM.instantiate()
	farm.call("_build_valles_road")
	farm.call("_build_olympus_track")
	farm.call("_build_polar_track")
	var world := farm.get_node(WORLD) as Node3D
	var stage := Node3D.new()
	var rover := TestRover.new()
	rover.collision_layer = 2
	rover.add_child(world.get_node("Rover/CollisionShape3D").duplicate())
	for title: String in GATES:
		world.get_node(title).reparent(stage, false)
		world.get_node(title + "Pad").reparent(stage, false)
	farm.free()
	stage.add_child(rover)
	tree.root.add_child(stage)
	await tree.physics_frame
	await tree.physics_frame
	var problem: String = ""
	var walk := PhysicsShapeQueryParameters3D.new()
	walk.shape = Walker.capsule()
	walk.collision_mask = BigScatter.WORLD_LAYER
	var space: PhysicsDirectSpaceState3D = stage.get_world_3d().direct_space_state
	for i: int in PADS.size():
		var pad: Vector3 = PADS[i]
		var approach: Vector3 = [Vector3.LEFT, Vector3.FORWARD, Vector3.RIGHT][i]
		var entry: Vector3 = pad + GameState.ICE_TRIGGER_OFFSET
		var line: Array[Vector3] = [pad + approach * 5, pad, entry, pad, pad + approach * 5]
		for leg: int in line.size() - 1:
			for step: int in 21:
				var at: Vector3 = line[leg].lerp(line[leg + 1], step / 20.0)
				at.y = _ground(at)
				walk.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * Walker.TALL_M * 0.5)
				if not space.intersect_shape(walk).is_empty():
					problem = "Capsule stopped at %s" % at
		rover.position = entry + Vector3.UP * _ground(entry)
		await tree.physics_frame
		await tree.physics_frame
		var area: ParkingPad = stage.get_node(GATES[i] + "Pad")
		if not area.rover_inside or rover.test_move(rover.transform, Vector3.DOWN * 0.01, null, 0.001, true):
			problem = "Cannot park at %s" % GATES[i]
	stage.free()
	return problem


## The slot is open from behind: a player walks in to its middle and out again, never pinched.
func test_nobody_wedges_in_the_slot() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var gate: Node3D = _gate(0)
	tree.root.add_child(gate)
	await tree.physics_frame
	await tree.physics_frame
	var walk := PhysicsShapeQueryParameters3D.new()
	walk.shape = Walker.capsule()
	walk.collision_mask = BigScatter.WORLD_LAYER
	var space: PhysicsDirectSpaceState3D = gate.get_world_3d().direct_space_state
	var problem: String = ""
	for step: int in 41:
		var at := Vector3(RoadLandmarks.CANYON_AT.x, 0, RoadLandmarks.CANYON_AT.y) + RoadLandmarks.FRONT * lerpf(-3.0, 0.6, step / 40.0)
		at.y = _ground(at)
		walk.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * (Walker.TALL_M * 0.5 + 0.05))
		if not space.intersect_shape(walk).is_empty():
			problem = "The slot pinches a player at %s" % at
	gate.free()
	return problem


## An older save may have a rover parked where the canyon now stands.
func test_a_saved_rover_is_moved_out_of_the_canyon() -> String:
	var gate: Node3D = _gate(0)
	var solid: PackedVector3Array = _solids(gate)
	gate.free()
	var none: Dictionary[Vector2i, int] = {}
	for off: Vector2 in [Vector2.ZERO, Vector2(1.2, 1.1), Vector2(-0.8, 2.1), Vector2(1.7, 1.1), Vector2(-0.3, -0.4), Vector2(0, 2.5), Vector2(-1.5, -1.5)]:
		var at: Vector2 = RoadLandmarks.CANYON_AT + off
		var pose := Transform3D(Basis.IDENTITY, Vector3(at.x, Terrain.height(at, none), at.y))
		var moved: Vector3 = SurfaceScatter.nudge_saved_pose(pose, GameState.world_seed, none, none).origin
		for p: Vector3 in solid:
			if _xz(p).distance_to(_xz(moved)) < 1.6:
				return "A rover saved at %s is still in the canyon at %s" % [at, moved]
		if at.distance_to(ColonyRuin.PARK_AT) <= ColonyRuin.PARK_REACH_M and _xz(moved).distance_to(ColonyRuin.PARK_AT) > ColonyRuin.PARK_REACH_M:
			return "A rover parked for the colony at %s was moved away from its door" % at
	var free: Vector2 = RoadLandmarks.CANYON_AT + Vector2(0, 6)
	if RoadLandmarks.clear_of_canyon(free) != free:
		return "A rover beside the canyon was moved"
	# Two players' rovers saved side by side here must not end up inside each other.
	var one: Vector2 = RoadLandmarks.clear_of_canyon(RoadLandmarks.CANYON_AT)
	var two: Vector2 = RoadLandmarks.clear_of_canyon(RoadLandmarks.CANYON_AT + Vector2(0, 2.5))
	if one.distance_to(two) < 2.0:
		return "Two rovers were moved onto one spot, %s and %s" % [one, two]
	return ""


func test_collision_rays_match_the_drawing() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in PADS.size():
		var gate: Node3D = _gate(i)
		tree.root.add_child(gate)
		await tree.physics_frame
		await tree.physics_frame
		var problem: String = _rays(gate)
		gate.free()
		if problem != "":
			return "%s. %s" % [GATES[i], problem]
	return ""


func _rays(gate: Node3D) -> String:
	var mesh := TriangleMesh.new()
	var opaque := PackedVector3Array()
	for part: MeshInstance3D in gate.find_children("*", "MeshInstance3D", true, false):
		for surface: int in part.mesh.get_surface_count():
			var mat := part.get_active_material(surface) as StandardMaterial3D
			if mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				var data: Array = part.mesh.surface_get_arrays(surface)
				opaque.append_array(_pose(part) * (data[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	mesh.create_from_faces(opaque)
	var space: PhysicsDirectSpaceState3D = gate.get_world_3d().direct_space_state
	var solid: PackedVector3Array = _solids(gate)
	if solid.is_empty():
		return "No feet"
	var box := AABB(solid[0], Vector3.ZERO)
	for p: Vector3 in solid:
		box = box.expand(p)
	var center: Vector3 = box.get_center()
	for y: float in [0.5, 1.0]:
		var hits: int = 0
		for i: int in 48:
			var from: Vector3 = center + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 48) * 4.0
			var to: Vector3 = center * 2.0 - from
			from.y = _ground(center) + y
			to.y = from.y
			var drawn: Dictionary = mesh.intersect_segment(from, to)
			if drawn.is_empty():
				continue
			# Measure the second ray from the ground immediately under the hit.
			from.y = _ground(drawn.position) + y
			to.y = from.y
			drawn = mesh.intersect_segment(from, to)
			var ray := PhysicsRayQueryParameters3D.create(from, to, BigScatter.WORLD_LAYER)
			var hit: Dictionary = space.intersect_ray(ray)
			if hit.is_empty() and drawn.is_empty():
				continue
			if hit.is_empty() or drawn.is_empty() or (hit.position as Vector3).distance_to(drawn.position) > 0.05:
				return "At %.1f m from %s, collision %s and drawing %s" % [y, from, hit.get("position"), drawn.get("position")]
			var index: int = int(drawn.face_index) * 3
			var a: Vector3 = opaque[index]
			var normal: Vector3 = (opaque[index + 2] - a).cross(opaque[index + 1] - a)
			if normal.dot(from - to) <= 0:
				return "Inward face at %s" % drawn.position
			hits += 1
		if hits < 15:
			return "Too few solid hits at %.1f m" % y
	return ""


func _facing(faces: PackedVector3Array, out: Vector3) -> TriangleMesh:
	var front := PackedVector3Array()
	for i: int in range(0, faces.size(), 3):
		var a: Vector3 = faces[i]
		var normal: Vector3 = (faces[i + 2] - a).cross(faces[i + 1] - a)
		if normal.dot(out) > 0.0:
			front.append(a)
			front.append(faces[i + 1])
			front.append(faces[i + 2])
	var mesh := TriangleMesh.new()
	if not front.is_empty():
		mesh.create_from_faces(front)
	return mesh


func test_bridge_faces_and_caps() -> String:
	var river := WestRiver.new()
	var problem: String = ""
	for at: Vector2 in WestRiver.bridge_walls():
		river._add_wall(at)
		problem = _wall(river.get_child(-1))
		if problem != "":
			break
	river.free()
	return problem


func _wall(body: StaticBody3D) -> String:
	var drawing := body.get_child(-1) as MeshInstance3D
	var faces: PackedVector3Array = drawing.transform * drawing.mesh.get_faces()
	var parts: Array[AABB] = []
	for child: CollisionShape3D in body.find_children("*", "CollisionShape3D", false, false):
		var size: Vector3 = (child.shape as BoxShape3D).size
		parts.append(AABB(child.position - size * 0.5, size))
	for p: Vector3 in faces:
		var inside: bool = false
		for part: AABB in parts:
			# Slice 794's coping slopes over the four level steps the wall is solid by, and stands
			# at most this much above them. On every other side it keeps to the solid.
			var reach: AABB = part.grow(0.05)
			reach.size.y += 0.3
			inside = inside or reach.has_point(p)
		if not inside:
			return "Beyond wall collision at %s" % p
	for direction: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.UP]:
		var mesh: TriangleMesh = _facing(faces, direction)
		var hits: int = 0
		for part: AABB in parts:
			for i: int in 20:
				var target := Vector3(part.position.x + part.size.x * (i + 0.5) / 20, part.end.y, 0)
				if direction != Vector3.UP:
					target.y -= 0.32 + 0.115 * (i % 5)
					target.z = direction.z * part.end.z
				if not mesh.intersect_segment(target + direction, target - direction * 0.07).is_empty():
					hits += 1
		if hits < parts.size() * 16:
			return "Missing wall surface facing %s, only %d hits" % [direction, hits]
	var all := TriangleMesh.new()
	all.create_from_faces(faces)
	for x: float in [-3.0, 0.0, 3.0]:
		var p := Vector3(x, 1.66, -1)
		if not all.intersect_segment(p, p + Vector3.BACK * 2).is_empty():
			return "Drain filled at %s" % p
	# The farm's camera looks down at 35 degrees: no gap over the drains from either bank.
	for side: float in [-1.0, 1.0]:
		var down := Vector3(0, -0.574, -0.819 * side)
		var front: TriangleMesh = _facing(faces, -down)
		for x: float in [-3.2, -3.0, -2.8, -0.2, 0.0, 0.2, 2.8, 3.0, 3.2]:
			for y: float in [2.05, 2.10, 2.15, 2.20, 2.25]:
				var p := Vector3(x, y, side * 0.25)
				if front.intersect_segment(p - down, p + down).is_empty():
					return "Open to the water behind at %s" % p
	return ""


func test_ledge_rows_fit_the_old_tiles() -> String:
	var farm: Node = FARM.instantiate()
	var world: Node3D = farm.get_node(WORLD)
	RoadLandmarks.ledges(world)
	var faces: PackedVector3Array = _faces(world.get_node("YardLedges"))
	var problem: String = ""
	for title: String in ["PlateauRim", "Gulch"]:
		for tile: Node3D in world.get_node(title).get_children():
			if tile.name == &"CulvertBridge":
				if not tile.visible or not tile.has_node("Inspect/Shape"):
					problem = "Culvert or inspection area lost"
				continue
			var high: float = -INF
			var left: float = INF
			var right: float = -INF
			for p: Vector3 in faces:
				if absf(p.z - tile.position.z) < 1.0 and absf(p.x - tile.position.x) < 1.0:
					left = minf(left, p.x)
					right = maxf(right, p.x)
				if _xz(p).distance_to(_xz(tile.position)) < 1.0:
					high = maxf(high, p.y - _ground(p))
			if right - left < 1.0:
				problem = "No ledge at %s" % tile.name
			var expected: float = 1.9 if title == "PlateauRim" else 0.7
			if tile.visible or absf(high - expected) > 0.38:
				problem = "Old bar or missing ledge at %s" % tile.name
	var rim := Rect2(-10, -31, 20, 2)
	var gulch := Rect2(-8, -26, 14, 2)
	for p: Vector3 in faces:
		if not rim.has_point(_xz(p)) and not gulch.has_point(_xz(p)):
			problem = "Ledge outside the old rows at %s" % p
	farm.free()
	# Both banks of the gulch are broken up on their own, on their own side of the bed.
	for row: Vector3 in [Vector3(-31.0, -29.0, 6), Vector3(-26.0, -25.0, 4), Vector3(-25.0, -24.0, 4)]:
		if problem == "":
			problem = _ledge_lengths(faces, row.x, row.y, int(row.z))
	return problem


## The rows are broken into lengths of 1 to 3 m with daylight between them.
func _ledge_lengths(faces: PackedVector3Array, from_z: float, to_z: float, at_least: int) -> String:
	var spans: Array[Vector2] = []
	for i: int in range(0, faces.size(), 3):
		if faces[i].z > from_z and faces[i].z < to_z:
			var low: float = minf(faces[i].x, minf(faces[i + 1].x, faces[i + 2].x))
			spans.append(Vector2(low, maxf(faces[i].x, maxf(faces[i + 1].x, faces[i + 2].x))))
	spans.sort()
	var pieces: Array[Vector2] = []
	for span: Vector2 in spans:
		if pieces.is_empty() or span.x > pieces[-1].y + 0.05:
			pieces.append(span)
		else:
			pieces[-1].y = maxf(pieces[-1].y, span.y)
	for piece: Vector2 in pieces:
		if piece.y - piece.x < 0.95 or piece.y - piece.x > 3.0:
			return "Ledge %.2f m long at %s" % [piece.y - piece.x, piece]
	return "" if pieces.size() >= at_least else "Only %d ledges in a row" % pieces.size()


func test_repeatable_geometry_and_budget() -> String:
	var farm: Node = FARM.instantiate()
	var world: Node3D = farm.get_node(WORLD)
	var walls: PackedVector2Array = WestRiver.bridge_walls()
	# The fastest of at least three builds. A busy PC gets up to twenty tries at the
	# same limit: a slow builder stays slow on every one of them.
	var fastest: int = 1 << 40
	var problem: String = ""
	var first: Array[PackedVector3Array] = []
	for repeat: int in 20:
		if repeat >= 3 and fastest <= 50000:
			break
		var river := WestRiver.new()
		var pieces: Array[Node3D] = []
		var start: int = Time.get_ticks_usec()
		for i: int in PADS.size():
			pieces.append(_gate(i))
		for at: Vector2 in walls:
			river._add_wall(at)
		pieces.append(river)
		RoadLandmarks.ledges(world)
		fastest = mini(fastest, Time.get_ticks_usec() - start)
		pieces.append(world.get_node("YardLedges"))
		var triangles: int = 0
		var draws: int = 0
		var counts: Array[int] = []
		for index: int in pieces.size():
			var piece: Node3D = pieces[index]
			var faces: PackedVector3Array = _faces(piece)
			counts.append(faces.size() / 3)
			triangles += counts[-1]
			if repeat == 0:
				first.append(faces)
			elif faces != first[index]:
				problem = "Geometry changed on a second build"
			for node: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
				draws += node.mesh.get_surface_count()
			if not piece.find_children("*", "Light3D", true, false).is_empty():
				problem = "Added light"
			piece.free()
		if repeat == 0:
			print("Roads, both walls and ledges: %s triangles, %d total, %d surfaces." % [counts, triangles, draws])
		# Count even the replacement posts and ledges as new. Only the two
		# original wall draws are credited against the additional draw limit.
		if triangles > 25000 or draws - 2 > 8:
			problem = "Over mesh budget"
	farm.free()
	print("Builders took %d us." % fastest)
	if fastest > 50000:
		return "Building the scenery took over 50 ms"
	return problem
