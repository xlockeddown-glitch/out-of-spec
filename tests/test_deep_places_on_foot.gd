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


func test_a_walker_cannot_take_a_driver_up_the_hatch_or_lift() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	state.rovers_node = walkers.rovers
	state.lifts_repaired[IceDepth.ZONE] = [ZoneDepth.LIFT_EVERY]
	for lift: bool in [false, true]:
		var depth: int = ZoneDepth.LIFT_EVERY if lift else 1
		var at: Vector3 = ZoneDepth.lift_position(depth) if lift else ZoneDepth.ascent_position()
		_below(state, IceDepth.ZONE, depth, GameState.TUNNEL_START.origin)
		_stand(walkers, at, GameState.TUNNEL_START.origin, "player_2")
		walkers.rovers._drivers[TUNNEL] = ["player_1", Time.get_ticks_msec() + RoversScript.HOLD_MS]
		var before: Transform3D = state.rover_transforms[TUNNEL]
		var reply: String = state.use_lift(0, "player_2") if lift else state.change_depth(0, "player_2")
		if reply != "Someone else is driving the rover." or state.rover_depth != depth or state.rover_transforms[TUNNEL] != before:
			return _end_with("A walker moved the driver's rover from depth %d: %s" % [depth, reply])
		walkers.rovers.release("player_1")
		reply = state.use_lift(0, "player_2") if lift else state.change_depth(0, "player_2")
		if reply != "" or state.rover_depth != 0:
			return _end_with("After the driver let go at depth %d: %s" % [depth, reply])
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
	state.elevator_state["weights"] = ElevatorCase.WEIGHT_RIGHT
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
		for how: String in ["level", "drive out", "day turn a level down", "day turn on rock", "rescue", "dropped guest"]:
			_below(state, zone, 1 if how == "day turn a level down" else 0, Vector3.ZERO)
			var at: Vector3 = _floor_beside(walkers)
			if not at.is_finite():
				return _end_with("No floor in %s for: %s" % [zone, how])
			_stand(walkers, at, Vector3.ZERO, "player_2")
			walkers.prune_zone()
			if not walkers.is_in_zone("player_2", zone):
				return _end_with("Not on foot in %s before: %s" % [zone, how])
			match how:
				"level":
					state.rover_depth = 1
				"drive out":
					state.rover_zone = ""
				"day turn a level down":
					# Floor tomorrow too, so that only the level can put them back.
					GameClock.elapsed_days += 1.0
					at = _floor_beside(walkers)
					walkers.in_zone["player_2"]["pose"] = [at.x, 0.0, at.z, 0.0, 0.0]
				"day turn on rock":
					walkers.in_zone["player_2"]["pose"] = [500.0, 0.0, 500.0, 0.0, 0.0]
					GameClock.elapsed_days += 1.0
				"rescue":
					state.rescue_from_tunnels("player_2")
				"dropped guest":
					walkers._on_player_left("player_2")
			walkers.prune_zone()
			if walkers.is_out("player_2"):
				return _end_with("Still on foot in %s after: %s" % [zone, how])
	return _end_with("")


## Slice 1283: a new morning at a camp leaves host and guest standing exactly where they were.
func test_a_new_day_at_a_camp_leaves_people_standing() -> String:
	var walkers: Node = _walkers(_session())
	for zone: String in ZONES:
		_below(walkers.farm, zone, 0, Vector3.ZERO)
		var at: Vector3 = _floor_beside(walkers)
		for player_id: String in ["player_1", "player_2"]:
			_stand(walkers, at, Vector3.ZERO, player_id)
		for day: int in 2:
			GameClock.elapsed_days += 1.0
			walkers.prune_zone()
			for player_id: String in ["player_1", "player_2"]:
				if not walkers.is_in_zone(player_id, zone) or walkers.spot(walkers.pose_of(player_id)) != Vector3(at.x, 0.0, at.z):
					return _end_with("%s did not stay standing in %s on morning %d" % [player_id, zone, day + 1])
	return _end_with("")


## The host refuses a guest's pose inside a hall block, in every outline, and takes one pressed to it.
func test_the_host_holds_a_guest_out_of_the_hall_blocks() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	var first_seed: int = state.world_seed
	var seen: Dictionary = {}
	var now: int = 100000
	for world_seed: int in 60:
		var variant: int = ZoneDepth.hub_variant(OlympusDepth.ZONE, world_seed)
		if seen.has(variant):
			continue
		state.set_world_seed(world_seed)
		_below(state, OlympusDepth.ZONE, 0, Vector3.ZERO)
		var tried: int = 0
		for block: Dictionary in OlympusLook.hub_blocks(world_seed):
			var centre: Vector3 = block["at"]
			var turn: float = deg_to_rad(OlympusLook.block_yaw(centre, block["salt"]))
			for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
				var half: float = absf(side.dot(block["size"] as Vector3)) * 0.5
				var pressed: Vector3 = centre + (side * (half + Walker.RADIUS_M - 0.05)).rotated(Vector3.UP, turn)
				var inside: Vector3 = centre + (side * (half - 0.3)).rotated(Vector3.UP, turn)
				if not walkers._zone_floor(pressed, 0.0) or OlympusLook.in_hub_block(world_seed, pressed, 0.0):
					continue
				var clear: Vector3 = centre + (side * (half + Walker.RADIUS_M + 0.6)).rotated(Vector3.UP, turn)
				if not walkers._zone_floor(clear, Walker.RADIUS_M) or OlympusLook.in_hub_block(world_seed, clear, Walker.RADIUS_M):
					continue
				_stand(walkers, clear, Vector3.ZERO, "player_2")
				for step: Array in [[pressed, pressed], [inside, pressed]]:
					now += 5000
					var to: Vector3 = step[0]
					walkers._on_walked("player_2", [to.x, 0.0, to.z, 0.0, 0.0, WalkersScript.zone_tag(OlympusDepth.ZONE, 0)], now)
					if walkers.spot(walkers.pose_of("player_2")).distance_to(step[1]) > 0.01:
						state.set_world_seed(first_seed)
						return _end_with("Seed %d: a guest at %s by the block at %s was judged wrong" % [world_seed, to, centre])
				tried += 1
				walkers._go_in("player_2")
		if tried == 0:
			state.set_world_seed(first_seed)
			return _end_with("Seed %d: no block face to try" % world_seed)
		seen[variant] = true
	state.set_world_seed(first_seed)
	return _end_with("" if seen.size() == OlympusDepth.HUB_PLANS.size() else "Not every hall outline was tried")


func _hatch_of(zone: String) -> Vector3:
	if zone == VallesDepth.ZONE:
		return VallesDepth.hatch_position()
	if zone == OlympusDepth.ZONE:
		return OlympusDepth.hatch_position()
	return PolarDepth.hatch_position()


func _reply_text(reply: Variant) -> String:
	return str((reply as Dictionary).get("text", "")) if reply is Dictionary else str(reply)


func test_a_guest_is_served_and_refused_through_the_host() -> String:
	var host: Node = _host()
	var walkers: Node = _walkers(host)
	_guest(host)
	var state: Node = walkers.farm
	var commands: Node = host.commands
	var day: int = GameClock.get_day_index()
	state.credits = 100000
	for zone: String in ZONES:
		state.camps_open.append(zone)
		var camp: Vector3 = Camp.position(zone)
		var up: Vector3 = ZoneDepth.ascent_position()
		var layout: Dictionary = _layout(zone, state.world_seed, day)
		var find: Dictionary = layout["finds"][0]
		var there: Vector3 = TunnelRock.at_in(layout["grid"], find["cell"])
		var asks: Array = [[0, camp, &"buy_camp_supplies", []], [0, camp, &"set_rover_lights", [true]],
				[1, there, &"take_find", [str(find["id"]), day]], [1, up, &"change_depth", [0]]]
		if zone == OlympusDepth.ZONE:
			asks.insert(2, [1, there, &"place_marker", []])
		for on_foot: bool in [true, false]:
			var how: String = "%s %s" % [zone, "on foot" if on_foot else "aboard"]
			for ask: Array in asks:
				var spot: Vector3 = ask[1]
				var args: Array = ask[3]
				if ask[2] == &"take_find" and not on_foot:
					# A second find: the first was taken on foot.
					var fresh: Dictionary = layout["finds"][1]
					spot = TunnelRock.at_in(layout["grid"], fresh["cell"])
					args = [str(fresh["id"]), day]
				state.camp_supplies = 0
				state.olympus_markers.clear()  # one a day on each level
				_below(state, zone, ask[0], spot)
				walkers._go_in("player_2")
				if on_foot:
					_stand(walkers, spot, spot + FAR, "player_2")
				var reply: String = _reply_text(commands.execute("player_2", ask[2], args))
				if reply != "":
					return _end_with("%s %s: %s" % [how, ask[2], reply])
				if ask[2] == &"take_find" and not str(args[0]) in ZoneDepth.taken_today(state.finds_taken, zone, day):
					return _end_with("%s: %s was not collected" % [how, args[0]])
			for wrong: Array in [[VallesDepth.ZONE if zone != VallesDepth.ZONE else PolarDepth.ZONE, 0], [zone, 1]]:
				_below(state, zone, 0, camp)
				walkers._go_in("player_2")
				if on_foot:
					_stand(walkers, camp, camp + FAR, "player_2")
				state.player_places["player_2"] = wrong
				state.camp_supplies = 0
				var credits: int = state.credits
				var reply: String = _reply_text(commands.execute("player_2", &"buy_camp_supplies", []))
				if reply == "" or state.camp_supplies != 0 or state.credits != credits:
					return _end_with("%s served from %s: %s" % [how, wrong, reply])
		if zone != OlympusDepth.ZONE:
			_below(state, zone, 0, camp)
			_stand(walkers, camp, camp + FAR, "player_2")
			if _reply_text(commands.execute("player_2", &"place_marker", [])) == "":
				return _end_with("A marker was placed from %s" % zone)
		for lift: StringName in [&"use_lift", &"repair_lift"]:
			if lift in WalkersScript.ZONE_ACTIONS[zone]:
				return _end_with("%s still lets a walker ask for %s" % [zone, lift])
		walkers._go_in("player_2")
	return _end_with("")


## `who` walks into `room` of `zone` from beside the parked tractor. False if the host would not have it.
func _into_room(walkers: Node, zone: String, room: String, who: String) -> bool:
	var state: Node = walkers.farm
	var lobby: WalkArea = WalkArea.get_area(ElevatorRooms.LOBBY_ID)
	var car: bool = room == ElevatorRooms.CAR_ID
	var area: WalkArea = lobby if car else WalkArea.get_area(room)
	var door: Vector3 = _hatch_of(zone)
	if ElevatorRooms.has(room):
		door = ElevatorDoor.hub_position()
	elif room == VallesCrawl.ID:
		door = VallesCrawl.hub_position()
	elif room == OlympusCrawl.ID:
		door = OlympusCrawl.hub_position()
	elif room == PolarCrawl.ID:
		door = PolarCrawl.hub_position()
	_below(state, zone, 0, door)
	_stand(walkers, door, door, who)
	var start: Vector3 = area.cell_to_world(area.spawn_cell)
	if not walkers._may_enter_area(who, area, start):
		return false
	if ElevatorRooms.has(room):
		start = area.cell_to_world(ElevatorRooms.gate_cell(area.id))
	walkers.enter_area(who, area.id, [start.x, 0.0, start.z, 0.0, 0.0])
	if car:
		var next: WalkArea = WalkArea.get_area(room)
		var inside: Vector3 = next.cell_to_world(ElevatorRooms.STEP_OUT + Vector2i.DOWN)
		walkers.leave_area(who)
		if not walkers._may_enter_area(who, next, inside):
			return false
		walkers.enter_area(who, room, [inside.x, 0.0, inside.z, 0.0, 0.0])
	return walkers.is_in_area(who, room)


## A walker indoors when the trip moves on is still in the room or back aboard, never left outside,
## and the host's record of where they are lets them carry on.
func test_nobody_indoors_is_left_behind() -> String:
	var host: Node = _host()
	var walkers: Node = _walkers(host)
	var guest: Node = _guest(host)
	var state: Node = walkers.farm
	host.player_left.connect(state.forget_place)  # as CoopScenes wires it
	state.credits = 100000
	state.elevator_state["stage"] = "running"
	state.elevator_state["weights"] = ElevatorCase.WEIGHT_RIGHT
	state.elevator_state["car"] = { "from": ElevatorCase.LOBBY, "to": ElevatorCase.LOBBY, "left": 0.0 }
	var moves: Dictionary = { VallesDepth.ZONE: &"move_rover_valles", OlympusDepth.ZONE: &"move_rover_olympus", PolarDepth.ZONE: &"move_rover_polar" }
	var rooms: Array = [[VallesDepth.ZONE, VallesCrawl.ID], [OlympusDepth.ZONE, OlympusCrawl.ID], [PolarDepth.ZONE, PolarCrawl.ID],
			[VallesDepth.ZONE, ElevatorRooms.LOBBY_ID], [VallesDepth.ZONE, ElevatorRooms.CAR_ID]]
	for entry: Array in rooms:
		var zone: String = entry[0]
		var room: String = entry[1]
		if not zone in state.camps_open:
			state.camps_open.append(zone)
		for how: String in ["drive out", "depth", "day turn", "drop", "load"]:
			var who: String = "player_2"
			var other: String = "player_1"
			var what: String = "%s after %s" % [room, how]
			if not _into_room(walkers, zone, room, who):
				return _end_with("%s: could not go in" % what)
			state.rover_lent = true  # only holds once the rover is in a zone
			match how:
				"drive out":
					state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, GameState.TUNNEL_EXIT)
					var reply: String = _reply_text(host.commands.execute(other, moves[zone], [false]))
					if state.rover_zone != "":
						return _end_with("%s: %s" % [what, reply])
				"depth":
					state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, _hatch_of(zone))
					var reply: String = _reply_text(host.commands.execute(other, &"change_depth", [1]))
					if state.rover_depth != 1:
						return _end_with("%s: %s" % [what, reply])
				"day turn":
					GameClock.elapsed_days += 1.0
				"drop":
					guest.leave()
					if not _until(func() -> bool: return not host.players.has(who)):
						return _end_with("%s: the host never lost the guest" % what)
				"load":
					var problem: String = state.farm_from_dict(state.farm_to_dict())
					if problem != "":
						return _end_with("%s: %s" % [what, problem])
			walkers.prune_zone()
			if walkers.is_out(who) or walkers.is_in_zone(who):
				return _end_with("%s: left on foot" % what)
			if how in ["drop", "load"]:
				if walkers.is_in_area(who) or state.player_places.has(who):
					return _end_with("%s: still recorded at %s" % [what, state.player_places.get(who)])
				if how == "drop":
					guest.join(LOCAL, host.port())
					if not _until(func() -> bool: return host.players.has(who)):
						return _end_with("%s: the guest could not rejoin" % what)
					if state.player_places.has(who) and state.place_of(who) != ZonePresence.FARM:
						return _end_with("%s: rejoined at %s" % [what, state.player_places[who]])
				# Back on the farm: the host takes their dig.
				var cell := Vector3i(20, 0, 20)
				state.dug.clear()
				state.diggers[who] = 0
				state.rover_transforms[state.rover_for(who)] = Transform3D(Basis.IDENTITY, Vector3(cell.x + 0.5, 0.0, cell.z + 0.5) * Terrain.CELL_M)
				var said: String = _reply_text(host.commands.execute(who, &"dig", [cell, 0, false]))
				if said != "":
					return _end_with("%s: dig from the farm: %s" % [what, said])
				continue
			# The rooms are still theirs until they come out.
			if not walkers.is_in_area(who):
				return _end_with("%s: put out of the room" % what)
			walkers.leave_area(who)
			walkers.prune_zone()
			if state.player_places.get(who) != [zone, 0]:
				return _end_with("%s: recorded at %s" % [what, state.player_places.get(who)])
			# A new day changes neither the hub nor where the tractor stands, so the door may
			# still put them beside it.
			if walkers.is_out_on_farm(who) or (walkers.is_in_zone(who) and (how != "day turn" or not walkers.beside_rover(who))):
				return _end_with("%s: came out on foot with no tractor there" % what)
			var ask: StringName = &"buy_camp_supplies"
			var args: Array = []
			if how == "drive out":
				# Left below, as anyone indoors is: the tractor comes back for them.
				state.rover_transforms["rover_1"] = Transform3D(Basis.IDENTITY, state._mouth_of(zone))
				var back: String = _reply_text(host.commands.execute(other, moves[zone], [true]))
				if state.rover_zone != zone:
					return _end_with("%s: the tractor could not come back: %s" % [what, back])
			var at: Vector3 = Camp.position(zone)
			if how == "depth":
				# Their screen follows the tractor down and says so.
				# The report is checked against the running session's players: stand in this one.
				var held: Array[String] = CoopSession.players.duplicate()
				CoopSession.players.assign(host.players)
				var told: String = _reply_text(host.commands.execute(who, &"report_place", [zone, 1]))
				CoopSession.players.assign(held)
				if state.player_places.get(who) != [zone, 1]:
					return _end_with("%s: could not follow down: %s" % [what, told])
				at = ZoneDepth.ascent_position()
				ask = &"change_depth"
				args = [0]
			state.camp_supplies = 0
			state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, at)
			if walkers.is_in_zone(who):
				_stand(walkers, at, at, who)
			var reply: String = _reply_text(host.commands.execute(who, ask, args))
			if reply != "":
				return _end_with("%s: %s from there: %s" % [what, ask, reply])
			walkers._go_in(who)
			walkers.forget_room(who)
	return _end_with("")


## The tractor drives out of these three, not a person: a walker is refused, the one aboard may go.
func test_leaving_on_foot_is_refused() -> String:
	var host: Node = _host()
	var walkers: Node = _walkers(host)
	_guest(host)
	var state: Node = walkers.farm
	for zone: String in ZONES:
		for lent: bool in [false, true]:
			_below(state, zone, 0, GameState.TUNNEL_EXIT)
			state.rover_lent = lent
			_stand(walkers, GameState.TUNNEL_EXIT, GameState.TUNNEL_EXIT, "player_2")
			var reply: String = _reply_text(host.commands.execute("player_2", &"leave_zone", []))
			if reply != CoopWalkers.REFUSAL or state.place_of("player_2") != zone or not walkers.is_in_zone("player_2", zone):
				return _end_with("A walker left %s, lent=%s: %s" % [zone, lent, reply])
			walkers._go_in("player_2")
		state.rover_lent = false
		var aboard: String = _reply_text(host.commands.execute("player_2", &"leave_zone", []))
		if aboard != "" or state.place_of("player_2") == zone:
			return _end_with("Could not leave %s aboard: %s" % [zone, aboard])
	return _end_with("")


func test_an_empty_tractor_does_not_tow_a_walker() -> String:
	var host: Node = _host()
	var walkers: Node = _walkers(host)
	_guest(host)
	var state: Node = walkers.farm
	state.credits = 500
	state.crystal_ore = 10
	for zone: String in ZONES:
		for lent: bool in [false, true]:
			_below(state, zone, 1, Vector3.ZERO)
			state.rover_lent = lent
			state.rover_fuel[state._tank_id(TUNNEL)] = 0.0
			_stand(walkers, Vector3.RIGHT, Vector3.ZERO, "player_2")
			var reply: String = _reply_text(host.commands.execute("player_2", &"leave_zone", []))
			if reply != CoopWalkers.REFUSAL or state.player_places.get("player_2") != [zone, 1] or not walkers.is_in_zone("player_2", zone):
				return _end_with("A walker called a tow in %s, lent=%s: %s" % [zone, lent, reply])
			if state.credits != 500 or state.crystal_ore != 10:
				return _end_with("A refused tow charged the farm.")
			walkers._go_in("player_2")
	return _end_with("")


func test_hub_steps_end_the_elevator_air_stay() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	var door := ElevatorDoor.hub_position()
	_below(state, VallesDepth.ZONE, 0, door + FAR)
	for who: String in ["player_1", "player_2"]:
		_stand(walkers, door, door + FAR, who)
		walkers.enter_area(who, ElevatorRooms.LOBBY_ID)
		state._air_stay[who] = 0.29
		walkers.leave_area(who)
		if not walkers.is_in_zone(who) or not state._air_stay.has(who):
			return _end_with("The room change must keep the stay until a hub step.")
		if who == state.local_player_id:
			walkers.moved(door + Vector3.BACK, 0.0, 1.0)
		else:
			walkers._zone_walked(who, [door.x, 0.0, door.z + 1.0, 0.0, 1.0, WalkersScript.zone_tag(VallesDepth.ZONE, 0)], Time.get_ticks_msec())
		if state._air_stay.has(who):
			return _end_with("A walk back into Valles kept %s's old elevator stay." % who)
	return _end_with("")


func test_the_air_stamp_is_kept_from_the_lobby_to_the_car() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	state.elevator_state["stage"] = "running"
	state.elevator_state["weights"] = ElevatorCase.WEIGHT_RIGHT
	state.elevator_state["car"] = { "from": ElevatorCase.LOBBY, "to": ElevatorCase.LOBBY, "left": 0.0 }
	GameClock.elapsed_days = 0.3
	var door: Vector3 = ElevatorDoor.hub_position()
	_below(state, VallesDepth.ZONE, 0, door + FAR)
	_stand(walkers, door, door + FAR)
	state._air_stay["player_1"] = 0.29
	var lobby: WalkArea = WalkArea.get_area(ElevatorRooms.LOBBY_ID)
	var car: WalkArea = WalkArea.get_area(ElevatorRooms.CAR_ID)
	var gate: Vector3 = lobby.cell_to_world(ElevatorRooms.gate_cell(lobby.id))
	var inside: Vector3 = car.cell_to_world(ElevatorRooms.STEP_OUT + Vector2i.DOWN)
	walkers.enter_area("player_1", lobby.id, [gate.x, 0.0, gate.z, 0.0, 0.0])
	GameClock.elapsed_days = 0.31
	walkers.leave_area("player_1")
	walkers.enter_area("player_1", car.id, [inside.x, 0.0, inside.z, 0.0, 0.0])
	if not is_equal_approx(float(state._air_stay.get("player_1", -1.0)), 0.29):
		return _end_with("The air stamp went from 0.29 to %s" % [state._air_stay.get("player_1")])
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
				_scene.set("_hub_near", {})
				if not (_scene.call("verb_target") as Dictionary).is_empty():
					return _close("A walker is offered a verb at the %s gate" % zone)
				_walk_to(by_tractor)
			_key(KEY_F)
			await _settle()
			if CoopWalkers.is_out(GameState.local_player_id):
				return _close("F did not get back in in %s at depth %d" % [zone, depth])
			_close("")
	return ""


func test_handing_back_a_rover_at_the_sump_coordinates() -> String:
	for zone: String in [PolarDepth.ZONE, ZoneDepth.ZONE]:
		await _open(zone, 0)
		var rover := _scene.get("_rover") as RoverController
		var polar: bool = zone == PolarDepth.ZONE
		# The second point is on floor in both grids but inside the Lava pool's edge.
		for at: Vector3 in [TunnelRock.SUMP, TunnelRock.SUMP + Vector3.RIGHT * 2.0]:
			if polar and not TunnelRock.holds(at):
				return _close("Expected polar floor at %s." % at)
			rover._set_following(true)
			GameState.park_rover(TUNNEL, Transform3D(Basis.IDENTITY, at))
			rover._set_following(false)
			var expected: Vector3 = at if polar else GameState.TUNNEL_START.origin
			if not rover.global_position.is_equal_approx(expected):
				return _close("%s: handing back the rover at %s put it at %s." % [zone, at, rover.global_position])
		var height: float = TunnelRock.ground_m(Vector2(TunnelRock.SUMP.x, TunnelRock.SUMP.z))
		if (polar and height != 0.0) or (not polar and height >= 0.0):
			return _close("%s: wrong floor at the sump coordinates." % zone)
		_close("")
	return ""


func test_the_polar_wall_blocks_the_boarding_prompt_and_the_host() -> String:
	await _open(PolarDepth.ZONE, 0)
	# Seed 0 has floor at (10, 2) and (10, 4), with one cell of ice between.
	var north := Vector3(-4.5, 0.0, -25.5)
	var south := Vector3(-4.5, 0.0, -19.5)
	var grid: PackedStringArray = TunnelRock.grid()
	if not TunnelRock.holds_in(grid, north) or not TunnelRock.holds_in(grid, south) or TunnelRock.holds_in(grid, north.lerp(south, 0.5)):
		return _close("Expected a single ice wall between two troughs.")
	_stand(CoopWalkers, north, south, GameState.local_player_id)
	var rover := _scene.get("_rover") as RoverController
	rover.global_position = south
	var walkers := _scene.get("_walkers") as TunnelWalkers
	walkers._physics_process(0.0)
	if walkers.rover_in_reach() or CoopWalkers.get_in(GameState.local_player_id) == "" or not CoopWalkers.is_out(GameState.local_player_id):
		return _close("A walker could board through the ice.")
	_walk_to(south + Vector3.RIGHT * 3.0)
	if not walkers.rover_in_reach() or CoopWalkers.get_in(GameState.local_player_id) != "":
		return _close("A walker beside the rover could not board.")
	return _close("")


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
			if OlympusLook.in_hub_block(GameState.world_seed, walker.global_position, Walker.RADIUS_M - WalkersScript.BLOCK_SLACK_M):
				return _close("The host would refuse a walker pressed against a block at %s" % walker.global_position)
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
	_walk_to(shelter_at)
	(_scene.get("_rover") as Node3D).global_position = open_at
	walker.walk(Vector3.RIGHT, 0.016)
	share = walker.velocity.length() / walker.speed_for(false)
	if not is_equal_approx(share, 1.0):
		return _close("A sheltered walker, tractor in the open, moves at %f" % share)
	return _close("")


func test_white_out_finds_are_counted_from_the_walker() -> String:
	await _open(PolarDepth.ZONE, 1)
	_key(KEY_F)
	await _settle()
	var props: Node = _scene.get("_depth_props")
	var rover: Node3D = _scene.get("_rover")
	var node: Node3D = null
	for find: Dictionary in ZoneDepth.local_layout["finds"]:
		node = props.find_node(str(find["id"]))
		if node != null:
			break
	if node == null:
		return _close("No find to look at")
	var near: Vector3 = node.global_position
	var far: Vector3 = near + Vector3(PolarDepth.SEE_FINDS_M + 20.0, 0.0, 0.0)
	for walker_near: bool in [true, false]:
		_walk_to(near if walker_near else far)
		rover.global_position = far if walker_near else near
		_scene.call("_hide_far_finds")
		if node.visible != walker_near:
			return _close("The white-out goes by the tractor, walker near: %s" % walker_near)
	return _close("")


func test_the_olympus_phone_points_from_the_walker() -> String:
	await _open(OlympusDepth.ZONE, 1)
	_key(KEY_F)
	await _settle()
	var cell := Vector2i(1, 1)
	GameState.olympus_markers[OlympusDepth.marker_key(GameState.local_player_id, 1)] = [GameClock.get_day_index(), cell.x, cell.y]
	var sky: Vector3 = _scene.call("skylight_position")
	var at: Vector3 = sky + Vector3(30.0, 0.0, 0.0)
	var parked: Vector3 = sky + Vector3(0.0, 0.0, 30.0)
	(_scene.get("_rover") as Node3D).global_position = parked
	_walk_to(at)
	var line: String = ((_scene.get("_hud") as FieldPhoneHUD).get("_molt_label") as Label).text
	var want: String = PlayerText.glue(OlympusDepth.heading_text(at, sky))
	if want == PlayerText.glue(OlympusDepth.heading_text(parked, sky)) or line != want:
		return _close("The phone says %s, not %s" % [line, want])
	return _close("")
