class_name PuckerPeople
extends RefCounted
## The plain look's rounded body for Odile Brack, lifeguard of Pucker Lake (slice 489). It hangs
## from the same joints as her model, elbows and knees too, so FigurePoses works on both.

const TAG_M: Dictionary[String, float] = {"odile": 1.96}
const HIP_M: float = 0.545

const SKIN := Color("#eda273")
const CHEEK := Color("#e0705a")
const CAP := Color("#f3ece4")
const CAP_SHADE := Color("#d8cbd2")
const HAIR := Color("#dcd8da")
const JACKET := Color("#b94a40")
const CREAM := Color("#ebd5b4")
const TEAL := Color("#1f7f80")
const BLACK := Color("#33313a")
const LENS := Color("#2e9fa3")
const STEEL := Color("#c4c9d0")
const INK := Color("#1e1214")
const GRIP := Vector3(0.045, -0.030, -0.045)  # palm from whistle, see FigurePoses


## Units are 0.1 m, from each joint. Returns the hip's height in meters.
static func build(body: Node3D, upper: Node3D, head: Node3D, arms: Array[Node3D], legs: Array[Node3D]) -> float:
	upper.position = Vector3(0, HIP_M, 0)
	head.position = Vector3(0, 0.505, 0.01)
	for i: int in 2:
		var side: float = NpcFigure.SIDES[i]
		var end: String = "L" if i == 0 else "R"
		var leg: Node3D = _joint(body, "Leg" + end, Vector3(side * 0.10, HIP_M, 0))
		legs.append(leg)
		var thigh := StoryClay.new()
		thigh.tube([Vector3.ZERO, Vector3(0, -1.2, 0)], [1.10, 1.02], TEAL)
		thigh.hoop(Vector3(0, -1.2, 0), Vector2(1.0, 1.0), 0.09, CREAM)
		thigh.tube([Vector3(0, -1.0, 0), Vector3(side * 0.06, -2.45, 0)], [0.9, 0.78], SKIN)
		_part(leg, "Thigh", thigh)
		var shin: Node3D = _joint(leg, "Shin" + end, Vector3(side * 0.006, -0.245, -0.006))
		var calf := StoryClay.new()
		calf.tube([Vector3.ZERO, Vector3(side * 0.04, -2.4, 0.1)], [0.78, 0.56], SKIN)
		calf.ball(Vector3(side * 0.06, -2.62, -0.45), Vector3(1.3, 0.76, 2.2), SKIN)
		_part(shin, "Shin", calf)
		var arm: Node3D = _joint(upper, "Arm" + end, Vector3(side * 0.212, 0.423, 0))
		arms.append(arm)
		var sleeve := StoryClay.new()
		sleeve.tube([Vector3.ZERO, Vector3(side * 0.66, -1.62, 0)], [0.9, 0.82], JACKET)
		sleeve.tube([Vector3(side * 0.56, -1.36, 0), Vector3(side * 0.70, -1.72, 0)], [0.96, 0.96], CREAM)
		_part(arm, "Sleeve", sleeve)
		var fore: Node3D = _joint(arm, "Fore" + end, Vector3(side * 0.078, -0.19, 0))
		var hand := StoryClay.new()
		hand.tube([Vector3.ZERO, Vector3(side * 0.24, -1.72, -0.28)], [0.66, 0.46], SKIN)
		hand.ball(Vector3(side * 0.30, -2.30, -0.36), Vector3(0.72, 1.3, 1.05), SKIN)
		hand.ball(Vector3(side * 0.12, -2.05, -0.86), Vector3(0.40, 0.75, 0.42), SKIN)
		_part(fore, "Hand", hand)
	_torso(upper)
	_face(head)
	return HIP_M


static func _torso(upper: Node3D) -> void:
	var clay := StoryClay.new()
	clay.ball(Vector3(0, 0.3, 0), Vector3(3.9, 2.6, 3.1), TEAL)
	clay.tube([Vector3(0, 0.3, 0), Vector3(0, 3.7, 0)], [1.86, 1.72], TEAL, 14, Vector2(1.0, 0.82))
	clay.tube([Vector3(0, 3.6, 0), Vector3(0, 5.6, 0.1)], [1.1, 0.78], SKIN)
	for side: float in NpcFigure.SIDES:
		clay.block(Vector3(side * 1.55, 1.9, -0.1), Vector3(1.5, 4.8, 3.6), JACKET, Vector3(0, 0, side * 0.03), 0.6)
		clay.ball(Vector3(side * 1.55, 4.1, 0), Vector3(2.0, 1.7, 2.1), JACKET)
		clay.block(Vector3(side * 1.25, 3.9, -1.42), Vector3(1.0, 1.3, 0.4), JACKET.lightened(0.12), Vector3(0.3, 0, side * 0.5), 0.5)
		clay.tube([Vector3(side * 0.95, 4.6, -0.6), Vector3(side * 0.95, 3.4, -1.75), Vector3(side * 0.5, 2.0, -2.0)], [0.08, 0.08, 0.08], BLACK, 5)
	clay.block(Vector3(0, 2.1, 1.35), Vector3(3.9, 5.0, 1.0), JACKET, Vector3.ZERO, 0.6)
	_part(upper, "Torso", clay)
	var glasses := StoryClay.new()
	for side: float in NpcFigure.SIDES:
		glasses.tube([Vector3(side * 0.5, 0.65, -0.35), Vector3(side * 0.5, -0.45, -0.7)], [0.36, 0.48], BLACK, 12)
		glasses.ball(Vector3(side * 0.5, -0.48, -0.72), Vector3(0.78, 0.18, 0.78), LENS, Vector3(-0.3, 0, 0))
	glasses.ball(Vector3(0, 0.1, -0.5), Vector3(0.7, 0.5, 0.4), BLACK)
	_part(upper, "Binoculars", glasses, Vector3(0, 0.17, -0.19))
	var whistle: StoryClay = _whistle()
	for side: float in NpcFigure.SIDES:
		whistle.tube([Vector3(0, -0.18, 0), Vector3(side * 0.62, 0.75, 0.40), Vector3(side * 0.68, 1.05, 1.35)], [0.05, 0.05, 0.05], BLACK, 5)
	_part(upper, "Whistle", whistle, Vector3(0, 0.39, -0.185))


static func _whistle() -> StoryClay:
	var clay := StoryClay.new()
	clay.shine = true
	clay.ball(Vector3(0, -0.38, -0.06), Vector3(0.40, 0.52, 0.52), STEEL)
	clay.block(Vector3(0, -0.62, 0.10), Vector3(0.28, 0.5, 0.2), STEEL)
	return clay


static func _face(head: Node3D) -> void:
	var clay := StoryClay.new()
	clay.ball(Vector3(0, 2.05, 0), Vector3(3.95, 3.6, 3.6), SKIN)
	clay.ball(Vector3(0, 1.62, -1.86), Vector3(0.56, 0.46, 0.5), SKIN.darkened(0.06))
	for side: float in NpcFigure.SIDES:
		clay.ball(Vector3(side * 2.0, 1.5, 0), Vector3(0.6, 1.0, 0.8), SKIN)
		clay.ball(Vector3(side * 1.25, 1.35, -1.32), Vector3(0.75, 0.55, 0.36), CHEEK, Vector3(0, -side * 0.75, 0))
		clay.ball(Vector3(side * 0.72, 1.98, -1.68), Vector3(0.50, 0.64, 0.24), INK, Vector3(0, -side * 0.4, 0))
		clay.ball(Vector3(side * 0.72 - 0.10, 2.12, -1.80), Vector3(0.15, 0.18, 0.10), Color.WHITE)
		clay.ball(Vector3(side * 0.78, 2.66, -1.62), Vector3(0.84, 0.24, 0.26), HAIR, Vector3(0, -side * 0.4, -side * 0.12))
		clay.ball(Vector3(side * 1.72, 2.2, -0.55), Vector3(0.55, 1.3, 1.1), HAIR)
	clay.tube([Vector3(-0.42, 1.10, -1.60), Vector3(0, 0.98, -1.68), Vector3(0.46, 1.16, -1.58)], [0.05, 0.07, 0.05], INK, 5)
	clay.ball(Vector3(0, 1.7, 0.75), Vector3(3.3, 2.2, 2.4), HAIR)
	clay.ball(Vector3(0, 3.35, 0.35), Vector3(4.3, 2.7, 4.2), CAP)
	for i: int in 18:  # the frill
		var turn: float = TAU * i / 18.0
		clay.ball(Vector3(2.12 * cos(turn), 2.72 - 0.42 * sin(turn), 0.18 + 2.0 * sin(turn)), Vector3(0.86, 0.62, 0.86), CAP if i % 2 == 0 else CAP_SHADE)
	_part(head, "Head", clay)
	_part(head, "WhistleUp", _whistle(), Vector3(0, 0.105, -0.245), Vector3(-PI / 2, 0, 0))
	head.get_node("WhistleUp").set_meta("grip", GRIP)


## Slice 465's round thighs swing from the hip; hers also bend at the knee as the foot comes through.
static func walk(legs: Array[Node3D], phase: float) -> void:
	for i: int in 2:
		var shin: Node3D = legs[i].get_node_or_null("ShinL" if i == 0 else "ShinR")
		if shin != null:
			shin.rotation.x = -0.55 * maxf(-NpcFigure.SIDES[i] * cos(phase), 0.0) if phase > 0.0 else 0.0


static func _joint(parent: Node3D, joint_name: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = joint_name
	node.position = at
	parent.add_child(node)
	return node


static func _part(parent: Node3D, part_name: String, clay: StoryClay, at := Vector3.ZERO, turn := Vector3.ZERO) -> void:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = clay.mesh()
	part.position = at
	part.rotation = turn
	parent.add_child(part)
