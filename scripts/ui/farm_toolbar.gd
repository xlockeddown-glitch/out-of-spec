class_name FarmToolbar
extends Control
## One local instrument strip. It never takes focus away from the world.
signal battery_flat
## It took another row or gave one up, so what stands above it has to move.
signal rows_changed

const Tool = FarmTools.Tool
const HEIGHT: float = 128.0
const WIDTH: float = 104.0
const LIFT: float = 8.0
## How far down the next row of a bar in rows starts.
const ROW: float = 90.0
const NAME_PX: int = 18
const BANNER_PX: int = 19
## Nodes in this group (a stone throw in progress) keep the wheel and stick off the bar.
const BUSY_GROUP: StringName = &"farm_toolbar_busy"
const HOP: float = 0.28
const WIGGLE: float = 0.24
const PRESS: float = 0.14
## Inside its tile, from the tile's corner.
const TAB := Rect2(32, 70, 36, 17)
const PICTURES: Dictionary[Tool, Texture2D] = {
	Tool.SHOVEL: preload("res://assets/ui/toolbar/shovel.png"),
	Tool.TRAIL: preload("res://assets/ui/toolbar/trail.png"),
	Tool.ATV: preload("res://assets/ui/toolbar/atv.png"),
	Tool.MOTORCYCLE: preload("res://assets/ui/toolbar/sidecar.png"),
	Tool.MINE_CART: MineCart.ICON,
	Tool.HANDS: preload("res://assets/ui/toolbar/hands.png"),
	Tool.PROBE: preload("res://assets/ui/toolbar/probe.png"),
	Tool.CHECK: preload("res://assets/ui/toolbar/check.png"),
	Tool.STACK: preload("res://assets/ui/toolbar/stack.png"),
	Tool.SURVEY: preload("res://assets/ui/toolbar/survey.png"),
	Tool.BOARD: preload("res://assets/ui/toolbar/board.png"),
	Tool.SCOOTER: preload("res://assets/ui/toolbar/scooter.png"),
	Tool.ELECTRIC: preload("res://assets/ui/toolbar/electric.png"),
}
const PACKETS: Dictionary[String, Texture2D] = {
	"biscuit_reed": preload("res://assets/ui/toolbar/biscuit_reed.png"),
	"dust_turnip": preload("res://assets/ui/toolbar/dust_turnip.png"),
	"bubble_pods": preload("res://assets/ui/toolbar/bubble_pods.png"),
	"suncatch_squash": preload("res://assets/ui/toolbar/suncatch_squash.png"),
	"lensberry": preload("res://assets/ui/toolbar/lensberry.png"),
}

## How many rows the bar on screen has. Signs stand above all of them.
static var _rows: int = 1

var tools: FarmTools
var _slots: Array[Tool] = []
var _columns: int = 0  # 0 is one long row
var _held: Dictionary[int, bool] = {}
var _picked: Tool = Tool.HANDS
var _crop: String
var _count: int
var _charges: Dictionary[Tool, int] = {}
var _charge: int:
	get: return _charges.get(Tool.ELECTRIC, -1)
var _line: String
var _off: Dictionary[Tool, String] = {}
var _new: Array[Tool] = []
var _time: float = 0.0
var _hop: float = 0.0
var _press: float = 0.0
var _wiggle: float = 0.0
var _larger: float = 1.0
var _area: Rect2
var _base := ScopeTheme.box(ScopeTheme.ENAMEL_LIP, ScopeTheme.CARD_INK_MUTED, 2, 20)
var _face := ScopeTheme.box(ScopeTheme.ENAMEL_TOP, ScopeTheme.INK, 2, 18)
var _rim := ScopeTheme.box(ScopeTheme.ENAMEL_TOP, ScopeTheme.TERRA_DARK, 4, 20)
var _well := ScopeTheme.box(ScopeTheme.ENAMEL, ScopeTheme.ENAMEL_INSET, 1, 23)
var _empty_count := ScopeTheme.box(ScopeTheme.CARD_INK_MUTED, ScopeTheme.CARD_INK_MUTED, 0, 9)
var _tab := ScopeTheme.box(ScopeTheme.TERRA_DARK, ScopeTheme.TERRA_DARK, 0, 8)
var _glass := ScopeTheme.box(ScopeTheme.GLASS_DEEP, ScopeTheme.ENAMEL_INSET, 2, 8)


func _ready() -> void:
	name = "FarmToolbar"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_PASS
	mouse_force_pass_scroll_events = false
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	GameState.farm_loaded.connect(_reset)
	GameSettings.bus().keys_changed.connect(queue_redraw)
	_seed_stick()


func _exit_tree() -> void:
	_rows = 1


func _reset() -> void:
	_seed_stick()
	tools = null
	_slots = []
	_columns = 0
	_rows = 1
	_picked = Tool.HANDS
	_crop = ""
	_count = 0
	_charges.clear()
	_line = ""
	_off = {}
	_area = Rect2()
	_new.clear()
	_time = 0.0
	_hop = 0.0
	_press = 0.0
	_wiggle = 0.0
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
	if not visible:
		_hop = 0.0
		_press = 0.0
		# A new tool still wiggles once the screen it was bought on has closed.
		if _wiggle > 0.0 and GameSettings.reduced_effects():
			_wiggle = 0.0
		return
	if _hop > 0.0 or _press > 0.0 or _wiggle > 0.0:
		var step: float = INF if GameSettings.reduced_effects() else delta
		_hop = maxf(0, _hop - step)
		_press = maxf(0, _press - step)
		_wiggle = maxf(0, _wiggle - step)
		queue_redraw()
	if _time > 0.0:
		_time = maxf(0.0, _time - delta)
		if _time == 0.0:
			_new.clear()
			queue_redraw()


func sync(driving: bool) -> void:
	tools = FarmTools.for_player(GameState.local_player_id)
	var added: Array[Tool] = tools.refresh(driving)
	if not _new.is_empty() and (not tools.slots.has(_new[0]) or tools.picked() != _picked):
		_new.clear()
		_time = 0.0
		_wiggle = 0.0
	if not added.is_empty():
		_new = added
		_time = 2.0
		_wiggle = 0.0 if GameSettings.reduced_effects() else WIGGLE


func present(area: Rect2, line: String, off: Dictionary[Tool, String]) -> void:
	var crop: String = tools.crop
	var count: int = FarmTools.seed_count(crop)
	var larger: float = PhoneZoom.words_scale(NAME_PX)
	if larger != _larger:
		_larger = larger
		# So much larger, it would stand over the signs behind it.
		if larger > 1.0:
			add_to_group(ZoomLabel.COVER)
		elif is_in_group(ZoomLabel.COVER):
			remove_from_group(ZoomLabel.COVER)
		_area = Rect2()
	var changed: bool = false
	for tool: Tool in FarmTools.RIDES:
		var kind: String = FarmTools.RIDES[tool]
		if not FirstWheels.powered(kind):
			continue
		var charge: int = GameState.ride_percent(GameState.local_player_id, kind) if tool in tools.slots else -1
		if charge == 0 and _charges.get(tool, -1) > 0 and CoopWalkers.rolling.get(GameState.local_player_id) == kind:
			battery_flat.emit()
		if _charges.get(tool) != charge:
			_charges[tool] = charge
			changed = true
	if changed or tools.slots != _slots or tools.picked() != _picked or crop != _crop or count != _count or _line != line or _off != off:
		if tools.slots.size() != _slots.size():
			_area = Rect2()
		# A bar just made shows the remembered tool at rest.
		if _picked != tools.picked() and not _slots.is_empty():
			_hop = 0.0 if GameSettings.reduced_effects() else HOP
		_slots = tools.slots
		_picked = tools.picked()
		_crop = crop
		_count = count
		_line = line
		_off = off
		queue_redraw()
	if _slots.is_empty() or _area == area or area.size.x <= 16.0:
		return
	_area = area
	# Beside an open phone on a small screen one row would shrink under a finger, so it takes more rows.
	var across: int = _slots.size()
	if _larger > 1.0:
		var tile: float = WIDTH * PhoneZoom.KEY / (slot_rect(0).size.y * PhoneZoom.pixels())
		across = clampi(floori((area.size.x - 16.0) / tile), 1, across)
	var rows: int = ceili(_slots.size() / float(across))
	_columns = ceili(_slots.size() / float(rows))
	var taller: bool = rows != _rows
	_rows = rows
	size = Vector2(WIDTH * _columns, HEIGHT + ROW * (_rows - 1))
	scale = Vector2.ONE * minf(_larger, (area.size.x - 16.0) / size.x)
	# Rounding down keeps the strip's last pixel row inside the area.
	position = Vector2(area.get_center().x - size.x * scale.x * 0.5, area.end.y - size.y * scale.y).floor()
	if taller:
		rows_changed.emit()


## How high the bar stands. It is larger on a small screen, so a finger finds its tool.
static func height() -> float:
	return (HEIGHT + ROW * (_rows - 1)) * PhoneZoom.words_scale(NAME_PX)


func slot_rect(index: int) -> Rect2:
	var tool: Tool = _slots[index]
	var y: float = 40.0 - (LIFT if _picked == tool else 0.0)
	var across: int = _columns if _columns > 0 else _slots.size()
	return Rect2(index % across * WIDTH + 2.0, y + floorf(index / float(across)) * ROW, WIDTH - 4.0, 78.0)


## The tab under the picked tool, part of its target.
func _tab_rect(index: int) -> Rect2:
	return Rect2(slot_rect(index).position + TAB.position, TAB.size) if _slots[index] == _picked else Rect2()


## Draw the spring separately so clicks and tooltips keep the settled target.
func _offset(tool: Tool) -> float:
	if GameSettings.reduced_effects():
		return 0.0
	var y: float = 8.0 * _wiggle / WIGGLE if _new.has(tool) else 0.0
	if tool == _picked:
		var t: float = 1.0 - _hop / HOP
		y += 6.0 * cos(TAU * 1.35 * t) * (1.0 - t) ** 3
		y += 3.0 * sin(PI * _press / PRESS)
	return y


func _angle(tool: Tool) -> float:
	if not _new.has(tool) or GameSettings.reduced_effects():
		return 0.0
	var left: float = _wiggle / WIGGLE
	return 0.25 * left * sin(TAU * left)


func _slot_at(at: Vector2) -> int:
	for i: int in _slots.size():
		if slot_rect(i).has_point(at) or _tab_rect(i).has_point(at):
			return _slots[i]
	return 0


func _has_point(at: Vector2) -> bool:
	return _slot_at(at) != 0


func _get_tooltip(at: Vector2) -> String:
	var slot: int = _slot_at(at)
	if slot == Tool.SEEDS:
		var bag: String = "%s. %s" % [GameState.crop_name(_crop), FarmTools.seed_price_line(_crop)]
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
		var origin: Vector2 = slot_rect(index).position + Vector2.DOWN * roundf(_offset(tool))
		draw_set_transform(origin)
		var face: Rect2 = _face_rect(tool)
		draw_style_box(_base, face.grow_individual(1, 1, 1, 4))
		if tool == _picked:
			draw_style_box(_tab, TAB)
			draw_circle(Vector2(50, 81), 3, ScopeTheme.ENAMEL_TOP)
		draw_style_box(_rim if tool == _picked else _face, face)
		draw_style_box(_well, Rect2(25, 5, 50, 46))
		var ink: Color = ScopeTheme.CARD_INK_MUTED if _off.has(tool) else ScopeTheme.CARD_INK
		if tool != Tool.SHOVEL:
			draw_string(ScopeTheme.display_font(), Vector2(10, 31), _slot_number(tool), HORIZONTAL_ALIGNMENT_LEFT, -1, 19 if tool == Tool.TRAIL else 25, ink)
		draw_set_transform(origin + Vector2(50, 28), _angle(tool))
		draw_texture_rect(_picture(tool), Rect2(-22, -22, 44, 44), false)
		draw_set_transform(origin)
		_badges(tool)
		var title: String = FarmTools.NAMES[tool]
		var count: Rect2 = _count_badge(tool)
		if count.has_area():
			draw_style_box(_empty_count, count)
			draw_string(ScopeTheme.body_font(), Vector2(count.position.x, 66), "0", HORIZONTAL_ALIGNMENT_CENTER, count.size.x, 17 if _larger == 1.0 else NAME_PX, ScopeTheme.INK)
			draw_string(ScopeTheme.body_font(), Vector2(0, 66), title, HORIZONTAL_ALIGNMENT_CENTER, 76, NAME_PX, ink)
		else:
			if tool == Tool.SEEDS:
				title += " " + SP811.integer(_count)
			draw_string(ScopeTheme.body_font(), Vector2(0, 66), title, HORIZONTAL_ALIGNMENT_CENTER, 100, NAME_PX, ink)
	draw_set_transform(Vector2.ZERO)


func _face_rect(tool: Tool) -> Rect2:
	return Rect2(-1, 0, 102, 77) if tool == _picked else Rect2(1, 0, 98, 74)


func _picture(tool: Tool) -> Texture2D:
	return PACKETS[_crop] if tool == Tool.SEEDS else PICTURES[tool]


func _count_badge(tool: Tool) -> Rect2:
	return Rect2(67, 51, 21, 18) if tool == Tool.SEEDS and _count == 0 else Rect2()


func _stop_badge(tool: Tool) -> Rect2:
	return Rect2(70, 27, 22, 22) if _off.has(tool) else Rect2()


func _low_battery(tool: Tool) -> bool:
	return _charges.has(tool) and _charges[tool] <= 20


func _badges(tool: Tool) -> void:
	var stop: Rect2 = _stop_badge(tool)
	if stop.has_area():
		var at: Vector2 = stop.get_center()
		draw_circle(at, stop.size.x * 0.5, ScopeTheme.ENAMEL_TOP, true, -1, true)
		draw_circle(at, 9, ScopeTheme.CARD_INK_MUTED, true, -1, true)
		draw_line(at - Vector2(5, 0), at + Vector2(5, 0), ScopeTheme.INK, 3)
	if _charges.has(tool):
		var charge: int = _charges[tool]
		draw_rect(Rect2(9, 37, 18, 12), ScopeTheme.GLASS_DEEP)
		draw_rect(Rect2(27, 40, 2, 6), ScopeTheme.GLASS_DEEP)
		if charge > 0:
			draw_rect(Rect2(11, 39, ceilf(14 * charge / 100.0), 8), ScopeTheme.AMBER if charge <= 20 else ScopeTheme.TEAL)
		if _low_battery(tool):
			draw_string(ScopeTheme.display_font(), Vector2(77, 28), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, ScopeTheme.CARD_ALERT)


## A stick already held when a panel closes must come back to rest.
func _seed_stick() -> void:
	_held.clear()
	for device: int in Pads.connected():
		if absf(Pads.axis_value(device, JOY_AXIS_RIGHT_X)) >= 0.3:
			_held[device] = true


static func _has_digit(digit: int) -> bool:
	return not KeyBindings.is_changed(KeyBindings.Kind.KEY, ActionsMenuUI.BUY_ACTIONS[digit - 1])


static func _key_free(code: Key) -> bool:
	for action: StringName in KeyBindings.game_actions():
		if KeyBindings.code_of(KeyBindings.current(KeyBindings.Kind.KEY, action)) == code:
			return false
	return true


static func _zero_free() -> bool:
	return _key_free(KEY_0)


static func ride_hint() -> String:
	return "Wheel or click\nTrail board: 0" if _zero_free() else "Wheel or click"


static func _slot_number(tool: Tool) -> String:
	if tool == Tool.MINE_CART and MineCart.here(CoopWalkers, GameState.local_player_id):
		return "2" if _has_digit(2) else ""
	if tool == Tool.TRAIL:
		return "10"
	if tool > 9:
		return ""
	return str(tool) if _has_digit(tool) else ""


static func pick_hint(first: int, last: int, joiner: String = " / ") -> String:
	var digits: PackedStringArray = []
	for digit: int in range(first, last + 1):
		if _has_digit(digit):
			digits.append(str(digit))
	if digits.is_empty():
		return "wheel"
	var numbers: String = " ".join(digits)
	if digits.size() == last - first + 1:
		numbers = "%d to %d" % [first, last]
	return numbers + joiner + "wheel"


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
		if code == KEY_0:
			return _zero_free() and tools.pick(Tool.TRAIL)
		if code >= KEY_1 and code <= KEY_9 and _has_digit(code - KEY_0):
			if code == KEY_2 and Tool.MINE_CART in tools.slots and MineCart.here(CoopWalkers, GameState.local_player_id):
				return tools.pick(Tool.MINE_CART)
			return tools.pick(code - KEY_0)
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and area.has_point(event.position):
		if event is InputEventScreenTouch or event.button_index == MOUSE_BUTTON_LEFT:
			var at: Vector2 = get_global_transform().affine_inverse() * event.position
			if not tools.pick(_slot_at(at)):
				return false
			_press = 0.0 if GameSettings.reduced_effects() else PRESS
			return true
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			tools.step(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			return true
	return false
