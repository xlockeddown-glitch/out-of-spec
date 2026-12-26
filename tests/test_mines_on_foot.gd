extends "res://tests/coop_net.gd"

const HOST: String = "player_1"
const FRIEND: String = "player_2"
const ZONE: String = ZoneDepth.ZONE
var farm: GameStateScript
var crew: Node
var commands: Node
var previous: float


func _start() -> void:
	previous = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	var session: Node = _session()
	commands = session.commands
	farm = commands.state
	farm.set_world_seed(0)
	farm.credits = 100000
	farm.crystal_ore = 50
	farm.tractor_job = GameState.TRACTOR_JOB_DONE
	farm.rover_transforms[farm.ROVER] = Transform3D(Basis.IDENTITY, farm.TUNNEL_PAD)
	farm.rovers_node = preload("res://scripts/autoload/CoopRovers.gd").new()
	farm.rovers_node.start(session, farm)
	crew = preload("res://scripts/autoload/CoopWalkers.gd").new()
	crew.start(session, farm, farm.rovers_node)
	farm.walkers_node = crew
	commands.walkers = crew


func _end(problem: String = "") -> String:
	GameClock.elapsed_days = previous
	crew.free()
	farm.rovers_node.free()
	return _finish(problem)


func _stand(at: Vector3, who: String = HOST, speed: float = 0.0) -> void:
	crew._put_in_zone(who, ZONE, farm.rover_depth, [at.x, 0.0, at.z, 0.0, speed])


func test_park_borrow_join_and_leave() -> String:
	_start()
	var parked: Transform3D = farm.parked_rover_transform(farm.ROVER)
	if commands.execute(HOST, &"walk_tubes", []) != "" or not farm.trip_on_foot or farm.rover_lent:
		return _end("Aboard starts a walk")
	if farm.parked_rover_transform(farm.ROVER) != parked or crew.get_in(HOST) == "" or farm.can_drive_rover(HOST, farm.TUNNEL_ROVER):
		return _end("The tractor stays put and the anchor cannot be driven")
	crew.stand(FRIEND, parked.origin + Vector3.LEFT)
	if commands.execute(FRIEND, &"borrow_tractor", [farm.ROVER]) != "" or not farm.can_drive_rover(FRIEND, farm.ROVER):
		return _end("A friend can drive it")
	if crew.get_out(FRIEND, parked.origin.x + 2.0, parked.origin.z) != "" or commands.execute(FRIEND, &"walk_tubes", []) != "":
		return _end("A friend can walk in")
	for who: String in [FRIEND, HOST]:
		_stand(farm.TUNNEL_EXIT + Vector3.RIGHT * 4.1, who)
		if farm.leave_zone(who) == "":
			return _end("Too far from exit")
		_stand(farm.TUNNEL_EXIT + Vector3.RIGHT * 4.0, who)
		if commands.execute(who, &"leave_zone", []) != "" or not crew.is_out_on_farm(who) or farm.trip_on_foot != (who == FRIEND):
			return _end("Only the last walker ends the trip")
	return _end("" if farm.credits == 100000 else "No tow")


func test_walk_recall_charges_only_new_ore() -> String:
	_start()
	crew.stand(HOST, farm.TUNNEL_PAD)
	if commands.execute(HOST, &"walk_tubes", []) != "":
		return _end("Walk in")
	farm.crystal_ore += 12
	if farm.rescue_from_tunnels(HOST) != TunnelRecall.cost(100000, 12):
		return _end("Recall must remember the 50 ore at entry")
	GameClock.elapsed_days = TunnelRecall.at_hour(1, 2.0)
	return _end("" if farm.walk_tubes(HOST) != "" else "Closed after recall")


func test_console_and_old_books() -> String:
	_start()
	farm.zones_unlocked.append(ZONE)
	farm.player_places[HOST] = [ZonePresence.DOME, 0]
	if farm.fast_travel(ZONE, HOST) != "" or not crew.is_in_zone(HOST) or not farm.trip_on_foot:
		return _end("Console trip on foot")
	farm.rover_depth = 2
	farm.crystal_ore += 6
	var data: Dictionary = farm.farm_to_dict()
	if farm.farm_from_dict(data) != "" or not farm.trip_on_foot or farm.ore_carried_in() != 6 or farm.rover_depth != 2:
		return _end("Walking trip at depth 2 survives reload")
	data.trip_on_foot = 1
	if farm.farm_dict_problem(data) == "":
		return _end("Bad flag accepted")
	data.erase("trip_on_foot")
	data.erase("_ore_at_entry")
	for depth: int in [2, 0, -1]:
		data.rover_depth = maxi(depth, 0)
		data.rover_zone = ZONE if depth >= 0 else ""
		data.rover_lent = depth >= 0
		data.rover_lent_from = farm.ROVER if depth >= 0 else ""
		if farm.farm_from_dict(data) != "" or farm.trip_on_foot or farm.rover_lent != (depth >= 0):
			return _end("Old tractor save at %d" % depth)
	return _end()
