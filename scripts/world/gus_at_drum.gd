class_name GusAtDrum
extends RefCounted
## Gus Tolliver behind his drum in the circus tank (slice 1033). He lifts the stick before every beat and
## hits the drum exactly on it. While he waits for a sign, he holds the stick up.

## The middle of the drum's skin, from where the drum stands.
const SKIN := Vector3(0.32, 0.82, 0.0)
const STICK_M: float = 0.36
const HEAD_R: float = 0.075
## The lift begins this long before a beat, and the blow takes this long.
const LIFT_S: float = 1.0
const BLOW_S: float = 0.16
## How high he holds the stick between beats, as a share of the whole lift.
const LOW: float = 0.25
const RED := CatchStage.RED

var figure: NpcFigure
var here: bool = false
## When the last beat was, or -INF before the first.
var last_s: float = -INF
## How far the stick is from the skin, from 0 to 1.
var lift: float = LOW
var _poses: TrapezePoses
var _stick: Node3D
var _skin: Vector3
var _solid: CollisionShape3D
var _playing: bool = false
var _taken_up: float = 0.0


func build(room: Node3D, at: Vector3, drum: Vector3) -> void:
	figure = NpcFigure.make("gus", true)
	figure.name = "Gus"
	room.add_child(figure)
	figure.position = at
	figure.rotation.y = PI * 0.5
	_poses = TrapezePoses.new(figure)
	_skin = drum + SKIN
	_stick = RoundKit.node(room, "DrumStick", "circus_drum_stick", _draw_stick)
	var body := StaticBody3D.new()
	body.position = at + Vector3.UP * 0.7
	body.input_ray_pickable = false
	_solid = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.45, 1.4, 0.45)
	_solid.shape = box
	body.add_child(_solid)
	room.add_child(body)
	come(false)


static func _draw_stick(kit: RoundKit) -> void:
	kit.rod(Vector3(0, 0, 0.09), Vector3(0, 0, -STICK_M + HEAD_R), 0.017, CatchStage.WOOD, 8)
	kit.ball(Vector3.ONE * HEAD_R * 2.0, CatchStage.CANVAS, Vector3(0, 0, -STICK_M), Vector3.ZERO, 14)
	kit.ring(HEAD_R * 0.96, 0.012, RED, Vector3(0, 0, -STICK_M), Vector3(90, 0, 0), 14)


## Puts him in the ring, or takes him out of it before he has come to Mars.
func come(now: bool) -> void:
	here = now
	figure.visible = now
	_stick.visible = now
	_solid.disabled = not now


func show_tag(shown: bool) -> void:
	for tag: Node in figure.find_children("*", "Label3D", false, false) + figure.find_children("*", "Sprite3D", false, false):
		(tag as Node3D).visible = shown


## One frame. `next_s` is when the next beat comes, or INF. `waits` holds the stick up for a sign.
func pose(time_s: float, delta: float, next_s: float, waits: bool) -> void:
	if not here:
		return
	var left: float = next_s - time_s
	if left <= BLOW_S:
		lift = minf(lift, clampf(left / BLOW_S, 0.0, 1.0))
	else:
		var to: float = 1.0 if waits or left < LIFT_S else LOW
		lift = move_toward(lift, to, delta * (1.6 if to < lift or lift > LOW else 4.0))
	var playing: bool = waits or next_s < INF or time_s - last_s < 0.6
	if playing != _playing:
		_playing = playing
		_taken_up = 0.0
		figure.set_process(not playing)
	if playing:
		_taken_up = minf(_taken_up + delta * 4.0, 1.0)
		_play()
	else:
		# The stick rests in his hand, across his knees.
		_hold_stick(Vector3(-0.35, -0.5, -0.1).normalized())


func _play() -> void:
	var k: float = smoothstep(0.0, 1.0, lift)
	var away: Vector3 = Vector3.RIGHT
	# From a little above the skin's middle and back, in an arc, straight into it.
	var hand: Vector3 = _skin + away * (STICK_M + HEAD_R) + Vector3(-0.02 + 0.10 * k, 0.05 + 0.36 * k, -0.10)
	figure._upper.rotation = Vector3(0, lerpf(0.10, -0.16, k), 0)
	figure._head.rotation = Vector3(0.20 * k, -0.35, 0)
	_poses.hand_to(1, hand, _taken_up)
	_poses.hand_to(0, _skin + away * 0.62 + Vector3(0, -0.06, 0.24), _taken_up * 0.7)
	var tip: Vector3 = _skin + away * HEAD_R
	_hold_stick((tip - _palm()).normalized().slerp(Vector3(-0.35, 0.93, 0.05).normalized(), k))


func _palm() -> Vector3:
	return figure.transform * _poses.palm(1)


func _hold_stick(way: Vector3) -> void:
	_stick.transform = Transform3D(Basis.looking_at(way, Vector3.BACK if absf(way.y) > 0.9 else Vector3.UP), _palm())
