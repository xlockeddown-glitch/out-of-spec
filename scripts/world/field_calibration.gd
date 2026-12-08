class_name FieldCalibration
extends RefCounted
## A calibration made out in a zone (slice 218), for the `field_calibrated` quest check.
## GameState keeps `field_calibrations`: player id -> zone id -> { "depth": int, "at": float },
## the latest in each zone. `at` is GameClock.elapsed_days. Pure rules, nothing here is sent.
## The farm and the dome are not the field. Old saves have none.

## A save holds no more players than this [ASSUMPTION]: a farm remembers GameState.MAX_KNOWN_GUESTS guests and the host.
const MAX_PLAYERS: int = 65
const DEPTH: String = "depth"
const AT: String = "at"


## True if a calibration can be made in `zone`: a zone a player can be in, not the farm or the
## dome. A moon refuses the bench, so on a moon only Phobos has one (the Larder wing's), and a
## long haul has none.
static func can_record(zone: String) -> bool:
	if zone == "" or zone == ZonePresence.FARM or zone == ZonePresence.DOME:
		return false
	if not ZoneData.is_playable(StringName(zone)) or Shuttle.is_long_haul(zone):
		return false
	return not Shuttle.is_moon(zone) or zone == Shuttle.PHOBOS


## Records a calibration by `who` in `zone` at `depth` and `at` into `table` (the latest one
## in a zone replaces the one before). False when it is not a field calibration.
static func note(table: Dictionary, who: String, zone: String, depth: int, at: float) -> bool:
	if who == "" or not can_record(zone) or not is_finite(at) or at < 0.0:
		return false
	var mine: Variant = table.get(who)
	if not mine is Dictionary:
		mine = {}
		table[who] = mine
	(mine as Dictionary)[zone] = { DEPTH: maxi(depth, 0), AT: at }
	return true


## Whether `entry` is whole: a depth and a time that mean something.
static func entry_ok(entry: Variant) -> bool:
	if not entry is Dictionary:
		return false
	var depth: Variant = (entry as Dictionary).get(DEPTH)
	var at: Variant = (entry as Dictionary).get(AT)
	if typeof(depth) != TYPE_INT or typeof(at) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	return depth >= 0 and is_finite(float(at)) and float(at) >= 0.0


## Whether a player's calibration in `zone` (any zone with "") was made in the current cycle
## of `moon`: no window of it has started between then and `now`. A malformed entry is
## skipped, not the ones around it.
static func is_current(table: Variant, who: String, zone: String, moon: String, now: float) -> bool:
	if not table is Dictionary or not Shuttle.is_moon(moon) or not is_finite(now):
		return false
	var mine: Variant = (table as Dictionary).get(who)
	if not mine is Dictionary:
		return false
	for place: Variant in mine:
		if not place is String or (zone != "" and place != zone) or not can_record(place):
			continue
		var entry: Variant = (mine as Dictionary)[place]
		if not entry_ok(entry):
			continue
		var at: float = float(entry[AT])
		# Shuttle's own convention: a window is open from EPSILON_H before its start, so one
		# made at a start belongs to that window's cycle, and the next start counts as begun
		# when is_open() says so.
		if at <= now and float(Shuttle.next_window(moon, at)["start"]) * 24.0 > now * 24.0 + Shuttle.EPSILON_H:
			return true
	return false


## Why a saved `field_calibrations` can't be, or "".
static func problem(table: Variant) -> String:
	if not table is Dictionary:
		return "'field_calibrations' is not a dictionary."
	if (table as Dictionary).size() > MAX_PLAYERS:
		return "'field_calibrations' has too many players."
	for who: Variant in table:
		if not who is String or who == "" or not table[who] is Dictionary:
			return "'field_calibrations' has an entry that is not a player's list."
		for zone: Variant in table[who]:
			if not zone is String or not can_record(zone):
				return "'field_calibrations' has a zone nobody can calibrate in."
			var entry: Variant = table[who][zone]
			if not entry_ok(entry) or (entry as Dictionary).size() != 2:
				return "'field_calibrations' has a bad calibration."
			# The Larder wing is on Phobos's deck, which the place table does not have.
			var on_deck: bool = zone == PhobosDepth.ZONE and entry[DEPTH] == PhobosDepth.DEPTH
			if not on_deck and ZonePresence.place_problem(zone, int(entry[DEPTH])) != "":
				return "'field_calibrations' has a depth the zone does not have."
	return ""
