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


func _open(gs: Node) -> Vector2i:
	var none: Dictionary = {}
	for x: int in range(-30, 30, 3):
		for z: int in range(-30, 30, 3):
			var cell := Vector2i(x, z)
			if Structures.problem(cell, "fence", 0, gs.structures, gs.stone_pieces, [], gs.dug, gs.world_seed, [], 99) == "":
				return cell
	return Structures.NO_ORIGIN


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
