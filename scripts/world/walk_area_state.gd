class_name WalkAreaState
extends RefCounted
## What a walk area remembers (slice 320), as pure logic. The saved part is
## GameState.walk_areas[area_id] = { "levers": [ids pulled], "looted": [ids taken] }:
## lever and loot are for good (a [PLACEHOLDER]). The hazard clocks are this visit's
## only. A hazard whose flag is off never ticks. All numbers are [PLACEHOLDER]s.

## Seconds of air and of warmth a visit holds.
const AIR_LIMIT_S: float = 240.0
const COLD_LIMIT_S: float = 300.0
## What the dark takes from the light: the torch reaches this far, m.
const DARK_TORCH_M: float = 5.0
const LIT_TORCH_M: float = 12.0

## Air refills a visit allows at the stations [PLACEHOLDER] (slice 323).
const REFILL_USES: int = 3

var area: WalkArea
var levers: Array[String] = []
var looted: Array[String] = []
## Slice 323, saved under optional keys: valve positions and the doors a puzzle opened for good.
var valve_pos: Dictionary = {}
var solved: Array[String] = []
## Slice 324 (each optional in a save; missing means none): breakers thrown, keypads
## opened, presses on each jammed bulkhead, logs read, and the read-them-all reward given.
var breakers: Array[String] = []
var keypads: Array[String] = []
var pry: Dictionary = {}
var logs: Array[String] = []
var logs_rewarded: bool = false
## Breakers thrown on other floors, as "area_id:breaker_id" (filled by GameState, not saved here).
var linked: Dictionary = {}
## This visit's clocks.
var air_used_s: float = 0.0
var cold_used_s: float = 0.0
## This visit's refills taken (not saved).
var refills_used: int = 0


func _init(for_area: WalkArea, saved: Dictionary = {}) -> void:
	area = for_area
	for lever_id: Variant in saved.get("levers", []):
		levers.append(str(lever_id))
	for cache_id: Variant in saved.get("looted", []):
		looted.append(str(cache_id))
	for breaker_id: Variant in saved.get("breakers", []):
		breakers.append(str(breaker_id))
	for keypad_id: Variant in saved.get("keypads", []):
		keypads.append(str(keypad_id))
	for log_id: Variant in saved.get("logs", []):
		logs.append(str(log_id))
	var raw_pry: Variant = saved.get("pry", {})
	if raw_pry is Dictionary:
		for bulkhead_id: Variant in raw_pry:
			pry[str(bulkhead_id)] = int(raw_pry[bulkhead_id])
	logs_rewarded = bool(saved.get("logs_rewarded", false))
	for door_id: Variant in saved.get("solved", []):
		solved.append(str(door_id))
	var saved_valves: Dictionary = saved.get("valves", {})
	for valve_id: Variant in saved_valves:
		valve_pos[str(valve_id)] = int(saved_valves[valve_id])


## The saved form. The new keys are written only when used, so an old area saves as it always did.
func to_dict() -> Dictionary:
	var out: Dictionary = { "levers": levers.duplicate(), "looted": looted.duplicate() }
	if not solved.is_empty():
		out["solved"] = solved.duplicate()
	if not valve_pos.is_empty():
		out["valves"] = valve_pos.duplicate()
	if not breakers.is_empty():
		out["breakers"] = breakers.duplicate()
	if not keypads.is_empty():
		out["keypads"] = keypads.duplicate()
	if not pry.is_empty():
		out["pry"] = pry.duplicate()
	if not logs.is_empty():
		out["logs"] = logs.duplicate()
	if logs_rewarded:
		out["logs_rewarded"] = true
	return out


## "" or why not.
func pull_lever(lever_id: String) -> String:
	if area.lever_in(lever_id).is_empty():
		return "There is no lever '%s' here." % lever_id
	if lever_id in levers:
		return "The lever is already down."
	levers.append(lever_id)
	return ""


func door_open(door_id: String) -> bool:
	for lever_id: String in levers:
		if str(area.lever_in(lever_id).get("door", "")) == door_id:
			return true
	if door_id in solved or WalkPuzzles.valves_match(self, door_id):
		return true
	for keypad_id: String in keypads:
		if str(area.keypad_in(keypad_id).get("door", "")) == door_id:
			return true
	var opened_by_other: bool = false
	for bulkhead: Dictionary in area.bulkheads:
		if str(bulkhead["door"]) == door_id:
			if bulkhead_open(str(bulkhead["id"])):
				return true
			opened_by_other = true
	for list: Array[Dictionary] in [area.levers, area.keypads]:
		for entry: Dictionary in list:
			if str(entry["door"]) == door_id:
				opened_by_other = true
	# A powered door with nothing else on it opens with its room's breaker.
	var breaker_id: String = str(area.door_in(door_id).get("breaker", ""))
	return breaker_id != "" and not opened_by_other and is_thrown(breaker_id)


# --- Slice 324: power, keypads, bulkheads, logs. ---------------------------------

## True when `ref` (an id here, or "area_id:breaker_id") is thrown.
func is_thrown(ref: String) -> bool:
	if ":" in ref:
		var parts: PackedStringArray = ref.split(":", true, 1)
		if parts[0] == area.id:
			return parts[1] in breakers
		return linked.has(ref)
	return ref in breakers


## True when `breaker_id` is "" (nothing to wait on) or thrown.
func powered(breaker_id: String) -> bool:
	return breaker_id == "" or is_thrown(breaker_id)


## The needs of `breaker_id` not yet thrown.
func missing_power(breaker_id: String) -> Array[String]:
	var out: Array[String] = []
	for need: Variant in area.breaker_in(breaker_id).get("needs", []):
		if not is_thrown(str(need)):
			out.append(str(need))
	return out


## "" or why not. A breaker holds only once every breaker it needs is thrown.
func throw_breaker(breaker_id: String) -> String:
	if area.breaker_in(breaker_id).is_empty():
		return "There is no breaker '%s' here." % breaker_id
	if breaker_id in breakers:
		return "The breaker is already on."
	if not missing_power(breaker_id).is_empty():
		return "The breaker trips straight back: the supply behind it is still dead."
	breakers.append(breaker_id)
	return ""


## "" or why not. A wrong code is refused with no lockout.
func enter_code(keypad_id: String, code: String) -> String:
	var keypad: Dictionary = area.keypad_in(keypad_id)
	if keypad.is_empty():
		return "There is no keypad '%s' here." % keypad_id
	if keypad_id in keypads:
		return "The door is already open."
	if not powered(str(keypad.get("breaker", ""))):
		return "The keypad is dead. No power."
	if code != str(keypad["code"]):
		return "Wrong code."
	keypads.append(keypad_id)
	return ""


func presses_on(bulkhead_id: String) -> int:
	return int(pry.get(bulkhead_id, 0))


func bulkhead_open(bulkhead_id: String) -> bool:
	var bulkhead: Dictionary = area.bulkhead_in(bulkhead_id)
	return not bulkhead.is_empty() and presses_on(bulkhead_id) >= int(bulkhead["presses"])


## One heave on a jammed bulkhead. "" or why not; once open it stays open.
func press_bulkhead(bulkhead_id: String) -> String:
	if area.bulkhead_in(bulkhead_id).is_empty():
		return "There is no bulkhead '%s' here." % bulkhead_id
	if bulkhead_open(bulkhead_id):
		return "The bulkhead is already open."
	pry[bulkhead_id] = presses_on(bulkhead_id) + 1
	return ""


## True when the log can be read now (its terminal, if any, has power).
func log_readable(log_id: String) -> bool:
	var entry: Dictionary = area.log_in(log_id)
	return not entry.is_empty() and powered(str(entry.get("breaker", "")))


## Collects a log once. "" or why not.
func read_log(log_id: String) -> String:
	if area.log_in(log_id).is_empty():
		return "There is no log '%s' here." % log_id
	if not log_readable(log_id):
		return "The terminal is dark. No power."
	if log_id in logs:
		return "You already have this log."
	logs.append(log_id)
	return ""


## True when the room `cell` is in is lit: its breaker thrown, or never dark to begin with.
func lit_at(cell: Vector2i) -> bool:
	var room: Dictionary = area.room_at(cell)
	var breaker_id: String = str(room.get("breaker", ""))
	if breaker_id != "" and is_thrown(breaker_id):
		return true
	return not bool(room.get("dark", area.has_hazard("dark")))


## The cell a walker may stand in: not a wall, rubble or a closed door.
func passable(cell: Vector2i) -> bool:
	if area.is_solid(cell):
		return false
	var door_id: String = area.door_at(cell)
	return door_id == "" or door_open(door_id)


## The reward of a cache, once: {} for one already looted or unknown.
func loot(cache_id: String) -> Dictionary:
	var cache: Dictionary = area.cache_in(cache_id)
	if cache.is_empty() or cache_id in looted:
		return {}
	looted.append(cache_id)
	return (cache["reward"] as Dictionary).duplicate()


func is_looted(cache_id: String) -> bool:
	return cache_id in looted


## Cells the walker can reach from `from` (flood fill over passable cells).
func reachable(from: Vector2i) -> Dictionary:
	var seen: Dictionary = { from: true }
	var todo: Array[Vector2i] = [from]
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = at + step
			if not seen.has(next) and passable(next):
				seen[next] = true
				todo.append(next)
		# A ladder is a link between its two cells (slice 323).
		for ladder: Dictionary in area.ladders:
			var to_cell: Vector2i = ladder["to_cell"]
			if ladder["cell"] == at and not seen.has(to_cell) and passable(to_cell):
				seen[to_cell] = true
				todo.append(to_cell)
	return seen


# --- Hazards: each does nothing unless the area has it. -------------------------

func tick_air(delta: float) -> void:
	if area.has_hazard("air"):
		air_used_s += delta


func tick_cold(delta: float) -> void:
	if area.has_hazard("cold"):
		cold_used_s += delta


## Seconds of air this area's visit holds: its own limit, or the default.
func air_limit_s() -> float:
	return area.air_limit_s if area.air_limit_s > 0.0 else AIR_LIMIT_S


func air_out() -> bool:
	return area.has_hazard("air") and air_used_s >= air_limit_s()


func cold_out() -> bool:
	return area.has_hazard("cold") and cold_used_s >= COLD_LIMIT_S


## Seconds left, or -1 when the hazard is off.
func air_left_s() -> float:
	return maxf(0.0, air_limit_s() - air_used_s) if area.has_hazard("air") else -1.0


func cold_left_s() -> float:
	return maxf(0.0, COLD_LIMIT_S - cold_used_s) if area.has_hazard("cold") else -1.0


## How far the torch lights, m: short in the dark. With a cell, the room there decides
## (a powered room is lit).
func light_reach_m(cell: Variant = null) -> float:
	if cell is Vector2i:
		return LIT_TORCH_M if lit_at(cell) else DARK_TORCH_M
	return DARK_TORCH_M if area.has_hazard("dark") else LIT_TORCH_M


## The torch's reach standing in `cell`: short only inside the area's dark section.
func light_reach_at(cell: Vector2i) -> float:
	return DARK_TORCH_M if area.is_dark_cell(cell) else LIT_TORCH_M


## A refill station's air, at most REFILL_USES a visit. "" or why not.
func use_refill() -> String:
	if refills_used >= REFILL_USES:
		return "Empty"
	refills_used += 1
	air_used_s = 0.0
	return ""


func refills_left() -> int:
	return maxi(0, REFILL_USES - refills_used)


## True when stepping to `cell` is a fall (a ledge, in an area with falls).
func is_fall(cell: Vector2i) -> bool:
	return area.has_hazard("falls") and area.char_at(cell) == WalkArea.LEDGE


## Resting at the hatch refills the clocks.
func rest() -> void:
	air_used_s = 0.0
	cold_used_s = 0.0


## Why `raw` is not a saved walk_areas dictionary, or "".
static func saved_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'walk_areas' is not a dictionary."
	for key: Variant in (raw as Dictionary):
		var entry: Variant = (raw as Dictionary)[key]
		if not key is String or not entry is Dictionary:
			return "'walk_areas' holds a bad entry."
		for list_key: String in ["levers", "looted", "breakers", "keypads", "logs"]:
			var list: Variant = (entry as Dictionary).get(list_key, [])
			if not list is Array:
				return "'walk_areas' %s is not a list." % list_key
			for item: Variant in list:
				if not item is String:
					return "'walk_areas' %s holds a non-text id." % list_key
		var raw_pry: Variant = (entry as Dictionary).get("pry", {})
		if not raw_pry is Dictionary:
			return "'walk_areas' pry is not a dictionary."
		for bulkhead_id: Variant in raw_pry:
			if not bulkhead_id is String or not _is_count(raw_pry[bulkhead_id]):
				return "'walk_areas' pry holds a bad count."
		if not (entry as Dictionary).get("logs_rewarded", false) is bool:
			return "'walk_areas' logs_rewarded is not true or false."
		# Slice 323's optional keys: a list of solved door ids, and valve id -> position.
		var solved_list: Variant = (entry as Dictionary).get("solved", [])
		if not solved_list is Array:
			return "'walk_areas' solved is not a list."
		for item: Variant in solved_list:
			if not item is String:
				return "'walk_areas' solved holds a non-text id."
		var valve_map: Variant = (entry as Dictionary).get("valves", {})
		if not valve_map is Dictionary:
			return "'walk_areas' valves is not a dictionary."
		for valve_id: Variant in (valve_map as Dictionary):
			var position: Variant = (valve_map as Dictionary)[valve_id]
			if not valve_id is String or not (position is int or (position is float and position == floorf(position))):
				return "'walk_areas' valves holds a bad position."
	return ""


## Why `raw` is not a saved colony_items dictionary (item id -> count), or "".
static func items_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'colony_items' is not a dictionary."
	for key: Variant in (raw as Dictionary):
		if not key is String or not _is_count((raw as Dictionary)[key]):
			return "'colony_items' holds a bad entry."
	return ""


static func _is_count(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= 0.0 and float(value) < 1e9
