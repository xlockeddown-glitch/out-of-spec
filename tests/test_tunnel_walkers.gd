extends "res://tests/coop_net.gd"
## Slice 367: on foot in the Basalt Tunnels, beside the trip rover. The host's rules.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
const ID: String = "rover_1"
const GUEST_ID: String = "rover_player_2"
const ZONE: String = ZoneDepth.ZONE
const TUNNEL: String = "rover_1_tunnels"
const NO_ROOM: String = "There is no room to get out here."
const TOO_FAR: String = "The rover is too far away."

var _made: Array[Node] = []
var _clock: float = -1.0


func _walkers(session: Node) -> Node:
	var state: Node = session.commands.state
	var rovers: Node = RoversScript.new()
	rovers.start(session, state)
	state.rover_transforms[ID] = Transform3D.IDENTITY
	state.rover_owners[ID] = "player_1"
	var walkers: Node = WalkersScript.new()
	walkers.start(session, state, rovers)
	_made.append_array([walkers, rovers])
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


## [host, guest, the host's walkers, the guest's].
func _pair() -> Array:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	var guest: Node = _guest(host)
	host.commands.state.rover_transforms[GUEST_ID] = Transform3D.IDENTITY
	guest.commands.state.rover_owners[GUEST_ID] = "player_2"
	guest.commands.state.rover_transforms[GUEST_ID] = Transform3D.IDENTITY
	return [host, guest, mine, _walkers(guest)]


func _grid(state: Node, depth: int) -> PackedStringArray:
	return ZoneDepth.grid_for(depth, state.world_seed, GameClock.get_day_index(), ZONE, state.basalt_cleared)


func _is_floor(grid: PackedStringArray, cell: Vector2i) -> bool:
	return cell.y >= 0 and cell.y < grid.size() and cell.x >= 0 and cell.x < grid[cell.y].length() and grid[cell.y][cell.x] in ".AB"


## The middles of floor cells on this depth's map today, away from the hub's pool.
## `rock_east`: only cells with rock on their +x side.
func _cells(state: Node, depth: int, rock_east: bool = false) -> Array[Vector3]:
	var grid: PackedStringArray = _grid(state, depth)
	var found: Array[Vector3] = []
	for y: int in grid.size():
		for x: int in grid[y].length():
			var cell := Vector2i(x, y)
			var at: Vector3 = TunnelRock.at_in(grid, cell)
			if not _is_floor(grid, cell) or at.distance_to(TunnelRock.SUMP) < 9.0:
				continue
			if rock_east and _is_floor(grid, cell + Vector2i.RIGHT):
				continue
			found.append(at)
	return found


## Puts the trip rover at `at` on `depth` of the tunnels, with these players in it.
func _below(state: Node, depth: int, at: Vector3, players: Array = ["player_1", "player_2"]) -> void:
	state.rover_zone = ZONE
	state.rover_depth = depth
	for player_id: String in players:
		state.player_places[player_id] = [ZONE, depth]
	state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, at)


func _at(walkers: Node, player_id: String) -> Vector3:
	return walkers.spot(walkers.in_zone[player_id]["pose"])


func _step(at: Vector3, depth: int = 0, speed: float = 4.0) -> Array:
	return [at.x, at.y, at.z, 0.0, speed, WalkersScript.zone_tag(ZONE, depth)]


func test_out_and_in_at_the_hub_a_level_down_and_the_deepest() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	for depth: int in [0, 1, ZoneDepth.MAX_DEPTH]:
		var cells: Array[Vector3] = _cells(state, depth)
		if cells.is_empty():
			return _end_with("No floor at depth %d" % depth)
		var at: Vector3 = cells[0]
		_below(state, depth, at)
		if walkers.get_out("player_1", at.x + 0.5, at.z + 0.5) != "":
			return _end_with("Out beside the rover at depth %d" % depth)
		if not walkers.is_in_zone("player_1", ZONE) or not walkers.is_out("player_1") or walkers.is_out_on_farm("player_1") or not walkers.out.is_empty():
			return _end_with("On foot in the zone, not on the farm, at depth %d" % depth)
		if walkers.in_zone["player_1"]["depth"] != depth or walkers.pose_of("player_1") != [at.x + 0.5, 0.0, at.z + 0.5, 0.0, 0.0]:
			return _end_with("At the rover's depth, on the floor, at depth %d" % depth)
		if not walkers.zone_poses(ZONE, depth).has("player_1") or not walkers.zone_poses(ZONE, depth + 1).is_empty():
			return _end_with("Seen at its own depth only, at depth %d" % depth)
		if walkers.get_out("player_1", at.x + 0.5, at.z + 0.5) == "":
			return _end_with("Out once")
		state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, at + Vector3(WalkersScript.REACH_M + 1.5, 0.0, 0.0))
		if walkers.get_in("player_1") != TOO_FAR or not walkers.is_in_zone("player_1"):
			return _end_with("In only from beside the rover, at depth %d" % depth)
		state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, at)
		if walkers.get_in("player_1") != "" or walkers.is_out("player_1"):
			return _end_with("In from nearby at depth %d" % depth)
	return _end_with("")


func test_not_out_into_rock_or_the_pool_or_far_off() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	var edges: Array[Vector3] = _cells(state, 0, true)
	if edges.is_empty():
		return _end_with("No floor beside rock in the hub")
	var at: Vector3 = edges[0]
	_below(state, 0, at)
	# The middle is 1.4 m in, on floor: the body's 0.3 m is in the rock.
	if walkers.get_out("player_1", at.x + 1.4, at.z) != NO_ROOM or walkers.get_out("player_1", at.x + 3.0, at.z) != NO_ROOM or walkers.get_out("player_1", NAN, at.z) != NO_ROOM:
		return _end_with("Not out into rock")
	if walkers.is_out("player_1"):
		return _end_with("A refusal puts nobody out")
	if walkers.get_out("player_1", at.x + 1.0, at.z) != "":
		return _end_with("Out a body clear of the rock")
	walkers.get_in("player_1")
	var cells: Array[Vector3] = _cells(state, 0)
	var far: Vector3 = cells[0]
	for cell: Vector3 in cells:
		if cell.distance_to(at) > far.distance_to(at):
			far = cell
	if far.distance_to(at) <= WalkersScript.REACH_M or walkers.get_out("player_1", far.x, far.z) != TOO_FAR:
		return _end_with("Not out far from the rover")
	# The hub's pool: floor on the map, and deep.
	var pool: Vector3 = TunnelRock.SUMP + Vector3(0.0, 0.0, 2.0)
	if not TunnelRock.holds_in(_grid(state, 0), pool):
		return _end_with("The pool's cell is floor on the map")
	state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, TunnelRock.SUMP + Vector3(0.0, 0.0, 3.0))
	return _end_with("" if walkers.get_out("player_1", pool.x, pool.z) == NO_ROOM and not walkers.is_out("player_1") else "Not out into the deep pool")


func test_not_out_of_a_moving_or_driven_rover() -> String:
	var all: Array = _pair()
	var mine: Node = all[2]
	var state: Node = mine.farm
	var at: Vector3 = _cells(state, 0)[0]
	_below(state, 0, at)
	var later: int = Time.get_ticks_msec() + 5000
	mine.rovers._drivers[TUNNEL] = ["player_1", later]
	if mine.get_out("player_2", at.x + 0.5, at.z) != "Someone else is driving the rover.":
		return _end_with("Someone else drives")
	mine.rovers._drivers[TUNNEL] = ["player_2", later]
	mine.rovers._poses[TUNNEL] = [[at.x, 0.0, at.z, 0.0, 1.0, true], Time.get_ticks_msec()]
	if mine.get_out("player_2", at.x + 0.5, at.z) != "Stop the rover first.":
		return _end_with("The rover must be stopped")
	mine.rovers._poses[TUNNEL] = [[at.x, 0.0, at.z, 0.0, 0.0, true], Time.get_ticks_msec()]
	return _end_with("" if mine.get_out("player_2", at.x + 0.5, at.z) == "" and mine.is_in_zone("player_2") else "Its own driver gets out of the stopped rover")


func test_not_out_anywhere_else_underground() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	var at: Vector3 = _cells(state, 1)[0]
	_below(state, 1, at)
	state.player_places["player_1"] = [ZONE, 2]
	if walkers.get_out("player_1", at.x, at.z) != WalkersScript.NOT_HERE:
		return _end_with("Not out at another depth than the rover's")
	state.player_places["player_1"] = [PolarDepth.ZONE, 1]
	if walkers.get_out("player_1", at.x, at.z) != WalkersScript.NOT_HERE:
		return _end_with("Not out in another zone than the rover's")
	state.player_places["player_1"] = ["made_up_zone", 1]
	state.rover_zone = "made_up_zone"
	if walkers.get_out("player_1", at.x, at.z) != WalkersScript.NOT_HERE:
		return _end_with("Not out in a zone that is not walked yet")
	state.player_places["player_1"] = [ZonePresence.DOME, 0]
	if walkers.get_out("player_1", 0.0, 0.0) != WalkersScript.NOT_HERE:
		return _end_with("A dome is not a walkable zone or the farm")
	state.player_places["player_1"] = [ZONE, 1]
	state.rover_zone = ""
	if walkers.get_out("player_1", at.x, at.z) != WalkersScript.NOT_HERE or walkers.is_out("player_1"):
		return _end_with("Not out where the rover is not")
	state.rover_zone = ZONE
	state.rover_depth = 1
	return _end_with("" if walkers.get_out("player_1", at.x, at.z) == "" else "Out with the rover, in its zone, at its depth")


func test_the_farm_is_as_it_was() -> String:
	var all: Array = _pair()
	var mine: Node = all[2]
	var state: Node = mine.farm
	var at: Vector3 = _cells(state, 0)[0]
	_below(state, 0, at, ["player_1"])
	if mine.get_out("player_1", at.x, at.z) != "" or mine.get_out("player_2", 2.0, 0.0) != "":
		return _end_with("One out below, one on the farm")
	if not mine.is_out_on_farm("player_2") or mine.is_in_zone("player_2") or mine.out.has("player_1") or not mine.zone_poses(ZONE, 0).has("player_1") or mine.zone_poses(ZONE, 0).has("player_2"):
		return _end_with("The farm's walker is in `out`, the tunnel's is not")
	if mine.ride("player_1", GUEST_ID) != "You cannot ride that rover." or mine.is_riding("player_1"):
		return _end_with("A tunnel walker rides nothing")
	# The trip rover's own change: the tunnel walker goes in, the farm's stays out.
	state.rover_depth = 1
	state._emit_field_rover_changed()
	if mine.is_out("player_1") or not mine.is_out_on_farm("player_2"):
		return _end_with("A depth change is not the farm walker's")
	mine.out["player_2"] = [6.5, 0.0, 0.0, 0.0, 0.0]
	if mine.get_in("player_2") == "":
		return _end_with("The farm rover must be within reach")
	mine.out["player_2"] = [5.5, 0.0, 0.0, 0.0, 0.0]
	return _end_with("" if mine.get_in("player_2") == "" and not mine.is_out("player_2") else "In from nearby on the farm")


func test_the_host_takes_a_guest_s_step_and_counts_it() -> String:
	var all: Array = _pair()
	var mine: Node = all[2]
	var state: Node = mine.farm
	var at: Vector3 = _cells(state, 0, true)[0]
	_below(state, 0, at)
	# Nobody is put out by a pose.
	mine._on_walked("player_2", _step(at), 1000)
	if mine.is_out("player_2"):
		return _end_with("Who is in the rover does not walk")
	if mine.get_out("player_2", at.x, at.z, 1000) != "":
		return _end_with("Out first")
	state._walk_m_left.erase("player_2")
	mine._on_walked("player_2", _step(at + Vector3(0.7, 0.0, 0.0)), 2000)
	if not is_equal_approx(_at(mine, "player_2").x, at.x + 0.7) or not mine.out.is_empty():
		return _end_with("A step on the floor is taken, and `out` stays empty")
	if float(state._walk_m_left.get("player_2", 0.0)) <= 0.0:
		return _end_with("The step counts for Stamina")
	var left: float = float(state._walk_m_left.get("player_2", 0.0))
	# Through rock, too high, at another depth, at a speed nobody walks, with a junk tag.
	mine._on_walked("player_2", _step(at + Vector3(3.0, 0.0, 0.0)), 3000)
	mine._on_walked("player_2", _step(at + Vector3(0.9, WalkersScript.ZONE_HEIGHT_M + 0.5, 0.0)), 3100)
	mine._on_walked("player_2", _step(at + Vector3(0.9, 0.0, 0.0), 1), 3200)
	mine._on_walked("player_2", _step(at + Vector3(0.9, 0.0, 0.0), 0, 500.0), 3300)
	mine._on_walked("player_2", [at.x + 0.9, 0.0, at.z, 0.0, 4.0, "zone:nowhere:0"], 3400)
	mine._on_walked("player_2", [at.x + 0.9, 0.0, at.z, 0.0, 4.0], 3500)
	if not is_equal_approx(_at(mine, "player_2").x, at.x + 0.7):
		return _end_with("Rock, height, another depth, a wild speed and junk are refused: at %s" % [_at(mine, "player_2")])
	if float(state._walk_m_left.get("player_2", 0.0)) != left:
		return _end_with("A refused step counts for nothing")
	if not mine.out.is_empty() or not mine.in_area.is_empty():
		return _end_with("A zone tag never reaches the farm or an area")
	# Too fast: farther than the burst allows, to floor.
	var far: Vector3 = at
	for cell: Vector3 in _cells(state, 0):
		if cell.distance_to(at) > far.distance_to(at):
			far = cell
	if far.distance_to(at) <= WalkersScript.BURST_M + 1.0:
		return _end_with("The hub has floor farther off than a burst")
	mine._on_walked("player_2", _step(far), 900000)
	if not is_equal_approx(_at(mine, "player_2").x, at.x + 0.7):
		return _end_with("No farther than it can walk")
	mine._on_walked("player_2", _step(at + Vector3(-0.5, 0.0, 0.0)), 900500)
	return _end_with("" if _at(mine, "player_2").x == at.x - 0.5 else "After a refusal it walks on")


func test_the_host_s_own_walk_counts_and_each_sees_the_other() -> String:
	var all: Array = _pair()
	var mine: Node = all[2]
	var theirs: Node = all[3]
	var at: Vector3 = _cells(mine.farm, 0)[0]
	_below(mine.farm, 0, at)
	_below(theirs.farm, 0, at)
	if mine.get_out("player_2", at.x + 0.5, at.z) != "" or mine.get_out("player_1", at.x - 0.5, at.z) != "":
		return _end_with("Both may get out")
	theirs.went_out(at.x + 0.5, at.z)
	if not theirs.is_in_zone("player_2", ZONE) or not theirs.out.is_empty() or _at(theirs, "player_2").y != 0.0:
		return _end_with("The guest's own screen has it in the zone, on the floor")
	theirs.moved(at + Vector3(1.0, 0.0, 0.25), 0.5, 4.0)
	if not _until(func() -> bool: return mine.is_in_zone("player_2") and _at(mine, "player_2").x == at.x + 1.0):
		return _end_with("The host must see the guest walk")
	mine.farm._walk_m_left.erase("player_1")
	mine.moved(at + Vector3(-1.0, 0.0, 0.0), 0.0, 4.0)
	if _at(mine, "player_1").x != at.x - 1.0 or float(mine.farm._walk_m_left.get("player_1", 0.0)) <= 0.0:
		return _end_with("The host's own walk is kept and counts for Stamina")
	mine.tick(Time.get_ticks_msec())
	if not _until(func() -> bool: return theirs.is_in_zone("player_1") and _at(theirs, "player_1").x == at.x - 1.0):
		return _end_with("The guest must see the host walk")
	if not theirs.out.is_empty() or not mine.out.is_empty() or theirs.in_zone["player_1"]["depth"] != 0 or theirs.zone_poses(ZONE, 0).size() != 2:
		return _end_with("Both are in the zone, and `out` stays empty")
	if _at(theirs, "player_2").x != at.x + 1.0:
		return _end_with("The guest's own stays where it is")
	theirs.went_in()
	return _end_with("" if not theirs.is_out("player_2") and theirs.is_in_zone("player_1") else "In again on its own screen")


func test_older_word_does_not_undo_the_guest_s_own() -> String:
	var all: Array = _pair()
	var theirs: Node = all[3]
	var at: Vector3 = _cells(theirs.farm, 0)[0]
	_below(theirs.farm, 0, at)
	theirs.went_out(at.x, at.z)
	var now: int = Time.get_ticks_msec()
	theirs._on_told({}, now)
	if not theirs.is_in_zone("player_2"):
		return _end_with("Just got out")
	theirs._on_told({"player_2": _step(at + Vector3(20.0, 0.0, 0.0))}, now)
	if _at(theirs, "player_2").x != at.x + 20.0:
		return _end_with("The host says where, if far off")
	theirs._on_told({"player_2": _step(at + Vector3(21.0, 0.0, 0.0))}, now)
	if _at(theirs, "player_2").x != at.x + 20.0:
		return _end_with("Nearby, the guest's own place stands")
	theirs._on_told({"player_1": [at.x, 0.0, at.z, 0.0, 0.0, "zone:%s:99" % ZONE], "player_2": _step(at)}, now)
	if theirs.is_out("player_1") or not theirs.in_area.is_empty():
		return _end_with("A junk tag from the host is nobody")
	theirs.asking = true
	theirs._on_told({}, now + 5000)
	if not theirs.is_in_zone("player_2"):
		return _end_with("A pending request keeps the guest's own state")
	theirs.asking = false
	theirs._on_told({}, now + 5000)
	if theirs.is_out("player_2"):
		return _end_with("The host's word wins later")
	theirs.went_out(at.x, at.z)
	theirs.went_in()
	theirs._on_told({"player_2": _step(at)}, Time.get_ticks_msec())
	return _end_with("" if not theirs.is_out("player_2") else "An older pose cannot undo a recent boarding")


func test_a_changed_place_puts_everyone_back_in() -> String:
	var all: Array = _pair()
	var mine: Node = all[2]
	var theirs: Node = all[3]
	var state: Node = mine.farm
	var at: Vector3 = _cells(state, 1)[0]
	var both: Callable = func() -> bool:
		_below(state, 1, at)
		mine.get_out("player_1", at.x, at.z)
		mine.get_out("player_2", at.x, at.z)
		return mine.is_in_zone("player_1") and mine.is_in_zone("player_2")
	# The rover changes depth: its own change, which farm walkers never hear.
	if not both.call():
		return _end_with("Both out a level down")
	state.rover_depth = 2
	state._emit_field_rover_changed()
	if not mine.in_zone.is_empty():
		return _end_with("A depth change puts everyone in")
	# The rover leaves.
	if not both.call():
		return _end_with("Both out again")
	state.rover_zone = ""
	state.rover_place_changed.emit()
	if not mine.in_zone.is_empty():
		return _end_with("A rover that leaves takes everyone")
	# A player leaves the zone (the 02:00 rescue): that one only.
	if not both.call():
		return _end_with("Both out a third time")
	state.rescue_from_tunnels("player_2")
	state.rover_zone = ZONE
	state.rover_depth = 1
	mine.tick(Time.get_ticks_msec())
	if mine.is_out("player_2") or not mine.is_in_zone("player_1"):
		return _end_with("Who is rescued is not on foot below; who stays is")
	# The rover is gone and nobody said so: getting in just works.
	state.rover_transforms[TUNNEL] = Transform3D(Basis.IDENTITY, at + Vector3(50.0, 0.0, 0.0))
	if mine.get_in("player_1") != TOO_FAR:
		return _end_with("Still too far from the rover")
	state.rover_zone = ""
	if mine.get_in("player_1") != "" or mine.is_out("player_1"):
		return _end_with("With the rover gone, in is just in")
	# A new day redraws the rock.
	if not both.call():
		return _end_with("Both out a fourth time")
	_clock = GameClock.elapsed_days
	GameClock.elapsed_days += 1.0
	mine.tick(Time.get_ticks_msec())
	if not mine.in_zone.is_empty():
		return _end_with("A new day puts everyone in")
	# A guest's screen clears by the rover it knows.
	_below(theirs.farm, 1, at)
	theirs._on_told({"player_1": _step(at, 1), "player_2": _step(at, 1)}, Time.get_ticks_msec())
	if theirs.in_zone.size() != 2:
		return _end_with("The guest hears who is on foot")
	theirs.farm.rover_depth = 2
	theirs.farm._emit_field_rover_changed()
	return _end_with("" if theirs.in_zone.is_empty() else "A guest's screen clears too")


func test_who_goes_or_loads_is_in_the_rover() -> String:
	var all: Array = _pair()
	var mine: Node = all[2]
	var state: Node = mine.farm
	var at: Vector3 = _cells(state, 0)[0]
	_below(state, 0, at)
	mine.get_out("player_2", at.x, at.z, 1000)
	mine.tick(1000 + WalkersScript.SILENT_MS)
	if not mine.is_in_zone("player_2"):
		return _end_with("Not yet silent too long")
	mine.tick(1001 + WalkersScript.SILENT_MS)
	if mine.is_out("player_2"):
		return _end_with("Silent too long is in the rover")
	mine.get_out("player_1", at.x, at.z)
	state.farm_loaded.emit()
	if not mine.in_zone.is_empty():
		return _end_with("A loaded farm has everyone in the rover")
	_below(state, 0, at)
	if mine.get_out("player_2", at.x, at.z) != "":
		return _end_with("Out again")
	all[1].leave()
	return _end_with("" if _until(func() -> bool: return not mine.is_out("player_2")) else "Who leaves is in the rover")


func test_on_foot_below_only_the_rover_s_commands_need_boarding() -> String:
	var all: Array = _pair()
	var mine: Node = all[2]
	var state: Node = mine.farm
	var commands: Node = all[0].commands
	commands.walkers = mine
	state.walkers_node = mine
	var at: Vector3 = _cells(state, 1)[0]
	_below(state, 1, at)
	var asked: Array = [[&"change_depth", [2]], [&"use_lift", [0]], [&"leave_zone", []], [&"move_rover", [false]], [&"enter_vent", ["vent", GameClock.get_day_index()]]]
	for ask: Array in asked:
		if commands.execute("player_2", ask[0], ask[1]) == WalkersScript.REFUSAL:
			return _end_with("In the rover, %s is not refused for being on foot" % ask[0])
	_below(state, 1, at)
	if commands.execute("player_2", &"get_out_of_rover", [at.x + 0.5, at.z]) != "" or not mine.is_in_zone("player_2"):
		return _end_with("A guest below may ask to get out")
	mine.rovers.walkers = mine
	var drive: Array = [at.x, 0.0, at.z, 0.0, 0.0, true, state.rover_epoch]
	mine.rovers._on_driven("player_2", TUNNEL, drive, Time.get_ticks_msec())
	if mine.rovers.driver(TUNNEL) != "":
		return _end_with("A tunnel walker cannot lease the trip rover")
	for ask: Array in asked:
		var reason: String = commands.execute("player_2", ask[0], ask[1])
		if reason == "" or (reason == WalkersScript.REFUSAL) != (ask[0] == &"move_rover"):
			return _end_with("Only driving needs boarding. %s got %s" % [ask[0], reason])
	var remove := [Vector3i.ZERO, Vector3i.ZERO, "fence"]
	if commands.problem(&"remove_structure", remove) != "" or commands.is_within_reach(&"remove_structure", remove, "player_2"):
		return _end_with("A tunnel walker has no reach to a farm cell")
	if not mine.is_in_zone("player_2") or state.rover_depth != 1 or state.rover_zone != ZONE:
		return _end_with("A refused command changes nothing")
	if commands.execute("player_2", &"get_into_rover", []) != "" or mine.is_out("player_2"):
		return _end_with("A guest below may ask to get in")
	mine.rovers._on_driven("player_2", TUNNEL, drive, Time.get_ticks_msec())
	return _end_with("" if mine.rovers.driver(TUNNEL) == "player_2" else "A guest in the rover may drive it")


func test_the_tag_is_strict_and_the_protocol_is_the_same() -> String:
	var walkers: Node = _walkers(_session())
	if SessionScript.PROTOCOL != ProtocolPin.EXPECTED:
		return _end_with("The tag rides in a pose's sixth place: no new protocol")
	var tag: String = WalkersScript.zone_tag(ZONE, 2)
	if tag != "zone:%s:2" % ZONE or walkers.zone_of_tag(tag) != [ZONE, 2] or not walkers.is_zone_tag(tag):
		return _end_with("One tag, said and read the same way")
	if walkers.zone_of_tag(WalkersScript.zone_tag(ZONE, 0)) != [ZONE, 0] or walkers.zone_of_tag(WalkersScript.zone_tag(ZONE, ZoneDepth.MAX_DEPTH)) != [ZONE, ZoneDepth.MAX_DEPTH]:
		return _end_with("The hub and the deepest level are read")
	var junk: Array = [
		"zone:%s:2x" % ZONE, "zone:%s:-1" % ZONE, "zone:%s:07" % ZONE, "zone:%s: 2" % ZONE, "zone:%s:2.0" % ZONE, "zone:%s:" % ZONE,
		"zone:%s" % ZONE, "zone:%s:%d" % [ZONE, ZoneDepth.MAX_DEPTH + 1], "zone:%s:1:1" % ZONE, "zone:nowhere:1",
		"zone:%s:1" % ZonePresence.DOME, "zone::1", "zone:", "Zone:%s:1" % ZONE, "%s:1" % ZONE, "", 7, null, [ZONE, 1],
	]
	for bad: Variant in junk:
		if not walkers.zone_of_tag(bad).is_empty():
			return _end_with("Not a zone tag: %s" % [bad])
	if walkers.is_zone_tag("cave_1") or walkers.is_zone_tag(7) or not walkers.is_zone_tag("zone:nowhere:1"):
		return _end_with("An area's id is not a zone tag; junk that begins like one is")
	return _end_with("" if walkers.is_shape([0.0, 0.0, 0.0, 0.0, 0.0, tag]) else "The tag fits a pose's sixth place")


func test_tunnel_boarding_and_walking_skip_the_tractor_job() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	state.walkers_node = walkers
	var at: Vector3 = _cells(state, 1)[0]
	_below(state, 1, at)
	state.tractor_job = GameState.TRACTOR_JOB_WALK
	if state.get_out_of_rover(at.x, at.z, "player_1") != "":
		return _end_with("The tractor job does not stop getting out below")
	walkers.moved(at + Vector3(0.5, 0.0, 0.0), 0.0, 4.0)
	if state._tractor_walked_m != 0.0 or state.standing_at("player_1") != null or state._at_terminal_for_party("player_1"):
		return _end_with("The tunnel walk and position do not count on the farm")
	state.rover_place_changed.emit()
	if not walkers.is_in_zone("player_1") or not walkers.out.is_empty():
		return _end_with("A farm rover change keeps a tunnel walker below")
	if state.get_into_rover("player_1") != "" or walkers.is_out("player_1"):
		return _end_with("The farm tractor lock does not stop boarding below")
	state.tractor_job = GameState.TRACTOR_JOB_BOARD
	if state.get_out_of_rover(at.x, at.z, "player_1") != "" or state.get_into_rover("player_1") != "" or state.tractor_job != GameState.TRACTOR_JOB_BOARD:
		return _end_with("Boarding the trip rover does not finish the tractor job")
	return _end_with("")


func test_a_burst_cannot_cross_a_rock_wall_between_floor_cells() -> String:
	var all: Array = _pair()
	var mine: Node = all[2]
	var state: Node = mine.farm
	var grid: PackedStringArray = _grid(state, 0)
	# Two clear floor cells in the hub, separated by three rock cells.
	var at: Vector3 = TunnelRock.at_in(grid, Vector2i(7, 12))
	var across: Vector3 = TunnelRock.at_in(grid, Vector2i(7, 16))
	if not TunnelRock.holds_in(grid, at) or not TunnelRock.holds_in(grid, across) or TunnelRock.holds_in(grid, at.lerp(across, 0.5)) or at.distance_to(across) > WalkersScript.BURST_M:
		return _end_with("The endpoints must be floor within one burst, with rock between")
	_below(state, 0, at)
	if mine.get_out("player_2", at.x, at.z, 1000) != "":
		return _end_with("Out on floor beside a wall")
	mine._on_walked("player_2", _step(across), 3000)
	return _end_with("" if _at(mine, "player_2") == at else "A walk cannot cross rock to another floor cell")


func test_lost_steps_round_a_hall_block_correct_the_guest_inside_snap_range() -> String:
	var all: Array = _pair()
	var mine: Node = all[2]
	var theirs: Node = all[3]
	var who: String = "player_2"
	var zone: String = OlympusDepth.ZONE
	var centre: Vector3 = OlympusLook.hub_blocks(mine.farm.world_seed)[0].at
	var at: Vector3 = centre + Vector3.LEFT * 4.5
	var across: Vector3 = centre + Vector3.RIGHT * 4.5
	for walkers: Node in [mine, theirs]:
		walkers.farm.rover_zone = zone
		walkers.farm.player_places[who] = [zone, 0]
		walkers._put_in_zone(who, zone, 0, [at.x, 0.0, at.z, 0.0, 0.0])
	if not mine._zone_floor(across, Walker.RADIUS_M) or at.distance_to(across) >= WalkersScript.SNAP_M:
		return _end_with("Need a nearby landing on the far side of the block.")
	theirs.in_zone[who].pose = [across.x, 0.0, across.z, 0.0, 0.0]
	mine._on_walked(who, theirs.pose_of(who) + [WalkersScript.zone_tag(zone, 0)], 3000)
	if _at(mine, who) != at:
		return _end_with("The host allowed a straight step through the block.")
	mine.tick(3100)
	if not _until(func() -> bool: return theirs.is_in_zone(who) and _at(theirs, who) == at):
		return _end_with("Even inside snap range the guest must take the refused step back.")
	return _end_with("")


func test_a_lost_exit_is_repeated_while_the_roster_still_shows_the_crawl() -> String:
	var all: Array = _pair()
	var guest: Node = all[1]
	var mine: Node = all[2]
	var theirs: Node = all[3]
	var who: String = "player_2"
	var hatch: Vector3 = LavaCrawl.hub_position()
	var area: WalkArea = WalkArea.get_area(LavaCrawl.ID)
	var spawn: Vector3 = area.cell_to_world(area.spawn_cell)
	var pose: Array = [spawn.x, spawn.y, spawn.z, 0.0, 0.0]
	for walkers: Node in [mine, theirs]:
		_below(walkers.farm, 0, hatch + Vector3.LEFT * 20.0)
		walkers._put_in_zone(who, ZONE, 0, _step(hatch).slice(0, 5))
		walkers.enter_area(who, area.id, pose)
	guest._accepted = false  # drop just the climb out
	theirs.leave_area(who)
	guest._accepted = true
	theirs.back_from_hatch(who)
	mine._on_walked(who, _step(hatch))
	var now: int = Time.get_ticks_msec() + WalkersScript.GRACE_MS + 1
	theirs._on_told({who: pose + [area.id]}, now)
	if not theirs.is_in_zone(who) or _at(theirs, who) != hatch:
		return _end_with("A stale roster put the guest back aboard.")
	if not _until(func() -> bool: return mine.is_in_zone(who)):
		return _end_with("The host never heard the second exit.")
	theirs._on_told({who: _step(_at(mine, who))}, now + 100)
	return _end_with("" if theirs.is_in_zone(who) and _at(theirs, who) == hatch else "Lost the walker on return.")


func test_the_guest_prunes_its_own_departure_and_a_new_day() -> String:
	var all: Array = _pair()
	var theirs: Node = all[3]
	var at: Vector3 = _cells(theirs.farm, 0)[0]
	_below(theirs.farm, 0, at)
	theirs._on_told({"player_1": _step(at), "player_2": _step(at)})
	if theirs.in_zone.size() != 2:
		return _end_with("Both walkers heard below")
	theirs.farm.player_places["player_2"] = [ZonePresence.FARM, 0]
	theirs.tick(Time.get_ticks_msec())
	if theirs.is_out("player_2") or not theirs.is_in_zone("player_1"):
		return _end_with("Only the departing guest is cleared")
	_clock = GameClock.elapsed_days
	# At the camp a new day leaves the host standing in the guest's view too (slice 1283).
	GameClock.elapsed_days += 1.0
	theirs.tick(Time.get_ticks_msec())
	if theirs.in_zone.keys() != ["player_1"] or _at(theirs, "player_1") != at:
		return _end_with("A new day at the camp keeps the host standing in the guest's view")
	# On rock, and a level down, where the map is redrawn, a new day clears it.
	theirs.in_zone["player_1"]["pose"] = [500.0, 0.0, 500.0, 0.0, 0.0]
	GameClock.elapsed_days += 1.0
	theirs.tick(Time.get_ticks_msec())
	if not theirs.in_zone.is_empty():
		return _end_with("A new day clears a walker on rock from the guest's view")
	_below(theirs.farm, 1, at)
	var below: Vector3 = _cells(theirs.farm, 1)[0]
	theirs._on_told({"player_1": _step(below, 1)})
	theirs.tick(Time.get_ticks_msec())
	if not theirs.is_in_zone("player_1"):
		return _end_with("The host is heard a level down")
	GameClock.elapsed_days += 1.0
	# Floor tomorrow too, so that only the level can clear it.
	below = _cells(theirs.farm, 1)[0]
	theirs.in_zone["player_1"]["pose"] = _step(below, 1).slice(0, 5)
	theirs.tick(Time.get_ticks_msec())
	return _end_with("" if theirs.in_zone.is_empty() else "A new day a level down clears the guest's view too")


func test_the_reach_budget_is_spent_and_refills_at_walking_speed() -> String:
	var all: Array = _pair()
	var mine: Node = all[2]
	var state: Node = mine.farm
	var at: Vector3 = TunnelRock.at_in(_grid(state, 0), Vector2i(4, 5))
	_below(state, 0, at)
	if mine.get_out("player_2", at.x, at.z, 1000) != "":
		return _end_with("Out on the hub's long corridor")
	var first: Vector3 = at + Vector3(WalkersScript.BURST_M - 1.0, 0.0, 0.0)
	var second: Vector3 = first + Vector3(3.0, 0.0, 0.0)
	mine._on_walked("player_2", _step(first), 4000)
	if _at(mine, "player_2") != first:
		return _end_with("The open corridor allows the first burst")
	mine._on_walked("player_2", _step(second), 4000)
	if _at(mine, "player_2") != first:
		return _end_with("A second burst must wait for the remaining budget")
	mine._on_walked("player_2", _step(second), 4500)
	return _end_with("" if _at(mine, "player_2") == second else "Budget refills with elapsed time")


func test_zone_walking_replaces_an_old_area_pose() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	var at: Vector3 = _cells(state, 0)[0]
	_below(state, 0, at)
	# A late area exit can leave the old pose until the rover-side request arrives.
	walkers.in_area["player_1"] = {"area": LavaCrawl.ID, "pose": [0.0, 0.0, 0.0, 0.0, 0.0]}
	if walkers.get_out("player_1", at.x, at.z) != "" or not walkers.is_in_zone("player_1") or not walkers.in_area.is_empty():
		return _end_with("A walker beside the trip rover has only a zone pose")
	return _end_with("")


func test_the_host_keeps_a_walker_out_of_the_pool() -> String:
	var all: Array = _pair()
	var mine: Node = all[2]
	var state: Node = mine.farm
	var sump: Vector3 = TunnelRock.SUMP
	var shore: Vector3 = sump + Vector3(0.0, 0.0, 3.0)
	_below(state, 0, shore)
	if mine.get_out("player_2", shore.x, shore.z, 1000) != "":
		return _end_with("Out on the pool's shore")
	mine._on_walked("player_2", _step(sump + Vector3(0.0, 0.0, 2.0)), 2000)
	if _at(mine, "player_2") != shore:
		return _end_with("A pose in the pool is refused")
	# The edge itself is floor: the middle of the body counts, as on the guest's screen.
	var edge: Vector3 = sump + Vector3(0.0, 0.0, 2.21)
	mine._on_walked("player_2", _step(edge), 3000)
	if _at(mine, "player_2") != edge:
		return _end_with("An honest walker at the edge is taken")
	# Both ends on the shore, the line through the deep over floor cells.
	var west: Vector3 = sump + Vector3(-2.5, 0.0, 1.7)
	var east: Vector3 = sump + Vector3(2.5, 0.0, 1.7)
	var grid: PackedStringArray = _grid(state, 0)
	for part: int in 11:
		if not TunnelRock.holds_in(grid, west.lerp(east, part / 10.0)):
			return _end_with("The line must be on floor cells, so only the pool stops it")
	mine.in_zone["player_2"]["pose"] = [west.x, 0.0, west.z, 0.0, 0.0]
	mine._on_walked("player_2", _step(east), 5000)
	if _at(mine, "player_2") != west:
		return _end_with("A step across the pool is refused")
	# Round the corner in two honest poses: the straight line clips it.
	var before: Vector3 = sump + Vector3(2.21, 0.0, 1.95)
	var after: Vector3 = sump + Vector3(1.95, 0.0, 2.21)
	mine.in_zone["player_2"]["pose"] = [before.x, 0.0, before.z, 0.0, 0.0]
	mine._on_walked("player_2", _step(after), 7000)
	return _end_with("" if TunnelRock.in_deep(before.lerp(after, 0.5)) and _at(mine, "player_2") == after else "Walking round the corner is taken")


func test_the_host_levels_a_pose_and_drops_a_late_one_quietly() -> String:
	var all: Array = _pair()
	var mine: Node = all[2]
	var session: Node = all[0]
	var state: Node = mine.farm
	var at: Vector3 = _cells(state, 0)[0]
	_below(state, 0, at)
	if mine.get_out("player_2", at.x, at.z, 1000) != "":
		return _end_with("Out first")
	mine._on_walked("player_2", _step(at + Vector3(0.0, 0.8, 0.25)), 2000)
	if _at(mine, "player_2") != at + Vector3(0.0, 0.0, 0.25):
		return _end_with("The floor is level: at %s" % [_at(mine, "player_2")])
	mine.get_in("player_2")
	session._noted_at.erase("player_2")
	mine._on_walked("player_2", _step(at), 2100)
	if mine.is_out("player_2") or session._noted_at.has("player_2"):
		return _end_with("A late pose after boarding is no fault")
	if mine.get_out("player_2", at.x, at.z, 3000) != "":
		return _end_with("Out again")
	for bad: Array in [_step(at, 1), [at.x, 0.0, at.z, 0.0, 4.0, "zone:nowhere:0"]]:
		session._noted_at.erase("player_2")
		mine._on_walked("player_2", bad, 4000)
		if not session._noted_at.has("player_2"):
			return _end_with("Someone on foot with the tag %s is refused" % bad[5])
	return _end_with("")


func test_a_zone_pose_does_nothing_in_a_build_from_before() -> String:
	var walkers: Node = _walkers(_session())
	var state: Node = walkers.farm
	var at: Vector3 = _cells(state, 0)[0]
	_below(state, 0, at)
	var pose: Array = _step(at)
	if WalkArea.get_area(pose[5]) != null:
		return _end_with("A zone tag is no WalkArea")
	walkers.area_walked("player_2", pose, 1000)
	return _end_with("" if walkers.in_area.is_empty() and walkers.out.is_empty() and walkers.in_zone.is_empty() else "The old path changes nothing")


func test_another_player_drives_off_at_the_same_depth() -> String:
	var all: Array = _pair()
	var mine: Node = all[2]
	var state: Node = mine.farm
	var at: Vector3 = TunnelRock.at_in(_grid(state, 0), Vector2i(4, 5))
	_below(state, 0, at)
	if mine.get_out("player_1", at.x, at.z) != "":
		return _end_with("Out on the long corridor")
	var now: int = Time.get_ticks_msec()
	var away: Vector3 = at + Vector3(WalkersScript.REACH_M + 2.0, 0.0, 0.0)
	mine.rovers._on_driven("player_2", TUNNEL, [away.x, away.y, away.z, 0.0, 0.0, true, state.rover_epoch], now)
	if mine.rovers.place(TUNNEL).origin.distance_to(away) > 0.1:
		return _end_with("The other player must be able to drive the trip rover")
	mine.tick(now)
	if not mine.is_in_zone("player_1") or mine.get_in("player_1") != TOO_FAR:
		return _end_with("The walker stays on foot, out of reach")
	mine.rovers._on_driven("player_2", TUNNEL, [at.x, at.y, at.z, 0.0, 0.0, true, state.rover_epoch], now + 5000)
	mine.tick(now)
	return _end_with("" if mine.is_in_zone("player_1") and mine.get_in("player_1") == "" and not mine.is_out("player_1") else "Boards once it is in reach")


## The guest's scene is rebuilt under it: its screen has it aboard (TunnelWalkers._exit_tree)
## while the host has it on foot.
func test_a_rebuilt_scene_settles_with_the_host() -> String:
	var all: Array = _pair()
	var mine: Node = all[2]
	var theirs: Node = all[3]
	var at: Vector3 = _cells(mine.farm, 0)[0]
	_below(mine.farm, 0, at)
	_below(theirs.farm, 0, at)
	if mine.get_out("player_2", at.x, at.z) != "":
		return _end_with("Out on the host")
	theirs.went_out(at.x, at.z)
	theirs.went_in()
	var now: int = Time.get_ticks_msec()
	theirs._on_told({"player_2": _step(at)}, now)
	if theirs.is_out("player_2"):
		return _end_with("Aboard at first")
	theirs._on_told({"player_2": _step(at)}, now + WalkersScript.GRACE_MS + 100)
	if not theirs.is_in_zone("player_2") or _at(theirs, "player_2") != at:
		return _end_with("On foot again where the host has it")
	# A load longer than the host waits: aboard on both.
	theirs.went_in()
	mine.tick(now + WalkersScript.SILENT_MS + 1000)
	theirs._on_told({}, now + WalkersScript.SILENT_MS + 1000)
	return _end_with("" if not mine.is_out("player_2") and not theirs.is_out("player_2") else "Aboard on both")
