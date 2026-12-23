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
			Notebook.COLONY: 4, Notebook.BLOCKS: 1, Notebook.REGISTER: 1 }  # A tamed hen: the hens are known too. The opened cache held two old standards.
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
			Notebook.ANIMALS: GameState.animal_group_ids().size() + DataManager.get_ids(Pets.TABLE, "species").size() - SpecialPets.companions().size() }  # what is for sale is no find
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


## Everything the farm can hold, so every row shows its found words.
func _find_all(farm: Node, player: String) -> void:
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
	var pets: Dictionary = {}
	for pet: Dictionary in DataManager.get_records(Pets.TABLE, "species"):
		pets[str(pet["id"])] = "tame"
	farm.player_pets[player] = { "owned": pets, "active": "", "help": false, "days": {} }
	for area_id: String in WalkArea.ids():
		var area: WalkArea = WalkArea.get_area(area_id)
		farm.walk_areas[area_id] = { "levers": [], "looted": area.caches.map(func(c: Dictionary) -> String: return str(c["id"])),
			"logs": area.logs.map(func(l: Dictionary) -> String: return str(l["id"])) }
	for piece: Dictionary in House.pieces():
		farm.decor_found[str(piece["id"])] = 1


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
