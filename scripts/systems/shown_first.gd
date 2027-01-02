class_name ShownFirst
extends RefCounted
## The small games on the farm come one at a time. Somebody visits, stands next to the first spot of a
## game and shows how it goes, and from the next morning on its spots take turns with the others.
## Every morning the host deals which spots are out that day. Words and numbers: data/small_games.json.
## A farm with no entry has every spot out. That is what an old save is until its first new morning.

const PATH: String = "res://data/small_games.json"
## Saved and synced inside gem_state, because SAVED_LATER may not grow.
## {"known": {game: day it was learned}, "last": {game: day it was last out}, "open": {visit: day it began},
##  "next": earliest day of the next visit, "from": first day with dealt spots, "day": day dealt, "out": {game: slots}}
const KEY: String = "@small_games"
## Game -> what its XP is counted under in action_counts, before the rarity.
const COUNTED: Dictionary[String, String] = {"dew_trays": "dew_", "knock_stones": "knock_", "puff_boats": "puff_",
	"wash_lines": "wash_", "frost_zippers": "frost_", "core_halves": "core_", "grit_sieve": "grit_",
	"rabbit_crossings": "rabbit_", "mug_trays": "mug_", "lins_display": "display_", "asterisk_says": "asterisk_",
	"say_again_chet": "chet_", "pollen_puffs": "pollen_", "egg_runs": "egg_"}
const RARITIES: Array[String] = ["common", "uncommon", "rare", "legendary"]
## What a vehicle part counts (BuiltWheels) -> the game it is earned with.
const PART_GAMES: Dictionary[String, String] = {"cores": "core_halves", "laundry": "wash_lines"}
const PART_HINTS: Dictionary[String, String] = {
	"cores": "Somebody will visit your farm and show you how to join split drill cores",
	"laundry": "Somebody will visit your farm and show you how to peg loose laundry"}

## Games that the caves have as well, and whose rounds there count for the same skill and parts.
const CAVE_GAMES: Array[String] = ["core_halves", "grit_sieve", "frost_zippers"]

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
## True while the day is dealt, so that every place can be looked at.
static var _dealing: bool = false


static func entry(farm: Node) -> Dictionary:
	var state: Variant = farm.get("gem_state")
	return state.get(KEY, {}) if state is Dictionary else {}


static func _keep(farm: Node, next: Dictionary) -> void:
	farm.gem_state[KEY] = next
	farm.gem_pouch_changed.emit()


static func visit(id: String) -> Dictionary:
	for row: Dictionary in data.visits:
		if row.id == id:
			return row
	return {}


# --- What the rest of the game asks ----------------------------------------------------------

## Whether somebody has shown this farm the game. Always so on a farm with no entry.
static func known(farm: Node, game: String) -> bool:
	var now: Dictionary = entry(farm)
	return now.is_empty() or now.known.has(game)


static func is_open(farm: Node, visit_id: String) -> bool:
	return entry(farm).get("open", {}).has(visit_id)


## Whether this spot is out on `day`. Asked by every small game, through KeptSpots.today().
static func out(farm: Node, game: String, slot: int, day: int) -> bool:
	if _dealing or not COUNTED.has(game):
		return true
	var now: Dictionary = entry(farm)
	if now.is_empty() or day < now.from:
		return true
	return day == now.day and slot in now.out.get(game, [])


static func any_out(farm: Node, game: String) -> bool:
	return range(TodaySpots.GAMES[game][0].COUNT).any(func(slot: int) -> bool: return out(farm, game, slot, GameClock.get_day_index()))


## The spots that are out, to notice that they changed.
static func deal(farm: Node) -> Array:
	var now: Dictionary = entry(farm)
	return [] if now.is_empty() else [now.from, now.day, now.out]


## What "Ways to train" says for a game nobody has shown this farm yet, where the caves have it too.
static func cave_way(source: String) -> String:
	for game: String in CAVE_GAMES:
		if source.begins_with(COUNTED[game]):
			return data.cave_ways[game]
	return ""


## What still has to be done for a vehicle part whose game nobody has shown this farm yet.
static func part_hint(farm: Node, part: String) -> String:
	if PART_GAMES[part] in CAVE_GAMES and QuestEngine.is_done(farm, "the_gate_key"):
		return data.cave_part_hints[part]
	return PART_HINTS[part]


## The source of skill XP is a small game nobody has shown this farm yet.
static func hides_source(farm: Node, source: String) -> bool:
	if entry(farm).is_empty():
		return false
	for game: String in COUNTED:
		if not known(farm, game) and source.begins_with(COUNTED[game]) and source.trim_prefix(COUNTED[game]) in RARITIES:
			return true
	return false


## Who is showing a game today: {id, who, game, slot, learned}, or {}. With two games they go to the
## second once the first has been played, and stay there for the rest of the day.
static func today(farm: Node) -> Dictionary:
	var now: Dictionary = entry(farm)
	if now.is_empty() or now.day != GameClock.get_day_index():
		return {}
	for id: String in now.open:
		var row: Dictionary = visit(id)
		var at: String = ""
		for game: String in row.kinds:
			if now.out.has(game) and (at == "" or now.known.has(at)):
				at = game
		if at != "":
			return {"id": id, "who": row.who, "game": at, "slot": now.out[at][0],
				"learned": row.kinds.all(func(game: String) -> bool: return now.known.has(game))}
	return {}


static func visiting(farm: Node, npc_id: String) -> bool:
	return today(farm).get("who", "") == npc_id


static func line(now: Dictionary) -> String:
	var row: Dictionary = visit(now.id)
	return row.after if now.learned else row.before[now.game]


## Where a spot is today. A cart that stands on a pollen pot for a moment doesn't count.
static func spot(farm: Node, game: String, slot: int, day: int) -> Vector2:
	return PollenPuffs.site(farm, slot, day) if game == "pollen_puffs" else TodaySpots.GAMES[game][0].place(farm, slot, day)


# --- The host: a new farm, an old save, a round played, a new morning ---------------------------

## A new farm knows no game, and its first visitor comes the next morning. "from" lies before the oldest
## gem order on its board, so that no order there asks for a river gem yet (GemOrders.board_for).
static func begin(farm: Node) -> void:
	var day: int = GameClock.get_day_index()
	_keep(farm, {"known": {}, "last": {}, "open": {}, "next": day + 1,
		"from": day - int(GemOrders.data.duration), "day": day, "out": {}})


## When a save is opened. An old one stays as it is for the rest of the day, and dawn() reads what it played.
static func mend(farm: Node) -> void:
	var day: int = GameClock.get_day_index()
	var now: Dictionary = entry(farm)
	if now.is_empty():
		return
	# A date that hasn't come yet is damage, and waiting for it would leave the farm without games.
	now = now.duplicate(true)
	if now.day > day:
		now.day = 0
	now.next = mini(now.next, day + int(data.gap_days))
	now.from = mini(now.from, day + 1)
	for game: String in now.known:
		now.known[game] = mini(now.known[game], day)
	if now != entry(farm):
		_keep(farm, now)
	dawn(farm, day)


static func _played(farm: Node, day: int) -> Dictionary:
	var games: Dictionary = {}
	for game: String in COUNTED:
		var was: bool = _done_today(farm, game, day)
		for who: String in farm.action_counts:
			for rarity: String in RARITIES:
				was = was or farm.action_count(COUNTED[game] + rarity, who) > 0
		if was:
			games[game] = day
	return games


static func _done_today(farm: Node, game: String, day: int) -> bool:
	var book: Dictionary = farm.get(game)
	return book.get("day") == day and book.get("done", {}).values().any(func(slots: Array) -> bool: return not slots.is_empty())


## After anything a player does: a round of a new game teaches it to the whole farm.
static func notice(farm: Node) -> void:
	var now: Dictionary = entry(farm)
	if now.is_empty():
		return
	var day: int = GameClock.get_day_index()
	var fresh: Array = COUNTED.keys().filter(func(game: String) -> bool:
		return not now.known.has(game) and _done_today(farm, game, day))
	if fresh.is_empty():
		return
	now = now.duplicate(true)
	for game: String in fresh:
		now.known[game] = day
	now.next = day + int(data.gap_days)
	_keep(farm, now)


## The first morning of an old save: it knows each game anybody on it played up to last night.
static func dawn(farm: Node, day: int) -> void:
	if entry(farm).is_empty():
		_keep(farm, {"known": _played(farm, day - 1), "last": {}, "open": {}, "next": day, "from": day, "day": day - 1, "out": {}})
	if entry(farm).day >= day:
		return
	var now: Dictionary = entry(farm).duplicate(true)
	# A place written down before the deal was looked for while nothing was out.
	var kept: Dictionary = farm.gem_state.get(KeptSpots.KEY, {})
	if kept.get("day") == day:
		for game: String in COUNTED:
			kept.today.erase(game)
	_dealing = true
	var places: Dictionary = _places(farm, day)
	_dealing = false
	var wanted: Array[String] = _wanted(farm)
	for id: String in now.open.keys():
		if visit(id).kinds.all(func(game: String) -> bool: return now.known.has(game)):
			now.open.erase(id)
	if not now.open.keys().any(func(id: String) -> bool: return _can_show(visit(id), now, places)):
		_invite(farm, now, places, wanted, day)
	now.out = _deal(farm, now, places, wanted, day)
	for game: String in now.out:
		now.last[game] = day
	now.day = day
	_keep(farm, now)


## Game -> {slot: where}, for every spot with room today.
static func _places(farm: Node, day: int) -> Dictionary:
	var all: Dictionary = {}
	for game: String in COUNTED:
		all[game] = {}
		for slot: int in TodaySpots.GAMES[game][0].COUNT:
			var at: Vector2 = spot(farm, game, slot, day)
			if at.is_finite():
				all[game][slot] = at
	return all


static func _can_show(row: Dictionary, now: Dictionary, places: Dictionary) -> bool:
	return row.kinds.any(func(game: String) -> bool: return not now.known.has(game) and not places[game].is_empty())


## A quest keeps this person at their own place for now.
static func _has_to_stay(farm: Node, who: String) -> bool:
	match who:
		"ilse":
			return ElevenHooksQuest.offered(farm)
		"noor":
			return GreenHatsQuest.offered(farm)
		"mungo":
			return farm.quest_state.has(WeighGoatQuest.ID) and not QuestEngine.is_done(farm, WeighGoatQuest.ID)
		"imogen":
			return LakeJobs.offered(farm, UmbraCrescentQuest.ID)
		TryoutCorner.NETTIE:
			return TryoutCorner.page_for(farm) != ""
	return false


## Opens the next visit. One that a player's vehicle needs comes before the others and before its day.
## Somebody a quest keeps at their own place comes only when nobody else can, so that every game gets its turn.
static func _invite(farm: Node, now: Dictionary, places: Dictionary, wanted: Array[String], day: int) -> void:
	if day < now.next:
		return
	for kept_there: bool in [false, true]:
		for early: bool in [true, false]:
			for row: Dictionary in data.visits:
				var due: bool = row.kinds.any(func(game: String) -> bool: return game in wanted) if early else day >= int(row.from_day)
				if due and _has_to_stay(farm, row.who) == kept_there and not now.open.has(row.id) and _can_show(row, now, places):
					now.open[row.id] = day
					return


## Games that earn a part of a vehicle somebody here can build now.
static func _wanted(farm: Node) -> Array[String]:
	var games: Array[String] = []
	for who: String in farm.players_present():
		for kind: String in BuiltWheels.RIDES:
			if FirstWheels.owns(farm.rides, who, kind) or not BuiltWheels.unlocked(farm, who, kind):
				continue
			for part: Dictionary in BuiltWheels.RIDES[kind].parts:
				var game: String = PART_GAMES.get(part.source, "")
				if game != "" and game not in games and BuiltWheels.count(farm, who, part.source) < part.count:
					games.append(game)
	return games


## Spots that are out whenever there is one: a heap on the river bank, because orders ask for river gems
## and the farm has no others, and stands with a mug puzzle the farm still needs for its set.
static func _sure(farm: Node, now: Dictionary, places: Dictionary, roll: int, day: int) -> Dictionary:
	var sure: Dictionary = {}
	if now.known.has("grit_sieve"):
		var river: Array = places.grit_sieve.keys().filter(func(slot: int) -> bool: return GritSieve.by_river(places.grit_sieve[slot]))
		if not river.is_empty():
			sure.grit_sieve = [river[ZoneDepth.draw(roll, 200, river.size())]]
	if now.known.has("mug_trays") and not FinishedSets.is_done(farm, "mugs"):
		var missing: Array[String] = FinishedSets.missing_mugs(farm)
		var stands: Array = []
		for slot: int in places.mug_trays:
			var puzzle: String = MugCall.deal(farm.world_seed, day, slot).get("id", "")
			if puzzle in missing and stands.size() < int(data.set_spots):
				missing.erase(puzzle)
				stands.append(slot)
		if not stands.is_empty():
			sure.mug_trays = stands
	return sure


## One spot of each game that is being shown: the nearest to the dome with room for the visitor. Then the
## sure ones. The rest go around the games the farm knows, the ones that were out longest ago first.
static func _deal(farm: Node, now: Dictionary, places: Dictionary, wanted: Array[String], day: int) -> Dictionary:
	var spots: Dictionary = {}
	var left: int = int(data.spots_per_day)
	var door: Vector2 = farm.dome_door_spot()
	for id: String in now.open:
		for game: String in visit(id).kinds:
			if now.known.has(game) or places[game].is_empty():
				continue
			var slots: Array = places[game].keys()
			slots.sort_custom(func(a: int, b: int) -> bool:
				return door.distance_squared_to(places[game][a]) < door.distance_squared_to(places[game][b]))
			var roomy: Array = slots.filter(func(slot: int) -> bool: return GameVisitor.spot_by(farm, places[game][slot], day).is_finite())
			spots[game] = [slots[0] if roomy.is_empty() else roomy[0]]
			left -= 1
	var roll: int = ZoneDepth.stream(farm.world_seed, "small_games", 0, day)
	var sure: Dictionary = _sure(farm, now, places, roll, day)
	for game: String in sure:
		spots[game] = sure[game]
		left -= sure[game].size()
	var turns: Array = []
	for i: int in COUNTED.size():
		var game: String = COUNTED.keys()[i]
		if now.known.has(game) and not places[game].is_empty():
			turns.append([0 if game in wanted else 1, now.last.get(game, 0), ZoneDepth.draw(roll, i, 1000), i, game])
	turns.sort()
	for pass_no: int in int(data.most_of_one):
		for turn: Array in turns:
			var game: String = turn[4]
			var had: Array = spots.get(game, [])
			var slots: Array = places[game].keys().filter(func(slot: int) -> bool: return slot not in had)
			if left <= 0 or had.size() > pass_no or slots.is_empty():
				continue
			spots[game] = had + [slots[ZoneDepth.draw(roll, 100 + int(turn[3]) + pass_no * COUNTED.size(), slots.size())]]
			left -= 1
	return spots


# --- Saves ------------------------------------------------------------------------------------

## A saved entry without what this version can't use, or {} when nothing in it says which games are
## known. Then the farm is read again like an old save, so a damaged entry never stops one.
static func mended(saved: Variant) -> Dictionary:
	if not saved is Dictionary or not saved.get("known") is Dictionary:
		return {}
	var is_game := func(id: Variant) -> bool: return id is String and COUNTED.has(id)
	var is_visit := func(id: Variant) -> bool: return id is String and not visit(id).is_empty()
	var spots: Dictionary = {}
	var was: Variant = saved.get("out")
	for game: Variant in was if was is Dictionary else {}:
		if is_game.call(game) and was[game] is Array:
			var slots: Array = range(TodaySpots.GAMES[game][0].COUNT).filter(func(slot: int) -> bool: return slot in was[game])
			if not slots.is_empty():
				spots[game] = slots
	# Without a day that can be right, the spots are dealt again as on a new morning.
	var dated: bool = saved.get("day") is int and saved.day >= 0 and saved.day <= BurrowCase.MAX_DAY and was is Dictionary
	return {"known": _days(saved.known, is_game), "last": _days(saved.get("last"), is_game),
		"open": _days(saved.get("open"), is_visit), "next": saved.next if saved.get("next") is int else 0,
		"from": saved.from if saved.get("from") is int else 0, "day": saved.day if dated else 0, "out": spots}


static func _days(saved: Variant, fits: Callable) -> Dictionary:
	var rows: Dictionary = {}
	for id: Variant in saved if saved is Dictionary else {}:
		if fits.call(id) and saved[id] is int:
			rows[id] = saved[id]
	return rows
