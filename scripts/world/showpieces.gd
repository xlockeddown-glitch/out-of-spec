class_name Showpieces
extends RefCounted
## Kestrel's Long List: big things for the yard that money alone buys. Rules and data only
## (data/showpieces.json). GameState keeps who bought what and when, and each piece stands on
## the farm as one of its structures, so build mode puts it up, moves it and takes it in.
##
## There is one of each. Taking it in costs nothing: it goes back to the shed. A showpiece
## earns nothing, wears nothing and pays no Building XP.

const TABLE: StringName = &"showpieces"
const FAMILY: String = "showpiece"
const SIGN: String = "farm_sign"
const STACK: String = "tall_stack"
const CLOCK: String = "moon_clock"

static var _specs: Dictionary = {}


## Every piece in the order of the list.
static func ids() -> Array[String]:
	var out: Array[String] = []
	for id: StringName in DataManager.get_ids(TABLE, "pieces"):
		out.append(String(id))
	return out


static func has_kind(id: String) -> bool:
	return not row(id).is_empty()


static func row(id: String) -> Dictionary:
	return DataManager.get_record(TABLE, StringName(id), "pieces")


static func price(id: String) -> int:
	return maxi(int(row(id).get("price", 0)), 0)


static func title(id: String) -> String:
	return str(row(id).get("name", id))


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, "seller/" + key, ""))


## The piece as Structures wants one: no cost and no level, since it is paid for already.
static func spec(id: String) -> Dictionary:
	if _specs.has(id):
		return _specs[id]
	var from: Dictionary = row(id)
	if from.is_empty():
		return {}
	_specs[id] = { "id": id, "name": from["name"], "wide": int(from["wide"]), "deep": int(from["deep"]), "cost": {}, "level": 1,
		"family": FAMILY, "xp": 0, "repair": 0, "weathers": false, "blocks": true, "height": float(from["height"]) }
	return _specs[id]


## Where `id` stands on the farm (Structures.NO_ORIGIN in the shed or not bought).
static func standing_at(id: String, structures: Dictionary, skip: Vector2i = Structures.NO_ORIGIN) -> Vector2i:
	for origin: Variant in structures:
		if origin is Vector2i and origin != skip and structures[origin] is Dictionary and str(structures[origin].get("kind", "")) == id:
			return origin
	return Structures.NO_ORIGIN


## The bought ones that stand nowhere, in the list's order.
static func in_the_shed(owned: Dictionary, structures: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id: String in ids():
		if owned.has(id) and standing_at(id, structures) == Structures.NO_ORIGIN:
			out.append(id)
	return out


## Why `id` can't be bought, or "".
static func buy_problem(id: String, owned: Dictionary, credits: int) -> String:
	if not has_kind(id):
		return line("none")
	if owned.has(id):
		return line("owned")
	if credits < price(id):
		return line("short") % [SP811.integer(price(id)), SP811.integer(credits)]
	return ""


## Why `id` can't be put up, whatever the ground is like, or "". `skip` is the one being moved.
static func place_problem(id: String, owned: Dictionary, structures: Dictionary, skip: Vector2i = Structures.NO_ORIGIN) -> String:
	if not owned.has(id):
		return line("not_owned")
	return line("standing") if standing_at(id, structures, skip) != Structures.NO_ORIGIN else ""


## Why `raw` can't be a save's showpieces, or "".
static func saved_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "is not a dictionary."
	for id: Variant in raw:
		var kept: Variant = raw[id]
		if not id is String or not kept is Dictionary or not (kept as Dictionary).get("by") is String \
				or not (kept as Dictionary).get("day") is int or not (kept as Dictionary).get("text", "") is String:
			return "has an entry that is not a showpiece."
	return ""


## A save's showpieces with only the ones this game knows, and one for each that stands on the
## farm: what is there was paid for.
static func clean(raw: Dictionary, structures: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for id: String in raw:
		if has_kind(id):
			var kept: Dictionary = raw[id]
			out[id] = { "by": str(kept["by"]), "day": maxi(int(kept["day"]), 0) }
			var text: String = Loadout.clean_name(kept.get("text", ""))
			if text != "":
				out[id]["text"] = text
	for id: String in ids():
		if not out.has(id) and standing_at(id, structures) != Structures.NO_ORIGIN:
			out[id] = { "by": "", "day": 0 }
	return out


## "Bought by Ryan on day 62." for the list and the plate, or "" when nobody knows.
static func bought_text(farm: Node, id: String) -> String:
	var kept: Dictionary = farm.showpieces.get(id, {})
	if str(kept.get("by", "")) == "":
		return ""
	var who: String = farm.performer_name(kept["by"])
	return "Bought by %s on day %s." % ["you" if who == farm.LEGACY_LOCAL_PERFORMER else who, SP811.integer(int(kept["day"]))]


## What pressing it says.
static func press_text(farm: Node, id: String) -> String:
	var said: String = str(row(id).get("press", ""))
	match id:
		SIGN:
			said = said % sign_text(farm)
		STACK:
			said = _stack_text(said, FarmFuel.ambient_temp_c(GameClock.get_hour()))
		CLOCK:
			said = "%s %s %s" % [said, Shuttle.short_line(Shuttle.PHOBOS, GameClock.elapsed_days), Shuttle.short_line(Shuttle.DEIMOS, GameClock.elapsed_days)]
	# Who bought it is in the shop's list too, so it is here only when it fits.
	var whole: String = PlayerText.clean((said + " " + bought_text(farm, id)).strip_edges())
	return whole if whole.length() <= GameState.CARD_MAX else PlayerText.clean(said)


## The name on the farm sign.
static func sign_text(farm: Node) -> String:
	var kept: String = str(farm.showpieces.get(SIGN, {}).get("text", ""))
	return kept if kept != "" else "OUR FARM"  # [PLACEHOLDER]


## How much taller (+) or shorter (-) the stack is at `temp_c` than at 20 degrees Celsius, mm.
static func stack_growth_mm(temp_c: float) -> float:
	var from: Dictionary = row(STACK)
	return float(from["length_m"]) * 1000.0 * float(from["expansion_per_c"]) * (temp_c - float(from["reference_c"]))


static func _stack_text(said: String, temp_c: float) -> String:
	var from: Dictionary = row(STACK)
	var shown: String = SP811.number(absf(stack_growth_mm(temp_c)), 2)
	var by: String = str(from["exact"])
	if shown != SP811.number(0.0, 2):
		by = str(from["longer" if stack_growth_mm(temp_c) > 0.0 else "shorter"]) % shown
	return said % [SP811.number(temp_c, 1), by]


## How far round a moon's arm is on the clock, in turns from the mark, at `elapsed_days`. At the
## mark (0) its window opens, and the arm goes round once a cycle, as Shuttle has it.
static func moon_turn(moon: String, elapsed_days: float) -> float:
	var cycle: Array[float] = Shuttle.cycle(moon)
	return fposmod(elapsed_days * 24.0 - cycle[2], cycle[0]) / cycle[0]
