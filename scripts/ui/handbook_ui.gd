class_name HandbookUI
extends Control
## THE LAB HANDBOOK, from the controls guide: what each measuring word means, in plain
## words, with a line from the farm's own calibration records. Words on the left, the page
## on the right, and SEE ALSO goes from page to page. The text is data/lab_handbook.json.
##
## It shows only what a calibration has already told the player: every number in the farm's
## line comes out of a record in GameState.cal_log, never from the instrument itself.
## A sensor is asked for its name and how its unit is written, and nothing else.
##
## A pad or the arrows walk the words and turn the page as they go, right goes to SEE ALSO,
## and a letter key jumps to the next word that starts with it. A page too long for its room
## scrolls: the wheel, the right stick, or on SEE ALSO the D-pad.

signal closed

const TABLE: StringName = &"lab_handbook"
## Every line below is a [PLACEHOLDER].
const TITLE: String = "LAB HANDBOOK"
const INTRO: String = "These pages explain the words used at the bench. Press a letter to jump to a word."
const BENCH_HEAD: String = "The bench writes: %s"
const FARM_HEAD: String = "ON YOUR FARM"
const SEE_HEAD: String = "SEE ALSO"
const IN_TOLERANCE: String = "Measured in tolerance"
const OUT_OF_TOLERANCE: String = "Measured out of tolerance"

## A number never gets more decimals than this.
const MOST_PLACES: int = 6

const LIST_WIDTH: float = 420.0
const PAGE_WIDTH: float = 1040.0
const PAGE_HEIGHT: float = 740.0
## What stands around the page, px: a larger text size leaves less for the page itself.
const AROUND_PX := Vector2(530.0, 246.0)
## Low enough for the whole list to stand on the page without scrolling.
const ROW_H: float = 33.0
const LINK_H: float = 40.0
## [PLACEHOLDER] How much of the page's height one press of the D-pad scrolls.
const STEP_PART: float = 0.6

var _scroll: ScrollContainer
var _right: VBoxContainer
var _page: VBoxContainer
var _page_scroll: ScrollContainer
var _see_row: HFlowContainer
var _close_button: Button
var _entries: Array[Dictionary] = []
## One button for each entry, in the same order.
var _rows: Array[Button] = []
var _see_buttons: Array[Button] = []
## Which entry the page shows.
var _index: int = -1
var _blocked_before: bool = false
## Whether the last press was the D-pad's: it goes down a long page itself.
var _by_dpad: bool = false
## The part of a pixel the stick has still to scroll.
var _stick_carry: float = 0.0


## Opens it over the guide, in the guide's place; the guide comes back when it closes.
static func open_from(guide: ControlsGuideUI) -> HandbookUI:
	guide.close()
	var book := HandbookUI.new()
	book.closed.connect(guide.open)
	guide.get_parent().add_child(book)
	return book


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	theme = PaperTheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_entries = DataManager.get_records(TABLE, "entries")
	_build()
	_fit()
	get_viewport().size_changed.connect(_fit)
	if _rows.is_empty():
		_close_button.grab_focus()
	else:
		_rows[0].grab_focus()


## If the scene goes while it is open, the rover gets its controls back.
func _exit_tree() -> void:
	_stop_fitting()
	if visible:
		RoverController.input_blocked = _blocked_before


func _stop_fitting() -> void:
	if get_viewport().size_changed.is_connected(_fit):
		get_viewport().size_changed.disconnect(_fit)


func _fit() -> void:
	var room := get_viewport_rect().size - AROUND_PX
	var height := clampf(room.y, 0.0, PAGE_HEIGHT)
	_scroll.custom_minimum_size = Vector2(LIST_WIDTH, height)
	_right.custom_minimum_size = Vector2(clampf(room.x, 0.0, PAGE_WIDTH), height)


func _build() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var shell := PanelContainer.new()
	shell.theme_type_variation = ScopeTheme.SHELL
	center.add_child(shell)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	shell.add_child(column)
	var header := PanelContainer.new()
	header.theme_type_variation = ScopeTheme.HEADER
	var title := Label.new()
	title.text = TITLE
	title.theme_type_variation = ScopeTheme.TITLE
	header.add_child(title)
	PaperTheme.dress_title(title, &"book", PaperTheme.BLUE)
	column.add_child(header)
	var glass := PanelContainer.new()
	glass.theme_type_variation = ScopeTheme.GLASS
	column.add_child(glass)
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override(&"separation", 28)
	glass.add_child(sides)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	sides.add_child(_scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", 2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(list)
	_right = VBoxContainer.new()
	sides.add_child(_right)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override(&"separation", 16)
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# A long page has no room beside a larger text size, so it scrolls: its word shows the top,
	# and going on to SEE ALSO shows the rest. The mouse wheel and the right stick work too, and the
	# D-pad goes down it from SEE ALSO a step at a time.
	_page_scroll = ScrollContainer.new()
	_page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_page_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_scroll.add_child(_page)
	_right.add_child(_page_scroll)
	_right.add_child(_head(SEE_HEAD))
	_see_row = HFlowContainer.new()
	_see_row.add_theme_constant_override(&"h_separation", 14)
	_see_row.add_theme_constant_override(&"v_separation", 10)
	_right.add_child(_see_row)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override(&"separation", 12)
	column.add_child(bottom)
	var intro: Label = ScopeTheme.label(INTRO, PaperTheme.INK, 20)
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom.add_child(intro)
	_close_button = ScopeTheme.button("BACK  (%s)" % Controls.prompt(&"ui_cancel"), 20)
	PaperTheme.tint(_close_button, PaperTheme.PEACH)
	_close_button.pressed.connect(close)
	bottom.add_child(_close_button)
	for i: int in _entries.size():
		var row: Button = _small_button(str(_entries[i]["word"]), ROW_H, NotebookPaper.PAPER)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.clip_text = true
		row.focus_entered.connect(show_entry.bind(i))
		row.focus_entered.connect(func() -> void: _page_scroll.scroll_vertical = 0)
		row.pressed.connect(show_entry.bind(i))
		list.add_child(row)
		_rows.append(row)
	for i: int in _rows.size():
		_rows[i].focus_neighbor_left = _rows[i].get_path_to(_rows[i])
		_rows[i].focus_neighbor_top = _rows[i].get_path_to(_rows[maxi(i - 1, 0)])
		_rows[i].focus_neighbor_bottom = _rows[i].get_path_to(_rows[i + 1] if i + 1 < _rows.size() else _close_button)


## A flat slip of paper: the theme's own keys are too tall for a long list.
func _small_button(text: String, height: float, color: Color) -> Button:
	var button: Button = ScopeTheme.button(text, 20)
	button.custom_minimum_size.y = height
	_face(button, color, false)
	# The list cuts off what stands out at its sides, so the ring stays within the slip.
	var ring: StyleBoxFlat = PaperTheme.ring()
	ring.set_expand_margin_all(0)
	ring.set_corner_radius_all(8)
	button.add_theme_stylebox_override(&"focus", ring)
	return button


## The slip's paper, with a dark edge around the one whose page is open.
static func _face(button: Button, color: Color, open: bool) -> void:
	var faces: Dictionary = {&"normal": color, &"hover": NotebookUI.HIGHLIGHTER, &"pressed": PaperTheme.MINT, &"hover_pressed": PaperTheme.MINT}
	for state: StringName in faces:
		var face: StyleBoxFlat = ScopeTheme.box(faces[state], NotebookPaper.CLOTH_DARK if open else color.darkened(0.16), 2, 8, 2)
		face.content_margin_left = 14
		face.content_margin_right = 14
		button.add_theme_stylebox_override(state, face)


## A small heading in the notebook's hand.
static func _head(words: String) -> Label:
	var head: Label = ScopeTheme.label(words, PaperTheme.TITLE_INK, 22)
	head.add_theme_font_override(&"font", NotebookUI.hand_font())
	return head


# --- The page ----------------------------------------------------------------------

func show_entry(index: int) -> void:
	if index == _index or index < 0 or index >= _entries.size():
		return
	if _index >= 0:
		_face(_rows[_index], NotebookPaper.PAPER, false)
	_index = index
	_page_scroll.scroll_vertical = 0
	_face(_rows[index], PaperTheme.HONEY, true)
	var entry: Dictionary = _entries[index]
	for child: Node in _page.get_children() + _see_row.get_children():
		child.get_parent().remove_child(child)
		child.queue_free()
	var word := Label.new()
	word.text = str(entry["word"])
	word.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	word.theme_type_variation = ScopeTheme.TITLE
	word.add_theme_font_size_override(&"font_size", PaperTheme.TITLE_SIZE)
	_page.add_child(word)
	_page.add_child(_words(fill(str(entry["plain"])), PaperTheme.INK, 26))
	_page.add_child(_words(fill(str(entry["more"])), PaperTheme.INK, 21))
	var bench: Array = entry.get("bench", [])
	if not bench.is_empty():
		_page.add_child(_words(BENCH_HEAD % ", ".join(bench), PaperTheme.MUTED, 18))
	var farm := PanelContainer.new()
	farm.theme_type_variation = ScopeTheme.CARD
	PaperTheme.paint(farm, PaperTheme.GREEN)
	var lines := VBoxContainer.new()
	farm.add_child(lines)
	lines.add_child(_head(FARM_HEAD))
	lines.add_child(_words(farm_line(entry), PaperTheme.INK, 21))
	_page.add_child(farm)
	var note: Dictionary = entry.get("note", {})
	if not note.is_empty():
		var card := PanelContainer.new()
		card.add_theme_stylebox_override(&"panel", ScopeTheme.box(NotebookUI.NOTE, NotebookUI.NOTE.darkened(0.16), 2, 6, 10))
		card.add_child(_words("%s: \"%s\"" % [note_name(note), note["text"]], PaperTheme.INK, 20))
		_page.add_child(card)
	_show_links(entry)


func _words(text: String, color: Color, size: int) -> Label:
	return ScopeTheme.label(PlayerText.glue(text), color, size)


func _show_links(entry: Dictionary) -> void:
	_see_buttons.clear()
	for id: String in entry["see"]:
		var to: int = index_of(id)
		if to < 0:
			continue
		var button: Button = _small_button(str(_entries[to]["word"]), LINK_H, PaperTheme.BLUE)
		# Its row takes the focus, and that turns the page.
		button.pressed.connect(func() -> void: _rows[to].grab_focus())
		button.focus_entered.connect(func() -> void:
			if not _by_dpad:
				_page_scroll.scroll_vertical = ceili(_page.size.y))
		_see_row.add_child(button)
		_see_buttons.append(button)
	var row: Button = _rows[_index]
	for i: int in _see_buttons.size():
		var button: Button = _see_buttons[i]
		button.focus_neighbor_left = button.get_path_to(_see_buttons[i - 1] if i > 0 else row)
		button.focus_neighbor_right = button.get_path_to(_see_buttons[mini(i + 1, _see_buttons.size() - 1)])
		button.focus_neighbor_top = button.get_path_to(row)
		button.focus_neighbor_bottom = button.get_path_to(_close_button)
	row.focus_neighbor_right = row.get_path_to(_see_buttons[0] if not _see_buttons.is_empty() else _close_button)
	for way: StringName in [&"focus_neighbor_top", &"focus_neighbor_left"]:
		_close_button.set(way, _close_button.get_path_to(row))


func index_of(id: String) -> int:
	return _entries.find_custom(func(entry: Dictionary) -> bool: return str(entry["id"]) == id)


static func note_name(note: Dictionary) -> String:
	return str(DataManager.get_value(&"dialogue_dispatches", "npcs/%s/name" % note["by"], note["by"]))


# --- The farm's own line ------------------------------------------------------------

## The entry's line filled in from the newest record that fits it, or the line that says how
## to get one. A guest's copy of the farm may hold fewer records than the host's.
static func farm_line(entry: Dictionary) -> String:
	var kind: String = str(entry.get("record", "calibration"))
	if kind == "care":
		return SpiderCare.book_line(GameState, str(entry["id"]))  # the tarantulas' pages are about no record
	var log: Array[Dictionary] = GameState.cal_log
	for i: int in range(log.size() - 1, -1, -1):
		var record: Dictionary = log[i]
		if not _fits(kind, record):
			continue
		var values: Dictionary = _values(record)
		if kind == "pair":
			values.merge(_before(log, i))
		var line: String = str(entry["farm"])
		if kind == "adjusted" and record.get("traceable") != true:
			line = str(entry["farm_untraceable"])
		line = fill(line, values)
		# A token with nothing to put in it: this record can't tell this story.
		if not line.contains("{"):
			return line
	return fill(str(entry.get("farm_none", DataManager.get_value(TABLE, "farm_none", ""))))


## `text` with the farm's own numbers and the bench's rules in place of its {tokens}.
static func fill(text: String, values: Dictionary = {}) -> String:
	var all: Dictionary = {
		"k": SP811.number(CalUncertainty.coverage_factor(), 0),
		"clean": SP811.number(CalUncertainty.tur_clean(), 0),
		"floor": SP811.number(CalUncertainty.tur_floor(), 0),
		"calibrate": CalBenchUI.CALIBRATE_TEXT,
	}
	all.merge(values)
	return text.format(all)


## Whether a page of this kind may use the record. Only a sound calibration is an example:
## traceable, and not recalled since. Adjusting is the one thing any record shows.
static func _fits(kind: String, record: Dictionary) -> bool:
	match kind:
		"adjusted":
			return true
		"recalled":
			return record.get("suspect") == true
		"passed":
			return _sound(record) and record.get("result") == CalUncertainty.PASS
	return _sound(record)


static func _sound(record: Dictionary) -> bool:
	return record.get("traceable") == true and record.get("suspect") != true and str(record.get("standard_id", "")) != ""


## What the record before this one of the same instrument left it at, or {} if there is none,
## if it was no sound calibration against the same standard, or if it was the same day.
static func _before(log: Array[Dictionary], index: int) -> Dictionary:
	var record: Dictionary = log[index]
	for i: int in range(index - 1, -1, -1):
		var older: Dictionary = log[i]
		if older.get("instrument_id") != record.get("instrument_id"):
			continue
		if not _sound(older) or older["standard_id"] != record["standard_id"] or older.get("day") == record.get("day"):
			return {}
		var values: Dictionary = _values(older)
		return {"prev_left": values["as_left"], "prev_day": values["day"]} if values.has("as_left") and values.has("day") else {}
	return {}


## The record's words and numbers, written as the bench writes them. A field that is missing
## or no number is left out.
static func _values(record: Dictionary) -> Dictionary:
	var sensor: DriftingSensor = GameState.get_sensor(str(record.get("instrument_id", "")))
	if sensor == null:
		return {}
	var out: Dictionary = {"unit": sensor.short_name}
	for key: String in ["day", "due_day"]:
		if _is_number(record.get(key)):
			out[key.trim_suffix("_day")] = SP811.integer(int(record[key]))
	if _is_number(record.get("as_left")):
		out["as_left"] = sensor.format_value(record["as_left"])
	if _is_number(record.get("as_found")):
		out["as_found"] = sensor.format_value(record["as_found"], _found_places(record, sensor))
	if out.has("as_left"):
		out["correction"] = sensor.format_value(-float(record["as_left"]))
	if out.has("as_found"):
		# By the number shown, so "+0.00" is never above or below.
		var shown: String = out["as_found"]
		var none: bool = shown == sensor.format_value(0.0, _found_places(record, sensor))
		out["side"] = "the same as" if none else "below" if shown.begins_with(SP811.MINUS) else "above"
	var places: Dictionary = _places(record, sensor)
	for pair: Array in [["mpe", "mpe"], ["u", "standard_uncertainty"], ["limit", "acceptance_limit"]]:
		if places.has(pair[1]):
			out[pair[0]] = sensor.format_value(record[pair[1]], places[pair[1]]).trim_prefix("+")
	if _is_number(record.get("tur")):
		out["tur"] = SP811.number(record["tur"], 1)
	if record.get("as_found_in_tolerance") is bool:
		out["in_or_out"] = IN_TOLERANCE if record["as_found_in_tolerance"] else OUT_OF_TOLERANCE
	if str(record.get("result", "")) != "":
		out["result"] = str(record["result"]).to_upper()
	if str(record.get("standard_certificate", "")) != "":
		out["certificate"] = str(record["standard_certificate"])
	for pair: Array in [["standard", "standard_id"], ["recalled_by", "recalled_by"]]:
		var other: DriftingSensor = GameState.get_sensor(str(record.get(pair[1], "")))
		if other != null:
			out[pair[0]] = other.short_name
	return out


## How many decimals the limits and U need, by field: all of a set MPE, and three figures of
## a U, so that a reader who divides one by the other gets the TUR beside them. Never fewer
## than the bench shows.
static func _places(record: Dictionary, sensor: DriftingSensor) -> Dictionary:
	var out: Dictionary = {}
	if _is_number(record.get("mpe")):
		var places: int = _bench_places(sensor)
		while places < MOST_PLACES and not is_equal_approx(snappedf(record["mpe"], pow(10.0, -places)), record["mpe"]):
			places += 1
		out["mpe"] = places
	for key: String in ["standard_uncertainty", "acceptance_limit"]:
		if _is_number(record.get(key)):
			var size: float = absf(record[key])
			var figures: int = 2 - floori(log(size) / log(10.0)) if size > 0.0 else 0
			out[key] = clampi(figures, maxi(3, sensor.display_decimals), MOST_PLACES)
	return out


## The bench's own decimals for the as-found, or more when rounding would put it on the
## wrong side of a limit that stands beside it.
static func _found_places(record: Dictionary, sensor: DriftingSensor) -> int:
	var limits: Dictionary = _places(record, sensor)
	limits.erase("standard_uncertainty")
	var size: float = absf(record["as_found"])
	var places: int = _bench_places(sensor)
	while places < MOST_PLACES and limits.keys().any(func(key: String) -> bool:
			return (snappedf(size, pow(10.0, -places)) <= snappedf(record[key], pow(10.0, -limits[key]))) != (size <= float(record[key]))):
		places += 1
	return places


## The decimals format_value() gives when nobody asks for more.
static func _bench_places(sensor: DriftingSensor) -> int:
	var zero: String = sensor.format_value(0.0).trim_prefix("+").get_slice(" ", 0).trim_suffix("°")
	return zero.get_slice(".", 1).length() if zero.contains(".") else 0


static func _is_number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)


# --- Keys ---------------------------------------------------------------------------

## The right stick scrolls the page while it is held, at the pace of the phone's log. Page Up and
## Page Down are the same actions, and do nothing here.
func _process(delta: float) -> void:
	var axis: float = Pads.phone_scroll_axis()
	if not visible or PlaytestNotes.is_typing() or is_zero_approx(axis) or Pads.is_key_down(KEY_PAGEUP) or Pads.is_key_down(KEY_PAGEDOWN):
		_stick_carry = 0.0
		return
	_stick_carry += axis * FieldPhoneHUD.LOG_STICK_SPEED * delta
	var whole: int = int(_stick_carry)
	_stick_carry -= float(whole)
	_page_scroll.scroll_vertical += whole


## On SEE ALSO the D-pad goes down a long page, or back up it, before it leaves. The arrow keys leave at once.
func _input(event: InputEvent) -> void:
	if not visible or PlaytestNotes.is_typing():
		return
	_by_dpad = event is InputEventJoypadButton
	if not _by_dpad or not get_viewport().gui_get_focus_owner() in _see_buttons:
		return
	var way: int = int(event.is_action_pressed(&"ui_down")) - int(event.is_action_pressed(&"ui_up"))
	var before: int = _page_scroll.scroll_vertical
	_page_scroll.scroll_vertical += way * ceili(_page_scroll.size.y * STEP_PART)
	if _page_scroll.scroll_vertical != before:
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	# A letter bound to "This guide" jumps to its words here; Esc and the pad still close the book.
	if event.is_action_pressed(&"ui_cancel") or (not _is_letter(event) and event.is_action_pressed(Controls.CONTROLS_ACTION)):
		get_viewport().set_input_as_handled()
		close()
	# As in the guide: no key or pad press reaches the farm behind the view.
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		var key := event as InputEventKey
		if key != null and key.pressed and not key.echo:
			_jump(char(key.unicode) if key.unicode > 0 else OS.get_keycode_string(key.keycode))


## On to the next word that starts with the letter, round to the first again.
## Whether `event` is a press of a letter key, the kind that jumps to a word.
static func _is_letter(event: InputEvent) -> bool:
	var key := event as InputEventKey
	return key != null and key.keycode >= KEY_A and key.keycode <= KEY_Z


func _jump(letter: String) -> void:
	if letter.length() != 1:
		return
	for step: int in range(1, _entries.size() + 1):
		var i: int = (maxi(_index, 0) + step) % _entries.size()
		if str(_entries[i]["word"]).to_upper().begins_with(letter.to_upper()):
			_rows[i].grab_focus()
			return


func close() -> void:
	_stop_fitting()
	RoverController.input_blocked = _blocked_before
	hide()
	queue_free()
	closed.emit()
