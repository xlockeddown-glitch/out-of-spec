class_name ElevatorPortUI
extends ElevatorPage
## Reading a weather port or a wall gauge (slice 533): a large dial, and everybody's newest
## readings under it. The room's own camera is too far away to read a dial.

const ROWS: int = 8

var port: bool = true
var _dial := Dial.new()
var _number: Label
var _where: Label
var _kind: Label
var _cells: Array[Label] = []
var _empty: Label
## How many pages of readings back the list is.
var _back: int = 0
## The host's reply can come before the readings do.
var _mine: Dictionary = {}
var _hold_row: HBoxContainer
var _hold_status: Label
var _confirm_row: HBoxContainer
var _match_row: HBoxContainer
var _match_label: Label
var _match_pa: int = 0
var _match_chosen: bool = false
var _confirm_stop: bool = false
var _let_go_sent: bool = false


static func open_for(from: WalkAreaScene, at_port: bool) -> void:
	if QuestsUI.other_panel_open(from.get_tree()):
		return
	var page := ElevatorPortUI.new()
	page.scene = from
	page.port = at_port
	from.add_child(page)


func _wide() -> float:
	return 1000.0


func _build(column: VBoxContainer) -> void:
	_title.text = line("port_title" if port else "gauge_title")
	var top: HBoxContainer = _row(column, 24)
	_dial.custom_minimum_size = Vector2(380, 250)
	top.add_child(_dial)
	var beside := VBoxContainer.new()
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	beside.alignment = BoxContainer.ALIGNMENT_CENTER
	beside.add_theme_constant_override(&"separation", 8)
	top.add_child(beside)
	_number = _text(beside, "", 48)
	_where = _text(beside, "", BODY)
	_kind = _text(beside, "", SMALL, ScopeTheme.INK_MUTED)
	var reads: HBoxContainer = _row(beside)
	_button(reads, "read", line("read"), _read.bind(ElevatorCase.FIRST))
	_button(reads, "read_second", line("read_second"), _read.bind(ElevatorCase.SECOND))
	var nav: HBoxContainer = _row(beside)
	_button(nav, "sheet", line("sheet"), _open_sheet)
	_button(nav, "tape", line("tape"), _open_tape)
	_hold_row = _row(column)
	_hold_status = _text(_hold_row, "", SMALL, ScopeTheme.AMBER)
	_button(_hold_row, "hold", line("hold"), _leave.bind("hold"))
	_button(_hold_row, "let_go", line("let_go"), _leave.bind("let_go"))
	_button(_hold_row, "record", line("record"), _leave.bind("record"))
	_button(_hold_row, "stop_record", line("stop_record"), _ask_stop)
	_confirm_row = _row(column)
	_text(_confirm_row, line("confirm_stop"), SMALL, ScopeTheme.AMBER)
	_button(_confirm_row, "keep_recording", line("keep_recording"), _cancel_stop)
	_button(_confirm_row, "yes_stop", line("yes_stop"), _confirm_stop_now)
	_match_row = _row(column, 6)
	_text(_match_row, line("match_title"), SMALL)
	_match_label = _text(_match_row, "", BODY)
	_match_label.custom_minimum_size.x = 110
	for by: int in [-10, -1, 1, 10]:
		_button(_match_row, "match_%d" % by, SP811.signed(by, 0), _nudge_match.bind(by)).custom_minimum_size.x = 58
	_button(_match_row, "match", line("match_send"), _match)
	_text(column, line("stairs"), SMALL, ScopeTheme.INK_MUTED)
	_empty = _text(column, line("none_yet"), SMALL)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override(&"h_separation", 18)
	grid.add_theme_constant_override(&"v_separation", 2)
	column.add_child(grid)
	for i: int in ROWS * grid.columns:
		var cell: Label = _text(grid, "")
		cell.autowrap_mode = TextServer.AUTOWRAP_OFF
		cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cell.custom_minimum_size.y = 24
		_cells.append(cell)
	_button(column, "older", line("older"), _older)
	(func() -> void: if is_inside_tree(): _harmless().grab_focus()).call_deferred()


func _harmless() -> Button:
	return _buttons["read"]


func _here() -> String:
	if _in_car():
		return ElevatorCar.stands_at(GameState.elevator_state.car, GameClock.elapsed_days)
	return ElevatorRooms.place_of_id(scene.area.id)


## The newest reading of this very dial, whoever took it, or {}. A copy.
func _shown() -> Dictionary:
	var here: String = _here()
	var found: Dictionary = _mine if _mine.get("place", "") == here else {}
	for row: Dictionary in GameState.elevator_state.readings:
		if row.place == here and row.port == port and (found.is_empty() or row.at >= found.at):
			found = row
	return found.duplicate(true)


## Everybody's readings, newest first, as copies.
static func newest(readings: Array) -> Array:
	var rows: Array = readings.duplicate(true)
	rows.reverse()  # In the order they were taken, so of one minute the last comes first.
	return rows


static func has_bottom(readings: Array, row: Dictionary) -> bool:
	if not row["port"] or row["place"] not in ElevatorCase.FLOORS:
		return true
	var at: int = int(row["at"])
	for other: Dictionary in readings:
		if other["port"] and other["place"] == ElevatorCase.LOBBY and absi(int(other["at"]) - at) <= ElevatorCase.SHEET_MIN:
			return true
	return false


func _refresh() -> void:
	var state: Dictionary = GameState.elevator_state
	var row: Dictionary = _shown()
	_dial.show_pa(int(row.get("pa", -1)))
	_number.text = line("no_number") if row.is_empty() else pa_text(row.pa)
	_where.text = floor_name(_here()) if row.is_empty() else "%s, %s" % [floor_name(row.place), when_text(row.at)]
	_kind.text = line("port_kind" if port else "gauge_kind")
	var at_lobby_port: bool = port and _here() == ElevatorCase.LOBBY
	var fetched: bool = state["second_at"] != ""
	var rec_on: bool = int(state["recorder_from"]) >= 0
	var holding: bool = state["second_at"] == GameState.local_player_id
	var multi: bool = CoopSession.players.size() > 1
	_buttons["read"].text = line("read_first" if at_lobby_port and fetched else "read")
	_enable("read", true)
	_buttons["read_second"].visible = at_lobby_port and fetched
	_enable("read_second", at_lobby_port and fetched and state["second_at"] in [ElevatorCase.LOBBY, GameState.local_player_id])
	_enable("sheet", true)
	_buttons["tape"].visible = port and rec_on
	_enable("tape", port and rec_on)
	_hold_row.visible = at_lobby_port and fetched
	_confirm_row.visible = at_lobby_port and fetched and rec_on and _confirm_stop
	if not rec_on:
		_confirm_stop = false
	if holding:
		_hold_status.text = PlayerText.glue(line("holding_bottom"))
	elif state["second_at"] not in ["", ElevatorCase.LOBBY]:
		_hold_status.text = PlayerText.glue(line("held_by").format({ "who": CoopUI.player_name(state["second_at"], GameState) }))
	elif not multi:
		_hold_status.text = PlayerText.glue(line("recorder_stays"))
	else:
		_hold_status.text = ""
	_buttons["hold"].visible = multi
	_enable("hold", at_lobby_port and fetched and multi and not holding and not rec_on)
	_buttons["let_go"].visible = multi
	_enable("let_go", at_lobby_port and fetched and multi and holding)
	_buttons["record"].visible = not _confirm_stop
	_enable("record", at_lobby_port and fetched and state["second_at"] == ElevatorCase.LOBBY and not rec_on)
	_buttons["stop_record"].visible = not _confirm_stop
	_enable("stop_record", at_lobby_port and fetched and rec_on)
	_enable("keep_recording", _confirm_row.visible)
	_enable("yes_stop", _confirm_row.visible)
	_match_row.visible = at_lobby_port and fetched and not state["matched"]
	_match_label.text = pa_text(_match_pa) if _match_chosen else line("no_number")
	for by: int in [-10, -1, 1, 10]:
		_enable("match_%d" % by, _match_row.visible)
	_enable("match", _match_row.visible and _match_chosen)
	var rows: Array = newest(state.readings)
	if _back * ROWS >= rows.size():
		_back = 0
	_empty.visible = rows.is_empty()
	for i: int in ROWS:
		var at: int = _back * ROWS + i
		var said: Array = ["", "", "", "", ""]
		if at < rows.size():
			var one: Dictionary = rows[at]
			var kind_said: String = line("outside" if one.port else "room")
			if state["stage"] == "ordered" and not has_bottom(state.readings, one):
				kind_said = line("no_bottom")
			said = [floor_name(one.place), when_text(one.at), pa_text(one.pa), kind_said,
				CoopUI.player_name(one.by)]
		for k: int in said.size():
			_cells[i * said.size() + k].text = said[k]
	_buttons["older"].visible = rows.size() > ROWS
	_enable("older", true)


## Goes back a page, and after the last one to the newest again.
func _older() -> void:
	_back += 1
	_refresh()


func _read(meter: String = ElevatorCase.FIRST) -> void:
	if _busy or is_queued_for_deletion():
		return
	_busy = true
	_refresh()
	var answer: Variant = await FarmCommands.request(&"elevator_read", [meter, port])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	if answer is Dictionary and answer.get("ok", false):
		var got_row: Dictionary = answer.row
		var same: bool = _mine.get("at", -1) == got_row.get("at", -2) and _mine.get("meter", "") == got_row.get("meter", "") and _mine.get("place", "") == got_row.get("place", "")
		_mine = got_row.duplicate(true)
		_back = 0
		if not same:
			_say("")
	else:
		_say(WellUI.said_by(answer))
	_refresh()
	_settle()


func _leave(how: String) -> void:
	if _busy or is_queued_for_deletion():
		return
	var seen: String = str(GameState.elevator_state["second_at"])
	_busy = true
	_refresh()
	var answer: Variant = await FarmCommands.request(&"elevator_leave", [how, seen])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	_say(WellUI.said_by(answer))
	_refresh()
	_settle()


func _ask_stop() -> void:
	if _busy or is_queued_for_deletion():
		return
	_confirm_stop = true
	_refresh()
	_buttons["keep_recording"].grab_focus()


func _cancel_stop() -> void:
	if _busy or is_queued_for_deletion():
		return
	_confirm_stop = false
	_refresh()
	_buttons["stop_record"].grab_focus()


func _confirm_stop_now() -> void:
	_confirm_stop = false
	await _leave("stop")


func _nudge_match(by: int) -> void:
	if _busy:
		return
	_match_pa = clampi(_match_pa + by, -999, 999)
	_match_chosen = true
	_refresh()


func _match() -> void:
	if _busy or is_queued_for_deletion() or not _match_chosen:
		return
	var guess: int = _match_pa
	_busy = true
	_refresh()
	var answer: Variant = await FarmCommands.request(&"elevator_match", [guess])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	if not (answer is Dictionary and answer.get("ok", false)):
		_match_chosen = false
		_match_pa = 0
	_say(WellUI.said_by(answer))
	_refresh()
	_settle()


func _open_sheet() -> void:
	if _busy or is_queued_for_deletion():
		return
	var to: WalkAreaScene = scene
	get_parent().remove_child(self)
	queue_free()
	ElevatorSheetUI.open_for(to, false)


func _open_tape() -> void:
	if _busy or is_queued_for_deletion():
		return
	var to: WalkAreaScene = scene
	get_parent().remove_child(self)
	queue_free()
	ElevatorTapeUI.open_for(to)


func _exit_tree() -> void:
	if not _let_go_sent and GameState.elevator_state["second_at"] == GameState.local_player_id:
		_let_go_sent = true
		FarmCommands.request(&"elevator_leave", ["let_go", GameState.local_player_id])
	super()


## Thin air reaches from 0 to 1200 Pa on it; the air in the rooms drives the needle hard over.
class Dial extends Control:
	const MOST: float = 1200.0
	const SWING: float = 2.1  # rad to each side of straight up.
	var pa: int = -1

	func show_pa(value: int) -> void:
		pa = value
		queue_redraw()

	## The needle's angle from straight up, rad.
	func turn() -> float:
		return lerpf(-SWING, SWING, clampf(maxi(pa, 0) / MOST, 0.0, 1.0))

	func _draw() -> void:
		var middle := Vector2(size.x / 2.0, size.y / 2.0 + 6.0)
		var radius: float = minf(size.x, size.y) / 2.0 - 8.0
		var ink: Color = ScopeTheme.CARD_INK
		draw_circle(middle, radius + 6.0, ScopeTheme.GOLD)
		draw_circle(middle, radius, QuietUI.PAPER)
		var font: Font = get_theme_default_font()
		for mark: int in 13:
			var out: Vector2 = Vector2.UP.rotated(lerpf(-SWING, SWING, mark / 12.0))
			var long: bool = mark % 2 == 0
			draw_line(middle + out * (radius - 4.0), middle + out * (radius - (16.0 if long else 10.0)), ink, 2.0)
			if long:
				var said: String = SP811.integer(mark * 100)
				var box: Vector2 = font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
				draw_string(font, middle + out * (radius - 34.0) + Vector2(-box.x / 2.0, box.y / 4.0), said, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ink)
		draw_string(font, middle + Vector2(-10.0, radius * 0.62), "Pa", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink)
		var tip: Vector2 = Vector2.UP.rotated(turn())
		draw_line(middle - tip * 16.0, middle + tip * (radius - 20.0), ScopeTheme.CARD_ALERT, 4.0, true)
		draw_circle(middle, 8.0, ink)
