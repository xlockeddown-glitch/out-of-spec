class_name StoryPeople
extends RefCounted
## Slice 419: the Groundfall camp, B Shift, the Quiet House and Chet. In the cute look each is a
## rounded body in a few meshes, one per joint; in the classic look the same colours in boxes.
## NpcFigure walks and turns them. Shapes are in tenths of a metre. Every number is a [PLACEHOLDER].

const DARK := Color("#2b2126")
const STEEL := Color("#aab2ba")
const BRASS := Color("#e0b04a")
const CREAM := Color("#f0e2c4")
const PATCH := Color("#b39a72")
const OLIVE := Color("#66703f")
const LEAF := Color("#8fd13f")
const PENCIL := Color("#c43a2c")
const LAUNDRY := Color("#d3c19c")

## In the clothes of B Shift: one mustard overall between them, and a "B" on the pocket.
const B_SHIFT: Array[String] = ["aggie", "wendell", "juniper"]
## What each one has that nobody else does, by node name. Both looks have it.
const MARK := {"tamsin": "Clipboard", "ferro": "Spanner", "posy": "SeedlingJar", "dov": "FoldedArms", "quade": "StewardCap",
	"aggie": "SideBraid", "wendell": "Ruler", "juniper": "PointingHand", "philippa": "RedPencil", "bertram": "CooksHat", "chet": "NeonVest",
	"merritt": "PillboxCap", "aurelia": "GuestBook", "leopold": "Towels", "taddy": "NightLamp",
	"hester": "BadgeTin", "desmond": "Ledger", "umbra_member": "Mug",
	"edda": "Dipstick", "tallulah": "Brush"}

## hip: how high the legs are. body: hips to neck. shoulder, waist, hips: half widths. leg: its
## half width. head: its size. free: how much the left and the right arm swing in a walk.
const SHAPE := {
	"tamsin": {"hip": 5.9, "body": 4.0, "shoulder": 1.75, "waist": 1.5, "hips": 1.65, "leg": 0.95, "head": 0.98, "free": [0.0, 0.0]},
	"ferro": {"hip": 5.3, "body": 4.7, "shoulder": 2.55, "waist": 2.55, "hips": 2.35, "leg": 1.35, "head": 1.05, "free": [0.0, 0.0]},
	"posy": {"hip": 4.3, "body": 3.6, "shoulder": 1.6, "waist": 1.65, "hips": 1.8, "leg": 0.92, "head": 0.98, "free": [0.0, 0.0]},
	"dov": {"hip": 7.5, "body": 4.6, "shoulder": 1.8, "waist": 1.25, "hips": 1.35, "leg": 0.82, "head": 0.92, "free": [0.0, 0.0]},
	"quade": {"hip": 6.2, "body": 4.4, "shoulder": 1.95, "waist": 1.6, "hips": 1.8, "leg": 0.92, "head": 0.95, "free": [0.7, 0.7]},
	"aggie": {"hip": 5.4, "body": 4.3, "shoulder": 2.3, "waist": 2.2, "hips": 2.35, "leg": 1.3, "head": 1.04, "free": [0.0, 0.0]},
	"wendell": {"hip": 6.6, "body": 4.4, "shoulder": 1.8, "waist": 1.45, "hips": 1.5, "leg": 0.88, "head": 0.95, "free": [0.0, 0.0]},
	"juniper": {"hip": 5.7, "body": 3.8, "shoulder": 1.55, "waist": 1.3, "hips": 1.5, "leg": 0.88, "head": 0.96, "free": [1.0, 0.8]},
	"philippa": {"hip": 5.3, "body": 4.0, "shoulder": 1.75, "waist": 1.7, "hips": 1.95, "leg": 0.95, "head": 0.97, "free": [0.0, 0.0]},
	"bertram": {"hip": 5.6, "body": 4.8, "shoulder": 2.4, "waist": 2.75, "hips": 2.55, "leg": 1.3, "head": 1.02, "free": [0.0, 0.0]},
	"chet": {"hip": 6.0, "body": 4.5, "shoulder": 2.2, "waist": 2.0, "hips": 1.9, "leg": 1.1, "head": 1.0, "free": [1.0, 1.0]},
	# The Slowest Elevator (slice 540). ElevatorPeople gives them their shapes, in both looks.
	"merritt": {"hip": 7.65, "body": 4.6, "shoulder": 1.6, "waist": 1.2, "hips": 1.5, "leg": 0.66, "head": 0.95, "free": [0.0, 0.0]},
	"aurelia": {"hip": 6.1, "body": 4.3, "shoulder": 1.8, "waist": 1.6, "hips": 1.8, "leg": 0.85, "head": 0.97, "free": [0.0, 0.0]},
	"leopold": {"hip": 5.7, "body": 5.1, "shoulder": 2.3, "waist": 2.7, "hips": 2.5, "leg": 1.25, "head": 1.02, "free": [0.0, 0.0]},
	# Burrow End (slice 515a). BurrowPeople gives her her shape, in both looks.
	"taddy": {"hip": 6.0, "body": 4.95, "shoulder": 1.75, "waist": 1.7, "hips": 1.95, "leg": 0.85, "head": 0.98, "free": [0.0, 0.0]},
	# Umbra uses Quade's coat, sleeves and face if a model is missing.
	"hester": {"hip": 5.0, "body": 4.5, "shoulder": 1.65, "waist": 1.5, "hips": 1.6, "leg": 0.85, "head": 0.98, "free": [0.0, 0.0]},
	"desmond": {"hip": 7.2, "body": 5.6, "shoulder": 1.8, "waist": 1.7, "hips": 1.75, "leg": 0.9, "head": 1.0, "free": [0.0, 0.0]},
	"umbra_member": {"hip": 5.35, "body": 4.55, "shoulder": 1.7, "waist": 1.6, "hips": 1.65, "leg": 0.88, "head": 0.98, "free": [0.0, 0.0]},
	# So do Edda and Tallulah (slice 621).
	"edda": {"hip": 7.0, "body": 5.4, "shoulder": 1.75, "waist": 1.65, "hips": 1.75, "leg": 0.88, "head": 0.98, "free": [0.0, 0.0]},
	"tallulah": {"hip": 5.1, "body": 4.5, "shoulder": 1.7, "waist": 1.6, "hips": 1.75, "leg": 0.9, "head": 0.98, "free": [0.0, 0.0]},
}
## The classic look's arms: how far the left and the right one turn to reach what they hold.
const HOLD := {
	"tamsin": [Vector3(1.1, 0, 0.5), Vector3(1.1, 0, -0.5)], "ferro": [Vector3(1.0, 0, 0.1), Vector3(0.9, 0, -0.2)],
	"posy": [Vector3(1.15, 0, 0.35), Vector3(1.15, 0, -0.35)], "dov": [Vector3(0.75, 0, 0), Vector3(0.75, 0, 0)],
	"aggie": [Vector3(0, 0, -0.55), Vector3(0, 0, 0.55)], "wendell": [Vector3(1.0, 0, 0.1), Vector3(1.0, 0, -0.1)],
	"juniper": [Vector3(0, 0, -2.7), Vector3.ZERO], "philippa": [Vector3(1.0, 0, 0.45), Vector3(1.0, 0, -0.45)],
	"bertram": [Vector3(0.9, 0, 0.5), Vector3(0.9, 0, -0.5)],
}
## Juniper points this long, then rests her arm this long. The bent arm falls through REST_RAD.
const POINT_S: float = 9.0
const REST_S: float = 5.0
const REST_RAD: float = 2.35

## One messy lock and one curl, for _locks.
const SWEPT: Array[Vector2] = [Vector2(-0.1, 0.0), Vector2(0.45, 0.55), Vector2(0.55, 1.2), Vector2(0.62, 1.8)]
const CURL: Array[Vector2] = [Vector2(-0.2, 0.0), Vector2(0.75, 0.05), Vector2(1.05, 0.75), Vector2(0.55, 1.25), Vector2(0.25, 0.8)]

const HEAD_AT := Vector3(0, 2.15, 0)
const HEAD := Vector3(2.12, 2.1, 1.95)
const JAW_AT := Vector3(0, 1.3, -0.12)
const JAW := Vector3(1.8, 1.35, 1.72)

## Finished meshes by person and part: a second Tamsin costs nothing to build.
static var _made: Dictionary[String, ArrayMesh] = {}

var _id: String
var _look: Dictionary
var _shape: Dictionary
var _body_m: float
var _clay: StoryClay


# --- For NpcFigure --------------------------------------------------------------

## How high the hips are above the ground, in metres.
static func hip_m(id: String) -> float:
	return float(SHAPE[id]["hip"]) * StoryClay.UNIT_M


## The arms and legs of one of these. `arms` and `legs` are the left and the right one.
static func pose(id: String, arms: Array[Node3D], legs: Array[Node3D], front: float, reach: float, spread: float, time: float) -> void:
	var cute: bool = CuteLook.enabled() or id in ElevatorPeople.IDS or id in BurrowPeople.IDS or id in UmbraPeople.IDS or id in SidePeople.IDS
	var free: Array = SHAPE[id]["free"]
	for i: int in 2:
		var side: float = NpcFigure.SIDES[i]
		var hold: Vector3 = Vector3.ZERO if cute or not HOLD.has(id) else HOLD[id][i]
		arms[i].rotation = hold + Vector3(reach + side * front * WalkerModel.ARM_SWING, 0, side * (spread - 0.04)) * float(free[i])
		if cute:  # The foot goes out and the hip stays: the leg leans.
			var step: float = legs[i].position.z
			legs[i].basis = Basis(Vector3.RIGHT, Vector3(0, 1, -step / hip_m(id)), Vector3.BACK)
	if id == "juniper":
		var down: float = lowered(time, front)
		arms[0].rotation = Vector3(front * -WalkerModel.ARM_SWING * down, 0, REST_RAD * down) if cute \
			else Vector3(front * -WalkerModel.ARM_SWING * down, 0, HOLD[id][0].z * (1.0 - down))


## 0 while Juniper points up, 1 while that arm hangs. A walk brings it down.
static func lowered(time: float, front: float) -> float:
	if not is_zero_approx(front):
		return 1.0
	if GameSettings.reduced_effects():
		return 0.0
	var at: float = fmod(time, POINT_S + REST_S)
	return smoothstep(POINT_S, POINT_S + 0.5, at) - smoothstep(POINT_S + REST_S - 0.5, POINT_S + REST_S, at)


## Fills `body` with the rounded person: the joints NpcFigure made, and the two arms and legs it asks for.
## `maker` is a new StoryPeople, or somebody who knows more shapes.
static func build(id: String, look: Dictionary, body: Node3D, upper: Node3D, head: Node3D, arms: Array[Node3D], legs: Array[Node3D], maker := StoryPeople.new()) -> void:
	maker._id = id
	maker._look = look
	maker._shape = SHAPE[id]
	maker._body_m = SHAPE[id]["body"]
	head.position = Vector3(0, maker._body_m + 0.15, 0) * StoryClay.UNIT_M
	for i: int in 2:
		var side: float = NpcFigure.SIDES[i]
		legs.append(_joint(body, "LegL" if i == 0 else "LegR", Vector3(side * maker._stance(), 0, 0)))
		maker._part(legs[i], "Leg%d" % i, maker._leg.bind(side))
		arms.append(_joint(upper, "ArmL" if i == 0 else "ArmR", maker._shoulder(side)))
		maker._part(arms[i], "Arm%d" % i, maker._arm.bind(i))
	maker._part(upper, "Torso", maker._torso)
	maker._part(head, "Face", maker._face)
	head.get_node("Face").scale = Vector3.ONE * float(maker._shape["head"])
	maker._things(upper, head, arms)
	if id in B_SHIFT:
		upper.add_child(pocket_b(maker._on(0.62, 0.0, 0.34) * StoryClay.UNIT_M, 0.006))


## The letter on a B Shift pocket.
static func pocket_b(at: Vector3, pixel: float) -> Label3D:
	var letter := Label3D.new()
	letter.name = "PocketB"
	letter.text = "B"
	letter.font_size = 32
	letter.pixel_size = pixel
	letter.outline_size = 0
	letter.modulate = CREAM
	letter.position = at
	letter.rotation.y = PI
	return letter


static func _joint(parent: Node3D, part: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = part
	node.position = at * StoryClay.UNIT_M
	parent.add_child(node)
	return node


## One mesh under `parent`, made by `shapes` the first time anyone needs it.
func _part(parent: Node3D, part: String, shapes: Callable) -> MeshInstance3D:
	var key: String = _id + "/" + part
	if not _made.has(key):
		_clay = StoryClay.new()
		shapes.call()
		_made[key] = _clay.mesh()
	var node := MeshInstance3D.new()
	node.name = part
	node.mesh = _made[key]
	parent.add_child(node)
	return node


# --- The body -------------------------------------------------------------------

func _shoulder(side: float) -> Vector3:
	return Vector3(side * (float(_shape["shoulder"]) + 0.1), _body_m * 0.8, 0)


## Half the width of the body `up` its height: 0 at the hips, 1 at the neck.
func _wide(up: float) -> float:
	var hips: float = _shape["hips"]
	var waist: float = _shape["waist"]
	var shoulder: float = _shape["shoulder"]
	var ring: Array = [[-0.22, hips * 0.94], [0.0, hips], [0.32, waist], [0.72, shoulder], [0.88, shoulder * 0.8], [1.0, 0.72]]
	for i: int in ring.size() - 1:
		if up <= ring[i + 1][0]:
			return lerpf(ring[i][1], ring[i + 1][1], smoothstep(ring[i][0], ring[i + 1][0], up))
	return ring[-1][1]


## A spot on the clothes: `up` as above, `round_at` from the front toward +X, `out` off the cloth.
func _on(up: float, round_at: float, out: float = 0.0) -> Vector3:
	var wide: float = _wide(up)
	return Vector3(sin(round_at) * (wide + out), up * _body_m, -cos(round_at) * (wide * 0.8 + out))


## Cloth laid round the body from `low` to `high`, `half` to each side of `middle`; PI goes all round.
func _wrap(low: float, high: float, half: float, out: float, tint: Color, middle: float = 0.0, flare: float = 0.0) -> void:
	var loops: Array[PackedVector3Array] = []
	var rows: int = maxi(2, ceili((high - low) * 12.0))
	for row: int in rows + 1:
		var up: float = lerpf(low, high, float(row) / rows)
		var off: float = out + flare * (1.0 - float(row) / rows)
		var loop := PackedVector3Array()
		if half >= PI:
			for i: int in 20:
				loop.append(_on(up, TAU * i / 20.0, off))
		else:
			for i: int in 9:
				loop.append(_on(up, middle + half * (i - 4) / 4.0, off))
			for i: int in 9:
				loop.append(_on(up, middle - half * (i - 4) / 4.0, -0.15))
		loops.append(loop)
	_clay.skin(loops, tint)


## A strap over one shoulder, front to back.
func _strap(side: float, tint: Color, thick: float = 0.24) -> void:
	var path: Array = [_on(0.6, side * 0.55, 0.08), _on(0.75, side * 0.6, 0.12), _on(0.88, side * 0.85, 0.14), _on(0.9, side * 1.6, 0.16),
		_on(0.86, side * 2.3, 0.14), _on(0.6, side * 2.6, 0.1)]
	_clay.tube(path, [thick, thick, thick, thick, thick, thick], tint, 8)


func _rivet(at: Vector3, tint: Color = STEEL, size: float = 0.34) -> void:
	_clay.shine = true
	_clay.ball(at, Vector3.ONE * size, tint, Vector3.ZERO, 8)
	_clay.shine = false


## A pocket with a flap, lying on the clothes.
func _pocket(up: float, round_at: float, size: Vector2, tint: Color, flap: Color) -> void:
	var at: Vector3 = _on(up, round_at, 0.12)
	var turn := Vector3(0, -round_at, 0)
	_clay.block(at, Vector3(size.x, size.y, 0.4), tint, turn)
	_clay.block(at + Vector3(0, size.y * 0.4, 0) + Basis.from_euler(turn) * Vector3(0, 0, -0.08), Vector3(size.x * 1.08, size.y * 0.36, 0.46), flap, turn)
	_rivet(at + Vector3(0, size.y * 0.32, 0) + Basis.from_euler(turn) * Vector3(0, 0, -0.34))


func _torso() -> void:
	var cloth: Color = _look["cloth"]
	var pants: Color = _look["pants"]
	var trim: Color = _look["trim"]
	var skin: Color = _look["skin"]
	_clay.tube([Vector3(0, _body_m * 0.9, 0), Vector3(0, _body_m + 1.0, 0)], [0.72, 0.68], skin)
	_wrap(0.0, 0.32, PI, 0.0, pants)
	_clay.ball(Vector3(0, 0.15, 0), Vector3(_shape["hips"] * 1.96, _shape["hips"] * 1.2, _shape["hips"] * 1.58), pants, Vector3.ZERO, 16)
	match _id:
		"tamsin", "posy":
			_wrap(-0.16, 1.0, PI, 0.12, cloth, 0.0, 0.42)
			_wrap(-0.15, 0.9, 0.1, 0.24, cloth.darkened(0.16), 0.0, 0.42)
			_wrap(0.9, 1.05, PI, 0.42, cloth.lightened(0.1))
			for up: float in [0.05, 0.3, 0.55, 0.8]:
				_rivet(_on(up, 0.0, 0.42), DARK if _id == "tamsin" else CREAM, 0.36)
			for side: float in NpcFigure.SIDES:
				_pocket(0.1, side * 0.75, Vector2(1.15, 1.15), cloth.darkened(0.06), cloth.lightened(0.08) if _id == "tamsin" else PATCH)
			if _id == "posy":  # The satchel strap.
				_clay.block(_on(0.0, 1.5, 0.75), Vector3(0.7, 1.7, 1.2), OLIVE.lightened(0.12))
		"ferro", "aggie", "wendell", "juniper":
			var shirt: Color = pants.darkened(0.2) if _id == "ferro" else cloth
			_wrap(0.3, 1.0, PI, 0.06, shirt)
			_wrap(0.24, 0.37, PI, 0.2, pants.darkened(0.1))
			_wrap(0.3, 0.76, 0.72, 0.24, pants)
			_wrap(0.3, 0.6, 0.8, 0.2, pants, PI)
			var strap: Color = OLIVE if _id == "ferro" else pants.darkened(0.08)
			for side: float in NpcFigure.SIDES:
				_strap(side, strap, 0.34 if _id == "ferro" else 0.26)
				_rivet(_on(0.73, side * 0.55, 0.36), STEEL if _id == "ferro" else BRASS, 0.5)
				_clay.block(_on(0.98, side * 0.5, 0.3), Vector3(0.95, 0.42, 0.3), shirt.lightened(0.12), Vector3(0.5, side * -0.5, side * 0.5))
			var pocket: float = 1.5 if _id in ["aggie", "ferro"] else 1.25
			if _id == "ferro":
				_pocket(0.56, 0.0, Vector2(pocket, 1.2), pants.darkened(0.07), pants.lightened(0.06))
			else:
				_clay.block(_on(0.6, 0.0, 0.16), Vector3(pocket, 1.3, 0.34), pants.darkened(0.13))
		"dov":
			_wrap(0.1, 1.04, PI, 0.08, cloth)
			_wrap(0.24, 0.35, PI, 0.24, PATCH.darkened(0.35))
			_clay.block(_on(0.3, 0.0, 0.3), Vector3(0.8, 0.62, 0.24), STEEL)
			_wrap(0.94, 1.1, PI, 0.34, cloth.lightened(0.08))
			_clay.tube([_on(0.4, 0, 0.14), _on(0.7, 0, 0.14), _on(0.95, 0, 0.3)], [0.09, 0.09, 0.09], STEEL, 6)
			for side: float in NpcFigure.SIDES:
				_strap(side, PATCH, 0.24)
		"quade", "hester", "desmond", "umbra_member", "edda", "tallulah":
			_wrap(-0.2, 1.0, PI, 0.12, cloth, 0.0, 0.3)
			_wrap(0.26, 0.34, PI, 0.24, DARK)
			_wrap(0.9, 1.05, PI, 0.32, cloth.darkened(0.15))
			_wrap(1.02, 1.07, PI, 0.38, trim)
			for side: float in NpcFigure.SIDES:
				for up: float in [0.12, 0.46, 0.66]:
					_rivet(_on(up, side * 0.32, 0.22), BRASS, 0.42)
				_wrap(0.86, 0.9, 0.5, 0.3, trim, side * 1.57)
		"philippa":
			_wrap(-0.62, 1.0, PI, 0.14, cloth, 0.0, 0.75)  # A long skirt to the knee.
			_wrap(0.24, 0.33, PI, 0.24, cloth.darkened(0.25))
			# The shawl: round the shoulders, two ends in front, and a point behind.
			_wrap(0.55, 1.02, PI, 0.42, trim, 0.0, 0.3)
			_wrap(0.52, 0.58, PI, 0.74, CREAM)
			for side: float in NpcFigure.SIDES:
				_clay.tube([_on(0.94, side * 0.9, 0.5), _on(0.55, side * 0.12, 0.85), _on(0.08, side * 0.24, 0.6)], [0.4, 0.45, 0.62], trim.lightened(0.06), 10, Vector2(1.0, 0.5))
				_clay.block(_on(-0.04, side * 0.26, 0.6), Vector3(1.15, 0.34, 0.5), CREAM)
			_clay.tube([_on(0.7, PI, 0.4), _on(0.3, PI, 0.6)], [1.3, 0.3], trim, 10, Vector2(1.0, 0.4))
		"bertram":
			_wrap(-0.1, 1.0, PI, 0.08, cloth)
			_wrap(-0.3, 0.42, 1.15, 0.3, trim, 0.0, 0.12)
			_wrap(0.38, 0.78, 0.6, 0.28, trim)
			_wrap(0.3, 0.38, PI, 0.36, trim.darkened(0.14))
			_wrap(0.92, 1.06, PI, 0.34, PENCIL)  # A neckerchief.
			_clay.ball(_on(0.86, 0.0, 0.3), Vector3(0.7, 0.6, 0.5), PENCIL)
			for side: float in NpcFigure.SIDES:
				_strap(side, trim, 0.2)
			_pocket(0.14, 0.0, Vector2(2.0, 1.1), trim.darkened(0.06), trim.darkened(0.12))
		"chet":
			_wrap(0.1, 1.0, PI, 0.04, trim)


## How far out a foot stands.
func _stance() -> float:
	return maxf(float(_shape["hips"]) * 0.5, _foot() * 1.04 + 0.05)


func _foot() -> float:
	return lerpf(1.0, float(_shape["leg"]), 0.45)


## Cloth on the front of a trouser leg.
func _on_leg(low: float, high: float, wide: float, half: float, tint: Color) -> void:
	var loops: Array[PackedVector3Array] = []
	for up: float in [low, lerpf(low, high, 0.12), lerpf(low, high, 0.88), high]:
		var narrow: float = 0.86 if up in [low, high] else 1.0
		var loop := PackedVector3Array()
		for out: float in [wide + 0.14, wide - 0.2]:
			for i: int in 7:
				var a: float = half * narrow * (i - 3) / 3.0 * (1.0 if out > wide else -1.0)
				loop.append(Vector3(sin(a) * out, up, -cos(a) * out))
		loops.append(loop)
	_clay.skin(loops, tint)


## One leg from the sole up, hung on the ground under its hip.
func _leg(side: float) -> void:
	var boots: Color = _look["boots"]
	var pants: Color = _look["pants"]
	var leg: float = _shape["leg"]
	var hip: float = _shape["hip"]
	var foot: float = _foot()
	_clay.place = Transform3D(Basis(Vector3.UP, side * -0.2), Vector3.ZERO)
	_clay.block(Vector3(0, 0.24, -0.45) * foot, Vector3(2.0, 0.5, 3.3) * foot, boots.darkened(0.35))
	_clay.ball(Vector3(0, 0.85, -1.05) * foot, Vector3(1.95, 1.5, 2.1) * foot, boots.lightened(0.06))
	_clay.tube([Vector3(0, 0.75, 0.1) * foot, Vector3(0, 2.1, 0.12) * foot], [0.92 * foot, 0.84 * foot], boots, 12)
	for lace: float in [] if _id == "leopold" else [1.35, 1.7]:
		_clay.block(Vector3(0, lace, -0.88 + (lace - 1.35) * 0.4) * foot, Vector3(0.9, 0.17, 0.3) * foot, CREAM.darkened(0.2))
	_clay.place = Transform3D.IDENTITY
	var low: float = 2.2 * foot
	var hem: float = maxf(leg * 1.14, foot * 1.1)
	var lean: float = float(_shape["hips"]) * 0.5 - _stance()
	_clay.tube([Vector3(0, low, 0.08), Vector3(0, low + 0.5, 0.05), Vector3(0, hip * 0.62, 0), Vector3(side * lean, hip, 0)],
		[hem * 0.96, hem, leg * 1.02, float(_shape["hips"]) * 0.56], pants, 14)
	if _id in ["ferro", "aggie", "wendell", "juniper"]:  # The turn-up.
		_clay.tube([Vector3(0, low - 0.1, 0.08), Vector3(0, low + 0.3, 0.06)], [hem * 1.08, hem * 1.08], pants.lightened(0.09), 14)
	if _id in ["quade", "philippa", "bertram"] or _id in ElevatorPeople.IDS or _id in BurrowPeople.IDS or _id in UmbraPeople.IDS or _id in SidePeople.IDS:
		return
	if _id != "chet":
		var knee: float = maxf(hip * 0.5, low + 0.7)
		_on_leg(knee, knee + 1.3, leg * 1.04 + 0.1, 0.72, Color("#7a4a33") if _id in B_SHIFT else PATCH)
	_clay.block(Vector3(side * leg * 0.95, hip * 0.74, 0), Vector3(0.5, 1.2, 1.3), pants.darkened(0.06))
	_clay.block(Vector3(side * leg * 0.97, hip * 0.74 + 0.45, 0), Vector3(0.56, 0.4, 1.38), pants.lightened(0.08))


# --- Arms and hands -------------------------------------------------------------

## A sleeve and a hand through `path`, which is in body places; the joint is at the shoulder.
func _sleeve(side: float, path: Array, tint: Color, thick: float, bare: bool = false, cuff: Color = Color.TRANSPARENT, fist: bool = true) -> void:
	var from: Vector3 = _shoulder(side)
	var at: Array = path.map(func(point: Vector3) -> Vector3: return point - from)
	at.push_front(Vector3(side * -0.15, 0, 0))
	var skin: Color = _look["skin"]
	var last: Vector3 = at[-1]
	var before: Vector3 = at[-2]
	var along: Vector3 = (last - before).normalized()
	if cuff.a == 0.0:
		cuff = tint.lightened(0.12)
	if bare:  # Rolled over the elbow.
		_clay.tube([at[0], at[1]], [thick, thick * 0.95], tint, 12)
		var roll: Vector3 = (at[1] as Vector3) - ((at[1] as Vector3) - (at[0] as Vector3)).normalized() * 0.3
		_clay.tube([roll, at[1]], [thick * 1.14, thick * 1.14], cuff, 12)
		_clay.tube([at[1], before.lerp(last, 0.5), last], [thick * 0.78, thick * 0.76, thick * 0.6], skin, 12)
	else:
		if at.size() == 2:  # A sleeve with one bend: no middle point to repeat.
			_clay.tube([at[0], last], [thick, thick * 0.84], tint, 12)
		else:
			_clay.tube([at[0], at[1], last], [thick, thick * 0.95, thick * 0.84], tint, 12)
		_clay.tube([last - along * 0.35, last], [thick * 0.98, thick * 0.98], cuff, 12)
	if fist:
		_hand(last + along * 0.6, along, side)


func _hand(at: Vector3, along: Vector3, side: float) -> void:
	var skin: Color = _look["skin"]
	var big: float = 1.15 if _id in ["ferro", "aggie", "bertram"] else 1.0
	_clay.ball(at, Vector3(1.1, 1.05, 1.05) * big, skin, Vector3.ZERO, 12)
	var over: Vector3 = along.cross(Vector3.UP if absf(along.y) < 0.8 else Vector3.BACK).normalized()
	var up: Vector3 = over.cross(along).normalized()
	for finger: int in 3:
		var root: Vector3 = at + along * 0.3 + over * (finger - 1) * 0.32 * big
		_clay.tube([root, root + along * 0.34 * big], [0.2 * big, 0.17 * big], skin.lightened(0.03), 6)
	_clay.tube([at + up * 0.3, at + up * 0.55 * big + along * 0.22], [0.2 * big, 0.17 * big], skin.lightened(0.03), 6)


func _arm(i: int) -> void:
	var side: float = NpcFigure.SIDES[i]
	var s: float = _shape["shoulder"]
	var b: float = _body_m
	var cloth: Color = _look["cloth"]
	var trim: Color = _look["trim"]
	match _id:
		"tamsin":  # Both arms round the board.
			_sleeve(side, [Vector3(side * (s + 0.75), b * 0.42, -0.9), Vector3(side * 0.75, b * (0.4 if i == 0 else 0.5), -2.55)], cloth, 0.78, false, cloth.lightened(0.16))
			_clay.block(Vector3(side * 0.85, -b * 0.38, -0.5), Vector3(0.7, 0.9, 0.9), PATCH)
		"ferro":
			if i == 0:  # The spanner, held up.
				_sleeve(side, [Vector3(-s - 0.95, b * 0.42, -0.6), Vector3(-s + 0.2, b * 0.55, -2.75)], _look["pants"].darkened(0.2), 1.1, true, CREAM)
			else:  # A thumb under the strap.
				_sleeve(side, [Vector3(s + 1.05, b * 0.45, -0.4), Vector3(s - 0.35, b * 0.66, -2.35)], _look["pants"].darkened(0.2), 1.1, true, CREAM)
		"posy":
			_sleeve(side, [Vector3(side * (s + 0.6), b * 0.42, -0.8), Vector3(side * 1.25, b * 0.4, -2.35)], cloth, 0.8, false, PATCH.lightened(0.1))
		"dov":
			_sleeve(side, [Vector3(side * (s + 0.62), b * 0.42, -0.7)], cloth, 0.72, false, cloth, false)
			_clay.ball(Vector3(side * 0.9, -b * 0.42, -0.4), Vector3(0.8, 1.0, 1.0), PATCH)
		"quade", "hester", "desmond", "umbra_member", "edda", "tallulah":
			_sleeve(side, [Vector3(side * (s + 0.5), b * 0.4, 0.1), Vector3(side * (s + 0.45), -0.1, -0.35)], cloth, 0.72, false, trim)
		"aggie":  # Hands on hips.
			_sleeve(side, [Vector3(side * (s + 1.75), b * 0.38, 0.35), Vector3(side * (s + 0.55), b * 0.12, -0.75)], cloth, 1.05, true, cloth.lightened(0.15))
		"wendell":
			var hold := Vector3(1.9, b * 0.5, -2.1) if i == 1 else Vector3(-0.95, b * 0.18, -2.1)
			_sleeve(side, [Vector3(side * (s + 0.65), b * 0.38, -0.5), hold], cloth, 0.74)
		"juniper":
			if i == 0:  # Straight up, with a finger on the end (_things).
				_sleeve(side, [Vector3(-s - 1.0, b + 0.35, -0.15), Vector3(-s - 1.45, b + 2.3, -0.2)], cloth, 0.68, false, cloth.lightened(0.15), false)
			else:
				_sleeve(side, [Vector3(s + 0.75, b * 0.42, 0.0), Vector3(s + 1.35, b * 0.08, -0.35)], cloth, 0.68)
		"philippa":  # Holding the shawl shut.
			_sleeve(side, [Vector3(side * (s + 0.55), b * 0.4, -0.7), Vector3(side * 0.7, b * 0.48, -2.3)], cloth, 0.74, false, cloth.darkened(0.2))
		"bertram":  # Wringing his hands.
			_sleeve(side, [Vector3(side * (s + 0.95), b * 0.4, -0.9), Vector3(side * 0.95, b * 0.36, -3.0)], cloth, 1.0, true, cloth.lightened(0.2))
		"chet":
			_sleeve(side, [Vector3(side * (s + 0.65), b * 0.38, 0.0), Vector3(side * (s + 0.6), -0.1, -0.4)], trim, 0.86, true, trim.lightened(0.15))


# --- The head -------------------------------------------------------------------

## A place on the face, `out` off the skin, with Z pointing away from it.
func _at_face(x: float, y: float, out: float = 0.0) -> Transform3D:
	var z: float = 0.0
	var normal := Vector3.FORWARD
	for egg: Array in [[HEAD_AT, HEAD], [JAW_AT, JAW]]:
		var at: Vector3 = egg[0]
		var size: Vector3 = egg[1]
		var inside: float = 1.0 - pow((x - at.x) / size.x, 2.0) - pow((y - at.y) / size.y, 2.0)
		if inside > 0.0 and at.z - size.z * sqrt(inside) < z:
			z = at.z - size.z * sqrt(inside)
			normal = ((Vector3(x, y, z) - at) / (size * size)).normalized()
	return Transform3D(Basis.looking_at(-normal), Vector3(x, y, z) + normal * out)


func _eyes(iris: Color, lid: float = 0.0) -> void:
	for side: float in NpcFigure.SIDES:
		_clay.shine = true
		_clay.place = _at_face(side * 0.82, 2.08, 0.0)
		_clay.ball(Vector3.ZERO, Vector3(0.96, 1.22, 0.4), Color("#fffaf2"), Vector3.ZERO, 14)
		_clay.ball(Vector3(0, -0.02, 0.11), Vector3(0.8, 1.04, 0.32), iris, Vector3.ZERO, 14)
		_clay.ball(Vector3(0, 0.0, 0.18), Vector3(0.52, 0.72, 0.26), Color("#120d10"), Vector3.ZERO, 10)
		_clay.ball(Vector3(0.15, 0.25, 0.29), Vector3(0.25, 0.27, 0.12), Color.WHITE, Vector3.ZERO, 8)
		_clay.shine = false
		var top: float = 0.6 - lid * 0.62
		if lid > 0.0:
			_clay.ball(Vector3(0, 0.62 - lid * 0.3, 0.02), Vector3(1.16, lid * 0.95, 0.62), (_look["skin"] as Color).darkened(0.06), Vector3.ZERO, 12)
		var out: float = signf(_clay.place.basis.x.x * side)
		_clay.tube([Vector3(out * -0.44, top - 0.1, 0.16), Vector3(out * 0.05, top + 0.02, 0.28), Vector3(out * 0.56, top - 0.24, 0.16)], [0.04, 0.09, 0.07], DARK, 6)
	_clay.place = Transform3D.IDENTITY


## `inner` and `outer` are how high the two ends of a brow sit; one entry per side.
func _brows(tint: Color, inner: Array, outer: Array, thick: float = 0.17) -> void:
	for i: int in 2:
		var side: float = NpcFigure.SIDES[i]
		var path: Array = []
		for point: Vector2 in [Vector2(0.36, inner[i]), Vector2(0.85, (inner[i] + outer[i]) * 0.5 + 0.14), Vector2(1.36, outer[i])]:
			path.append(_at_face(side * point.x, point.y, 0.12).origin)
		_clay.tube(path, [thick, thick * 1.15, thick * 0.6], tint, 8)


## A line for a mouth: how wide, how much the ends go up, and how far one side goes further.
func _mouth(wide: float, up: float, more: float = 0.0, at: float = 0.86) -> void:
	var path: Array = []
	for i: int in 5:
		var t: float = (i - 2) / 2.0
		path.append(_at_face(t * wide * 0.5, at + up * t * t + more * t, 0.05).origin)
	_clay.tube(path, [0.06, 0.09, 0.1, 0.09, 0.06], Color("#6e2f2c"), 6)


## An open, laughing mouth: a half moon with teeth and a tongue.
func _laugh(wide: float, tall: float, at: float = 1.0) -> void:
	var from: Transform3D = _at_face(0, at - tall * 0.42, 0.0)
	_clay.place = from
	var loops: Array[PackedVector3Array] = []
	for deep: float in [-0.35, 0.1]:
		var loop := PackedVector3Array()
		for i: int in 17:
			var a: float = PI + PI * i / 16.0
			loop.append(Vector3(cos(a) * wide * 0.5, tall * 0.5 + sin(a) * tall, deep - absf(cos(a)) * wide * 0.13))
		loops.append(loop)
	_clay.skin(loops, Color("#6b1f22"))
	_clay.tube([Vector3(-wide * 0.33, tall * 0.33, 0.0), Vector3(0, tall * 0.32, 0.1), Vector3(wide * 0.33, tall * 0.33, 0.0)], [tall * 0.1, tall * 0.14, tall * 0.1], Color("#fffaf0"), 8)
	_clay.ball(Vector3(0, -tall * 0.28, 0.06), Vector3(wide * 0.42, tall * 0.3, 0.2), Color("#d8665c"))
	_clay.place = Transform3D.IDENTITY


## A hair ball over the skull that leaves the face free.
func _cap(tint: Color, size := Vector3(4.6, 3.9, 4.2), at := Vector3(0, 2.75, 0.42)) -> void:
	_clay.ball(at, size, tint, Vector3.ZERO, 18)


## Locks out of the skull, evenly spread, down to `low`. `bend` is one lock: how far off the skull and
## how far along it each point lies.
func _locks(count: int, tint: Color, bend: Array, radii: Array, low: float, seed_by: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_by
	for i: int in count:
		var y: float = 1.0 - 2.0 * (i + 0.5) / count
		var out := Vector3(cos(i * 2.39996), 0, sin(i * 2.39996)) * sqrt(1.0 - y * y) + Vector3.UP * y
		if y < low or (out.z < -0.2 and y < 0.5 and absf(out.x) < 0.85):
			continue
		var root: Vector3 = HEAD_AT + Vector3(0, 0.45, 0.25) + out * Vector3(2.05, 1.8, 1.9)
		var way := Vector3(out.x + 0.2, -0.45 if y < 0.7 else 0.0, 0.35)
		way = (way - out * way.dot(out)).normalized().rotated(out, rng.randf_range(-0.8, 0.8))
		var big: float = rng.randf_range(0.85, 1.15)
		var path: Array = bend.map(func(at: Vector2) -> Vector3: return root + (out * at.x + way * at.y) * big)
		_clay.tube(path, radii, tint.lightened(rng.randf_range(0.0, 0.1)), 8)


func _braid(path: Array, count: int, thick: float, tint: Color, tie: Color) -> void:
	for i: int in count:
		var t: float = float(i) / (count - 1) * (path.size() - 1)
		var k: int = mini(int(t), path.size() - 2)
		var at: Vector3 = (path[k] as Vector3).lerp(path[k + 1], t - k)
		var big: float = thick * lerpf(1.0, 0.72, float(i) / count)
		for side: float in NpcFigure.SIDES:
			_clay.ball(at + Vector3(side * big * 0.3, side * big * 0.16, -0.05 * side), Vector3(big * 0.95, big * 1.15, big), tint.lightened(0.05 + side * 0.05), Vector3(0, 0, side * 0.6), 10)
	var end: Vector3 = path[-1]
	_clay.ball(end + Vector3(0, -thick * 0.45, 0), Vector3(thick * 0.8, thick * 0.4, thick * 0.8), tie, Vector3.ZERO, 10)
	_clay.tube([end + Vector3(0, -thick * 0.55, 0), end + Vector3(0, -thick * 1.0, 0), end + Vector3(0, -thick * 1.6, 0)], [thick * 0.3, thick * 0.42, thick * 0.1], tint, 8)


func _face() -> void:
	var skin: Color = _look["skin"]
	var hair: Color = _look["hair"]
	_clay.ball(HEAD_AT, HEAD * 2.0, skin, Vector3.ZERO, 22)
	_clay.ball(JAW_AT, JAW * 2.0, skin, Vector3.ZERO, 20)
	for side: float in NpcFigure.SIDES:
		_clay.ball(Vector3(side * 2.12, 1.85, 0.05), Vector3(0.6, 1.1, 0.95), skin, Vector3(0, side * 0.3, 0), 12)
		_clay.ball(Vector3(side * 2.3, 1.85, -0.18), Vector3(0.3, 0.62, 0.5), skin.darkened(0.14), Vector3.ZERO, 8)
		_clay.place = _at_face(side * 1.2, 1.3, 0.02)
		_clay.ball(Vector3.ZERO, Vector3(0.8, 0.55, 0.2), skin.lerp(Color("#e0483c"), 0.2), Vector3.ZERO, 10)
		_clay.place = Transform3D.IDENTITY
	_clay.ball(_at_face(0, 1.55, 0.1).origin, Vector3(0.62, 0.52, 0.55), skin.lerp(Color("#d8543c"), 0.12), Vector3.ZERO, 12)
	var brown := Color("#4a2c20")
	match _id:
		"tamsin":
			_eyes(brown)
			_brows(hair, [2.95, 2.95], [2.98, 2.98])
			_mouth(1.3, 0.2)
			_cap(hair, Vector3(4.6, 3.9, 4.2), Vector3(0, 2.8, 0.45))
			for i: int in 64:  # Coils, all over but the face.
				var y: float = 1.0 - 2.0 * (i + 0.5) / 64
				var out := Vector3(cos(i * 2.39996), 0, sin(i * 2.39996)) * sqrt(1.0 - y * y) + Vector3.UP * y
				if y < -0.62 or (out.z < -0.2 and y < 0.5 and absf(out.x) < 0.88):
					continue
				_clay.ball(HEAD_AT + Vector3(0, 0.25, 0.3) + out * Vector3(2.35, 2.2, 2.1), Vector3.ONE * (1.12 + 0.16 * sin(i * 5.0)), hair.lightened(0.07 if i % 3 == 0 else 0.0), Vector3.ZERO, 9)
		"ferro":
			_eyes(brown)
			_brows(hair, [2.98, 2.98], [3.0, 3.0], 0.24)
			_laugh(1.95, 0.95, 1.05)
			_cap(hair)
			_locks(52, hair, SWEPT, [0.62, 0.7, 0.54, 0.16], -0.35, 7)
		"posy":
			_eyes(brown)
			_brows(hair, [2.86, 2.86], [2.8, 2.8], 0.14)
			_mouth(1.1, 0.2)
			for side: float in NpcFigure.SIDES:
				for dot: Vector2 in [Vector2(0.95, 1.5), Vector2(1.25, 1.62), Vector2(1.12, 1.26), Vector2(1.45, 1.4), Vector2(0.8, 1.24), Vector2(0.42, 1.62)]:
					_clay.ball(_at_face(side * dot.x, dot.y, 0.06).origin, Vector3.ONE * 0.17, skin.lerp(Color("#a04a22"), 0.7), Vector3.ZERO, 6)
			_cap(hair, Vector3(4.55, 3.8, 4.2), Vector3(0, 2.6, 0.45))
			for lock: Array in [[-0.9, -0.5], [-0.1, 0.55], [0.95, 0.5]]:  # The fringe.
				_clay.tube([Vector3(lock[0] * 0.6, 3.9, -1.2), _at_face(lock[0], 3.35, 0.2).origin, _at_face(lock[0] + lock[1], 2.85, 0.16).origin], [0.6, 0.5, 0.12], hair.lightened(0.06), 8)
			for side: float in NpcFigure.SIDES:
				_clay.tube([Vector3(side * 1.9, 2.9, -0.5), Vector3(side * 2.3, 1.7, -0.5), Vector3(side * 1.95, 0.5, -0.55)], [0.6, 0.62, 0.15], hair, 8)
		"dov":
			_eyes(brown, 0.62)
			_brows(hair.darkened(0.3), [3.2, 2.72], [2.95, 2.9], 0.2)  # One of them has doubts.
			_mouth(0.95, -0.12, -0.05)
			_cap(hair, Vector3(4.4, 3.4, 4.0), Vector3(0, 3.05, 0.4))
			_locks(54, hair, CURL, [0.5, 0.48, 0.42, 0.34, 0.12], -0.25, 3)
		"quade", "hester", "desmond", "umbra_member", "edda", "tallulah":
			_eyes(Color("#4d5a4a"), 0.3)
			_brows(hair.darkened(0.25), [2.84, 2.84], [2.84, 2.84], 0.15)
			_mouth(1.0, 0.02)
			_cap(hair, Vector3(4.5, 3.6, 4.2), Vector3(0, 2.7, 0.45))
			_clay.ball(Vector3(0, 1.9, 2.55), Vector3(1.9, 1.8, 1.5), hair.lightened(0.05))
			_clay.hoop(Vector3(0, 1.95, 2.1), Vector2(1.7, 1.6), 0.16, hair.darkened(0.25))
		"aggie":
			_eyes(brown, 0.2)
			_brows(hair.darkened(0.45), [2.7, 2.78], [3.02, 3.15], 0.21)
			_mouth(1.4, 0.18, -0.1)
			_cap(hair, Vector3(4.75, 4.2, 4.4), Vector3(0, 2.7, 0.55))
			# Swept over from one side.
			for lock: Array in [[-1.5, 0.0], [-0.7, 0.12], [0.1, 0.2]]:
				_clay.tube([Vector3(lock[0] + 1.0, 4.35 + lock[1], -0.9), Vector3(lock[0] - 0.1, 4.15, -1.65), Vector3(lock[0] - 1.0, 3.2, -1.35), Vector3(-2.3, 1.9, -0.4)], [0.55, 0.62, 0.55, 0.25], hair.lightened(0.05 + lock[1] * 0.5), 10)
			_clay.tube([Vector3(0.7, 4.4, -0.9), Vector3(1.8, 3.7, -1.2), Vector3(2.35, 2.4, -0.5), Vector3(2.1, 0.8, -0.3)], [0.6, 0.66, 0.6, 0.5], hair.lightened(0.09), 10)
		"wendell":
			_eyes(brown)
			_brows(hair, [3.15, 3.15], [3.02, 3.02], 0.25)
			_mouth(0.9, 0.12, 0.0, 0.66)
			for side: float in NpcFigure.SIDES:
				_clay.tube([_at_face(0.0, 1.2, 0.22).origin, _at_face(side * 0.6, 1.12, 0.26).origin, _at_face(side * 1.2, 0.98, 0.18).origin], [0.24, 0.3, 0.08], hair, 8)
				_clay.shine = true
				_clay.hoop(_at_face(side * 0.88, 2.1, 0.36).origin, Vector2(1.56, 1.56), 0.09, BRASS, Vector3(0, side * -0.3, 0))
				_clay.tube([Vector3(side * 1.6, 2.15, -1.6), Vector3(side * 2.15, 2.1, 0.0)], [0.07, 0.07], BRASS, 6)
				_clay.shine = false
			_clay.tube([Vector3(-0.18, 2.2, -2.3), Vector3(0.18, 2.2, -2.3)], [0.08, 0.08], BRASS, 6)
			_cap(hair, Vector3(4.6, 3.9, 4.3), Vector3(0, 2.72, 0.55))
			for side: float in NpcFigure.SIDES:  # Tufts over the ears.
				for tuft: float in [0.0, 0.7, 1.4]:
					_clay.tube([Vector3(side * 1.95, 3.5 - tuft * 0.45, -0.5 + tuft), Vector3(side * 2.45, 3.0 - tuft * 0.45, -0.2 + tuft), Vector3(side * 2.62, 2.45 - tuft * 0.45, 0.25 + tuft)], [0.4, 0.5, 0.12], hair.lightened(0.05), 8)
			for lock: Array in [[-1.2, 0.0], [-0.5, 0.35], [0.3, 0.4], [1.0, 0.0]]:
				_clay.tube([Vector3(lock[0] + 0.7, 3.75, -1.25), Vector3(lock[0], 4.2 + lock[1] * 0.5, -1.35), Vector3(lock[0] - 0.8, 4.0 + lock[1] * 0.4, -0.7), Vector3(lock[0] - 1.1, 3.7, 0.3)], [0.4, 0.6, 0.6, 0.2], hair.lightened(0.08), 9)
		"juniper":
			_eyes(brown)
			_brows(hair, [3.02, 3.02], [2.98, 2.98], 0.15)
			_laugh(1.25, 0.62, 0.98)
			_cap(hair, Vector3(4.8, 4.2, 4.5), Vector3(0, 2.7, 0.5))
			_clay.ball(Vector3(0, 1.5, 0.95), Vector3(4.7, 3.0, 3.2), hair, Vector3.ZERO, 18)
			for side: float in NpcFigure.SIDES:
				_clay.tube([Vector3(side * 1.5, 3.9, -0.9), Vector3(side * 2.25, 2.6, -0.75), Vector3(side * 2.3, 1.1, -0.65), Vector3(side * 1.95, 0.15, -0.95)], [0.5, 0.62, 0.62, 0.16], hair, 10)
			for lock: Array in [[-0.9, 0.55], [0.15, 0.4], [1.1, 0.3]]:
				_clay.tube([Vector3(0.7, 4.3, -1.0), _at_face(lock[0] * 0.9, 3.6, 0.22).origin, _at_face(lock[0] * 1.35, 3.0, 0.16).origin], [0.5, 0.56, 0.12], hair.lightened(0.05), 8)
		"philippa":
			_eyes(Color("#4a5a72"), 0.24)
			_brows(hair.darkened(0.2), [2.92, 2.92], [2.9, 2.9], 0.14)
			_mouth(1.1, 0.16)
			_cap(hair, Vector3(4.6, 3.8, 4.3), Vector3(0, 2.75, 0.5))
			# Piled up: three rolls, each on the last.
			_clay.ball(Vector3(0, 4.45, 0.5), Vector3(3.3, 1.5, 3.0), hair.lightened(0.06), Vector3(0, 0, 0.1), 16)
			_clay.ball(Vector3(0.1, 5.25, 0.55), Vector3(2.4, 1.3, 2.3), hair, Vector3(0, 0, -0.12), 14)
			_clay.ball(Vector3(0, 5.9, 0.55), Vector3(1.3, 0.9, 1.3), hair.lightened(0.08), Vector3.ZERO, 12)
			for side: float in NpcFigure.SIDES:
				_clay.tube([Vector3(side * 0.2, 4.2, -1.35), Vector3(side * 1.4, 3.6, -1.35), Vector3(side * 2.2, 2.4, -0.5)], [0.4, 0.6, 0.3], hair.lightened(0.1), 9)
		"bertram":
			_eyes(brown)
			_brows(hair, [3.18, 3.18], [2.72, 2.72], 0.24)
			_mouth(1.0, -0.18)
			_cap(hair, Vector3(4.5, 3.4, 4.2), Vector3(0, 2.6, 0.5))
		"chet":
			_eyes(brown)
			_brows(hair, [2.95, 2.95], [3.0, 3.0], 0.22)
			for side: float in NpcFigure.SIDES:  # The moustache. It arrives first.
				_clay.tube([_at_face(0.0, 1.1, 0.3).origin, _at_face(side * 0.75, 1.0, 0.36).origin, _at_face(side * 1.3, 1.12, 0.3).origin], [0.36, 0.42, 0.12], hair, 9)
			_cap(hair)
			_locks(34, hair, [Vector2(0, 0), Vector2(0.3, 0.6), Vector2(0.3, 1.3), Vector2(0.4, 1.8)], [0.6, 0.66, 0.46, 0.08], 0.1, 5)
			_clay.tube([Vector3(-2.35, 2.6, -1.5), Vector3(-2.35, 2.45, 1.1)], [0.14, 0.14], NpcFigure.BRASS, 6)


# --- What they carry ------------------------------------------------------------

func _things(upper: Node3D, head: Node3D, arms: Array[Node3D]) -> void:
	match _id:
		"tamsin":
			_part(upper, "Clipboard", _clipboard).position = Vector3(0, _body_m * 0.56, -2.05) * StoryClay.UNIT_M
		"ferro":
			_part(arms[0], "Spanner", _spanner).position = (Vector3(-2.0, _body_m * 0.58, -3.4) - _shoulder(-1.0)) * StoryClay.UNIT_M
			_part(upper, "LaundryBag", _laundry_bag)
		"posy":
			var jar: MeshInstance3D = _part(upper, "SeedlingJar", _seedling)
			jar.position = Vector3(0, _body_m * 0.44, -2.75) * StoryClay.UNIT_M
			var glass: MeshInstance3D = _part(jar, "Glass", _jar)
			glass.material_override = StoryClay.glass()
			_on_head(_part(head, "SunHat", _sun_hat))
			_on_head(_part(head, "SideBraid", _posy_braid))
		"dov":
			_part(upper, "FoldedArms", _folded)
		"quade":
			_on_head(_part(head, "StewardCap", _steward_cap))
		"aggie":
			_on_head(_part(head, "SideBraid", _aggie_braid))
		"wendell":
			_part(arms[1], "Ruler", _ruler).position = (Vector3(1.6, _body_m * 0.52, -2.95) - _shoulder(1.0)) * StoryClay.UNIT_M
			_part(arms[0], "Cards", _card_stack).position = (Vector3(-0.75, _body_m * 0.32, -2.85) - _shoulder(-1.0)) * StoryClay.UNIT_M
		"juniper":
			_part(arms[0], "PointingHand", _pointing).position = (Vector3(-1.55 - 1.52, _body_m + 2.95, -0.2) - _shoulder(-1.0)) * StoryClay.UNIT_M
		"philippa":
			_on_head(_part(head, "RedPencil", _red_pencil))
		"bertram":
			_on_head(_part(head, "CooksHat", _cooks_hat))
		"chet":
			_part(upper, "NeonVest", _neon_vest)


func _on_head(part: MeshInstance3D) -> void:
	part.scale = Vector3.ONE * float(_shape["head"])


func _clipboard() -> void:
	_clay.block(Vector3(0, 0.1, 0.12), Vector3(2.35, 3.1, 0.22), CREAM.lightened(0.4), Vector3.ZERO, 0.15)
	_clay.block(Vector3.ZERO, Vector3(2.5, 3.2, 0.26), Color("#8a5a38"), Vector3.ZERO, 0.15)
	_clay.shine = true
	_clay.block(Vector3(0, 1.45, -0.12), Vector3(1.3, 0.42, 0.34), STEEL)
	_clay.hoop(Vector3(0, 1.75, -0.12), Vector2(0.6, 0.5), 0.1, STEEL)


func _spanner() -> void:
	_clay.shine = true
	_clay.place = Transform3D(Basis.from_euler(Vector3(0, 0, 0.18)), Vector3.ZERO)
	_clay.tube([Vector3(0, -1.6, 0), Vector3(0, 1.7, 0)], [0.32, 0.34], STEEL, 10, Vector2(1.0, 0.6))
	_clay.hoop(Vector3(0, -1.85, 0), Vector2(0.85, 0.85), 0.24, STEEL)
	_clay.ball(Vector3(0, 2.0, 0), Vector3(1.6, 1.1, 0.5), STEEL, Vector3.ZERO, 12)
	for side: float in NpcFigure.SIDES:  # The open jaw.
		_clay.tube([Vector3(side * 0.5, 2.1, 0), Vector3(side * 0.68, 2.6, 0), Vector3(side * 0.4, 3.15, 0)], [0.32, 0.32, 0.2], STEEL.lightened(0.06), 8, Vector2(1.0, 0.8))
	_clay.place = Transform3D.IDENTITY


func _laundry_bag() -> void:
	var at := Vector3(1.5, _body_m * 0.42, 3.3)
	_clay.place = Transform3D(Basis.from_euler(Vector3(0, 0, -0.18)), at)
	_clay.ball(Vector3(0, 0, 0), Vector3(5.4, 5.8, 4.2), LAUNDRY, Vector3.ZERO, 20)
	_clay.ball(Vector3(0.15, -0.9, 0.05), Vector3(5.7, 4.4, 4.4), LAUNDRY, Vector3.ZERO, 20)
	_clay.tube([Vector3(0, 2.2, 0), Vector3(0, 2.95, 0), Vector3(0.1, 3.8, 0)], [1.6, 0.75, 1.45], LAUNDRY.lightened(0.05), 14)
	for i: int in 7:  # The gathers over the rope.
		var out := Vector3(cos(TAU * i / 7.0), 0, sin(TAU * i / 7.0))
		_clay.ball(Vector3(0.1, 3.95, 0) + out * 1.05, Vector3(0.95, 0.9, 0.95), LAUNDRY.lightened(0.08), Vector3.ZERO, 8)
	_clay.hoop(Vector3(0, 2.95, 0), Vector2(1.75, 1.75), 0.2, PATCH.darkened(0.2), Vector3(PI * 0.5, 0, 0))
	_clay.tube([Vector3(0.7, 2.9, -0.6), Vector3(1.2, 2.2, -1.25), Vector3(1.3, 1.4, -1.75)], [0.14, 0.14, 0.2], PATCH.darkened(0.2), 6)
	for patch: Array in [[Vector3(0.72, 0.25, -0.62), Color("#6f8a4c"), 0.2], [Vector3(0.55, -0.45, -0.7), Color("#a4502f"), -0.25], [Vector3(-0.3, 0.2, 0.93), Color("#6f8a4c"), 0.3], [Vector3(0.45, -0.35, 0.82), Color("#a4502f"), -0.2]]:
		var out: Vector3 = (patch[0] as Vector3).normalized()
		_clay.block(out * Vector3(2.78, 2.7, 2.15), Vector3(1.6, 1.5, 0.8), patch[1], (Basis.looking_at(out) * Basis(Vector3.BACK, patch[2])).get_euler())
	_clay.place = Transform3D.IDENTITY


func _seedling() -> void:
	var soil := Color("#5c3018")
	_clay.tube([Vector3(0, -0.72, 0), Vector3(0, 0.05, 0)], [0.8, 0.82], soil, 12)
	_clay.tube([Vector3(0, 0, 0), Vector3(-0.08, 0.9, 0), Vector3(0.05, 1.75, 0)], [0.11, 0.1, 0.09], LEAF.darkened(0.12), 6)
	for side: float in NpcFigure.SIDES:
		_clay.ball(Vector3(side * 0.6, 1.8 + side * 0.06, -0.05), Vector3(1.2, 0.36, 0.8), LEAF, Vector3(0.45, 0, side * 0.42), 12)
	_clay.tube([Vector3(0.05, 1.75, 0), Vector3(0.12, 2.4, 0), Vector3(0.45, 2.65, 0), Vector3(0.5, 2.35, 0)], [0.09, 0.08, 0.07, 0.06], LEAF.lightened(0.1), 6)


func _jar() -> void:
	var clear := Color("#dff4f2")
	_clay.tube([Vector3(0, -0.8, 0), Vector3(0, 0.55, 0), Vector3(0, 0.75, 0)], [0.98, 0.98, 0.82], Color(clear, 0.4), 16)
	_clay.hoop(Vector3(0, 0.95, 0), Vector2(1.75, 1.75), 0.13, clear, Vector3(PI * 0.5, 0, 0))


## Pushed back so that her face shows from above.
func _sun_hat() -> void:
	var straw := Color("#e6d3a3")
	_clay.place = Transform3D(Basis.from_euler(Vector3(0.42, 0, 0.08)), Vector3(0, 3.35, 0.55))
	_clay.ball(Vector3(0, 0.55, 0), Vector3(4.7, 3.6, 4.6), straw, Vector3.ZERO, 20)
	_clay.hoop(Vector3(0, 0.42, 0), Vector2(4.72, 4.62), 0.34, OLIVE.lightened(0.1), Vector3(PI * 0.5, 0, 0), 24)
	var loops: Array[PackedVector3Array] = []
	for ring: Array in [[2.0, 0.25, 0.0], [2.9, 0.12, 0.05], [3.7, -0.2, 0.2], [4.15, -0.5, 0.3], [4.1, -0.68, 0.3], [3.6, -0.42, 0.2], [2.8, -0.12, 0.05], [2.0, -0.05, 0.0]]:
		var loop := PackedVector3Array()
		for i: int in 32:
			var a: float = TAU * i / 32.0
			loop.append(Vector3(cos(a) * ring[0], ring[1] + ring[2] * sin(a * 3.0 + 0.6), sin(a) * ring[0]))
		loops.append(loop)
	_clay.skin(loops, straw.lightened(0.06))
	_clay.place = Transform3D.IDENTITY


func _posy_braid() -> void:
	_braid([Vector3(2.0, 0.7, -0.75), Vector3(2.25, -0.4, -1.35), Vector3(2.1, -1.7, -1.6)], 5, 0.95, _look["hair"], CREAM.darkened(0.1))


func _aggie_braid() -> void:
	_braid([Vector3(2.05, 0.9, -0.6), Vector3(2.0, -0.2, -1.6), Vector3(1.55, -1.9, -2.35)], 6, 1.2, _look["hair"], Color("#7a4a33"))


## Two forearms, one over the other, and a hand on each elbow.
func _folded() -> void:
	var cloth: Color = _look["cloth"]
	var up: float = _body_m * 0.42
	var far: float = float(_shape["shoulder"]) + 0.62
	_clay.tube([Vector3(far, up, -0.7), Vector3(far * 0.5, up - 0.1, -1.95), Vector3(-0.7, up + 0.05, -2.0)], [0.7, 0.66, 0.58], cloth.lightened(0.02), 12)
	_clay.tube([Vector3(-far, up, -0.7), Vector3(-far * 0.5, up + 0.35, -2.2), Vector3(0.75, up + 0.55, -2.35)], [0.7, 0.66, 0.58], cloth.lightened(0.07), 12)
	_clay.tube([Vector3(0.5, up + 0.52, -2.32), Vector3(0.85, up + 0.56, -2.33)], [0.68, 0.68], cloth.lightened(0.18), 12)
	_hand(Vector3(1.45, up + 0.6, -2.15), Vector3(0.94, 0.1, 0.3).normalized(), 1.0)
	_hand(Vector3(-1.75, up + 0.75, -1.95), Vector3(-0.6, 0.75, 0.2).normalized(), -1.0)


func _steward_cap() -> void:
	var cloth: Color = _look["cloth"]
	_clay.disc(Vector3(0, 3.55, 0.25), Vector2(2.36, 2.26), 1.0, cloth.darkened(0.3))
	_clay.disc(Vector3(0, 4.35, 0.2), Vector2(2.85, 2.7), 0.8, cloth)
	_clay.ball(Vector3(0, 4.7, 0.2), Vector3(5.0, 0.7, 4.7), cloth.lightened(0.05), Vector3.ZERO, 18)
	_clay.hoop(Vector3(0, 3.95, 0.22), Vector2(4.8, 4.6), 0.13, _look["trim"], Vector3(PI * 0.5, 0, 0), 24)
	_clay.shine = true
	_clay.ball(Vector3(0, 3.2, -1.95), Vector3(3.6, 0.3, 1.9), DARK, Vector3(-0.22, 0, 0), 16)  # The peak.
	_clay.ball(Vector3(0, 4.2, -2.48), Vector3(0.85, 0.85, 0.35), BRASS)
	_clay.shine = false


func _ruler() -> void:
	_clay.place = Transform3D(Basis.from_euler(Vector3(0, 0, -0.1)), Vector3.ZERO)
	_clay.shine = true
	_clay.block(Vector3(0, 0.5, 0), Vector3(0.95, 7.6, 0.24), BRASS, Vector3.ZERO, 0.12)
	_clay.shine = false
	for i: int in 13:
		var long: float = 0.5 if i % 3 == 0 else 0.3
		_clay.block(Vector3(0.44 - long * 0.5, -2.9 + i * 0.55, -0.12), Vector3(long, 0.09, 0.06), DARK, Vector3.ZERO, 0.3)
	_clay.ball(Vector3(0, 4.05, -0.1), Vector3(0.3, 0.3, 0.1), DARK, Vector3.ZERO, 8)
	_clay.place = Transform3D.IDENTITY


func _card_stack() -> void:
	for i: int in 5:
		_clay.block(Vector3(0.03 * (i % 2), i * 0.24, 0.02 * (i % 3)), Vector3(2.4, 0.26, 1.5), CREAM.lightened(0.35) if i % 2 == 0 else CREAM.darkened(0.1), Vector3(0, 0.25 + 0.03 * (i % 2), 0), 0.14)


func _pointing() -> void:
	var skin: Color = _look["skin"]
	_clay.ball(Vector3.ZERO, Vector3(1.05, 1.1, 1.05), skin, Vector3.ZERO, 12)
	_clay.tube([Vector3(-0.1, 0.3, 0), Vector3(-0.2, 1.1, 0), Vector3(-0.22, 1.65, 0)], [0.25, 0.22, 0.17], skin.lightened(0.03), 8)
	for finger: int in 3:  # The other three, folded.
		_clay.ball(Vector3(0.25 - 0.0 * finger, 0.32 - finger * 0.3, -0.36), Vector3(0.75, 0.32, 0.42), skin.lightened(0.04), Vector3.ZERO, 8)


func _red_pencil() -> void:
	_clay.place = Transform3D(Basis.from_euler(Vector3(0, 0.25, 0.32)), Vector3(0.1, 4.75, 0.2))
	_clay.tube([Vector3(-2.3, 0, 0), Vector3(2.0, 0, 0)], [0.2, 0.2], PENCIL, 6)
	_clay.tube([Vector3(2.0, 0, 0), Vector3(2.5, 0, 0)], [0.2, 0.05], CREAM, 6)
	_clay.ball(Vector3(-2.4, 0, 0), Vector3(0.45, 0.44, 0.44), BRASS, Vector3.ZERO, 8)
	_clay.place = Transform3D.IDENTITY


func _cooks_hat() -> void:
	var white: Color = _look["trim"]
	_clay.place = Transform3D(Basis.from_euler(Vector3(0.08, 0, -0.1)), Vector3(0, 3.6, 0.3))
	_clay.tube([Vector3(0, 0, 0), Vector3(0, 1.5, 0)], [2.2, 2.1], white.darkened(0.05), 20)
	for i: int in 7:  # Puffs, all round and one on top.
		var out := Vector3(cos(TAU * i / 7.0), 0, sin(TAU * i / 7.0))
		_clay.ball(Vector3(0, 2.2, 0) + out * 1.45, Vector3(2.3, 2.1, 2.3), white, Vector3.ZERO, 12)
	_clay.ball(Vector3(0, 2.75, 0), Vector3(3.6, 1.9, 3.6), white, Vector3.ZERO, 16)
	_clay.place = Transform3D.IDENTITY


func _neon_vest() -> void:
	var neon: Color = _look["cloth"]
	_wrap(0.02, 0.92, PI, 0.24, neon, 0.0, 0.1)
	for up: float in [0.18, 0.48]:
		_wrap(up, up + 0.12, PI, 0.36, Color("#f4f6ea"))
	_wrap(0.02, 0.9, 0.07, 0.42, _look["trim"])
	for side: float in NpcFigure.SIDES:
		_wrap(0.6, 0.86, 0.13, 0.36, Color("#f4f6ea"), side * 0.75)


# --- The classic look -----------------------------------------------------------

## The same people in boxes, on the plain body NpcFigure has already built.
static func classic(figure: NpcFigure, id: String, look: Dictionary, upper: Node3D, head: Node3D, arms: Array[Node3D]) -> void:
	var hair: Color = look["hair"]
	var trim: Color = look["trim"]
	var cloth: Color = look["cloth"]
	var pants: Color = look["pants"]
	var skin: Color = look["skin"]
	var box: Callable = figure._box
	var wide: float = look["width"]
	box.call(head, Vector3(0, 1.16, 0), Vector3(2.5, 2.32, 2.32), skin)
	box.call(head, Vector3(0, 2.36, 0.04), Vector3(2.76, 0.72, 2.5), hair)
	box.call(head, Vector3(0, 1.62, 0.98), Vector3(2.68, 1.5, 0.72), hair)
	for side: float in NpcFigure.SIDES:
		box.call(head, Vector3(side * 0.62, 1.0, -1.2), Vector3(0.32, 0.5, 0.1), DARK)
	if id in B_SHIFT or id == "ferro":  # The overall over the shirt.
		box.call(upper, Vector3(0, 0.2, 0), Vector3(wide + 0.1, 0.9, 1.7), pants)
		box.call(upper, Vector3(0, 1.0, -0.84), Vector3(wide * 0.7, 1.5, 0.16), pants)
		for side: float in NpcFigure.SIDES:
			box.call(upper, Vector3(side * wide * 0.27, 1.5, 0), Vector3(0.36, 1.5, 1.78), OLIVE if id == "ferro" else pants)
	if id in B_SHIFT:
		upper.add_child(pocket_b(Vector3(0, 1.1, -0.96) * NpcFigure.V, 0.03 * NpcFigure.V))
	if not id in ["quade", "philippa", "bertram", "chet"]:
		for leg: String in ["LegL", "LegR"]:
			box.call(upper.get_parent().get_node(leg), Vector3(0, 1.75, -0.5), Vector3(wide * 0.26, 0.7, 0.12), Color("#7a4a33") if id in B_SHIFT else PATCH)
	match id:
		"tamsin":
			box.call(head, Vector3(0, 2.8, 0.1), Vector3(2.3, 0.5, 2.0), hair)
			for side: float in NpcFigure.SIDES:
				box.call(head, Vector3(side * 1.5, 1.4, 0.2), Vector3(0.6, 1.9, 1.7), hair)
			var board: Node3D = figure._joint(upper, "Clipboard", Vector3(0, 1.15, -1.5))
			box.call(board, Vector3.ZERO, Vector3(1.5, 1.9, 0.16), Color("#8a5a38"))
			box.call(board, Vector3(0, 0.9, -0.06), Vector3(0.7, 0.26, 0.2), STEEL)
		"ferro":
			for tuft: Vector3 in [Vector3(-0.9, 2.9, -0.5), Vector3(0.2, 3.0, 0.3), Vector3(1.0, 2.85, -0.2)]:
				box.call(head, tuft, Vector3(0.8, 0.6, 0.9), hair)
			box.call(head, Vector3(0, 0.45, -1.18), Vector3(1.3, 0.4, 0.1), Color("#fffaf0"))
			var spanner: Node3D = figure._joint(upper, "Spanner", Vector3(-1.2, 1.2, -1.95))
			box.call(spanner, Vector3.ZERO, Vector3(0.34, 2.0, 0.22), STEEL)
			for side: float in NpcFigure.SIDES:
				box.call(spanner, Vector3(side * 0.28, 1.2, 0), Vector3(0.26, 0.6, 0.24), STEEL)
			var bag: Node3D = figure._joint(upper, "LaundryBag", Vector3(0.7, 1.2, 2.0))
			box.call(bag, Vector3.ZERO, Vector3(2.9, 3.0, 2.3), LAUNDRY)
			box.call(bag, Vector3(0, 1.8, 0), Vector3(1.3, 0.7, 1.2), LAUNDRY)
			box.call(bag, Vector3(1.0, 0.5, -1.17), Vector3(0.7, 0.7, 0.1), Color("#6f8a4c"))
			box.call(bag, Vector3(1.47, -0.5, 0.1), Vector3(0.1, 0.9, 0.9), Color("#a4502f"))
			box.call(bag, Vector3(0, 0.3, 1.17), Vector3(0.9, 0.9, 0.1), Color("#6f8a4c"))
		"posy":
			var hat: Node3D = figure._joint(head, "SunHat", Vector3(0, 2.6, 0.2))
			hat.rotation.x = 0.2
			box.call(hat, Vector3.ZERO, Vector3(4.6, 0.24, 4.4), Color("#e6d3a3"))
			box.call(hat, Vector3(0, 0.55, 0), Vector3(2.6, 0.9, 2.4), Color("#e6d3a3"))
			box.call(hat, Vector3(0, 0.3, 0), Vector3(2.7, 0.36, 2.5), OLIVE)
			var braid: Node3D = figure._joint(head, "SideBraid", Vector3(1.45, 0, -0.7))
			box.call(braid, Vector3.ZERO, Vector3(0.6, 2.0, 0.6), hair)
			box.call(braid, Vector3(0, -0.8, 0), Vector3(0.68, 0.24, 0.68), CREAM)
			var jar: Node3D = figure._joint(upper, "SeedlingJar", Vector3(0, 0.95, -1.9))
			box.call(jar, Vector3.ZERO, Vector3(1.0, 0.7, 1.0), Color("#4b2f22"))
			box.call(jar, Vector3(0, 0.5, 0), Vector3(1.1, 0.3, 1.1), Color("#dff4f2"))
			box.call(jar, Vector3(0, 1.0, 0), Vector3(0.14, 0.8, 0.14), LEAF)
			box.call(jar, Vector3(0, 1.4, 0), Vector3(1.2, 0.2, 0.5), LEAF)
		"dov":
			for tuft: Vector3 in [Vector3(-0.9, 3.0, -0.4), Vector3(0.1, 3.2, 0.2), Vector3(1.0, 2.95, -0.1), Vector3(-0.2, 2.9, -1.0)]:
				box.call(head, tuft, Vector3(0.9, 0.8, 0.9), hair)
			box.call(head, Vector3(-0.62, 1.7, -1.22), Vector3(0.8, 0.18, 0.12), hair).rotation.z = -0.25
			box.call(head, Vector3(0.62, 1.42, -1.22), Vector3(0.8, 0.18, 0.12), hair)
			var folded: Node3D = figure._joint(upper, "FoldedArms", Vector3(0, 0.9, -1.3))
			for arm: Node3D in arms:  # The rest of them is in front of him.
				arm.scale.y = 0.62
			box.call(folded, Vector3(0, -0.2, 0), Vector3(3.3, 0.6, 0.7), cloth.lightened(0.06))
			box.call(folded, Vector3(0, 0.3, -0.15), Vector3(3.3, 0.6, 0.7), cloth.lightened(0.12))
			box.call(folded, Vector3(1.1, 0.3, -0.25), Vector3(0.6, 0.64, 0.7), skin)
			box.call(folded, Vector3(-1.1, -0.2, -0.1), Vector3(0.6, 0.64, 0.7), skin)
		"quade":
			var cap: Node3D = figure._joint(head, "StewardCap", Vector3(0, 2.66, 0))
			box.call(cap, Vector3.ZERO, Vector3(2.9, 0.6, 2.66), cloth)
			box.call(cap, Vector3(0, -0.26, -1.5), Vector3(2.3, 0.18, 0.7), DARK)
			box.call(cap, Vector3(0, 0.02, -1.36), Vector3(0.6, 0.4, 0.1), trim)
			box.call(head, Vector3(0, 1.3, 1.6), Vector3(1.2, 1.2, 0.8), hair)
			box.call(upper, Vector3(0, 2.1, 0), Vector3(1.7, 0.34, 1.72), trim)
		"aggie":
			for side: float in NpcFigure.SIDES:
				box.call(head, Vector3(side * 0.62, 1.52, -1.22), Vector3(0.8, 0.2, 0.12), hair.darkened(0.4)).rotation.z = side * 0.07
				box.call(head, Vector3(side * 1.45, 1.5, 0.1), Vector3(0.5, 1.8, 1.8), hair)
			var braid: Node3D = figure._joint(head, "SideBraid", Vector3(1.2, -0.4, -1.15))
			box.call(braid, Vector3.ZERO, Vector3(0.75, 2.2, 0.6), hair)
			box.call(braid, Vector3(0, -0.8, 0), Vector3(0.82, 0.24, 0.68), Color("#7a4a33"))
		"wendell":
			for side: float in NpcFigure.SIDES:
				box.call(head, Vector3(side * 0.64, 1.0, -1.17), Vector3(0.96, 0.96, 0.08), BRASS)
				box.call(head, Vector3(side * 0.64, 1.0, -1.2), Vector3(0.74, 0.74, 0.08), Color("#fffaf2"))
				box.call(head, Vector3(side * 0.62, 1.0, -1.24), Vector3(0.3, 0.44, 0.08), DARK)
			box.call(head, Vector3(0, 0.44, -1.24), Vector3(1.4, 0.32, 0.18), hair)
			var ruler: Node3D = figure._joint(upper, "Ruler", Vector3(1.6, 1.1, -1.9))
			box.call(ruler, Vector3.ZERO, Vector3(0.5, 4.2, 0.14), BRASS)
			for i: int in 6:
				box.call(ruler, Vector3(0.1, -1.7 + i * 0.68, -0.09), Vector3(0.28, 0.08, 0.04), DARK)
			var cards: Node3D = figure._joint(upper, "Cards", Vector3(-1.1, 1.05, -1.75))
			box.call(cards, Vector3.ZERO, Vector3(1.4, 0.6, 0.9), CREAM.lightened(0.35))
		"juniper":
			for side: float in NpcFigure.SIDES:
				box.call(head, Vector3(side * 1.4, 1.1, 0.2), Vector3(0.5, 2.2, 2.1), hair)
			box.call(head, Vector3(0, 2.0, -1.2), Vector3(2.4, 0.4, 0.2), hair)
			var finger: Node3D = figure._joint(arms[0], "PointingHand", Vector3(0, -2.3, -0.08))
			box.call(finger, Vector3.ZERO, Vector3(0.26, 0.8, 0.3), skin)
		"philippa":
			box.call(head, Vector3(0, 3.0, 0.5), Vector3(1.7, 1.0, 1.6), hair)
			var pencil: Node3D = figure._joint(head, "RedPencil", Vector3(0.2, 3.1, 0.5))
			pencil.rotation.z = 0.3
			box.call(pencil, Vector3.ZERO, Vector3(2.6, 0.18, 0.18), PENCIL)
			box.call(upper, Vector3(0, 1.5, 0.1), Vector3(3.1, 1.0, 2.1), trim)
			for side: float in NpcFigure.SIDES:
				box.call(upper, Vector3(side * 0.7, 0.6, -0.95), Vector3(0.6, 1.8, 0.16), trim)
		"bertram":
			var hat: Node3D = figure._joint(head, "CooksHat", Vector3(0, 2.7, 0))
			box.call(hat, Vector3.ZERO, Vector3(2.8, 0.6, 2.6), trim)
			box.call(hat, Vector3(0, 0.8, 0), Vector3(3.1, 1.2, 2.8), trim)
			box.call(upper, Vector3(0, 0.6, -0.95), Vector3(2.2, 2.4, 0.16), trim)
			box.call(upper, Vector3(0, 2.1, 0), Vector3(1.7, 0.34, 1.72), PENCIL)
			for side: float in NpcFigure.SIDES:
				box.call(head, Vector3(side * 0.62, 1.55, -1.22), Vector3(0.8, 0.18, 0.12), hair).rotation.z = -side * 0.3
		"chet":
			var vest: Node3D = figure._joint(upper, "NeonVest", Vector3.ZERO)
			for up: float in [0.35, 1.25]:
				box.call(vest, Vector3(0, up, 0), Vector3(2.8, 0.32, 1.72), Color("#f4f6ea"))
			box.call(vest, Vector3(0, 0.9, -0.84), Vector3(0.2, 2.2, 0.08), trim)
			box.call(upper, Vector3(0, 2.1, 0), Vector3(1.7, 0.34, 1.72), trim)
			box.call(head, Vector3(0, 0.5, -1.26), Vector3(1.7, 0.4, 0.22), hair)
			box.call(head, Vector3(1.36, 1.5, -0.3), Vector3(0.18, 0.2, 1.5), NpcFigure.BRASS)
