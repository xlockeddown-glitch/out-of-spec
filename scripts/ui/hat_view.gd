class_name HatView
extends Control
## The picture on HatUI's page: nine hats on their shelves, one column for each, in the light of the place
## where this player stands. The light changes the green of a wool and which specks show in it.

const Q := preload("res://scripts/quest/green_hats_quest.gd")
const WIDE := Vector2(776, 176)
## Room above the top shelf for the top row's pompoms.
const HEAD := 8.0
## The height of a picture with no hats to press, which leaves room for longer words and buttons below.
const LOW := 136.0
const DARK := GreenHats.DARK
const CREAM := GreenHats.CREAM
const RING := GreenHats.RING
const WALLS := GreenHats.WALLS
const LIT := GreenHats.LIT
const SHELVES := GreenHats.SHELVES
const GREENS := GreenHats.GREENS
const SPECKS := GreenHats.SPECKS
## Which kind of speck shows: dots, dashes, rings or crosses.
const MARKS: Dictionary[String, Array] = {"lamp": ["dot", "dash"], "day": ["ring", "cross"]}
const SPOTS: Array[Vector2] = [Vector2(-17, -12), Vector2(-5, -20), Vector2(9, -19), Vector2(19, -9), Vector2(-9, -8), Vector2(4, -9)]
const MOVE_S := 0.16

var light := "lamp"
var rows := 2
var value := 0.0
var pair: Array[int] = []
## The hat that has the focus, or -1.
var lit := -1
## Wool lies here in place of the hats.
var wool := false
var bare := false
var tall := WIDE.y
## The row every hat is drawn in, which follows `value`.
var _at: Array[float] = []


func _ready() -> void:
	custom_minimum_size = WIDE
	clip_contents = true
	set_process(false)


func show_hats(now: float, in_rows: int, in_light: String, wrong: Array[int], as_wool: bool, none: bool, low: bool = false) -> void:
	tall = LOW if low else WIDE.y
	custom_minimum_size.y = tall
	var fresh: bool = _at.is_empty() or in_rows != rows or in_light != light or GameSettings.reduced_effects()
	value = now
	rows = in_rows
	light = in_light
	pair = wrong
	wool = as_wool
	bare = none
	_at.resize(Q.count())
	if fresh:
		for hat: int in Q.count():
			_at[hat] = Q.row_of(value, hat)
	set_process(not fresh)
	queue_redraw()


func _process(delta: float) -> void:
	var there := true
	for hat: int in Q.count():
		var to := float(Q.row_of(value, hat))
		_at[hat] = move_toward(_at[hat], to, delta / MOVE_S)
		there = there and _at[hat] == to
	set_process(not there)
	queue_redraw()


# --- Where things are ------------------------------------------------------------

static func column(hat: int) -> Rect2:
	var wide: float = WIDE.x / Q.count()
	return Rect2(hat * wide, 0, wide, WIDE.y)


## The middle of a hat in this row.
func center(hat: int, row: float) -> Vector2:
	return Vector2(column(hat).get_center().x, HEAD + _high() * (row + 1) - 10 - 24 * _big())


## From one shelf down to the next.
func _high() -> float:
	return (tall - HEAD) / rows


func _big() -> float:
	return minf(1.3, (_high() - 3) / 60)


static func hat_at(at: Vector2) -> int:
	return clampi(int(at.x / WIDE.x * Q.count()), 0, Q.count() - 1)


# --- Drawing ---------------------------------------------------------------------

func _card(area: Rect2, tint: Color, round_px: float) -> void:
	var face := StyleBoxFlat.new()
	face.bg_color = tint
	face.set_corner_radius_all(roundi(round_px))
	face.anti_aliasing = true
	draw_style_box(face, area)


func _draw() -> void:
	_card(Rect2(0, 0, WIDE.x, tall), WALLS[light], 14)
	var glow: Color = LIT[light]
	if light == "lamp":
		for i: int in 5:
			draw_circle(Vector2(WIDE.x * 0.5, -40), 330 - i * 50, Color(glow, 0.09), true, -1, true)
	else:
		for i: int in 3:
			var x := 90.0 + i * 250
			draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 110, 0), Vector2(x + 50, tall), Vector2(x - 100, tall)]), Color(glow, 0.3))
	var high := _high()
	for row: int in rows:
		_card(Rect2(8, HEAD + high * (row + 1) - 11, WIDE.x - 16, 9), DARK, 4)
		_card(Rect2(8, HEAD + high * (row + 1) - 12, WIDE.x - 16, 7), SHELVES[light], 3)
	if bare:
		return
	if lit >= 0:
		_card(column(lit).grow_individual(-3, -3, -3, -3), Color(CREAM, 0.22), 12)
	var number_px: int = PhoneZoom.drawn(self, 15, _big())
	for hat: int in Q.count():
		var at := center(hat, _at[hat])
		draw_set_transform(at, 0, Vector2.ONE * _big())
		if wool:
			_ball(Q.look(hat, light))
		else:
			_hat(Q.look(hat, light))
		if number_px == 15:
			_number(hat, at)
		draw_set_transform(Vector2.ZERO)
		if hat in pair:
			draw_arc(at - Vector2(0, 3 * _big()), 31 * _big(), 0, TAU, 40, DARK, 6, true)
			draw_arc(at - Vector2(0, 3 * _big()), 31 * _big(), 0, TAU, 40, RING, 3.5, true)
		if number_px > 15:
			_number_beside(hat, at, number_px)


func _dome(wide: float, tall: float) -> PackedVector2Array:
	var path := PackedVector2Array()
	for i: int in 21:
		var turn := PI + PI * i / 20.0
		path.append(Vector2(cos(turn) * wide, 10 + sin(turn) * tall))
	return path


func _hat(look: int) -> void:
	var green: Color = GREENS[light][look]
	draw_circle(Vector2(0, -27), 9.5, DARK, true, -1, true)
	draw_colored_polygon(_dome(31, 37), DARK)
	draw_colored_polygon(_dome(29, 35), green)
	# Rows of stitches over the top, and the side away from the light.
	for side: int in [-1, 1]:
		for i: int in 2:
			var seam := PackedVector2Array()
			for j: int in 9:
				var up := j / 8.0
				seam.append(Vector2(side * (9 + i * 10) * sqrt(1 - up * up * 0.9), 10 - up * 33))
			draw_polyline(seam, Color(green.darkened(0.18), 0.8), 1.5, true)
	for i: int in 7:
		draw_circle(Vector2(0, -27) + Vector2.from_angle(TAU * i / 7) * 5, 4, CREAM.darkened(0.06 * (i % 2)), true, -1, true)
	draw_circle(Vector2(0, -28), 5, CREAM, true, -1, true)
	for i: int in SPOTS.size():
		_speck(SPOTS[i], look, i)
	_card(Rect2(-35, 4, 70, 18), DARK, 9)
	_card(Rect2(-33, 6, 66, 14), green.lightened(0.16), 7)
	for i: int in 11:
		draw_line(Vector2(-27 + i * 5.4, 8), Vector2(-27 + i * 5.4, 18), Color(green.darkened(0.15), 0.7), 1.4, true)


func _ball(look: int) -> void:
	var green: Color = GREENS[light][look]
	draw_circle(Vector2(0, -5), 27, DARK, true, -1, true)
	draw_circle(Vector2(0, -5), 25, green, true, -1, true)
	for i: int in 4:
		draw_arc(Vector2(-30 + i * 6, 14 + i * 5), 32, -PI * 0.42, -PI * 0.1, 12, green.lightened(0.2), 1.6, true)
	for i: int in 3:
		draw_arc(Vector2(28 - i * 7, 16 + i * 4), 30, -PI * 0.92, -PI * 0.62, 12, green.darkened(0.2), 1.6, true)
	for i: int in SPOTS.size():
		_speck(SPOTS[i] + Vector2(0, 3), look, i)
	draw_polyline(PackedVector2Array([Vector2(16, 15), Vector2(25, 20), Vector2(33, 18), Vector2(37, 21)]), green, 3, true)


func _speck(at: Vector2, look: int, i: int) -> void:
	var tint: Color = SPECKS[light][look]
	match MARKS[light][look]:
		"dot":
			draw_circle(at, 3.3, tint, true, -1, true)
		"dash":
			var way := Vector2.from_angle(0.5 + i % 2 * 0.5) * 5.5
			draw_line(at - way, at + way, tint, 3, true)
		"ring":
			draw_arc(at, 3.8, 0, TAU, 14, tint, 2.1, true)
		"cross":
			for side: int in [-1, 1]:
				draw_line(at + Vector2(-4, -4 * side), at + Vector2(4, 4 * side), tint, 2.4, true)


func _number(hat: int, at: Vector2) -> void:
	_card(Rect2(-11, 4, 22, 18), DARK, 8)
	_card(Rect2(-9.5, 5.5, 19, 15), CREAM, 7)
	var art := Transform2D(0, Vector2.ONE * _big(), 0, at)
	PhoneZoom.paint_word(self, get_theme_default_font(), Vector2(-11, 19), SP811.integer(hat + 1),
		HORIZONTAL_ALIGNMENT_CENTER, 22, 15, DARK, art)


## There is room in the top right of the hat's own column, clear of the stitches and the ring.
func _number_beside(hat: int, at: Vector2, points: int) -> void:
	var px: int = ceili(points * _big())
	var font: Font = get_theme_default_font()
	var words: String = SP811.integer(hat + 1)
	var box: Rect2 = PhoneZoom.word_box(font, words, px, Vector2(0, at.y - 21 * _big()))
	box.position.x = column(hat).end.x - box.size.x - 8
	box.position.y = clampf(box.position.y, 2, size.y - box.size.y - 2)
	_card(box.grow(2), DARK, 6)
	_card(box.grow(1), CREAM, 5)
	PhoneZoom.paint_word(self, font, box.position + Vector2(0, font.get_ascent(px)), words,
		HORIZONTAL_ALIGNMENT_LEFT, -1, px, DARK)
