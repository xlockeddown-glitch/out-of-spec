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
	# Forage here leaves a picking pose behind, and no frame runs to end it.
	CoopWalkers.gathering.clear()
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
	gs.walk_collectibles.assign({"pond_cress": 1, "seed_stock": 1, "hydro_greens": 1})
	gs.quest_state["somethings_biting"] = {"done": 1}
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
				why = gs.place_stone(_cell(gs, 0), StonePieces.PAD, HOST)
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
				if not QuestLog.of(gs, HOST).open[0].step.contains("Sell a fish you caught or use it in a dish."):
					return "Name both choices before selling."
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


func test_a_fish_in_any_dish_closes_your_first_fish() -> String:
	return _run(_fish_pie)


func _fish_pie(gs: Farm, _commands: Commands) -> String:
	gs.quest_state["somethings_biting"] = {"done": 1}  # Rick has taught fishing.
	Fishing.reel(gs, HOST, {"ok": true, "species": "tilapia", "spot": "farm_tank"}, 600)
	if _open(gs) != ["first_fish"]:
		return "The first fish should open its lesson, got %s" % [_open(gs)]
	var lesson: String = "Your first catch can be dinner. Sell a fish you caught or use it in a dish."
	if QuestLog.of(gs, HOST).open[0].step != lesson:
		return "The lesson should mention cooking and selling."
	Fishing.reel(gs, GUEST, {"ok": true, "species": "tilapia", "spot": "farm_tank"}, 600)
	var saved: Script = Cooking.fishing_override
	var fake := GDScript.new()
	fake.source_code = "extends RefCounted\nstatic var held: Array = [\"tilapia\"]\nstatic func hook_ids(_p: String) -> Array:\n\treturn held\nstatic func hook_take(_p: String, _id: String) -> bool:\n\tif held.is_empty():\n\t\treturn false\n\theld.clear()\n\treturn true\n"
	fake.reload()
	Cooking.fishing_override = fake
	# A pie pays cook_rare, not cook_fish: the pot itself has to count the fish.
	gs.add_skill_xp(HOST, Cooking.SKILL, 100000000, "cook_rare")
	gs.recipes_known.get_or_add(HOST, {})["moss_fish_pie"] = 0
	gs.walk_collectibles["aquifer_moss"] = 1
	for i: int in 2:
		gs.harvest_bin.append({"crop_id": "biscuit_reed", "in_spec": true})
	var made: Dictionary = Cooking._serve(gs, HOST, "moss_fish_pie", 500, false)
	var left: Array[String] = Cooking.fish_ingredients(HOST)
	Cooking.fishing_override = saved
	var cash: int = gs.credits
	var xp: int = gs.skill_xp("fishing", HOST)
	for i: int in 2:
		gs.update_quests([HOST, GUEST], false)
	if gs.credits != cash + 15 or gs.skill_xp("fishing", HOST) != xp + 10 or _open(gs, GUEST) != ["first_fish"]:
		return "Only the cook should earn the lesson, once."
	if not made.ok or not left.is_empty() or Cooking.cooked_count(gs, HOST, "moss_fish_pie") != 1:
		return "The pie was not cooked with the fish: %s, left %s" % [made, left]
	if gs.dishes_held.get(HOST, {}).get("moss_fish_pie", 0) != 1:
		return "Cooking the fish must leave one pie in hand."
	if gs.action_count("cook_fish", HOST) != 0:
		return "Test setup: this dish must not pay cook_fish."
	return "" if _open(gs).is_empty() else "A cooked fish left the lesson open."


func test_a_friends_higher_tray_leaves_room_for_the_tin_lesson() -> String:
	return _run(func(gs: Farm, _commands: Commands) -> String:
		gs.add_skill_xp(GUEST, "hydroponics", gs.xp_for_level(8))
		if gs.hydro_plant(1, "hydro_greens", GUEST) != "":
			return "A friend could not plant the second tray."
		gs.walk_collectibles.assign({"pond_cress": 1, "seed_stock": 1, "nutrient_pack": 1})
		gs.add_skill_xp(HOST, "hydroponics", gs.xp_for_level(6))
		gs._count_quest_action(HOST, "forage_tin")
		gs.offer_first(HOST)
		return "" if _open(gs) == ["first_tin"] else "The first tray is free for a spice crop.")


func test_order_days_level_and_already_used() -> String:
	return _run(_pace)


func _pace(gs: Farm, commands: Commands) -> String:
	gs.stone = 3
	gs.crystal_ore = 1
	gs.walk_collectibles.assign({"hydro_greens": 3})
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
	gs.walk_collectibles.assign({"pond_cress": 1, "seed_stock": 1, "nutrient_pack": 1, "hydro_greens": 3})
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
	if _open(gs, GUEST) != ["first_stone"]:
		return "The new player must get their own offer."
	var xp: int = gs.skill_xp("building", GUEST)
	var ui := QuestsUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ui)
	var card: PanelContainer = ui._card(QuestLog.of(gs, GUEST).open[0])
	ui._rows.add_child(card)
	ui.show()
	var skip: Button = ui._not_now_of(card)
	if skip == null or not skip.is_visible_in_tree() or skip.disabled or skip.text != "Skip for good, no reward":
		ui.free()
		return "The skip button must be usable and warn before the press."
	var previous: Node = FarmCommands.state
	var path: String = QuestPin.path
	QuestPin.path = "user://first_finds_pin.cfg"
	FarmCommands.state = gs
	gs.local_player_id = GUEST
	skip.pressed.emit()
	gs.local_player_id = HOST
	FarmCommands.state = previous
	ui.free()
	QuestPin.path = path
	QuestPin.reset()
	if not QuestEngine.is_done(gs, "first_stone", GUEST):
		return "Pressing Skip left the lesson open."
	gs._count_quest_action(HOST, "forage_dew")
	gs.quests_known.assign(QuestEngine.all_ids())
	gs.quests_known.erase("first_dew")
	gs.update_quests_on_load()
	if not QuestEngine.is_done(gs, "first_dew", HOST):
		return "An id added in a later build must migrate too."
	var saved: Dictionary = gs.farm_to_dict()
	gs.player_quest_state = {}
	var problem: String = gs.farm_from_dict(saved)
	if problem != "":
		return "Reload after skipping: " + problem
	gs.update_quests_on_load()
	gs.offer_first(GUEST)
	if not QuestEngine.is_done(gs, "first_stone", GUEST) or not _open(gs, GUEST).is_empty() or not QuestLog.of(gs, GUEST).done.is_empty() \
			or gs.credits != money or gs.skill_xp("building", GUEST) != xp:
		return "The skipped card came back, showed as paid or paid on load."
	return ""


func test_solo_offer_and_reward_leave_out_the_name() -> String:
	return _run(func(gs: Farm, _commands: Commands) -> String:
		CoopSession.players.assign([HOST])
		var card: Dictionary = DataManager.get_record(&"quests", "first_stone", "quests")
		gs._collect_forage("pebble_0", HOST)
		if gs.place_stone(_cell(gs, 0), StonePieces.PAD, HOST) != "":
			return "Could not place the stone pad."
		gs.update_quests([HOST], false)
		var lines: Array = gs.phone_log.filter(func(line: String) -> bool: return line.begins_with("NEW THINGS:"))
		if lines.size() != 2 or not lines[0].begins_with("NEW THINGS: " + card.offer_line) or not lines[1].begins_with("NEW THINGS: " + card.title):
			return "A solo offer and reward should go straight to the lesson: %s" % [lines]
		return "")


func test_guest_through_host() -> String:
	return _run(_guest)


func _guest(gs: Farm, commands: Commands) -> String:
	var host_lines: Array[String] = []
	gs.phone_message.connect(func(line: String) -> void:
		if line.begins_with("NEW THINGS:"):
			host_lines.append(line))
	gs.stone = 4
	for who: String in [GUEST, HOST]:
		gs._collect_forage("stone_0" if who == HOST else "pebble_0", who)
	if _open(gs) != ["first_stone"] or _open(gs, GUEST) != ["first_stone"] or host_lines.size() != 2:
		return "Each player should see only their own stone."
	if not host_lines[1].begins_with("NEW THINGS: %s: " % CoopUI.player_name(HOST, gs)):
		return "The host's shared offer should name the host."
	if gs.place_stone(_cell(gs, 0), StonePieces.PAD, GUEST) != "":
		return "The guest could not put down a stone pad."
	var guest_xp: int = gs.skill_xp("building", GUEST)
	var host_xp: int = gs.skill_xp("building", HOST)
	gs.update_quests([HOST, GUEST], false)
	if gs.skill_xp("building", GUEST) != guest_xp + 10 or gs.skill_xp("building", HOST) != host_xp:
		return "A guest finish paid the host."
	if host_lines.size() != 3 or not host_lines.back().contains("done") or not gs.phone_log.back().begins_with("NEW THINGS:"):
		return "The guest's finish should be one line in the shared phone log."
	var guest := Farm.new()
	guest.local_player_id = GUEST
	guest.phone_count = gs.phone_count
	guest.phone_log.assign(gs.phone_log)
	var guest_lines: Array[String] = []
	guest.phone_message.connect(func(line: String) -> void:
		if line.begins_with("NEW THINGS:"):
			guest_lines.append(line))
	FarmSync._show_news(guest, {"phone_count": 0}, {})
	guest.free()
	if guest_lines != host_lines:
		return "The guest should hear the same pickup and reward lines."
	var name := CoopUI.player_name(GUEST, gs)
	for line: String in [host_lines.front(), host_lines.back()]:
		if not line.contains(name):
			return "The shared offer and reward should name the guest: " + line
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


func test_the_first_audit_does_not_hold_up_a_pebble_lesson() -> String:
	var audit: Dictionary = DataManager.get_record(&"quests", "warmly_dispatch", "quests")
	return _run(func(gs: Farm, _commands: Commands) -> String:
		GameClock.elapsed_days = 1.0
		DataManager._records[&"quests"].quests[&"warmly_dispatch"] = audit
		gs.update_quests([HOST])
		if not gs.quest_state.has("warmly_dispatch") or QuestEngine.is_done(gs, "warmly_dispatch"):
			return "The first audit must still be ahead."
		gs._collect_forage("pebble_0", HOST)
		if _open(gs) != ["first_stone"] or gs.place_stone(_cell(gs, 0), StonePieces.PAD, HOST) != "":
			return "The pebble should offer a lesson that can be done before the audit."
		var cash: int = gs.credits
		var xp: int = gs.skill_xp("building", HOST)
		gs.update_quests([HOST], false)
		gs.update_quests([HOST], false)
		return "" if gs.credits == cash + 15 and gs.skill_xp("building", HOST) == xp + 10 else "The pebble lesson should pay once.")


func _cell(gs: Farm, index: int) -> Vector3i:
	var none: Dictionary[Vector2i, int] = {}
	var no_rovers: Array[Transform3D] = []
	var found: Array[Vector3i] = []
	for x: int in range(-20, 20, 4):
		for z: int in range(-20, 20, 4):
			var cell := Vector2i(x, z)
			if StonePieces.problem(cell, StonePieces.WALL, none, no_rovers, none, gs.world_seed) == "":
				found.append(Vector3i(x, 0, z))
	return found[index]


func _sellable_fish_id(gs: Farm) -> String:
	var rows: Array[Dictionary] = Fishing.fish_items(gs, HOST)
	return "" if rows.is_empty() else rows[0]["id"]


func test_fish_card_needs_rick_and_a_sellable_fish() -> String:
	return _run(func(gs: Farm, _commands: Commands) -> String:
		GameClock.elapsed_days = 1.0
		Fishing.reel(gs, HOST, {"ok": true, "species": "tilapia", "spot": "farm_tank"}, 600)
		gs.offer_first(HOST)
		if not _open(gs).is_empty():
			return "Without Rick's errand in the books the fish card started."
		gs.quest_state["somethings_biting"] = {"done": 1}
		Fishing.take_fish(gs, HOST, _sellable_fish_id(gs))  # mounted on the wall
		gs.offer_first(HOST)
		if not _open(gs).is_empty():
			return "A mounted trophy started the fish card."
		Fishing.reel(gs, HOST, {"ok": true, "species": "pucker_dace", "spot": "pucker_lake"}, 600)
		if not _open(gs).is_empty():
			return "A fish that is let go started the fish card."
		Fishing.reel(gs, HOST, {"ok": true, "species": "tilapia", "spot": "farm_tank"}, 600)
		return "" if _open(gs) == ["first_fish"] else "A fish that can be sold should start it.")


func test_ore_and_dew_cards_need_the_means() -> String:
	var ore: String = _run(func(gs: Farm, _commands: Commands) -> String:
		gs._collect_forage("ore_0", HOST)
		if not _open(gs).is_empty():
			return "The pickaxe card started with no stone, ore or level."
		gs.add_skill_xp(HOST, "fabrication", gs.xp_for_level(6))
		gs.stone = 2
		gs.crystal_ore = 1
		gs.offer_first(HOST)
		if not _open(gs).is_empty():
			return "The pickaxe card started one stone short."
		gs.stone = 3
		gs.offer_first(HOST)
		return "" if _open(gs) == ["first_ore"] else "The pickaxe card should start once it can be made.")
	if ore != "":
		return ore
	return _run(func(gs: Farm, _commands: Commands) -> String:
		gs.tractor_job = 1
		gs._collect_forage("dew_0", HOST)
		gs.tractor_job = Farm.TRACTOR_JOB_DONE
		gs.walk_collectibles.erase("hydro_greens")
		gs.offer_first(HOST)
		if not _open(gs).is_empty():
			return "The sale card started with no greens."
		gs.walk_collectibles["hydro_greens"] = 1
		gs.offer_first(HOST)
		if _open(gs) != ["first_dew"]:
			return "The sale card should start once greens can be sold."
		return "")


func _wait_for_pickaxe(gs: Farm, stone: int, ore: int, who: String = HOST) -> void:
	gs.stone = stone
	gs.crystal_ore = ore
	gs._count_quest_action(who, "forage_ore")
	gs.add_skill_xp(who, "fabrication", gs.xp_for_level(6))


func test_a_seam_releases_the_pickaxe_lesson() -> String:
	return _run(func(gs: Farm, _commands: Commands) -> String:
		_wait_for_pickaxe(gs, 2, 1)
		HandMining.award(gs, WalkArea.get_area(MineCrawl.ID).node_in("stone_seam"), HOST)
		return "" if _open(gs) == ["first_ore"] else "The stone seam should offer the pickaxe right away.")


func test_a_boulder_releases_the_pickaxe_lesson_on_the_last_hit() -> String:
	return _run(func(gs: Farm, _commands: Commands) -> String:
		_wait_for_pickaxe(gs, 2, 1, GUEST)
		for _hit: int in Farm.BOULDER_HITS:
			if not _open(gs, GUEST).is_empty():
				return "The boulder has not broken yet."
			gs.hit_boulder(&"RockA", GUEST)
		return "" if _open(gs, GUEST) == ["first_ore"] else "The last hit should offer the guest the pickaxe right away.")


func test_ore_last_from_a_quartz_seam() -> String:
	return _run(func(gs: Farm, _commands: Commands) -> String:
		_wait_for_pickaxe(gs, 3, 0)
		HandMining.award(gs, WalkArea.get_area(MineCrawl.ID).node_in("quartz_seam"), HOST)
		return "" if _open(gs) == ["first_ore"] else "The quartz seam should offer the pickaxe right away.")


func test_ore_last_from_trade() -> String:
	return _run(func(gs: Farm, _commands: Commands) -> String:
		gs.add_skill_xp(HOST, "trading", gs.xp_for_level(99))
		gs.walk_collectibles["hydro_beans"] = 4
		_wait_for_pickaxe(gs, 3, 0)
		if gs.trade_barter("barter_beans_ore", 4, HOST) != "":
			return "Could not trade beans for ore."
		return "" if _open(gs) == ["first_ore"] else "Bartered ore should offer the pickaxe right away.")


func test_returned_stone_releases_the_pickaxe_lesson() -> String:
	return _run(func(gs: Farm, _commands: Commands) -> String:
		_wait_for_pickaxe(gs, 2, 1)
		_wait_for_pickaxe(gs, 2, 1, GUEST)
		gs.stone_pieces[Vector2i.ZERO] = StonePieces.PAD
		if gs.place_stone(Vector3i.ZERO, StonePieces.TAKE_UP, HOST) != "" or _open(gs) != ["first_ore"] or not _open(gs, GUEST).is_empty():
			return "Taking up a pad should offer the pickaxe to the host alone."
		gs.stone = 2
		gs.structures[Vector2i.ZERO] = {"kind": "fence", "rot": 0}
		if gs.remove_structure(Vector3i.ZERO, GUEST) != "" or _open(gs, GUEST) != ["first_ore"]:
			return "The fence refund should offer the guest the pickaxe right away."
		return "")


func test_a_knock_stone_releases_the_pickaxe_lesson() -> String:
	return _run(_knock.bind("stone"))


func test_ore_last_from_a_knock_stone() -> String:
	return _run(_knock.bind("crystal_ore"))


func _knock(gs: Farm, commands: Commands, good: String) -> String:
	var count: int = 3 if good == "stone" else 1
	if good == "stone":
		_wait_for_pickaxe(gs, 0, 1)
	else:
		_wait_for_pickaxe(gs, 3, 0)
	gs.walkers_node = CoopWalkers.get_script().new()
	gs.add_child(gs.walkers_node)
	gs.walkers_node.farm = gs
	commands.walkers = gs.walkers_node
	var day: int = GameClock.get_day_index()
	for slot: int in count:
		if not _open(gs).is_empty():
			return "The pickaxe lesson started before the last find."
		var at: Vector2 = KnockStones.place(gs, slot, day)
		if not at.is_finite():
			return "No knock stone at slot %d." % slot
		gs.walkers_node.stand(HOST, Vector3(at.x, 0, at.y))
		var turn: Dictionary = gs.knock_start(slot, day, MinigameSettings.Mode.OFF, HOST)
		if not turn.ok:
			return "Could not start knock stone %d." % slot
		gs._knocking[HOST].good = good
		gs._knocking[HOST].answer.item = 0 if good == "stone" else 7
		if not commands.execute(HOST, &"knock_finish", [turn.ticket, 0]).ok:
			return "Could not open knock stone %d." % slot
	if _open(gs) != ["first_ore"]:
		return "The last %s should offer the pickaxe right away." % good
	var lines: Array = gs.phone_log.filter(func(line: String) -> bool: return line.begins_with("NEW THINGS:"))
	return "" if lines.size() == 1 else "The pickaxe should have one notice."


func test_one_pebble_points_from_the_wall_to_the_pad() -> String:
	return _run(func(gs: Farm, _commands: Commands) -> String:
		gs.stone = 0
		gs._collect_forage("pebble_0", HOST)
		if gs.stone != 1 or _open(gs) != ["first_stone"]:
			return "One pebble should give one stone and the card."
		var row: Dictionary = QuestLog.of(gs, HOST).open[0]
		var words: String = QuestLog.step_text(row)
		if "1 stone" not in words or "pad" not in words or row.get("prompt") != "stone_kind" or Controls.prompt(&"stone_kind") not in words:
			return "The card needs the pad cost and switch key: " + words
		var cell: Vector3i = _cell(gs, 0)
		if gs.place_stone(cell, StonePieces.WALL, HOST) == "" or gs.place_stone(cell, StonePieces.next_kind(StonePieces.WALL), HOST) != "":
			return "One stone should build a pad after switching from the wall."
		gs.update_quests([HOST], false)
		return "" if QuestEngine.is_done(gs, "first_stone", HOST) else "The pad must finish the card.")


func test_only_a_stone_piece_finishes_the_stone_card() -> String:
	return _run(func(gs: Farm, _commands: Commands) -> String:
		gs.stone = 10
		gs._collect_forage("stone_0", HOST)
		gs.fit_lab_area("fabrication", HOST)
		gs._pay_building("lab:marker", HOST)
		gs.update_quests([HOST], false)
		if gs.action_count("place_stone_piece", HOST) != 0 or _open(gs) != ["first_stone"]:
			return "A lab area or other building finished the stone card."
		var xp: int = gs.skill_xp("building", HOST)
		if gs.place_stone(_cell(gs, 0), StonePieces.PAD, GUEST) != "":
			return "The guest's pad was refused."
		if gs.action_count("place_stone_piece", HOST) != 0 or gs.action_count("place_stone_piece", GUEST) != 1:
			return "The stone piece counted for the wrong player."
		if gs.place_stone(_cell(gs, 1), StonePieces.WALL, HOST) != "":
			return "The host's wall was refused."
		if gs.action_count("place_stone_piece", HOST) != 1 or gs.skill_xp("building", HOST) != xp + 10:
			return "A wall should count once, and pay only the building XP."
		gs.update_quests([HOST], false)
		return "" if QuestEngine.is_done(gs, "first_stone", HOST) else "A stone piece should finish the card.")


func test_brought_card_goes_through_the_same_gates() -> String:
	return _run(func(gs: Farm, _commands: Commands) -> String:
		gs.stone = 4
		gs._collect_forage("stone_0", HOST)
		var record: Dictionary = QuestEngine.travelling(gs, HOST)
		gs.player_quest_state.erase(HOST)
		gs.tractor_job = 1
		QuestEngine.take_brought(gs, HOST, record)
		if not _open(gs).is_empty() or gs.player_quest_state.get(HOST, {}).has("first_stone"):
			return "The opening errand did not hold the brought card."
		gs.tractor_job = Farm.TRACTOR_JOB_DONE
		gs.stone = 0
		QuestEngine.take_brought(gs, HOST, record)
		if not _open(gs).is_empty() or gs.player_quest_state.get(HOST, {}).has("first_stone"):
			return "A brought card that cannot be done was taken."
		gs.stone = 4
		GameClock.elapsed_days = 3.0
		gs.player_quest_state[HOST] = {"first_dew": {"done": 1, "accepted": GameClock.get_day_index(), "steps": [], "counts": {}}}
		QuestEngine.take_brought(gs, HOST, record)
		if not _open(gs).is_empty() or gs.player_quest_state[HOST].has("first_stone"):
			return "The one-a-day pace did not hold the brought card."
		gs.player_quest_state.erase(HOST)
		QuestEngine.take_brought(gs, HOST, record)
		return "" if _open(gs) == ["first_stone"] else "Refused cards must still be able to come later.")


func test_skip_while_driving_the_cart() -> String:
	return _run(func(gs: Farm, commands: Commands) -> String:
		gs.stone = 4
		gs._collect_forage("stone_0", HOST)
		CoopWalkers.driving[HOST] = true
		var why: String = commands.execute(HOST, &"skip_first", ["first_stone"])
		CoopWalkers.driving.erase(HOST)
		return "" if why == "" and _open(gs).is_empty() else "Skip was refused in the cart: " + why)


func test_notice_stays_in_the_phone_log() -> String:
	return _run(func(gs: Farm, _commands: Commands) -> String:
		gs.stone = 4
		gs._collect_forage("stone_0", HOST)
		var lines: Array = gs.phone_log.filter(func(l: String) -> bool: return l.begins_with("NEW THINGS:"))
		if lines.size() != 1 or lines[0].contains("\n") or not GameState.is_quest_or_job_notice(lines[0]):
			return "The first card's notice is not one retained line."
		return "")
