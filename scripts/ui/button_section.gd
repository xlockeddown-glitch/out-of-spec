extends Control
## Beside Nettie's words (slice 1133): the line with its joints, in the order of the numbers, where the
## ones known to be good are green and the ones it can still be are gold. Below it are the tests left in
## the lamp. Once everything is quiet, it shows how halving took 16 joints down to one.
const ROOM := Vector2(252, 188)
const ACROSS: int = 4
const GOOD := HelperLine.MINT

enum {GOOD_ONE, MAYBE, PAST, MENDED}


func _ready() -> void:
	custom_minimum_size = ROOM
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mouse_filter = MOUSE_FILTER_IGNORE
	GameState.side_changed.connect(queue_redraw)


## What every joint looks like now, and how many tests are left.
static func shown(farm: Node) -> Dictionary:
	var now: Array[int] = ButtonQuest.known(farm)
	var mended: bool = ButtonQuest.row_of(farm).stage in ["home", "chosen"]
	var looks: Array[int] = []
	for joint: int in range(1, ButtonQuest.joints() + 1):
		if mended:
			looks.append(MENDED if joint == ButtonQuest.crossed(farm) else GOOD_ONE)
		else:
			looks.append(GOOD_ONE if joint < now[0] else MAYBE if joint <= now[1] else PAST)
	return {"joints": looks, "lamp": ButtonQuest.lamp_at(farm),
		"left": ButtonQuest.left(farm) if ButtonQuest.row_of(farm).stage == "walk" and not ButtonQuest.is_charging(farm) else 0}


## The joints left before each test, from all of them down to one.
static func halves() -> Array[int]:
	var out: Array[int] = [ButtonQuest.joints()]
	while out[-1] > 1:
		out.append(ceili(out[-1] / 2.0))
	return out


func _draw() -> void:
	draw_set_transform(Vector2((size.x - ROOM.x) * 0.5, 0))
	if ButtonQuest.row_of(GameState).stage == "count":
		_draw_halves()
	else:
		_draw_line_up(shown(GameState))


func _panel(rect: Rect2, tint: Color, edge: Color, wide: int = 2, corner: int = 9) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = tint
	box.set_corner_radius_all(corner)
	box.border_color = edge
	box.set_border_width_all(wide)
	draw_style_box(box, rect)


func _write(at: Vector2, words: String, tint: Color, font_size: int, width: float = 80) -> void:
	draw_string(get_theme_default_font(), at - Vector2(width * 0.5, 0), words, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, tint)


## The middle of a joint: four rows, back and forth, as one wire.
func _middle(joint: int) -> Vector2:
	@warning_ignore("integer_division")
	var row: int = (joint - 1) / ACROSS
	var column: int = (joint - 1) % ACROSS
	return Vector2(36 + (ACROSS - 1 - column if row % 2 else column) * 60, 20 + row * 37)


func _draw_line_up(view: Dictionary) -> void:
	var wire := PackedVector2Array()
	for joint: int in range(1, view.joints.size() + 1):
		wire.append(_middle(joint))
	draw_polyline(wire, TryoutCornerProps.TEAL_DARK, 7, true)
	draw_polyline(wire, TryoutCornerProps.CORAL, 3, true)
	for joint: int in range(1, view.joints.size() + 1):
		var at: Vector2 = _middle(joint)
		var look: int = view.joints[joint - 1]
		var tint: Color = [GOOD, TryoutCornerProps.GOLD, ScopeTheme.GLASS_DEEP, TryoutCornerProps.GOLD][look]
		var lit: bool = joint == view.lamp
		_panel(Rect2(at - Vector2(20, 14), Vector2(40, 28)), tint, TryoutCornerProps.CREAM if not lit else Color.WHITE, 4 if lit else 2)
		_write(at + Vector2(0, 7), SP811.integer(joint), ScopeTheme.INK_MUTED if look == PAST else TryoutCornerProps.INK, 19, 40)
		if look == GOOD_ONE:
			var tick: PackedVector2Array = [at + Vector2(10, -13), at + Vector2(14, -8), at + Vector2(22, -18)]
			draw_polyline(tick, TryoutCornerProps.TEAL_DARK, 7, true)
			draw_polyline(tick, Color.WHITE, 3, true)
	for test: int in view.left:
		_lamp(Vector2(ROOM.x * 0.5 + (test - (view.left - 1) * 0.5) * 32, 169))


func _lamp(at: Vector2) -> void:
	for i: int in 8:
		var way := Vector2.from_angle(i * TAU / 8)
		draw_line(at + way * 11, at + way * 15, HelperLine.SUN, 2, true)
	draw_circle(at, 9, HelperLine.SUN, true, -1, true)
	_panel(Rect2(at + Vector2(-5, 7), Vector2(10, 8)), TryoutCornerProps.INK, TryoutCornerProps.GOLD, 1, 2)


## One row for each test: the joints that were left, and what the test took away from them.
func _draw_halves() -> void:
	var rows: Array[int] = halves()
	var wide: float = (ROOM.x - 44) / rows[0]
	for row: int in rows.size():
		var y: float = 6 + row * 36
		_write(Vector2(18, y + 21), SP811.integer(rows[row]), TryoutCornerProps.CREAM, 20, 40)
		for joint: int in rows[row]:
			var goes: bool = row < rows.size() - 1 and joint >= rows[row + 1]
			_panel(Rect2(40 + joint * wide, y, wide - 2, 26), Color(TryoutCornerProps.TEAL, 0.4) if goes else TryoutCornerProps.GOLD, TryoutCornerProps.CREAM, 1, 4)
