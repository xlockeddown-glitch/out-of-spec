class_name BurrowPeople
extends StoryPeople
## Slice 515a: Taddy Marrow, the keeper of Burrow End, in the plain look: rounded clay, with the
## colors and the things her modelled body has. The cute look wears CastArt.
## Shapes are in tenths of a metre. Every number is a [PLACEHOLDER].

const IDS: Array[String] = ["taddy"]
const COVER := Color("#2f4a6b")
const MOON := Color("#f0d27a")
const SHADE := Color("#d23a28")
const WOOD := Color("#7a4a30")
## Where the two hands are, up the body and forward: on the notebook, and low at her side.
const BOOK_UP: float = 0.56
const BOOK_AT: float = -2.38
const LAMP_AT := Vector3(2.75, -0.55, -0.95)


func _torso() -> void:
	var cloth: Color = _look["cloth"]
	var knit: Color = cloth.lightened(0.14)
	var tunic: Color = _look["trim"]
	_clay.tube([Vector3(0, _body_m * 0.9, 0), Vector3(0, _body_m + 1.0, 0)], [0.72, 0.66], _look["skin"])
	_wrap(-0.66, 1.0, PI, 0.05, tunic, 0.0, 0.34)
	_wrap(0.92, 1.06, PI, 0.18, tunic.lightened(0.25))
	for up: float in [-0.45, -0.2, 0.05, 0.3]:
		_rivet(_on(up, 0.0, 0.3 - up * 0.15), CREAM, 0.3)
	# The cardigan hangs open: a ribbed hem, a ribbed band up both sides, a soft collar.
	_wrap(-0.55, 0.98, PI - 0.36, 0.2, cloth, PI, 0.42)
	_wrap(-0.56, -0.45, PI - 0.36, 0.64, knit, PI)
	_wrap(0.86, 1.08, PI - 0.5, 0.42, knit, PI)
	for side: float in NpcFigure.SIDES:
		_clay.tube([_on(-0.52, side * 0.34, 0.66), _on(0.2, side * 0.36, 0.44), _on(0.68, side * 0.4, 0.34), _on(0.98, side * 0.9, 0.42)],
			[0.26, 0.27, 0.3, 0.34], knit, 10, Vector2(1.0, 0.6))
		_clay.block(_on(-0.18, side * 0.95, 0.56), Vector3(1.3, 1.2, 0.3), cloth.darkened(0.08), Vector3(0, side * -0.95, 0))
		_clay.block(_on(-0.03, side * 0.95, 0.62), Vector3(1.4, 0.32, 0.42), knit, Vector3(0, side * -0.95, 0))
	# The watch, pinned upside down.
	_clay.block(_on(0.74, 0.78, 0.36), Vector3(0.28, 0.5, 0.14), PENCIL, Vector3(0, -0.78, 0))
	_rivet(_on(0.6, 0.78, 0.4), BRASS, 0.56)
	_clay.ball(_on(0.6, 0.78, 0.56), Vector3(0.38, 0.38, 0.38), CREAM.lightened(0.5), Vector3.ZERO, 10)


## Felt shoes: a soft roll where the others lace their boots.
func _leg(side: float) -> void:
	super(side)
	var foot: float = _foot()
	_clay.hoop(Vector3(0, 1.55, 0.08) * foot, Vector2(1.9, 1.9) * foot, 0.3 * foot, Color(_look["boots"]).lightened(0.25), Vector3(PI * 0.5, 0, 0))


func _arm(i: int) -> void:
	var side: float = NpcFigure.SIDES[i]
	var s: float = _shape["shoulder"]
	var b: float = _body_m
	var cloth: Color = _look["cloth"]
	if i == 0:  # Across her chest, round the notebook.
		var wrist := Vector3(-1.5, b * 0.47, BOOK_AT - 0.2)
		_sleeve(side, [Vector3(side * (s + 0.75), b * 0.36, -0.95), wrist], cloth, 0.74, false, cloth.lightened(0.14), false)
		_open_hand(Vector3(-0.98, b * 0.5, BOOK_AT - 0.42) - _shoulder(side), wrist - _shoulder(side))
	else:  # Down, with the lamp.
		_sleeve(side, [Vector3(side * (s + 0.65), b * 0.38, -0.1), LAMP_AT + Vector3(-0.1, 0.75, 0.3)], cloth, 0.74, false, cloth.lightened(0.14))


## Her left hand lies open on the cover, the fingers round its far edge.
func _open_hand(palm: Vector3, wrist: Vector3) -> void:
	var skin: Color = _look["skin"]
	_clay.tube([wrist, palm], [0.4, 0.42], skin, 12)
	_clay.ball(palm, Vector3(1.15, 1.1, 0.56), skin, Vector3.ZERO, 14)
	for finger: int in 4:
		var up: float = 0.36 - finger * 0.24
		var far: float = [1.15, 1.25, 1.2, 1.02][finger]
		_clay.tube([palm + Vector3(0.2, up, 0), palm + Vector3(0.7, up * 1.1, -0.03), palm + Vector3(far, up * 1.15, 0.1)], [0.17, 0.16, 0.13], skin.lightened(0.03), 8)
	_clay.tube([palm + Vector3(-0.1, 0.3, 0), palm + Vector3(0.12, 0.66, -0.02), palm + Vector3(0.4, 0.86, 0.06)], [0.2, 0.17, 0.14], skin.lightened(0.03), 8)


func _face() -> void:
	super()
	var hair: Color = _look["hair"]
	_eyes(Color("#7a4f30"), 0.22)
	_brows(hair.darkened(0.25), [3.14, 3.14], [2.84, 2.84], 0.12)
	_mouth(1.0, 0.18)
	_cap(hair, Vector3(4.65, 3.95, 4.35), Vector3(0, 2.8, 0.5))
	_clay.ball(Vector3(0, 1.75, 1.2), Vector3(4.2, 3.0, 2.7), hair, Vector3.ZERO, 18)
	for side: float in NpcFigure.SIDES:  # Parted, and drawn back loosely.
		_clay.tube([Vector3(-0.2, 4.3, -0.9), Vector3(side * 1.3, 3.9, -1.35), Vector3(side * 2.15, 2.8, -0.85), Vector3(side * 2.1, 1.7, 0.3)], [0.36, 0.6, 0.6, 0.3], hair.lightened(0.07), 10)
		_clay.tube([Vector3(side * 1.75, 3.2, -1.45), Vector3(side * 2.12, 2.2, -1.4), Vector3(side * 1.9, 1.05, -1.4)], [0.16, 0.22, 0.05], hair.lightened(0.18), 8)
	# The bun, low and to one side, with her pencil through it.
	_clay.ball(Vector3(-0.65, 1.15, 2.45), Vector3(1.9, 1.75, 1.5), hair, Vector3.ZERO, 16)
	_clay.hoop(Vector3(-0.65, 1.15, 2.85), Vector2(1.15, 1.1), 0.24, hair.lightened(0.16))
	_clay.tube([Vector3(-2.0, 1.75, 2.6), Vector3(0.65, 0.65, 2.7)], [0.11, 0.11], BRASS, 6)


func _things(_upper: Node3D, _head: Node3D, arms: Array[Node3D]) -> void:
	var book := Vector3(-0.45, _body_m * BOOK_UP, BOOK_AT)
	_part(arms[0], "NightBook", _book).position = (book - _shoulder(-1.0)) * StoryClay.UNIT_M
	_part(arms[1], "NightLamp", _lamp).position = (LAMP_AT - _shoulder(1.0)) * StoryClay.UNIT_M


func _book() -> void:
	_clay.place = Transform3D(Basis.from_euler(Vector3(0.05, 0, -0.12)), Vector3.ZERO)
	_clay.block(Vector3(0.05, 0, 0), Vector3(1.85, 2.4, 0.4), CREAM.lightened(0.4), Vector3.ZERO, 0.12)
	for deep: float in [-0.22, 0.22]:
		_clay.block(Vector3(0, 0, deep), Vector3(2.0, 2.6, 0.12), COVER, Vector3.ZERO, 0.12)
	_clay.block(Vector3(0.7, 0, 0), Vector3(0.14, 2.66, 0.62), SHADE, Vector3.ZERO, 0.2)
	_clay.ball(Vector3(0.1, 0.72, -0.28), Vector3(0.62, 0.62, 0.12), MOON, Vector3.ZERO, 14)
	_clay.ball(Vector3(-0.08, 0.8, -0.31), Vector3(0.48, 0.48, 0.12), COVER, Vector3.ZERO, 14)
	_clay.place = Transform3D.IDENTITY


## It hangs from its handle, which is where the place of this part is.
func _lamp() -> void:
	_clay.tube([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0)], [0.17, 0.17], WOOD, 8)
	_clay.shine = true
	for side: float in NpcFigure.SIDES:
		_clay.tube([Vector3(side * 0.5, 0, 0), Vector3(side * 0.72, -0.45, 0), Vector3(side * 0.42, -0.95, 0)], [0.07, 0.07, 0.07], BRASS, 6)
	_clay.tube([Vector3(0, -0.88, 0), Vector3(0, -1.06, 0)], [0.46, 0.56], BRASS, 14)
	_clay.tube([Vector3(0, -2.0, 0), Vector3(0, -2.3, 0)], [0.22, 0.3], BRASS, 12)
	_clay.disc(Vector3(0, -2.36, 0), Vector2(0.66, 0.66), 0.16, BRASS)
	_clay.shine = false
	var shade: Array[PackedVector3Array] = []
	for ring: Vector2 in [Vector2(-2.0, 0.98), Vector2(-1.5, 0.78), Vector2(-1.02, 0.5)]:
		var loop := PackedVector3Array()
		for i: int in 20:
			loop.append(Vector3(sin(TAU * i / 20.0) * ring.y, ring.x, -cos(TAU * i / 20.0) * ring.y))
		shade.append(loop)
	_clay.skin(shade, SHADE)
	_clay.hoop(Vector3(0, -2.0, 0), Vector2(1.98, 1.98), 0.08, SHADE.lightened(0.2), Vector3(PI * 0.5, 0, 0))
