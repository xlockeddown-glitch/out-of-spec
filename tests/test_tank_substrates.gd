extends RefCounted

const Farm = preload("res://scripts/autoload/GameState.gd")
const Commands = preload("res://scripts/autoload/FarmCommands.gd")
const StateHelper = preload("res://tests/test_planboard_kestrel_ui.gd")
const DOME = preload("res://scenes/dome_interior.tscn")
const HOST := "player_1"
const GUEST := "player_2"
const MOSS := "frontier_moss"
const SAND := "rust_sand"
const SENTINEL := "cobalt_sentinel"
const KNEE := "terracotta_knee"
const SPINNER := "rime_carapace_spinner"
const QUEST := "lin_frontier_moss"


func _farm() -> Farm:
	var farm := Farm.new()
	farm.build_registry()
	farm.set_world_seed(382)
	farm.credits = 100
	farm.hygrometer.error = 0.0
	farm.local_player_id = HOST
	return farm


func _run(body: Callable) -> String:
	var farm := _farm()
	var guest: bool = FarmCommands.guest
	var opened: bool = SaveGame.farm_open
	var day: float = GameClock.elapsed_days
	FarmCommands.guest = false
	GameClock.elapsed_days = 0.0
	var problem: Variant = await body.call(farm)
	GameClock.elapsed_days = day
	SaveGame.farm_open = opened
	FarmCommands.guest = guest
	farm.free()
	return problem if problem is String else "Test stopped early."


func test_lin_charges_the_shared_wallet_only_for_reachable_purchases() -> String:
	return await _run(func(farm: Farm) -> String:
		var changes: Array[int] = []
		farm.substrates_changed.connect(func() -> void: changes.append(farm.credits))
		if farm.buy_substrate("slate") == "" or farm.credits != 100:
			return "Lin sold an unknown bed."
		farm.rover_in_tunnels = true
		if farm.npc_reach_problem("lin", HOST) == "" or farm.buy_substrate(MOSS, HOST) == "" or farm.credits != 100:
			return "Bought from Lin with the rover away."
		farm.rover_in_tunnels = false
		for who: String in [HOST, GUEST]:
			if farm.buy_substrate(MOSS, who) != "":
				return "Lin refused the moss."
		if farm.buy_substrate(SAND) != "" or farm.credits != 20 or farm.substrate_stock != {MOSS: 2, SAND: 1}:
			return "The farm should have paid 30 + 30 + 20 CR for three beds."
		if farm.buy_substrate(MOSS, GUEST) != "That costs 30 CR. You have 20 CR." or farm.credits != 20 \
				or farm.substrate_stock[MOSS] != 2 or changes != [70, 40, 20]:
			return "Short wallet charged, given stock or signalled."
		return "")


func test_lay_uses_one_composts_the_old_bed_and_trains_the_layer_once() -> String:
	return await _run(func(farm: Farm) -> String:
		farm.substrate_stock = {MOSS: 2, SAND: 1}
		farm.catch_species("tin_can_drifter")
		farm.catch_species("banded_regolith_runner")
		for tank: String in ["not_a_tank", SENTINEL, "tin_can_drifter", "banded_regolith_runner"]:
			if farm.lay_substrate(tank, MOSS, GUEST) == "":
				return "Laid moss in a missing or empty tank: " + tank
		farm.catch_species(SENTINEL)
		if farm.lay_substrate(SENTINEL, MOSS, GUEST) != "" or farm.lay_substrate(SENTINEL, MOSS, GUEST) == "":
			return "Should lay once, even with two in stock."
		if farm.skill_xp("husbandry", GUEST) != 15 or farm.substrate_stock != {MOSS: 1, SAND: 1}:
			return "A refusal spent stock or the first lay did not give exactly 15 XP."
		if farm.lay_substrate(SENTINEL, SAND, GUEST) != "" or farm.lay_substrate("main", SAND, GUEST) == "":
			return "Replacement failed or an out-of-stock bed was laid."
		if farm.substrate_stock != {MOSS: 1} or farm.tank_substrates != {SENTINEL: SAND} or farm.enclosures[SENTINEL].size() != 3:
			return "A replaced bed came back, or the tank record changed."
		if farm.skill_xp("husbandry", GUEST) != 30 or farm.skill_xp("husbandry", HOST) != 0 or farm.action_count("lay_substrate", GUEST) != 2:
			return "Only the layer gets credit, once per bed."
		return "")


## Lays `count` beds in the main tank, moss and sand in turn. False if one was refused.
func _lay_beds(farm: Farm, count: int, who: String) -> bool:
	for i: int in count:
		var id: String = SAND if farm.tank_substrates.get("main", "") == MOSS else MOSS
		farm.substrate_stock[id] = 1
		if farm.lay_substrate("main", id, who) != "":
			return false
	return true


func test_bed_xp_stops_at_a_share_of_the_level_each_day() -> String:
	return await _run(func(farm: Farm) -> String:
		# Level 1 to 2 is 50 XP, so 30 a day: two beds of 15.
		if not _lay_beds(farm, 5, GUEST):
			return "A bed over the daily limit must still be laid."
		if farm.skill_xp("husbandry", GUEST) != 30 or farm.action_xp("lay_substrate", GUEST) != 30:
			return "Level 1 should earn 30 XP a day from beds, not %d." % farm.skill_xp("husbandry", GUEST)
		if farm.action_count("lay_substrate", GUEST) != 5:
			return "Beds over the limit must still count as laid."
		if not _lay_beds(farm, 1, HOST) or farm.skill_xp("husbandry", HOST) != 15 or farm.skill_xp("husbandry", GUEST) != 30:
			return "Each player has their own limit."
		# A save and reload on the same day must not open it again.
		var read := SaveGame.from_bytes(SaveGame.to_bytes({"clock": FarmSync.clock(farm), "farm": farm.farm_to_dict()}), "bed xp test")
		if not read.has("data") or farm.farm_from_dict(read.data.farm) != "":
			return "The farm did not load again."
		if not _lay_beds(farm, 1, GUEST) or farm.skill_xp("husbandry", GUEST) != 30:
			return "A reload opened the day's limit again."
		GameClock.elapsed_days = 0.99
		if not _lay_beds(farm, 1, GUEST) or farm.skill_xp("husbandry", GUEST) != 30:
			return "The limit must last the whole day."
		GameClock.elapsed_days = 1.0
		if not _lay_beds(farm, 1, GUEST) or farm.skill_xp("husbandry", GUEST) != 45:
			return "A new day must pay again."
		read = SaveGame.from_bytes(SaveGame.to_bytes({"clock": FarmSync.clock(farm), "farm": farm.farm_to_dict()}), "bed xp test")
		if farm.farm_from_dict(read.data.farm) != "":
			return "The farm did not load again."
		GameClock.elapsed_days = 2.0
		if not _lay_beds(farm, 3, HOST) or farm.skill_xp("husbandry", HOST) != 45 or farm.skill_xp("husbandry", GUEST) != 45:
			return "A new day after a reload must open the limit again, for each player alone."
		return "")


func test_bed_xp_limit_follows_the_current_level_and_spares_other_xp() -> String:
	return await _run(func(farm: Farm) -> String:
		# 60 % of the 55, 118 and 2058 XP to the next level.
		var caps: Dictionary[int, int] = { 2: 33, 10: 71, 40: 1235 }
		for level: int in caps:
			var who: String = "player_%d" % (level + 10)
			var start: int = farm.xp_for_level(level)
			farm.give_skill_xp("husbandry", start, who)
			var cap: int = caps[level]
			if not _lay_beds(farm, ceili(cap / 15.0) + 2, who) or farm.skill_xp("husbandry", who) != start + cap:
				return "Level %d should stop at %d XP, the last bed paying only the rest." % [level, cap]
			farm.add_skill_xp(who, "husbandry", 50, "collect_spool")
			if farm.skill_xp("husbandry", who) != start + cap + 50:
				return "The limit is for beds only."
		# A level gained during the day: the limit is the new level's 33 XP, less what was paid.
		farm.give_skill_xp("husbandry", 49, GUEST)
		if not _lay_beds(farm, 4, GUEST) or farm.skill_xp("husbandry", GUEST) != 49 + 33:
			return "A level up must raise the limit to the new level's, not start it again."
		# Other Husbandry XP uses none of the day's limit.
		farm.add_skill_xp(HOST, "husbandry", 25, "slot_spool")
		if not _lay_beds(farm, 3, HOST) or farm.action_xp("lay_substrate", HOST) != 33:
			return "Spool XP used up the limit for beds."
		farm.give_skill_xp("husbandry", farm.xp_for_level(99), "player_9")
		if not _lay_beds(farm, 1, "player_9") or farm.action_xp("lay_substrate", "player_9") != 15:
			return "The top level must still pay for a bed."
		if not _lay_beds(farm, 1, Farm.MANAGER_ID):
			return "The manager's bed was refused."
		return "" if not farm.action_counts.has(Farm.MANAGER_ID) and farm.skill_xp("husbandry", Farm.MANAGER_ID) == 0 else "The manager earned from a bed.")


func test_main_and_caught_molts_use_their_own_bed_and_keep_it_after_pickup() -> String:
	return await _run(func(farm: Farm) -> String:
		farm.catch_species(SENTINEL)
		farm.dome_species_id = &"terracotta_knee"
		var base: float = farm.molt_days()
		for tank: String in ["main", SENTINEL]:
			if farm.tank_molt_days(tank) != base:
				return "Bare tank changed the molt length."
		farm.tank_substrates = {"main": MOSS, SENTINEL: SAND}
		if farm.tank_molt_days("main") != base or farm.tank_molt_days(SENTINEL) != base:
			return "The wrong bed changed the molt length."
		farm._tick_molt(0.25 * base)
		if farm.molt_progress != 0.25 or farm.enclosures[SENTINEL].molt_progress != 0.25:
			return "Unliked beds affected ticking."
		farm.tank_substrates = {"main": SAND, SENTINEL: MOSS}
		if farm.tank_molt_days("main") != base * 0.9 or farm.tank_molt_days(SENTINEL) != base * 0.9 or farm.molt_days() != base:
			return "Liked beds must multiply the normal Husbandry time by 0.9."
		if not farm.enclosure_text(SENTINEL).contains("Frontier moss - webs 10 % sooner"):
			return "Missing bed and bonus on the caught tank."
		farm._tick_molt(base * 0.68)
		if not farm.is_spool_ready() or not farm.is_enclosure_spool_ready(SENTINEL):
			return "The shorter time did not apply to both tanks."
		if not farm.collect_enclosure_spool(SENTINEL) or not farm.collect_spool():
			return "The spools should be collectible."
		if farm.tank_substrates != {"main": SAND, SENTINEL: MOSS} or farm.enclosures[SENTINEL].size() != 3:
			return "Spool collection lost a bed or changed the tank shape."
		farm.dome_species_id = &"curlyhair"
		if farm.tank_molt_days("main") != farm.molt_days() or farm.tank_molt_days(SENTINEL) != 0.9 * farm.molt_days():
			return "Changing the main spider affected the wrong tank."
		return "")


func test_laying_mid_molt_keeps_progress_and_never_adds_a_spool() -> String:
	return await _run(func(farm: Farm) -> String:
		farm.catch_species(SENTINEL)
		farm.dome_species_id = &"terracotta_knee"
		farm.substrate_stock = {MOSS: 2, SAND: 2}
		farm._tick_molt(0.5 * farm.molt_days())
		if farm.lay_substrate(SENTINEL, MOSS) != "" or farm.lay_substrate("main", SAND) != "":
			return "Could not lay beds half way through a molt."
		if farm.molt_progress != 0.5 or farm.enclosures[SENTINEL].molt_progress != 0.5 or farm.is_spool_ready() or farm.is_enclosure_spool_ready(SENTINEL):
			return "Laying a bed moved the molt."
		farm._tick_molt(farm.molt_days())
		var spools: int = farm.optical_silk_spools
		if farm.lay_substrate(SENTINEL, SAND) != "" or farm.lay_substrate("main", MOSS) != "":
			return "Could not swap beds in a molted tank."
		if not farm.collect_spool() or not farm.collect_enclosure_spool(SENTINEL) or farm.collect_spool() or farm.collect_enclosure_spool(SENTINEL):
			return "Each molted tank should give one spool."
		if farm.optical_silk_spools != spools + 2:
			return "Swapping beds changed the number of spools."
		farm.enclosure_origins[SENTINEL] = Farm.STATION_ORIGIN
		if not farm.enclosure_text(SENTINEL).ends_with(Farm.STATION_LINE + "\nRust sand"):
			return "The bed must be its own line after the origin: " + farm.enclosure_text(SENTINEL)
		if not &"buy_substrate" in CoopWalkers.ON_FOOT or not &"buy_substrate" in CoopWalkers.WHILE_RIDING \
				or &"lay_substrate" in CoopWalkers.ON_FOOT or &"lay_substrate" in CoopWalkers.WHILE_RIDING:
			return "Buy anywhere near Lin; lay only in the dome."
		return "")


func test_lins_personal_quest_counts_moss_only_for_its_owner() -> String:
	return await _run(func(farm: Farm) -> String:
		var quests: Array = NpcMoods.definition("lin").quests
		if quests.size() != 6 or quests.back().id != QUEST:
			return "The moss quest must be Lin's sixth and last."
		farm.npc_moods["lin"] = {"mood": "frazzled", "strength": 40, "reason": "Test", "fired": {}}
		var bond: Dictionary = NpcMoods.bond(farm, "lin", GUEST, true)
		bond.friendship = 10
		for row: Dictionary in quests.slice(0, 5):
			bond.declined[row.id] = GameClock.get_day_index()
		if farm.accept_mood_quest(QUEST, GUEST) != "":
			return "Could not accept Lin's moss quest."
		farm.substrate_stock = {MOSS: 2, SAND: 1}
		farm.catch_species(KNEE)
		if farm.lay_substrate(KNEE, SAND, GUEST) != "" or farm.lay_substrate("main", MOSS, HOST) != "":
			return "Could not test sand and a partner's moss."
		farm.update_quests([HOST, GUEST], false)
		if QuestEngine.is_done(farm, QUEST, GUEST) or farm.action_count("lay_frontier_moss", GUEST) != 0:
			return "Sand or a partner's moss counted."
		var credits: int = farm.credits
		if farm.lay_substrate(KNEE, MOSS, GUEST) != "":
			return "Moss should work in any tank."
		farm.update_quests([HOST, GUEST], false)
		if not QuestEngine.is_done(farm, QUEST, GUEST) or farm.credits != credits + 35 or farm.action_count("lay_frontier_moss", GUEST) != 1:
			return "Laying moss did not finish and pay Lin's quest."
		return "")


func test_save_round_trip_old_farm_and_new_farm() -> String:
	return await _run(func(farm: Farm) -> String:
		farm.catch_species(SENTINEL)
		farm.substrate_stock = {MOSS: 3, SAND: 1}
		farm.lay_substrate(SENTINEL, MOSS)
		var bytes := SaveGame.to_bytes({"clock": FarmSync.clock(farm), "farm": farm.farm_to_dict()})
		var read := SaveGame.from_bytes(bytes, "tank test")
		farm.substrate_stock.clear()
		farm.tank_substrates.clear()
		if not read.has("data") or farm.farm_from_dict(read.data.farm) != "" or farm.substrate_stock != {MOSS: 2, SAND: 1} or farm.tank_substrates != {SENTINEL: MOSS}:
			return "Beds or stock did not round trip."
		var old: Dictionary = read.data.farm
		old.erase("substrate_stock")
		old.erase("tank_substrates")
		if farm.farm_from_dict(old) != "" or not farm.substrate_stock.is_empty() or not farm.tank_substrates.is_empty():
			return "A pre-substrate save inherited beds or stock."
		farm._tick_molt(farm.molt_days() * 0.5)
		if farm.molt_progress != 0.5 or farm.enclosures[SENTINEL].molt_progress != 0.5:
			return "The old save must tick exactly as before."
		farm.substrate_stock = {SAND: 1}
		farm.tank_substrates = {"main": MOSS}
		farm.new_farm()
		return "" if farm.substrate_stock.is_empty() and farm.tank_substrates.is_empty() else "New farm kept the old beds.")


func test_bad_stock_and_beds_are_skipped_individually() -> String:
	return await _run(func(farm: Farm) -> String:
		farm.catch_species(SENTINEL)
		farm.catch_species(SPINNER)
		farm.catch_species("tin_can_drifter")
		var saved := farm.farm_to_dict()
		saved.tank_substrates = {"main": SAND, SENTINEL: MOSS, KNEE: SAND, SPINNER: "unknown", "tin_can_drifter": MOSS, "unknown": SAND, 5: MOSS}
		saved.substrate_stock = {SAND: 2.0, MOSS: -1, 4: 2, "unknown": 2}
		if farm.farm_from_dict(saved) != "" or farm.tank_substrates != {"main": SAND, SENTINEL: MOSS} or farm.substrate_stock != {SAND: 2}:
			return "Lost valid siblings or accepted bad entries."
		saved.tank_substrates = {"main": []}
		for bad: Variant in [0, 0.5, NAN, INF, 1.0e30, "2", true, {}, null]:
			saved.substrate_stock = {MOSS: bad}
			if farm.farm_from_dict(saved) != "" or not farm.substrate_stock.is_empty() or not farm.tank_substrates.is_empty():
				return "Bad value survived or prevented loading: %s" % [bad]
			saved.tank_substrates = {}
		saved.substrate_stock = []
		saved.tank_substrates = 1
		return "" if farm.farm_from_dict(saved) == "" and farm.substrate_stock.is_empty() and farm.tank_substrates.is_empty() else "Wrong field types must load empty.")


func test_guest_commands_and_late_join() -> String:
	return await _run(func(host: Farm) -> String:
		host.catch_species(SENTINEL)
		host.player_places[HOST] = [ZonePresence.DOME, 0]
		host.player_places[GUEST] = [ZonePresence.FARM, 0]
		var server := Commands.new()
		server.state = host
		var client := Commands.new()
		var copy := _farm()
		copy.local_player_id = GUEST
		client.state = copy
		client.guest = true
		client.remote = func(action: StringName, args: Array) -> Variant: return server.execute(GUEST, action, args)
		var problems: Array[String] = []
		if await client.request(&"buy_substrate", [MOSS]) != "" or await client.request(&"buy_substrate", [SAND]) != "":
			problems.append("Lin refused a guest's purchase on the farm.")
		if await client.request(&"lay_substrate", [SENTINEL, MOSS]) == "" or not host.tank_substrates.is_empty():
			problems.append("The host's location let a guest lay from outside.")
		host.player_places[HOST] = [ZonePresence.FARM, 0]
		host.player_places[GUEST] = [ZonePresence.DOME, 0]
		if await client.request(&"lay_substrate", [SENTINEL, MOSS]) != "" or host.credits != 50 or host.skill_xp("husbandry", GUEST) != 15 \
				or host.skill_xp("husbandry", HOST) != 0 or not copy.tank_substrates.is_empty():
			problems.append("The guest's lay must happen on the host and pay the guest.")
		var bytes: PackedByteArray = FarmSync.capture(host)
		FarmCommands.guest = true
		if FarmSync.join(bytes, copy) != "" or copy.substrate_stock != {SAND: 1} or copy.tank_substrates != {SENTINEL: MOSS} \
				or copy.credits != 50 or copy.skill_xp("husbandry", GUEST) != 15:
			problems.append("Late join missed the bed, stock, XP or shared wallet.")
		if copy.buy_substrate(MOSS) == "" or copy.lay_substrate("main", SAND) == "" or copy.credits != 50:
			problems.append("Guest mutated the farm directly.")
		var changes: Array[bool] = []
		copy.substrates_changed.connect(func() -> void: changes.append(true))
		host.substrate_stock[SAND] = 2
		if FarmSync.update(FarmSync.capture(host), copy) != "" or changes.size() != 1 or copy.substrate_stock != {SAND: 2}:
			problems.append("Stock alone did not refresh a guest.")
		host.tank_substrates[SENTINEL] = SAND
		if FarmSync.update(FarmSync.capture(host), copy) != "" or changes.size() != 2 or copy.tank_substrates != {SENTINEL: SAND}:
			problems.append("Bed alone did not refresh a guest.")
		client.free()
		server.free()
		copy.free()
		return "\n".join(problems))


func test_dome_clicks_spools_panel_and_beds() -> String:
	return await StateHelper.new()._with_state(_check_dome)


func _check_dome() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var blocked: bool = RoverController.input_blocked
	GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
	GameState.enclosures = {}
	GameState.last_molts = {}
	GameState.tank_substrates = {}
	GameState.substrate_stock = {}
	GameState.molt_stage = GameState.MoltStage.ACTIVE
	GameState.molt_progress = 0.0
	var dome := DOME.instantiate()
	tree.root.add_child(dome)
	var panel: SubstratePanel = dome._substrates
	var problems: Array[String] = []
	var helper := StateHelper.new()
	var main := dome.get_node("%TerrariumClick") as Clickable
	var sentinel := dome.get_node("%SentinelClick") as Clickable
	main.activate()
	if panel.visible or not dome._toast_text.contains("likes") or dome.get_node("Terrarium/SubstrateModel").visible:
		problems.append("A bare tank with no stock must just show its usual toast.")
	if not dome._toast_text.contains("in tolerance."):
		problems.append("The first tank says which gauges to keep true: '%s'" % dome._toast_text)
	GameState.substrate_stock = {MOSS: 2, SAND: 1}
	sentinel.activate()
	if panel.visible or not dome._toast_text.contains("Empty tank"):
		problems.append("An empty tank offered a bed.")
	GameState.catch_species(SENTINEL)
	GameState.catch_species(SPINNER)
	GameState.catch_species(KNEE)
	GameState.enclosures[SENTINEL].molt_stage = GameState.MoltStage.MOLTED
	GameState.enclosures[SENTINEL].molt_progress = 1.0
	GameState.enclosures_changed.emit()
	var spools: int = GameState.optical_silk_spools
	dome._sentinel_tank.spool_pickup.activate()
	if GameState.optical_silk_spools != spools + 1 or GameState.is_enclosure_spool_ready(SENTINEL) or panel.visible:
		problems.append("The spool pickup should only collect, even with beds in stock.")
	sentinel.activate()
	if not panel.visible:
		problems.append("The tank did not offer the beds in stock.")
	var sheet := panel._box.get_theme_stylebox(&"panel") as StyleBoxFlat
	if sheet == null or sheet.bg_color != NotebookPaper.PAPER or not FieldPanel.is_primary(panel._decorate):
		problems.append("The tank needs its paper sheet and a clear way to decorate the home.")
	var moss := helper._find_button(panel, "Lay frontier moss (you have 2)")
	var sand := helper._find_button(panel, "Lay rust sand")
	if moss == null or sand == null or not moss.has_focus() or not RoverController.input_blocked \
			or not moss.text.contains(PlayerText.glue("Cobalt Sentinel likes this: webs 10 % sooner")) or not sand.text.contains("No bonus for Cobalt Sentinel"):
		problems.append("Expected two focused, explained choices and a movement lock.")
	else:
		# A partner buys sand and then uses up the moss while this player is choosing.
		sand.grab_focus()
		GameState.substrate_stock[SAND] = 2
		GameState.substrates_changed.emit()
		sand = helper._find_button(panel, "Lay rust sand (you have 2)")
		if sand == null or not sand.has_focus():
			problems.append("A partner's purchase moved the focus to another bed.")
		GameState.substrate_stock.erase(MOSS)
		GameState.substrates_changed.emit()
		if helper._find_button(panel, "Lay frontier moss") != null:
			problems.append("The panel still offers a bed that a partner used up.")
		GameState.substrate_stock = {MOSS: 2, SAND: 1}
		GameState.substrates_changed.emit()
		moss = helper._find_button(panel, "Lay frontier moss (you have 2)")
		sand = helper._find_button(panel, "Lay rust sand (you have 1)")
		moss.grab_focus()
		if not panel._status.text.contains("WEBBING"):
			problems.append("The panel does not show the molt.")
		await tree.process_frame
		await tree.process_frame
		var down := InputEventJoypadButton.new()
		down.button_index = JOY_BUTTON_DPAD_DOWN
		down.pressed = true
		tree.root.push_input(down)
		if not sand.has_focus():
			problems.append("D-pad did not move focus to sand.")
		down.pressed = false
		tree.root.push_input(down)
		var up := InputEventKey.new()
		up.keycode = KEY_UP
		up.pressed = true
		tree.root.push_input(up)
		if not moss.has_focus():
			problems.append("Keyboard did not move focus to moss.")
		up.pressed = false
		tree.root.push_input(up)
		moss.pressed.emit()
		if GameState.tank_substrates.get(SENTINEL) != MOSS or GameState.substrate_stock.get(MOSS) != 1 or helper._find_button(panel, "Lay frontier") != null:
			problems.append("The lay button did not spend the moss or refresh its options.")
		if not panel._rows.get_children().any(func(node: Node) -> bool: return node is Label and node.text.contains("Replaces frontier moss, which is composted")):
			problems.append("Replacement is missing its compost warning.")
		var bed := dome.get_node("SentinelTank/SubstrateModel") as ModelSlot
		var tank := dome.get_node("SentinelTank/TankModel") as ModelSlot
		if not bed.visible or not bed.model_path.ends_with("substrate_frontier_moss_burrow.glb") or bed.transform != tank.transform or bed.model_scale != tank.model_scale * 0.5:
			problems.append("Burrow bed missing, unturned or at the wrong scale.")
		var remote := FarmCommands.remote
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, args: Array) -> String:
			return "Stock just ran out." if action == &"lay_substrate" and args.slice(0, 2) == [SENTINEL, SAND] else "Wrong request."
		sand = helper._find_button(panel, "Lay rust sand")
		if sand != null:
			sand.pressed.emit()
		if not panel.visible or panel._result.text != "Stock just ran out." or GameState.tank_substrates.get(SENTINEL) != MOSS:
			problems.append("The guest did not see the host's refusal in the panel.")
		var asked: Array[StringName] = []
		var reply := [false]
		FarmCommands.remote = func(action: StringName, _args: Array) -> String:
			asked.append(action)
			while not reply[0]:
				await tree.process_frame
			return "Stock just ran out."
		if sand != null:
			sand.pressed.emit()
			sand.pressed.emit()
			panel.close()
			main.activate()
			if asked != [&"lay_substrate"] or panel.visible:
				problems.append("A second press or tank click got through while the host was answering.")
			reply[0] = true
			await tree.process_frame
			await tree.process_frame
			sentinel.activate()
			if not panel.visible or panel._result.text != "":
				problems.append("The panel did not open cleanly after the host's late answer.")
		FarmCommands.remote = remote
		FarmCommands.guest = false
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	tree.root.push_input(esc)
	if panel.visible or RoverController.input_blocked != blocked:
		problems.append("Esc did not close and release the panel.")
	panel.close()
	GameState.substrate_stock = {MOSS: 1}
	sentinel.activate()
	if panel.visible or not dome._toast_text.contains("likes"):
		problems.append("The same bed alone must leave the normal status toast.")
	# The real card, at night: she is out, so no look takes the room of the bed.
	var day: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 22.0)
	for i: int in 3:
		await tree.process_frame
	var mood: RefCounted = load("res://tests/test_spider_mood.gd").new()
	for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
		mood._shown(id, 0.0)
	mood._settle(dome)
	dome._toast_left = 0.0
	dome._toast_text = ""
	sentinel.activate()
	var with_bed: String = dome._toast_text
	GameClock.elapsed_days = day
	if GameState.substrate_line(SENTINEL) == "" or not with_bed.contains(GameState.substrate_line(SENTINEL).strip_edges()):
		problems.append("The card says what bed is in: '%s'" % with_bed)
	panel.close()
	GameState.molt_progress = 1.0
	GameState.molt_stage = GameState.MoltStage.MOLTED
	GameState.molt_changed.emit(1.0, GameState.molt_stage)
	dome.get_node("%SpoolPickup").activate()
	if GameState.optical_silk_spools != spools + 2 or panel.visible or GameState.is_spool_ready():
		problems.append("The main pickup must still just collect.")
	for path: String in ["SpinnerTank/Inspect", "TerracottaTank/Inspect", "Terrarium/TerrariumClick"]:
		GameState.substrate_stock = {MOSS: 1}
		dome.get_node(path).activate()
		var button := helper._find_button(panel, "Lay frontier moss")
		if not panel.visible or button == null:
			problems.append("No panel at " + path)
		else:
			button.pressed.emit()
			var parent := dome.get_node(path).get_parent()
			var slot := parent.get_node("SubstrateModel") as ModelSlot
			var tank := parent.get_node("TankModel") as ModelSlot
			if not slot.visible or not slot.model_path.ends_with("substrate_frontier_moss.glb") or slot.transform != tank.transform or slot.model_scale != tank.model_scale * 0.5:
				problems.append("Missing or misplaced bed at " + path)
		panel.close()
	GameState.enclosures.erase(SENTINEL)
	GameState.enclosures_changed.emit()
	GameState.tank_substrates.erase("main")
	GameState.substrates_changed.emit()
	if dome.get_node("SentinelTank/SubstrateModel").visible or dome.get_node("Terrarium/SubstrateModel").visible:
		problems.append("A bed remained in an empty or bare tank.")
	GameState.tank_substrates["main"] = SAND
	GameState.substrate_stock = {MOSS: 1}
	GameState.substrates_changed.emit()
	# The card has the bed while it is open, at the main tank.
	Clickable.hovered = dome._terrarium_click
	dome._process(0.0)
	Clickable.hovered = null
	if not dome._molt_label.visible or not dome._molt_label.text.contains("Rust sand"):
		problems.append("The dome readout does not name the main tank's bed.")
	main.activate()
	if not panel.visible or not RoverController.input_blocked:
		problems.append("The panel should be open before the dome is freed.")
	dome.free()
	if RoverController.input_blocked != blocked:
		problems.append("Leaving the dome with the panel open left the player stuck.")
	RoverController.input_blocked = blocked
	return "\n".join(problems)


func test_only_lin_sells_the_beds_in_table_order_and_shows_shared_stock() -> String:
	return await StateHelper.new()._with_state(_check_shop)


func _check_shop() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var helper := StateHelper.new()
	var problems: Array[String] = []
	GameState.substrate_stock = {}
	GameState.credits = 50
	for npc: String in ["bram", "lin"]:
		if not ConversationUI.open_for(tree.root, npc):
			return "Could not open " + npc
		var screen := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		var more := helper._find_button(screen, "More...")
		if more != null:
			more.pressed.emit()
		var shop := helper._find_button(screen, "Buy bedding")
		if shop != null:
			shop.pressed.emit()
		var words := preload("res://tests/test_conversation_ui.gd").new()
		var moss := helper._find_button(screen, "Frontier moss")
		var sand := helper._find_button(screen, "Rust sand")
		if npc == "bram":
			if shop != null or moss != null or sand != null:
				problems.append("Bram offered Lin's stock.")
		elif moss == null or sand == null or moss.get_index() >= sand.get_index() \
				or not moss.text.contains("30 CR)") or not words._labels_text(screen).contains("Frontier moss. Cobalt Sentinel likes it. You have 0.") \
				or not sand.text.contains("20 CR)") or not words._labels_text(screen).contains("Rust sand. Terracotta Knee likes it. You have 0."):
			problems.append("Lin's prices, pairings, counts or order are wrong.")
		else:
			if await helper._press(moss) != "" or GameState.credits != 20 or GameState.substrate_stock != {MOSS: 1}:
				problems.append("The moss button did not buy through the host.")
			GameState.substrate_stock[MOSS] = 3
			GameState.substrates_changed.emit()
			await tree.process_frame
			moss = helper._find_button(screen, "Frontier moss")
			if moss == null or not words._labels_text(screen).contains("Frontier moss. Cobalt Sentinel likes it. You have 3."):
				problems.append("An open shop did not see a partner's stock update.")
			else:
				await helper._press(moss)
				if GameState.credits != 20 or GameState.substrate_stock != {MOSS: 3} \
						or not screen.find_children("*", "Label", true, false).any(func(node: Label) -> bool: return node.text.contains("That costs 30 CR. You have 20 CR.")):
					problems.append("Lin did not say why a short wallet bought nothing.")
		screen.close()
		await tree.process_frame
	return "\n".join(problems)


## The line about the full silk shelf comes and goes while the panel is open, and the pad stays put.
func test_the_open_panel_hears_the_silk_shelf() -> String:
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(func() -> String:
		var blocked: bool = RoverController.input_blocked
		var held: Dictionary = {"beds": GameState.tank_substrates, "stock": GameState.substrate_stock, "robots": GameState.robots, "tanks": GameState.enclosures.duplicate(true),
			"spools": GameState.optical_silk_spools, "of": GameState._spool_species.duplicate(), "bad": GameState._spool_damaged.duplicate()}
		var panel := SubstratePanel.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(panel)
		var problem: String = _shelf_fills_and_empties(panel)
		panel.free()
		RoverController.input_blocked = blocked
		GameState.tank_substrates = held["beds"]
		GameState.substrate_stock = held["stock"]
		GameState.robots = held["robots"]
		GameState.enclosures = held["tanks"]
		GameState.optical_silk_spools = held["spools"]
		GameState._spool_species.assign(held["of"])
		GameState._spool_damaged.assign(held["bad"])
		return problem)


func _shelf_fills_and_empties(panel: SubstratePanel) -> String:
	const FULL: String = "The silk shelf is full"
	GameState.tank_substrates = {}
	GameState.substrate_stock = {MOSS: 1}
	GameState.robots = {"TR-1": {"state": "released", "cards": [{"job": GameState.JOB_COLLECT}]}}
	GameState.catch_species(SENTINEL)
	GameState.enclosures[SENTINEL]["molt_progress"] = 1.0
	GameState.enclosures[SENTINEL]["molt_stage"] = int(GameState.MoltStage.MOLTED)
	GameState.optical_silk_spools = 0
	GameState._spool_species.clear()
	GameState._spool_damaged.clear()
	for i: int in GameState.SILK_SHELF - 1:
		GameState._add_spool(StringName(SENTINEL))
	panel.inspect(SENTINEL, "The tank.")
	if not panel.visible or panel._status.text.contains(FULL):
		return "Test setup: the panel is open and the shelf has room for one."
	var focused: Control = panel.get_viewport().gui_get_focus_owner()
	GameState._add_spool(StringName(SENTINEL))
	GameState.silk_changed.emit(GameState.optical_silk_spools)
	if not PlayerText.glue(FULL) in panel._status.text:
		return "The shelf filled and the open panel doesn't say so: %s" % panel._status.text
	GameState._take_spool_at(0)
	GameState.silk_changed.emit(GameState.optical_silk_spools)
	if PlayerText.glue(FULL) in panel._status.text:
		return "A spool was used and the open panel still says the shelf is full."
	return "" if panel.get_viewport().gui_get_focus_owner() == focused else "The focus moved."
