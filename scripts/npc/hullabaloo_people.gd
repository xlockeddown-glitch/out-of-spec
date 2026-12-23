class_name HullabalooPeople
extends RefCounted
## Stand-in rounded bodies for Fizz and Otto (slice 430 part 2) with StoryClay. The finished
## models come from the art lane. Units are 0.1 m. The tags sit just above the heads.

const FIZZ_QUIFF := Color("#c8601f")
const FIZZ_SKIN := Color("#f0c4a0")
const FIZZ_JACKET := Color("#e0a421")
const FIZZ_LAPEL := Color("#d62f8b")
const FIZZ_BOW := Color("#1f8f86")
const FIZZ_PANTS := Color("#7a3fa0")
const FIZZ_BOOTS := Color("#f4cf2a")
const OTTO_SKIN := Color("#8a573b")
const OTTO_HAIR := Color("#c9ccd6")
const OTTO_BAND := Color("#e0a421")
const OTTO_COAT := Color("#f2efe6")
const OTTO_SCARF := Color("#d62f8b")
const OTTO_SHIRT := Color("#e0a421")
const OTTO_PANTS := Color("#1f8f86")
const OTTO_BOOTS := Color("#4a3a35")
const GLASS := Color("#2a2a35")
const RED := Color("#cc2338")
## Where the tag floats over each head, m.
const TAG_M: Dictionary[String, float] = { "fizz": 1.88, "otto": 1.62, "pru": 1.84 }


static func build(id: String, body: Node3D, upper: Node3D, head: Node3D, arms: Array[Node3D], legs: Array[Node3D]) -> void:
	if id == "pru":
		_pru(body, upper, head, arms, legs)
		return
	var is_fizz: bool = id == "fizz"
	# The figure keeps the hips at 3 units; the body is raised so the legs reach the ground.
	var lift: float = 2.0 if is_fizz else 0.6
	var torso_h: float = 4.7 if is_fizz else 3.8
	var head_h: float = 3.3 if is_fizz else 2.8
	var skin: Color = FIZZ_SKIN if is_fizz else OTTO_SKIN
	var pants: Color = FIZZ_PANTS if is_fizz else OTTO_PANTS
	var boots: Color = FIZZ_BOOTS if is_fizz else OTTO_BOOTS
	var sleeve: Color = FIZZ_JACKET if is_fizz else OTTO_COAT
	body.position.y = lift * StoryClay.UNIT_M
	head.position = Vector3(0.0, torso_h + 0.3, 0.0) * StoryClay.UNIT_M

	for i: int in 2:
		var side: float = NpcFigure.SIDES[i]
		var leg := _joint(body, "LegL" if i == 0 else "LegR", Vector3(side * 1.0, 0.0, 0.0))
		legs.append(leg)
		var leg_clay := StoryClay.new()
		leg_clay.tube([Vector3(0.0, 3.4, 0.0), Vector3(0.0, -lift + 1.3, 0.0)], [1.25, 1.05], pants)
		leg_clay.ball(Vector3(0.0, -lift + 0.75, -0.35), Vector3(2.5, 1.6, 3.2), boots)
		_attach(leg, "Leg%d" % i, leg_clay.mesh())

		var arm := _joint(upper, "ArmL" if i == 0 else "ArmR", Vector3(side * 2.35, torso_h - 0.7, 0.0))
		arms.append(arm)
		var arm_clay := StoryClay.new()
		var arm_len: float = 3.7 if is_fizz else 3.3
		arm_clay.tube([Vector3.ZERO, Vector3(0.0, -arm_len, 0.0)], [0.95, 0.8], sleeve)
		arm_clay.ball(Vector3(0.0, -arm_len - 0.4, 0.0), Vector3.ONE * 1.3, skin)
		_attach(arm, "Arm%d" % i, arm_clay.mesh())

	var torso := StoryClay.new()
	var face := StoryClay.new()
	face.shine = true
	face.ball(Vector3(0.0, head_h * 0.5, 0.0), Vector3(3.0, head_h, 2.8), skin)
	for side: float in NpcFigure.SIDES:
		face.ball(Vector3(side * 0.62, head_h * 0.52, -1.3), Vector3(0.36, 0.46, 0.22), NpcFigure.DARK)
	torso.tube([Vector3(0.0, torso_h + 0.4, 0.0), Vector3(0.0, torso_h - 0.3, 0.0)], [0.75, 0.8], skin)
	if is_fizz:
		torso.tube([Vector3(0.0, -0.8, 0.0), Vector3(0.0, torso_h - 0.5, 0.0)], [2.3, 2.2], FIZZ_JACKET)
		torso.ball(Vector3(-0.9, torso_h * 0.5, -1.35), Vector3(1.0, torso_h * 0.85, 1.4), FIZZ_LAPEL)
		torso.ball(Vector3(0.9, torso_h * 0.5, -1.35), Vector3(1.0, torso_h * 0.85, 1.4), FIZZ_LAPEL)
		torso.ball(Vector3(-0.6, torso_h - 0.55, -1.5), Vector3(1.1, 0.8, 0.7), FIZZ_BOW)
		torso.ball(Vector3(0.6, torso_h - 0.55, -1.5), Vector3(1.1, 0.8, 0.7), FIZZ_BOW)
		torso.ball(Vector3(0.0, torso_h - 0.55, -1.6), Vector3(0.6, 0.6, 0.6), FIZZ_BOW)
		# A ginger quiff swept up at the front.
		face.ball(Vector3(0.0, head_h * 0.85, 0.15), Vector3(3.1, head_h * 0.5, 2.9), FIZZ_QUIFF)
		face.ball(Vector3(0.0, head_h + 0.35, -0.8), Vector3(2.4, 1.3, 1.9), FIZZ_QUIFF, Vector3(-0.4, 0.0, 0.0))
		var box_clay := StoryClay.new()
		box_clay.block(Vector3(0.0, -4.3, -1.5), Vector3(2.6, 2.0, 2.2), FIZZ_BOW)
		box_clay.block(Vector3(0.0, -4.3, -2.65), Vector3(1.1, 1.1, 0.25), FIZZ_JACKET, Vector3(0.0, 0.0, PI * 0.25))
		box_clay.block(Vector3(0.0, -4.3, -2.65), Vector3(1.1, 1.1, 0.25), FIZZ_JACKET)
		_attach(arms[1], "StarredBox", box_clay.mesh())
	else:
		torso.ball(Vector3(0.0, torso_h * 0.75, -1.2), Vector3(2.4, torso_h * 0.5, 1.4), OTTO_SHIRT)
		torso.tube([Vector3(0.0, -3.0, 0.0), Vector3(0.0, torso_h - 0.4, 0.0)], [2.5, 2.1], OTTO_COAT)
		torso.ball(Vector3(0.0, torso_h - 0.45, -0.5), Vector3(2.5, 0.9, 2.2), OTTO_SCARF)
		torso.ball(Vector3(0.0, torso_h - 1.3, -1.7), Vector3(0.9, 1.1, 0.5), OTTO_SCARF)
		# A silver bun with a mustard hairband, and big round glasses.
		face.ball(Vector3(0.0, head_h * 0.82, 0.25), Vector3(3.1, head_h * 0.5, 2.9), OTTO_HAIR)
		face.ball(Vector3(0.0, head_h + 0.45, 0.4), Vector3(1.9, 1.5, 1.9), OTTO_HAIR)
		face.hoop(Vector3(0.0, head_h * 0.8, 0.0), Vector2(3.2, 3.0), 0.16, OTTO_BAND, Vector3(PI * 0.5, 0.0, 0.0))
		for side: float in NpcFigure.SIDES:
			face.hoop(Vector3(side * 0.85, head_h * 0.52, -1.45), Vector2(1.25, 1.25), 0.1, GLASS)
		face.tube([Vector3(-0.2, head_h * 0.54, -1.5), Vector3(0.2, head_h * 0.54, -1.5)], [0.07, 0.07], GLASS, 4)
		var therm_clay := StoryClay.new()
		therm_clay.tube([Vector3(0.0, -3.7, -0.6), Vector3(0.0, -0.8, -1.2)], [0.3, 0.26], OTTO_COAT)
		therm_clay.tube([Vector3(0.0, -3.6, -0.65), Vector3(0.0, -1.9, -1.0)], [0.12, 0.12], RED, 5)
		therm_clay.ball(Vector3(0.0, -3.8, -0.6), Vector3.ONE * 0.8, RED)
		_attach(arms[1], "Thermometer", therm_clay.mesh())
	_attach(upper, "Torso", torso.mesh())
	_attach(head, "Face", face.mesh())


static func _joint(parent: Node3D, part: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = part
	node.position = at * StoryClay.UNIT_M
	parent.add_child(node)
	return node


static func _attach(parent: Node3D, part: String, mesh: ArrayMesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = part
	node.mesh = mesh
	parent.add_child(node)
	return node


## Pru's plum bob, sea-green smock and the ruler she takes everywhere.
static func _pru(body: Node3D, upper: Node3D, head: Node3D, arms: Array[Node3D], legs: Array[Node3D]) -> void:
	var skin := Color("#be795d")
	var plum := Color("#512f54")
	var green := Color("#358f84")
	body.position.y = 2.6 * StoryClay.UNIT_M
	head.position.y = 5.5 * StoryClay.UNIT_M
	var face := StoryClay.new()
	face.shine = true
	face.ball(Vector3(0, 2, 0.45), Vector3(4.4, 4.5, 3.6), plum)
	face.ball(Vector3(0, 1.9, -0.45), Vector3(3.9, 3.9, 3.5), skin)
	face.ball(Vector3(-0.5, 3.6, -1), Vector3(3.6, 1.5, 2.3), plum, Vector3(0, 0, 0.22))
	face.ball(Vector3(1.1, 4.55, 0), Vector3.ONE * 1.65, plum)
	var coat := StoryClay.new()
	coat.tube([Vector3(0, -1.4, 0), Vector3(0, 4.7, 0)], [2.7, 2.1], green)
	coat.ball(Vector3(0, 4.9, 0), Vector3(4.2, 1.9, 4.2), green)
	for i: int in 2:
		var side: float = NpcFigure.SIDES[i]
		face.ball(Vector3(side * 0.8, 1.9, -2.04), Vector3(0.38, 0.55, 0.22), NpcFigure.DARK)
		coat.ball(Vector3(side * 0.85, 4.7, -1.85), Vector3(1.9, 1.2, 0.8), NpcFigure.CREAM)
		var leg := _joint(body, "LegL" if i == 0 else "LegR", Vector3(side * 1.1, 0, 0))
		legs.append(leg)
		var trouser := StoryClay.new()
		trouser.tube([Vector3.UP * 3, Vector3.DOWN * 1.4], [1.1, 0.95], plum)
		trouser.ball(Vector3(0, -1.8, -0.35), Vector3(2.2, 1.6, 3), NpcFigure.MUSTARD)
		_attach(leg, "Shoe", trouser.mesh())
		var arm := _joint(upper, "ArmL" if i == 0 else "ArmR", Vector3(side * 2.4, 4, 0))
		arms.append(arm)
		var sleeve := StoryClay.new()
		sleeve.ball(Vector3(0, -1.7, 0), Vector3(2, 5.1, 2), green)
		sleeve.ball(Vector3(0, -4, -0.25), Vector3.ONE * 1.55, skin)
		_attach(arm, "Sleeve", sleeve.mesh())
	_attach(head, "Face", face.mesh())
	_attach(upper, "Smock", coat.mesh())
	var brass := StoryClay.new()
	brass.block(Vector3(0, -3, -1), Vector3(0.85, 9, 0.22), NpcFigure.BRASS)
	for i: int in 17:
		brass.block(Vector3(0.16, -7 + i * 0.5, -1.13), Vector3(0.5 if i % 4 == 0 else 0.25, 0.07, 0.06), plum)
	_attach(arms[1], "Kerning", brass.mesh())
