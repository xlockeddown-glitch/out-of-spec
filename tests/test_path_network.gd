extends RefCounted
## Slice 335: the surface paths form one network. Every path starts and ends at a
## named node, the graph is connected, every site, pad, way in and airlock is on it,
## no junction is a dead end, no path crosses a plaza except to its centre, every
## line keeps clear of things (BiomeData.road_problems), and no two paths share a
## stretch. An old save with a structure on a new road cell still loads.


func test_every_endpoint_resolves_to_a_named_node() -> String:
	if PathNetwork.paths().is_empty():
		return "There are no paths"
	for row: Dictionary in PathNetwork.paths():
		for key: String in ["from", "to"]:
			var id: String = str(row.get(key, ""))
			if id.is_empty():
				return "A path has no %s" % key
			if PathNetwork.node_at(id) == Vector2.INF:
				return "%s is no junction, site or biome" % id
			if not PathNetwork.is_junction(id) and StationLayout.site_at(id) == Vector2.INF \
					and BiomeData.raw_marker(StringName(id)) == Vector2.INF:
				return "%s resolves but is no junction, site or biome" % id
	return ""


func test_the_network_is_connected_and_reaches_every_node() -> String:
	for line: String in PathNetwork.problems():
		return line
	for id: String in PathNetwork.nodes():
		if PathNetwork.route_nodes(PathNetwork.FARM, id).is_empty():
			return "%s is not joined to the farm" % id
		if PathNetwork.route(PathNetwork.FARM, id).size() < 2 and id != PathNetwork.FARM:
			return "%s has no route line from the farm" % id
	return ""


func test_every_site_pad_entrance_and_airlock_is_reached() -> String:
	var named: Array[String] = PathNetwork.nodes()
	var served: Dictionary = PathNetwork.served_by()
	for id: String in StationLayout.site_ids():
		if not named.has(id) and not named.has(str(served.get(id, ""))):
			return "Site %s is not on the network" % id
	# The cal lab and the house share an airlock: the lab is a node, the house is served by it.
	if not named.has("cal_lab"):
		return "The cal lab is not on the network"
	if str(served.get("house", "")) != "cal_lab":
		return "The house is not served by the cal lab"
	if PathNetwork.node_at("cal_lab") == Vector2.INF:
		return "The cal lab airlock does not resolve"
	for zone: StringName in PathNetwork.ZONE_SITES:
		if not named.has(PathNetwork.ZONE_SITES[zone]):
			return "Zone pad %s is not on the network" % PathNetwork.ZONE_SITES[zone]
		if BiomeData.zone_pad(zone) == Vector2.INF:
			return "Zone %s has no pad" % zone
	for id: StringName in PathNetwork.spoke_ids():
		if not named.has(str(id)):
			return "Biome %s is not on the network" % id
	for at: Vector2 in PathNetwork.entrances():
		var reached: bool = false
		for id: String in named:
			if PathNetwork.node_at(id).distance_to(at) <= PathNetwork.ENTRANCE_REACH_M:
				reached = true
		if not reached:
			return "The way in at %s is not on the network" % at
	return ""


func test_no_junction_is_a_dead_end() -> String:
	for row: Dictionary in StationLayout.junctions():
		var id: String = str(row.get("id", ""))
		if PathNetwork.degree(id) < 2:
			return "Junction %s is a dead end (%d paths)" % [id, PathNetwork.degree(id)]
	# A degree-1 node must be a destination: a site, a pad or a biome, never a junction.
	for id: String in PathNetwork.nodes():
		if PathNetwork.degree(id) == 1 and PathNetwork.is_junction(id):
			return "Node %s has one path but is a junction" % id
	return ""


func test_no_path_enters_a_plaza_except_at_its_centre() -> String:
	var rows: Array[Dictionary] = PathNetwork.paths()
	var all: Array[Array] = PathNetwork.lines()
	for i: int in rows.size():
		for line: String in PathNetwork._plaza_problems(
				"%s-%s" % [rows[i].get("from", ""), rows[i].get("to", "")], rows[i], all[i]):
			return line
	return ""


func test_every_polyline_passes_road_problems() -> String:
	var rows: Array[Dictionary] = PathNetwork.paths()
	var all: Array[Array] = PathNetwork.lines()
	if all.size() != rows.size():
		return "There are %d paths but %d lines" % [rows.size(), all.size()]
	for i: int in rows.size():
		var from: String = str(rows[i].get("from", ""))
		var to: String = str(rows[i].get("to", ""))
		var ends: Array[Vector2] = [PathNetwork.node_at(from), PathNetwork.node_at(to)]
		var pads: Array[Vector2] = []
		for id: String in [from, to]:
			if PathNetwork.is_pad(id):
				pads.append(PathNetwork.node_at(id))
		var found: Array[String] = BiomeData.road_problems("%s-%s" % [from, to], all[i], ends, pads)
		if not found.is_empty():
			return found[0]
	return ""


func test_no_two_paths_overlap_along_their_length() -> String:
	var all: Array[Array] = PathNetwork.lines()
	var seen: Dictionary = {}
	for i: int in all.size():
		var line: Array = all[i]
		for k: int in range(line.size() - 1):
			var a: Vector2 = line[k]
			var b: Vector2 = line[k + 1]
			if a.is_equal_approx(b):
				return "Path %d has a zero-length segment at %s" % [i, a]
			var key: String = _segment_key(a, b)
			if seen.has(key):
				return "Paths %d and %s share the segment %s-%s" % [seen[key], i, a, b]
			seen[key] = i
	for line: String in PathNetwork.apart_problems():
		return line
	return ""


func _segment_key(a: Vector2, b: Vector2) -> String:
	var first: String = "%s,%s" % [snappedf(a.x, 0.01), snappedf(a.y, 0.01)]
	var second: String = "%s,%s" % [snappedf(b.x, 0.01), snappedf(b.y, 0.01)]
	return "%s>%s" % [first, second] if first < second else "%s>%s" % [second, first]


func test_road_lamps_stay_outside_plaza_paint() -> String:
	for id: StringName in RoadLamps.lamp_ids():
		for at: Vector2 in RoadLamps.spots(id):
			for plaza: Dictionary in StationLayout.plazas():
				var centre: Vector2 = StationLayout.point(plaza["at"])
				if at.distance_to(centre) <= StationLayout.plaza_radius(plaza) + 1.0:
					return "%s lamp at %s stands on %s" % [id, at, plaza["id"]]
	return ""


func test_an_old_save_with_a_structure_on_a_new_road_cell_still_loads() -> String:
	# The old Olympus road ran east of here. The new approach crosses both cells.
	var cell := Vector2i(9, 26)
	var pit := Vector2i(9, 27)
	if not BiomeData.is_road_cell(cell) or not BiomeData.is_road_cell(pit):
		return "The old save fixture no longer lies on the Olympus road"
	var gs: Node = load("res://scripts/autoload/GameState.gd").new()
	gs.build_registry()
	gs.set_world_seed(424242)
	gs.structures[cell] = {"kind": "fence", "rot": 0}
	gs.dug[pit] = 1
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var other: Node = load("res://scripts/autoload/GameState.gd").new()
	other.build_registry()
	other.set_world_seed(424242)
	var bad: String = other.farm_from_dict(data)
	if bad == "" and not other.structures.has(cell):
		bad = "The structure on the road cell did not load"
	if bad == "" and str(other.structures[cell].get("kind", "")) != "fence":
		bad = "The structure on the road cell changed kind"
	if bad == "" and other.dug.get(pit, 0) != 1:
		bad = "The dug cell on the new road did not load"
	other.free()
	gs.free()
	return bad
