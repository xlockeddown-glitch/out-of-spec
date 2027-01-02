extends SideCardUI
## Keep the two conversations available even beside the keypad.
var _art := Sketch.new()
var _topics: Array[Button] = []

func _ready() -> void:
	quest = SpeedingQuest.ID
	describe = SpeedingQuest.card
	super._ready()
	_lines.get_parent().add_child(_art)
	_lines.get_parent().move_child(_art, 0)

func _topic(text: String, next: Callable) -> void:
	var button := _shell.key(text, func() -> void:
		tree_exited.connect(next, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
		queue_free())
	_shell.footer.move_child(button, _again.get_index())
	dress_key(button)
	button.custom_minimum_size = Vector2(62, 62)
	button.add_theme_font_size_override(&"font_size", 19)
	button.add_theme_stylebox_override("focus", _close.get_theme_stylebox("focus"))
	_topics.append(button)

func _refresh() -> void:
	super._refresh()
	if _topics.is_empty():
		_topic(SpeedingQuest.line("chat"), get_parent()._talk_to_nana)
	if FlagRopeQuest.offered(GameState) and _topics.size() == 1:
		_topic(SpeedingQuest.line("rope"), get_parent()._open_rope)
	for button: Button in _topics:
		button.visible = button == _topics.front() or FlagRopeQuest.offered(GameState)
		if button.visible and button not in _stops:
			_stops.append(button)
		elif not button.visible:
			_stops.erase(button)
	_art.queue_redraw()


class Sketch extends Control:
	const INK := QuillShip.DARK
	const CREAM := QuillShip.PAPER
	const GOLD := NanaWorld.WOOL_GOLD
	const ROSE := NanaWorld.WOOL

	func _ready() -> void:
		custom_minimum_size = Vector2(224, 210)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var row: Dictionary = GameState.side_state[SpeedingQuest.ID]
		var t := SpeedingQuest.tape()
		var rolling: bool = row.stage == "rolled"
		var zoom := minf(size.x / 224, size.y / 210)
		draw_set_transform(size / 2 - Vector2(112, 105) * zoom, 0, Vector2.ONE * zoom)
		# The seat, wool and brass rim of the speedometer.
		draw_line(Vector2(22, 34), Vector2(35, 105), ROSE, 22, true)
		draw_line(Vector2(29, 90), Vector2(123, 90), ROSE, 24, true)
		draw_circle(Vector2(67, 56), 26, NanaWorld.WOOL_GREEN, true, -1, true)
		for i: int in 5:
			draw_arc(Vector2(49 + i * 5, 33 + i * 3), 31, 0.29, 1.77, 18, QuillShip.SAGE, 3, true)
		draw_polyline([Vector2(71, 79), Vector2(94, 86), Vector2(100, 69), Vector2(126, 72)], QuillShip.SAGE, 3, true)
		draw_line(Vector2(14, 111), Vector2(202, 111), GOLD, 27, true)
		var dial := Vector2(158, 63)
		draw_circle(dial, 54, GOLD, true, -1, true)
		draw_circle(dial, 48, CREAM, true, -1, true)
		for i: int in 13:
			var ray := Vector2.UP.rotated((i - 6) * PI / 12)
			draw_line(dial + ray * 34, dial + ray * 43, INK, 3, true)
		draw_line(dial, dial + Vector2(23, -22), ROSE, 5, true)
		draw_circle(dial, 6, INK)
		var shown := SpeedingQuest.speed() if row.pick == "dial" else float(t.dial_kmh)
		draw_string(get_theme_default_font(), Vector2(114, 89), SP811.number(shown, 0) + " km/h", HORIZONTAL_ALIGNMENT_CENTER, 88, 18, INK)
		var hub := Vector2(72, 130) if rolling else Vector2(67, 145)
		var r := 39 if rolling else 53
		draw_circle(hub, r, INK, true, -1, true)
		for i: int in 16:
			var ray := Vector2.UP.rotated(i * TAU / 16)
			draw_line(hub + ray * (r - 7), hub + ray * (r + 2), QuillShip.GLASS, 9, true)
		draw_circle(hub, r * 0.6, CREAM, true, -1, true)
		draw_circle(hub, r * 0.48, QuillShip.STEEL, true, -1, true)
		draw_circle(hub, r * 0.27, GOLD, true, -1, true)
		draw_line(hub + Vector2.DOWN * (r - 16), hub + Vector2.DOWN * (r + 2), Color.WHITE, 7, true)
		if rolling:
			draw_arc(hub, 45, -2.9, -0.3, 30, PaperTheme.RUST_INK, 3, true)
			draw_colored_polygon([hub + Vector2(47, -6), hub + Vector2(32, -16), hub + Vector2(48, -22)], PaperTheme.RUST_INK)
			var step: float = 200.0 / t.turns
			for i: int in int(t.turns):
				draw_rect(Rect2(12 + step * i, 171, step - 2, 10), GOLD if i % 2 else ROSE)
			var caption := SP811.integer(t.turns) + " turns = " + SP811.number(t.distance_m, 1) + " m"
			draw_string(get_theme_default_font(), Vector2(0, 203), caption, HORIZONTAL_ALIGNMENT_CENTER, 224, 20, PaperTheme.INK)
