class_name RobotsUI
extends Control
## Robots at Bram's bay: order one, see what its sensors still need, release it.
## The order button is pressed twice.

## The phone fills the screen from this fraction of its width (field_phone_hud.tscn).
const PHONE_LEFT_ANCHOR: float = FieldPhoneHUD.LEFT_ANCHOR
const Setup: GDScript = preload("res://scripts/ui/tractor_setup_ui.gd")
const TEAL: Color = PaperTheme.GOOD
const AMBER: Color = PaperTheme.WARN
const TEXT: Color = PaperTheme.INK
const DIM: Color = PaperTheme.MUTED
## The robots' cards take these in turn.
const PASTELS: Array[Color] = [PaperTheme.MINT, PaperTheme.LILAC, PaperTheme.PEACH, PaperTheme.BLUE, PaperTheme.GREEN]

## The Loom uses the same card editor without the bay controls.
var cards_only: bool = false
var play_setup: Callable
var stopped: Callable
var _setup: Setup

## Emitted, just before the view hides, when the player closes it (the CLOSE
## button or ui_cancel) and when loading a book closes it; not when it is hidden
## any other way.
signal closed

var _funds: Label
var _shell: DomeShell
var _rows: VBoxContainer
## The card that is being filled: one for ordering, one for each robot.
var _card: VBoxContainer
## Its pastel.
var _color: Color = PaperTheme.HONEY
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
	_shell = DomeShell.new(self, "ROBOTS", DomeShell.WIDE, &"wrench", PaperTheme.HONEY)
	# Centered in the area left of the phone, not the whole screen.
	GameSettings.bus().phone_changed.connect(_stay_beside_phone)
	_stay_beside_phone()
	get_viewport().size_changed.connect(_stay_beside_phone)
	if not cards_only:
		_shell.body.add_child(ScopeTheme.label("Nobody has calibrated a new robot's sensors yet. Each one needs a traceable calibration at the bench, and has to pass it, before you can release the robot.", DIM, 18))
	_rows = _shell.list(_shell.body, 0.5, 560.0)
	_result = ScopeTheme.label("", AMBER, 20)
	_shell.body.add_child(_result)
	_close_button = _shell.close
	_close_button.pressed.connect(_close)
	_keyboard = PadKeyboard.new()
	_keyboard.text_changed.connect(_on_keyboard_text)
	_keyboard.finished.connect(_on_keyboard_finished)
	_keyboard.cancelled.connect(_on_keyboard_cancelled)
	add_child(_keyboard)
	GameState.robots_changed.connect(_on_robots_changed)
	if not cards_only:
		GameState.farm_loaded.connect(_loaded)
		visibility_changed.connect(_on_visibility_changed)
	# The other player may calibrate a commissioning robot's sensor.
	GameState.calibration_recorded.connect(_on_robots_changed.unbind(1))
	hide()


func _stay_beside_phone() -> void:
	(get_child(0) as Control).anchor_right = 1.0 if cards_only or GameSettings.put_away() else FieldPhoneHUD.left_anchor(get_viewport_rect().size)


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
	_shell.fit()
	_refresh()
	show()
	_focus_row("")


func _loaded() -> void:
	_typed.clear()
	_armed_id = ""
	_how_id = ""
	_result.text = ""
	if visible:
		_close()


func _on_visibility_changed() -> void:
	if not visible and is_instance_valid(_setup):
		_setup.queue_free()


func _on_robots_changed() -> void:
	if is_instance_valid(_setup) and (not GameState.robots.has(_setup.robot_id) or (not _setup.busy and _setup.seen != _setup.snapshot())):
		# Gone, or another player set or bought it: never under a running round.
		_setup.queue_free()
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
				_next_card()
				_add_head(GameState.robot_display_name(id), id)
				_add_card_rows(id)
		if _rows.get_child_count() == 0:
			_rows.add_child(ScopeTheme.label("You have no released robots yet.", DIM, 18))
		return
	_card = DomeShell.card(_rows, PaperTheme.HONEY)
	_funds = DomeShell.words("You have %s CR, %s crystal ore and %s silk." % [SP811.integer(GameState.credits),
		SP811.integer(GameState.crystal_ore), GameState.spool_count_text()], &"coin", PaperTheme.HONEY)
	_card.add_child(_funds)
	for frame: Dictionary in DataManager.get_records(&"robots", "frames"):
		_card.add_child(_order_row(frame))
	for id: Variant in GameState.robots:
		_next_card()
		_add_robot_rows(str(id))


## The next robot's card, in the next pastel.
func _next_card() -> void:
	_color = PASTELS[_rows.get_child_count() % PASTELS.size()]
	_card = DomeShell.card(_rows, _color)


## A robot's name with its state: the words of the line and a chip.
func _add_head(text: String, id: String) -> void:
	var state: PanelContainer
	match GameState.robots[id]["state"]:
		"assembling":
			state = DomeShell.chip("ASSEMBLING", DomeShell.OFF)
		"released":
			if GameState.is_interlock_overridden(id):
				state = DomeShell.chip("OVERRIDDEN", DomeShell.BAD)
			elif GameState.robot_bad_sensor_names(id) != "":
				state = DomeShell.chip("HOLDING", DomeShell.CARE)
			else:
				state = DomeShell.chip("RELEASED", DomeShell.GOOD)
		_:
			state = DomeShell.chip("COMMISSIONING", DomeShell.CARE)
	_card.add_child(DomeShell.row(DomeShell.words(text, &"wrench", _color, 22), [state]))


func _order_row(frame: Dictionary) -> Button:
	var id: String = frame["id"]
	var button: Button = DomeShell.primary(DomeShell.long_key(""))
	PadPlace.tag(button, id, true)
	var text: String = "%s, %s" % [frame["display_name"], GameState.robot_cost_text(id)]
	button.text = ("PRESS AGAIN TO BUILD: %s" if id == _armed_id else "BUILD %s") % text
	button.pressed.connect(_on_order_pressed.bind(id))
	return button


func _add_robot_rows(id: String) -> void:
	var robot: Dictionary = GameState.robots[id]
	match robot["state"]:
		"assembling":
			_add_head("%s: being assembled, ready on the morning of day %s" % [
				GameState.robot_display_name(id), SP811.integer(robot["done_day"])], id)
		"released":
			_add_interlock_rows(id)
			_add_card_rows(id)
		_:
			_add_head("%s: commissioning" % GameState.robot_display_name(id), id)
			for sensor_id: String in GameState.robot_sensor_ids(id):
				var problem: String = GameState.robot_sensor_problem(sensor_id)
				_card.add_child(DomeShell.row(ScopeTheme.label("%s: %s" % [GameState.instrument_name(sensor_id, true),
					"ready" if problem == "" else problem], DIM if problem == "" else AMBER, 18),
					[DomeShell.chip("READY", DomeShell.GOOD) if problem == "" else DomeShell.chip("NOT READY", DomeShell.CARE)]))
			var release: Button = DomeShell.primary(DomeShell.long_key("RELEASE %s" % GameState.robot_display_name(id)))
			PadPlace.tag(release, id, true)
			release.pressed.connect(_on_release_pressed.bind(id))
			_card.add_child(release)
			_add_joint_rows(id)
	if GameState.lab_gate_open(Cosmetics.GATE_ROBOT_PAINT):
		_add_cosmetic_rows(id)


func _add_joint_rows(id: String) -> void:
	var grade: String = GameState.robot_grade(id)
	_card.add_child(ScopeTheme.label("Grade: " + grade, PaperTheme.ink_of(MinigameScore.grade_color(grade)), 20))
	var chance: String = GameState.robots[id].get("overhaul", "")
	if grade != MinigameScore.RARE and chance != "used":
		var buy: bool = grade != MinigameScore.UNGRADED and chance != "pending"
		var joints: Button = DomeShell.long_key("OVERHAUL" if buy else "SET THE JOINTS")
		PadPlace.tag(joints, id + " joints", true)
		joints.pressed.connect(_on_joints_pressed.bind(id))
		_card.add_child(joints)


func _on_joints_pressed(id: String) -> void:
	if is_instance_valid(_setup) or not GameState.robots.has(id):
		return
	if stopped.is_valid() and not stopped.call():
		_result.text = "Stop the rover first."
		return
	_armed_id = ""
	_result.text = ""
	_shell.panel.hide()
	_setup = Setup.new()
	_setup.robot_id = id
	_setup.play = play_setup
	_setup.tree_exited.connect(_setup_closed.bind(id))
	add_child(_setup)


func _setup_closed(id: String) -> void:
	_setup = null
	_shell.panel.show()
	if is_visible_in_tree():
		# No joints button left (paid try used, best grade): CLOSE, never a button that spends.
		var joints: Control = _find_row(id + " joints")
		(joints if joints != null else _close_button).grab_focus()


func _add_cosmetic_rows(id: String) -> void:
	var paint_id: String = GameState.robot_paint(id)
	var plate: String = str(GameState.robots[id].get("nameplate", ""))
	var next_paint: String = Cosmetics.next_robot_paint(paint_id)
	var paint_btn: Button = DomeShell.long_key("PAINT %s: %s -> %s" % [
		GameState.robot_display_name(id), Cosmetics.robot_paint_name(paint_id), Cosmetics.robot_paint_name(next_paint)])
	PadPlace.tag(paint_btn, id + " paint")
	paint_btn.pressed.connect(_on_paint_pressed.bind(id))
	_card.add_child(paint_btn)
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
	var type_btn: Button = DomeShell.key("TYPE")
	PadPlace.tag(type_btn, id + " type")
	type_btn.pressed.connect(open_nameplate_keyboard.bind(id, field))
	bar.add_child(type_btn)
	var save_btn: Button = DomeShell.key("SET NAMEPLATE")
	PadPlace.tag(save_btn, id + " plate")
	save_btn.pressed.connect(_on_nameplate_pressed.bind(id, field))
	bar.add_child(save_btn)
	_card.add_child(bar)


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
	_show_result(await FarmCommands.request(&"set_robot_cosmetic", [id, next_paint, GameState.KEEP_ROBOT_FIELD]), "Paint updated.")
	_refresh()


func _on_nameplate_pressed(id: String, field: LineEdit) -> void:
	if _keyboard != null and _keyboard.visible:
		return
	_armed_id = ""
	var problem: String = await FarmCommands.request(&"set_robot_cosmetic", [id, GameState.KEEP_ROBOT_FIELD, field.text])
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
		state = "%s out of tolerance, so it has stopped work." % bad
	_add_head("%s: %s" % [GameState.robot_display_name(id), state], id)
	if state == "released":
		return
	var row: String = id + " interlock"
	var text: String = "ARM INTERLOCK" if overridden else "OVERRIDE INTERLOCK (Vance fines it)"
	var button: Button = DomeShell.long_key(("PRESS AGAIN TO " if row == _armed_id else "") + text)
	PadPlace.tag(button, row, true)
	button.pressed.connect(_on_interlock_pressed.bind(id, row, not overridden))
	_card.add_child(button)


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
		_card.add_child(ScopeTheme.label(credential, TEXT, 18))
	_add_proposal_rows(id)
	if not cards_only:
		_add_joint_rows(id)
	if not cards.is_empty():
		_card.add_child(ScopeTheme.label(JigProposal.works_as(cards), DIM, 18))
	if ReviewPlan.in_force(GameState.robots[id]):
		for text: String in ReviewPlan.panel_lines(GameState.robots[id]):
			_card.add_child(ScopeTheme.label(text, TEXT, 18))
	var card_keys: Array[String] = _card_keys(cards)
	_card.add_child(DomeShell.row(DomeShell.head("JOB CARDS", &"paper", _color), [DomeShell.chip("%s OF %s IN USE" % [
		SP811.integer(cards.size()), SP811.integer(GameState.robot_card_slots())], DomeShell.GOOD if not cards.is_empty() else DomeShell.OFF)]))
	for i: int in cards.size():
		var kind: String = GameState.robot_card_kind(cards[i])
		if cards[i]["job"] == GameState.JOB_CALIBRATE:
			var now: String = ReviewPlan.how_of(cards[i])
			_card.add_child(ScopeTheme.label("Card %s now: %s" % [SP811.integer(i + 1), JigProposal.line("signing/" + now)], TEXT, 18))
			# HOWS goes from the strictest to the loosest. The pad never lands by itself on a looser one.
			for how: String in ReviewPlan.HOWS:
				if how != now:
					_add_card_button("CARD %s, CHANGE TO: %s" % [SP811.integer(i + 1), JigProposal.line("signing/" + how)],
						"%s signs %s %s" % [id, card_keys[i], how], FarmCommands.request.bind(&"set_robot_card_signing", [id, i, how, kind]),
						JigProposal.line("signing_done/" + how), ReviewPlan.HOWS.find(how) > ReviewPlan.HOWS.find(now))
		_add_card_button("REMOVE CARD %s: %s" % [SP811.integer(i + 1), GameState.robot_card_text(cards[i])],
			"%s remove %s" % [id, card_keys[i]], FarmCommands.request.bind(&"remove_robot_card", [id, i, kind]), "Card removed.", true)
	if cards.size() >= GameState.robot_card_slots():
		return
	var water_gate: String = GameState.robot_job_gate(GameState.JOB_WATER)
	if water_gate == "":
		_add_card_button("ADD CARD: WATER all plots at 06:00 every day", id + " clock",
			FarmCommands.request.bind(&"add_robot_card", [id, "clock", 6, 1]), "Card added.")
		_add_card_button("ADD CARD: WATER all plots when the soil reads off target", id + " soil",
			FarmCommands.request.bind(&"add_robot_card", [id, "soil", 6, 1]), "Card added.")
	else:
		_card.add_child(ScopeTheme.label(water_gate, DIM, 18))
	if not cards.any(func(card: Dictionary) -> bool: return card["job"] == GameState.JOB_COLLECT):
		var problem: String = GameState.robot_job_gate(GameState.JOB_COLLECT)
		if problem == "":
			problem = GameState.robot_collect_problem(id)
		if problem == "":
			_add_card_button("ADD CARD: COLLECT SPOOL from each tank once a day, from 06:00", id + " spool",
				FarmCommands.request.bind(&"add_robot_collect_card", [id]), "Card added.")
		else:
			_card.add_child(ScopeTheme.label(problem, DIM, 18))
	var gate: String = GameState.robot_job_gate(GameState.JOB_CALIBRATE)
	if gate != "":
		_card.add_child(ScopeTheme.label(gate, DIM, 18))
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
		_card.add_child(ScopeTheme.label("You can't add a CALIBRATE card for %s. %s" % [", ".join(names), reason], DIM, 18))


## The calibration a robot proposes, with its answers (JigProposal).
func _add_proposal_rows(id: String) -> void:
	if str(GameState.robot_proposals.get(id, {}).get("state", "")) == JigProposal.READING:
		_card.add_child(ScopeTheme.label("It is reading the %s again." % GameState.instrument_name(GameState.robot_proposals[id]["target"], true), DIM, 18))
		return
	var proposal: Dictionary = JigProposal.open_one(GameState, id)
	if proposal.is_empty():
		return
	_card.add_child(JigCardUI.make(GameState, proposal))
	var number: int = proposal["number"]
	# HOW? comes first: what gets the focus when a card arrives must not sign it.
	var how: Button = DomeShell.key("HOW?")
	PadPlace.tag(how, id + " how")
	how.pressed.connect(_on_how_pressed.bind(id))
	_card.add_child(how)
	if _how_id == id:
		_card.add_child(ScopeTheme.label(JigProposal.line("how"), TEXT, 18))
	_add_card_button("ACCEPT AND SIGN", "%s accept %s" % [id, number],
		FarmCommands.request.bind(&"answer_jig_proposal", [id, number, true]), "Signed. The record is in the log.", true)
	_add_card_button("REJECT AND READ AGAIN", "%s reject %s" % [id, number],
		FarmCommands.request.bind(&"answer_jig_proposal", [id, number, false]), "Rejected. It will read again.", true)


func _on_how_pressed(id: String) -> void:
	_how_id = "" if _how_id == id else id
	_refresh()


## `careful`: the focus never lands on it by itself (PadPlace).
func _add_card_button(text: String, row: String, action: Callable, done: String, careful: bool = false) -> void:
	var button: Button = DomeShell.long_key(text)
	PadPlace.tag(button, row, careful)
	button.pressed.connect(_on_card_pressed.bind(action, done))
	_card.add_child(button)


## A key for each card that stays with it when another card is removed: what it does, and
## which one of its kind it is.
static func _card_keys(cards: Array) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	for card: Dictionary in cards:
		var kind: String = GameState.robot_card_kind(card)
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
		var buttons: Array[Node] = _rows.find_children("*", "Button", true, false)
		if not buttons.is_empty():
			target = buttons[0] as Control
	(target if target != null else _close_button).grab_focus()
