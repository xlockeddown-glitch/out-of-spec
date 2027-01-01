extends Control
## Beside the words (slice 1132): one side of the big washer, which the player covers with
## sides of the little one, and later the little washers stacked inside it. What is laid here is only this
## player's until the side is covered; then the page tells the farm.
const ROOM := Vector2(244, 196)
## The big side, and the corner it starts at.
const SIDE := Rect2(2, 2, 240, 192)

var page: SideCardUI
var laid: Array[bool] = []
## While a finger or the mouse is down, whether it lays or takes away.
var _laying: Variant = null


func _ready() -> void:
	custom_minimum_size = ROOM
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	laid.resize(WasherQuest.tiles())
	gui_input.connect(_on_side)
	GameState.side_changed.connect(_look)
	_look()


func _stage() -> String:
	return WasherQuest.row_of(GameState).stage


func _look() -> void:
	mouse_filter = MOUSE_FILTER_STOP if _stage() == "tiles" else MOUSE_FILTER_IGNORE
	queue_redraw()


static func across() -> int:
	return int(WasherQuest.tune().times)


## The square at `at`, or -1.
func square_at(at: Vector2) -> int:
	var spot: Vector2 = (at - SIDE.position) / (SIDE.size / across())
	if spot.x < 0 or spot.y < 0 or spot.x >= across() or spot.y >= across():
		return -1
	return int(spot.y) * across() + int(spot.x)


func middle_of(square: int) -> Vector2:
	@warning_ignore("integer_division")
	return SIDE.position + SIDE.size / across() * Vector2(square % across() + 0.5, square / across() + 0.5)


## The next four, from the bottom up, for the key under the words.
func lay_row() -> void:
	var left: int = across()
	for row: int in range(across() - 1, -1, -1):
		for column: int in across():
			if left > 0 and not laid[row * across() + column]:
				laid[row * across() + column] = true
				left -= 1
	_changed()


func _on_side(event: InputEvent) -> void:
	if _stage() != "tiles":
		return
	var press := event as InputEventMouseButton
	var square: int = square_at(event.position) if event is InputEventMouse else -1
	if press != null and press.button_index == MOUSE_BUTTON_LEFT:
		_laying = not laid[square] if press.pressed and square >= 0 else null
		accept_event()
	elif not event is InputEventMouseMotion:
		return
	if _laying != null and square >= 0 and laid[square] != _laying:
		laid[square] = _laying
		_changed()


func _changed() -> void:
	queue_redraw()
	if not laid.has(false):
		_laying = null
		page._send(&"side_answer", -float(laid.size()))


# --- Drawing ----------------------------------------------------------------------

func _panel(rect: Rect2, tint: Color, edge: Color, wide: int = 2, corner: int = 8) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = tint
	box.set_corner_radius_all(corner)
	box.border_color = edge
	box.set_border_width_all(wide)
	draw_style_box(box, rect)


func _write(at: Vector2, words: String, tint: Color, font_size: int, width: float = 80) -> void:
	draw_string(get_theme_default_font(), at - Vector2(width * 0.5, 0), words, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, tint)


func _draw() -> void:
	match _stage():
		"tiles":
			_draw_side(laid)
		"soap":
			var all: Array[bool] = []
			all.resize(WasherQuest.tiles())
			all.fill(true)
			_draw_side(all)
		"water":
			_draw_stack()
		"", "plug":
			_draw_washer(true)
		_:
			_draw_washer(false)


func _draw_side(filled: Array[bool]) -> void:
	_panel(SIDE, BootWasher.TEAL_DARK, TryoutCornerProps.GOLD, 3, 12)
	var cell: Vector2 = SIDE.size / across()
	var count: int = 0
	for square: int in filled.size():
		var at: Vector2 = middle_of(square)
		var rect := Rect2(at - cell * 0.5 + Vector2(3, 3), cell - Vector2(6, 6))
		if not filled[square]:
			for corner: int in 4:
				var a: Vector2 = [rect.position, rect.position + Vector2(rect.size.x, 0), rect.end, rect.position + Vector2(0, rect.size.y)][corner]
				var b: Vector2 = [rect.position + Vector2(rect.size.x, 0), rect.end, rect.position + Vector2(0, rect.size.y), rect.position][corner]
				draw_dashed_line(a, b, Color(TryoutCornerProps.CREAM, 0.45), 1.5, 5)
			continue
		count += 1
		_panel(rect, TryoutCornerProps.CORAL if (square + int(at.y / cell.y)) % 2 else TryoutCornerProps.CORAL.lightened(0.14), TryoutCornerProps.CREAM, 2, 9)
		# The little washer's own round door.
		draw_circle(at, 13, TryoutCornerProps.CREAM, true, -1, true)
		draw_circle(at, 9, BootWasher.GLASS, true, -1, true)
		_write(at + Vector2(0, 6), SP811.integer(count), TryoutCornerProps.INK, 15)


## The inside of the big washer: layers of little ones, with every second layer lighter.
func _draw_stack() -> void:
	var n: int = across()
	var half := Vector2(25, 11.5)
	var up: float = 24.0
	var top := Vector2(ROOM.x * 0.5, 8)
	for layer: int in n:
		var tint: Color = TryoutCornerProps.CORAL if layer % 2 else TryoutCornerProps.TEAL
		for side: int in 2:
			var along: Vector2 = half if side == 0 else Vector2(-half.x, half.y)
			var start: Vector2 = top + (Vector2(-half.x, half.y) if side == 0 else half) * n + Vector2(0, layer * up)
			for i: int in n:
				var a: Vector2 = start + along * i
				var face := PackedVector2Array([a, a + along, a + along + Vector2(0, up), a + Vector2(0, up)])
				draw_colored_polygon(face, tint.darkened(0.12 if side == 0 else 0.3))
				face.append(a)
				draw_polyline(face, TryoutCornerProps.CREAM, 1.5, true)
	for i: int in n:
		for j: int in n:
			var a: Vector2 = top + half * i + Vector2(-half.x, half.y) * j
			var face := PackedVector2Array([a, a + half, a + Vector2(0, half.y * 2), a + Vector2(-half.x, half.y)])
			draw_colored_polygon(face, TryoutCornerProps.TEAL.lightened(0.25))
			face.append(a)
			draw_polyline(face, TryoutCornerProps.CREAM, 1.5, true)


## The big washer with the little one beside it, and the foam while there is any.
func _draw_washer(foamy: bool) -> void:
	_panel(Rect2(14, 20, 150, 150), TryoutCornerProps.TEAL, TryoutCornerProps.GOLD, 3, 22)
	_panel(Rect2(24, 30, 130, 22), TryoutCornerProps.CREAM, TryoutCornerProps.CREAM, 1, 9)
	draw_circle(Vector2(89, 110), 46, TryoutCornerProps.GOLD, true, -1, true)
	draw_circle(Vector2(89, 110), 39, BootWasher.GLASS, true, -1, true)
	for i: int in 3:
		draw_circle(Vector2(42 + i * 18, 41), 5.5, [TryoutCornerProps.CORAL, TryoutCornerProps.GOLD, TryoutCornerProps.TEAL_DARK][i], true, -1, true)
	_panel(Rect2(186, 132, 38, 38), TryoutCornerProps.CORAL, TryoutCornerProps.GOLD, 2, 8)
	draw_circle(Vector2(205, 154), 11, TryoutCornerProps.CREAM, true, -1, true)
	draw_circle(Vector2(205, 154), 8, BootWasher.GLASS, true, -1, true)
	if not foamy:
		# A clean pair of boots behind the glass.
		for side: float in [-1.0, 1.0]:
			var at := Vector2(89 + side * 16, 112)
			_panel(Rect2(at + Vector2(-8, -22), Vector2(15, 34)), TryoutCornerProps.CORAL, TryoutCornerProps.CREAM, 1, 5)
			_panel(Rect2(at + Vector2(-8 if side > 0 else -15, 4), Vector2(23, 13)), TryoutCornerProps.CORAL, TryoutCornerProps.CREAM, 1, 6)
		return
	for blob: Array in [[20, 172, 20], [52, 166, 24], [92, 172, 27], [128, 164, 23], [160, 174, 21], [196, 176, 18], [228, 180, 14], [74, 140, 18], [108, 136, 15], [70, 184, 16], [144, 186, 14]]:
		var at := Vector2(blob[0], blob[1])
		draw_circle(at, blob[2], BootWasher.FOAM_SHADE, true, -1, true)
		draw_circle(at - Vector2(2, 3), blob[2] - 3.0, BootWasher.FOAM, true, -1, true)
		draw_circle(at - Vector2(blob[2] * 0.35, blob[2] * 0.4), blob[2] * 0.16, Color.WHITE, true, -1, true)
