class_name MealBuffs
extends RefCounted
## Slice 330: the mild, short effects of a meal. Per player, at most one buff of each
## kind (stamina, suit_air, move_speed): a newer one replaces the older. Kept in memory
## on the machine of the player who ate, on real time, and not saved: a few minutes
## of effect is not worth a save field, and a quit or a new day clears it [PLACEHOLDER].
## Every number is a [PLACEHOLDER].

const STAMINA: String = "stamina"
const SUIT_AIR: String = "suit_air"
const MOVE_SPEED: String = "move_speed"
const KINDS: Array[String] = [STAMINA, SUIT_AIR, MOVE_SPEED]
## No buff gives more than this fraction, and none lasts longer than this many seconds.
const MAX_MAGNITUDE: float = 0.15
const MAX_DURATION_S: float = 600.0

## player id -> { kind -> { "magnitude": float, "expires": float } }.
static var _active: Dictionary = {}


static func now_s() -> float:
	return Time.get_ticks_msec() / 1000.0


## Gives `pid` a buff, replacing one of the same kind. False for an unknown kind or nothing to give.
static func apply(pid: String, kind: String, magnitude: float, duration_s: float, now: float = -1.0) -> bool:
	if kind not in KINDS or magnitude <= 0.0 or duration_s <= 0.0:
		return false
	var at: float = now if now >= 0.0 else now_s()
	var mine: Dictionary = _active.get_or_add(pid, {})
	mine[kind] = { "magnitude": minf(magnitude, MAX_MAGNITUDE), "expires": at + minf(duration_s, MAX_DURATION_S) }
	return true


## Eats a dish's buff (Cooking.dish_buff).
static func apply_dish(pid: String, dish_id: String, now: float = -1.0) -> bool:
	var buff: Dictionary = Cooking.dish_buff(dish_id)
	return apply(pid, str(buff.get("kind", "")), float(buff.get("magnitude", 0.0)), float(buff.get("duration_s", 0.0)), now)


## Drops what has run out.
static func tick(now: float = -1.0) -> void:
	var at: float = now if now >= 0.0 else now_s()
	for pid: Variant in _active.keys():
		var mine: Dictionary = _active[pid]
		for kind: Variant in mine.keys():
			if float(mine[kind]["expires"]) <= at:
				mine.erase(kind)
		if mine.is_empty():
			_active.erase(pid)


static func remaining(pid: String, kind: String, now: float = -1.0) -> float:
	var at: float = now if now >= 0.0 else now_s()
	var buff: Dictionary = (_active.get(pid, {}) as Dictionary).get(kind, {})
	return maxf(0.0, float(buff.get("expires", 0.0)) - at) if not buff.is_empty() else 0.0


## What a player has on now: [{ "kind", "magnitude", "remaining_s" }].
static func active(pid: String, now: float = -1.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for kind: String in KINDS:
		var left: float = remaining(pid, kind, now)
		if left > 0.0:
			out.append({ "kind": kind, "magnitude": float(_active[pid][kind]["magnitude"]), "remaining_s": left })
	return out


## The multiplier for `kind`: 1.0 with no buff. move_speed is above 1 (faster); stamina and
## suit_air are below 1 (the drain, and the air used, per second).
static func factor(kind: String, pid: String, now: float = -1.0) -> float:
	if remaining(pid, kind, now) <= 0.0:
		return 1.0
	var magnitude: float = float(_active[pid][kind]["magnitude"])
	return 1.0 + magnitude if kind == MOVE_SPEED else 1.0 - magnitude


static func clear() -> void:
	_active.clear()
