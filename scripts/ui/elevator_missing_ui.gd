class_name ElevatorMissingUI
extends ElevatorPage
## The commissioning card once "The Missing Floor" is taken (slice 537): how much shaft is left
## over, the five excuses for it, and how high the last stop is. One part at a time, and what is
## done stays above it as one line. The page never does the subtraction: that is the question.

const STEPS: Array[int] = [-1000, -100, -10, 10, 100, 1000]
const HIGHEST_M: int = 9990
## A part that has just changed may put another button under the mouse, or leave only Close: a
## second press by habit within this time does nothing. [PLACEHOLDER]
const HOLD_MS: int = 450
## In their order. PARTS.size() as a part means that all are done.
const PARTS: Array[String] = ["left", "why", "stop"]

var _part: int = -1
## The part this player's own answers have reached: on a guest the farm may still be on its way.
var _answered: int = 0
## The height this player got right, for the same reason.
var _left_found: int = 0
var _hold_until: int = 0
## Each dial belongs to this screen: a friend's wrong number doesn't move it.
var _dial: Dictionary[String, int] = { "left": 0, "stop": 0 }
## The wrong number this player paid for last: its answer has been said already.
var _sent: Dictionary[String, int] = { "left": 0, "stop": 0 }
var _given: Array[String] = []
var _boxes: Array[VBoxContainer] = []
var _found: Array[Label] = []
var _picked: Dictionary[String, Label] = {}
var _paid: Dictionary[String, Label] = {}
var _tally: Label
var _closing: Label


static func open_for(from: WalkAreaScene) -> void:
	if QuestsUI.other_panel_open(from.get_tree()):
		return
	var page := ElevatorMissingUI.new()
	page.scene = from
	from.add_child(page)


static func _excuses() -> Dictionary:
	return DataManager.get_value(ElevatorCase.TABLE, "excuses", {})


static func _part_of(state: Dictionary) -> int:
	if ElevatorCase.ORDER.find(state["stage"]) > ElevatorCase.ORDER.find("agreed"):
		return PARTS.size()
	if int(state["left"]) == 0:
		return 0
	return 2 if state["why"] else 1


func _wide() -> float:
	return 1200.0


func _ready() -> void:
	super()
	_close.pressed.disconnect(queue_free)
	_close.pressed.connect(_leave)
	(func() -> void: if is_inside_tree(): _first().grab_focus()).call_deferred()


## Where the focus stands on opening: a button that changes nothing on the farm.
func _first() -> Button:
	match _part:
		0:
			return _buttons["left_100"]
		1:
			return _buttons["most_" + str(_excuses().keys()[0])]
		2:
			return _buttons["stop_100"]
	return _close


func _build(column: VBoxContainer) -> void:
	_title.text = line("sheet_title")
	_text(column, ElevatorRoom.say("card"), SMALL, ScopeTheme.INK_MUTED)
	var sheet: Dictionary = GameState.elevator_state["sheet"]
	var floors: Array = ElevatorCase.UPWARD.map(func(place: String) -> String:
		return "%s: %s" % [floor_name(place), m_text(int(sheet.get(place, 0)))])
	_text(column, ElevatorMissing.line("cable").format({ "height": m_text(roundi(ElevatorCase.height_of(ElevatorCase.TOP))) }), BODY)
	_text(column, ", ".join(PackedStringArray(floors)))
	for i: int in PARTS.size():
		_found.append(_text(column, "", BODY, ScopeTheme.AMBER))
	for i: int in PARTS.size():
		var box := VBoxContainer.new()
		box.add_theme_constant_override(&"separation", 8)
		column.add_child(box)
		_boxes.append(box)
	_build_dial(_boxes[0], "left")
	_build_excuses(_boxes[1])
	_build_dial(_boxes[2], "stop")
	_closing = _text(column, "", BODY)


func _build_dial(box: VBoxContainer, what: String) -> void:
	_text(box, ElevatorMissing.line("ask_" + what), BODY)
	var picker: HBoxContainer = _row(box)
	for by: int in STEPS:
		if by == 10:
			_picked[what] = _text(picker, "", 34)
			_picked[what].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_picked[what].custom_minimum_size.x = 180
		_button(picker, "%s_%d" % [what, by], SP811.signed(by, 0), _nudge.bind(what, by)).custom_minimum_size.x = 100
	_button(picker, "give_" + what, ElevatorMissing.line("give"), _give.bind(what)).size_flags_stretch_ratio = 2.0
	_paid[what] = _text(box, "", SMALL, ScopeTheme.AMBER)
	_paid[what].custom_minimum_size.y = 60


func _build_excuses(box: VBoxContainer) -> void:
	for key: String in _excuses():
		var row: HBoxContainer = _row(box, 24)
		_text(row, ElevatorMissing.line("excuse_row").format({ "reason": ElevatorMissing.line("excuse/" + key),
			"most": m_text(roundi(ElevatorCase.num("excuses/" + key))) }))
		var button: Button = _button(row, "most_" + key, "", _most.bind(key))
		button.size_flags_horizontal = Control.SIZE_SHRINK_END
		button.custom_minimum_size.x = 300
	_tally = _text(box, "", BODY)
	_button(box, "error", ElevatorMissing.line("only_error"), _error)


func _refresh() -> void:
	var state: Dictionary = GameState.elevator_state
	var part: int = maxi(_answered, _part_of(state))
	if _part >= 0 and part != _part:
		_hold_until = Time.get_ticks_msec() + HOLD_MS
	_part = part
	var left: int = int(state["left"]) if int(state["left"]) != 0 else _left_found
	_found[0].text = PlayerText.glue(ElevatorMissing.line("found_left").format({ "height": m_text(left) }))
	_found[1].text = PlayerText.glue(ElevatorMissing.line("found_why"))
	_found[2].text = PlayerText.glue(ElevatorMissing.line("found_stop").format({ "height": m_text(roundi(ElevatorCase.height_of(ElevatorCase.TOP))) }))
	# An older book may be past a part it never wrote down.
	_found[0].visible = part > 0 and left != 0
	_found[1].visible = part > 1 and (state["why"] or _answered > 1)
	_found[2].visible = part > 2
	for i: int in PARTS.size():
		_boxes[i].visible = part == i
	for what: String in _dial:
		_picked[what].text = m_text(_dial[what])
		for by: int in STEPS:
			_enable("%s_%d" % [what, by], true)
		_enable("give_" + what, _dial[what] > 0)
		var wrong: int = int(state[what + "_wrong"])
		_paid[what].text = "" if wrong == 0 else PlayerText.glue(line("desk_paid").format({
			"height": m_text(wrong), "hint": ElevatorMissing.paid_hint(state, what) }))
	var given: int = 0
	for key: String in _excuses():
		if key in _given:
			given += roundi(ElevatorCase.num("excuses/" + key))
		_buttons["most_" + key].text = ElevatorMissing.line("given" if key in _given else "give_most")
		_enable("most_" + key, true)
	_tally.text = PlayerText.glue(ElevatorMissing.line("tally").format({ "given": m_text(given), "missing": m_text(maxi(0, left - given)) }))
	_enable("error", true)
	_closing.visible = part == PARTS.size() and state["stage"] != ElevatorCase.TOP
	_closing.text = PlayerText.glue("\n".join(PackedStringArray(ElevatorMissing.closing_lines(state))))


## Whether a press has to be let go by.
func _held() -> bool:
	return _busy or is_queued_for_deletion() or Time.get_ticks_msec() < _hold_until


func _leave() -> void:
	if Time.get_ticks_msec() >= _hold_until:
		queue_free()


func _nudge(what: String, by: int) -> void:
	if _held():
		return
	_dial[what] = clampi(_dial[what] + by, 0, HIGHEST_M)
	_refresh()


func _most(key: String) -> void:
	if _held():
		return
	if key not in _given:
		_given.append(key)
		_refresh()
	if _given.size() == _excuses().size():
		_send("why", "most")


func _error() -> void:
	if not _held():
		_send("why", "error")


func _give(what: String) -> void:
	var value: int = _dial[what]
	if _held() or value == 0:
		return
	# This number was paid for: a second press by habit wipes nothing. Its words are said again
	# when no line stands, or when a friend's number has taken their place on the page.
	var shown: bool = value == int(GameState.elevator_state[what + "_wrong"])
	if shown or value == _sent[what]:
		if not shown or _message.text == "":
			_say(line("desk_paid").format({ "height": m_text(value), "hint": ElevatorMissing.hint_for(what, value) }))
		return
	_send(what, str(value))


func _send(what: String, text: String) -> void:
	var was: int = _part
	_busy = true
	_refresh()
	var answer: Variant = await FarmCommands.request(&"elevator_answer", [what, text])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	if answer is Dictionary and answer.get("cost", false):
		_sent[what] = text.to_int()
		_say(line("desk_hour"))
	else:
		if answer is Dictionary and answer.get("ok", false):
			_answered = maxi(_answered, PARTS.find(what) + 1)
			# "Already done" is ok too, and the number sent with it need not be the right one.
			if what == "left" and answer.get("line", "") == ElevatorMissing.line("right_left"):
				_left_found = text.to_int()
		_say(WellUI.said_by(answer))
	_refresh()
	# On a guest the farm may have come long before the answer: only now does the focus move.
	if _part != was:
		_hold_until = Time.get_ticks_msec() + HOLD_MS
	_settle()


func _changed() -> void:
	var was: int = _part
	super()
	if is_queued_for_deletion():
		return
	if not ElevatorMissing.open(GameState):
		queue_free()
		return
	# While this player's own answer is out, that says it.
	if _part > was and not _busy:
		_say(line("friend_filed"))
