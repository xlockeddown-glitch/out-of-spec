extends RefCounted
## The Lava Tubes skylight is picked from the day's layout on every peer.

const ZONE: String = ZoneDepth.ZONE


func test_only_deeper_lava_tubes() -> String:
	var data: Dictionary = ZoneDepth.layout(7, ZONE, 2, 1)
	for depth: int in [0, 1]:
		if LavaSkylight.cell(data, 7, ZONE, depth, 1) != LavaSkylight.NO_CELL:
			return "Lava depth %d got a skylight" % depth
	for zone: String in ["flooded_aquifer", "colony_mine"]:
		if LavaSkylight.cell(data, 7, zone, 2, 1) != LavaSkylight.NO_CELL:
			return "%s got a Lava Tubes skylight" % zone
	return ""


func test_picks_a_clear_floor_cell_deterministically() -> String:
	for depth: int in range(2, ZoneDepth.MAX_DEPTH + 1):
		var selected_rooms: Dictionary[Vector2i, bool] = {}
		for seed_value: int in range(50):
			for day: int in range(1, 4):
				var data: Dictionary = ZoneDepth.layout(seed_value, ZONE, depth, day)
				var chosen: Vector2i = LavaSkylight.cell(data, seed_value, ZONE, depth, day)
				var sample: String = "depth %d, seed %d, day %d" % [depth, seed_value, day]
				if chosen == LavaSkylight.NO_CELL:
					return "No skylight at " + sample
				if chosen != LavaSkylight.cell(data, seed_value, ZONE, depth, day):
					return "Skylight selection changed at " + sample
				var grid: PackedStringArray = data["grid"]
				var room_count: int = 0
				var room_index: int = 0
				for room: Rect2i in data["rooms"]:
					if room.has_point(chosen):
						selected_rooms[Vector2i(depth, room_index)] = true
						room_count += 1
					room_index += 1
				if room_count != 1 or grid[chosen.y][chosen.x] != ".":
					return "Skylight is outside a room's floor at " + sample
				if chosen == data["start"] or chosen in ZoneDepth._kept_clear(depth) or chosen == ZoneDepth.UP_CELL:
					return "Skylight is on a station or arrival cell at " + sample
				for find: Dictionary in data["finds"]:
					if chosen == find["cell"]:
						return "Skylight is on a find at " + sample
				for vent: Dictionary in ZoneHazards.vents_for(seed_value, ZONE, depth, day):
					if chosen == vent["cell"]:
						return "Skylight is on a vent at " + sample
				var fall: Dictionary = data["fall"]
				if chosen in fall.get("cells", []):
					return "Skylight is on a rockfall at " + sample
		if selected_rooms.size() < 2:
			return "Every seed chose the same room on depth %d" % depth
	return ""


func test_build_is_visual_only() -> String:
	var data: Dictionary = ZoneDepth.layout(7, ZONE, 2, 1)
	var chosen: Vector2i = LavaSkylight.cell(data, 7, ZONE, 2, 1)
	var at: Vector3 = LavaSkylight.position(data, 7, ZONE, 2, 1)
	if at != TunnelRock.at_in(data["grid"], chosen):
		return "Skylight position is not at its floor cell"
	var parent := Node3D.new()
	var skylight: Node3D = LavaSkylight.build(parent, at)
	var placed: bool = skylight.name == &"LavaSkylight" and skylight.get_parent() == parent and skylight.position == at
	var meshes: int = skylight.find_children("*", "MeshInstance3D", true, false).size()
	var visual_only: bool = true
	for type_name: String in ["CollisionObject3D", "CollisionShape3D", "Light3D"]:
		if skylight.is_class(type_name) or not skylight.find_children("*", type_name, true, false).is_empty():
			visual_only = false
	parent.free()
	if not placed or meshes < 3:
		return "Skylight is missing its beam, pool, or rubble"
	return "" if visual_only else "Skylight contains a collision or light node"


func test_scatter_leaves_the_skylight_clear() -> String:
	for depth: int in range(2, ZoneDepth.MAX_DEPTH + 1):
		for seed_value: int in [7, 99, 424242]:
			var data: Dictionary = ZoneDepth.layout(seed_value, ZONE, depth, 3)
			var chosen: Vector2i = LavaSkylight.cell(data, seed_value, ZONE, depth, 3)
			if not ZoneScatter.zone_keep_clear(ZONE, depth, data, seed_value, 3).has(chosen):
				return "Scatter did not reserve the skylight on depth %d" % depth
			for prop: Dictionary in ZoneScatter.zone_props(ZONE, depth, seed_value, 3, data):
				if prop["cell"] == chosen:
					return "Scatter is inside the skylight on depth %d" % depth
	return ""
