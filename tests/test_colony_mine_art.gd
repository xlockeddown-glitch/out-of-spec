extends RefCounted
## Exercise the mine's own drawing calls without starting a zone, moving a rover or saving settings.
## The hub and first floor share the same grid dimensions. The finds here occupy separate cells of
## the west room so we can inspect both states of a charge and all the replacement art together.

const LIMIT: int = 40000
const EPS: float = 0.0001
const HUB: Array[String] = ["Props/PropCrate", "Props/FanCrate", "Decor/CrawlCover", "Decor/VentCover",
	"Decor/ShiftPegs", "Decor/LunchShelf"]
const BELOW: Array[String] = ["Air/PocketFan", "Charges/Charge_c0", "Charges/Charge_c1",
	"Props/Find_case", "Props/Find_gear", "SpareParts"]
const CELLS: Array[Vector2i] = [Vector2i(2, 8), Vector2i(3, 8), Vector2i(4, 8), Vector2i(5, 8), Vector2i(6, 8), Vector2i(7, 8)]

var _stone := preload("res://tests/test_mine_and_camp_look.gd").new()


func _build() -> Node3D:
	var world := Node3D.new()
	var mine := ColonyMine.new()
	mine._depth_props = ZoneDepthProps.new()
	mine._depth_props.name = "Props"
	world.add_child(mine._depth_props)
	mine._decor = Node3D.new()
	mine._decor.name = "Decor"
	world.add_child(mine._decor)
	mine._bad_air = Node3D.new()
	mine._bad_air.name = "Air"
	world.add_child(mine._bad_air)
	mine._charges = Node3D.new()
	mine._charges.name = "Charges"
	world.add_child(mine._charges)
	mine._draw_crate()
	mine._build_hub_decor()
	mine._draw_bad_air({"cell": CELLS[0], "cleared": true})
	mine._draw_charge({"id": "c0", "cell": CELLS[1], "safe": false})
	mine._draw_charge({"id": "c1", "cell": CELLS[2], "safe": true})
	var layout: Dictionary = {"finds": [
		{"id": "case", "cell": CELLS[3], "kind": MineDepth.CASE},
		{"id": "gear", "cell": CELLS[4], "kind": "lost_gear"},
	]}
	mine._depth_props.build_finds(layout, [], MineDepth.NAMES)
	mine._build_cases(layout)
	mine._build_gear(layout)
	# Exercise the missing-asset path even when the imported robot is available.
	var spare := Node3D.new()
	spare.name = "SpareParts"
	spare.position = TunnelRock.at(CELLS[5])
	world.add_child(spare)
	ColonyMineArt.add_spare_parts(spare)
	mine.free()
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	return world


func _pieces(root: Node) -> Array[MeshInstance3D]:
	var pieces: Array[MeshInstance3D] = []
	if root is MeshInstance3D:
		pieces.append(root as MeshInstance3D)
	for child: Node in root.find_children("*", "MeshInstance3D", true, false):
		pieces.append(child as MeshInstance3D)
	return pieces


func _faces(mesh: ArrayMesh) -> String:
	if mesh == null or mesh.get_surface_count() == 0:
		return "Missing or empty mesh."
	for s: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if order.is_empty() or order.size() % 3 != 0 or normals.size() != points.size():
			return "Missing triangles or normals."
		for n: Vector3 in normals:
			if not n.is_finite() or absf(n.length() - 1.0) > 0.001:
				return "Bad normal %s." % n
		var volume: float = 0
		for i: int in range(0, order.size(), 3):
			var a: int = order[i]
			var b: int = order[i + 1]
			var c: int = order[i + 2]
			var out: Vector3 = (points[c] - points[a]).cross(points[b] - points[a])
			if not out.is_finite() or out.dot(normals[a] + normals[b] + normals[c]) <= 0.0:
				return "Bad winding at %s." % points[a]
			volume += out.dot(points[a])
		if volume <= 0:
			return "Inside-out surface."
	return ""


## Start with the pieces that touch the ground and follow their attachments. Split merged meshes
## at disconnected triangles, just as for the mine's rockfalls, after the full world transform.
func _seating(corners: PackedVector3Array) -> String:
	var held: Array[AABB] = []
	var loose: Array[AABB] = []
	for lump: AABB in _stone._lumps(corners):
		if lump.position.y < -EPS:
			return "Below the floor at %s." % lump.position
		if lump.position.y <= EPS:
			held.append(lump)
		else:
			loose.append(lump)
	var index: int = 0
	while index < held.size():
		for j: int in range(loose.size() - 1, -1, -1):
			if held[index].grow(EPS).intersects(loose[j]):
				held.append(loose[j])
				loose.remove_at(j)
		index += 1
	return "" if loose.is_empty() else "Nothing supports the piece at %s." % loose[0].position


func _floor(grid: PackedStringArray, point: Vector3) -> bool:
	var cell := Vector2i(floori(point.x / TunnelRock.CELL_M + grid[0].length() * 0.5),
		floori(point.z / TunnelRock.CELL_M + grid.size() * 0.5))
	return Rect2i(0, 0, grid[0].length(), grid.size()).has_point(cell) and grid[cell.y][cell.x] == "."


func _rect(at: Vector3, half: Vector2) -> Rect2:
	return Rect2(Vector2(at.x, at.z) - half, 2.0 * half)


## Build only the hub blocks, off tree. A headless MultiMesh loses the transforms.
func _hub_blocks() -> Array[Transform3D]:
	var zone: String = ZoneDepth.local_zone
	var depth: int = ZoneDepth.local_depth
	var layout: Dictionary = ZoneDepth.local_layout
	ZoneDepth.set_local(0, {}, MineDepth.ZONE)
	var rock := MineRock.new()
	rock._build_blocks()
	var blocks: Array[Transform3D] = rock.get_node("Blocks").get_meta(&"blocks")
	rock.free()
	ZoneDepth.set_local(depth, layout, zone)
	return blocks


## Outer face at the support, with cute_rock.gdshader's crown lean. Leave the
## rounded shoulders and GPU noise to the close camera check.
func _wall_face(blocks: Array[Transform3D], at: Vector3, west: bool) -> float:
	var axis: int = Vector3.AXIS_X if west else Vector3.AXIS_Z
	var along: int = Vector3.AXIS_Z if west else Vector3.AXIS_X
	var face: float = -INF
	for block: Transform3D in blocks:
		var center: Vector3 = block.origin
		var half: Vector3 = block.basis.get_scale() * 0.5
		if center[axis] >= at[axis] or absf(at.y - center.y) > half.y:
			continue
		var crown: float = smoothstep(0.0, 1.0, (at.y - center.y) / half.y)
		var lean := Vector3(sin(center.z * 1.6), 0, cos(center.x * 1.3)) * 0.29 * crown
		if absf(at[along] - center[along] - lean[along]) <= half[along]:
			face = maxf(face, center[axis] + half[axis] + lean[axis])
	return face


func _supports(corners: PackedVector3Array, blocks: Array[Transform3D], west: bool) -> String:
	var axis: int = Vector3.AXIS_X if west else Vector3.AXIS_Z
	var lower: int = 0
	var arms: int = 0
	var upper: int = 0
	for part: AABB in _stone._lumps(corners):
		var at: Vector3 = part.get_center()
		if part.position.y < 1.0 and part.end.y > 1.0:
			at.y = part.end.y
			if part.end[axis] <= _wall_face(blocks, at, west):
				return "Lower post disappears into rock at %s." % at
			lower += 1
		elif part.position.y < 1.95 and part.end.y > 1.95:
			# Both the wall arm and the upper timber cross this height.
			if part.size[axis] > 0.4:
				var face: float = _wall_face(blocks, at, west)
				if part.position[axis] >= face or part.end[axis] <= face:
					return "Bracket misses the rock face at %s." % at
				arms += 1
			elif part.end.y > 2.4:
				at.y = 2.4
				if part.position[axis] <= _wall_face(blocks, at, west):
					return "Upper post cuts into rock at %s." % at
				upper += 1
	return "" if lower == 2 and arms == 2 and upper == 2 else "Expected two posts, brackets and upper timbers."


## The exits, rover start and mast are the boxes in colony_mine.tscn. Mine interactions use
## proximity. Reserve the whole approach to each pad, either lift state, the board and tent.
func _clearance(path: String, corners: PackedVector3Array, blocks: Array[Transform3D]) -> String:
	var hub: bool = path in HUB
	var grid: PackedStringArray = MineDepth.hub_grid() if hub else MineDepth.old_floor(0)["grid"]
	var bounds: AABB = _stone._bounds(corners)
	var footprint := Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)
	var reserved: Dictionary[String, Rect2] = {
		HUB[0]: _rect(MineDepth.crate_position(), Vector2(0.72, 0.53)),
		HUB[1]: _rect(MineDepth.fan_crate_position(), Vector2(0.39, 0.33)),
		HUB[2]: _rect(MineCrawl.hub_position(), Vector2(0.9, 0.9)),
		HUB[3]: _rect(VentMaze.hub_position(), Vector2(0.9, 0.9)),
		"Shaft": _rect(MineDepth.hatch_position(), Vector2(2.02, 2.02)),
		"Lift": _rect(ZoneDepth.lift_position(0), Vector2(1.9, 1.5)),
		"Board": _rect(MineDepth.sign_position(), Vector2(1.07, 0.17)),
		"Camp": _rect(Camp.position(MineDepth.ZONE), CampProps.FOOTPRINT_M * 0.5),
		"Winch": _rect(TunnelRock.at_in(MineDepth.hub_grid(), MineDepth.WINCH_CELL), Vector2(1.5, 1.5)),
		"Exit": Rect2(-3.5, 25.4, 4.0, 4.0),
		"Mast": Rect2(-5.4, 24.2, 0.8, 0.8),
		"Rover": Rect2(-2.3, 21.3, 1.6, 2.4),
	}
	if not hub:
		var sizes: Array[Vector2] = [Vector2(0.28, 0.28), Vector2(0.125, 0.37), Vector2(0.125, 0.205),
			Vector2(0.42, 0.32), Vector2(0.42, 0.35), Vector2(0.42, 0.35)]
		reserved.clear()
		for i: int in BELOW.size():
			reserved[BELOW[i]] = _rect(TunnelRock.at_in(grid, CELLS[i]), sizes[i])
	for other: String in reserved:
		if other != path and footprint.intersects(reserved[other].grow(Walker.RADIUS_M)):
			return "Crowds %s at %s." % [other, footprint]
	if reserved.has(path):
		if path in [HUB[2], HUB[3]] and bounds.end.y > 0.15 + EPS:
			return "Walkable cover stands too high at %s." % bounds.end
		if not reserved[path].grow(EPS).encloses(footprint) or bounds.end.y >= 1.0:
			return "Outside its old floor space or at head height %s." % bounds
	else:
		var keep := ZoneScatter.zone_keep_clear(MineDepth.ZONE, 0, {}, 0, 0)
		for cell: Vector2i in ZoneScatter.floor_cells(grid):
			if footprint.intersects(_rect(TunnelRock.at_in(grid, cell), Vector2.ONE * TunnelRock.CELL_M * 0.5)) and not keep.has(cell):
				return "Clutter can spawn under the fitting at %s." % cell
		if keep.has(Vector2i(8, 13)) or keep.has(Vector2i(11, 13)):
			return "The shelf cleared clutter beside it."
		# The two rails face inward from x = -15 and z = 6. A capsule can approach
		# to 0.29 m (TunnelWalker.clear_on_floor). Test the posts and brackets too.
		var west: bool = path == "Decor/ShiftPegs"
		var problem: String = _supports(corners, blocks, west)
		if problem != "":
			return problem
		for point: Vector3 in corners:
			var gap: float = point.x + 15.0 if west else point.z - 6.0
			if gap < 0.0 or gap > 1.05 or (point.y <= 1.8 and gap > Walker.RADIUS_M - 0.01):
				return "Wall dressing in rock or in the walking lane at %s." % point
	for point: Vector3 in corners:
		if not _floor(grid, point):
			return "Crosses a rock wall at %s." % point
	return ""


func _inspect(first: Node3D, second: Node3D) -> String:
	for kind: String in ["Light3D", "CollisionObject3D", "CollisionShape3D", "CollisionPolygon3D"]:
		if not first.find_children("*", kind, true, false).is_empty():
			return "The art added a %s." % kind
	var counts: Dictionary[Mesh, int] = {}
	var cost: Dictionary[String, int] = {}
	var size: Dictionary[String, Vector3] = {}
	var blocks: Array[Transform3D] = _hub_blocks()
	for path: String in HUB + BELOW:
		var root: Node = first.get_node_or_null(path)
		if root == null:
			return "Missing %s." % path
		var pieces: Array[MeshInstance3D] = _pieces(root)
		var expected: int = 6 if path == BELOW[3] else (3 if path in [BELOW[4], BELOW[5]] else 1)
		if pieces.size() != expected:
			return "%s has %d meshes." % [path, pieces.size()]
		var corners := PackedVector3Array()
		for piece: MeshInstance3D in pieces:
			var again: MeshInstance3D = second.get_node_or_null(first.get_path_to(piece)) as MeshInstance3D
			if again == null or again.mesh != piece.mesh or not again.global_transform.is_equal_approx(piece.global_transform):
				return "%s did not reuse its mesh and placement." % path
			var issue: String = _faces(piece.mesh as ArrayMesh)
			if issue != "":
				return "%s/%s: %s" % [path, piece.name, issue]
			counts[piece.mesh] = counts.get(piece.mesh, 0) + 1
			corners.append_array(piece.global_transform * piece.mesh.get_faces())
		cost[path] = corners.size() / 3
		size[path] = _stone._bounds(corners).size
		var problem: String = _seating(corners)
		if problem == "":
			problem = _clearance(path, corners, blocks)
		if problem != "":
			return "%s: %s" % [path, problem]
	# Catch duplicate builds even when add_child renamed a second copy.
	for piece: MeshInstance3D in _pieces(first):
		if counts.has(piece.mesh):
			counts[piece.mesh] -= 1
			if counts[piece.mesh] < 0:
				return "Extra copy of %s." % piece.name
	if size[BELOW[1]].z < size[BELOW[2]].z + 0.08 or size[BELOW[1]].y < size[BELOW[2]].y + 0.045:
		return "The two loose leads must stand out from the capped charge."
	var hub_cost: int = 0
	for path: String in HUB:
		hub_cost += cost[path]
	# Even charging every find slot for the most costly new model.
	var below_cost: int = cost[BELOW[0]] + MineDepth.CHARGE_IDS.size() * maxi(cost[BELOW[1]], cost[BELOW[2]])
	below_cost += MineDepth.find_count() * maxi(cost[BELOW[3]], maxi(cost[BELOW[4]], cost[BELOW[5]]))
	if maxi(hub_cost, below_cost) >= LIMIT:
		return "New triangles in hub %d, on a floor %d." % [hub_cost, below_cost]
	return ""


func test_colony_mine_art_is_shared_supported_and_clear_of_the_way() -> String:
	var first: Node3D = _build()
	var second: Node3D = _build()
	var problem: String = _inspect(first, second)
	first.free()
	second.free()
	return problem
