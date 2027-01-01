extends RefCounted
## Slice 331: the house on the cal lab. Decor data and every old decor id, House.problem,
## the slot cap, tiers and their gates, save/load, the guest path, fish trophies, dish
## display, one pet bed and Decorating XP anti-farm. Every GameState is freed.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ME: String = "player_1"
const OTHER: String = "player_2"


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(331331)
	gs.local_player_id = ME
	gs.set_meta(&"saved_clock", GameClock.elapsed_days)
	GameClock.elapsed_days = 0.125
	return gs


func _done(gs: GameStateScript) -> void:
	GameClock.elapsed_days = float(gs.get_meta(&"saved_clock"))
	gs.free()


func _level(gs: GameStateScript, skill: String, level: int, who: String = ME) -> void:
	var own: Dictionary = gs.player_skill_xp.get_or_add(who, {})
	own[skill] = gs.xp_for_level(level)


func test_decor_data_is_complete_and_every_existing_id_resolves() -> String:
	var problems: Array[String] = []
	var ids: Array[String] = House.piece_ids()
	if ids.size() < 40:
		problems.append("Decor needs 40+ pieces, has %d." % ids.size())
	for row: Dictionary in House.pieces():
		if not str(row.get("kind", "")) in House.KINDS:
			problems.append("%s has kind %s." % [row["id"], row.get("kind")])
		if not str(row.get("source", "")) in House.SOURCES:
			problems.append("%s has source %s." % [row["id"], row.get("source")])
		if not str(row.get("surface", "")) in ["wall", "floor"]:
			problems.append("%s has surface %s." % [row["id"], row.get("surface")])
		if int(row.get("slots", 0)) < 1 or int(row.get("slots", 0)) > 3:
			problems.append("%s has slots %s." % [row["id"], row.get("slots")])
		var size: Array = row.get("size", [])
		if size.size() != 2 or int(size[0]) < 1 or int(size[1]) < 1:
			problems.append("%s has size %s." % [row["id"], size])
	var gs: GameStateScript = _state()
	var changes: Array[bool] = []
	gs.house_changed.connect(func() -> void: changes.append(true))
	var producers: Dictionary = {}
	for recipe: Dictionary in DataManager.get_records(&"fab_recipes", "recipes"):
		if recipe.get("output_store") != "decor_found":
			continue
		var id: String = recipe["output_id"]
		if House.piece(id).get("source") != "craft" or producers.has(id):
			problems.append("Invalid or duplicate recipe output %s." % id)
		producers[id] = "craft"
		var before_change: int = changes.size()
		var refusal: String = _craft(gs, recipe)
		if refusal != "" or gs.decor_stock(id) != 1 or changes.size() != before_change + 1:
			problems.append("Fabrication did not stock and announce %s. %s" % [id, refusal])
	for area_id: String in WalkArea.ids():
		var area: WalkArea = WalkArea.get_area(area_id)
		for cache: Dictionary in area.caches:
			for id: String in cache["reward"].get("decor", []):
				var source: String = "ruin" if area_id in ColonyRuin.area_ids() else "loot"
				if House.piece(id).get("source") != source:
					problems.append("%s decor reward %s is missing or mislabeled." % [area_id, id])
				producers[id] = source
	for quest: Dictionary in QuestEngine.quests():
		var id: String = quest.get("rewards", {}).get("decor", "")
		if id == "":
			continue
		if House.piece(id).get("source") != "quest":
			problems.append("Unknown quest decor %s." % id)
		producers[id] = "quest"
	# The last shopping list gives house stock just like a quest.
	if House.piece(Forage.FRIDGE).get("price") != 0 or gs.buy_decor(Forage.FRIDGE, ME) == "":
		problems.append("The fridge door must only come from the papers.")
	producers[Forage.FRIDGE] = "quest"
	# The bench at the top of the brick tower.
	for spot: String in TowerTop.PIECES:
		producers[TowerTop.piece(spot)] = "craft"
	gs.credits = 20000
	for piece: Dictionary in House.pieces():
		var id: String = piece["id"]
		if piece["source"] == "shop":
			if int(piece["price"]) <= 0 or gs.buy_decor(id, ME) != "" or gs.decor_stock(id) != 1:
				problems.append("Shop did not stock %s." % id)
			producers[id] = "shop"
		if producers.get(id, "") != piece["source"]:
			problems.append("%s has no %s producer." % [id, piece["source"]])
	_done(gs)
	for basic: String in ["decor_shop_bunk", "decor_shop_table", "decor_shop_chair", "decor_shop_shelf", "decor_shop_lamp", "decor_shop_rug"]:
		var row: Dictionary = House.piece(basic)
		if row.is_empty() or str(row.get("source", "")) != "shop" or int(row.get("price", 0)) <= 0:
			problems.append("Basic shop piece %s is missing or unpriced." % basic)
	return "\n".join(problems)


func test_problem_cases() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	var base: Dictionary = { "tier": 0, "pieces": [], "stock": { "decor_shop_chair": 2, "decor_shop_print": 1, "decor_pet_bed": 2, "decor_shop_wardrobe": 1 }, "level": 20 }
	if House.problem("decor_nope", Vector2i.ZERO, 0, base) == "":
		problems.append("An unknown piece must be refused.")
	if House.problem("decor_shop_chair", Vector2i(99, 0), 0, base) == "":
		problems.append("Out of the room must be refused.")
	if House.problem("decor_shop_print", Vector2i(0, 1), 0, base) == "":
		problems.append("A wall piece off the wall must be refused.")
	if House.problem("decor_shop_wardrobe", Vector2i(0, 0), 0, base) != "":
		problems.append("A level 18 piece at Decorating 20 should fit.")
	var low: Dictionary = base.duplicate(true)
	low["level"] = 1
	if House.problem("decor_shop_wardrobe", Vector2i(0, 0), 0, low) == "":
		problems.append("A piece over the player's level must be refused.")
	var poor: Dictionary = base.duplicate(true)
	poor["stock"] = {}
	if House.problem("decor_shop_chair", Vector2i.ZERO, 0, poor) == "":
		problems.append("A piece not in stock must be refused.")
	if House.problem("decor_shop_chair", Vector2i.ZERO, 0, base, 1) == "":
		problems.append("The loft must be refused before it is built.")
	# Overlap and the one pet bed, against a placed state.
	var placed: Dictionary = base.duplicate(true)
	placed["pieces"] = [
		{ "piece": "decor_shop_chair", "cell": Vector2i(1, 1), "rot": 0, "floor": 0, "by": ME, "extra": {} },
		{ "piece": "decor_pet_bed", "cell": Vector2i(3, 1), "rot": 0, "floor": 0, "by": ME, "extra": {} },
	]
	if House.problem("decor_shop_chair", Vector2i(1, 1), 0, placed) == "":
		problems.append("An overlap must be refused.")
	if House.problem("decor_pet_bed", Vector2i(0, 2), 0, placed) == "":
		problems.append("A second pet bed must be refused.")
	_done(gs)
	return "\n".join(problems)


func test_slot_cap_and_multi_slot_refusal() -> String:
	for pair: Vector2i in [Vector2i(1, 6), Vector2i(2, 7), Vector2i(3, 7), Vector2i(20, 16), Vector2i(21, 16), Vector2i(99, 55)]:
		if House.slot_cap(pair.x) != pair.y:
			return "Decorating %d should allow exactly %d slots." % [pair.x, pair.y]
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	gs.credits = 1000
	for i: int in 5:
		_expect(problems, gs.buy_decor("decor_shop_chair", ME), "")
		_expect(problems, gs.place_decor("decor_shop_chair", Vector3i(i, 0, 0), 0, ME), "")
	_expect(problems, gs.buy_decor("decor_shop_table", ME), "")
	_expect(problems, gs.place_decor("decor_shop_table", Vector3i(0, 1, 0), 0, ME), "Needs 2 decor slots. 1 available.")
	_expect(problems, gs.decor_stock("decor_shop_table"), 1)
	_done(gs)
	return "\n".join(problems)


func test_place_move_remove_and_stock() -> String:
	var gs: GameStateScript = _state()
	gs.decor_found = { "decor_shop_chair": 1 }
	var problem: String = ""
	if gs.place_decor("decor_shop_chair", Vector3i(0, 0, 0), 0, ME) != "":
		problem = "A stocked chair should place."
	elif gs.decor_stock("decor_shop_chair") != 0:
		problem = "Placing must take one from stock."
	elif gs.move_decor(Vector3i(0, 0, 0), Vector3i(2, 2, 0), 1, ME) != "":
		problem = "A move should work."
	elif gs.decor_stock("decor_shop_chair") != 0:
		problem = "A move must leave stock unchanged."
	elif gs.remove_decor(Vector3i(2, 2, 0), ME) != "":
		problem = "A remove should work."
	elif gs.decor_stock("decor_shop_chair") != 1:
		problem = "Removing must return the piece to stock."
	_done(gs)
	return problem


func test_upgrades_need_gate_price_and_order() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	gs.credits = 2500
	_expect(problems, gs.upgrade_house(2, ME), "Build the earlier tier first.")
	_expect(problems, gs.credits, 2500)
	var pricing: Array[int] = [400, 750, 1200]
	for tier: int in range(1, 4):
		var building: int = [40, 50, 55][tier - 1]
		var decorating: int = [20, 30, 40][tier - 1]
		var price: int = pricing[tier - 1]
		var balance: int = gs.credits
		for levels: Vector2i in [Vector2i(building - 1, decorating), Vector2i(building, decorating - 1)]:
			_level(gs, "building", levels.x)
			_level(gs, "decorating", levels.y)
			_expect(problems, gs.upgrade_house(tier, ME), "Needs Building %d + Decorating %d." % [building, decorating])
			_expect(problems, gs.credits, balance)
			_expect(problems, gs.house_state["tier"], tier - 1)
		_level(gs, "decorating", decorating)
		gs.credits = price - 1
		_expect(problems, gs.upgrade_house(tier, ME), "That costs %d CR. You have %d CR." % [price, price - 1])
		_expect(problems, gs.credits, price - 1)
		gs.credits = balance
		_expect(problems, gs.upgrade_house(tier, ME), "")
		_expect(problems, gs.credits, balance - price)
		_expect(problems, gs.upgrade_house(tier, ME), "The house has that already.")
		_expect(problems, gs.credits, balance - price)
	_expect(problems, House.rooms(int(gs.house_state["tier"])).size(), 3)
	var saved: Dictionary = gs.farm_to_dict()
	gs.house_state = House.default_state()
	_expect(problems, gs.farm_from_dict(saved), "")
	_expect(problems, gs.house_state["tier"], 3)
	_done(gs)
	return "\n".join(problems)


func test_save_round_trip_and_old_save_default() -> String:
	var gs: GameStateScript = _state()
	var other: GameStateScript = _state()
	var problems: Array[String] = []
	gs.credits = 1000
	_expect(problems, gs.buy_decor("decor_shop_table", ME), "")
	_expect(problems, gs.place_decor("decor_shop_table", Vector3i.ZERO, 0, ME), "")
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	_expect(problems, other.farm_from_dict(data), "")
	_expect(problems, other.house_state, gs.house_state)
	data.erase("house_state")
	for id: String in ColonyRuin.DECOR_ITEMS:
		data["walk_collectibles"][id] = 2
		data["decor_found"][id] = 1
	_expect(problems, other.farm_from_dict(data), "")
	_expect(problems, other.house_state, House.default_state())
	for id: String in ColonyRuin.DECOR_ITEMS:
		_expect(problems, other.decor_stock(id), 3)
		_expect(problems, other.colony_item_count(id), 0)
	_expect(problems, other.farm_from_dict(other.farm_to_dict()), "")
	for id: String in ColonyRuin.DECOR_ITEMS:
		_expect(problems, other.decor_stock(id), 3)
	_done(other)
	_done(gs)
	return "\n".join(problems)


func test_bad_house_saves_are_refused_without_mutation() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	var chair: Dictionary = _entry("decor_shop_chair", Vector2i.ZERO)
	var bed: Dictionary = _entry("decor_pet_bed", Vector2i.ZERO)
	var bad_states: Array[Dictionary] = [
		{"tier": 0.5}, {"tier": 9}, {"tier": true},
		{"xp": {ME: 42}}, {"xp": {3: {"day": 1, "paid": []}}},
		{"xp": {ME: {"day": 1.5, "paid": []}}}, {"xp": {ME: {"day": 0, "paid": []}}},
		{"xp": {ME: {"day": 1, "paid": "decor_place_furniture"}}},
		{"xp": {ME: {"day": 1, "paid": [4]}}},
		{"xp": {ME: {"day": 1, "paid": ["craft_stone_pickaxe"]}}},
		{"xp": {ME: {"day": 1, "paid": ["decor_place_furniture", "decor_place_furniture"]}}},
		{"pieces": [chair, _entry("decor_shop_chair", Vector2i.ZERO)]},
		{"pieces": [bed, _entry("decor_pet_bed_deluxe", Vector2i(3, 1))]},
		{"pieces": [_entry("decor_shop_chair", Vector2i.ZERO, 4)]},
		{"pieces": [_entry("decor_shop_chair", Vector2i.ZERO, 0, 1)]},
		{"pieces": [_entry("decor_shop_chair", Vector2i.ZERO, 0, 0, {"dish": "reed_porridge"})]},
		{"pieces": [_entry("decor_dish_stand", Vector2i.ZERO, 0, 0, {"dish": "bogus"})]},
		{"pieces": [_entry("decor_trophy_mount", Vector2i.ZERO, 0, 0,
			{"fish_id": "f1", "species": "gilded_koi", "length_cm": 80.0, "weight_kg": NAN, "stars": 5})]},
		{"pieces": [_entry("decor_trophy_mount", Vector2i.ZERO, 0, 0,
			{"fish_id": "f1", "species": "gilded_koi", "length_cm": 80.0, "weight_kg": 1.8, "stars": 11})]},
		{"pieces": [_entry("decor_trophy_mount", Vector2i.ZERO, 0, 0, {})]},
	]
	var saved: Dictionary = gs.farm_to_dict()
	for fields: Dictionary in bad_states:
		var state: Dictionary = House.default_state()
		state.merge(fields, true)
		saved["house_state"] = state
		if gs.farm_from_dict(saved) == "" or gs.house_state != House.default_state():
			problems.append("Accepted or applied malformed house state %s." % [state])
	_done(gs)
	return "\n".join(problems)


func _entry(id: String, cell: Vector2i, rot: int = 0, floor_idx: int = 0, extra: Dictionary = {}) -> Dictionary:
	return {"piece": id, "cell": cell, "rot": rot, "floor": floor_idx, "by": ME, "extra": extra}


func test_trophy_takes_the_fish_and_dish_displays() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	_level(gs, "decorating", 50)
	_expect(problems, _craft(gs, DataManager.get_record(&"fab_recipes", &"decor_trophy_plaque", "recipes")), "")
	_expect(problems, _craft(gs, DataManager.get_record(&"fab_recipes", &"decor_dish_cabinet", "recipes")), "")
	gs.dishes_held = {ME: {"reed_porridge": 1}}
	var fish_id: String = _catch(gs, "gilded_koi")
	var held: Array[Dictionary] = Fishing.fish_items(gs, ME)
	var signals_seen: Array[String] = []
	gs.dish_displayed.connect(func(id: String) -> void: signals_seen.append(id))
	_expect(problems, gs.mount_trophy(fish_id, "decor_trophy_plaque", Vector3i(0, 1, 0), 0, ME), "Wall pieces hang on the back wall.")
	_expect(problems, Fishing.fish_items(gs, ME), held)
	_expect(problems, gs.decor_stock("decor_trophy_plaque"), 1)
	_expect(problems, gs.mount_trophy(fish_id, "decor_trophy_plaque", Vector3i.ZERO, 0, ME), "")
	_expect(problems, Fishing.fish_items(gs, ME), [])
	_expect(problems, gs.decor_stock("decor_trophy_plaque"), 0)
	if not held.is_empty() and not gs.house_state["pieces"].is_empty():
		var payload: Dictionary = gs.house_state["pieces"][0]["extra"]
		for key: String in ["species", "length_cm", "weight_kg", "stars"]:
			_expect(problems, payload[key], held[0][key])
	_expect(problems, gs.display_dish_at("reed_porridge", "decor_dish_cabinet", Vector3i.ZERO, 0, ME), "Something is already there.")
	_expect(problems, signals_seen, [])
	_expect(problems, gs.dishes_held, {ME: {"reed_porridge": 1}})
	_expect(problems, gs.decor_stock("decor_dish_cabinet"), 1)
	_expect(problems, gs.display_dish_at("reed_porridge", "decor_dish_cabinet", Vector3i(3, 2, 0), 0, ME), "")
	_expect(problems, gs.display_dish_at("turnip_soup", "decor_dish_cabinet", Vector3i(3, 3, 0), 0, ME), "You hold no Turnip Soup.")
	_expect(problems, signals_seen, ["reed_porridge"])
	_expect(problems, gs.dishes_held, {ME: {"reed_porridge": 1}})
	_expect(problems, gs.decor_stock("decor_dish_cabinet"), 0)
	_expect(problems, House.saved_problem(gs.house_state), "")
	_expect(problems, gs.remove_decor(Vector3i.ZERO, ME), "")
	_expect(problems, Fishing.fish_items(gs, ME), held)
	_expect(problems, gs.mount_trophy(fish_id, "decor_trophy_plaque", Vector3i.ZERO, 0, ME), "")
	_expect(problems, Fishing.fish_items(gs, ME), [])
	_expect(problems, gs.remove_decor(Vector3i.ZERO, ME), "")
	_expect(problems, gs.remove_decor(Vector3i(3, 2, 0), ME), "")
	_expect(problems, gs.decor_found, {"decor_trophy_plaque": 1, "decor_dish_cabinet": 1})
	_expect(problems, Fishing.fish_items(gs, ME), held)
	_done(gs)
	return "\n".join(problems)


func test_one_pet_bed_at_the_real_level_gate() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	gs.credits = 120
	for i: int in 2:
		_expect(problems, gs.buy_decor("decor_pet_bed", ME), "")
	for level: int in [1, 4]:
		_level(gs, "decorating", level)
		_expect(problems, gs.place_decor("decor_pet_bed", Vector3i.ZERO, 0, ME), "Needs Decorating 5.")
		_expect(problems, gs.decor_stock("decor_pet_bed"), 2)
		_expect(problems, gs.pet_bed_placed(), false)
	_level(gs, "decorating", 5)
	_expect(problems, gs.place_decor("decor_pet_bed", Vector3i.ZERO, 0, ME), "")
	_expect(problems, gs.pet_bed_placed(), true)
	_expect(problems, gs.place_decor("decor_pet_bed", Vector3i(3, 0, 0), 0, ME), "The house has one pet bed already.")
	_expect(problems, gs.decor_stock("decor_pet_bed"), 1)
	_done(gs)
	return "\n".join(problems)


func test_xp_anti_farm() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	gs.credits = 2000
	for id: String in ["decor_shop_chair", "decor_shop_table", "decor_shop_bunk"]:
		_expect(problems, gs.buy_decor(id, ME), "")
	_expect(problems, gs.place_decor("decor_shop_chair", Vector3i.ZERO, 0, ME), "")
	_expect(problems, gs.skill_xp("decorating", ME), 25)
	_expect(problems, gs.house_state["xp"][ME], {"day": 1, "paid": ["decor_place_furniture"]})
	_expect(problems, gs.move_decor(Vector3i.ZERO, Vector3i(1, 0, 0), 0, ME), "")
	_expect(problems, gs.remove_decor(Vector3i(1, 0, 0), ME), "")
	_expect(problems, gs.place_decor("decor_shop_table", Vector3i.ZERO, 0, ME), "")
	_expect(problems, gs.skill_xp("decorating", ME), 25)
	_expect(problems, gs.place_decor("decor_shop_bunk", Vector3i(3, 0, 0), 0, OTHER), "")
	_expect(problems, gs.skill_xp("decorating", OTHER), 25)
	_expect(problems, gs.house_state["xp"][OTHER], gs.house_state["xp"][ME])
	var copy: GameStateScript = _state()
	_expect(problems, copy.farm_from_dict(gs.farm_to_dict()), "")
	_expect(problems, copy.place_decor("decor_shop_chair", Vector3i(5, 3, 0), 0, ME), "")
	_expect(problems, copy.skill_xp("decorating", ME), 25)
	GameClock.elapsed_days += 1.0
	_expect(problems, copy.remove_decor(Vector3i(5, 3, 0), ME), "")
	_expect(problems, copy.place_decor("decor_shop_chair", Vector3i(5, 3, 0), 0, ME), "")
	_expect(problems, copy.skill_xp("decorating", ME), 50)
	_expect(problems, copy.skill_xp("decorating", OTHER), 25)
	_expect(problems, copy.house_state["xp"][ME], {"day": 2, "paid": ["decor_place_furniture"]})
	_done(copy)
	_done(gs)
	return "\n".join(problems)


func test_xp_gates_use_the_pre_placement_level() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	gs.credits = 1000
	_level(gs, "decorating", 14)
	gs.player_skill_xp[ME]["decorating"] = gs.xp_for_level(15) - 1
	_expect(problems, gs.buy_decor("decor_shop_chair", ME), "")
	_expect(problems, gs.buy_decor("decor_shop_table", ME), "")
	_expect(problems, gs.place_decor("decor_shop_chair", Vector3i.ZERO, 0, ME), "")
	_expect(problems, gs.house_state["xp"][ME]["paid"], ["decor_place_furniture"])
	_expect(problems, gs.skill_level("decorating", ME), 15)
	_expect(problems, gs.place_decor("decor_shop_table", Vector3i(2, 0, 0), 0, ME), "")
	_expect(problems, gs.house_state["xp"][ME]["paid"], ["decor_place_furniture", "decor_place_shop"])
	_expect(problems, gs.skill_xp("decorating", ME), gs.xp_for_level(15) - 1 + 25 + 85)
	_done(gs)
	return "\n".join(problems)


func test_training_table_has_no_gaps_and_sources_match_xp_data() -> String:
	var problems: Array[String] = []
	_expect(problems, GameState.training_gaps("decorating"), [])
	_expect(problems, House.training().size(), 29)
	var last: int = 0
	for row: Dictionary in House.training():
		var source: Dictionary = DataManager.get_record(&"skills", StringName(row["source"]), "xp_sources")
		if source.get("skill") != "decorating" or int(source.get("xp", 0)) != int(row["xp"]):
			problems.append("Training source %s differs from its XP record." % row["source"])
		if int(row["min_level"]) <= last or int(row["min_level"]) - last > 5:
			problems.append("Training levels must rise every 1–5 levels at %s." % row["source"])
		last = int(row["min_level"])
	return "\n".join(problems)


func test_shop_buy_and_quest_decor_rewards() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	gs.credits = 1000
	_expect(problems, gs.buy_decor("decor_shop_bunk", ME), "")
	_expect(problems, gs.decor_stock("decor_shop_bunk"), 1)
	_expect(problems, gs.credits, 880)
	_expect(problems, gs.buy_decor("decor_basalt_vase", ME), "That is not sold in the house shop.")
	var changes: Array[bool] = []
	gs.house_changed.connect(func() -> void: changes.append(true))
	_expect(problems, _complete_quest(gs), "")
	_expect(problems, gs.decor_stock("decor_quest_case"), 1)
	_expect(problems, QuestEngine.is_done(gs, "a_small_companion", ME), true)
	gs.update_quests([ME], false)
	_expect(problems, gs.decor_stock("decor_quest_case"), 1)
	_expect(problems, changes.size(), 1)
	_done(gs)
	return "\n".join(problems)


func test_legacy_and_duplicate_trophies_do_not_create_fish() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	var id: String = _catch(gs, "tilapia", OTHER)
	var before: Dictionary = gs.fish_bags.duplicate(true)
	var extra: Dictionary = {"species": "tilapia", "length_cm": 30.0, "weight_kg": 1.0, "stars": 2}
	var saved: Dictionary = gs.farm_to_dict()
	saved["house_state"]["pieces"] = [_entry("decor_trophy_mount", Vector2i.ZERO, 0, 0, extra)]
	_expect(problems, gs.farm_from_dict(saved), "")
	_expect(problems, gs.remove_decor(Vector3i.ZERO, ME), "")
	for bad_id: String in [id, "f0", "x1", "f1x"]:
		extra["fish_id"] = bad_id
		gs.house_state["pieces"].append(_entry("decor_trophy_mount", Vector2i.ZERO, 0, 0, extra))
		_expect(problems, gs.remove_decor(Vector3i.ZERO, ME), "")
	_expect(problems, gs.fish_bags, before)
	_done(gs)
	return "\n".join(problems)


func test_a_forgotten_guests_trophy_goes_to_the_host() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	gs.guest_ids["visitor"] = OTHER
	_level(gs, "decorating", 20, OTHER)
	gs.decor_found["decor_trophy_mount"] = 1
	var fish_id := _catch(gs, "tilapia", OTHER)
	_expect(problems, gs.mount_trophy(fish_id, "decor_trophy_mount", Vector3i.ZERO, 0, OTHER), "")
	_expect(problems, gs.remove_decor(Vector3i.ZERO, ME), "")
	_expect(problems, Fishing.basket_count(gs, OTHER), 1)
	_expect(problems, gs.mount_trophy(fish_id, "decor_trophy_mount", Vector3i.ZERO, 0, OTHER), "")
	gs._forget_a_guest([ME])
	_expect(problems, gs.guest_ids.is_empty(), true)
	_expect(problems, gs.remove_decor(Vector3i.ZERO, ME), "")
	_expect(problems, gs.fish_bags.has(OTHER), false)
	_expect(problems, Fishing.take_fish(gs, ME, fish_id).get("species"), "tilapia")
	_done(gs)
	return "\n".join(problems)


func test_full_bag_takes_trophy_back() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	_level(gs, "decorating", 20)
	gs.credits = 200
	var fish_id: String = _catch(gs, "tilapia")
	_expect(problems, gs.buy_decor("decor_trophy_mount", ME), "")
	_expect(problems, gs.mount_trophy(fish_id, "decor_trophy_mount", Vector3i.ZERO, 0, ME), "")
	for i: int in 40:
		_catch(gs, "tilapia")
	var before: Dictionary = gs.fish_bags.duplicate(true)
	_expect(problems, gs.remove_decor(Vector3i.ZERO, OTHER), "")
	_expect(problems, Fishing.basket_count(gs, ME), 41)
	_expect(problems, Fishing.take_fish(gs, ME, fish_id).get("species"), "tilapia")
	_expect(problems, gs.fish_bags, before)
	_expect(problems, gs.decor_stock("decor_trophy_mount"), 1)
	_done(gs)
	return "\n".join(problems)


func test_moving_decor_skips_level_and_slot_checks() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	_level(gs, "decorating", 18)
	gs.credits = 5000
	_expect(problems, gs.buy_decor("decor_shop_wardrobe", ME), "")
	_expect(problems, gs.place_decor("decor_shop_wardrobe", Vector3i(0, 0, 0), 0, ME), "")
	for i: int in 6:
		_expect(problems, gs.buy_decor("decor_shop_chair", ME), "")
		_expect(problems, gs.place_decor("decor_shop_chair", Vector3i(i, 1, 0), 0, ME), "")
	_level(gs, "decorating", 1)
	var before: Dictionary = gs.house_state.duplicate(true)
	for dest: Vector3i in [Vector3i(0, 1, 0), Vector3i(5, 0, 0), Vector3i(0, 0, 1)]:
		if gs.move_decor(Vector3i.ZERO, dest, 0, ME) == "":
			problems.append("Invalid move accepted at %s." % dest)
		_expect(problems, gs.house_state, before)
	_expect(problems, gs.move_decor(Vector3i(0, 1, 0), Vector3i(0, 2, 0), 0, ME), "")
	_expect(problems, gs.move_decor(Vector3i(0, 0, 0), Vector3i(2, 2, 0), 1, ME), "")
	_expect(problems, gs.decor_stock("decor_shop_wardrobe"), 0)
	if not gs.house_state["pieces"].is_empty():
		_expect(problems, gs.house_state["pieces"][0]["cell"], Vector2i(2, 2))
		_expect(problems, gs.house_state["pieces"][0]["rot"], 1)
	_expect(problems, gs.buy_decor("decor_shop_wardrobe", ME), "")
	var refused: String = gs.place_decor("decor_shop_wardrobe", Vector3i(4, 2, 0), 0, ME)
	if not refused.contains("Decorating"):
		problems.append("Placing must still check the decorating level, got '%s'." % refused)
	_done(gs)
	return "\n".join(problems)


func test_rotated_wall_piece_stays_on_the_wall() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	for rot: int in 4:
		var size: Vector2i = Vector2i(1, 2) if rot % 2 == 1 else Vector2i(2, 1)
		_expect(problems, House.footprint("decor_shop_curtain", rot), size)
	_expect(problems, House.footprint("decor_shop_wardrobe", 1), Vector2i(1, 2))
	_level(gs, "decorating", 20)
	gs.credits = 500
	_expect(problems, gs.buy_decor("decor_shop_curtain", ME), "")
	_expect(problems, gs.place_decor("decor_shop_curtain", Vector3i(0, 0, 0), 1, ME), "")
	_expect(problems, gs.house_state["pieces"][0]["rot"], 0)
	_expect(problems, gs.buy_decor("decor_shop_chair", ME), "")
	_expect(problems, gs.place_decor("decor_shop_chair", Vector3i(0, 1, 0), 0, ME), "")
	_expect(problems, gs.buy_decor("decor_shop_chair", ME), "")
	_expect(problems, gs.place_decor("decor_shop_chair", Vector3i(1, 0, 0), 0, ME), "Something is already there.")
	_expect(problems, gs.move_decor(Vector3i(0, 0, 0), Vector3i(2, 0, 0), 3, ME), "")
	_expect(problems, gs.house_state["pieces"][0]["rot"], 0)
	_expect(problems, gs.house_state["pieces"][0]["cell"], Vector2i(2, 0))
	_expect(problems, gs.buy_decor("decor_shop_chair", ME), "")
	_expect(problems, gs.place_decor("decor_shop_chair", Vector3i(2, 1, 0), 0, ME), "")
	_expect(problems, gs.buy_decor("decor_shop_chair", ME), "")
	_expect(problems, gs.place_decor("decor_shop_chair", Vector3i(3, 0, 0), 0, ME), "Something is already there.")
	var old: Dictionary = gs.house_state.duplicate(true)
	old["pieces"][0]["rot"] = 3
	_expect(problems, House.clean(old)["pieces"][0]["rot"], 3)
	_done(gs)
	return "\n".join(problems)


func test_old_wall_rotation_saves_keep_their_cells() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	var saved: Dictionary = gs.farm_to_dict()
	var curtain: Dictionary = _entry("decor_shop_curtain", Vector2i(5, 0), 1)
	saved["house_state"] = {"tier": 0, "pieces": [curtain], "xp": {}}
	_expect(problems, gs.farm_from_dict(saved), "")
	var loaded: Dictionary = gs.house_state["pieces"][0]
	_expect(problems, loaded["cell"], curtain["cell"])
	_expect(problems, loaded["rot"], curtain["rot"])
	_expect(problems, House.footprint(str(loaded["piece"]), int(loaded["rot"])), Vector2i(1, 2))
	var beside: Dictionary = _entry("decor_shop_curtain", Vector2i.ZERO, 1)
	var chair: Dictionary = _entry("decor_shop_chair", Vector2i(1, 0))
	saved["house_state"] = {"tier": 0, "pieces": [beside, chair], "xp": {}}
	_expect(problems, gs.farm_from_dict(saved), "")
	_expect(problems, gs.house_state["pieces"][0]["rot"], 1)
	_expect(problems, gs.house_state["pieces"][0]["cell"], Vector2i.ZERO)
	_expect(problems, gs.house_state["pieces"][1]["cell"], Vector2i(1, 0))
	_done(gs)
	return "\n".join(problems)


func test_unknown_decor_in_an_old_save_is_skipped() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	var saved: Dictionary = gs.farm_to_dict()
	var chair: Dictionary = _entry("decor_shop_chair", Vector2i(2, 1))
	var table: Dictionary = _entry("decor_shop_table", Vector2i.ZERO)
	var unknown: Dictionary = _entry("decor_from_an_old_catalog", Vector2i(2, 1))
	saved["house_state"] = {"tier": 0, "pieces": [table, unknown, chair]}
	saved["decor_found"] = {unknown["piece"]: 2, chair["piece"]: 1}
	saved["house_state"]["xp"] = {ME: {"day": 1, "paid": [unknown["piece"], "decor_place_shop"]}}
	# Keep the expected unknown-id warning out of the clean test log.
	var printing: bool = Engine.print_error_messages
	Engine.print_error_messages = false
	var loaded: String = gs.farm_from_dict(saved)
	var was_guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	var bytes: PackedByteArray = SaveGame.to_bytes({"clock": FarmSync.clock(gs), "farm": saved})
	_expect(problems, FarmSync.update(bytes, gs), "")
	FarmCommands.guest = was_guest
	Engine.print_error_messages = printing
	_expect(problems, loaded, "")
	_expect(problems, gs.house_state["pieces"], [table, chair])
	_expect(problems, gs.house_state["xp"], {ME: {"day": 1, "paid": ["decor_place_shop"]}})
	_expect(problems, gs.decor_found, {"decor_shop_chair": 1})
	_done(gs)
	return "\n".join(problems)


func test_all_floors_reward_needs_more_than_one_floor() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	_level(gs, "decorating", 90)
	gs.decor_found["decor_shop_chair"] = 4
	for tier: int in 3:
		_expect(problems, House.rooms(tier).size(), [1, 1, 2][tier])
		gs.house_state["tier"] = tier
		_expect(problems, gs.place_decor("decor_shop_chair", Vector3i(tier, 0, 0), 0, ME), "")
		if "decor_all_floors" in gs.house_state["xp"][ME]["paid"]:
			problems.append("Tier %d paid decor_all_floors with only one decorated floor." % tier)
	_expect(problems, gs.place_decor("decor_shop_chair", Vector3i(0, 0, 1), 0, ME), "")
	_expect(problems, "decor_all_floors" in gs.house_state["xp"][ME]["paid"], true)
	_done(gs)
	return "\n".join(problems)


func _expect(problems: Array[String], actual: Variant, wanted: Variant) -> void:
	if actual != wanted:
		problems.append("Expected %s, got %s." % [str(wanted), str(actual)])


func _craft(gs: GameStateScript, recipe: Dictionary) -> String:
	if recipe.is_empty():
		return "Missing decor recipe."
	_level(gs, "fabrication", int(recipe["min_level"]))
	for id: String in recipe["inputs"]:
		var amount: int = int(recipe["inputs"][id])
		if id.begins_with(FabRules.COLLECTIBLE_INPUT):
			gs.walk_collectibles[id.trim_prefix(FabRules.COLLECTIBLE_INPUT)] = amount
		else:
			gs.set(id, amount)
	var before: int = gs.skill_xp("fabrication", ME)
	var result: String = gs.fab_craft(recipe["id"], ME)
	var source: Dictionary = DataManager.get_record(&"skills", recipe["source"], "xp_sources")
	if result == "" and (source.get("skill") != "fabrication" or gs.skill_xp("fabrication", ME) != before + int(source["xp"])):
		return "%s did not pay its Fabrication source." % recipe["id"]
	return result


func _catch(gs: GameStateScript, species: String, who: String = ME) -> String:
	_level(gs, "fishing", 99, who)
	var rng := RandomNumberGenerator.new()
	rng.seed = 331
	var result: Dictionary = Fishing.reel(gs, who, {"ok": true, "species": species, "spot": "farm_tank"}, 1000, rng)
	return "f%d" % gs.fish_next_id if result.get("ok", false) else ""


func _complete_quest(gs: GameStateScript) -> String:
	_level(gs, "taming", 2)
	QuestEngine.update(gs, [ME], true, {}, ["a_small_companion"])
	gs.feed_bin["corn"] = 1
	var answer: String = gs.feed_animals("dome_hen", ME)
	if answer != "":
		return answer
	gs.update_quests([ME], false)
	return "" if QuestEngine.is_done(gs, "a_small_companion", ME) else "The companion quest did not complete."
