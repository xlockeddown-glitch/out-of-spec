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
## How near a walker must be to use a thing (lever, cache, ladder), m [PLACEHOLDER].
const REACH_M: float = 2.6
## Slack on top of REACH_M for a ladder jump the host checks: the walker may have moved a
## little between its last sent place and pressing the ladder, m [PLACEHOLDER].
const LADDER_SLACK_M: float = 1.0

var id: String = ""
## F cells form a flooded hall until this puzzle opens it.
var flood_gate: String = ""
var theme: Dictionary = {}
var title: String = ""
var rows: PackedStringArray = PackedStringArray()
## How many of the last rows were added to a cave that players already have. Everything keeps its place in the
## world as if they weren't there, and CaveFinds deals nothing on the floor they opened.
var rows_added: int = 0
var spawn_cell: Vector2i = Vector2i.ZERO
## The way out: the hatch back to the place this area hangs off.
var hatch_cell: Vector2i = Vector2i.ZERO
## Which of the hazards this area has; each is off unless set [PLACEHOLDER].
var hazards: Dictionary = { "air": false, "cold": false, "dark": false, "falls": false }
## Vent maze hazards (slice 325) [PLACEHOLDER]. Empty thin_air means area-wide air use.
var thin_air: Dictionary = {}
var air_refills: Array[Vector2i] = []
var blast: Dictionary = {}
## Data only for now (slice 327 reads it): pets may follow here. Areas that need a suit never allow them.
var pets_allowed: bool = true
## Slice 331 can mark an area with a bed where companions can be swapped.
var pet_bed: bool = false
## [{ "id": String, "cell": Vector2i, "reward": { "credits": int } }]
var caches: Array[Dictionary] = []
## Optional hand-mining deposits.
var nodes: Array[Dictionary] = []
## [{ "id": String, "cell": Vector2i, "door": String }]
var levers: Array[Dictionary] = []
## [{ "id": String, "cell": Vector2i }]; a closed door is a wall.
var doors: Array[Dictionary] = []
## Slice 326: pools to fish at, [{ "id": spot id (data/fish.json), "cell": Vector2i }].
var fishing_spots: Array[Dictionary] = []
## Free-form extra props for a later slice's scene: [{ "kind": String, "cell": Vector2i }].
var pieces: Array[Dictionary] = []
## Slice 324: scenery props with no behaviour, [{ "kind": String, "cell": Vector2i }].
var scenery: Array[Dictionary] = []
## Where the exit hatch leads (a scene path) and what to call it. With `stairs` and no
## exit scene, the area has no hatch of its own: its way out is the stairs.
var exit_scene: String = ""
var exit_text: String = "Back up the hatch"
## True when the area is only reached by side doors and has no hatch of its own.
var no_hatch: bool = false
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
# --- Slice 323: optional extras; each is empty (and so off) unless an area sets it. ---
## Seconds of air a visit holds; 0 means WalkAreaState.AIR_LIMIT_S [PLACEHOLDER].
var air_limit_s: float = 0.0
## Stacked bands of one grid: [{ "name": String, "rows_from": int, "rows_to": int, "tint": Color }].
var levels: Array[Dictionary] = []
## One end of a ladder (add the reverse pair too): [{ "id": String, "cell": Vector2i, "to_cell": Vector2i, "text": String }].
var ladders: Array[Dictionary] = []
## Air refill stations: [{ "id": String, "cell": Vector2i }].
var refills: Array[Dictionary] = []
## Steam valves (turning cycles 0..states-1): [{ "id": String, "cell": Vector2i, "states": int }].
var valves: Array[Dictionary] = []
## A door that is open while the valves match: [{ "door": String, "want": { valve_id: state } }].
var valve_doors: Array[Dictionary] = []
## Pressure plates: [{ "id": String, "cell": Vector2i }].
var plates: Array[Dictionary] = []
## A door the plates open when stepped on in order: [{ "door": String, "sequence": [plate ids] }].
var plate_doors: Array[Dictionary] = []
## Two switches per door, both held at once: [{ "id": String, "cell": Vector2i, "door": String }].
var pair_switches: Array[Dictionary] = []
## Where the dark hazard is: only inside these rects the torch is short. Empty means the whole area when "dark" is on.
var dark_cells: Array[Rect2i] = []

static var _registry: Dictionary = {}


## The area registered as `area_id`, or null. (Not `get`: that is Object's.)
static func get_area(area_id: String) -> WalkArea:
	_ensure()
	if area_id == VentMaze.ID:
		return VentMaze.for_seed(GameState.world_seed)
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
	_registry[MaybeShed.ID] = MaybeShed.build()
	_registry[MaybeYard.ID] = MaybeYard.build()
	_registry[BShift.ID] = BShift.build()
	_registry[QuietHouse.ID] = QuietHouse.build()
	_registry[BurrowEnd.ID] = BurrowEnd.build()
	_registry[SingingCave.ID] = SingingCave.build()
	_registry[AiringCupboard.ID] = AiringCupboard.build()
	_registry[UmbraLedge.ID] = UmbraLedge.build()
	_registry[WhiteWalk.ID] = WhiteWalk.build()
	_registry[RelayHut.ID] = RelayHut.build()
	for post: int in UmbraStone.ID:
		_registry[UmbraStone.ID[post]] = UmbraStone.build(post)
	_registry[DeepLockers.ID] = DeepLockers.build()
	_registry[WinterGarden.ID] = WinterGarden.build()
	_registry[LowerGallery.ID] = LowerGallery.build()
	_registry[NumberNought.ID] = NumberNought.build()
	_registry[CircusTank.ID] = CircusTank.build()
	_registry[Hairbreadth.ID] = Hairbreadth.build()
	_registry[TowerTop.ID] = TowerTop.build()
	_registry[Nearly.ID] = Nearly.build()
	_registry[ColonyRuin.ID] = ColonyRuin.build()
	_registry[ColonyRuin.UPPER_ID] = ColonyRuin.build_upper()
	_registry[LavaCrawl.ID] = LavaCrawl.build()
	_registry[AquiferCrawl.ID] = AquiferCrawl.build()
	_registry[VentMaze.ID] = VentMaze.for_seed(0)
	_registry[IceCrawl.ID] = IceCrawl.build()
	_registry[VallesCrawl.ID] = VallesCrawl.build()
	_registry[OlympusCrawl.ID] = OlympusCrawl.build()
	_registry[PolarCrawl.ID] = PolarCrawl.build()
	for area_id: String in ElevatorRooms.IDS:
		_registry[area_id] = ElevatorRooms.build(area_id)
	for area_id: String in Fishing.AREA_SPOT_CELLS:
		var found: Array = Fishing.AREA_SPOT_CELLS[area_id]
		if _registry.has(area_id):
			(_registry[area_id] as WalkArea).fishing_spots.append({ "id": found[0], "cell": found[1] })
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
	return Vector3((float(cell.x) - float(width() - 1) / 2.0) * CELL_M, 0.0, (float(cell.y) - _middle_row()) * CELL_M)


func world_to_cell(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x / CELL_M + float(width() - 1) / 2.0), roundi(at.z / CELL_M + _middle_row()))


func _middle_row() -> float:
	return float(height() - rows_added - 1) / 2.0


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


func node_in(node_id: String) -> Dictionary:
	return _find(nodes, "id", node_id)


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


## True when the area has its own hatch out (stairs-only floors and side rooms do not).
func has_exit() -> bool:
	return not no_hatch and (exit_scene != "" or stairs.is_empty())


func door_in(door_id: String) -> Dictionary:
	return _find(doors, "id", door_id)


func breaker_in(breaker_id: String) -> Dictionary:
	return _find(breakers, "id", breaker_id)


func keypad_in(keypad_id: String) -> Dictionary:
	return _find(keypads, "id", keypad_id)


func bulkhead_in(bulkhead_id: String) -> Dictionary:
	return _find(bulkheads, "id", bulkhead_id)


func log_in(log_id: String) -> Dictionary:
	return _find(logs, "id", log_id)


func stair_in(stair_id: String) -> Dictionary:
	return _find(stairs, "id", stair_id)


## The room `cell` is in, or {}.
func room_at(cell: Vector2i) -> Dictionary:
	for room: Dictionary in rooms:
		if (room["rect"] as Rect2i).has_point(cell):
			return room
	return {}


## Every cell a walker is meant to use, with what it is: [[kind, id, cell]].
func targets() -> Array:
	var out: Array = []
	if id == MaybeShed.ID:
		for station: String in MaybeRoom.CELLS:
			out.append(["maybe", station, MaybeRoom.CELLS[station]])
	if id == MaybeYard.ID:
		for spot: String in MaybeYard.CELLS:
			out.append(["maybe_yard", spot, MaybeYard.CELLS[spot]])
	if id == BShift.ID:
		for station: String in BShift.CELLS:
			out.append(["b_shift", station, BShift.CELLS[station]])
		out.append(["b_shift", "bird_switch", BirdWallQuest.SWITCH_CELL])
		out.append(["b_shift", "bird_pipe", BirdWallQuest.PIPE_CELL])
	if id == QuietHouse.ID:
		for station: String in QuietHouse.CELLS:
			out.append(["quiet_house", station, QuietHouse.CELLS[station]])
		out.append(["watches", "clock", WinterGarden.CLOCK])
	if ElevatorRooms.has(id):
		for station: String in ElevatorRooms.CELLS[id]:
			out.append(["elevator", station, ElevatorRooms.CELLS[id][station]])
	if id == BurrowEnd.ID:
		for station: String in BurrowEnd.CELLS:
			out.append(["burrow_end", station, BurrowEnd.CELLS[station]])
	if id == AiringCupboard.ID:
		for spot: String in AiringCupboard.CELLS:
			out.append(["cupboard", spot, AiringCupboard.CELLS[spot]])
	if id in [WhiteWalk.ID, RelayHut.ID]:
		var spots: Dictionary = WhiteWalk.CELLS if id == WhiteWalk.ID else RelayHut.CELLS
		for spot: String in spots:
			out.append([id, spot, spots[spot]])
	if UmbraStone.post_of(id) > 0:
		out.append(["umbra", "meter", UmbraStone.SHELF])
		out.append(["umbra", "now", UmbraStone.CARD])
	if id == DeepLockers.ID:
		for spot: String in DeepLockers.CELLS:
			out.append([id, spot, DeepLockers.CELLS[spot]])
	if id == WinterGarden.ID:
		for spot: String in WinterGarden.CELLS:
			out.append(["watches", spot, WinterGarden.CELLS[spot]])
	if id == NumberNought.ID:
		for spot: String in NumberNought.CELLS:
			out.append(["nought", spot, NumberNought.CELLS[spot]])
	if id == CircusTank.ID:
		for spot: String in CircusTank.CELLS:
			out.append(["circus", spot, CircusTank.CELLS[spot]])
		out.append(["circus", "winch", CircusTank.WINCH])
		out.append(["circus", "gus", CircusTank.GUS])
		for spot: String in CircusTank.LATER:
			out.append(["circus", spot, CircusTank.LATER[spot]])
	if id == Hairbreadth.ID:
		for spot: String in Hairbreadth.CELLS:
			out.append(["hairbreadth", spot, Hairbreadth.CELLS[spot]])
	if id == TowerTop.ID:
		for spot: String in TowerTop.CELLS:
			out.append([id, spot, TowerTop.CELLS[spot]])
	if id == Nearly.ID:
		for spot: String in Nearly.CELLS:
			out.append([id, spot, Nearly.CELLS[spot]])
	if id == SingingCave.ID:
		for stone: int in SingingCave.STONES.size():
			out.append(["echo_stone", str(stone), SingingCave.STONES[stone]])
		for nook: int in SingingCave.NOOKS.size():
			out.append(["echo_nook", str(nook), SingingCave.front(nook)])
		out.append(["gallery", "radio", LowerGallery.RADIO])
		out.append(["gallery", "cloth", LowerGallery.PILLAR])
	if id == LowerGallery.ID:
		for spot: String in LowerGallery.CELLS:
			out.append(["gallery", spot, LowerGallery.CELLS[spot]])
	for pair: Array in [["lever", levers], ["cache", caches], ["breaker", breakers], ["keypad", keypads], ["bulkhead", bulkheads], ["log", logs], ["stairs", stairs]]:
		for entry: Dictionary in pair[1]:
			out.append([pair[0], str(entry["id"]), entry["cell"]])
	return out


func _find(list: Array[Dictionary], key: String, value: String) -> Dictionary:
	for item: Dictionary in list:
		if str(item.get(key, "")) == value:
			return item
	return {}


func valve_in(valve_id: String) -> Dictionary:
	return _find(valves, "id", valve_id)


func plate_in(plate_id: String) -> Dictionary:
	return _find(plates, "id", plate_id)


func switch_in(switch_id: String) -> Dictionary:
	return _find(pair_switches, "id", switch_id)


func refill_in(refill_id: String) -> Dictionary:
	return _find(refills, "id", refill_id)


## True when `a` to `b` is a climb: `a` near one end of a ladder and `b` near its other end
## (the host allows this jump in the walker's speed check).
func is_ladder_jump(a: Vector3, b: Vector3, tolerance_m: float = REACH_M + LADDER_SLACK_M) -> bool:
	for ladder: Dictionary in ladders:
		var from_at: Vector3 = cell_to_world(ladder["cell"])
		var to_at: Vector3 = cell_to_world(ladder["to_cell"])
		if Vector2(a.x - from_at.x, a.z - from_at.z).length() <= tolerance_m and Vector2(b.x - to_at.x, b.z - to_at.z).length() <= tolerance_m:
			return true
	return false


func ladder_in(ladder_id: String) -> Dictionary:
	return _find(ladders, "id", ladder_id)


## The level's index a cell is in, or -1.
func level_of(cell: Vector2i) -> int:
	for index: int in levels.size():
		if cell.y >= int(levels[index]["rows_from"]) and cell.y <= int(levels[index]["rows_to"]):
			return index
	return -1


## True when `cell` is in the dark section (any cell, when the area is dark with no rects).
func is_dark_cell(cell: Vector2i) -> bool:
	if dark_cells.is_empty():
		return has_hazard("dark")
	for rect: Rect2i in dark_cells:
		if rect.has_point(cell):
			return true
	return false


## The doors that need no lever: every one a valve, plate or switch pair works.
func puzzle_door_ids() -> Array[String]:
	var out: Array[String] = []
	for list: Array[Dictionary] in [valve_doors, plate_doors]:
		for item: Dictionary in list:
			out.append(str(item["door"]))
	for item: Dictionary in pair_switches:
		if not str(item["door"]) in out:
			out.append(str(item["door"]))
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
	var seen_ids: Dictionary = {}
	for lever: Dictionary in levers:
		if seen_ids.has(str(lever["id"])):
			return "'%s' uses the id '%s' twice." % [id, lever["id"]]
		seen_ids[str(lever["id"])] = true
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
	var orders: Dictionary = {}
	for piece: Dictionary in pieces:
		if not piece.has("id") or not piece.has("kind") or not piece.has("cell"):
			return "A piece of '%s' needs an id, a kind and a cell." % id
		if seen_ids.has(str(piece["id"])):
			return "'%s' uses the id '%s' twice." % [id, piece["id"]]
		seen_ids[str(piece["id"])] = true
		if char_at(piece["cell"]) == WALL:
			return "Piece '%s' of '%s' is in a wall." % [piece["id"], id]
		var door: String = str(piece.get("door", ""))
		if door != "" and not door in door_ids() and door != flood_gate:
			return "Piece '%s' of '%s' opens a door that is not there." % [piece["id"], id]
		if piece.get("kind") == "socket" and cache_in(str(piece.get("requires", ""))).is_empty():
			return "A socket of '%s' needs a cache that is not there." % id
		if piece.get("kind") == "valve":
			if not orders.has(door):
				orders[door] = []
			(orders[door] as Array).append(int(piece.get("order", -1)))
		for covered: Vector2i in piece.get("covers", []):
			if char_at(covered) != LEDGE:
				return "Piece '%s' of '%s' covers a cell that is not a ledge." % [piece["id"], id]
	for door: String in orders:
		var seq: Array = orders[door]
		seq.sort()
		for index: int in seq.size():
			if seq[index] != index:
				return "The valves of '%s' do not run in order." % id
	for door_id: String in door_ids():
		if seen_ids.has(door_id):
			return "'%s' uses the id '%s' twice." % [id, door_id]
		seen_ids[door_id] = true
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
	for cache: Dictionary in caches:
		if char_at(cache["cell"]) == WALL:
			return "A cache of '%s' is in a wall." % id
	for node: Dictionary in nodes:
		if char_at(node.cell) != FLOOR or seen_ids.has(node.id):
			return "A mining deposit of '%s' needs a distinct id and a floor cell." % id
		seen_ids[node.id] = true
	for cell: Vector2i in thin_air.keys() + air_refills + blast.get("cells", []):
		if char_at(cell) != FLOOR:
			return "A hazard or refill of '%s' needs floor." % id
	for door: String in puzzle_door_ids():
		if not door in door_ids():
			return "A puzzle of '%s' opens door '%s' that is not there." % [id, door]
	for item: Dictionary in valve_doors:
		for valve_id: Variant in (item["want"] as Dictionary):
			if valve_in(str(valve_id)).is_empty():
				return "A valve door of '%s' wants a valve that is not there." % id
	for item: Dictionary in plate_doors:
		for plate_id: Variant in (item["sequence"] as Array):
			if plate_in(str(plate_id)).is_empty():
				return "A plate door of '%s' wants a plate that is not there." % id
	for ladder: Dictionary in ladders:
		if is_solid(ladder["cell"]) or is_solid(ladder["to_cell"]):
			return "A ladder of '%s' starts or ends in a wall." % id
	return ""
