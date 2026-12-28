extends "res://tests/coop_net.gd"
## Slice 836: on foot in the Colony Mine, beside the trip rover. The host's rules.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const ZONE: String = MineDepth.ZONE
const TUNNEL: String = "rover_1_tunnels"
const FAR := Vector3(8.0, 0.0, 0.0)

var _made: Array[Node] = []
var _clock: float = -1.0


func _walkers(session: Node) -> Node:
	var state: Node = session.commands.state
	var rovers: Node = RoversScript.new()
	rovers.start(session, state)
	state.rover_transforms["rover_1"] = Transform3D.IDENTITY
	state.rover_owners["rover_1"] = "player_1"
	var walkers: Node = WalkersScript.new()
	walkers.start(session, state, rovers)
	state.walkers_node = walkers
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


## The trip rover at `rover_at` on `depth`, and both players down there with it.
func _below(state: Node, depth: int, rover_at: Vector3) -> void:
	state.rover_zone = ZONE
	state.rover_depth = depth
	for player_id: String in ["player_1", "player_2"]:
		state.player_places[player_id] = [ZONE, depth]
	state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, rover_at)


## Puts `player_id` on foot exactly at `at`, then parks the rover at `rover_at`.
func _stand(walkers: Node, at: Vector3, rover_at: Vector3, player_id: String = "player_1") -> void:
	var state: Node = walkers.farm
	walkers._put_in_zone(player_id, ZONE, state.rover_depth, [at.x, 0.0, at.z, 0.0, 0.0])
	state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, rover_at)


func _floor_beside(walkers: Node) -> Vector3:
	var grid: PackedStringArray = ZoneDepth.grid_for(walkers.farm.rover_depth, walkers.farm.world_seed, GameClock.get_day_index(), ZONE, walkers.farm.basalt_cleared)
	for y: int in grid.size():
		for x: int in grid[y].length():
			var at: Vector3 = TunnelRock.at_in(grid, Vector2i(x, y))
			if walkers._zone_floor(at, Walker.RADIUS_M):
				return at
	return Vector3.INF


func test_out_and_in_at_the_hub_and_a_level_down() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	for depth: int in [0, 1]:
		_below(state, depth, Vector3.ZERO)
		var at: Vector3 = _floor_beside(walkers)
		state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, at)
		if walkers.get_out("player_1", at.x, at.z) != "" or not walkers.beside_rover("player_1"):
			return _end_with("Out at depth %d" % depth)
		# Rock all round the map: a step far outside it is refused.
		walkers._on_walked("player_1", [at.x + 200.0, 0.0, at.z, 0.0, 4.0, WalkersScript.zone_tag(ZONE, depth)], 1000)
		if walkers.spot(walkers.pose_of("player_1")).distance_to(at) > 0.01:
			return _end_with("Walls stop the walker at depth %d" % depth)
		if walkers.get_in("player_1") != "" or walkers.is_out("player_1"):
			return _end_with("In at depth %d" % depth)
	return _end_with("")


func test_only_the_tubes_have_a_pool() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	_below(state, 0, Vector3.ZERO)
	if walkers._in_pool(TunnelRock.SUMP):
		return _end_with("No pool in the mine hub")
	state.rover_zone = ZoneDepth.ZONE
	if not walkers._in_pool(TunnelRock.SUMP):
		return _end_with("The tubes' pool still blocks")
	return _end_with("")


func test_crates_work_from_the_walker_or_the_tractor() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	state.crystal_ore = 100
	state.credits = 100000
	for buy: Array in [[&"buy_mine_props", MineDepth.crate_position()], [&"buy_mine_fan", MineDepth.fan_crate_position()]]:
		var there: Vector3 = buy[1]
		state.mine_props = 0
		state.mine_fans = 0
		_below(state, 0, there)
		_stand(walkers, there + FAR, there)
		var reply: String = str(state.call(buy[0], "player_1"))
		if reply != "You are too far from the crate.":
			return _end_with("%s from too far, tractor near: %s" % [buy[0], reply])
		_stand(walkers, there, there + FAR)
		reply = str(state.call(buy[0], "player_1"))
		if reply != "":
			return _end_with("%s on foot: %s" % [buy[0], reply])
		state.mine_props = 0
		state.mine_fans = 0
		walkers._go_in("player_1")
		state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, there)
		reply = str(state.call(buy[0], "player_1"))
		if reply != "":
			return _end_with("%s from the tractor: %s" % [buy[0], reply])
	return _end_with("")


## A world whose depth 1 has a hazard of `key` today: [the hazard, the layout].
func _hazard(state: Node, key: String) -> Array:
	var day: int = GameClock.get_day_index()
	for world: int in 400:
		var today: Dictionary = MineDepth.layout(world, 1, day)
		var found: Variant = today.get(key)
		if key == "bad_air" and not (found as Dictionary).is_empty():
			state.world_seed = world
			return [found, today]
		if key != "bad_air" and not (found as Array).is_empty():
			state.world_seed = world
			return [found[0], today]
	return []


func test_hazards_are_worked_from_the_walker() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	for job: Array in [["rockfalls", &"shore_room"], ["bad_air", &"clear_bad_air"], ["charges", &"make_charge_safe"]]:
		var found: Array = _hazard(state, job[0])
		if found.is_empty():
			return _end_with("No %s in 400 worlds" % job[0])
		var hazard: Dictionary = found[0]
		var day: int = GameClock.get_day_index()
		var there: Vector3 = TunnelRock.at_in(found[1]["grid"], hazard["cell"])
		if job[0] == "bad_air":
			there = MineDepth.pocket_position(hazard)
		elif job[0] == "charges":
			there = MineDepth.charge_position(hazard)
		state.mine_props = 9
		state.mine_fans = 9
		_below(state, 1, there)
		_stand(walkers, there + Vector3(40.0, 0.0, 0.0), there)
		var reply: String = str(state.call(job[1], hazard["id"], day, "player_1"))
		if not reply.begins_with("You are too far"):
			return _end_with("%s from too far, tractor near: %s" % [job[1], reply])
		_stand(walkers, there, there + Vector3(40.0, 0.0, 0.0))
		reply = str(state.call(job[1], hazard["id"], day, "player_1"))
		if reply != "":
			return _end_with("%s on foot: %s" % [job[1], reply])
	return _end_with("")


func test_finds_lift_and_camp_from_the_walker() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	state.credits = 100000
	state.crystal_ore = 100
	var day: int = GameClock.get_day_index()
	# A find with nothing in its way.
	var today: Dictionary = MineDepth.layout(state.world_seed, 1, day)
	var find: Dictionary = {}
	for one: Dictionary in today["finds"]:
		if MineDepth.find_problem(today, str(one["id"]), 0.0, GameClock.elapsed_days) == "":
			find = one
			break
	if find.is_empty():
		return _end_with("No open find at depth 1")
	var there: Vector3 = TunnelRock.at_in(today["grid"], find["cell"])
	_below(state, 1, there)
	_stand(walkers, there + Vector3(40.0, 0.0, 0.0), there)
	if state.take_find(str(find["id"]), day, "player_1") == "":
		return _end_with("A find is not taken from too far, tractor near")
	_stand(walkers, there, there + Vector3(40.0, 0.0, 0.0))
	var reply: String = state.take_find(str(find["id"]), day, "player_1")
	if reply != "" and not MineDepth.is_case_fallback_reply(reply):
		return _end_with("A find on foot: %s" % reply)
	var depth: int = ZoneDepth.LIFT_EVERY
	var lift: Vector3 = ZoneDepth.lift_position(depth)
	_below(state, depth, lift)
	_stand(walkers, lift + Vector3(40.0, 0.0, 0.0), lift)
	reply = state.repair_lift("player_1")
	if reply != "Walk closer." and reply != state.mine_deep_problem():
		return _end_with("Lift repair from too far: %s" % reply)
	_below(state, 0, Vector3.ZERO)
	state.camps_open.append(ZONE)
	var camp: Vector3 = Camp.position(ZONE)
	_stand(walkers, camp, camp + Vector3(40.0, 0.0, 0.0))
	reply = state.buy_camp_supplies("player_1")
	if reply != "":
		return _end_with("Camp supplies on foot: %s" % reply)
	_stand(walkers, camp + Vector3(40.0, 0.0, 0.0), camp)
	if state.buy_camp_supplies("player_1") == "":
		return _end_with("No camp supplies from too far, tractor near")
	return _end_with("")


func test_the_suit_lamp() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	_below(state, 0, Vector3.ZERO)
	_stand(walkers, Vector3.ZERO, FAR)
	var lights: bool = state.rover_lights
	if state.set_rover_lights(not walkers.suit_lamps.get("player_1", false), "player_1") != "":
		return _end_with("The lamp switches")
	if not walkers.suit_lamps.get("player_1", false) or state.rover_lights != lights:
		return _end_with("The suit lamp, not the tractor's lights")
	return _end_with("")


func test_each_hatch_on_foot_and_from_the_tractor() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	for id: String in [MineCrawl.ID, VentMaze.ID]:
		var hatch: Vector3 = MineCrawl.hub_position() if id == MineCrawl.ID else VentMaze.hub_position()
		var area: WalkArea = WalkArea.get_area(id)
		var spawn: Vector3 = area.cell_to_world(area.spawn_cell)
		var pose: Array = [spawn.x, spawn.y, spawn.z, 0.0, 0.0]
		_below(state, 0, hatch)
		_stand(walkers, hatch + FAR, hatch)
		if walkers._may_enter_area("player_1", area, spawn):
			return _end_with("%s: not from far off, however near the tractor is" % id)
		_stand(walkers, hatch, hatch + FAR)
		if not walkers._may_enter_area("player_1", area, spawn):
			return _end_with("%s: in from the walker's place" % id)
		walkers.enter_area("player_1", id, pose)
		walkers.leave_area("player_1")
		if not walkers.beside_rover("player_1") or walkers.spot(walkers.pose_of("player_1")).distance_to(hatch) > 0.01:
			return _end_with("%s: back on foot at the hatch" % id)
		walkers._go_in("player_1")
		state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, hatch)
		if not walkers._may_enter_area("player_1", area, spawn):
			return _end_with("%s: in from the tractor" % id)
		walkers.enter_area("player_1", id, pose)
		walkers.leave_area("player_1")
		if walkers.is_out("player_1"):
			return _end_with("%s: from the tractor, back to the tractor" % id)
		# The tractor goes while the walker is down there: aboard, not left behind.
		_stand(walkers, hatch, hatch)
		walkers.enter_area("player_1", id, pose)
		state.rover_depth = 1
		walkers.leave_area("player_1")
		if walkers.is_out("player_1"):
			return _end_with("%s: nobody is left on a level alone" % id)
	return _end_with("")


func test_nobody_is_left_on_foot() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	for how: String in ["level", "drive out", "day turn", "rescue", "dropped guest"]:
		_below(state, 0, Vector3.ZERO)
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
			return _end_with("Still on foot after: %s" % how)
	return _end_with("")


func test_a_guest_is_served_by_the_host_on_foot() -> String:
	var host: Node = _host()
	var walkers: Node = _walkers(host)
	_guest(host)
	var state: Node = walkers.farm
	state.crystal_ore = 100
	state.credits = 100000
	var crate: Vector3 = MineDepth.crate_position()
	_below(state, 0, crate)
	_stand(walkers, crate, crate + FAR, "player_2")
	for ask: Array in [[&"buy_mine_props", []], [&"set_rover_lights", [true]]]:
		var reply: String = str(host.commands.execute("player_2", ask[0], ask[1]))
		if reply != "":
			return _end_with("%s for a guest on foot: %s" % [ask[0], reply])
	if str(host.commands.execute("player_2", &"move_rover_mine", [false])) == "":
		return _end_with("Driving out needs boarding")
	return _end_with("")


func test_bad_air_locks_a_walker_out_of_finds_with_the_same_words() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	var day: int = GameClock.get_day_index()
	var find: Dictionary = {}
	for world: int in 400:
		var today: Dictionary = MineDepth.layout(world, 1, day)
		for one: Dictionary in today["finds"]:
			if MineDepth.air_problem(today, str(one["id"])) != "":
				state.world_seed = world
				find = one
				break
		if not find.is_empty():
			break
	if find.is_empty():
		return _end_with("No find in bad air in 400 worlds")
	var today: Dictionary = MineDepth.layout(state.world_seed, 1, day)
	var there: Vector3 = TunnelRock.at_in(today["grid"], find["cell"])
	_below(state, 1, there)
	_stand(walkers, there, there + FAR)
	var reply: String = state.take_find(str(find["id"]), day, "player_1")
	if reply != MineDepth.AIR_REFUSAL_TEXT:
		return _end_with("A walker in bad air is told: %s" % reply)
	if float(state.bad_air_until.get("player_1", 0.0)) <= GameClock.elapsed_days:
		return _end_with("Bad air locks the walker out as it does the tractor")
	reply = state.take_find(str(find["id"]), day, "player_1")
	if not reply.begins_with("Bad air") and reply != MineDepth.lockout_problem(float(state.bad_air_until["player_1"]), GameClock.elapsed_days):
		return _end_with("The lockout notice differs on foot: %s" % reply)
	return _end_with("")


func test_cases_are_taken_on_foot_and_not_from_far() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	var day: int = GameClock.get_day_index()
	var case_find: Dictionary = {}
	for world: int in 400:
		var today: Dictionary = MineDepth.layout(world, 1, day)
		for one: Dictionary in today["finds"]:
			if str(one["kind"]) == MineDepth.CASE and MineDepth.find_problem(today, str(one["id"]), 0.0, GameClock.elapsed_days) == "":
				state.world_seed = world
				case_find = one
				break
		if not case_find.is_empty():
			break
	if case_find.is_empty():
		return _end_with("No open case find in 400 worlds")
	var today: Dictionary = MineDepth.layout(state.world_seed, 1, day)
	var there: Vector3 = TunnelRock.at_in(today["grid"], case_find["cell"])
	_below(state, 1, there)
	_stand(walkers, there + Vector3(40.0, 0.0, 0.0), there)
	if state.take_find(str(case_find["id"]), day, "player_1") == "":
		return _end_with("A case is not taken from too far, tractor near")
	_stand(walkers, there, there + Vector3(40.0, 0.0, 0.0))
	var reply: String = state.take_find(str(case_find["id"]), day, "player_1")
	if reply != "" and not MineDepth.is_case_fallback_reply(reply):
		return _end_with("A case on foot: %s" % reply)
	return _end_with("")


func test_a_tractor_beside_a_walker_never_traps_getting_in() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	_below(state, 0, Vector3.ZERO)
	var at: Vector3 = _floor_beside(walkers)
	# The tractor sits right on the walker, and then a metre off: getting in works from both.
	for gap: float in [0.0, 1.0]:
		state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, at)
		if walkers.get_out("player_1", at.x + gap, at.z) != "":
			state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, at - Vector3(gap, 0.0, 0.0))
			if walkers.get_out("player_1", at.x, at.z) != "":
				return _end_with("Could not get out with the tractor %.1f m off" % gap)
		if walkers.get_in("player_1") != "":
			return _end_with("Could not get in with the tractor %.1f m off" % gap)
	return _end_with("")


func test_a_guest_does_each_action_through_the_host() -> String:
	var host: Node = _host()
	var walkers: Node = _walkers(host)
	_guest(host)
	var state: Node = walkers.farm
	state.crystal_ore = 100
	state.credits = 100000
	state.mine_props = 9
	state.mine_fans = 9
	var crate: Vector3 = MineDepth.crate_position()
	_below(state, 0, crate + FAR)
	_stand(walkers, MineDepth.fan_crate_position(), crate + FAR, "player_2")
	var ask: Dictionary = {
		&"buy_mine_fan": [], &"set_rover_lights": [true], &"buy_mine_props": [],
	}
	_stand(walkers, crate, crate + FAR, "player_2")
	for action: StringName in ask:
		var reply: String = str(host.commands.execute("player_2", action, ask[action]))
		if action == &"buy_mine_fan":
			continue
		if reply != "":
			return _end_with("%s for a guest on foot: %s" % [action, reply])
	_stand(walkers, MineDepth.fan_crate_position(), crate + FAR, "player_2")
	if str(host.commands.execute("player_2", &"buy_mine_fan", [])) != "":
		return _end_with("A fan for a guest on foot beside the fan crate")
	# The same asks from too far, the tractor beside the crate, are refused.
	_stand(walkers, crate + FAR * 3.0, crate, "player_2")
	for action: StringName in [&"buy_mine_props", &"buy_mine_fan"]:
		if str(host.commands.execute("player_2", action, [])) == "":
			return _end_with("%s for a far guest, tractor near, was allowed" % action)
	# Hatches: from where they stand, not from the tractor.
	for hatch: Array in [[MineCrawl.ID, MineCrawl.hub_position()], [VentMaze.ID, VentMaze.hub_position()]]:
		var area: WalkArea = WalkArea.get_area(hatch[0])
		var spawn: Vector3 = area.cell_to_world(area.spawn_cell)
		_below(state, 0, hatch[1])
		_stand(walkers, hatch[1] + FAR, hatch[1], "player_2")
		if walkers._may_enter_area("player_2", area, spawn):
			return _end_with("%s for a far guest, tractor near, was allowed" % hatch[0])
		_stand(walkers, hatch[1], hatch[1] + FAR, "player_2")
		if not walkers._may_enter_area("player_2", area, spawn):
			return _end_with("%s for a guest on foot at the hatch" % hatch[0])
	return _end_with("")


func test_a_late_joiner_leaves_nobody_on_foot_alone() -> String:
	var host: Node = _host()
	var walkers: Node = _walkers(host)
	var state: Node = host.commands.state
	_below(state, 0, Vector3.ZERO)
	_stand(walkers, Vector3.ZERO, Vector3.ZERO)
	_guest(host)
	walkers._on_player_joined("player_2")
	# The guest comes in on the farm, not in the mine; the host's walker stays aboard-able.
	if walkers.is_out("player_2"):
		return _end_with("A joiner arrived on foot")
	state.player_places["player_2"] = ["farm", 0]
	walkers.prune_zone()
	state.rover_zone = ""
	walkers.prune_zone()
	if walkers.is_out("player_1"):
		return _end_with("The host's walker was left in a mine with no tractor")
	return _end_with("")
