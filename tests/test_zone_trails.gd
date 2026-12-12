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
		for day: int in DAYS:
			if var_to_bytes(ZoneTrails.markers(IceDepth.ZONE, 2, world_seed, day)) != var_to_bytes(ZoneTrails.markers(IceDepth.ZONE, 2, world_seed, day)):
				return "Ice depth 2 trail changed between two builds on day %d." % day
		seen.append(var_to_bytes(ZoneTrails.markers(MineDepth.ZONE, 0, world_seed, 1)))
	for index: int in range(1, seen.size()):
		if seen[index] == seen[0]:
			return "The mine hub trail ignores the seed (seed %d matches seed %d)." % [SEEDS[index], SEEDS[0]]
	return ""


func _built_transforms(zone: String, depth: int, world_seed: int, day: int) -> Array[Transform3D]:
	var root := Node3D.new()
	var node: MultiMeshInstance3D = ZoneTrails.add(root, zone, depth, world_seed, day)
	var count: int = node.multimesh.instance_count
	root.free()
	var marks: Array[Dictionary] = ZoneTrails.markers(zone, depth, world_seed, day)
	if count != marks.size():
		return []
	return ZoneTrail.transforms(marks)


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
	var held_seed: int = GameState.world_seed
	var problem: String = _routes_reach_the_entrance_lift_and_chambers()
	GameState.world_seed = held_seed
	return problem


func _routes_reach_the_entrance_lift_and_chambers() -> String:
	for world_seed: int in SEEDS:
		GameState.world_seed = world_seed  # the hub outlines and trails follow the farm seed
		for place: Array in _places():
			var zone: String = place[0]
			var depth: int = place[1]
			var layout_data: Dictionary = ZoneTrails.layout_of(zone, depth, world_seed, 1)
			var grid: PackedStringArray = ZoneTrails.grid_of(zone, depth, layout_data)
			var entrance: Vector3 = TunnelRock.at_in(grid, ZoneTrails.entrance_cell(grid))
			var routes: Array = ZoneTrails.routes(zone, depth, world_seed, 1)
			var tree: Dictionary = ZoneTrails.tree_of(zone, depth, layout_data, grid)
			var targets: Array[Vector2i] = ZoneTrails.target_cells(zone, depth, grid, layout_data, tree)
			if ZoneTrails.has_lift(zone, depth):
				var lift_cell: Vector2i = ZoneDepth.HUB_LIFT_CELL if depth <= 0 else ZoneDepth.LIFT_CELL
				if not lift_cell in targets:
					return "%s depth %d seed %d: the trail does not reach the lift." % [zone, depth, world_seed]
			if ZoneTrails.has_way_down(zone, depth) and not ZoneDepth.hatch_cell(depth, zone) in targets:
				return "%s depth %d seed %d: the trail does not reach the way down." % [zone, depth, world_seed]
			if depth > 0:
				for room: Rect2i in layout_data["rooms"]:
					if _unreachable_room(room, tree):
						continue
					var served := false
					for target: Vector2i in targets:
						served = served or room.has_point(target)
					if not served:
						return "%s depth %d seed %d: a reachable chamber has no trail." % [zone, depth, world_seed]
			for route: Array in routes:
				if (route[0] as Vector3) != entrance:
					return "%s depth %d seed %d: a route does not start at the way in." % [zone, depth, world_seed]
	return ""


func _unreachable_room(room: Rect2i, tree: Dictionary) -> bool:
	for y: int in range(room.position.y, room.end.y):
		for x: int in range(room.position.x, room.end.x):
			if tree.has(Vector2i(x, y)):
				return false
	return true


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
			var tree: Dictionary = ZoneTrails.tree_of(zone, depth, layout_data, grid)
			for target: Vector2i in ZoneTrails.target_cells(zone, depth, grid, layout_data, tree):
				var cells: Array[Vector2i] = ZoneTrails.cells_to(tree, target)
				for index: int in cells.size():
					if not ZoneTrails.is_floor(grid, cells[index]):
						return "%s depth %d seed %d: a route crosses rock." % [zone, depth, world_seed]
					if index > 0 and absi(cells[index].x - cells[index - 1].x) + absi(cells[index].y - cells[index - 1].y) != 1:
						return "%s depth %d seed %d: a route skips a cell." % [zone, depth, world_seed]
			# The trail adds no obstacle, so the existing rule stands: every find is reachable from the start.
			# Drawing the trail changes no grid and adds no collision, and its dashes sit on that same floor.
			var root := Node3D.new()
			ZoneTrails.add(root, zone, depth, world_seed, 1)
			var solid: int = root.find_children("*", "CollisionObject3D", true, false).size()
			root.free()
			if solid > 0 or ZoneTrails.grid_of(zone, depth, ZoneTrails.layout_of(zone, depth, world_seed, 1)) != grid:
				return "%s depth %d seed %d: the trail changed the grid or added collision." % [zone, depth, world_seed]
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


func test_dashes_keep_clear_of_the_small_scatter() -> String:
	var scattered := 0
	var would_hit := 0
	for world_seed: int in SEEDS:
		for place: Array in _places():
			var zone: String = place[0]
			var depth: int = place[1]
			var layout_data: Dictionary = ZoneTrails.layout_of(zone, depth, world_seed, 1)
			# What the scene's _add_scatter draws, read from ZoneScatter and not through ZoneTrails.
			var points: Array[Vector2] = []
			for prop: Dictionary in ZoneScatter.zone_props(zone, depth, world_seed, 1, layout_data):
				points.append(_world(ZoneScatter.world_position(prop)))
			scattered += points.size()
			var marks: Array = ZoneTrails.markers(zone, depth, world_seed, 1)
			if marks.is_empty():
				return "%s depth %d seed %d: no trail markers to check." % [zone, depth, world_seed]
			for mark: Dictionary in marks:
				if _within(mark, points, ZoneTrail.SMALL_CLEAR_M - 0.001):
					return "%s depth %d seed %d: scatter sits on the trail at %s." % [zone, depth, world_seed, mark["at"]]
			# The same plan with the scatter not avoided, to show the check above has something to catch.
			var open: Array[Dictionary] = ZoneTrail.plan(ZoneTrails.routes(zone, depth, world_seed, 1),
					ZoneDepth.stream(world_seed, zone, depth, 1), ZoneTrails.avoid_points(zone, depth, world_seed, 1))
			for mark: Dictionary in open:
				if _within(mark, points, ZoneTrail.SMALL_CLEAR_M - 0.001):
					would_hit += 1
	if scattered == 0:
		return "No scatter was found, so nothing was checked."
	if would_hit == 0:
		return "No dash would come near the scatter anyway, so this check cannot fail."
	return ""


func _within(mark: Dictionary, points: Array[Vector2], radius: float) -> bool:
	var at: Vector2 = _world(mark["at"])
	return points.any(func(point: Vector2) -> bool: return at.distance_to(point) < radius)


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


func test_zones_without_a_grid_have_no_grid_trail() -> String:
	var root := Node3D.new()
	var node: MultiMeshInstance3D = ZoneTrails.add(root, "phobos", 0, 7, 1)
	var count: int = root.get_child_count()
	root.free()
	if node != null or count != 0:
		return "A zone without a grid trail got one."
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
	# One point on the line and one off it (where the sideways jitter could push a dash inside the radius).
	var avoid: Array[Vector3] = [Vector3(6.0, 0.0, 0.0), Vector3(2.0, 0.0, 2.05)]
	var kept: Array[Dictionary] = ZoneTrail.plan(_straight(), 5, avoid)
	if kept.size() >= plain.size():
		return "Avoided points dropped no dash."
	for mark: Dictionary in kept:
		for point: Vector3 in avoid:
			if _world(mark["at"]).distance_to(_world(point)) < ZoneTrail.CLEAR_M - 0.001:
				return "A dash lies on an avoided point."
	for first: int in kept.size():
		for second: int in range(first + 1, kept.size()):
			if _world(kept[first]["at"]).distance_to(_world(kept[second]["at"])) < ZoneTrail.MIN_GAP_M - 0.001:
				return "Two dashes are closer than the minimum gap."
	var twice: Array[Dictionary] = ZoneTrail.plan(_straight() + _straight(), 5)
	if twice.size() != plain.size():
		return "A repeated route doubled its dashes."
	var small: Array[Vector3] = [Vector3(6.0, 0.0, 0.0)]
	if ZoneTrail.plan(_straight(), 5, [], ZoneTrail.CLEAR_M, small).size() >= plain.size():
		return "A small avoid point dropped no dash."
	return ""


func test_helper_cells_to_and_empty_inputs_are_safe() -> String:
	if not ZoneTrails.cells_to({Vector2i.ZERO: Vector2i.ZERO}, Vector2i(5, 5)).is_empty():
		return "cells_to returned a route to a cell outside the tree."
	if not ZoneTrail.plan([], 1).is_empty():
		return "An empty route list gave dashes."
	var root := Node3D.new()
	var node: MultiMeshInstance3D = ZoneTrail.build(root, [])
	var empty: bool = node.multimesh.instance_count == 0
	root.free()
	return "" if empty else "An empty trail drew dashes."


func test_helper_build_draws_one_instance_per_marker() -> String:
	var marks: Array[Dictionary] = ZoneTrail.plan(_straight(), 5)
	var root := Node3D.new()
	var node: MultiMeshInstance3D = ZoneTrail.build(root, marks)
	var same: bool = node.multimesh.instance_count == marks.size() and ZoneTrail.transforms(marks).size() == marks.size()
	root.free()
	return "" if same else "ZoneTrail.build did not draw one instance per marker."


## Ground that rises 0.5 m per metre east, and a dash's transform on it.
func test_helper_tilts_dashes_to_a_slope() -> String:
	var ground := func(at: Vector2) -> float: return 100.0 + at.x * 0.5
	var marks: Array[Dictionary] = [{"at": Vector3(10.0, ZoneTrail.HEIGHT_M, 4.0), "yaw": 0.0, "length": 1.0, "width": 0.2}]
	var tilted: Transform3D = ZoneTrail.transforms(marks, ground)[0]
	var level: Transform3D = ZoneTrail.transforms(marks)[0]
	if absf(tilted.origin.y - (105.0 + ZoneTrail.HEIGHT_M)) > 0.001 or absf(tilted.origin.x - 10.0) > 0.001 or absf(tilted.origin.z - 4.0) > 0.001:
		return "A dash on a slope is not at the ground's height under its own x and z."
	var rise: float = tilted.basis.x.normalized().y
	if absf(rise - sin(atan(0.5))) > 0.01:
		return "A dash does not tilt along an east-rising slope (rise %.3f)." % rise
	if absf(tilted.basis.z.normalized().y) > 0.01 or tilted.basis.y.normalized().y > 0.95 or tilted.basis.y.normalized().x > -0.1:
		return "A dash's normal does not lean away from the rising side."
	if not level.basis.is_equal_approx(Basis(Vector3.UP, 0.0) * Basis.from_scale(Vector3(1.0, 1.0, 0.2))):
		return "Level dashes changed."
	# Ground rising to the south (+z) tilts across the dash instead.
	var across := func(at: Vector2) -> float: return at.y * 0.3
	var side: Transform3D = ZoneTrail.transforms(marks, across)[0]
	if absf(side.basis.x.normalized().y) > 0.01 or absf(side.basis.z.normalized().y) < 0.1:
		return "A dash does not tilt across a north-south slope."
	return ""


func test_helper_indexes_nothing_without_a_clearance() -> String:
	var points: Array[Vector3] = [Vector3(6.0, 0.0, 0.0)]
	for size: float in [0.0, -1.0]:
		if not ZoneTrail._index(points, size).is_empty():
			return "A clearance of %.1f indexed points." % size
		var here: Array[Vector2] = [Vector2.ZERO]
		if ZoneTrail._near({Vector2i.ZERO: here}, size, Vector2.ZERO, 1.0):
			return "A bucket size of %.1f found a point near." % size
		if ZoneTrail._near({Vector2i.ZERO: here}, 1.0, Vector2.ZERO, size):
			return "A radius of %.1f found a point near." % size
		if ZoneTrail.plan(_straight(), 5, points, size) != ZoneTrail.plan(_straight(), 5):
			return "A clearance of %.1f dropped dashes." % size
	return ""


func _in_room(routes: Array, grid: PackedStringArray, room: Rect2i) -> bool:
	return routes.any(func(route: Array) -> bool:
		return route.any(func(at: Vector3) -> bool: return room.has_point(ZoneTrails.cell_at(grid, at))))


func test_no_trail_enters_a_rockfall_room_until_it_is_shored() -> String:
	for world_seed: int in SEEDS:
		for depth: int in range(1, MineDepth.MAX_DEPTH + 1):
			var data: Dictionary = ZoneTrails.layout_of(MineDepth.ZONE, depth, world_seed, 1)
			var grid: PackedStringArray = data["grid"]
			for fall: Dictionary in data["rockfalls"]:
				var room: Rect2i = data["rooms"][fall["room"]]
				var where := "mine depth %d seed %d room %d" % [depth, world_seed, fall["room"]]
				if _in_room(ZoneTrails.routes(MineDepth.ZONE, depth, world_seed, 1), grid, room):
					return "%s: a trail enters the sealed room." % where
				for mark: Dictionary in ZoneTrails.markers(MineDepth.ZONE, depth, world_seed, 1):
					if room.has_point(ZoneTrails.cell_at(grid, mark["at"])):
						return "%s: a dash lies in the sealed room." % where
				if not _in_room(ZoneTrails.routes(MineDepth.ZONE, depth, world_seed, 1, {"shored": [fall["id"]]}), grid, room):
					return "%s: no trail into the shored room." % where
	return ""


func test_trail_follows_drained_pools() -> String:
	var changed := 0
	for world_seed: int in SEEDS:
		for depth: int in range(1, AquiferDepth.MAX_DEPTH + 1):
			var drained: Array = []
			for plain: String in AquiferDepth.POOL_IDS:
				drained.append(AquiferDepth.storage_id(depth, plain))
			var state := {"drained": drained}
			var wet: Dictionary = ZoneTrails.layout_of(AquiferDepth.ZONE, depth, world_seed, 1)
			var dry: Dictionary = ZoneTrails.layout_of(AquiferDepth.ZONE, depth, world_seed, 1, state)
			if dry["grid"] != AquiferDepth.layout(world_seed, depth, 1, drained)["grid"]:
				return "Aquifer depth %d seed %d: the trail is not planned on the drained layout." % [depth, world_seed]
			if wet["grid"] != dry["grid"] and ZoneTrails.routes(AquiferDepth.ZONE, depth, world_seed, 1) != ZoneTrails.routes(AquiferDepth.ZONE, depth, world_seed, 1, state):
				changed += 1
	return "" if changed > 0 else "Draining the pools never changed a route."


## The state comes from the synced record, and adding again replaces the trail.
func test_state_comes_from_the_synced_records() -> String:
	var held: Dictionary = GameState.rooms_shored.duplicate(true)
	var data: Dictionary = ZoneTrails.layout_of(MineDepth.ZONE, 1, 7, 1)
	var id: String = data["rockfalls"][0]["id"]
	GameState.rooms_shored = {MineDepth.ZONE: {"day": 1, "ids": [MineDepth.storage_id(1, id)]}}
	var state: Dictionary = ZoneTrails.state_today(MineDepth.ZONE, 1, 1)
	var expected: Array = MineDepth.shored_today(GameState.rooms_shored, 1, 1)
	GameState.rooms_shored = held
	if expected != [id] or state != {"shored": [id]}:
		return "The trail's state does not come from rooms_shored: %s." % [state]
	var root := Node3D.new()
	ZoneTrails.add(root, MineDepth.ZONE, 1, 7, 1)
	var node: MultiMeshInstance3D = ZoneTrails.add(root, MineDepth.ZONE, 1, 7, 1, state)
	var ok: bool = root.get_child_count() == 1 and node.name == &"ZoneTrail" \
			and node.multimesh.instance_count == ZoneTrails.markers(MineDepth.ZONE, 1, 7, 1, state).size()
	root.free()
	return "" if ok else "A redraw did not replace the trail."


func test_basalt_and_aquifer_state_come_from_the_synced_records() -> String:
	var held_basalt: Dictionary = GameState.basalt_cleared.duplicate(true)
	var held_pools: Dictionary = GameState.pools_drained.duplicate(true)
	GameState.basalt_cleared = {}
	GameState.pools_drained = {}
	var blocked: Dictionary = ZoneTrails.state_today(ZoneDepth.ZONE, 1, 1)
	var wet: Dictionary = ZoneTrails.state_today(AquiferDepth.ZONE, 1, 1)
	GameState.basalt_cleared = {ZoneDepth.ZONE: {"day": 1, "ids": [ZoneDepth.basalt_storage_id(1)]}}
	var id: String = AquiferDepth.storage_id(1, AquiferDepth.POOL_IDS[0])
	GameState.pools_drained = {AquiferDepth.ZONE: {"day": 1, "ids": [id]}}
	var cleared: Dictionary = ZoneTrails.state_today(ZoneDepth.ZONE, 1, 1)
	var drained: Dictionary = ZoneTrails.state_today(AquiferDepth.ZONE, 1, 1)
	var expected: Array = AquiferDepth.drained_today(GameState.pools_drained, 1)
	GameState.basalt_cleared = held_basalt
	GameState.pools_drained = held_pools
	if blocked != {"cleared": false} or cleared != {"cleared": true}:
		return "The basalt state does not come from basalt_cleared: %s, %s." % [blocked, cleared]
	if expected.is_empty() or wet != {"drained": []} or drained != {"drained": expected}:
		return "The pools' state does not come from pools_drained: %s, %s." % [wet, drained]
	return ""


## The first [seed, depth] whose trail has another number of dashes once `state` is given, so a
## redraw from the wrong state shows. [] if there is none.
func _telling_place(zone: String, state_of: Callable) -> Array:
	for world_seed: int in range(0, 200):
		for depth: int in range(1, ZoneDepth.max_depth_of(zone) + 1):
			var state: Dictionary = state_of.call(world_seed, depth)
			if not state.is_empty() and ZoneTrails.markers(zone, depth, world_seed, 1, state).size() != ZoneTrails.markers(zone, depth, world_seed, 1).size():
				return [world_seed, depth]
	return []


## Builds the real zone scene with nothing shored or cleared, then calls its own redraw with a state
## the synced record does not hold yet: the one trail drawn must follow the argument.
func _redraw_follows(path: String, zone: String, method: String, argument_of: Callable, state_of: Callable) -> String:
	var place: Array = _telling_place(zone, state_of)
	if place.is_empty():
		return "%s: no place where the state changes the trail." % zone
	var world_seed: int = place[0]
	var depth: int = place[1]
	var held: Array = [GameClock.elapsed_days, GameState.world_seed, GameState.rover_zone, GameState.rover_depth,
			GameState.rover_lent, GameState.rooms_shored, GameState.basalt_cleared, ZoneDepth.local_zone,
			ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.arrive_pending]
	GameClock.elapsed_days = 0.25
	var day: int = GameClock.get_day_index()
	GameState.set_world_seed(world_seed)
	GameState.rover_zone = zone
	GameState.rover_depth = depth
	GameState.rover_lent = true
	GameState.rooms_shored = {}
	GameState.basalt_cleared = {}
	ZoneDepth.local_zone = zone
	ZoneDepth.local_depth = depth
	ZoneDepth.local_layout = ZoneTrails.layout_of(zone, depth, world_seed, day)
	ZoneDepth.arrive_pending = false
	var argument: Variant = argument_of.call(world_seed, depth)
	var scene: Node = (load(path) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	var world: Node = scene.get_node("WorldView/WorldViewport/World")
	var before: int = (world.get_node("ZoneTrail") as MultiMeshInstance3D).multimesh.instance_count
	scene.call(method, argument)
	var after: int = (world.get_node("ZoneTrail") as MultiMeshInstance3D).multimesh.instance_count
	var trails: int = world.find_children("ZoneTrail*", "MultiMeshInstance3D", false, false).size()
	var shut: int = ZoneTrails.markers(zone, depth, world_seed, day).size()
	var open: int = ZoneTrails.markers(zone, depth, world_seed, day, state_of.call(world_seed, depth)).size()
	scene.free()
	GameClock.elapsed_days = held[0]
	GameState.set_world_seed(held[1])
	GameState.rover_zone = held[2]
	GameState.rover_depth = held[3]
	GameState.rover_lent = held[4]
	GameState.rooms_shored = held[5]
	GameState.basalt_cleared = held[6]
	ZoneDepth.local_zone = held[7]
	ZoneDepth.local_depth = held[8]
	ZoneDepth.local_layout = held[9]
	ZoneDepth.arrive_pending = held[10]
	if before != shut or after != open or shut == open or trails != 1:
		return "%s: %d trails, %d then %d dashes (expected %d then %d)." % [zone, trails, before, after, shut, open]
	return ""


func test_mine_redraw_uses_the_shored_ids_it_is_given() -> String:
	var shored := func(world_seed: int, depth: int) -> Array:
		return ZoneTrails.layout_of(MineDepth.ZONE, depth, world_seed, 1)["rockfalls"].map(func(fall: Dictionary) -> String: return fall["id"])
	return _redraw_follows("res://scenes/colony_mine.tscn", MineDepth.ZONE, "_rebuild_rockfalls", shored,
			func(world_seed: int, depth: int) -> Dictionary: return {"shored": shored.call(world_seed, depth)})


func test_basalt_redraw_uses_the_cleared_flag_it_is_given() -> String:
	return _redraw_follows("res://scenes/basalt_tunnels.tscn", ZoneDepth.ZONE, "_rebuild_basalt",
			func(_world_seed: int, _depth: int) -> bool: return true,
			func(_world_seed: int, _depth: int) -> Dictionary: return {"cleared": true})
