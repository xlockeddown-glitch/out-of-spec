class_name CaveFinds
extends RefCounted
## Small finds on the floor of the far caves, new ones every day (slice 1266): crust bubbles in the lava tube, tipped
## slabs in the canyon, ash piles in the volcano and snow mounds at the pole. Pure rules, like DriftFinds, and they share
## its command (`grab_drifter`) and its book (`belt_finds_taken`), so a save holds nothing new. Somebody has to work on
## one before it opens (CaveFindsView); that is only on their own screen, and the host says who gets what is in it.
## The places, the kinds, the words and the numbers are in data/cave_finds.json.

const TABLE: StringName = &"cave_finds"
## One XP source per kind, so that a player's own counts say which kinds they have found.
const SOURCE: String = "cavefind_"
const MOST_A_DAY: int = 12
## Cells between two finds, and between a find and whoever else may stand there.
const APART: float = 2.5
const ASIDE: float = 1.5

static var _spots_key: Array = []
static var _spots: Dictionary = {}


static func has_place(place: String) -> bool:
	return DataManager.get_value(TABLE, "places").has(place)


static func of(place: String) -> Dictionary:
	return DataManager.get_value(TABLE, "places/" + place)


static func word(key: String) -> String:
	return DataManager.get_value(TABLE, "words/" + key)


static func spec(kind: String) -> Dictionary:
	return DataManager.get_value(TABLE, "kinds/" + kind)


static func find_id(place: String, index: int) -> String:
	return "%s:%d" % [place, index]


## The finds of a day: [{id, kind, cell, at}]. The same for the host and every guest, because only the map as it is on
## the first day counts, not what somebody has dug since.
static func deal(world_seed: int, place: String, day: int) -> Array[Dictionary]:
	var key := [world_seed, day]
	if _spots_key != key:
		_spots_key = key
		_spots = {}
	if not _spots.has(place):
		_spots[place] = _deal(world_seed, place, day)
	var out: Array[Dictionary] = []
	out.assign(_spots[place])
	return out


static func _deal(world_seed: int, place: String, day: int) -> Array[Dictionary]:
	var own := of(place)
	var area := WalkArea.get_area(place)
	var start := cells(place)
	var all := cells(place, true)
	var roll := ZoneDepth.stream(world_seed, "cave_finds_" + place, 0, day)
	var kinds: Array[String] = []
	var out: Array[Dictionary] = []
	for i: int in int(own.per_day):
		var bag: Array[String] = []
		for kind: String in own.kinds:
			if kinds.count(kind) < int(own.same_a_day):
				for copy: int in int(spec(kind).deal):
					bag.append(kind)
		var is_apart := func(cell: Vector2i) -> bool:
			return not out.any(func(other: Dictionary) -> bool: return Vector2(other.cell - cell).length() < APART)
		# The first ones are where anybody gets to, and the others can also lie behind the doors and over the gaps.
		var near := start.filter(is_apart) if i < int(own.near) else []
		if near.is_empty():
			near = all.filter(is_apart)
		if near.is_empty() or bag.is_empty():
			break
		var cell: Vector2i = near[ZoneDepth.draw(roll, i * 2, near.size())]
		kinds.append(bag[ZoneDepth.draw(roll, i * 2 + 1, bag.size())])
		out.append({"id": find_id(place, i), "kind": kinds[-1], "cell": cell, "at": area.cell_to_world(cell)})
	return out


## Where a find can lie: floor with nothing else on it, that anybody gets to from the way in, or with `deep` all of it.
static func cells(place: String, deep: bool = false) -> Array[Vector2i]:
	var area := WalkArea.get_area(place)
	var all: Array = []
	# Floor that was added later stays out of the draw, or every find of an old farm would move. It starts in the
	# row that was the bottom wall.
	for y: int in area.rows.size() - (area.rows_added + 1 if area.rows_added > 0 else 0):
		for x: int in area.rows[y].length():
			all.append(Vector2i(x, y))
	var taken: Array[Vector2] = []
	for meeting: Dictionary in Meetings.CAVES.values():
		if meeting.area == place:
			for cell: Vector2i in meeting.cells:
				taken.append(Vector2(cell))
	for cell: Array in DataManager.get_value(&"chance_talks", "places").get(place, {}).get("cells", []):
		taken.append(Vector2(cell[0], cell[1]))
	if place == "lava_crawl":
		taken.append(Vector2(EchoHoles.CELL))
	var open := Meetings.bare_cells(area, all) if deep else Meetings._open_cells(area, all)
	# The bowls of the drip marbles stand by the wall: one may lie beside them, but not on the same floor.
	if place in DripMarbles.AREAS:
		for cell: Vector2i in DripMarbles.SITES[DripMarbles.AREAS.find(place)]:
			open.erase(cell)
	# These jobs get the key before a find. Leave their sites and the adjoining floor free,
	# including the ones that only appear when a door opens.
	var aside := ASIDE
	if place == AquiferCrawl.ID:
		_leave_room(open, CaveSieve.WEST + CaveSieve.EAST + [CaveSieve.NORTH])
		_leave_room(open, DripMarbles.SITES[DripMarbles.AREAS.find(place)].keys())
		# Keep clear of the fishing pool and the sluice. A bucket just past the sluice
		# would also crowd out both banks, leaving room for only four on some days.
		open.erase(Vector2i(5, 3))
		open.erase(Vector2i(6, 3))
		open.erase(Vector2i(12, 3))
	elif place == IceCrawl.ID:
		_leave_room(open, CaveFrost.FIRST + CaveFrost.SECOND + CaveFrost.DEEP)
		# The turn by the heater is diagonal to Noor, past a wall and outside her reach.
		aside = WalkArea.REACH_M / WalkArea.CELL_M
	return open.filter(func(cell: Vector2i) -> bool:
		return not taken.any(func(other: Vector2) -> bool: return other.distance_to(cell) < aside))


static func _leave_room(open: Array[Vector2i], sites: Array) -> void:
	for cell: Vector2i in sites:
		for step: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			open.erase(cell + step)


static func all_ids() -> Array[String]:
	var out: Array[String] = []
	for place: String in DataManager.get_value(TABLE, "places"):
		for i: int in MOST_A_DAY:
			out.append(find_id(place, i))
	return out


## Host: `who` opens find `id` of day `day`. "" when it is theirs, or else why not.
static func take(farm: Node, id: String, day: int, who: String) -> String:
	var today: int = GameClock.get_day_index()
	if FarmCommands.guest or day != today:
		return word("moved")
	var place: String = id.get_slice(":", 0)
	var hit := deal(farm.world_seed, place, today).filter(func(one: Dictionary) -> bool: return one.id == id)
	if hit.is_empty():
		return word("moved")
	var find: Dictionary = hit[0]
	var area := WalkArea.get_area(place)
	var walkers: Node = farm._walkers()
	if farm.place_of(who) != area.hub_place or not walkers.is_in_area(who, place):
		return word("closer")
	var at: Vector3 = walkers.spot(walkers.in_area[who].pose)
	if Vector2(at.x - find.at.x, at.z - find.at.z).length() > WalkArea.REACH_M \
			or not farm.walk_area_state(place).reachable(area.spawn_cell).has(area.world_to_cell(at)):
		return word("closer")
	if id in PhobosDepth.taken_today(farm.belt_finds_taken, today):
		return word("gone")
	var good: String = spec(find.kind).good
	var full := TradeRules.room_problem(farm, good, 1)
	if full != "":
		return full
	farm.belt_finds_taken = PhobosDepth.with_taken(farm.belt_finds_taken, today, id)
	TradeRules._add(farm, good, 1, who)
	TradeRules._announce(farm, good)
	farm._award_xp(SOURCE + find.kind, who)
	farm.belt_finds_changed.emit()
	return ""


## The finds of today that nobody has opened yet.
static func left(farm: Node, place: String) -> Array[Dictionary]:
	var day: int = GameClock.get_day_index()
	var taken: Array = PhobosDepth.taken_today(farm.belt_finds_taken, day)
	return deal(farm.world_seed, place, day).filter(func(one: Dictionary) -> bool: return one.id not in taken)


## Those of them that one gets to as the cave is now.
static func in_reach(farm: Node, place: String) -> Array[Dictionary]:
	var ground: Dictionary = farm.walk_area_state(place).reachable(WalkArea.get_area(place).spawn_cell)
	return left(farm, place).filter(func(one: Dictionary) -> bool: return ground.has(one.cell))


static func has_found(farm: Node, kind: String, who: String) -> bool:
	return farm.action_counts.get(who, {}).has(SOURCE + kind)


## Whether `who` has ever opened one in `place`. Until then the cave says how it goes.
static func is_known(farm: Node, place: String, who: String) -> bool:
	return of(place).kinds.any(func(kind: String) -> bool: return has_found(farm, kind, who))


static func line(kind: String, is_new: bool) -> String:
	var out: String = "%s %s" % [spec(kind).line, word("got").format({"good": TradeRules.good_name(spec(kind).good)})]
	return "%s %s" % [out, word("new")] if is_new else out


## How much one press opens, from `swing` (-1 to 1, where the cover is in its own slow move) and the player's setting
## for mini-games: all of it at the right moment or with the games off, and one step at any other.
static func press_worth(place: String, swing: float, mode: int) -> int:
	var own := of(place)
	if mode == MinigameSettings.Mode.OFF:
		return int(own.presses)
	return int(own.presses) if is_sweet(place, swing, mode) else 1


static func is_sweet(place: String, swing: float, mode: int) -> bool:
	var share := float(of(place).sweet)
	return share > 0.0 and swing >= 1.0 - share * MinigameSettings.sweet_factor(mode)
