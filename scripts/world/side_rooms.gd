class_name SideRooms
extends RefCounted
## Doors between walkable rooms, or from a walkable room to the farm (slice 601).
## Empty in the shipped game now: later slices add one row per door to `_build()`.
##
## Row shape:
## {
##   "id": String,
##   "ends": [
##     { "area": String, "cell": Vector2i, "land": Vector2i, "text": String }, # or { "area": "", "spot": Callable(farm) -> Vector3, "text": String }
##     { "area": String, "cell": Vector2i, "land": Vector2i, "text": String },
##   ],
##   "open": Callable(farm) -> bool, # optional; default always open
## }

static var _doors: Dictionary[String, Dictionary] = {}
static var _built: bool = false
static var _arrival_door: String = ""


static func _ensure() -> void:
	if not _built:
		_built = true
		_build()


static func _build() -> void:
	var rows: Array[Dictionary] = []
	for entry: Dictionary in rows:
		register(entry)


static func register(entry: Dictionary) -> void:
	_ensure()
	var why: String = problem(entry)
	if why != "":
		push_error("SideRooms '%s' is bad: %s" % [str(entry.get("id", "")), why])
		return
	_doors[str(entry["id"])] = entry


static func unregister(id: String) -> void:
	_ensure()
	_doors.erase(id)


static func door(id: String) -> Dictionary:
	_ensure()
	return _doors.get(id, {})


static func doors_of(area_id: String) -> Array[Dictionary]:
	_ensure()
	var out: Array[Dictionary] = []
	for entry: Dictionary in _doors.values():
		if not end_in(entry, area_id).is_empty():
			out.append(entry)
	return out


static func end_in(entry: Dictionary, area_id: String) -> Dictionary:
	var ends: Variant = entry.get("ends", [])
	if not ends is Array:
		return {}
	for end: Variant in ends:
		if end is Dictionary and str((end as Dictionary).get("area", "")) == area_id:
			return end as Dictionary
	return {}


static func other_end(entry: Dictionary, area_id: String) -> Dictionary:
	var ends: Variant = entry.get("ends", [])
	if not ends is Array:
		return {}
	for end: Variant in ends:
		if end is Dictionary and str((end as Dictionary).get("area", "")) != area_id:
			return end as Dictionary
	return {}


static func is_open(entry: Dictionary, farm: Node) -> bool:
	var gate: Variant = entry.get("open", Callable())
	if not gate is Callable or not (gate as Callable).is_valid():
		return true
	return bool((gate as Callable).call(farm))


## Going out of a side room (from its inner end, ends[1], or to the farm) never asks `open`.
static func is_open_from(entry: Dictionary, area_id: String, farm: Node) -> bool:
	var ends: Variant = entry.get("ends", [])
	if ends is Array and (ends as Array).size() == 2:
		var here: WalkArea = WalkArea.get_area(area_id)
		if here != null and here.no_hatch:
			var other: Dictionary = other_end(entry, area_id)
			if str(other.get("area", "")) == "":
				return true
			if str(((ends as Array)[1] as Dictionary).get("area", "")) == area_id:
				return true
	return is_open(entry, farm)


static func set_arrival(door_id: String) -> void:
	_arrival_door = door_id


static func clear_arrival() -> void:
	_arrival_door = ""


## Farm scene `_ready()` asks once: did this player just leave a side room to the farm?
## Clears any parent arrival so it cannot win or leak into the next visit.
static func take_arrival(farm: Node = GameState) -> Vector3:
	if _arrival_door == "":
		return Vector3.INF
	var entry: Dictionary = door(_arrival_door)
	_arrival_door = ""
	ZoneDepth.arrive_pending = false
	ZoneDepth.arrive_from = ""
	if entry.is_empty():
		return Vector3.INF
	var farm_end: Dictionary = end_in(entry, "")
	if farm_end.is_empty() or not (farm_end.get("spot") is Callable) or not (farm_end["spot"] as Callable).is_valid():
		return Vector3.INF
	return (farm_end["spot"] as Callable).call(farm)


static func problem(entry: Dictionary) -> String:
	_ensure()
	var id: String = str(entry.get("id", ""))
	if id == "" or not (entry.get("id", "") is String):
		return "A side door needs an id."
	if _doors.has(id) and _doors[id] != entry:
		return "Side door '%s' uses that id twice." % id
	var ends: Variant = entry.get("ends")
	if not ends is Array or (ends as Array).size() != 2:
		return "Side door '%s' needs two ends." % id
	if entry.has("open") and entry["open"] != null and not (entry["open"] is Callable):
		return "Side door '%s' has a bad open check." % id
	var areas: Array[String] = []
	for raw: Variant in ends:
		if not raw is Dictionary:
			return "Side door '%s' has a bad end." % id
		var end: Dictionary = raw as Dictionary
		var area_id: String = str(end.get("area", ""))
		areas.append(area_id)
		if area_id == "":
			if not (end.get("spot") is Callable) or not (end["spot"] as Callable).is_valid():
				return "Side door '%s' needs a farm spot callable." % id
			continue
		if ElevatorRooms.has(area_id):
			return "Side door '%s' cannot connect an elevator room ('%s')." % [id, area_id]
		var walk_area: WalkArea = WalkArea.get_area(area_id)
		if walk_area == null:
			return "Side door '%s' leads to unknown area '%s'." % [id, area_id]
		if not (end.get("cell") is Vector2i) or not (end.get("land") is Vector2i):
			return "Side door '%s' needs cell and land coordinates." % id
		var cell: Vector2i = end["cell"]
		var land: Vector2i = end["land"]
		if walk_area.is_solid(cell):
			return "Side door '%s' has its cell in a wall in '%s'." % [id, area_id]
		if walk_area.is_solid(land):
			return "Side door '%s' has its landing in a wall in '%s'." % [id, area_id]
		if walk_area.cell_to_world(cell).distance_to(walk_area.cell_to_world(land)) > WalkArea.REACH_M:
			return "Side door '%s' has its landing out of reach in '%s'." % [id, area_id]
	if areas[0] == areas[1]:
		return "Side door '%s' has both ends in '%s'." % [id, areas[0]]
	return ""
