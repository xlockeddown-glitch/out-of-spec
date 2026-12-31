class_name ReliabilityUI
extends CanvasLayer
## HOW GOOD ARE MY INTERVALS: for every instrument in service, how often it came back in tolerance, what
## that says of today's interval, and the risk that a pass like its newest is a false one. The numbers are
## Reliability's, from the farm's own calibration records. The page changes nothing, so a guest reads the
## same one from the host's farm, and it never asks an instrument for its error.
## The actions menu opens it, in every scene. Up and down scroll, accept or cancel closes.
## Words and sizes are [PLACEHOLDER].

const GROUP: StringName = &"reliability_screen"
const MENU_LABEL: String = "RELIABILITY (how good your intervals are)"
const TITLE: String = "RELIABILITY // HOW GOOD ARE MY INTERVALS?"
const NOTHING_LONG: String = "No interval is shown to be too long."
const LONG: String = "Too long by the farm's own records: %s."
const ONLY_SAYS: String = " This page only looks. Your intervals still change by themselves, one calibration at a time."

const INTERVALS: String = "END-OF-PERIOD RELIABILITY, AS OBSERVED"
const INTERVALS_NOTE: String = "How many were found in tolerance, of the calibrations that were on time and against a traceable standard. The verdict is about today's interval, so it takes only those that had been in use for half of it to all of it, and at least %s of them. The farm's goal is %s in tolerance. The limits in brackets are 90 %% confidence limits for the true reliability. TOO LONG means that even the upper one is under the goal, and GOOD or COULD BE LONGER that even the lower one is over it. A failure shortens the interval at once, so it often drops out of this group while shorter passes stay: the share leans to the good side."
const INTERVALS_HEAD: Array[String] = ["Instrument", "Interval", "In tolerance, on time", "Of those, near today's interval", "Reliability (90 % limits)", "Verdict", "Not counted"]
const USE_NOTE: String = "Marked *: it wears with use too, so a bad count can come from hard use and not from the days."

const RISKS: String = "FALSE ACCEPT RISK (PFA), ESTIMATED"
const RISKS_NOTE: String = "The probability that a calibration like the newest pass finds an instrument that is really out of tolerance, and passes it. It is about all such calibrations, and not about that one result. It takes the errors to be normally distributed around zero, as wide as those found on time, less what the measurements themselves add. From so few calibrations it is a rough figure. The farm's goal is %s or less."
const RISKS_HEAD: Array[String] = ["Instrument", "Newest pass", "Acceptance limit", "U (k = %s)", "Spread found (RMS)", "False accept risk"]

const NOT_ENOUGH: String = "Not enough data"
const NO_PASS: String = "No pass yet"
const HINT: String = "%s and %s scroll, %s closes."
const BODY: int = 20
const SMALL: int = 18
## A press scrolls this far, px. Held for HOLD_S, it goes on at SPEED, px per second.
const STEP: float = 80.0
const HOLD_S: float = 0.3
const SPEED: float = 1100.0
const MAX_SIZE := Vector2(1640, 960)
## A small window takes a smaller page, which PhoneZoom then draws larger: the words stay readable.
const SMALL_WINDOW_SIZE := Vector2(1240, 560)
## How wide each column is beside the others.
const INTERVALS_WIDTHS: Array[float] = [3.4, 1.2, 2.0, 2.2, 3.0, 2.4, 3.6]
const RISKS_WIDTHS: Array[float] = [3.4, 3.4, 2.6, 2.6, 3.4, 2.4]
const INK: Dictionary = { Reliability.TOO_LONG: ScopeTheme.AMBER, Reliability.COULD_GROW: ScopeTheme.TEAL, Reliability.GOOD: ScopeTheme.TEAL,
	Reliability.GOOD_SO_FAR: ScopeTheme.INK, Reliability.TOO_FEW: ScopeTheme.INK_MUTED }

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _held_s: float = 0.0
var _shade := ColorRect.new()
var _panel := PanelContainer.new()
var _scroll := ScrollContainer.new()
var _sections := VBoxContainer.new()
var _hint: Label
var _close: Button


## Not over another panel.
static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree):
		return false
	(tree.current_scene if tree.current_scene != null else from).add_child(ReliabilityUI.new())
	return true


# --- The page -------------------------------------------------------------------------

## The page as plain words: { "note", "sections" }. A section is { "id", "title", "note", "head", "widths",
## "rows" }, and a row { "cells", "marked": the column that `ink` colours, "ink" }.
static func page(farm: Node) -> Dictionary:
	var rows: Array[Dictionary] = []
	for id: String in farm.unit_ids():
		var sensor: DriftingSensor = farm.get_sensor(id)
		var found: Dictionary = Reliability.of(farm.cal_log, id, sensor.cal_interval_days, sensor.due_by_distance)
		found["name"] = farm.instrument_name(id) + (" *" if sensor.usage_drift_rate > 0.0 else "")
		found["interval"] = sensor.cal_interval_days
		found["sensor"] = sensor
		found["place"] = rows.size()
		rows.append(found)
	# The verdicts that ask for something come first, and within each the bench's own order stays.
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var first: int = Reliability.VERDICTS.find(a["verdict"])
		var second: int = Reliability.VERDICTS.find(b["verdict"])
		return a["place"] < b["place"] if first == second else first < second)
	var long: Array = rows.filter(func(row: Dictionary) -> bool: return row["verdict"] == Reliability.TOO_LONG)
	var names: String = ", ".join(long.map(func(row: Dictionary) -> String: return str(row["name"]).trim_suffix(" *")))
	var note: String = INTERVALS_NOTE % [SP811.integer(Reliability.FEWEST), Reliability.percent(Reliability.GOAL, [])]
	if rows.any(func(row: Dictionary) -> bool: return str(row["name"]).ends_with("*")):
		note += " " + USE_NOTE
	var risk_head: Array[String] = RISKS_HEAD.duplicate()
	risk_head[3] = risk_head[3] % SP811.number(CalUncertainty.coverage_factor(), 0)
	return { "note": (NOTHING_LONG if long.is_empty() else LONG % names) + ONLY_SAYS, "sections": [
		{ "id": "intervals", "title": INTERVALS, "note": note, "head": INTERVALS_HEAD, "widths": INTERVALS_WIDTHS, "rows": rows.map(_interval_row) },
		{ "id": "risks", "title": RISKS, "note": RISKS_NOTE % Reliability.percent(Reliability.RISK_GOAL, []), "head": risk_head, "widths": RISKS_WIDTHS, "rows": rows.map(_risk_row) }] }


static func _count(passed: int, count: int) -> String:
	return "%s of %s" % [SP811.integer(passed), SP811.integer(count)] if count > 0 else "None"


static func _interval_row(row: Dictionary) -> Dictionary:
	var near: int = row["near"]
	var share: String = NOT_ENOUGH
	if near >= Reliability.FEWEST:
		var ends: Array[float] = Reliability.limits(row["near_passed"], near)
		var marks: Array[float] = [0.0, Reliability.GOAL, 1.0]
		share = "%s (%s to %s)" % [Reliability.share_text(row["near_passed"], near), Reliability.percent(ends[0], marks), Reliability.percent(ends[1], marks)]
	var out: PackedStringArray = []
	for why: String in Reliability.REASONS:
		if row["left_out"].has(why):
			out.append("%s %s" % [SP811.integer(row["left_out"][why]), why])
	return { "cells": [row["name"], "%s d" % SP811.integer(row["interval"]), _count(row["passed"], row["count"]), _count(row["near_passed"], near),
		share, row["verdict"], ", ".join(out) if not out.is_empty() else "None"], "marked": 5, "ink": INK[row["verdict"]] }


static func _risk_row(row: Dictionary) -> Dictionary:
	var sensor: DriftingSensor = row["sensor"]
	var last: Dictionary = row["pass"]
	var errors: Array[float] = row["errors"]
	var cells: Array[String] = [row["name"], NO_PASS, "", "", "", NOT_ENOUGH]
	# The record's words as the handbook writes them: its own decimals keep limits and errors on their sides.
	var said: Dictionary = HandbookUI._values(last) if not last.is_empty() else {}
	if said.has("as_found"):
		cells[1] = "Day %s: %s" % [said["day"], said["as_found"]]
		cells[2] = "±" + str(said["limit"]) if said.has("limit") else ""
		cells[3] = str(said.get("u", ""))
	var risk: Dictionary = Reliability.risk_of(last, errors, row["noise"])
	if errors.size() >= Reliability.FEWEST:
		var size: float = Reliability.spread(errors)
		var places: int = clampi(1 - floori(log(size) / log(10.0)) if size > 0.0 else 0, HandbookUI._bench_places(sensor), HandbookUI.MOST_PLACES)
		cells[4] = "%s, from %s" % [sensor.format_value(size, places).trim_prefix("+"), SP811.integer(errors.size())]
	else:
		cells[4] = "%s on time, %s needed" % [SP811.integer(errors.size()), SP811.integer(Reliability.FEWEST)]
	if risk.is_empty():
		return { "cells": cells, "marked": 5, "ink": ScopeTheme.INK_MUTED }
	cells[5] = Reliability.risk_text(risk["risk"])
	return { "cells": cells, "marked": 5, "ink": ScopeTheme.TEAL if risk["risk"] <= Reliability.RISK_GOAL else ScopeTheme.AMBER }


# --- The panel ------------------------------------------------------------------------

func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	_shade.color = Color(0, 0, 0, 0.55)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.add_to_group(QuestsUI.MODAL_GROUP)
	_shade.theme = ScopeTheme.theme()
	add_child(_shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.add_child(center)
	_panel.theme_type_variation = ScopeTheme.SHELL
	center.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	_panel.add_child(column)
	var plate := PanelContainer.new()
	plate.theme_type_variation = ScopeTheme.HEADER
	column.add_child(plate)
	var title := Label.new()
	title.text = TITLE
	title.theme_type_variation = ScopeTheme.TITLE
	title.add_theme_font_size_override(&"font_size", 50)
	title.clip_text = true
	plate.add_child(title)
	var glass := PanelContainer.new()
	glass.theme_type_variation = ScopeTheme.GLASS
	glass.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(glass)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	glass.add_child(_scroll)
	_sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sections.add_theme_constant_override(&"separation", 12)
	_scroll.add_child(_sections)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	column.add_child(footer)
	_hint = ScopeTheme.label("", ScopeTheme.CARD_INK_MUTED, SMALL)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(_hint)
	_close = ScopeTheme.button("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"))
	_close.pressed.connect(close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.calibration_recorded.connect(_refresh.unbind(1))
	GameState.oirm_changed.connect(_refresh)
	GameState.robots_changed.connect(_refresh)
	GameState.farm_loaded.connect(_refresh)
	_fit()
	_refresh()
	_close.grab_focus()


func _fit() -> void:
	_panel.custom_minimum_size = (SMALL_WINDOW_SIZE if PhoneZoom.is_small() else MAX_SIZE).min(get_viewport().get_visible_rect().size - Vector2(32, 32))


## Draws the page afresh. The scroll stays.
func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	for child: Node in _sections.get_children():
		_sections.remove_child(child)
		child.queue_free()
	var shown: Dictionary = page(GameState)
	_sections.add_child(_text(shown["note"], ScopeTheme.INK, BODY))
	for section: Dictionary in shown["sections"]:
		var card := PanelContainer.new()
		card.theme_type_variation = ScopeTheme.CARD
		card.name = str(section["id"])
		_sections.add_child(card)
		var column := VBoxContainer.new()
		column.add_theme_constant_override(&"separation", 5)
		card.add_child(column)
		column.add_child(ScopeTheme.label(section["title"], ScopeTheme.ENAMEL_TOP, 26))
		column.add_child(_text(section["note"], ScopeTheme.INK_MUTED, SMALL))
		_add_row(column, section["head"], section["widths"], ScopeTheme.INK_MUTED)
		for row: Dictionary in section["rows"]:
			_add_row(column, row["cells"], section["widths"], ScopeTheme.INK, row["marked"], row["ink"])


static func _text(words: String, color: Color, size: int) -> Label:
	return ScopeTheme.label(PlayerText.glue(words), color, size)


func _add_row(parent: Control, cells: Array, widths: Array[float], ink: Color, marked: int = -1, mark: Color = ScopeTheme.INK) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	parent.add_child(row)
	for i: int in cells.size():
		var cell: Label = _text(str(cells[i]), mark if i == marked else ink, BODY)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_stretch_ratio = widths[i]
		row.add_child(cell)


# --- Keys and pad ---------------------------------------------------------------------

func _process(delta: float) -> void:
	var text: String = HINT % [Controls.prompt(&"ui_up"), Controls.prompt(&"ui_down"), Controls.prompt(&"ui_cancel")]
	if _hint.text != text:
		_hint.text = text
	var axis: float = 0.0 if _closing or PlaytestNotes.is_typing() else Input.get_axis(&"ui_up", &"ui_down")
	_held_s = 0.0 if is_zero_approx(axis) else _held_s + delta
	if _held_s > HOLD_S:
		_scroll.scroll_vertical += roundi(axis * SPEED * delta)


## Every key and pad press stays on the page.
func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"ui_accept"):
		close()
	elif event.is_action_pressed(&"ui_down"):
		_scroll.scroll_vertical += roundi(STEP)
	elif event.is_action_pressed(&"ui_up"):
		_scroll.scroll_vertical -= roundi(STEP)
	elif event.is_action_pressed(&"ui_page_down"):
		_scroll.scroll_vertical += roundi(_scroll.size.y * 0.9)
	elif event.is_action_pressed(&"ui_page_up"):
		_scroll.scroll_vertical -= roundi(_scroll.size.y * 0.9)


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()
