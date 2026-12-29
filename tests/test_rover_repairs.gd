extends "res://tests/coop_net.gd"
## Slice 380: each rover keeps its own wear and repair count, and a quest step can count
## the repairs of the quest taker's own rover.

const KEY_A: String = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const KEY_B: String = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const HOST: String = "player_1"
const OWN_STEP: Dictionary = { "id": "repair", "check": "counter", "counter": "repair_rover", "rover": "own", "at_least": 1 }

var _made: Array[Node] = []


func _end(problem: String) -> String:
	for node: Node in _made:
		if is_instance_valid(node):
			node.free()
	_made.clear()
	CoopWalkers.forget()
	return _finish(problem)


## A farm with the host's rover, stocked for repairs.
func _fresh_farm() -> Node:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs._set_up_farm(380)
	gs.local_player_id = HOST
	gs.credits = 1000
	gs.parts["service_bracket"] = 20
	_made.append(gs)
	return gs


## Lets a guest in and returns their rover id.
func _guest_rover(gs: Node) -> String:
	return gs.rover_for(gs.let_in_guest(KEY_A, {}, [HOST] as Array[String], ProfileScript.no_record()))


func _loaded(data: Dictionary) -> Node:
	var loaded: Node = GameStateScript.new()
	loaded.build_registry()
	_made.append(loaded)
	var problem: String = loaded.farm_from_dict(data)
	return loaded if problem == "" else null


func test_a_kilometer_in_short_driving_steps_wears_the_rover() -> String:
	var gs: Node = _fresh_farm()
	for step: int in 10000:
		gs.add_rover_usage(0.1, HOST, gs.ROVER)
	var left: float = MechRules.condition(gs, "rover", gs.ROVER)
	return _end("" if is_equal_approx(left, 99.0) else "Short steps left the rover at %s." % left)


func test_two_rovers_wear_separately() -> String:
	var gs: Node = _fresh_farm()
	var theirs: String = _guest_rover(gs)
	gs.add_rover_usage(1000.0, HOST, gs.ROVER)
	var mine: float = MechRules.condition(gs, "rover", gs.ROVER)
	if not is_equal_approx(mine, MechRules.FULL - 1000.0 * MechRules.ROVER_WEAR_PER_M):
		return _end("Driving rover_1 for 1000 m should wear it by one, got %s." % mine)
	if MechRules.condition(gs, "rover", theirs) != MechRules.FULL or MechRules.condition(gs, "rover", gs.TUNNEL_ROVER) != MechRules.FULL:
		return _end("Driving rover_1 wore another rover: %s." % gs.rover_condition)
	if float(gs.gear_condition["rover"]) != MechRules.FULL:
		return _end("Driving a rover must leave the old shared value alone, got %s." % gs.gear_condition["rover"])
	gs.add_rover_usage(2000.0, HOST, gs.TUNNEL_ROVER)
	if not is_equal_approx(MechRules.condition(gs, "rover", gs.TUNNEL_ROVER), MechRules.FULL - 2.0) or not is_equal_approx(MechRules.condition(gs, "rover", gs.ROVER), mine):
		return _end("The tunnel rover should wear on its own: %s." % gs.rover_condition)
	# A dig and a fissure wear the rover of the player who did them.
	var before: float = MechRules.condition(gs, "rover", theirs)
	var dug: String = gs.dig(Vector3i(20, 0, 20), "player_2")
	if dug != "" or not is_equal_approx(MechRules.condition(gs, "rover", theirs), before - MechRules.DIG_WEAR):
		return _end("A guest's dig should wear the guest's rover: %s (%s)." % [gs.rover_condition, dug])
	if not is_equal_approx(MechRules.condition(gs, "rover", gs.ROVER), mine):
		return _end("A guest's dig wore the host's rover.")
	return _end("")


func test_repairing_one_rover_fixes_and_counts_only_it() -> String:
	var gs: Node = _fresh_farm()
	var theirs: String = _guest_rover(gs)
	gs.rover_condition[gs.ROVER] = 50.0
	gs.rover_condition[theirs] = 60.0
	gs.rover_condition[gs.TUNNEL_ROVER] = 70.0
	var refusal: String = gs.mech_repair("rover", theirs, HOST)
	if refusal != "":
		return _end("The host could not repair the guest's rover: %s" % refusal)
	if gs.rover_condition != { gs.ROVER: 50.0, theirs: MechRules.FULL, gs.TUNNEL_ROVER: 70.0 }:
		return _end("Only the repaired rover should be restored: %s." % gs.rover_condition)
	if gs.rover_repairs != { theirs: 1 }:
		return _end("Only the repaired rover's count should go up: %s." % gs.rover_repairs)
	if gs.mech_repair("rover", gs.TUNNEL_ROVER, HOST) != "" or gs.rover_repairs != { theirs: 1, gs.TUNNEL_ROVER: 1 } or float(gs.rover_condition[gs.ROVER]) != 50.0:
		return _end("The tunnel rover should be repaired and counted on its own: %s %s." % [gs.rover_condition, gs.rover_repairs])
	if gs.mech_repair("rover", theirs, HOST) != "Already in good shape." or gs.rover_repairs[theirs] != 1:
		return _end("A rover in good shape was repaired again.")
	# The suit is not a rover: it keeps the shared value and no count.
	gs.gear_condition["suit"] = 40.0
	# The suit patch needs Mechanics 6.
	gs.add_skill_xp(HOST, "mechanics", gs.xp_for_level(6) - gs.skill_xp("mechanics", HOST))
	var suit_refusal: String = gs.mech_repair("suit", "", HOST)
	if suit_refusal != "" or float(gs.gear_condition["suit"]) != MechRules.FULL or gs.rover_repairs.size() != 2:
		return _end("A suit repair should restore the shared suit value and count nothing: '%s' %s." % [suit_refusal, gs.rover_repairs])
	return _end("")


func test_empty_rover_id_is_the_players_own_and_a_bad_id_is_refused() -> String:
	var gs: Node = _fresh_farm()
	var theirs: String = _guest_rover(gs)
	gs.rover_condition[gs.ROVER] = 50.0
	gs.rover_condition[theirs] = 50.0
	if gs.mech_repair("rover", "", "player_2") != "" or float(gs.rover_condition[theirs]) != MechRules.FULL or float(gs.rover_condition[gs.ROVER]) != 50.0:
		return _end("An empty rover id should repair the repairing player's own rover: %s." % gs.rover_condition)
	if gs.rover_repairs != { theirs: 1 }:
		return _end("The guest's own repair should count on the guest's rover: %s." % gs.rover_repairs)
	var credits: int = gs.credits
	for bad: String in ["rover_nobody", "player_2", "rover"]:
		if gs.mech_repair("rover", bad, HOST) != "Unknown rover." or gs.credits != credits or gs.rover_condition.has(bad) or gs.rover_repairs.has(bad):
			return _end("The bad rover id '%s' was not refused cleanly." % bad)
	gs.gear_condition["suit"] = 40.0
	if gs.mech_repair("suit", gs.ROVER, HOST) == "" or float(gs.gear_condition["suit"]) != 40.0:
		return _end("A suit repair that names a rover should be refused.")
	# The bench sends the target and the rover; the host adds the player.
	if FarmCommands.problem(&"mech_repair", ["rover", theirs]) != "" or FarmCommands.problem(&"mech_repair", ["rover", ""]) != "":
		return _end("FarmCommands should take a repair with a target and a rover id.")
	if FarmCommands.problem(&"mech_repair", ["rover", theirs, HOST]) == "" or FarmCommands.problem(&"mech_repair", ["rover", 3]) == "":
		return _end("FarmCommands took a repair that names its own player or a rover that is not text.")
	return _end("")


func test_old_save_gives_every_rover_the_shared_wear() -> String:
	var gs: Node = _fresh_farm()
	var theirs: String = _guest_rover(gs)
	gs.gear_condition["rover"] = 40.0
	var old: Dictionary = gs.farm_to_dict()
	old.erase("rover_condition")
	old.erase("rover_repairs")
	var loaded: Node = _loaded(old)
	if loaded == null:
		return _end("An old save without the per-rover keys should load.")
	# The load hands the shared wear to every rover then on the farm and retires the shared value.
	if loaded.rover_condition != { loaded.ROVER: 40.0, theirs: 40.0, loaded.TUNNEL_ROVER: 40.0 } or not loaded.rover_repairs.is_empty():
		return _end("An old save should give each existing rover the shared 40: %s %s." % [loaded.rover_condition, loaded.rover_repairs])
	if float(loaded.gear_condition["rover"]) != MechRules.FULL:
		return _end("The old shared rover value should go back to full, got %s." % loaded.gear_condition["rover"])
	var later: String = loaded.rover_for(loaded.let_in_guest(KEY_B, {}, [HOST] as Array[String], ProfileScript.no_record()))
	if later == theirs or not later in loaded.farm_rover_ids() or MechRules.condition(loaded, "rover", later) != MechRules.FULL:
		return _end("A rover registered after the load should start at 100, got %s (%s)." % [MechRules.condition(loaded, "rover", later), later])
	if loaded.mech_repair("rover", "", HOST) != "":
		return _end("The old save's rover could not be repaired.")
	if MechRules.condition(loaded, "rover", loaded.ROVER) != MechRules.FULL or MechRules.condition(loaded, "rover", theirs) != 40.0 or MechRules.condition(loaded, "rover", loaded.TUNNEL_ROVER) != 40.0:
		return _end("A repair should restore only its rover: %s shared %s." % [loaded.rover_condition, loaded.gear_condition])
	loaded.add_rover_usage(1000.0, "player_2", theirs)
	if not is_equal_approx(float(loaded.rover_condition.get(theirs, -1.0)), 39.0) or float(loaded.gear_condition["rover"]) != MechRules.FULL:
		return _end("A rover from an old save should wear down from its own 40: %s." % loaded.rover_condition)
	# A save that has the key keeps it as saved: the migration runs once.
	loaded.gear_condition["rover"] = 55.0
	var again: Node = _loaded(loaded.farm_to_dict())
	if again == null or again.rover_condition != loaded.rover_condition or float(again.gear_condition["rover"]) != 55.0:
		return _end("A save with per-rover entries should load them as they are.")
	return _end("")


func test_save_round_trip_and_bad_entries() -> String:
	var gs: Node = _fresh_farm()
	var theirs: String = _guest_rover(gs)
	gs.rover_condition = { gs.ROVER: 64.5, theirs: 0.0, gs.TUNNEL_ROVER: 100.0 }
	gs.rover_repairs = { gs.ROVER: 3, gs.TUNNEL_ROVER: 1 }
	var unpacked: Dictionary = SaveGame.from_bytes(SaveGame.to_bytes({ "clock": { "elapsed_days": 0.25 }, "farm": gs.farm_to_dict() }), "memory")
	if unpacked.has("problem"):
		return _end("Save round trip failed: %s" % unpacked["problem"])
	var loaded: Node = _loaded(unpacked["data"]["farm"])
	if loaded == null:
		return _end("The saved farm did not load.")
	if loaded.rover_condition != gs.rover_condition or loaded.rover_repairs != gs.rover_repairs:
		return _end("The per-rover state did not round trip: %s %s." % [loaded.rover_condition, loaded.rover_repairs])
	if not "rover_condition" in gs.SAVED_LATER or not "rover_repairs" in gs.SAVED_LATER:
		return _end("Both fields must be in SAVED_LATER.")
	var crowd: Dictionary = {}
	for i: int in gs.MAX_KNOWN_GUESTS + 3:
		crowd["rover_player_%d" % i] = 1
	var long_id: String = "r".repeat(CoopSession.MAX_TEXT + 1)
	var bad: Array[Dictionary] = [
		{ "rover_condition": "nope" },
		{ "rover_condition": { "": 50.0 } },
		{ "rover_condition": { 7: 50.0 } },
		{ "rover_condition": { long_id: 50.0 } },
		{ "rover_condition": { "rover_1": -0.1 } },
		{ "rover_condition": { "rover_1": 100.5 } },
		{ "rover_condition": { "rover_1": true } },
		{ "rover_condition": { "rover_1": "full" } },
		{ "rover_condition": { "rover_1": NAN } },
		{ "rover_condition": crowd },
		{ "rover_repairs": 4 },
		{ "rover_repairs": { "": 1 } },
		{ "rover_repairs": { 7: 1 } },
		{ "rover_repairs": { long_id: 1 } },
		{ "rover_repairs": { "rover_1": -1 } },
		{ "rover_repairs": { "rover_1": 1.5 } },
		{ "rover_repairs": { "rover_1": true } },
		{ "rover_repairs": crowd },
	]
	var good: Dictionary = gs.farm_to_dict()
	if gs.farm_dict_problem(good) != "":
		return _end("The farm's own save was refused: %s" % gs.farm_dict_problem(good))
	for change: Dictionary in bad:
		var data: Dictionary = good.duplicate(true)
		data.merge(change, true)
		if gs.farm_dict_problem(data) == "":
			return _end("A bad save was accepted: %s" % str(change).left(80))
	return _end("")


func test_guest_sees_the_state_and_a_dropped_rover_leaves_nothing() -> String:
	var host: Node = _fresh_farm()
	var guest: Node = _fresh_farm()
	guest.local_player_id = "guest_rovers"
	var theirs: String = _guest_rover(host)
	var was_guest: bool = FarmCommands.guest
	var elapsed: float = GameClock.elapsed_days
	var open: bool = SaveGame.farm_open
	FarmCommands.guest = true
	var problem: String = FarmSync.join(FarmSync.capture(host), guest)
	FarmCommands.guest = false
	host.rover_condition = { host.ROVER: 44.0, theirs: 71.0 }
	host.rover_repairs = { theirs: 2 }
	var signals: Array[int] = [0]
	guest.workshop_changed.connect(func() -> void: signals[0] += 1)
	FarmCommands.guest = true
	problem += FarmSync.update(FarmSync.capture(host), guest)
	FarmCommands.guest = was_guest
	GameClock.elapsed_days = elapsed
	SaveGame.farm_open = open
	if problem != "":
		return _end("The guest could not take the host's farm: %s" % problem)
	if guest.rover_condition != host.rover_condition or guest.rover_repairs != host.rover_repairs:
		return _end("The guest did not get the per-rover state: %s %s." % [guest.rover_condition, guest.rover_repairs])
	if signals[0] != 1:
		return _end("workshop_changed should tell the guest's bench once, got %d." % signals[0])
	for field: String in ["rover_condition", "rover_repairs"]:
		if not field in (FarmSync.SHOWN_BY[&"workshop_changed"] as Array):
			return _end("%s is not shown by workshop_changed." % field)
	var told: Array[int] = [0]
	host.workshop_changed.connect(func() -> void: told[0] += 1)
	host._drop_farm_rover(theirs)
	if host.rover_condition != { host.ROVER: 44.0 } or not host.rover_repairs.is_empty():
		return _end("A dropped rover left entries behind: %s %s." % [host.rover_condition, host.rover_repairs])
	if told[0] != 1:
		return _end("Dropping a rover with bench entries should emit workshop_changed once, got %d." % told[0])
	return _end("")


func test_own_rover_step_counts_repairs_of_the_takers_rover() -> String:
	var gs: Node = _fresh_farm()
	var theirs: String = _guest_rover(gs)
	var taker: String = gs.owner_of_rover(theirs)
	var present: Array[String] = []
	var plain: Dictionary = OWN_STEP.duplicate()
	plain.erase("rover")
	gs.rover_condition[gs.ROVER] = 50.0
	gs.rover_condition[theirs] = 50.0
	# The taker repairs the host's rover: their action, and not their rover.
	if gs.mech_repair("rover", gs.ROVER, taker) != "":
		return _end("The guest could not repair the host's rover.")
	if QuestEngine.check_value(gs, plain, present, taker) != 1:
		return _end("A plain repair_rover step should still count the taker's own repairs of any rover.")
	if QuestEngine.check_value(gs, OWN_STEP, present, taker) != 0:
		return _end("A repair of another rover counted for the taker's own rover.")
	# A farm quest has no taker and reads the host's rover.
	if QuestEngine.check_value(gs, OWN_STEP, present, "") != 1:
		return _end("With no taker the step should read the host's rover.")
	# The step counts from when it opened (`base`), as any counter does.
	var entry: Dictionary = { "steps_done": [], "base": { "repair": QuestEngine.check_value(gs, OWN_STEP, present, taker) }, "carried": {}, "shown": {} }
	if QuestEngine.step_count(gs, OWN_STEP, entry, present, taker) != 0:
		return _end("The step should open at 0.")
	if gs.mech_repair("rover", theirs, HOST) != "":
		return _end("The host could not repair the taker's rover.")
	if QuestEngine.check_value(gs, OWN_STEP, present, taker) != 1 or QuestEngine.step_count(gs, OWN_STEP, entry, present, taker) != 1:
		return _end("A repair of the taker's rover should count, whoever made it.")
	entry["base"]["repair"] = 1
	if QuestEngine.step_count(gs, OWN_STEP, entry, present, taker) != 0:
		return _end("A repair from before the step opened should not count.")
	gs.rover_condition[theirs] = 50.0
	if gs.mech_repair("rover", "", taker) != "" or QuestEngine.step_count(gs, OWN_STEP, entry, present, taker) != 1:
		return _end("The taker's repair of their own rover after the step opened should count.")
	return _end("")


func test_quest_data_takes_only_own_on_the_repair_counter() -> String:
	var character: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/character_kestrel.json"))
	if not character is Dictionary:
		return _end("data/character_kestrel.json did not parse.")
	var quest: Dictionary = {}
	for row: Variant in (character as Dictionary).get("quests", []):
		if row is Dictionary and row.get("id") == "kestrel_clean_repair":
			quest = row
	if quest.is_empty():
		return _end("kestrel_clean_repair is missing.")
	var step: Dictionary = quest["steps"][0]
	if step.get("rover") != "own" or step.get("counter") != "repair_rover" or str(step.get("text", "")) != "Repair your own rover once.":
		return _end("Kestrel's repair step should count the player's own rover and say so: %s" % step)
	var shipped: String = QuestEngine.data_problem(quest, character)
	if shipped != "":
		return _end("The shipped quest was refused: %s" % shipped)
	var changes: Array[Dictionary] = [
		{ "rover": "x" },
		{ "rover": "" },
		{ "rover": true },
		{ "rover": "own", "counter": "repair_suit" },
		{ "rover": "own", "check": "level", "skill": "mechanics" },
	]
	for change: Dictionary in changes:
		var bad: Dictionary = quest.duplicate(true)
		(bad["steps"][0] as Dictionary).merge(change, true)
		if QuestEngine.data_problem(bad, character) == "":
			return _end("A bad 'rover' field was accepted: %s" % change)
	return _end("")


func test_bench_lists_each_rover_and_shows_its_condition() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var stage := Node3D.new()
	var ui_layer := CanvasLayer.new()
	tree.root.add_child(stage)
	stage.add_child(ui_layer)
	var saved_owners: Dictionary = GameState.rover_owners.duplicate(true)
	var saved_rovers: Dictionary = GameState.rover_condition.duplicate(true)
	var own: String = GameState.rover_for(GameState.local_player_id)
	GameState.rover_owners["rover_player_9"] = "player_9"
	GameState.rover_condition = { own: 81.5, GameState.TUNNEL_ROVER: 22.5, "rover_player_9": 63.5 }
	FabBenchUI.place_bench(stage, ui_layer)
	var ui := ui_layer.get_child(0) as FabBenchUI
	(stage.get_node("FabricationBench") as Clickable).clicked.emit()
	var rows: PackedStringArray = []
	var shown: PackedStringArray = []
	for row: int in ui._equipment.item_count:
		rows.append(ui._equipment.get_item_text(row))
		ui._equipment.select(row)
		ui._select_equipment()
		shown.append("%s|%s|%s" % [ui._target(), ui._rover(), ui._condition.text])
	GameState.rover_owners = saved_owners
	GameState.rover_condition = saved_rovers
	stage.free()
	if rows.size() < 5 or rows[0] != "Your rover" or rows[1] != "Tunnel rover" or not "Suit" in rows or not "Robot" in rows or "Rover" in rows:
		return _end("The bench rows are %s." % rows)
	if not "%s's rover" % Loadout.UNNAMED in rows:
		return _end("Another player's rover should be listed by its owner's name: %s." % rows)
	if not shown[0].begins_with("rover|%s|" % own) or not "81.5" in shown[0] or not shown[1].begins_with("rover|%s|" % GameState.TUNNEL_ROVER) or not "22.5" in shown[1]:
		return _end("The first rows should show their own rover's condition: %s." % shown)
	var other: int = rows.find("%s's rover" % Loadout.UNNAMED)
	if not "63.5" in shown[other] or not "|rover_player_9|" in shown[other]:
		return _end("Another player's row should show that rover: %s." % shown[other])
	return _end("")


func test_a_player_without_a_rover_repairs_and_wears_nothing() -> String:
	var gs: Node = _fresh_farm()
	var nobody: String = "player_7"
	var shared: Dictionary = gs.gear_condition.duplicate()
	var credits: int = gs.credits
	if gs.rover_for(nobody) in gs.farm_rover_ids():
		return _end("The test player should have no farm rover.")
	if gs.mech_repair("rover", "", nobody) != "You have no rover." or gs.credits != credits or not gs.rover_repairs.is_empty():
		return _end("A repair of no rover should be refused cleanly.")
	gs.rover_condition[gs.ROVER] = 50.0
	if not gs.mine_fissure(&"FissureA", nobody):
		return _end("Mining fissure A must work.")
	var dug: String = gs.dig(Vector3i(20, 0, 20), nobody)
	if dug != "":
		return _end("The dig failed: %s" % dug)
	if gs.rover_condition != { gs.ROVER: 50.0 } or gs.gear_condition != shared:
		return _end("A player without a rover wore something: %s %s." % [gs.rover_condition, gs.gear_condition])
	return _end("")


func test_mine_fissure_wears_the_miners_own_rover() -> String:
	var gs: Node = _fresh_farm()
	var theirs: String = _guest_rover(gs)
	if not gs.mine_fissure(&"FissureA", gs.owner_of_rover(theirs)):
		return _end("Mining fissure A must work.")
	if not is_equal_approx(MechRules.condition(gs, "rover", theirs), MechRules.FULL - MechRules.DIG_WEAR) or gs.rover_condition.size() != 1:
		return _end("The guest's fissure should wear the guest's rover alone: %s." % gs.rover_condition)
	if not gs.mine_fissure(&"FissureB", HOST):
		return _end("Mining fissure B must work.")
	if not is_equal_approx(MechRules.condition(gs, "rover", gs.ROVER), MechRules.FULL - MechRules.DIG_WEAR) or not is_equal_approx(MechRules.condition(gs, "rover", theirs), MechRules.FULL - MechRules.DIG_WEAR) or gs.rover_condition.has(gs.TUNNEL_ROVER):
		return _end("The host's fissure should wear the host's rover alone: %s." % gs.rover_condition)
	return _end("")


func test_host_runs_a_guests_bench_repair() -> String:
	var gs: Node = _fresh_farm()
	var theirs: String = _guest_rover(gs)
	var guest_id: String = gs.owner_of_rover(theirs)
	gs.rover_condition[theirs] = 30.0
	gs.player_places[guest_id] = [ZonePresence.DOME, 0]
	var previous: Node = FarmCommands.state
	FarmCommands.state = gs
	var short: Variant = FarmCommands.execute(guest_id, &"mech_repair", ["rover"])
	var short_condition: float = float(gs.rover_condition[theirs])
	var done: Variant = FarmCommands.execute(guest_id, &"mech_repair", ["rover", theirs])
	FarmCommands.state = previous
	if str(short) == "" or short_condition != 30.0:
		return _end("A repair with one argument should be refused, got '%s'." % short)
	if str(done) != "" or float(gs.rover_condition[theirs]) != MechRules.FULL or gs.rover_repairs != { theirs: 1 }:
		return _end("The host should run the guest's repair of their rover: '%s' %s %s." % [done, gs.rover_condition, gs.rover_repairs])
	return _end("")


func test_saved_problem_takes_exactly_the_most_rovers() -> String:
	var gs: Node = _fresh_farm()
	var conditions: Dictionary = {}
	var repairs: Dictionary = {}
	for i: int in gs.MAX_KNOWN_GUESTS + 2:
		conditions["rover_player_%d" % i] = 50.0
		repairs["rover_player_%d" % i] = 1
	var data: Dictionary = gs.farm_to_dict()
	data["rover_condition"] = conditions
	data["rover_repairs"] = repairs
	if MechRules.saved_problem(data) != "":
		return _end("MAX_KNOWN_GUESTS + 2 rovers should be accepted: %s" % MechRules.saved_problem(data))
	conditions["rover_one_more"] = 50.0
	if MechRules.saved_problem(data) == "":
		return _end("One rover more than MAX_KNOWN_GUESTS + 2 should be refused.")
	return _end("")


func test_filled_state_survives_bytes_and_load_with_ints() -> String:
	var gs: Node = _fresh_farm()
	var theirs: String = _guest_rover(gs)
	gs.rover_condition = { gs.ROVER: 12.5, theirs: 99.0, gs.TUNNEL_ROVER: 0.0 }
	gs.rover_repairs = { gs.ROVER: 4, theirs: 7, gs.TUNNEL_ROVER: 1 }
	var back: Variant = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	if not back is Dictionary:
		return _end("The farm did not survive var_to_bytes.")
	var loaded: Node = _loaded(back)
	if loaded == null:
		return _end("The farm from bytes did not load.")
	if loaded.rover_condition != gs.rover_condition or loaded.rover_repairs != gs.rover_repairs:
		return _end("The per-rover state changed in bytes: %s %s." % [loaded.rover_condition, loaded.rover_repairs])
	for rid: Variant in loaded.rover_repairs:
		if typeof(loaded.rover_repairs[rid]) != TYPE_INT:
			return _end("%s's repair count is no longer an int." % rid)
	return _end("")


func test_bench_tells_apart_rovers_with_the_same_name() -> String:
	var labels: Array[String] = ["Your rover", "Tunnel rover", "Sam's rover", "Ana's rover", "Sam's rover", "Sam's rover", "Suit"]
	var want: Array[String] = ["Your rover", "Tunnel rover", "Sam's rover", "Ana's rover", "Sam's rover (2)", "Sam's rover (3)", "Suit"]
	var got: Array[String] = FabBenchUI.unique_labels(labels)
	if got != want:
		return _end("The bench labels are %s." % got)
	return _end("")


func test_own_rover_quest_through_accept_counts_from_the_start() -> String:
	var gs: Node = _fresh_farm()
	var theirs: String = _guest_rover(gs)
	var taker: String = gs.owner_of_rover(theirs)
	var present: Array[String] = [taker]
	gs.rover_repairs[theirs] = 2
	var quest: Dictionary = { "id": "own_rover_test", "giver": "kestrel", "title": "[PLACEHOLDER] Own rover", "steps": [OWN_STEP.merged({ "at_least": 5 }, true)] }
	QuestEngine.accept_offer(gs, quest, taker)
	var entry: Dictionary = (gs.player_quest_state.get(taker, {}) as Dictionary).get("own_rover_test", {})
	if entry.is_empty():
		return _end("accept_offer should start the quest for the taker.")
	var step: Dictionary = quest["steps"][0]
	if QuestEngine.step_count(gs, step, entry, present, taker) != 0:
		return _end("The step should read 0 at the start, with two old repairs.")
	gs.rover_condition[gs.ROVER] = 50.0
	if gs.mech_repair("rover", gs.ROVER, taker) != "" or QuestEngine.step_count(gs, step, entry, present, taker) != 0:
		return _end("A repair of another rover should leave the step at 0.")
	gs.rover_condition[theirs] = 50.0
	if gs.mech_repair("rover", "", taker) != "" or QuestEngine.step_count(gs, step, entry, present, taker) != 1:
		return _end("A repair of the taker's own rover should make the step 1.")
	return _end("")
