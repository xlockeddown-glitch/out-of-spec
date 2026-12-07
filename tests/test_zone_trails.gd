extends RefCounted
## Slice 210: the faint trail in the four rock zones, from the seed and the zone's grid only.

const SEEDS: Array[int] = [0, 7, 99, 424242]
const DAYS: Array[int] = [1, 2]
const FAR_FROM_TARGET_M := ZoneTrail.CLEAR_M + ZoneTrail.STEP_M * 3.0


## Every (zone, depth) the trail covers: the hub and each depth.
func _places() -> Array[Array]:
	var out: Array[Array] = []
	for zone: String in ZoneTrails.ZONES:
		for depth: int in range(0, ZoneDepth.max_depth_of(zone) + 1):
			out.append([zone, depth])
	return out


func _world(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func test_every_rock_zone_has_a_trail_at_every_depth() -> String:
	for place: Array in _places():
		var marks: Array[Dictionary] = ZoneTrails.markers(place[0], place[1], 424242, 1)
		if marks.size() < 3:
			return "%s depth %d has only %d trail dashes." % [place[0], place[1], marks.size()]
	return ""


func test_trail_is_deterministic_per_seed() -> String:
	var seen: Array[PackedByteArray] = []
	for world_seed: int in SEEDS:
		for place: Array in _places():
			var one: PackedByteArray = var_to_bytes(ZoneTrails.markers(place[0], place[1], world_seed, 1))
			var two: PackedByteArray = var_to_bytes(ZoneTrails.markers(place[0], place[1], world_seed, 1))
			if one != two:
				return "%s depth %d trail changed between two builds for seed %d." % [place[0], place[1], world_seed]
		seen.append(var_to_bytes(ZoneTrails.markers(MineDepth.ZONE, 0, world_seed, 1)))
	for index: int in range(1, seen.size()):
		if seen[index] == seen[0]:
			return "The mine hub trail ignores the seed (seed %d matches seed %d)." % [SEEDS[index], SEEDS[0]]
	return ""


func _built_transforms(zone: String, depth: int, world_seed: int, day: int) -> Array[Transform3D]:
	var root := Node3D.new()
	var node: MultiMeshInstance3D = ZoneTrails.add(root, zone, depth, world_seed, day)
	var out: Array[Transform3D] = node.get_meta(&"dashes")
	root.free()
	return out


func test_host_and_guest_build_the_same_trail() -> String:
	var held_zone: String = ZoneDepth.local_zone
	var held_depth: int = ZoneDepth.local_depth
	var held_layout: Dictionary = ZoneDepth.local_layout
	var problem := ""
	for place: Array in _places():
		var host: Array[Transform3D] = _built_transforms(place[0], place[1], 99, 2)
		# The guest's screen holds other runtime state (another depth, a stale layout): the trail must not read it.
		ZoneDepth.local_zone = ZoneDepth.ZONE
		ZoneDepth.local_depth = 3
		ZoneDepth.local_layout = {"grid": PackedStringArray(["#"]), "rooms": [Rect2i(0, 0, 1, 1)], "finds": []}
		var guest: Array[Transform3D] = _built_transforms(place[0], place[1], 99, 2)
		ZoneDepth.local_zone = held_zone
		ZoneDepth.local_depth = held_depth
		ZoneDepth.local_layout = held_layout
		if host.is_empty() or host != guest:
			problem = "%s depth %d: host and guest trails differ." % [place[0], place[1]]
			break
	ZoneDepth.local_zone = held_zone
	ZoneDepth.local_depth = held_depth
	ZoneDepth.local_layout = held_layout
	return problem


func test_routes_reach_the_entrance_lift_and_chambers() -> String:
	for world_seed: int in SEEDS:
		for place: Array in _places():
			var zone: String = place[0]
			var depth: int = place[1]
			var layout_data: Dictionary = ZoneTrails.layout_of(zone, depth, world_seed, 1)
			var grid: PackedStringArray = ZoneTrails.grid_of(zone, depth, layout_data)
			var entrance: Vector3 = TunnelRock.at_in(grid, ZoneTrails.entrance_cell(grid))
			var routes: Array = ZoneTrails.routes(zone, depth, world_seed, 1)
			var tree: Dictionary = ZoneTrails.tree_from(grid, ZoneTrails.entrance_cell(grid))
			var targets: Array[Vector2i] = ZoneTrails.target_cells(zone, depth, grid, layout_data, tree)
			if depth == 0 or ZoneDepth.is_lift_depth(depth, zone):
				var lift_cell: Vector2i = ZoneDepth.HUB_LIFT_CELL if depth <= 0 else ZoneDepth.LIFT_CELL
				if not lift_cell in targets:
					return "%s depth %d seed %d: the trail does not reach the lift." % [zone, depth, world_seed]
			if ZoneDepth.has_way_down(depth) and not ZoneDepth.hatch_cell(depth) in targets:
				return "%s depth %d seed %d: the trail does not reach the way down." % [zone, depth, world_seed]
			if depth > 0:
				var chambers := 0
				for target: Vector2i in targets:
					for room: Rect2i in layout_data["rooms"]:
						if room.has_point(target):
							chambers += 1
				if chambers < (layout_data["rooms"] as Array).size() - _unreachable_rooms(layout_data, tree):
					return "%s depth %d seed %d: a reachable chamber has no trail." % [zone, depth, world_seed]
			for route: Array in routes:
				if (route[0] as Vector3) != entrance:
					return "%s depth %d seed %d: a route does not start at the way in." % [zone, depth, world_seed]
	return ""


func _unreachable_rooms(layout_data: Dictionary, tree: Dictionary) -> int:
	var lost := 0
	for room: Rect2i in layout_data["rooms"]:
		var any := false
		for y: int in range(room.position.y, room.end.y):
			for x: int in range(room.position.x, room.end.x):
				any = any or tree.has(Vector2i(x, y))
		if not any:
			lost += 1
	return lost


func test_dashes_run_along_the_routes_to_each_target() -> String:
	for world_seed: int in SEEDS:
		for place: Array in _places():
			var marks: Array[Dictionary] = ZoneTrails.markers(place[0], place[1], world_seed, 1)
			for route: Array in ZoneTrails.routes(place[0], place[1], world_seed, 1):
				var end: Vector3 = route[route.size() - 1]
				var nearest := INF
				for mark: Dictionary in marks:
					nearest = minf(nearest, _world(mark["at"]).distance_to(_world(end)))
				if nearest > FAR_FROM_TARGET_M:
					return "%s depth %d seed %d: the nearest dash is %.1f m from a route end." % [place[0], place[1], world_seed, nearest]
	return ""


func test_routes_are_floor_steps_and_the_zone_stays_reachable() -> String:
	for world_seed: int in SEEDS:
		for place: Array in _places():
			var zone: String = place[0]
			var depth: int = place[1]
			var layout_data: Dictionary = ZoneTrails.layout_of(zone, depth, world_seed, 1)
			var grid: PackedStringArray = ZoneTrails.grid_of(zone, depth, layout_data)
			var tree: Dictionary = ZoneTrails.tree_from(grid, ZoneTrails.entrance_cell(grid))
			for target: Vector2i in ZoneTrails.target_cells(zone, depth, grid, layout_data, tree):
				var cells: Array[Vector2i] = ZoneTrails.cells_to(tree, target)
				for index: int in cells.size():
					if not ZoneTrails.is_floor(grid, cells[index]):
						return "%s depth %d seed %d: a route crosses rock." % [zone, depth, world_seed]
					if index > 0 and absi(cells[index].x - cells[index - 1].x) + absi(cells[index].y - cells[index - 1].y) != 1:
						return "%s depth %d seed %d: a route skips a cell." % [zone, depth, world_seed]
			# The trail adds no obstacle, so the existing rule stands: every find is reachable from the start.
			# (The Aquifer's finds may lie past water a pump clears, so it is judged by its own checks.)
			var reach: Array[Vector2i] = ZoneDepth.reachable(grid, layout_data.get("start", ZoneDepth.START_CELL))
			for find: Dictionary in layout_data.get("finds", []) if zone != AquiferDepth.ZONE else []:
				if not find["cell"] in reach:
					return "%s depth %d seed %d: a find is cut off." % [zone, depth, world_seed]
	return ""


func test_dashes_stay_on_floor_and_off_props() -> String:
	for world_seed: int in SEEDS:
		for place: Array in _places():
			var zone: String = place[0]
			var depth: int = place[1]
			var layout_data: Dictionary = ZoneTrails.layout_of(zone, depth, world_seed, 1)
			var grid: PackedStringArray = ZoneTrails.grid_of(zone, depth, layout_data)
			var avoid: Array[Vector3] = ZoneTrails.avoid_points(zone, depth, world_seed, 1)
			for mark: Dictionary in ZoneTrails.markers(zone, depth, world_seed, 1):
				var at: Vector3 = mark["at"]
				var half: Vector2 = Vector2(cos(float(mark["yaw"])), -sin(float(mark["yaw"]))) * float(mark["length"]) * 0.5
				for end: Vector2 in [_world(at) - half, _world(at), _world(at) + half]:
					if not ZoneTrails.is_floor(grid, ZoneTrails.cell_at(grid, Vector3(end.x, 0.0, end.y))):
						return "%s depth %d seed %d: a dash reaches into rock." % [zone, depth, world_seed]
				for point: Vector3 in avoid:
					if _world(at).distance_to(_world(point)) < ZoneTrail.CLEAR_M - 0.001:
						return "%s depth %d seed %d: a dash lies on a prop." % [zone, depth, world_seed]
				if float(mark["width"]) > 0.3 or float(mark["length"]) > 1.2:
					return "A dash is wide enough to read as an obstacle."
	return ""


func test_trail_is_visual_only_and_faint() -> String:
	var root := Node3D.new()
	var node: MultiMeshInstance3D = ZoneTrails.add(root, MineDepth.ZONE, 0, 7, 1)
	var solid: Array[Node] = root.find_children("*", "CollisionObject3D", true, false)
	var colour: Color = ((node.multimesh.mesh as BoxMesh).material as StandardMaterial3D).albedo_color
	var energy: float = ((node.multimesh.mesh as BoxMesh).material as StandardMaterial3D).emission_energy_multiplier
	var height: float = (node.multimesh.mesh as BoxMesh).size.y
	root.free()
	if not solid.is_empty():
		return "The trail has collision."
	if colour.a > 0.4 or energy >= LiftBeacon.EMISSION_ENERGY * 0.5 or height > 0.05:
		return "The trail is not faint and flat."
	return ""


func test_other_zones_have_no_rock_trail() -> String:
	var root := Node3D.new()
	var node: MultiMeshInstance3D = ZoneTrails.add(root, "valles_marineris", 1, 7, 1)
	var count: int = root.get_child_count()
	root.free()
	if node != null or count != 0:
		return "A zone outside the four rock zones got a rock trail."
	return ""


# --- ZoneTrail, the general helper slice 211 reuses -----------------------------

func _straight() -> Array:
	return [[Vector3(0.0, 0.0, 0.0), Vector3(12.0, 0.0, 0.0), Vector3(12.0, 0.0, 9.0)]]


func test_helper_plan_is_deterministic_and_seeded() -> String:
	var one: Array[Dictionary] = ZoneTrail.plan(_straight(), 5)
	if one.is_empty() or var_to_bytes(one) != var_to_bytes(ZoneTrail.plan(_straight(), 5)):
		return "ZoneTrail.plan is empty or not deterministic."
	if var_to_bytes(one) == var_to_bytes(ZoneTrail.plan(_straight(), 6)):
		return "ZoneTrail.plan ignores its seed."
	return ""


func test_helper_keeps_off_avoided_points_and_drops_duplicates() -> String:
	var plain: Array[Dictionary] = ZoneTrail.plan(_straight(), 5)
	var avoid: Array[Vector3] = [Vector3(6.0, 0.0, 0.0)]
	for mark: Dictionary in ZoneTrail.plan(_straight(), 5, avoid):
		if _world(mark["at"]).distance_to(Vector2(6.0, 0.0)) < ZoneTrail.CLEAR_M - 0.001:
			return "A dash lies on an avoided point."
	var twice: Array[Dictionary] = ZoneTrail.plan(_straight() + _straight(), 5)
	if twice.size() != plain.size():
		return "A repeated route doubled its dashes."
	return ""


func test_helper_ground_callable_lifts_dashes() -> String:
	var root := Node3D.new()
	var marks: Array[Dictionary] = ZoneTrail.plan(_straight(), 5)
	var node: MultiMeshInstance3D = ZoneTrail.build(root, marks, func(_at: Vector2) -> float: return 2.0)
	var lifted: bool = (node.get_meta(&"dashes") as Array[Transform3D])[0].origin.y > 2.0
	root.free()
	return "" if lifted else "ZoneTrail.build ignored its ground callable."
