class_name TrapezePoses
extends RefCounted
## Puts a Tolliver on a bar, in the air or in the net (slice 1030). Works on a figure whose own
## movement is switched off, and moves its arms and legs at the joints, never its shape.
##
## A shape is where the right palm is from its shoulder (the left one is mirrored), which way the
## elbow points, and how far the thigh, shin and head turn. Two shapes blend evenly.

const HANG := {"hand": Vector3(-0.02, 0.435, -0.03), "elbow": Vector3(1, 0, -0.3), "thigh": 0.10, "shin": -0.22, "apart": 0.03, "head": 0.20}
const LIFT := {"hand": Vector3(-0.02, 0.435, -0.03), "elbow": Vector3(1, 0, -0.3), "thigh": 0.95, "shin": -0.75, "apart": 0.04, "head": 0.05}
const TRAIL := {"hand": Vector3(-0.02, 0.435, -0.03), "elbow": Vector3(1, 0, -0.3), "thigh": -0.38, "shin": -0.42, "apart": 0.05, "head": 0.30}
const REACH := {"hand": Vector3(0.0, 0.27, -0.33), "elbow": Vector3(1, -0.4, 0), "thigh": -0.10, "shin": -0.55, "apart": 0.10, "head": -0.06}
const TUCK := {"hand": Vector3(-0.03, -0.27, -0.25), "elbow": Vector3(1, -0.2, 0.2), "thigh": 1.95, "shin": -2.05, "apart": 0.06, "head": -0.30}
const LIE := {"hand": Vector3(0.34, 0.20, 0.02), "elbow": Vector3(0.3, -1, 0.3), "thigh": 0.50, "shin": -0.60, "apart": 0.16, "head": -0.34}
const SPRAWL := {"hand": Vector3(0.30, 0.26, -0.16), "elbow": Vector3(0.3, -1, 0.3), "thigh": 0.95, "shin": -0.55, "apart": 0.20, "head": -0.45}
const HOLD := {"hand": Vector3(-0.05, 0.06, -0.27), "elbow": Vector3(1, -0.8, 0), "thigh": 0.35, "shin": -0.75, "apart": 0.08, "head": 0.05}
## Upside down from the knees, arms down to whoever is coming.
const KNEES := {"hand": Vector3(-0.03, 0.42, -0.10), "elbow": Vector3(1, 0, -0.3), "thigh": 0.12, "shin": -2.05, "apart": 0.07, "head": 0.42}

## Hanging from Bruno's hands with the knees up, clear of the net (slice 1033).
const KNEES_UP := {"hand": Vector3(-0.02, 0.435, -0.03), "elbow": Vector3(1, 0, -0.3), "thigh": 1.55, "shin": -1.75, "apart": 0.05, "head": 0.0}
## On his feet on the bar, a hand on each rope (slice 1032).
const STAND := {"hand": Vector3(0.30, 0.20, -0.02), "elbow": Vector3(0.2, -1, 0.3), "thigh": 0.0, "shin": 0.0, "apart": 0.02, "head": 0.04}

## An upper arm of a person of size 1. The shapes are made for that size.
const ARM_M: float = 0.2005
## Half as thick as the bar.
const BAR_R: float = 0.027

var figure: NpcFigure
var _rig: FigurePoses
var _size: float
## The point of the figure that rides on the act's own path: the middle of the body under the palms.
var _middle: Vector3
## Where a bar lies in the crook of the knees.
var _crook: Vector3


func _init(who: NpcFigure) -> void:
	figure = who
	figure.set_process(false)
	_rig = FigurePoses.new(who.npc_id, who._body, who._upper, who._head, who._arms, who._legs, who._hip_m)
	_size = _rig._fores[1].position.length() / ARM_M
	shape(HANG)
	_middle = palms() + Vector3.DOWN * CatchAct.BODY_M
	shape(KNEES)
	_crook = Vector3(0, _place(_rig._shins[1]).y + 0.045 * _size, 0.075 * _size)
	stand()


## Back to the figure's own ways of standing.
func stand() -> void:
	_rig.clear()
	figure.set_process(true)


static func blend(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var out: Dictionary = {}
	for key: String in a:
		out[key] = lerp(a[key], b[key], k)
	return out


## Takes `to` at once.
func shape(to: Dictionary) -> void:
	_rig.clear()
	figure._upper.position.y = figure._hip_m
	figure._upper.rotation = Vector3.ZERO
	figure._head.rotation = Vector3(to.head, 0, 0)
	for i: int in 2:
		var side: float = NpcFigure.SIDES[i]
		var hand: Vector3 = to.hand
		var elbow: Vector3 = to.elbow
		_rig._hand(i, figure._arms[i].position + Vector3(side * hand.x, hand.y, hand.z) * _size, Vector3(side * elbow.x, elbow.y, elbow.z), 0.0, 1.0)
		figure._legs[i].rotation = Vector3(to.thigh, 0, side * to.apart)
		_rig._shins[i].rotation = Vector3(to.shin, 0, 0)


## The point halfway between the palms, from the soles.
func palms() -> Vector3:
	return (palm(0) + palm(1)) * 0.5


func palm(i: int) -> Vector3:
	var reach: Vector3 = _rig._palm
	reach.x *= NpcFigure.SIDES[i]
	return _place(_rig._fores[i]) + _turn(_rig._fores[i]) * reach


## A joint's place in the figure's own space, in or out of the scene.
func _place(node: Node3D) -> Vector3:
	return _to_figure(node).origin


func _turn(node: Node3D) -> Basis:
	return _to_figure(node).basis


func _to_figure(node: Node3D) -> Transform3D:
	var out: Transform3D = node.transform
	var up: Node = node.get_parent()
	while up != figure:
		out = (up as Node3D).transform * out
		up = up.get_parent()
	return out


## Facing east and leaning back by `tilt`, turned `yaw` about the body's own line, with the middle of
## the body at `at`.
func set_down(at: Vector3, tilt: float, yaw: float = 0.0) -> void:
	var turn := Basis(Vector3.BACK, tilt) * Basis(Vector3.UP, -PI * 0.5 + yaw)
	figure.transform = Transform3D(turn, at - turn * _middle)


## On the bar: the palms are held to it exactly.
func hang(bar: Vector3, angle: float) -> void:
	var turn := Basis(Vector3.BACK, angle) * Basis(Vector3.UP, -PI * 0.5)
	figure.transform = Transform3D(turn, bar - turn * palms())


## On the bar: the soles are on it, and each hand holds the rope beside it.
func stand_on(bar: Vector3, angle: float, rope_z: float) -> void:
	shape(STAND)
	var turn := Basis(Vector3.BACK, angle) * Basis(Vector3.UP, -PI * 0.5)
	figure.transform = Transform3D(turn, bar + turn * Vector3.UP * BAR_R)
	for hand: int in 2:
		var at: Vector3 = figure.transform * palm(hand)
		var side: float = signf(at.z - bar.z)
		hand_to(hand, bar + Basis(Vector3.BACK, angle) * Vector3(0, (at - bar).dot(turn.y), side * rope_z))


## Upside down with the bar in the crook of the knees, facing the flyers.
func hang_by_knees(bar: Vector3, angle: float) -> void:
	shape(KNEES)
	var turn := Basis(Vector3.BACK, angle + PI) * Basis(Vector3.UP, -PI * 0.5)
	figure.transform = Transform3D(turn, bar - turn * _crook)


## Puts one palm on a place given in the figure's parent's space, as far as the arm reaches.
func hand_to(i: int, at: Vector3, much: float = 1.0) -> void:
	var local: Vector3 = figure._upper.transform.affine_inverse() * (figure._body.transform.affine_inverse() * (figure.transform.affine_inverse() * at))
	_rig._hand(i, local, Vector3(NpcFigure.SIDES[i], -0.3, 0), 0.0, much)


## The shape for each moment of a catch that works.
static func catch_shape(part: String, along: float) -> Dictionary:
	match part:
		"fly":
			return blend(blend(HANG, LIFT, 0.7), REACH, smoothstep(0.0, 0.45, along))
		"caught":  # Long at both ends of the swing, knees up whenever the net is close below.
			var low: float = maxf(1.0 - absf(along - 1.0 / 3.0) / 0.24, (along - 0.78) / 0.22)
			return blend(blend(REACH, HANG, smoothstep(0.0, 0.14, along)), KNEES_UP, smoothstep(0.0, 0.8, low))
		"drop":
			return blend(KNEES_UP, LIE, smoothstep(0.1, 1.0, along))
	return shape_for(part, along, 0, false)


## The shape for each moment of a try. `pair` is for two who hold on to each other.
static func shape_for(part: String, along: float, turns: int, pair: bool) -> Dictionary:
	match part:
		"stand":
			return HANG
		"swing":  # Knees up over the edge, long through the bottom, legs ahead at the end.
			if along < 0.35:
				return blend(HANG, LIFT, smoothstep(0.0, 0.18, along) - smoothstep(0.18, 0.35, along))
			return blend(blend(HANG, TRAIL, smoothstep(0.35, 0.6, along)), LIFT, smoothstep(0.66, 1.0, along) * 0.7)
		"fly":
			if pair:
				return blend(blend(LIFT, HOLD, smoothstep(0.0, 0.35, along)), SPRAWL, smoothstep(0.88, 1.0, along) * 0.2)
			if turns > 0:
				return blend(blend(blend(LIFT, TUCK, smoothstep(0.0, 0.22, along)), REACH, smoothstep(0.62, 0.8, along)), LIE, smoothstep(0.85, 1.0, along))
			return blend(blend(LIFT, REACH, smoothstep(0.0, 0.3, along)), LIE, smoothstep(0.62, 1.0, along))
	var down: float = smoothstep(0.0, 0.12, along) - smoothstep(0.2, 0.4, along)
	return blend(HOLD if pair else LIE, SPRAWL, down * (0.3 if pair else 1.0))
