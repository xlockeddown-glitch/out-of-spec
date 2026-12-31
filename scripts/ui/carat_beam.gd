class_name CaratBeam
extends Control
## The carat balance as the player sees it: brass weights on the left pan, the stone on the right one,
## a pointer that hangs from the middle, and a rider that slides along the beam.

signal moved

const Art := preload("res://scripts/ui/gem_instrument_art.gd")
const DARK := ScopeTheme.GLASS_DEEP
const BRONZE := ScopeTheme.CARD_WARN
const GOLD := ScopeTheme.GOLD
const LIGHT := ScopeTheme.SUN_CORE
const SEA := ScopeTheme.TEAL
const ENAMEL := ScopeTheme.CARD_OK
const AREA := Vector2(548, 241)
const HUB := Vector2(274, 46)
const ARM: float = 196.0
const DROP: float = 108.0
const POINTER: float = 92.0
## The least lean keeps the smallest miss easy to see. After that it grows with the weight that is missing.
const LEAST_LEAN: float = 0.035
const MORE_LEAN: float = 0.17
const HALF_AT: float = 0.3
const LEAN_SPEED: float = 1.1

var rider: int = 0
var sliding: bool = false
## The host is checking a weight, so the rider stays where it is.
var waiting: bool = false
var wet: bool = false
var brass: Array[int] = []
var picture: Texture2D
var known: bool = false
var lean: float = 0.0
var _shown: float = 0.0
var _dragging: bool = false
var _glint: float = 0.0
var _spark: Tween
var _light := GradientTexture2D.new()


func _init() -> void:
	_light.fill = GradientTexture2D.FILL_RADIAL
	_light.fill_from = Vector2(0.5, 0.5)
	_light.fill_to = Vector2(0.5, 0.0)
	_light.gradient = Gradient.new()
	_light.gradient.colors = PackedColorArray([Color.WHITE, Color(Color.WHITE, 0.0)])
	custom_minimum_size = AREA
	focus_mode = Control.FOCUS_ALL
	rider = CaratBalance.num("rider_low")
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


## `off` is how much too heavy the stone's side is, in carats. Zero is level.
func tip(off: float) -> void:
	lean = 0.0 if is_zero_approx(off) else signf(off) * (LEAST_LEAN + MORE_LEAN * absf(off) / (absf(off) + HALF_AT))
	if GameSettings.reduced_effects():
		_shown = lean
	queue_redraw()


func set_rider(value: int) -> void:
	var step: int = CaratBalance.num("rider_step")
	var next: int = clampi(roundi(float(value) / step) * step, CaratBalance.num("rider_low"), CaratBalance.num("rider_high"))
	if next != rider:
		rider = next
		moved.emit()
		queue_redraw()


func x_of(value: int) -> float:
	return remap(value, CaratBalance.num("rider_low"), CaratBalance.num("rider_high"), HUB.x - ARM, HUB.x + ARM)


func _value_at(x: float) -> int:
	return roundi(remap(x, HUB.x - ARM, HUB.x + ARM, CaratBalance.num("rider_low"), CaratBalance.num("rider_high")))


func _gui_input(event: InputEvent) -> void:
	if not sliding or waiting:
		_dragging = false
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			grab_focus()
			set_rider(_value_at(event.position.x))
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		set_rider(_value_at(event.position.x))
		accept_event()


func _process(delta: float) -> void:
	if not is_equal_approx(_shown, lean):
		_shown = move_toward(_shown, lean, LEAN_SPEED * delta)
		queue_redraw()


func _draw() -> void:
	var field := Rect2(Vector2.ZERO, size)
	draw_style_box(ScopeTheme.box(DARK.lerp(ENAMEL, 0.35), NotebookPaper.CLOTH_DARK if has_focus() else GOLD,
			4 if has_focus() else 2, 18, 0), field)
	draw_style_box(ScopeTheme.box(Color.TRANSPARENT, LIGHT if has_focus() else Color(GOLD, 0.6), 2, 13, 0), field.grow(-6))
	draw_texture_rect(_light, field.grow(-8), false, Color(SEA, 0.15))
	for x: float in [18.0, size.x - 18]:
		for y: float in [18.0, size.y - 18]:
			if not wet or x < HUB.x or y < HUB.y:
				Art.star(self, Vector2(x, y), 6, GOLD)
	_column()
	_scale()
	var along := Vector2.RIGHT.rotated(_shown)
	var left := HUB - along * ARM
	var right := HUB + along * ARM
	_pan(left, true)
	if wet:
		_glass(right)
	else:
		_pan(right, false)
	_beam(along)
	if wet and _glint > 0.01 and not GameSettings.reduced_effects():
		var gem := _in_water(right)
		for ray: Vector3 in [Vector3(-35, -22, 14), Vector3(24, -32, 9), Vector3(35, 19, 12)]:
			var at := gem + Vector2(ray.x, ray.y)
			draw_texture_rect(_light, Rect2(at - Vector2.ONE * 23, Vector2.ONE * 46), false, Color(GOLD, _glint * 0.65))
			Art.star(self, at, ray.z * _glint, Color(LIGHT, _glint))


func sparkle() -> void:
	if _spark != null:
		_spark.kill()
	_spark = create_tween().set_trans(Tween.TRANS_SINE)
	_spark.tween_method(_shine, _glint, 1.0, 0.24)
	_spark.tween_method(_shine, 1.0, 0.0, 0.44)


func _shine(amount: float) -> void:
	_glint = amount
	queue_redraw()


static func _oval(on: Control, center: Vector2, radius: Vector2, color: Color, width: float = -1.0) -> void:
	var outline := PackedVector2Array()
	var count: int = 12 if radius.x <= 5 else 32
	for i: int in count:
		outline.append(center + radius * Vector2.from_angle(i * TAU / count))
	if width < 0.0:
		on.draw_colored_polygon(outline, color)
	else:
		outline.append(outline[0])
		on.draw_polyline(outline, color, width, true)


## Two bands of reflected light wrapping around a turned surface.
static func _turned(on: Control, top: Vector2, bottom: Vector2, top_r: float, bottom_r: float) -> void:
	const STOPS := [-1.0, -0.68, -0.38, -0.12, 0.52, 0.82, 1.0]
	const COLORS := [BRONZE, GOLD, LIGHT, ScopeTheme.AMBER, BRONZE, GOLD, BRONZE]
	for i: int in range(1, STOPS.size()):
		var a := Vector2.RIGHT * float(STOPS[i - 1])
		var b := Vector2.RIGHT * float(STOPS[i])
		var first: Color = COLORS[i - 1]
		var last: Color = COLORS[i]
		on.draw_polygon(PackedVector2Array([top + a * top_r, top + b * top_r, bottom + b * bottom_r, bottom + a * bottom_r]),
				PackedColorArray([first, last, last, first]))


func _column() -> void:
	var foot := Vector2(HUB.x, 222)
	_oval(self, foot, Vector2(90, 11), Color(DARK, 0.75))
	_oval(self, foot, Vector2(72, 9), GOLD)
	_oval(self, foot + Vector2.UP * 3, Vector2(71, 8), ENAMEL)
	_oval(self, foot + Vector2.UP * 4, Vector2(69, 7), SEA, 1.3)
	_turned(self, HUB, foot, 10, 16)
	_turned(self, foot + Vector2.UP * 20, foot, 14, 52)
	for band: Vector2 in [Vector2(70, 14), Vector2(79, 14), Vector2(169, 19), Vector2(216, 43), Vector2(223, 56)]:
		var p := Vector2(HUB.x, band.x)
		var r := band.y
		_turned(self, p - Vector2(0, 4), p + Vector2(0, 3), r, r)
		draw_line(p - Vector2(r, 4), p + Vector2(r, -4), LIGHT, 1.8)
		draw_line(p - Vector2(r, -3), p + Vector2(r, 3), BRONZE, 2)


func _scale() -> void:
	for i: int in 4:
		var color: Color = [DARK, GOLD, BRONZE, NotebookPaper.PAPER][i]
		draw_arc(HUB, POINTER + 9, PI / 2 - 0.54, PI / 2 + 0.54, 48, color, 36 - 4 * i, true)
	for tick: int in range(-6, 7):
		var way := Vector2.DOWN.rotated(-tick * 0.07)
		var major: bool = tick % 3 == 0
		draw_line(HUB + way * (POINTER + 4), HUB + way * (POINTER + (18 if tick == 0 else 14 if major else 11)),
				ENAMEL if tick == 0 else DARK, 5 if tick == 0 else 2.5 if major else 1.6, true)
	var end := HUB + Vector2.DOWN.rotated(_shown) * POINTER
	var side := Vector2.RIGHT.rotated(_shown)
	draw_line(HUB, end, DARK, 7, true)
	draw_line(HUB, end, ScopeTheme.RED, 4, true)
	var collar := end - Vector2.DOWN.rotated(_shown) * 15
	draw_colored_polygon(PackedVector2Array([end, collar - side * 7, collar + side * 7]), ScopeTheme.CARD_ALERT)
	draw_line(end, collar - side * 6, ScopeTheme.RED, 2, true)


func _beam(along: Vector2) -> void:
	var down := along.orthogonal() * -1
	for side: float in [-1.0, 1.0]:
		var bow := PackedVector2Array()
		for i: int in 25:
			var t := i / 24.0
			bow.append(HUB + along * (side * ARM * t) + down * (sin(t * PI) * 23.0))
		draw_polyline(bow, BRONZE, 6, true)
		draw_polyline(bow, GOLD, 3, true)
		var end := HUB + along * (side * ARM)
		draw_circle(end, 12, DARK, true, -1, true)
		draw_circle(end, 10, GOLD, false, 4, true)
	var rail := along * (ARM + 1)
	for i: int in 5:
		var color: Color = [BRONZE, ScopeTheme.AMBER, LIGHT, GOLD, BRONZE][i]
		var offset: Vector2 = down * float([-7, -5, -2, 3, 7][i])
		draw_line(HUB - rail + offset, HUB + rail + offset, color, 4 if i != 3 else 7, true)
	for i: int in 101:
		var at: Vector2 = HUB + along * lerpf(-ARM, ARM, i / 100.0)
		if i % 10 == 0:
			draw_line(at, at - Vector2(0, 11), DARK, 2, true)
		else:
			draw_line(at + down * 6, at + down * (0 if i % 5 == 0 else 3), BRONZE, 1.3, true)
	for i: int in 4:
		var color: Color = [BRONZE, LIGHT, GOLD, ENAMEL][i]
		draw_circle(HUB, 21 - i * 2.5, color, true, -1, true)
	if sliding:
		draw_line(HUB, HUB - Vector2(0, 11), LIGHT, 2, true)
		draw_circle(HUB, 4, GOLD, true, -1, true)
		_rider(HUB + along * (x_of(rider) - HUB.x))
	else:
		Art.star(self, HUB, 10, LIGHT)


func _rider(spot: Vector2) -> void:
	# Keep the tip on its graduation even when an end of the beam is high.
	var grip := Vector2(spot.x, maxf(20, spot.y - 26))
	var edge := Vector2(16, 0)
	if grip.distance_to(spot) > 16:
		draw_colored_polygon(PackedVector2Array([spot, grip - edge, grip + edge]), Color.WHITE)
		draw_line(grip.move_toward(spot, 16), spot, ENAMEL, 3, true)
	draw_circle(grip, 17, Color.WHITE, true, -1, true)
	draw_circle(grip, 15, ENAMEL, true, -1, true)
	draw_circle(grip, 12, SEA, true, -1, true)
	for x: int in [-5, 0, 5]:
		draw_line(grip + Vector2(x, -6), grip + Vector2(x, 6), ENAMEL, 2.5, true)


## A magnified run of single rider steps, centered on the current reading.
func close_up(on: Label) -> void:
	if on.text == TagOut.NO_READING:
		return
	var middle := Vector2(on.size.x / 2, 19)
	on.draw_style_box(ScopeTheme.box(DARK, GOLD, 3, 12, 0), Rect2(0, 2, on.size.x, 34))
	var step: int = CaratBalance.num("rider_step")
	for i: int in range(-12, 13):
		var value: int = rider + i * step
		if value < CaratBalance.num("rider_low") or value > CaratBalance.num("rider_high"):
			continue
		var at := middle + Vector2(i * (on.size.x - 32) / 24.0, 13)
		on.draw_line(at, at - Vector2(0, 20 if value % (5 * step) == 0 else 11), LIGHT, 2, true)
	on.draw_line(middle - Vector2(0, 12), middle + Vector2(0, 12), SEA, 4, true)
	on.draw_colored_polygon(PackedVector2Array([middle, middle - Vector2(10, 14), middle + Vector2(10, -14)]), SEA)


func _chain(start: Vector2, end: Vector2) -> void:
	draw_line(start, end, BRONZE, 3.5, true)
	draw_line(start, end, LIGHT, 1.6, true)
	for i: int in range(1, 12, 2):
		var center := start.lerp(end, i / 12.0)
		_oval(self, center, Vector2(2, 3.5), GOLD, 1.5)


func _pan(from: Vector2, left: bool) -> void:
	var base := from + Vector2.DOWN * DROP
	var hook := from + Vector2.DOWN * 12
	draw_circle(hook, 6, LIGHT, false, 2.5, true)
	_chain(hook, base - Vector2(0, 9))
	_oval(self, base + Vector2.DOWN * 3, Vector2(59, 20), BRONZE)
	_turned(self, base, base + Vector2.DOWN * 19, 61, 35)
	_oval(self, base + Vector2.DOWN * 19, Vector2(35, 4), BRONZE)
	_oval(self, base + Vector2.DOWN * 19, Vector2(30, 2), GOLD)
	_oval(self, base, Vector2(61, 12), LIGHT)
	_oval(self, base, Vector2(57, 9), BRONZE)
	_oval(self, base, Vector2(51, 6), GOLD)
	draw_texture_rect(_light, Rect2(base - Vector2(61, 43), Vector2(122, 86)), false, Color(LIGHT, 0.22))
	if left:
		var total: float = 0
		for tenths: int in brass:
			total += _width(tenths) + 2
		var scale_to_fit := minf(1.0, 100 / maxf(1.0, total))
		var x := base.x - total * scale_to_fit / 2
		for tenths: int in brass:
			var pitch := (_width(tenths) + 2) * scale_to_fit
			_weight(self, Vector2(x + pitch / 2, base.y), tenths, scale_to_fit)
			x += pitch
	elif known:
		_weight(self, base, roundi(CaratBalance.num("check_stone_pan") / 100.0), 1.0)
	elif picture != null:
		_oval(self, base, Vector2(40, 6), Color(DARK, 0.55))
		draw_texture_rect(picture, Rect2(base - Vector2(52, 91), Vector2.ONE * 104), false)
	for side: float in [-1.0, 1.0]:
		var ring := base + Vector2(54 * side, 3)
		_chain(hook, ring)
		draw_circle(ring, 4, LIGHT, false, 2, true)
	draw_arc(base - Vector2(0, 178), 189, 1.32, 1.82, 20, LIGHT, 2, true)


static func _width(tenths: int) -> float:
	return 14.0 + 3.9 * sqrt(tenths)


static func weight_key(key: Button, tenths: int) -> void:
	_weight(key, Vector2(key.size.x / 2, 39), tenths, 0.62)


static func _weight(on: Control, base: Vector2, tenths: int, factor: float) -> void:
	var r := _width(tenths) * factor / 2
	var top := base - Vector2(0, (17 + 3.1 * sqrt(tenths)) * factor)
	_oval(on, base, Vector2(r, r * 0.22), BRONZE)
	_turned(on, top, base, r * 0.94, r)
	_oval(on, top, Vector2(r * 0.94, r * 0.24), GOLD)
	_oval(on, top, Vector2(r * 0.94, r * 0.24), LIGHT, 1.2)
	var handle := top - Vector2(0, r * 0.56)
	_turned(on, handle, top, r * 0.38, r * 0.28)
	_oval(on, handle, Vector2(r * 0.55, r * 0.32), BRONZE)
	_oval(on, handle - Vector2(0, r * 0.13), Vector2(r * 0.52, r * 0.28), GOLD)
	_oval(on, handle - Vector2(r * 0.1, r * 0.23), Vector2(r * 0.37, r * 0.13), LIGHT)


## A shorter suspension inside the beaker leaves clearance above the bottom at full tilt.
func _in_water(from: Vector2) -> Vector2:
	return Vector2(from.x, 163 + (from.y - HUB.y) * 0.42)


func _glass(from: Vector2) -> void:
	var surface := Vector2(HUB.x + ARM, HUB.y + 54)
	var bottom := Vector2(surface.x, 216)
	var rim := surface - Vector2(0, 14)
	var blue: Color = ScopeTheme.SKILL_GROUPS["Lab"]
	var teal := SEA.lerp(blue, 0.5)
	var stone := _in_water(from)
	_oval(self, bottom, Vector2(64, 13), Color(blue, 0.6))
	_oval(self, bottom, Vector2(59, 10), Color(SEA, 0.38))
	_oval(self, rim, Vector2(64, 10), Color(Color.WHITE, 0.18))
	_oval(self, rim, Vector2(64, 10), Color(Color.WHITE, 0.7), 2)
	var edge := Vector2(60, 0)
	draw_polygon(PackedVector2Array([surface - edge, surface + edge, bottom + edge, bottom - edge]),
			PackedColorArray([teal, blue.darkened(0.4), ENAMEL, blue.lightened(0.4)]))
	_oval(self, surface, Vector2(60, 10), teal.lightened(0.34))
	_oval(self, surface, Vector2(60, 10), Color.WHITE, 2)
	_oval(self, bottom, Vector2(44, 6), Color(ENAMEL, 0.58))
	# Light fans out from the near rim and pools on the curved glass floor.
	draw_texture_rect(_light, Rect2(surface - Vector2(59, 6), Vector2(118, 126)), false, Color(SEA, 0.7))
	draw_polygon(PackedVector2Array([surface - Vector2(43, 0), surface - Vector2(21, 0),
			bottom + Vector2(39, 0), bottom - Vector2(6, 0)]), PackedColorArray([
			Color(Color.WHITE, 0.33), Color(Color.WHITE, 0.08), Color(Color.WHITE, 0.0), Color(Color.WHITE, 0.0)]))
	draw_texture_rect(_light, Rect2(bottom - Vector2(58, 12), Vector2(116, 24)), false, Color(SEA, 0.85))
	draw_line(from, stone, DARK, 4, true)
	draw_line(from, stone, LIGHT, 2, true)
	draw_circle(from + Vector2.DOWN * 12, 5, LIGHT, false, 2.5, true)
	if picture != null:
		draw_texture_rect(picture, Rect2(stone - Vector2.ONE * 44, Vector2.ONE * 88), false)
	for side: float in [-1, 1]:
		var out := Vector2(64 * side, 0)
		draw_line(rim + out, bottom + out, Color(Color.WHITE, 0.85), 3, true)
		draw_line(surface + out * 0.85, bottom + out * 0.85, Color(Color.WHITE, 0.22), 7, true)
		draw_line(surface + out * 0.85, surface + out * 0.85 + Vector2.DOWN * (40 if side < 0 else 15), Color.WHITE, 3, true)
	_oval(self, bottom + Vector2.DOWN * 2, Vector2(63, 11), Color(Color.WHITE, 0.67), 2)
	for bubble: Vector3 in [Vector3(-42, 30, 4), Vector3(-39, 43, 2), Vector3(40, 71, 5), Vector3(44, 58, 2.5)]:
		var center := surface + Vector2(bubble.x, bubble.y)
		draw_circle(center, bubble.z, Color(Color.WHITE, 0.6), false, 1.5, true)
		draw_circle(center - Vector2.ONE * bubble.z * 0.4, 1.4, Color.WHITE, true, -1, true)
