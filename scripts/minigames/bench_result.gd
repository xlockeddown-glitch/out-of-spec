class_name BenchResult
extends Control
## Draw over the finished chart. Only a reply from the host can dress the header.

var progress: float = 0.0
var lamps: int = 0
var kind: String = ""


func begin(place: Control, grade: String, streak: int = 0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if get_parent() != place:
		reparent(place, false)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	kind = grade
	lamps = streak
	progress = 0.0
	show()
	step(0)


func step(delta: float) -> void:
	if GameSettings.reduced_effects():
		progress = 1.0
	elif not GameClock.paused:
		progress = minf(1.0, progress + delta / 1.18)
	if progress >= 1.0 and kind == MinigameScore.RARE:
		hide()
	queue_redraw()


func _star(at: Vector2, radius: float) -> void:
	if radius < 0.1:
		return
	var points := PackedVector2Array()
	for i: int in 10:
		points.append(at + Vector2.UP.rotated(i * TAU / 10) * radius * (1.0 if i % 2 == 0 else 0.52))
	draw_colored_polygon(points, ScopeTheme.GOLD)


func _draw() -> void:
	var mid: Vector2 = size * 0.5
	var t: float = progress
	if kind == MinigameScore.RARE:
		draw_rect(Rect2(Vector2.ZERO, size), ScopeTheme.TERRA_DARK)
		for side: int in [-1, 1]:
			for i: int in 5:
				_star(mid + Vector2(side * (175 + i * 42), 0), 9 + 10 * sin(PI * clampf(t * 1.6 - i * 0.13, 0, 1)))
		draw_string(get_theme_default_font(), mid + Vector2(-160, 11), MinigameScore.RARE, HORIZONTAL_ALIGNMENT_CENTER, 320, PhoneZoom.drawn(self, 34), ScopeTheme.ENAMEL_TOP)
		return
	draw_rect(Rect2(Vector2.ZERO, size).grow(2), ScopeTheme.GLASS_DEEP)
	var hub: Vector2 = mid + Vector2(0, 31)
	var angle: float = 0.0
	if kind == "Good":
		angle = 0.52 * sin(TAU * t) * (1.0 - t)
	elif kind == "Fine":
		draw_arc(mid, 35 + 21 * sin(PI * t * 0.5), 0, TAU, 72, ScopeTheme.GOLD, 5, true)
	elif kind == "Reference":
		angle = 0.52 * cos(3 * PI * t) * maxf(0, 1 - t * 2)
	elif kind == "quiet":
		hub.x -= 74
		angle = 0.9 * sin(PI * t)
		var paper: Vector2 = mid + Vector2(16, -44 + 50 * pow(1 - t, 3))
		draw_rect(Rect2(paper, Vector2(118, 86)), ScopeTheme.ENAMEL_TOP)
		for i: int in 3:
			draw_rect(Rect2(paper + Vector2(13, 12 + 12 * i), Vector2(88 - i * 12, 4)), ScopeTheme.ENAMEL_LIP)
		draw_circle(paper + Vector2(91, 66), 17, ScopeTheme.TERRA_DARK)
		_star(paper + Vector2(91, 66), 13 * smoothstep(0.3, 0.7, t))
	draw_arc(hub, 68, -2.7, -0.44, 60, ScopeTheme.GLASS_LINE, 16, true)
	draw_arc(hub, 72, -2.7, -0.44, 60, ScopeTheme.TEAL, 3, true)
	for i: int in range(-8, 9):
		var ray: Vector2 = Vector2.UP.rotated(i * 0.14)
		var gleam: bool = kind == "Reference" and absf(i + 8 - 20 * t) < 2
		draw_line(hub + ray * 58, hub + ray * (82 if i % 4 == 0 else 72), ScopeTheme.GOLD if gleam else ScopeTheme.INK, 5 if gleam else 2)
	draw_line(hub, hub + Vector2.UP.rotated(angle) * 69, ScopeTheme.TERRA, 6, true)
	draw_circle(hub, 11, ScopeTheme.ENAMEL)
	draw_circle(hub, 6, ScopeTheme.TERRA_DARK)
	if lamps >= 3:
		var start: Vector2 = mid + Vector2(152, 12)
		draw_string(get_theme_default_font(), start - Vector2(0, 20), "%d in a row!" % lamps, 0, -1, PhoneZoom.drawn(self, 21), ScopeTheme.INK)
		for i: int in mini(lamps, 6):
			var bulb: Vector2 = start + Vector2(10 + 20 * i, 0)
			draw_circle(bulb, 8, ScopeTheme.GOLD)
			draw_circle(bulb - Vector2(2, 2), 3, ScopeTheme.ENAMEL_TOP)
