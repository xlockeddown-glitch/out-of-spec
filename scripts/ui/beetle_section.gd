extends Control
## Beside Nettie's words (slice 1130): the crate with the beetles on their backs, so the blue dots show,
## and later the rack with a hook for each.
const ROOM := Vector2(228, 176)
const ACROSS: int = 5
const HOOKS_ACROSS: int = 8

func _ready() -> void:
	custom_minimum_size = ROOM
	mouse_filter = MOUSE_FILTER_IGNORE
	GameState.side_changed.connect(queue_redraw)


## What is drawn now: how many places, how many of them hold a beetle, and which of those have a dot.
static func shown(row: Dictionary) -> Dictionary:
	var out := {"places": BeetleQuest.tune().caught, "full": 0, "dots": [] as Array[int], "hooks": false}
	match row.stage:
		"":
			out = {"places": 1, "full": 1, "dots": [] as Array[int], "hooks": false}
		"first", "second":
			out.full = BeetleQuest.caught(row)
			if row.stage == "first":
				out.places = BeetleQuest.tune().marked
		"mark", "loose":
			out.places = BeetleQuest.tune().marked
			out.full = out.places
			out.dots.assign(range(1, out.places + 1))
		"count":
			out.full = out.places
		_:
			out.merge({"places": BeetleQuest.tune().hooks, "hooks": true}, true)
			if row.stage != "hooks":
				out.full = range(BeetleQuest.COUNT).filter(func(id: int) -> bool: return row.stage == "home" or not BeetleQuest.stays(id, row.pick)).size()
	if row.stage in ["second", "count"]:
		out.dots.assign(range(1, int(out.full) + 1).filter(BeetleQuest.has_dot))
	return out


func _draw() -> void:
	var view: Dictionary = shown(BeetleQuest.row_of(GameState))
	draw_set_transform((size - ROOM) * 0.5)
	if view.places == 1:
		_beetle(ROOM * 0.5 + Vector2(0, 8), 2.3, 0, false, true)
		return
	if view.hooks:
		_panel(Rect2(0, 6, ROOM.x, 164), MaybeYardProps.TEAL.darkened(0.25))
		for i: int in int(view.places):
			@warning_ignore("integer_division")
			var at := Vector2(18 + (i % HOOKS_ACROSS) * 27.4, 24 + i / HOOKS_ACROSS * 31)
			draw_arc(at, 4, -0.4, PI, 8, PaperTheme.RUST_INK, 2, true)
			if i < view.full:
				_beetle(at + Vector2(0, 9), 0.52, i, false, true)
		return
	@warning_ignore("integer_division")
	var rows: int = (int(view.places) + ACROSS - 1) / ACROSS
	var across: int = ACROSS if rows * ACROSS == view.places else 3
	rows = ceili(float(view.places) / across)
	var cell := Vector2(ROOM.x / across, 86)
	for i: int in int(view.places):
		@warning_ignore("integer_division")
		var at := Vector2((i % across + 0.5) * cell.x, 2 + (i / across + 0.5) * cell.y)
		_panel(Rect2(at - Vector2(minf(cell.x, 62), 78) * 0.5, Vector2(minf(cell.x, 62) - 5, 78)), PaperTheme.HONEY.lerp(Color.WHITE, 0.3))
		if i < view.full:
			_beetle(at + Vector2(-2.5, 3), 0.92, i, i + 1 in view.dots, false)


func _panel(rect: Rect2, tint: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = tint
	box.set_corner_radius_all(10)
	box.border_color = PaperTheme.RUST_INK
	box.set_border_width_all(2)
	draw_style_box(box, rect)


## One beetle from above, or on its back with its bristles round a bare piece of wood.
func _beetle(at: Vector2, by: float, tint: int, dot: bool, back: bool) -> void:
	var shift: Transform2D = Transform2D(0, Vector2.ONE * by, 0, at + (size - ROOM) * 0.5)
	draw_set_transform_matrix(shift)
	var shell: Color = BrushBeetles.SHELLS[tint % BrushBeetles.SHELLS.size()]
	var dark: Color = BrushBeetles.SHELLS_DARK[tint % BrushBeetles.SHELLS.size()]
	for side: float in [-1.0, 1.0]:
		for i: int in 3:
			var y: float = -9 + i * 9
			draw_polyline([Vector2(side * 12, y), Vector2(side * 20, y - 3), Vector2(side * 23, y + 4)], PaperTheme.MUTED, 2.6, true)
		draw_polyline([Vector2(side * 4, -24), Vector2(side * 7, -32), Vector2(side * 12, -34)], PaperTheme.MUTED, 2, true)
		draw_circle(Vector2(side * 12, -34), 2.6, BrushBeetles.BRASS, true, -1, true)
	_oval(Vector2(0, -19), Vector2(11, 9), BrushBeetles.FACE.lightened(0.15))
	_oval(Vector2.ZERO, Vector2(16, 20), shell)
	if back:
		draw_line(Vector2(0, -18), Vector2(0, 19), dark, 2, true)
		for side: float in [-1.0, 1.0]:
			_oval(Vector2(side * 8, -5), Vector2(3.6, 3.6), dark)
			_oval(Vector2(side * 7, 8), Vector2(3.6, 3.6), dark)
			_oval(Vector2(side * 5, -23), Vector2(4.4, 4.8), BrushBeetles.WHITE)
			_oval(Vector2(side * 4.6, -24), Vector2(2.2, 2.6), BrushBeetles.FACE)
			draw_arc(Vector2(side * 4, 1), 3.4, 0, TAU, 14, BrushBeetles.BRASS, 2, true)
	else:
		for i: int in 18:
			var way := Vector2.from_angle(i * TAU / 18.0)
			draw_line(way * Vector2(8.5, 12), way * Vector2(14, 18), BrushBeetles.BRISTLE if i % 2 else BrushBeetles.BRISTLE_DARK, 3, true)
		_oval(Vector2.ZERO, Vector2(8.5, 12), BrushBeetles.WOOD)
		if dot:
			_oval(Vector2.ZERO, Vector2(6, 6), BrushBeetles.DOT)
	draw_set_transform((size - ROOM) * 0.5)


func _oval(at: Vector2, reach: Vector2, tint: Color) -> void:
	var line := PackedVector2Array()
	for i: int in 24:
		line.append(at + Vector2.from_angle(i * TAU / 24.0) * reach)
	draw_colored_polygon(line, tint)
