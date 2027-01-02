class_name DriftFinds
extends RefCounted
## Small finds around an outpost, new ones every day: dusty lumps that float at the belt, ice bubbles on the ground at
## Frostline, top hats at Hullabaloo, parcels on Phobos and dust bunnies on Deimos ("lump" here means any of them). Pure rules: GameState keeps which ones
## somebody has grabbed today (`belt_finds_taken`: { "day", "ids" }, one set for all players) and decides, and each
## screen shows them (DriftField, IceBubbleField). What is in each comes from the farm's seed and the day, so the host and
## a guest deal the same. The places, the kinds, the words and the numbers are in data/drift_finds.json.

const TABLE: StringName = &"drift_finds"
## One XP source per kind, so that a player's own counts say which kinds they have found.
const SOURCE: String = "drift_"
## No place ever has more lumps in a day. Saves are checked against this and not against `per_day`, which is tuning.
const MOST_A_DAY: int = 40


## A place's own words, or what every place without them says.
static func word(key: String, place: String = Shuttle.BELT) -> String:
	if has_place(place):
		var own: Dictionary = DataManager.get_value(TABLE, "places/" + place).get("words", {})
		if own.has(key):
			return own[key]
	return DataManager.get_value(TABLE, "words/" + key)


static func spec(kind: String) -> Dictionary:
	return DataManager.get_value(TABLE, "kinds/" + kind)


static func has_place(place: String) -> bool:
	return DataManager.get_value(TABLE, "places").has(place)


static func kinds(place: String) -> Array:
	return DataManager.get_value(TABLE, "places/%s/kinds" % place)


static func per_day(place: String) -> int:
	return int(DataManager.get_value(TABLE, "places/%s/per_day" % place))


static func find_id(place: String, index: int) -> String:
	return "%s:%d" % [place, index]


## The day's lumps, as the kind under the dust of each.
static func deal(world_seed: int, place: String, day: int) -> Array[String]:
	var roll := ZoneDepth.stream(world_seed, "drift_" + place, 0, day)
	var most := int(DataManager.get_value(TABLE, "places/%s/same_a_day" % place))
	var out: Array[String] = []
	for i: int in per_day(place):
		var bag: Array[String] = []
		for kind: String in kinds(place):
			if out.count(kind) < most:
				for copy: int in int(spec(kind).deal):
					bag.append(kind)
		out.append(bag[ZoneDepth.draw(roll, i, bag.size())])
	return out


## Where the day's lumps float, one for each: spots on the ground inside `reach`, `apart` from each other, where
## `is_free` (a Vector2) says that there is room.
static func spots(world_seed: int, place: String, day: int, reach: float, apart: float, is_free: Callable) -> Array[Vector2]:
	var roll := ZoneDepth.stream(world_seed, "drift_spots_" + place, 0, day)
	var out: Array[Vector2] = []
	var near := apart
	var tries: int = 0
	while out.size() < per_day(place) and tries < 4000:
		var at := Vector2(ZoneDepth.draw(roll, tries * 2, 2001) - 1000, ZoneDepth.draw(roll, tries * 2 + 1, 2001) - 1000) * reach / 1000.0
		tries += 1
		if tries % 400 == 0:
			near *= 0.7
		if is_free.call(at) and not out.any(func(other: Vector2) -> bool: return other.distance_to(at) < near):
			out.append(at)
	return out


## Host: `who` grabs lump `id` of day `day`. "" when it is theirs, or else why not.
static func take(farm: Node, id: String, day: int, who: String) -> String:
	var today: int = GameClock.get_day_index()
	var place: String = id.get_slice(":", 0)
	if CaveFinds.has_place(place):
		return CaveFinds.take(farm, id, day, who)
	if FarmCommands.guest or day != today:
		return word("moved", place)
	if not has_place(place) or not id in _ids(place):
		return word("moved", place)
	if farm.place_of(who) != place or farm.depth_of(who) != 0 or not farm.shuttle_trips.has(who):
		return word("closer", place)
	if id in PhobosDepth.taken_today(farm.belt_finds_taken, today):
		return word("gone", place)
	var kind: String = deal(farm.world_seed, place, today)[_ids(place).find(id)]
	var good: String = spec(kind).good
	var full := TradeRules.room_problem(farm, good, 1)
	if full != "":
		return full
	farm.belt_finds_taken = PhobosDepth.with_taken(farm.belt_finds_taken, today, id)
	TradeRules._add(farm, good, 1, who)
	TradeRules._announce(farm, good)
	farm._award_xp(SOURCE + kind, who)
	farm.belt_finds_changed.emit()
	return ""


## Which of the place's kinds `who` has found, ever.
static func found(farm: Node, place: String, who: String) -> Array[String]:
	var counts: Dictionary = farm.action_counts.get(who, {})
	var out: Array[String] = []
	out.assign(kinds(place).filter(func(kind: String) -> bool: return counts.has(SOURCE + kind)))
	return out


static func left(farm: Node, place: String) -> int:
	return per_day(place) - PhobosDepth.taken_today(farm.belt_finds_taken, GameClock.get_day_index()).filter(
			func(id: String) -> bool: return id in _ids(place)).size()


## What the rack says to `who`: how many kinds they have, and what is still to be grabbed today.
static func rack_text(farm: Node, place: String, who: String) -> String:
	var have := found(farm, place, who).size()
	var most := kinds(place).size()
	var key: String = "rack_none" if have == 0 else ("rack_all" if have == most else "rack_some")
	var more := left(farm, place)
	var rest: String = "left_none" if more == 0 else ("left_one" if more == 1 else "left_some")
	return "%s %s" % [word(key, place).format({"found": have, "all": most}), word(rest, place).format({"left": more})]


## What is said about a lump of `kind`; `is_new` when whoever grabbed it had none like it.
static func line(kind: String, is_new: bool, place: String = Shuttle.BELT) -> String:
	var out: String = "%s %s" % [spec(kind).line, word("got", place).format({"good": TradeRules.good_name(spec(kind).good)})]
	return "%s %s" % [out, word("new", place)] if is_new else out


## Every lump there can be, whatever `per_day` is now, so a save from a day with more of them still loads: what a saved `belt_finds_taken` may hold beside the claims' samples. The caves' finds (CaveFinds) are in the same book.
static func all_ids() -> Array[String]:
	var out: Array[String] = []
	for place: String in DataManager.get_value(TABLE, "places"):
		out.append_array(_ids(place, MOST_A_DAY))
	out.append_array(CaveFinds.all_ids())
	return out


static func _ids(place: String, many: int = per_day(place)) -> Array[String]:
	var out: Array[String] = []
	for i: int in many:
		out.append(find_id(place, i))
	return out
