class_name FarmToolbar
extends Control
## One local instrument strip. It never takes focus away from the world.
signal battery_flat

const Tool = FarmTools.Tool
const HEIGHT: float = 128.0
const WIDTH: float = 104.0
const LIFT: float = 8.0
const BANNER_PX: int = 19
## Nodes in this group (a stone throw in progress) keep the wheel and stick off the bar.
const BUSY_GROUP: StringName = &"farm_toolbar_busy"
const PICTURES: Dictionary[String, Texture2D] = {
	"probe": preload("res://assets/icons/probe.png"),
	"blocks": preload("res://assets/icons/gauge_block_set.png"),
	"biscuit_reed": preload("res://assets/icons/biscuit_reed.png"),
	"bubble_pods": preload("res://assets/icons/bubble_pods.png"),
	"lensberry": preload("res://assets/icons/lensberry.png"),
	"suncatch_squash": preload("res://assets/icons/suncatch_squash.png"),
}

var tools: FarmTools
var _slots: Array[Tool] = []
var _held: Dictionary[int, bool] = {}
var _picked: Tool = Tool.HANDS
var _crop: String
var _count: int
var _charge: int = -1
var _line: String
var _off: Dictionary[Tool, String] = {}
var _new: Array[Tool] = []
var _time: float = 0.0
var _area: Rect2
var _face := ScopeTheme.box(ScopeTheme.ENAMEL, ScopeTheme.SHADOW, 3, 10)
var _rim := ScopeTheme.box(ScopeTheme.ENAMEL_TOP, ScopeTheme.TERRA_DARK, 5, 10)
var _glass := ScopeTheme.box(ScopeTheme.GLASS_DEEP, ScopeTheme.ENAMEL_INSET, 2, 8)


func _ready() -> void:
	name = "FarmToolbar"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_PASS
	mouse_force_pass_scroll_events = false
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	GameState.farm_loaded.connect(_reset)
	_seed_stick()


func _reset() -> void:
	_seed_stick()
	tools = null
	_slots = []
	_picked = Tool.HANDS
	_crop = ""
	_count = 0
	_charge = -1
	_line = ""
	_off = {}
	_area = Rect2()
	_new.clear()
	_time = 0.0
	hide()


func free_to_use() -> bool:
	return not RoverController.input_blocked and not PlaytestNotes.is_typing() and not VerbPrompt.screen_held(get_tree()) and get_tree().get_first_node_in_group(BUSY_GROUP) == null


func _process(delta: float) -> void:
	var show_bar: bool = tools != null and free_to_use()
	# The walker may be paused for the entire life of a screen.
	if not show_bar and tools != null and CoopWalkers.rolling.has(GameState.local_player_id):
		CoopWalkers.step_off(GameState.local_player_id)
	if not visible and show_bar:
		_seed_stick()
	visible = show_bar
	if visible and _time > 0.0:
		_time = maxf(0.0, _time - delta)
		if _time == 0.0:
			_new.clear()
		if _time == 0.0 or _time + delta >= 1.8:
			queue_redraw()


func sync(driving: bool) -> void:
	tools = FarmTools.for_player(GameState.local_player_id)
	var added: Array[Tool] = tools.refresh(driving)
	if not _new.is_empty() and (not tools.slots.has(_new[0]) or tools.picked() != _picked):
		_new.clear()
		_time = 0.0
	if not added.is_empty():
		_new = added
		_time = 2.0


func present(area: Rect2, line: String, off: Dictionary[Tool, String]) -> void:
	var crop: String = tools.crop
	var count: int = FarmTools.seed_count(crop)
	var charge: int = GameState.ride_percent(GameState.local_player_id) if Tool.ELECTRIC in tools.slots else -1
	if charge == 0 and _charge > 0 and CoopWalkers.rolling.get(GameState.local_player_id) == FirstWheels.ELECTRIC:
		battery_flat.emit()
	if charge != _charge or tools.slots != _slots or tools.picked() != _picked or crop != _crop or count != _count or _line != line or _off != off:
		if tools.slots.size() != _slots.size():
			_area = Rect2()
		_slots = tools.slots
		_picked = tools.picked()
		_crop = crop
		_count = count
		_charge = charge
		_line = line
		_off = off
		queue_redraw()
	if _slots.is_empty() or _area == area or area.size.x <= 16.0:
		return
	_area = area
	size = Vector2(WIDTH * _slots.size(), HEIGHT)
	scale = Vector2.ONE * minf(1.0, (area.size.x - 16.0) / size.x)
	position = Vector2(area.get_center().x - size.x * scale.x * 0.5, area.end.y - HEIGHT * scale.y).round()


func slot_rect(index: int) -> Rect2:
	var tool: Tool = _slots[index]
	var y: float = 40.0 - (LIFT if _picked == tool else 0.0)
	if _new.has(tool) and not GameSettings.reduced_effects():
		y += 8.0 * clampf((_time - 1.8) / 0.2, 0.0, 1.0)
	return Rect2(index * WIDTH + 2.0, y, WIDTH - 4.0, 78.0)


func _slot_at(at: Vector2) -> int:
	for i: int in _slots.size():
		if slot_rect(i).has_point(at):
			return _slots[i]
	return 0


func _has_point(at: Vector2) -> bool:
	return _slot_at(at) != 0


func _get_tooltip(at: Vector2) -> String:
	var slot: int = _slot_at(at)
	if slot == Tool.SEEDS:
		var bag: String = "%s, %s prepaid" % [GameState.crop_name(_crop), SP811.integer(_count)]
		return bag + ("\n" + _off[slot] if _off.has(slot) else "")
	return _off.get(slot, "")


## The banner's box width and font size: it shrinks to stay inside the bar.
func banner_fit(line: String) -> Vector2:
	var pixels: int = BANNER_PX
	var width: float = ScopeTheme.body_font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x + 28
	while width > size.x and pixels > 11:
		pixels -= 1
		width = ScopeTheme.body_font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x + 28
	return Vector2(minf(width, size.x), pixels)


func _draw() -> void:
	var line: String = _line
	if not _new.is_empty():
		var names: PackedStringArray = []
		for tool: Tool in _new:
			names.append(FarmTools.NAMES[tool])
		line = "New tool: " + ", ".join(names)
	if line != "":
		var fit: Vector2 = banner_fit(line)
		var width: float = fit.x
		var pixels: int = int(fit.y)
		draw_style_box(_glass, Rect2((size.x - width) * 0.5, 0, width, 29))
		draw_string(ScopeTheme.body_font(), Vector2((size.x - width) * 0.5, 21), line, HORIZONTAL_ALIGNMENT_CENTER, width, pixels, ScopeTheme.INK)
	for index: int in _slots.size():
		var tool: Tool = _slots[index]
		var rect: Rect2 = slot_rect(index)
		draw_set_transform(rect.position)
		draw_style_box(_rim if tool == _picked else _face, Rect2(Vector2.ZERO, rect.size))
		var ink: Color = ScopeTheme.CARD_INK_MUTED if _off.has(tool) else ScopeTheme.CARD_INK
		draw_string(ScopeTheme.display_font(), Vector2(10, 29), str(tool), HORIZONTAL_ALIGNMENT_LEFT, -1, 25, ink)
		_picture(tool)
		if _off.has(tool):
			draw_line(Vector2(70, 11), Vector2(32, 47), ScopeTheme.ENAMEL_TOP, 5, true)
			draw_line(Vector2(70, 11), Vector2(32, 47), ScopeTheme.CARD_INK_MUTED, 3, true)
		var title: String = FarmTools.NAMES[tool]
		if tool == Tool.SEEDS:
			title += " " + SP811.integer(_count)
		draw_string(ScopeTheme.body_font(), Vector2(0, 67), title, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 18, ink)
	draw_set_transform(Vector2.ZERO)


func _picture(tool: Tool) -> void:
	var icon: String = "probe" if tool == Tool.PROBE else _crop if tool == Tool.SEEDS else "blocks"
	var box := Rect2(28, 7, 44, 44)
	if tool in [Tool.CHECK, Tool.STACK, Tool.PROBE, Tool.SEEDS] and PICTURES.has(icon):
		draw_texture_rect(PICTURES[icon], box, false)
		if tool == Tool.CHECK:
			draw_polyline(PackedVector2Array([Vector2(67, 38), Vector2(73, 44), Vector2(84, 29)]), ScopeTheme.TERRA_DARK, 4, true)
		return
	draw_style_box(_glass, box)
	match tool:
		Tool.BOARD, Tool.SCOOTER, Tool.ELECTRIC:
			var y: float = 25 if tool == Tool.BOARD else 35
			draw_polyline(PackedVector2Array([Vector2(32, y - 4), Vector2(37, y), Vector2(63, y), Vector2(68, y - 4)]), ScopeTheme.TERRA, 5, true)
			for x: int in [38, 62]:
				draw_circle(Vector2(x, y + 6), 4, ScopeTheme.ENAMEL_TOP)
			if tool == Tool.ELECTRIC:
				draw_rect(Rect2(33, 19, 19, 11), ScopeTheme.ENAMEL_TOP, false, 2)
				draw_rect(Rect2(52, 22, 3, 5), ScopeTheme.ENAMEL_TOP)
				if _charge > 0:
					draw_rect(Rect2(35, 21, 15 * _charge / 100.0, 7), ScopeTheme.AMBER if _charge <= 20 else ScopeTheme.TEAL)
			if tool != Tool.BOARD:
				draw_line(Vector2(63, y), Vector2(58, 14), ScopeTheme.ENAMEL_TOP, 4, true)
				draw_line(Vector2(51, 14), Vector2(65, 14), ScopeTheme.GOLD, 4)
		Tool.HANDS:
			# A work glove with a cuff and a bent thumb.
			for i: int in 4:
				draw_line(Vector2(43 + 6 * i, 29), Vector2(43 + 6 * i, 13 + absi(1 - i) * 3), ScopeTheme.ENAMEL_TOP, 5)
			draw_line(Vector2(44, 35), Vector2(35, 24), ScopeTheme.ENAMEL_TOP, 6, true)
			draw_rect(Rect2(41, 27, 22, 12), ScopeTheme.ENAMEL_TOP)
			draw_rect(Rect2(42, 39, 20, 6), ScopeTheme.TERRA)
		Tool.SURVEY:
			draw_circle(Vector2(50, 29), 15, ScopeTheme.ENAMEL_TOP, false, 2, true)
			draw_colored_polygon(PackedVector2Array([Vector2(39, 40), Vector2(46, 24), Vector2(55, 33)]), ScopeTheme.ENAMEL)
			draw_colored_polygon(PackedVector2Array([Vector2(62, 16), Vector2(46, 24), Vector2(55, 33)]), ScopeTheme.TERRA)
		Tool.SEEDS:
			# Dust turnip has no inventory picture.
			draw_line(Vector2(50, 25), Vector2(59, 14), ScopeTheme.GOLD, 5, true)
			draw_line(Vector2(50, 25), Vector2(43, 15), ScopeTheme.GOLD, 5, true)
			draw_circle(Vector2(50, 31), 10, ScopeTheme.ENAMEL_TOP)
			draw_line(Vector2(50, 40), Vector2(47, 45), ScopeTheme.ENAMEL_TOP, 3, true)


## A stick already held when a panel closes must come back to rest.
func _seed_stick() -> void:
	_held.clear()
	for device: int in Pads.connected():
		if absf(Pads.axis_value(device, JOY_AXIS_RIGHT_X)) >= 0.3:
			_held[device] = true


func switch(event: InputEvent, area: Rect2, in_bay: bool) -> bool:
	if not Pads.passes(event):
		return false
	var motion := event as InputEventJoypadMotion
	if motion != null and motion.axis == JOY_AXIS_RIGHT_X:
		if absf(motion.axis_value) < 0.3:
			_held.erase(motion.device)
		elif absf(motion.axis_value) >= 0.7 and not _held.has(motion.device):
			_held[motion.device] = true
			if tools != null and free_to_use():
				tools.step(signi(roundi(motion.axis_value)))
				return true
		return false
	if tools == null or not event.is_pressed() or event.is_echo() or not free_to_use():
		return false
	var key := event as InputEventKey
	if key != null and not in_bay and not key.is_command_or_control_pressed() and not key.alt_pressed:
		var code: int = key.physical_keycode if key.physical_keycode != 0 else key.keycode
		if code >= KEY_1 and code <= KEY_9 and not KeyBindings.is_changed(KeyBindings.Kind.KEY, ActionsMenuUI.BUY_ACTIONS[code - KEY_1]):
			return tools.pick(code - KEY_0)
	var click := event as InputEventMouseButton
	if click != null and area.has_point(click.position):
		if click.button_index == MOUSE_BUTTON_LEFT:
			var at: Vector2 = get_global_transform().affine_inverse() * click.position
			return tools.pick(_slot_at(at))
		elif click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			tools.step(1 if click.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			return true
	return false
