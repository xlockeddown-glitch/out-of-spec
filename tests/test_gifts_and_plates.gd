extends "res://tests/coop_farm.gd"
## Pick the Gift, Pass the Plate: choosing what to give, a cooked dish as a gift, how the list
## remembers what it was told, and handing a friend a dish (alone, refused and over a real link).

const StateHelper = preload("res://tests/test_planboard_kestrel_ui.gd")
const FIRST: String = "player_1"
const SECOND: String = "player_2"
const DOME: Array = [ZonePresence.DOME, 0]


func _farm() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(669659)
	gs.local_player_id = FIRST
	return gs


func _friendship(gs: Node, npc_id: String, who: String = FIRST) -> int:
	return int(NpcMoods.bond(gs, npc_id, who)["friendship"])


func _buttons(node: Node, prefix: String) -> Array[Button]:
	var out: Array[Button] = []
	for each: Node in node.find_children("*", "Button", true, false):
		if (each as Button).text.contains(prefix):
			out.append(each)
	return out


# --- Who likes what ------------------------------------------------------------------

func test_no_id_is_both_a_crop_and_a_dish() -> String:
	for id: String in Cooking.recipe_ids():
		if DataManager.has_record(&"crops", StringName(id)):
			return "'%s' is a crop and a dish, so a gift of it means two things." % id
	return "" if Cooking.recipe_ids().size() > 10 else "No recipes loaded."


func test_everyone_likes_two_real_dishes_and_dislikes_one() -> String:
	var problems: Array[String] = []
	for npc_id: String in NpcMoods.IDS:
		var dishes: Dictionary = NpcMoods.definition(npc_id)["gifts"].get("dishes", {})
		if dishes.is_empty() or dishes["liked"].size() != 2 or dishes["disliked"].size() != 1:
			problems.append("%s should like two dishes and dislike one." % npc_id)
			continue
		var easy: bool = false
		for id: String in dishes["liked"].keys() + dishes["disliked"].keys():
			if Cooking.recipe(id).is_empty():
				problems.append("%s: there is no dish '%s'." % [npc_id, id])
		for id: String in dishes["liked"]:
			easy = easy or int(Cooking.recipe(id).get("min_level", 99)) <= 10
			if NpcMoods.gift_reply(npc_id, id) != dishes["liked"][id]:
				problems.append("%s has the wrong line for %s." % [npc_id, id])
		if not easy:
			problems.append("%s likes nothing a new cook can make." % npc_id)
	return "\n".join(problems)


func test_a_broken_dish_list_is_refused() -> String:
	var original: Dictionary = NpcMoods.definition("bram")
	if NpcMoods.problem(original) != "":
		return "Setup: " + NpcMoods.problem(original)
	var liked: String = original["gifts"]["dishes"]["liked"].keys()[0]
	var edits: Dictionary = {
		"an unknown dish": func(d: Dictionary) -> void: d["liked"]["absent"] = "Hm.",
		"a crop as a dish": func(d: Dictionary) -> void: d["liked"]["lensberry"] = "Hm.",
		"a dish liked and disliked": func(d: Dictionary) -> void: d["disliked"][liked] = "Hm.",
		"an empty reply": func(d: Dictionary) -> void: d["liked"][liked] = " ",
		"no neutral line": func(d: Dictionary) -> void: d.erase("neutral"),
		"a list for a map": func(d: Dictionary) -> void: d["liked"] = [liked],
		"an unknown key": func(d: Dictionary) -> void: d["loved"] = {},
	}
	for what: String in edits:
		var broken: Dictionary = original.duplicate(true)
		edits[what].call(broken["gifts"]["dishes"])
		if not NpcMoods.problem(broken).begins_with("gifts/dishes"):
			return "Accepted %s: '%s'" % [what, NpcMoods.problem(broken)]
	var plain: Dictionary = original.duplicate(true)
	plain["gifts"].erase("dishes")
	return NpcMoods.problem(plain)


# --- Giving a dish -------------------------------------------------------------------

func test_a_dish_is_taken_and_moves_friendship_like_a_crop() -> String:
	var problems: Array[String] = []
	var gifts: Dictionary = NpcMoods.definition("bram")["gifts"]
	for kind: String in NpcMoods.GIFTS:
		var dish: String = "turnip_soup" if kind == "neutral" else gifts["dishes"][kind].keys()[0]
		var crop: String = "dust_turnip" if kind == "neutral" else gifts[kind][0]
		if NpcMoods.gift_kind("bram", dish) != kind or NpcMoods.gift_kind("bram", crop) != kind:
			problems.append("Setup: %s and %s should be %s." % [dish, crop, kind])
		if NpcMoods.gift_reply("bram", dish) == NpcMoods.gift_reply("bram", crop):
			problems.append("A %s dish needs a line of its own." % kind)
		var ends: Array = []
		for item: String in [dish, crop]:
			var gs: GameStateScript = _farm()
			NpcMoods.bond(gs, "bram", FIRST, true)["friendship"] = 20
			gs.dishes_held[FIRST] = { dish: 2, "reed_stew": 1 }
			gs.harvest_bin.assign([{ "crop_id": crop, "in_spec": true }])
			if gs.npc_gift("bram", item, FIRST) != "":
				problems.append("Bram should take %s." % item)
			var took_dish: bool = gs.dishes_held[FIRST] == { dish: 1, "reed_stew": 1 } and gs.harvest_bin.size() == 1
			var took_crop: bool = gs.dishes_held[FIRST] == { dish: 2, "reed_stew": 1 } and gs.harvest_bin.is_empty()
			if not (took_dish if item == dish else took_crop):
				problems.append("Giving %s took the wrong thing: %s, %s." % [item, gs.dishes_held, gs.harvest_bin])
			ends.append([_friendship(gs, "bram"), gs.npc_mood("bram"), gs.skill_xp("relationships", FIRST), gs.action_count("gift_npc", FIRST)])
			gs.free()
		if ends[0] != ends[1] or int(ends[0][2]) <= 0 or ends[0][3] != 1:
			problems.append("A %s dish and a %s crop should count the same: %s." % [kind, kind, ends])
	return "\n".join(problems)


func test_a_refused_dish_costs_nothing() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _farm()
	gs.dishes_held = { FIRST: { "reed_loaf": 2 }, SECOND: { "pod_mash": 1 } }
	for item: String in ["pod_mash", "absent", ""]:
		if gs.npc_gift("bram", item, FIRST) == "":
			problems.append("'%s' is not in the giver's hands." % item)
	if NpcMoods.gifted_today(gs, "bram", FIRST) or not gs.npc_bonds.is_empty() or gs.action_count("gift_npc", FIRST) != 0:
		problems.append("A refused gift used up the day or paid XP.")
	if gs.npc_gift("bram", "reed_loaf", FIRST) != "":
		problems.append("The first dish should be taken.")
	var xp: int = gs.skill_xp("relationships", FIRST)
	var friends: int = _friendship(gs, "bram")
	if gs.npc_gift("bram", "reed_loaf", FIRST) == "" or gs.dishes_held != { FIRST: { "reed_loaf": 1 }, SECOND: { "pod_mash": 1 } }:
		problems.append("A second gift the same day must be refused and nothing taken: %s." % gs.dishes_held)
	if gs.skill_xp("relationships", FIRST) != xp or _friendship(gs, "bram") != friends:
		problems.append("A second gift the same day paid.")
	var was_guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	if gs.npc_gift("lin", "reed_loaf", FIRST) == "" or gs.give_dish("reed_loaf", SECOND, FIRST) == "" or gs.dishes_held[FIRST] != { "reed_loaf": 1 }:
		problems.append("A guest's copy must not take a dish.")
	FarmCommands.guest = was_guest
	gs.free()
	return "\n".join(problems)


func test_how_it_went_is_known_only_after_giving_it_and_is_saved() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _farm()
	# A bond from before this slice: a gift stamp and a memory, with nothing named.
	gs.npc_bonds = { FIRST: { "bram": { "friendship": 12, "day": 0, "gained": 5, "fired": { "gift": 0, "6": 0 },
		"memory": [{ "day": 0, "kind": "gift_liked" }], "offer": {}, "declined": {} } } }
	var old: Variant = JSON.parse_string(JSON.stringify(gs.farm_to_dict()["npc_bonds"]))
	if NpcMoods.bonds_problem(old) != "":
		problems.append("An old save's bonds were refused: " + NpcMoods.bonds_problem(old))
	for item: String in ["biscuit_reed", "reed_loaf", "pod_mash"]:
		if NpcMoods.gift_known(gs, "bram", item, FIRST) != "":
			problems.append("%s was given away before it was tried." % item)
	gs.dishes_held[FIRST] = { "pod_mash": 1 }
	if gs.npc_gift("bram", "pod_mash", FIRST) != "":
		problems.append("Bram should take the mash.")
	var bonds: Variant = JSON.parse_string(JSON.stringify(gs.farm_to_dict()["npc_bonds"]))
	if NpcMoods.bonds_problem(bonds) != "":
		problems.append("The new stamp does not load: " + NpcMoods.bonds_problem(bonds))
	else:
		gs.npc_bonds = NpcMoods.clean(bonds)
	if NpcMoods.gift_known(gs, "bram", "pod_mash", FIRST) != "disliked":
		problems.append("The list should remember how the mash went.")
	if NpcMoods.gift_known(gs, "bram", "reed_loaf", FIRST) != "" or NpcMoods.gift_known(gs, "tibby", "pod_mash", FIRST) != "" or NpcMoods.gift_known(gs, "bram", "pod_mash", SECOND) != "":
		problems.append("One gift told about another dish, person or player.")
	gs.free()
	return "\n".join(problems)


# --- The gift list -------------------------------------------------------------------

func test_the_gift_list_gives_what_was_picked() -> String:
	return await StateHelper.new()._with_state(_check_list)


func _check_list() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var problems: Array[String] = []
	var me: String = GameState.local_player_id
	GameState.npc_bonds.clear()
	GameState.npc_moods.clear()
	GameState._talked_on.clear()
	GameState.dishes_held = { me: { "reed_loaf": 1 }, "player_9": { "pod_mash": 1 } }
	GameState.harvest_bin.assign([{ "crop_id": "bubble_pods", "in_spec": true }, { "crop_id": "biscuit_reed", "in_spec": true, "advance": 2 },
		{ "crop_id": "biscuit_reed", "gift_id": "egg", "in_spec": true }, { "crop_id": "lensberry", "in_spec": true }, { "crop_id": "lensberry", "in_spec": true }])
	var holder := Node.new()
	tree.root.add_child(holder)
	ConversationUI.open_for(holder, "bram")
	var screen := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
	if not _buttons(screen, "More...").is_empty():
		_buttons(screen, "More...")[0].pressed.emit()
	var open: Array[Button] = _buttons(screen, "Give a gift")
	if open.size() != 1:
		holder.free()
		return "There should be one gift button, not %d." % open.size()
	open[0].pressed.emit()
	if screen._choices.size() != 3:
		problems.append("Two crops and one dish can be given, the list has %d." % screen._choices.size())
	elif tree.root.gui_get_focus_owner() != _buttons(screen, "Back")[0]:
		problems.append("The pad should start on Back: a second press must not give today's gift.")
	var texts: String = "\n".join(screen._choices.map(func(b: Button) -> String: return b.text))
	if texts.contains("(") or not texts.contains("Lensberry, 2 in the bin") or not texts.contains("Reed Loaf, 1 in your hands"):
		problems.append("The list should say what and where, and nothing of how it will go: " + texts)
	# Esc goes back to the talk, and does not leave it.
	var cancel := InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	tree.root.push_input(cancel)
	if screen._closing or screen._picking_gift or _buttons(screen, "Give a gift").is_empty():
		problems.append("Esc should close the list only.")
	else:
		_buttons(screen, "Give a gift")[0].pressed.emit()
		# A friend sells the pods the pad is on: it must not slide onto the lensberries.
		screen._choices[0].grab_focus()
		var pods: Dictionary = GameState.harvest_bin.pop_front()
		screen._refresh()
		var on: Button = tree.root.gui_get_focus_owner() as Button
		if on == null or on.text != "Back":
			problems.append("The pad slid onto another gift: %s" % (on.text if on != null else "nothing"))
		screen._choices[-1].grab_focus()
		GameState.harvest_bin.push_front(pods)
		screen._refresh()
		on = tree.root.gui_get_focus_owner() as Button
		if on == null or not on.text.contains("Reed Loaf"):
			problems.append("The pad should stay on the loaf: %s" % (on.text if on != null else "nothing"))
		# The second crop, by its number key: the first one on top of the bin stays.
		var two := InputEventKey.new()
		two.keycode = KEY_2
		two.pressed = true
		tree.root.push_input(two)
		if GameState.harvest_bin.size() != 4 or GameState.harvest_bin[0]["crop_id"] != "bubble_pods" or int(GameState.dishes_held[me].get("reed_loaf", 0)) != 1:
			problems.append("Picking the second crop should take one lensberry: %s" % [GameState.harvest_bin])
		if screen._picking_gift or not _buttons(screen, "Give a gift").is_empty() or screen._reply != NpcMoods.gift_reply("bram", "lensberry"):
			problems.append("After the gift the talk goes on with Bram's answer, got '%s'." % screen._reply)
		if tree.root.gui_get_focus_owner() != screen._close_button:
			problems.append("After the gift a second press must not take a quest or a choice.")
	# The next day the list knows how the lensberry went, and a dish can be given.
	NpcMoods.bond(GameState, "bram", me, true)["fired"]["gift"] = GameClock.get_day_index() - 1
	screen._refresh()
	if not _buttons(screen, "More...").is_empty():
		_buttons(screen, "More...")[0].pressed.emit()
	_buttons(screen, "Give a gift")[0].pressed.emit()
	for button: Button in screen._choices:
		if button.text.contains("(") != button.text.contains("Lensberry"):
			problems.append("Only the lensberry has been tried: " + button.text)
	var loaf: Array[Button] = _buttons(screen, "Reed Loaf")
	if loaf.size() != 1:
		problems.append("The loaf should be on the list once.")
	else:
		loaf[0].pressed.emit()
		if GameState.dishes_held[me].has("reed_loaf") or screen._reply != NpcMoods.gift_reply("bram", "reed_loaf"):
			problems.append("Bram should have the loaf and say so: '%s'." % screen._reply)
	screen.free()
	holder.free()
	return "\n".join(problems)


# --- Passing a plate -----------------------------------------------------------------

func test_a_plate_moves_one_dish_and_only_within_reach() -> String:
	var held_players: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.assign([FIRST, SECOND, "player_3"])
	var problems: Array[String] = []
	var gs: GameStateScript = _farm()
	var before: Dictionary = { FIRST: { "reed_stew": 2 }, SECOND: { "pod_mash": 1 } }
	# what: [giver's place, friend's place, dish, friend, the giver]
	var farm: Array = [ZonePresence.FARM, 0]
	var refused: Dictionary = {
		"to someone on the farm": [DOME, farm, "reed_stew", SECOND],
		"from the farm": [farm, DOME, "reed_stew", SECOND],
		"both on the farm": [farm, farm, "reed_stew", SECOND],
		"one not held": [DOME, DOME, "pod_mash", SECOND],
		"no such dish": [DOME, DOME, "absent", SECOND],
		"a crop": [DOME, DOME, "lensberry", SECOND],
		"to yourself": [DOME, DOME, "reed_stew", FIRST],
		"to a stranger": [DOME, DOME, "reed_stew", "player_8"],
		"to nobody": [DOME, DOME, "reed_stew", ""],
	}
	for what: String in refused:
		var row: Array = refused[what]
		gs.dishes_held = before.duplicate(true)
		gs.player_places = { FIRST: row[0], SECOND: row[1], "player_8": DOME }
		var lines: int = gs.phone_count
		if gs.give_dish(row[2], row[3], FIRST) == "" or gs.dishes_held != before or gs.phone_count != lines:
			problems.append("A plate %s must be refused and nothing moved: %s" % [what, gs.dishes_held])
	gs.dishes_held = before.duplicate(true)
	gs.player_places = { FIRST: DOME, SECOND: DOME, "player_3": farm }
	if gs.plate_friends(FIRST) != [SECOND]:
		problems.append("Only player 2 is in the dome too: %s" % [gs.plate_friends(FIRST)])
	if gs.give_dish("reed_stew", SECOND, FIRST) != "" or gs.dishes_held != { FIRST: { "reed_stew": 1 }, SECOND: { "pod_mash": 1, "reed_stew": 1 } }:
		problems.append("One stew should move: %s" % gs.dishes_held)
	var line: String = gs.phone_log[-1] if not gs.phone_log.is_empty() else ""
	if not line.contains("PLAYER 1") or not line.contains("PLAYER 2") or not line.contains("Reed Stew"):
		problems.append("Both should read who passed what: '%s'" % line)
	if gs.give_dish("reed_stew", SECOND, FIRST) != "" or gs.dishes_held[FIRST].has("reed_stew") or gs.give_dish("reed_stew", SECOND, FIRST) == "":
		problems.append("The last plate goes once.")
	# The host forgets who left, and the plate stays with the giver.
	gs.dishes_held = before.duplicate(true)
	CoopSession.players.erase(SECOND)
	gs.forget_place(SECOND)
	if gs.give_dish("reed_stew", SECOND, FIRST) == "" or gs.dishes_held != before:
		problems.append("Someone who left can't take a plate.")
	gs.free()
	CoopSession.players.assign(held_players)
	return "\n".join(problems)


func test_a_friends_dish_gives_its_normal_buff() -> String:
	var held_players: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.assign([FIRST, SECOND])
	MealBuffs.clear()
	var gs: GameStateScript = _farm()
	gs.player_places = { FIRST: DOME, SECOND: DOME }
	gs.dishes_held[FIRST] = { "reed_stew": 1 }
	var problem: String = gs.give_dish("reed_stew", SECOND, FIRST)
	if problem == "" and gs.eat_dish("reed_stew", SECOND) != "":
		problem = "The friend should be able to eat it."
	elif problem == "" and not MealBuffs.apply_dish(SECOND, "reed_stew", 0.0):
		problem = "The dish gave its new owner nothing."
	elif problem == "":
		var got: Array[Dictionary] = MealBuffs.active(SECOND, 1.0)
		if got.size() != 1 or got[0]["kind"] != "stamina" or not is_equal_approx(float(got[0]["magnitude"]), float(Cooking.dish_buff("reed_stew")["magnitude"])):
			problem = "The buff is not the dish's own: %s" % [got]
	gs.free()
	MealBuffs.clear()
	CoopSession.players.assign(held_players)
	return problem


func test_a_guest_hands_a_guest_a_plate_over_a_real_connection() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var two: Node = _join()
		if two == null:
			return "The second guest got no farm: %s" % [_stopped]
		CoopSession.players.assign(_host_end.players)
		var who: String = guest.commands.state.local_player_id
		var friend: String = two.commands.state.local_player_id
		farm.dishes_held = { who: { "reed_stew": 2 } }
		farm.player_places[who] = [ZonePresence.DOME, 0]
		farm.player_places[friend] = [ZonePresence.FARM, 0]
		if _works(guest, &"give_dish", ["reed_stew", friend]) == "" or farm.dishes_held != { who: { "reed_stew": 2 } }:
			return "The host let a plate reach someone on the farm."
		farm.player_places[friend] = [ZonePresence.DOME, 0]
		if _works(guest, &"give_dish", ["reed_stew", friend]) != "":
			return "The plate was refused: %s" % _ask(guest, &"give_dish", ["reed_stew", friend])
		if farm.dishes_held != { who: { "reed_stew": 1 }, friend: { "reed_stew": 1 } }:
			return "The host moved the wrong thing: %s" % farm.dishes_held
		if _works(two, &"give_dish", ["reed_stew", friend, who]) == "" or _works(two, &"give_dish", ["pod_mash", who]) == "":
			return "A guest passed a plate for someone else, or one it does not hold."
		if _works(two, &"npc_gift", ["bram", "reed_stew"]) != "" or farm.dishes_held.get(friend, {}).has("reed_stew") or not NpcMoods.gifted_today(farm, "bram", friend):
			return "The friend should be able to give Bram the plate."
		_same(guest)
		for end: Node in [guest, two]:
			var copy: GameStateScript = end.commands.state
			if not _both(func() -> bool: return copy.dishes_held == farm.dishes_held and copy.phone_log == farm.phone_log):
				return "The hand-over did not reach a guest's screen: %s" % copy.dishes_held
			if copy.phone_log.filter(func(line: String) -> bool: return line.contains("a plate: Reed Stew")).size() != 1:
				return "The line should show once on each screen."
		return ""
	)


func test_the_kitchen_lists_friends_and_hands_over() -> String:
	return await StateHelper.new()._with_state(_check_kitchen)


func _check_kitchen() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var problems: Array[String] = []
	var held_players: Array[String] = CoopSession.players.duplicate()
	var me: String = GameState.local_player_id
	GameState.dishes_held = { me: { "reed_stew": 1, "pod_mash": 1 } }
	GameState.player_places = { me: DOME }
	var ui := CookingUI.new()
	tree.root.add_child(ui)
	CoopSession.players.clear()
	ui.open()
	if not _buttons(ui, "GIVE").is_empty() or _buttons(ui, "EAT").size() != 2:
		problems.append("Alone there is nobody to give a plate to.")
	CoopSession.players.assign([me, "player_7"])
	ui._refresh()
	if _buttons(ui, "GIVE").size() != 2:
		problems.append("In company every dish has GIVE beside EAT.")
	else:
		_buttons(ui, "GIVE")[1].pressed.emit()
		if not _buttons(ui, "TO ").is_empty() or GameState.dishes_held[me].size() != 2:
			problems.append("A friend who is not in the dome must not be listed.")
		GameState.player_places["player_7"] = DOME
		ui._show_tab(CookingUI.TAB_COOK)
		_buttons(ui, "GIVE")[1].pressed.emit()
		var to: Array[Button] = _buttons(ui, "TO ")
		if to.size() != 1 or to[0].text != "TO PLAYER 7" or tree.root.gui_get_focus_owner() != to[0]:
			problems.append("One friend to give to, with the pad on them: %s" % [to.map(func(b: Button) -> String: return b.text)])
		else:
			to[0].pressed.emit()
			if GameState.dishes_held != { me: { "pod_mash": 1 }, "player_7": { "reed_stew": 1 } }:
				problems.append("The stew should be with player 7: %s" % GameState.dishes_held)
			if ui._note.text != "You hand PLAYER 7 the Reed Stew." or not _buttons(ui, "TO ").is_empty() or tree.root.gui_get_focus_owner() == null:
				problems.append("The kitchen should say so and go back to the dishes: '%s'" % ui._note.text)
	ui.free()
	CoopSession.players.assign(held_players)
	return "\n".join(problems)
