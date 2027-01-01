class_name Shuttle
extends RefCounted
## The shuttle's rules (docs/design/zones.md section 8.2): launch windows, the
## fare, the license and why a day trip can't go. Pure rules: the windows are a
## function of the game clock alone, nothing is stored or sent. GameState keeps
## the license and runs the booking; the pad and its terminal come with biomes
## step 12. Every number and word is in data/economy.json ("shuttle")
## [PLACEHOLDER].

const TABLE: StringName = &"economy"
const PATH: String = "shuttle/"
const PHOBOS: String = "phobos"
const DEIMOS: String = "deimos"
const HULLABALOO: String = "hullabaloo"
const MOONS: Array[String] = [PHOBOS, DEIMOS, HULLABALOO]
## The long hauls (docs/design/belt_and_outer_moons.md section 3): zone ids of data/zones.json.
## Not moons: is_moon() stays the day trips' and Deimos's, so nothing that asks "is this a
## moon" starts to answer yes for a place with no hub.
const BELT: String = "asteroid_belt"
const OUTER_MOONS: String = "outer_moons"
const HAULS: Array[String] = [BELT, OUTER_MOONS]
## The farm's own moon (OwnMoon, part 2): a zone id as well. No moon of the timetable and no long haul:
## it has a booking of its own (GameState.book_own_moon), and only is_away_place() says yes to it.
const OWN: String = "own_moon"
## A window counts as open from its start to just before its end, whatever a
## float did to the clock on the way (in game hours).
const EPSILON_H: float = 0.000001
## How many windows next_bookable looks through. Phobos drifts back into the day within three.
const WINDOWS_AHEAD: int = 50
## The terminal at the landing pad: where it stands (x, z) and how near a player must
## be to use it, in metres [PLACEHOLDER]. A guest's pose lags a little, so the host
## allows HOST_SLACK_M more. LandingDressing builds it there.
const TERMINAL_AT := Vector2(7.5, 100.0)
const REACH_M: float = 5.0
const HOST_SLACK_M: float = 1.5
## Where a traveller who comes home stands on the farm: beside the terminal, on foot,
## 1.1 m west of it and off the slab [PLACEHOLDER].
const RETURN_AT := Vector2(6.4, 100.0)


static func number(key: String, fallback: float) -> float:
	return DataManager.get_number(TABLE, PATH + key, fallback)


static func text(key: String) -> String:
	return str(DataManager.get_value(TABLE, PATH + key, ""))


## What a day trip costs each person, in the shared wallet's credits [PLACEHOLDER].
# Round each seat once so the per-person line always adds up to the bill.
static func _seat(base: int, rate: float) -> int:
	if base <= 1 or rate >= 1.0:
		return maxi(base, 0)
	return clampi(roundi(base * rate), 1, base - 1)


static func fare(rate: float = 1.0) -> int:
	return _seat(int(number("fare_credits", 40.0)), rate)


## The lab level the license's exam is offered at [PLACEHOLDER].
static func license_level() -> int:
	return maxi(int(number("license_level", 20.0)), 1)


## How long a day trip takes, there and back, in game hours [PLACEHOLDER].
static func trip_hours() -> float:
	return maxf(number("trip_hours", 6.0), 0.0)


## The most people on one booking [PLACEHOLDER].
static func party_most() -> int:
	return maxi(int(number("party_most", 4.0)), 1)


## True for a moon the shuttle flies to.
static func is_moon(moon: String) -> bool:
	return moon in MOONS


## True for a moon, a long haul's place or the farm's own moon: anywhere the shuttle takes a traveller who is then away
## from the farm (the moon-only guards cover moons alone; a haul's place is not a moon).
static func is_away_place(place: String) -> bool:
	return is_moon(place) or is_long_haul(place) or place == OWN


## The ZoneData id a day trip to `place` (a moon) goes to, or &"" when `place` is not
## a moon with a zone. Long hauls take their warning from haul_warning, not from here.
static func trip_zone(place: String) -> StringName:
	if not is_moon(place):
		return &""
	var id: StringName = StringName(place)
	return id if ZoneData.has_zone(id) else &""


## The moon's name for a line of text.
static func moon_name(moon: String) -> String:
	return moon.capitalize()


## A moon's cycle in game hours: [period, open for, first opens at]. Counted from
## 06:00 of day 1. Phobos: one window each period. Deimos: open, then shut.
static func cycle(moon: String) -> Array[float]:
	var key: String = moon + "/"
	var open: float = maxf(number(key + "open_hours", 1.0), 0.01)
	var period: float = number(key + "period_hours", 0.0)
	if period <= 0.0:
		period = open + maxf(number(key + "shut_hours", 1.0), 0.0)
	return [maxf(period, open + 0.01), open, number(key + "offset_hours", 0.0)]


## True when the moon is up at `elapsed_days` (GameClock.elapsed_days).
static func is_open(moon: String, elapsed_days: float) -> bool:
	if not is_moon(moon):
		return false
	var c: Array[float] = cycle(moon)
	return fposmod(elapsed_days * 24.0 - c[2] + EPSILON_H, c[0]) < c[1]


## The next window to START after `elapsed_days`, as { "start", "end" } in
## elapsed days; empty for a name that is no moon. While a window is open this is
## the one after it: closes_at() says when the open one ends.
static func next_window(moon: String, elapsed_days: float) -> Dictionary:
	if not is_moon(moon):
		return {}
	var c: Array[float] = cycle(moon)
	var k: int = floori((elapsed_days * 24.0 - c[2] + EPSILON_H) / c[0]) + 1
	var start_h: float = float(k) * c[0] + c[2]
	return { "start": start_h / 24.0, "end": (start_h + c[1]) / 24.0 }


## When the open window ends, in elapsed days; -1.0 when the moon is down.
static func closes_at(moon: String, elapsed_days: float) -> float:
	if not is_open(moon, elapsed_days):
		return -1.0
	var c: Array[float] = cycle(moon)
	var k: int = floori((elapsed_days * 24.0 - c[2] + EPSILON_H) / c[0])
	return (float(k) * c[0] + c[2] + c[1]) / 24.0


## "14:20": the clock time of an elapsed time (the day runs 06:00 to 06:00).
static func clock_text(elapsed_days: float) -> String:
	var minutes: int = floori(fposmod(6.0 * 60.0 + elapsed_days * 24.0 * 60.0 + EPSILON_H * 60.0, 24.0 * 60.0))
	@warning_ignore("integer_division")
	return "%02d:%02d" % [minutes / 60, minutes % 60]


## "3 hours 10 minutes", "40 minutes", or from a day on "1.5 days" (a span in game hours).
static func span_text(hours: float) -> String:
	if ceili(hours * 60.0 - EPSILON_H * 60.0) >= 24 * 60:
		var days: float = snappedf(hours / 24.0, 0.5)
		var shown: String = str(int(days)) if is_equal_approx(days, roundf(days)) else str(days)
		return "%s day%s" % [shown, "" if is_equal_approx(days, 1.0) else "s"]
	var minutes: int = maxi(ceili(hours * 60.0 - EPSILON_H * 60.0), 1)
	@warning_ignore("integer_division")
	var whole: int = minutes / 60
	if whole == 0:
		return _count(minutes, "minute")
	if minutes % 60 == 0:
		return _count(whole, "hour")
	return "%s %s" % [_count(whole, "hour"), _count(minutes % 60, "minute")]


static func _count(many: int, one: String) -> String:
	return "%d %s%s" % [many, one, "" if many == 1 else "s"]


## "1 day", "1.4 days": a count of days already written as a number.
static func days_text(number: String) -> String:
	return number + (" day" if number in ["1", "1.0"] else " days")


## The short phone or terminal line for a moon at `elapsed_days`:
## "Phobos: next window 14:20, in 3 h 10 min." or "Deimos: up for 1 more day."
## The next time it gives is one a day trip can be booked at (next_bookable), not only one the moon is up at.
static func window_line(moon: String, elapsed_days: float) -> String:
	if not is_moon(moon):
		return text("no_moon_text")
	var start: float = next_bookable(moon, elapsed_days)
	if start < 0.0 or start <= elapsed_days:
		return timetable_line(moon, elapsed_days)
	if is_open(moon, elapsed_days):
		var wait: Array = [clock_text(start), span_text((start - elapsed_days) * 24.0)]
		if moon != DEIMOS:
			return text(moon + "_late_text") % wait
		return text("deimos_late_text") % ([span_text((closes_at(moon, elapsed_days) - elapsed_days) * 24.0)] + wait)
	return _next_line(moon, start, elapsed_days)


## window_line() for a card that has both moons on it: a window too late to book in one short line.
static func short_line(moon: String, elapsed_days: float) -> String:
	var start: float = next_bookable(moon, elapsed_days)
	if start <= elapsed_days or not is_open(moon, elapsed_days):
		return window_line(moon, elapsed_days)
	return text("late_short_text") % [moon.capitalize(), clock_text(start), span_text((start - elapsed_days) * 24.0)]


## A moon's window by the timetable alone, whether or not a trip can be booked in it: what a field
## calibration has to be made before (FieldCalibration).
static func timetable_line(moon: String, elapsed_days: float) -> String:
	if not is_moon(moon):
		return text("no_moon_text")
	if not is_open(moon, elapsed_days):
		return _next_line(moon, float(next_window(moon, elapsed_days)["start"]), elapsed_days)
	var end: float = closes_at(moon, elapsed_days)
	var left: String = span_text((end - elapsed_days) * 24.0)
	return text(moon + "_open_text") % [clock_text(end), left] if moon != DEIMOS else text("deimos_open_text") % left


static func _next_line(moon: String, start: float, elapsed_days: float) -> String:
	if moon != DEIMOS:
		return text(moon + "_next_text") % [clock_text(start), span_text((start - elapsed_days) * 24.0)]
	return text("deimos_next_text") % [span_text((start - elapsed_days) * 24.0), SP811.integer(floori(start) + 1), clock_text(start)]


## When a trip that leaves at `elapsed_days` ends on its own, in elapsed days.
static func trip_end(elapsed_days: float) -> float:
	return elapsed_days + trip_hours() / 24.0


## True if `trip` (one row of GameState.shuttle_trips) is an expedition: it ends at its
## planned morning, not at the day's end or the 02:00 recall.
static func is_expedition(trip: Variant) -> bool:
	return trip is Dictionary and (trip as Dictionary).get("expedition", false) == true


## The nights an expedition lasts [PLACEHOLDER 2].
static func expedition_nights() -> int:
	return clampi(int(number("expedition_nights", 2.0)), 1, 4)


## When an expedition booked at `elapsed_days` ends: 06:00 of the morning after its last
## night, so a booking on day 1 with 2 nights ends 06:00 on day 3.
static func expedition_end(elapsed_days: float) -> float:
	return float(floori(elapsed_days + EPSILON_H / 24.0)) + float(expedition_nights())


## What an expedition for `people` costs when `held` nights of supplies are on hand: the
## fare for each person plus the supplies short of a night each person sleeps there.
## { fare, needed, buy, supplies, total } (credits for fare, supplies and total).
static func expedition_cost(people: int, held: int, rate: float = 1.0) -> Dictionary:
	var needed: int = people * expedition_nights()
	var buy: int = maxi(needed - held, 0)
	var fare_total: int = fare(rate) * people
	var supplies: int = buy * Camp.SUPPLY_COST_CREDITS
	return { "fare": fare_total, "needed": needed, "buy": buy, "supplies": supplies, "total": fare_total + supplies }


## "" or why `trip` (one row of GameState.shuttle_trips) is not one: a moon with a hub
## and a finite end, or a long haul (an expedition row to the belt or the outer moons;
## those need a zone row, not a hub scene, so they are valid while nothing can book them).
static func trip_shape_problem(trip: Variant) -> String:
	if not trip is Dictionary:
		return "is not a dictionary"
	var row: Dictionary = trip
	# An expedition row carries one more key, `expedition: true`; a day trip's has two.
	var shaped: bool = row.size() == 2 or (row.size() == 3 and row.get("expedition") == true)
	if not shaped or not row.get("moon") is String:
		return "has a moon with no hub"
	var place: String = row["moon"]
	if is_long_haul(place):
		if row.get("expedition") != true:
			return "has a long haul that is not an expedition"
		if not ZoneData.has_zone(StringName(place)):
			return "has a long haul to a place with no zone"
	elif place == OWN:
		if row.has("expedition") or not ZoneData.is_playable(StringName(place)):
			return "has a trip to the farm's own moon that is no day trip"
	elif not is_moon(place) or not ZoneData.is_playable(StringName(place)):
		return "has a moon with no hub"
	elif row.get("expedition") == true and place != DEIMOS:
		return "has an expedition to a moon with no camp"
	var ends: Variant = row.get("ends_at")
	if not ends is float or not is_finite(ends) or ends < 0.0:
		return "has an end that is not a time"
	return ""


# --- Long hauls: the belt and the outer moons (docs/design/belt_and_outer_moons.md section 3) -----
# A trip of nights, not hours: booked at the pad like an expedition, with a fixed stay at the camp.
# The outbound and the return window are pure functions of the game clock, in whole days, the
# return one the outbound one moved on by the stay, so anyone who leaves on an open day is home
# inside a return window. The row is the expedition's ({moon: the zone id, ends_at, expedition:
# true}). Every number is in data/economy.json ("shuttle/<place>/...") [PLACEHOLDER].

## True for a place the shuttle flies a long haul to.
static func is_long_haul(place: String) -> bool:
	return place in HAULS


## The place's name for a line of text (the zone's own).
static func haul_name(place: String) -> String:
	return str(ZoneData.zone(StringName(place)).get("name", place.capitalize()))


## The nights the stay lasts [PLACEHOLDER 3 belt, 4 outer moons].
static func haul_nights(place: String) -> int:
	return clampi(int(number(place + "/stay_nights", 3.0)), 1, 7)


## What a long haul costs each person, in the shared wallet's credits [PLACEHOLDER].
static func haul_fare(place: String, rate: float = 1.0) -> int:
	return _seat(int(number(place + "/fare_credits", 150.0)), rate)


## The outbound window's cycle in game days: [period, open for, first opens at]. Counted from
## 06:00 of day 1.
static func haul_cycle(place: String) -> Array[float]:
	var key: String = place + "/"
	var open: float = maxf(number(key + "window_days", 3.0), 1.0)
	return [maxf(number(key + "period_days", 9.0), open + 1.0), open, maxf(number(key + "offset_days", 0.0), 0.0)]


## The same cycle test as is_open(), in days: open from `start` to just before `start + width`.
static func _in_window(elapsed_days: float, start: float, period: float, width: float) -> bool:
	return fposmod(elapsed_days - start + EPSILON_H / 24.0, period) < width


## True when the outbound window of `place` is open at `elapsed_days`.
static func haul_open(place: String, elapsed_days: float) -> bool:
	if not is_long_haul(place):
		return false
	var c: Array[float] = haul_cycle(place)
	return _in_window(elapsed_days, c[2], c[0], c[1])


## True when the return window of `place` is open at `elapsed_days`: the outbound window moved on
## by the stay.
static func haul_return_open(place: String, elapsed_days: float) -> bool:
	if not is_long_haul(place):
		return false
	var c: Array[float] = haul_cycle(place)
	return _in_window(elapsed_days, c[2] + float(haul_nights(place)), c[0], c[1])


## When the open outbound window ends, in elapsed days; -1.0 when it is down.
static func haul_closes_at(place: String, elapsed_days: float) -> float:
	if not haul_open(place, elapsed_days):
		return -1.0
	var c: Array[float] = haul_cycle(place)
	var k: float = floorf((elapsed_days - c[2] + EPSILON_H / 24.0) / c[0])
	return k * c[0] + c[2] + c[1]


## The next outbound window to START after `elapsed_days` as { "start", "end" } in elapsed days;
## empty for a name that is no long haul.
static func haul_next_window(place: String, elapsed_days: float) -> Dictionary:
	if not is_long_haul(place):
		return {}
	var c: Array[float] = haul_cycle(place)
	var k: float = floorf((elapsed_days - c[2] + EPSILON_H / 24.0) / c[0]) + 1.0
	var start: float = k * c[0] + c[2]
	return { "start": start, "end": start + c[1] }


## When a long haul booked at `elapsed_days` ends: 06:00 `stay` mornings after the booking morning,
## so one booked on day 1 with 3 nights ends 06:00 on day 4 (the expedition's rule).
static func haul_end(place: String, elapsed_days: float) -> float:
	return float(floori(elapsed_days + EPSILON_H / 24.0)) + float(haul_nights(place))


## The short line for the terminal: the window is open and when it closes, or when it opens next.
static func haul_window_line(place: String, elapsed_days: float) -> String:
	if not is_long_haul(place):
		return text("no_moon_text")
	if haul_open(place, elapsed_days):
		return text("haul_open_text") % [haul_name(place), span_text((haul_closes_at(place, elapsed_days) - elapsed_days) * 24.0)]
	var start: float = float(haul_next_window(place, elapsed_days)["start"])
	return text("haul_next_text") % [haul_name(place), span_text((start - elapsed_days) * 24.0), SP811.integer(floori(start) + 1), clock_text(start)]


## What a long haul for `people` costs when `held` nights of supplies are on hand: the fare for
## each person plus the supplies short of a night each person sleeps there (an expedition's
## sum). { fare, needed, buy, supplies, total }.
static func haul_cost(place: String, people: int, held: int, rate: float = 1.0) -> Dictionary:
	var needed: int = people * haul_nights(place)
	var buy: int = maxi(needed - held, 0)
	var fare_total: int = haul_fare(place, rate) * people
	var supplies: int = buy * Camp.SUPPLY_COST_CREDITS
	return { "fare": fare_total, "needed": needed, "buy": buy, "supplies": supplies, "total": fare_total + supplies }


## Disconnected travellers can leave more than one crew's supplies on the books.
static func haul_stock_problem(stock: int, cost: Dictionary) -> String:
	return "Wait for a crew to come home first." if stock + int(cost["buy"]) > Camp.HELD_MOST else ""


## "" or the soft warning for a player of `lab_level` going to `place` (the band's start is its
## level): it warns and never walls (zones.md section 7.1).
static func haul_warning(place: String, lab_level: int) -> String:
	var start: int = ZoneData.band(StringName(place)).x
	if not is_long_haul(place) or start <= 0 or lab_level >= start:
		return ""
	var line: String = str(DataManager.get_value(ZoneData.TABLE, "warning/line", ZoneData.WARNING_LINE))
	return line % [SP811.integer(start), SP811.integer(lab_level), text(place + "/warn_extra")]


## The plan line the terminal shows before anyone pays: the nights and the return day and time.
static func haul_plan_line(place: String, elapsed_days: float) -> String:
	var back: float = haul_end(place, elapsed_days)
	return text("haul_plan_text") % [SP811.integer(haul_nights(place)), SP811.integer(floori(back) + 1), clock_text(back)]


## The terminal's sitter warning for a long haul booked at `elapsed_days` with `booking` the
## farm's lab sitter (LabSitter, {} when none): "" when she works every whole day the farm is left
## empty, else the words. The days left empty are the ones after the booking day up to the
## morning before the return (the return morning itself is a day at home); the booking day's
## rest is never covered, as she starts at 06:00 the next day (LabSitter.booked_day). The terminal
## warns and offers nothing else: she is booked from the dome console. No saved field.
static func haul_sitter_warning(place: String, booking: Dictionary, elapsed_days: float) -> String:
	if not is_long_haul(place):
		return ""
	var today: int = floori(elapsed_days + EPSILON_H / 24.0) + 1
	var days: int = haul_nights(place) - 1
	var bare: int = 0
	for d: int in range(today + 1, today + 1 + days):
		if not LabSitter.works_on(booking, d):
			bare += 1
	if bare == 0:
		return ""
	return text("haul_sitter_text") % [SP811.integer(bare), SP811.integer(days)]


## "" or why a long haul to `place` for `people` can't go at `elapsed_days`. The reasons come in
## this order: not a long haul, a bad party, no license, the outbound window down, no
## expedition permit, the booking hours shut (02:00 to 06:00), the wallet short (fare and the
## supplies the nights need), and no hub to land at (`hub_ready`, false while the zone has no
## hub scene). The level only warns (haul_warning).
static func haul_problem(place: String, lab_level: int, licensed: bool, credits: int, people: int, elapsed_days: float,
		hub_ready: bool, permit_level: int, permitted: bool, held: int, rate: float = 1.0) -> String:
	if not is_long_haul(place):
		return text("no_moon_text")
	if people < 1 or people > party_most():
		return text("bad_party_text") % SP811.integer(party_most())
	var license: String = license_problem(lab_level, licensed)
	if license != "":
		return license
	if not haul_open(place, elapsed_days):
		return text("moon_down_text") % haul_window_line(place, elapsed_days)
	if not permitted:
		return text("haul_no_permit_text") % [haul_name(place), SP811.integer(permit_level), SP811.integer(lab_level)]
	if TunnelRecall.closed(elapsed_days):
		return text("expedition_closed_text")
	var cost: Dictionary = haul_cost(place, people, held, rate)
	if credits < int(cost["total"]):
		return text("haul_short_text") % [haul_name(place), SP811.integer(int(cost["total"])), SP811.integer(int(cost["fare"])),
			SP811.integer(people), SP811.integer(int(cost["supplies"])), SP811.integer(int(cost["buy"])), SP811.integer(int(cost["needed"])), SP811.integer(credits)]
	if not hub_ready:
		return text("no_hub_text") % haul_name(place)
	return ""


## The recovery flight's price for `people` going home early: the fare times recovery_times
## each [PLACEHOLDER twice].
static func recovery_price(place: String, people: int) -> int:
	return haul_fare(place) * maxi(int(number("recovery_times", 2.0)), 1) * maxi(people, 0)


## What the flight takes from a wallet of `wallet` credits: { price, charged, waived }. A short
## wallet is waived (the crew takes what there is, as the 02:00 rescue does), so charged is never
## more than the wallet and the wallet never goes below 0.
static func recovery_cost(place: String, people: int, wallet: int) -> Dictionary:
	var price: int = recovery_price(place, people)
	var charged: int = clampi(wallet, 0, price)
	return { "price": price, "charged": charged, "waived": price - charged }


## When a recovery flight called at `elapsed_days` lands: 06:00 the next morning, or the return
## morning `ends_at` if that comes first.
static func recovery_landing(elapsed_days: float, ends_at: float) -> float:
	return minf(float(floori(elapsed_days + EPSILON_H / 24.0)) + 1.0, ends_at)


## The terminal's line for a recovery flight: the price, how many go, when they land, and the
## waived part when the wallet is short.
static func recovery_line(place: String, people: int, wallet: int, elapsed_days: float, ends_at: float) -> String:
	var cost: Dictionary = recovery_cost(place, people, wallet)
	var line: String = text("recovery_text") % [haul_name(place), SP811.integer(int(cost["price"])), SP811.integer(people), clock_text(recovery_landing(elapsed_days, ends_at))]
	if int(cost["waived"]) > 0:
		line += " " + text("recovery_waived_text") % [SP811.integer(wallet), SP811.integer(int(cost["waived"]))]
	return line


## "" or why the farm can't use the shuttle yet: the license is the farm's.
## Without it, the lab level says whether Vance's exam is open or still ahead.
static func license_problem(lab_level: int, licensed: bool) -> String:
	if licensed:
		return ""
	if lab_level < license_level():
		return text("not_yet_text") % [SP811.integer(lab_level), SP811.integer(license_level())]
	return text("exam_first_text")


## Why a day trip that left at `elapsed_days` would be out too late, or "": it has to be back by the
## 02:00 recall. The booking, the window line and the Book button all ask this.
static func recall_problem(moon: String, elapsed_days: float) -> String:
	var recall: float = TunnelRecall.at_hour(floori(elapsed_days) + 1, number("recall_hour", 2.0))
	if elapsed_days + trip_hours() / 24.0 > recall + EPSILON_H / 24.0:
		return text("recall_text") % [moon_name(moon), SP811.integer(roundi(trip_hours())), clock_text(recall)]
	return ""


## The first time from `elapsed_days` on that a day trip can leave: the moon's window is open and the
## trip is back before the recall. -1 when there is none in the next WINDOWS_AHEAD windows.
static func next_bookable(moon: String, elapsed_days: float) -> float:
	if not is_moon(moon):
		return -1.0
	var at: float = elapsed_days
	for i: int in WINDOWS_AHEAD:
		if not is_open(moon, at):
			at = float(next_window(moon, at)["start"])
		if recall_problem(moon, at) == "":
			return at
		# Too late today. A window that is still open at 06:00 can be used from then on.
		var dawn: float = floorf(at) + 1.0
		at = dawn if is_open(moon, dawn) else float(next_window(moon, at)["start"])
	return -1.0


## "" or why a day trip to `moon` for `people` can't go at `elapsed_days`. The
## reasons come in this order: not a moon or a bad party, no license, the moon
## down, the wallet short (fare for each person), the trip running past the 02:00
## recall, and the moon having no hub to land at (`hub_ready`).
static func trip_problem(moon: String, lab_level: int, licensed: bool, credits: int, people: int, elapsed_days: float, hub_ready: bool, rate: float = 1.0) -> String:
	if not is_moon(moon):
		return text("no_moon_text")
	if people < 1 or people > party_most():
		return text("bad_party_text") % SP811.integer(party_most())
	var license: String = license_problem(lab_level, licensed)
	if license != "":
		return license
	if not is_open(moon, elapsed_days):
		return text("moon_down_text") % window_line(moon, elapsed_days)
	if credits < fare(rate) * people:
		return text("short_text") % [moon_name(moon), SP811.integer(fare(rate) * people), SP811.integer(fare(rate)), SP811.integer(people), SP811.integer(credits)]
	var late: String = recall_problem(moon, elapsed_days)
	if late != "":
		return late
	if not hub_ready:
		return text("no_hub_text") % moon_name(moon)
	return ""


## "" or why an expedition to `moon` for `people` can't go at `elapsed_days`. The reasons
## come in this order: not Deimos, a bad party, no license, the moon down (the day trip's
## first four), no permit, no survey job taken, the booking hours shut (02:00 to 06:00),
## the window shutting before the planned return, the wallet short (fare and the
## supplies the nights need), and no hub to land at.
static func expedition_problem(moon: String, lab_level: int, licensed: bool, credits: int, people: int, elapsed_days: float,
		hub_ready: bool, permit_level: int, permitted: bool, quest_taken: bool, held: int, rate: float = 1.0) -> String:
	if not is_moon(moon):
		return text("no_moon_text")
	if moon != DEIMOS:
		return text("expedition_only_deimos_text")
	if people < 1 or people > party_most():
		return text("bad_party_text") % SP811.integer(party_most())
	var license: String = license_problem(lab_level, licensed)
	if license != "":
		return license
	if not is_open(moon, elapsed_days):
		return text("moon_down_text") % window_line(moon, elapsed_days)
	if not permitted:
		return text("expedition_no_permit_text") % [SP811.integer(permit_level), SP811.integer(lab_level)]
	if not quest_taken:
		return text("expedition_no_quest_text")
	if TunnelRecall.closed(elapsed_days):
		return text("expedition_closed_text")
	var back: float = expedition_end(elapsed_days)
	var shuts: float = closes_at(moon, elapsed_days)
	if shuts < back - EPSILON_H / 24.0:
		return text("expedition_window_text") % [SP811.integer(expedition_nights()), SP811.integer(floori(back) + 1), clock_text(back), SP811.integer(floori(shuts) + 1), clock_text(shuts)]
	var cost: Dictionary = expedition_cost(people, held, rate)
	if credits < int(cost["total"]):
		return text("expedition_short_text") % [moon_name(moon), SP811.integer(int(cost["total"])), SP811.integer(int(cost["fare"])),
			SP811.integer(people), SP811.integer(int(cost["supplies"])), SP811.integer(int(cost["buy"])), SP811.integer(int(cost["needed"])), SP811.integer(credits)]
	if not hub_ready:
		return text("no_hub_text") % moon_name(moon)
	return ""


## "" or why the shuttle's numbers in the data can't be used.
static func data_problem() -> String:
	for key: String in ["fare_credits", "license_level", "trip_hours", "recall_hour", "party_most"]:
		if typeof(DataManager.get_value(TABLE, PATH + key)) not in [TYPE_INT, TYPE_FLOAT]:
			return "shuttle '%s' is not a number." % key
	if fare() < 1 or fare() > 1000:
		return "the fare is out of range."
	if trip_hours() <= 0.0 or trip_hours() >= 24.0:
		return "a day trip must take under a day."
	if typeof(DataManager.get_value(TABLE, PATH + "expedition_nights")) not in [TYPE_INT, TYPE_FLOAT]:
		return "shuttle 'expedition_nights' is not a number."
	if int(number("expedition_nights", 0.0)) < 1 or int(number("expedition_nights", 0.0)) > 4:
		return "an expedition must last 1 to 4 nights."
	for moon: String in MOONS:
		for key: String in ["open_hours", "offset_hours"]:
			if typeof(DataManager.get_value(TABLE, PATH + moon + "/" + key)) not in [TYPE_INT, TYPE_FLOAT]:
				return "%s '%s' is not a number." % [moon, key]
		var open: float = number(moon + "/open_hours", 0.0)
		var period: float = number(moon + "/period_hours", 0.0)
		if period <= 0.0:
			if typeof(DataManager.get_value(TABLE, PATH + moon + "/shut_hours")) not in [TYPE_INT, TYPE_FLOAT]:
				return "%s has neither a period nor a shut time." % moon
			period = open + number(moon + "/shut_hours", 0.0)
		if open <= 0.0 or period <= open or number(moon + "/offset_hours", 0.0) < 0.0:
			return "%s has a window that is not sane." % moon
	return haul_data_problem()


## "" or why the long hauls' numbers in the data can't be used: every number there, the windows in
## whole days (so a leaving day's return morning always lands in the return window), a window
## narrower than its period, a stay and a fare in range, and a recovery flight that costs at
## least the fare.
static func haul_data_problem() -> String:
	if typeof(DataManager.get_value(TABLE, PATH + "recovery_times")) not in [TYPE_INT, TYPE_FLOAT] or number("recovery_times", 0.0) < 1.0:
		return "the recovery flight must cost at least the fare."
	for place: String in HAULS:
		for key: String in ["stay_nights", "fare_credits", "window_days", "period_days", "offset_days"]:
			var value: Variant = DataManager.get_value(TABLE, PATH + place + "/" + key)
			if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)):
				return "%s '%s' is not a number." % [place, key]
		for key: String in ["stay_nights", "window_days", "period_days", "offset_days"]:
			var whole: float = number(place + "/" + key, 0.0)
			if not is_equal_approx(whole, roundf(whole)):
				return "%s '%s' must be a whole number of days." % [place, key]
		var stay: float = number(place + "/stay_nights", 0.0)
		var fare_credits: float = number(place + "/fare_credits", 0.0)
		var open: float = number(place + "/window_days", 0.0)
		if stay < 1.0 or stay > 7.0:
			return "%s must stay 1 to 7 nights." % place
		if fare_credits < 1.0 or fare_credits > 5000.0:
			return "%s has a fare that is out of range." % place
		if open < 1.0 or number(place + "/period_days", 0.0) <= open or number(place + "/offset_days", 0.0) < 0.0:
			return "%s has a window that is not sane." % place
		if text(place + "/warn_extra") == "":
			return "%s has no level warning words." % place
	return ""


## True if a player at `where` (the farm's x, y, z; null when unknown) is near enough
## to the terminal. `slack` is what the host allows beyond REACH_M for a late pose.
static func terminal_near(where: Variant, slack: float = 0.0) -> bool:
	if not where is Vector3:
		return false
	var at: Vector3 = where
	return Vector2(TERMINAL_AT.x - at.x, TERMINAL_AT.y - at.z).length() <= REACH_M + slack


## The scene a screen that shows `current` must go to for the host's `trip` (the entry of
## the synced shuttle_trips for this player, or null): the moon's hub when they are on a
## trip but their screen is still the farm or the dome, else "". A screen follows the
## host's word, not the answer to its booking (that answer can be lost).
static func hub_to_join(trip: Variant, current: String) -> String:
	if not trip is Dictionary or not current in [SceneSwitcher.FARM_SCENE, SceneSwitcher.DOME_SCENE]:
		return ""
	return ZoneData.hub_scene(StringName(str((trip as Dictionary).get("moon", ""))))
