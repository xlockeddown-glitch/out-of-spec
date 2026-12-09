extends RefCounted
## Slice 248: the Aquifer's open-seal room gets its faint trail like the other rooms, and the dashes
## keep clear of the standpipe valve, whether or not the valve is shut.

const SEEDS: Array[int] = [0, 1, 2, 3, 5, 7, 11, 13, 17, 23, 42, 99, 123, 777, 1000, 4242, 31337, 65535, 424242, 999999, 1234567, 7654321]
const DAY := 1


func _seal(world_seed: int, depth: int) -> Dictionary:
	var data: Dictionary = ZoneTrails.layout_of(AquiferDepth.ZONE, depth, world_seed, DAY)
	return data["seals"][0]


## True if some route ends in the middle of the room with this index.
func _reaches_room(routes: Array, grid: PackedStringArray, room: Rect2i) -> bool:
	return routes.any(func(route: Array) -> bool:
		return not route.is_empty() and room.has_point(ZoneTrails.cell_at(grid, route.back())))


## The pool that fills the passage to a room (pools are north, west, east; rooms are west, east, north).
const POOL_OF_ROOM: Array[int] = [1, 2, 0]


## True if the open-seal room is cut off by water today: behind the deep pool in its passage. No trail
## enters it then, like any room behind water; draining the pool opens it (see below).
func _cut_off(data: Dictionary, seal: Dictionary) -> bool:
	var pool: Dictionary = data["pools"][POOL_OF_ROOM[int(seal["room"])]]
	return AquiferDepth.is_deep(pool) and not bool(pool["drained"])


func test_a_route_ends_in_the_open_seal_room() -> String:
	var reached := 0
	for world_seed: int in SEEDS:
		for depth: int in range(1, AquiferDepth.MAX_DEPTH + 1):
			var data: Dictionary = ZoneTrails.layout_of(AquiferDepth.ZONE, depth, world_seed, DAY)
			var seal: Dictionary = data["seals"][0]
			var room: Rect2i = data["rooms"][int(seal["room"])]
			var routes: Array = ZoneTrails.routes(AquiferDepth.ZONE, depth, world_seed, DAY)
			var where := "depth %d seed %d room %d" % [depth, world_seed, seal["room"]]
			if _cut_off(data, seal):
				if _reaches_room(routes, data["grid"], room):
					return "%s: a route enters the room behind deep water." % where
				var drained: Array = [AquiferDepth.storage_id(depth, str(data["pools"][POOL_OF_ROOM[int(seal["room"])]]["id"]))]
				var open_data: Dictionary = ZoneTrails.layout_of(AquiferDepth.ZONE, depth, world_seed, DAY, {"drained": drained})
				if not _reaches_room(ZoneTrails.routes(AquiferDepth.ZONE, depth, world_seed, DAY, {"drained": drained}), open_data["grid"], room):
					return "%s: no route ends in the seal room once its pool is drained." % where
			elif not _reaches_room(routes, data["grid"], room):
				return "%s: no route ends in the open-seal room." % where
			else:
				reached += 1
	return "" if reached >= SEEDS.size() else "Only %d seal rooms were reached." % reached


func test_negative_control_missing_room_route_is_detected() -> String:
	var data: Dictionary = {}
	var world_seed := 0
	for candidate: int in SEEDS:
		data = ZoneTrails.layout_of(AquiferDepth.ZONE, 1, candidate, DAY)
		if not _cut_off(data, data["seals"][0]):
			world_seed = candidate
			break
	var room: Rect2i = data["rooms"][int(data["seals"][0]["room"])]
	var routes: Array = ZoneTrails.routes(AquiferDepth.ZONE, 1, world_seed, DAY)
	var without: Array = routes.filter(func(route: Array) -> bool:
		return route.is_empty() or not room.has_point(ZoneTrails.cell_at(data["grid"], route.back())))
	if without.size() >= routes.size():
		return "The seal room's route was not found to remove."
	if _reaches_room(without, data["grid"], room):
		return "A route list without the seal room's route still passes the check."
	return ""


func test_dashes_keep_clear_of_the_valve() -> String:
	for world_seed: int in SEEDS:
		for depth: int in range(1, AquiferDepth.MAX_DEPTH + 1):
			var valve: Vector3 = AquiferDepth.seal_position(_seal(world_seed, depth))
			if not ZoneTrails.avoid_points(AquiferDepth.ZONE, depth, world_seed, DAY).any(func(at: Vector3) -> bool:
					return at.distance_to(valve) < 0.01):
				return "depth %d seed %d: the valve is not an avoid point." % [depth, world_seed]
			for mark: Dictionary in ZoneTrails.markers(AquiferDepth.ZONE, depth, world_seed, DAY):
				var at: Vector3 = mark["at"]
				if Vector2(at.x, at.z).distance_to(Vector2(valve.x, valve.z)) < ZoneTrail.CLEAR_M:
					return "depth %d seed %d: a dash lies within CLEAR_M of the valve." % [depth, world_seed]
	return ""


func test_negative_control_a_dash_on_the_valve_is_detected() -> String:
	var valve: Vector3 = AquiferDepth.seal_position(_seal(7, 1))
	var marks: Array[Dictionary] = ZoneTrails.markers(AquiferDepth.ZONE, 1, 7, DAY)
	marks.append({"at": valve})
	var hit: bool = marks.any(func(mark: Dictionary) -> bool:
		var at: Vector3 = mark["at"]
		return Vector2(at.x, at.z).distance_to(Vector2(valve.x, valve.z)) < ZoneTrail.CLEAR_M)
	return "" if hit else "A dash on the valve was not detected."


func test_trail_is_the_same_with_the_valve_shut() -> String:
	for world_seed: int in SEEDS:
		for depth: int in range(1, AquiferDepth.MAX_DEPTH + 1):
			var seal: Dictionary = _seal(world_seed, depth)
			var shut_id: String = AquiferDepth.storage_id(depth, str(seal["id"]))
			var open_marks: PackedByteArray = var_to_bytes(ZoneTrails.markers(AquiferDepth.ZONE, depth, world_seed, DAY, {"drained": []}))
			var shut_marks: PackedByteArray = var_to_bytes(ZoneTrails.markers(AquiferDepth.ZONE, depth, world_seed, DAY, {"drained": [], "valves_shut": [shut_id]}))
			if open_marks != shut_marks:
				return "depth %d seed %d: the trail changes with the valve shut." % [depth, world_seed]
			var shut_layout: Dictionary = AquiferDepth.layout(world_seed, depth, DAY, [], [shut_id])
			var open_layout: Dictionary = AquiferDepth.layout(world_seed, depth, DAY, [], [])
			if shut_layout["grid"] != open_layout["grid"] or shut_layout["seals"][0]["cell"] != open_layout["seals"][0]["cell"]:
				return "depth %d seed %d: shutting the valve changes the grid or the valve cell." % [depth, world_seed]
	return ""
