extends "res://tests/coop_net.gd"
## Slice 352: a guest whose rover is away (lent out to the tunnels) has no farm to build on.
## Slice 343 refused place_structure and move_structure; remove, repair, upgrade and
## place_stone are refused the same way, with a line that says why. Two peers: the guest's
## request goes over the in-memory transport and its answer comes back through the await.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const PeerSession = preload("res://tests/test_coop_any_peer.gd").FakeSession
const SEED: int = 424242
const GUEST_ID: String = "player_2"
## The four slice 352 adds; place and move were slice 343's.
const NEW_BUILDS: Array[StringName] = [&"remove_structure", &"repair_structure", &"upgrade_structure", &"place_stone"]
## Cell actions that stay judged by reach alone while the rover is away.
const NOT_BUILDS: Array[StringName] = [&"dig", &"till", &"fill", &"harvest_crop", &"plant_crop", &"adjust_setpoint"]

var _made: Array[Node] = []


func _new_session() -> Node:
	return PeerSession.new()


func _guest(host: Node) -> Node:
	var session: Node = _session()
	session.to = host
	session.id = 100 + _sessions.size()
	session.join("away builds")
	_until(func() -> bool: return _got(session, "joined") or _got(session, "refused"))
	return session


func _end(problem: String) -> String:
	for node: Node in _made:
		node.free()
	_made.clear()
	CoopWalkers.forget()
	return _finish(problem)


## An open cell for a fence on the host's farm.
func _open(gs: Node) -> Vector2i:
	for x: int in range(-30, 30, 3):
		for z: int in range(-30, 30, 3):
			var cell := Vector2i(x, z)
			if Structures.problem(cell, "fence", 0, gs.structures, gs.stone_pieces, [], gs.dug, gs.world_seed, [], 99) == "":
				return cell
	return Structures.NO_ORIGIN


func _park(gs: Node, player: String, cell: Vector2i) -> void:
	var middle: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
	gs.rover_transforms[gs.rover_for(player)] = Transform3D(Basis.IDENTITY, Vector3(middle.x, 0.0, middle.y))


func _away(gs: Node, rover_id: String) -> void:
	gs.rover_zone = MineDepth.ZONE
	gs.rover_lent = true
	gs.rover_lent_from = rover_id


func _home(gs: Node) -> void:
	gs.rover_lent = false
	gs.rover_zone = ""


## The guest's request, sent and answered (the answer comes in a deferred callback).
func _send(guest: Node, action: StringName, arguments: Array) -> Variant:
	var got: Array = _request(guest, action, arguments)
	_until(func() -> bool: return not got.is_empty())
	return got[0] if not got.is_empty() else "<no answer>"


func _arguments(action: StringName, at: Vector3i) -> Array:
	match action:
		&"place_stone":
			return [at + Vector3i(1, 0, 1), StonePieces.PAD]
		&"place_structure":
			return [at + Vector3i(1, 0, 1), "fence", 0]
		&"remove_structure":
			return [at, at, "fence"]
		&"move_structure":
			return [at, at + Vector3i(1, 0, 1), 0, "fence", 0]
		&"plant_crop":
			return [at, "", 0, GameState.seed_cost(GameState.current_seed())]
		&"adjust_setpoint":
			return [at, 0]
	return [at]


## A host, a joined guest, and a fence by the guest's parked rover. [] if the farm has no room.
func _farm_with_a_fence() -> Array:
	var host: Node = _host()
	var guest: Node = _guest(host)
	var gs: Node = host.commands.state
	gs.local_player_id = "player_1"
	gs.set_world_seed(SEED)
	var cell: Vector2i = _open(gs)
	if cell == Structures.NO_ORIGIN or not _got(guest, "joined", GUEST_ID):
		return []
	_park(gs, GUEST_ID, cell + Vector2i(3, 0))  # beside the cells: a rover on them is in the way
	gs.structures[cell] = { "kind": "fence", "rot": 0, "wear": 0 }
	gs.stone = 99
	gs.credits = 999
	return [host, guest, gs, cell]


func test_an_away_guest_is_refused_every_build_over_the_link() -> String:
	var made: Array = _farm_with_a_fence()
	if made.is_empty():
		return _end("No open cell, or the guest did not join as %s." % GUEST_ID)
	var host: Node = made[0]
	var guest: Node = made[1]
	var gs: Node = made[2]
	var at := Vector3i(made[3].x, 0, made[3].y)
	_away(gs, gs.rover_for(GUEST_ID))
	if not gs.rover_is_away(gs.rover_for(GUEST_ID)):
		return _end("The test's guest rover must be away.")
	var structures: Dictionary = gs.structures.duplicate(true)
	var pieces: Dictionary = gs.stone_pieces.duplicate()
	var problems: PackedStringArray = []
	for action: StringName in FarmCommands.BUILD_AT_CELL:
		var arguments: Array = _arguments(action, at)
		if host.commands.is_within_reach(action, arguments, GUEST_ID):
			problems.append("%s must be out of reach for a guest whose rover is away." % action)
		var answer: Variant = _send(guest, action, arguments)
		if str(answer) != CommandsScript.AWAY_REFUSAL:
			problems.append("%s by an away guest must be refused with the away line, got '%s'." % [action, answer])
	if gs.structures != structures or gs.stone_pieces != pieces or gs.stone != 99 or gs.credits != 999:
		problems.append("Refused builds must change nothing on the farm.")
	for action: StringName in NOT_BUILDS:
		var args := _arguments(action, at)
		if host.commands.problem(action, args) != "":
			problems.append("Reach must use a complete %s request." % action)
		if not host.commands.is_within_reach(action, args, GUEST_ID):
			problems.append("%s is not a build: an away rover must not refuse it here." % action)
	# A rover whose place is not known is still away: the refusal does not lean on the place.
	gs.rover_transforms.erase(gs.rover_for(GUEST_ID))
	for action: StringName in NEW_BUILDS:
		if host.commands.is_within_reach(action, _arguments(action, at), GUEST_ID):
			problems.append("%s must be refused for an away rover with no known place." % action)
	return _end("\n".join(problems))


func test_a_guest_with_the_rover_home_builds_in_reach_and_is_told_far_out_of_it() -> String:
	var made: Array = _farm_with_a_fence()
	if made.is_empty():
		return _end("No open cell, or the guest did not join as %s." % GUEST_ID)
	var host: Node = made[0]
	var guest: Node = made[1]
	var gs: Node = made[2]
	var cell: Vector2i = made[3]
	var at := Vector3i(cell.x, 0, cell.y)
	_away(gs, gs.rover_for(GUEST_ID))
	_home(gs)
	var problems: PackedStringArray = []
	for action: StringName in NEW_BUILDS:
		if not host.commands.is_within_reach(action, _arguments(action, at), GUEST_ID):
			problems.append("%s near the guest's rover at home must be in reach." % action)
	for action: StringName in [&"repair_structure", &"upgrade_structure"]:
		var answer: String = str(_send(guest, action, [at]))
		if answer in [CommandsScript.AWAY_REFUSAL, CommandsScript.FAR_REFUSAL]:
			problems.append("%s by a guest at home in reach must reach the farm, got '%s'." % [action, answer])
	var laid: String = str(_send(guest, &"place_stone", _arguments(&"place_stone", at)))
	if laid in [CommandsScript.AWAY_REFUSAL, CommandsScript.FAR_REFUSAL]:
		problems.append("place_stone by a guest at home in reach must reach the farm, got '%s'." % laid)
	var removed: String = str(_send(guest, &"remove_structure", _arguments(&"remove_structure", at)))
	if removed != "" or gs.structures.has(cell):
		problems.append("A guest at home in reach must take the fence down, got '%s'." % removed)
	# Out of reach with the rover home: the far line, not the away line.
	var far := at + Vector3i(40, 0, 0)
	for action: StringName in NEW_BUILDS:
		var answer: String = str(_send(guest, action, _arguments(action, far)))
		if answer != CommandsScript.FAR_REFUSAL:
			problems.append("%s far from a guest's rover at home must say far, got '%s'." % [action, answer])
	# A rover not yet placed has no reach to hold to.
	gs.rover_transforms.erase(gs.rover_for(GUEST_ID))
	for action: StringName in NEW_BUILDS:
		if not host.commands.is_within_reach(action, _arguments(action, far), GUEST_ID):
			problems.append("%s must be allowed while the guest's rover has no known place." % action)
	return _end("\n".join(problems))


func test_the_host_builds_whoever_is_away() -> String:
	var made: Array = _farm_with_a_fence()
	if made.is_empty():
		return _end("No open cell, or the guest did not join as %s." % GUEST_ID)
	var host: Node = made[0]
	var gs: Node = made[2]
	var cell: Vector2i = made[3]
	var at := Vector3i(cell.x, 0, cell.y)
	var problems: PackedStringArray = []
	_away(gs, gs.rover_for(GUEST_ID))
	var repaired: String = str(host.commands.execute("player_1", &"repair_structure", [at]))
	if repaired in [CommandsScript.AWAY_REFUSAL, CommandsScript.FAR_REFUSAL]:
		problems.append("The host must not be held to a guest's away rover, got '%s'." % repaired)
	_away(gs, gs.ROVER)
	for action: StringName in [&"upgrade_structure", &"place_stone"]:
		var answer: String = str(host.commands.execute("player_1", action, _arguments(action, at)))
		if answer in [CommandsScript.AWAY_REFUSAL, CommandsScript.FAR_REFUSAL]:
			problems.append("The host's own %s is judged on its own screen, got '%s'." % [action, answer])
	var removed: String = str(host.commands.execute("player_1", &"remove_structure", _arguments(&"remove_structure", at)))
	if removed != "" or gs.structures.has(cell):
		problems.append("The host with its rover away must still take a fence down, got '%s'." % removed)
	return _end("\n".join(problems))


## Slice 343 gap: on foot, a guest acts where they stand, so an away rover does not stop it.
func test_an_on_foot_guest_whose_rover_is_away_builds_where_they_stand() -> String:
	var made: Array = _farm_with_a_fence()
	if made.is_empty():
		return _end("No open cell, or the guest did not join as %s." % GUEST_ID)
	var host: Node = made[0]
	var guest: Node = made[1]
	var gs: Node = made[2]
	var cell: Vector2i = made[3]
	var at := Vector3i(cell.x, 0, cell.y)
	var rovers: Node = RoversScript.new()
	rovers.start(host, gs)
	var walkers: Node = WalkersScript.new()
	walkers.start(host, gs, rovers)
	host.commands.walkers = walkers
	_made.append_array([walkers, rovers])
	var stand: Vector2 = (Vector2(cell) + Vector2(2.5, 0.5)) * Terrain.CELL_M
	walkers.out[GUEST_ID] = [stand.x, 0.0, stand.y, 0.0, 0.0]
	_away(gs, gs.rover_for(GUEST_ID))
	var problems: PackedStringArray = []
	if not walkers.is_out(GUEST_ID):
		return _end("The test's guest must be out on foot.")
	for action: StringName in [&"place_structure", &"move_structure", &"remove_structure", &"repair_structure", &"upgrade_structure"]:
		if not host.commands.is_within_reach(action, _arguments(action, at), GUEST_ID):
			problems.append("%s on foot beside the cell must be in reach though the rover is away." % action)
	var far := _arguments(&"remove_structure", at + Vector3i(40, 0, 0))
	if host.commands.problem(&"remove_structure", far) != "" or host.commands.is_within_reach(&"remove_structure", far, GUEST_ID):
		problems.append("On foot, a cell far from where the guest stands must be out of reach.")
	var removed: String = str(_send(guest, &"remove_structure", _arguments(&"remove_structure", at)))
	if removed != "" or gs.structures.has(cell):
		problems.append("An on-foot guest whose rover is away must take the fence down, got '%s'." % removed)
	# Stone is laid from the rover only: on foot it is refused for that, not as away.
	var laid: String = str(_send(guest, &"place_stone", _arguments(&"place_stone", at)))
	var on_foot_text: String = str(host.commands.on_foot_line(&"place_stone", _arguments(&"place_stone", at), GUEST_ID))
	if laid == "" or laid == CommandsScript.AWAY_REFUSAL or on_foot_text == "" or not laid.contains(on_foot_text):
		problems.append("place_stone on foot must be refused with the on-foot line '%s', got '%s'." % [on_foot_text, laid])
	return _end("\n".join(problems))
