class_name AwayThings
extends RefCounted
## Slice 1232: what is still to do today where a player stands, away from the farm: in a walk area, out
## at a far place or down a level. It only reads state the host shares, so a guest sees the same
## kind of list from their own books. Words: data/within_reach.json, `away`.
## A row is only made for something this player can do now, and goes when that is done.

const PREFIX := "here/"

static var _seam_key: Array = []
static var _seams: Array[Dictionary] = []
## Flood fills cost milliseconds on a phone, so each is kept until what it reads changes.
static var _reach: Dictionary = {}
static var _met_key: Array = []
static var _met: Array[Dictionary] = []


## Every row there is for `who`, the rarest thing first. Empty on the farm and where nothing is left.
static func rows(farm: Node, who: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var walkers: Node = farm._walkers()
	var area: String = walkers._area_of(who)
	var place: String = farm.place_of(who)
	if area == "" and (place == ZonePresence.FARM or place == ZonePresence.DOME):
		return out
	var depth: int = 0 if area != "" else farm.depth_of(who)
	var day: int = GameClock.get_day_index()
	var key: String = area if area != "" else place
	if depth == 0:
		_talk(farm, who, day, key, out)
		_animals(farm, who, day, area, place, out)
	if area != "":
		_deposits(farm, who, area, out)
		if area == CaveCores.AREA:
			_cores(farm, day, out)
		if CaveFinds.has_place(area):
			_cave_finds(farm, area, out)
	elif depth == 0:
		_drift(farm, who, day, place, out)
	else:
		_floor(farm, who, day, place, depth, out)
	return out


static func _words(path: String) -> Variant:
	return DataManager.get_value(&"within_reach", "away/" + path)


static func _row(out: Array[Dictionary], id: String, words: String, why: String) -> void:
	out.append({"id": PREFIX + id, "text": words, "why": why, "place": "", "kind": "Little"})


static func _counted(out: Array[Dictionary], id: String, path: String, count: int) -> void:
	if count <= 0:
		return
	var words: Dictionary = _words(path)
	_row(out, id, words.text, words.one if count == 1 else str(words.some).format({"n": SP811.integer(count)}))


static func _talk(farm: Node, who: String, day: int, key: String, out: Array[Dictionary]) -> void:
	var person: Dictionary = ChanceTalk.at_place(farm.world_seed, day, key)
	if person.is_empty() or ChanceTalk.busy(farm, person.who) or ChanceTalk.topic(farm, person.who, who).is_empty():
		return
	var name: String = NpcMoods.definition(person.who).name.get_slice(" ", 0)
	_row(out, "talk/%s/%s" % [key, person.who], str(_words("talk/text")).format({"name": name}), _words("talk/why"))


## Whether the first one to meet an animal today has room for what it gives.
static func _gift_fits(farm: Node, id: String, gift: String) -> bool:
	if gift == "" or farm.meetings_today().get("players", {}).values().any(func(ids: Array) -> bool: return id in ids):
		return true
	return TradeRules.room_problem(farm, "stone" if gift == "stone" else FabRules.COLLECTIBLE_INPUT + gift, 1) == ""


static func _animals(farm: Node, who: String, day: int, area: String, place: String, out: Array[Dictionary]) -> void:
	for id: String in MoonMeetings.KINDS:
		var home: Dictionary = MoonMeetings.KINDS[id]
		if area != "":
			if home.get("area", "") != area:
				continue
		elif home.get("place", "") != place or not farm.shuttle_trips.has(who):
			continue
		if not farm.met_today(id, who) and _gift_fits(farm, id, MoonMeetings.gift(farm.world_seed, id, day)):
			_animal_row(out, id, str(MoonMeetings.words(id).name).to_lower())
	if area == "":
		return
	for meeting: Dictionary in _meetings(farm.world_seed, day, Meetings.has_room(area)):
		if meeting.area != area or farm.met_today(meeting.id, who) or not _gift_fits(farm, meeting.id, meeting.gift):
			continue
		var state: WalkAreaState = farm.walk_area_state(area)
		if _reachable(state).has(meeting.cell):
			_animal_row(out, meeting.id, str(_words("cave_animals/" + meeting.id)))


static func _animal_row(out: Array[Dictionary], id: String, animal: String) -> void:
	_row(out, "animal/" + id, str(_words("animal/text")).format({"animal": animal}), _words("animal/why"))


static func _deposits(farm: Node, who: String, area: String, out: Array[Dictionary]) -> void:
	var state: WalkAreaState = farm.walk_area_state(area) if HandMining.NODES.has(area) else null
	if state == null:
		return
	# The cheap checks first: no search where nothing is ready to mine.
	var waiting: Array = state.area.nodes.filter(func(node: Dictionary) -> bool:
		return node.get("kind", "green") != "green" and HandMining.available(state, node, floori(GameClock.elapsed_days)) \
				and HandMining.problem(farm, node, who) == "")
	var ready: int = 0
	if not waiting.is_empty():
		var reach: Dictionary = _reachable(state)
		ready = waiting.filter(func(node: Dictionary) -> bool: return reach.has(node.cell)).size()
	_counted(out, "deposit/" + area, "deposit", ready)


static func _cores(farm: Node, day: int, out: Array[Dictionary]) -> void:
	var cells: Array[Vector2i] = CaveCores.place_all(farm, day, _reachable(farm.walk_area_state(CaveCores.AREA)))
	var left: int = 0
	for slot: int in cells.size():
		if cells[slot] != CaveCores.NONE and not CaveCores.done(farm, slot, day):
			left += 1
	_counted(out, "core/" + CaveCores.AREA, "core", left)


static func _drift(farm: Node, who: String, day: int, place: String, out: Array[Dictionary]) -> void:
	if not DriftFinds.has_place(place) or not farm.shuttle_trips.has(who):
		return
	var taken: Array = PhobosDepth.taken_today(farm.belt_finds_taken, day)
	var kinds: Array[String] = DriftFinds.deal(farm.world_seed, place, day)
	var left: int = 0
	for i: int in kinds.size():
		if DriftFinds.find_id(place, i) not in taken and TradeRules.room_problem(farm, DriftFinds.spec(kinds[i]).good, 1) == "":
			left += 1
	_counted(out, "drift/" + place, "drift/" + place, left)


## What lies under the bubbles, slabs, ash and snow of the far caves.
static func _cave_finds(farm: Node, area: String, out: Array[Dictionary]) -> void:
	var left := CaveFinds.in_reach(farm, area).filter(func(one: Dictionary) -> bool:
		return TradeRules.room_problem(farm, CaveFinds.spec(one.kind).good, 1) == "")
	_counted(out, "cave/" + area, "cave/" + area, left.size())


## A level down: the ore seams of the tunnels and the mine, the claims of the belt and the moon depths.
static func _floor(farm: Node, who: String, day: int, place: String, depth: int, out: Array[Dictionary]) -> void:
	var left: int = 0
	if place == MineDepth.ZONE or (place == GameState.TUNNELS_ZONE and farm.trip_on_foot and farm._walkers().is_in_zone(who, place)):
		var taken: Array = ZoneDepth.taken_today(farm.finds_taken, place, day)
		for seam: Dictionary in _zone_seams(farm.world_seed, place, depth, day):
			if seam.id not in taken and HandMining.problem(farm, seam.node, who) == "":
				left += 1
		_counted(out, "deposit/%s/%d" % [place, depth], "deposit", left)
		return
	if place == MoonDepth.ZONE and farm._on_moon_trip(who):
		if DoseRules.is_spent(farm.dose_of(who)) or ZoneExposure.is_out(place, farm.cold_of(who)):
			return
		var taken: Array[String] = farm.moon_finds_taken_today()
		left = MoonDepth.layout(farm.world_seed, depth, day).get("finds", []).filter(
				func(find: Dictionary) -> bool: return find.id not in taken).size()
	elif place == BeltDepth.ZONE and farm._on_belt_trip(who):
		if BeltDepth.air_is_out(farm.cold_of(who)):
			return
		var taken: Array[String] = farm.belt_finds_taken_today()
		left = BeltDepth.layout(farm.world_seed, depth, day).get("finds", []).filter(
				func(find: Dictionary) -> bool: return find.id not in taken).size()
	_counted(out, "finds/%s/%d" % [place, depth], "finds", left)


## Where one can walk from the area's start. Doors, levers, breakers, water and cleared ways are all in
## the area's saved state or the breakers linked from other floors, so a change to either searches again.
static func _reachable(state: WalkAreaState) -> Dictionary:
	var key: int = [state.area.get_instance_id(), state.to_dict(), state.linked].hash()
	var held: Array = _reach.get(state.area.id, [])
	if held.is_empty() or held[0] != key:
		held = [key, state.reachable(state.area.spawn_cell)]
		_reach[state.area.id] = held
	return held[1]


## Today's cave or room animals. Where they rest is dealt from the areas as built, and only changes
## with the day.
static func _meetings(world_seed: int, day: int, room: bool) -> Array[Dictionary]:
	var key: Array = [world_seed, day, room]
	if key != _met_key:
		_met_key = key
		_met = Meetings.rooms_for_day(world_seed, day) if room else Meetings.cave_for_day(world_seed, day)
	return _met


## The floor's seams only change with the day, and the list is read once a second.
static func _zone_seams(world_seed: int, zone: String, depth: int, day: int) -> Array[Dictionary]:
	var key: Array = [world_seed, zone, depth, day]
	if key != _seam_key:
		_seam_key = key
		_seams = HandMining.zone_seams(zone, world_seed, depth, day)
	return _seams
