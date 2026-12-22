class_name OwnMoonPebble
extends Node3D
## The pebble on the farm's own moon (OwnMoonHub). Kick it, and it goes over the edge, round under the moon,
## and comes back from behind you to lie where it lay. It pays nothing and is nobody's record: each screen
## has its own, nothing is sent and nothing is saved. Every number is a [PLACEHOLDER].

## Back where it was, after `seconds` on its way.
signal came_back(seconds: float)

const ACROSS_M: float = 0.62
const ROUND_S: float = 9.0
## How far out it goes, m: past the longest rock from any spot a pebble lies on.
const OUT_M: float = 33.0
## Over whatever stands on the moon, the shuttle too, m. It is that high after the first and until the last
## of its way, LIFT_BY of a circle.
const LIFT_M: float = 7.4
const LIFT_BY: float = 0.03
const SPIN_RAD_S: float = 7.0

var rounds: int = 0
var _home := Vector3.ZERO
var _way := Vector3.FORWARD
var _gone_s: float = -1.0
var _stone: MeshInstance3D


static func make(rock: String, at: Vector3) -> OwnMoonPebble:
	var made := OwnMoonPebble.new()
	made.name = "Pebble"
	made._home = at + Vector3.UP * ACROSS_M * 0.4
	made.position = made._home
	made._stone = OwnMoonModel.rock(rock, ACROSS_M)
	made.add_child(made._stone)
	return made


func is_away() -> bool:
	return _gone_s >= 0.0


## Sends it off along `way` (flat). One that is on its way is not there to be kicked.
func kick(way: Vector3) -> bool:
	if is_away():
		return false
	var flat := Vector3(way.x, 0.0, way.z)
	_way = flat.normalized() if flat.length() > 0.05 else Vector3.FORWARD
	_gone_s = 0.0
	return true


## Where it is at `share` of its way round, 0 to 1.
func at(share: float) -> Vector3:
	var turn: float = TAU * share
	var middle: float = OwnMoonGround.TOP_M - OwnMoonGround.DOME_M
	var up: float = _home.y - middle + LIFT_M * smoothstep(0.0, LIFT_BY, minf(share, 1.0 - share))
	return Vector3(_home.x, middle, _home.z) + _way * OUT_M * sin(turn) + Vector3.UP * up * cos(turn)


func _process(delta: float) -> void:
	if not is_away():
		return
	_gone_s += delta
	if _gone_s < ROUND_S:
		position = at(_gone_s / ROUND_S)
		_stone.rotation += Vector3(0.7, 0.2, 0.4) * SPIN_RAD_S * delta
		return
	_gone_s = -1.0
	position = _home
	rounds += 1
	came_back.emit(ROUND_S)
