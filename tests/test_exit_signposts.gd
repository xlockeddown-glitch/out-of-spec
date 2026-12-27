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
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.free()
	_nodes.clear()


## Puts the signposts in the tree's root so their _ready runs and the signals connect.
func _live() -> ExitSignposts:
	var posts := ExitSignposts.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(posts)
	_nodes.append(posts)
	return posts


## Whether the board's material is the lit one (the board, not just the lit record).
func _board_glows(posts: ExitSignposts, id: StringName) -> bool:
	var board: MeshInstance3D = posts.get_node("Sign_%s/Board" % id) as MeshInstance3D
	return (board.material_override as StandardMaterial3D).emission_enabled


## Why the sign's record and board disagree with the road lamps' rule, or "".
func _lighting_problem(posts: ExitSignposts, level: int, audits: int) -> String:
	for entry: Dictionary in ExitSignposts.signs():
		var id: StringName = entry["id"]
		var want: bool = RoadLamps.is_open(id, level, audits)
		if posts.is_lit(id) != want or _board_glows(posts, id) != want:
			return "%s: lit is %s and glow is %s, want %s" % [id, posts.is_lit(id), _board_glows(posts, id), want]
	return ""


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
	var fork_ids: Array[StringName] = []
	var seen: Dictionary[StringName, bool] = {}
	for entry: Dictionary in signs:
		if seen.has(entry["id"]):
			return "%s has two signs" % entry["id"]
		seen[entry["id"]] = true
		if entry["kind"] == "exit":
			exits += 1
		else:
			forks += 1
			fork_ids.append(entry["id"])
	# Slice 335: a sign is a fork when its stretch of the network leaves another biome's road
	# rather than a farm door: the zone pads and the Basalt Ridge (past the Works Gate).
	var want_forks: Array[StringName] = [&"basalt_ridge", &"flooded_aquifer", &"valles_marineris", &"olympus_caves", &"polar_caps", &"ice_caves"]
	if fork_ids.size() != want_forks.size() or not want_forks.all(func(id: StringName) -> bool: return fork_ids.has(id)) or exits != signs.size() - want_forks.size():
		return "Expected the forks %s, got %s and %d exits" % [want_forks, fork_ids, exits]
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
		var nearest: int = 0
		for i: int in range(road.size() - 1):
			var gap: float = BiomeData.segment_gap(at, road[i], road[i + 1])
			if gap < best:
				best = gap
				nearest = i
				along_dir = ((road[i + 1] as Vector2) - (road[i] as Vector2)).normalized()
		if direction.dot(along_dir) < 0.999:
			return "%s: the arrow is not along the nearest road segment" % id
		var shown: float = entry["distance_m"]
		# The road's length left from the post's foot on the nearest segment to the road's end.
		var left: float = 0.0
		for i: int in range(road.size() - 1):
			if i < nearest:
				continue
			var a: Vector2 = road[i]
			var b: Vector2 = road[i + 1]
			if i == nearest:
				a = a + (b - a).normalized() * clampf((at - a).dot((b - a).normalized()), 0.0, a.distance_to(b))
			left += a.distance_to(b)
		if shown <= 0.0 or absf(shown - left) > 0.05:
			return "%s: distance %.2f m, but %.2f m of road is left from the sign" % [id, shown, left]
		if (end - at).length() > shown + ExitSignposts.SIDE_M + 0.5:
			return "%s: the sign is further from the end than its distance says" % id
	return ""


func test_each_built_sign_faces_back_toward_the_farm_and_its_arrow_points_along_the_road() -> String:
	var posts: ExitSignposts = _built()
	for entry: Dictionary in ExitSignposts.signs():
		var post: Node3D = posts.get_node("Sign_%s" % entry["id"]) as Node3D
		var direction: Vector2 = entry["direction"]
		var arrow: Vector3 = post.transform.basis * Vector3(0.0, 0.0, -1.0)
		var face: Vector3 = post.transform.basis * Vector3(0.0, 0.0, 1.0)
		if not arrow.is_equal_approx(Vector3(direction.x, 0.0, direction.y)):
			return "%s: the arrow points %s, not along the road %s" % [entry["id"], arrow, direction]
		if not face.is_equal_approx(Vector3(-direction.x, 0.0, -direction.y)):
			return "%s: the board's text faces %s, not back along the road" % [entry["id"], face]
		var at: Vector2 = DrawnPosts.exit_sign(entry)  # a sign steps off a painted walking route
		if not is_equal_approx(post.position.x, at.x) or not is_equal_approx(post.position.z, at.y):
			return "%s: the post stands at %s, not %s" % [entry["id"], post.position, at]
	_cleanup()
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
	if found < ExitSignposts.expected_count():
		return "The layout sweep sees %d sign cells for %d signs" % [found, ExitSignposts.expected_count()]
	var result: Dictionary = LayoutSweep.lane_result(SEEDS[1], context)
	return str(result["problem"])


## The roads and the signs do not read the world seed: build the whole layout under
## each seed and compare the placement, the numbers and the built posts.
func test_placement_is_the_same_under_every_world_seed() -> String:
	var saved: int = GameState.world_seed
	var first: Array = []
	var problem: String = ""
	for world_seed: int in SEEDS:
		GameState.set_world_seed(world_seed)
		ExitSignposts.reset()
		var posts: ExitSignposts = _built()
		var layout: Array = []
		for entry: Dictionary in ExitSignposts.signs():
			var post: Node3D = posts.get_node("Sign_%s" % entry["id"]) as Node3D
			layout.append([entry["id"], entry["at"], entry["direction"], entry["distance_m"], post.position.x, post.position.z, post.rotation.y, posts.text_of(entry["id"])])
		if first.is_empty():
			first = layout
		elif layout != first:
			problem = "Seed %d: the signs differ from seed %d" % [world_seed, SEEDS[0]]
			break
	GameState.set_world_seed(saved)
	ExitSignposts.reset()
	_cleanup()
	if problem == "" and first.size() != ExitSignposts.expected_count():
		return "Built %d signs, not %d" % [first.size(), ExitSignposts.expected_count()]
	return problem


func test_a_sign_is_dark_until_its_destination_opens() -> String:
	return _with_state(1, 0, func() -> String:
		var posts: ExitSignposts = _built()
		var unlit: int = 0
		for entry: Dictionary in ExitSignposts.signs():
			unlit += int(not RoadLamps.is_open(entry["id"], 1, 0))
		var problem: String = _lighting_problem(posts, 1, 0)
		if problem != "":
			return problem
		if unlit < 4:
			return "Only %d signs are dark at lab level 1" % unlit
		GameState.lab_xp = GameState.xp_for_level(99)
		GameState.audit_log.append({})
		posts.refresh()
		for entry: Dictionary in ExitSignposts.signs():
			if not posts.is_lit(entry["id"]):
				return "%s is dark at lab level 99 with an audit done" % entry["id"]
		return _lighting_problem(posts, 99, 1))


func test_a_branch_sign_lights_at_its_zones_band_start() -> String:
	var posts: ExitSignposts = _built()
	var kept_xp: int = GameState.lab_xp
	var kept_log: Array[Dictionary] = GameState.audit_log.duplicate()
	GameState.audit_log.clear()
	GameState.audit_log.append({})
	var problem: String = ""
	for zone: StringName in BiomeData.branches():
		var start: int = ZoneData.band_of(ZoneData.zone(zone)).x
		GameState.lab_xp = GameState.xp_for_level(start - 1)
		posts.refresh()
		if posts.is_lit(zone):
			problem = "%s: lit one level early" % zone
			break
		GameState.lab_xp = GameState.xp_for_level(start)
		posts.refresh()
		if not posts.is_lit(zone):
			problem = "%s: dark at its band start" % zone
			break
	GameState.lab_xp = kept_xp
	GameState.audit_log.assign(kept_log)
	_cleanup()
	return problem


func test_live_signs_follow_the_signals_with_no_manual_refresh() -> String:
	return _with_state(1, 0, func() -> String:
		var posts: ExitSignposts = _live()
		var problem: String = _lighting_problem(posts, 1, 0)
		if problem != "":
			return "After _ready: " + problem
		if posts.sign_count() != ExitSignposts.expected_count():
			return "_ready built %d signs" % posts.sign_count()
		GameState.lab_xp = GameState.xp_for_level(99)
		GameState.lab_xp_changed.emit()
		problem = _lighting_problem(posts, 99, 0)
		if problem != "" or posts.is_lit(&"lab_quarter"):
			return "lab_xp_changed: " + (problem if problem != "" else "Lab Quarter is lit before the audit")
		GameState.audit_log.append({})
		GameState.audit_completed.emit({})
		problem = _lighting_problem(posts, 99, 1)
		if problem != "" or not posts.is_lit(&"lab_quarter"):
			return "audit_completed: " + (problem if problem != "" else "the Lab Quarter stayed dark")
		GameState.lab_xp = GameState.xp_for_level(1)
		GameState.audit_log.clear()
		GameState.farm_loaded.emit()
		problem = _lighting_problem(posts, 1, 0)
		if problem != "":
			return "farm_loaded: " + problem
		return "")


func test_signs_settle_on_the_ground_when_the_terrain_changes() -> String:
	var posts: ExitSignposts = _live()
	var saved: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	var problem: String = ""
	var moved: bool = false
	for entry: Dictionary in ExitSignposts.signs():
		var post: Node3D = posts.get_node("Sign_%s" % entry["id"]) as Node3D
		var at: Vector2 = DrawnPosts.exit_sign(entry)
		var before: float = post.position.y
		var dug: Dictionary[Vector2i, int] = {}
		var middle := Vector2i(floori(at.x / Terrain.CELL_M), floori(at.y / Terrain.CELL_M))
		for dx: int in range(-1, 2):
			for dz: int in range(-1, 2):
				var cell: Vector2i = middle + Vector2i(dx, dz)
				if Terrain.can_dig(cell) and not Terrain.is_near_water(cell):
					dug[cell] = 1
		GameState.dug = dug
		GameState.terrain_changed.emit()
		var expected: float = Terrain.height(at, dug)
		var settled: float = post.position.y
		GameState.dug = saved
		GameState.terrain_changed.emit()
		if not is_equal_approx(settled, expected):
			problem = "%s: the post is at y %s, ground %s, after terrain_changed" % [entry["id"], settled, expected]
		elif not is_equal_approx(post.position.y, before):
			problem = "%s: the post did not return to y %s" % [entry["id"], before]
		moved = moved or not is_equal_approx(settled, before)
		if problem != "":
			break
	GameState.dug = saved
	_cleanup()
	if problem == "" and not moved:
		return "No post moved when the ground under it was dug"
	return problem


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
