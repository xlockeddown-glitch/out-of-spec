class_name UmbraGlobeUI
extends UmbraPage

var _turn: int
var _sky: InstrumentSky
var _guide: Label


static func open_for(from: Node) -> bool:
	return UmbraQuests.question(GameState) == UmbraQuests.GLOBE and _open(UmbraGlobeUI.new(), from)


func _spot() -> Vector2:
	return UmbraQuests.spot(UmbraQuests.HESTER)


func _harmless() -> Button:
	return _buttons.close if GameState.umbra_state.near_side else _buttons.turn


func _build(column: VBoxContainer) -> void:
	_turn = 1 + posmod(GameState.world_seed, UmbraWidest.TURNS - 1)
	_sky = InstrumentSky.new()
	var keys: VBoxContainer = _sky.mount(self, column, _draw_globe, _drag)
	PaperTheme.head(_text(keys, UmbraWidest.line("globe"), _layout.title), &"moon", PaperTheme.BLUE)
	_guide = _text(keys, "")
	_button(keys, "turn", UmbraWidest.line("step"), _rotate)
	var sides: HBoxContainer = _row(keys)
	_button(sides, "far", UmbraWidest.line("far_key"), _pick.bind(UmbraWidest.FAR))
	_button(sides, "near", UmbraWidest.line("near_key"), _pick.bind(UmbraWidest.NEAR))


func _fit() -> void:
	super()
	_sky.fit(self)


func _refresh() -> void:
	var done: bool = GameState.umbra_state.near_side
	if done:
		_turn = 0
	_buttons.turn.visible = not done
	for key: String in ["turn", "far", "near"]:
		_off(key, done)
	_guide.text = UmbraWidest.line("trip" if done else ("hidden" if _turn == 0 else "turn"))
	_sky.queue_redraw()


func _rotate() -> void:
	if _busy or GameState.umbra_state.near_side:
		return
	_turn = (_turn + 1) % UmbraWidest.TURNS
	_message.text = ""
	_refresh()


func _pick(side: int) -> void:
	_send(func() -> Dictionary:
		var answer: Dictionary = await FarmCommands.request(&"umbra_answer", [UmbraQuests.GLOBE, float(_turn), side])
		return InstrumentSky.reply(answer))


func _center() -> Vector2:
	return _sky.size * Vector2(0.61, 0.5)


func _drag(event: InputEvent) -> void:
	if InstrumentSky.held(event) and not _busy and not GameState.umbra_state.near_side:
		var from_mars: Vector2 = event.position - _center()
		_turn = posmod(roundi(from_mars.angle() * UmbraWidest.TURNS / TAU), UmbraWidest.TURNS)
		_message.text = ""
		_refresh()


func _draw_globe() -> void:
	var c := _center()
	var orbit := minf(_sky.size.y * 0.35, _sky.size.x * 0.28)
	var lamp := Vector2(_sky.size.x * 0.13, c.y)
	var ray := Vector2.from_angle(TAU * _turn / UmbraWidest.TURNS)
	var moon := c + ray * orbit
	var gold := ScopeTheme.AMBER
	_sky.space()
	_sky.draw_colored_polygon(PackedVector2Array([lamp, c + Vector2.UP * orbit * 0.54, c + Vector2.DOWN * orbit * 0.54]), Color(gold, 0.15))
	_sky.draw_arc(c, orbit, 0, TAU, 96, ScopeTheme.INK_DIM, 2, true)
	for i: int in UmbraWidest.TURNS:
		_sky.draw_circle(c + Vector2.from_angle(TAU * i / UmbraWidest.TURNS) * orbit, 3, ScopeTheme.ENAMEL)
	_sky.draw_dashed_line(lamp, c if _turn == 0 else moon, gold, 2, 7)
	_sky.sun(lamp, orbit * 0.18)
	_sky.draw_line(lamp + Vector2.DOWN * orbit * 0.18, lamp + Vector2.DOWN * orbit * 0.38, ScopeTheme.GOLD, 5)
	_sky.draw_line(lamp + Vector2(-0.2, 0.38) * orbit, lamp + Vector2(0.2, 0.38) * orbit, ScopeTheme.GOLD, 6)
	_sky.mars(c, orbit * 0.48)
	_sky.draw_circle(moon, orbit * 0.24, ScopeTheme.INK_DIM, true, -1, true)
	_sky.draw_circle(moon - Vector2.ONE * orbit * 0.035, orbit * 0.2, ScopeTheme.ENAMEL_INSET, true, -1, true)
	for pit: Vector2 in [Vector2(-0.1, 0.04), Vector2(0.03, -0.09), Vector2(0.09, 0.06)]:
		_sky.draw_circle(moon + pit * orbit, orbit * 0.045, ScopeTheme.INK_DIM)
	var near: bool = GameState.umbra_state.near_side
	var camp := moon + ray * orbit * (-0.24 if near else 0.24)
	var tent := PackedVector2Array([camp + Vector2(-10, 6), camp + Vector2(0, -11), camp + Vector2(10, 6), camp + Vector2(-10, 6)])
	_sky.draw_polyline(tent, ScopeTheme.SHADOW, 5, true)
	_sky.draw_colored_polygon(tent.slice(0, 3), ScopeTheme.TEAL if near else gold)
	_sky.draw_line(camp + Vector2.UP * 3, camp + Vector2.DOWN * 6, ScopeTheme.SHADOW, 3)


## The two instruments share a night sky and a hand-painted disk.
class InstrumentSky extends Control:
	func mount(page: UmbraPage, column: VBoxContainer, paint: Callable, drag: Callable) -> VBoxContainer:
		page._hold_until = Time.get_ticks_msec() + UmbraPage.HOLD_MS
		GameState.farm_loaded.connect(page.close)
		var row: HBoxContainer = page._row(column, 16)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_stretch_ratio = 1.3
		clip_contents = true
		draw.connect(paint)
		gui_input.connect(drag)
		row.add_child(self)
		var keys: VBoxContainer = page._column(row)
		keys.alignment = BoxContainer.ALIGNMENT_CENTER
		return keys

	func fit(page: UmbraPage) -> void:
		var screen := get_viewport_rect().size
		custom_minimum_size.y = clampf(screen.y - 118, 164, 480)
		var small := screen.y < 410
		page._message.custom_minimum_size.y = 0 if small else float(page._layout.answer_height)
		var frame := page._panel.get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat
		frame.set_content_margin_all(8 if small else int(page._layout.margin))
		page._panel.add_theme_stylebox_override(&"panel", frame)
		for control: Node in page._panel.find_children("*", "Label", true, false):
			var label := control as Label
			if not label.has_meta(&"full_size"):
				label.set_meta(&"full_size", label.get_theme_font_size(&"font_size"))
			label.add_theme_font_size_override(&"font_size", 18 if small else int(label.get_meta(&"full_size")))
		for button: Button in page._buttons.values():
			button.custom_minimum_size.y = 40 if small else float(page._layout.button_height)
			button.add_theme_font_size_override(&"font_size", 18 if small else int(page._layout.text))
			for state: StringName in [&"normal", &"pressed", &"hover", &"disabled"]:
				var box := button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
				box.set_content_margin_all(7 if small else 12)
				button.add_theme_stylebox_override(state, box)
			button.add_theme_stylebox_override(&"focus", ScopeTheme.box(Color.TRANSPARENT, ScopeTheme.TEAL, 4, 10, 0))

	static func held(event: InputEvent) -> bool:
		return UmbraCardUI._held(event) or event is InputEventScreenDrag or (event is InputEventScreenTouch and event.pressed)

	static func reply(answer: Dictionary) -> Dictionary:
		return {"line": "" if answer.get("ok", false) else answer.get("said", WellUI.said_by(answer))}

	func space() -> void:
		draw_style_box(ScopeTheme.box(ScopeTheme.GLASS_DEEP, ScopeTheme.GLASS_LINE, 2, 10, 0), Rect2(Vector2.ZERO, size))
		for i: int in 95:
			var at := Vector2(fmod(i * 0.618, 1.0), fmod(i * i * 0.127, 1.0))
			draw_circle(Vector2.ONE * 6 + at * (size - Vector2.ONE * 12), 0.6 + i % 3 * 0.3, ScopeTheme.INK_DIM)

	func sun(at: Vector2, radius: float) -> void:
		for i: int in range(10, 0, -1):
			draw_circle(at, radius * (1 + i * 0.15), Color(ScopeTheme.AMBER, 0.07))
		draw_circle(at, radius, ScopeTheme.AMBER, true, -1, true)
		draw_circle(at, radius * 0.77, ScopeTheme.SUN_CORE, true, -1, true)

	func mars(c: Vector2, r: float) -> void:
		var dark := ScopeTheme.MARS_DARK
		for i: int in 36:
			var t := i / 36.0
			draw_circle(c - Vector2(0.35, 0.21) * r * t, r * (1 - t * 0.83), dark.lerp(ScopeTheme.MARS_LIT, sqrt(t)), true, -1, true)
		# Broken bands of ocher, a long rift and a tilted ice cap.
		for band: int in range(-5, 6):
			var path := PackedVector2Array()
			for i: int in range(-15, 16):
				var x := i * 0.05
				var y := band * 0.14 + sin(7 * x + band) * 0.04 + cos(i * 1.7) * 0.018
				if x * x + y * y < 0.84:
					path.append(c + Vector2(x, y).rotated(-0.24) * r)
			draw_polyline(path, Color(dark, 0.14), r * (0.07 + 0.03 * sin(band)), true)
		var rift := PackedVector2Array()
		for point: Vector2 in [Vector2(-0.68, 0.18), Vector2(-0.31, 0.2), Vector2(-0.2, 0.14), Vector2(0.1, 0.16), Vector2(0.35, 0.05)]:
			rift.append(c + point * r)
		draw_polyline(rift, Color(dark, 0.72), r * 0.055, true)
		draw_arc(c, r * 0.92, -2.24, -1.49, 24, ScopeTheme.ENAMEL_TOP, r * 0.13, true)
		draw_arc(c, r, 0, TAU, 128, ScopeTheme.ENAMEL_LIP, 1.5, true)
