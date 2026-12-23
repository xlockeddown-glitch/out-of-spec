class_name ElevatorTapeUI
extends ElevatorPage
## The recorder's paper tape (slice 535): five neighboring lines around a floor's newest
## outside reading, and picking one within 2 minutes of it.

const LINES: int = ElevatorBottom.TAPE_LINES

var _floor: String = ElevatorCase.FLOORS[0]
var _top_at: int = -1
var _lines: Array[Array] = []  # [[minute, pa], ...]
var _picked_line: int = -1
var _no_lines_said: bool = false
var _reading_label: Label
var _lines_box: VBoxContainer


static func open_for(from: WalkAreaScene) -> void:
	if QuestsUI.other_panel_open(from.get_tree()):
		return
	var page := ElevatorTapeUI.new()
	page.scene = from
	from.add_child(page)


func _wide() -> float:
	return 1000.0


func _build(column: VBoxContainer) -> void:
	_title.text = line("tape_title")
	var floors: HBoxContainer = _row(column)
	for place: String in ElevatorCase.FLOORS:
		_button(floors, place, floor_name(place), _pick.bind(place))
	_reading_label = _text(column, "", BODY)
	_lines_box = VBoxContainer.new()
	_lines_box.add_theme_constant_override(&"separation", 6)
	column.add_child(_lines_box)
	for i: int in LINES:
		_button(_lines_box, "line_%d" % i, "", _select_line.bind(i))
	var actions: HBoxContainer = _row(column)
	_button(actions, "take", line("tape_pick"), _take)
	_button(actions, "port", line("port_title"), _back_to_port)
	var first_with: String = ElevatorCase.FLOORS[0]
	for place: String in ElevatorCase.FLOORS:
		if ElevatorBottom.newest_outside_at(GameState.elevator_state["readings"], place) >= 0:
			first_with = place
			break
	_floor = first_with
	_load_floor.call_deferred()


func _harmless() -> Button:
	return _buttons[_floor]


func _load_floor() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_harmless().grab_focus()
	await _fetch_lines()


func _pick(place: String) -> void:
	# The same floor again asks only when there are no lines: the pen may have come round.
	if _busy or (_floor == place and not _lines.is_empty()):
		return
	if _floor != place:
		_floor = place
		_say("")
	await _fetch_lines()


func _fetch_lines() -> void:
	_top_at = ElevatorBottom.newest_outside_at(GameState.elevator_state["readings"], _floor)
	_lines.clear()
	_picked_line = -1
	if _top_at < 0:
		_refresh()
		_settle()
		return
	_busy = true
	_refresh()
	var answer: Variant = await FarmCommands.request(&"elevator_tape", [_floor, _top_at, -1])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	if answer is Dictionary and answer.get("ok", false):
		_lines = _parse_tape(str(answer.get("tape", "")))
		if _no_lines_said:
			_say("")
		_no_lines_said = false
	else:
		_no_lines_said = true
		_say(WellUI.said_by(answer))
	_refresh()
	_settle()


## A friend read this floor again: the lines are fetched anew and nothing stays picked, so that
## nobody takes a line for a reading they haven't seen.
func _catch_up() -> void:
	if not _busy and int(GameState.elevator_state["recorder_from"]) >= 0 \
			and ElevatorBottom.newest_outside_at(GameState.elevator_state["readings"], _floor) != _top_at:
		await _fetch_lines()


func _changed() -> void:
	super()
	if is_inside_tree() and not is_queued_for_deletion():
		await _catch_up()


static func _parse_tape(raw: String) -> Array[Array]:
	var out: Array[Array] = []
	if raw == "":
		return out
	for part: String in raw.split(","):
		var kv: PackedStringArray = part.split("=")
		if kv.size() == 2 and kv[0].is_valid_int() and kv[1].is_valid_int():
			out.append([kv[0].to_int(), kv[1].to_int()])
	return out


func _select_line(idx: int) -> void:
	if _busy or idx < 0 or idx >= _lines.size():
		return
	_picked_line = int(_lines[idx][0])
	_refresh()


func _take() -> void:
	if _busy or is_queued_for_deletion() or _picked_line < 0 or _top_at < 0:
		return
	var chosen: int = _picked_line
	_busy = true
	_refresh()
	var answer: Variant = await FarmCommands.request(&"elevator_tape", [_floor, _top_at, chosen])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	_picked_line = -1
	if answer is Dictionary and answer.get("ok", false):
		var row: Dictionary = answer.get("row", {})
		_say("%s: %s" % [when_text(int(row.get("at", chosen))), pa_text(int(row.get("pa", 0)))])
	else:
		_say(WellUI.said_by(answer))
	_no_lines_said = false
	_refresh()
	_settle()
	await _catch_up()


func _back_to_port() -> void:
	if _busy or is_queued_for_deletion():
		return
	var to: WalkAreaScene = scene
	get_parent().remove_child(self)
	queue_free()
	ElevatorPortUI.open_for(to, true)


func _refresh() -> void:
	var state: Dictionary = GameState.elevator_state
	if int(state["recorder_from"]) < 0:
		_lines.clear()
		_picked_line = -1
	for place: String in ElevatorCase.FLOORS:
		_buttons[place].text = "> %s <" % floor_name(place) if _floor == place else floor_name(place)
		_enable(place, true)
	# The reading that the lines belong to, not one that came in since.
	_reading_label.text = line("tape_none") if _top_at < 0 else "%s: %s" % [floor_name(_floor), when_text(_top_at)]
	for i: int in LINES:
		var btn: Button = _buttons["line_%d" % i]
		btn.visible = i < _lines.size()
		if btn.visible:
			var m: int = int(_lines[i][0])
			var pa: int = int(_lines[i][1])
			var label: String = "%s — %s" % [when_text(m), pa_text(pa)]
			btn.text = "> %s <" % label if _picked_line == m else label
		_enable("line_%d" % i, btn.visible)
	_enable("take", _picked_line >= 0 and _top_at >= 0 and int(state["recorder_from"]) >= 0)
	_enable("port", true)
