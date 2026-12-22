extends RefCounted
## The field notebook (feat/field-notebook) and the tool roll's FINDS tab. The pages match
## what the farm keeps, totals come from the data, a hint never names what it hints at, a
## guest's copy fills every page, and a pad reaches every row. Nothing is saved.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const PanelPad: GDScript = preload("res://tests/test_panel_pad.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ME: String = "player_1"
const GUEST: String = "player_2"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Runs `body` on a fresh farm in the autoload, with everything put back after.
func _on_a_new_farm(body: Callable) -> String:
	for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept"]:
		Input.action_release(action)
	var held_block: bool = RoverController.input_blocked
	RoverController.input_blocked = false
	var problem: String = await StateHelper.new()._with_state(func() -> String:
		GameState.new_farm()
		return await body.call())
	RoverController.input_blocked = held_block
	return problem


func _page_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for page: Dictionary in Notebook.PAGES:
		out.append(page["id"])
	return out


func _count(page: StringName, farm: Node = GameState, player: String = ME) -> Array[int]:
	return Notebook.tally(Notebook.sections(page, farm, player))


func _rows(page: StringName, farm: Node = GameState, player: String = ME) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for section: Dictionary in Notebook.sections(page, farm, player):
		out.append_array(section["rows"])
	return out


func _row(page: StringName, id: String, farm: Node = GameState, player: String = ME) -> Dictionary:
	for row: Dictionary in _rows(page, farm, player):
		if row["id"] == id:
			return row
	return {}


## One find for every section, for `player`, by the farm's own rules where they need no scene.
func _find_one_of_each(farm: Node, player: String) -> void:
	farm.fish_log[player] = { "tilapia": { "count": 3, "best_cm": 31.5, "best_kg": 0.6, "best_stars": 2 } }
	farm.fish_bags[player] = { "tilapia": [[31.5, 0.6, 2, 1]] }
	farm.fish_next_id = 1
	farm.enclosures["cobalt_sentinel"] = { "molt_progress": 0.0, "molt_stage": 0, "exuvia_until_day": 0 }
	farm.recipes_known[player] = { "colony_stew": 2 }
	farm.dishes_held[player] = { "colony_stew": 1 }
	farm.animal_groups["dome_goat"] = { "trust": 2, "fed_today": false, "unfed_streak": 0, "gifts": 0, "find_pending": false }
	farm.player_pets[player] = { "owned": { "hen": "tame" }, "active": "", "help": false, "days": {} }
	farm.walk_areas[ColonyRuin.ID] = { "levers": [], "looted": ["c_lab"], "logs": ["airlock_board"] }
	farm.walk_collectibles["old_standard_mass"] = 1
	farm.decor_found["decor_vent_lamp"] = 1
	var none: Dictionary[Vector2i, int] = {}
	for x: int in range(-60, 60):
		for z: int in range(-60, 60):
			var cell := Vector2i(x, z)
			if farm.found_blocks.is_empty() and Terrain.dig_problem(cell, none, farm.world_seed, {}) == "" \
					and not ReferenceBlock.at(farm.world_seed, cell).is_empty():
				farm.found_blocks[cell] = true


func test_a_new_farm_is_all_question_marks() -> String:
	return await _on_a_new_farm(func() -> String:
		# A farm starts with the spider in the dome and the recipes of Cooking level 1.
		var starts: Dictionary = { Notebook.SPIDERS: 1, Notebook.RECIPES: 0 }
		for id: String in Cooking.recipe_ids():
			if Cooking.is_known(GameState, ME, id):
				starts[Notebook.RECIPES] += 1
		for page: StringName in _page_ids():
			var count: Array[int] = _count(page)
			if count[0] != starts.get(page, 0) or count[1] <= count[0]:
				return "A new farm's %s page counts %s, not %d of more." % [page, count, starts.get(page, 0)]
			for row: Dictionary in _rows(page):
				if not row["found"] and (row["name"] != "???" or row["text"] == ""):
					return "What is not found must read ??? with a hint: %s" % [row]
		return "" if Notebook.held(GameState, ME).is_empty() else "A new farm holds no finds: %s" % [Notebook.held(GameState, ME)])


func test_one_of_each_shows_and_the_total_stays() -> String:
	return await _on_a_new_farm(func() -> String:
		var before: Dictionary = {}
		for page: StringName in _page_ids():
			before[page] = _count(page)
		_find_one_of_each(GameState, ME)
		var more: Dictionary = { Notebook.FISH: 1, Notebook.SPIDERS: 1, Notebook.RECIPES: 1, Notebook.ANIMALS: 3,
			Notebook.COLONY: 4, Notebook.BLOCKS: 1 }  # A tamed hen: the hens are known too. The opened cache held two old standards.
		for page: StringName in _page_ids():
			var now: Array[int] = _count(page)
			if now[1] != before[page][1] or now[0] != before[page][0] + more[page]:
				return "%s went from %s to %s, not %d more." % [page, before[page], now, more[page]]
		var want: Dictionary = { Notebook.FISH: ["tilapia", "Tilapia"], Notebook.SPIDERS: ["cobalt_sentinel", "Cobalt Sentinel"],
			Notebook.RECIPES: ["colony_stew", "Colony Stew"], Notebook.ANIMALS: ["dome_goat", "Goats"],
			Notebook.COLONY: ["airlock_board", "Airlock notice board"] }
		for page: StringName in want:
			var row: Dictionary = _row(page, want[page][0])
			if not row.get("found", false) or row["name"] != want[page][1] or row["text"] == "":
				return "The %s page shows %s, not %s." % [page, row, want[page][1]]
		return "" if _row(Notebook.RECIPES, "colony_stew")["text"] == "Cooked 2 times" else "A dish says how often it was cooked.")


func test_the_totals_come_from_the_data() -> String:
	return await _on_a_new_farm(func() -> String:
		var spiders: int = GameState.CATCHABLE.size() + 1
		var want: Dictionary = { Notebook.FISH: Fishing.species_ids().size(), Notebook.SPIDERS: spiders,
			Notebook.RECIPES: Cooking.recipe_ids().size(), Notebook.BLOCKS: GaugeSet.size_count(),
			Notebook.ANIMALS: GameState.animal_group_ids().size() + DataManager.get_ids(Pets.TABLE, "species").size() }
		for page: StringName in want:
			if _count(page)[1] != want[page]:
				return "The %s page has %d rows, the data %d." % [page, _count(page)[1], want[page]]
		var logs: int = ColonyRuin.logs_data()["logs"].size()  # Every place with logs, not only the ruin.
		var shown: int = Notebook.sections(Notebook.COLONY, GameState, ME)[0]["rows"].size()
		return "" if shown == logs and logs > 0 else "%d crew logs shown of %d." % [shown, logs])


## A fish that bites only at some times says when, or the page sends a player to an empty river.
func test_a_fish_hint_says_when_it_bites() -> String:
	return await _on_a_new_farm(func() -> String:
		for want: Array in [["long_night_burbot", "in winter, after dark"], ["stormglass_eel", "in a dust storm"], ["silt_sturgeon", "in the lake"]]:
			var hint: String = str(_row(Notebook.FISH, want[0])["text"])
			if not hint.ends_with(", %s." % want[1]):
				return "The hint for %s should end with '%s': %s" % [want[0], want[1], hint]
		return "" if not str(_row(Notebook.FISH, "canal_chub")["text"]).contains(",") else "A fish that always bites needs no time.")


## A hint may name a place. It must not name anything the notebook still hides.
func test_no_hint_names_what_it_hides() -> String:
	return await _on_a_new_farm(func() -> String:
		var hidden: PackedStringArray = []
		for table: Array in [[&"fish", "species", "name"], [GameState.SPECIES_TABLE, "", "common_name"], [&"pets", "species", "name"],
				[&"animals", "groups", "name"], [&"animals", "groups", "singular"], [&"recipes", "recipes", "name"], [&"decor", "pieces", "name"]]:
			for record: Dictionary in DataManager.get_records(table[0], table[1]):
				hidden.append(str(record[table[2]]).to_lower())
		for id: String in Cooking.recipe_ids():
			hidden.append(Cooking.dish_name(id).to_lower())
		for id: Variant in ColonyRuin.logs_data()["logs"]:
			hidden.append(str(ColonyRuin.log_entry(str(id))["title"]).to_lower())
		var word := RegEx.new()
		for page: StringName in _page_ids():
			for row: Dictionary in _rows(page):
				if row["found"]:
					continue
				var hint: String = str(row["text"]).to_lower()
				for name: String in hidden:
					word.compile("\\b%s\\b" % name.replace("(", "\\(").replace(")", "\\)"))
					if word.search(hint) != null:
						return "The hint '%s' gives away '%s'." % [row["text"], name]
				if hint.contains(ColonyRuin.KEYPAD_CODE) or hint.contains(str(row["id"]).to_lower()) and page != Notebook.BLOCKS:
					return "The hint '%s' says too much." % row["text"]
		return "")


## What was found stays found when it is used up, put up in the house, or forgets the player.
func test_a_find_stays_found() -> String:
	return await _on_a_new_farm(func() -> String:
		GameState.walk_areas[ColonyRuin.ID] = { "levers": [], "looted": ["c_lab", "c_store"], "logs": [] }
		if not _row(Notebook.COLONY, "decor_bunk_lamp")["found"] or not _row(Notebook.COLONY, "old_standard_mass")["found"]:
			return "What an opened cache gave is found, with none left in store."
		GameState.house_state["pieces"] = [{ "piece": "decor_quest_clock", "cell": Vector2i.ZERO, "rot": 0, "floor": 0, "by": ME, "extra": {} }]
		if _row(Notebook.COLONY, "decor_quest_clock")["text"] != "Up in the house":
			return "A piece put up in the house is found: %s" % [_row(Notebook.COLONY, "decor_quest_clock")]
		GameState.feed_bin["husk_flakes"] = 1
		if GameState.feed_animals("dome_hen", ME) != "":
			return "The hens must take the feed."
		GameState.animal_groups["dome_hen"] = GameState._default_animal_state()
		return "" if _row(Notebook.ANIMALS, "dome_hen")["found"] else "Hens fed once are known, even when they forget the player.")


## Every item kind the game can put in walk_collectibles: caches, log rewards, deposits, trays, trades.
func _collectible_ids() -> Array[String]:
	var ids: Dictionary = {}
	for area_id: String in WalkArea.ids():
		var area: WalkArea = WalkArea.get_area(area_id)
		for reward: Dictionary in area.caches.map(func(cache: Dictionary) -> Dictionary: return cache["reward"]) + [area.log_reward]:
			for id: Variant in reward.get("items", {}):
				if not str(id) in ["gauge_blocks", "optical_silk_spool"]:  # _pay_walk_reward turns these into other things.
					ids[str(id)] = true
		for node: Dictionary in HandMining.nodes_for(area_id):
			if not node["reward"] in ["stone", "crystal_ore"]:
				ids[node["reward"]] = true
	for crop: Dictionary in DataManager.get_records(&"hydro_crops", "crops"):
		ids[str(crop["item"])] = true
	for good: Dictionary in DataManager.get_records(&"trade_rates", "goods"):
		if str(good["id"]).begins_with(FabRules.COLLECTIBLE_INPUT):
			ids[str(good["id"]).trim_prefix(FabRules.COLLECTIBLE_INPUT)] = true
	for ingredient: Variant in Cooking._ingredients:
		if str(Cooking.ingredient(ingredient)["source"]) in ["walk", "aquaponics"]:
			ids[str(ingredient)] = true
	var out: Array[String] = []
	out.assign(ids.keys())
	return out


func test_every_collectible_shows_in_finds_with_a_name() -> String:
	return await _on_a_new_farm(func() -> String:
		var ids: Array[String] = _collectible_ids()
		if ids.size() < 20:
			return "Only %d kinds of find: the list is not read right." % ids.size()
		for id: String in ids:
			GameState.walk_collectibles[id] = 2
		var shown: Dictionary = {}
		for slot: Dictionary in ToolRollUI.slots(ToolRollUI.TAB_FINDS):
			shown[slot["id"]] = slot
		for id: String in ids:
			var slot: Dictionary = shown.get("item:" + id, {})
			if slot.is_empty() or slot["count"] != "2":
				return "%s is held but FINDS shows %s." % [id, slot]
			if slot["name"] == id or str(slot["name"]).contains("_") or slot["name"] == "":
				return "FINDS shows the id '%s', not a name." % slot["name"]
			# A name the data gives, not one made from the id.
			if DataManager.get_value(&"items", id + "/display_name", "") == "" and Cooking.ingredient(id).is_empty() \
					and not DataManager.has_record(&"trade_rates", FabRules.COLLECTIBLE_INPUT + id, "goods"):
				return "No data names '%s'." % id
		return "")


func test_finds_holds_what_the_other_tabs_miss() -> String:
	return await _on_a_new_farm(func() -> String:
		_find_one_of_each(GameState, ME)
		GameState.parts["bearing_set"] = 2
		GameState.tools["stone_pickaxe"] = 1
		GameState.substrate_stock["rust_sand"] = 1
		GameState.feed_bin["pod_pith"] = 4
		GameState.ice_cores_held = 1
		GameState.camp_supplies = 2
		GameState.mine_props = 3
		GameState.one_use_held[ME] = { "bram_discount_10": 1 }
		GameState.walk_collectibles[GameState.TRACTOR_PART_ID] = 1
		var names: Dictionary = {}
		for slot: Dictionary in ToolRollUI.slots(ToolRollUI.TAB_FINDS):
			names[slot["name"]] = slot["count"]
		for want: Array in [["Tilapia", "1"], ["Colony Stew", "1"], ["Bearing Set", "2"], ["Stone Pickaxe", "1"], ["Rust sand", "1"],
				["Animal feed", "4"], ["Ice cores", "1"], ["Camp supplies", "2"], ["Shoring props", "3"], ["Vent Lamp", "1"],
				["Old Standard: 1 kg Mass", "1"], [QuestEngine.one_use_name("bram_discount_10"), "1"]]:
			if names.get(want[0], "") != want[1]:
				return "FINDS must show %s × %s: %s" % [want[1], want[0], names]
		return "FINDS must not repeat the supplies tab's coupling." if names.has("Drive Coupling") else "")


## A guest's copy opens every page with what the host has, for the guest's own lists too.
func test_a_guest_sees_the_same_pages() -> String:
	return await _on_a_new_farm(func() -> String:
		_find_one_of_each(GameState, GUEST)
		var guest: Node = GameStateScript.new()
		guest.local_player_id = GUEST
		guest._set_up_farm(7)
		FarmCommands.guest = true
		var problem: String = FarmSync.join(FarmSync.capture(GameState), guest)
		problem += _pages_differ(guest, "joined")
		# Caught, learned and opened while the guest plays.
		GameState.fish_log[GUEST]["red_mud_minnow"] = { "count": 1, "best_cm": 6.0, "best_kg": 0.1, "best_stars": 1 }
		GameState.recipes_known[GUEST]["pod_hotpot"] = 0
		GameState.walk_areas[ColonyRuin.ID]["looted"].append("c_store")
		problem += FarmSync.update(FarmSync.capture(GameState), guest)
		problem += _pages_differ(guest, "playing")
		if problem == "" and (not _row(Notebook.FISH, "red_mud_minnow", guest, GUEST)["found"] or _count(Notebook.FISH, guest, ME)[0] != 0):
			problem = "The guest's fish are the guest's own."
		if problem == "" and (_row(Notebook.RECIPES, "reed_porridge", guest, ME)["found"] != Cooking.is_known(guest, ME, "reed_porridge") \
				or _row(Notebook.ANIMALS, "hen", guest, ME)["found"]):
			problem = "The guest's recipes and companions are the guest's own."
		guest.free()
		FarmCommands.guest = false
		return problem)


func _pages_differ(guest: Node, when: String) -> String:
	for page: StringName in _page_ids():
		if Notebook.sections(page, guest, GUEST) != Notebook.sections(page, GameState, GUEST):
			return "A %s guest's %s page is not the host's." % [when, page]
		if _count(page, guest, GUEST)[0] == 0:
			return "A %s guest's %s page has nothing on it." % [when, page]
	if Notebook.held(guest, GUEST) != Notebook.held(GameState, GUEST) or Notebook.held(guest, GUEST).size() < 3:
		return "A %s guest's FINDS are not the host's." % when
	return ""


func _press(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


func _pad(index: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = true
	return event


func test_it_opens_turns_and_closes() -> String:
	return await _on_a_new_farm(func() -> String:
		var before := Button.new()
		_tree().root.add_child(before)
		before.grab_focus()
		var other := Control.new()
		other.add_to_group(QuestsUI.MODAL_GROUP)
		_tree().root.add_child(other)
		var book := NotebookUI.new()
		_tree().root.add_child(book)
		var problem: String = ""
		book._unhandled_input(_press(NotebookUI.ACTION))
		if book.visible:
			problem = "It must not open over another panel."
		other.free()
		book._unhandled_input(_press(NotebookUI.ACTION))
		if not book.visible or not RoverController.input_blocked or not book._tab_buttons[Notebook.FISH].has_focus():
			problem = "The action must open it, hold the rover and focus the page's tab."
		book._unhandled_input(_pad(JOY_BUTTON_LEFT_SHOULDER))
		if book.current_page() != Notebook.BLOCKS or not book._tab_buttons[Notebook.BLOCKS].has_focus():
			problem = "LB on the first page must turn to the last, not %s." % book.current_page()
		var seen: Array[StringName] = []
		for i: int in Notebook.PAGES.size():
			book._unhandled_input(_pad(JOY_BUTTON_RIGHT_SHOULDER))
			seen.append(book.current_page())
			if not book._tab_buttons[book.current_page()].button_pressed or book._rows.size() != _rows(book.current_page()).size():
				problem = "Page %s does not show its rows." % book.current_page()
		if seen != _page_ids():
			problem = "RB must go through every page in order: %s" % [seen]
		book._unhandled_input(_press(&"ui_cancel"))
		if book.visible or RoverController.input_blocked or not before.has_focus():
			problem = "Cancel must close it, free the rover and give the focus back."
		book.free()
		before.free()
		return problem)


func test_a_pad_reaches_every_row_and_the_list_follows() -> String:
	return await _on_a_new_farm(func() -> String:
		var book := NotebookUI.new()
		_tree().root.add_child(book)
		book.open()
		var problem: String = ""
		for page: StringName in _page_ids():
			book._select(page)
			book._tab_buttons[page].grab_focus()
			var seen: Array[Control] = []
			for i: int in book._rows.size() + 2:
				await _tree().process_frame
				var at: Control = book.get_viewport().gui_get_focus_owner()
				if at in book._rows:
					seen.append(at)
					if not book._scroll.get_global_rect().grow(1.0).encloses(at.get_global_rect()):
						problem = "%s: row %d has the focus out of sight." % [page, book._rows.find(at)]
					var beside: Control = at.find_valid_focus_neighbor(SIDE_RIGHT)
					if beside != null and beside != at:
						seen.append(beside)
				var next: Control = at.find_valid_focus_neighbor(SIDE_BOTTOM)
				if at == book._close_button or next == null:
					break
				next.grab_focus()
			if not book._close_button.has_focus() or seen.size() != book._rows.size():
				problem = "%s: down from the tab reached %d of %d rows, then %s." % [page, seen.size(), book._rows.size(),
					book.get_viewport().gui_get_focus_owner()]
		book.close()
		book.free()
		return problem)


func test_the_panel_walk_and_the_size() -> String:
	var problem: String = await PanelPad.new()._open_and_walk(NotebookUI.new(), "Field notebook")
	if problem != "":
		return problem
	return await _on_a_new_farm(func() -> String:
		var book := NotebookUI.new()
		_tree().root.add_child(book)
		book.open()
		var out: String = ""
		for page: StringName in _page_ids():
			book._select(page)
			await _tree().process_frame
			var size: Vector2 = (book.get_child(0).get_child(0) as Control).size
			if size.x > 1280.0 or size.y > 720.0:
				out = "The %s page is %s, too big for 1280 x 720." % [page, size]
		book.close()
		book.free()
		return out)


## A full page gets its stamp, and nothing is paid for it.
func test_a_full_page_is_stamped() -> String:
	return await _on_a_new_farm(func() -> String:
		var book := NotebookUI.new()
		_tree().root.add_child(book)
		book._select(Notebook.FISH)
		book.open()
		var early: bool = book._stamp.visible
		var credits: int = GameState.credits
		GameState.fish_log[ME] = {}
		for id: StringName in Fishing.species_ids():
			GameState.fish_log[ME][String(id)] = { "count": 1, "best_cm": 10.0, "best_kg": 0.1, "best_stars": 1 }
		book._refresh()
		var stamped: bool = book._stamp.visible
		var said: String = book._found.text
		book.close()
		book.free()
		if early or not stamped:
			return "The stamp shows on a full page only."
		return "" if GameState.credits == credits and said == "53 of 53 found".replace("53", str(Fishing.species_ids().size())) else "The full page says '%s'." % said)


## The page follows the farm while it is open, and the pad keeps its row.
func test_an_open_page_follows_the_farm() -> String:
	return await _on_a_new_farm(func() -> String:
		var book := NotebookUI.new()
		_tree().root.add_child(book)
		book.open()
		book._select(Notebook.RECIPES)
		book._rows[3].grab_focus()
		var before: String = book._found.text
		GameState.learn_recipe(ME, "colony_stew")
		await _tree().process_frame
		var problem: String = ""
		if book._found.text == before:
			problem = "A recipe learned must show on the open page."
		elif not book._rows[3].has_focus():
			problem = "The rebuilt page must keep the focused row."
		book.close()
		book.free()
		return problem)


func test_the_menu_and_the_guide_offer_it() -> String:
	if not InputMap.has_action(NotebookUI.ACTION) or not ActionsMenuUI.farm_actions().has(NotebookUI.ACTION):
		return "The farm's actions menu must have the notebook."
	if not ControlsGuideUI.listed_actions().has(NotebookUI.ACTION):
		return "The controls guide must list it."
	var dome: String = FileAccess.get_file_as_string("res://scripts/dome/dome_interior.gd")
	var farm: String = FileAccess.get_file_as_string("res://scripts/main_farm.gd")
	if not dome.contains("actions.append(NotebookUI.ACTION)") or not dome.contains("NotebookUI.new()") or not farm.contains("NotebookUI.new()"):
		return "The farm and the dome must both have the panel, and the dome's menu its row."
	var menu := ActionsMenuUI.new(ActionsMenuUI.farm_actions())
	var rows: Array[Dictionary] = menu.rows()
	menu.free()
	for row: Dictionary in rows:
		if row["action"] == NotebookUI.ACTION:
			return "" if row["heading"] == "PANELS" else "It belongs under PANELS, not %s." % row["heading"]
	return "The menu shows no row for it."
