class_name FigurePoses
extends RefCounted
## Things a figure can do besides stand and walk: sit in a chair, blow a whistle, wave, swim.
## NpcFigure.act("sit") starts one and act("") ends it; the figure eases in and out.
##
## Anybody can take a pose. A model whose arms and legs are cut at the elbow and the knee (nodes
## ForeL/ForeR and ShinL/ShinR, see CastArt) bends there. The others keep their limbs straight.

const SIT := "sit"
const WHISTLE := "whistle"
const WAVE := "wave"
const SWIM := "swim"
const ALL: Array[String] = [SIT, WHISTLE, WAVE, SWIM]

## What a chair has to offer, in meters from the figure's own origin: the origin is level with the
## soles, right under the hips. Stand a figure at a tall chair's footrest height, not on the ground.
const SEAT_M: float = 0.20
## The top of the right armrest where the palm lies; the left one is mirrored.
const ARMREST := Vector3(0.325, 0.50, -0.20)
## The palm's middle rides this far above the armrest.
const PALM_M: float = 0.050
## Swimmers lie this far under the surface, which is at the origin.
const SWIM_DEPTH_M: float = 0.10
const SWIM_PITCH: float = -1.22
const STROKE_S: float = 3.4
const EASE_PER_S: float = 3.5

## Where a cut arm's palm is, from its elbow. Straight arms use STRAIGHT, from the shoulder.
const PALM: Dictionary[String, Vector3] = {"odile": Vector3(0.030, -0.245, -0.036),
	"zaza": Vector3(0.033, -0.223, -0.035),
	"bruno": Vector3(0.039, -0.264, -0.042),
	"flip": Vector3(0.035, -0.240, -0.038),
	"dell": Vector3(0.035, -0.240, -0.038),
	"gus": Vector3(0.035, -0.238, -0.038),
}
const STRAIGHT := Vector3(0.0, -0.36, 0.0)
## Where the palm goes from the whistle in the mouth. A figure can set its own as meta "grip".
const GRIP := Vector3(0.050, -0.070, -0.020)
const MOUTH := Vector3(0.03, 0.10, -0.24)  # from the neck, for a model with no whistle of its own

var pose: String = ""
var amount: float = 0.0

var _next: String = ""
var _body: Node3D
var _upper: Node3D
var _head: Node3D
var _arms: Array[Node3D]
var _legs: Array[Node3D]
var _fores: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _palm: Vector3
var _hip_m: float  # how high the upper body stands without breath, step or hop
var _body_rest: Transform3D
var _leg_rest: Array[Vector3] = []
var _leg_back: float = 0.0  # how far a leg reaches behind its joint: what it lies on when seated
var _stroke: float = 0.0


func _init(id: String, body: Node3D, upper: Node3D, head: Node3D, arms: Array[Node3D], legs: Array[Node3D], hip_m: float) -> void:
	_hip_m = hip_m
	_body = body
	_upper = upper
	_head = head
	_arms = arms
	_legs = legs
	for i: int in 2:
		var end: String = "L" if i == 0 else "R"
		_leg_rest.append(Vector3(legs[i].position.x, legs[i].position.y, 0))
		_fores.append(arms[i].get_node_or_null("Fore" + end))
		_shins.append(legs[i].get_node_or_null("Shin" + end))
	for node: Node in legs[0].find_children("*", "MeshInstance3D", true, false) + ([legs[0]] if legs[0] is MeshInstance3D else []):
		var at := Transform3D.IDENTITY
		var up: Node3D = node
		while up != legs[0]:
			at = up.transform * at
			up = up.get_parent()
		_leg_back = maxf(_leg_back, (at * (node as MeshInstance3D).get_aabb()).end.z)
	_palm = PALM.get(id, STRAIGHT)
	_body_rest = body.transform


func begin(what: String, at_once: bool) -> void:
	_next = what if what in ALL else ""
	if at_once:
		pose = _next
		amount = 0.0 if pose == "" else 1.0


## Puts back what NpcFigure.advance() does not set itself, before it runs.
func clear() -> void:
	_body.transform = _body_rest
	for i: int in 2:
		_legs[i].rotation = Vector3.ZERO
		_legs[i].position = _leg_rest[i]
		if _fores[i] != null:
			_fores[i].rotation = Vector3.ZERO
		if _shins[i] != null:
			_shins[i].rotation = Vector3.ZERO


## After NpcFigure.advance() has posed the figure: blends this pose over that.
func apply(delta: float, time: float) -> void:
	var posed_s: float = delta  # how much of this step the pose shown at its end has had
	if pose != _next:
		var out: float = minf(delta * EASE_PER_S, amount)
		amount -= out
		if amount == 0.0:
			pose = _next
			posed_s = maxf(delta - out / EASE_PER_S, 0.0)
			_stroke = 0.0
	if pose == _next and pose != "":  # What is left of a long step already eases the next pose in.
		amount = minf(amount + posed_s * EASE_PER_S, 1.0)
	_whistle_in_mouth(pose == WHISTLE and amount > 0.7)
	if pose == "":
		return
	var much: float = smoothstep(0.0, 1.0, amount)
	match pose:
		SIT:
			_sit(much)
		WHISTLE:
			_blow(much, time)
		WAVE:
			_wave(much, time)
		SWIM:
			_stroke = 0.0 if GameSettings.reduced_effects() else fmod(_stroke + posed_s / STROKE_S, 1.0)
			_swim(much)


func _sit(much: float) -> void:
	var size: float = _body.scale.y
	# Some legs are drawn from the sole up instead of from the hip down: those turn about the hip too.
	var hip: float = _leg_rest[0].y if _leg_rest[0].y > _upper.position.y * 0.5 else _upper.position.y
	var drop: float = SEAT_M + _leg_back * size - (_body_rest * Vector3(0, hip, 0)).y
	if _shins[0] != null:  # The soles stay where they are.
		drop = -absf(_shins[0].position.y) * size
	_body.position.y += drop * much
	for i: int in 2:
		var side: float = NpcFigure.SIDES[i]
		_legs[i].rotation = Vector3(lerpf(_legs[i].rotation.x, PI / 2, much), -side * 0.10 * much, 0)
		var joint := Vector3(_leg_rest[i].x, hip, 0)
		var seated: Vector3 = joint + _legs[i].basis * (_leg_rest[i] - joint)
		_legs[i].position = _legs[i].position.lerp(seated, much)
		if _shins[i] != null:
			_shins[i].rotation = Vector3(-PI / 2 * much, 0, 0)
		var rest := Vector3(side * ARMREST.x, ARMREST.y + PALM_M, ARMREST.z)
		_hand(i, _in_upper(rest), Vector3(side * 0.6, -0.5, 0.8), -side * PI / 2, much)


func _blow(much: float, time: float) -> void:
	var lips: Vector3 = MOUTH
	var whistle: Node3D = _head.get_node_or_null("WhistleUp")
	if whistle != null:
		lips = whistle.position + (whistle.get_meta("grip", GRIP) as Vector3)
	var puff: float = 0.0 if GameSettings.reduced_effects() else maxf(sin(time * 5.0), 0.0)
	_head.rotation.x += (0.05 + 0.04 * puff) * much
	_hand(1, _head.transform * lips, Vector3(0.75, -0.8, 0.1), 0.5, much)


func _wave(much: float, time: float) -> void:
	var swing: float = 0.0 if GameSettings.reduced_effects() else sin(time * 6.0)
	var at: Vector3 = _arms[1].position + Vector3(0.20 + 0.06 * swing, 0.32, -0.10)
	_head.rotation.z += -0.08 * much
	_hand(1, at, Vector3(1.0, -0.5, 0.1), 0.95, much)


func _swim(much: float) -> void:
	var turn := Basis(Vector3.RIGHT, SWIM_PITCH * much)
	# The water carries a swimmer: no breath, step or hop moves the hips.
	_upper.position.y = lerpf(_upper.position.y, _hip_m, much)
	var chest := Vector3(0, (_body_rest * _upper.position).y + 0.25, 0)
	# Turned about the chest, which ends up just under the surface at the origin.
	var place: Vector3 = chest.lerp(Vector3(0, -SWIM_DEPTH_M, 0), much) - turn * chest
	_body.transform = Transform3D(turn, place) * _body.transform
	_head.rotation.x += 0.80 * much
	var turned: float = _stroke * TAU
	for i: int in 2:
		var side: float = NpcFigure.SIDES[i]
		# Reach out ahead, sweep wide and back, and come home under the chest.
		var ahead: float = 0.06 + 0.24 * cos(turned)
		var wide: float = 0.17 + 0.11 * sin(turned)
		var under: float = -0.12 + 0.07 * sin(turned)
		_hand(i, _arms[i].position + Vector3(side * wide, ahead, under), Vector3(side, 0.1, 0.3), -side * PI / 2, much)
		_legs[i].position = _legs[i].position.lerp(_leg_rest[i], much)
		var kick: float = 0.16 * sin(turned * 2.0 + i * PI)
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, kick - 0.06, much)
		_legs[i].rotation.z = side * 0.07 * much
		if _shins[i] != null:
			_shins[i].rotation.x = lerpf(_shins[i].rotation.x, -0.22 - 0.16 * sin(turned * 2.0 + i * PI + 1.0), much)


## A place given from the figure's origin, seen from the joint the arms hang on.
func _in_upper(at: Vector3) -> Vector3:
	return (_body.transform * _upper.transform).affine_inverse() * at


## Lays palm `i` on `target` (in the upper body's space). `bend_to` is the way the elbow points,
## and `turn` rolls the forearm: a quarter turn brings the palm down, or forward when it is up.
func _hand(i: int, target: Vector3, bend_to: Vector3, turn: float, much: float) -> void:
	var arm: Node3D = _arms[i]
	var fore: Node3D = _fores[i]
	var to: Vector3 = target - arm.position
	if fore == null:
		arm.quaternion = arm.quaternion.slerp(Quaternion(STRAIGHT.normalized(), to.normalized()), much)
		return
	var upper_arm: Vector3 = fore.position
	var palm := Vector3(_palm.x * signf(upper_arm.x), _palm.y, _palm.z)
	var a: float = upper_arm.length()
	var b: float = palm.length()
	var way: Vector3 = to.normalized()
	var far: float = clampf(to.length(), absf(a - b) + 0.001, a + b - 0.001)
	var out: Vector3 = (bend_to - way * bend_to.dot(way)).normalized()
	var along: float = (a * a + far * far - b * b) / (2.0 * far)
	var elbow: Vector3 = way * along + out * sqrt(maxf(a * a - along * along, 0.0))
	var lifted := Quaternion(upper_arm.normalized(), elbow.normalized())
	var rest: Vector3 = lifted.inverse() * (way * far - elbow)
	var bent := Quaternion(palm.normalized(), rest.normalized()) * Quaternion(palm.normalized(), turn)
	arm.quaternion = arm.quaternion.slerp(lifted, much)
	fore.quaternion = fore.quaternion.slerp(bent, much)


func _whistle_in_mouth(up: bool) -> void:
	var lips: Node3D = _head.get_node_or_null("WhistleUp")
	if lips != null:
		lips.visible = up
		if _upper.has_node("Whistle"):
			(_upper.get_node("Whistle") as Node3D).visible = not up
