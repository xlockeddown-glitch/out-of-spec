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
## Where the exit hatch leads (a scene path) and what to call it.
var exit_scene: String = ""
var exit_text: String = "Back up the hatch"
## Slice 322: the floor is slippery (the walker slides) [PLACEHOLDER].
var slippery: bool = false
## Visual only: cells drawn raised, as a high ledge or alcove [PLACEHOLDER].
var high_cells: Array[Vector2i] = []
## Looks, all optional [PLACEHOLDER]: "floor", "wall", "ambient", "bg" (Colors), "ambient_energy" (float),
## "icicles" (bool), "sky" (bool: a sun from above), "lights" ([{ "cell", "color" }]).
var look: Dictionary = {}
## Where the hatch that leads here is: the zone's place id and a check that a position is at it (the
## rover parked there). Co-op reads these to let a guest in; "" and an invalid Callable mean no hatch.
var hub_place: String = ""
var near_hub: Callable = Callable()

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
	_registry[IceCrawl.ID] = IceCrawl.build()
	_registry[VallesCrawl.ID] = VallesCrawl.build()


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


## The puzzle piece `piece_id` (slice 322): { "id", "kind", "cell", ...kind's own keys }, or {}.
func piece_in(piece_id: String) -> Dictionary:
	for piece: Dictionary in pieces:
		if piece["id"] == piece_id:
			return piece
	return {}


## "frozen" for a door that only a heater opens, else "".
func door_kind(door_id: String) -> String:
	for door: Dictionary in doors:
		if door["id"] == door_id:
			return str(door.get("kind", ""))
	return ""


## Whatever `target_id` names that a host command may act on, with its cell: a lever, a piece or a door.
func target_in(target_id: String) -> Dictionary:
	var found: Dictionary = lever_in(target_id)
	if found.is_empty():
		found = piece_in(target_id)
	if found.is_empty():
		for door: Dictionary in doors:
			if door["id"] == target_id:
				return door
	return found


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


## Why this definition cannot be built, or "".
func problem() -> String:
	if id == "" or rows.is_empty():
		return "A walk area needs an id and rows."
	for row: String in rows:
		if row.length() != width():
			return "Rows of '%s' differ in length." % id
	for cell: Vector2i in [spawn_cell, hatch_cell]:
		if char_at(cell) == WALL:
			return "'%s' has a spawn or hatch in a wall." % id
	var seen_ids: Dictionary = {}
	for lever: Dictionary in levers:
		if seen_ids.has(str(lever["id"])):
			return "'%s' uses the id '%s' twice." % [id, lever["id"]]
		seen_ids[str(lever["id"])] = true
		if not str(lever["door"]) in door_ids():
			return "A lever of '%s' opens a door that is not there." % id
	for piece: Dictionary in pieces:
		if not piece.has("id") or not piece.has("kind") or not piece.has("cell"):
			return "A piece of '%s' needs an id, a kind and a cell." % id
		if seen_ids.has(str(piece["id"])):
			return "'%s' uses the id '%s' twice." % [id, piece["id"]]
		seen_ids[str(piece["id"])] = true
		if char_at(piece["cell"]) == WALL:
			return "Piece '%s' of '%s' is in a wall." % [piece["id"], id]
		if piece.has("door") and not str(piece["door"]) in door_ids():
			return "Piece '%s' of '%s' opens a door that is not there." % [piece["id"], id]
		for covered: Vector2i in piece.get("covers", []):
			if char_at(covered) != LEDGE:
				return "Piece '%s' of '%s' covers a cell that is not a ledge." % [piece["id"], id]
	for door_id: String in door_ids():
		if seen_ids.has(door_id):
			return "'%s' uses the id '%s' twice." % [id, door_id]
		seen_ids[door_id] = true
	for cache: Dictionary in caches:
		if char_at(cache["cell"]) == WALL:
			return "A cache of '%s' is in a wall." % id
	return ""
