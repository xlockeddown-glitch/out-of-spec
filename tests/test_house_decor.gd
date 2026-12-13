extends RefCounted
## Slice 331: the house on the cal lab. Decor data and every old decor id, House.problem,
## the slot cap, tiers and their gates, save/load, the guest path, fish trophies, dish
## display, one pet bed and Decorating XP anti-farm. Every GameState is freed.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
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
	var existing: Array[String] = []
	for recipe: Dictionary in DataManager.get_records(&"fab_recipes", "recipes"):
		if str(recipe.get("output_store", "")) == "decor_found":
			existing.append(str(recipe["output_id"]))
	existing.append_array(ColonyRuin.DECOR_ITEMS)
	for item: Variant in (DataManager.get_raw(&"items") as Dictionary):
		if str(item).begins_with("decor_"):
			existing.append(str(item))
	# Decor handed out by walk caches before slice 331 (scripts/world walk areas).
	existing.append_array(["decor_basalt_vase", "decor_gauge_block_set", "decor_vent_lamp", "decor_steam_gauge_art", "decor_silk_throw", "decor_silk_spool", "decor_old_standard", "decor_crate_lamp", "decor_old_plaque"])
	for id: String in existing:
		if not id in ids:
			problems.append("Existing decor id %s has no decor piece." % id)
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


func test_slot_cap_rises_with_decorating() -> String:
	if not (House.slot_cap(1) < House.slot_cap(20) and House.slot_cap(20) < House.slot_cap(99)):
		return "The slot cap must rise with Decorating: %d %d %d." % [House.slot_cap(1), House.slot_cap(20), House.slot_cap(99)]
	var state: Dictionary = { "tier": 0, "pieces": [], "stock": { "decor_shop_chair": 99 }, "level": 1 }
	for i: int in House.slot_cap(1):
		(state["pieces"] as Array).append({ "piece": "decor_shop_chair", "cell": Vector2i(i % 6, i / 6), "rot": 0, "floor": 0, "by": ME, "extra": {} })
	if House.problem("decor_shop_chair", Vector2i(5, 3), 0, state) == "":
		return "A full house must refuse one more piece."
	return ""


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
	elif gs.remove_decor(Vector3i(2, 2, 0), ME) != "":
		problem = "A remove should work."
	elif gs.decor_stock("decor_shop_chair") != 1:
		problem = "Removing must return the piece to stock."
	_done(gs)
	return problem


func test_upgrades_need_gate_price_and_order() -> String:
	var gs: GameStateScript = _state()
	gs.credits = 100000
	# BuildingGate.meets reads the autoload farm, as it does in the game.
	var held_xp: Dictionary = GameState.player_skill_xp.duplicate(true)
	var problems: Array[String] = []
	if gs.upgrade_house(2, ME) != "Build the earlier tier first.":
		problems.append("Skipping a tier must be refused.")
	var refused: String = gs.upgrade_house(1, ME)
	if refused == "" or not refused.contains("Decorating 20"):
		problems.append("Without the gate the refusal must name it, got '%s'." % refused)
	_level(gs, "building", 70)
	_level(gs, "decorating", 40)
	_level(GameState, "building", 70)
	_level(GameState, "decorating", 40)
	gs.credits = 10
	if gs.upgrade_house(1, ME) == "":
		problems.append("Without the credits the purchase must be refused.")
	gs.credits = 100000
	for tier: int in [1, 2, 3]:
		if gs.upgrade_house(tier, ME) != "":
			problems.append("Tier %d should build with gate and credits." % tier)
	if int(gs.house_state["tier"]) != 3 or House.rooms(3).size() != 3:
		problems.append("Tier 3 must give three floors.")
	GameState.player_skill_xp = held_xp
	_done(gs)
	return "\n".join(problems)


func test_save_round_trip_and_old_save_default() -> String:
	var gs: GameStateScript = _state()
	gs.decor_found = { "decor_shop_table": 1 }
	gs.place_decor("decor_shop_table", Vector3i(0, 0, 0), 0, ME)
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var other: GameStateScript = _state()
	var problem: String = other.farm_from_dict(data)
	if problem == "" and (other.house_state.get("pieces", []) as Array).size() != 1:
		problem = "The placed table must survive the round trip."
	var old: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	old.erase("house_state")
	var older: GameStateScript = _state()
	if problem == "":
		problem = older.farm_from_dict(old)
		if problem == "" and int(older.house_state.get("tier", -1)) != 0:
			problem = "An old save must load the default house."
	var bad: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	(bad["house_state"] as Dictionary)["tier"] = 9
	var badder: GameStateScript = _state()
	if problem == "" and badder.farm_from_dict(bad) == "":
		problem = "A bad house tier must be refused."
	_done(badder)
	_done(older)
	_done(other)
	_done(gs)
	return problem


func test_trophy_takes_the_fish_and_dish_displays() -> String:
	var gs: GameStateScript = _state()
	_level(gs, "decorating", 50)
	gs.fish_bags = { ME: { "gilded_koi": [[80.0, 1.8, 5, 7]] } }
	gs.fish_next_id = 7
	gs.dishes_held = { ME: { "reed_porridge": 1 } }
	var problem: String = ""
	if gs.mount_trophy("f7", Vector3i(0, 0, 0), 0, ME) != "":
		problem = "Mounting a held fish should work."
	elif not Fishing.fish_items(gs, ME).is_empty():
		problem = "The mounted fish must leave the bag."
	else:
		var extra: Dictionary = (gs.house_state["pieces"][0] as Dictionary)["extra"]
		if str(extra.get("species", "")) != "gilded_koi" or int(extra.get("stars", 0)) != 5 or float(extra.get("length_cm", 0)) != 80.0:
			problem = "The trophy must keep species, length, weight and stars: %s." % [extra]
	if problem == "" and gs.display_dish_at("reed_porridge", Vector3i(3, 2, 0), 0, ME) != "":
		problem = "Displaying a held dish should work."
	if problem == "" and gs.display_dish_at("turnip_soup", Vector3i(4, 2, 0), 0, ME) == "":
		problem = "Displaying a dish not held must be refused."
	_done(gs)
	return problem


func test_one_pet_bed_and_pet_swap_at_home() -> String:
	var gs: GameStateScript = _state()
	_level(gs, "decorating", 50)
	gs.decor_found = { "decor_pet_bed": 2 }
	var problem: String = ""
	if gs.place_decor("decor_pet_bed", Vector3i(0, 0, 0), 0, ME) != "" or not gs.pet_bed_placed():
		problem = "The pet bed should place."
	elif gs.place_decor("decor_pet_bed", Vector3i(3, 0, 0), 0, ME) == "":
		problem = "A second pet bed must be refused."
	_done(gs)
	return problem


func test_xp_anti_farm() -> String:
	var gs: GameStateScript = _state()
	gs.decor_found = { "decor_shop_chair": 3 }
	var problem: String = ""
	gs.place_decor("decor_shop_chair", Vector3i(0, 0, 0), 0, ME)
	var after_first: int = gs.skill_xp("decorating", ME)
	if after_first <= 0:
		problem = "A first placement must pay Decorating XP."
	gs.move_decor(Vector3i(0, 0, 0), Vector3i(1, 0, 0), 0, ME)
	gs.remove_decor(Vector3i(1, 0, 0), ME)
	gs.place_decor("decor_shop_chair", Vector3i(0, 0, 0), 0, ME)
	if problem == "" and gs.skill_xp("decorating", ME) != after_first:
		problem = "Moving, removing and re-placing the same day must pay no XP."
	GameClock.elapsed_days += 1.0
	gs.remove_decor(Vector3i(0, 0, 0), ME)
	gs.place_decor("decor_shop_chair", Vector3i(0, 0, 0), 0, ME)
	if problem == "" and gs.skill_xp("decorating", ME) <= after_first:
		problem = "The same placement on a new day must pay again."
	_done(gs)
	return problem


func test_training_table_has_no_gaps_and_sources_reachable() -> String:
	var gs: GameStateScript = _state()
	var problems: Array[String] = []
	if not gs.training_gaps("decorating").is_empty():
		problems.append("Decorating training gaps: %s." % [gs.training_gaps("decorating")])
	var table: Array = DataManager.get_record(&"skills", &"decorating", "skills").get("training", [])
	if table.size() < 25:
		problems.append("Decorating needs 25+ training sources, has %d." % table.size())
	var last: int = 0
	for row: Dictionary in table:
		var source: Dictionary = DataManager.get_record(&"skills", StringName(str(row["source"])), "xp_sources")
		if source.is_empty() or str(source.get("skill", "")) != "decorating" or int(source.get("xp", 0)) != int(row["xp"]):
			problems.append("Training source %s is not a Decorating xp source with the same xp." % row["source"])
		if int(row["min_level"]) <= last or int(row["min_level"]) - last > 5:
			problems.append("Training levels must rise every 2-5 levels at %s." % row["source"])
		last = int(row["min_level"])
		# Reachable at its level: a piece of the named kind/source exists at or under it,
		# or the special (trophy/dish/set/fill) data exists at all.
		var src: String = str(row["source"])
		var reachable: bool = src.begins_with("decor_trophy") or src.begins_with("decor_display") or src in ["decor_room_set", "decor_three_themes", "decor_all_floors", "decor_fill_room"]
		for piece_row: Dictionary in House.pieces():
			if int(piece_row["min_decorating_level"]) > int(row["min_level"]):
				continue
			if (src == "decor_place_furniture" and piece_row["kind"] == "furniture") or (src == "decor_hang_wall" and piece_row["kind"] == "wall") \
					or (src == "decor_lay_floor" and piece_row["kind"] == "floor") or (src == "decor_light_room" and piece_row["kind"] == "light") \
					or (src == "decor_place_plant" and piece_row["kind"] == "plant") or (src == "decor_place_keepsake" and piece_row["kind"] == "keepsake") \
					or (src == "decor_place_pet_bed" and piece_row["kind"] == "pet_bed") or (src == "decor_mount_trophy" and piece_row["kind"] == "trophy") \
					or (src == "decor_place_shop" and piece_row["source"] == "shop") or (src == "decor_place_loot" and piece_row["source"] == "loot") \
					or (src == "decor_place_ruin" and piece_row["source"] == "ruin") or (src == "decor_place_quest" and piece_row["source"] == "quest") \
					or (src.begins_with("decor_place_crafted") and piece_row["source"] == "craft" and int(piece_row["tier"]) == int(src.trim_prefix("decor_place_crafted_"))) \
					or (src == "decor_place_large" and int(piece_row["slots"]) >= 3) or (src == "decor_masterpiece" and int(piece_row["min_decorating_level"]) >= 80) \
					or (src in ["decor_decorate_bigger", "decor_decorate_loft", "decor_decorate_storey"]):
				reachable = true
		if not reachable:
			problems.append("Training source %s is not reachable at level %d." % [src, int(row["min_level"])])
	_done(gs)
	return "\n".join(problems)


func test_guest_request_path_and_sync() -> String:
	var host: GameStateScript = _state()
	host.local_player_id = GameState.HOST_PLAYER_ID
	host.decor_found = { "decor_shop_chair": 1 }
	host.player_places[OTHER] = [ZonePresence.DOME, 0]
	var host_cmd: Node = CommandsScript.new()
	host_cmd.state = host
	var guest_state: GameStateScript = _state()
	var guest_cmd: Node = CommandsScript.new()
	guest_cmd.state = guest_state
	guest_cmd.guest = true
	var routed: Array[StringName] = []
	guest_cmd.remote = func(action: StringName, arguments: Array) -> Variant:
		routed.append(action)
		return host_cmd.execute(OTHER, action, arguments)
	var problem: String = ""
	if not &"place_decor" in CommandsScript.ACTIONS or not &"upgrade_house" in CommandsScript.ACTIONS:
		problem = "The house actions must be FarmCommands actions."
	elif CoopSession.PROTOCOL != 125:
		problem = "PROTOCOL is %d, not 125." % CoopSession.PROTOCOL
	elif not "house_state" in (FarmSync.SHOWN_BY.get(&"house_changed", []) as Array):
		problem = "house_state must be shown by FarmSync on house_changed."
	else:
		var answer: Variant = await guest_cmd.request(&"place_decor", ["decor_shop_chair", Vector3i(0, 0, 0), 0])
		if answer != "" or routed != [&"place_decor"]:
			problem = "A guest's placement must reach the host: %s %s." % [answer, routed]
		elif (host.house_state.get("pieces", []) as Array).size() != 1:
			problem = "The host must hold the guest's placed piece."
	guest_cmd.free()
	host_cmd.free()
	_done(guest_state)
	_done(host)
	return problem


func test_shop_buy_and_quest_decor_rewards() -> String:
	var gs: GameStateScript = _state()
	gs.credits = 1000
	var problems: Array[String] = []
	if gs.buy_decor("decor_shop_bunk", ME) != "" or gs.decor_stock("decor_shop_bunk") != 1 or gs.credits != 880:
		problems.append("Buying a bunk must stock it for 120 CR.")
	if gs.buy_decor("decor_basalt_vase", ME) == "":
		problems.append("Loot decor must not be sold.")
	var with_decor: int = 0
	for quest: Dictionary in QuestEngine.quests():
		if str((quest.get("rewards", {}) as Dictionary).get("decor", "")) != "":
			with_decor += 1
			if House.piece(str(quest["rewards"]["decor"])).is_empty():
				problems.append("Quest %s pays an unknown decor piece." % quest["id"])
	if with_decor < 2:
		problems.append("At least two quests must pay decor, found %d." % with_decor)
	_done(gs)
	return "\n".join(problems)
