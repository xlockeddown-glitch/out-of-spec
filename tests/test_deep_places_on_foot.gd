extends "res://tests/coop_net.gd"
## Slice 845: on foot in Valles, Olympus and the polar caves: the host's rules, then the scenes.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const ZONES: Array[String] = [VallesDepth.ZONE, OlympusDepth.ZONE, PolarDepth.ZONE]
const GATES: Dictionary[String, String] = { VallesDepth.ZONE: "CANYON ROAD", OlympusDepth.ZONE: "CLIMB TRACK", PolarDepth.ZONE: "POLAR TRACK" }
const TUNNEL: String = "rover_1_tunnels"
const FAR := Vector3(40.0, 0.0, 0.0)

var _made: Array[Node] = []
var _clock: float = -1.0
var _saved: Dictionary
var _scene: Node
var _was: Array = []


func _walkers(session: Node) -> Node:
	var state: Node = session.commands.state
	var rovers: Node = RoversScript.new()
	rovers.start(session, state)
	state.rover_transforms["rover_1"] = Transform3D.IDENTITY
	state.rover_owners["rover_1"] = "player_1"
	var walkers: Node = WalkersScript.new()
	walkers.start(session, state, rovers)
	state.walkers_node = walkers
	session.commands.walkers = walkers
	session.commands.rovers = rovers
	_made.append_array([walkers, rovers])
	if _clock < 0.0:
		_clock = GameClock.elapsed_days
	return walkers


func _end_with(problem: String) -> String:
	for node: Node in _made:
		node.free()
	_made.clear()
	CoopWalkers.forget()
	if _clock >= 0.0:
		GameClock.elapsed_days = _clock
		_clock = -1.0
	return _finish(problem)


func _below(state: Node, zone: String, depth: int, rover_at: Vector3) -> void:
	state.rover_zone = zone
	state.rover_depth = depth
	for player_id: String in ["player_1", "player_2"]:
		state.player_places[player_id] = [zone, depth]
	state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, rover_at)


## Puts `player_id` on foot exactly at `at`, then parks the tractor at `rover_at`.
func _stand(walkers: Node, at: Vector3, rover_at: Vector3, player_id: String = "player_1") -> void:
	var state: Node = walkers.farm
	walkers._put_in_zone(player_id, state.rover_zone, state.rover_depth, [at.x, 0.0, at.z, 0.0, 0.0])
	state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, rover_at)


func _floor_beside(walkers: Node) -> Vector3:
	var state: Node = walkers.farm
	var grid: PackedStringArray = ZoneDepth.grid_for(state.rover_depth, state.world_seed, GameClock.get_day_index(), state.rover_zone, state.basalt_cleared)
	for y: int in grid.size():
		for x: int in grid[y].length():
			var at: Vector3 = TunnelRock.at_in(grid, Vector2i(x, y))
			if walkers._zone_floor(at, Walker.RADIUS_M):
				return at
	return Vector3.INF


## Depth 1 of `zone` today.
func _layout(zone: String, world_seed: int, day: int) -> Dictionary:
	if zone == VallesDepth.ZONE:
		return VallesDepth.layout(world_seed, 1, day)
	if zone == OlympusDepth.ZONE:
		return OlympusDepth.layout(world_seed, 1, day)
	return PolarDepth.layout(world_seed, 1, day)


func _is_reach_refusal(text: String) -> bool:
	var low: String = text.to_lower()
	return low.contains("too far") or low.contains("walk closer")


func test_out_walls_and_in_at_the_hub_and_a_level_down() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	for zone: String in ZONES:
		for depth: int in [0, 1]:
			_below(state, zone, depth, Vector3.ZERO)
			var at: Vector3 = _floor_beside(walkers)
			state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, at)
			if walkers.get_out("player_1", at.x, at.z) != "" or not walkers.beside_rover("player_1"):
				return _end_with("Out in %s at depth %d" % [zone, depth])
			walkers._on_walked("player_1", [at.x + 200.0, 0.0, at.z, 0.0, 4.0, WalkersScript.zone_tag(zone, depth)], 1000)
			if walkers.spot(walkers.pose_of("player_1")).distance_to(at) > 0.01:
				return _end_with("Walls stop the walker in %s at depth %d" % [zone, depth])
			if walkers.get_in("player_1") != "" or walkers.is_out("player_1"):
				return _end_with("In in %s at depth %d" % [zone, depth])
	return _end_with("")


func test_camp_way_up_and_finds_work_from_the_walker_or_the_tractor() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	var day: int = GameClock.get_day_index()
	for zone: String in ZONES:
		state.credits = 100000
		state.camp_supplies = 0
		state.camps_open.append(zone)
		var camp: Vector3 = Camp.position(zone)
		_below(state, zone, 0, camp)
		_stand(walkers, camp + FAR, camp)
		var reply: String = state.buy_camp_supplies("player_1")
		if not _is_reach_refusal(reply) or reply.contains("rover"):
			return _end_with("%s camp from far, tractor near: %s" % [zone, reply])
		_stand(walkers, camp, camp + FAR)
		reply = state.buy_camp_supplies("player_1")
		if reply != "":
			return _end_with("%s camp on foot: %s" % [zone, reply])
		walkers._go_in("player_1")
		state.camp_supplies = 0
		state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, camp)
		reply = state.buy_camp_supplies("player_1")
		if reply != "":
			return _end_with("%s camp from the tractor: %s" % [zone, reply])

		var up: Vector3 = ZoneDepth.ascent_position()
		_below(state, zone, 1, up)
		_stand(walkers, up + FAR, up)
		reply = state.change_depth(0, "player_1")
		if reply != "Walk closer." or state.rover_depth != 1:
			return _end_with("%s way up from far: %s" % [zone, reply])
		_stand(walkers, up, up + FAR)
		reply = state.change_depth(0, "player_1")
		walkers.prune_zone()
		if reply != "" or state.rover_depth != 0 or walkers.is_out("player_1"):
			return _end_with("%s way up on foot: %s" % [zone, reply])

		var layout: Dictionary = _layout(zone, state.world_seed, day)
		var find: Dictionary = layout["finds"][0]
		var there: Vector3 = TunnelRock.at_in(layout["grid"], find["cell"])
		_below(state, zone, 1, there)
		_stand(walkers, there + FAR, there)
		reply = state.take_find(str(find["id"]), day, "player_1")
		if not _is_reach_refusal(reply):
			return _end_with("%s find from far, tractor near: %s" % [zone, reply])
		_stand(walkers, there, there + FAR)
		reply = state.take_find(str(find["id"]), day, "player_1")
		if _is_reach_refusal(reply):
			return _end_with("%s find on foot: %s" % [zone, reply])
	return _end_with("")


func test_a_marker_goes_where_the_walker_is() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	var day: int = GameClock.get_day_index()
	var layout: Dictionary = OlympusDepth.layout(state.world_seed, 1, day)
	_below(state, OlympusDepth.ZONE, 1, Vector3.ZERO)
	var at: Vector3 = _floor_beside(walkers)
	_stand(walkers, at, at + FAR)
	var reply: String = state.place_marker("player_1")
	if reply != "":
		return _end_with("Marker on foot: %s" % reply)
	var cell: Vector2i = AquiferDepth.cell_in(layout["grid"], at)
	var entry: Array = state.olympus_markers.get(OlympusDepth.marker_key("player_1", 1), [])
	if entry != [day, cell.x, cell.y]:
		return _end_with("The marker is not under the walker: %s" % [state.olympus_markers])
	return _end_with("")


func test_heat_cold_and_air_count_on_foot() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	GameClock.elapsed_days = 0.5  # _end_with puts the clock back
	for zone: String in ZONES:
		_below(state, zone, 1, Vector3.ZERO)
		state.cold_since["player_1"] = GameClock.elapsed_days - 0.02
		var aboard: float = state.cold_of("player_1")
		_stand(walkers, Vector3.ZERO, FAR)
		if aboard <= 0.0 or not is_equal_approx(state.cold_of("player_1"), aboard):
			return _end_with("%s exposure aboard %f, on foot %f" % [zone, aboard, state.cold_of("player_1")])
		walkers._go_in("player_1")
	return _end_with("")


func test_the_crawls_for_host_and_guest() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	var crawls: Dictionary = { VallesDepth.ZONE: [VallesCrawl.ID, VallesCrawl.hub_position()], OlympusDepth.ZONE: [OlympusCrawl.ID, OlympusCrawl.hub_position()], PolarDepth.ZONE: [PolarCrawl.ID, PolarCrawl.hub_position()] }
	for zone: String in ZONES:
		for who: String in ["player_1", "player_2"]:
			var id: String = crawls[zone][0]
			var hatch: Vector3 = crawls[zone][1]
			var area: WalkArea = WalkArea.get_area(id)
			var spawn: Vector3 = area.cell_to_world(area.spawn_cell)
			var pose: Array = [spawn.x, 0.0, spawn.z, 0.0, 0.0]
			_below(state, zone, 0, hatch)
			_stand(walkers, hatch + FAR, hatch, who)
			if walkers._may_enter_area(who, area, spawn):
				return _end_with("%s for a far walker, tractor near" % id)
			_stand(walkers, hatch, hatch + FAR, who)
			if not walkers._may_enter_area(who, area, spawn):
				return _end_with("%s for %s on foot at the hatch" % [id, who])
			walkers.enter_area(who, id, pose)
			walkers.leave_area(who)
			if not walkers.is_in_zone(who) or walkers.spot(walkers.pose_of(who)).distance_to(hatch) > 0.01:
				return _end_with("%s: %s does not come back on foot" % [id, who])
			walkers._go_in(who)
			state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, hatch)
			if not walkers._may_enter_area(who, area, spawn):
				return _end_with("%s for %s from the tractor" % [id, who])
			walkers.enter_area(who, id, pose)
			walkers.leave_area(who)
			if walkers.is_out(who) or walkers.is_in_zone(who):
				return _end_with("%s: %s does not come back to the tractor" % [id, who])
	return _end_with("")


func test_the_elevator_door_on_foot_and_from_the_tractor() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	state.elevator_state["stage"] = "running"
	state.elevator_state["car"] = { "from": ElevatorCase.LOBBY, "to": ElevatorCase.LOBBY, "left": 0.0 }
	var door: Vector3 = ElevatorDoor.hub_position()
	var lobby: WalkArea = WalkArea.get_area(ElevatorRooms.LOBBY_ID)
	var car: WalkArea = WalkArea.get_area(ElevatorRooms.CAR_ID)
	var spawn: Vector3 = lobby.cell_to_world(lobby.spawn_cell)
	var gate: Vector3 = lobby.cell_to_world(ElevatorRooms.gate_cell(lobby.id))
	var inside: Vector3 = car.cell_to_world(ElevatorRooms.STEP_OUT + Vector2i.DOWN)
	for who: String in ["player_1", "player_2"]:
		_below(state, VallesDepth.ZONE, 0, door)
		_stand(walkers, door + FAR, door, who)
		if walkers._may_enter_area(who, lobby, spawn):
			return _end_with("The lobby for a far walker, tractor at the door")
		_stand(walkers, door, door + FAR, who)
		if not walkers._may_enter_area(who, lobby, spawn):
			return _end_with("The lobby for %s on foot at the door" % who)
		walkers.enter_area(who, lobby.id, [gate.x, 0.0, gate.z, 0.0, 0.0])
		walkers.leave_area(who)
		if not walkers._may_enter_area(who, car, inside):
			return _end_with("The car for %s, who walked in" % who)
		walkers.enter_area(who, car.id, [inside.x, 0.0, inside.z, 0.0, 0.0])
		walkers.leave_area(who)
		if not walkers.is_in_zone(who) or walkers.spot(walkers.pose_of(who)).distance_to(door) > 0.01:
			return _end_with("%s does not come out on foot at the door" % who)
		walkers._go_in(who)
		walkers.forget_room(who)
		state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, door)
		if not walkers._may_enter_area(who, lobby, spawn):
			return _end_with("The lobby for %s from the tractor" % who)
		walkers.enter_area(who, lobby.id, [gate.x, 0.0, gate.z, 0.0, 0.0])
		walkers.leave_area(who)
		if walkers.is_out(who) or walkers.is_in_zone(who):
			return _end_with("%s does not come back to the tractor" % who)
		walkers.forget_room(who)
	return _end_with("")


func test_nobody_is_left_on_foot() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	for zone: String in ZONES:
		for how: String in ["level", "drive out", "day turn", "rescue", "dropped guest"]:
			_below(state, zone, 0, Vector3.ZERO)
			_stand(walkers, Vector3.ZERO, Vector3.ZERO, "player_2")
			walkers.prune_zone()
			match how:
				"level":
					state.rover_depth = 1
				"drive out":
					state.rover_zone = ""
				"day turn":
					GameClock.elapsed_days += 1.0
				"rescue":
					state.rescue_from_tunnels("player_2")
				"dropped guest":
					walkers._on_player_left("player_2")
			walkers.prune_zone()
			if walkers.is_out("player_2"):
				return _end_with("Still on foot in %s after: %s" % [zone, how])
	return _end_with("")


# --- The scenes ----------------------------------------------------------------------

func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _settle() -> void:
	await _tree().physics_frame
	await _tree().physics_frame


func _open(zone: String, depth: int) -> void:
	_saved = SaveGame.snapshot()
	_was = [GameClock.paused, RoverController.input_blocked, SceneSwitcher.outside, ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone, ZoneDepth.arrive_pending]
	GameClock.paused = true
	GameClock.elapsed_days = 0.0
	RoverController.input_blocked = false
	ZoneDepth.arrive_pending = false
	GameState.new_farm()
	GameState.set_world_seed(0)
	GameState.rover_zone = zone
	GameState.rover_depth = depth
	GameState.player_places[GameState.local_player_id] = [zone, depth]
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = ZoneDepth.rebuild_pose(null, depth, GameState.world_seed, 0, zone)
	ZoneDepth.follow(depth, GameState.world_seed, 0, zone, GameState.basalt_cleared)
	_scene = (load(SceneSwitcher.scene_for_zone(zone)) as PackedScene).instantiate()
	_tree().root.add_child(_scene)
	await _settle()


func _close(problem: String) -> String:
	if is_instance_valid(_scene):
		_scene.free()
	CoopWalkers.forget()
	SaveGame.restore(_saved)
	GameClock.paused = _was[0]
	RoverController.input_blocked = _was[1]
	SceneSwitcher.outside = _was[2]
	ZoneDepth.set_local(_was[3], _was[4], _was[5])
	ZoneDepth.arrive_pending = _was[6]
	return problem


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	_scene.call("_unhandled_input", event)


func _own() -> TunnelWalker:
	return (_scene.get("_walkers") as TunnelWalkers)._own


func _walk_to(at: Vector3) -> void:
	CoopWalkers.moved(at, 0.0, 0.0)
	_own().global_position = at
	_scene.call("_process", 0.0)


func _said(part: String) -> bool:
	for line: String in (_scene.get("_hud") as FieldPhoneHUD)._log_lines:
		if part in line:
			return true
	return false


func test_f_out_prompts_the_way_out_and_back_in() -> String:
	for zone: String in ZONES:
		for depth: int in [0, 1]:
			await _open(zone, depth)
			_key(KEY_F)
			await _settle()
			if not CoopWalkers.is_in_zone(GameState.local_player_id, zone) or _own() == null or _said(CoopWalkers.NOT_HERE):
				return _close("F did not get out in %s at depth %d" % [zone, depth])
			_scene.set("_hub_near", {})
			if str((_scene.call("verb_target") as Dictionary).get("verb", "")) != "Get in rover":
				return _close("No boarding prompt on foot in %s at depth %d" % [zone, depth])
			if depth == 0:
				var by_tractor: Vector3 = _own().global_position
				_walk_to(GameState.TUNNEL_EXIT)
				if not _said("%s: get back in the rover" % GATES[zone]):
					return _close("No way-out line for a walker in %s" % zone)
				_walk_to(by_tractor)
			_key(KEY_F)
			await _settle()
			if CoopWalkers.is_out(GameState.local_player_id):
				return _close("F did not get back in in %s at depth %d" % [zone, depth])
			_close("")
	return ""


func test_a_hall_block_off_the_grid_stops_the_walker() -> String:
	await _open(OlympusDepth.ZONE, 0)
	_key(KEY_F)
	await _settle()
	var grid: PackedStringArray = OlympusDepth.hub_grid()
	var walker: TunnelWalker = _own()
	for entry: Array in OlympusDepth.plan()["blocks"]:
		var centre: Vector3 = TunnelRock.at_in(grid, entry[0])
		var size: Vector3 = entry[1]
		for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			var reach: float = maxf(size.x, size.z) * 0.75 + 0.6
			var from: Vector3 = centre - way * reach
			if not TunnelWalker.clear_on_floor(walker.get_world_3d().direct_space_state, walker.grid, from, true):
				continue
			walker.global_position = from
			var hit: KinematicCollision3D = walker.move_and_collide(way * reach)
			if hit == null or (hit.get_collider() as Node).name != "BlockBody":
				return _close("A hall block did not stop the walker")
			return _close("")
	return _close("No clear floor beside any hall block")


func test_wind_slows_a_walker_half_as_much_and_the_line_follows_them() -> String:
	await _open(VallesDepth.ZONE, 1)
	_key(KEY_F)
	await _settle()
	var grid: PackedStringArray = TunnelRock.grid()
	var open_at := Vector3.INF
	var shelter_at := Vector3.INF
	for y: int in grid.size():
		for x: int in grid[y].length():
			if grid[y][x] == "#":
				continue
			if VallesDepth.sheltered(grid, Vector2i(x, y)):
				shelter_at = TunnelRock.at_in(grid, Vector2i(x, y))
			else:
				open_at = TunnelRock.at_in(grid, Vector2i(x, y))
	if not open_at.is_finite() or not shelter_at.is_finite():
		return _close("No open and sheltered floor to compare")
	var hour: int = -1
	for h: int in 24:
		if VallesDepth.gusting(GameState.world_seed, 1, h / 24.0 + 0.001):
			hour = h
			break
	if hour < 0:
		return _close("No gust in a day")
	GameClock.elapsed_days = hour / 24.0 + 0.001
	_walk_to(shelter_at)
	(_scene.get("_hud") as FieldPhoneHUD)._log_lines.clear()
	_walk_to(open_at)
	if not _said(PlayerText.glue(VallesDepth.wind_text(true, false))):
		return _close("No wind line for a walker in the open")
	var walker: TunnelWalker = _own()
	walker.walk(Vector3.RIGHT, 0.016)
	var share: float = walker.velocity.length() / walker.speed_for(false)
	var want: float = 1.0 - (1.0 - VallesDepth.GUST_FACTOR) * 0.5
	if not is_equal_approx(share, want):
		return _close("A walker in a gust moves at %f, not %f" % [share, want])
	return _close("")
