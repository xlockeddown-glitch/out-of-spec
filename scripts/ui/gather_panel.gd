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
var _blocked: bool
var _pending: bool = false
var _waiting: bool = false
var _closed: bool = false
var _held: bool = false
var _mouse: bool = false  # a mouse press began on the track, whatever a key or pad button is doing


func _ready() -> void:
	_before = get_viewport().gui_get_focus_owner()
	_blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	add_to_group(QuestsUI.MODAL_GROUP)
	mouse_force_pass_scroll_events = false
	theme = ScopeTheme.theme()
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
	var back: Button = ScopeTheme.button("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"), 20)
	var ring: StyleBoxFlat = ScopeTheme.focus_box()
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
	RoverController.input_blocked = _blocked
	if is_instance_valid(_before) and _before.is_visible_in_tree():
		_before.grab_focus()
	done.emit(words)
	queue_free()


func _exit_tree() -> void:
	if not _closed:
		close()
