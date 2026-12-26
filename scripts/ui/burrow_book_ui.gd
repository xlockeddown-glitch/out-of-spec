class_name BurrowBookUI
extends CanvasLayer
## One page at the bays or the board. The host checks the evening or card last shown. On the board
## it turns over to the Dealer Agreement (BurrowPaper).

const SMALL: int = BurrowBedUI.SMALL
const BODY: int = BurrowBedUI.BODY

var station: String
var kind: String
var _blocked_before: bool
var _focus_before: Control
var _busy: bool = false
var _closing: bool = false
var _panel := PanelContainer.new()
var _buttons: Dictionary[String, Button] = {}
var _stops: Array[Button] = []
var _summary: Label
var _detail: Label
var _help: Label
var _message: Label
var _value: Label
var _show_help: bool = false
var _choice: int = -1
var _armed: bool = false
var _day: int = 0
var _up: bool = false
var _rounds: Dictionary = {}
var _card: Dictionary = {}
var _rack: Dictionary = {}
var _sold: int = 0
# A guest's reply may arrive before its copy of the book.
var _sent: int = 0
var _written: int = 0
var _signing: bool = false
var _signed: int = 0
var _paper: bool = false
# Whose names the paper shows. Signing sends their number.
var _people: Array[String] = []


static func line(key: String) -> String:
	return BurrowCase.line("book/" + key)


## Let the beds restore focus and walking before taking them over.
static func from_bay(beds: BurrowBedUI) -> void:
	var parent: Node = beds.get_parent()
	var bay: String = beds.kind
	var tree: SceneTree = beds.get_tree()
	beds.close()
	await beds.tree_exited
	await tree.process_frame
	# The whole room may have gone with the beds.
	if is_instance_valid(parent):
		open_for(parent, "bays", bay)


static func open_for(from: Node, where: String, bay: String = "") -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree() or BurrowBedUI.reach_problem(where) != "":
		return false
	var tree: SceneTree = from.get_tree()
	if QuestsUI.other_panel_open(tree):
		return false
	var page := BurrowBookUI.new()
	page.station = where
	page.kind = bay
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(page)
	return true


func _ready() -> void:
	add_to_group(BurrowBedUI.GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.08, 0.05, 0.08, 0.68)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	center.add_child(_panel)
	var style: StyleBoxFlat = PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	_panel.add_theme_stylebox_override(&"panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	_panel.add_child(column)
	_text(column, 40, 32).text = line(station)
	# The paper is longer than the card, and turning it over may not move the buttons.
	_summary = _text(column, 120 if station == "cards" else 70, BODY)
	_detail = _text(column, 110 if station == "cards" else 96, SMALL)
	_help = _text(column, 90, SMALL)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	column.add_child(row)
	if station == "bays":
		_button(row, "help", line("help"), _explain)
		_button(row, "less", "-", _choose.bind(-1))
		_value = _text(row, 52, BODY)
		_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_button(row, "more", "+", _choose.bind(1))
		_button(row, "write", line("write"), _write)
	else:
		_button(row, "help", line("about"), _explain)
		_button(row, "paper", BurrowPaper.line("turn"), _turn)
		_button(row, "send", line("send"), _arm)
		# This space stays reserved, even while the answer is coming back.
		var slot := MarginContainer.new()
		slot.custom_minimum_size.x = 240
		row.add_child(slot)
		_button(slot, "yes", line("yes"), _send)
	var footer := HBoxContainer.new()
	column.add_child(footer)
	_message = _text(footer, 80, SMALL, ScopeTheme.AMBER)
	_button(footer, "close", BurrowBedUI.line("close"), close)
	_buttons["close"].size_flags_horizontal = Control.SIZE_SHRINK_END
	_buttons["close"].custom_minimum_size.x = 160
	_buttons["close"].size_flags_vertical = Control.SIZE_SHRINK_CENTER
	get_viewport().size_changed.connect(_fit)
	GameState.burrow_end_changed.connect(_changed)
	GameState.pairing_changed.connect(_changed)
	_fit()
	_refresh()
	if station == "bays":
		# A second press on "Count the doors" must not open Taddy's list, which has the answer.
		if not _buttons["more"].disabled:
			_buttons["more"].grab_focus()


func _fit() -> void:
	_panel.custom_minimum_size.x = minf(1080.0, get_viewport().get_visible_rect().size.x - 24.0)


func _text(parent: Control, height: int, size: int, color: Color = ScopeTheme.INK) -> Label:
	var label: Label = PlanBoardUI._label("", color, size)
	label.custom_minimum_size.y = height
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, press: Callable) -> void:
	var button: Button = PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", SMALL)
	button.custom_minimum_size.y = 52
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(press)
	parent.add_child(button)
	_buttons[key] = button


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	_closing = true
	queue_free()


func _process(_delta: float) -> void:
	if BurrowBedUI.reach_problem(station) != "":
		close()
	elif not _busy and station == "bays" and (_day != GameClock.get_day_index() or _up != _awake()):
		if _day != GameClock.get_day_index():
			_message.text = PlayerText.glue(BurrowCase.line("round/day")) if _choice >= 0 else ""
		_refresh()
	elif not _busy and _paper and (_people != GameState.players_present() or _detail.text != _paper_says()):
		_refresh()  # People and their names change without word from the book.


func _awake() -> bool:
	return SpiderHabits.part_now(kind) != SpiderHabits.Part.DAY


func _changed(keep_answer: bool = false) -> void:
	if _busy or _closing:
		return
	var state: Dictionary = GameState.burrow_end_state
	var card: Dictionary = state["order"]
	if station == "bays" and not state["homes"].has(kind):
		close()
		return
	var notice: String = ""
	var own_sale: bool = _sent != 0 and card.get("number", 0) == _sent
	if card.get("number", 0) != _card.get("number", 0) or card.get("kind", "") != _card.get("kind", ""):
		notice = BurrowCase.line("order/changed")
	elif card != _card:
		notice = "" if own_sale else line("sold")
	elif _sold != state["sold"]:
		notice = line("sold")
	elif _rack != GameState.pairing_state["slings"] and not own_sale:
		notice = line("rack_changed")
	if card.get("filled", 0) != 0:
		_sent = 0  # Our own sale has arrived.
	if _rounds != state["rounds"]:
		for bay: String in state["rounds"]:
			var rows: Array = state["rounds"][bay]
			if rows == _rounds.get(bay, []):
				continue
			if bay == kind and rows.back()["day"] == _written:
				_written = 0
			else:
				notice = line("counted")
	if _signed != state["signed"] and not _signing:
		notice = BurrowPaper.line("friend")
	if state["signed"] != 0:
		_signing = false  # Our own signing has arrived.
	if notice != "":
		_armed = false
		if keep_answer and _message.text != PlayerText.glue(notice):
			notice = _message.text + " " + notice
		_message.text = PlayerText.glue(notice)
	_refresh()


func _refresh() -> void:
	var focus: Control = get_viewport().gui_get_focus_owner()
	var state: Dictionary = GameState.burrow_end_state
	_card = state["order"].duplicate()
	_rounds = state["rounds"].duplicate(true)
	_sold = state["sold"]
	_signed = state["signed"]
	_rack = GameState.pairing_state["slings"].duplicate()
	if _day != GameClock.get_day_index():
		# What was seen or listed last evening is not tonight's.
		_choice = -1
		_show_help = _show_help and station != "bays"
	_day = GameClock.get_day_index()
	for button: Button in _buttons.values():
		button.disabled = _busy
	_buttons["close"].disabled = false  # An answer may never come.
	if station == "bays":
		_draw_round(state["homes"][kind]["count"])
	else:
		_buttons["help"].text = BurrowPaper.line("about") if _paper else line("about")
		_buttons["paper"].text = BurrowPaper.line("back" if _paper else "turn")
		_buttons["send"].text = BurrowPaper.line("sign") if _paper else line("send")
		_buttons["yes"].text = BurrowPaper.line("yes") if _paper else line("yes")
		if _paper:
			_draw_paper()
		else:
			_draw_card()
	_stops.clear()
	for button: Button in _buttons.values():
		if button.is_visible_in_tree() and not button.disabled:
			_stops.append(button)
		# A click gives even a disabled button the focus, and Enter is dead there.
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
	if not _busy and focus not in _stops:
		_buttons["help"].grab_focus()


func _draw_round(doors: int) -> void:
	_up = _awake()
	_summary.text = PlayerText.glue(line("bay") % [Substrates.species_name(kind), doors, _day] + "\n" + line("silk"))
	var evenings := PackedStringArray()
	var counts: Array[int] = []
	for row: Dictionary in _rounds.get(kind, []):
		evenings.append(line("evening") % [row["day"], row["seen"]])
		counts.append(row["seen"])
	var summary: String = line("empty") if counts.is_empty() else line("range") % [counts.min(), counts.max(), doors]
	var words := PackedStringArray()
	var closed: int = 0
	var written: bool = false
	var known: bool = _show_help
	for row: Dictionary in _rounds.get(kind, []):
		written = written or row["day"] == _day
	known = known or written
	for door: int in range(1, doors + 1):
		var status: String = "home" if _up else "inside"
		if BurrowBook.is_closed(kind, door, _day):
			status = "closed"
			closed += 1
		words.append((line("door") % [door, line(status)]).replace(" ", "\u00a0"))  # A door stays on one line.
	# With the number of doors, the closed ones give the count away.
	if known:
		summary += " " + line("tonight") % closed
	_detail.text = PlayerText.glue(summary + "\n" + "    ".join(evenings))
	_help.text = PlayerText.glue("  ".join(words)) if _show_help else ""
	_value.text = "-" if _choice < 0 else str(_choice)
	var daily: bool = GameState.burrow_end_stage == "counted"
	var full: bool = written or GameState.burrow_end_state.get("doors_day", -1) == _day
	var locked: bool = daily and (full or not _up)
	# The buttons wait for dusk, so say why. The line goes when the doors come up.
	var dusk: String = PlayerText.glue(BurrowCase.line("round/dusk"))
	if daily and not _up and _message.text == "":
		_message.text = dusk
	elif _up and _message.text == dusk:
		_message.text = ""
	var caption: String = line("write")
	if daily and _up:
		caption = BurrowCase.line("round/full" if full else "round/ready")
	_buttons["write"].text = caption
	for key: String in ["less", "more"]:
		_buttons[key].disabled = _busy or locked
	_buttons["write"].disabled = _busy or locked or _choice < 0


func _draw_card() -> void:
	_summary.add_theme_font_size_override(&"font_size", SMALL)
	_summary.text = PlayerText.glue(BurrowCase.station_line(GameState, "cards"))
	var pending: bool = not _card.is_empty() and _card["filled"] == 0 and _card["number"] != _sent
	_buttons["send"].disabled = _busy or not pending
	_buttons["yes"].visible = _armed and pending
	_help.text = PlayerText.glue(line("week")) if _show_help else ""
	if _card.is_empty():
		_detail.text = BurrowCase.line("order/none")
		return
	var id: String = _card["kind"]
	var first: String = line("card") % [_card["number"], Substrates.species_name(id)]
	var second: String = line("rack") % [_rack.get(id, 0), Pairing.sling_credits(id) * BurrowBook.YOUNG]
	if not pending:
		second += " " + BurrowCase.line("order/already")
	_detail.text = PlayerText.glue(first + "\n" + second)


func _draw_paper() -> void:
	var people: Array[String] = GameState.players_present()
	if _armed and people != _people:
		_armed = false
		_message.text = PlayerText.glue(BurrowPaper.line("people"))
	_people = people
	var ready_to_sign: bool = _signed == 0 and not _signing and BurrowPaper.missing(GameState).is_empty()
	_armed = _armed and ready_to_sign
	_buttons["send"].disabled = _busy or not ready_to_sign
	_buttons["yes"].visible = _armed
	_summary.add_theme_font_size_override(&"font_size", BODY)
	_summary.text = PlayerText.glue(BurrowPaper.line("text"))
	_detail.text = _paper_says()
	_help.text = PlayerText.glue(BurrowPaper.line("help")) if _show_help else ""


## The conditions and the names, or the day it was signed.
func _paper_says() -> String:
	if _signed != 0:
		return PlayerText.glue(BurrowPaper.line("signed") % _signed)
	var asked := PackedStringArray()
	for term: Dictionary in BurrowPaper.terms(GameState):
		asked.append(term["line"])
	var names := PackedStringArray()
	for id: String in _people:
		names.append(CoopUI.player_name(id))
	return PlayerText.glue(" ".join(asked) + "\n" + BurrowPaper.line("names") % ", ".join(names))


func _turn() -> void:
	_paper = not _paper
	_armed = false
	_refresh()


func _explain() -> void:
	_show_help = true
	_refresh()


func _choose(by: int) -> void:
	var doors: int = GameState.burrow_end_state["homes"][kind]["count"]
	_choice = clampi(_choice + by, 0, doors)
	_message.text = ""
	_refresh()


func _write() -> void:
	if _choice >= 0:
		_ask(FarmCommands.request.bind(&"burrow_round", [kind, _day, _choice]), _day)


func _arm() -> void:
	_armed = not _armed
	_refresh()


func _send() -> void:
	if not _armed:
		return
	_armed = false
	if _paper:
		_ask(FarmCommands.request.bind(&"burrow_sign", [_people.size()]), 0)
	else:
		_ask(FarmCommands.request.bind(&"burrow_order", [_card["number"], _card["kind"]]), _card["number"])


func _ask(request: Callable, shown: int) -> void:
	if _busy or _closing:
		return
	_busy = true
	var chosen: int = _choice
	var asked_day: int = _day
	# Even an immediate answer leaves the old spot inert until a fresh choice.
	_choice = -1
	_refresh()
	var answer: Variant = await request.call()
	if _closing or not is_inside_tree():
		return
	_busy = false
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	if FarmCommands.guest:
		if answer is Dictionary and answer.get("ok", false):
			if station == "bays":
				_written = shown
			elif _paper:
				_signing = true
			else:
				_sent = shown
		# A friend's update can arrive while the buttons are waiting for our reply.
		_changed(true)
	else:
		_refresh()
	# After a wrong count Write stays, with the same number: a second press says the same words and
	# costs nothing, where the help button would show the answer.
	var wrong: bool = station == "bays" and answer is Dictionary and answer.get("line", "") == BurrowCase.line("round/wrong")
	if wrong and asked_day == GameClock.get_day_index() and chosen >= 0:
		_choice = chosen
		_refresh()
		if not _buttons["write"].disabled:
			_buttons["write"].grab_focus()
			return
	_buttons["help"].grab_focus()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	if _busy:
		return
	var focus: Control = get_viewport().gui_get_focus_owner()
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		_stops[posmod(PadPlace.button_index(_stops, focus) - 1, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		_stops[posmod(PadPlace.button_index(_stops, focus) + 1, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focus in _stops:
		(focus as Button).pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
