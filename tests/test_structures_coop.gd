extends RefCounted
## Co-op: a guest's structure command hits the host, and FarmSync mirrors it.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const SEED: int = 424242


func _make() -> Node:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	return gs


func _open(gs: Node, far_from: Vector2i = Structures.NO_ORIGIN, kind: String = "fence") -> Vector2i:
	for x: int in range(-30, 30, 3):
		for z: int in range(-30, 30, 3):
			var cell := Vector2i(x, z)
			if far_from != Structures.NO_ORIGIN and Vector2(cell - far_from).length() * Terrain.CELL_M <= CommandsScript.CELL_REACH_M:
				continue
			if Structures.problem(cell, kind, 0, gs.structures, gs.stone_pieces, [], gs.dug, gs.world_seed, [], 99) == "":
				return cell
	return Structures.NO_ORIGIN


func _park(gs: Node, player: String, cell: Vector2i) -> void:
	var middle: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
	gs.rover_transforms[gs.rover_for(player)] = Transform3D(Basis.IDENTITY, Vector3(middle.x, 0.0, middle.y))


func test_a_guest_places_and_takes_down_through_the_host() -> String:
	var commands: Node = CommandsScript.new()
	commands.state = _make()
	var gs: Node = commands.state
	var cell: Vector2i = _open(gs)
	var problems: PackedStringArray = []
	if cell == Structures.NO_ORIGIN:
		gs.free()
		commands.free()
		return "No open cell."
	gs.stone = 6
	if commands.execute("player_2", &"place_structure", [Vector3i(cell.x, 0, cell.y), "fence", 0]) != "" or gs.stone != 4:
		problems.append("A guest's fence must be built from the farm's stone.")
	if commands.execute("player_2", &"place_structure", [Vector3i(cell.x, 0, cell.y), "fence", "no"]) == "":
		problems.append("A bad rotation type must be refused before the farm.")
	if commands.execute("player_2", &"remove_structure", [Vector3i(cell.x, 0, cell.y)]) != "" or gs.stone != 5 or not gs.structures.is_empty():
		problems.append("A guest must take it down for half the stone.")
	gs.free()
	commands.free()
	return "\n".join(problems)


func test_a_guest_move_requires_the_destination_in_reach() -> String:
	var commands: Node = CommandsScript.new()
	commands.state = _make()
	var gs: Node = commands.state
	gs.local_player_id = "player_1"
	var guest: String = "player_2"
	var source: Vector2i = _open(gs)
	var spot: Vector2i = source + Vector2i(0, -2)
	var dest: Vector2i = _open(gs, spot)
	var result: String = ""
	if source == Structures.NO_ORIGIN or dest == Structures.NO_ORIGIN:
		result = "No open cells for the near and far move endpoints."
	else:
		_park(gs, guest, spot)
		gs.stone = 6
		var from := Vector3i(source.x, 0, source.y)
		var to := Vector3i(dest.x, 0, dest.y)
		var placed: String = commands.execute(guest, &"place_structure", [from, "fence", 0])
		if placed != "":
			result = "The guest must be able to place a fence at the near cell. %s" % placed
		else:
			var original: Dictionary = gs.structures.duplicate(true)
			var moved: String = commands.execute(guest, &"move_structure", [from, to, 0])
			if moved != CommandsScript.FAR_REFUSAL or gs.structures != original:
				result = "Moving out of the guest's reach must refuse the destination and leave the fence. %s" % moved
			elif commands.execute("player_1", &"move_structure", [from, to, 0]) != "":
				result = "The distant destination must be otherwise usable."

	gs.free()
	commands.free()
	return result


func test_a_guest_move_refuses_a_far_source_even_with_a_near_destination() -> String:
	var commands: Node = CommandsScript.new()
	commands.state = _make()
	var gs: Node = commands.state
	var guest := "player_2"
	var source := _open(gs)
	var dest := _open(gs, source)
	var result := "No open cells for the near and far move endpoints."
	if source != Structures.NO_ORIGIN and dest != Structures.NO_ORIGIN:
		var from := Vector3i(source.x, 0, source.y)
		var to := Vector3i(dest.x, 0, dest.y)
		gs.structures[source] = { "kind": "fence", "rot": 0, "wear": 0 }
		_park(gs, guest, dest)
		var moved: String = commands.execute(guest, &"move_structure", [from, to, 0])
		result = ""
		if moved != CommandsScript.FAR_REFUSAL or not gs.structures.has(source) or gs.structures.has(dest):
			result = "A near destination must not let the guest move a distant fence. %s" % moved
	gs.free()
	commands.free()
	return result


## Slice 343: a guest whose rover is away (lent out to the tunnels) can't place or move anything.
func test_an_away_guest_cannot_place_or_move_structures() -> String:
	var commands: Node = CommandsScript.new()
	commands.state = _make()
	var gs: Node = commands.state
	gs.local_player_id = "player_1"
	var guest: String = "player_2"
	var cell: Vector2i = _open(gs)
	_park(gs, guest, cell + Vector2i(3, 0))  # beside the cell: a rover on it is in the way
	var at := Vector3i(cell.x, 0, cell.y)
	var problems: PackedStringArray = []
	if not commands.is_within_reach(&"place_structure", [at, "fence", 0], guest):
		problems.append("A guest at their parked rover must reach the cell.")
	gs.stone = 10
	var first: String = str(commands.execute(guest, &"place_structure", [at, "fence", 0]))
	if first != "":
		problems.append("A guest at their parked rover must place, got '%s'." % first)
	gs.rover_zone = MineDepth.ZONE
	gs.rover_lent = true
	gs.rover_lent_from = gs.rover_for(guest)
	if not gs.rover_is_away(gs.rover_for(guest)):
		problems.append("The test's rover must be away.")
	if commands.is_within_reach(&"place_structure", [at, "fence", 0], guest) or commands.is_within_reach(&"move_structure", [at, at + Vector3i(0, 0, 3), 0], guest):
		problems.append("An away guest must not place or move.")
	var before: int = gs.structures.size()
	var answer: String = str(commands.execute(guest, &"place_structure", [at + Vector3i(6, 0, 0), "fence", 0]))
	if answer != CommandsScript.AWAY_REFUSAL or gs.structures.size() != before:
		problems.append("An away guest's place must be refused, got '%s'." % answer)
	if not commands.is_within_reach(&"till", [at], guest):
		problems.append("Only building is refused for an away guest; other cell actions are judged as before.")
	gs.rover_lent = false
	gs.rover_zone = ""
	if not commands.is_within_reach(&"place_structure", [at, "fence", 0], guest):
		problems.append("A guest with the rover home again must build: away=%s lent=%s zone=%s." % [gs.rover_is_away(gs.rover_for(guest)), gs.rover_lent, gs.rover_zone])
	gs.free()
	commands.free()
	return "\n".join(problems)


func test_structure_reach_refuses_malformed_arguments_and_missing_sources() -> String:
	for case: Array in [
		[&"move_structure", [Vector3i.ZERO, Vector3i.ZERO]],
		[&"move_structure", [Vector3i.ZERO, Vector2i.ZERO, 0]],
		[&"place_structure", [Vector3i.ZERO, 1, 0]],
		[&"place_structure", [Vector3i.ZERO, "fence", "0"]],
		[&"place_structure", [Vector3i.ZERO, "", 0]],
	]:
		if FarmCommands.is_within_reach(case[0], case[1]):
			return "Malformed structure reach arguments must refuse: %s" % [case]
	var commands: Node = CommandsScript.new()
	commands.state = _make()
	var allowed: bool = commands.is_within_reach(&"move_structure", [Vector3i.ZERO, Vector3i.ONE, 0])
	commands.state.free()
	commands.free()
	return "Moving a missing structure must refuse." if allowed else ""


func test_a_guest_can_place_a_structure_with_its_near_edge_in_reach() -> String:
	var commands: Node = CommandsScript.new()
	commands.state = _make()
	var gs: Node = commands.state
	var guest: String = "player_2"
	var kind: String = "tool_barn"
	var origin: Vector2i = _open(gs, Structures.NO_ORIGIN, kind)
	var result: String = "No space for the tool barn."
	if origin != Structures.NO_ORIGIN:
		# The barn's near edge is 4 m from the rover and its origin is 8 m away.
		_park(gs, guest, origin + Vector2i(4, 0))
		gs.stone = 50
		gs.credits = 100
		gs.give_skill_xp("building", gs.xp_for_level(Structures.level_of(kind)), guest)
		var placed: String = commands.execute(guest, &"place_structure", [Vector3i(origin.x, 0, origin.y), kind, 0])
		result = "" if placed == "" and gs.structures.has(origin) else "A guest must be able to build when the near edge is in reach. %s" % placed
		if result == "":
			var source := Vector3i(origin.x, 0, origin.y)
			var dest := source + Vector3i(3, 0, 0)
			if not commands.is_within_reach(&"move_structure", [source, dest, 1], guest):
				result = "Moving must accept a source whose near edge is in reach, even if its origin is farther away."
	gs.free()
	commands.free()
	return result


func test_structures_changed_mirrors_to_a_guest() -> String:
	var shown: Array = FarmSync.SHOWN_BY.get(&"structures_changed", [])
	if not shown.has("structures"):
		return "FarmSync must show structures on structures_changed."
	var host: Node = _make()
	var guest: Node = _make()
	var cell: Vector2i = _open(host)
	if cell == Structures.NO_ORIGIN:
		host.free()
		guest.free()
		return "No open cell."
	host.stone = 6
	host.place_structure(Vector3i(cell.x, 0, cell.y), "fence", 0)
	var was_guest: bool = FarmCommands.guest
	var open: bool = SaveGame.farm_open
	FarmCommands.guest = true
	var problem: String = FarmSync.join(FarmSync.capture(host), guest)
	if problem == "" and guest.structures.get(cell, {}).get("kind", "") != "fence":
		problem = "Joining must bring the host's structures."
	host.remove_structure(Vector3i(cell.x, 0, cell.y))
	var told: Array[int] = [0]
	guest.structures_changed.connect(func() -> void: told[0] += 1)
	if problem == "":
		problem = FarmSync.update(FarmSync.capture(host), guest)
	if problem == "" and not guest.structures.is_empty():
		problem = "An update must take the structure down on the guest."
	if problem == "" and told[0] != 1:
		problem = "The update must emit structures_changed once, got %d." % told[0]
	FarmCommands.guest = was_guest
	SaveGame.farm_open = open
	host.free()
	guest.free()
	return problem


func test_move_repair_and_upgrade_are_farm_commands() -> String:
	for action: StringName in [&"place_structure", &"remove_structure", &"move_structure", &"repair_structure", &"upgrade_structure"]:
		if not action in FarmCommands.ACTIONS or not action in FarmCommands.AT_CELL or not action in CoopWalkers.ON_FOOT:
			return "%s must be a farm command, at a cell, and allowed on foot." % action
	return ""
