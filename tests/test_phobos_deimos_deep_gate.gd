extends RefCounted

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const PLAYER: String = "player_1"
const VISITOR: String = "player_2"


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
	# The hubs need their scenes: their scripts alone have none of the signs and props.
	for source: Variant in [PhobosDeep, PhobosDeep2, DeimosDeep, SceneSwitcher.PHOBOS_SCENE, SceneSwitcher.DEIMOS_SCENE, SceneSwitcher.BELT_SCENE]:
		var scene: Node3D = (load(source) as PackedScene).instantiate() if source is String else source.new()
		tree.root.add_child(scene)
		var problem: String = _check_solids(scene)
		scene.free()
		if problem != "":
			return "%s: %s" % [source if source is String else source.resource_path, problem]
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


func test_guest_receipts_follow_the_host_even_when_the_wallet_changes() -> String:
	var held_clock := FarmSync.clock()
	var held_guest := FarmCommands.guest
	var held_remote := FarmCommands.remote
	var held_player := GameState.local_player_id
	var held_trips := GameState.shuttle_trips
	var held_credits := GameState.credits
	var held_lift := PhobosDeep.arrive_at_lift
	var host: GameStateScript = GameStateScript.new()
	host.build_registry()
	host.set_world_seed(GameState.world_seed)
	host.lab_gates_kept = [PhobosDepth.DEEP_GATE, DeimosDepth.DEEP_GATE]
	GameState.local_player_id = VISITOR
	GameState.shuttle_trips = {}
	PhobosDeep.arrive_at_lift = false
	var tree := Engine.get_main_loop() as SceneTree
	var why := ""
	for script: GDScript in [PhobosDeep, PhobosDeep2, DeimosDeep]:
		var deck: Node = script.new()
		FarmCommands.guest = true
		# A scene can reopen on a trip the host still knows was wiped.
		host._phobos_wiped.clear()
		host._deimos_wiped.clear()
		if deck is DeimosDeep:
			host._deimos_wiped[VISITOR] = true
		else:
			host._phobos_wiped[VISITOR] = true
		why = FarmSync.follow_clock(FarmSync.clock(host))
		tree.root.add_child(deck)
		if why == "" and deck.dusty:
			why = "Reopening a deck lost the host's wipe."
		if why == "":
			why = _check_receipts(host, deck)
		deck.free()
		if why != "":
			break
	host.free()
	PhobosDeep.arrive_at_lift = held_lift
	GameState.shuttle_trips = held_trips
	GameState.credits = held_credits
	GameState.local_player_id = held_player
	FarmSync._follow_places(held_clock, GameState)
	FarmCommands.remote = held_remote
	FarmCommands.guest = held_guest
	return why


func _check_receipts(host: GameStateScript, deck: Node) -> String:
	var stores := deck is DeimosDeep
	var click: Clickable
	var item: Dictionary
	if stores:
		var index: int = deck.crate_locked.find(false)
		item = deck.layout_data.crates[index]
		click = deck.crate_clicks[index]
	else:
		item = deck.layout_data.finds[0]
		click = deck.find_clicks[0]
	deck.walker.position = click.position
	for dusty: bool in [true, false]:
		var pay: int
		var text: String
		if stores:
			pay = DeimosDepth.reward_credits(item.kind, item.locked, item.mislabeled, dusty)
			text = DeimosDepth.reward_text(item.kind, item.locked, item.mislabeled, dusty)
		elif deck is PhobosDeep2:
			pay = PhobosDepth2.reward_credits(item.kind, dusty)
			text = PhobosDepth2.taken_text(item.kind, pay, item.note)
		else:
			pay = PhobosDepth.reward_credits(item.kind, dusty)
			text = PhobosDepth.reward_text(item.kind, dusty)
		for trade: int in [500, -pay]:
			# Start with the opposite reading, as after a lost wipe or a new day.
			deck.dusty = not dusty
			host.credits = GameState.credits
			var before: int = host.credits
			FarmCommands.remote = _take_and_trade.bind(host, dusty, trade)
			click.clicked.emit()
			if GameState.credits != before + pay + trade or deck.dusty != dusty or deck._hint.text != text:
				return "%s, trade %d: expected '%s', got '%s'." % [deck, trade, text, deck._hint.text]
	FarmCommands.remote = func(_action: StringName, _args: Array) -> String: return PhobosDepth.TOO_FAR_TEXT
	click.clicked.emit()
	if deck._busy or deck._hint.text != PhobosDepth.TOO_FAR_TEXT:
		return "A refusal must leave the reason and allow another click."
	FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return null
	click.clicked.emit()
	if deck._busy or deck._hint.text != FarmCommands.MAYBE_DONE_TEXT:
		return "A lost answer must not look like a refusal or a payment."
	return ""


# Each click gets a fresh trip and an independent sale or purchase before the answer.
func _take_and_trade(action: StringName, args: Array, host: GameStateScript, dusty: bool, trade: int) -> String:
	FarmCommands.guest = false
	var why: String
	if action == &"open_deimos_crate":
		host.player_places[VISITOR] = [Shuttle.DEIMOS, 0]
		host.deimos_crates_opened.clear()
		host.leave_deimos_deep(VISITOR)
		host.enter_deimos_deep(VISITOR)
		if not dusty:
			host.wipe_deimos_dust(VISITOR)
		why = host.open_deimos_crate(args[0], args[1], VISITOR)
	else:
		host.player_places[VISITOR] = [Shuttle.PHOBOS, 0]
		host.phobos_finds_taken.clear()
		host.leave_phobos_deep(VISITOR)
		host.enter_phobos_deep(VISITOR)
		if not dusty:
			host.wipe_phobos_dust(VISITOR)
		why = preload("res://tests/test_phobos_deep.gd").take_at_case(host, args[0], args[1], VISITOR)
	host.add_credits(trade)
	FarmCommands.guest = true
	GameState.credits = host.credits
	var problem := FarmSync.update_part(FarmSync.part({}, {}, {}, [], host))
	return problem if problem != "" else why


func test_bad_wipe_lists_are_refused_before_the_clock_changes() -> String:
	var guest: GameStateScript = GameStateScript.new()
	var host := FarmSync.clock(guest)
	guest._phobos_wiped[PLAYER] = true
	guest._deimos_wiped[VISITOR] = true
	var held_guest := FarmCommands.guest
	var problem := ""
	FarmCommands.guest = true
	for key: String in ["phobos_wiped", "deimos_wiped"]:
		for bad: Variant in [true, [VISITOR, 1]]:
			var broken := host.duplicate(true)
			broken[key] = bad
			if not FarmSync.follow_clock(broken, guest).contains(key):
				problem = "Expected the clock to refuse the bad %s list." % key
			if guest._phobos_wiped != {PLAYER: true} or guest._deimos_wiped != {VISITOR: true}:
				problem = "A bad %s list changed the guest's wipes." % key
	FarmCommands.guest = held_guest
	guest.free()
	return problem
