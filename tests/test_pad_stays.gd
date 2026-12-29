extends RefCounted
## The Pad Keeps Its Place: test_panel_pad.gd checks a panel as it opens, this file checks it
## while it is used. For every panel there: each kind of button is pressed once with a pad, and
## each signal of the farm it listens to is sent. While the panel is open the focus stays inside
## it, on something that can be pressed.
## Left out, because they keep a cursor of their own or hold no focus on purpose: the on-screen
## keyboard (test_pad_keyboard.gd), a line that is out while fishing, the ruin's keypad, a
## conversation and the job sites (they move the focus around a ring themselves).

const PanelPad: GDScript = preload("res://tests/test_panel_pad.gd")
const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const RobotsPanel: GDScript = preload("res://tests/test_robots_ui.gd")
const FRIEND: String = "player_2"
const ROBOT: String = "TR-1"
## Not pressed: they open a window on the desktop, end the game, or leave for another scene.
const NOT_PRESSED: Array[String] = ["open_notes_folder", "_on_quit", "_drive", "_on_book", "_pick"]
const SETTINGS: String = "user://test_pad_stays_settings.cfg"

var _pads: RefCounted = PanelPad.new()


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _focus() -> Control:
	return _tree().root.gui_get_focus_owner()


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree().process_frame


func _me() -> String:
	return GameState.local_player_id


## A farm with something in every list: dishes, ingredients, a furnished house, a released
## robot with cards, a planted tray, and the levels to use them.
func _late_farm() -> String:
	var made: String = RobotsPanel.new()._make_released_robot()
	if made != "":
		return made
	for skill: String in ["cooking", "decorating", "building", "hydroponics", "robotics", "calibration", "trading"]:
		(GameState.player_skill_xp.get_or_add(_me(), {}) as Dictionary)[skill] = GameState.xp_for_level(60)
	GameState.credits = 100000
	for item: String in ["pond_cress", "aqua_greens", "seed_stock"]:
		GameState.walk_collectibles[item] = 4
	GameState.walk_collectibles["hydro_greens"] = 1  # The trader's first line, once.
	GameState.stone = 2  # One Service Bracket.
	GameState.harvest_bin.assign([{ "crop_id": "biscuit_reed" }, { "crop_id": "biscuit_reed" }])  # One porridge.
	GameState.player_pets = { _me(): { "owned": { "hen": true, "goat": true }, "active": "hen", "help": true, "days": {} } }
	GameState.dishes_held = { _me(): { "reed_porridge": 2, "reed_stew": 1 } }
	GameState.house_state["tier"] = 1
	for id: String in ["decor_shop_chair", "decor_shop_stool", "decor_shop_lamp", "decor_pet_bed", "decor_dish_stand", "decor_shop_crate"]:
		GameState.decor_found[id] = 2
	for row: Array in [["decor_shop_chair", 0], ["decor_shop_stool", 1], ["decor_pet_bed", 2]]:
		var problem: String = GameState.place_decor(row[0], Vector3i(0, row[1], 0), 0)
		if problem != "":
			return "%s: %s" % [row[0], problem]
	for card: String in ["clock"]:
		var problem: String = GameState.add_robot_card(ROBOT, card)
		if problem != "":
			return problem
	return GameState.add_robot_calibrate_card(ROBOT, "rover_tire_pressure")


## Runs `body(holder)` on a late farm, with the robots' own globals put back after.
func _on_a_late_farm(body: Callable) -> String:
	return await _pads._on_a_farm(func(holder: Node) -> String:
		var robots: RefCounted = RobotsPanel.new()
		var settings: String = GameSettings.path
		GameSettings.path = SETTINGS
		var here: Dictionary = GameState.player_places.duplicate(true)
		var held: Dictionary = robots._globals()
		GameState.player_places = here
		var problem: String = _late_farm()
		if problem == "":
			problem = await body.call(holder)
		robots._put_back(held)
		var talk: Node = _tree().get_first_node_in_group(ConversationUI.GROUP)
		if talk != null:
			talk.free()
		DirAccess.remove_absolute(SETTINGS)
		GameSettings.path = settings
		return problem)


## Every panel of test_panel_pad.gd, by name: each callable opens it in `holder` and returns it.
func _panels() -> Dictionary:
	var out: Dictionary = {}
	for row: Array in [["Trader", TraderUI], ["Fabrication bench", FabBenchUI], ["Plan board", PlanBoardUI], ["Robots", RobotsUI],
			["House", HouseUI], ["Kitchen", CookingUI], ["Loom", LoomUI], ["Shuttle terminal", ShuttleUI], ["Travel console", FastTravelUI],
			["Catch cup", CatchCupUI], ["Quests", QuestsUI], ["Skills", SkillsUI], ["Character and tractor", PickerUI], ["Pause", PauseUI],
			["Controls guide", ControlsGuideUI], ["Co-op", CoopUI], ["Tool roll", ToolRollUI], ["XP certificates", XpCertificateUI],
			["Hydroponic trays", HydroTrayUI], ["Long List", LongListUI]]:
		var script: GDScript = row[1]
		out[row[0]] = func(holder: Node) -> Control:
			var panel: Control = script.new()
			holder.add_child(panel)
			if panel is LoomUI:
				(panel as LoomUI).robots_ui = RobotsUI.new()
				(panel as LoomUI).robots_ui.cards_only = true
				holder.add_child((panel as LoomUI).robots_ui)
			panel.call(&"open")
			return (panel as CoopUI)._panel if panel is CoopUI else panel
	out["Kitchen, experiment"] = func(holder: Node) -> Control:
		var panel: CookingUI = out["Kitchen"].call(holder)
		panel._show_tab(CookingUI.TAB_EXPERIMENT)
		panel._add_to_pot("pond_cress")
		return panel
	for section: int in range(1, HouseUI.TAB_NAMES.size()):
		out["House, " + HouseUI.TAB_NAMES[section]] = func(holder: Node) -> Control:
			var panel: HouseUI = out["House"].call(holder)
			panel._show_tab(section)
			return panel
	out["Loom's card editor"] = func(holder: Node) -> Control:
		var panel := RobotsUI.new()
		panel.cards_only = true
		holder.add_child(panel)
		panel.open()
		return panel
	out["Long List, gifts"] = func(holder: Node) -> Control:
		var panel: LongListUI = out["Long List"].call(holder)
		panel.turn_to(1)
		return panel
	out["Actions menu"] = func(holder: Node) -> Control:
		var panel := ActionsMenuUI.new(ActionsMenuUI.farm_actions())
		holder.add_child(panel)
		panel.open()
		return panel
	out["Kestrel's case"] = func(holder: Node) -> Control:
		var day: int = 1
		while not GameState.is_flare_day(day):
			day += 1
		GameClock.elapsed_days = GameState._flare_start(day) + 0.01
		var panel := KestrelUI.new()
		holder.add_child(panel)
		panel.open()
		return panel
	out["Pets"] = func(holder: Node) -> Control:
		var panel := PetsUI.new()
		holder.add_child(panel)
		var event := InputEventAction.new()
		event.action = &"open_pets"
		event.pressed = true
		panel._input(event)
		return panel
	out["Tank substrate"] = func(holder: Node) -> Control:
		for row: Dictionary in Substrates.all():
			GameState.substrate_stock[row.id] = 2
		var panel := SubstratePanel.new()
		holder.add_child(panel)
		panel.inspect("main", "A tank.")
		return panel
	out["Farm fuel pump"] = func(holder: Node) -> Control:
		GameState.player_places.erase(_me())
		CoopWalkers.stand(_me(), Vector3(FarmFuel.PUMP_SPOT.x, 0.0, FarmFuel.PUMP_SPOT.z))
		var panel := FarmPumpUI.new()
		holder.add_child(panel)
		panel.open()
		return panel
	for jar: int in [3000, OwnMoon.price()]:
		out["Lots, %d in the jar" % jar] = func(holder: Node) -> Control:
			GameState.shuttle_licensed = true
			GameState.own_moon = { "jar": jar }
			var panel := LongListUI.new()
			holder.add_child(panel)
			panel.open()
			panel.turn_to(1 + panel._pages.find_custom(func(page: LongListPage) -> bool: return page is LotsPage))
			return panel
	out["Catch log"] = func(holder: Node) -> Control:
		return FishingUI.open_log(holder)
	return out


## What kind of button this is: the first word of its key, else what it calls, else its words.
func _kind(button: BaseButton) -> String:
	var key: String = str(button.get_meta(PadPlace.KEY, button.get_meta(&"focus_key", "")))
	if key != "":
		var words: PackedStringArray = key.replace(":", " ").split(" ")
		if words[0] == ROBOT and words.size() > 1:
			return " ".join(words.slice(0, 2))
		return words[0] + (" " + words[-1] if words[0] == "piece" else "")
	for link: Dictionary in button.pressed.get_connections():
		var method: String = str((link["callable"] as Callable).get_method())
		if not "lambda" in method:
			return method
	return str(button.get(&"text"))


## The tab of the page that shows is grey, and a fair place to stand: the D-pad goes on from it.
func _is_open_tab(panel: Control, control: Control) -> bool:
	var tabs: Variant = panel.get(&"_tab_buttons")
	return (tabs is Array or tabs is Dictionary) and control in (tabs if tabs is Array else (tabs as Dictionary).values())


## "" while the pad has a place in `panel`, or the panel is closed.
func _lost(panel: Variant) -> String:
	if not is_instance_valid(panel) or not panel.is_visible_in_tree():
		return ""
	var owner: Control = _focus()
	if owner == null:
		return "nothing has the focus"
	if not panel.is_ancestor_of(owner):
		for other: Node in _tree().get_nodes_in_group(QuestsUI.MODAL_GROUP):
			if other != panel and other is CanvasItem and (other as CanvasItem).is_visible_in_tree() and other.is_ancestor_of(owner):
				return ""  # A press may open another panel over this one.
		return "the focus left for %s" % owner
	if not PadPlace.can_press(owner) and not _is_open_tab(panel, owner):
		return "the focus is on the grey '%s'" % owner.get(&"text")
	return ""


## Opens `panel` again for each kind of button in it, and presses one of that kind with A.
func _press_each_kind(what: String, open: Callable) -> PackedStringArray:
	var problems: PackedStringArray = []
	var done: Array[String] = []
	var more: Array[bool] = [true]
	while more[0]:
		more[0] = false
		var problem: String = await _on_a_late_farm(func(holder: Node) -> String:
			var panel: Control = open.call(holder)
			await _frames()
			if not panel.is_visible_in_tree():
				return "it did not open."
			for control: Control in _pads._wanted(panel):
				var kind: String = _kind(control as BaseButton)
				if kind in done or kind in NOT_PRESSED:
					continue
				done.append(kind)
				more[0] = true
				control.grab_focus()
				_pads._pad(JOY_BUTTON_A)
				await _frames(3)
				var list: OptionButton = control as OptionButton if is_instance_valid(control) else null
				if list != null and list.get_popup().visible:
					_pads._pad(JOY_BUTTON_A)
					await _frames(3)
				var lost: String = _lost(panel)
				return "" if lost == "" else "after A on '%s' %s." % [kind, lost]
			return "")
		_tree().paused = false
		if problem != "":
			problems.append("%s: %s" % [what, problem])
	return problems


## The signals of the farm, the clock and the session that `panel` listens to.
func _heard(panel: Control) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for source: Node in [GameState, GameClock, CoopSession]:
		for info: Dictionary in source.get_signal_list():
			for link: Dictionary in source.get_signal_connection_list(info["name"]):
				if (link["callable"] as Callable).get_object() == panel:
					out.append({ "name": info["name"], "args": info["args"], "call": link["callable"] })
	return out


## Stands on one button of each kind, and sends each signal: nothing changed, so the pad must
## still be on that same button.
func _send_each_signal(what: String, open: Callable) -> String:
	return await _on_a_late_farm(func(holder: Node) -> String:
		var panel: Control = open.call(holder)
		await _frames()
		var problems: PackedStringArray = []
		var kinds: Array[String] = []
		for control: Control in _pads._wanted(panel):
			if not _kind(control as BaseButton) in kinds:
				kinds.append(_kind(control as BaseButton))
		for heard: Dictionary in _heard(panel):
			if heard["name"] in [&"lost", &"farm_loaded"]:
				continue  # These close the panel.
			var args: Array = []
			for arg: Dictionary in heard["args"]:
				args.append(type_convert("", int(arg["type"])) if int(arg["type"]) != TYPE_OBJECT else null)
			for kind: String in kinds:
				var stood: Control = null
				for control: Control in _pads._wanted(panel):
					if _kind(control as BaseButton) == kind and stood == null:
						stood = control
				if stood == null:
					continue
				stood.grab_focus()
				var words: String = str(stood.get(&"text"))
				(heard["call"] as Callable).callv(args)
				await _frames(1)
				var lost: String = _lost(panel)
				if lost == "" and panel.is_visible_in_tree() and (_kind(_focus() as BaseButton) != kind or str(_focus().get(&"text")) != words):
					lost = "the focus went to '%s'" % _focus().get(&"text")
				if lost != "":
					problems.append("%s: %s, on '%s', %s." % [what, heard["name"], kind, lost])
		_tree().paused = false
		return "\n".join(problems))


func test_every_press_keeps_the_pad_in_the_panel() -> String:
	var problems: PackedStringArray = []
	var panels: Dictionary = _panels()
	for what: String in panels:
		problems.append_array(await _press_each_kind(what, panels[what]))
	return "\n".join(problems)


func test_every_signal_leaves_the_pad_where_it_is() -> String:
	var problems: PackedStringArray = []
	var panels: Dictionary = _panels()
	for what: String in panels:
		var problem: String = await _send_each_signal(what, panels[what])
		if problem != "":
			problems.append(problem)
	return "\n".join(problems)


# --- One at a time ----------------------------------------------------------------

func _key() -> String:
	return "" if _focus() == null else str(_focus().get_meta(PadPlace.KEY, _focus().get(&"text")))


## The control of `panel` with this key.
func _keyed(panel: Node, key: String) -> Control:
	for node: Node in panel.find_children("*", "Control", true, false):
		if str(node.get_meta(PadPlace.KEY, "")) == key:
			return node as Control
	return null


## Stands on `key` and presses A.
func _press(panel: Node, key: String) -> void:
	_keyed(panel, key).grab_focus()
	_pads._pad(JOY_BUTTON_A)
	await _frames(3)


func _open(what: String, holder: Node) -> Control:
	var panel: Control = _panels()[what].call(holder)
	await _frames()
	return panel


## These two presses exercise one-press cooking. A special order always opens the game.
func _master_porridge() -> void:
	GameState.recipes_known.get_or_add(_me(), {})["reed_porridge"] = 10
	if CookingBar.special(GameState.world_seed, GameClock.get_day_index(), "reed_porridge"):
		GameClock.elapsed_days += 1


func test_cooking_the_last_ingredients_goes_to_something_that_works() -> String:
	return await _on_a_late_farm(func(holder: Node) -> String:
		_master_porridge()
		var kitchen: Control = await _open("Kitchen", holder)
		await _press(kitchen, "cook reed_porridge")
		if not GameState.harvest_bin.is_empty() or not (_keyed(kitchen, "cook reed_porridge") as Button).disabled:
			return "Precondition: the only two reeds are cooked."
		return "" if _key() == "eat reed_porridge" else "With nothing left to cook the nearest is the first dish, went to '%s'." % _key())


func test_eating_the_last_dish_goes_to_the_next_then_to_the_tab() -> String:
	return await _on_a_late_farm(func(holder: Node) -> String:
		GameState.harvest_bin.clear()
		var kitchen: CookingUI = await _open("Kitchen", holder)
		await _press(kitchen, "eat reed_stew")
		if _keyed(kitchen, "eat reed_stew") != null or _key() != "eat reed_porridge":
			return "The stew is gone, so the pad goes to the porridge, went to '%s'." % _key()
		_pads._pad(JOY_BUTTON_A)
		await _frames(3)
		if _key() != "eat reed_porridge":
			return "One porridge is left, so the pad stays on it, went to '%s'." % _key()
		_pads._pad(JOY_BUTTON_A)
		await _frames(3)
		return "" if _focus() == kitchen._tab_buttons[CookingUI.TAB_COOK] else "With nothing left the tab takes it, went to '%s'." % _key())


## A guest's kitchen: the host answers late, and the farm changes in between.
func test_a_friends_change_while_the_host_is_asked() -> String:
	return await _on_a_late_farm(func(holder: Node) -> String:
		GameState.harvest_bin.append_array([{ "crop_id": "biscuit_reed" }, { "crop_id": "biscuit_reed" }])
		_master_porridge()
		var kitchen: CookingUI = await _open("Kitchen", holder)
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
			await _tree().process_frame
			GameState.cooking_changed.emit()  # A friend's.
			await _tree().process_frame
			FarmCommands.guest = false  # On the host's PC.
			var answer: Variant = FarmCommands.execute(_me(), action, arguments)
			FarmCommands.guest = true
			return answer
		for step: Array in [["cook reed_porridge", "cook reed_porridge"], ["eat reed_stew", "eat reed_porridge"]]:
			_keyed(kitchen, step[0]).grab_focus()
			_pads._pad(JOY_BUTTON_A)
			for i: int in 6:
				await _frames(1)
				if _focus() == null or not kitchen.is_ancestor_of(_focus()):
					return "%s: the pad lost its place while the host was asked." % step[0]
			if _key() != step[1]:
				return "%s: after the answer the pad is on '%s'." % [step[0], _key()]
		if GameState.harvest_bin.size() != 2 or (GameState.dishes_held[_me()] as Dictionary).get("reed_stew", 0) != 0:
			return "Precondition: the host cooked one and served one."
		return "")


## The experiment: an ingredient used up, then CLEAR. TRY is never landed on by itself.
func test_the_pot_keeps_the_pad() -> String:
	return await _on_a_late_farm(func(holder: Node) -> String:
		GameState.walk_collectibles["pond_cress"] = 2
		var kitchen: CookingUI = await _open("Kitchen, experiment", holder)
		await _press(kitchen, "add pond_cress")
		if not _key().begins_with("add ") or _key() == "add pond_cress":
			return "With the cress in the pot the pad goes to another ingredient, went to '%s'." % _key()
		await _press(kitchen, "clear")
		return "" if _key().begins_with("add ") else "An empty pot leads back to the ingredients, went to '%s'." % _key())


## A second press by habit must not take another piece off the floor, or buy one.
func test_removing_pieces_never_lands_on_remove_or_buy() -> String:
	return await _on_a_late_farm(func(holder: Node) -> String:
		var house: Control = await _open("House, IN THE HOUSE", holder)
		for y: int in [2, 0, 1]:  # The last in the list first: only rows above it are left.
			var left: int = (GameState.house_state["pieces"] as Array).size()
			await _press(house, "piece 0,%d,0 remove" % y)
			if (GameState.house_state["pieces"] as Array).size() != left - 1:
				return "Precondition: the piece at %d is removed." % y
			if _lost(house) != "" or _focus() is Button and (_focus() as Button).text in ["REMOVE", "BUY"]:
				return "After REMOVE at %d the pad is on '%s' (%s)." % [y, (_focus().get(&"text") if _focus() != null else ""), _lost(house)]
			if left > 1 and not (_key().begins_with("piece ") and _key().ends_with("move")):
				return "While pieces are left the pad goes to a MOVE, went to '%s'." % _key()
		return "")


## Kestrel's: once a standard is bought, by this player or a friend, the pad is on nothing that
## buys or sells. Before that, each press leaves it on the same row.
func test_kestrels_case_never_lands_on_a_buy() -> String:
	return await _on_a_late_farm(func(holder: Node) -> String:
		StateHelper.new()._kestrel_setup()
		GameState.pairing_state = Pairing.clean()
		GameState.pairing_state["slings"] = { "cobalt_sentinel+curlyhair": 6 }
		var case_ui: Control = await _open("Kestrel's case", holder)
		var ids: Array[String] = GameState.kestrel_catalog().filter(func(id: String) -> bool: return GameState.kestrel_purchase_problem(id) == "")
		if ids.size() < 2:
			return "Precondition: two standards can be bought."
		await _press(case_ui, ids[1])
		if _key() != ids[1] or not (_focus() as Button).text.begins_with("PRESS AGAIN"):
			return "The first press stays on its row, went to '%s'." % _key()
		await _press(case_ui, ids[1])
		if not GameState.owned_standards.has(ids[1]) or not _spends_nothing(case_ui):
			return "After a purchase the pad went to '%s'." % _focus().get(&"text")
		_keyed(case_ui, ids[0]).grab_focus()
		GameState.add_credits(5)
		if _key() != ids[0]:
			return "A sale moved the pad to '%s'." % _key()
		if GameState.buy_from_kestrel(ids[0]) != "":
			return "Precondition: a friend buys the other one."
		GameState.add_credits(5)
		if not _spends_nothing(case_ui):
			return "After a friend's purchase the pad went to '%s'." % _focus().get(&"text")
		for i: int in 2:
			await _press(case_ui, KestrelUI.SELL_SLINGS)
		return "" if Pairing.sling_count(GameState) == 0 and _spends_nothing(case_ui) else "After the slings the pad went to '%s'." % _focus().get(&"text"))


func _spends_nothing(panel: Control) -> bool:
	var words: String = str(_focus().get(&"text")) if _focus() != null else ""
	return _lost(panel) == "" and not ["BUY ", "SELL ", "PRESS AGAIN"].any(func(start: String) -> bool: return words.begins_with(start))


func test_a_friends_sale_leaves_the_house_alone() -> String:
	return await _on_a_late_farm(func(holder: Node) -> String:
		var house: HouseUI = await _open("House", holder)
		var list: ScrollContainer = house._rows.get_parent()
		_keyed(house, "buy decor_shop_curtain").grab_focus()
		await _frames()
		list.scroll_vertical += 60  # The row now stands higher than the edge it came in at.
		await _frames()
		var at: int = list.scroll_vertical
		if at <= 0:
			return "Precondition: the list is scrolled down."
		for i: int in 3:
			GameState.add_credits(50)
			await _frames()
		if _key() != "buy decor_shop_curtain" or list.scroll_vertical != at:
			return "A sale moved the pad to '%s', the list from %d to %d." % [_key(), at, list.scroll_vertical]
		house._show_tab(HouseUI.TAB_PETS)
		var picker: OptionButton = house._pet_picker
		picker.grab_focus()
		_pads._pad(JOY_BUTTON_A)
		await _frames()
		GameState.add_credits(50)
		await _frames()
		if house._pet_picker != picker or not picker.get_popup().visible:
			return "A sale closed the open list of pets."
		_pads._pad(JOY_BUTTON_DPAD_DOWN)
		_pads._pad(JOY_BUTTON_A)
		await _frames(3)
		var picked: String = str(house._pet_picker.get_selected_metadata())
		GameState.add_credits(50)
		await _frames()
		if picked == "hen" or str(house._pet_picker.get_selected_metadata()) != picked or _key() != "pet":
			return "The picked pet must stay picked, got '%s', the pad on '%s'." % [house._pet_picker.get_selected_metadata(), _key()]
		return "" if house._cash.text == "%s CR" % SP811.integer(GameState.credits) else "The sale must show once the list is shut.")


## The focus is taken only from a row that is built again.
func test_nothing_takes_the_focus_from_another_panel() -> String:
	return await _on_a_late_farm(func(holder: Node) -> String:
		var field := LineEdit.new()
		for what: String in ["Kitchen", "House", "Robots", "Hydroponic trays", "Trader", "Plan board", "Pets", "Kestrel's case"]:
			var panel: Control = _panels()[what].call(holder)
			if field.get_parent() == null:
				holder.add_child(field)
			for heard: Dictionary in _heard(panel):
				field.grab_focus()
				(heard["call"] as Callable).callv((heard["args"] as Array).map(func(arg: Dictionary) -> Variant: return type_convert("", int(arg["type"])) if int(arg["type"]) != TYPE_OBJECT else null))
				await _frames(1)
				if not field.has_focus():
					return "%s: %s took the focus out of a text field." % [what, heard["name"]]
			panel.free()
		return "")


## A click gives a button the focus without its ring. A rebuild must not draw one, or scroll.
func test_the_mouse_player_sees_no_ring_and_no_jump() -> String:
	return await _on_a_late_farm(func(holder: Node) -> String:
		var house: HouseUI = await _open("House", holder)
		var list: ScrollContainer = house._rows.get_parent()
		_keyed(house, "buy decor_shop_chair").grab_focus(true)
		await _frames()
		list.scroll_vertical = 40  # The wheel, away from it.
		await _frames()
		GameState.add_credits(50)
		await _frames()
		if _key() != "buy decor_shop_chair" or _focus().has_focus(true):
			return "The ring must stay hidden (the focus on '%s')." % _key()
		return "" if list.scroll_vertical == 40 else "The list jumped from 40 to %d." % list.scroll_vertical)


## Somebody reading a grey row is not moved off it by a friend.
func test_a_grey_button_somebody_went_to_keeps_the_pad() -> String:
	return await _on_a_late_farm(func(holder: Node) -> String:
		GameState.harvest_bin.clear()
		_master_porridge()
		var kitchen: Control = await _open("Kitchen", holder)
		_keyed(kitchen, "cook roast_turnip").grab_focus()
		GameState.cooking_changed.emit()
		await _frames()
		if _key() != "cook roast_turnip":
			return "Kitchen: moved to '%s'." % _key()
		kitchen.hide()
		var trays: Control = await _open("Hydroponic trays", holder)
		_keyed(trays, "harvest").grab_focus()
		GameState.hydro_changed.emit()
		await _frames()
		return "" if _key() == "harvest" else "Trays: moved to '%s'." % _key())


func test_planting_moves_on_and_a_friends_harvest_too() -> String:
	return await _on_a_late_farm(func(holder: Node) -> String:
		var trays: Control = await _open("Hydroponic trays", holder)
		await _press(trays, "plant")
		if GameState.hydro_trays.is_empty() or _key() != "treatment":
			return "After planting the pad goes on to the treatments, went to '%s'." % _key()
		_keyed(trays, "tend").grab_focus()
		GameState.hydro_trays.clear()
		GameState.hydro_changed.emit()  # A friend's harvest.
		await _frames()
		return "" if _lost(trays) == "" else _lost(trays))


func test_the_pad_stays_with_its_robot_card() -> String:
	return await _on_a_late_farm(func(holder: Node) -> String:
		var robots: Control = await _open("Robots", holder)
		var second: Button = null
		for node: Node in robots.find_children("*", "Button", true, false):
			if (node as Button).text.begins_with("REMOVE CARD 2"):
				second = node
		second.grab_focus()
		var words: String = second.text.replace("CARD 2", "CARD 1")
		GameState.calibration_recorded.emit({})
		if _focus() == null or _focus().get(&"text") != second.text:
			return "A calibration must leave the pad where it is."
		GameState.remove_robot_card(ROBOT, 0)  # A friend's.
		await _frames()
		if _focus() == null or _focus().get(&"text") != words:
			return "With card 1 gone the pad stays with its card, went to '%s'." % _key()
		_pads._pad(JOY_BUTTON_A)
		await _frames(3)
		if not GameState.robot_cards(ROBOT).is_empty() or _lost(robots) != "" or _key() == "trellis":
			return "After REMOVE CARD the pad stays with the robot, went to '%s'." % _key()
		return "" if _key().begins_with(ROBOT) else "After REMOVE CARD the pad stays with the robot, went to '%s'." % _key())


func test_a_half_typed_nameplate_stays() -> String:
	return await _on_a_late_farm(func(holder: Node) -> String:
		var robots: RobotsUI = await _open("Robots", holder)
		var field: LineEdit = _keyed(robots, ROBOT + " name")
		field.grab_focus()
		field.edit()
		field.text = ""
		for letter: String in ["B", "o", "t"]:
			field.insert_text_at_caret(letter)
		field.text_changed.emit(field.text)
		field.caret_column = 1
		GameState.robots_changed.emit()
		await _frames()
		var now: LineEdit = _focus() as LineEdit
		if now == null or now == field or now.text != "Bot" or now.caret_column != 1 or not now.is_editing():
			return "The typed name must stay, with its cursor: %s." % ("no field has the focus" if now == null else "'%s' at %d" % [now.text, now.caret_column])
		robots.open_nameplate_keyboard(ROBOT, now)
		GameState.robots_changed.emit()
		robots._keyboard.text_changed.emit("Bolt")
		robots._keyboard.close()
		robots._keyboard.finished.emit("Bolt")
		if (_keyed(robots, ROBOT + " name") as LineEdit).text != "Bolt" or _key() != ROBOT + " plate":
			return "The on-screen keyboard must write to the field that is there now ('%s', the pad on '%s')." % [(_keyed(robots, ROBOT + " name") as LineEdit).text, _key()]
		_pads._pad(JOY_BUTTON_A)
		await _frames(3)
		return "" if GameState.robots[ROBOT].get("nameplate", "") == "Bolt" and _key() == ROBOT + " plate" else "SET NAMEPLATE keeps its place, went to '%s'." % _key())


## The last greens sold, the last bracket made: the button is grey, so the pad moves on.
func test_the_last_trade_and_the_last_bracket() -> String:
	return await _on_a_late_farm(func(holder: Node) -> String:
		for step: Array in [["Trader", "trade", "goods"], ["Fabrication bench", "craft", "recipe"]]:
			var panel: Control = await _open(step[0], holder)
			await _press(panel, step[1])
			if not (_keyed(panel, step[1]) as Button).disabled or _key() != step[2]:
				return "%s: went to '%s'." % [step[0], _key()]
			panel.hide()
		return "")


## A second press by habit must not let a robot sign with fewer looks. HOWS goes from strict to loose.
func test_changing_who_signs_never_lands_on_a_looser_way() -> String:
	return await _on_a_late_farm(func(holder: Node) -> String:
		var robots: Control = await _open("Robots", holder)
		for now: String in ReviewPlan.HOWS:
			for next: String in ReviewPlan.HOWS:
				if next == now:
					continue
				var problem: String = GameState.set_robot_card_signing(ROBOT, 1, now)
				if problem != "":
					return "Precondition, %s: %s" % [now, problem]
				GameState.robots_changed.emit()
				await _frames()
				var key: String = ""
				for node: Node in robots.find_children("*", "Button", true, false):
					var its: String = str(node.get_meta(PadPlace.KEY, ""))
					if its.contains(" signs ") and its.ends_with(" " + next):
						key = its
				if key == "":
					return "Precondition: no button changes %s to %s." % [now, next]
				await _press(robots, key)
				if ReviewPlan.how_of(GameState.robot_cards(ROBOT)[1]) != next:
					return "The press must change %s to %s." % [now, next]
				var looser: bool = _key().contains(" signs ") and ReviewPlan.HOWS.find(_key().get_slice(" ", _key().get_slice_count(" ") - 1)) > ReviewPlan.HOWS.find(next)
				if looser or not _key().begins_with(ROBOT) or _lost(robots) != "":
					return "From %s to %s the pad went to '%s'." % [now, next, _key()]
		return "")


func test_a_keyboard_inside_a_hidden_panel_ignores_keys() -> String:
	var viewport := SubViewport.new()
	_tree().root.add_child(viewport)
	var page := Control.new()
	viewport.add_child(page)
	var keyboard := PadKeyboard.new()
	page.add_child(keyboard)
	keyboard.open()
	page.hide()
	var key := InputEventKey.new()
	key.keycode = KEY_A
	key.physical_keycode = KEY_A
	key.unicode = "a".unicode_at(0)
	key.pressed = true
	viewport.push_input(key)
	var problem: String = "A hidden keyboard ate a key." if viewport.is_input_handled() else ""
	viewport.free()
	return problem


func test_a_row_that_needs_a_stand_keeps_the_pad() -> String:
	return await _on_a_late_farm(func(holder: Node) -> String:
		GameState.decor_found.erase("decor_dish_stand")
		var house: HouseUI = await _open("House, DISHES", holder)
		var row: Control = _keyed(house, "display reed_stew")
		if row == null or not (row as Button).disabled:
			return "Precondition: the dish has a grey row."
		row.grab_focus()
		GameState.add_credits(50)
		await _frames()
		return "" if _key() == "display reed_stew" else "A friend's sale moved the pad to '%s'." % _key())
