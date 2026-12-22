class_name CookingUI
extends Control
## Slice 330: the kitchen panel. Tabs: COOK (known recipes and the dishes in hand to eat
## or hand to a friend), EXPERIMENT (try ingredients together), RECIPE BOOK (what you know, what is locked, hints).
## Every command goes through FarmCommands, so a guest asks the host. Every text is a [PLACEHOLDER].

const TAB_COOK: int = 0
const TAB_EXPERIMENT: int = 1
const TAB_BOOK: int = 2
const ORANGE: Color = Color(0.95, 0.6, 0.3)

var tab: int = TAB_COOK
var _tab_buttons: Array[Button] = []
var _body: VBoxContainer
var _note: Label
var _close_button: Button
## The experiment pot: ingredient ids, one per unit.
var _pot: Array[String] = []
var _busy: bool = false
## The dish being handed over: its friends to pick from show under it. "" for none.
var _giving: String = ""


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 0)
	panel.add_theme_stylebox_override(&"panel", PlanBoardUI._panel_style())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	panel.add_child(column)
	column.add_child(PlanBoardUI._label("KITCHEN", ORANGE, 30))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override(&"separation", 8)
	column.add_child(tabs)
	for index: int in 3:
		var button: Button = PlanBoardUI._button(["COOK", "EXPERIMENT", "RECIPE BOOK"][index])
		button.pressed.connect(_show_tab.bind(index))
		tabs.add_child(button)
		_tab_buttons.append(button)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 360)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", 6)
	scroll.add_child(_body)
	_note = PlanBoardUI._label("", PlanBoardUI.AMBER, 16)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_note)
	_close_button = PlanBoardUI._button("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"))
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_close_button.pressed.connect(hide)
	column.add_child(_close_button)
	GameState.cooking_changed.connect(_refresh)
	hide()


func open() -> void:
	_note.text = ""
	_pot.clear()
	_giving = ""
	show()
	_show_tab(tab)
	_tab_buttons[tab].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		if _giving != "":
			# Slice 452: the friend list is the innermost thing open, so back closes only it.
			var was: String = _giving
			_giving = ""
			_refresh()
			_focus_near(was)
		else:
			hide()
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func _pid() -> String:
	return GameState.local_player_id


func _show_tab(index: int) -> void:
	tab = index
	_giving = ""
	_refresh()


func _refresh() -> void:
	if not visible or _body == null:
		return
	# The rows are built again, so a pad gets back the button it was on (PadPlace).
	var place: Dictionary = PadPlace.note(_body)
	for child: Node in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	for index: int in _tab_buttons.size():
		_tab_buttons[index].disabled = index == tab
	match tab:
		TAB_COOK:
			_build_cook()
		TAB_EXPERIMENT:
			_build_experiment()
		_:
			_build_book()
	PadPlace.put_back(_body, place, _tab_buttons[tab], _busy)


func _text(text: String, color: Color = SkillsUI.TEXT, size: int = 18) -> Label:
	var label: Label = PlanBoardUI._label(text, color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _ingredient_line(r: Dictionary) -> String:
	var bits: Array[String] = []
	for id: Variant in r["ingredients"]:
		var have: int = Cooking.have(GameState, _pid(), str(id))
		bits.append("%d %s (%d)" % [int(r["ingredients"][id]), Cooking.ingredient_name(str(id)), have])
	return ", ".join(bits)


func _buff_line(r: Dictionary) -> String:
	var buff: Dictionary = r["buff"]
	return "%s +%d %% for %d min" % [str(buff["kind"]).replace("_", " "), roundi(float(buff["magnitude"]) * 100.0), roundi(float(buff["duration_s"]) / 60.0)]


# --- COOK ----------------------------------------------------------------------------

func _build_cook() -> void:
	var cooking_level: int = Cooking.level(GameState, _pid())
	_body.add_child(_text("Cooking level %d" % cooking_level, SkillsUI.TEAL, 20))
	var any: bool = false
	for id: String in Cooking.recipe_ids():
		if Cooking.status(GameState, _pid(), id) != "known":
			continue
		any = true
		var r: Dictionary = Cooking.recipe(id)
		var row := HBoxContainer.new()
		_body.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		info.add_child(_text(str(r["name"])))
		info.add_child(_text("%s  [%s]" % [_ingredient_line(r), _buff_line(r)], SkillsUI.TEXT, 14))
		var button: Button = PlanBoardUI._button("COOK")
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.disabled = _busy or Cooking.plan(GameState, _pid(), r).is_empty()
		button.pressed.connect(_cook.bind(id))
		PadPlace.tag(button, "cook " + id)
		row.add_child(button)
	if not any:
		_body.add_child(_text("You know no recipes yet. Reach a higher level, find recipe cards, or experiment."))
	_body.add_child(_text("DISHES IN HAND", SkillsUI.TEAL, 20))
	var dishes: Array[Dictionary] = Cooking.displayable_dishes(GameState, _pid())
	if dishes.is_empty():
		_body.add_child(_text("Nothing to eat."))
	for dish: Dictionary in dishes:
		var row := HBoxContainer.new()
		_body.add_child(row)
		var info := _text("%s ×%d  [%s]" % [str(dish["name"]), int(dish["count"]), _buff_line(Cooking.recipe(str(dish["id"])))])
		row.add_child(info)
		var eat: Button = PlanBoardUI._button("EAT")
		eat.disabled = _busy
		eat.pressed.connect(_eat.bind(str(dish["id"])))
		PadPlace.tag(eat, "eat " + str(dish["id"]))
		row.add_child(eat)
		if GameState.players_present().size() > 1:
			_add_give(row, str(dish["id"]))
	var active: Array[Dictionary] = MealBuffs.active(_pid())
	for buff: Dictionary in active:
		_body.add_child(_text("Active: %s +%d %% (%d s left)" % [str(buff["kind"]).replace("_", " "), roundi(float(buff["magnitude"]) * 100.0), ceili(float(buff["remaining_s"]))], PlanBoardUI.AMBER, 16))


## GIVE beside EAT, for a farm with company; pressed, the friends within reach show under the
## dish. Every text is a [PLACEHOLDER].
func _add_give(row: HBoxContainer, dish_id: String) -> void:
	var give: Button = PlanBoardUI._button("GIVE")
	give.disabled = _busy
	give.name = "Give_%s" % dish_id
	PadPlace.tag(give, "give " + dish_id)
	give.pressed.connect(_pick_friend.bind("" if _giving == dish_id else dish_id))
	row.add_child(give)
	if _giving != dish_id:
		return
	var friends: Array[String] = GameState.plate_friends(GameState.local_player_id)
	if friends.is_empty():
		_body.add_child(_text("Nobody else is in the dome to take it.", PlanBoardUI.AMBER, 16))
		return
	var hands := HFlowContainer.new()
	hands.name = "Friends"
	hands.alignment = FlowContainer.ALIGNMENT_END
	_body.add_child(hands)
	for friend_id: String in friends:
		var to: Button = PlanBoardUI._button("TO %s" % CoopUI.player_name(friend_id))
		to.disabled = _busy
		to.pressed.connect(_give.bind(dish_id, friend_id))
		PadPlace.tag(to, "to " + friend_id)
		hands.add_child(to)


## Opens or closes the friends under a dish, and puts a pad on the first of them.
func _pick_friend(dish_id: String) -> void:
	if _busy:
		return
	var was: String = _giving
	_giving = dish_id
	_refresh()
	_focus_near(dish_id if dish_id != "" else was)


## Puts the pad on something real after the screen was rebuilt: the first friend while the list
## is open, else the GIVE of `dish_id`, else the first button of the page, else the tab.
func _focus_near(dish_id: String) -> void:
	if not visible:
		return
	var hands: Node = _body.get_node_or_null("Friends")
	if hands != null and hands.get_child_count() > 0:
		(hands.get_child(0) as Button).grab_focus()
		return
	var give: Node = _body.find_child("Give_%s" % dish_id, true, false)
	if give is Button and not (give as Button).disabled:
		(give as Button).grab_focus()
		return
	for node: Node in _body.find_children("*", "Button", true, false):
		if not (node as Button).disabled and not node.is_queued_for_deletion():
			(node as Button).grab_focus()
			return
	_close_button.grab_focus()


func _give(dish_id: String, friend_id: String) -> void:
	if _busy:
		return
	_busy = true
	var answer: Variant = await FarmCommands.request(&"give_dish", [dish_id, friend_id])
	_busy = false
	if str(answer) == "":
		_giving = ""
		_note.text = "You hand %s the %s." % [CoopUI.player_name(friend_id), Cooking.dish_name(dish_id)]
	else:
		_note.text = str(answer)
	_refresh()
	_focus_near(dish_id)


func _cook(recipe_id: String) -> void:
	if _busy:
		return
	_busy = true
	var answer: Variant = await FarmCommands.request(&"cook_dish", [recipe_id])
	_busy = false
	_note.text = str((answer as Dictionary).get("text", "")) if answer is Dictionary else str(answer)
	_refresh()


func _eat(dish_id: String) -> void:
	if _busy:
		return
	_busy = true
	var answer: Variant = await FarmCommands.request(&"eat_dish", [dish_id])
	_busy = false
	if str(answer) == "":
		MealBuffs.apply_dish(_pid(), dish_id)
		_note.text = "You eat the %s." % Cooking.dish_name(dish_id)
	else:
		_note.text = str(answer)
	_refresh()


# --- EXPERIMENT ----------------------------------------------------------------------

func _build_experiment() -> void:
	_body.add_child(_text("Put up to %d ingredients in the pot and see what happens. A wrong guess wastes them." % Cooking.MAX_PICKS))
	var pot_names: Array[String] = []
	for id: String in _pot:
		pot_names.append(Cooking.ingredient_name(id))
	_body.add_child(_text("POT: " + (", ".join(pot_names) if not pot_names.is_empty() else "empty"), ORANGE, 20))
	var actions := HBoxContainer.new()
	_body.add_child(actions)
	var try_button: Button = PlanBoardUI._button("TRY IT")
	try_button.disabled = _busy or _pot.is_empty()
	try_button.pressed.connect(_try)
	PadPlace.tag(try_button, "try", true)  # A wrong guess wastes what is in the pot.
	actions.add_child(try_button)
	var clear_button: Button = PlanBoardUI._button("CLEAR")
	clear_button.disabled = _pot.is_empty()
	clear_button.pressed.connect(func() -> void:
		_pot.clear()
		_refresh())
	PadPlace.tag(clear_button, "clear")
	actions.add_child(clear_button)
	_body.add_child(_text("INGREDIENTS", SkillsUI.TEAL, 20))
	var held: Array[String] = Cooking.held_ingredients(GameState, _pid())
	if held.is_empty():
		_body.add_child(_text("You hold no ingredients. Harvest crops or explore the caves."))
	for id: String in held:
		var in_pot: int = _pot.count(id)
		var left: int = Cooking.have(GameState, _pid(), id) - in_pot
		var add: Button = PlanBoardUI._button("%s  (%d)" % [Cooking.ingredient_name(id), left])
		add.disabled = left <= 0 or _pot.size() >= Cooking.MAX_PICKS
		add.pressed.connect(_add_to_pot.bind(id))
		PadPlace.tag(add, "add " + id)
		_body.add_child(add)


func _add_to_pot(id: String) -> void:
	if _pot.size() < Cooking.MAX_PICKS:
		_pot.append(id)
	_refresh()


func _try() -> void:
	_busy = true
	var answer: Variant = await FarmCommands.request(&"experiment_dish", [_pot.duplicate()])
	_busy = false
	if answer is Dictionary:
		_note.text = str(answer.get("text", ""))
		if bool(answer.get("ok", false)):
			_pot.clear()
	else:
		_note.text = str(answer)
	_refresh()


# --- RECIPE BOOK ---------------------------------------------------------------------

func _build_book() -> void:
	for id: String in Cooking.recipe_ids():
		var r: Dictionary = Cooking.recipe(id)
		match Cooking.status(GameState, _pid(), id):
			"known":
				_body.add_child(_text("%s  (level %d)" % [str(r["name"]), int(r["min_level"])], SkillsUI.TEXT, 18))
				_body.add_child(_text("%s  [%s]  %s" % [_ingredient_line(r), _buff_line(r), str(r["hint"])], SkillsUI.TEXT, 14))
			"locked":
				_body.add_child(_text("%s: needs Cooking level %d" % [str(r["name"]), int(r["min_level"])], PlanBoardUI.AMBER, 16))
			_:
				_body.add_child(_text("???  (level %d)  %s" % [int(r["min_level"]), str(r["hint"])], SkillsUI.TEXT, 16))
