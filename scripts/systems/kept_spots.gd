class_name KeptSpots
extends RefCounted
## Places on the farm that are picked by "nothing is dug or built here yet" are picked once and kept.
## Just before the host changes the ground, every place still unkept is written down as it is now. So
## digging or building nearby never moves one, and filling a hole never brings one back.
## The sand castle, the horseshoe pit and the patch quest's stake are kept for good. The small games,
## survey nails and night lights are kept for the day they are dealt for.
## Only the place's own ground moves it, and the ground under it can't be dug or built on while
## somebody here still has the game to play.

## Saved and synced inside gem_state, because SAVED_LATER may not grow.
## {"world": seed, "last": {name: place}, "day": day, "today": {book: {slot: place}}}
const KEY: String = "@spots"
const CASTLE: String = "castle"
const PIT: String = "pit"
const STAKE: String = "stake"
const NAILS: String = "nails"
const GLOW: String = "glow"
const CASTLE_TEXT: String = "This sand is for the castle. Dig a few steps away."
const CASTLE_BUILD_TEXT: String = "This sand is for the castle. Build a few steps away."
const PIT_TEXT: String = "This is where people throw horseshoes. Dig a few steps away."
const PIT_BUILD_TEXT: String = "This is where people throw horseshoes. Build a few steps away."
const GAME_TEXT: String = "There is a small game to play here today. Dig a few steps away."
const GAME_BUILD_TEXT: String = "There is a small game to play here today. Build a few steps away."
const MAX_SLOTS: int = 32
const EDGE_M: float = 400.0
## A place picked again later in the day stays this far from the others.
const GAP_M: float = 2.0


static func _book(farm: Node) -> Dictionary:
	var state: Variant = farm.get("gem_state")
	if state is Dictionary:
		var book: Dictionary = state.get(KEY, {})
		if not book.is_empty() and book.world == farm.world_seed:
			return book
	return {}


## A place that is kept for good, or Vector2.INF while nobody has had to keep it yet.
static func lasting(farm: Node, id: String) -> Vector2:
	return _book(farm).get("last", {}).get(id, Vector2.INF)


## Where `slot` of a small game is today. `pick(farm, slot, day)` finds a place on the ground as it is now.
static func today(farm: Node, book: String, slot: int, day: int, pick: Callable) -> Vector2:
	if not ShownFirst.out(farm, book, slot, day):
		return Vector2.INF
	var kept: Dictionary = _book(farm)
	if kept.get("day") == day and kept.today.has(book):
		if not kept.today[book].has(slot):
			return Vector2.INF  # there was no room for it when the day's places were kept
		var at: Vector2 = kept.today[book][slot]
		if _free(farm, book, at):
			return at
	var fresh: Vector2 = pick.call(farm, slot, day)
	return Vector2.INF if kept.get("day") == day and _taken(kept.today, book, slot, fresh) else fresh


## Whether another place kept for today is already where `slot` would go.
static func _taken(now: Dictionary, book: String, slot: int, at: Vector2) -> bool:
	for id: String in now:
		for other: int in now[id]:
			if (id != book or other != slot) and at.distance_to(now[id][other]) < GAP_M:
				return true
	return false


## The same for places that are dealt all together. `pick(farm, day)` gives one place for each slot.
static func today_list(farm: Node, book: String, day: int, pick: Callable) -> Array[Vector2]:
	var kept: Dictionary = _book(farm)
	if kept.get("day") != day or not kept.today.has(book):
		return pick.call(farm, day)
	var row: Dictionary = kept.today[book]
	var fresh: Array[Vector2] = []
	var out: Array[Vector2] = []
	for slot: int in row:
		var at: Vector2 = row[slot]
		if at.is_finite() and not _free(farm, book, at):
			if fresh.is_empty():
				fresh = pick.call(farm, day)
			at = fresh[slot] if slot < fresh.size() and fresh[slot] not in row.values() else Vector2.INF
		out.append(at)
	return out


## A nail can lie in a dug hole. The games need flat ground of their own.
## A place kept on a day when the lab dome was smaller (slice 1239) can stand in the way of it now.
static func _free(farm: Node, book: String, at: Vector2) -> bool:
	match book:
		NAILS:
			return not farm.forage_covered(at) and not FirstDome.at_the_dome(at, SurveyNails.DOME_GAP_M)
		GLOW:
			return not farm.forage_covered(at)
		"mug_trays":
			return OldShapes.bare_ground(farm, at) and MugTrays.POINTS.any(func(row: Array) -> bool: return at in row)
	return OldShapes.open(farm, at)


## Host, before anything changes the ground: writes down every place that isn't kept yet.
static func settle(farm: Node) -> void:
	var day: int = GameClock.get_day_index()
	var book: Dictionary = _book(farm)
	var last: Dictionary = book.get("last", {}).duplicate()
	var now: Dictionary = book.today.duplicate(true) if book.get("day") == day else {}
	for id: String in [CASTLE, PIT, STAKE]:
		var at: Vector2 = Vector2.INF
		if last.has(id) and id != STAKE:
			continue
		match id:
			CASTLE: at = GameState.Castles.site(farm)
			PIT: at = GameState.Shoes.site(farm)
			STAKE: at = PatchQuests.stake_at(farm) if farm.well_state.has("site") else Vector2.INF
		if at.is_finite():
			last[id] = at
	for id: String in _games():
		var places: GDScript = _games()[id]
		var row: Dictionary = {}
		for slot: int in places.COUNT:
			# A cart only stands in the way for a moment, so it doesn't count here.
			var at: Vector2 = PollenPuffs.site(farm, slot, day) if places == PollenPuffs else places.place(farm, slot, day)
			if at.is_finite():
				row[slot] = at
		now[id] = row
	_list(now, NAILS, SurveyNails.spots(farm, day))
	if farm.forage_night() or now.has(GLOW):
		_list(now, GLOW, GameState.Gnats.spots(farm, day))
	var next: Dictionary = {"world": farm.world_seed, "last": last, "day": day, "today": now}
	if next != book:
		farm.gem_state[KEY] = next
		farm.gem_pouch_changed.emit()


static func _list(now: Dictionary, id: String, places: Array[Vector2]) -> void:
	var row: Dictionary = {}
	for slot: int in places.size():
		row[slot] = places[slot]
	now[id] = row


static var _scripts: Dictionary[String, GDScript] = {}

static func _games() -> Dictionary[String, GDScript]:
	if _scripts.is_empty():
		for id: String in TodaySpots.GAMES:
			_scripts[id] = TodaySpots.GAMES[id][0]
		_scripts["tortoise_days"] = TortoiseSpots
	return _scripts


static var _sand: Dictionary[Vector2i, bool] = {}

## Every cell the sand castle or the horseshoe pit can ever hold, on any farm. None of them can be
## counted on to be dug, so ore there is moved (RiverSave.clear_sand_ore) and none grows there.
static func sand() -> Dictionary[Vector2i, bool]:
	if _sand.is_empty():
		for at: Vector2 in GameState.Castles.SITES:
			_sand.merge(GameState.Castles.cells(at))
		for at: Vector2 in GameState.Shoes.SITES:
			_sand.merge(GameState.Shoes.cells(at))
	return _sand


## Why this cell can't be dug, or built on with `building`, because of a place that is kept there, or "".
static func problem(farm: Node, cell: Vector2i, building: bool = false) -> String:
	var middle: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
	if GameState.Castles.by_sand(middle, 0.0) and GameState.Castles.cells(GameState.Castles.site(farm)).has(cell):
		return CASTLE_BUILD_TEXT if building else CASTLE_TEXT
	if GameState.Shoes.by_pit(middle) and GameState.Shoes.cells(GameState.Shoes.site(farm)).has(cell):
		return PIT_BUILD_TEXT if building else PIT_TEXT
	var book: Dictionary = _book(farm)
	if book.get("day") != GameClock.get_day_index():
		return ""
	for id: String in _games():
		for slot: int in book.today.get(id, {}):
			if Terrain.cell_at(book.today[id][slot]) == cell and not _all_done(farm, id, slot, book.day):
				return GAME_BUILD_TEXT if building else GAME_TEXT
	return ""


static func _all_done(farm: Node, id: String, slot: int, day: int) -> bool:
	var done: Dictionary = KnockStones.today(farm.get(id), day).get("done", {})
	return farm.players_present().all(func(who: String) -> bool: return slot in done.get(who, []))


## A saved book of places without what this version can't use: a game it doesn't have, a part that is
## missing or a place that is not valid. What is left out is picked and kept again, so it never stops a save.
static func mended(saved: Variant) -> Dictionary:
	if not saved is Dictionary or not saved.get("world") is int:
		return {}
	var last: Dictionary = {}
	var was: Variant = saved.get("last")
	if was is Dictionary:
		if was.get(CASTLE) in GameState.Castles.SITES:
			last[CASTLE] = was[CASTLE]
		if was.get(PIT) in GameState.Shoes.SITES:
			last[PIT] = was[PIT]
		if _fine(was.get(STAKE)):
			last[STAKE] = was[STAKE]
	var dated: bool = saved.get("day") is int and saved.get("today") is Dictionary
	var now: Dictionary = {}
	for id: Variant in saved.today if dated else {}:
		var row: Variant = saved.today[id]
		if not id is String or not row is Dictionary:
			continue
		if id in [NAILS, GLOW]:
			if row.keys() == range(row.size()) and row.size() <= MAX_SLOTS \
					and row.values().all(func(at: Variant) -> bool: return at is Vector2 and at == Vector2.INF or _fine(at)):
				now[id] = row.duplicate()
		elif _games().has(id):
			var slots: Array = range(_games()[id].COUNT).filter(func(slot: int) -> bool: return row.has(slot))
			if slots.all(func(slot: int) -> bool: return _fine(row[slot])):
				now[id] = {}
				for slot: int in slots:
					now[id][slot] = row[slot]
	return {"world": saved.world, "last": last, "day": saved.day if dated else -1, "today": now}


static func _fine(at: Variant) -> bool:
	return at is Vector2 and at.is_finite() and maxf(absf(at.x), absf(at.y)) <= EDGE_M
