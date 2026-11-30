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
