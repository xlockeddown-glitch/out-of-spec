class_name OwnMoon
extends RefCounted
## A small moon the farm saves up for and buys (Kestrel's Long List, the page LOTS). Rules and data
## only (data/own_moon.json). GameState keeps the record; LotsPage sells it; OwnMoonView draws it.
##
## The record is {} (nothing yet), { "jar": credits } while the farm saves up, and once it is signed
## { "jar": 0, "rock", "name", "by", "signed_day", "arrives_day" }. The first flag on it adds
## "first_landing": { "day": int, "who": [names] } (names, as a friend may never come back).
##
## It is no moon of the timetable: Shuttle.is_moon() doesn't know it, so windows, tides, field
## calibration and the audit don't either. It can be flown to (Shuttle.OWN, OwnMoonHub), so
## is_away_place() does. Where it is over the farm follows from the clock alone, so nothing about it is
## sent but the record. It casts no real shadow and lights nothing.

const TABLE: StringName = &"own_moon"
## Its way over the farm, on the ground (x, z), m: from the north, over the plot's east side as the
## farm's middle, out past the landing field [PLACEHOLDER].
const WAY: Array[Vector2] = [Vector2(40.0, -132.0), Vector2(6.0, 0.0), Vector2(-8.0, 134.0)]
## 0 goes at one speed; nearer 1 it lingers over the plot and hurries at the edges [PLACEHOLDER].
const LINGER: float = 0.55
## Where it hangs with reduced effects: beside the plot, not over what is worked on [PLACEHOLDER].
const STILL_AT := Vector2(-10.0, 10.0)
## The plaque has room for so many names, each this long: a name of Loadout.MAX_NAME and " (2)".
const NAMES_MOST: int = 8
const NAME_LONG: int = Loadout.MAX_NAME + 4


static func number(key: String, fallback: float) -> float:
	return DataManager.get_number(TABLE, key, fallback)


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, "lines/" + key, ""))


static func price() -> int:
	return maxi(int(number("price", 25000.0)), 1)


## The most one press puts in or takes out.
static func step() -> int:
	return maxi(int(number("step", 1000.0)), 1)


static func days_to_come() -> int:
	return maxi(int(number("days_to_come", 3.0)), 1)


static func rocks() -> Array[String]:
	var out: Array[String] = []
	for id: StringName in DataManager.get_ids(TABLE, "rocks"):
		out.append(String(id))
	return out


static func rock_row(id: String) -> Dictionary:
	return DataManager.get_record(TABLE, StringName(id), "rocks")


# --- The record ----------------------------------------------------------------

static func jar_of(record: Dictionary) -> int:
	return int(record.get("jar", 0))


static func is_signed(record: Dictionary) -> bool:
	return record.has("arrives_day")


static func is_here(record: Dictionary, day: int) -> bool:
	return is_signed(record) and day >= int(record["arrives_day"])


## What one more press puts in: a coin of step(), or what is left to go.
static func next_in(record: Dictionary) -> int:
	return clampi(price() - jar_of(record), 0, step())


static func next_out(record: Dictionary) -> int:
	return clampi(jar_of(record), 0, step())


## Why nothing more can go in, or "".
static func in_problem(record: Dictionary, credits: int) -> String:
	if is_signed(record):
		return line("signed_already")
	if next_in(record) == 0:
		return line("jar_full")
	if credits < next_in(record):
		return line("short") % [SP811.integer(next_in(record)), SP811.integer(credits)]
	return ""


## Why nothing can come out, or "".
static func out_problem(record: Dictionary) -> String:
	if is_signed(record):
		return line("signed_already")
	return line("jar_empty") if next_out(record) == 0 else ""


## Why this can't be signed, or "". `named` is the name as clean_name() leaves it.
static func sign_problem(record: Dictionary, rock: String, named: String, is_host: bool) -> String:
	if is_signed(record):
		return line("signed_already")
	if not is_host:
		return line("host_only")
	if not rock in rocks():
		return line("none")
	if jar_of(record) < price():
		return line("not_full") % SP811.integer(price() - jar_of(record))
	return line("no_name") if named == "" else ""


## Why `raw` can't be a save's moon, or "". Keys this game doesn't know are no reason: clean() drops them.
static func saved_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "is not a dictionary."
	var kept: Dictionary = raw
	if not kept.get("jar", 0) is int or int(kept.get("jar", 0)) < 0:
		return "has a jar that can't be."
	if not kept.has("arrives_day"):
		return ""
	for key: String in ["rock", "name", "by"]:
		if not kept.get(key) is String:
			return "is signed, but its '%s' is no text." % key
	for key: String in ["signed_day", "arrives_day"]:
		if not kept.get(key) is int or int(kept[key]) < 0:
			return "is signed, but its '%s' is no day." % key
	return ""


## A save's record with only what this game knows. A rock that is gone from the list becomes the first
## one. A jar with more than the price keeps the price: over() is what goes back to the wallet.
static func clean(raw: Dictionary) -> Dictionary:
	if not raw.has("arrives_day"):
		var jar: int = mini(int(raw.get("jar", 0)), price())
		return {} if jar <= 0 else { "jar": jar }
	var named: String = Loadout.clean_name(raw["name"])
	var made: Dictionary = {
		"jar": 0,
		"rock": raw["rock"] if raw["rock"] in rocks() else rocks()[0],
		"name": named if named != "" else rock_row(rocks()[0])["name"],
		"by": raw["by"],
		"signed_day": raw["signed_day"],
		"arrives_day": raw["arrives_day"],
	}
	var first: Dictionary = clean_landing(raw.get("first_landing"))
	if not first.is_empty():
		made["first_landing"] = first
	return made


## A save's first landing, or {} for none or a damaged one: a flag is no reason to refuse a farm, it can
## be planted again.
static func clean_landing(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not (raw as Dictionary).get("day") is int or not (raw as Dictionary).get("who") is Array:
		return {}
	var who: Array[String] = names_of(raw["who"])
	return {} if raw["day"] < 1 or who.is_empty() else { "day": raw["day"], "who": who }


## The names that can stand on the plaque: text, on one line, no marks, each once, not too many.
static func names_of(raw: Array) -> Array[String]:
	var out: Array[String] = []
	for name: Variant in raw:
		var kept: String = ""
		for letter: String in (name if name is String else ""):
			kept += letter if letter == " " or Loadout.clean_name(letter) == letter else ""
		kept = kept.left(NAME_LONG).strip_edges()
		if kept != "" and not kept in out and out.size() < NAMES_MOST:
			out.append(kept)
	return out


## What a jar holds over the price: only after the price came down between two versions of the game.
static func over(raw: Dictionary) -> int:
	return 0 if raw.has("arrives_day") else maxi(int(raw.get("jar", 0)) - price(), 0)


# --- The way there (part 2) --------------------------------------------------------

static func fare() -> int:
	return maxi(int(number("fare", 20.0)), 0)


## When a trip that leaves at `elapsed_days` ends on its own: the shuttle's recall that night.
static func trip_end(elapsed_days: float) -> float:
	return TunnelRecall.at_hour(floori(elapsed_days) + 1, Shuttle.number("recall_hour", 2.0))


## True when what is left of the day is too short to go, up to 06:00.
static func too_late(elapsed_days: float) -> bool:
	return trip_end(elapsed_days) - elapsed_days < number("least_hours", 1.0) / GameClock.HOURS_PER_DAY - Shuttle.EPSILON_H / 24.0


## "" or why `people` can't fly there now, in this order: no moon, not here yet, a bad party, no license,
## too late, the wallet short. No window, no level, and it need not be over the farm.
static func trip_problem(record: Dictionary, lab_level: int, licensed: bool, credits: int, people: int, elapsed_days: float) -> String:
	if not is_signed(record):
		return line("trip_none")
	if not is_here(record, floori(elapsed_days) + 1):
		return line("trip_not_yet") % [record["name"], SP811.integer(int(record["arrives_day"]))]
	if people < 1 or people > Shuttle.party_most():
		return Shuttle.text("bad_party_text") % SP811.integer(Shuttle.party_most())
	var license: String = Shuttle.license_problem(lab_level, licensed)
	if license != "":
		return license
	if too_late(elapsed_days):
		return line("trip_late") % Shuttle.clock_text(trip_end(elapsed_days))
	if credits < fare() * people:
		return line("trip_short") % [record["name"], SP811.integer(fare() * people), SP811.integer(fare()), SP811.integer(people), SP811.integer(credits)]
	return ""


## { "day", "who" }, or {} while there is no flag.
static func first_landing(record: Dictionary) -> Dictionary:
	return record.get("first_landing", {})


## "Ada", "Ada and Bo" or "Ada, Bo and Cy".
static func names_text(who: Array) -> String:
	if who.size() < 2:
		return "".join(who)
	return "%s and %s" % [", ".join(who.slice(0, -1)), who[-1]]


## What the plaque by the flag reads out, or "".
static func plaque_text(record: Dictionary) -> String:
	var first: Dictionary = first_landing(record)
	if first.is_empty():
		return ""
	return PlayerText.clean(line("plaque") % [record["name"], SP811.integer(int(first["day"])), names_text(first["who"])])


# --- What it says ----------------------------------------------------------------

## The phone line for the morning of `day`, or "".
static func morning_line(record: Dictionary, day: int) -> String:
	if not is_signed(record) or day <= int(record["signed_day"]):
		return ""
	if day == int(record["arrives_day"]):
		return str(DataManager.get_value(TABLE, "arrived", "")) % [record["name"], clock_text(overhead_hour(true))]
	if day > int(record["arrives_day"]):
		return ""
	var said: Array = DataManager.get_value(TABLE, "on_its_way", [])
	return "" if said.is_empty() else str(said[mini(day - int(record["signed_day"]), said.size()) - 1]) % record["name"]


## "Signed by Ryan on day 62", or without a name when nobody knows it.
static func signed_text(farm: Node, record: Dictionary) -> String:
	var who: String = farm.performer_name(str(record["by"]))
	return line("deed_by") % ["you" if who == farm.LEGACY_LOCAL_PERFORMER else who, SP811.integer(int(record["signed_day"]))]


## What pressing the post by the landing field says.
static func post_text(farm: Node, record: Dictionary, day: int) -> String:
	if not is_signed(record):
		return ""
	if not is_here(record, day):
		return PlayerText.clean(line("post_wait") % [record["name"], SP811.integer(int(record["arrives_day"]))])
	return "%s %s." % [PlayerText.clean(line("post") % record["name"]), signed_text(farm, record)]


## "09:30".
static func clock_text(hour: float) -> String:
	var minutes: int = roundi(hour * 60.0)
	@warning_ignore("integer_division")
	return "%02d:%02d" % [minutes / 60, minutes % 60]


# --- Where it is -----------------------------------------------------------------

## The hour it is over the plot: by day behind the tug, or at night.
static func overhead_hour(towed: bool) -> float:
	return number("tow_from", 7.0) + number("tow_hours", 5.0) * 0.5 if towed else number("night_from", 18.5) + number("night_hours", 5.0) * 0.5


## True while the tug brings it in: the morning of the day it arrives.
static func is_towed(record: Dictionary, elapsed_days: float) -> bool:
	return is_signed(record) and floori(elapsed_days) + 1 == int(record["arrives_day"]) and _part_of(elapsed_days, "tow") >= 0.0


## How far over the farm it is, 0 to 1, or -1 when it isn't up. A function of the clock alone.
static func pass_share(record: Dictionary, elapsed_days: float) -> float:
	if not is_here(record, floori(elapsed_days) + 1):
		return -1.0
	return _part_of(elapsed_days, "tow") if is_towed(record, elapsed_days) else _part_of(elapsed_days, "night")


static func _part_of(elapsed_days: float, when: String) -> float:
	var hours: float = maxf(number(when + "_hours", 5.0), 0.1)
	var since_six: float = fposmod(elapsed_days, 1.0) * GameClock.HOURS_PER_DAY
	var gone: float = since_six - fposmod(number(when + "_from", 18.5) - GameClock.DAY_START_HOUR, GameClock.HOURS_PER_DAY)
	return gone / hours if gone >= 0.0 and gone < hours else -1.0


## The point on the ground under it (x, z), m, at `share` of its way. Halfway it is over WAY's middle.
static func ground_at(share: float) -> Vector2:
	var t: float = clampf(share + LINGER * sin(TAU * share) / TAU, 0.0, 1.0)
	# A curve through the three points: the middle one at t 0.5.
	return WAY[0] * (1.0 - t) * (1.0 - 2.0 * t) + WAY[1] * 4.0 * t * (1.0 - t) + WAY[2] * t * (2.0 * t - 1.0)
