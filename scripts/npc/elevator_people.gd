class_name ElevatorPeople
extends StoryPeople
## Slice 540: Merritt Upshaw, and Aurelia and Leopold Penhallow, for when a model of theirs cannot
## be read (CastArt): a simple rounded body of the same size, with the same things in the same places.
## Shapes are in tenths of a meter. Every number is a [PLACEHOLDER].

const IDS: Array[String] = ["merritt", "aurelia", "leopold"]
const PLUM := Color("#7a4068")
const SAGE := Color("#8fa383")
const LINEN := Color("#eadfc9")
const SKIRT := Color("#6b424a")
## Leopold's lap for the towels, and where the book leans: up the body, and forward.
const TOWELS_UP: float = 0.27
const TOWELS_AT: float = -3.45
const BOOK_AT: float = -2.45


func _torso() -> void:
	var cloth: Color = _look["cloth"]
	var trim: Color = _look["trim"]
	_clay.tube([Vector3(0, _body_m * 0.9, 0), Vector3(0, _body_m + 1.0, 0)], [0.72, 0.66], _look["skin"])
	match _id:
		"merritt":
			_wrap(-0.92, 0.1, PI, 0.06, cloth.darkened(0.08), 0.0, 0.5)  # A long skirt.
			_wrap(-0.14, 1.1, PI, 0.12, cloth, 0.0, 0.26)
			_wrap(-0.15, -0.11, PI, 0.42, trim)
		"aurelia":
			_wrap(-0.78, 0.1, PI, 0.05, SKIRT, 0.0, 0.62)
			_wrap(0.5, 1.0, PI, 0.05, trim)
			_wrap(-0.2, 0.98, PI - 0.32, 0.16, cloth, PI, 0.36)
			_wrap(-0.2, 0.55, 0.34, 0.2, cloth, 0.0, 0.34)
		"leopold":
			_wrap(-0.05, 0.32, PI, 0.0, _look["pants"])
			_clay.ball(Vector3(0, 0.15, 0), Vector3(_shape["hips"] * 1.96, _shape["hips"] * 1.2, _shape["hips"] * 1.58), _look["pants"], Vector3.ZERO, 16)
			_wrap(0.22, 1.0, PI, 0.06, cloth)
			_wrap(-0.5, 0.42, 1.35, 0.32, trim, 0.0, 0.2)
			_wrap(0.38, 0.76, 0.62, 0.28, trim)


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
	_eyes(Color("#4a3a3a"))
	_mouth(1.05, 0.2)
	match _id:
		"merritt":
			_cap(hair, Vector3(4.75, 4.1, 4.4), Vector3(0, 2.7, 0.5))
		"aurelia":
			_cap(hair, Vector3(4.9, 4.4, 4.6), Vector3(0, 2.9, 0.5))
			_clay.ball(Vector3(0, 4.7, 0.6), Vector3(4.0, 2.9, 3.8), hair)  # Piled up high.
		"leopold":  # One hair on top.
			_clay.tube([Vector3(0.1, 4.1, 0), Vector3(0.12, 4.5, -0.05), Vector3(0.45, 4.55, -0.2)], [0.06, 0.05, 0.03], hair, 6)
			for side: float in NpcFigure.SIDES:
				_clay.ball(Vector3(side * 2.05, 2.4, 0.5), Vector3(1.0, 1.9, 2.4), hair)
				_clay.ball(_at_face(side * 0.6, 1.4, 0.26).origin, Vector3(1.2, 0.5, 0.5), hair)


func _things(upper: Node3D, head: Node3D, _arms: Array[Node3D]) -> void:
	match _id:
		"merritt":
			_on_head(_part(head, "PillboxCap", _pillbox))
		"aurelia":
			_part(upper, "GuestBook", _book).position = Vector3(0, _body_m * 0.5, BOOK_AT) * StoryClay.UNIT_M
		"leopold":
			_part(upper, "Towels", _towels).position = Vector3(0, _body_m * TOWELS_UP, TOWELS_AT) * StoryClay.UNIT_M


func _pillbox() -> void:
	_clay.place = Transform3D(Basis.from_euler(Vector3(-0.06, 0, -0.17)), Vector3(0.35, 4.55, -0.1))
	_clay.disc(Vector3(0, 0.4, 0), Vector2(1.62, 1.56), 1.05, _look["cloth"])
	_clay.place = Transform3D.IDENTITY


func _book() -> void:
	_clay.block(Vector3.ZERO, Vector3(2.75, 3.4, 0.7), PLUM, Vector3(0.05, 0, 0.09), 0.12)


func _towels() -> void:
	for i: int in 4:
		_clay.block(Vector3(0, 0.25 + i * 0.48, 0), Vector3(2.7, 0.5, 1.75), LINEN if i % 2 == 0 else SAGE, Vector3.ZERO, 0.35)
