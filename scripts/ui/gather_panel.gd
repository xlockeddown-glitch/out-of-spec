class_name GatherPanel
extends Control

signal done(words: String)

var _cancel: StringName
var _cancel_args: Array = []
var _lesson: String
var _key: String
var _panel: PanelContainer
var _title: Label
var _hint: Label
var _track: Control
var _before: Control
var _modal_only := false
var _blocked: bool
var _pending: bool = false
var _waiting: bool = false
var _closed: bool = false
var _held: bool = false
var _mouse: bool = false  # a mouse press began on the track, whatever a key or pad button is doing
var _ready_gate: bool = false
var _ready_released: bool = false
var _ready_cb: Callable


func _ready() -> void:
	_before = get_viewport().gui_get_focus_owner()
	if not _modal_only:
		_blocked = RoverController.input_blocked
		RoverController.input_blocked = true
	add_to_group(QuestsUI.MODAL_GROUP)
	mouse_force_pass_scroll_events = false
	theme = PaperTheme.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	center.anchor_left = 0
	center.anchor_right = FieldPhoneHUD.left_anchor(get_viewport_rect().size)
	center.grow_vertical = GROW_DIRECTION_BEGIN
	center.offset_bottom = -116
	_panel = PanelContainer.new()
	_panel.theme_type_variation = ScopeTheme.SHELL
	_panel.custom_minimum_size.x = 620
	center.add_child(_panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override(&"separation", 10)
	_panel.add_child(stack)
	var header := HBoxContainer.new()
	stack.add_child(header)
	_title = ScopeTheme.label("Checking the rock..." if _cancel == &"mine_cancel" else "Looking closer...", ScopeTheme.CARD_INK, 24)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(_title)
	PaperTheme.head(_title, &"lens", PaperTheme.GREEN,
		PaperTheme.LOW_HEAD_STICKER if get_viewport_rect().size.y < 480 else PaperTheme.HEAD_STICKER)
	var back: Button = ScopeTheme.button("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"), 20)
	var ring: StyleBoxFlat = PaperTheme.ring()
	ring.shadow_size = 0
	ring.draw_center = false
	back.add_theme_stylebox_override(&"focus", ring)
	back.pressed.connect(close)
	header.add_child(back)
	_hint = ScopeTheme.label("", ScopeTheme.CARD_INK, 19)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_hint)
	_track = Control.new()
	_track.custom_minimum_size.y = 80
	_track.focus_mode = FOCUS_ALL
	_track.draw.connect(_draw_track)
	_track.focus_exited.connect(_track.queue_redraw)
	stack.add_child(_track)
	_track.grab_focus()
	GameState.farm_loaded.connect(close)
	CoopSession.lost.connect(close)


func _accepted(answer: Variant) -> bool:
	_waiting = false
	if _closed or not is_inside_tree():
		return false
	if not answer is Dictionary or answer.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]:
		close("No reply from the host. Check your supplies.")
		return false
	if not is_same(answer.get("ok"), true):
		close(str(answer.get("reason", "That swing is over." if _cancel == &"mine_cancel" else "That turn is over.")))
		return false
	return true


func _draw_track() -> void:
	pass


func _stop_game() -> void:
	pass


func begin_ready(title_text: String, cue_line: String, on_ready: Callable) -> void:
	_ready_gate = true
	_ready_released = not Pads.is_anything_down()
	_ready_cb = on_ready
	_title.text = title_text
	_hint.text = "%s\nReady? [%s]" % [cue_line, Controls.prompt(&"interact")]
	_panel.show()
	_track.grab_focus()
	_track.queue_redraw()


func tick_ready() -> bool:
	if not _ready_gate:
		return false
	if not _ready_released and not Pads.is_anything_down():
		_ready_released = true
	return true


func handle_ready_input(event: InputEvent) -> bool:
	if not _ready_gate:
		return false
	# CLOSE keeps its own clicks, its own releases and, while it has the focus, its own keys.
	if event.is_action_released(&"interact") or event.is_action_released(&"ui_accept") \
			or (event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		_ready_released = true
		return true
	var on_track: bool
	if event is InputEventMouseButton:
		on_track = event.button_index == MOUSE_BUTTON_LEFT and _track.get_global_rect().has_point(event.position)
	else:
		on_track = _track.has_focus() and (event.is_action_pressed(&"interact", true) or event.is_action_pressed(&"ui_accept", true))
	if not on_track:
		return true
	accept_event()
	if _ready_released and not event.is_echo():
		_ready_gate = false
		var cb: Callable = _ready_cb
		_ready_cb = Callable()
		if cb.is_valid():
			cb.call()
	return true


# Let the focused button act first, then keep its Space or A and the interact key off the farm.
func _unhandled_input(event: InputEvent) -> void:
	if not _closed and not Controls.for_notes(event) and (event.is_action(&"ui_accept") or event.is_action(&"interact")):
		accept_event()


func close(words: String = "") -> void:
	if _closed:
		return
	_closed = true
	_held = false
	_mouse = false
	_stop_game()
	hide()
	if _waiting:
		FarmCommands.cancel_wait()
	if _pending:
		FarmCommands.request(_cancel, _cancel_args)
	if not _modal_only:
		RoverController.input_blocked = _blocked
	if is_instance_valid(_before) and _before.is_visible_in_tree() and (not _modal_only or not QuestsUI.other_panel_open(get_tree())):
		_before.grab_focus()
	done.emit(words)
	queue_free()


func _exit_tree() -> void:
	if not _closed:
		close()
