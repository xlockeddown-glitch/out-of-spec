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
	_button(beside, "read", line("read"), _read)
	_button(beside, "sheet", line("sheet"), _open_sheet)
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


func _refresh() -> void:
	var row: Dictionary = _shown()
	_dial.show_pa(int(row.get("pa", -1)))
	_number.text = line("no_number") if row.is_empty() else pa_text(row.pa)
	_where.text = floor_name(_here()) if row.is_empty() else "%s, %s" % [floor_name(row.place), when_text(row.at)]
	_kind.text = line("port_kind" if port else "gauge_kind")
	var rows: Array = newest(GameState.elevator_state.readings)
	if _back * ROWS >= rows.size():
		_back = 0
	_empty.visible = rows.is_empty()
	for i: int in ROWS:
		var at: int = _back * ROWS + i
		var said: Array = ["", "", "", "", ""]
		if at < rows.size():
			var one: Dictionary = rows[at]
			said = [floor_name(one.place), when_text(one.at), pa_text(one.pa), line("outside" if one.port else "room"),
				CoopUI.player_name(one.by)]
		for k: int in said.size():
			_cells[i * said.size() + k].text = said[k]
	_enable("read", true)
	_enable("sheet", true)
	_buttons["older"].visible = rows.size() > ROWS
	_enable("older", true)


## Goes back a page, and after the last one to the newest again.
func _older() -> void:
	_back += 1
	_refresh()


func _read() -> void:
	if _busy or is_queued_for_deletion():
		return
	_busy = true
	_refresh()
	var answer: Variant = await FarmCommands.request(&"elevator_read", [ElevatorCase.FIRST, port])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	if answer is Dictionary and answer.get("ok", false):
		_mine = (answer.row as Dictionary).duplicate(true)
		_back = 0
		_say("")
	else:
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
