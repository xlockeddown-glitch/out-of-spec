class_name ElevatorPeople
extends StoryPeople
## Slice 540: Merritt Upshaw, and Aurelia and Leopold Penhallow, in the plain look: rounded clay,
## with the colors and the things their modelled bodies have. The cute look wears CastArt.
## Shapes are in tenths of a metre. Every number is a [PLACEHOLDER].

const IDS: Array[String] = ["merritt", "aurelia", "leopold"]
const GLOVE := Color("#f4efe6")
const PLUM := Color("#7a4068")
const SAGE := Color("#8fa383")
const LINEN := Color("#eadfc9")
const SKIRT := Color("#6b424a")
## Leopold's lap for the towels, and where the book leans: up the body, and forward.
const TOWELS_UP: float = 0.27
const TOWELS_AT: float = -3.45
const BOOK_AT: float = -2.45


## A row of buttons down the front.
func _buttons(round_at: float, ups: Array[float], out: float) -> void:
	for up: float in ups:
		_rivet(_on(up, round_at, out), BRASS, 0.4)


func _torso() -> void:
	var cloth: Color = _look["cloth"]
	var trim: Color = _look["trim"]
	_clay.tube([Vector3(0, _body_m * 0.9, 0), Vector3(0, _body_m + 1.0, 0)], [0.72, 0.66], _look["skin"])
	match _id:
		"merritt":
			_wrap(-0.92, 0.1, PI, 0.06, cloth.darkened(0.08), 0.0, 0.5)  # A long skirt.
			_wrap(-0.92, -0.88, PI, 0.6, trim)
			_wrap(-0.14, 1.0, PI, 0.12, cloth, 0.0, 0.26)
			_wrap(-0.15, -0.11, PI, 0.42, trim)
			_wrap(0.92, 1.1, PI, 0.2, cloth.darkened(0.1))
			_wrap(1.08, 1.12, PI, 0.26, trim)
			_wrap(-0.12, 0.92, 0.07, 0.3, trim, 0.42, 0.2)  # The piping runs beside the buttons.
			_buttons(0.0, [0.36, 0.54, 0.72], 0.2)
			for side: float in NpcFigure.SIDES:
				_wrap(0.85, 0.9, 0.55, 0.32, trim, side * 1.57)
				_clay.block(_on(0.05, side * 0.95, 0.38), Vector3(1.0, 0.42, 0.2), cloth.lightened(0.08), Vector3(0, side * -0.95, 0))
		"aurelia":
			_wrap(-0.78, 0.1, PI, 0.05, SKIRT, 0.0, 0.62)
			_wrap(-0.78, -0.73, PI, 0.68, SKIRT.lightened(0.25))
			_wrap(0.5, 1.0, PI, 0.05, trim)
			_wrap(-0.2, 0.98, PI - 0.32, 0.16, cloth, PI, 0.36)
			_wrap(-0.21, -0.15, PI - 0.3, 0.54, cloth.lightened(0.14), PI)
			_wrap(-0.2, 0.55, 0.34, 0.2, cloth, 0.0, 0.34)
			_wrap(0.94, 1.12, PI, 0.24, trim)
			_buttons(0.0, [0.02, 0.2], 0.48)
			for side: float in NpcFigure.SIDES:  # Wide lapels.
				_clay.tube([_on(0.98, side * 1.1, 0.3), _on(0.8, side * 0.6, 0.36), _on(0.5, side * 0.12, 0.34)], [0.34, 0.5, 0.12], cloth.lightened(0.1), 10, Vector2(1.0, 0.45))
		"leopold":
			_wrap(-0.05, 0.32, PI, 0.0, _look["pants"])
			_clay.ball(Vector3(0, 0.15, 0), Vector3(_shape["hips"] * 1.96, _shape["hips"] * 1.2, _shape["hips"] * 1.58), _look["pants"], Vector3.ZERO, 16)
			_wrap(0.22, 1.0, PI, 0.06, cloth)
			_wrap(0.93, 1.07, PI, 0.3, cloth.lightened(0.12))
			_wrap(-0.5, 0.42, 1.35, 0.32, trim, 0.0, 0.2)
			_wrap(-0.47, -0.43, 1.33, 0.56, SAGE)
			_wrap(0.38, 0.76, 0.62, 0.28, trim)
			_wrap(0.34, 0.41, PI, 0.34, trim.darkened(0.08))
			for side: float in NpcFigure.SIDES:
				_strap(side, PLUM, 0.24)
				_rivet(_on(0.72, side * 0.55, 0.36), BRASS, 0.42)
				_clay.tube([_on(0.38, PI, 0.4), _on(0.48, PI + side * 0.3, 0.55), _on(0.36, PI + side * 0.36, 0.5), _on(0.38, PI, 0.4)], [0.16, 0.24, 0.2, 0.14], trim, 8)
				_clay.tube([_on(0.38, PI, 0.42), _on(0.14, PI + side * 0.14, 0.5)], [0.16, 0.22], trim, 8, Vector2(1.0, 0.5))
			for patch: Array in [[0.0, -0.5, 1.15, SAGE], [-0.24, -0.12, 0.8, PLUM], [-0.2, 0.62, 0.75, SAGE.lightened(0.2)]]:
				_clay.block(_on(patch[0], patch[1], 0.5), Vector3(patch[2], patch[2], 0.16), patch[3], Vector3(0, -float(patch[1]), 0.12))


## Slippers: a fleece ring where the others lace their boots.
func _leg(side: float) -> void:
	super(side)
	if _id == "leopold":
		var foot: float = _foot()
		_clay.hoop(Vector3(0, 1.62, 0.08) * foot, Vector2(1.95, 1.95) * foot, 0.34 * foot, LINEN.lightened(0.3), Vector3(PI * 0.5, 0, 0))


func _hand(at: Vector3, along: Vector3, side: float) -> void:
	if _id != "merritt":
		super(at, along, side)
		return
	var bare: Color = _look["skin"]
	_look = _look.merged({"skin": GLOVE}, true)
	super(at, along, side)
	_look = _look.merged({"skin": bare}, true)


func _arm(i: int) -> void:
	var side: float = NpcFigure.SIDES[i]
	var s: float = _shape["shoulder"]
	var b: float = _body_m
	var cloth: Color = _look["cloth"]
	match _id:
		"merritt":  # Hands folded at the waist.
			_sleeve(side, [Vector3(side * (s + 0.72), b * 0.4, -0.45), Vector3(side * 0.85, b * (0.2 if i == 0 else 0.25), -2.0 - 0.25 * i)], cloth, 0.66, false, _look["trim"])
		"aurelia":  # Both arms across the book.
			_sleeve(side, [Vector3(side * (s + 0.7), b * 0.36, -1.0), Vector3(side * 0.85, b * (0.34 if i == 0 else 0.56), BOOK_AT - 0.35)], cloth, 0.74, false, _look["trim"])
		"leopold":  # A tray for the towels.
			_sleeve(side, [Vector3(side * (s + 0.75), b * 0.38, -0.8), Vector3(side * 1.25, b * TOWELS_UP - 0.75, TOWELS_AT + 0.75)], cloth, 0.98, true, cloth.lightened(0.12))


func _face() -> void:
	super()
	var hair: Color = _look["hair"]
	match _id:
		"merritt":
			_eyes(Color("#4a3a3a"), 0.18)
			_brows(hair.darkened(0.3), [2.86, 3.02], [2.86, 3.06], 0.13)  # One of them knows something.
			_mouth(1.05, 0.16, 0.05)
			_cap(hair, Vector3(4.75, 4.1, 4.4), Vector3(0, 2.7, 0.5))
			_clay.ball(Vector3(0, 1.45, 0.95), Vector3(4.6, 3.1, 3.2), hair, Vector3.ZERO, 18)
			for side: float in NpcFigure.SIDES:
				_clay.tube([Vector3(side * 1.4, 4.0, -0.9), Vector3(side * 2.3, 2.6, -0.8), Vector3(side * 2.35, 1.1, -0.7), Vector3(side * 1.85, 0.05, -0.9)], [0.5, 0.64, 0.66, 0.2], hair.lightened(0.05), 10)
			for lock: Array in [[1.0, 0.0], [0.1, 0.06], [-0.8, 0.1]]:  # Swept over from one side.
				_clay.tube([Vector3(1.4, 4.2, -0.9), _at_face(lock[0] * 0.9, 3.6, 0.26).origin, _at_face(lock[0] - 0.75, 2.98, 0.2).origin], [0.5, 0.6, 0.16], hair.lightened(lock[1]), 9)
		"aurelia":
			_eyes(Color("#3f7f7c"))
			_brows(hair.darkened(0.25), [3.0, 3.0], [2.94, 2.94], 0.12)
			_mouth(1.2, 0.24)
			_cap(hair, Vector3(4.6, 3.9, 4.3), Vector3(0, 2.8, 0.5))
			_locks(58, hair, CURL, [0.62, 0.66, 0.6, 0.46, 0.14], -0.45, 11)
			for side: float in NpcFigure.SIDES:
				_clay.shine = true
				_clay.hoop(_at_face(side * 0.8, 1.52, 0.34).origin, Vector2(1.3, 0.8), 0.08, BRASS, Vector3(0, side * -0.3, 0))
				_clay.tube([Vector3(side * 1.42, 1.62, -1.72), Vector3(side * 2.2, 1.75, 0.0)], [0.06, 0.06], BRASS, 6)
				_clay.tube([Vector3(side * 1.55, 1.6, -1.72), Vector3(side * 2.05, 0.7, -1.5), Vector3(side * 2.1, -0.1, -0.9), Vector3(side * 1.7, 0.2, 0.6)], [0.07, 0.07, 0.07, 0.07], BRASS, 6)
				_clay.ball(Vector3(side * 2.42, 1.1, -0.1), Vector3.ONE * 0.42, CREAM.lightened(0.5), Vector3.ZERO, 10)
				_clay.shine = false
			_clay.tube([Vector3(-0.2, 1.6, -2.42), Vector3(0.2, 1.6, -2.42)], [0.07, 0.07], BRASS, 6)
		"leopold":
			_eyes(Color("#6b4a30"))
			_brows(hair, [3.16, 3.16], [2.94, 2.94], 0.24)
			_clay.ball(_at_face(0, 1.55, 0.14).origin, Vector3(0.82, 0.7, 0.7), Color("#e0806a"), Vector3.ZERO, 12)
			_laugh(0.8, 0.4, 0.66)
			for side: float in NpcFigure.SIDES:
				_clay.tube([_at_face(0.0, 1.12, 0.3).origin, _at_face(side * 0.7, 1.0, 0.38).origin, _at_face(side * 1.45, 1.34, 0.26).origin], [0.32, 0.42, 0.08], hair, 9)
				for i: int in 7:  # Curls over the ears and round the back; nothing on top.
					var a: float = side * (1.25 + i * 0.29)
					var out := Vector3(sin(a), 0, -cos(a))
					for low: float in [0.0, 0.95]:
						var at: Vector3 = Vector3(0, 2.75 - low, 0.2) + out * Vector3(2.1, 0, 1.85)
						_clay.tube([at, at + out * 0.5 + Vector3(0, 0.45, 0), at + out * 0.75 + Vector3(0, -0.2, 0), at + out * 0.35 + Vector3(0, -0.5, 0)], [0.42, 0.46, 0.4, 0.14], hair.lightened(0.05 * (i % 2)), 8)
			_clay.tube([Vector3(0.1, 4.1, 0), Vector3(0.12, 4.5, -0.05), Vector3(0.45, 4.55, -0.2)], [0.06, 0.05, 0.03], hair, 6)


func _things(upper: Node3D, head: Node3D, _arms: Array[Node3D]) -> void:
	match _id:
		"merritt":
			_on_head(_part(head, "PillboxCap", _pillbox))
		"aurelia":
			_part(upper, "GuestBook", _book).position = Vector3(0, _body_m * 0.5, BOOK_AT) * StoryClay.UNIT_M
		"leopold":
			_part(upper, "Towels", _towels).position = Vector3(0, _body_m * TOWELS_UP, TOWELS_AT) * StoryClay.UNIT_M


func _pillbox() -> void:
	var cloth: Color = _look["cloth"]
	var trim: Color = _look["trim"]
	_clay.place = Transform3D(Basis.from_euler(Vector3(-0.06, 0, -0.17)), Vector3(0.35, 4.55, -0.1))
	_clay.disc(Vector3(0, 0.4, 0), Vector2(1.62, 1.56), 1.05, cloth)
	for up: float in [0.0, 0.86]:
		_clay.hoop(Vector3(0, up, 0), Vector2(3.3, 3.18), 0.1, trim, Vector3(PI * 0.5, 0, 0), 24)
	_clay.shine = true
	_clay.ball(Vector3(0, 0.42, -1.62), Vector3(0.78, 0.78, 0.3), BRASS, Vector3.ZERO, 14)
	_clay.shine = false
	_clay.place = Transform3D.IDENTITY


func _book() -> void:
	var cover := Color("#5c2f52")
	_clay.place = Transform3D(Basis.from_euler(Vector3(0.05, 0, 0.09)), Vector3.ZERO)
	_clay.block(Vector3(0.06, 0, 0), Vector3(2.55, 3.15, 0.5), CREAM.lightened(0.4), Vector3.ZERO, 0.12)
	for deep: float in [-0.28, 0.28]:
		_clay.block(Vector3(0, 0, deep), Vector3(2.75, 3.4, 0.14), cover, Vector3.ZERO, 0.12)
	_clay.tube([Vector3(-1.32, -1.65, 0), Vector3(-1.32, 1.65, 0)], [0.34, 0.34], cover.darkened(0.12), 10)
	_clay.shine = true
	for side: float in NpcFigure.SIDES:
		_clay.block(Vector3(side * 1.18, 1.5, -0.3), Vector3(0.45, 0.45, 0.2), BRASS, Vector3.ZERO, 0.3)
	_clay.hoop(Vector3(0.1, 1.0, -0.36), Vector2(0.6, 0.6), 0.06, BRASS)
	_clay.shine = false
	_clay.tube([Vector3(0.5, -1.5, 0), Vector3(0.55, -2.0, -0.1), Vector3(0.45, -2.35, -0.05)], [0.12, 0.12, 0.05], PENCIL, 6, Vector2(1.0, 0.4))
	_clay.place = Transform3D.IDENTITY


## Four folded, and one too many over the top.
func _towels() -> void:
	var colors: Array[Color] = [LINEN, SAGE, LINEN.lightened(0.3), SAGE.lightened(0.18)]
	for i: int in colors.size():
		var up: float = 0.25 + i * 0.48
		var turn := Vector3(0, 0.05 if i % 2 == 0 else -0.05, 0)
		for half: float in [-0.12, 0.12]:
			_clay.block(Vector3(0, up + half, 0), Vector3(2.7, 0.27, 1.75), colors[i], turn, 0.35)
		for side: float in NpcFigure.SIDES:
			_clay.block(Vector3(side * 0.85, up, 0), Vector3(0.18, 0.5, 1.8), PLUM if i % 2 == 0 else SAGE.darkened(0.25), turn, 0.35)
	var loops: Array[PackedVector3Array] = []
	for step: Array in [[-1.15, 2.2, 1.0], [-0.4, 2.36, 1.0], [0.6, 2.3, 1.0], [1.35, 2.18, 1.03], [1.62, 1.75, 1.06], [1.6, 1.2, 1.08], [1.72, 0.7, 1.12]]:
		var loop := PackedVector3Array()
		var way := Vector2(1, 0) if float(step[0]) < 1.4 else Vector2(0, -1)
		for face: float in [0.08, -0.08]:
			for i: int in 6:
				var z: float = (i - 2.5) / 2.5 * 0.82 * float(step[2]) * signf(face)
				loop.append(Vector3(float(step[0]) - way.y * face, float(step[1]) + way.x * face, z))
		loops.append(loop)
	_clay.skin(loops, LINEN.lightened(0.45))
	_clay.block(Vector3(1.68, 0.98, 0), Vector3(0.24, 0.2, 1.84), PLUM, Vector3.ZERO, 0.35)
