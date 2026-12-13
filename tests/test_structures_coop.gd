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
			else:
				var back: String = commands.execute(guest, &"move_structure", [to, from, 0])
				if back != "" or gs.structures != original:
					result = "A guest must be able to move a carried fence to a near destination from far away. %s" % back
	gs.free()
	commands.free()
	return result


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
	gs.free()
	commands.free()
	return result


func test_structures_changed_mirrors_to_a_guest() -> String:
	var shown: Array = FarmSync.SHOWN_BY.get(&"structures_changed", [])
	if shown != ["structures"]:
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
