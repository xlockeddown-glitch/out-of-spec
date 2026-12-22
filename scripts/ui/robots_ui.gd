class_name RobotsUI
extends Control
## Robots at Bram's bay: order one, see what its sensors still need, release it.
## The order button is pressed twice.

## The phone fills the screen from this fraction of its width (field_phone_hud.tscn).
const PHONE_LEFT_ANCHOR: float = FieldPhoneHUD.LEFT_ANCHOR
const TEAL: Color = Color("38E1C6")
const AMBER: Color = Color("F5A623")
const TEXT: Color = Color(0.85, 0.95, 0.88)
const DIM: Color = Color(0.6, 0.68, 0.63)

## The Loom uses the same card editor without the bay controls.
var cards_only: bool = false

## Emitted, just before the view hides, only when the player closes it
## (the CLOSE button or ui_cancel); not when it is hidden any other way.
signal closed

var _funds: Label
var _rows: VBoxContainer
var _result: Label
var _close_button: Button
var _keyboard: PadKeyboard
var _keyboard_field: LineEdit = null
var _keyboard_robot_id: String = ""
## The frame whose order button has been pressed once.
var _armed_id: String = ""
## The robot whose proposal has its HOW? line open.
var _how_id: String = ""
## Nameplates typed and not set yet, by robot, kept while the rows are built again.
var _typed: Dictionary = {}


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Centered in the area left of the phone, not the whole screen.
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.anchor_right = 1.0 if cards_only else PHONE_LEFT_ANCHOR
	center.offset_right = 0.0
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 0)
	panel.add_theme_stylebox_override(&"panel", PlanBoardUI._panel_style())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	column.add_child(PlanBoardUI._label("ROBOTS", TEAL, 30))
	if not cards_only:
		column.add_child(PlanBoardUI._label("A new robot's sensors are uncalibrated. Each needs a traceable, passing calibration at the bench before the robot is released.", DIM, 18))
		_funds = PlanBoardUI._label("", TEXT, 20)
		column.add_child(_funds)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override(&"separation", 6)
	scroll.add_child(_rows)
	_result = PlanBoardUI._label("", AMBER, 20)
	column.add_child(_result)
	_close_button = PlanBoardUI._button("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"))
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_close_button.pressed.connect(_close)
	column.add_child(_close_button)
	_keyboard = PadKeyboard.new()
	_keyboard.text_changed.connect(_on_keyboard_text)
	_keyboard.finished.connect(_on_keyboard_finished)
	_keyboard.cancelled.connect(_on_keyboard_cancelled)
	add_child(_keyboard)
	GameState.robots_changed.connect(_on_robots_changed)
	# The other player may calibrate a commissioning robot's sensor.
	GameState.calibration_recorded.connect(_on_robots_changed.unbind(1))
	hide()


func _close() -> void:
	if _keyboard != null and _keyboard.visible:
		_keyboard.close()
	_keyboard_field = null
	_keyboard_robot_id = ""
	closed.emit()
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _keyboard != null and _keyboard.visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		_close()
	# No key press reaches the farm or the scene swap behind the view.
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func open() -> void:
	_armed_id = ""
	_how_id = ""
	_typed.clear()
	_result.text = ""
	_refresh()
	show()
	_focus_row("")


func _on_robots_changed() -> void:
	if visible:
		_refresh()


## Builds the rows again. A pad gets back the button it was on (PadPlace).
func _refresh() -> void:
	var place: Dictionary = PadPlace.note(_rows)
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_build_rows()
	if _keyboard_robot_id != "":
		_keyboard_field = _find_row(_keyboard_robot_id + " name") as LineEdit
	PadPlace.put_back(_rows, place, _close_button)


func _build_rows() -> void:
	if cards_only:
		for key: Variant in GameState.robots:
			var id: String = str(key)
			if GameState.robots[key]["state"] == "released":
				_rows.add_child(PlanBoardUI._label(GameState.robot_display_name(id), TEAL, 20))
				_add_card_rows(id)
		if _rows.get_child_count() == 0:
			_rows.add_child(PlanBoardUI._label("No released robots.", DIM, 18))
		return
	_funds.text = "You have %s CR, %s crystal ore and %s silk." % [SP811.integer(GameState.credits),
		SP811.integer(GameState.crystal_ore), GameState.spool_count_text()]
	for frame: Dictionary in DataManager.get_records(&"robots", "frames"):
		_rows.add_child(_order_row(frame))
	for id: Variant in GameState.robots:
		_add_robot_rows(str(id))


func _order_row(frame: Dictionary) -> Button:
	var id: String = frame["id"]
	var button: Button = PlanBoardUI._button("")
	PadPlace.tag(button, id, true)
	var text: String = "%s, %s" % [frame["display_name"], GameState.robot_cost_text(id)]
	button.text = ("PRESS AGAIN TO BUILD: %s" if id == _armed_id else "BUILD %s") % text
	button.pressed.connect(_on_order_pressed.bind(id))
	return button


func _add_robot_rows(id: String) -> void:
	var robot: Dictionary = GameState.robots[id]
	match robot["state"]:
		"assembling":
			_rows.add_child(PlanBoardUI._label("%s: assembling, ready the morning of day %s" % [
				GameState.robot_display_name(id), SP811.integer(robot["done_day"])], TEXT, 20))
		"released":
			_add_interlock_rows(id)
			_add_card_rows(id)
		_:
			_rows.add_child(PlanBoardUI._label("%s: commissioning" % GameState.robot_display_name(id), AMBER, 20))
			for sensor_id: String in GameState.robot_sensor_ids(id):
				var problem: String = GameState.robot_sensor_problem(sensor_id)
				_rows.add_child(PlanBoardUI._label("    %s: %s" % [GameState.instrument_name(sensor_id, true),
					"ready" if problem == "" else problem], DIM if problem == "" else AMBER, 18))
			var release: Button = PlanBoardUI._button("RELEASE %s" % GameState.robot_display_name(id))
			PadPlace.tag(release, id, true)
			release.pressed.connect(_on_release_pressed.bind(id))
			_rows.add_child(release)
	if GameState.lab_gate_open(Cosmetics.GATE_ROBOT_PAINT):
		_add_cosmetic_rows(id)


func _add_cosmetic_rows(id: String) -> void:
	var paint_id: String = GameState.robot_paint(id)
	var plate: String = str(GameState.robots[id].get("nameplate", ""))
	var next_paint: String = Cosmetics.next_robot_paint(paint_id)
	var paint_btn: Button = PlanBoardUI._button("PAINT %s: %s -> %s" % [
		GameState.robot_display_name(id), Cosmetics.robot_paint_name(paint_id), Cosmetics.robot_paint_name(next_paint)])
	PadPlace.tag(paint_btn, id + " paint")
	paint_btn.pressed.connect(_on_paint_pressed.bind(id))
	_rows.add_child(paint_btn)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override(&"separation", 8)
	var field := LineEdit.new()
	field.max_length = Cosmetics.MAX_NAMEPLATE
	field.placeholder_text = "Nameplate (max 12)"
	field.text = str(_typed.get(id, plate))
	field.text_changed.connect(func(value: String) -> void: _typed[id] = value)
	PadPlace.tag(field, id + " name")
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.gui_input.connect(_on_nameplate_field_input.bind(id, field))
	bar.add_child(field)
	var type_btn: Button = PlanBoardUI._button("TYPE")
	PadPlace.tag(type_btn, id + " type")
	type_btn.pressed.connect(open_nameplate_keyboard.bind(id, field))
	bar.add_child(type_btn)
	var save_btn: Button = PlanBoardUI._button("SET NAMEPLATE")
	PadPlace.tag(save_btn, id + " plate")
	save_btn.pressed.connect(_on_nameplate_pressed.bind(id, field))
	bar.add_child(save_btn)
	_rows.add_child(bar)


## Opens the on-screen pad keyboard for a robot's nameplate LineEdit.
func open_nameplate_keyboard(id: String, field: LineEdit) -> void:
	if _keyboard == null or not visible or not is_instance_valid(field):
		return
	_keyboard_robot_id = id
	_keyboard_field = field
	_keyboard.open(field.text, Cosmetics.MAX_NAMEPLATE)


func _on_nameplate_field_input(event: InputEvent, id: String, field: LineEdit) -> void:
	if not visible or (_keyboard != null and _keyboard.visible):
		return
	if event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed \
			and (event as InputEventJoypadButton).button_index == JOY_BUTTON_A:
		get_viewport().set_input_as_handled()
		open_nameplate_keyboard(id, field)


func _on_keyboard_text(value: String) -> void:
	if is_instance_valid(_keyboard_field):
		_keyboard_field.text = value
		_typed[_keyboard_robot_id] = value


func _on_keyboard_finished(value: String) -> void:
	_on_keyboard_text(value)
	var rid: String = _keyboard_robot_id
	_keyboard_field = null
	_keyboard_robot_id = ""
	if is_inside_tree() and visible and rid != "":
		_focus_row(rid + " plate")


func _on_keyboard_cancelled() -> void:
	_on_keyboard_text(_keyboard.text())
	var rid: String = _keyboard_robot_id
	_keyboard_field = null
	_keyboard_robot_id = ""
	if is_inside_tree() and visible and rid != "":
		_focus_row(rid + " plate")


func _on_paint_pressed(id: String) -> void:
	if _keyboard != null and _keyboard.visible:
		return
	_armed_id = ""
	var next_paint: String = Cosmetics.next_robot_paint(GameState.robot_paint(id))
	var plate: String = str(GameState.robots.get(id, {}).get("nameplate", ""))
	_show_result(await FarmCommands.request(&"set_robot_cosmetic", [id, next_paint, plate]), "Paint updated.")
	_refresh()


func _on_nameplate_pressed(id: String, field: LineEdit) -> void:
	if _keyboard != null and _keyboard.visible:
		return
	_armed_id = ""
	var paint_id: String = GameState.robot_paint(id)
	var problem: String = await FarmCommands.request(&"set_robot_cosmetic", [id, paint_id, field.text])
	if problem == "":
		_typed.erase(id)
	_show_result(problem, "Nameplate updated.")
	_refresh()


## A released robot's state and, with its interlock tripped, the button for it.
func _add_interlock_rows(id: String) -> void:
	var overridden: bool = GameState.is_interlock_overridden(id)
	var bad: String = GameState.robot_bad_sensor_names(id)
	var state: String = "released"
	if overridden:
		state = "INTERLOCK OVERRIDDEN" + (", %s out of tolerance" % bad if bad != "" else "")
	elif bad != "":
		state = "%s out of tolerance. Holding." % bad
	_rows.add_child(PlanBoardUI._label("%s: %s" % [GameState.robot_display_name(id), state], TEAL if state == "released" else AMBER, 20))
	if state == "released":
		return
	var row: String = id + " interlock"
	var text: String = "ARM INTERLOCK" if overridden else "OVERRIDE INTERLOCK (Vance fines it)"
	var button: Button = PlanBoardUI._button(("PRESS AGAIN TO " if row == _armed_id else "") + text)
	PadPlace.tag(button, row, true)
	button.pressed.connect(_on_interlock_pressed.bind(id, row, not overridden))
	_rows.add_child(button)


func _on_interlock_pressed(id: String, row: String, on: bool) -> void:
	if on and _armed_id != row:
		_armed_id = row
		_result.text = ""
	else:
		_armed_id = ""
		_show_result(await FarmCommands.request(&"set_interlock_override", [id, on]), "Interlock overridden." if on else "Interlock armed.")
	_refresh()


## A released robot's job cards, top to bottom, then the cards it can be given.
func _add_card_rows(id: String) -> void:
	var cards: Array = GameState.robot_cards(id)
	var credential: String = FormC1.panel_line(GameState, id)
	if credential != "":
		_rows.add_child(PlanBoardUI._label("    " + credential, TEXT, 18))
	_add_proposal_rows(id)
	if not cards.is_empty():
		_rows.add_child(PlanBoardUI._label("    " + JigProposal.works_as(cards), DIM, 18))
	if ReviewPlan.in_force(GameState.robots[id]):
		for text: String in ReviewPlan.panel_lines(GameState.robots[id]):
			_rows.add_child(PlanBoardUI._label("    " + text, TEXT, 18))
	var card_keys: Array[String] = _card_keys(cards)
	for i: int in cards.size():
		if cards[i]["job"] == GameState.JOB_CALIBRATE:
			var now: String = ReviewPlan.how_of(cards[i])
			_rows.add_child(PlanBoardUI._label("    Card %s now: %s" % [SP811.integer(i + 1), JigProposal.line("signing/" + now)], TEXT, 18))
			# HOWS goes from the strictest to the loosest. The pad never lands by itself on a looser one.
			for how: String in ReviewPlan.HOWS:
				if how != now:
					_add_card_button("CARD %s, CHANGE TO: %s" % [SP811.integer(i + 1), JigProposal.line("signing/" + how)],
						"%s signs %s %s" % [id, card_keys[i], how], FarmCommands.request.bind(&"set_robot_card_signing", [id, i, how]),
						JigProposal.line("signing_done/" + how), ReviewPlan.HOWS.find(how) > ReviewPlan.HOWS.find(now))
		_add_card_button("REMOVE CARD %s: %s" % [SP811.integer(i + 1), GameState.robot_card_text(cards[i])],
			"%s remove %s" % [id, card_keys[i]], FarmCommands.request.bind(&"remove_robot_card", [id, i]), "Card removed.", true)
	if cards.size() >= GameState.robot_card_slots():
		return
	var water_gate: String = GameState.robot_job_gate(GameState.JOB_WATER)
	if water_gate == "":
		_add_card_button("ADD CARD: WATER all plots at 06:00 every day", id + " clock",
			FarmCommands.request.bind(&"add_robot_card", [id, "clock", 6, 1]), "Card added.")
		_add_card_button("ADD CARD: WATER all plots when the soil reads off target", id + " soil",
			FarmCommands.request.bind(&"add_robot_card", [id, "soil", 6, 1]), "Card added.")
	else:
		_rows.add_child(PlanBoardUI._label("    " + water_gate, DIM, 18))
	if not cards.any(func(card: Dictionary) -> bool: return card["job"] == GameState.JOB_COLLECT):
		var problem: String = GameState.robot_job_gate(GameState.JOB_COLLECT)
		if problem == "":
			problem = GameState.robot_collect_problem(id)
		if problem == "":
			_add_card_button("ADD CARD: COLLECT SPOOL from each tank once a day, from 06:00", id + " spool",
				FarmCommands.request.bind(&"add_robot_collect_card", [id]), "Card added.")
		else:
			_rows.add_child(PlanBoardUI._label("    " + problem, DIM, 18))
	var gate: String = GameState.robot_job_gate(GameState.JOB_CALIBRATE)
	if gate != "":
		_rows.add_child(PlanBoardUI._label("    " + gate, DIM, 18))
		return
	for target: String in GameState.robot_calibrate_targets(id):
		if cards.any(func(card: Dictionary) -> bool: return card.get("target", "") == target):
			continue
		_add_card_button("ADD CARD: CALIBRATE %s as it comes due" % GameState.instrument_name(target, true),
			"%s calibrate %s" % [id, target], FarmCommands.request.bind(&"add_robot_calibrate_card", [id, target, "due", 6, 1]), "Card added.")
		_add_card_button("ADD CARD: CALIBRATE %s when its record nears the guard band" % GameState.instrument_name(target, true),
			"%s calibrate %s amber" % [id, target],
			FarmCommands.request.bind(&"add_robot_calibrate_card", [id, target, "amber", 6, 1]), "Card added.")
	var gaps: Dictionary = GameState.robot_calibrate_gaps(id)
	for reason: String in gaps:
		var names: Array = gaps[reason].map(func(unit: String) -> String: return GameState.instrument_name(unit, true))
		_rows.add_child(PlanBoardUI._label("    No CALIBRATE card for %s. %s" % [", ".join(names), reason], DIM, 18))


## The calibration a robot proposes, with its answers (JigProposal).
func _add_proposal_rows(id: String) -> void:
	if str(GameState.robot_proposals.get(id, {}).get("state", "")) == JigProposal.READING:
		_rows.add_child(PlanBoardUI._label("    Reading the %s again." % GameState.instrument_name(GameState.robot_proposals[id]["target"], true), DIM, 18))
		return
	var proposal: Dictionary = JigProposal.open_one(GameState, id)
	if proposal.is_empty():
		return
	_rows.add_child(JigCardUI.make(GameState, proposal))
	var number: int = proposal["number"]
	# HOW? comes first: what gets the focus when a card arrives must not sign it.
	var how: Button = PlanBoardUI._button("HOW?")
	PadPlace.tag(how, id + " how")
	how.pressed.connect(_on_how_pressed.bind(id))
	_rows.add_child(how)
	if _how_id == id:
		_rows.add_child(PlanBoardUI._label(JigProposal.line("how"), TEXT, 18))
	_add_card_button("ACCEPT AND SIGN", "%s accept %s" % [id, number],
		FarmCommands.request.bind(&"answer_jig_proposal", [id, number, true]), "Signed. The record is in the log.", true)
	_add_card_button("REJECT AND READ AGAIN", "%s reject %s" % [id, number],
		FarmCommands.request.bind(&"answer_jig_proposal", [id, number, false]), "Rejected. It reads again.", true)


func _on_how_pressed(id: String) -> void:
	_how_id = "" if _how_id == id else id
	_refresh()


## `careful`: the focus never lands on it by itself (PadPlace).
func _add_card_button(text: String, row: String, action: Callable, done: String, careful: bool = false) -> void:
	var button: Button = PlanBoardUI._button(text)
	PadPlace.tag(button, row, careful)
	button.pressed.connect(_on_card_pressed.bind(action, done))
	_rows.add_child(button)


## A key for each card that stays with it when another card is removed: what it does, and
## which one of its kind it is.
static func _card_keys(cards: Array) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	for card: Dictionary in cards:
		var kind: String = "%s_%s_%s_%s_%s" % [card["job"], card["trigger"], card.get("target", ""), card["hour"], card["every_days"]]
		seen[kind] = int(seen.get(kind, 0)) + 1
		out.append("%s#%d" % [kind, seen[kind]])
	return out


func _on_card_pressed(action: Callable, done: String) -> void:
	_armed_id = ""
	_show_result(await action.call(), done)
	_refresh()


func _on_order_pressed(id: String) -> void:
	var problem: String = GameState.robot_build_problem(id)
	if problem == "" and _armed_id != id:
		_armed_id = id
		_result.text = ""
	else:
		_armed_id = ""
		if problem == "":
			problem = await FarmCommands.request(&"build_robot", [id])
		_show_result(problem, "Ordered.")
	_refresh()


func _on_release_pressed(id: String) -> void:
	_armed_id = ""
	_show_result(await FarmCommands.request(&"release_robot", [id]), "Released.")
	_refresh()


func _show_result(problem: String, done: String) -> void:
	_result.text = problem if problem != "" else done
	_result.add_theme_color_override(&"font_color", AMBER if problem != "" else TEAL)


## The control in the rows with this key, or null.
func _find_row(key: String) -> Control:
	for node: Node in _rows.find_children("*", "Control", true, false):
		if key != "" and str(node.get_meta(PadPlace.KEY, "")) == key:
			return node as Control
	return null


## Keyboard and gamepad focus: the row with this key, else the first button, else CLOSE.
func _focus_row(key: String) -> void:
	var target: Control = _find_row(key)
	if target == null:
		for child: Node in _rows.get_children():
			if child is Button:
				target = child as Control
				break
	(target if target != null else _close_button).grab_focus()
