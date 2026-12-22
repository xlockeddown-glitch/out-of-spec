class_name FishingUI
extends Control
## Slice 326: the fishing panel. open_fishing(parent, spot_id) casts a line (asks the
## host for a bite), plays the timing bar (FishingBar) and asks the host to reel it in;
## open_log(parent) lists every species (unknown ones as ???). Each player fishes alone.
## Press interact / accept to stop the marker inside the zone; cancel closes.
## Nothing has the focus while a line is out, so a pad's A only ever stops the marker.

const BAR_SIZE: Vector2 = Vector2(640, 44)
## [PLACEHOLDER] How far one press of up or down moves the catch log, px.
const LOG_STEP_PX: int = 140

var _spot: String = ""
var _log_mode: bool = false
var _bar: FishingBar
var _title: Label
var _info: Label
var _track: Control
var _again: Button
var _close: Button
var _scroll: ScrollContainer
var _focus_before: Control
var _playing: bool = false
var _skip_input: bool = false


static func open_fishing(parent: Node, spot_id: String) -> FishingUI:
	var ui := FishingUI.new()
	ui._spot = spot_id
	parent.add_child(ui)
	return ui


static func open_log(parent: Node) -> FishingUI:
	var ui := FishingUI.new()
	ui._log_mode = true
	parent.add_child(ui)
	return ui


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	theme = ScopeTheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = ScopeTheme.SHELL
	panel.custom_minimum_size = Vector2(720, 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	# The title sits on the terracotta header strip, as on the other panels: its light ink would vanish on the cream shell.
	var header := PanelContainer.new()
	header.theme_type_variation = ScopeTheme.HEADER
	_title = Label.new()
	_title.theme_type_variation = ScopeTheme.TITLE
	_title.add_theme_font_size_override(&"font_size", 50)
	header.add_child(_title)
	column.add_child(header)
	if _log_mode:
		_build_log(column)
	else:
		_build_bar(column)
	_close = ScopeTheme.button("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"), 22)
	_close.pressed.connect(close)
	column.add_child(_close)
	if _log_mode:
		_focus_before = get_viewport().gui_get_focus_owner()
		_close.grab_focus()
	else:
		_cast()


func _build_log(column: VBoxContainer) -> void:
	var player: String = GameState.local_player_id
	_title.text = "CATCH LOG  %s of %s" % [SP811.integer(Fishing.species_found(GameState, player)), SP811.integer(Fishing.species_ids().size())]
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(0, 420)
	column.add_child(_scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(rows)
	for line: Dictionary in Fishing.log_lines(GameState, player):
		var label := ScopeTheme.label("%s   %s" % [line["name"], line["text"]] if bool(line["known"]) else "???", ScopeTheme.CARD_INK if bool(line["known"]) else ScopeTheme.CARD_INK_MUTED, 18)
		rows.add_child(label)


func _build_bar(column: VBoxContainer) -> void:
	_title.text = Fishing.spot_name(_spot).to_upper()
	_info = ScopeTheme.label("Casting...", ScopeTheme.CARD_INK, 20)
	column.add_child(_info)
	_track = Control.new()
	_track.custom_minimum_size = BAR_SIZE
	_track.draw.connect(_draw_track)
	column.add_child(_track)
	_again = ScopeTheme.button("CAST AGAIN", 22)
	_again.pressed.connect(_cast)
	_again.visible = false
	column.add_child(_again)
	var log_button: Button = ScopeTheme.button("CATCH LOG", 22)
	log_button.pressed.connect(func() -> void: FishingUI.open_log(get_parent()))
	column.add_child(log_button)


## The log's lines are only text: up and down scroll them, and the focus stays on CLOSE.
func _input(event: InputEvent) -> void:
	if not _log_mode or PlaytestNotes.is_typing():
		return
	var way: int = 0
	for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next", &"ui_focus_prev"]:
		if event.is_action_pressed(action, true):
			way = -1 if action == &"ui_up" else (1 if action == &"ui_down" else 0)
			get_viewport().set_input_as_handled()
			break
	_scroll.scroll_vertical += way * LOG_STEP_PX


func _cast() -> void:
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and is_ancestor_of(focused):
		focused.release_focus()
	_again.visible = false
	_playing = false
	_info.text = "Waiting for a bite..."
	var bite: Variant = await FarmCommands.request(&"fish_bite", [_spot])
	if not is_inside_tree():
		return
	if not bite is Dictionary or not bool((bite as Dictionary).get("ok", false)):
		_info.text = str((bite as Dictionary).get("reason", "No bite.")) if bite is Dictionary else "No bite."
		# A bite that was waiting got away, or the line is still settling: cast again.
		# Only a real dead end (no water here, level gate, empty water) hides the button.
		_again.visible = bite is Dictionary and (bool((bite as Dictionary).get("escaped", false)) or bool((bite as Dictionary).get("retry", false)))
		_focus_next()
		return
	var level: int = int((bite as Dictionary).get("level", 1))
	_bar = FishingBar.new(level, float((bite as Dictionary).get("difficulty", 0.5)))
	_info.text = "A bite! Press %s with the marker in the zone." % Controls.key_label(&"interact")
	_playing = true
	_skip_input = true


func _process(delta: float) -> void:
	if not _playing or _bar == null:
		return
	# The press that cast the line (or answered the last catch) must not stop the marker.
	var pressed: bool = not PlaytestNotes.is_typing() and not _skip_input and (Input.is_action_just_pressed(&"interact") or Input.is_action_just_pressed(&"ui_accept"))
	_skip_input = false
	_step(delta, pressed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _step(delta: float, press: bool) -> void:
	var event: FishingBar.Event = _bar.step(delta, press)
	_track.queue_redraw()
	if event == FishingBar.Event.FINISHED:
		_playing = false
		_reel()


func _reel() -> void:
	var outcome: Dictionary = _bar.result()
	var pm: int = roundi(float(outcome["quality"]) * 1000.0) if bool(outcome["caught"]) else 0
	var got: Variant = await FarmCommands.request(&"fish_reel", [pm])
	if not is_inside_tree():
		return
	if got is Dictionary and bool((got as Dictionary).get("ok", false)):
		var catch: Dictionary = got
		# A guest keeps its own copy of the log entry and bag the host sent.
		if FarmCommands.guest:
			Fishing.apply_reply(GameState, GameState.local_player_id, catch)
		_info.text = "%s%s: %s cm, %s kg, %s stars, worth %s credits." % [
			catch["name"], " (new!)" if bool(catch.get("new", false)) else "",
			SP811.number(float(catch["length_cm"]), 1), SP811.number(float(catch["weight_kg"]), 2),
			SP811.integer(int(catch["stars"])), SP811.integer(int(catch["value"]))]
	else:
		_info.text = "It got away."
	_again.visible = true
	_focus_next()


## The line is in: a pad goes on from CAST AGAIN, or from CLOSE where there is no more to cast.
func _focus_next() -> void:
	for node: Node in get_parent().get_children():
		if node is FishingUI and (node as FishingUI)._log_mode:
			return  # The catch log is open over this panel.
	(_again if _again.visible else _close).grab_focus()


func _draw_track() -> void:
	var size_px: Vector2 = _track.size
	_track.draw_rect(Rect2(Vector2.ZERO, size_px), ScopeTheme.INK_MUTED.darkened(0.6))
	if _bar == null:
		return
	var zone := Rect2((_bar.center - _bar.width * 0.5) * size_px.x, 0.0, _bar.width * size_px.x, size_px.y)
	_track.draw_rect(zone, ScopeTheme.TEAL.darkened(0.2))
	_track.draw_rect(Rect2(_bar.marker * size_px.x - 3.0, 0.0, 6.0, size_px.y), ScopeTheme.INK)


func close() -> void:
	_playing = false
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	queue_free()
