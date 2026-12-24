class_name BurrowPeople
extends StoryPeople
## Slice 515a: Taddy Marrow, the keeper of Burrow End, for when her model cannot be read (CastArt):
## a simple rounded body of the same size, with the same things in the same hands.
## Shapes are in tenths of a meter. Every number is a [PLACEHOLDER].

const IDS: Array[String] = ["taddy"]
const COVER := Color("#2f4a6b")
const SHADE := Color("#d23a28")
const WOOD := Color("#7a4a30")
## Where the two hands are, up the body and forward: on the notebook, and low at her side.
const BOOK_UP: float = 0.56
const BOOK_AT: float = -2.38
const LAMP_AT := Vector3(2.75, -0.55, -0.95)


func _torso() -> void:
	_clay.tube([Vector3(0, _body_m * 0.9, 0), Vector3(0, _body_m + 1.0, 0)], [0.72, 0.66], _look["skin"])
	_wrap(-0.66, 1.0, PI, 0.05, _look["trim"], 0.0, 0.34)
	_wrap(-0.55, 0.98, PI - 0.36, 0.2, _look["cloth"], PI, 0.42)  # The cardigan hangs open.


func _arm(i: int) -> void:
	var side: float = NpcFigure.SIDES[i]
	var s: float = _shape["shoulder"]
	var b: float = _body_m
	var cloth: Color = _look["cloth"]
	if i == 0:  # Across her chest, round the notebook.
		_sleeve(side, [Vector3(side * (s + 0.75), b * 0.36, -0.95), Vector3(-1.5, b * 0.47, BOOK_AT - 0.2)], cloth, 0.74, false, cloth.lightened(0.14))
	else:  # Down, with the lamp.
		_sleeve(side, [Vector3(side * (s + 0.65), b * 0.38, -0.1), LAMP_AT + Vector3(-0.1, 0.75, 0.3)], cloth, 0.74, false, cloth.lightened(0.14))


func _face() -> void:
	super()
	var hair: Color = _look["hair"]
	_eyes(Color("#7a4f30"), 0.22)
	_mouth(1.0, 0.18)
	_cap(hair, Vector3(4.65, 3.95, 4.35), Vector3(0, 2.8, 0.5))
	_clay.ball(Vector3(-0.65, 1.15, 2.45), Vector3(1.9, 1.75, 1.5), hair, Vector3.ZERO, 16)  # The bun.


func _things(_upper: Node3D, _head: Node3D, arms: Array[Node3D]) -> void:
	var book := Vector3(-0.45, _body_m * BOOK_UP, BOOK_AT)
	_part(arms[0], "NightBook", _book).position = (book - _shoulder(-1.0)) * StoryClay.UNIT_M
	_part(arms[1], "NightLamp", _lamp).position = (LAMP_AT - _shoulder(1.0)) * StoryClay.UNIT_M


func _book() -> void:
	_clay.block(Vector3.ZERO, Vector3(2.0, 2.6, 0.56), COVER, Vector3(0.05, 0, -0.12), 0.12)


## It hangs from its handle, which is where the place of this part is.
func _lamp() -> void:
	_clay.tube([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0)], [0.17, 0.17], WOOD, 8)
	_clay.tube([Vector3.ZERO, Vector3(0, -2.4, 0)], [0.12, 0.3], BRASS, 10)
	_clay.tube([Vector3(0, -1.02, 0), Vector3(0, -2.0, 0)], [0.5, 0.98], SHADE, 16)
