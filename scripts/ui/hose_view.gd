class_name HoseView
extends Control
## The picture on HoseUI's page. Until the hose comes out it shows the whole rail, drawn so that the
## ledge runs straight across: only the lantern's cord tells which way is down. After that it shows
## the two ends of the hose close up. The two windows never line up, so only the brine compares them.

const Q := preload("res://scripts/quest/eleven_hooks_quest.gd")
const ROCK := CoatHooks.PAGE_ROCK
const LUMP := CoatHooks.PAGE_LUMP
const STRIPES := CoatHooks.PAGE_STRIPES
const LEDGE := CoatHooks.PAGE_LEDGE
const LEDGE_TOP := CoatHooks.PAGE_LEDGE_TOP
const DARK := CoatHooks.PAGE_DARK
const WOOD := CoatHooks.WOOD
const WOOD_LIT := CoatHooks.PAGE_WOOD_LIT
const BRASS := CoatHooks.BRASS
const PAINT := CoatHooks.PAINT
const BRINE := CoatHooks.BRINE
const BRINE_LIT := CoatHooks.PAGE_BRINE_LIT
const GLOVE := CoatHooks.PAGE_GLOVE
const MITTEN := CoatHooks.PAGE_MITTEN
const COATS := CoatHooks.COATS
const LAMP := CoatHooks.PAGE_LAMP
const CLEAR := CoatHooks.PAGE_CLEAR
const AIR := CoatHooks.PAGE_AIR
const AIR_EDGE := CoatHooks.PAGE_AIR_EDGE
const LENS_BACK := CoatHooks.PAGE_LENS_BACK
const WIDE := Vector2(500, 232)
const WINDOW := Vector2(245, 232)
## The heights at the top and the bottom edge of each window, in centimeters.
const NEAR_CM := Vector2(212, 120)
const FAR_CM := Vector2(202, 70)
const METER_PX := 42.0
const LEDGE_Y := 196.0
const LENS := 36.0
const LENS_PX := 6.0
## How far below the brine's surface the top of the bubble sits after each tap.
const DEPTHS: Array[float] = [34.0, 20.0, 7.0]

var row: Dictionary = SideCase.EMPTY.duplicate()
var near := 0
var hook := 0
## How much higher than at rest the brine stands on this side, in centimeters. It is that much lower on the other.
var swing := 0.0
var _speed := 0.0
var _coat := 5.0
var _slides: Tween
## The handle that has the focus, so its arrows are bright.
var lit := ""


func _ready() -> void:
	custom_minimum_size = WIDE
	clip_contents = true
	set_process(false)


func hose_out() -> bool:
	return row.stage in ["hose", "middle", "hung"]


## Shows these heights. The water keeps its place in the hose for a moment and then swings level.
func show_row(now: Dictionary, near_cm: int, hook_cm: int) -> void:
	var before: String = row.stage
	if hose_out() and before == now.stage:
		swing += (near_cm - near) * 0.5
	else:
		swing = 0.0
		_speed = 0.0
	row = now
	near = near_cm
	hook = hook_cm
	if now.stage == "slid":
		var end: float = 5.0 + 5.0 * Q.slide(hook)
		if before == "asked" and not GameSettings.reduced_effects():
			_coat = 5.0
			_slides = create_tween()
			_slides.tween_interval(0.35)
			_slides.tween_method(_slide, 5.0, end, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		elif not (_slides and _slides.is_running()):
			_coat = end
	elif now.stage == "level":
		_coat = 5.0
	set_process(still() == false)
	queue_redraw()


func _slide(at: float) -> void:
	_coat = at
	queue_redraw()


func still() -> bool:
	return absf(swing) < 0.3 and absf(_speed) < 1.5


func _process(delta: float) -> void:
	var t: Dictionary = Q.tune()
	# With less motion the brine goes straight to its place without swinging past it.
	var drag: float = 1.0 if GameSettings.reduced_effects() else float(t.swing_drag)
	var pull: float = TAU / t.swing_s
	for i: int in 4:
		_speed += (-pull * pull * swing - 2.0 * drag * pull * _speed) * delta * 0.25
		swing += _speed * delta * 0.25
	if still():
		swing = 0.0
		_speed = 0.0
		set_process(false)
	queue_redraw()


# --- Where things are ------------------------------------------------------------

static func _y(cm: float, range_cm: Vector2) -> float:
	return (range_cm.x - cm) / (range_cm.x - range_cm.y) * WINDOW.y


## The heights in the window of the far end. While the hooks are being set its scale is its own, so the brine can't be
## read straight across. At the end both windows show the same heights, and the brine is seen to stand equally high.
func far_range() -> Vector2:
	return NEAR_CM if row.stage == "hung" else FAR_CM


func px_per_cm(handle: String) -> float:
	if not hose_out():
		return METER_PX / 100.0
	var range_cm: Vector2 = NEAR_CM if handle == "near" else far_range()
	return WINDOW.y / (range_cm.x - range_cm.y)


## Which handle a finger at `at` takes hold of.
func handle_at(at: Vector2) -> String:
	return "near" if hose_out() and at.x < WIDE.x * 0.5 else "hook"


func handle_center(handle: String) -> Vector2:
	if not hose_out():
		return _rail(10.0) + Vector2(18, 0)
	if handle == "near":
		return Vector2(38, _y(near, NEAR_CM))
	return Vector2(WIDE.x - WINDOW.x + 48, _y(hook, far_range()))


## A spot on the rail `m` meters from the first hook, on the page where the ledge lies flat.
func _rail(m: float) -> Vector2:
	var t: Dictionary = Q.tune()
	var high: float = lerpf(t.first_cm, hook, m / 10.0) - lerpf(t.ledge_cm[0], t.ledge_cm[1], m / 10.0)
	return Vector2(36 + m * METER_PX, LEDGE_Y - high * METER_PX / 100.0)


# --- Drawing ---------------------------------------------------------------------

func _draw() -> void:
	if hose_out():
		_draw_end(0.0, NEAR_CM, 38, 196, 116)
		_draw_end(WIDE.x - WINDOW.x, far_range(), 219, 48, 160)
	else:
		_draw_wall()


func _pill(from: Vector2, to: Vector2, width: float, tint: Color) -> void:
	draw_line(from, to, tint, width, true)
	draw_circle(from, width * 0.5, tint, true, -1, true)
	draw_circle(to, width * 0.5, tint, true, -1, true)


func _card(area: Rect2, tint: Color, round_px: int = 14) -> void:
	var face := StyleBoxFlat.new()
	face.bg_color = tint
	face.set_corner_radius_all(round_px)
	face.anti_aliasing = true
	draw_style_box(face, area)


func _word(text: String, at: Vector2, width: float) -> void:
	_card(Rect2(at, Vector2(width, 23)), Color(DARK, 0.85), 11)
	draw_string(get_theme_default_font(), at + Vector2(0, 17), text, HORIZONTAL_ALIGNMENT_CENTER, width, 15, PAINT)


## Rock with its stripes. `fall` is how many pixels they drop from the left edge to the right one.
func _rock(area: Rect2, fall: float, bands: Array) -> void:
	_card(area, ROCK)
	for i: int in 9:
		var at := area.position + Vector2(fposmod(i * 97.0 + 31, area.size.x - 50) + 25, fposmod(i * 61.0 + 17, area.size.y - 44) + 22)
		draw_circle(at, 15 + i % 3 * 4, LUMP, true, -1, true)
	for i: int in bands.size():
		var path := PackedVector2Array()
		for j: int in 25:
			var along := j / 24.0
			path.append(area.position + Vector2(5 + along * (area.size.x - 10), bands[i] + fall * along + sin(along * 15 + i * 2.1) * 2.0))
		draw_polyline(path, STRIPES[i % 3], 9 - i % 2 * 3, true)


func _hook(at: Vector2, big: float) -> void:
	var arc := PackedVector2Array()
	for i: int in 13:
		arc.append(at + Vector2(0, 11 * big) + Vector2.from_angle(PI * (1.0 - i / 12.0)) * Vector2(6, 6) * big + Vector2(6 * big, 0))
	arc.insert(0, at)
	draw_polyline(arc, DARK, 5.5 * big, true)
	draw_polyline(arc, BRASS, 3.3 * big, true)
	draw_circle(arc[-1], 2.4 * big, BRASS, true, -1, true)
	draw_circle(at, 5.4 * big, DARK, true, -1, true)
	draw_circle(at, 4.2 * big, BRASS, true, -1, true)
	draw_line(at - Vector2(2.9, 0) * big, at + Vector2(2.9, 0) * big, PAINT, 1.4 * big, true)


func _arrows(at: Vector2, handle: String, off: float) -> void:
	var tint := ScopeTheme.TEAL if lit == handle else PAINT
	for way: int in [-1, 1]:
		var tip := at + Vector2(0, way * off)
		var head := PackedVector2Array([tip + Vector2(0, way * 9), tip + Vector2(-9, -way * 2), tip + Vector2(9, -way * 2)])
		draw_colored_polygon(head, tint)
		head.append(head[0])
		draw_polyline(head, DARK, 2, true)


func _small_coat(at: Vector2, tint: Color, lean: float) -> void:
	draw_set_transform(at, lean)
	_pill(Vector2(0, 0), Vector2(0, 6), 2.6, DARK)
	draw_arc(Vector2(0, 0), 4, PI, TAU, 9, DARK, 2.6, true)
	_pill(Vector2(-8, 12), Vector2(-14, 25), 8, tint.darkened(0.12))
	_pill(Vector2(8, 12), Vector2(14, 25), 8, tint.darkened(0.12))
	_card(Rect2(-10, 7, 20, 27), tint, 7)
	_pill(Vector2(-4, 8), Vector2(4, 8), 5, tint.lightened(0.4))
	for i: int in 3:
		draw_circle(Vector2(0, 15 + i * 6), 1.5, PAINT, true, -1, true)
	draw_set_transform(Vector2.ZERO)


func _draw_wall() -> void:
	var t: Dictionary = Q.tune()
	_rock(Rect2(Vector2.ZERO, WIDE), 0.0, [22.0, 62.0, 98.0, 150.0])
	# The ledge lies flat here, so everything that hangs leans by the slope.
	var slope: float = atan((t.ledge_cm[0] - t.ledge_cm[1]) / 1000.0)
	_card(Rect2(-12, LEDGE_Y, WIDE.x + 24, 60), LEDGE)
	_pill(Vector2(6, LEDGE_Y + 2), Vector2(WIDE.x - 6, LEDGE_Y + 2), 7, LEDGE_TOP)
	for i: int in 7:
		draw_circle(Vector2(40 + i * 71, LEDGE_Y + 20 + i % 2 * 6), 7 + i % 3, LEDGE.darkened(0.12), true, -1, true)
	# The lantern hangs in front of the wall between the fourth and the fifth hook.
	var top := Vector2(196, -4)
	var down := Vector2(-sin(slope), cos(slope))
	var lamp := top + down * 74
	draw_circle(lamp + down * 12, 34, Color(LAMP, 0.13), true, -1, true)
	draw_circle(lamp + down * 12, 22, Color(LAMP, 0.2), true, -1, true)
	draw_line(top, lamp, PAINT, 2.2, true)
	draw_set_transform(lamp, slope)
	_card(Rect2(-8, 0, 16, 7), DARK, 3)
	_card(Rect2(-9, 6, 18, 18), LAMP, 7)
	_card(Rect2(-8, 22, 16, 5), DARK, 2)
	draw_set_transform(Vector2.ZERO)
	var low := _rail(-0.45)
	var end := _rail(10.45)
	_pill(low + Vector2(0, 2), end + Vector2(0, 2), 13, DARK)
	_pill(low, end, 10, WOOD)
	_pill(low + Vector2(0, -3), end + Vector2(0, -3), 2.4, WOOD_LIT)
	for i: int in int(t.hooks):
		_hook(_rail(i) + Vector2(0, 1), 0.78)
	if row.stage in ["slid", "level"]:
		_small_coat(_rail(_coat) + Vector2(0, 4), COATS[0], slope)
	if row.stage == "asked":
		var at := _rail(10.0) + Vector2(18, 0)
		_glove(at, GLOVE, 1.0)
		_arrows(at, "hook", 20)


func _glove(at: Vector2, tint: Color, big: float) -> void:
	_pill(at + Vector2(3, 13) * big, at + Vector2(5, 20) * big, 15 * big, PAINT)
	draw_circle(at + Vector2(0, 2) * big, 13.5 * big, DARK, true, -1, true)
	draw_circle(at + Vector2(0, 2) * big, 12 * big, tint, true, -1, true)
	_pill(at + Vector2(-8, 2) * big, at + Vector2(-9, -5) * big, 7.5 * big, tint.lightened(0.12))
	for i: int in 3:
		_pill(at + Vector2(-2 + i * 5, -4) * big, at + Vector2(-2 + i * 5, 2) * big, 4.4 * big, tint.lightened(0.18))


func _draw_end(x: float, cm: Vector2, hose_x: float, hook_x: float, lens_x: float) -> void:
	var t: Dictionary = Q.tune()
	var here: bool = x == 0.0
	var slope: float = (t.ledge_cm[0] - t.ledge_cm[1]) / 1000.0
	_rock(Rect2(x, 0, WINDOW.x, WINDOW.y), slope * WINDOW.x, [20.0, 74.0, 128.0, 176.0] if here else [34.0, 92.0, 140.0, 190.0])
	hose_x += x
	hook_x += x
	var hook_cm: float = t.first_cm if here or row.stage == "hung" else float(hook)
	var hook_at := Vector2(hook_x, _y(hook_cm, cm))
	# The rail runs on from this hook the way it really leans.
	var lean: float = (float(t.first_cm) - (hook if row.stage == "hose" else int(t.first_cm))) / 1000.0
	var left := Vector2(x + 8 if not here else x + 132, 0)
	var right := Vector2(x + WINDOW.x - 8 if here else x + 118, 0)
	if row.stage != "hose" and not here:
		right.x = x + WINDOW.x - 8
	left.y = hook_at.y + (left.x - hook_x) * lean
	right.y = hook_at.y + (right.x - hook_x) * lean
	_pill(left + Vector2(0, 3), right + Vector2(0, 3), 30, DARK)
	_pill(left, right, 26, WOOD)
	_pill(left + Vector2(0, -8), right + Vector2(0, -8), 4, WOOD_LIT)
	_hook(hook_at, 1.9)
	# The hose: brine, a bubble if there is one, and the clear wall around it.
	var level: float = Q.near_level(near, row.stage) + swing if here else Q.far_level(near, row) - swing
	var top: float = _y(near if here else int(t.far_cm[row.stage]), cm)
	var surface: float = maxf(_y(level, cm), top + 3)
	var below: float = WINDOW.y + 14
	_pill(Vector2(hose_x, top), Vector2(hose_x, below), 31, Color(DARK, 0.9))
	_pill(Vector2(hose_x, top), Vector2(hose_x, below), 27, CLEAR)
	draw_rect(Rect2(hose_x - 11, surface, 22, below - surface), BRINE)
	draw_rect(Rect2(hose_x + 4, surface + 4, 4, below - surface), BRINE_LIT)
	_oval(Vector2(hose_x, surface), Vector2(11, 3.5), BRINE_LIT)
	if not here and Q.bubble_in(row):
		var gap: float = t.bubble_cm * px_per_cm("hook")
		var from: float = surface + DEPTHS[row.found & Q.TAPS] * px_per_cm("hook")
		_card(Rect2(hose_x - 12, from, 24, gap), AIR, 8)
		draw_arc(Vector2(hose_x - 4, from + gap * 0.5), 4, PI * 0.8, PI * 1.5, 7, AIR_EDGE, 2, true)
	draw_line(Vector2(hose_x - 9, top + 2), Vector2(hose_x - 9, below), Color(Color.WHITE, 0.55), 3, true)
	_oval(Vector2(hose_x, top - 11), Vector2(13.5, 5), PAINT)
	_oval(Vector2(hose_x, top - 11), Vector2(9, 3), DARK)
	if here:
		_glove(Vector2(hose_x, top + 14), GLOVE, 1.15)
		_arrows(Vector2(hose_x + 31, top + 14), "near", 12)
	else:
		if row.stage == "hung":  # Nobody from the class has to be here, so a clip on the wall holds this end.
			_pill(Vector2(hose_x - 20, top + 14), Vector2(hose_x + 20, top + 14), 17, DARK)
			_pill(Vector2(hose_x - 20, top + 14), Vector2(hose_x + 20, top + 14), 13, BRASS)
			for side: int in [-1, 1]:
				draw_circle(Vector2(hose_x + side * 20, top + 14), 3, DARK, true, -1, true)
		else:
			_glove(Vector2(hose_x, top + 14), MITTEN, 1.15)
			_arrows(Vector2(hook_x - 32, hook_at.y), "hook", 12)
	_lens(Vector2(x + lens_x, 42), level - hook_cm, here)
	var place: String = "first" if here else ("last" if row.stage == "hose" else "middle")
	_word(Q.line(place), Vector2(x + (WINDOW.x - 108 if here else 86.0), WINDOW.y - 29), 100)


func _oval(at: Vector2, radii: Vector2, tint: Color) -> void:
	var path := PackedVector2Array()
	for i: int in 20:
		path.append(at + Vector2.from_angle(TAU * i / 20.0) * radii)
	draw_colored_polygon(path, tint)


## The brine beside the middle of the hook, six times as tall as in the window.
func _lens(at: Vector2, above_cm: float, brine_left: bool) -> void:
	draw_circle(at, LENS + 5, DARK, true, -1, true)
	draw_circle(at, LENS + 3, BRASS, true, -1, true)
	draw_circle(at, LENS, LENS_BACK, true, -1, true)
	var ring := PackedVector2Array()
	for i: int in 40:
		ring.append(at + Vector2.from_angle(TAU * i / 40.0) * LENS)
	var side: float = -LENS if brine_left else 0.0
	_cut(ring, Rect2(at.x - side - LENS, at.y - 9, LENS, 18), BRASS)
	_cut(ring, Rect2(at.x - side - LENS, at.y - 1.5, LENS, 3), DARK)
	_cut(ring, Rect2(at.x + side, at.y - above_cm * LENS_PX, LENS, 200), BRINE)
	_cut(ring, Rect2(at.x + side, at.y - above_cm * LENS_PX - 1.5, LENS, 3), DARK)
	draw_line(at - Vector2(0, LENS), at + Vector2(0, LENS), DARK, 2)


func _cut(ring: PackedVector2Array, area: Rect2, tint: Color) -> void:
	var box := PackedVector2Array([area.position, area.position + Vector2(area.size.x, 0), area.end, area.position + Vector2(0, area.size.y)])
	for piece: PackedVector2Array in Geometry2D.intersect_polygons(ring, box):
		if piece.size() > 2:
			draw_colored_polygon(piece, tint)
