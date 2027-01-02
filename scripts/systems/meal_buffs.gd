class_name MealBuffs
extends RefCounted
## Slice 330: the mild, short effects of a meal. Per player, at most one buff of each
## kind (stamina, suit_air, move_speed): a newer one replaces the older. Kept in memory
## on the machine of the player who ate, on real time, and not saved: a few minutes
## of effect is not worth a save field. Loading a save or starting a new farm clears it.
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
## Identity of the farm a guest last joined in this game session: [world_seed, player_id, guest_token],
## plus the host clock at join. Cleared by clear() on any local load or new farm.
static var _session_farm: Array = []
static var _session_day: float = -1.0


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


static func _guest_token(guest_ids: Variant, pid: String) -> String:
	if guest_ids is Dictionary:
		for token: Variant in guest_ids:
			if token is String and str(guest_ids[token]) == pid:
				return token
	return ""


## Unexpired buffs for `pid` to keep when the same player rejoins the same farm in this session.
## Keeps the original real-time expiry so a buff never lasts longer than it would have.
static func keep_on_rejoin(world_seed: int, pid: String, guest_ids: Variant, elapsed_days: float, now: float = -1.0) -> Dictionary:
	var key: Array = [world_seed, pid, _guest_token(guest_ids, pid)]
	if _session_farm != key or elapsed_days < _session_day:
		return {}
	var at: float = now if now >= 0.0 else now_s()
	var kept: Dictionary = {}
	var mine: Dictionary = _active.get(pid, {})
	for kind: String in KINDS:
		var buff: Dictionary = mine.get(kind, {})
		if not buff.is_empty() and float(buff.get("expires", 0.0)) > at:
			kept[kind] = buff.duplicate()
	return kept


## Records the joined farm for this guest session and restores any buffs kept from keep_on_rejoin().
static func note_join(world_seed: int, pid: String, guest_ids: Variant, elapsed_days: float, kept: Dictionary = {}) -> void:
	_session_farm = [world_seed, pid, _guest_token(guest_ids, pid)]
	_session_day = elapsed_days
	if not kept.is_empty():
		_active[pid] = kept.duplicate(true)


static func clear() -> void:
	_active.clear()
	_session_farm.clear()
	_session_day = -1.0
