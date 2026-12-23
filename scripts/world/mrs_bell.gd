class_name MrsBell
extends Node3D
## Slice 540: Mrs. Bell, a Mexican Redknee of about twenty who lives at the hotel. She is a real
## tarantula and does no tricks: she sits, she walks out, and she molts. The spider herself is the
## game's own redknee, plush in the cute look and voxels in the plain one; only her cork bark and
## her silk are made here.
##
## Everything stays inside SPACE, with the origin in the middle on the soil and the front toward -z.
## Whoever makes her case puts the soil, the glass and the bell there: nothing ever stands on her.

const SPECIES: String = "mexican_redknee"
const POSES: Array[String] = ["bark", "out", "molting", "bright"]
## Wide, tall and deep, metres.
const SPACE := Vector3(1.10, 0.45, 0.50)
## From foot to foot (TankRoom.leg_span): larger than a pet. [PLACEHOLDER], as every number below.
const SPAN_M: float = 0.445
const SKIN_SIZE: float = 0.94
const PLAIN := "res://assets/voxels/mexican_redknee.glb"
const PLAIN_SKIN := "res://assets/voxels/tarantula_exuvia.glb"
## Where she is in each pose, and how far she is turned from facing the front, degrees.
const STANDS: Dictionary[String, Array] = {
	"bark": [Vector3(-0.15, 0.0, -0.02), -78.0],
	"out": [Vector3(0.24, 0.0, 0.0), -24.0],
	"molting": [Vector3(0.24, 0.0, 0.0), -58.0],
	"bright": [Vector3(0.34, 0.0, 0.0), 10.0],
}
const SKIN_AT := Vector3(-0.045, 0.0, -0.03)
const SKIN_TURN: float = -35.0
## How far her legs are drawn in on her back: loosely, for a molt. All the way in is a dead spider's.
const LOOSE: float = 0.27
const SILK_M: float = 0.012

## The bark: a curved piece of cork oak, in tenths of a metre.
const BARK_AT := Vector3(-3.62, 0.0, 0.0)
const BARK_TURN: float = 13.0
const BARK_HALF := Vector3(1.25, 2.3, 1.8)
const BARK_THICK: float = 0.3
const BARK := Color("#7a563c")
const FURROW := Color("#4a3227")
const CORK := Color("#c79468")
const MOSS := Color("#7f8f55")
const SILK := Color("#cfc5b8")

static var _meshes: Dictionary[String, ArrayMesh] = {}

var pose_id: String = ""
var _her: Node3D
var _spider: Node3D
var _skin: Node3D
var _silk: MeshInstance3D
## How high her back is over the ground when she stands.
var _back_m: float = 0.0


static func make() -> MrsBell:
	var out := MrsBell.new()
	out.name = "MrsBell"
	out._assemble()
	out.pose("bark")
	return out


## Stands her in one of POSES. One that is not known is "bark": at home.
func pose(id: String) -> void:
	pose_id = id if id in POSES else "bark"
	var molting: bool = pose_id == "molting"
	var turn := Basis(Vector3.UP, deg_to_rad(STANDS[pose_id][1]))
	if molting:
		turn = turn * Basis(Vector3.BACK, PI)
	_her.transform = Transform3D(turn, STANDS[pose_id][0])
	_her.position.y = _back_m + SILK_M if molting else 0.0
	_silk.visible = molting
	_skin.visible = pose_id == "bright"
	var plush := _spider as PlushSpider
	if plush != null:
		PlushSpider.molt(plush, Molts.Stage.MOLTING if molting else Molts.Stage.BRIGHT, LOOSE if molting else 0.0)
		plush.idles = pose_id == "out"
		plush.resting = pose_id != "out"


func _assemble() -> void:
	_part("Bark", _bark)
	_silk = _part("Silk", _spin)
	_silk.position = STANDS["molting"][0]
	_her = Node3D.new()
	_her.name = "Her"
	add_child(_her)
	_spider = _sized(_body(false), SPAN_M)
	_spider.name = "Spider"
	_her.add_child(_spider)
	_back_m = _bounds(_spider).end.y
	_skin = Node3D.new()
	_skin.name = "OldSkin"
	_skin.position = SKIN_AT
	_skin.rotation_degrees.y = SKIN_TURN if CuteLook.enabled() else 6.0
	add_child(_skin)
	var husk: Node3D = _body(true)
	if husk is PlushSpider:
		husk.scale = _spider.scale * SKIN_SIZE
	else:
		_sized(husk, SPAN_M * SKIN_SIZE)
	_skin.add_child(husk)


static func _body(old: bool) -> Node3D:
	if CuteLook.enabled():
		return PlushSpider.make(SPECIES, PlushLooks.Form.ADULT, old)
	return (load(PLAIN_SKIN if old else PLAIN) as PackedScene).instantiate() as Node3D


## Scales `body` until its legs span `span`, and stands it on the origin.
static func _sized(body: Node3D, span: float) -> Node3D:
	body.scale *= span / TankRoom.leg_span(body)
	var box: AABB = _bounds(body)
	body.position -= Vector3(box.get_center().x, box.position.y, box.get_center().z)
	return body


## The box round everything `of` is made of, as its parent sees it.
static func _bounds(of: Node3D) -> AABB:
	var out := AABB()
	for part: Node in of.find_children("*", "MeshInstance3D", true, false) + [of]:
		if not part is MeshInstance3D:
			continue
		var at := Transform3D.IDENTITY
		var up: Node = part
		while up != of.get_parent() and up is Node3D:
			at = (up as Node3D).transform * at
			up = up.get_parent()
		var box: AABB = at * (part as MeshInstance3D).mesh.get_aabb()
		out = box if out.size == Vector3.ZERO else out.merge(box)
	return out


## A mesh of soft clay, made once for every copy of her.
func _part(part: String, shapes: Callable) -> MeshInstance3D:
	if not _meshes.has(part):
		var clay := StoryClay.new()
		shapes.call(clay)
		_meshes[part] = clay.mesh()
	var node := MeshInstance3D.new()
	node.name = part
	node.mesh = _meshes[part]
	add_child(node)
	return node


## How proud the bark stands at `round_at` (0 at one foot, PI at the other) and `along` (-1 to 1):
## long plates with furrows between them, broken across here and there.
static func _rough(round_at: float, along: float) -> float:
	var bend: float = round_at * 11.0 + 0.9 * sin(along * 2.6 + round_at * 2.0) + 0.3 * sin(along * 7.0)
	var plate: float = sqrt(absf(sin(bend)))
	var row: float = floorf(bend / PI)
	var crack: float = pow(absf(sin(along * 2.7 + row * 1.9)), 30.0)
	return 0.34 * plate * (1.0 - 0.7 * crack) + 0.05 * sin(row * 5.0) - 0.16


## A point of the bark's shell, `out` tenths of a metre outside its inner face.
static func _shell(round_at: float, along: float, out: float) -> Vector3:
	var end: float = 1.0 + 0.09 * sin(round_at * 5.0 + 0.6) + 0.05 * sin(round_at * 13.0)  # Broken, not sawn.
	var high: float = pow(sin(round_at), 0.8) if round_at < PI else 0.0
	return Vector3(along * BARK_HALF.x * end, high * (BARK_HALF.y + out) - 0.12, -cos(round_at) * (BARK_HALF.z + out))


static func _arch(clay: StoryClay, from: float, to: float, longer: float, tint: Color, rough: bool) -> void:
	var rows: int = 110 if rough else 48
	var ups: int = 22 if rough else 10
	var loops: Array[PackedVector3Array] = []
	for i: int in rows + 1:
		var round_at: float = PI * i / rows
		var loop := PackedVector3Array()
		for k: int in ups:
			var along: float = lerpf(-1.0, 1.0, k / (ups - 1.0))
			var soft: float = 0.12 * pow(absf(along), 8.0)
			loop.append(_shell(round_at, along * longer, to - soft + (_rough(round_at, along) if rough else 0.0)))
		for k: int in ups:
			loop.append(_shell(round_at, lerpf(1.0, -1.0, k / (ups - 1.0)) * longer, from))
		loops.append(loop)
	clay.skin(loops, tint)


static func _bark(clay: StoryClay) -> void:
	clay.place = Transform3D(Basis(Vector3.UP, deg_to_rad(BARK_TURN)), BARK_AT)
	_arch(clay, 0.1, BARK_THICK, 1.0, BARK, true)
	_arch(clay, 0.05, BARK_THICK - 0.03, 0.985, FURROW, false)
	_arch(clay, 0.0, 0.14, 1.03, CORK, false)
	for spot: Array in [[1.1, -0.35, 0.75], [1.32, 0.2, 0.5], [0.85, 0.45, 0.42], [2.2, 0.5, 0.5]]:
		var at: Vector3 = _shell(spot[0], spot[1], BARK_THICK + 0.1)
		clay.ball(at, Vector3(spot[2], 0.2, spot[2] * 0.8), MOSS, Vector3(spot[0] - PI * 0.5, spot[1], 0), 12)


## A thin sheet spun over the soil to lie on, tied down at its edge.
static func _spin(clay: StoryClay) -> void:
	var high: float = SILK_M / StoryClay.UNIT_M
	var loops: Array[PackedVector3Array] = []
	for ring: Array in [[1.0, 0.0], [0.97, 0.7], [0.8, 0.55], [0.55, 0.75], [0.28, 0.85]]:
		var loop := PackedVector3Array()
		for i: int in 48:
			var a: float = TAU * i / 48.0
			var wide: float = float(ring[0]) * (1.0 - 0.07 * absf(sin(a * 5.0 + 0.4)) - 0.03 * sin(a * 3.0))
			loop.append(Vector3(cos(a) * 2.45 * wide, high * float(ring[1]), sin(a) * 2.1 * wide))
		loops.append(loop)
	clay.skin(loops, SILK)
	for i: int in 26:
		var a: float = TAU * i / 26.0 + 0.09 * sin(i * 7.0)
		var b: float = a + 1.9 + 0.5 * sin(i * 3.0)
		var from := Vector3(cos(a) * 2.5, 0.03, sin(a) * 2.14)
		var to := Vector3(cos(b) * 2.3, high * 0.7, sin(b) * 1.95)
		clay.tube([from, (from + to) * 0.5 + Vector3(0, high * 0.75, 0), to], [0.02, 0.024, 0.018], SILK.lightened(0.5), 5)
