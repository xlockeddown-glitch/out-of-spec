class_name TownWaterPlay
extends RefCounted
## The activity plans use their own streams. The host keeps only the most recent paid day
## for each player and activity. Attempts last only as long as the current visit.

const TABLE := &"town_water_play"
const KEY := "@town_water_play"
const PARCEL := "parcel"
const RIVER := "river_peak"
const SKINK := "shore_skink"
const WATCH := "shore_skink:watch"
const READ_START := -1
const PAID: Array[String] = [PARCEL, RIVER, SKINK]
const IDS: Array[String] = [PARCEL, RIVER, SKINK]
## One piece of a packing in the single number a player sends: its spot, then its turns.
const SPOT_BITS := 4
const PIECE_BITS := 6


static func spec(id: String) -> Dictionary:
	return DataManager.get_value(TABLE, id, {})


static func setting(id: String) -> float:
	return DataManager.get_number(TABLE, "numbers/" + id, 0.0)


static func word(id: String) -> String:
	return DataManager.get_value(TABLE, "words/" + id, "")


## How high each wave reaches, in tenths of the scale.
static func gauge(world: int, day: int, turn: int = 0) -> Array[int]:
	var row := spec(RIVER)
	var roll := ZoneDepth.stream(world, RIVER, turn, day)
	var low := roundi(float(row.peak[0]) * 10.0)
	var peak := low + ZoneDepth.draw(roll, 0, roundi(float(row.peak[1]) * 10.0) - low + 1)
	var peak_at := ZoneDepth.draw(roll, 1, int(row.samples))
	var least := roundi(float(row.other_low) * 10.0)
	var most := peak - roundi(float(row.gap) * 10.0)
	var waves: Array[int] = []
	for i: int in int(row.samples):
		waves.append(peak if i == peak_at else least + ZoneDepth.draw(roll, i + 2, most - least + 1))
	return waves


static func gauge_seconds() -> float:
	var row := spec(RIVER)
	return float(row.samples) * float(row.sample_s)


## The height of the water, `seconds` after the first wave set off.
static func water(waves: Array[int], seconds: float) -> float:
	var row := spec(RIVER)
	var low := float(row.low)
	var wave := floori(seconds / float(row.sample_s))
	if wave < 0 or wave >= waves.size():
		return low
	var t := fposmod(seconds, float(row.sample_s)) / float(row.sample_s)
	var up := smoothstep(float(row.rise[0]), float(row.rise[1]), t) * (1.0 - smoothstep(float(row.fall[0]), float(row.fall[1]), t))
	return lerpf(low, waves[wave] / 10.0, up)


## The three pieces of one parcel as [shape, turns it starts with].
static func parcel_order(world: int, day: int, turn: int) -> Array[Array]:
	var row := spec(PARCEL)
	var roll := ZoneDepth.stream(world, PARCEL, turn, day)
	var bag: Array = Array((row.sets[ZoneDepth.draw(roll, 0, row.sets.size())] as String).split("", false))
	var out: Array[Array] = []
	while not bag.is_empty():
		var at := out.size()
		out.append([bag.pop_at(ZoneDepth.draw(roll, 1 + at * 2, bag.size())), ZoneDepth.draw(roll, 2 + at * 2, 4)])
	return out


## One placed piece as a number. `packed` reads three of them from one answer.
static func placed(index: int, at: Vector2i, turns: int) -> int:
	return ((at.y * parcel_size().x + at.x) | turns << SPOT_BITS) << index * PIECE_BITS


static func packed(order: Array[Array], answer: int) -> bool:
	if answer < 0 or answer >= 1 << order.size() * PIECE_BITS:
		return false
	var wide := parcel_size().x
	var tray: Dictionary[Vector2i, int] = {}
	for i: int in order.size():
		var part := answer >> i * PIECE_BITS
		var spot := part & (1 << SPOT_BITS) - 1
		var at := Vector2i(spot % wide, floori(float(spot) / wide))
		var shape := piece(order[i][0], part >> SPOT_BITS & 3)
		if not fits(tray, shape, at):
			return false
		for cell: Vector2i in shape:
			tray[at + cell] = i
	return tray.size() == wide * parcel_size().y


static func parcel_size() -> Vector2i:
	var size: Array = spec(PARCEL).size
	return Vector2i(size[0], size[1])


static func piece(id: String, turns: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var low := Vector2i.ZERO
	for xy: Array in spec(PARCEL).shapes[id]:
		var cell := Vector2i(xy[0], xy[1])
		for i: int in turns:
			cell = Vector2i(-cell.y, cell.x)
		cells.append(cell)
		low = low.min(cell)
	for i: int in cells.size():
		cells[i] -= low
	return cells


static func fits(tray: Dictionary, cells: Array[Vector2i], anchor: Vector2i) -> bool:
	var bounds := Rect2i(Vector2i.ZERO, parcel_size())
	return cells.all(func(cell: Vector2i) -> bool:
		var at := anchor + cell
		return bounds.has_point(at) and at not in tray)


static func state_problem(saved: Variant) -> String:
	if not saved is Dictionary or saved.size() > Cooking.MAX_PLAYERS_SAVED:
		return "has invalid town and water activity records."
	for who: Variant in saved:
		if not who is String or who.is_empty() or who.length() > CoopSession.MAX_TEXT or not saved[who] is Dictionary:
			return "has an invalid activity player."
		for id: Variant in saved[who]:
			var day: Variant = saved[who][id]
			if id not in PAID or not day is int or day < 1 or day > 1 << 30:
				return "has an invalid activity day."
	return ""


static func _paid(farm: Node, who: String, id: String, day: int) -> bool:
	var saved: Dictionary = farm.gem_state.get(KEY, {})
	if int(saved.get(who, {}).get(id, 0)) >= day:
		return false
	saved.get_or_add(who, {})[id] = day
	farm.gem_state[KEY] = saved
	farm._award_xp(spec(id).source, who)
	farm.gem_pouch_changed.emit()
	return true


static func forget(farm: Node, who: String) -> void:
	farm._pastime_turns.erase(who)
	var saved: Dictionary = farm.gem_state.get(KEY, {})
	if not saved.erase(who):
		return
	if saved.is_empty():
		farm.gem_state.erase(KEY)
	farm.gem_pouch_changed.emit()


static func _problem(farm: Node, who: String, day: int) -> String:
	if FarmCommands.guest or who == farm.MANAGER_ID or who in farm.robots or who not in farm.players_present():
		return word("away")
	return "" if day == GameClock.get_day_index() else word("fresh")


static func _begin(farm: Node, who: String, id: String, day: int) -> String:
	var at := PastimeSites.in_reach(farm, who, id, day, true)
	if not at.is_finite():
		return word("away")
	var previous: Dictionary = farm._pastime_turns.get(who, {}).get(id, {})
	var visit := int(previous.get("visit", -1)) + 1 if previous.get("day") == day else 0
	farm._pastime_turns.get_or_add(who, {})[id] = {
		"visit": visit, "day": day, "world": farm.world_seed, "at": at, "foot": ClaimCase.foot_of(farm, who),
		"started": Time.get_ticks_msec()
	}
	return ""


static func _turn(farm: Node, who: String, id: String, day: int) -> Dictionary:
	var turn: Dictionary = farm._pastime_turns.get(who, {}).get(id, {})
	if turn.get("day") != day or turn.get("world") != farm.world_seed or turn.get("used", false):
		return {}
	return turn


static func _age(turn: Dictionary) -> float:
	return (Time.get_ticks_msec() - int(turn.started)) / 1000.0


static func read_gauge(farm: Node, who: String, day: int, choice: int) -> Dictionary:
	var why := _problem(farm, who, day)
	if why != "":
		return {"ok": false, "line": why}
	if choice == READ_START:
		why = _begin(farm, who, RIVER, day)
		if why != "":
			return {"ok": false, "line": why}
		return {"ok": true, "marks": gauge(farm.world_seed, day, farm._pastime_turns[who][RIVER].visit)}
	var round_now := _turn(farm, who, RIVER, day)
	var row := spec(RIVER)
	if round_now.is_empty() or _age(round_now) > float(row.seconds):
		return {"ok": false, "line": word("over")}
	if _age(round_now) < gauge_seconds():
		return {"ok": false, "line": row.wait}
	round_now.used = true
	if PastimeSites.in_reach(farm, who, RIVER, day, true) != round_now.at:
		return {"ok": false, "line": word("away")}
	var peak: int = gauge(farm.world_seed, day, round_now.visit).max()
	if absi(choice - peak) > roundi(float(row.close_enough) * 10.0):
		return {"ok": false, "line": row.miss}
	return {"ok": true, "line": row.success if _paid(farm, who, RIVER, day) else row.again}


static func pack_parcel(farm: Node, who: String, day: int, answer: int) -> Dictionary:
	var why := _problem(farm, who, day)
	if why == "" and answer == READ_START:
		why = _begin(farm, who, PARCEL, day)
		if why == "":
			return {"ok": true, "visit": farm._pastime_turns[who][PARCEL].visit}
	if why != "":
		return {"ok": false, "line": why}
	var round_now := _turn(farm, who, PARCEL, day)
	var row := spec(PARCEL)
	if round_now.is_empty():
		return {"ok": false, "line": word("over")}
	if PastimeSites.in_reach(farm, who, PARCEL, day, true) != round_now.at:
		return {"ok": false, "line": word("away")}
	if not packed(parcel_order(farm.world_seed, day, round_now.visit), answer):
		return {"ok": false, "line": row.unpacked}
	round_now.used = true
	return {"ok": true, "line": row.success if _paid(farm, who, PARCEL, day) else row.again}


static func meet_skink(farm: Node, who: String, id: String, day: int) -> String:
	var why := _problem(farm, who, day)
	if why != "":
		return why
	if id == WATCH:
		return _begin(farm, who, SKINK, day)
	var round_now := _turn(farm, who, SKINK, day)
	var row := spec(SKINK)
	if round_now.is_empty():
		return row.miss
	farm._pastime_turns[who].erase(SKINK)
	var at := PastimeSites.in_reach(farm, who, SKINK, day, true)
	if at != round_now.at or ClaimCase.foot_of(farm, who).distance_to(round_now.foot) > setting("still_m"):
		return row.miss
	var age := _age(round_now)
	if age < float(row.seconds) or age > float(row.finish_s):
		return row.miss
	return row.success if _paid(farm, who, SKINK, day) else row.again
