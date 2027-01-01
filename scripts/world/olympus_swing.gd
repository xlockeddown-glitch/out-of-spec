class_name OlympusSwing
extends Node3D
## Only the ropes and seat move. A push belongs to this view of the hall.

const Q := preload("res://scripts/quest/sorry_bolt_quest.gd")
const RUST := Color("#A34231")
const CLAY := Color("#E07549")
const INK := Color("#402746")
const BRASS := Color("#FFB03D")
const ROPE := Color("#FFE19B")
const PAINT := Color("#FFF8DA")
const BLUE := Color("#30CDC9")
const RED := Color("#F44444")
const FACE := Vector3(90, 0, 0)
const AXLE := Vector3(0, 2.9, 0)

var seat := MeshInstance3D.new()
var _mount := MeshInstance3D.new()
var _motion: Tween

func _ready() -> void:
	name = "OlympusSwing"
	position = Q.stop() + Vector3(-0.65, 0, -0.6)
	rotation_degrees.y = 52
	add_child(_mount)
	add_child(seat)
	seat.position = AXLE
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(1.41, 1, 0.45)
	lamp.light_color = Color("#FFB664")
	lamp.omni_range = 3.6
	lamp.light_energy = 1.25
	add_child(lamp)
	GameState.side_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	var row: Dictionary = GameState.side_state[Q.ID]
	visible = row.stage != ""
	if visible:
		var straight := Q.straight(GameState)
		_mount.mesh = RoundKit.made("swing_rock_%d" % straight, _rock.bind(straight))
		seat.mesh = RoundKit.made("swing_seat_" + row.pick, _seat.bind(row.pick))

func push() -> void:
	if _motion and _motion.is_running():
		return
	var quarter := TAU * sqrt(Q.tune().rope_m / MoonGravity.MARS_FALL_MPS2) / 4
	_motion = create_tween().set_trans(Tween.TRANS_SINE)
	_motion.tween_property(seat, "rotation:x", -0.4, quarter).set_ease(Tween.EASE_OUT)
	for angle: float in [0.31, -0.22, 0.14, -0.06]:
		_motion.tween_property(seat, "rotation:x", angle, quarter * 2).set_ease(Tween.EASE_IN_OUT)
	_motion.tween_property(seat, "rotation:x", 0.0, quarter).set_ease(Tween.EASE_IN_OUT)

static func _rock(k: RoundKit, straight: int) -> void:
	for side: int in [-1, 1]:
		for i: int in 4:
			var at := Vector3(side * (1.3 - i * 0.08), 0.4 + i * 0.8, -0.96)
			k.box(Vector3(1.06 - i * 0.04, 0.98, 1.13), RUST.lerp(CLAY, i * 0.17), at, Vector3(0, 8 * side, 5 * side), 0.38, 0.25)
	k.box(Vector3(3.4, 0.96, 1.45), CLAY, Vector3(0, 3.25, -0.55), Vector3.ZERO, 0.36, 0.21)
	for i: int in 3:
		k.box(Vector3(1.25, 0.39, 1.16), RUST.lerp(CLAY, 0.6), Vector3(i - 1, 3.68, -0.6), Vector3(0, 7, 6 - i * 5), 0.3, 0.15)
	for side: int in [-1, 1]:
		k.box(Vector3(1.22, 0.66, 0.17), INK, Vector3(side * 0.8, 3.18, 0.17), Vector3.ZERO, 0.07, 0.06)
		k.ring(0.17, 0.055, BRASS, AXLE + Vector3(side * 0.8, -0.02, 0), Vector3(0, 0, 90))
		for x: float in [0.52, 1.08]:
			var tight := straight & 1 << [-1.08, -0.52, 0.52, 1.08].find(side * x)
			var p := Vector3(side * x, 3.2, 0.25)
			k.can(0.26, 0.26, 0.055, BLUE, p, FACE)
			k.can(0.204, 0.204, 0.11, BRASS, p + Vector3.BACK * 0.05, FACE, 6)
			k.rod(p + Vector3(0, 0.16, 0.06), p + Vector3(0, 0.26, 0.06), 0.03, PAINT)
			var mark := Vector3.UP.rotated(Vector3.BACK, 0.0 if tight else side * 0.95)
			k.rod(p + mark * 0.16 + Vector3.BACK * 0.06, p + mark * 0.16 + Vector3.BACK * 0.16, 0.03, PAINT)
			p.z += 0.16
			k.rod(p - mark * 0.08, p + mark * 0.16, 0.03, PAINT)
	var lamp := Vector3(1.4, 0.12, 0.22)
	k.ring(0.17, 0.03, BRASS, lamp + Vector3.UP * 0.65, FACE)
	k.can(0.19, 0.17, 0.55, ROPE, lamp, Vector3.ZERO, 12, 0.06, RoundKit.GLOW)
	k.can(0.29, 0.11, 0.17, RED, lamp + Vector3.UP * 0.49)
	k.can(0.25, 0.24, 0.2, INK, lamp + Vector3.DOWN * 0.12)

static func _seat(k: RoundKit, pick: String) -> void:
	var base := Vector3.DOWN * float(Q.tune().rope_m)
	for side: int in [-1, 1]:
		var top := Vector3(side * 0.8, 0, 0)
		var knot := base + Vector3(side * 0.7, 0, 0)
		k.rod(top, knot, 0.072, ROPE, 12)
		var strand: Array[Vector3] = []
		for i: int in 97:
			strand.append(top.lerp(knot, i / 96.0) + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0) * 0.065)
		k.tube(strand, 0.016, BRASS)
		for i: int in 3:
			k.ring(0.076, 0.031, RED, top + Vector3.DOWN * (0.21 + i * 0.06))
		k.ball(Vector3(0.23, 0.21, 0.23), BRASS, knot)
	k.box(Vector3(1.68, 0.17, 0.68), BLUE if pick == "plank" else INK, base, Vector3.ZERO, 0.14, 0.06)
	match pick:
		"plank":
			for x: float in [-0.51, 0.51]:
				k.box(Vector3(0.09, 0.18, 0.69), PAINT, base + Vector3.RIGHT * x)
		"tractor":
			k.box(Vector3(1.18, 0.27, 0.87), RED, base + Vector3.UP * 0.16, Vector3.ZERO, 0.38, 0.13)
			k.box(Vector3(1.13, 0.68, 0.25), RED, base + Vector3(0, 0.46, -0.38), Vector3(-13, 0, 0), 0.12, 0.12)
			for x: float in [-0.25, 0, 0.25]:
				k.ball(Vector3(0.13, 0.13, 0.06), INK, base + Vector3(x, 0.57, -0.28))
		"bucket":
			k.can(0.47, 0.64, 0.62, BRASS, base, Vector3.ZERO, 24)
			k.ring(0.59, 0.08, ROPE, base + Vector3.UP * 0.6)
			k.can(0.53, 0.53, 0.03, RUST, base + Vector3.UP * 0.6)
