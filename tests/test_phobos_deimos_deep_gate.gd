extends RefCounted

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const PLAYER: String = "player_1"


func test_phobos_deep_entry_at_the_gate() -> String:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	var problem: String = _check_entry(gs, Shuttle.PHOBOS, PhobosDepth.DEEP_GATE, 40,
		gs.enter_phobos_deep, gs.leave_phobos_deep, gs._on_phobos_deck,
		"The station deck", "Station deck 1 is on Phobos.")
	gs.free()
	return problem


func test_deimos_deep_entry_at_the_gate() -> String:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	var problem: String = _check_entry(gs, Shuttle.DEIMOS, DeimosDepth.DEEP_GATE, 45,
		gs.enter_deimos_deep, gs.leave_deimos_deep, gs._on_deimos_deck,
		"The deep stores", "Deep stores is on Deimos.")
	gs.free()
	return problem


func _check_entry(gs: GameStateScript, moon: String, gate: String, level: int,
		enter: Callable, leave: Callable, deck: Dictionary, subject: String, wrong_place: String) -> String:
	gs.lab_xp = gs.xp_for_level(level - 1)
	var was_guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	var guest_reply: String = enter.call(PLAYER)
	FarmCommands.guest = was_guest
	if guest_reply != "Only the host tracks %s trips." % Shuttle.moon_name(moon):
		return "The guest check must come first: %s" % guest_reply
	if enter.call(PLAYER) != wrong_place:
		return "The place check must precede the lab gate for %s." % moon
	gs.player_places[PLAYER] = [moon, 0]
	var expected: String = "%s needs lab level %d (the lab is level %d)." % [subject, level, level - 1]
	var refused: String = enter.call(PLAYER)
	if refused != expected or deck.has(PLAYER):
		return "The closed %s hatch must return '%s' without setting the deck flag, got '%s'." % [moon, expected, refused]
	gs.lab_xp = gs.xp_for_level(level)
	if enter.call(PLAYER) != "" or not deck.get(PLAYER, false):
		return "%s must open at lab level %d." % [moon, level]
	leave.call(PLAYER)
	gs.lab_xp = gs.xp_for_level(level - 1)
	gs.lab_gates_kept.append(gate)
	if enter.call(PLAYER) != "" or not deck.get(PLAYER, false):
		return "A kept %s gate must open below its lab level." % moon
	return ""


func test_legacy_save_keeps_each_previously_visited_moon() -> String:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	var data: Dictionary = gs.farm_to_dict()
	data["action_counts"] = {PLAYER: {"reached_phobos": {"count": 1, "xp": 0}}}
	data.erase("lab_gates_kept")
	var problem: String = gs.farm_from_dict(data)
	if problem == "" and (not gs.lab_gate_open(PhobosDepth.DEEP_GATE) or gs.lab_gate_open(DeimosDepth.DEEP_GATE)):
		problem = "Legacy migration must keep Phobos open and leave the unvisited Deimos deck shut."
	data["action_counts"] = {PLAYER: {"reached_deimos": {"count": 1, "xp": 0}}}
	if problem == "":
		problem = gs.farm_from_dict(data)
	if problem == "" and (gs.lab_gate_open(PhobosDepth.DEEP_GATE) or not gs.lab_gate_open(DeimosDepth.DEEP_GATE)):
		problem = "Legacy migration must keep Deimos open and leave the unvisited Phobos deck shut."
	data["lab_gates_kept"] = []
	if problem == "":
		problem = gs.farm_from_dict(data)
	if problem == "" and gs.lab_gate_open(DeimosDepth.DEEP_GATE):
		problem = "Saves with lab_gates_kept must use their saved list."
	gs.free()
	return problem


func test_moon_gates_appear_in_level_up_phone_text() -> String:
	var gs: GameStateScript = GameStateScript.new()
	var phobos: String = gs.lab_gates_opened_text(39, 40)
	var deimos: String = gs.lab_gates_opened_text(44, 45)
	gs.free()
	if not phobos.contains("Phobos deep station (also needs: a trip to Phobos)"):
		return "The level 40 phone line must name the Phobos deck and trip."
	if not deimos.contains("Deimos deep stores (also needs: a trip to Deimos)"):
		return "The level 45 phone line must name the Deimos deck and trip."
	return ""


## A guest's way down goes to the host, who holds it to the same lab gate.
func test_a_guests_way_down_is_held_to_the_hosts_lab_gate() -> String:
	const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.local_player_id = PLAYER
	var commands: Node = CommandsScript.new()
	commands.state = gs
	var problem: String = ""
	for row: Array in [[Shuttle.PHOBOS, &"enter_phobos_deep", gs._on_phobos_deck, 40, PhobosDepth.DEEP_GATE],
			[Shuttle.DEIMOS, &"enter_deimos_deep", gs._on_deimos_deck, 45, DeimosDepth.DEEP_GATE]]:
		var deck: Dictionary = row[2]
		gs.lab_gates_kept.clear()
		gs.lab_xp = gs.xp_for_level(int(row[3]) - 1)
		gs.player_places["player_2"] = [row[0], 0]
		var shut: Variant = commands.execute("player_2", row[1], [])
		if problem == "" and (str(shut) == "" or deck.has("player_2")):
			problem = "A guest below lab level %d must be refused the %s deck, got '%s'." % [row[3], row[0], shut]
		gs.lab_gates_kept.append(str(row[4]))
		if problem == "" and (str(commands.execute("player_2", row[1], [])) != "" or not deck.get("player_2", false)):
			problem = "A guest must go down to the %s deck once the host keeps its gate." % row[0]
	commands.free()
	gs.free()
	return problem


## A save from before the gates keeps a moon's deck open if any player, not only the
## host, had reached that moon.
func test_legacy_save_keeps_a_moon_a_guest_reached() -> String:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	var data: Dictionary = gs.farm_to_dict()
	data.erase("lab_gates_kept")
	data["action_counts"] = {PLAYER: {}, "player_2": {"reached_deimos": {"count": 1, "xp": 0}}}
	var problem: String = gs.farm_from_dict(data)
	if problem == "" and (not gs.lab_gate_open(DeimosDepth.DEEP_GATE) or gs.lab_gate_open(PhobosDepth.DEEP_GATE)):
		problem = "A guest's visit to Deimos must keep the Deimos deck open, and only that one."
	gs.free()
	return problem


func test_deck_walls_and_hub_solids_pass_clicks_to_their_targets() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	for script: GDScript in [PhobosDeep, PhobosDeep2, DeimosDeep, PhobosHub, DeimosHub, BeltHub]:
		var scene: Node3D = script.new()
		tree.root.add_child(scene)
		var problem: String = _check_solids(scene)
		scene.free()
		if problem != "":
			return "%s: %s" % [script.resource_path, problem]
	return ""


func _check_solids(scene: Node3D) -> String:
	var floor_seen: bool = false
	var walls: int = 0
	for body: StaticBody3D in scene.find_children("*", "StaticBody3D", true, false):
		if body.name in [&"DeckFloor", &"StoreFloor", &"Deck"]:
			floor_seen = true
			if not body.input_ray_pickable:
				return "Floor lost its clicks."
		elif not scene is PhobosHub or body.get_parent() is MeshInstance3D:
			# Hub walls live under their meshes. The shuttle and loose props have their own solids.
			walls += 1
			if body.input_ray_pickable or not body.input_event.get_connections().is_empty():
				return "Wall takes clicks at %s." % scene.get_path_to(body)
	if not floor_seen or walls == 0:
		return "Missing floor or walls."
	if scene is PhobosDeep and scene._larder_door_click.enabled and not scene._larder_door_click.input_ray_pickable:
		return "The closed bulkhead still needs its own click."
	return ""
