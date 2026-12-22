class_name SteerGlitch
extends RefCounted
## The steering flip's timing (Glitch Pack A): wait, warn, flip for a short moment, wait.
## Only driving time counts, and anything unsafe calls it off and starts the wait again.

enum Phase { WAITING, WARNING, FLIPPING }

var phase: Phase = Phase.WAITING

var _day: int = -1
var _index: int = 0
var _left: float = 0.0
var _boarding: float = 0.0


## What the phone says: the warning, the flip, or with reduced effects just the fact.
static func line(cause: String, at: Phase, reduced: bool) -> String:
	if reduced:
		return "%s is due: steering is unsure of itself. [PLACEHOLDER]" % cause
	if at == Phase.WARNING:
		return "WARNING: left and right are about to swap. %s is due. [PLACEHOLDER]" % cause
	if at == Phase.FLIPPING:
		return "L = R  Left and right are swapped. [PLACEHOLDER]"
	return ""


## A warning or a flip is running, or is about to: the time to look around.
func due_soon() -> bool:
	return phase != Phase.WAITING or _left <= 0.5


## The rover slows from the warning until the flip is over.
func top_speed(normal: float) -> float:
	return normal if phase == Phase.WAITING else minf(normal, Glitches.number("rover/flip_speed_mps", 3.0))


## Left stays left, except during the flip.
func steer_sign() -> float:
	return -1.0 if phase == Phase.FLIPPING else 1.0


## Each physics tick. `active`: the encoder glitch is on. `boarded`: the player is in the
## seat. `safe`: nothing nearby, no autopilot, nothing in the way of the keys.
func step(delta: float, world_seed: int, day: int, active: bool, boarded: bool, moving: bool, safe: bool) -> Phase:
	if day != _day:
		_day = day
		_index = 0
		_restart(world_seed)
	if not boarded:
		_boarding = Glitches.number("rover/boarding_grace_s", 8.0)
	else:
		_boarding = maxf(_boarding - delta, 0.0)
	if not active or not boarded or not safe or _boarding > 0.0:
		if phase != Phase.WAITING:
			_restart(world_seed)
		return phase
	if phase == Phase.WAITING and not moving:
		return phase
	_left -= delta
	if _left > 0.0:
		return phase
	match phase:
		Phase.WAITING:
			phase = Phase.WARNING
			_left = Glitches.number("rover/warn_s", 2.0)
		Phase.WARNING:
			phase = Phase.FLIPPING
			_left = Glitches.number("rover/flip_s", 1.5)
		Phase.FLIPPING:
			_index += 1
			_restart(world_seed)
	return phase


func _restart(world_seed: int) -> void:
	phase = Phase.WAITING
	_left = Glitches.spike_gap_s(world_seed, _day, _index)
