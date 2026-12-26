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
const PRU_SKIN := Color("#a5603c")
const PRU_HAIR := Color("#3a2740")
const PRU_SUIT := Color("#a3bfa0")
const PRU_PINK := Color("#d62f8b")
const PRU_YELLOW := Color("#f4cf2a")
const PRU_TEAL := Color("#1f8f86")
const PRU_BOOT := Color("#6b2a5a")
const PRU_WOOD := Color("#d89a56")
const PRU_LEATHER := Color("#6e4128")
## How far the ruler on her back leans, rad.
const PRU_SLANT: float = -0.42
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
	body.position.y = 0.9 * StoryClay.UNIT_M
	head.position.y = 5.5 * StoryClay.UNIT_M
	var face := StoryClay.new()
	face.shine = true
	face.ball(Vector3(0, 2.2, 0.55), Vector3(4.9, 4.7, 4.0), PRU_HAIR)
	face.ball(Vector3(0, 1.9, -0.45), Vector3(3.9, 3.9, 3.5), PRU_SKIN)
	face.ball(Vector3(0, 1.55, -2.2), Vector3(0.55, 0.45, 0.45), PRU_SKIN)
	face.ball(Vector3(0, 0.95, -2.02), Vector3(0.95, 0.38, 0.3), NpcFigure.CREAM)
	var suit := StoryClay.new()
	suit.tube([Vector3(0, -1.2, 0), Vector3(0, 1.0, 0), Vector3(0, 4.7, 0)], [2.5, 2.75, 1.9], PRU_SUIT, 14)
	suit.tube([Vector3(0, 0.55, 0), Vector3(0, 1.05, 0)], [2.85, 2.85], PRU_LEATHER, 14)
	suit.ball(Vector3(0, 5.0, -0.1), Vector3(4.0, 1.5, 3.7), PRU_PINK)
	# The loose end of the scarf, with its fringe.
	suit.tube([Vector3(1.5, 4.8, 1.2), Vector3(2.8, 3.6, 2.0), Vector3(3.6, 2.0, 2.2)], [0.55, 0.6, 0.65], PRU_PINK)
	for i: int in 3:
		suit.tube([Vector3(3.3 + i * 0.35, 2.1, 2.2), Vector3(3.5 + i * 0.45, 1.2, 2.3)], [0.2, 0.08], PRU_PINK, 6)
	for i: int in 2:
		var side: float = NpcFigure.SIDES[i]
		# Locks to the shoulder, a parted fringe, a pencil behind each ear and a gold earring.
		face.tube([Vector3(side * 1.6, 3.6, -0.6), Vector3(side * 2.35, 2.0, -0.5), Vector3(side * 2.2, 0.1, -0.3)], [0.7, 0.75, 0.3], PRU_HAIR)
		face.ball(Vector3(side * 1.05, 3.65, -1.35), Vector3(2.4, 1.1, 1.7), PRU_HAIR, Vector3(0, 0, -side * 0.45))
		face.tube([Vector3(side * 1.7, 2.35, -1.3), Vector3(side * 3.1, 3.0, -1.1)], [0.2, 0.2], PRU_YELLOW, 6)
		face.ball(Vector3(side * 3.2, 3.05, -1.09), Vector3.ONE * 0.42, PRU_PINK if side < 0.0 else NpcFigure.DARK)
		face.ball(Vector3(side * 1.95, 0.75, -1.25), Vector3.ONE * 0.5, NpcFigure.BRASS)
		face.ball(Vector3(side * 0.8, 2.0, -2.02), Vector3(0.95, 1.1, 0.35), NpcFigure.CREAM)
		face.ball(Vector3(side * 0.74, 1.98, -2.17), Vector3(0.52, 0.68, 0.24), NpcFigure.DARK)
		face.ball(Vector3(side * 0.82, 2.88, -2.0), Vector3(0.95, 0.24, 0.3), PRU_HAIR, Vector3(0, 0, -side * 0.35))
		var leg := _joint(body, "LegL" if i == 0 else "LegR", Vector3(side * 1.35, 0, 0))
		legs.append(leg)
		var boot := StoryClay.new()
		boot.tube([Vector3.UP * 3.2, Vector3.UP * 1.7], [1.35, 1.4], PRU_SUIT)
		boot.tube([Vector3.UP * 1.9, Vector3.UP * 1.45], [1.55, 1.55], NpcFigure.CREAM)
		boot.tube([Vector3.UP * 1.6, Vector3(0, -0.2, 0)], [1.05, 1.1], PRU_BOOT)
		boot.ball(Vector3(0, -0.15, -0.5), Vector3(2.4, 1.5, 3.2), PRU_BOOT)
		boot.ball(Vector3(0, 0.65, -1.15), Vector3(1.2, 0.35, 0.5), PRU_YELLOW)
		boot.ball(Vector3(-0.3, 2.45, -1.2), Vector3(0.7, 0.9, 0.4), PRU_PINK if i == 0 else PRU_YELLOW)
		_attach(leg, "Shoe", boot.mesh())
		# Both arms are already round the posters: one hand low, the other high.
		var arm := _joint(upper, "ArmL" if i == 0 else "ArmR", Vector3(side * 2.3, 4, 0))
		arms.append(arm)
		var hand := Vector3(-side * 1.2, -1.2 if i == 0 else -2.9, -3.7)
		var elbow := Vector3(side * 0.75, -2.0 if i == 0 else -2.6, -1.0)
		var sleeve := StoryClay.new()
		sleeve.tube([Vector3.ZERO, elbow], [1.0, 1.0], PRU_SUIT)
		sleeve.tube([elbow, elbow.lerp(hand, 0.22)], [1.12, 1.05], NpcFigure.CREAM)
		sleeve.tube([elbow, hand], [0.72, 0.6], PRU_SKIN)
		sleeve.ball(hand, Vector3(1.5, 1.35, 1.2), PRU_SKIN)
		_attach(arm, "Sleeve", sleeve.mesh())
	_attach(head, "Face", face.mesh())
	_attach(upper, "Smock", suit.mesh())
	var rolls := StoryClay.new()
	var tints: Array[Color] = [PRU_TEAL, PRU_PINK, PRU_YELLOW]
	for i: int in 3:
		var low := Vector3(-1.45 + i * 1.15, -0.5 + i * 0.35, -2.75)
		var high := low + Vector3(0.75, 4.6 if i > 0 else 4.0, 0.0)
		var tall: float = low.distance_to(high)
		rolls.place = Transform3D(Basis(Quaternion(Vector3.UP, low.direction_to(high))), (low + high) * 0.5)
		rolls.disc(Vector3.ZERO, Vector2(0.68, 0.68), tall, NpcFigure.CREAM, 14)
		rolls.disc(Vector3.ZERO, Vector2(0.75, 0.75), tall * 0.92, tints[i], 14)
		rolls.disc(Vector3.ZERO, Vector2(0.3, 0.3), tall + 0.04, PRU_LEATHER, 10)
	rolls.place = Transform3D.IDENTITY
	# A planet on the blue one, a star on the pink one and waves on the yellow one.
	rolls.ball(Vector3(-1.0, 1.9, -3.45), Vector3(0.8, 0.8, 0.3), PRU_YELLOW)
	rolls.ball(Vector3(-1.0, 1.9, -3.5), Vector3(1.25, 0.2, 0.3), NpcFigure.CREAM, Vector3(0, 0, 0.3))
	for i: int in 2:
		rolls.block(Vector3(0.25, 3.0, -3.45), Vector3(0.6, 0.6, 0.2), NpcFigure.CREAM, Vector3(0, 0, i * PI * 0.25))
	for i: int in 4:
		rolls.block(Vector3(1.12 + i * 0.13, 1.5 + i * 0.8, -3.42), Vector3(1.05, 0.2, 0.25), PRU_TEAL, Vector3(0, 0, 0.3 if i % 2 == 0 else -0.3))
	_attach(upper, "Posters", rolls.mesh())
	# The long wooden ruler, strapped slantwise across her back.
	var wood := StoryClay.new()
	wood.place = Transform3D(Basis(Vector3.BACK, PRU_SLANT), Vector3(0, 3.4, 3.15))
	wood.block(Vector3.ZERO, Vector3(1.25, 10, 0.3), PRU_WOOD)
	for i: int in 17:
		wood.block(Vector3(0.36 if i % 4 else 0.26, -4 + i * 0.5, 0.15), Vector3(0.45 if i % 4 else 0.7, 0.1, 0.08), PRU_LEATHER)
	for y: float in [-1.6, 1.0]:
		wood.block(Vector3(0, y, -0.55), Vector3(1.6, 0.6, 1.6), PRU_LEATHER)
		wood.block(Vector3(0, y, 0.24), Vector3(0.6, 0.45, 0.12), NpcFigure.BRASS)
	_attach(upper, "Kerning", wood.mesh())


class Bowler extends MeshInstance3D:
	var tag: Node3D
	var icon: Node3D

	func refresh() -> void:
		var worn: bool = GameState.side_state.get(FizzSurvey.ID, {}).get("stage") == "chosen"
		# Portraits remove the name and mood after building the body.
		if worn != visible and is_instance_valid(tag):
			var lift := 0.28 if worn else -0.28
			tag.position.y += lift
			icon.position.y += lift
		visible = worn


static func fit_bowler(head: Node3D, tag: Node3D, icon: Node3D, modelled: bool) -> void:
	var hat := Bowler.new()
	hat.name = "Bowler"
	hat.tag = tag
	hat.icon = icon
	hat.hide()
	# The quiff rises towards the forehead. Tip the brim up with it.
	hat.position = Vector3(0.015, 0.431, -0.035) if modelled else Vector3(0, 0.36, -0.04)
	hat.rotation_degrees = Vector3(9, 0, -6)
	var kit := MoonKit.new(FIZZ_QUIFF)
	var ink := HullabalooTown.INK
	kit.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.34, 0.028), Vector2(0.23, 0), Vector2(0.23, 0.06),
		Vector2(0.21, 0.15), Vector2(0.14, 0.21), Vector2(0, 0.23)]), ink, [ink, FIZZ_LAPEL, ink], 8, 0, 0)
	hat.mesh = kit.finish()
	var felt := MoonKit.paint().duplicate() as StandardMaterial3D
	felt.cull_mode = BaseMaterial3D.CULL_DISABLED
	hat.material_override = felt
	head.add_child(hat)
	GameState.side_changed.connect(hat.refresh)
	hat.refresh()
