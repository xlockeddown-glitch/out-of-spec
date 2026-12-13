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

var area: WalkArea
var levers: Array[String] = []
var solved: Array[String] = []
var progress: Dictionary = {}
var visitors: Array[String] = []
var looted: Array[String] = []
## This visit's clocks.
var air_used_s: float = 0.0
var cold_used_s: float = 0.0


func _init(for_area: WalkArea, saved: Dictionary = {}) -> void:
	area = for_area
	solved.assign(saved.get("solved", []))
	for step: Variant in saved.get("progress", {}):
		progress[step] = int(saved.progress[step])  # a JSON round trip gives whole floats
	visitors.assign(saved.get("visitors", []))
	for lever_id: Variant in saved.get("levers", []):
		levers.append(str(lever_id))
	for cache_id: Variant in saved.get("looted", []):
		looted.append(str(cache_id))


func to_dict() -> Dictionary:
	return { "levers": levers.duplicate(), "looted": looted.duplicate(),
		"solved": solved.duplicate(), "progress": progress.duplicate(), "visitors": visitors.duplicate() }


## "" or why not.
func pull_lever(lever_id: String) -> String:
	if area.lever_in(lever_id).is_empty():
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
	return false


## The cell a walker may stand in: not a wall and not a closed door.
func passable(cell: Vector2i) -> bool:
	if area.char_at(cell) == "F" and not door_open(area.flood_gate):
		return false
	if area.char_at(cell) == WalkArea.WALL or is_fall(cell):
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


func use_piece(piece_id: String, value: String = "") -> String:
	var piece := area.piece_in(piece_id)
	if piece.is_empty() or not reachable(area.spawn_cell).has(piece_cell(piece)):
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
	return seen


# --- Hazards: each does nothing unless the area has it. -------------------------

func tick_air(delta: float) -> void:
	if area.has_hazard("air"):
		air_used_s += delta


func tick_cold(delta: float) -> void:
	if area.has_hazard("cold"):
		cold_used_s += delta


func air_out() -> bool:
	return area.has_hazard("air") and air_used_s >= AIR_LIMIT_S


func cold_out() -> bool:
	return area.has_hazard("cold") and cold_used_s >= COLD_LIMIT_S


## Seconds left, or -1 when the hazard is off.
func air_left_s() -> float:
	return maxf(0.0, AIR_LIMIT_S - air_used_s) if area.has_hazard("air") else -1.0


func cold_left_s() -> float:
	return maxf(0.0, COLD_LIMIT_S - cold_used_s) if area.has_hazard("cold") else -1.0


## How far the torch lights, m: short in the dark.
func light_reach_m() -> float:
	return DARK_TORCH_M if area.has_hazard("dark") else LIT_TORCH_M


## True when stepping to `cell` is a fall (a ledge, in an area with falls).
func is_fall(cell: Vector2i) -> bool:
	return area.has_hazard("falls") and area.char_at(cell) == WalkArea.LEDGE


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
	if value is int:
		return value >= 0 and value <= COUNT_MAX
	if value is float:
		return is_finite(value) and value >= 0.0 and value <= COUNT_MAX and value == floorf(value)
	return false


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
		var steps: Variant = entry.get("progress", {})
		if not steps is Dictionary:
			return "Walk puzzle progress must be a dictionary."
		if (steps as Dictionary).size() > PROGRESS_MAX:
			return "Walk puzzle progress is too long."
		for step: Variant in steps:
			if not step is String or not is_count(steps[step]):
				return "Invalid walk puzzle progress."
		for list_key: String in ["levers", "looted", "solved", "visitors"]:
			var list: Variant = (entry as Dictionary).get(list_key, [])
			if not list is Array:
				return "'walk_areas' %s is not a list." % list_key
			for item: Variant in list:
				if not item is String:
					return "'walk_areas' %s holds a non-text id." % list_key
	return ""
