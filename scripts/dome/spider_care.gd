class_name SpiderCare
extends RefCounted
## Food and water for the tarantulas in the dome, after how real keepers do it (data/spider_care.json
## names the sources). A grown one eats a roach now and then, wants clean water always, takes her food
## at dusk or in the night, and refuses it when she is full or near a molt. Nobody falls ill and nobody
## dies: one left well overdue only spins a little slower, and waits by her dish.
##
## The rules are pure functions. `farm` is a GameState; only the host's changes. A tank is named by its
## key: "main" for the great terrarium, a species id for every other, the two display tanks included.
##
## GameState.spider_care is {} until the first settle(), and then:
##   water: when the dishes were last filled, in elapsed days
##   fed: tank key -> when she was last fed
##   eats: tank key -> when she takes the roach that is in with her now
##   loose: tank key -> the day a roach she did not want went in; it comes out the next morning
##   away: the tanks whose spider is in the pairing tank

const TABLE: StringName = &"spider_care"
const MAIN: String = "main"
## The two that are only there to look at: they spin nothing, but they eat.
const ON_SHOW: Array[String] = ["mexican_redknee", "brazilian_black"]
const TIMES: Array[String] = ["fed", "eats"]
const KEYS: Array[String] = ["water", "fed", "eats", "loose", "away"]
## A save says no later than this [ASSUMPTION].
const MOST_DAYS: float = 1000000.0
## Those that join a farm at once are not all hungry on the same day: the caught ones of an old save
## start up to this many days into their first wait, one day apart. [PLACEHOLDER]
const SPREAD_DAYS: int = 5


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, key, 0.0)


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, "lines/" + key, ""))


# --- Who lives here --------------------------------------------------------------

## Every tank with a tarantula of the farm's own, in the order the lists name them.
static func tanks(farm: Node) -> Array[String]:
	var out: Array[String] = [MAIN]
	out.append_array(ON_SHOW)
	for id: Variant in farm.enclosures:
		out.append(str(id))
	return out


static func lives_here(farm: Node, tank: String) -> bool:
	return tank == MAIN or tank in ON_SHOW or farm.enclosures.has(tank)


static func species_of(farm: Node, tank: String) -> String:
	return String(farm.dome_species_id) if tank == MAIN else tank


static func name_of(farm: Node, tank: String) -> String:
	return Substrates.species_name(species_of(farm, tank))


static func is_away(farm: Node, tank: String) -> bool:
	return not tank in ON_SHOW and Pairing.in_tank(farm, species_of(farm, tank))


# --- How she is ------------------------------------------------------------------

static func _day_of(elapsed: float) -> int:
	return floori(elapsed) + 1


static func _days_since(elapsed: Variant) -> int:
	return maxi(GameClock.get_day_index() - _day_of(float(elapsed)), 0) if elapsed != null else 0


static func _part(farm: Node, key: String) -> Dictionary:
	return farm.spider_care.get(key, {})


## Mornings since her last meal. One nobody has written down yet was fed today.
static func days_since_fed(farm: Node, tank: String) -> int:
	return _days_since(_part(farm, "fed").get(tank))


static func days_since_water(farm: Node) -> int:
	return _days_since(farm.spider_care.get("water"))


## Never while she is off her food: around a molt she wants nothing, however long it has been.
static func is_hungry(farm: Node, tank: String) -> bool:
	return not is_away(farm, tank) and not is_off_her_food(farm, tank) and days_since_fed(farm, tank) >= int(num("feed_days"))


static func hungry(farm: Node) -> Array[String]:
	return tanks(farm).filter(func(tank: String) -> bool: return is_hungry(farm, tank))


static func water_is_due(farm: Node) -> bool:
	return days_since_water(farm) >= int(num("water_days"))


## Full of fresh water at 1.0, all but dry at 0.0.
static func water_level(farm: Node) -> float:
	var filled: Variant = farm.spider_care.get("water")
	if filled == null:
		return 1.0
	return clampf(1.0 - (GameClock.elapsed_days - float(filled)) / (num("water_days") * num("overdue_times")), 0.0, 1.0)


## May she eat now? Near a molt, in it and soft after it (Molts) she takes nothing, and a live roach
## could hurt her. The two on show don't molt.
static func is_off_her_food(farm: Node, tank: String) -> bool:
	return not tank in ON_SHOW and not Molts.may_eat(farm, species_of(farm, tank))


## Did she harden since yesterday's dawn? What she missed while she was off her food is due now.
static func _is_back_on_it(farm: Node, tank: String) -> bool:
	return not tank in ON_SHOW and not is_off_her_food(farm, tank) and Molts.age(farm, species_of(farm, tank)) < Molts.SOFT_DAYS + 1.0


## Left well overdue, for food or for water: she waits by her dish. Not in a molt or soft after it: then
## she stays where she is.
static func is_waiting_by_dish(farm: Node, tank: String) -> bool:
	if is_away(farm, tank) or (not tank in ON_SHOW and Molts.leave_her_be(farm, species_of(farm, tank))):
		return false
	return days_since_water(farm) >= int(num("water_days") * num("overdue_times")) \
		or (days_since_fed(farm, tank) >= int(num("feed_days") * num("overdue_times")) and not is_off_her_food(farm, tank))


## Her spinning against a cared-for spider's: 1.0, or a little less when well overdue.
static func pace(farm: Node, tank: String) -> float:
	return clampf(num("overdue_pace"), 0.1, 1.0) if is_waiting_by_dish(farm, tank) else 1.0


# --- The roach -------------------------------------------------------------------

## True while a roach she will take is in with her.
static func has_meal(farm: Node, tank: String) -> bool:
	return GameClock.elapsed_days < float(_part(farm, "eats").get(tank, -1.0))


## True while one she did not want walks about in there.
static func has_loose(farm: Node, tank: String) -> bool:
	return int(_part(farm, "loose").get(tank, 0)) == GameClock.get_day_index()


static func is_night(hour: float) -> bool:
	return hour >= num("dusk_hour") or hour < num("dawn_hour")


## By day most of them wait for dusk. The same one gives the same answer all that day, on every screen.
static func waits_for_dusk(tank: String, day: int, hour: float) -> bool:
	return not is_night(hour) and _draw(tank, day) < num("waits_by_day")


## 0.0 to 1.0, by tank and day alone.
static func _draw(tank: String, day: int) -> float:
	return float(posmod(("%s %d" % [tank, day]).hash(), 1000)) / 1000.0


## When a roach given now is taken: in a moment, or a little after dusk.
static func eats_at(tank: String, now: float) -> float:
	var day: int = _day_of(now)
	var hour: float = fposmod(GameClock.DAY_START_HOUR + fposmod(now, 1.0) * GameClock.HOURS_PER_DAY, GameClock.HOURS_PER_DAY)
	if not waits_for_dusk(tank, day, hour):
		return now + num("stalk_days")
	var dusk: float = GameClock.elapsed_at_hour(day, num("dusk_hour")) + _draw(tank + " dusk", day) * num("dusk_spread_hours") / GameClock.HOURS_PER_DAY
	return maxf(dusk, now + num("stalk_days"))


# --- Commands (host) -------------------------------------------------------------

## Offers her a roach. "" when she takes it, or will at dusk; otherwise why not, and nothing is paid.
static func feed(farm: Node, tank: String) -> String:
	if not lives_here(farm, tank):
		return line("nobody")
	settle(farm)
	var called: String = name_of(farm, tank)
	if is_away(farm, tank):
		return line("away") % called
	if has_meal(farm, tank) or has_loose(farm, tank):
		return line("one_already")
	if is_off_her_food(farm, tank):
		return line("off_food") % called
	if days_since_fed(farm, tank) < int(num("willing_days")):
		farm.spider_care["loose"][tank] = GameClock.get_day_index()
		farm.spider_care_changed.emit()
		return line("full") % called
	var price: int = int(num("feed_credits"))
	if farm.credits < price:
		return line("short") % [SP811.integer(price), SP811.integer(farm.credits)]
	farm.add_credits(-price)
	farm.spider_care["fed"][tank] = GameClock.elapsed_days
	farm.spider_care["eats"][tank] = eats_at(tank, GameClock.elapsed_days)
	farm.spider_care_changed.emit()
	return ""


## Fills every dish. "" when done, otherwise why not.
static func fill(farm: Node) -> String:
	settle(farm)
	if days_since_water(farm) < 1:
		return line("dishes_full")
	farm.spider_care["water"] = GameClock.elapsed_days
	farm.spider_care_changed.emit()
	return ""


# --- The farm's clock (host) -------------------------------------------------------

## Writes down whoever is new here: fed and watered today, so an old save opens with nobody waiting.
## Several caught ones at once (an old save) are spread over the days, or they would all be hungry on
## the same one.
static func settle(farm: Node) -> void:
	var care: Dictionary = farm.spider_care
	var changed: bool = care.is_empty()
	if changed:
		care.merge({ "water": GameClock.elapsed_days, "fed": {}, "eats": {}, "loose": {}, "away": [] })
	var fed: Dictionary = care["fed"]
	var caught: int = 0
	for tank: String in tanks(farm):
		if fed.has(tank):
			continue
		var into: int = 0
		if tank != MAIN and not tank in ON_SHOW:
			into = caught % SPREAD_DAYS
			caught += 1
		fed[tank] = maxf(GameClock.elapsed_days - into, 0.0)
		changed = true
	if changed:
		farm.spider_care_changed.emit()


## After a stretch of time: a roach that was taken is gone, and one who comes home from the pairing
## tank is hungry, but not yet waiting by her dish.
static func tick(farm: Node) -> void:
	settle(farm)
	var care: Dictionary = farm.spider_care
	var changed: bool = false
	for tank: String in (care["eats"] as Dictionary).keys():
		if GameClock.elapsed_days >= float(care["eats"][tank]):
			care["eats"].erase(tank)
			changed = true
	for tank: String in tanks(farm):
		var out: bool = is_away(farm, tank)
		if out == (tank in care["away"]):
			continue
		changed = true
		if out:
			care["away"].append(tank)
			care["eats"].erase(tank)
			care["loose"].erase(tank)
		else:
			care["away"].erase(tank)
			care["fed"][tank] = maxf(GameClock.elapsed_days - num("feed_days"), 0.0)
	if changed:
		farm.spider_care_changed.emit()


## Six in the morning: yesterday's unwanted roaches go back in the box, the sitter has done her round,
## and one line says who is hungry since today and whether the dishes are low. Each is said once.
static func dawn(farm: Node, day: int) -> void:
	settle(farm)
	var loose: Dictionary = farm.spider_care["loose"]
	for tank: String in loose.keys():
		if int(loose[tank]) < day:
			loose.erase(tank)
	var due: Array[String] = tanks(farm).filter(func(tank: String) -> bool:
		return is_hungry(farm, tank) and (days_since_fed(farm, tank) == int(num("feed_days")) or _is_back_on_it(farm, tank)))
	var parts: PackedStringArray = []
	if not due.is_empty():
		parts.append(line("phone_one" if due.size() == 1 else "phone_many") % _names(farm, due, due.size() > 1))
	if days_since_water(farm) == int(num("water_days")):
		parts.append(line("phone_water"))
	if not parts.is_empty():
		farm.post_phone(line("phone") + " ".join(parts))
	farm.spider_care_changed.emit()


## The lab sitter's morning: a roach for each hungry one, at the players' price, and the dishes if
## they are due.
static func sitter_round(farm: Node) -> void:
	settle(farm)
	var fed: Array[String] = []
	var unfed: Array[String] = []
	for tank: String in hungry(farm):
		if farm.credits < int(num("feed_credits")):
			unfed.append(tank)
		elif feed(farm, tank) == "":
			fed.append(tank)
	var done: PackedStringArray = []
	if not fed.is_empty():
		done.append(line("sitter_fed") % _names(farm, fed))
	if water_is_due(farm) and fill(farm) == "":
		done.append(line("sitter_water"))
	if not unfed.is_empty():
		done.append(line("sitter_short") % _names(farm, unfed))
	if not done.is_empty():
		farm.post_phone(line("sitter") % [LabSitter.sitter_name(), "; ".join(done)])


# --- A save ------------------------------------------------------------------------

## "" or why a save's spider_care can't be loaded.
static func problem(value: Variant) -> String:
	var bad: String = "'spider_care' has a bad '%s'."
	if not value is Dictionary:
		return "'spider_care' is not a dictionary."
	var care: Dictionary = value
	if care.is_empty():
		return ""
	if care.size() != KEYS.size() or not care.has_all(KEYS):
		return "'spider_care' does not have exactly %s." % ", ".join(KEYS)
	if not _is_time(care["water"]):
		return bad % "water"
	for key: String in TIMES:
		if not care[key] is Dictionary or not (care[key] as Dictionary).keys().all(_is_tank) or not (care[key] as Dictionary).values().all(_is_time):
			return bad % key
	if not care["loose"] is Dictionary or not (care["loose"] as Dictionary).keys().all(_is_tank) \
			or not (care["loose"] as Dictionary).values().all(func(day: Variant) -> bool: return day is int and day >= 1 and day <= int(MOST_DAYS)):
		return bad % "loose"
	if not care["away"] is Array or not (care["away"] as Array).all(_is_tank):
		return bad % "away"
	return ""


static func _is_time(value: Variant) -> bool:
	return value is float and is_finite(value) and value >= 0.0 and value <= MOST_DAYS


static func _is_tank(value: Variant) -> bool:
	return value is String and (value == MAIN or not DataManager.get_record(GameState.SPECIES_TABLE, StringName(value)).is_empty())


# --- What it says --------------------------------------------------------------------

## "Curlyhair", "Curlyhair and the Vent", "Curlyhair, the Drifter and the Vent"; `first` puts "The" before.
static func _names(farm: Node, some: Array[String], first: bool = false) -> String:
	var names: Array = some.map(func(tank: String) -> String: return name_of(farm, tank))
	var out: String = str(names[0])
	for i: int in range(1, names.size()):
		out += (" and the " if i == names.size() - 1 else ", the ") + str(names[i])
	return ("The " if first else "") + out


## What a feed that went well says: she takes it now, or waits for dusk. One that is `hidden` after her
## molt takes it with nobody looking.
static func fed_text(farm: Node, tank: String, hidden: bool = false) -> String:
	if hidden:
		return line("hides") % name_of(farm, tank)
	var waits: bool = waits_for_dusk(tank, GameClock.get_day_index(), GameClock.get_hour())
	return line("waits" if waits else "pounce") % name_of(farm, tank)


## What a look at her tank adds, or "" when all is well. Of a molt it is Molts that speaks.
static func look_text(farm: Node, tank: String) -> String:
	if not lives_here(farm, tank) or is_away(farm, tank):
		return ""
	var out: PackedStringArray = []
	if has_meal(farm, tank):
		out.append(line("look_waiting" if waits_for_dusk(tank, GameClock.get_day_index(), GameClock.get_hour()) else "look_meal"))
	elif has_loose(farm, tank):
		out.append(line("look_ignored"))
	elif is_hungry(farm, tank):
		out.append(line("look_hungry") % SP811.integer(_day_of(float(_part(farm, "fed")[tank]))))
	if water_level(farm) <= 0.0:
		out.append(line("look_thirsty"))
	return " ".join(out)


## The handbook's line from this farm, for the page of this id.
static func book_line(farm: Node, page: String) -> String:
	match page:
		"tarantula_feeding":
			var now: Array[String] = hungry(farm)
			if not now.is_empty():
				return line("book_hungry") % ("the " + _names(farm, now))
			var next: String = MAIN
			for tank: String in tanks(farm):
				if not is_away(farm, tank) and not is_off_her_food(farm, tank) \
						and (is_off_her_food(farm, next) or days_since_fed(farm, tank) > days_since_fed(farm, next)):
					next = tank
			return line("book_fed") % [name_of(farm, next), SP811.integer(GameClock.get_day_index() + maxi(int(num("feed_days")) - days_since_fed(farm, next), 1))]
		"tarantula_water":
			var filled: int = GameClock.get_day_index() - days_since_water(farm)
			if water_is_due(farm):
				return line("book_water_due") % SP811.integer(filled)
			return line("book_water") % [SP811.integer(filled), SP811.integer(filled + int(num("water_days")))]
		"tarantula_molting":
			var off: Array[String] = tanks(farm).filter(func(tank: String) -> bool: return is_off_her_food(farm, tank))
			return line("book_molting_none") if off.is_empty() else line("book_molting") % ("the " + _names(farm, off))
	return line("book_handling") % SP811.integer(tanks(farm).size())
