class_name SideRooms
extends RefCounted
## Doors between walkable rooms, or from a walkable room to the farm (slice 601).
## Each slice with such a door adds its rows to `_build()`.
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
## An end in a room may add "lands": Callable(farm) -> Array[Vector2i], for a landing that moves with
## the story: every cell a walker may start on now, the last one being where they do.
## Only the ledge rope has a deck end: Phobos, with spot and land in deck coordinates.
## Between two rooms the first end is the outer one, nearer the farm: going out never asks `open`.

static var _doors: Dictionary[String, Dictionary] = {}
static var _built: bool = false
## Set while this screen goes from a room to the farm: the door it comes out of ("" beside the
## rover), and a line for the phone.
static var _arriving: bool = false
static var _arrival_door: String = ""
static var _arrival_word: String = ""
## A line for the phone outside, when the player comes out by a hatch and not at a side door.
static var _told_outside: String = ""

const TEXT_MAX: int = 32  # the hint line has room for this at the largest text


static func _ensure() -> void:
	if not _built:
		_built = true
		_build()


static func _build() -> void:
	var rows: Array[Dictionary] = []
	rows.append_array(MaybeYard.doors())  # Slice 604: from the shed to the Test Yard, and out to the farm.
	rows.append_array(AiringCupboard.doors())
	rows.append(UmbraLedge.door())
	rows.append_array(WhiteWalk.doors())
	rows.append_array(UmbraStone.doors())
	rows.append_array(DeepLockers.doors())
	rows.append_array(WinterGarden.doors())
	rows.append_array(LowerGallery.doors())
	rows.append_array(NumberNought.doors())
	rows.append_array(CircusTank.doors())
	rows.append_array(Hairbreadth.doors())
	rows.append_array(TowerTop.doors())
	rows.append_array(Nearly.doors())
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


## The game closes. A gate kept past this point, from a script that is already gone, crashes it.
static func let_go() -> void:
	_doors.clear()


static func door(id: String) -> Dictionary:
	_ensure()
	return _doors.get(id, {})


static func doors_of(area_id: String, scenery: bool = false) -> Array[Dictionary]:
	_ensure()
	var out: Array[Dictionary] = []
	for entry: Dictionary in _doors.values():
		# Until Wendell opens the floor, B Shift still needs a fresh hatch pass.
		if area_id == BShift.ID and not scenery and entry.id in [DeepLockers.LADDER, DeepLockers.HOIST] and not DeepLockers.is_open(GameState):
			continue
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


## Where a walker may start behind `end` now. Their own screen takes the last one.
static func lands(end: Dictionary, farm: Node) -> Array:
	return (end["lands"] as Callable).call(farm) if end.has("lands") else [end["land"]]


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


## The door a room without a hatch lets out at when nobody chose one (out of air), or "".
static func way_to_farm(area_id: String) -> String:
	for entry: Dictionary in doors_of(area_id):
		if not end_in(entry, "").is_empty():
			return str(entry["id"])
	return ""


## Where a player in `area_id` is for the host (GameState.place_of): the zone whose hatch leads there,
## or the farm. A room behind another room is in the outer room's place.
static func place_of(area_id: String) -> String:
	var area: WalkArea = WalkArea.get_area(area_id)
	var seen: Array[String] = []
	while area != null and area.id not in seen:
		if area.hub_place != "":
			return area.hub_place
		seen.append(area.id)
		var outer: String = ""
		for entry: Dictionary in doors_of(area.id, true):
			if not end_in(entry, "").is_empty():
				return ZonePresence.FARM
			if str(entry["ends"][0]["area"]) != area.id:
				outer = str(entry["ends"][0]["area"])
		area = WalkArea.get_area(outer)
	return ZonePresence.FARM


## Where a door comes out on the farm, or INF.
static func farm_spot(door_id: String, farm: Node) -> Vector3:
	var there: Dictionary = end_in(door(door_id), "")
	return (there["spot"] as Callable).call(farm) if not there.is_empty() else Vector3.INF


static func set_arrival(door_id: String, word: String = "") -> void:
	_arriving = true
	_arrival_door = door_id
	_arrival_word = word


static func tell_outside(word: String) -> void:
	_told_outside = word


static func take_told() -> String:
	var word: String = _told_outside
	_told_outside = ""
	return word


static func clear_arrival() -> void:
	_told_outside = ""
	_arriving = false
	_arrival_door = ""
	_arrival_word = ""


## The farm scene asks once: {} when the player does not come from a side room, else
## { "spot": where they stand (INF: in their rover), "word": a line for the phone }.
## The arrival the outer room left behind is dropped, so it can't win or wait for the next visit.
static func take_arrival(farm: Node = GameState) -> Dictionary:
	if not _arriving:
		return {}
	var out: Dictionary = { "spot": farm_spot(_arrival_door, farm), "word": _arrival_word }
	clear_arrival()
	ZoneDepth.arrive_pending = false
	ZoneDepth.arrive_from = ""
	return out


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
		var text: String = str(end.get("text", ""))
		if text == "" or text.length() > TEXT_MAX:
			return "Side door '%s' needs a text of 1 to %d letters at each end." % [id, TEXT_MAX]
		if area_id == Shuttle.PHOBOS or (id == UmbraLedge.DOOR and areas.size() == 1):
			if id != UmbraLedge.DOOR or areas != [Shuttle.PHOBOS] or not ends[1] is Dictionary \
					or str(ends[1].get("area")) != UmbraLedge.ID or not end.get("text") is String:
				return "Only the ledge rope starts on Phobos."
			for key: String in ["spot", "land"]:
				var at: Variant = end.get(key)
				if not at is Vector3 or not at.is_finite() or not is_zero_approx(at.y) or at.length() >= PhobosWalker.EDGE_M:
					return "The rope needs a spot and landing on deck."
			if end.spot.distance_to(end.land) > PhobosHub.REACH_M:
				return "The rope landing is out of reach."
			continue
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
		if end.has("lands") and (not end["lands"] is Callable or not (end["lands"] as Callable).is_valid()):
			return "Side door '%s' has a bad landing check." % id
		var cell: Vector2i = end["cell"]
		var land: Vector2i = end["land"]
		if walk_area.is_solid(cell):
			return "Side door '%s' has its cell in a wall in '%s'." % [id, area_id]
		if walk_area.char_at(land) != WalkArea.FLOOR:
			return "Side door '%s' has its landing off the floor in '%s'." % [id, area_id]
		if walk_area.cell_to_world(cell).distance_to(walk_area.cell_to_world(land)) > WalkArea.REACH_M:
			return "Side door '%s' has its landing out of reach in '%s'." % [id, area_id]
	if areas[0] == areas[1]:
		return "Side door '%s' has both ends in '%s'." % [id, areas[0]]
	if id == UmbraLedge.DOOR:
		return ""
	if not "" in areas and WalkArea.get_area(areas[0]).no_hatch and not WalkArea.get_area(areas[1]).no_hatch:
		return "Side door '%s' must name its outer room first." % id
	return ""
