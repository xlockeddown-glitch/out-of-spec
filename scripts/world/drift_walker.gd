class_name DriftWalker
extends Node3D
## The free-float walker, alone (docs/design/belt_and_outer_moons.md section 4): it holds a
## handhold, pushes off, drifts in a straight line and either catches a handhold or
## misses. A miss puts it on the tether, which gives full steering back to a handhold,
## and costs the set time (DriftMotion.miss_cost_min). Nothing here is saved or sent, and
## the claim scene and tests step it with `tick`. The caller applies the cost to the
## clock; the walker only reports it.

enum Mode { HELD, DRIFTING, TETHERED }

## A miss, with its cost in game minutes. Emitted once per miss.
signal missed(cost_min: int)
## A handhold was caught, by its index in `holds`.
signal caught(index: int)

## Handholds in the room, as positions.
var holds: Array[Vector3] = []
## The claim's depth, which sets what a miss costs.
var depth: int = 1
## True with an anchor line: a long coast costs no more than a short one (BeltHazards).
var anchored: bool = false
var mode: Mode = Mode.HELD
var velocity: Vector3 = Vector3.ZERO
## Total game minutes lost to misses since this walker was made.
var time_lost_min: int = 0
var misses: int = 0
## The handhold held, the one just pushed off from, or the tether's anchor; -1 for none.
var anchor: int = -1


## Holds handhold `index`: placed on it, not moving.
func hold_on(index: int) -> void:
	if index < 0 or index >= holds.size():
		return
	anchor = index
	mode = Mode.HELD
	velocity = Vector3.ZERO
	position = holds[index]


## Pushes off along `dir` with `charge` (0 to 1). Only a walker that holds a real
## handhold can push, and only toward something: a push with no other handhold ahead is
## refused rather than counted as an instant miss (which would bounce the walker back onto
## the handhold it just left). A miss comes only from drifting past.
func push_off(dir: Vector3, charge: float = 0.5) -> bool:
	var v: Vector3 = DriftMotion.push_velocity(dir, charge)
	if mode != Mode.HELD or v == Vector3.ZERO or not _anchored():
		return false
	if DriftMotion.is_missed(position, v, holds, anchor):
		return false
	velocity = v
	mode = Mode.DRIFTING
	return true


func _anchored() -> bool:
	return anchor >= 0 and anchor < holds.size()


## One tick. `heading` steers only on the tether.
func tick(heading: Vector3, delta: float) -> void:
	if not _anchored() and mode != Mode.HELD:
		return
	match mode:
		Mode.DRIFTING:
			var to: Vector3 = DriftMotion.drift_position(position, velocity, delta)
			var hit: int = DriftMotion.catch_index(position, to, velocity.length(), holds, anchor)
			if hit >= 0:
				hold_on(hit)
				caught.emit(hit)
				return
			position = to
			_check_missed()
		Mode.TETHERED:
			velocity = DriftMotion.tether_velocity(heading)
			var to: Vector3 = DriftMotion.tether_clamp(
				DriftMotion.drift_position(position, velocity, delta), holds[anchor])
			var hit: int = DriftMotion.catch_index(position, to, velocity.length(), holds)
			position = to
			if hit >= 0:
				hold_on(hit)
				caught.emit(hit)


func _check_missed() -> void:
	if mode != Mode.DRIFTING or not DriftMotion.is_missed(position, velocity, holds, anchor):
		return
	var cost: int = BeltHazards.miss_cost_min(depth, anchored)
	time_lost_min += cost
	misses += 1
	# The tether is paid out from the handhold the walker pushed off from.
	mode = Mode.TETHERED
	velocity = Vector3.ZERO
	position = DriftMotion.tether_clamp(position, holds[anchor])
	missed.emit(cost)
