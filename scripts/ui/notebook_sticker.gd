class_name NotebookSticker
extends Control
## A small round sticker beside a line in the field notebook: a drawn fish, spider, pot and
## so on for what is found, and a pencilled ring with a question mark for what is not. It
## never tells one unfound thing from another. Every shape and colour is a [PLACEHOLDER].

const INK: Color = Color("#4A3B47")
const PENCIL: Color = Color("#A9A08F")
## Soft paper colours, none of them the lab's teal, amber or red.
const COLOURS: Array[Color] = [Color("#F7C6C0"), Color("#CFE3B4"), Color("#C9D3F2"), Color("#F9DDA6"), Color("#DEC8EC"), Color("#BFE3E6")]

var _kind: StringName
var _found: bool
var _colour: Color


func _init(kind: StringName = &"", found: bool = false, id: String = "", width: float = 54.0) -> void:
	_kind = kind
	_found = found
	_colour = COLOURS[posmod(id.hash(), COLOURS.size())]
	custom_minimum_size = Vector2(width, width)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	# Drawn on a 54 by 54 field, whatever the sticker's size.
	draw_set_transform(size / 2.0, 0.0, Vector2.ONE * size.x / 54.0)
	if not _found:
		for i: int in 12:
			draw_arc(Vector2.ZERO, 22.0, TAU * i / 12.0, TAU * (i + 0.6) / 12.0, 5, PENCIL, 2.0, true)
		draw_arc(Vector2(0, -5), 6.0, PI, TAU + 1.3, 14, PENCIL, 2.5, true)
		draw_line(Vector2(1, 1), Vector2(0, 6), PENCIL, 2.5, true)
		draw_circle(Vector2(0, 11), 1.8, PENCIL)
		return
	draw_circle(Vector2(1.5, 2.5), 25.0, Color(0, 0, 0, 0.14))
	draw_circle(Vector2.ZERO, 25.0, Color.WHITE)
	draw_circle(Vector2.ZERO, 21.5, _colour)
	match _kind:
		&"lamp":
			_oval(Vector2(0, 3), Vector2(10, 12), ScopeTheme.AMBER)
			draw_rect(Rect2(-6, -14, 12, 7), INK)
			_face(Vector2(0, 3), 4.0)
		&"fish":
			_oval(Vector2(-2, 0), Vector2(12, 7.5), _colour.lightened(0.5))
			_shape([Vector2(9, 0), Vector2(17, -7), Vector2(17, 7)])
			_face(Vector2(-7, -1), 0.0)
			draw_arc(Vector2(-1, 0), 5.0, -0.9, 0.9, 8, INK, 1.5, true)
		&"spider":
			for side: float in [-1.0, 1.0]:
				for leg: int in 4:
					var y: float = -5.0 + leg * 3.6
					draw_polyline(PackedVector2Array([Vector2(side * 6, y * 0.6), Vector2(side * 13, y - 5), Vector2(side * 17, y + 3)]), INK, 2.0, true)
			_oval(Vector2(0, -2), Vector2(9.5, 9), _colour.darkened(0.25))
			_face(Vector2(0, -2), 4.0)
		&"pot":
			_shape([Vector2(-13, -2), Vector2(13, -2), Vector2(10, 12), Vector2(-10, 12)])
			draw_line(Vector2(-16, -2), Vector2(16, -2), INK, 3.0, true)
			_face(Vector2(0, 4), 4.0)
			for x: float in [-6.0, 0.0, 6.0]:
				draw_polyline(PackedVector2Array([Vector2(x, -6), Vector2(x + 2, -9), Vector2(x, -12), Vector2(x + 2, -15)]), INK, 1.5, true)
		&"paw":
			_oval(Vector2(0, 5), Vector2(8.5, 7), INK)
			for toe: Vector2 in [Vector2(-11, -2), Vector2(-4.5, -8), Vector2(4.5, -8), Vector2(11, -2)]:
				_oval(toe, Vector2(3.4, 4.4), INK)
		&"heart":
			var heart: Array[Vector2] = []
			for i: int in 28:
				var t: float = TAU * i / 28.0
				heart.append(Vector2(13.0 * pow(sin(t), 3.0), -(11.0 * cos(t) - 4.0 * cos(2.0 * t) - 1.6 * cos(3.0 * t) - 0.8 * cos(4.0 * t))))
			_shape(heart)
			_face(Vector2(0, -2), 4.5)
		&"log":
			_shape([Vector2(-10, -13), Vector2(6, -13), Vector2(11, -8), Vector2(11, 13), Vector2(-10, 13)])
			for y: float in [-6.0, -1.0, 4.0, 9.0]:
				draw_line(Vector2(-6, y), Vector2(3.0 if y == 9.0 else 7.0, y), INK, 1.5, true)
		&"weight":
			draw_circle(Vector2(0, -11), 4.0, INK)
			draw_line(Vector2(0, -8), Vector2(0, -4), INK, 4.0, true)
			_shape([Vector2(-9, -5), Vector2(9, -5), Vector2(11, 12), Vector2(-11, 12)])
			_face(Vector2(0, 3), 4.0)
		&"star":
			var tips: Array[Vector2] = []
			for i: int in 10:
				tips.append(Vector2.UP.rotated(i * PI / 5) * (18 if i % 2 == 0 else 9))
			_shape(tips)
			_face(Vector2.ZERO, 4)
		&"sock":
			for paint: Color in [INK, _colour.lightened(0.6)]:
				var radius: float = 8 if paint == INK else 6
				draw_line(Vector2(-4, -10), Vector2(-4, 7), paint, radius * 2)
				draw_circle(Vector2(-4, 7), radius, paint)
				draw_circle(Vector2(5, 7), radius, paint)
			_oval(Vector2(-4, -10), Vector2(9, 4), _colour)
			_face(Vector2(-3, 1), 3)
		&"castle":
			draw_line(Vector2(0, -2), Vector2(0, -17), INK, 2)
			_shape([Vector2(0, -17), Vector2(10, -14), Vector2(0, -11)])
			_shape([Vector2(-13, 12), Vector2(-11, -6), Vector2(-6, -6), Vector2(-6, -2),
				Vector2(-3, -2), Vector2(-3, -6), Vector2(3, -6), Vector2(3, -2),
				Vector2(6, -2), Vector2(6, -6), Vector2(11, -6), Vector2(13, 12)])
			_face(Vector2(0, 4), 5)
		&"house":
			_shape([Vector2(-11, -1), Vector2(0, -13), Vector2(11, -1), Vector2(11, 12), Vector2(-11, 12)])
			_face(Vector2(0, 3), 4.5)
		&"block":
			_shape([Vector2(-14, -5), Vector2(9, -5), Vector2(9, 9), Vector2(-14, 9)])
			_shape([Vector2(-14, -5), Vector2(-9, -10), Vector2(14, -10), Vector2(9, -5)])
			_shape([Vector2(9, -5), Vector2(14, -10), Vector2(14, 4), Vector2(9, 9)])
			_face(Vector2(-2.5, 1), 4.0)
		&"frame":
			# A small framed picture: the same one beside every chapter, so it names nothing.
			_shape([Vector2(-13, -11), Vector2(13, -11), Vector2(13, 11), Vector2(-13, 11)])
			draw_polyline(PackedVector2Array([Vector2(-9, -7), Vector2(9, -7), Vector2(9, 7), Vector2(-9, 7), Vector2(-9, -7)]), INK, 2.0, true)
			_oval(Vector2(4, -2), Vector2(2.6, 2.6), _colour.lightened(0.85))
			_shape([Vector2(-7, 5), Vector2(-1, 0), Vector2(5, 5)])


func _oval(at: Vector2, half: Vector2, fill: Color) -> void:
	var around: PackedVector2Array = []
	for i: int in 24:
		around.append(at + Vector2(cos(TAU * i / 24.0), sin(TAU * i / 24.0)) * half)
	draw_colored_polygon(around, fill)
	around.append(around[0])
	draw_polyline(around, INK, 2.0, true)


func _shape(points: Array[Vector2]) -> void:
	var around := PackedVector2Array(points)
	draw_colored_polygon(around, _colour.lightened(0.5))
	around.append(around[0])
	draw_polyline(around, INK, 2.0, true)


## Two eyes and a smile. With `apart` 0 it is one eye, seen from the side.
func _face(at: Vector2, apart: float) -> void:
	if apart == 0.0:
		draw_circle(at, 1.8, INK)
		return
	for side: float in [-1.0, 1.0]:
		draw_circle(at + Vector2(side * apart, -1), 1.6, INK)
	draw_arc(at + Vector2(0, 0.5), 2.6, 0.3, PI - 0.3, 8, INK, 1.4, true)
