extends RefCounted
## Slice 207: signposts at each farm exit and road fork. One per road in the data,
## naming the destination with an arrow along the road and the distance, off the lanes,
## the same on every seed, dark until the destination opens, and SP 811 text.

const SEEDS: Array[int] = [0, 7, 99, 424242]

var _nodes: Array[Node] = []


func _built() -> ExitSignposts:
	var posts := ExitSignposts.new()
	var none: Dictionary[Vector2i, int] = {}
	posts.build(none)
	_nodes.append(posts)
	return posts


func _cleanup() -> void:
	for node: Node in _nodes:
		node.free()
	_nodes.clear()


func _with_state(level: int, audits: int, body: Callable) -> String:
	var xp: int = GameState.lab_xp
	var kept: Array[Dictionary] = GameState.audit_log.duplicate()
	GameState.lab_xp = GameState.xp_for_level(level)
	GameState.audit_log.clear()
	for i: int in audits:
		GameState.audit_log.append({})
	var result: String = body.call()
	GameState.lab_xp = xp
	GameState.audit_log.assign(kept)
	_cleanup()
	return result


func test_one_sign_per_exit_and_per_fork() -> String:
	var signs: Array[Dictionary] = ExitSignposts.signs()
	if signs.size() != ExitSignposts.expected_count():
		return "Expected %d signs, got %d" % [ExitSignposts.expected_count(), signs.size()]
	var exits: int = 0
	var forks: int = 0
	var seen: Dictionary[StringName, bool] = {}
	for entry: Dictionary in signs:
		if seen.has(entry["id"]):
			return "%s has two signs" % entry["id"]
		seen[entry["id"]] = true
		if entry["kind"] == "exit":
			exits += 1
		else:
			forks += 1
	# Valles and Ice leave a road further out; every other road leaves the farm.
	if forks != 2 or exits != signs.size() - 2:
		return "Expected 2 forks, got %d forks and %d exits" % [forks, exits]
	var posts: ExitSignposts = _built()
	var count: int = posts.sign_count()
	_cleanup()
	return "" if count == signs.size() else "The scene holds %d signs, not %d" % [count, signs.size()]


func test_each_sign_names_its_destination_and_points_along_the_road() -> String:
	for entry: Dictionary in ExitSignposts.signs():
		var id: StringName = entry["id"]
		var road: Array = entry["road"]
		var want: String = BiomeData.display_name(id) if BiomeData.has_biome(id) else str(ZoneData.zone(id).get("name", ""))
		if want == "" or entry["name"] != want:
			return "%s: sign names '%s', not '%s'" % [id, entry["name"], want]
		var direction: Vector2 = entry["direction"]
		var at: Vector2 = entry["at"]
		var end: Vector2 = road.back()
		if absf(direction.length() - 1.0) > 0.001 or direction.dot((end - (road[0] as Vector2)).normalized()) < 0.3:
			return "%s: the arrow %s does not point along the road toward its end" % [id, direction]
		# The arrow matches the road segment the post stands beside.
		var best: float = INF
		var along_dir := Vector2.ZERO
		for i: int in range(road.size() - 1):
			var gap: float = BiomeData.segment_gap(at, road[i], road[i + 1])
			if gap < best:
				best = gap
				along_dir = ((road[i + 1] as Vector2) - (road[i] as Vector2)).normalized()
		if direction.dot(along_dir) < 0.999:
			return "%s: the arrow is not along the nearest road segment" % id
		var length: float = ExitSignposts.line_length(road)
		var shown: float = entry["distance_m"]
		if shown > length or length - shown > ExitSignposts.ALONG_M.back() + 0.01:
			return "%s: distance %.1f m does not match the road's %.1f m" % [id, shown, length]
		if (end - at).length() > shown + ExitSignposts.SIDE_M + 0.5:
			return "%s: the sign is further from the end than its distance says" % id
	return ""


func test_the_board_text_has_the_name_and_the_distance() -> String:
	var posts: ExitSignposts = _built()
	var problem: String = ""
	for entry: Dictionary in ExitSignposts.signs():
		var text: String = posts.text_of(entry["id"])
		var metres: String = SP811.integer(roundi(entry["distance_m"]))
		if text != "%s\n%s m" % [entry["name"], metres]:
			problem = "%s: board reads '%s'" % [entry["id"], text]
			break
	_cleanup()
	return problem


func test_signs_keep_the_lanes_clear() -> String:
	var rover_and_post: float = BigScatter.ROVER_HALF_M + ExitSignposts.FOOTPRINT_HALF_M
	for entry: Dictionary in ExitSignposts.signs():
		var at: Vector2 = entry["at"]
		for road: Array in BiomeData.road_lines():
			if BiomeData._gap_to(at, [road]) < 3.0 + rover_and_post:
				return "%s: the sign at %s is within the 6 m lane strip of a road" % [entry["id"], at]
		if BiomeData.on_road(at) or BiomeData.is_road_cell(Terrain.cell_at(at)) or BiomeMarkers.is_blocked_cell(Terrain.cell_at(at)):
			return "%s: the sign at %s stands on a road, pad or sign cell" % [entry["id"], at]
		for id: StringName in RoadLamps.lamp_ids():
			for lamp: Vector2 in RoadLamps.spots(id):
				if at.distance_to(lamp) < ExitSignposts.APART_M:
					return "%s: the sign is too near a lamp" % entry["id"]
	return ""


func test_the_route_checks_still_pass_with_signs_standing() -> String:
	var context: Dictionary = LayoutSweep.lane_context()
	var fixed: Dictionary[Vector2i, String] = context["fixed"]
	var found: int = 0
	for label: String in fixed.values():
		found += int(label == "exit signpost")
	if found == 0:
		return "The layout sweep does not see the signs"
	for world_seed: int in SEEDS:
		var result: Dictionary = LayoutSweep.lane_result(world_seed, context)
		if str(result["problem"]) != "":
			return str(result["problem"])
	return ""


func test_placement_comes_from_the_road_data_only() -> String:
	var first: Array = []
	for entry: Dictionary in ExitSignposts.signs():
		first.append([entry["id"], entry["at"], entry["direction"], entry["distance_m"]])
	for world_seed: int in SEEDS:
		# The roads do not depend on the world seed, so neither may the signs.
		ExitSignposts.reset()
		var again: Array = []
		for entry: Dictionary in ExitSignposts.signs():
			again.append([entry["id"], entry["at"], entry["direction"], entry["distance_m"]])
		if again != first:
			return "Seed %d: the signs moved when worked out again" % world_seed
	return ""


func test_a_sign_is_dark_until_its_destination_opens() -> String:
	var dark: String = _with_state(1, 0, func() -> String:
		var posts: ExitSignposts = _built()
		var unlit: int = 0
		for entry: Dictionary in ExitSignposts.signs():
			var id: StringName = entry["id"]
			var want: bool = RoadLamps.is_open(id, 1, 0)
			if posts.is_lit(id) != want:
				return "%s: lit is %s at lab level 1" % [id, posts.is_lit(id)]
			unlit += int(not want)
		return "" if unlit >= 4 else "Only %d signs are dark at lab level 1" % unlit)
	if dark != "":
		return dark
	return _with_state(99, 1, func() -> String:
		var posts: ExitSignposts = _built()
		for entry: Dictionary in ExitSignposts.signs():
			if not posts.is_lit(entry["id"]):
				return "%s is dark at lab level 99 with an audit done" % entry["id"]
		return "")


func test_a_branch_sign_lights_at_its_zones_band_start() -> String:
	for zone: StringName in BiomeData.branches():
		var start: int = ZoneData.band_of(ZoneData.zone(zone)).x
		var bad: String = _with_state(start - 1, 1, func() -> String:
			return "lit one level early" if _built().is_lit(zone) else "")
		if bad == "":
			bad = _with_state(start, 1, func() -> String:
				return "dark at its band start" if not _built().is_lit(zone) else "")
		if bad != "":
			return "%s: %s" % [zone, bad]
	return ""


func test_the_sign_text_follows_sp_811() -> String:
	for entry: Dictionary in ExitSignposts.signs():
		var text: String = ExitSignposts.text_for(str(entry["name"]), entry["distance_m"])
		var lines: PackedStringArray = text.split("\n")
		if lines.size() != 2 or not lines[1].ends_with(" m"):
			return "%s: '%s' is not a name and a distance with a space before m" % [entry["id"], text]
		var number: String = lines[1].trim_suffix(" m")
		if not number.is_valid_int() or number.contains(",") or number.contains("-"):
			return "%s: '%s' is not a plain number" % [entry["id"], number]
		if absi(number.to_int()) > 9999 or (number.length() > 4):
			return "%s: '%s' needs digit grouping" % [entry["id"], number]
		for banned: String in [" x ", "mtr", "meters", "metres", "%RH", "kms"]:
			if text.contains(banned):
				return "%s: '%s' has '%s'" % [entry["id"], text, banned]
	return ""
