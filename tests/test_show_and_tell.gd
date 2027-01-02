extends "res://tests/coop_farm.gd"

const State := preload("res://tests/test_planboard_kestrel_ui.gd")
const Book := preload("res://tests/test_notebook.gd")
const Sizes := preload("res://tests/test_text_size.gd")
const Talks := preload("res://tests/test_conversation_ui.gd")
const ME: String = "player_1"
const OTHER: String = "player_2"
const SPIDER: String = "tarantulas:curlyhair"
const CLAW: String = "fish:red_claw_crayfish"
const SHOW: String = "Show them something"


func _catch(farm: Node, who: String) -> void:
	farm.fish_log[who] = {"red_claw_crayfish": {"count": 1, "best_cm": 10.0, "best_kg": 0.12, "best_stars": 2}}


func test_words() -> String:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/show_and_tell.json"))
	var problem: String = ShowAndTell.problem(raw)
	if problem != "":
		return problem
	var spare: Array = ShowAndTell.catalog.keys().filter(func(key: String) -> bool: return not raw.bram.things.has(key) and key != raw.bram.favorite).slice(0, 3)
	for change: Callable in [
		func(d: Dictionary) -> void: for key: String in d.bram.things.keys().slice(3): d.bram.things.erase(key),
		func(d: Dictionary) -> void: for key: String in spare: d.bram.things[key] = "Hello.",
		func(d: Dictionary) -> void: d.bram.things.erase(d.bram.things.keys()[0]); d.bram.things[d.bram.favorite] = "Hello.",
		func(d: Dictionary) -> void: d["nobody"] = d.bram,
		func(d: Dictionary) -> void: d.erase("lin"),
		func(d: Dictionary) -> void: d.bram.erase("fish"),
		func(d: Dictionary) -> void: d.bram.favorite = "fish:pucker_dace",
		func(d: Dictionary) -> void: d.bram.things["animals:bad"] = "Hello.",
		func(d: Dictionary) -> void: d.bram.reply = "x".repeat(141),
		func(d: Dictionary) -> void: d.bram.remember = " ",
	]:
		var bad: Dictionary = raw.duplicate(true)
		change.call(bad)
		if ShowAndTell.problem(bad) == "":
			return "Bad copy passed: " + str(change)
	for npc: String in NpcMoods.IDS:
		var words: Dictionary = raw[npc]
		for id: String in words.things:
			if ShowAndTell.reply(npc, id, {}) != words.things[id]:
				return npc + " missed " + id
		if ShowAndTell.reply(npc, words.favorite, {}) != words.reply:
			return npc + " missed their favorite"
	return "" if ShowAndTell.reply("bram", SPIDER, {}) == raw.bram.tarantulas else "Missing fallback."


func test_unshown_first() -> String:
	return await State.new()._with_state(func() -> String:
		GameState.npc_bonds.clear()
		_catch(GameState, OTHER)
		GameState.shopping_lists.assign(["plant", "soup", "guest", "dog", "ladder"])
		var first: Array = ShowAndTell.choices(GameState, "bram", ME).keys()
		if first.size() != 4 or first != ShowAndTell.choices(GameState, "bram", ME).keys():
			return "The list changed on reopening."
		GameClock.elapsed_days += 1
		var next: Array = ShowAndTell.choices(GameState, "bram", ME).keys()
		if next == first:
			return "The day didn't turn the page."
		var own: Dictionary = NpcMoods.bond(GameState, "bram", ME, true)
		own.shown = {next[0]: 0}
		for day: int in 12:
			var choices: Dictionary = ShowAndTell.choices(GameState, "bram", ME)
			if choices.has(next[0]):
				return "A repeat displaced a new find."
			for id: String in choices:
				if id != SPIDER and id.trim_prefix("colony:") not in GameState.shopping_lists:
					return "Offered an unknown find: " + id
			GameClock.elapsed_days += 1
		GameState.shopping_lists.assign(["plant"])
		own.shown = {SPIDER: 0}
		if ShowAndTell.choices(GameState, "bram", ME).keys() != ["colony:plant", SPIDER]:
			return "Repeat must come last."
		# A fish and an animal that are new must come before every repeat.
		_catch(GameState, ME)
		GameState.player_pets[ME] = {"owned": {"hen": "tame"}, "active": "", "help": false, "days": {}}
		var found: Dictionary = ShowAndTell.entries(GameState, ME)
		var animal: String = (found.keys().filter(func(key: String) -> bool: return key.begins_with("animals:")) + [""])[0]
		if not found.has(CLAW) or animal == "" or not found.has(SPIDER) or found.size() < 5:
			return "Setup: a fish, an animal, a spider and more should be found."
		own.shown = {}
		for key: String in found:
			if key != CLAW and key != animal:
				own.shown[key] = own.shown.size() + 1
		var want: Array = [animal, CLAW]
		want.sort()
		var fresh: Array = ShowAndTell.choices(GameState, "bram", ME).keys()
		var head: Array = fresh.slice(0, 2)
		head.sort()
		if head != want or fresh.size() != 4:
			return "Unshown fish and animal must come first: " + str(fresh)
		return "")


func test_host_checks_notebook() -> String:
	return await State.new()._with_state(func() -> String:
		_catch(GameState, OTHER)
		GameState.robots["bot"] = {}
		var before: Dictionary = GameState.farm_to_dict()
		for ask: Array in [["bram", CLAW, ME], ["bram", "animals:curlyhair", ME], ["bram", "bad", ME],
				["unknown", SPIDER, ME], ["tibby", SPIDER, ME], ["bram", SPIDER, GameState.MANAGER_ID], ["bram", SPIDER, "bot"]]:
			if GameState.npc_show(ask[0], ask[1], ask[2]) == "":
				return "Accepted " + str(ask)
		FarmCommands.guest = true
		var error: String = GameState.npc_show("bram", SPIDER, ME)
		FarmCommands.guest = false
		return "" if error != "" and GameState.farm_to_dict() == before else "A refusal changed the farm.")


func test_once_a_day_and_first_time_only() -> String:
	return await State.new()._with_state(func() -> String:
		_catch(GameState, ME)
		var xp: int = int(DataManager.get_record(&"skills", "show_npc", "xp_sources").xp)
		if xp <= 0 or xp >= int(DataManager.get_record(&"skills", "gift_npc", "xp_sources").xp):
			return "Expected less XP than a gift."
		var words: Dictionary = DataManager.get_value(ShowAndTell.TABLE, "bram")
		var own: Dictionary = NpcMoods.bond(GameState, "bram", ME, true)
		var before: Dictionary = GameState.farm_to_dict()
		if Book.new()._row(Notebook.FISH, "red_claw_crayfish").has("favorite") or ShowAndTell.reply("bram", CLAW, own) != words.reply:
			return "Favorite spoiled or missed."
		if GameState.npc_show("bram", CLAW, ME) != "" or own.friendship != 1 or GameState.skill_xp("relationships", ME) != xp:
			return "First show didn't pay."
		if GameState.npc_show("bram", SPIDER, ME) == "" or own.friendship != 1 or GameState.skill_xp("relationships", ME) != xp:
			return "Second show accepted or paid today."
		if not ShowAndTell.choices(GameState, "bram", ME).is_empty() or Book.new()._row(Notebook.FISH, "red_claw_crayfish").get("favorite") != "Bram's favorite":
			return "Daily list or notebook mark wrong."
		for field: String in ["credits", "fish_log", "fish_bags", "quest_points", "tools"]:
			if GameState.farm_to_dict().get(field) != before.get(field):
				return "Changed " + field
		GameClock.elapsed_days += 1
		if ShowAndTell.reply("bram", CLAW, own) != words.remember or GameState.npc_show("bram", CLAW, ME) != "":
			return "Didn't remember."
		if GameState.npc_show("bram", SPIDER, ME) == "" or own.friendship != 1 or GameState.skill_xp("relationships", ME) != xp:
			return "Repeat paid or left a turn."
		GameClock.elapsed_days += 1
		NpcMoods.add_friendship(own, NpcMoods.MAX_GAIN, GameClock.get_day_index())
		var capped: int = own.friendship
		if GameState.npc_show("bram", SPIDER, ME) != "" or own.friendship != capped or GameState.skill_xp("relationships", ME) != 2 * xp:
			return "Daily friendship cap or new XP wrong."
		return "")


func test_history_load() -> String:
	return await State.new()._with_state(func() -> String:
		NpcMoods.bond(GameState, "bram", ME, true).shown = {SPIDER: 0}
		var save: Dictionary = GameState.farm_to_dict()
		save.npc_bonds = JSON.parse_string(JSON.stringify(save.npc_bonds))
		if GameState.farm_from_dict(save) != "" or not GameState.npc_bonds[ME].bram.shown[SPIDER] is int:
			return "Lost day zero on load."
		var huge: Dictionary = {}
		for i: int in ShowAndTell.MAX_SHOWN + 1:
			huge["fish:k%d" % i] = i
		for value: Variant in [huge, [], null, {"unknown": 1}, {SPIDER: -1}, {SPIDER: 1.5}, {SPIDER: true}, {SPIDER: 0, CLAW: 0}]:
			save.npc_bonds[ME].bram.shown = value
			if not GameState.farm_from_dict(save).contains("shown") or GameState.npc_bonds[ME].bram.shown != {SPIDER: 0}:
				return "Bad history wasn't refused whole: " + str(value)
		save.npc_bonds[ME].bram.erase("shown")
		if GameState.farm_from_dict(save) != "" or GameState.npc_bonds != NpcMoods.clean(save.npc_bonds):
			return "Old bond changed on load."
		return GameState.npc_show("bram", SPIDER, ME))


func test_guest_and_late_join() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		for link: Dictionary in _host_end._links.values():
			link.tokens = float(CoopSession.BURST)
		_catch(farm, ME)
		farm.player_pets[ME] = {"owned": {"hen": "tame"}, "active": "", "help": false, "days": {}}
		if _works(guest, &"npc_show", ["lin", "animals:hen"]) == "":
			return "Guest borrowed the host's pet."
		if _works(guest, &"npc_show", ["bram", CLAW]) == "" or _works(guest, &"npc_show", ["bram", CLAW, ME]) == "":
			return "Guest borrowed the host's fish or name."
		_catch(farm, who)
		if _works(guest, &"npc_show", ["bram", CLAW]) != "" or _works(guest, &"npc_show", ["bram", SPIDER]) == "":
			return "Guest's daily turn failed."
		if _works(guest, &"npc_show", ["lin", "animals:dome_hen"]) != "" or farm.npc_show("bram", SPIDER, ME) != "":
			return "Shared animal or independent player turn failed."
		_same(guest)
		if not _both(func() -> bool: return guest.commands.state.npc_bonds == farm.npc_bonds):
			return "Guest missed the update."
		var late: Node = _join()
		if late == null or late.commands.state.npc_bonds != farm.npc_bonds:
			return "Late join missed the bond."
		for copy: Node in [guest.commands.state, late.commands.state]:
			if Book.new()._row(Notebook.FISH, "red_claw_crayfish", copy, ME).has("favorite") or not Book.new()._row(Notebook.FISH, "red_claw_crayfish", copy, who).has("favorite"):
				return "Wrong player saw the favorite."
			if copy.action_count("show_npc", who) != 2 or copy.action_count("show_npc", ME) != 1:
				return "Wrong player got XP."
		return "")


func _talk(id: String) -> ConversationUI:
	var tree := Engine.get_main_loop() as SceneTree
	ConversationUI.open_for(tree.root, id)
	return tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI


func _on_page(talk: ConversationUI, words: String) -> Button:
	var helper := State.new()
	for turn: int in 4:  # A long talk can hold a choice more than one page on.
		var more: Button = helper._find_button(talk, "More...")
		if more == null or helper._find_button(talk, words) != null:
			break
		more.pressed.emit()
	return helper._find_button(talk, words)


func _press(screen: ConversationUI, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	screen.get_viewport().push_input(event)


func _click(button: Button) -> void:
	var move := InputEventMouseMotion.new()
	move.position = button.get_global_rect().get_center()
	move.global_position = move.position
	button.get_viewport().push_input(move, true)
	Book.new()._click_at(button)


func test_offer_list_and_focus() -> String:
	return await State.new()._with_state(func() -> String: return await Sizes.new()._at(Sizes.LARGEST, _list))


func _list() -> String:
	var helper := State.new()
	var sizes := Sizes.new()
	GameState.npc_moods.bram = {"mood": "cheerful", "strength": 40, "reason": "Test", "fired": {}}
	NpcMoods.bond(GameState, "bram", ME, true).friendship = 2
	GameState.harvest_bin.assign([{"crop_id": "bubble_pods", "in_spec": true}])
	GameState.dome_species_id = &""
	var talk: ConversationUI = _talk("bram")
	var before: Array = talk._stops.map(func(b: Button) -> String: return b.text)
	_on_page(talk, "Give a gift")
	var errors: Array[String] = []
	if helper._find_button(talk, SHOW) != null or not str(before).contains("Accept") or helper._find_button(talk, "Give a gift") == null:
		errors.append("Empty book or offer wrong: " + str(before))
	GameState.dome_species_id = &"curlyhair"
	_catch(GameState, ME)
	talk._refresh()
	var button: Button = _on_page(talk, SHOW)
	if button == null or talk._choices.back() != button:
		talk.free()
		return "Show must follow all existing actions."
	button.grab_focus()
	_press(talk, &"ui_accept")
	await sizes._frames()
	var root: Viewport = talk.get_viewport()
	if talk._choices.size() != 2 or helper._find_button(talk, "Back") == null or sizes._outside(talk) != "":
		talk.free()
		return "List, return button or fit wrong."
	if not helper._find_button(talk, "Back").has_focus():
		errors.append("A second press could spend the turn.")
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	for value: float in [-0.8, -0.9, -1.0, 0.0]:
		stick.axis_value = value
		root.push_input(stick)
	if not talk._choices[-1].has_focus():
		errors.append("One push should move once.")
	var claw: Button = null
	for entry: Button in talk._choices:
		if entry.text.contains("Red claw"):
			claw = entry
	if claw == null:
		talk.free()
		return "Caught crayfish missing."
	claw.grab_focus()
	talk._refresh()
	if not (root.gui_get_focus_owner() as Button).text.contains("Red claw"):
		errors.append("Refresh moved the focus.")
	Book.new()._tap_pad(JOY_BUTTON_B)
	if talk._closing or _on_page(talk, SHOW) == null:
		talk.free()
		return "Back closed the whole talk."
	await sizes._frames()
	var show: Button = _on_page(talk, SHOW)
	var panel: Control = talk._panel
	if not panel.get_global_rect().grow(1).encloses(show.get_global_rect()):
		errors.append("Show outside the panel: %s in %s" % [show.get_global_rect(), panel.get_global_rect()])
	_click(show)
	if helper._find_button(talk, "Back") == null:
		talk.free()
		return "Mouse did not reopen the list. " + str(errors)
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_1 if talk._choices[0].text.contains("Red claw") else KEY_2
	root.push_input(key)
	await sizes._frames()
	if talk._reply != DataManager.get_value(ShowAndTell.TABLE, "bram/reply") or helper._find_button(talk, SHOW) != null:
		errors.append("Didn't get the favorite reply once.")
	_press(talk, &"ui_accept")
	if talk._closing or before != talk._stops.map(func(b: Button) -> String: return b.text):
		errors.append("Second press lost the offer, gift or talk.")
	GameClock.elapsed_days += 1
	await sizes._frames()
	var again: Button = _on_page(talk, SHOW)
	if again == null:
		errors.append("Missing next day's show.")
	else:
		again.grab_focus()
		Book.new()._tap_pad(JOY_BUTTON_A)
		await sizes._frames()
		_click(talk._choices[-1])
		if talk._reply != DataManager.get_value(ShowAndTell.TABLE, "bram/remember"):
			errors.append("Mouse didn't get the repeat line.")
	talk.free()
	return "\n".join(errors)


func test_story_day_leave_and_load() -> String:
	return await State.new()._with_state(func() -> String:
		var helper := State.new()
		var saved: Dictionary = CoopWalkers.out.duplicate(true)
		var at: Vector2 = DownstreamCase.RILL_AT
		CoopWalkers.stand(ME, Vector3(at.x, 0, at.y))
		GameState.downstream_state.marks.append("panel")
		var talk: ConversationUI = _talk("rill")
		var errors: Array[String] = []
		if helper._find_button(talk, DownstreamCase.line("ask_read")) == null:
			errors.append("Lost Rick's topic.")
		_on_page(talk, SHOW).pressed.emit()
		CoopWalkers.out.erase(ME)
		await Sizes.new()._frames()
		CoopWalkers.out = saved
		if is_instance_valid(talk):
			errors.append("Lost reach but stayed open.")
			talk.free()
		for load_farm: bool in [false, true]:
			talk = _talk("bram")
			_on_page(talk, SHOW).pressed.emit()
			if load_farm:
				errors.append(GameState.farm_from_dict(GameState.farm_to_dict()))
			else:
				GameClock.elapsed_days += 1
			await Sizes.new()._frames()
			if is_instance_valid(talk):
				if not talk._path.is_empty() or load_farm:
					errors.append("List survived day or load.")
				talk.free()
		return "".join(errors))


func test_all_lines_fit() -> String:
	return await State.new()._with_state(func() -> String:
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var old_scale: Vector2i = root.content_scale_size
		var old_window: Vector2i = root.size
		root.content_scale_size = Vector2i(1280, 720)
		root.size = Vector2i(1280, 720)
		var issue: String = await Sizes.new()._at(Sizes.LARGEST, _fit)
		root.content_scale_size = old_scale
		root.size = old_window
		return issue)


func _fit() -> String:
	var talk: ConversationUI = _talk("bram")
	var book: NotebookUI = NotebookUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(book)
	book.open()
	var issues: Array[String] = []
	var rows: Array[Control] = []
	for npc: String in NpcMoods.IDS:
		var words: Dictionary = DataManager.get_value(ShowAndTell.TABLE, npc)
		for line: String in words.things.values() + [words.fish, words.animals, words.colony, words.tarantulas, words.remember, words.reply]:
			talk._label(line, SkillsUI.TEXT, 22)
		var person: Dictionary = NpcMoods.definition(npc)
		for mood: Dictionary in person.moods.values():
			talk._label(mood.lines[0], SkillsUI.TEXT, 24)
		NpcMoods.bond(GameState, npc, ME, true).shown = {words.favorite: 0}
		var item: Dictionary = {"found": true, "id": words.favorite.get_slice(":", 1), "name": "", "text": ""}
		var page := StringName(words.favorite.get_slice(":", 0))
		ShowAndTell.mark([{"rows": [item]}], page, GameState, ME)
		if page == Notebook.FISH:
			item.name = Fishing.species(item.id).name
		elif page == Notebook.COLONY:
			item.name = DataManager.get_record(&"shopping_lists", item.id, "lists").title
		elif page == Notebook.SPIDERS:
			item.name = DataManager.get_record(GameState.SPECIES_TABLE, item.id).common_name
		else:
			item.name = DataManager.get_value(&"animals", "meetings/" + item.id + "/name")
		var row: Control = book._row_node(item, &"fish")
		book._leaves.add_child(row)
		rows.append(row)
	await Sizes.new()._frames()
	var outside: String = Sizes.new()._outside(talk)
	if outside != "":
		issues.append(outside)
	var scroll := talk._rows.get_parent() as ScrollContainer
	for label: Label in talk._rows.find_children("*", "Label", false, false):
		scroll.ensure_control_visible(label)
		# The scroll moves its page on the next frame (a long offer may have scrolled past the greeting).
		await (Engine.get_main_loop() as SceneTree).process_frame
		if label.size.y < label.get_minimum_size().y or not scroll.get_global_rect().grow(1).encloses(label.get_global_rect()):
			issues.append("Clipped " + label.text)
	for row: Control in rows:
		var note := row.get_node_or_null("Favorite") as Label
		var name_label := row.get_node("Name") as Label
		if note == null:
			issues.append("No favorite label on " + name_label.text)
			continue
		if note.position.x < name_label.get_rect().end.x or note.get_rect().end.x > row.size.x:
			issues.append("Overlapping note " + note.text)
		if note.size.y < note.get_minimum_size().y or note.get_rect().end.y > row.size.y or name_label.get_rect().end.y > row.size.y:
			issues.append("Clipped row " + name_label.text)
	book.free()
	talk.free()
	return "\n".join(issues)


func test_shape_only_history() -> String:
	return await State.new()._with_state(func() -> String:
		var odd: String = "tarantulas:mexican_redknee"
		GameState.dome_species_id = &"mexican_redknee"
		if ShowAndTell.catalog.has(odd) or ShowAndTell.entries(GameState, ME).get(odd, "") == "":
			return "Setup: the spider must be found but not in the catalog."
		if GameState.npc_show("bram", odd, ME) != "":
			return "A found spider outside the catalog could not be shown."
		var save: Dictionary = GameState.farm_to_dict()
		save.npc_bonds = JSON.parse_string(JSON.stringify(save.npc_bonds))
		if GameState.farm_from_dict(save) != "" or not GameState.npc_bonds[ME].bram.shown.has(odd):
			return "That show did not survive a save."
		var own: Dictionary = NpcMoods.bond(GameState, "bram", ME)
		var words: Dictionary = DataManager.get_value(ShowAndTell.TABLE, "bram")
		if ShowAndTell.reply("bram", odd, own) != words.remember:
			return "A repeat of a key outside the catalog must get the repeat line."
		var many: Dictionary = {}
		for i: int in ShowAndTell.MAX_SHOWN:
			many["fish:k%d" % i] = i
		for good: Dictionary in [{"fish:gone_fish": 0}, {SPIDER: 0.0}, {"animals:" + "x".repeat(ShowAndTell.MAX_KEY - 8): 3}, many]:
			save.npc_bonds[ME].bram.shown = good
			if GameState.farm_from_dict(save) != "" or GameState.npc_bonds[ME].bram.shown.size() != good.size():
				return "A well-formed history was refused: " + str(good.keys().slice(0, 1))
			ShowAndTell.choices(GameState, "bram", ME)
			ShowAndTell.available(GameState, "bram", "player_1")
			Book.new()._rows(Notebook.FISH)
			if ShowAndTell.reply("bram", "fish:gone_fish", GameState.npc_bonds[ME].bram) == "" or ShowAndTell.shown_today(GameState.npc_bonds[ME].bram) == null:
				return "Unknown keys were not read safely."
		var bad_keys: Array = ["nopage:x", "fish", "fish:", ":x", "fish:a:b", "x".repeat(70), "fish:" + "x".repeat(ShowAndTell.MAX_KEY), " "]
		for key: String in bad_keys:
			save.npc_bonds[ME].bram.shown = {key: 0}
			if not GameState.farm_from_dict(save).contains("shown"):
				return "A malformed key was accepted: " + key
		many["fish:one_more"] = -1
		many["fish:one_more"] = ShowAndTell.MAX_SHOWN
		for bad: Dictionary in [many, {SPIDER: 0.0, CLAW: 0}, {SPIDER: 4, CLAW: 4.0}]:
			save.npc_bonds[ME].bram.shown = bad
			if not GameState.farm_from_dict(save).contains("shown"):
				return "Too many entries or a repeated day was accepted."
		GameState.dome_species_id = &"curlyhair"
		return "")


func test_catalog_comes_from_the_data() -> String:
	return await State.new()._with_state(func() -> String:
		var before: Dictionary = ShowAndTell.catalog.duplicate()
		if not before.has(SPIDER) or not before.has(CLAW) or before.size() > ShowAndTell.MAX_SHOWN or before.has("tarantulas:mexican_redknee"):
			return "The catalog is missing or too big."
		for species: StringName in [&"", &"mexican_redknee", &"brazilian_black", &"cobalt_sentinel"]:
			GameState.dome_species_id = species
			if not DataManager.reload_all() or ShowAndTell.catalog != before:
				GameState.dome_species_id = &"curlyhair"
				return "The catalog followed the farm's spider: '%s'." % species
		GameState.dome_species_id = &"curlyhair"
		return "")


## The Colony sections that hold goals, not finds: nobody can show a kite or a star picture.
const GOALS: Array[String] = ["KITES", "STAR PICTURES", "TOWN LIGHTS", "OLD SUITS", "SURVEY NAILS", "PLAY IT BACK", "CROCKERY", "OLD SHAPES", "SNOW FRIENDS", "ON FOOT", "LOST PROPERTY", "LONG JUMP", "PHOBOS STATION", "DEIMOS OUTPOST", "BELT OUTPOST", "FROSTLINE BASE", "HULLABALOO", "YOUR OWN MOON", "BOTTLE POST", "GLOW GNATS", "SAND CASTLES"]


## Every find the notebook can offer has its key in the data's list, found or not, and no goal has.
func test_notebook_rows_match_the_catalog() -> String:
	return await State.new()._with_state(func() -> String:
		var had_spider: StringName = GameState.dome_species_id
		var had_kites: Variant = GameState.kite_books.get(ME)
		GameState.dome_species_id = &""
		GameState.kite_books[ME] = {"won": ["sock"]}
		var problem: String = _catalog_problem()
		GameState.dome_species_id = had_spider
		if had_kites == null:
			GameState.kite_books.erase(ME)
		else:
			GameState.kite_books[ME] = had_kites
		return problem)


func _catalog_problem() -> String:
	var goals: Array[String] = []
	for section: Dictionary in Notebook._sections(Notebook.COLONY, GameState, ME):
		for row: Dictionary in section.rows:
			var key: String = "%s:%s" % [Notebook.COLONY, row.id]
			if section.title in GOALS:
				goals.append(key)
				if ShowAndTell.catalog.has(key):
					return "A goal is not a find to show: " + key
			elif not ShowAndTell.catalog.has(key):
				return "The catalog has no " + key
	for key: String in ShowAndTell.entries(GameState, ME):
		if key in goals:
			return "A goal can be shown: " + key
	return "" if goals.size() >= GOALS.size() else "The goal sections are missing."


class CountingFarm extends "res://scripts/autoload/GameState.gd":
	var looks: int = 0
	func npc_reach_problem(_npc: String, _who: String = "") -> String:
		return ""
	func update_quests(_present: Array[String] = [], _offers: bool = true, _played: Dictionary = {}) -> void:
		looks += 1


## A find that was shown makes the quests look once. A refusal doesn't.
func test_showing_looks_at_quests_but_a_refusal_does_not() -> String:
	var farm := CountingFarm.new()
	farm.build_registry()
	farm.walkers_node = WalkersScript.new()
	_catch(farm, ME)
	var commands: Node = preload("res://scripts/autoload/FarmCommands.gd").new()
	commands.state = farm
	var refused: Variant = commands.execute(ME, &"npc_show", ["bram", "fish:no_such_fish"])
	var after_refusal: int = farm.looks
	var shown: Variant = commands.execute(ME, &"npc_show", ["bram", CLAW])
	var after_show: int = farm.looks
	commands.free()
	farm.walkers_node.free()
	farm.free()
	if refused == "" or after_refusal != 0:
		return "A refusal must not touch quests: %s, %d looks." % [refused, after_refusal]
	return "" if shown == "" and after_show == 1 else "A find shown must look at quests once: %s, %d looks." % [shown, after_show]


## A walker on foot or a passenger gets the same answer from the real command path as a driver.
func test_guest_on_foot_and_riding() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var walkers: Node = _host_end.commands.walkers
		for link: Dictionary in _host_end._links.values():
			link.tokens = float(CoopSession.BURST)
		_catch(farm, who)
		walkers.out[who] = [2.0, 0.0, 0.0, 0.0, 0.0]
		var on_foot: String = _works(guest, &"npc_show", ["bram", CLAW])
		if on_foot.contains(CoopWalkers.REFUSAL) or on_foot != "":
			return "A guest on foot could not show: " + on_foot
		walkers.out.erase(who)
		walkers.riding[who] = farm.ROVER
		var riding: String = _works(guest, &"npc_show", ["bram", SPIDER])
		if riding != "You've already shown them something today.":
			return "A passenger must reach the once-a-day rule: " + riding
		walkers.riding.erase(who)
		return "")


func _held(view: Viewport, device: int, value: float) -> void:
	var stick := InputEventJoypadMotion.new()
	stick.device = device
	stick.axis = JOY_AXIS_LEFT_Y
	stick.axis_value = value
	view.push_input(stick)


func _at(talk: ConversationUI) -> int:
	return talk._stops.find(talk.get_viewport().gui_get_focus_owner())


func test_stick_in_the_show_and_gift_lists() -> String:
	return await State.new()._with_state(func() -> String:
		var helper := State.new()
		var sizes := Sizes.new()
		GameState.npc_moods.bram = {"mood": "cheerful", "strength": 40, "reason": "Test", "fired": {}}
		_catch(GameState, ME)
		NpcMoods.bond(GameState, "bram", ME, true).friendship = 2
		GameState.harvest_bin.assign([{"crop_id": "bubble_pods", "in_spec": true}])
		var errors: Array[String] = []
		var talk: ConversationUI = _talk("bram")
		var view: Viewport = talk.get_viewport()
		var gift: Button = _on_page(talk, "Give a gift")
		gift.pressed.emit()
		await sizes._frames()
		var start: int = _at(talk)
		for value: float in [-0.8, -0.9]:
			_held(view, 0, value)
		if talk._stops.size() < 3 or _at(talk) != posmod(start - 1, talk._stops.size()):
			errors.append("One push should move once in gifts too.")
		talk.free()
		talk = _talk("bram")
		_on_page(talk, SHOW).pressed.emit()
		await sizes._frames()
		var size: int = talk._stops.size()
		start = _at(talk)
		for value: float in [-0.55, -0.55, -0.58, 0.0]:
			_held(view, 0, value)
		if size < 4 or _at(talk) != posmod(start - 1, size):
			errors.append("A tilt between 0.5 and 0.6 should move once.")
		start = _at(talk)
		_held(view, 0, -0.8)
		_held(view, 1, -0.8)
		if _at(talk) != posmod(start - 2, size):
			errors.append("Two sticks must each move once.")
		talk.free()
		_held(view, 0, 0.0)
		_held(view, 1, 0.0)
		# A stick already held when the list opens does nothing until it is let go.
		var hold := InputEventJoypadMotion.new()
		hold.axis = JOY_AXIS_LEFT_Y
		hold.axis_value = -1.0
		Input.parse_input_event(hold)
		Input.flush_buffered_events()
		if Input.get_joy_axis(0, JOY_AXIS_LEFT_Y) != -1.0:
			errors.append("Setup: the stick is not held.")
		var pads: Callable = Pads.list
		Pads.list = func() -> Array[int]: return [0]
		talk = _talk("bram")
		_on_page(talk, SHOW).pressed.emit()
		await sizes._frames()
		start = _at(talk)
		if start < 0 or talk._stops[start].text != ConversationUI.BACK:
			errors.append("The list must open on Back.")
		_held(view, 0, -1.0)
		if _at(talk) != start:
			errors.append("A stick held as the list opened moved the focus.")
		_held(view, 0, 0.0)
		_held(view, 0, -1.0)
		if _at(talk) != posmod(start - 1, talk._stops.size()):
			errors.append("A fresh push after letting go must move.")
		Pads.list = pads
		talk.free()
		hold.axis_value = 0.0
		Input.parse_input_event(hold)
		Input.flush_buffered_events()
		return "\n".join(errors))


func test_closing_with_a_reply_pending() -> String:
	return await State.new()._with_state(func() -> String:
		var helper := State.new()
		var sizes := Sizes.new()
		_catch(GameState, ME)
		var remote_before: Callable = FarmCommands.remote
		var sent: Array[StringName] = []
		# The greeting is answered before the guest's slow line starts, so only the show waits.
		var talk: ConversationUI = _talk("bram")
		FarmCommands.remote = func(action: StringName, _arguments: Array) -> String:
			sent.append(action)
			await (Engine.get_main_loop() as SceneTree).create_timer(0.3).timeout
			return ""
		FarmCommands.guest = true
		_on_page(talk, SHOW).pressed.emit()
		await sizes._frames()
		var opened: bool = talk._picking_show and talk._choices[0].has_meta(&"item")
		talk._choices[0].pressed.emit()
		var pending: bool = talk._busy and sent == ([&"npc_show"] as Array[StringName])
		talk.close()
		await (Engine.get_main_loop() as SceneTree).create_timer(0.6).timeout
		FarmCommands.remote = remote_before
		FarmCommands.guest = false
		if not opened or not pending:
			return "Setup: the show never waited: " + str(sent)
		if is_instance_valid(talk) or (Engine.get_main_loop() as SceneTree).get_first_node_in_group(ConversationUI.GROUP) != null:
			return "The talk stayed open after closing."
		return "")


func test_lin_leaves_during_the_list_and_the_reply() -> String:
	return await State.new()._with_state(func() -> String:
		var helper := State.new()
		var errors: Array[String] = []
		for reading: bool in [false, true]:
			var setup: Dictionary = Talks.new()._lin_in_dome(false, false)
			var tree: SceneTree = setup["tree"]
			var holder: Node = setup["holder"]
			ConversationUI.open_for(holder, "lin")
			await tree.process_frame
			var talk := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
			if talk == null or _on_page(talk, SHOW) == null:
				errors.append("Lin's talk had no show (reading %s)." % reading)
				holder.free()
				continue
			_on_page(talk, SHOW).pressed.emit()
			await tree.process_frame
			if reading:
				talk._choices[0].pressed.emit()
				await tree.process_frame
				await tree.process_frame
			var said: String = talk._reply
			GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 11.0)
			GameState.npc_rounds.erase("lin")  # Force a departure even with a conversation open.
			await tree.process_frame
			await tree.process_frame
			if not talk._left_dome or talk._picking_show or talk._stops != [talk._close_button] or helper._find_button(talk, "Back") != null:
				errors.append("Only Close should remain once Lin left (reading %s)." % reading)
			elif reading and (said == "" or not Talks.new()._labels_text(talk).contains(said)):
				errors.append("Her reply was lost when she left.")
			elif tree.root.gui_get_focus_owner() != talk._close_button:
				errors.append("Close should hold the focus (reading %s)." % reading)
			talk.free()
			holder.free()
			GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 7.0)
		return "\n".join(errors))


func test_notebook_marks_only_when_a_favorite_changes() -> String:
	return await Book.new()._on_a_new_farm(func() -> String:
		var book := NotebookUI.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(book)
		book.open()
		book._select(Notebook.FISH)
		await Sizes.new()._frames()
		_catch(GameState, ME)
		book._refresh()
		var first: Node = book._leaves.get_child(0)
		GameState.npc_moods_changed.emit()
		await Sizes.new()._frames()
		if book._leaves.get_child(0) != first:
			book.free()
			return "A mood change rebuilt a page with no new favorite."
		NpcMoods.bond(GameState, "bram", ME, true).shown = {CLAW: 0}
		GameState.npc_moods_changed.emit()
		await Sizes.new()._frames()
		var marks: Array = book._leaves.find_children("Favorite", "Label", true, false)
		var problem: String = ""
		if book._leaves.get_child(0) == first or marks.size() != 1 or (marks[0] as Label).text != "Bram's favorite":
			problem = "A new favorite did not reach the open page."
		book.free()
		return problem)
