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
var node_taken_days: Dictionary = {}
## Slice 321: a puzzle step count per piece or door, and who has been here.
var progress: Dictionary = {}
var visitors: Array[String] = []
## Slice 323, saved under optional keys: valve positions and the doors a puzzle opened for good.
var valve_pos: Dictionary = {}
## Slices 321 and 322, saved too: the puzzle pieces and doors done for good (a lowered ladder, a thawed
## door's id, a beam that hit its receiver, a door a breaker or keypad opened), and a counter for the
## ones turned in steps (a mirror's turn, a winch's cranks) [PLACEHOLDER].
var solved: Array[String] = []
## The heaters each player has been paid XP for: player id -> [piece ids]. Saved, so a reload can't pay them again.
var heaters_paid: Dictionary = {}
## Slice 324 (each optional in a save; missing means none): breakers thrown, keypads
## opened, presses on each jammed bulkhead, logs read, and the read-them-all reward given.
var breakers: Array[String] = []
var keypads: Array[String] = []
var pry: Dictionary = {}
var logs: Array[String] = []
var logs_rewarded: bool = false
## Breakers thrown on other floors, as "area_id:breaker_id" (filled by GameState, not saved here).
var linked: Dictionary = {}
var counters: Dictionary = {}
## Hairbreadth's tower, which everyone on the farm builds. See BrickTower.
var tower: Dictionary = {}
## This visit's clocks.
var clock_s: float = 0.0
var air_used_s: float = 0.0
## Slice 330: a meal's suit_air buff, below 1 (MealBuffs.factor): the scene sets it each tick.
var air_use_mult: float = 1.0
var air_perk: float = 1.0
var cold_perk: float = 1.0
var lamp_mult: float = 1.0
var extra_refills: int = 0
var cold_used_s: float = 0.0
## This visit's refills taken (not saved).
var refills_used: int = 0
## This visit only: a carried heater, and the seconds each frozen door has been heated.
var carrying: bool = false
var thaw_s: Dictionary = {}

## Seconds a carried heater must stand by a frozen door to thaw it, and how near, m [PLACEHOLDER].
const THAW_S: float = 3.0
const THAW_REACH_M: float = 2.4
## Presses a winch needs [PLACEHOLDER] (the piece may say its own with "turns").
const WINCH_TURNS: int = 5
## A mirror's four ways, by turn: up, right, down, left (a lamp's "dir" uses them too).
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const MAX_BEAM_STEPS: int = 80


func _init(for_area: WalkArea, saved: Dictionary = {}) -> void:
	area = for_area
	for node_id: String in saved.get("node_taken_days", {}):
		# A retired deposit id is not a seam. Keep the count out of play; the save itself was valid.
		if area != null and area.node_in(node_id).is_empty():
			continue
		node_taken_days[node_id] = int(saved.node_taken_days[node_id])
	for step: Variant in saved.get("progress", {}):
		progress[step] = int(saved.progress[step])  # a JSON round trip gives whole floats
	visitors.assign(saved.get("visitors", []))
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
	var raw_paid: Variant = saved.get("heaters_paid", {})
	if raw_paid is Dictionary:
		for player_id: Variant in raw_paid:
			var ids: Array[String] = []
			for piece_id: Variant in raw_paid[player_id]:
				ids.append(str(piece_id))
			heaters_paid[str(player_id)] = ids
	var saved_valves: Dictionary = saved.get("valves", {})
	for valve_id: Variant in saved_valves:
		valve_pos[str(valve_id)] = int(saved_valves[valve_id])
	var saved_counters: Dictionary = saved.get("counters", {})
	for key: Variant in saved_counters:
		counters[str(key)] = int(saved_counters[key])
	tower = BrickTower.filled(saved.get("tower", {}))


## The saved form. Newer keys (valves, progress, visitors, breakers, keypads, logs, pry) are written only when used, so an old area saves as it always did.
func to_dict() -> Dictionary:
	var out: Dictionary = { "levers": levers.duplicate(), "looted": looted.duplicate(),
		"solved": solved.duplicate(), "progress": progress.duplicate(), "visitors": visitors.duplicate() }
	if not node_taken_days.is_empty():
		out["node_taken_days"] = node_taken_days.duplicate()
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
	if not counters.is_empty():
		out["counters"] = counters.duplicate()
	if not tower.is_empty():
		out["tower"] = tower.duplicate()
	if not heaters_paid.is_empty():
		out["heaters_paid"] = heaters_paid.duplicate(true)
	return out


## "" or why not. The one host command (`pull_walk_lever`) also thaws a frozen door and works a
## puzzle piece (slice 322), so no new message is needed. A thaw needs `carrying`, which the host
## sets from its own record of who picked the heater up (GameState.walk_heaters), never the client's.
func pull_lever(lever_id: String) -> String:
	if area.lever_in(lever_id).is_empty():
		if area.door_kind(lever_id) == "frozen":
			return thaw(lever_id)
		if not area.piece_in(lever_id).is_empty():
			return use_piece(lever_id)
		return "There is no lever '%s' here." % lever_id
	if lever_id in levers:
		return "The lever is already down."
	levers.append(lever_id)
	return ""


func door_open(door_id: String) -> bool:
	if door_id in solved:
		return true
	for lever_id: String in levers:
		if str(area.lever_in(lever_id).get("door", "")) == door_id:
			return true
	if door_id in solved or WalkPuzzles.valves_match(self, door_id):
		return true
	for piece: Dictionary in area.pieces:
		if str(piece.get("door", "")) == door_id and str(piece["id"]) in solved:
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


## The cell a walker may stand in: not a wall, not a closed door, and where falls are on, not a
## ledge nothing has been lowered or run across (reachability never goes over a drop).
func passable(cell: Vector2i) -> bool:
	if area.char_at(cell) == "F" and not door_open(area.flood_gate):
		return false
	if area.is_solid(cell):
		return false
	if is_fall(cell):
		return false
	var door_id: String = area.door_at(cell)
	return door_id == "" or door_open(door_id)


## The block advances one cell per push on its straight captive track.
func piece_cell(piece: Dictionary) -> Vector2i:
	var cell: Vector2i = piece.cell
	if piece.kind == "block":
		var offset: Vector2i = piece.pad - cell
		return cell + offset.sign() * clampi(int(progress.get(piece.id, 0)), 0, maxi(absi(offset.x), absi(offset.y)))
	return cell


## Slice 321's mechanisms (breaker socket, sliding block, valve order, keypad; a pickup or note has no
## controls). `use_piece` hands every piece kind slice 322 does not know to this. "" or why not.
func _use_mechanism(piece: Dictionary, value: String) -> String:
	var piece_id: String = piece.id
	if not reachable(area.spawn_cell).has(piece_cell(piece)):
		return "You cannot reach that mechanism."
	var door: String = piece.get("door", "")
	if door_open(door):
		return "Already open."
	match piece.kind:
		"socket":
			if not is_looted(piece.requires):
				return "Find the spare breaker first."
		"block":
			progress[piece_id] = int(progress.get(piece_id, 0)) + 1
			if piece_cell(piece) != piece.pad:
				return ""
		"valve":
			if int(progress.get(door, 0)) != piece.order:
				progress.erase(door)
				return "Pressure lost. Start again at the inlet."
			progress[door] = int(piece.order) + 1
			if not piece.get("last", false):
				return ""
		"keypad":
			if value != piece.code:
				return "Incorrect code."
		_:
			return "That mechanism has no controls."
	solved.append(door)
	return ""


## True when a solved piece (a lowered ladder, a run-out bridge) covers the ledge `cell`.
func covered(cell: Vector2i) -> bool:
	for piece: Dictionary in area.pieces:
		if str(piece["id"]) in solved and cell in piece.get("covers", []):
			return true
	return false


## How far the valve or piece `id` has been turned: where one more turn takes it from. 0 for what only moves one
## way or takes a code. A hall's valves go in order, so theirs is how many of them are open.
func turned(id: String) -> int:
	if not area.valve_in(id).is_empty():
		return int(valve_pos.get(id, 0))
	var piece: Dictionary = area.piece_in(id)
	match str(piece.get("kind", "")):
		"mirror":
			return mirror_turn(id)
		"valve":
			return int(progress.get(piece.get("door", ""), 0))
	return 0


# --- Puzzle pieces (slice 322): pure logic, the host applies it. -----------------

## Works the piece `piece_id` once (a mirror turns a quarter, a ladder comes down, a winch is cranked
## a turn). `value` is a keypad's typed code (slice 321). "" or why not.
func use_piece(piece_id: String, value: String = "") -> String:
	var piece: Dictionary = area.piece_in(piece_id)
	if piece.is_empty():
		return "There is nothing like that here."
	if not str(piece["kind"]) in ["heater", "mirror", "ladder", "winch"]:
		return _use_mechanism(piece, value)
	match str(piece["kind"]):
		"heater":
			carrying = true
			return ""
		"mirror":
			counters[piece_id] = (mirror_turn(piece_id) + 1) % DIRS.size()
			update_beam()
			return ""
		"ladder":
			if piece_id in solved:
				return "The ladder is already down."
			solved.append(piece_id)
			return ""
		"winch":
			if piece_id in solved:
				return "The bridge is already out."
			counters[piece_id] = int(counters.get(piece_id, 0)) + 1
			if int(counters[piece_id]) >= int(piece.get("turns", WINCH_TURNS)):
				solved.append(piece_id)
			return ""
	return "Nothing happens."


func winch_turns_left(piece_id: String) -> int:
	var piece: Dictionary = area.piece_in(piece_id)
	return 0 if piece_id in solved else int(piece.get("turns", WINCH_TURNS)) - int(counters.get(piece_id, 0))


## A mirror's way now (an index into DIRS): the saved turn, else the piece's own "start".
func mirror_turn(piece_id: String) -> int:
	return posmod(int(counters.get(piece_id, int(area.piece_in(piece_id).get("start", 0)))), DIRS.size())


## Heats the frozen door `door_id` for `delta` s with a carried heater. True once it has been warmed
## for THAW_S s (the scene then asks the host to thaw it); without a heater the warmth is lost.
func heat_door(door_id: String, delta: float) -> bool:
	if area.door_kind(door_id) != "frozen" or door_id in solved:
		return false
	if not carrying:
		thaw_s.erase(door_id)
		return false
	thaw_s[door_id] = float(thaw_s.get(door_id, 0.0)) + delta
	return float(thaw_s[door_id]) >= THAW_S


## Thaws a frozen door for good. "" or why not.
func thaw(door_id: String) -> String:
	if area.door_kind(door_id) != "frozen":
		return "That door is not frozen."
	if door_id in solved:
		return "It is already thawed."
	if not carrying:
		return "You need a heater to melt this."
	solved.append(door_id)
	return ""


## Where the lamps' beams go: { "cells": every cell lit, "hits": the receivers they reach }. A beam
## runs on from its lamp until a wall or a closed door; a mirror sends it its own way; a receiver
## ends it.
func trace_beam() -> Dictionary:
	var lit: Array[Vector2i] = []
	var hits: Array[String] = []
	for lamp: Dictionary in area.pieces:
		if str(lamp["kind"]) != "lamp":
			continue
		var at: Vector2i = lamp["cell"]
		var way: Vector2i = DIRS[int(lamp.get("dir", 1))]
		for step: int in MAX_BEAM_STEPS:
			at += way
			if area.char_at(at) == WalkArea.WALL or (area.door_at(at) != "" and not door_open(area.door_at(at))):
				break
			lit.append(at)
			var piece: Dictionary = _piece_at(at)
			if piece.is_empty():
				continue
			if str(piece["kind"]) == "mirror":
				way = DIRS[mirror_turn(str(piece["id"]))]
			elif str(piece["kind"]) == "receiver":
				if not str(piece["id"]) in hits:
					hits.append(str(piece["id"]))
				break
			elif str(piece["kind"]) == "lamp":
				break
	return { "cells": lit, "hits": hits }


## Marks every receiver the beam reaches as solved (for good). The ids newly solved.
func update_beam() -> Array[String]:
	var fresh: Array[String] = []
	for hit: String in trace_beam()["hits"]:
		if not hit in solved:
			solved.append(hit)
			fresh.append(hit)
	return fresh


func _piece_at(cell: Vector2i) -> Dictionary:
	for piece: Dictionary in area.pieces:
		if piece["cell"] == cell and str(piece["kind"]) in ["mirror", "receiver", "lamp"]:
			return piece
	return {}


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

func tick_clock(delta: float) -> void:
	clock_s += delta


func blast_phase() -> String:
	if area.blast.is_empty():
		return "off"
	var blast: Dictionary = area.blast
	var left: float = blast.period_s - fmod(clock_s, blast.period_s)
	if left <= blast.on_s:
		return "on"
	return "warn" if left <= blast.on_s + blast.warn_s else "off"


func blast_hits(cell: Vector2i) -> bool:
	return blast_phase() == "on" and cell in area.blast.cells


func tick_air_at(delta: float, cell: Vector2i) -> void:
	if area.thin_air.is_empty() or area.thin_air.has(cell):
		tick_air(delta)


func refill_air() -> void:
	air_used_s = 0.0


func tick_air(delta: float) -> void:
	if area.has_hazard("air"):
		air_used_s += delta * air_use_mult * air_perk


func tick_cold(delta: float) -> void:
	if area.has_hazard("cold"):
		cold_used_s += delta * cold_perk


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
		return light_reach_at(cell)
	return DARK_TORCH_M * lamp_mult if area.has_hazard("dark") else LIT_TORCH_M


## A room's breaker takes precedence over the dark section of a crawl.
func light_reach_at(cell: Vector2i) -> float:
	var dark: bool = area.is_dark_cell(cell) if area.rooms.is_empty() else not lit_at(cell)
	return DARK_TORCH_M * lamp_mult if dark else LIT_TORCH_M


## Stations share one allowance for this visit.
func use_refill() -> String:
	if refills_left() == 0:
		return "Empty"
	refills_used += 1
	air_used_s = 0.0
	return ""


func refills_left() -> int:
	return maxi(0, REFILL_USES + extra_refills - refills_used)


## True when stepping to `cell` is a fall (a ledge, in an area with falls).
func is_fall(cell: Vector2i) -> bool:
	return area.has_hazard("falls") and area.char_at(cell) == WalkArea.LEDGE and not covered(cell)


## Resting at the hatch refills the clocks.
func rest() -> void:
	air_used_s = 0.0
	cold_used_s = 0.0


const COUNT_MAX: int = 1000000
const AREAS_MAX: int = 200
const PROGRESS_MAX: int = 64
const COLLECTIBLES_MAX: int = 1000


## A saved count: a whole number from 0 to COUNT_MAX (JSON gives whole floats).
static func is_count(value: Variant) -> bool:
	# A bool is an int in GDScript, and it is not a count.
	if typeof(value) == TYPE_BOOL:
		return false
	if value is int:
		return value >= 0 and value <= COUNT_MAX
	if value is float:
		return is_finite(value) and value >= 0.0 and value <= COUNT_MAX and value == floorf(value)
	return false


## The visit-only parts, handed to a fresh read of the saved state.
func copy_visit_to(other: WalkAreaState) -> void:
	other.clock_s = clock_s
	other.air_used_s = air_used_s
	other.cold_used_s = cold_used_s
	other.refills_used = refills_used
	other.air_perk = air_perk
	other.cold_perk = cold_perk
	other.lamp_mult = lamp_mult
	other.extra_refills = extra_refills
	other.carrying = carrying
	other.thaw_s = thaw_s.duplicate()


## Why `raw` is not a saved walk_areas dictionary, or "".
static func saved_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'walk_areas' is not a dictionary."
	if (raw as Dictionary).size() > AREAS_MAX:
		return "'walk_areas' holds too many areas."
	for key: Variant in (raw as Dictionary):
		var entry: Variant = (raw as Dictionary)[key]
		if not key is String or not entry is Dictionary:
			return "'walk_areas' holds a bad entry."
		var taken: Variant = entry.get("node_taken_days", {})
		if not taken is Dictionary:
			return "Mining deposit days must be a dictionary."
		# Shape only. A node id the area no longer has still loads; an unknown id is ignored in play.
		for node_id: Variant in taken:
			var day: Variant = taken[node_id]
			if typeof(day) == TYPE_BOOL or not node_id is String or not is_count(day):
				return "Invalid mining deposit day."
		var steps: Variant = entry.get("progress", {})
		if not steps is Dictionary:
			return "Walk puzzle progress must be a dictionary."
		if (steps as Dictionary).size() > PROGRESS_MAX:
			return "Walk puzzle progress is too long."
		for step: Variant in steps:
			if not step is String or not is_count(steps[step]):
				return "Invalid walk puzzle progress."
		for list_key: String in ["levers", "looted", "solved", "visitors", "breakers", "keypads", "logs"]:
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
		# Slice 323's optional key: valve id -> position ("solved" is checked in the list loop above).
		var valve_map: Variant = (entry as Dictionary).get("valves", {})
		if not valve_map is Dictionary:
			return "'walk_areas' valves is not a dictionary."
		for valve_id: Variant in (valve_map as Dictionary):
			var position: Variant = (valve_map as Dictionary)[valve_id]
			if not valve_id is String or not (position is int or (position is float and position == floorf(position))):
				return "'walk_areas' valves holds a bad position."
		var paid: Variant = (entry as Dictionary).get("heaters_paid", {})
		if not paid is Dictionary:
			return "'walk_areas' heaters_paid is not a dictionary."
		for paid_id: Variant in (paid as Dictionary):
			if not paid_id is String or not (paid as Dictionary)[paid_id] is Array:
				return "'walk_areas' heaters_paid holds a bad entry."
			for piece_id: Variant in (paid as Dictionary)[paid_id]:
				if not piece_id is String:
					return "'walk_areas' heaters_paid holds a non-text id."
		var counts: Variant = (entry as Dictionary).get("counters", {})
		if not counts is Dictionary:
			return "'walk_areas' counters is not a dictionary."
		for count_key: Variant in (counts as Dictionary):
			var count: Variant = (counts as Dictionary)[count_key]
			if not count_key is String or not (count is int or count is float):
				return "'walk_areas' counters holds a bad entry."
			if count_key.begins_with("xp:") and not is_count(count):
				return "Invalid exploration count."
		var tower_problem: String = BrickTower.save_problem((entry as Dictionary).get("tower", {}))
		if tower_problem != "":
			return "'walk_areas' tower " + tower_problem
	return ""


## Why `raw` is not a saved walk_collectibles dictionary (item id -> count), or "".
static func items_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'walk_collectibles' is not a dictionary."
	for key: Variant in (raw as Dictionary):
		if not key is String or not _is_count((raw as Dictionary)[key]):
			return "'walk_collectibles' holds a bad entry."
	return ""


static func _is_count(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= 0.0 and float(value) < 1e9
