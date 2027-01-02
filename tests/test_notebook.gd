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
	if player == GUEST:
		farm.guest_ids["visitor"] = GUEST
		farm.next_player_number = 3
	NpcMoods.bond(farm, "bram", player, true).merge({"joked": 1, "heard": {"horn": 1}})
	farm.fish_log[player] = { "tilapia": { "count": 3, "best_cm": 31.5, "best_kg": 0.6, "best_stars": 2 } }
	farm.fish_bags[player] = { "tilapia": [[31.5, 0.6, 2, 1]] }
	farm.fish_next_id = 1
	Fishing.record_catch(farm, player, { "species": "pucker_dace", "length_cm": 14.2, "weight_kg": 0.03, "stars": 4 })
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
	# One more chapter. master_audit_passed alone fails the save check a guest join runs.
	_open_chapter(farm, "export")


func test_a_new_farm_is_all_question_marks() -> String:
	return await _on_a_new_farm(func() -> String:
		# A farm starts with the spider in the dome and the recipes of Cooking level 1.
		var starts: Dictionary = { Notebook.SPIDERS: 1, Notebook.RECIPES: 0, Notebook.STORY: 1, Notebook.COLONY: 1 }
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
			Notebook.COLONY: 4, Notebook.JOKES: 1, Notebook.BLOCKS: 1, Notebook.REGISTER: 1, Notebook.STORY: 1 }  # A tamed hen: the hens are known too. The opened cache held two old standards. The larder export opens one chapter.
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


func test_the_moon_shelf_is_personal_in_the_notebook() -> String:
	return await _on_a_new_farm(func() -> String:
		var id := DriftFinds.SOURCE + "royal_pea"
		GameState.action_counts.get_or_add(ME, {})[id] = {"count": 1, "xp": 12}
		if _row(Notebook.COLONY, id).get("name") != DriftFinds.spec("royal_pea").name:
			return "The pea never made it into the notebook."
		return "" if _row(Notebook.COLONY, id, GameState, GUEST).text == DriftFinds.word("book_hint", Shuttle.OWN) else "The guest should get the hint.")


func test_survey_nails_count_only_your_finds() -> String:
	return await _on_a_new_farm(func() -> String:
		var before: Array[int] = _count(Notebook.COLONY)
		GameState.survey_rows[ME] = { "total": 17, "complete": 4 }
		if _count(Notebook.COLONY) != [before[0] + 1, before[1]] or _count(Notebook.COLONY, GameState, GUEST) != before:
			return "The survey belongs to the player who found the nails."
		if _row(Notebook.COLONY, "survey_nails").text != "Nails found 17. Notes met 15 of 15. Days with all three 4.":
			return "Only the number of notes stops at fifteen."
		GameState.survey_rows[GUEST] = { "total": 2, "complete": 0 }
		return "" if _row(Notebook.COLONY, "survey_nails", GameState, GUEST).text == "Nails found 2. Notes met 2 of 15. Days with all three 0." else "Wrong guest survey.")


func test_the_totals_come_from_the_data() -> String:
	return await _on_a_new_farm(func() -> String:
		var spiders: int = GameState.CATCHABLE.size() + 1
		var want: Dictionary = { Notebook.FISH: Fishing.species_ids().size(), Notebook.SPIDERS: spiders,
			Notebook.RECIPES: Cooking.recipe_ids().size(), Notebook.BLOCKS: GaugeSet.size_count(),
			Notebook.ANIMALS: PetFetch.FINDS.size() + DataManager.get_ids(Pets.TABLE, "species").size() - SpecialPets.companions().size()
				+ 1 + GameState.animal_group_ids().size() + Meetings.KINDS.size() + Meetings.CAVES.size() + Meetings.ROOMS.size() + MoonMeetings.KINDS.size() + DataManager.get_ids(Pets.TABLE, "species").size() - SpecialPets.companions().size() }  # what is for sale is no find
		for page: StringName in want:
			if _count(page)[1] != want[page]:
				return "The %s page has %d rows, the data %d." % [page, _count(page)[1], want[page]]
		var chapters: int = DataManager.get_records(&"chapters", "chapters").size()
		if _count(Notebook.STORY)[1] != chapters:
			return "The story page has %d rows, the data %d." % [_count(Notebook.STORY)[1], chapters]
		var logs: int = ColonyRuin.logs_data()["logs"].size()  # Every place with logs, not only the ruin.
		var shown: int = 0
		for section: Dictionary in Notebook.sections(Notebook.COLONY, GameState, ME):
			if section.title == "CREW LOGS":
				shown += section.rows.size()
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
		for chapter: Dictionary in StoryChapters.all():
			hidden.append(str(chapter["title"]).to_lower())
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


func test_feeding_before_training_stays_in_the_notebook() -> String:
	return await _on_a_new_farm(func() -> String:
		GameState.feed_bin["husk_flakes"] = 2
		for id: String in ["dome_goat", "dome_rabbit"]:
			if _row(Notebook.ANIMALS, id).found or GameState.feed_animals(id, ME) != "":
				return "Expected to feed a new group: " + id
		for day: int in range(2, 10):
			GameState._step_animals_dawn(day)
		var problem := GameState.farm_from_dict(GameState.farm_to_dict())
		if problem != "":
			return problem
		for id: String in ["dome_goat", "dome_rabbit"]:
			if GameState.animal_trust(id) != 0 or not _row(Notebook.ANIMALS, id).found:
				return "The notebook lost a group fed at Taming 1: " + id
		return "")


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
		if book._sheet != book._sheets - 1 or book._sheets < 2:
			problem = "LB on the first page must open the last tab at its last sheet, not %d of %d." % [book._sheet + 1, book._sheets]
		# RB goes through every sheet of every tab, in order, and each row is written once.
		var seen: Array[StringName] = []
		for page: StringName in _page_ids():
			var names: Array[String] = []
			for guard: int in 40:
				book._unhandled_input(_pad(JOY_BUTTON_RIGHT_SHOULDER))
				if guard == 0:
					seen.append(book.current_page())
				if not book._tab_buttons[page].button_pressed or not book._tab_buttons[page].has_focus():
					problem = "The open tab must be %s, with the focus." % page
				for row: Control in book._rows:
					names.append((row.find_child("Name", false, false) as Label).text + "|" + (row.find_child("Text", false, false) as Label).text)
				if book._sheet >= book._sheets - 1:
					break
			var want: Array[String] = []
			for row: Dictionary in _rows(page):
				want.append("%s|%s" % [row["name"], row["text"]])
			if names != want:
				problem = "The %s sheets show %d rows, not its %d in order." % [page, names.size(), want.size()]
		if seen != _page_ids():
			problem = "RB must go through every page in order: %s" % [seen]
		book._unhandled_input(_press(&"ui_cancel"))
		if book.visible or RoverController.input_blocked or not before.has_focus():
			problem = "Cancel must close it, free the rover and give the focus back."
		book.free()
		before.free()
		return problem)


## On every sheet the D-pad goes from the tab down each page to the keys and CLOSE, and across the wire.
func test_a_pad_reaches_every_row() -> String:
	return await _on_a_new_farm(func() -> String:
		var book := NotebookUI.new()
		_tree().root.add_child(book)
		book.open()
		var problem: String = ""
		for page: StringName in _page_ids():
			book._select(page)
			for sheet: int in book._sheets:
				if sheet > 0:
					book._turn(1)
				var tab: Button = book._tab_buttons[page]
				tab.grab_focus()
				var seen: Array[Control] = []
				var at: Control = tab.find_valid_focus_neighbor(SIDE_BOTTOM)
				while at in book._rows and not at in seen:
					seen.append(at)
					var across: Control = at.find_valid_focus_neighbor(SIDE_RIGHT)
					if across == at and (book._rows[-1] as Control).position.x > at.position.x:
						problem = "%s, sheet %d: right must go across the wire." % [page, sheet + 1]
					if across != at and not across in seen:
						seen.append(across)
					at = at.find_valid_focus_neighbor(SIDE_BOTTOM)
				if at != book._back_button or at.find_valid_focus_neighbor(SIDE_BOTTOM) != book._close_button \
						or at.find_valid_focus_neighbor(SIDE_RIGHT) != book._on_button:
					problem = "%s, sheet %d: down the left page must end at the keys, not %s." % [page, sheet + 1, at]
				# A right page longer than the left one is reached by going down it.
				if not book._rows.is_empty():
					at = book._on_button.find_valid_focus_neighbor(SIDE_TOP)
					while at in book._rows:
						if not at in seen:
							seen.append(at)
						at = at.find_valid_focus_neighbor(SIDE_TOP)
				if at != tab or seen.size() != book._rows.size():
					problem = "%s, sheet %d: the D-pad reached %d of %d rows." % [page, sheet + 1, seen.size(), book._rows.size()]
		book.close()
		book.free()
		return problem)


## A skip or a landing that reaches this player while the book is open shows on the open page.
func test_skips_and_kites_refresh_the_open_page() -> String:
	return await _on_a_new_farm(func() -> String:
		var book := NotebookUI.new()
		_tree().root.add_child(book)
		book.open()
		var stale: Array[String] = []
		for changed: Signal in [GameState.skipping_changed, GameState.kites_changed]:
			book._dirty = false
			changed.emit()
			if not book._dirty:
				stale.append(changed.get_name())
			await _tree().process_frame
		book.close()
		book.free()
		return "" if stale.is_empty() else "The open book missed %s." % ", ".join(stale))


## A sheet turned with a row in focus keeps the place on the page.
func test_a_turn_keeps_the_row() -> String:
	return await _on_a_new_farm(func() -> String:
		var book := NotebookUI.new()
		_tree().root.add_child(book)
		book.open()
		book._rows[4].grab_focus()
		book._turn(1)
		var kept: bool = book._sheet == 1 and book._rows[4].has_focus()
		book._on_button.grab_focus()
		book._on_button.pressed.emit()
		var key_kept: bool = book._sheet == 2 and book._on_button.has_focus()
		book.close()
		book.free()
		return "" if kept and key_kept else "The turn must keep the row's place (%s), and the key its focus (%s)." % [kept, key_kept])


## With larger text (a scale of 1.25) a 1920 x 1080 screen has 1536 x 864 of room. Nothing written may
## run off its line, its page, or into the note and the stamp.
func test_the_panel_walk_and_the_fit() -> String:
	var problem: String = await PanelPad.new()._open_and_walk(NotebookUI.new(), "Field notebook")
	if problem != "":
		return problem
	return await _on_a_new_farm(func() -> String:
		var book := NotebookUI.new()
		_tree().root.add_child(book)
		var out: String = ""
		for found: bool in [false, true]:
			if found:
				_find_one_of_each(GameState, ME)
			book.open()
			if book._paper.size.x > 1536.0 or book._paper.size.y > 864.0:
				out = "The book is %s, too big for 1536 x 864." % book._paper.size
			for page: StringName in _page_ids():
				book._select(page)
				for sheet: int in book._sheets:
					if sheet > 0:
						book._turn(1)
					await _tree().process_frame
					for row: Control in book._rows:
						for label: Label in row.find_children("*", "Label", false, false):
							var needs: Vector2 = label.get_combined_minimum_size()
							if label.position.x + needs.x > row.size.x or label.position.y + needs.y > row.size.y + 2.0:
								out = "'%s' runs off its line." % label.text
					for side: int in 2:
						var heading: Label = book._leaves.find_child("Heading%d" % side, false, false) as Label
						var taken: Control = [book._found.get_parent(), book._stamp][side]
						if heading != null and heading.position.x + heading.get_combined_minimum_size().x > taken.position.x - 4.0:
							out = "The heading '%s' runs into what is beside it." % heading.text
			book.close()
		book.free()
		return out)


## The handwriting draws every character the notebook uses itself, so no word changes hand half way.
func test_the_handwriting_has_every_character() -> String:
	return await _on_a_new_farm(func() -> String:
		if not ResourceLoader.exists(NotebookUI.HAND_FONT) or not FileAccess.file_exists("res://assets/fonts/patrickhand/OFL.txt"):
			return "The handwriting font and its licence must both be there."
		var font: FontFile = load(NotebookUI.HAND_FONT) as FontFile
		var used: String = NotebookUI.HOW_TO_LINE + NotebookUI.BACK_TEXT + NotebookUI.ON_TEXT + NotebookUI.STAMP_TEXT.replace("\n", "")
		_find_one_of_each(GameState, ME)
		for page: StringName in _page_ids():
			for section: Dictionary in Notebook.sections(page, GameState, ME):
				used += str(section["title"]) + str(section["whose"])
				for row: Dictionary in section["rows"]:
					used += str(row["name"]) + str(row["text"])
		var missing: String = ""
		for character: String in used:
			if not font.has_char(character.unicode_at(0)) and not missing.contains(character):
				missing += character
		return "" if missing == "" else "The handwriting has no: %s" % missing)


## What is not found looks the same whatever it is: the sticker must not give it away.
func test_an_unfound_sticker_tells_nothing() -> String:
	return await _on_a_new_farm(func() -> String:
		var book := NotebookUI.new()
		_tree().root.add_child(book)
		var problem: String = ""
		GameState.fish_paid[ME] = {"note_0": true, "mine_ore": true}
		Fishing.record_catch(GameState, ME, {"species": "dust_bunny", "length_cm": 4.0, "weight_kg": 0.004, "stars": 2})
		book.open()
		for page: StringName in _page_ids():
			if NotebookUI.STICKERS[page].size() != Notebook.sections(page, GameState, ME).size():
				problem = "Each section of %s needs its sticker." % page
			book._select(page)
			var shown: Array[Dictionary] = _rows(page)
			for i: int in book._rows.size():
				var sticker := book._rows[i].find_children("*", "NotebookSticker", false, false)[0] as NotebookSticker
				if sticker._found != shown[i]["found"]:
					problem = "The sticker beside '%s' says otherwise." % shown[i]["name"]
		book.close()
		book.free()
		return problem)


## The drawing on the empty last page is the sticker of the section before it, not of one still to come.
func test_the_empty_page_repeats_the_last_sections_sticker() -> String:
	return await _on_a_new_farm(func() -> String:
		var book := NotebookUI.new()
		_tree().root.add_child(book)
		var problem: String = ""
		GameState.fish_paid[ME] = {}
		# The log may fill its last sheet. Then hold back one leaf of fish, so an empty page follows.
		var tables: Dictionary = DataManager._records[Fishing.TABLE]
		var all_fish: Dictionary = tables["species"]
		if NotebookUI.leaves(Notebook.sections(Notebook.FISH, GameState, ME)).size() % 2 == 0:
			var fewer: Dictionary = all_fish.duplicate()
			for id: StringName in Fishing.species_ids().slice(0, NotebookPaper.LINES):
				fewer.erase(id)
			tables["species"] = fewer
		book.open()
		book._select(Notebook.FISH)
		while book._sheet < book._sheets - 1:
			book._turn(1)
		var drawn: Array[Node] = book._leaves.find_children("*", "NotebookSticker", false, false)
		if drawn.size() != 1 or (drawn[0] as NotebookSticker)._kind != &"fish":
			problem = "The empty page after the fish should show a fish: %s" % [drawn.map(func(s: NotebookSticker) -> StringName: return s._kind)]
		tables["species"] = all_fish
		book.close()
		book.free()
		return problem)


## A bottle note and a mining find each add a section to the fish tab. Every row of it is drawn, with its sticker.
func test_the_fish_tab_draws_its_later_sections() -> String:
	return await _on_a_new_farm(func() -> String:
		var problem: String = ""
		for keys: Array in [["note_0"], ["mine_ore"], ["note_0", "note_1", "mine_ore", "mine_ice"], []]:
			if keys.is_empty():
				Fishing.record_catch(GameState, ME, {"species": "dust_bunny", "length_cm": 4.0, "weight_kg": 0.004, "stars": 2})
			GameState.fish_paid[ME] = {}
			for key: String in keys:
				GameState.fish_paid[ME][key] = true
			var book := NotebookUI.new()
			_tree().root.add_child(book)
			book.open()
			book._select(Notebook.FISH)
			var stickers: Array[StringName] = []
			var fry_heads: int = 0
			var fry_rows: int = 0
			for sheet: int in book._sheets:
				if sheet > 0:
					book._turn(1)
				for heading: Node in book._leaves.find_children("Heading*", "Label", false, false):
					fry_heads += int(heading.text == NotebookUI.sentence("SMALL FRY"))
				for row: Control in book._rows:
					stickers.append((row.find_children("*", "NotebookSticker", false, false)[0] as NotebookSticker)._kind)
					fry_rows += int((row.get_node(^"Name") as Label).text == "Dust bunny")
			var fish: int = stickers.count(&"fish")
			if stickers.size() != _rows(Notebook.FISH).size() or fish != stickers.size() - keys.size():
				problem = "%s: %d rows drawn of %d, %d with a fish." % [keys, stickers.size(), _rows(Notebook.FISH).size(), fish]
			var wanted: int = 1 if keys.is_empty() else 0
			if fry_heads != wanted or fry_rows != wanted:
				problem = "%s: %d Small fry headings and %d Dust bunny rows drawn, not %d." % [keys, fry_heads, fry_rows, wanted]
			book.close()
			book.free()
		return problem)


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


func test_webbing_keeps_the_same_rows() -> String:
	return await _on_a_new_farm(func() -> String:
		GameState.catch_species("cobalt_sentinel")
		var book := NotebookUI.new()
		_tree().root.add_child(book)
		book.open()
		book._select(Notebook.SPIDERS)
		book._rows[0].grab_focus()
		var row: int = book._rows[0].get_instance_id()
		var before: String = book._found.text
		for tick: int in 3:
			GameState.enclosures["cobalt_sentinel"]["molt_progress"] = 0.01 * (tick + 1)
			GameState.enclosures_changed.emit()
			await _tree().process_frame
		var problem: String = ""
		if book._rows[0].get_instance_id() != row or not book._rows[0].has_focus() or book._found.text != before:
			problem = "Webbing replaced the focused row or changed the tally."
		GameState.catch_species("banded_regolith_runner")
		await _tree().process_frame
		if book._found.text == before:
			problem = "A new species did not reach the open notebook."
		book.close()
		book.free()
		return problem)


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


## Everything the farm can hold, so every row shows its found words.
func _find_all(farm: Node, player: String) -> void:
	farm.fetch_books[player] = {"pets": {}, "finds": {}, "best": 12345, "total": 12345, "day": 1, "today": 1}
	for id: StringName in DataManager.get_ids(Pets.TABLE, "species"):
		farm.fetch_books[player].pets[String(id)] = true
	for item: String in PetFetch.FINDS:
		farm.fetch_books[player].finds[item] = true
	for id: String in Jokes.PEOPLE:
		var known: Dictionary = {}
		for key: String in Jokes.words(id).rows:
			known[key] = known.size()
		NpcMoods.bond(farm, id, player, true).merge({"joked": 5, "groan": 5, "heard": known}, true)
	farm.gnat_total = 10000000
	farm.gnat_books[player] = {"day": 2000000, "mask": 31, "seen": 15, "total": 10000000, "full": 2000000}
	farm.kite_books[player] = {"day": 0, "paid": 1, "won": Kites.designs().keys().filter(func(id: String) -> bool: return id != "hen")}
	farm.lamp_strings = {"total": 40, "players": {player: {"day": 14, "mask": 1, "count": 40, "neat": 40}}}
	farm.chimes = {"total": 40, "players": {player: {"day": 14, "mask": 1, "count": 40, "sets": 13}}}
	farm.crockery = {"shelf": Crockery.WARE.keys(), "counts": {player: 12}, "day": 1, "done": {}}
	farm.snow_play[player] = {"day": 1, "found": SnowPlay.FINDS, "angels": [], "friends": [], "built": 0}
	farm.old_shapes = {"day": 1, "done": {}, "found": OldShapes.NOTES.keys()}
	farm.slab_climbs[player] = {"total": 1200, "smooth": 123}
	farm.stray_cases = {"total": 40, "players": {player: {"day": 20, "mask": 3, "opened": 40, "clean": 12}}}
	farm.moon_play = {"day": 1, "jumps": {}, "ring": [], "bell": [], "record": {"who": player, "cm": 1234}}
	farm.bottle_post = {"total": 3, "readers": {player: PackedInt32Array([0, 1, 2])}}
	farm.false_weights = FalseWeight.record({}, player, 0, 0, "neat")
	for kind: String in DriftFinds.kinds(Shuttle.PHOBOS) + DriftFinds.kinds(Shuttle.DEIMOS) + DriftFinds.kinds(Shuttle.BELT) + DriftFinds.kinds(Shuttle.OUTER_MOONS) + DriftFinds.kinds(Shuttle.HULLABALOO) + DriftFinds.kinds(Shuttle.OWN):
		farm.action_counts.get_or_add(player, {})[DriftFinds.SOURCE + kind] = {"count": 1, "xp": 0}
	farm.suit_rows[player] = SuitPatches.record({}, 0, 0, true)
	farm.suits_mended = 1
	farm.sand_castles = {"players": {player: PackedInt32Array([40, 12, 511])}, "plots": {}}
	farm.survey_rows[player] = {"total": 15, "complete": 5, "days": {0: "012", 1: "120", 2: "201", 3: "012", 4: "120"}}
	farm.survey_total = 15
	farm.odd_socks = {"found": AiringCupboard.order(farm.world_seed), "day": 14}
	for id: StringName in Fishing.all_species_ids():
		Fishing.record_catch(farm, player, { "species": String(id), "length_cm": 188.8, "weight_kg": 88.88, "stars": 10 })
	for row: Dictionary in _rows(Notebook.SPIDERS):
		farm.enclosures[row["id"]] = { "molt_progress": 0.0, "molt_stage": 0, "exuvia_until_day": 0 }
	var known: Dictionary = {}
	for id: String in Cooking.recipe_ids():
		known[id] = 0
	farm.recipes_known[player] = known
	for id: String in farm.animal_group_ids():
		farm.animal_groups[id] = { "trust": 5, "fed_today": false, "unfed_streak": 0, "gifts": 0, "find_pending": false }
	for kind: String in Meetings.KINDS.keys() + Meetings.CAVES.keys() + Meetings.ROOMS.keys() + MoonMeetings.KINDS.keys():
		farm.action_counts.get_or_add(player, {})["meet_" + kind] = {"count": 1, "xp": 0}
	var pets: Dictionary = {}
	for pet: Dictionary in DataManager.get_records(Pets.TABLE, "species"):
		pets[str(pet["id"])] = "tame"
	farm.player_pets[player] = { "owned": pets, "active": "", "help": false, "days": {} }
	for area_id: String in WalkArea.ids():
		var area: WalkArea = WalkArea.get_area(area_id)
		farm.walk_areas[area_id] = { "levers": [], "looted": area.caches.map(func(c: Dictionary) -> String: return str(c["id"])),
			"logs": area.logs.map(func(l: Dictionary) -> String: return str(l["id"])) }
	for picture: Dictionary in StarPictures.pictures():
		farm.star_finds.get_or_add(player, []).append(picture.id)
	for paper: Dictionary in DataManager.get_records(&"shopping_lists", "lists"):
		farm.shopping_lists.append(paper.id)
	for piece: Dictionary in House.pieces():
		farm.decor_found[str(piece["id"])] = 1
	for id: String in ["trusted", "approx", "silk", "bearer", "breeder", "wild", "export"]:
		_open_chapter(farm, id)


## What the player sees at each text size: each row's words stay inside the row, clear of the
## row below and the page keys, and on their own page. Measured as laid out, not only by the least size.
func test_no_row_runs_over_on_any_page_at_any_text_size() -> String:
	return await _on_a_new_farm(func() -> String:
		var root: Window = _tree().root
		var prior: float = root.content_scale_factor
		var problems: Array[String] = []
		for full: bool in [false, true]:
			if full:
				_find_all(GameState, ME)
				for page: StringName in _page_ids():
					var count: Array[int] = _count(page)
					if page != Notebook.BLOCKS and count[0] != count[1]:
						problems.append("%s should be full, not %s." % [page, count])
				# The longest castle note shows once every shelf is full.
				for at: Vector2 in GameState.Castles.SITES:
					var cell := Terrain.cell_at(at)
					GameState.plantings[Vector3i(cell.x, 0, cell.y)] = {"crop_id": "dust_turnip"}
				var note: String = Notebook._castles(GameState, ME)[0].text
				if not note.contains("no room") or not note.contains("holes"):
					problems.append("The full shelves say '%s'." % note)
			for scale: float in GameSettings.TEXT_SIZES:
				root.content_scale_factor = scale
				var book := NotebookUI.new()
				root.add_child(book)
				book.open()
				for page: StringName in _page_ids():
					book._select(page)
					var seen: int = 0
					for sheet: int in book._sheets:
						if sheet > 0:
							book._turn(1)
						await _tree().process_frame
						seen += book._rows.size()
						_check_rows(book, "%s at %s" % [page, scale], problems)
					if seen != _count(page)[1]:
						problems.append("%s showed %d rows of %d." % [page, seen, _count(page)[1]])
				book.close()
				book.free()
		root.content_scale_factor = prior
		return "\n".join(problems.slice(0, 12)))


func _check_rows(book: NotebookUI, where: String, problems: Array[String]) -> void:
	for row: Control in book._rows:
		var side: int = 0 if row.position.x < NotebookPaper.page_at(1).x else 1
		var leaf := Rect2(NotebookPaper.page_at(side), NotebookPaper.PAGE)
		# The top of the next row's name, or of the page keys and the number at the foot.
		var below: float = minf(minf(book._back_button.position.y, book._on_button.position.y), book._number.position.y)
		for other: Control in book._rows:
			if is_equal_approx(other.position.x, row.position.x) and other.position.y > row.position.y:
				below = minf(below, other.position.y + (other.get_node("Name") as Control).position.y)
		for part: String in ["Name", "Text"]:
			var label := row.get_node(part) as Label
			var size: Vector2 = label.size.max(label.get_combined_minimum_size())
			var end: Vector2 = row.position + label.position + size
			if label.get_visible_line_count() < label.get_line_count():
				problems.append("%s: '%s' hides a line." % [where, label.text])
			if end.x > row.position.x + row.size.x or end.x > leaf.end.x:
				problems.append("%s: '%s' runs off the page." % [where, label.text])
			if end.y > below:
				problems.append("%s: '%s' runs %.1f into what is below." % [where, label.text, end.y - below])


## Opens one chapter through the farm's own fields. A bare passed flag fails the save check a guest
## join runs, so the silk chapter carries a real audit and the export a larder the save accepts.
func _open_chapter(farm: Node, id: String) -> void:
	match id:
		"trusted":
			if not StoryChapters.is_open(farm, id):
				farm.change_credibility(30 - int(farm.credibility))
		"approx":
			var state: Dictionary = CertaintyCase.begin(1)
			state["heard"] = true
			state[CollapseCase.KEY] = { "day": 12, "folded": 0, "at_door": {} }
			farm.certainty_state = state
		"silk":
			farm.master_audit_passed = true
			farm.master_audit = { "status": "passed", "start_day": 1, "days_done": 2, "cooldown_until": 0, "passed_day": 1 }
		"bearer":
			farm.line_state["bearer"] = 4
		"breeder":
			farm.burrow_end_state["signed"] = 9
		"wild":
			farm.burrow_end_state["sign"] = 11
		"export":
			farm.larder_state["stage"] = 7
			farm.larder_state["crate"] = "consumed"
			farm.larder_state["released_day"] = 0
			farm.larder_state["harvests_taken"] = 1


const _NO_ART: String = "res://assets/ui/chapters_missing_for_test"


func _tap_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	_tree().root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	_tree().root.push_input(event)


func _tap_pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	_tree().root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	_tree().root.push_input(event)


func _click_at(control: Control) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = control.get_global_rect().get_center()
	event.global_position = event.position
	event.pressed = true
	_tree().root.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	_tree().root.push_input(event, true)


func _story_row(book: NotebookUI, id: String) -> Control:
	for row: Control in book._rows:
		if str(row.get_meta(&"story_id", "")) == id:
			return row
	return null


func _card_up() -> ChapterCard:
	return _tree().get_first_node_in_group(ChapterCard.GROUP) as ChapterCard


## Puts the pictures aside, opens a book at `page`, runs `body`, then frees whatever is left.
func _with_story_book(page: StringName, body: Callable) -> String:
	var pics: String = ChapterCard.pictures_dir
	ChapterCard.pictures_dir = _NO_ART
	var book := NotebookUI.new()
	book._page = page
	_tree().root.add_child(book)
	book.open()
	var problem: String = await body.call(book)
	if is_instance_valid(book) and book.is_inside_tree():
		if book.visible:
			book.close()
		book.free()
	var left: Node = _card_up()
	if left != null:
		if problem == "":
			problem = "A chapter card was left in the tree."
		left.free()
	ChapterCard.pictures_dir = pics
	return problem


## Nine tabs, and the words of each one sit inside it, at every text size. The book itself
## stays one size.
func test_nine_tabs_fit_at_every_text_size() -> String:
	return await _tabs_fit(9)


## Whoever has seen the deep water has a tenth tab.
func test_ten_tabs_fit_at_every_text_size() -> String:
	return await _tabs_fit(10)


func _tabs_fit(count: int) -> String:
	return await _on_a_new_farm(func() -> String:
		if count == 10:
			GameState.fish_paid[ME] = {"deep_seen": true}
		if Notebook.PAGES.size() != 9 or NotebookUI.TAB_COLOURS.size() != 9:
			return "The book needs nine tabs and nine colours, not %d and %d." % [Notebook.PAGES.size(), NotebookUI.TAB_COLOURS.size()]
		var root: Window = _tree().root
		var prior: float = root.content_scale_factor
		var problem: String = ""
		for scale: float in GameSettings.TEXT_SIZES:
			root.content_scale_factor = scale
			var book := NotebookUI.new()
			root.add_child(book)
			book.open()
			await _tree().process_frame
			if book._paper.size != NotebookPaper.SIZE:
				problem = "At text size %s the book is %s, not %s." % [scale, book._paper.size, NotebookPaper.SIZE]
			var tabs: HBoxContainer
			for child: Node in book._paper.get_children():
				if child is HBoxContainer:
					tabs = child as HBoxContainer
			if tabs == null:
				problem = "The tabs are missing."
			elif tabs.get_child_count() != count:
				problem = "The book has %d tabs, not %d." % [tabs.get_child_count(), count]
			else:
				var edge: float = -1.0
				for button: Node in tabs.get_children():
					var tab := button as Button
					var right: float = tabs.position.x + tab.position.x + tab.size.x
					if right > book._paper.size.x + 0.5:
						problem = "At %s the %s tab ends at %.0f, past the book." % [scale, tab.text, right]
					if tab.position.x < edge:
						problem = "At %s the %s tab overlaps the one before it." % [scale, tab.text]
					edge = tab.position.x + tab.size.x
					var font: Font = tab.get_theme_font(&"font")
					var wide: float = font.get_string_size(tab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tab.get_theme_font_size(&"font_size")).x
					if wide > tab.size.x + 0.5:
						problem = "At %s the words '%s' are wider than the tab." % [scale, tab.text]
			book.close()
			book.free()
			if problem != "":
				break
		root.content_scale_factor = prior
		return problem)


## A farm with only the first chapter open shows that title, and none of the others.
func test_a_closed_chapter_stays_hidden() -> String:
	return await _on_a_new_farm(func() -> String:
		return await _with_story_book(Notebook.STORY, func(book: NotebookUI) -> String:
			var titles: int = 0
			var words: String = ""
			for label: Node in book._leaves.find_children("*", "Label", true, false):
				var text: String = (label as Label).text
				words += text + "\n"
				if label.name == &"Name" and text != Notebook.UNKNOWN:
					titles += 1
			if titles != 1:
				return "One chapter is open, and the page shows %d titles." % titles
			for chapter: Dictionary in StoryChapters.all():
				if str(chapter["id"]) == "arrival":
					if not words.contains(str(chapter["title"])) or not words.contains(str(chapter["line"])):
						return "The open chapter's own words are missing."
					continue
				if words.contains(str(chapter["title"])) or words.contains(str(chapter["line"])):
					return "A closed chapter shows on the page: %s" % chapter["id"]
			return ""))


## A found story row opens its card by key, pad and click. Anything else opens nothing.
func test_a_found_row_opens_its_card() -> String:
	return await _on_a_new_farm(func() -> String:
		return await _with_story_book(Notebook.STORY, func(book: NotebookUI) -> String:
			var arrival: Control = _story_row(book, "arrival")
			var closed: Control = _story_row(book, "trusted")
			if arrival == null or closed == null:
				return "The story page has no row for arrival and trusted."
			if arrival.mouse_default_cursor_shape != Control.CURSOR_POINTING_HAND:
				return "An open chapter's row must show the hand."
			if closed.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND:
				return "A closed chapter's row must not show the hand."
			arrival.grab_focus()
			_tap_key(KEY_ENTER)
			var card: ChapterCard = _card_up()
			if card == null or card.chapter_id != "arrival":
				return "Enter on an open chapter must open its card."
			card.step(0.2)
			_tap_key(KEY_ENTER)
			if _card_up() != card or card.chapter_id != "arrival":
				return "The press in the first moment must not close the card or open another."
			card.step(0.3)
			_tap_key(KEY_ENTER)
			await _tree().process_frame
			if _card_up() != null:
				return "The press that closed the card opened it again."
			if not arrival.has_focus():
				return "Closing the card must return to its row."
			arrival.grab_focus()
			_tap_pad(JOY_BUTTON_A)
			card = _card_up()
			if card == null or card.chapter_id != "arrival":
				return "Pad A on an open chapter must open its card."
			card.step(ChapterCard.GUARD_S)
			_tap_pad(JOY_BUTTON_A)
			await _tree().process_frame
			await _tree().process_frame
			_click_at(arrival)
			card = _card_up()
			if card == null or card.chapter_id != "arrival":
				return "A click on an open chapter must open its card."
			card.step(0.2)
			_click_at(arrival)
			if _card_up() != card:
				return "A second press while a card is up must leave that one card."
			card.step(ChapterCard.GUARD_S)
			card.close()
			await _tree().process_frame
			closed.grab_focus()
			_tap_key(KEY_ENTER)
			_click_at(closed)
			if _card_up() != null:
				return "A closed chapter must not open a card."
			book._select(Notebook.FISH)
			await _tree().process_frame
			if book._rows.is_empty():
				return "The fish page has no row to press."
			book._rows[0].grab_focus()
			_tap_key(KEY_ENTER)
			_tap_pad(JOY_BUTTON_A)
			_click_at(book._rows[0])
			return "" if _card_up() == null else "A row on another page must not open a card."))


## Closing the card returns to its row. A second cancel closes the book and gives the rover back.
func test_closing_the_card_returns_to_its_row() -> String:
	return await _on_a_new_farm(func() -> String:
		var before := Button.new()
		_tree().root.add_child(before)
		before.grab_focus()
		var was_blocked: bool = RoverController.input_blocked
		var problem: String = await _with_story_book(Notebook.STORY, func(book: NotebookUI) -> String:
			var row: Control = _story_row(book, "arrival")
			row.grab_focus()
			_tap_key(KEY_ENTER)
			var card: ChapterCard = _card_up()
			if card == null:
				return "The row did not open its card."
			card.step(ChapterCard.GUARD_S)
			_tap_key(KEY_ESCAPE)
			await _tree().process_frame
			if not book.visible or book.current_page() != Notebook.STORY or not RoverController.input_blocked:
				return "Closing the card must leave the book open on the same page, with the rover held."
			if not row.has_focus():
				return "The focus must come back to the row the card came from."
			_tap_key(KEY_ESCAPE)
			if book.visible or RoverController.input_blocked != was_blocked or not before.has_focus():
				return "A second cancel must close the book and give the focus and the rover back."
			return "")
		before.free()
		return problem)


## A rebuild while the card is up keeps the card in front. Afterwards the same chapter's row,
## or the open tab when that row is not on the sheet, has the focus.
func test_a_rebuild_under_the_card_keeps_the_card() -> String:
	return await _on_a_new_farm(func() -> String:
		_open_chapter(GameState, "trusted")
		return await _with_story_book(Notebook.STORY, func(book: NotebookUI) -> String:
			var row: Control = _story_row(book, "trusted")
			if row == null or (row.get_node("Name") as Label).text == Notebook.UNKNOWN:
				return "Trusted must be open before its card."
			row.grab_focus()
			_tap_key(KEY_ENTER)
			var card: ChapterCard = _card_up()
			if card == null or card.chapter_id != "trusted":
				return "The trusted row did not open its card."
			var page: StringName = book.current_page()
			var sheet: int = book._sheet
			GameState.change_credibility(1)
			await _tree().process_frame
			if _card_up() != card or _tree().root.get_viewport().gui_get_focus_owner() != card._continue:
				return "A rebuild must leave the focus on the card."
			for control: Control in book._tab_buttons.values() + book._rows + [book._back_button, book._on_button, book._close_button]:
				if control.focus_mode != Control.FOCUS_NONE or control.mouse_filter != Control.MOUSE_FILTER_IGNORE:
					return "Nothing in the book may be reached while the card is up."
			_tap_pad(JOY_BUTTON_LEFT_SHOULDER)
			_tap_pad(JOY_BUTTON_RIGHT_SHOULDER)
			card.step(0.2)
			_tap_key(KEY_ESCAPE)
			if book.current_page() != page or book._sheet != sheet or not book.visible or _card_up() != card:
				return "LB, RB and cancel must not reach the book while the card is up."
			card.step(ChapterCard.GUARD_S)
			# The rebuild is already done, so closing focuses the new row with this id.
			_tap_key(KEY_ENTER)
			await _tree().process_frame
			var again: Control = _story_row(book, "trusted")
			if again == null or not again.has_focus() or again == row:
				return "After the rebuild, the new row with the same chapter must have the focus."
			again.grab_focus()
			_tap_key(KEY_ENTER)
			card = _card_up()
			if card == null:
				return "The row must open its card again."
			# The sheet this card came from is gone. The open tab takes the focus.
			book._select(Notebook.FISH)
			if _card_up() != card or _tree().root.get_viewport().gui_get_focus_owner() != card._continue:
				return "Turning away under the card must not take its focus."
			card.step(ChapterCard.GUARD_S)
			card.close()
			GameState.larder_changed.emit()
			await _tree().process_frame
			if not book._tab_buttons[Notebook.FISH].has_focus():
				return "With the chapter's row off this sheet, the open tab must take the focus."
			if _card_up() != null or book.current_page() != Notebook.FISH:
				return "Closing the card must leave the book on the page it was turned to."
			return ""))


## Freeing or closing the book while a card is over it gives the rover back and leaves no card.
func test_closing_the_book_over_a_card_frees_both() -> String:
	return await _on_a_new_farm(func() -> String:
		var pics: String = ChapterCard.pictures_dir
		ChapterCard.pictures_dir = _NO_ART
		var problem: String = ""
		var was_blocked: bool = RoverController.input_blocked
		var book := NotebookUI.new()
		book._page = Notebook.STORY
		_tree().root.add_child(book)
		book.open()
		_story_row(book, "arrival").grab_focus()
		_tap_key(KEY_ENTER)
		if _card_up() == null:
			problem = "The card did not open."
		elif not QuestsUI.other_panel_open(_tree()) or not QuestsUI.other_panel_open(_tree(), book):
			problem = "A panel check must see the book and the card over it."
		else:
			var watch := ChapterWatch.new()
			_tree().root.add_child(watch)
			watch.step(1.5)
			if watch._quiet_s != 0.0 or is_instance_valid(watch._card):
				problem = "No card may offer itself while the book is open."
			book.close()
			watch.step(0.1)
			if watch._quiet_s != 0.0:
				problem = "The quiet wait must start again from nothing once the book closes."
			watch.free()
			if problem == "" and (book.visible or RoverController.input_blocked != was_blocked or _card_up() != null):
				problem = "Closing the book over a card must close both and give the rover back."
		if is_instance_valid(book) and book.is_inside_tree():
			book.free()
		# Torn down with the card still up: the rover is as it was, and no card remains.
		if problem == "":
			book = NotebookUI.new()
			book._page = Notebook.STORY
			_tree().root.add_child(book)
			book.open()
			_story_row(book, "arrival").grab_focus()
			_tap_key(KEY_ENTER)
			if _card_up() == null or _card_up().get_parent() != book:
				problem = "The card must be inside the book."
			else:
				book.free()
				if RoverController.input_blocked != was_blocked or _card_up() != null:
					problem = "Freeing the book over a card must free the card and give the rover back."
		# A book of its own, freed once closed, takes its card with it.
		if problem == "":
			var holder := Node.new()
			_tree().root.add_child(holder)
			book = NotebookUI.open_at(holder, Notebook.STORY)
			await _tree().process_frame
			_story_row(book, "arrival").grab_focus()
			_tap_key(KEY_ENTER)
			if _card_up() == null:
				problem = "A book opened on its own must still open a card."
			else:
				book.close()
				await _tree().process_frame
				if holder.get_child_count() != 0 or _card_up() != null or RoverController.input_blocked != was_blocked:
					problem = "Closing that book must leave nothing behind."
			holder.free()
		var left: Node = _card_up()
		if left != null:
			if problem == "":
				problem = "A chapter card was left in the tree."
			left.free()
		ChapterCard.pictures_dir = pics
		return problem)


## Opening the page, and a card from it, does not mark a chapter seen.
func test_the_story_page_marks_nothing_seen() -> String:
	return await _on_a_new_farm(func() -> String:
		var path: String = QuestSeen.path
		var existed: bool = FileAccess.file_exists(path)
		var before: PackedByteArray = FileAccess.get_file_as_bytes(path) if existed else PackedByteArray()
		var arrival_seen: bool = QuestSeen.chapter_seen("arrival")
		var silk_seen: bool = QuestSeen.chapter_seen("silk")
		var problem: String = await _with_story_book(Notebook.STORY, func(book: NotebookUI) -> String:
			_story_row(book, "arrival").grab_focus()
			_tap_key(KEY_ENTER)
			var card: ChapterCard = _card_up()
			if card == null:
				return "The card did not open."
			card.step(ChapterCard.GUARD_S)
			card.close()
			await _tree().process_frame
			return "")
		var after_exists: bool = FileAccess.file_exists(path)
		var after: PackedByteArray = FileAccess.get_file_as_bytes(path) if after_exists else PackedByteArray()
		if problem == "" and (existed != after_exists or before != after):
			problem = "The story page must not change what has been seen."
		if problem == "" and (QuestSeen.chapter_seen("arrival") != arrival_seen or QuestSeen.chapter_seen("silk") != silk_seen):
			problem = "Opening a card from the book must not mark the chapter seen."
		if problem == "" and (arrival_seen or silk_seen):
			problem = "This farm had a chapter marked seen before the page was opened."
		return problem)


## Each chapter signal, raised the way the farm raises it, fills that row while the page is open.
## Writing the field does not raise the signal, except credibility, which moves through its own call.
func test_the_story_page_follows_the_farm() -> String:
	return await _on_a_new_farm(func() -> String:
		return await _with_story_book(Notebook.STORY, func(book: NotebookUI) -> String:
			var trusted: Dictionary = StoryChapters.record_of("trusted")
			var approx: Dictionary = StoryChapters.record_of("approx")
			var silk: Dictionary = StoryChapters.record_of("silk")
			var export: Dictionary = StoryChapters.record_of("export")
			if (_story_row(book, "trusted").get_node("Name") as Label).text != Notebook.UNKNOWN:
				return "Trusted starts closed."
			GameState.change_credibility(30 - int(GameState.credibility))
			await _tree().process_frame
			if (_story_row(book, "trusted").get_node("Name") as Label).text != str(trusted["title"]):
				return "Trust must show its title once the farm raises it."
			var state: Dictionary = CertaintyCase.begin(1)
			state["heard"] = true
			state[CollapseCase.KEY] = { "day": 12, "folded": 0, "at_door": {} }
			GameState.certainty_state = state
			await _tree().process_frame
			if (_story_row(book, "approx").get_node("Name") as Label).text != Notebook.UNKNOWN:
				return "The page must wait for the certainty signal."
			GameState.certainty_changed.emit()
			await _tree().process_frame
			if (_story_row(book, "approx").get_node("Name") as Label).text != str(approx["title"]):
				return "The answered call must show its title on the open page."
			GameState.master_audit_passed = true
			GameState.master_audit = { "status": "passed", "start_day": 1, "days_done": 2, "cooldown_until": 0, "passed_day": 1 }
			await _tree().process_frame
			if (_story_row(book, "silk").get_node("Name") as Label).text != Notebook.UNKNOWN:
				return "The page must wait for the audit signal."
			GameState.oirm_changed.emit()
			await _tree().process_frame
			if (_story_row(book, "silk").get_node("Name") as Label).text != str(silk["title"]):
				return "A passed audit must show its title on the open page."
			GameState.larder_state["stage"] = 7
			GameState.larder_state["crate"] = "consumed"
			GameState.larder_state["released_day"] = 0
			GameState.larder_state["harvests_taken"] = 1
			await _tree().process_frame
			if (_story_row(book, "export").get_node("Name") as Label).text != Notebook.UNKNOWN:
				return "The page must wait for the larder signal."
			GameState.larder_changed.emit()
			await _tree().process_frame
			if (_story_row(book, "export").get_node("Name") as Label).text != str(export["title"]):
				return "A sealed export must show its title on the open page."
			GameState.line_state["bearer"] = 4
			GameState.line_changed.emit()
			GameState.burrow_end_state["signed"] = 9
			GameState.burrow_end_state["sign"] = 11
			await _tree().process_frame
			if (_story_row(book, "bearer").get_node("Name") as Label).text != str(StoryChapters.record_of("bearer")["title"]):
				return "A named Standard-Bearer must show its title on the open page."
			GameState.burrow_end_changed.emit()
			await _tree().process_frame
			for id: String in ["breeder", "wild"]:
				if (_story_row(book, id).get_node("Name") as Label).text != str(StoryChapters.record_of(id)["title"]):
					return "%s must show its title on the open page." % id
			GameState.burrow_end_state["sign"] = 0
			GameState.burrow_end_changed.emit()
			await _tree().process_frame
			return "" if (_story_row(book, "wild").get_node("Name") as Label).text == Notebook.UNKNOWN else "A sign taken down must close its row."))


## A guest's copy has all the host's chapters, and opening one sends no command.
func test_a_guest_sees_the_story_and_sends_nothing() -> String:
	return await _on_a_new_farm(func() -> String:
		_open_chapter(GameState, "export")
		var guest: Node = GameStateScript.new()
		guest.local_player_id = GUEST
		guest._set_up_farm(7)
		var guest_before: bool = FarmCommands.guest
		var remote_before: Callable = FarmCommands.remote
		FarmCommands.guest = true
		var problem: String = FarmSync.join(FarmSync.capture(GameState), guest)
		if problem == "" and Notebook.sections(Notebook.STORY, guest, GUEST) != Notebook.sections(Notebook.STORY, GameState, GUEST):
			problem = "A guest's story page is not the host's."
		if problem == "" and _rows(Notebook.STORY, guest, GUEST).size() != StoryChapters.all().size():
			problem = "A guest must see every chapter."
		var sent: Array[StringName] = []
		FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
			sent.append(action)
			return ""
		if problem == "":
			problem = await _with_story_book(Notebook.STORY, func(book: NotebookUI) -> String:
				_story_row(book, "arrival").grab_focus()
				_tap_key(KEY_ENTER)
				if _card_up() == null:
					return "The guest's open book did not open the card."
				return "" if sent.is_empty() else "Opening the story sent %s." % [sent])
		if problem == "" and not sent.is_empty():
			problem = "Opening the story sent %s." % [sent]
		guest.free()
		FarmCommands.guest = guest_before
		FarmCommands.remote = remote_before
		return problem)


func test_the_suit_count_reads_right_for_one() -> String:
	var rows: Dictionary = GameState.suit_rows.duplicate(true)
	var one_row: Dictionary = SuitPatches.record({}, 0, 0, true)
	GameState.suit_rows[ME] = one_row
	var one: Dictionary = Notebook._suits(GameState, ME)[0]
	GameState.suit_rows[ME] = SuitPatches.record(one_row, 0, 1, false)
	var two: Dictionary = Notebook._suits(GameState, ME)[0]
	GameState.suit_rows = rows
	if one.name != "1 suit mended" or one.text != "1 neat, 1 of 12 tags":
		return "One suit reads '%s' / '%s'." % [one.name, one.text]
	return "" if two.name == "2 suits mended" else "Two suits read '%s'." % two.name
