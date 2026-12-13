class_name WalkArea
extends RefCounted
## A reusable on-foot area (slice 320): data only. A later slice adds an area by
## registering one of these in `_build()`; WalkAreaScene builds any of them. Every
## number, name and look here is a [PLACEHOLDER].
##
## Grid: one char per cell, '#' wall, '.' floor, 'v' a ledge (a drop, when `falls` is on).
## Spawn, hatch, levers, doors and caches are cells in the data below, not chars.

## One cell's side, m [PLACEHOLDER].
const CELL_M: float = 2.0
const WALL_H_M: float = 1.5
const WALL: String = "#"
const FLOOR: String = "."
const LEDGE: String = "v"
## Slice 324: a collapsed cell (rubble), as solid as a wall but drawn as a heap.
const RUBBLE: String = "x"

var id: String = ""
var title: String = ""
var rows: PackedStringArray = PackedStringArray()
var spawn_cell: Vector2i = Vector2i.ZERO
## The way out: the hatch back to the place this area hangs off.
var hatch_cell: Vector2i = Vector2i.ZERO
## Which of the hazards this area has; each is off unless set [PLACEHOLDER].
var hazards: Dictionary = { "air": false, "cold": false, "dark": false, "falls": false }
## Data only for now (slice 327 reads it): pets may follow here. Areas that need a suit never allow them.
var pets_allowed: bool = true
## [{ "id": String, "cell": Vector2i, "reward": { "credits": int } }]
var caches: Array[Dictionary] = []
## [{ "id": String, "cell": Vector2i, "door": String }]
var levers: Array[Dictionary] = []
## [{ "id": String, "cell": Vector2i }]; a closed door is a wall.
var doors: Array[Dictionary] = []
## Free-form extra props for a later slice's scene: [{ "kind": String, "cell": Vector2i }].
var pieces: Array[Dictionary] = []
## Where the exit hatch leads (a scene path) and what to call it. With `stairs` and no
## exit scene, the area has no hatch of its own: its way out is the stairs.
var exit_scene: String = ""
var exit_text: String = "Back up the hatch"

# --- Slice 324: generic puzzle parts. All optional; an area without them is as before. ---

## Stairs to another registered area: [{ "id", "cell", "to_area", "to_cell" }].
var stairs: Array[Dictionary] = []
## Named rooms, for the look and the light: [{ "id", "rect": Rect2i, "floor": Color,
## "breaker": String (may be ""), "dark": bool (optional; the area's dark when missing) }].
var rooms: Array[Dictionary] = []
## Breakers: [{ "id", "cell", "needs": [breaker refs] }]. A ref is a breaker id here, or
## "area_id:breaker_id" for one on another floor.
var breakers: Array[Dictionary] = []
## Doors may also carry "breaker": a powered door that opens once that breaker is thrown
## (unless a lever, keypad or bulkhead opens it instead).
## Keypads: [{ "id", "cell", "door", "code": String, "breaker": String }].
var keypads: Array[Dictionary] = []
## Jammed bulkheads: [{ "id", "cell", "door", "presses": int }].
var bulkheads: Array[Dictionary] = []
## Logs to read: [{ "id", "cell", "breaker": String (optional) }]; their text lives in a data file.
var logs: Array[Dictionary] = []
## Areas with the same non-empty log_set share one "read them all" reward, saved under the
## log_set's own area id.
var log_set: String = ""
var log_reward: Dictionary = {}

static var _registry: Dictionary = {}


## The area registered as `area_id`, or null. (Not `get`: that is Object's.)
static func get_area(area_id: String) -> WalkArea:
	_ensure()
	return _registry.get(area_id)


static func register(area: WalkArea) -> void:
	_ensure()
	_registry[area.id] = area


static func ids() -> Array[String]:
	_ensure()
	var out: Array[String] = []
	for key: Variant in _registry:
		out.append(str(key))
	out.sort()
	return out


static func _ensure() -> void:
	if _registry.is_empty():
		_build()


## Registers the shipped areas. A new area is one more line here, made by a static
## factory in its own file.
static func _build() -> void:
	_registry[MineCrawl.ID] = MineCrawl.build()
	_registry[ColonyRuin.ID] = ColonyRuin.build()
	_registry[ColonyRuin.UPPER_ID] = ColonyRuin.build_upper()
	# A typo in a definition (a cross-floor breaker ref, a stair) is loud, not a silent dead end.
	for area_id: String in _registry:
		var why: String = (_registry[area_id] as WalkArea).problem()
		if why != "":
			push_error("WalkArea '%s' is bad: %s" % [area_id, why])


func width() -> int:
	return rows[0].length() if not rows.is_empty() else 0


func height() -> int:
	return rows.size()


## An area needs a suit when its air or cold hazard is on.
func needs_suit() -> bool:
	return has_hazard("air") or has_hazard("cold")


## True when pets may come along: the flag, and never in a suit area.
func allows_pets() -> bool:
	return pets_allowed and not needs_suit()


func has_hazard(hazard: String) -> bool:
	return bool(hazards.get(hazard, false))


func char_at(cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= rows.size() or cell.x < 0 or cell.x >= rows[cell.y].length():
		return WALL
	return rows[cell.y][cell.x]


func cell_to_world(cell: Vector2i) -> Vector3:
	return Vector3((float(cell.x) - float(width() - 1) / 2.0) * CELL_M, 0.0, (float(cell.y) - float(height() - 1) / 2.0) * CELL_M)


func world_to_cell(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x / CELL_M + float(width() - 1) / 2.0), roundi(at.z / CELL_M + float(height() - 1) / 2.0))


func door_at(cell: Vector2i) -> String:
	for door: Dictionary in doors:
		if door["cell"] == cell:
			return str(door["id"])
	return ""


func lever_in(lever_id: String) -> Dictionary:
	for lever: Dictionary in levers:
		if lever["id"] == lever_id:
			return lever
	return {}


func cache_in(cache_id: String) -> Dictionary:
	for cache: Dictionary in caches:
		if cache["id"] == cache_id:
			return cache
	return {}


func door_ids() -> Array[String]:
	var out: Array[String] = []
	for door: Dictionary in doors:
		out.append(str(door["id"]))
	return out


## True for a cell nobody stands in: a wall or rubble.
func is_solid(cell: Vector2i) -> bool:
	var c: String = char_at(cell)
	return c == WALL or c == RUBBLE


## True when the area has its own hatch out (the stairs-only floors do not).
func has_exit() -> bool:
	return exit_scene != "" or stairs.is_empty()


## The entry of `list` whose "id" is `entry_id`, or {}.
static func entry_in(list: Array[Dictionary], entry_id: String) -> Dictionary:
	for entry: Dictionary in list:
		if str(entry["id"]) == entry_id:
			return entry
	return {}


func door_in(door_id: String) -> Dictionary:
	return entry_in(doors, door_id)


func breaker_in(breaker_id: String) -> Dictionary:
	return entry_in(breakers, breaker_id)


func keypad_in(keypad_id: String) -> Dictionary:
	return entry_in(keypads, keypad_id)


func bulkhead_in(bulkhead_id: String) -> Dictionary:
	return entry_in(bulkheads, bulkhead_id)


func log_in(log_id: String) -> Dictionary:
	return entry_in(logs, log_id)


func stair_in(stair_id: String) -> Dictionary:
	return entry_in(stairs, stair_id)


## The room `cell` is in, or {}.
func room_at(cell: Vector2i) -> Dictionary:
	for room: Dictionary in rooms:
		if (room["rect"] as Rect2i).has_point(cell):
			return room
	return {}


## Every cell a walker is meant to use, with what it is: [[kind, id, cell]].
func targets() -> Array:
	var out: Array = []
	for pair: Array in [["lever", levers], ["cache", caches], ["breaker", breakers], ["keypad", keypads], ["bulkhead", bulkheads], ["log", logs], ["stairs", stairs]]:
		for entry: Dictionary in pair[1]:
			out.append([pair[0], str(entry["id"]), entry["cell"]])
	return out


## Why this definition cannot be built, or "".
func problem() -> String:
	if id == "" or rows.is_empty():
		return "A walk area needs an id and rows."
	for row: String in rows:
		if row.length() != width():
			return "Rows of '%s' differ in length." % id
	for cell: Vector2i in [spawn_cell, hatch_cell]:
		if is_solid(cell):
			return "'%s' has a spawn or hatch in a wall." % id
	for lever: Dictionary in levers:
		if not str(lever["door"]) in door_ids():
			return "A lever of '%s' opens a door that is not there." % id
	var seen: Dictionary = {}
	for target: Array in targets():
		if is_solid(target[2]):
			return "'%s' has a %s '%s' in a wall." % [id, target[0], target[1]]
		var key: String = "%s:%s" % [target[0], target[1]]
		if seen.has(key):
			return "'%s' repeats the %s id '%s'." % [id, target[0], target[1]]
		seen[key] = true
	for door: Dictionary in doors:
		if is_solid(door["cell"]):
			return "'%s' has a door in a wall." % id
		if str(door.get("breaker", "")) != "" and breaker_in(str(door["breaker"])).is_empty():
			return "A door of '%s' waits on a breaker that is not there." % id
	for list: Array[Dictionary] in [keypads, bulkheads]:
		for entry: Dictionary in list:
			if not str(entry["door"]) in door_ids():
				return "'%s' opens a door that is not there." % str(entry["id"])
	for keypad: Dictionary in keypads:
		if str(keypad["code"]).length() != 4 or not str(keypad["code"]).is_valid_int():
			return "Keypad '%s' needs a four-digit code." % str(keypad["id"])
	for bulkhead: Dictionary in bulkheads:
		if int(bulkhead["presses"]) < 1:
			return "Bulkhead '%s' needs at least one press." % str(bulkhead["id"])
	for list: Array[Dictionary] in [keypads, logs, rooms]:
		for entry: Dictionary in list:
			var breaker_id: String = str(entry.get("breaker", ""))
			if breaker_id != "" and breaker_in(breaker_id).is_empty():
				return "'%s' waits on a breaker '%s' that is not there." % [str(entry["id"]), breaker_id]
	for breaker: Dictionary in breakers:
		for need: Variant in breaker.get("needs", []):
			if not ":" in str(need):
				if breaker_in(str(need)).is_empty():
					return "Breaker '%s' needs '%s', which is not there." % [str(breaker["id"]), str(need)]
				continue
			# A breaker of another floor, "area_id:breaker_id" (slice 324): both must exist.
			var parts: PackedStringArray = str(need).split(":")
			var other_area: WalkArea = _registry.get(parts[0])
			if parts.size() != 2 or other_area == null or parts[0] == id or other_area.breaker_in(parts[1]).is_empty():
				return "Breaker '%s' needs '%s', a breaker of no other area." % [str(breaker["id"]), str(need)]
	for stair: Dictionary in stairs:
		var other: WalkArea = _registry.get(str(stair["to_area"]))
		if other == null:
			return "Stairs '%s' lead to an unknown area." % str(stair["id"])
		if other.is_solid(stair["to_cell"]):
			return "Stairs '%s' land in a wall." % str(stair["id"])
	return ""
