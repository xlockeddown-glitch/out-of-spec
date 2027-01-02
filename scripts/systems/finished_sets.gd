class_name FinishedSets
extends RefCounted
## Slice 1182: the farm's five sets of little things. Halfway there is a phone message. A finished
## one gets a piece on the sets shelf in the dome, and one evening with three visitors.
## The counts are the whole farm's: what any player found counts once. The host looks each morning.
## Words and numbers: data/finished_sets.json.

## Saved and synced inside gem_state, because SAVED_LATER may not grow.
const KEY: String = "@sets"
const IDS: Array[String] = ["drift", "mugs", "stars", "fish", "gems"]
## What a solved mug puzzle is counted under in a player's action_counts.
const MUG_COUNT: String = "mug_case_"
const HALF: int = 1
const DONE: int = 2
## A finished set's party day: none (an old save's set), or not settled yet.
const QUIET: int = -1
const WAITING: int = -2

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/finished_sets.json"))


# --- Counting -------------------------------------------------------------------------------

## Set item -> the players who have it, for everything there is in the set. Fish also name their spot.
static func _items(farm: Node, id: String) -> Dictionary:
	var out: Dictionary = {}
	match id:
		"drift":
			for place: String in DataManager.get_raw(DriftFinds.TABLE).places:
				for kind: String in DriftFinds.kinds(place):
					out[kind] = _counted(farm, DriftFinds.SOURCE + kind)
		"mugs":
			for row: Dictionary in DataManager.get_records(&"mug_cases"):
				if row.rarity == data.mug_leave_out:
					continue  # one turns up every eight days or so; waiting for all four of them takes about two months
				out[row.id] = _counted(farm, MUG_COUNT + row.id)
		"stars":
			for row: Dictionary in StarPictures.pictures():
				out[row.id] = _holders(farm.star_finds, row.id)
		"gems":
			for gem: String in Gems.data().gems:
				if farm.gem_case.has(gem):
					var by: String = farm.gem_case[gem].get("by", "")
					out[gem] = [by] if by != "" else [""]
				else:
					out[gem] = []
	return out


## Mug puzzles of the set that nobody here has solved yet.
static func missing_mugs(farm: Node) -> Array[String]:
	var items: Dictionary = _items(farm, "mugs")
	var out: Array[String] = []
	out.assign(items.keys().filter(func(puzzle: String) -> bool: return items[puzzle].is_empty()))
	return out


static func _counted(farm: Node, source: String) -> Array:
	return farm.action_counts.keys().filter(func(who: String) -> bool: return farm.action_counts[who].has(source))


## Host: this player solved this mug puzzle.
static func solved_mug(farm: Node, who: String, puzzle: String) -> void:
	var done: Dictionary = farm.action_counts.get_or_add(who, {}).get_or_add(MUG_COUNT + puzzle, {"count": 0, "xp": 0})
	done.count += 1


static func _holders(books: Dictionary, id: String) -> Array:
	return books.keys().filter(func(who: String) -> bool: return id in books[who])


## {have, all, by, spot}: how far the farm is with a set, and who found something for it.
## Outpost finds also say `where` to look next.
static func count(farm: Node, id: String) -> Dictionary:
	if id == "fish":
		return _fish(farm)
	var items: Dictionary = _items(farm, id)
	var row: Dictionary = _sum(items)
	if id == "drift":
		row.where = _where(farm, items)
	return row


## The outpost the farm knows where the most kinds are missing, in the words of its Notebook page.
static func _where(farm: Node, items: Dictionary) -> String:
	var best: String = ""
	var most: int = 0
	for place: String in DataManager.get_raw(DriftFinds.TABLE).places:
		var missing: int = DriftFinds.kinds(place).filter(func(kind: String) -> bool: return items[kind].is_empty()).size()
		if missing > most and _knows(farm, place):
			best = place
			most = missing
	return data.sets.drift.elsewhere if best == "" else DriftFinds.word("book_hint", best)


## Somebody has been to this outpost. The long trips keep no such note, so a find from there counts as well.
static func _knows(farm: Node, place: String) -> bool:
	return farm.has_reached(place) or DriftFinds.kinds(place).any(func(kind: String) -> bool:
		return not _counted(farm, DriftFinds.SOURCE + kind).is_empty() and _only_there(kind, place))


static func _only_there(kind: String, place: String) -> bool:
	var places: Dictionary = DataManager.get_raw(DriftFinds.TABLE).places
	return places.keys().all(func(other: String) -> bool: return other == place or kind not in DriftFinds.kinds(other))


## The shelf doesn't name the outposts to a farm that has never been to one.
static func _shown(farm: Node, id: String, row: Dictionary) -> bool:
	return id != "drift" or row.have > 0 or DataManager.get_raw(DriftFinds.TABLE).places.keys().any(func(place: String) -> bool: return farm.has_reached(place))


## Somebody solved mug puzzles before the farm wrote down which ones. Those can't count for the set.
static func _older_mugs(farm: Node) -> bool:
	for who: String in farm.action_counts:
		var solved: int = 0
		for source: String in farm.action_counts[who]:
			if source.begins_with(MUG_COUNT):
				solved -= int(farm.action_counts[who][source].count)
			elif source.begins_with("mug_"):
				solved += int(farm.action_counts[who][source].count)
		if solved > 0:
			return true
	return false


static func _sum(items: Dictionary, spot: String = "") -> Dictionary:
	var have: int = 0
	var by: Array[String] = []
	for item: String in items:
		have += 1 if not items[item].is_empty() else 0
		for who: String in items[item]:
			if who != "" and who not in by:
				by.append(who)
	by.sort()
	return {"have": have, "all": items.size(), "by": by, "spot": spot}


## The fish of one place are a set. This is the place where the farm is closest to all of them, among
## the tank and the places where it has caught a fish that lives nowhere else. Small fry don't count:
## the Notebook keeps those a secret until one is caught.
static func _fish(farm: Node) -> Dictionary:
	var best: Dictionary = {}
	for spot: Dictionary in DataManager.get_records(&"fish", "spots"):
		var items: Dictionary = {}
		var known: bool = false
		for fish: Dictionary in DataManager.get_records(&"fish", "species"):
			if spot.id in fish.spots and fish.get("page") != "fry":
				items[fish.id] = _holders(farm.fish_log, fish.id)
				known = known or fish.spots.size() == 1 and not items[fish.id].is_empty()
		if items.size() < int(data.fish_kinds):
			continue
		var row: Dictionary = _sum(items, spot.id)
		if best.is_empty() or known and _share(row) > _share(best):
			best = row
	return best


static func _share(row: Dictionary) -> float:
	return float(row.have) / maxi(row.all, 1)


static func is_done(farm: Node, id: String) -> bool:
	return farm.finished_sets.get(id, {}).get("stage", 0) == DONE


static func left(farm: Node, id: String) -> int:
	var row: Dictionary = count(farm, id)
	return row.all - row.have


## Sets this close to done, for WHAT NOW?: [id, how far], the closest first.
static func nearly(farm: Node) -> Array:
	var out: Array = []
	for id: String in IDS:
		# The mug stands take turns with the other small games. On a day without one there is nowhere to send anybody.
		if is_done(farm, id) or id == "mugs" and not ShownFirst.any_out(farm, "mug_trays"):
			continue
		var row: Dictionary = count(farm, id)
		var missing: int = row.all - row.have
		if missing > 0 and missing <= int(data.near):
			out.append([id, missing, row])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	return out


# --- The morning ----------------------------------------------------------------------------

static func _put(farm: Node, id: String, entry: Dictionary) -> void:
	var sets: Dictionary = farm.finished_sets
	sets[id] = entry
	farm.finished_sets = sets


## A farm that has found anything keeps its list, even an empty one. Without one it counts as an old save.
static func _keep(farm: Node) -> void:
	if IDS.any(func(id: String) -> bool: return count(farm, id).have > 0):
		farm.finished_sets = farm.finished_sets


## Host, each morning: what was finished or half done by yesterday, and whose evening is today.
static func dawn(farm: Node, day: int) -> void:
	_keep(farm)
	var before: int = farm.finished_sets.hash()
	var news: Dictionary[String, String] = {}
	for id: String in IDS:
		if is_done(farm, id):
			continue
		var row: Dictionary = count(farm, id)
		if row.all > 0 and row.have >= row.all:
			_put(farm, id, _entry(row, day, WAITING))
			news[id] = _say(id, "done", row)
		elif row.have > 0 and row.have * 2 >= row.all and not farm.finished_sets.has(id):
			_put(farm, id, {"stage": HALF})
			farm.post_phone(data.from + _say(id, "half", row))
	var tonight: String = ""
	if not Weather.storm_on(farm.world_seed, day):
		tonight = _next_waiting(farm)
		if tonight != "":
			farm.finished_sets[tonight].party = day
	for id: String in news:
		farm.post_phone(data.from + news[id] + _visit(id, "visit" if id == tonight else "visit_later" if tonight == "" and id == _next_waiting(farm) else ""))
	if tonight != "" and not news.has(tonight):
		farm.post_phone(data.from + _visit(tonight, "visit_now").strip_edges())
	if farm.finished_sets.hash() != before:
		farm.gem_pouch_changed.emit()


## The one that has waited longest comes first.
static func _next_waiting(farm: Node) -> String:
	var best: String = ""
	for id: String in IDS:
		if is_done(farm, id) and farm.finished_sets[id].party == WAITING \
				and (best == "" or farm.finished_sets[id].day < farm.finished_sets[best].day):
			best = id
	return best


static func _entry(row: Dictionary, day: int, party: int) -> Dictionary:
	return {"stage": DONE, "day": day, "all": row.all, "by": row.by.duplicate(), "spot": row.spot, "party": party}


## A save from before this slice keeps what its players had done, with no messages and no visits.
## One with less than half of everything stays as it was until the next morning.
static func settle_old(farm: Node) -> void:
	for id: String in IDS:
		var row: Dictionary = count(farm, id)
		if row.all > 0 and row.have >= row.all:
			_put(farm, id, _entry(row, GameClock.get_day_index(), QUIET))
		elif row.have > 0 and row.have * 2 >= row.all:
			_put(farm, id, {"stage": HALF})


static func state_problem(state: Variant) -> String:
	if not state is Dictionary:
		return "is not a list of sets."
	for id: Variant in state:
		var row: Variant = state[id]
		if id not in IDS or not row is Dictionary or not _whole(row.get("stage")) or int(row.stage) not in [HALF, DONE]:
			return "has a damaged set."
		if int(row.stage) == DONE and (not _whole(row.get("day")) or not _whole(row.get("all")) or not _whole(row.get("party")) \
				or row.party < WAITING or not row.get("spot") is String or not row.get("by") is Array \
				or not row.by.all(func(who: Variant) -> bool: return who is String)):
			return "has a damaged finished set."
	return ""


static func _whole(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and value == floorf(value)


## Numbers come back from a save as decimals.
static func settle(state: Dictionary) -> void:
	for id: String in state:
		for key: String in ["stage", "day", "all", "party"]:
			if state[id].has(key):
				state[id][key] = int(state[id][key])


# --- The evening ----------------------------------------------------------------------------

## The set the visitors come for on `day`, or "".
static func party_on(farm: Node, day: int) -> String:
	for id: String in farm.finished_sets:
		if farm.finished_sets[id].get("party", QUIET) == day:
			return id
	return ""


static func party_now(farm: Node) -> String:
	var hour: float = GameClock.get_hour()
	return party_on(farm, GameClock.get_day_index()) if hour >= float(data.party_from_hour) and hour < float(data.party_to_hour) else ""


# --- Words ----------------------------------------------------------------------------------

static func _say(id: String, key: String, row: Dictionary) -> String:
	return str(data.sets[id][key]).format({"have": SP811.integer(row.have), "all": SP811.integer(row.all),
		"left": SP811.integer(row.all - row.have), "spot": data.places.get(row.spot, ""), "where": row.get("where", "")})


static func _visit(id: String, key: String) -> String:
	return "" if key == "" else " " + str(data[key]).format({"it": data.sets[id].it,
		"from": _evening(data.party_from_hour), "to": _evening(data.party_to_hour)})


static func _evening(hour: float) -> String:
	return "%d PM" % (int(hour) - 12)


## "You and Sam", with the player who reads it first.
static func names(farm: Node, by: Array) -> String:
	var out: PackedStringArray = []
	for who: String in by:
		if who == farm.local_player_id:
			out.insert(0, "You")
		else:
			out.append(CoopUI.player_name(who, farm))
	return _list(out)


## What the shelf says: the finished sets, the others with their counts, and where to look for the
## one that is closest to done.
static func shelf_text(farm: Node) -> String:
	var ready: Array[String] = []
	var by: Array[String] = []
	var open: Array[String] = []
	var best: String = ""
	var best_row: Dictionary = {}
	for id: String in IDS:
		if is_done(farm, id):
			var kept: Dictionary = farm.finished_sets[id]
			ready.append(_say(id, "name", {"have": kept.all, "all": kept.all, "spot": kept.spot}))
			for who: String in kept.by:
				if who not in by:
					by.append(who)
			continue
		var row: Dictionary = count(farm, id)
		if not _shown(farm, id, row):
			continue
		open.append(str(data.shelf_count).format({"name": _say(id, "name", row), "have": SP811.integer(row.have), "all": SP811.integer(row.all)}))
		if best == "" or _share(row) > _share(best_row):
			best = id
			best_row = row
	var lines: PackedStringArray = [data.shelf_none if ready.is_empty() else str(data.shelf_done).format({"list": _list(ready)})]
	if not by.is_empty() and by != ([farm.local_player_id] as Array[String]):
		lines[0] += str(data.shelf_by_one if by.size() == 1 else data.shelf_by).format({"names": names(farm, by)})
	if best != "":
		lines.append(str(data.shelf_left).format({"list": _list(open)}))
		lines.append(_say(best, "how_before" if best == "mugs" and not ShownFirst.known(farm, "mug_trays") else "how", best_row))
		if best == "fish" and best_row.by.any(func(who: String) -> bool: return who != farm.local_player_id):
			lines[-1] += " " + str(data.fish_others)
	if not is_done(farm, "mugs") and _older_mugs(farm):
		lines.append(data.mugs_before)
	return "\n".join(lines)


static func _list(out: PackedStringArray) -> String:
	return out[0] if out.size() == 1 else ", ".join(out.slice(0, -1)) + " and " + out[-1]


## Where to look for the rest, for WHAT NOW?
static func why(row: Array) -> String:
	return _say(row[0], "why", row[2])


## "Find two more star pictures", for WHAT NOW?
static func goal(row: Array) -> String:
	return _say(row[0], "one" if row[1] == 1 else "more", row[2])
