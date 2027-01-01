class_name TagOutUI
extends Control
## Tag Out (story acts, slice 410): every instrument in service with its sticker, to hang
## the red DO NOT USE tag on or take it off. The first click on an untagged one says what
## will wait while it is tagged; a second click on that row tags it. Taking a tag off is
## one click. Esc or BACK takes the question back, then closes.
##
## It shows due days and tags only, never whether an instrument has drifted.

const INTRO: String = "A tagged instrument is out of use. It adds nothing to Drift Exposure, and anything that needs its readings has to wait." # [PLACEHOLDER]
## PhoneZoom makes the page as wide as a phone, and at this width a row is a fingertip high [PLACEHOLDER].
const WIDTH: float = 1200.0
## The scroll's height, as a share of the screen's, and on a phone in px, where the slip, the
## list and BACK must all be in sight at once [PLACEHOLDER].
const SCROLL_SHARE: float = 0.54
const PHONE_LIST_PX: float = 218.0

var _rows: VBoxContainer
var _scroll: ScrollContainer
var _intro: Label
var _note: Label
## The slip of paper over the list: yellow while it has something to say.
var _slip: PanelContainer
var _close_button: Button
var _glyph: Label
## The instrument clicked once and not yet confirmed, or "".
var _asked: String = ""
## A tag has been asked of the host and its answer has not come.
var _waiting: bool = false
var _blocked_before: bool = false
## The instrument the last press tags, and when its tag was first seen here (0: not yet). A guest
## gets the host's answer and the farm's news in either order, and each makes the rows anew.
var _fresh: String = ""
var _hung_at: int = 0


## The rows: every instrument and standard in service. A row: id, name, sticker, tagged,
## away (at OIRM, so there is nothing here to hang a tag on), and the look of its sticker.
static func rows(farm: Node, day: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in farm.bench_unit_ids() + farm.standard_ids():
		out.append({
			"id": id,
			"name": farm.instrument_name(id, true),
			"sticker": TagOut.sticker(farm, id, day),
			"tagged": farm.is_tagged(id),
			"away": farm.at_oirm.has(id),
			"stickered": CertaintyCase.is_stickered(farm, id),
			"look": sticker_look(farm, id, day),
		})
	return out


## Which of TagOutRow.STICKERS the sticker is. It goes by what TagOut.sticker() goes by, in its
## order, so the color never says more than the words.
static func sticker_look(farm: Node, id: String, day: int) -> StringName:
	if farm.at_oirm.has(id):
		return &"away"
	if CertaintyCase.is_stickered(farm, id):
		return &"plus"
	var sensor: DriftingSensor = farm.get_sensor(id)
	if sensor == null:
		return &"good"
	if farm.suspect_units.has(id) or sensor.is_overdue(day):
		return &"late"
	return &"today" if sensor.cal_due_day == day else &"good"


## One row's button, as it is before any click [PLACEHOLDER wording].
static func row_text(row: Dictionary) -> String:
	if row["tagged"]:
		return "%s: %s. %s.  TAKE THE TAG OFF" % [row["name"], TagOut.TAG, row["sticker"]]
	return "%s: %s.%s" % [row["name"], row["sticker"], "" if row["away"] else "  TAG OUT"]


## The row the player has clicked once.
static func confirm_text(row: Dictionary) -> String:
	return "Tag %s %s?  CONFIRM" % [row["name"], TagOut.TAG]


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	theme = PaperTheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = ScopeTheme.SHELL
	panel.custom_minimum_size = Vector2(WIDTH, 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	var header := PanelContainer.new()
	header.theme_type_variation = ScopeTheme.HEADER
	var title := Label.new()
	title.text = "TAG OUT"
	title.theme_type_variation = ScopeTheme.TITLE
	header.add_child(title)
	PaperTheme.dress_title(title, &"tag", PaperTheme.PEACH)
	column.add_child(header)
	var glass := PanelContainer.new()
	glass.theme_type_variation = ScopeTheme.GLASS
	column.add_child(glass)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override(&"separation", 8)
	glass.add_child(inner)
	_slip = PanelContainer.new()
	inner.add_child(_slip)
	_intro = ScopeTheme.label(INTRO, PaperTheme.MUTED, 19)
	_slip.add_child(_intro)
	_note = ScopeTheme.label("", ScopeTheme.CARD_INK, 19)
	_note.name = &"Note"
	_slip.add_child(_note)
	_scroll = ScrollContainer.new()
	_scroll.name = &"InstrumentsScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	inner.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 6)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	FieldPanel.ring_room(_scroll).add_child(_rows)
	_close_button = ScopeTheme.button("BACK  (%s)" % Controls.key_label(&"ui_cancel"), 20)
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_close_button.pressed.connect(step_back)
	_glyph = ScopeTheme.badge(&"ui_cancel")
	_close_button.add_child(_glyph)
	PaperTheme.tint(_close_button, PaperTheme.PEACH, 38, 38)
	PaperTheme.ink_badge(_glyph)
	column.add_child(_close_button)
	for changed: Signal in [GameState.drift_exposure_changed, GameState.oirm_changed, GameState.lab_changed, GameState.certainty_changed]:
		changed.connect(_on_changed)
	GameState.calibration_recorded.connect(_on_changed.unbind(1))
	GameState.farm_loaded.connect(_on_farm_loaded)
	_say("")
	hide()


func _exit_tree() -> void:
	if visible:
		RoverController.input_blocked = _blocked_before


func _process(_delta: float) -> void:
	if visible:
		ScopeTheme.refresh_badge(_glyph)


func _unhandled_input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	var toggled: bool = event.is_action_pressed(&"open_tags")
	if not visible:
		if toggled and not QuestsUI.other_panel_open(get_tree(), self):
			get_viewport().set_input_as_handled()
			open()
		return
	if toggled or event.is_action_pressed(&"ui_cancel"):
		step_back()
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func open() -> void:
	_asked = ""
	_say("")
	if not visible:
		_blocked_before = RoverController.input_blocked
		RoverController.input_blocked = true
	if is_inside_tree():
		_scroll.custom_minimum_size.y = PHONE_LIST_PX if PhoneZoom.is_small() else roundf(get_viewport_rect().size.y * SCROLL_SHARE)
	_refresh()
	show()
	_scroll.scroll_vertical = 0
	_close_button.grab_focus()


## Esc and BACK: takes back a tag that waits for its second click, else closes.
func step_back() -> void:
	if _asked != "":
		_asked = ""
		_say("")
		_refresh()
		_close_button.grab_focus()
	elif visible:
		hide()
		RoverController.input_blocked = _blocked_before


## What the slip over the list says. With nothing to say it tells what a tag does.
func _say(words: String) -> void:
	_note.text = words
	_note.visible = words != ""
	_intro.visible = words == ""
	var box: StyleBoxFlat = ScopeTheme.box(Color.TRANSPARENT, Color.TRANSPARENT, 2, 9, 3)
	if words != "":
		box = PaperTheme.tag_box(NotebookUI.NOTE)
		box.content_margin_top = 8
		box.content_margin_bottom = 8
	_slip.add_theme_stylebox_override(&"panel", box)


func _on_farm_loaded() -> void:
	_asked = ""
	_say("")
	_on_changed()


func _on_changed() -> void:
	if visible:
		_refresh()


func _refresh() -> void:
	# The row that has focus is about to be freed: remember which it is.
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var was: String = str(focused.get_meta(&"row", "")) if focused != null and focused.get_parent() == _rows else ""
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var listed: Array[Dictionary] = rows(GameState, GameClock.get_day_index())
	# Tagged by the other player, or sent to OIRM, since the first click: nothing to confirm.
	if _asked != "" and not listed.any(func(row: Dictionary) -> bool:
			return row["id"] == _asked and not row["tagged"] and not row["away"]):
		_asked = ""
		_say("")
	for row: Dictionary in listed:
		var id: String = row["id"]
		var hung_for: float = INF
		if id == _fresh and row["tagged"]:
			if _hung_at == 0:
				_hung_at = Time.get_ticks_msec()
			hung_for = (Time.get_ticks_msec() - _hung_at) / 1000.0
		var button := TagOutRow.new(row, id == _asked, hung_for)
		if row["tagged"]:
			button.pressed.connect(_set_tag.bind(id, false))
		elif id == _asked:
			button.pressed.connect(_set_tag.bind(id, true))
		else:
			button.pressed.connect(_ask.bind(id))
		_rows.add_child(button)
	if was == "" or not visible:
		return
	for child: Node in _rows.get_children():
		if str(child.get_meta(&"row", "")) == was and not (child as Button).disabled:
			(child as Button).grab_focus()
			return
	_close_button.grab_focus()


## The first click: says what will wait. Nothing is tagged until the second.
func _ask(instrument_id: String) -> void:
	if _waiting:
		return
	_asked = instrument_id
	_say("While it is tagged: " + TagOut.warning(GameState, instrument_id))
	_refresh()


func _set_tag(instrument_id: String, on: bool) -> void:
	if _waiting:
		return
	_waiting = true
	_asked = ""
	_fresh = instrument_id if on else ""
	_hung_at = 0
	var problem: Variant = await FarmCommands.request(&"set_tag_out", [instrument_id, on])
	_waiting = false
	if not problem is String:
		_say("The host gave no answer.")
	elif problem != "":
		_say(problem)
	elif on:
		_say("Tagged. %s" % TagOut.tag_text(GameState, instrument_id, GameClock.get_day_index()))
	else:
		_say("The tag is off. %s is back in use." % GameState.instrument_name(instrument_id, true))
	_refresh()
