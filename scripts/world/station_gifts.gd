class_name StationGifts
extends RefCounted
## Gifts to the station: things the farm pays for and gives away, each at a fixed place on one of
## the plazas, with the farm's name on a brass plate. Rules and data only (data/station_gifts.json).
## GameState keeps who gave what and when. A gift is a scaffold for the rest of that day and stands
## from the next morning on. It earns nothing, does nothing for the farm and is never taken back.

const TABLE: StringName = &"station_gifts"
const CLOCK: String = "market_clock"
## Who the lines of the coffee truck's hatch are filed under.
const POSY: String = "posy"
## People speak of a new gift for this many days, then on about one day in SOME_DAYS [PLACEHOLDER].
const NEW_DAYS: int = 3
const SOME_DAYS: int = 6


## Every gift in the order of the list.
static func ids() -> Array[String]:
	var out: Array[String] = []
	for id: StringName in DataManager.get_ids(TABLE, "gifts"):
		out.append(String(id))
	return out


static func row(id: String) -> Dictionary:
	return DataManager.get_record(TABLE, StringName(id), "gifts")


static func price(id: String) -> int:
	return maxi(int(row(id).get("price", 0)), 0)


static func title(id: String) -> String:
	return str(row(id).get("name", id))


static func word(key: String) -> String:
	return str(DataManager.get_value(TABLE, "words/" + key, ""))


## The name of the plaza it goes to: "Station Square".
static func place(id: String) -> String:
	for plaza: Dictionary in StationLayout.plazas():
		if plaza["id"] == row(id).get("plaza"):
			return str(plaza["name"])
	return ""


## Its parts as { "kind", "at" (x, z), "size" (wide, deep), "height", "yaw" }, meters and radians.
static func parts(id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for part: Dictionary in row(id).get("parts", []):
		out.append({ "kind": str(part["kind"]), "at": StationLayout.point(part["at"]), "size": StationLayout.point(part["size"]),
			"height": float(part["height"]), "yaw": deg_to_rad(float(part["turn"])) })
	return out


## The ground a part takes. Parts stand square to the map (test_station_gifts.gd).
static func footprint(part: Dictionary) -> Rect2:
	var size: Vector2 = part["size"]
	var turned: Vector2 = Vector2(size.y, size.x) if absf(sin(part["yaw"])) > 0.5 else size
	return Rect2((part["at"] as Vector2) - turned * 0.5, turned)


## Why the farm can't give `id`, or "".
static func give_problem(id: String, given: Dictionary, credits: int) -> String:
	if row(id).is_empty():
		return word("none")
	if given.has(id):
		return word("given")
	if credits < price(id):
		return word("short") % [SP811.integer(price(id)), SP811.integer(credits)]
	return ""


## Whether it is finished on `day`: from the morning after it was paid for.
static func is_up(given: Dictionary, id: String, day: int) -> bool:
	return given.has(id) and day > int(given[id]["day"])


## Why `raw` can't be a save's gifts, or "".
static func saved_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "is not a dictionary."
	for id: Variant in raw:
		var kept: Variant = raw[id]
		if not id is String or not kept is Dictionary or not (kept as Dictionary).get("by") is String \
				or not (kept as Dictionary).get("day") is int or not (kept as Dictionary).get("farm", "") is String:
			return "has an entry that is not a gift."
	return ""


## A save's gifts with only the ones this game knows.
static func clean(raw: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for id: String in raw:
		if not row(id).is_empty():
			var kept: Dictionary = raw[id]
			out[id] = { "by": str(kept["by"]), "day": maxi(int(kept["day"]), 0), "farm": Loadout.clean_name(kept.get("farm", "")) }
	return out


## "Given by Second Sunrise, day 62." on the plate.
static func plate_text(given: Dictionary, id: String) -> String:
	return word("plate") % [farm_name(given, id), SP811.integer(int(given[id]["day"]))]


static func farm_name(given: Dictionary, id: String) -> String:
	var kept: String = str(given.get(id, {}).get("farm", ""))
	return kept if kept != "" else word("nameless")


## What pressing it says on `day`.
static func press_text(given: Dictionary, id: String, day: int) -> String:
	if not is_up(given, id, day):
		return word("scaffold") % title(id)
	var said: String = str(row(id)["press"])
	if id == CLOCK:
		said = said % GameClock.format_now().get_slice("  ", 1)
	return "%s %s" % [said, plate_text(given, id)]


## The mornings' lines for the phone: one for each gift finished today.
static func morning_lines(given: Dictionary, day: int) -> Array[String]:
	var out: Array[String] = []
	for id: String in ids():
		if given.has(id) and int(given[id]["day"]) == day - 1:
			out.append(word("morning") % [title(id), place(id)])
	return out


## What `who` (a character's id, or POSY) says about a gift on `day` instead of their small talk,
## or "". The newest gift goes first while it is new. The same for everybody on the farm.
static func said_by(who: String, given: Dictionary, day: int, world_seed: int) -> String:
	var newest: String = ""
	var all: Array[String] = []
	for id: String in ids():
		var lines: Array = row(id)["people"].get(who, [])
		if lines.is_empty() or not is_up(given, id, day):
			continue
		all.append_array(lines)
		if day <= int(given[id]["day"]) + NEW_DAYS and (newest == "" or int(given[id]["day"]) > int(given[newest]["day"])):
			newest = id
	if newest != "":
		var about: Array = row(newest)["people"][who]
		return about[(day - int(given[newest]["day"]) - 1) % about.size()]
	if all.is_empty() or posmod(hash([world_seed, day, who, "gifts"]), SOME_DAYS) != 0:
		return ""
	return all[posmod(hash([world_seed, day, who]), all.size())]
