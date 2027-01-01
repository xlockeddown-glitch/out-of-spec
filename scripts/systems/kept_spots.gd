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
	var kept: Dictionary = _book(farm)
	if kept.get("day") == day and kept.today.has(book):
		if not kept.today[book].has(slot):
			return Vector2.INF  # there was no room for it when the day's places were kept
		var at: Vector2 = kept.today[book][slot]
		if _free(farm, book, at):
			return at
	return pick.call(farm, slot, day)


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
static func _free(farm: Node, book: String, at: Vector2) -> bool:
	return not farm.forage_covered(at) if book in [NAILS, GLOW] else OldShapes.open(farm, at)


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


## Why a saved book of places can't load, or "".
static func state_problem(saved: Variant) -> String:
	if not saved is Dictionary:
		return "must be a dictionary."
	if saved.is_empty():
		return ""
	if saved.size() != 4 or not saved.get("world") is int or not saved.get("day") is int \
			or not saved.get("last") is Dictionary or not saved.get("today") is Dictionary:
		return "have the wrong parts."
	if not _places_fine(saved.last, [CASTLE, PIT, STAKE]):
		return "have a lasting place that is not valid."
	for id: Variant in saved.today:
		if not (id is String and (_games().has(id) or id in [NAILS, GLOW])) or not saved.today[id] is Dictionary \
				or not _places_fine(saved.today[id], range(MAX_SLOTS), id == NAILS):
			return "have a place for today that is not valid."
	return ""


static func _places_fine(places: Dictionary, names: Array, gaps: bool = false) -> bool:
	for id: Variant in places:
		var at: Variant = places[id]
		if not id in names or not at is Vector2 or at.is_finite() == false and not (gaps and at == Vector2.INF):
			return false
		if at.is_finite() and maxf(absf(at.x), absf(at.y)) > EDGE_M:
			return false
	return true
