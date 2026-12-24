class_name ElevatorDeskUI
extends ElevatorPage
## The hotel's front desk (slice 536a): the two heights of Floor 2, one for each barometer upstairs,
## and one number for Aurelia. The page never works out the middle: that is the question.

const STEP: int = 10
const LEAST_M: int = 10
const HIGHEST_M: int = 9990
const STEPS: Array[int] = [-100, -10, 10, 100]

## In the order of ElevatorCase.METERS.
var _heights: Array[Label] = []
var _pairs: Array[Label] = []
var _picked: Label
var _paid: Label
## In m, or 0 while there is no height to start from.
var _value: int = 0
## The number follows the first height until the player has changed it.
var _touched: bool = false
## Wrong numbers this page has seen, so that a friend's new one speaks once.
var _known_wrong: Array[int] = [int(GameState.elevator_state["swap_wrong"])]
## The wrong number this player paid for last: its answer has been said already.
var _sent: int = 0
var _sent_words: String = ""
var _filed: bool = false


static func open_for(from: WalkAreaScene) -> void:
	if QuestsUI.other_panel_open(from.get_tree()):
		return
	var page := ElevatorDeskUI.new()
	page.scene = from
	from.add_child(page)


func _wide() -> float:
	return 1200.0


func _build(column: VBoxContainer) -> void:
	_title.text = line("desk_title")
	for meter: String in ElevatorCase.METERS:
		var head: HBoxContainer = _row(column, 24)
		_text(head, line("desk_" + meter), BODY)
		var height: Label = _text(head, "", 34)
		height.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_heights.append(height)
		var pair_label: Label = _text(column, "", SMALL, ScopeTheme.INK_MUTED)
		pair_label.custom_minimum_size.y = 60  # Two lines, so that a reading moves nothing.
		_pairs.append(pair_label)
	_text(column, line("desk_between"), BODY)
	var picker: HBoxContainer = _row(column)
	for by: int in STEPS:
		if by == STEP:
			_picked = _text(picker, "", 34)
			_picked.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_picked.custom_minimum_size.x = 200
		_button(picker, "by_%d" % by, SP811.signed(by, 0), _nudge.bind(by)).custom_minimum_size.x = 90
	_button(picker, "give", line("desk_give"), _give).size_flags_stretch_ratio = 3.0
	_paid = _text(column, "", SMALL, ScopeTheme.AMBER)
	_paid.custom_minimum_size.y = 60
	(func() -> void: if is_inside_tree(): _harmless().grab_focus()).call_deferred()


## Ten meters less is soon put right. "Give it to Aurelia" only has the focus when it was pressed.
func _harmless() -> Button:
	for key: String in ["by_-10", "give"]:
		if not _buttons[key].disabled:
			return _buttons[key]
	return _close


func _refresh() -> void:
	var state: Dictionary = GameState.elevator_state
	var start: int = 0
	for i: int in ElevatorCase.METERS.size():
		var meter: String = ElevatorCase.METERS[i]
		var found: Dictionary = ElevatorSwap.pair_for(state["readings"], meter)
		_pairs[i].text = PlayerText.glue(pair_text(state["readings"], meter, found))
		if found.is_empty():
			_heights[i].text = ""
			continue
		var height: float = ElevatorSwap.height_of(found)
		_heights[i].text = m_text(roundi(height))
		if start == 0:
			start = clampi(roundi(height / STEP) * STEP, LEAST_M, HIGHEST_M)
	if not _touched:
		_value = start
	_picked.text = m_text(_value) if _value > 0 else line("no_number")
	_filed = _filed or int(state["swap"]) != 0
	for by: int in STEPS:
		_enable("by_%d" % by, _value > 0 and not _filed)
	_buttons["give"].text = line("desk_given" if _filed else "desk_give")
	# It stays pressable where a press does nothing, so that the focus needn't leave it.
	_enable("give", _value > 0 or _filed)
	var wrong: int = int(state["swap_wrong"])
	_paid.text = "" if wrong == 0 else PlayerText.glue(paid_text(state))


## The words for the last wrong number, as long as it is saved.
static func paid_text(state: Dictionary) -> String:
	return line("desk_paid").format({ "height": m_text(int(state["swap_wrong"])), "hint": ElevatorSwap.paid_hint(state) })


## The two readings behind a height, or what is missing.
static func pair_text(readings: Array, meter: String, found: Dictionary) -> String:
	if not found.is_empty():
		return line("pair").format({ "floor": ElevatorSheetUI._end_text(found["top"]), "lobby": ElevatorSheetUI._end_text(found["bottom"]),
			"minutes": ElevatorSheetUI.minutes_text(found["apart"]) })
	var read_here: bool = readings.any(func(row: Dictionary) -> bool:
		return row["port"] and row["place"] == ElevatorCase.SWAP_AT and row["meter"] == meter)
	return line("desk_no_bottom" if read_here else "desk_no_top").format({
		"top": line("meter_" + meter), "bottom": line("meter_" + ElevatorSwap.other(meter)) })


func _nudge(by: int) -> void:
	if _busy or _filed or _value == 0:
		return
	_touched = true
	_value = clampi(_value + by, LEAST_M, HIGHEST_M)
	_refresh()


func _give() -> void:
	if _busy or is_queued_for_deletion() or _filed or _value == 0:
		return
	# Repeat the answer already paid for, even if a friend has since given another number.
	if _value == int(GameState.elevator_state["swap_wrong"]):
		return
	if _value == _sent:
		_say(_sent_words)
		return
	var value: int = _value
	_touched = true
	_busy = true
	_refresh()
	var answer: Variant = await FarmCommands.request(&"elevator_answer", ["swap", str(value)])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	if answer is Dictionary and answer.get("cost", false):
		_sent = value
		_sent_words = line("desk_paid").format({ "height": m_text(value), "hint": WellUI.said_by(answer) })
		_known_wrong.append(value)  # On a guest the farm may still be on its way.
		_say(line("desk_hour"))
	else:
		_filed = _filed or (answer is Dictionary and answer.get("ok", false))
		_say(WellUI.said_by(answer))
	_refresh()
	_settle()


func _changed() -> void:
	var knew: bool = _filed
	super()
	if is_queued_for_deletion():
		return
	# While this player's own number is out, its answer says it.
	if _filed:
		if not knew and not _busy:
			_say(line("friend_filed"))
		return
	if not ElevatorSwap.open(GameState):
		queue_free()
		return
	var wrong: int = int(GameState.elevator_state["swap_wrong"])
	if wrong == 0 or wrong in _known_wrong:
		return
	_known_wrong.append(wrong)
	if not _busy:
		_say(paid_text(GameState.elevator_state))
