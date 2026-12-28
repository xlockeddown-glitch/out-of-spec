extends RefCounted

const Farm = preload("res://scripts/autoload/GameState.gd")
const Commands = preload("res://scripts/autoload/FarmCommands.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"


func _run(body: Callable) -> String:
	var table: Dictionary = DataManager._records[&"quests"]
	var original: Dictionary = table.quests
	var cards: Dictionary = {}
	for record: Dictionary in QuestEngine.quests():
		if record.get("kind") == "first":
			cards[StringName(record.id)] = record
	table.quests = cards
	var days: float = GameClock.elapsed_days
	var players: Array[String] = CoopSession.players.duplicate()
	GameClock.elapsed_days = 0.0
	CoopSession.players.assign([HOST, GUEST])
	var gs: Farm = Farm.new()
	gs.lab_gates_kept = gs.all_lab_gate_ids()
	gs.build_registry()
	gs.set_world_seed(414)
	gs.reset_credibility()
	gs.credits = 500
	var commands: Commands = Commands.new()
	commands.state = gs
	var result: Variant = body.call(gs, commands)
	commands.free()
	gs.free()
	table.quests = original
	CoopSession.players.assign(players)
	GameClock.elapsed_days = days
	return result if result is String else "The first finds test stopped early."


func _open(gs: Farm, who: String = HOST) -> Array[String]:
	var ids: Array[String] = []
	for row: Dictionary in QuestLog.of(gs, who).open:
		if row.kind == "first":
			ids.append(row.id)
	return ids


func test_real_finds_pay_once() -> String:
	return _run(_earn)


func _earn(gs: Farm, _commands: Commands) -> String:
	var notes: Array[String] = []
	gs.phone_message.connect(func(line: String) -> void:
		if line.begins_with("NEW THINGS:"):
			notes.append(line))
	gs.stone = 4
	gs.crystal_ore = 1
	gs.walk_collectibles.assign({"pond_cress": 1, "seed_stock": 1})
	gs.add_skill_xp(HOST, "hydroponics", gs.xp_for_level(6))
	gs.add_skill_xp(HOST, "fabrication", gs.xp_for_level(6))
	if gs.hydro_plant(0, "tray_pond_cress", HOST) != "":
		return "A starter should grow in the first tray."
	var uses: Dictionary = {
		"first_stone": "building", "first_ore": "fabrication", "first_tin": "hydroponics",
		"first_dew": "trading", "first_fish": "fishing",
	}
	for id: String in uses:
		var card: Dictionary = DataManager.get_record(&"quests", id, "quests")
		if card.is_empty() or QuestEngine.data_problem(card) != "" or QuestQueue.is_queued(card):
			return "Bad card or morning queue placement: " + id
		var source: String = card.first["from"][0]
		if id == "first_fish":
			Fishing.reel(gs, HOST, {"ok": true, "species": "tilapia", "spot": "farm_tank"}, 600)
		else:
			gs._collect_forage(source.trim_prefix("forage_") + "_0", HOST)
		if _open(gs) != [id]:
			return "Expected %s, got %s" % [id, _open(gs)]
		var why: String = ""
		match id:
			"first_stone":
				gs._pay_building("stone:4,2", HOST)
			"first_ore":
				why = gs.fab_craft("stone_pickaxe", HOST)
			"first_tin":
				if gs.hydro_tend(0, "top_up_solution", HOST) != "":
					return "The solution should be low enough to top up."
				gs.update_quests([HOST], false)
				if _open(gs) != [id]:
					return "Topping up solution is not feeding a pack."
				why = gs.hydro_tend(0, "feed_nutrient_pack", HOST)
			"first_dew":
				why = gs.trade_sell("sell_greens", 1, HOST)
			"first_fish":
				var sale: Dictionary = gs.sell_fish("tilapia", "f%d" % gs.fish_next_id, 1, HOST)
				why = sale.reason
		if why != "":
			return id + " refused: " + why
		var cash: int = gs.credits
		var xp: int = gs.skill_xp(uses[id], HOST)
		gs.update_quests([HOST], false)
		gs._count_quest_action(HOST, source)
		gs.offer_first(HOST)
		gs.update_quests([HOST], false)
		if gs.credits != cash + 15 or gs.skill_xp(uses[id], HOST) != xp + 10 or not _open(gs).is_empty():
			return "Wrong payment or repeat: " + id
	if notes.size() != 10 or QuestLog.of(gs, HOST).done.size() != 5:
		return "Expected five starts and five finishes: %s" % [notes]
	return ""


func test_order_days_level_and_already_used() -> String:
	return _run(_pace)


func _pace(gs: Farm, commands: Commands) -> String:
	gs.stone = 1
	gs._count_quest_action(HOST, "forage_pebble")
	gs._count_quest_action(HOST, "forage_ore")
	gs._count_quest_action(HOST, "forage_dew")
	gs._count_quest_action(HOST, "forage_tin")
	gs._count_quest_action(HOST, "fish_new_species")
	gs.quest_state.somethings_biting = {"done": -1}
	gs.offer_first(HOST)
	gs.offer_first(HOST)
	if _open(gs) != ["first_stone"]:
		return "Five pickups should show only the first ready one."
	if commands.execute(HOST, &"skip_first", ["first_stone"]) != "" or _open(gs) != ["first_dew"]:
		return "On day one the next ready find follows a skip."
	Fishing.record_catch(gs, HOST, {"species": "tilapia", "length_cm": 32.0, "weight_kg": 0.5, "stars": 4})
	var fish: String = "f%d" % gs.fish_next_id
	if gs.sell_fish("tilapia", fish, 2, HOST).ok or gs.action_count("sell_fish", HOST) != 0:
		return "The refused sale must not count."
	if not gs.sell_fish("tilapia", fish, 1, HOST).ok or gs.action_count("sell_fish", HOST) != 1:
		return "A single sale should count without XP."
	gs.quest_state.clear()
	if commands.execute(HOST, &"skip_first", ["first_dew"]) != "" or not _open(gs).is_empty():
		return "An earlier sale rules out the fish card."
	GameClock.elapsed_days = 1.0
	gs.add_skill_xp(HOST, "fabrication", gs.xp_for_level(6))
	if _open(gs) != ["first_ore"]:
		return "Fabrication 6 must release the waiting chip."
	GameClock.elapsed_days = 2.0
	gs.offer_first(HOST)
	if _open(gs) != ["first_ore"]:
		return "Dawn replaced an open card."
	gs.walk_collectibles.assign({"pond_cress": 1, "seed_stock": 1, "nutrient_pack": 1})
	gs.add_skill_xp(HOST, "hydroponics", gs.xp_for_level(6))
	if gs.skip_first("first_ore", HOST) != "" or _open(gs) != ["first_tin"]:
		return "Yesterday's card should leave room on day three."
	gs._count_quest_action(GUEST, "forage_stone")
	gs.offer_first(GUEST)
	gs._count_quest_action(GUEST, "forage_dew")
	if gs.skip_first("first_stone", GUEST) != "" or not _open(gs, GUEST).is_empty():
		return "A skip must not buy a second offer on day three."
	GameClock.elapsed_days = 3.0
	gs.offer_first(GUEST)
	return "" if _open(gs, GUEST) == ["first_dew"] else "Day four lost the waiting pearl."


func test_old_and_new_saves() -> String:
	return _run(_restore)


func _restore(gs: Farm, _commands: Commands) -> String:
	gs.stone = 2
	gs._count_quest_action(HOST, "forage_stone")
	gs._count_quest_action(HOST, "sell_fish")
	gs.quests_known.assign(["older_id"])
	var money: int = gs.credits
	gs.update_quests_on_load()
	if gs.credits != money or not QuestEngine.is_done(gs, "first_stone", HOST) or not QuestEngine.is_done(gs, "first_fish", HOST):
		return "An old pickup or use was not settled without pay."
	if not QuestLog.of(gs, HOST).done.is_empty() or not _open(gs).is_empty():
		return "Old finds must stay out of the log."
	gs._count_quest_action(GUEST, "forage_stone")
	gs.offer_first(GUEST)
	if _open(gs, GUEST) != ["first_stone"] or gs.skip_first("first_stone", GUEST) != "":
		return "The new player must get their own offer."
	gs._count_quest_action(HOST, "forage_dew")
	gs.quests_known.assign(QuestEngine.all_ids())
	gs.quests_known.erase("first_dew")
	gs.update_quests_on_load()
	if not QuestEngine.is_done(gs, "first_dew", HOST):
		return "An id added in a later build must migrate too."
	var saved: Dictionary = gs.farm_to_dict()
	gs.player_quest_state = {}
	gs.put_farm(saved)
	gs.update_quests_on_load()
	gs.offer_first(GUEST)
	if not _open(gs, GUEST).is_empty() or not QuestLog.of(gs, GUEST).done.is_empty() or gs.credits != money:
		return "The skipped card came back, showed as paid or paid on load."
	return ""


func test_guest_through_host() -> String:
	return _run(_guest)


func _guest(gs: Farm, commands: Commands) -> String:
	var host_lines: Array[String] = []
	gs.phone_message.connect(func(line: String) -> void:
		if line.begins_with("NEW THINGS:"):
			host_lines.append(line))
	for who: String in [GUEST, HOST]:
		gs._collect_forage("stone_0" if who == HOST else "pebble_0", who)
	if _open(gs) != ["first_stone"] or _open(gs, GUEST) != ["first_stone"] or host_lines.size() != 1:
		return "Each player should see only their own stone."
	var before: Dictionary = {"player_quest_state": gs.player_quest_state.duplicate(true)}
	gs._pay_building("stone:4,2", GUEST)
	var guest_xp: int = gs.skill_xp("building", GUEST)
	var host_xp: int = gs.skill_xp("building", HOST)
	gs.update_quests([HOST, GUEST], false)
	if gs.skill_xp("building", GUEST) != guest_xp + 10 or gs.skill_xp("building", HOST) != host_xp or host_lines.size() != 1:
		return "A guest finish paid or notified the host."
	gs.local_player_id = GUEST
	FarmSync._show_news(gs, before, {})
	gs.local_player_id = HOST
	if host_lines.size() != 2 or not host_lines.back().contains("done"):
		return "The guest needs their own finish line."
	gs._collect_forage("dew_0", GUEST)
	if commands.execute(GUEST, &"skip_first", ["first_stone"]) == "" or commands.execute(GUEST, &"skip_first", ["first_dew"]) != "":
		return "The host must accept only the sender's open card."
	if commands.execute(GUEST, &"skip_first", ["first_dew"]) == "" or commands.execute(GUEST, &"skip_first", ["somethings_biting"]) == "":
		return "A duplicate or story skip was accepted."
	gs._count_quest_action(GUEST, "cook_fish")
	var record: Dictionary = QuestEngine.travelling(gs, GUEST)
	gs.player_quest_state.erase(GUEST)
	gs.action_counts.erase(GUEST)
	gs._count_quest_action(GUEST, "fish_new_species")
	gs._count_quest_action(GUEST, "forage_stone")
	gs._count_quest_action(GUEST, "forage_dew")
	QuestEngine.take_brought(gs, GUEST, record)
	gs.offer_first(GUEST)
	if not _open(gs, GUEST).is_empty() or QuestLog.of(gs, GUEST).done.size() != 1 or _open(gs) != ["first_stone"]:
		return "A returning player lost a finish, a skip or the host's card."
	return ""


func test_queue_pin_and_guide() -> String:
	var path: String = QuestPin.path
	QuestPin.path = "user://first_finds_pin.cfg"
	QuestPin.pin("morning_0")
	var result: String = _run(_morning)
	QuestPin.path = path
	QuestPin.reset()
	return result


func _morning(gs: Farm, _commands: Commands) -> String:
	var cards: Dictionary = DataManager._records[&"quests"].quests
	for i: int in 3:
		var id: String = "morning_%d" % i
		cards[StringName(id)] = {"id": id, "title": id, "kind": "story", "scope": "farm", "giver": "lin",
			"offer": {"when": "always"}, "steps": [{"id": "dig", "check": "counter", "counter": "dig", "text": "Dig."}]}
	gs.update_quests([HOST])
	if gs.quest_state.size() != 2 or QuestGuide.guided(gs, HOST) != "morning_0":
		return "Expected two morning quests and the pinned guide."
	var morning: Dictionary = gs.quest_state.duplicate(true)
	gs._collect_forage("stone_0", HOST)
	gs.update_quests([HOST])
	if gs.quest_state != morning or _open(gs) != ["first_stone"] or QuestQueue.has_room(gs, QuestEngine.quests()):
		return "A first find changed the farm's morning queue."
	if QuestPin.pinned() != "morning_0" or QuestGuide.guided(gs, HOST) != "morning_0":
		return "A first find took the guide."
	return ""


func test_old_and_future_entries() -> String:
	return _run(_duplicates)


func _duplicates(gs: Farm, _commands: Commands) -> String:
	gs._collect_forage("stone_0", HOST)
	var own: Dictionary = gs.player_quest_state[HOST]
	own["first_dew"] = own["first_stone"].duplicate(true)
	own["future_find"] = own["first_stone"].duplicate(true)
	var broken: Dictionary = DataManager.get_record(&"quests", &"first_fish", "quests").duplicate(true)
	broken.erase("first")
	if QuestEngine.data_problem(broken) == "" or QuestEngine.player_state_problem(gs.player_quest_state) != "":
		return "A missing rule is bad data, but a future save entry is valid."
	var cash: int = gs.credits
	gs.update_quests_on_load()
	if _open(gs) != ["first_stone"] or gs.credits != cash or not QuestLog.of(gs, HOST).done.is_empty():
		return "A duplicate must close quietly."
	return ""


func test_wait_for_rick_and_cook() -> String:
	return _run(_river)


func _river(gs: Farm, _commands: Commands) -> String:
	GameClock.elapsed_days = 1.0
	gs.quest_state.somethings_biting = {"done": -1}
	Fishing.reel(gs, HOST, {"ok": true, "species": "tilapia", "spot": "farm_tank"}, 500)
	if not _open(gs).is_empty():
		return "Rick still has the floor."
	gs.quest_state.somethings_biting.done = 1
	gs.offer_first(HOST)
	if _open(gs) != ["first_fish"]:
		return "The first catch should wait for Rick."
	gs._collect_forage("stone_0", HOST)
	gs._count_quest_action(HOST, "cook_fish")
	gs.update_quests([HOST], false)
	if not QuestEngine.is_done(gs, "first_fish", HOST) or _open(gs) != ["first_stone"]:
		return "Cooking on day two should finish the fish and release the stone."
	return ""


func test_waits_for_the_opening_errand() -> String:
	return _run(_opening)


func _opening(gs: Farm, _commands: Commands) -> String:
	gs.tractor_job = 1
	gs.stone = 4
	gs._collect_forage("stone_0", HOST)
	gs._collect_forage("stone_0", GUEST)
	if not _open(gs).is_empty():
		return "The host's tractor errand has the floor."
	if _open(gs, GUEST) != ["first_stone"]:
		return "The guest has no tractor errand to wait for."
	gs.tractor_job = Farm.TRACTOR_JOB_DONE
	gs.offer_first(HOST)
	return "" if _open(gs) == ["first_stone"] else "The card should come once the errand is done."
