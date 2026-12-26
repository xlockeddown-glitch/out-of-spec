extends "res://tests/coop_farm.gd"

const State := preload("res://tests/test_planboard_kestrel_ui.gd")
const Book := preload("res://tests/test_notebook.gd")
const Sizes := preload("res://tests/test_text_size.gd")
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
	for change: Callable in [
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
		var started: int = Time.get_ticks_usec()
		var first: Array = ShowAndTell.choices(GameState, "bram", ME).keys()
		print("Notebook choices took %s µs" % SP811.integer(Time.get_ticks_usec() - started))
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
		return "" if ShowAndTell.choices(GameState, "bram", ME).keys() == ["colony:plant", SPIDER] else "Repeat must come last.")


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
		for i: int in ShowAndTell.catalog.size() + 1:
			huge[str(i)] = i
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
	var errors: Array[String] = []
	if SHOW in before or "Accept" not in before or not str(before).contains("Give a gift"):
		errors.append("Empty book or offer wrong: " + str(before))
	GameState.dome_species_id = &"curlyhair"
	_catch(GameState, ME)
	talk._refresh()
	var button: Button = helper._find_button(talk, SHOW)
	if button == null or talk._stops.find(button) != before.size() - 1:
		talk.free()
		return "Show must follow all existing actions."
	button.grab_focus()
	_press(talk, &"ui_accept")
	await sizes._frames()
	var root: Viewport = talk.get_viewport()
	if talk._choices.size() != 2 or helper._find_button(talk, "Never mind") == null or sizes._outside(talk) != "":
		talk.free()
		return "List, return button or fit wrong."
	if not helper._find_button(talk, "Never mind").has_focus():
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
	if talk._closing or helper._find_button(talk, SHOW) == null:
		talk.free()
		return "Back closed the whole talk."
	await sizes._frames()
	var show: Button = helper._find_button(talk, SHOW)
	var scroll := talk._rows.get_parent() as ScrollContainer
	if not scroll.get_global_rect().grow(1).encloses(show.get_global_rect()):
		errors.append("Show outside scroll: %s in %s" % [show.get_global_rect(), scroll.get_global_rect()])
	_click(show)
	if helper._find_button(talk, "Never mind") == null:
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
	var again: Button = helper._find_button(talk, SHOW)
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
		helper._find_button(talk, SHOW).pressed.emit()
		CoopWalkers.out.erase(ME)
		await Sizes.new()._frames()
		CoopWalkers.out = saved
		if is_instance_valid(talk):
			errors.append("Lost reach but stayed open.")
			talk.free()
		for load_farm: bool in [false, true]:
			talk = _talk("bram")
			helper._find_button(talk, SHOW).pressed.emit()
			if load_farm:
				errors.append(GameState.farm_from_dict(GameState.farm_to_dict()))
			else:
				GameClock.elapsed_days += 1
			await Sizes.new()._frames()
			if is_instance_valid(talk):
				if helper._find_button(talk, "Never mind") != null or load_farm:
					errors.append("List survived day or load.")
				talk.free()
		return "".join(errors))


func test_all_lines_fit() -> String:
	return await State.new()._with_state(func() -> String: return await Sizes.new()._at(Sizes.LARGEST, _fit))


func _fit() -> String:
	var talk: ConversationUI = _talk("bram")
	var book := NotebookUI.new()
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
		else:
			item.name = DataManager.get_value(&"animals", "meetings/" + item.id + "/name")
		var row: Control = book._row_node(item, &"fish")
		talk.add_child(row)
		rows.append(row)
	await Sizes.new()._frames()
	var issue: String = Sizes.new()._outside(talk)
	var scroll := talk._rows.get_parent() as ScrollContainer
	for label: Label in talk._rows.find_children("*", "Label", false, false):
		scroll.ensure_control_visible(label)
		if label.size.y < label.get_minimum_size().y or not scroll.get_global_rect().grow(1).encloses(label.get_global_rect()):
			issue = "Clipped " + label.text
	for row: Control in rows:
		var note := row.get_child(2) as Label
		if note.name == &"Text" or note.position.x < (row.get_node("Name") as Label).get_rect().end.x or note.get_rect().end.x > row.size.x:
			issue = "Overlapping note " + note.text
	book.free()
	talk.free()
	return issue
