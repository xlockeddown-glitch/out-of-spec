class_name DriftMotion
extends RefCounted
## The rules of free float, pure so the walker and the tests read the same numbers
## (docs/design/belt_and_outer_moons.md section 4): a push-off from a handhold, a
## straight drift with no pull and no steering, a catch that needs the walker close and
## slow enough, a tether that gives full steering, and the time a missed catch costs.
## Every number is a [PLACEHOLDER].

## Push-off speed, m/s, from a light push (charge 0) to a hard one (charge 1).
const PUSH_MIN_MPS: float = 1.5
const PUSH_MAX_MPS: float = 5.0
## A handhold is caught when the drift passes within this, m.
const CATCH_RADIUS_M: float = 0.6
## Faster than this the walker slips through the catch radius, m/s.
const CATCH_MAX_MPS: float = 3.5
## The tether's speed under full steering, m/s: flat, as PhobosWalker's tether.
const TETHER_MPS: float = 3.0
## The tether's length, m: the walker never goes farther from its anchor.
const TETHER_LEN_M: float = 14.0
## Past this from the room's middle the walker is lost to the drift, m.
const DRIFT_LIMIT_M: float = 40.0
## Game minutes a missed catch costs: about 15 [PLACEHOLDER], and 30 on a long coast
## (depth 4 and below).
const MISS_COST_MIN: int = 15
const LONG_COAST_MISS_COST_MIN: int = 30
const LONG_COAST_DEPTH: int = 4


## The speed of a push of `charge` (0 to 1, clamped).
static func push_speed(charge: float) -> float:
	return lerpf(PUSH_MIN_MPS, PUSH_MAX_MPS, clampf(charge, 0.0, 1.0))


## The velocity a push-off gives: along `dir` at the push speed. Nothing carries over:
## the push replaces whatever the walker had. A zero direction gives no push.
static func push_velocity(dir: Vector3, charge: float) -> Vector3:
	if dir.length_squared() < 0.000001:
		return Vector3.ZERO
	return dir.normalized() * push_speed(charge)


## One free-float tick: no pull, no drag, no steering, so the velocity never changes.
static func drift_position(pos: Vector3, vel: Vector3, delta: float) -> Vector3:
	return pos + vel * delta


## The distance from `point` to the segment a to b.
static func segment_distance(a: Vector3, b: Vector3, point: Vector3) -> float:
	var d: Vector3 = b - a
	var len2: float = d.length_squared()
	if len2 < 0.000001:
		return a.distance_to(point)
	var t: float = clampf((point - a).dot(d) / len2, 0.0, 1.0)
	return (a + d * t).distance_to(point)


## Whether a walker moving `from` to `to` at `speed` m/s catches a handhold at `hold`:
## its path (so a fast walker cannot tunnel through between ticks) comes within the
## catch radius and it is slow enough.
static func catches(from: Vector3, to: Vector3, speed: float, hold: Vector3) -> bool:
	return speed <= CATCH_MAX_MPS and segment_distance(from, to, hold) <= CATCH_RADIUS_M


## How far along the segment a to b (0 to 1) its closest point to `point` lies.
static func segment_t(a: Vector3, b: Vector3, point: Vector3) -> float:
	var d: Vector3 = b - a
	var len2: float = d.length_squared()
	if len2 < 0.000001:
		return 0.0
	return clampf((point - a).dot(d) / len2, 0.0, 1.0)


## The index in `holds` of the handhold caught this tick, or -1: of those caught, the
## nearest along the path (smallest t; ties go to the lower index), not the first in
## the array. `skip` is a handhold to ignore (the one just pushed off from), or -1.
static func catch_index(from: Vector3, to: Vector3, speed: float, holds: Array[Vector3], skip: int = -1) -> int:
	var best: int = -1
	var best_t: float = INF
	for i: int in holds.size():
		if i == skip or not catches(from, to, speed, holds[i]):
			continue
		var t: float = segment_t(from, to, holds[i])
		if t < best_t:
			best = i
			best_t = t
	return best


## Whether the drift is lost: no handhold other than `skip` still ahead of the walker
## (a handhold behind it, and not within reach, is passed), or it left the room.
static func is_missed(pos: Vector3, vel: Vector3, holds: Array[Vector3], skip: int = -1) -> bool:
	if pos.length() > DRIFT_LIMIT_M:
		return true
	for i: int in holds.size():
		if i == skip:
			continue
		var to_hold: Vector3 = holds[i] - pos
		if to_hold.dot(vel) > 0.0 or to_hold.length() <= CATCH_RADIUS_M:
			return false
	return true


## The velocity under the tether: the heading (up to 1 long) at the tether's speed,
## full steering whatever the walker was doing.
static func tether_velocity(heading: Vector3) -> Vector3:
	return heading.limit_length(1.0) * TETHER_MPS


## The position held within the tether's length of `anchor`.
static func tether_clamp(pos: Vector3, anchor: Vector3) -> Vector3:
	return anchor + (pos - anchor).limit_length(TETHER_LEN_M)


## What a missed catch costs, in game minutes, at claim `depth`.
static func miss_cost_min(depth: int) -> int:
	return LONG_COAST_MISS_COST_MIN if depth >= LONG_COAST_DEPTH else MISS_COST_MIN
