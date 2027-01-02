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
	# The host's gate reads walkers from here: without it the gate asks the global autoload.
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


func test_seams_pay_once_at_each_depth_and_count_for_bram() -> String:
	var walkers: Node = _walkers(_session())
	var farm: Node = walkers.farm
	var who: String = "player_1"
	var day: int = GameClock.get_day_index()
	farm.lab_xp = farm.xp_for_level(24)
	farm.lifts_repaired[ZONE] = [3]
	farm.add_skill_xp(who, "hand_mining", farm.xp_for_level(61))
	farm.tools.crystal_pickaxe = 1
	var week: Dictionary = preload("res://tests/helpers/no_first_week.gd").off()
	farm.update_quests()
	preload("res://tests/helpers/no_first_week.gd").back(week)
	QuestEngine.accept_offer(farm, BuiltWheels.ore_run(), who)
	var mined: int = 0
	for depth: int in range(1, MineDepth.MAX_DEPTH + 1):
		_below(farm, depth, ZoneDepth.start_transform().origin)
		var layout: Dictionary = MineDepth.layout(farm.world_seed, depth, day)
		var seams: Array[Dictionary] = HandMining.zone_seams(ZONE, farm.world_seed, depth, day)
		for index: int in seams.size():
			var seam: Dictionary = seams[index]
			var at: Vector3 = TunnelRock.at_in(layout.grid, seam.cell)
			_stand(walkers, at, at + FAR)
			var stone: int = farm.stone
			var ore: int = farm.crystal_ore
			var xp: int = farm.skill_xp("hand_mining", who)
			var source: int = farm.action_count(seam.node.source, who)
			var reply: String = farm.take_find(seam.id, day, who)
			if reply != "" or farm.take_find(seam.id, day, who) == "":
				return _end_with("Expected one payout for %s. %s" % [seam.id, reply])
			mined += 1
			var pieces: int = 2 if index < 2 else [0, 3, 1, 1, 3, 4, 6][depth]
			var gain: int = 25 if index < 2 else [0, 40, 99, 99, 389, 1534, 6051][depth]
			var rock: bool = index < 2 or depth == 1
			if farm.stone != stone + (pieces if rock else 0) or farm.crystal_ore != ore + (0 if rock else pieces):
				return _end_with("Wrong stock for " + seam.id)
			if farm.skill_xp("hand_mining", who) != xp + gain or farm.action_count(seam.node.source, who) != source + 1:
				return _end_with("Wrong hand mining progress for " + seam.id)
			if farm.action_count("mine_fissure", who) != mined or BuiltWheels.count(farm, who, "finds") != 2 * mined:
				return _end_with("Wrong wheel counts for " + seam.id)
			if mined == 2 and not farm.mine_gate_open:
				return _end_with("Two seams should open Bram's gate")
			if mined == 5 and not QuestEngine.is_done(farm, "brams_ore_run", who):
				return _end_with("Five seams should finish Bram's Ore Run")
	return _end_with("" if mined == 3 * MineDepth.MAX_DEPTH else "Missing deposits")


func test_seam_requires_the_walker_here_today_with_a_pick() -> String:
	var walkers: Node = _walkers(_session())
	var farm: Node = walkers.farm
	var day: int = GameClock.get_day_index()
	var who: String = "player_1"
	var seams: Array[Dictionary] = HandMining.zone_seams(ZONE, farm.world_seed, 2, day)
	var grid: PackedStringArray = MineDepth.layout(farm.world_seed, 2, day).grid
	var at: Vector3 = TunnelRock.at_in(grid, seams[0].cell)
	_below(farm, 2, at)
	if farm.take_find(seams[0].id, day, who) == "":
		return _end_with("The tractor mined a seam")
	_stand(walkers, at + FAR, at)
	if farm.take_find(seams[0].id, day, who) == "":
		return _end_with("A distant walker used the tractor's reach")
	_stand(walkers, at, at + FAR)
	if farm.take_find(seams[0].id, day - 1, who) == "" or farm.take_find("d1_seam0", day, who) == "" or farm.take_find("d2_seam3", day, who) == "":
		return _end_with("Wrong floor accepted")
	farm.bad_air_until[who] = GameClock.elapsed_days + 0.01
	if "breath" not in farm.take_find(seams[0].id, day, who):
		return _end_with("Bad air lockout missed a seam")
	farm.bad_air_until.clear()
	_stand(walkers, TunnelRock.at_in(grid, seams[2].cell), at)
	if "Hand Mining 16" not in farm.take_find(seams[2].id, day, who):
		return _end_with("Quartz needs Hand Mining 16")
	farm.add_skill_xp(who, "hand_mining", farm.xp_for_level(16))
	if "pickaxe" not in farm.take_find(seams[2].id, day, who).to_lower():
		return _end_with("Quartz needs a pickaxe")
	for area: String in [MineCrawl.ID, VentMaze.ID]:
		walkers.enter_area(who, area)
		if farm.take_find(seams[0].id, day, who) == "":
			return _end_with("Mined from " + area)
	return _end_with("" if farm.finds_taken.is_empty() else "A refusal took a seam")


func test_guest_seam_beside_the_tractor_and_two_requests() -> String:
	var host: Node = _host()
	var walkers: Node = _walkers(host)
	host.commands.walkers = walkers
	var guest: Node = _guest(host)
	var farm: Node = walkers.farm
	var day: int = GameClock.get_day_index()
	var grid: PackedStringArray = MineDepth.layout(farm.world_seed, 1, day).grid
	var seams: Array[Dictionary] = HandMining.zone_seams(ZONE, farm.world_seed, 1, day)
	var before: int = farm.stone
	_below(farm, 1, ZoneDepth.start_transform().origin)
	for index: int in 2:
		var at: Vector3 = TunnelRock.at_in(grid, seams[index].cell)
		_stand(walkers, at, at + Vector3.RIGHT * 2.0, "player_2")
		var args: Array = [seams[index].id, day]
		var got: Array = _request(guest, &"take_find", args)
		var local: String = "aboard"
		if index == 1:
			_stand(walkers, at, at + FAR)
			local = host.commands.execute("player_1", &"take_find", args)
		if not _until(func() -> bool: return not got.is_empty()) or (got[0] == "") == (local == ""):
			return _end_with("Exactly one player should get the seam. %s / %s" % [got, local])
		if farm.stone != before + 2 * (index + 1) or farm.action_count("mine_fissure", "player_2") < 1:
			return _end_with("Guest stock or credit missing")
	return _end_with("")


func test_mined_seam_survives_loading_and_other_zones_stay_strict() -> String:
	var walkers: Node = _walkers(_session())
	var farm: Node = walkers.farm
	var day: int = GameClock.get_day_index()
	var old: Dictionary = farm.farm_to_dict().duplicate(true)
	var seam: Dictionary = HandMining.zone_seams(ZONE, farm.world_seed, 1, day)[0]
	var at: Vector3 = TunnelRock.at_in(MineDepth.layout(farm.world_seed, 1, day).grid, seam.cell)
	farm.rover_lent = true
	farm.mine_gate_open = true
	_below(farm, 1, at)
	_stand(walkers, at, at)
	if farm.take_find(seam.id, day, "player_1") != "":
		return _end_with("Could not mine before saving")
	var loaded: Node = _session().commands.state
	var problem: String = loaded.farm_from_dict(farm.farm_to_dict())
	if problem != "" or seam.id not in ZoneDepth.taken_today(loaded.finds_taken, ZONE, day):
		return _end_with("Lost a mined seam on load. " + problem)
	if loaded.farm_from_dict(old) != "" or not loaded.finds_taken.is_empty():
		return _end_with("Old save without seams did not load cleanly")
	for pair: Array in [[AquiferDepth.ZONE, seam.id], [ZONE, "d7_seam0"], [ZONE, "d1_seam3"]]:
		if ZoneDepth.taken_problem(ZoneDepth.with_taken({}, pair[0], day, pair[1])) == "":
			return _end_with("Accepted an invalid seam %s" % [pair])
	return _end_with("")


# --- Every walker action goes through the host's rules (review round) -------------------

## The fixture a job needs, rebuilt each time it is called, or {} if the world has none. `name` is
## a job below. Keys: args, spot, depth, action (the host command), and for the checks `kind`
## (a find's kind) and `id` (a hazard's id).
func _prepare(state: Node, name: String) -> Dictionary:
	var day: int = GameClock.get_day_index()
	state.credits = 100000
	state.crystal_ore = 100
	state.mine_props = 9
	state.mine_fans = 9
	state.camp_supplies = 0
	state.finds_taken = {}
	state.rooms_shored = {}
	state.air_cleared = {}
	state.charges_safe = {}
	state.lifts_repaired = {}
	match name:
		"buy_mine_props":
			state.mine_props = 0
			return { "args": [], "spot": MineDepth.crate_position(), "depth": 0 }
		"buy_mine_fan":
			state.mine_fans = 0
			return { "args": [], "spot": MineDepth.fan_crate_position(), "depth": 0 }
		"shore_room", "clear_bad_air", "make_charge_safe":
			var key: String = { "shore_room": "rockfalls", "clear_bad_air": "bad_air", "make_charge_safe": "charges" }[name]
			var found: Array = _hazard(state, key)
			if found.is_empty():
				return {}
			var hazard: Dictionary = found[0]
			var there: Vector3 = TunnelRock.at_in(found[1]["grid"], hazard["cell"])
			if key == "bad_air":
				there = MineDepth.pocket_position(hazard)
			elif key == "charges":
				there = MineDepth.charge_position(hazard)
			return { "args": [hazard["id"], day], "spot": there, "depth": 1, "id": str(hazard["id"]) }
		"take_find", "take_find_result", "take_case":
			for world: int in 400:
				var today: Dictionary = MineDepth.layout(world, 1, day)
				for one: Dictionary in today["finds"]:
					if (str(one["kind"]) == MineDepth.CASE) == (name == "take_case") and MineDepth.find_problem(today, str(one["id"]), 0.0, GameClock.elapsed_days) == "":
						state.world_seed = world
						return { "args": [str(one["id"]), day], "spot": TunnelRock.at_in(today["grid"], one["cell"]), "depth": 1, "kind": str(one["kind"]), "action": &"take_find" if name == "take_case" else StringName(name) }
			return {}
		"mine_seam":
			var seam: Dictionary = HandMining.zone_seams(ZONE, state.world_seed, 1, day)[0]
			return { "args": [seam["id"], day], "spot": TunnelRock.at_in(MineDepth.layout(state.world_seed, 1, day)["grid"], seam["cell"]), "depth": 1, "action": &"take_find" }
		"repair_lift":
			return { "args": [], "spot": ZoneDepth.lift_position(ZoneDepth.LIFT_EVERY), "depth": ZoneDepth.LIFT_EVERY }
		"use_lift":
			# The lift down there is mended, so the ride up is on offer.
			state.lifts_repaired = { MineDepth.ZONE: [ZoneDepth.LIFT_EVERY] }
			return { "args": [0], "spot": ZoneDepth.lift_position(ZoneDepth.LIFT_EVERY), "depth": ZoneDepth.LIFT_EVERY }
		"change_depth":
			return { "args": [1], "spot": MineDepth.hatch_position(), "depth": 0 }
		"buy_camp_supplies":
			state.camps_open.append(ZONE)
			return { "args": [], "spot": Camp.position(ZONE), "depth": 0 }
		"set_rover_lights":
			return { "args": [true], "spot": Vector3.ZERO, "depth": 0, "anywhere": true }
	return {}


## The actions the mine lets a walker do; each must be a name in CoopWalkers.ZONE_ACTIONS.
const JOBS: Array[String] = [
	"buy_mine_props", "buy_mine_fan", "shore_room", "clear_bad_air", "make_charge_safe", "take_find",
	"take_find_result", "take_case", "mine_seam", "repair_lift", "use_lift", "change_depth", "buy_camp_supplies", "set_rover_lights",
]


## What a job's host reply says: a find result's own text and success, or the text itself.
func _reply_text(reply: Variant) -> String:
	if reply is Dictionary:
		return str((reply as Dictionary).get("text", ""))
	return str(reply)


## True for the host's "too far" refusals, in the tractor's or the walker's words.
func _is_reach_refusal(text: String) -> bool:
	var low: String = text.to_lower()
	return low.contains("too far") or low.contains("walk closer")


## The farm numbers a job may change; equal before and after a refused ask.
func _numbers(state: Node, walkers: Node, who: String) -> String:
	return var_to_str([state.credits, state.crystal_ore, state.mine_props, state.mine_fans, state.camp_supplies,
		state.rover_depth, state.finds_taken, state.rooms_shored, state.air_cleared, state.charges_safe,
		state.lifts_repaired, walkers.suit_lamps.get(who, null), state.stone, state.action_count("mine_fissure", who)])


## "" if the job really happened after an allowed ask: its own state change, by name.
func _happened(state: Node, walkers: Node, name: String, job: Dictionary, reply: Variant, before: Dictionary, who: String) -> String:
	var day: int = GameClock.get_day_index()
	var depth: int = int(job["depth"])
	var text: String = _reply_text(reply)
	match name:
		"buy_mine_props":
			if state.mine_props != before["props"] + MineDepth.PROPS_PER_BUY or state.crystal_ore != before["ore"] - MineDepth.PROP_COST_ORE:
				return "props %d -> %d, ore %d -> %d" % [before["props"], state.mine_props, before["ore"], state.crystal_ore]
		"buy_mine_fan":
			if state.mine_fans != before["fans"] + MineDepth.FANS_PER_BUY or state.credits != before["credits"] - MineDepth.FAN_COST_CREDITS:
				return "fans %d -> %d, credits %d -> %d" % [before["fans"], state.mine_fans, before["credits"], state.credits]
		"shore_room":
			if MineDepth.shored_today(state.rooms_shored, day, depth).size() != 1 or state.mine_props != before["props"] - MineDepth.PROPS_PER_ROOM:
				return "the room was not shored or no props were spent"
		"clear_bad_air":
			if MineDepth.air_cleared_today(state.air_cleared, day, depth).size() != 1:
				return "the bad air is still there"
			if state.mine_fans != before["fans"] - MineDepth.FANS_PER_POCKET:
				return "fans %d -> %d" % [before["fans"], state.mine_fans]
		"make_charge_safe":
			if MineDepth.charges_safe_today(state.charges_safe, day, depth).size() != 1:
				return "the charge is not safe"
		"take_find", "take_find_result", "take_case":
			if ZoneDepth.taken_today(state.finds_taken, MineDepth.ZONE, day).size() != 1:
				return "the find was not taken"
			if name == "take_find_result":
				if not (reply is Dictionary) or (reply as Dictionary).get("ok", null) != true:
					return "the result's ok field is not true: %s" % str(reply)
			elif name == "take_find":
				if text != "":
					return "text %s" % text
				var pay: Dictionary = MineDepth.reward(str(job["kind"]), 1)
				if state.credits != before["credits"] + int(pay.get("credits", 0)) or state.crystal_ore != before["ore"] + int(pay.get("crystal_ore", 0)):
					return "the find paid nothing like %s" % str(pay)
			elif text != "" and not MineDepth.is_case_fallback_reply(text):
				return "text %s" % text
		"mine_seam":
			if ZoneDepth.taken_today(state.finds_taken, MineDepth.ZONE, day) != [job["args"][0]]:
				return "the seam was not emptied"
			if state.stone != before["stone"] + 2 or state.action_count("mine_fissure", who) != before["mined"] + 1:
				return "stone %d -> %d, mined %d -> %d" % [before["stone"], state.stone, before["mined"], state.action_count("mine_fissure", who)]
		"repair_lift":
			var cost: Vector2i = ZoneDepth.lift_cost(depth)
			if not state.is_lift_repaired(MineDepth.ZONE, depth) or state.credits != before["credits"] - cost.x or state.crystal_ore != before["ore"] - cost.y:
				return "the lift is not repaired for its price"
		"use_lift":
			if state.rover_depth != 0:
				return "the tractor is still at depth %d" % state.rover_depth
		"change_depth":
			if state.rover_depth != 1:
				return "the tractor is at depth %d, not 1" % state.rover_depth
		"buy_camp_supplies":
			if state.camp_supplies != before["camp"] + 1 or state.credits != before["credits"] - Camp.SUPPLY_COST_CREDITS:
				return "supplies %d, credits %d" % [state.camp_supplies, state.credits]
		"set_rover_lights":
			if walkers.suit_lamps.get(who, false) != true:
				return "the suit lamp is not on"
	if name != "take_find_result" and name != "take_case" and name != "take_find" and text != "":
		return "text %s" % text
	return ""


## One walker, `who`, asks the host for each job through host.commands.execute. First from 40 m
## off with the tractor beside the spot, on a freshly built fixture: it must be refused for
## reach, and nothing may change. Then the fixture is built again and the ask is made from the
## spot: it must really happen. Every failure is gathered, so one run shows all of them.
func _every_job_through_the_host(who: String) -> String:
	var host: Node = _host()
	var walkers: Node = _walkers(host)
	_guest(host)
	var state: Node = walkers.farm
	var problems: Array[String] = []
	for name: String in JOBS:
		var job: Dictionary = _prepare(state, name)
		if job.is_empty():
			return _end_with("%s: nothing to try in 400 worlds" % name)
		var action: StringName = job.get("action", StringName(name))
		var spot: Vector3 = job["spot"]
		if not job.has("anywhere"):
			_below(state, job["depth"], spot)
			_stand(walkers, spot + Vector3(40.0, 0.0, 0.0), spot, who)
			var kept: String = _numbers(state, walkers, who)
			var far: Variant = host.commands.execute(who, action, job["args"])
			var far_text: String = _reply_text(far)
			if far_text == WalkersScript.REFUSAL or far_text.begins_with("On foot"):
				problems.append("%s for %s from 40 m off was refused as on foot, not for reach: %s" % [name, who, far_text])
			elif not _is_reach_refusal(far_text):
				problems.append("%s for %s from 40 m off, tractor beside the spot, got %s, not a reach refusal" % [name, who, str(far)])
			if far is Dictionary and (far as Dictionary).get("ok", null) != false:
				problems.append("%s for %s from 40 m off: the result's ok field is not false" % [name, who])
			if _numbers(state, walkers, who) != kept:
				problems.append("%s for %s from 40 m off changed the farm" % [name, who])
		job = _prepare(state, name)
		spot = job["spot"]
		_below(state, job["depth"], spot)
		_stand(walkers, spot, spot + Vector3(40.0, 0.0, 0.0), who)
		walkers.suit_lamps.erase(who)
		var before: Dictionary = { "credits": state.credits, "ore": state.crystal_ore, "props": state.mine_props, "fans": state.mine_fans, "camp": state.camp_supplies,
			"stone": state.stone, "mined": state.action_count("mine_fissure", who) }
		var reply: Variant = host.commands.execute(who, action, job["args"])
		var text: String = _reply_text(reply)
		if text == WalkersScript.REFUSAL or text.begins_with("On foot"):
			problems.append("%s for %s on foot at the spot was refused as on foot: %s" % [name, who, text])
			continue
		var why: String = _happened(state, walkers, name, job, reply, before, who)
		if why != "":
			problems.append("%s for %s at the spot did not happen: %s (reply %s)" % [name, who, why, str(reply)])
	return _end_with("; ".join(problems))


func test_every_mine_action_goes_through_the_host_for_the_host_on_foot() -> String:
	return await _every_job_through_the_host("player_1")


func test_every_mine_action_goes_through_the_host_for_a_guest_on_foot() -> String:
	return await _every_job_through_the_host("player_2")


# --- A guest's hatch walk, through the real pose ---------------------------------------

## The gate is for the rover: a walker at it is told so by the host too, in the screen's words,
## and stays in the mine. Seated on the same pad, the same player drives out.
func test_only_a_seated_player_leaves_by_the_gate() -> String:
	var why: Array[String] = []
	for who: String in ["player_1", "player_2"]:
		var host: Node = _host()
		var walkers: Node = _walkers(host)
		_guest(host)
		var state: Node = walkers.farm
		state.rover_lent = false
		_below(state, 0, GameState.TUNNEL_EXIT)
		_stand(walkers, GameState.TUNNEL_EXIT, GameState.TUNNEL_EXIT, who)
		var said: Variant = host.commands.execute(who, &"leave_zone", [])
		if said != WalkersScript.REFUSAL or state.place_of(who) != ZONE or not walkers.is_in_zone(who, ZONE):
			why.append("%s on foot: '%s', now in %s" % [who, said, state.place_of(who)])
		walkers.in_zone.erase(who)
		said = host.commands.execute(who, &"leave_zone", [])
		if said != "" or state.place_of(who) != ZonePresence.DOME:
			why.append("%s seated: '%s', now in %s" % [who, said, state.place_of(who)])
	return _end_with("; ".join(why))


func test_a_guest_goes_in_and_out_of_each_hatch_by_the_pose_they_send() -> String:
	var host: Node = _host()
	var walkers: Node = _walkers(host)
	_guest(host)
	var state: Node = walkers.farm
	var now: int = 100000
	for id: String in [MineCrawl.ID, VentMaze.ID]:
		var hatch: Vector3 = MineCrawl.hub_position() if id == MineCrawl.ID else VentMaze.hub_position()
		var area: WalkArea = WalkArea.get_area(id)
		var spawn: Vector3 = area.cell_to_world(area.spawn_cell)
		_below(state, 0, hatch + FAR)
		_stand(walkers, hatch, hatch + FAR, "player_2")
		# Walking in: the area-tagged pose, as a guest's screen sends it.
		now += 5000
		walkers._on_walked("player_2", [spawn.x, spawn.y, spawn.z, 0.0, 0.0, id], now)
		if not walkers.is_in_area("player_2", id) or walkers.is_in_zone("player_2"):
			return _end_with("%s: the guest's pose did not take them in" % id)
		if not walkers._by_hatch.has("player_2"):
			return _end_with("%s: a guest's way back by the hatch was not noted" % id)
		# Out again: the empty tag, as the guest's screen sends it on climbing out.
		now += 5000
		walkers._on_walked("player_2", [spawn.x, spawn.y, spawn.z, 0.0, 0.0, ""], now)
		if walkers.is_in_area("player_2") or not walkers.beside_rover("player_2"):
			return _end_with("%s: the guest's way out did not put them on foot at the hatch" % id)
		if walkers.spot(walkers.pose_of("player_2")).distance_to(hatch) > 0.5:
			return _end_with("%s: back on foot away from the hatch: %s" % [id, walkers.pose_of("player_2")])
		# Far from the hatch, the same pose is refused.
		_stand(walkers, hatch + FAR * 3.0, hatch + FAR, "player_2")
		now += 5000
		walkers._on_walked("player_2", [spawn.x, spawn.y, spawn.z, 0.0, 0.0, id], now)
		if walkers.is_in_area("player_2"):
			return _end_with("%s: a guest far from the hatch was let in" % id)
	return _end_with("")


## The friend drives out, or takes the rover up or down a level, while the guest is in a hatch room.
func _friend_moves_the_rover(how: String) -> String:
	var host: Node = _host()
	var walkers: Node = _walkers(host)
	_guest(host)
	var state: Node = walkers.farm
	var now: int = 100000
	for id: String in [MineCrawl.ID, VentMaze.ID]:
		var hatch: Vector3 = MineCrawl.hub_position() if id == MineCrawl.ID else VentMaze.hub_position()
		var area: WalkArea = WalkArea.get_area(id)
		var spawn: Vector3 = area.cell_to_world(area.spawn_cell)
		_below(state, 0, hatch + FAR)
		state.rover_lent = true
		_stand(walkers, hatch, hatch + FAR, "player_2")
		now += 5000
		walkers._on_walked("player_2", [spawn.x, spawn.y, spawn.z, 0.0, 0.0, id], now)
		if not walkers.is_in_area("player_2", id):
			return _end_with("%s: the guest did not go in" % id)
		match how:
			"drive out":
				state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, GameState.TUNNEL_EXIT)
				var reply: String = str(host.commands.execute("player_1", &"move_rover_mine", [false]))
				if state.rover_zone != "":
					return _end_with("%s: the friend could not drive out: %s" % [id, reply])
			"change level":
				state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, MineDepth.hatch_position())
				state.player_places["player_1"] = [ZONE, 0]
				var reply: String = str(host.commands.execute("player_1", &"change_depth", [1]))
				if state.rover_depth != 1:
					return _end_with("%s: the friend could not change level: %s" % [id, reply])
		walkers.prune_zone()
		now += 5000
		walkers._on_walked("player_2", [spawn.x, spawn.y, spawn.z, 0.0, 0.0, ""], now)
		walkers.prune_zone()
		if walkers.is_in_area("player_2"):
			return _end_with("%s after %s: still in the room" % [id, how])
		if walkers.is_out("player_2") or walkers.is_in_zone("player_2"):
			return _end_with("%s after %s: left on foot with no tractor: %s" % [id, how, walkers.in_zone.get("player_2")])
		if walkers._by_hatch.has("player_2"):
			return _end_with("%s after %s: a stale way back by the hatch" % [id, how])
	return _end_with("")


func test_a_walker_in_a_hatch_room_is_not_stranded_when_a_friend_drives_out() -> String:
	return await _friend_moves_the_rover("drive out")


func test_a_walker_in_a_hatch_room_is_not_stranded_when_a_friend_changes_level() -> String:
	return await _friend_moves_the_rover("change level")


## The mine scene reads the local farm. Give it the floor and finds the guest actually received.
func _guest_floor(copy: Node, seams: Array[Dictionary], mined: int) -> String:
	if copy.place_of(copy.local_player_id) != ZONE or copy.depth_of(copy.local_player_id) != 1:
		return "The guest did not arrive on the first mine floor."
	var kept: Dictionary = {}
	for field: String in ["world_seed", "rover_zone", "rover_depth", "rover_transforms", "trip_on_foot", "zone_heat_trip",
			"local_player_id", "player_places", "rooms_shored", "air_cleared", "charges_safe", "finds_taken"]:
		kept[field] = GameState.get(field)
	for field: String in kept:
		GameState.set(field, copy.get(field))
	ZoneDepth.follow(copy.depth_of(copy.local_player_id), copy.world_seed, GameClock.get_day_index(), ZONE)
	var mine := preload("res://scenes/colony_mine.tscn").instantiate() as ColonyMine
	(Engine.get_main_loop() as SceneTree).root.add_child(mine)
	var problem := ""
	if mine._built_depth != copy.depth_of(copy.local_player_id) or mine._seams != seams:
		problem = "Guest seams %s differ from the host's %s." % [mine._seams, seams]
	for i: int in (seams.size() if problem == "" else 0):
		var node := mine._depth_props.find_node(seams[i].id)
		if node == null or TunnelRock.cell_of(node.position) != seams[i].cell or not node.has_node("Specimen"):
			problem = "Missing or misplaced guest deposit %s." % seams[i].id
		elif (node.get_node("Specimen") as MeshInstance3D).is_visible_in_tree() != (i >= mined):
			problem = "Wrong visibility for %s after mining %d seams." % [seams[i].id, mined]
	mine.free()
	for field: String in kept:
		GameState.set(field, kept[field])
	return problem


## The host mines one seam before a friend joins and one while the friend is away.
func test_a_late_friend_and_a_returning_one_see_what_is_mined() -> String:
	var open: bool = SaveGame.farm_open
	var was_guest: bool = FarmCommands.guest
	var layout := [ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone]
	var arrival := [ZoneDepth.arrive_pending, ZoneDepth.arrive_from]
	var host: Node = _host()
	var walkers: Node = _walkers(host)
	var farm: Node = walkers.farm
	farm.set_world_seed(424242)
	var day: int = GameClock.get_day_index()
	var grid: PackedStringArray = MineDepth.layout(farm.world_seed, 1, day).grid
	var seams: Array[Dictionary] = HandMining.zone_seams(ZONE, farm.world_seed, 1, day)
	var guest: Node = _session()
	var copy: Node = guest.commands.state
	var sending: Node = preload("res://scripts/autoload/CoopSync.gd").new()
	var receiving: Node = preload("res://scripts/autoload/CoopSync.gd").new()
	sending.start(host, farm)
	receiving.start(guest, copy)
	var ready: Array = []
	receiving.farm_ready.connect(ready.append.bind(true))
	var problem: String = ""
	SaveGame.farm_open = false
	FarmCommands.guest = true
	for index: int in 2:
		var at: Vector3 = TunnelRock.at_in(grid, seams[index].cell)
		_below(farm, 1, at + FAR)
		_stand(walkers, at, at + FAR)
		var reply: String = host.commands.execute("player_1", &"take_find", [seams[index].id, day])
		ready.clear()
		guest.join(LOCAL, host.port())
		var came: bool = _until(func() -> bool: return not ready.is_empty())
		var seen: Array = ZoneDepth.taken_today(copy.finds_taken, ZONE, day)
		if reply != "" or not came or copy.local_player_id != "player_2" or seen.size() != index + 1 or seams[index].id not in seen:
			problem = "Join %d: '%s', came %s as %s, saw %s" % [index, reply, came, copy.local_player_id, seen]
			break
		problem = _guest_floor(copy, seams, index + 1)
		if problem:
			break
		_stand(walkers, at, at + FAR, copy.local_player_id)
		if farm.tunnel_actor(copy.local_player_id) != at:
			problem = "The guest is out of reach of %s." % seams[index].id
			break
		var stone: int = farm.stone
		var got: Array = _request(guest, &"take_find", [seams[index].id, day])
		if not _until(func() -> bool: return not got.is_empty()) or got[0] != "That has been taken already." or farm.stone != stone:
			problem = "Join %d: wrong reply or payout for a mined seam: %s" % [index, got]
			break
		guest.leave()
		if not _until(func() -> bool: return host.players.size() == 1):
			problem = "The friend never left."
			break
	sending.free()
	receiving.free()
	ZoneDepth.set_local(layout[0], layout[1], layout[2])
	ZoneDepth.arrive_pending = arrival[0]
	ZoneDepth.arrive_from = arrival[1]
	FarmCommands.guest = was_guest
	SaveGame.farm_open = open
	return _end_with(problem)
