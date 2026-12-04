class_name DoseRules
extends RefCounted
## The Outer Moons' radiation dose (docs/design/belt_and_outer_moons.md sections 5.3 to 5.5 and 7).
## Pure rules, no scene. A dose is an accumulated value plus an update stamp per player, not a
## `cold_since`-style single stamp, because the rate changes with depth: `dose_state`, player id to
## [dose, stamp], saved and synced by GameState. The reading is `dose + rate(depth) * (now - stamp)`;
## a fold makes the reading the new `dose` and moves the stamp to now. The host folds on every depth
## change, on entering or leaving the shelter, on leaving the zone and when a player drops. Time is
## in game days (GameClock.elapsed_days); the dose is 0 to LIMIT. Every number is a [PLACEHOLDER].

## A full reading: a spent suit stops finds here (Question 14's reading shown as a percentage).
const LIMIT: float = 100.0
## Dose per game day at each depth: high on the surface, lower each step, none at the bottom.
## About 2 game hours of surface work per full reading: 100 / (2 / 24) = 1200 [PLACEHOLDER].
const RATE_PER_DAY: Dictionary = { 1: 1200.0, 2: 400.0, 3: 240.0, 4: 120.0, 5: 60.0, 6: 0.0 }
const DEEPEST: int = 6
## One full reading's drift on a carried instrument, as a share of its MPE [PLACEHOLDER].
const WEAR_MPE_PER_LIMIT: float = 0.5
## What a shielded instrument bag leaves of that wear [PLACEHOLDER]. The bag is the outpost shop's (slice 52, GameState.bag_factor);
## callers pass 1.0 without one.
const SHIELDED_BAG_FACTOR: float = 0.25


## Dose per game day at `depth`. Depth 0 (the hub), the shelter, an unknown depth and below 1: none.
static func rate(depth: int, sheltered: bool = false) -> float:
	if sheltered:
		return 0.0
	return float(RATE_PER_DAY.get(depth, 0.0))


## A player's first state: no dose, stamped at `now`.
static func fresh(now: float) -> Array:
	return [0.0, _clean_time(now)]


## A stamp that can be saved: a non-finite or negative time becomes 0.
static func _clean_time(now: float) -> float:
	return now if is_finite(now) and now >= 0.0 else 0.0


## The dose a player at `depth` would read at `now` (a state is [dose, stamp]); never past LIMIT.
static func reading(state: Array, now: float, depth: int, sheltered: bool = false) -> float:
	var dose: float = float(state[0])
	if not is_finite(now):
		return dose
	var per_day: float = rate(depth, sheltered)
	var elapsed: float = now - float(state[1])
	if per_day <= 0.0 or elapsed <= 0.0:
		return dose
	return minf(dose + per_day * elapsed, LIMIT)


## Folds the state to `now`: { "state": [dose, stamp], "taken": the dose added since the stamp }.
## Splitting a walk into more folds gives the same dose (up to float rounding). A clock that went
## backwards adds nothing and leaves the stamp where it was.
static func fold(state: Array, now: float, depth: int, sheltered: bool = false) -> Dictionary:
	var before: float = float(state[0])
	if not is_finite(now):
		return { "state": [before, float(state[1])], "taken": 0.0 }
	var after: float = reading(state, now, depth, sheltered)
	return { "state": [after, maxf(float(state[1]), now)], "taken": after - before }


## A player dropped or paused: fold what they took at `depth` up to `now` (offline time is never
## dosed). Resume with `resume` when they are back.
static func pause(state: Array, now: float, depth: int, sheltered: bool = false) -> Dictionary:
	return fold(state, now, depth, sheltered)


## Back from a pause: the stamp jumps to `now` and nothing is added for the time away. A reconnecting
## guest goes to the hub camp, where dose does not build.
static func resume(state: Array, now: float) -> Array:
	if not is_finite(now):
		return [float(state[0]), float(state[1])]
	return [float(state[0]), maxf(float(state[1]), now)]


## The shelter (or a night in the camp): the dose goes back to zero.
static func shelter_reset(now: float) -> Array:
	return fresh(now)


## True for a full reading: a spent suit stops finds.
static func is_spent(dose: float) -> bool:
	return dose >= LIMIT


## The drift a fold adds to a carried instrument, in MPE shares: proportional to the dose taken,
## scaled by `bag_factor` (1.0 without a shielded bag, SHIELDED_BAG_FACTOR with one).
static func wear_from(taken: float, bag_factor: float = 1.0) -> float:
	if not is_finite(taken) or not is_finite(bag_factor):
		return 0.0
	return maxf(taken, 0.0) / LIMIT * WEAR_MPE_PER_LIMIT * clampf(bag_factor, 0.0, 1.0)


## Why a saved `dose_state` can't be, or "". Shape only: a player id to [dose, stamp], a finite dose
## from 0 to LIMIT and a finite stamp of 0 or more.
static func dose_problem(table: Variant) -> String:
	if not table is Dictionary:
		return "'dose_state' is not a dictionary."
	for who: Variant in table:
		var pair: Variant = table[who]
		if not who is String or not pair is Array or (pair as Array).size() != 2:
			return "'dose_state' has an entry that is not a player and a [dose, stamp] pair."
		for part: Variant in pair:
			if not (part is float or part is int) or not is_finite(float(part)):
				return "'dose_state' has a dose or stamp that is not a finite number."
		if float(pair[0]) < 0.0 or float(pair[0]) > LIMIT or float(pair[1]) < 0.0:
			return "'dose_state' has a dose outside 0 to %d or a negative stamp." % int(LIMIT)
	return ""


## Why `table` (player id -> the dose carried up from the depths) can't load, or "".
static func badge_dose_problem(table: Variant) -> String:
	if not table is Dictionary:
		return "'badge_dose' is not a dictionary."
	for who: Variant in table:
		var dose: Variant = table[who]
		if not who is String or not (dose is float or dose is int):
			return "'badge_dose' has an entry that is not a player and a number."
		if not is_finite(float(dose)) or float(dose) < 0.0 or float(dose) > LIMIT:
			return "'badge_dose' has a dose outside 0 to %d." % int(LIMIT)
	return ""
