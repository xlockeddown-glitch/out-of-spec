extends RefCounted
## Slice 1232: WHAT NOW? away from the farm names what is still to do where the player stands
## (AwayThings), a row goes when that is done, and nothing is named that the player can't do.

const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const ME: String = "player_1"
const PAL: String = "player_2"
const DAY: int = 20

var _today: int = 0


func _farm(place: String, area: String = "") -> State:
	var farm: State = State.new()
	farm.build_registry()
	farm.world_seed = 77
	farm.walkers_node = preload("res://scripts/autoload/CoopWalkers.gd").new()
	farm.add_child(farm.walkers_node)
	for who: String in [ME, PAL]:
		farm.player_places[who] = [place, 0]
		farm.shuttle_trips[who] = {"moon": place}
		if area != "":
			farm.walkers_node.in_area[who] = {"area": area, "pose": [0.0, 0.0, 0.0, 0.0, 0.0]}
	return farm


func _with_day(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = DAY + 0.4
	_today = GameClock.get_day_index()
	var said: Variant = body.call()
	GameClock.elapsed_days = held
	return said if said is String else "The test stopped early."


func _ids(farm: State, who: String = ME) -> Array:
	return AwayThings.rows(farm, who).map(func(row: Dictionary) -> String: return row.id)


func _has(farm: State, id: String, who: String = ME) -> bool:
	return AwayThings.PREFIX + id in _ids(farm, who)


func test_drift_finds_are_named_until_the_last_is_taken() -> String:
	return _with_day(func() -> String:
		for place: String in DataManager.get_value(&"drift_finds", "places"):
			var farm := _farm(place)
			if not _has(farm, "drift/" + place):
				return "%s should name its finds: %s" % [place, _ids(farm)]
			var ids: Array = []
			for i: int in DriftFinds.per_day(place) - 1:
				ids.append(DriftFinds.find_id(place, i))
			farm.belt_finds_taken = {"day": _today, "ids": ids}
			var last: Array = AwayThings.rows(farm, ME).filter(func(row: Dictionary) -> bool: return row.id == "here/drift/" + place)
			if last.size() != 1 or not last[0].why.begins_with("One "):
				return "%s with one left: %s" % [place, last]
			ids.append(DriftFinds.find_id(place, DriftFinds.per_day(place) - 1))
			if _has(farm, "drift/" + place) or _has(farm, "drift/" + place, PAL):
				return "%s: finds are shared, and none are left." % place
			farm.belt_finds_taken = {}
			farm.shuttle_trips.erase(ME)
			if _has(farm, "drift/" + place):
				return "%s can't be reached without a trip." % place
		return "")


func test_each_player_has_their_own_animals() -> String:
	return _with_day(func() -> String:
		for id: String in MoonMeetings.KINDS:
			var home: Dictionary = MoonMeetings.KINDS[id]
			var farm := _farm(home.get("place", "farm"), home.get("area", ""))
			if not _has(farm, "animal/" + id):
				return "%s is not named where it lives: %s" % [id, _ids(farm)]
			farm.animals_met = {"day": _today, "players": {ME: [id]}}
			if _has(farm, "animal/" + id) or not _has(farm, "animal/" + id, PAL):
				return "Meeting %s takes only my own row away." % id
		var met: int = 0
		for area: String in (Meetings.CAVES.values() + Meetings.ROOMS.values()).map(func(room: Dictionary) -> String: return room.area):
			var farm := _farm("farm", area)
			var today: Array[Dictionary] = Meetings.rooms_for_day(farm.world_seed, _today) if Meetings.has_room(area) else Meetings.cave_for_day(farm.world_seed, _today)
			for meeting: Dictionary in today:
				if meeting.area != area:
					continue
				met += 1
				if not _has(farm, "animal/" + meeting.id):
					return "%s is not named in %s: %s" % [meeting.id, area, _ids(farm)]
				farm.animals_met = {"day": _today, "players": {ME: [meeting.id]}}
				if _has(farm, "animal/" + meeting.id):
					return "%s stays after the hello." % meeting.id
		return "" if met > 0 else "No animal was out to try.")


func test_deposits_are_named_while_this_player_can_mine_them() -> String:
	return _with_day(func() -> String:
		for area: String in HandMining.NODES:
			var farm := _farm("farm", area)
			var state: WalkAreaState = farm.walk_area_state(area)
			var ready: Array = state.area.nodes.filter(func(node: Dictionary) -> bool:
				return node.get("kind", "green") != "green" and HandMining.available(state, node, DAY) and HandMining.problem(farm, node, ME) == "")
			if _has(farm, "deposit/" + area) != (not ready.is_empty()):
				return "%s: %d ready, rows %s" % [area, ready.size(), _ids(farm)]
			for node: Dictionary in state.area.nodes:
				state.node_taken_days[node.id] = DAY
			farm.save_walk_area(area, state)
			if _has(farm, "deposit/" + area) or _has(farm, "deposit/" + area, PAL):
				return "%s is mined out for both." % area
		return "")


## The walkable cells are kept between reads, so a way that opens has to show on the very next one.
func test_a_deposit_shows_once_the_way_to_it_opens() -> String:
	return _with_day(func() -> String:
		var opened: int = 0
		for area: String in HandMining.NODES:
			var farm := _farm("farm", area)
			# Every skill and the best pickaxe, so only the way decides.
			for node: Dictionary in farm.walk_area_state(area).area.nodes:
				var skill: String = node.get("skill", "hand_mining")
				farm.player_skill_xp.get_or_add(ME, {})[skill] = 100000000
				farm.farm_skill_xp[skill] = 100000000
			farm.tools[HandMining.PICKAXES[-1]] = 1
			var before: int = _deposit_count(farm, area)
			var state: WalkAreaState = farm.walk_area_state(area)
			for part: Dictionary in state.area.doors + state.area.pieces:
				state.solved.append(str(part.id))
			farm.save_walk_area(area, state)
			var reach: Dictionary = state.reachable(state.area.spawn_cell)
			var now: int = state.area.nodes.filter(func(node: Dictionary) -> bool:
				return node.get("kind", "green") != "green" and reach.has(node.cell) \
						and HandMining.available(state, node, DAY) and HandMining.problem(farm, node, ME) == "").size()
			var said: int = _deposit_count(farm, area)
			if said != now:
				return "%s with its doors open: %d named, %d ready" % [area, said, now]
			if now > before:
				opened += 1
		return "" if opened > 0 else "No area had a deposit behind a door.")


## How many deposits the area's row counts, 0 with no row.
func _deposit_count(farm: State, area: String) -> int:
	for row: Dictionary in AwayThings.rows(farm, ME):
		if row.id == AwayThings.PREFIX + "deposit/" + area:
			var words: Dictionary = DataManager.get_value(&"within_reach", "away/deposit")
			return 1 if row.why == words.one else int(row.why)
	return 0


func test_nothing_on_the_farm_or_in_the_dome() -> String:
	return _with_day(func() -> String:
		for place: String in [ZonePresence.FARM, ZonePresence.DOME]:
			var farm := _farm(place)
			if not _ids(farm).is_empty():
				return "%s: %s" % [place, _ids(farm)]
		return "")


func test_words() -> String:
	var words: Dictionary = DataManager.get_value(&"within_reach", "away")
	for key: String in ["talk", "animal", "deposit", "finds", "core"]:
		if not words.has(key):
			return "No words for %s." % key
	for place: String in DataManager.get_value(&"drift_finds", "places"):
		if not words.drift.has(place):
			return "No words for %s." % place
	for id: String in Meetings.CAVES.keys():
		if not words.cave_animals.has(id):
			return "No animal name for %s." % id
	for entry: Dictionary in words.values().filter(func(v: Variant) -> bool: return v is Dictionary and v.has("text")) + words.drift.values():
		if entry.text.ends_with("."):
			return "A button has no final period: %s" % entry.text
		for key: String in ["why", "one", "some"]:
			if entry.has(key) and not entry[key].ends_with("."):
				return "A whole sentence: %s" % entry[key]
	return ""


## On the phone's list: the row stands where "rest" stood, and a chosen one is let go once it is done
## or the player has left.
func test_what_now_shows_the_row_and_lets_it_go() -> String:
	return _with_day(func() -> String:
		var farm := _farm(BeltDepth.ZONE)
		var none: Array[String] = []
		var rows: Array[Dictionary] = WhatNow.shortlist(farm, ME, none)
		var here: Array = rows.filter(func(row: Dictionary) -> bool: return row.id.begins_with(AwayThings.PREFIX))
		if here.is_empty() or here.size() > 2 or rows.size() > 3 or rows.any(func(row: Dictionary) -> bool: return row.kind == "Rest"):
			return "In the belt: %s" % [rows]
		var choice: Dictionary = here[here.size() - 1]
		if not WhatNow.waits(farm, ME, choice):
			return "An open row waits: %s" % [choice]
		var chosen: Array[Dictionary] = WhatNow.shortlist(farm, ME, none, choice.id)
		if chosen.all(func(row: Dictionary) -> bool: return row.id != choice.id):
			return "The chosen row was lost: %s" % [chosen]
		farm.player_places[ME] = [ZonePresence.DOME, 0]
		if WhatNow.waits(farm, ME, choice):
			return "Nothing here waits once the player has left."
		return "")


func test_split_cores_are_shared() -> String:
	return _with_day(func() -> String:
		var farm := _farm("farm", CaveCores.AREA)
		var id: String = "core/" + CaveCores.AREA
		if not _has(farm, id):
			return "No core named: %s, cells %s" % [_ids(farm), CaveCores.place_all(farm, _today)]
		farm.cave_cores = {"day": _today, "done": {PAL: range(CaveCores.COUNT)}}
		return "Joined cores stay." if _has(farm, id) else "")


func test_a_talk_goes_once_had() -> String:
	var held: float = GameClock.elapsed_days
	var said: String = "Nobody was out to talk to."
	for day: int in range(1, 60):
		GameClock.elapsed_days = day + 0.4
		var today: int = GameClock.get_day_index()
		var farm := _farm(BeltDepth.ZONE)
		var person: Dictionary = ChanceTalk.at_place(farm.world_seed, today, BeltDepth.ZONE)
		if person.is_empty() or ChanceTalk.busy(farm, person.who) or ChanceTalk.topic(farm, person.who, ME).is_empty():
			continue
		var id: String = "talk/%s/%s" % [BeltDepth.ZONE, person.who]
		said = "Not named: %s" % [_ids(farm)]
		if _has(farm, id):
			NpcMoods.bond(farm, person.who, ME, true).fired[ChanceTalk._key(BeltDepth.ZONE, ChanceTalk.topic(farm, person.who, ME))] = today
			said = "" if ChanceTalk.topic(farm, person.who, ME).is_empty() and not _has(farm, id) else "The talk row stayed."
		break
	GameClock.elapsed_days = held
	return said
