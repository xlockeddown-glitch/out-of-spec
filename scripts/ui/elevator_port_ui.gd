class_name ElevatorPortUI
extends ElevatorPage
## Reading a weather port or a wall gauge (slice 533): a large dial, and everybody's newest
## readings under it. The room's own camera is too far away to read a dial.

const ROWS: int = 8
## Beside the second barometer the page holds two rows of buttons more.
const ROWS_BY_SECOND: int = 4

var port: bool = true
var _dial := Dial.new()
var _number: Label
var _where: Label
var _kind: Label
var _cells: Array[Label] = []
var _empty: Label
var _grid: GridContainer
var _match_title: Label
## How many pages of readings back the list is.
var _back: int = 0
var _rows_shown: int = ROWS
## The host's reply can come before the readings do.
var _mine: Dictionary = {}
var _hold_row: HBoxContainer
var _hold_status: Label
## The question stands where the line about the stairs was, so that nothing moves under the mouse.
var _stairs: Label
var _ask_words: Label
var _match_row: HBoxContainer
var _match_label: Label
var _match_pa: int = 0
var _match_chosen: bool = false
var _confirm_stop: bool = false
## Whether the row for matching was here: it stays, greyed, once they have met.
var _match_was: bool = false
## Whether this player held the bottom while it was open: "Let go" stays, greyed, so that for
## somebody alone no other button slides under the mouse.
var _held_was: bool = false
## Asked for from this page: the farm may not show it yet when the page is closed.
var _asked_hold: bool = false
var _read_refused: bool = false
var _swap_row: HBoxContainer
var _swap_label: Label
## Like _match_was, for the row in which the two change places.
var _swap_was: bool = false
## Which one went up when this player last looked: the page opened, a reading came, or the host
## answered. The host compares it, so a press just after a friend's turn is refused, free.
var _up_seen: String = ElevatorSwap.up_of(GameState.elevator_state)
## After such an answer the button waits for a reading, so that a second press never turns them back.
var _up_wait: bool = false
## Whether this farm has shown `_up_seen` yet: a guest's may be a moment behind the host's answer.
var _up_shown: bool = true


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
	var status_font: Font = _hold_status.get_theme_font(&"font")
	var holding_words: String = PlayerText.glue(line("holding_bottom"))
	_hold_status.custom_minimum_size.x = ceilf(status_font.get_string_size(holding_words, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL).x) + 2.0
	_button(_hold_row, "hold", line("hold"), _leave.bind("hold"))
	_button(_hold_row, "let_go", line("let_go"), _leave.bind("let_go"))
	_button(_hold_row, "record", line("record"), _leave.bind("record"))
	_button(_hold_row, "stop_record", line("stop_record"), _ask_stop)
	_match_title = _text(column, line("match_title"), SMALL)
	_match_row = _row(column, 6)
	_match_label = _text(_match_row, "", BODY)
	_match_label.custom_minimum_size.x = 110
	for by: int in [-10, -1, 1, 10]:
		_button(_match_row, "match_%d" % by, SP811.signed(by, 0), _nudge_match.bind(by)).custom_minimum_size.x = 58
	_button(_match_row, "match", line("match_send"), _match)
	_swap_row = _row(column)
	_swap_label = _text(_swap_row, "", SMALL)
	_swap_label.size_flags_stretch_ratio = 2.0
	_button(_swap_row, "swap", "", _leave.bind("swap"))
	var under: HBoxContainer = _row(column)
	if _at_lobby_port():
		under.custom_minimum_size.y = 46
	_stairs = _text(under, line("stairs"), SMALL, ScopeTheme.INK_MUTED)
	_ask_words = _text(under, line("confirm_stop"), SMALL, ScopeTheme.AMBER)
	_ask_words.size_flags_stretch_ratio = 2.0
	_button(under, "keep_recording", line("keep_recording"), _cancel_stop)
	_button(under, "yes_stop", line("yes_stop"), _confirm_stop_now)
	var list_head: HBoxContainer = _row(column)
	list_head.custom_minimum_size.y = 46
	_empty = _text(list_head, line("none_yet"), SMALL)
	var older: Button = _button(list_head, "older", line("older"), _older)
	older.size_flags_horizontal = Control.SIZE_SHRINK_END
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override(&"h_separation", 18)
	_grid.add_theme_constant_override(&"v_separation", 2)
	column.add_child(_grid)
	_grid.draw.connect(_draw_empty_rows)
	# The lines stand under the cells, which have no place before the first sort.
	_grid.sort_children.connect(_grid.queue_redraw)
	for i: int in ROWS * _grid.columns:
		var cell: Label = _text(_grid, "")
		cell.autowrap_mode = TextServer.AUTOWRAP_OFF
		cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cell.custom_minimum_size.y = 24
		_cells.append(cell)
	CoopSession.player_joined.connect(_players_changed.unbind(1), CONNECT_DEFERRED)
	CoopSession.player_left.connect(_players_changed.unbind(1), CONNECT_DEFERRED)
	(func() -> void: if is_inside_tree(): _harmless().grab_focus()).call_deferred()


## Reading again costs nothing and leaves the last answer standing.
func _harmless() -> Button:
	return _buttons["read_second" if _buttons["read"].disabled and not _buttons["read_second"].disabled else "read"]


func _here() -> String:
	if _in_car():
		return ElevatorCar.stands_at(GameState.elevator_state.car, GameClock.elapsed_days)
	return ElevatorRooms.place_of_id(scene.area.id)


## The lobby's own port, where the second barometer and the recorder are. The car has a port of
## its own, also while it stands at the lobby.
func _at_lobby_port() -> bool:
	return port and scene.area.id == ElevatorRooms.LOBBY_ID


## "Hold" comes and goes with friends.
func _players_changed() -> void:
	if is_inside_tree() and not is_queued_for_deletion():
		_refresh()
		_settle()


## The newest reading of this very dial, whoever took it, or {}. A copy. Of one minute the one just
## asked for: two barometers can hang at the lobby's port. The one that stays down never hangs in the car.
func _shown() -> Dictionary:
	var here: String = _here()
	var found: Dictionary = {}
	var down: String = ElevatorSwap.bottom_meter(GameState.elevator_state)
	for row: Dictionary in GameState.elevator_state.readings:
		if _in_car() and row.meter == down:
			continue
		if row.place == here and row.port == port and (found.is_empty() or row.at >= found.at):
			found = row
	if _mine.get("place", "") == here and (found.is_empty() or _mine.at >= found.at):
		found = _mine
	return found.duplicate(true)


## Everybody's readings, newest first, as copies.
static func newest(readings: Array) -> Array:
	var rows: Array = readings.duplicate(true)
	rows.reverse()  # In the order they were taken, so of one minute the last comes first.
	return rows


## Whether a floor's outside reading has one from the lobby to go with it, by `meter` if that is named.
static func has_bottom(readings: Array, row: Dictionary, meter: String = "") -> bool:
	if not row["port"] or row["place"] not in ElevatorCase.FLOORS:
		return true
	var at: int = int(row["at"])
	for other: Dictionary in readings:
		if meter != "" and other["meter"] != meter:
			continue
		if other["port"] and other["place"] == ElevatorCase.LOBBY and absi(int(other["at"]) - at) <= ElevatorCase.SHEET_MIN:
			return true
	return false


func _refresh() -> void:
	var state: Dictionary = GameState.elevator_state
	var row: Dictionary = _shown()
	_dial.show_pa(int(row.get("pa", -1)))
	_number.text = line("no_number") if row.is_empty() else pa_text(row.pa)
	_where.text = floor_name(_here()) if row.is_empty() else "%s, %s" % [floor_name(row.place), when_text(row.at)]
	var at_lobby_port: bool = _at_lobby_port()
	var fetched: bool = state["second_at"] != ""
	_kind.text = PlayerText.glue(line("port_kind" if port else "gauge_kind"))
	var up: String = ElevatorSwap.up_of(state)
	var asked: bool = ElevatorSwap.asked(GameState)
	# Away from the lobby there is one at hand. Its name matters once they change places.
	var named: bool = asked or up == ElevatorCase.SECOND
	if port and not row.is_empty() and ((at_lobby_port and fetched) or named):
		_kind.text = PlayerText.glue(line("kind_" + str(row.meter)))
	var rec_on: bool = int(state["recorder_from"]) >= 0
	var holding: bool = state["second_at"] == GameState.local_player_id
	var multi: bool = CoopSession.players.size() > 1
	_held_was = _held_was or holding
	var me: String = GameState.local_player_id
	if at_lobby_port and fetched:
		_buttons["read"].text = line("read_first")
	else:
		_buttons["read"].text = line("read_up_" + up if named and port else "read")
	_enable("read", not at_lobby_port or ElevatorSheet.has_meter(state, me, ElevatorRooms.LOBBY_ID, ElevatorCase.FIRST))
	_buttons["read_second"].visible = at_lobby_port and fetched
	_enable("read_second", at_lobby_port and fetched and ElevatorSheet.has_meter(state, me, ElevatorRooms.LOBBY_ID, ElevatorCase.SECOND))
	_enable("sheet", true)
	_buttons["tape"].visible = port and rec_on
	_enable("tape", port and rec_on)
	_hold_row.visible = at_lobby_port and fetched
	if not rec_on:
		_confirm_stop = false
	_stairs.visible = not _confirm_stop
	_ask_words.visible = _confirm_stop
	for key: String in ["keep_recording", "yes_stop"]:
		_buttons[key].visible = _confirm_stop
		_enable(key, _confirm_stop)
	if holding:
		_hold_status.text = PlayerText.glue(line("holding_bottom" if multi else "holding_alone"))
	elif state["second_at"] not in ["", ElevatorCase.LOBBY]:
		_hold_status.text = PlayerText.glue(line("held_by").format({ "who": CoopUI.player_name(state["second_at"], GameState) }))
	elif not multi:
		_hold_status.text = PlayerText.glue(line("recorder_stays"))
	else:
		_hold_status.text = ""
	_buttons["hold"].visible = multi
	_enable("hold", at_lobby_port and fetched and multi and not holding and not rec_on)
	_buttons["let_go"].visible = multi or _held_was
	_enable("let_go", at_lobby_port and fetched and holding)
	_enable("record", at_lobby_port and fetched and state["second_at"] == ElevatorCase.LOBBY and not rec_on)
	_enable("stop_record", at_lobby_port and fetched and rec_on and not _confirm_stop)
	var to_match: bool = at_lobby_port and fetched and not state["matched"]
	_match_was = _match_was or to_match
	var to_swap: bool = at_lobby_port and fetched and asked
	_swap_was = _swap_was or to_swap
	_swap_row.visible = _swap_was
	_swap_label.text = PlayerText.glue(line("up_" + up))
	_buttons["swap"].text = line("take_%s_up" % ElevatorSwap.other(up))
	if up == _up_seen:
		_up_shown = true
	elif _up_shown:
		_up_wait = false  # A friend has turned them since. A press then says so and changes nothing.
	# A running recorder doesn't grey it: pressed, it says what is in the way.
	_enable("swap", to_swap and state["second_at"] == ElevatorCase.LOBBY and not _up_wait)
	# They have met long before they change places, and there is room for one of the two rows.
	_match_row.visible = _match_was and not _swap_was
	_match_title.visible = _match_row.visible
	_match_label.text = pa_text(_match_pa) if _match_chosen else line("no_number")
	for by: int in [-10, -1, 1, 10]:
		_enable("match_%d" % by, to_match)
	_enable("match", to_match and _match_chosen)
	var rows: Array = newest(state.readings)
	_rows_shown = ROWS_BY_SECOND if at_lobby_port and fetched else ROWS
	if _back * _rows_shown >= rows.size():
		_back = 0
	_empty.modulate.a = 1.0 if rows.is_empty() else 0.0
	for i: int in ROWS:
		var at: int = _back * _rows_shown + i
		var said: Array = ["", "", "", "", ""]
		if i < _rows_shown and at < rows.size():
			var one: Dictionary = rows[at]
			var kind_said: String = line("outside" if one.port else "room")
			# The hotel's two heights need the other barometer below.
			var below: String = ElevatorSwap.other(one.meter) if asked and one.place == ElevatorCase.SWAP_AT else ""
			if (state["stage"] == "ordered" or asked) and not has_bottom(state.readings, one, below):
				kind_said = line("no_bottom")
			elif one.port and one.meter == ElevatorCase.SECOND:
				kind_said = line("outside_second")
			said = [floor_name(one.place), when_text(one.at), pa_text(one.pa), kind_said,
				CoopUI.player_name(one.by)]
		for k: int in said.size():
			_cells[i * said.size() + k].text = said[k]
			_cells[i * said.size() + k].visible = i < _rows_shown
	_grid.queue_redraw()
	_buttons["older"].visible = rows.size() > _rows_shown
	_enable("older", true)


func _draw_empty_rows() -> void:
	for y: float in _empty_row_lines():
		_grid.draw_line(Vector2(0, y), Vector2(_grid.size.x, y), Color(ScopeTheme.INK_MUTED, 0.35))


func _empty_row_lines() -> Array[float]:
	var lines: Array[float] = []
	for i: int in _rows_shown:
		var cell: Label = _cells[i * _grid.columns]
		if cell.text.is_empty():
			lines.append(cell.position.y + cell.size.y - 1.0)
	return lines


## Goes back a page, and after the last one to the newest again.
func _older() -> void:
	_back += 1
	_refresh()


func _read(meter: String = ElevatorCase.FIRST) -> void:
	if _busy or is_queued_for_deletion():
		return
	if not _at_lobby_port():
		meter = ElevatorSwap.up_of(GameState.elevator_state)
	_busy = true
	_refresh()
	var answer: Variant = await FarmCommands.request(&"elevator_read", [meter, port])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	if answer is Dictionary and answer.get("ok", false):
		_mine = (answer.row as Dictionary).duplicate(true)
		_back = 0
		if _up_shown:
			_up_seen = ElevatorSwap.up_of(GameState.elevator_state)
		_up_wait = false
		# The focus falls here after other answers, so a reading wipes only its own refusal.
		if _read_refused:
			_say("")
		_read_refused = false
	else:
		_read_refused = true
		_say(WellUI.said_by(answer))
	_refresh()
	_settle()


func _leave(how: String) -> void:
	if _busy or is_queued_for_deletion():
		return
	var seen: String = str(GameState.elevator_state["second_at"])
	if how == "swap":
		seen = ElevatorSwap.seen_text(seen, _up_seen)
	_asked_hold = how == "hold"
	_busy = true
	_refresh()
	var answer: Variant = await FarmCommands.request(&"elevator_leave", [how, seen])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	_read_refused = false
	var said: String = WellUI.said_by(answer)
	if how == "swap" and ((answer is Dictionary and answer.get("ok", false)) or said == ElevatorSwap.line("changed")):
		# Turned by this press or before it: either way the other one is up now.
		_up_seen = ElevatorSwap.other(_up_seen)
		_up_wait = true
		_up_shown = false
	_say(said)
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
	_read_refused = false
	if answer is Dictionary and answer.get("wrong", false):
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


## Whoever closes the page lets go, also when "Hold the bottom" is still on its way to the host.
func _exit_tree() -> void:
	GameState.elevator_changed.disconnect(_changed)
	if _asked_hold or GameState.elevator_state["second_at"] == GameState.local_player_id:
		_let_go_once_free(get_tree(), GameState.local_player_id)
	super()


## A guest has one request under way at a time, and any other is turned away before it is sent:
## the page may close while a reading is on its way, and then this waits its turn.
static func _let_go_once_free(tree: SceneTree, who: String) -> void:
	var args: Array = ["let_go", who]
	while FarmCommands.guest and FarmCommands.local_refusal(&"elevator_leave", args) == FarmCommands.WAITING_TEXT:
		await tree.process_frame
	await FarmCommands.request(&"elevator_leave", args)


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

	func _middle() -> Vector2:
		return size / 2.0 + Vector2(0, 6)

	func _radius() -> float:
		return minf(size.x, size.y) / 2.0 - 8.0

	func _number_baseline(mark: int) -> Vector2:
		var font: Font = get_theme_default_font()
		var box: Vector2 = font.get_string_size(SP811.integer(mark * 100), HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
		var out: Vector2 = Vector2.UP.rotated(lerpf(-SWING, SWING, mark / 12.0))
		return _middle() + out * (_radius() - 34.0) + Vector2(-box.x / 2.0, box.y / 4.0)

	func number_box(mark: int) -> Rect2:
		var font: Font = get_theme_default_font()
		var wide: float = font.get_string_size(SP811.integer(mark * 100), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		return Rect2(_number_baseline(mark) - Vector2(0, font.get_ascent(20)), Vector2(wide, font.get_height(20)))

	func needle_line() -> PackedVector2Array:
		var direction: Vector2 = Vector2.UP.rotated(turn())
		return [_middle() - direction * 16.0, _middle() + direction * maxf(0.0, _radius() - 66.0)]

	func _draw() -> void:
		var middle: Vector2 = _middle()
		var radius: float = _radius()
		var ink: Color = ScopeTheme.CARD_INK
		draw_circle(middle, radius + 6.0, ScopeTheme.GOLD)
		draw_circle(middle, radius, QuietUI.PAPER)
		var font: Font = get_theme_default_font()
		for mark: int in 13:
			var out: Vector2 = Vector2.UP.rotated(lerpf(-SWING, SWING, mark / 12.0))
			var long: bool = mark % 2 == 0
			draw_line(middle + out * (radius - 4.0), middle + out * (radius - (16.0 if long else 10.0)), ink, 2.0)
			if long:
				var box: Rect2 = number_box(mark)
				draw_string(font, box.position + Vector2(0, font.get_ascent(20)), SP811.integer(mark * 100), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ink)
		draw_string(font, middle + Vector2(-10.0, radius * 0.62), "Pa", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink)
		var needle: PackedVector2Array = needle_line()
		draw_line(needle[0], needle[1], ScopeTheme.CARD_ALERT, 4.0, true)
		draw_circle(middle, 8.0, ink)
