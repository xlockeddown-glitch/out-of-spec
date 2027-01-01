class_name MoonPlay
extends RefCounted
## The rules of two games on foot: the long jump on Deimos (DeimosJump) and the seesaw on the farm's own moon
## (MoonSeesaw). Each screen runs its own player; the host keeps what came of it.
##
## `GameState.moon_play` is saved, inside stray_cases: {"day", "jumps": {who: cm}, "ring": [who], "bell": [who], "record": {"who", "cm"}}.
## All but the record is for one day. `GameState.seesaw` is who sits on the seesaw now, for this visit only:
## {"riders": [who, who], "n", "flyer", "level", "at"}. An empty seat has a sack of moon stones on it.

const TABLE: StringName = &"moon_play"
## Where it is kept in GameState.stray_cases, so that the save needs no field of its own.
const KEY: String = "moon_play"
const JUMP_SOURCE: String = "moon_long_jump"
const BELL_SOURCE: String = "moon_seesaw_bell"
## The lane on Deimos runs to the right in the picture.
const ALONG := Vector2(0.70710678, -0.70710678)
const DAY_LISTS: Array[String] = ["ring", "bell"]


static func number(part: String, key: String) -> float:
	return float(DataManager.get_value(TABLE, part, {})[key])


static func word(key: String) -> String:
	return str(DataManager.get_value(TABLE, "words", {})[key])


static func spot(part: String, key: String) -> Vector2:
	var at: Array = DataManager.get_value(TABLE, part, {})[key]
	return Vector2(at[0], at[1])


static func meters(cm: int) -> String:
	return SP811.number(cm / 100.0, 2) + " m"


# --- The day ----------------------------------------------------------------------

## Today's part of the record with the farm's longest jump, whatever day it was kept on.
static func today(farm: Node) -> Dictionary:
	var kept: Dictionary = farm.moon_play
	var day := GameClock.get_day_index()
	if kept.get("day", -1) == day:
		return kept
	return {"day": day, "jumps": {}, "ring": [], "bell": [], "record": kept.get("record", {})}


static func has_done(farm: Node, list: String, who: String) -> bool:
	return who in today(farm)[list]


static func record_problem(kept: Variant) -> String:
	if not kept is Dictionary:
		return "moon_play is not a table"
	if kept.is_empty():
		return ""
	if kept.size() != 5 or not kept.has_all(["day", "jumps", "ring", "bell", "record"]) or not _whole(kept.day, 0, 1 << 30) \
			or not kept.jumps is Dictionary or not kept.record is Dictionary:
		return "moon_play has the wrong parts"
	# Saves hold jumps up to most_m, so it may be raised but never lowered: a record that was allowed once has to load.
	var most := roundi(number("jump", "most_m") * 100.0)
	for who: Variant in kept.jumps:
		if not who is String or not _whole(kept.jumps[who], 1, most):
			return "moon_play has a bad jump"
	for list: String in DAY_LISTS:
		if not kept[list] is Array or not kept[list].all(func(who: Variant) -> bool: return who is String):
			return "moon_play has a bad %s list" % list
	var best: Dictionary = kept.record
	if not best.is_empty() and (best.size() != 2 or not best.get("who") is String or not _whole(best.get("cm"), 1, most)):
		return "moon_play has a bad record"
	return ""


static func _whole(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and value == floorf(value) and value >= low and value <= high


## A player who left the farm for good: their name comes off everything, and the length of the best jump stays.
static func forget(farm: Node, who: String) -> bool:
	var kept: Dictionary = farm.moon_play.duplicate(true)
	if kept.is_empty():
		return false
	kept.jumps.erase(who)
	for list: String in DAY_LISTS:
		kept[list].erase(who)
	if kept.record.get("who") == who:
		kept.record.who = ""
	if kept == farm.moon_play:
		return false
	farm.moon_play = kept
	return true


# --- The long jump ----------------------------------------------------------------

## How far along the lane from the white line, and how far beside its middle.
static func on_lane(at: Vector3) -> Vector2:
	var off := Vector2(at.x, at.z) - spot("jump", "line")
	return Vector2(off.dot(ALONG), off.dot(Vector2(-ALONG.y, ALONG.x)))


static func lane_point(along_m: float, beside_m: float = 0.0) -> Vector3:
	var at := spot("jump", "line") + ALONG * along_m + Vector2(-ALONG.y, ALONG.x) * beside_m
	return Vector3(at.x, 0.0, at.y)


## Where today's ring lies, from the line.
static func ring_m(world_seed: int, day: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("long_jump:%d:%d" % [world_seed, day])
	var step := number("jump", "ring_step_m")
	var steps := roundi((number("jump", "ring_to_m") - number("jump", "ring_from_m")) / step)
	return number("jump", "ring_from_m") + step * rng.randi_range(0, steps)


## How much the board gives to one who jumps `short_m` before the line, 0 to 1. The last bit before the line gives all of it.
static func spring(short_m: float, mode: int) -> float:
	if mode == MinigameSettings.Mode.OFF:
		return 1.0
	var sweet := number("jump", "sweet_m") * MinigameSettings.sweet_factor(mode)
	return 1.0 - clampf((short_m - sweet) / maxf(number("jump", "board_m") - sweet, 0.01), 0.0, 1.0)


static func ring_wide(mode: int) -> float:
	var wide := number("jump", "ring_m")
	return minf(wide * (2.0 if mode == MinigameSettings.Mode.OFF else maxf(MinigameSettings.sweet_factor(mode), 1.0)), number("jump", "ring_widest_m"))


## Host: `who` came down `cm` past the line. `in_ring` is their own screen's word, which has to fit the distance.
static func land(farm: Node, who: String, day: int, cm: int, in_ring: bool) -> String:
	var walkers: Node = farm._walkers()
	var pose: Array = walkers.moon_poses(Shuttle.DEIMOS).get(who, [])
	if FarmCommands.guest or not _is_out(farm, who, Shuttle.DEIMOS, pose):
		return word("jump_away")
	var at := on_lane(walkers.spot(pose))
	var far := cm / 100.0
	if cm < 1 or far > number("jump", "most_m") or absf(at.x - far) > number("jump", "slack_m") or absf(at.y) > number("jump", "slack_m"):
		return word("jump_away")
	if day != GameClock.get_day_index():
		return word("jump_late")
	if in_ring and absf(far - ring_m(farm.world_seed, day)) > number("jump", "ring_widest_m"):
		return word("jump_away")
	var now: Dictionary = today(farm).duplicate(true)
	now.jumps[who] = maxi(cm, int(now.jumps.get(who, 0)))
	if cm > int(now.record.get("cm", 0)):
		now.record = {"who": who, "cm": cm}
	if in_ring and who not in now.ring:
		now.ring.append(who)
		farm._award_xp(JUMP_SOURCE, who)
	if now != farm.moon_play:
		farm.moon_play = now
		farm.stray_cases_changed.emit()
	return ""


static func _is_out(farm: Node, who: String, moon: String, pose: Array) -> bool:
	var walkers: Node = farm._walkers()
	return farm.place_of(who) == moon and farm.depth_of(who) == 0 and walkers.is_pose(pose) and not walkers.is_riding(who) \
			and who not in CoopBeds.in_bed


# --- The seesaw -------------------------------------------------------------------

## How long a hop takes: this moon pulls so little that two meters up and down take four seconds.
static func air_s(level: int) -> float:
	return sqrt(8.0 * hop_m(level) / MoonGravity.fall_mps2(Shuttle.OWN))


static func hop_m(level: int) -> float:
	return number("seesaw", "hop_m") + number("seesaw", "hop_step_m") * level


static func window_s(mode: int) -> float:
	return number("seesaw", "window_s") * MinigameSettings.sweet_factor(mode)


static func seat_of(farm: Node, who: String) -> int:
	return (farm.seesaw.get("riders", []) as Array).find(who)


## Host: `who` sits down on seat 0 or 1. Everything starts again from the lowest hop, and they go up first.
static func sit(farm: Node, who: String, seat: int) -> String:
	if FarmCommands.guest or not _is_by_seesaw(farm, who):
		return word("seesaw_away")
	var riders: Array = (farm.seesaw.get("riders", ["", ""]) as Array).duplicate()
	if seat not in [0, 1] or who in riders:
		return word("seesaw_away")
	if riders[seat] != "":
		return word("seesaw_full")
	riders[seat] = who
	_set_going(farm, riders, int(farm.seesaw.get("n", 0)) + 1, seat, 0)
	return ""


## Host: hop number `n` is down. `good` is whether the push came in time; a sack of stones always does as well as the last one.
static func push(farm: Node, who: String, n: int, good: bool) -> String:
	var now: Dictionary = farm.seesaw
	if FarmCommands.guest or not _is_by_seesaw(farm, who):
		return word("seesaw_away")
	if who not in now.get("riders", []) or n != now.n:
		return word("seesaw_old")
	var pusher: String = now.riders[now.flyer]
	if pusher not in ["", who] or Time.get_ticks_msec() - int(now.at) < air_s(now.level) * 800.0:
		return word("seesaw_old")
	var level: int = now.level
	var top := int(number("seesaw", "top"))
	if level >= top:
		level = int(number("seesaw", "after_bell"))
	elif pusher != "":
		level = level + 1 if good else maxi(level - int(number("seesaw", "drop")), 0)
	_set_going(farm, now.riders, n + 1, 1 - int(now.flyer), level)
	if level >= top:
		_ring(farm, now.riders)
	return ""


static func _ring(farm: Node, riders: Array) -> void:
	var kept: Dictionary = today(farm).duplicate(true)
	for who: String in riders:
		if who != "" and who not in kept.bell:
			kept.bell.append(who)
			farm._award_xp(BELL_SOURCE, who)
	if kept != farm.moon_play:
		farm.moon_play = kept
		farm.stray_cases_changed.emit()


static func get_off(farm: Node, who: String) -> String:
	var seat := seat_of(farm, who)
	if FarmCommands.guest or seat < 0:
		return ""
	var riders: Array = farm.seesaw.riders.duplicate()
	riders[seat] = ""
	if riders == ["", ""]:
		farm.seesaw = {}
		farm.seesaw_changed.emit()
	else:
		_set_going(farm, riders, int(farm.seesaw.n) + 1, 1 - seat, 0)
	return ""


## Host: takes off it whoever is not on that moon any more.
static func tidy(farm: Node) -> void:
	for who: String in (farm.seesaw.get("riders", []) as Array).duplicate():
		if who != "" and not _is_by_seesaw(farm, who):
			get_off(farm, who)


static func _set_going(farm: Node, riders: Array, n: int, flyer: int, level: int) -> void:
	farm.seesaw = {"riders": riders, "n": n, "flyer": flyer, "level": level, "at": Time.get_ticks_msec()}
	farm.seesaw_changed.emit()


static func _is_by_seesaw(farm: Node, who: String) -> bool:
	var pose: Array = farm._walkers().moon_poses(Shuttle.OWN).get(who, [])
	if not _is_out(farm, who, Shuttle.OWN, pose):
		return false
	var at: Vector3 = farm._walkers().spot(pose)
	return Vector2(at.x, at.z).distance_to(spot("seesaw", "at")) <= number("seesaw", "sit_m") + number("seesaw", "slack_m")


static func seesaw_problem(now: Variant) -> String:
	if not now is Dictionary:
		return "seesaw is not a table"
	if now.is_empty():
		return ""
	if now.size() != 5 or not now.has_all(["riders", "n", "flyer", "level", "at"]) or not now.riders is Array or now.riders.size() != 2 \
			or not now.riders.all(func(who: Variant) -> bool: return who is String) or now.riders == ["", ""] \
			or not _whole(now.n, 1, 1 << 40) or not _whole(now.flyer, 0, 1) or not _whole(now.level, 0, int(number("seesaw", "top"))) \
			or not _whole(now.at, 0, 1 << 52):
		return "seesaw has the wrong parts"
	return ""
