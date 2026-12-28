extends Node3D
## Joint origins are in the drawing's units. Only this root carries the farm scale.

const Art := preload("res://scripts/world/meeting_models.gd")
const FIT: Dictionary[String, float] = {"hen": 0.77, "goat": 0.95, "rabbit": 0.69}
const SIZES: Array[float] = [1.0, 0.91, 1.07, 0.97]
# [PLACEHOLDER] A companion's bounds: speed per metre behind, its limits (m/s) and the time in the air.
const CHASE_RATE := 5.0
const CHASE_MIN_MPS := 2.6
const CHASE_MAX_MPS := 14.0
const CHASE_AIR_S := 0.2
# How long a whole hop takes on the spot, when a turn or a stop interrupts a bound.
const TURN_HOP_S := 0.2

var kind: String
var body: MeshInstance3D
var head: MeshInstance3D
var eyes: Array[MeshInstance3D] = []
var ears: Array[MeshInstance3D] = []
var feet: Array[MeshInstance3D] = []
var stance: Array[Vector3] = []

# Phase is measured along the path, even when the pace changes.
var age: float
var joy: float
var _travel: float
var _settle: float
var _landing: float
var _rest: float
var _pace: float
var _attention: float
var _fold: float


func _init(species: String, size: float, index: int = 0) -> void:
	kind = species
	age = 2.27 * index + 0.73 * species.length()
	scale = Vector3.ONE * size * FIT[kind] * SIZES[index % SIZES.size()]
	var pied := index % 2 == 1
	body = _part(self, "Body", Art.body.bind(kind, true, pied), Vector3.ZERO, str(pied))
	head = _part(body, "Head", Art.head.bind(kind, true), Art.NECK[kind])
	for s: int in [-1, 1]:
		eyes.append(_part(head, "Eye", Art.eyes.bind(kind, true), Art.eye_at(kind, s)))
		if kind != "hen":
			ears.append(_part(head, "Ear", Art.ear.bind(kind, s, true), Art.ear_base(kind, s), str(s)))
	if index == 2 and not ears.is_empty():
		_fold = 0.41
		ears[0].rotation.z = _fold
	stance = Art.stance(kind)
	for at: Vector3 in stance:
		feet.append(_part(self, "Foot", Art.foot.bind(kind, true), at))


func _part(parent: Node3D, label: String, draw: Callable, at: Vector3, style: String = "") -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label + str(parent.get_child_count())
	part.mesh = Art.model(draw, "paws_" + kind + label + style)
	part.position = at
	parent.add_child(part)
	return part


func reset() -> void:
	_settle = 0
	_travel = 0
	_landing = 0
	_rest = 0
	_pace = 0
	_attention = 0
	joy = 0
	position.y = 0
	body.position = Vector3.ZERO
	head.position = Art.NECK[kind]
	head.rotation = Vector3.ZERO
	for eye: MeshInstance3D in eyes:
		eye.scale.y = 1
	if not ears.is_empty():
		ears[0].rotation.z = _fold
	for i: int in feet.size():
		feet[i].position = stance[i]


# A nest keeps the bottom of the hen's sit without advancing the idle.
func sit_hen() -> void:
	if kind == "hen":
		body.position.y = -0.77


func ground(at: Vector3) -> void:
	# All three homes are level. Only sample individual soles on the rim or dug ground.
	if GameState.dug.is_empty() and Vector2(at.x, at.z).length() < Terrain.FARM_LEVEL_M - 1:
		return
	for i: int in feet.size():
		var sole := feet[i].global_position
		var rise := (Terrain.height(Vector2(sole.x, sole.z), GameState.dug) - at.y) / scale.y
		feet[i].position.y += rise


func bounding() -> bool:
	return _landing > 0 and _rest <= 0


# Shorten the last bound so the rabbit lands before it stops.
func bound(step: float, left: float, fleeing: bool) -> float:
	return _leap(step * 1.45, left, 9.0 * scale.x, 0.065 if fleeing else 0.19)


## A companion's bound. The further behind it is, the longer and faster the bound and the shorter the rest.
func chase(delta: float, left: float) -> float:
	if _landing == 0:
		_pace = clampf(left * CHASE_RATE, CHASE_MIN_MPS, CHASE_MAX_MPS)
	return _leap(_pace * delta, left, maxf(9.0 * scale.x, _pace * CHASE_AIR_S), 0.065 / maxf(1, left))


func _leap(step: float, left: float, length: float, rest: float) -> float:
	if _rest > 0:
		return 0
	if _landing == 0:
		_landing = minf(left, length)
	var distance := minf(_landing - _travel, minf(left, step))
	_travel += distance
	if _travel >= _landing - 0.00001:
		_rest = rest
	return distance


func advance(delta: float, meters: float, look: float = 0, nearby: bool = false) -> void:
	age += delta
	joy = maxf(0, joy - delta)
	var walking := meters > 0
	var rabbit := kind == "rabbit"
	var hop := 0.0
	var beat := 0.0
	if rabbit:
		if not walking:
			_rest = maxf(0, _rest - delta)
			# Come down from an interrupted bound on the spot, at an even pace.
			_travel = minf(_travel + _landing * delta / TURN_HOP_S, _landing)
			if _travel >= _landing - 0.00001:
				_landing = 0
				_travel = 0
		if _landing > 0:
			hop = sin(PI * _travel / _landing)
		for i: int in feet.size():
			var tuck := 0.72 if stance[i].z < 0 else -1.05
			feet[i].position = stance[i] + Vector3(0, 0.75, tuck) * hop
	else:
		if walking:
			_settle = 0
			beat = _step(meters / scale.x)
		elif _travel > 0:
			# Put the raised foot down first, then bring the other underneath.
			_settle = minf(_settle + delta * 10, 2)
			_step(0)
			if _settle == 2:
				_travel = 0
		if _travel == 0:
			for i: int in feet.size():
				feet[i].position = stance[i]
	position.y = 0.16 * sin(PI * joy / 0.38) + 0.14 * hop
	var blink := 1.0 - 0.93 * smoothstep(0.0, 0.08, 0.08 - absf(fmod(age, 3.71) - 1.2))
	for eye: MeshInstance3D in eyes:
		eye.scale.y = blink
	if not ears.is_empty():
		ears[0].rotation.z = _fold + 0.34 * smoothstep(0.72, 1, cos(1.56 * age)) * sin(18 * age) + hop * 0.18
	_attention = move_toward(_attention, float(nearby), delta * 5)
	var idle := 0.0 if walking else 1.0 - _attention
	var sit := idle * smoothstep(0.88, 0.98, cos(0.31 * age))
	var bite := idle * (1 - sit) * smoothstep(0.75, 1, cos(age)) * (0.83 + 0.17 * cos(age * 16))
	body.position.y = 0.09 * sin(2.8 * age) + 0.26 * beat - sit * (1.85 if kind == "goat" else 0.77)
	head.position = Art.NECK[kind] + Vector3(0, -3.15, -2.25) * bite
	var nod := 0.17 * beat if kind == "hen" else 0.055 * beat
	var yaw := clampf(look, -0.95, 0.95) * _attention + idle * 0.42 * sin(1.42 * age)
	head.rotation = Vector3(0.42 * _attention - 0.85 * bite + nod, 0 if walking else yaw, 0.08 * idle * sin(age))


func _step(distance: float) -> float:
	var stride := 5.2 if kind == "hen" else 7.2
	_travel += distance
	var phase := fmod(_travel / stride + 0.25, 1.0)
	for i: int in feet.size():
		# Diagonal hooves take turns. Through contact the foot goes back exactly as far as the body goes forward.
		var t := fmod(phase + (0.5 if i == 1 or i == 2 else 0.0), 1.0)
		var back := t - 0.25
		var lift := 0.0
		if t > 0.5:
			back -= smoothstep(0.5, 1, t)
			lift = sin((t - 0.5) * TAU) * 0.96
		if _settle > 0:
			var progress := clampf(_settle - float(t <= 0.5), 0, 1)
			back *= 1 - progress
			lift = lift * (1 - progress) + 0.46 * sin(progress * PI)
		feet[i].position = stance[i] + Vector3(0, lift, back * stride)
	return absf(sin(phase * TAU))
