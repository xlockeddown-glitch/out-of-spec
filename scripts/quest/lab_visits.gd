class_name LabVisits
extends RefCounted
## You are the auditors now (slice 1200). Once the farm has passed the master audit, a small lab
## asks the pair every ten days to look it over. Each takes a clipboard and half the room, four
## instruments each. Then they compare their lists, say whether two certificates share a number,
## and sign.
##
## What is wrong in a visit comes from the world seed and the visit's number alone, so every screen
## works it out for itself and a reopened visit is the same one. Nothing in it is a secret: it can
## all be seen in the room. The instruments are only pictures. None is ever one of farm.sensors,
## and nothing here reads or writes one.
##
## One saved dictionary on the farm, `lab_visits`, kept and synced inside gem_state because SAVED_LATER
## may not grow:
##   next  the day the next lab asks    n     how many have asked so far    seen  the labs that have
##   open  {} or { place, n, day, hold, marks, pair, signed, rev }
##   last  {} or { place, n, day, marks, pair, paid, xp }, for reading the answer again
## Numbers and lines: data/lab_visits.json.

const TABLE: StringName = &"lab_visits"
const KEY: String = "@lab_visits"
const XP_SOURCE: String = "lab_visit"
const UNITS: int = 8
const HALF: int = 4
const SIDES: Array[String] = ["left", "right"]
## What one can write next to an instrument: nothing wrong, or the paper the trouble is on.
const PARTS: Array[String] = ["ok", "sticker", "cert", "book", "use"]
const JOBS: Array[String] = ["take", "mark", "pair", "sign", "leave"]
const NONE: String = "none"
## Every kind of mistake, and the papers it may be written under. The order is part of the seed.
const FAULTS: Dictionary = {
	"expired": ["sticker"], "no_sticker": ["sticker"], "wrong_sticker": ["sticker"],
	"no_cert": ["cert"], "wrong_cert": ["cert"], "no_give": ["cert"],
	"range": ["cert", "use", "book"],
	"no_unit": ["book"], "scribble": ["book"], "no_name": ["book"], "ahead": ["book"],
	"draft": ["use"], "heat": ["use"], "level": ["use"], "worn": ["use"], "dropped": ["use"],
}
## These only happen to an instrument that lists them in `can`. Range needs an `over`.
const ONLY_SOME: Array[String] = ["draft", "heat", "level", "worn"]
## Coprime with the number of kinds, so every visit draws another set.
const WINDOW_STEP: int = 5
const DEFAULTS: Dictionary = { "EVERY_DAYS": 10.0, "FIRST_AFTER": 2.0, "PAY_CR": 400.0, "MISS": 0.1, "WRONG_PART": 0.05,
	"FLOOR": 0.6, "FAULTS": 4.0, "WINDOW": 5.0, "PAIR_SHARE": 0.5 }
const OPEN_KEYS: Array[String] = ["place", "n", "day", "hold", "marks", "pair", "signed", "rev"]
const LAST_KEYS: Array[String] = ["place", "n", "day", "marks", "pair", "paid", "xp"]
const MOST: int = 1000000000


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, DEFAULTS[key])


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, "lines/" + key, ""))


static func text(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func places() -> Array:
	return DataManager.get_value(TABLE, "places", [])


static func place(id: String) -> Dictionary:
	for row: Dictionary in places():
		if row.id == id:
			return row
	return {}


# --- When a lab asks -------------------------------------------------------------------------

static func begin(next_day: int) -> Dictionary:
	return { "next": next_day, "n": 0, "seen": [] as Array[String], "open": {}, "last": {} }


static func open_visit(farm: Node) -> Dictionary:
	return farm.lab_visits.get("open", {})


static func last_visit(farm: Node) -> Dictionary:
	return farm.lab_visits.get("last", {})


## Whether the farm can get to this lab at all.
static func can_go(farm: Node, row: Dictionary) -> bool:
	if row.has("moon"):
		return farm.shuttle_licensed
	return BurrowCase.ORDER.find(farm.burrow_end_state.get("stage", "none")) >= BurrowCase.ORDER.find("met")


## Host: every morning. One request at a time, and it waits as long as it has to.
static func dawn(farm: Node, day: int) -> void:
	if FarmCommands.guest or not farm.master_audit_passed:
		return
	if farm.lab_visits.is_empty():
		farm.lab_visits = begin(maxi(int(farm.master_audit.get("passed_day", day)) + int(num("FIRST_AFTER")), 1))
	var state: Dictionary = farm.lab_visits
	state.next = mini(state.next, day + int(num("EVERY_DAYS")))  # No save may put the next request out of reach.
	if not state.open.is_empty() or day < state.next:
		return
	var row: Dictionary = _next_place(farm)
	if row.is_empty():
		return  # Neither lab can be reached yet. It is looked at again tomorrow.
	state.n += 1
	var blank: Array[String] = []
	blank.resize(UNITS)
	blank.fill("")
	state.open = { "place": row.id, "n": state.n, "day": 0, "hold": { "left": "", "right": "" }, "marks": blank, "pair": "",
		"signed": [] as Array[String], "rev": 0 }
	farm.post_phone(("%s: %s" % [row.phone_name, row.phone_again if row.id in state.seen else row.phone_first]).format({ "pay": SP811.integer(int(num("PAY_CR"))) }))
	if row.id not in state.seen:
		state.seen.append(row.id)
	farm.gem_pouch_changed.emit()


## The labs take turns. The world seed says which one starts.
static func _next_place(farm: Node) -> Dictionary:
	var rows: Array = places().filter(func(row: Dictionary) -> bool: return can_go(farm, row))
	if rows.is_empty():
		return {}
	var before: String = last_visit(farm).get("place", "")
	var at: int = rows.find_custom(func(row: Dictionary) -> bool: return row.id == before)
	return rows[posmod(farm.world_seed, rows.size()) if at < 0 else (at + 1) % rows.size()]


# --- What is in the room ----------------------------------------------------------------------

static func _rng(words: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = words.sha256_text().left(15).hex_to_int()
	return rng


static func _shuffled(list: Array, rng: RandomNumberGenerator) -> Array:
	var out: Array = list.duplicate()
	for i: int in range(out.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var held: Variant = out[i]
		out[i] = out[j]
		out[j] = held
	return out


static func fits(unit: Dictionary, fault: String) -> bool:
	if fault == "range":
		return unit.has("over")
	return fault not in ONLY_SOME or fault in unit.get("can", [])


## The kinds of mistake in visit `n`: a window on the seed's own order of them, moved on each time.
static func kinds(world_seed: int, n: int, row: Dictionary) -> Array[String]:
	var order: Array = _shuffled(FAULTS.keys(), _rng("lab visits %d" % world_seed))
	var out: Array[String] = []
	var at: int = WINDOW_STEP * n
	for i: int in int(num("WINDOW")):
		var kind: String = order[posmod(at + i, order.size())]
		if out.size() < int(num("FAULTS")) and row.units.any(func(unit: Dictionary) -> bool: return fits(unit, kind)):
			out.append(kind)
	return out


## Puts kinds[at..] on instruments, at most two in each half. Tries again when one has no place left.
static func _put(row: Dictionary, todo: Array[String], at: int, order: Array, on: Dictionary) -> bool:
	if at == todo.size():
		return true
	for i: int in order:
		var half: int = int(i >= HALF)
		if on.has(i) or not fits(row.units[i], todo[at]) or on.keys().filter(func(k: int) -> bool: return int(k >= HALF) == half).size() >= 2:
			continue
		on[i] = todo[at]
		if _put(row, todo, at + 1, order, on):
			return true
		on.erase(i)
	return false


## Visit `n` at a place, as it stands on `day`: { place, n, day, units, pair }. A unit is its row in
## the data with `fault` ("" for none), `sticker`, `cert`, `book` and `used` as they lie there. pair
## is "none", or the two that share a certificate number, as "2-5".
static func room(world_seed: int, n: int, place_id: String, day: int) -> Dictionary:
	var row: Dictionary = place(place_id)
	var rng: RandomNumberGenerator = _rng("lab visit %d %d %s" % [world_seed, n, place_id])
	var order: Array = _shuffled(range(UNITS), rng)
	var on: Dictionary = {}
	_put(row, kinds(world_seed, n, row), 0, order, on)
	var fine: Array = order.filter(func(i: int) -> bool: return not on.has(i))
	var numbers: Array[String] = []
	while numbers.size() < UNITS:
		var made: String = "C-%d" % rng.randi_range(1000, 9999)
		if made not in numbers:
			numbers.append(made)
	var pair: String = NONE
	if rng.randf() < num("PAIR_SHARE"):
		var a: Array = fine.filter(func(i: int) -> bool: return i < HALF)
		var b: Array = fine.filter(func(i: int) -> bool: return i >= HALF)
		if not a.is_empty() and not b.is_empty():
			pair = "%d-%d" % [a[0], b[0]]
			numbers[b[0]] = numbers[a[0]]
	# Two that only look wrong: a date that is close, and a number that was crossed out properly.
	var soon: int = fine[fine.size() - 1]
	var struck: int = fine[fine.size() - 2]
	var units: Array[Dictionary] = []
	for i: int in UNITS:
		units.append(_unit(row, i, on.get(i, ""), numbers[i], day, rng, i == soon, i == struck))
	return { "place": place_id, "n": n, "day": day, "units": units, "pair": pair }


static func _unit(row: Dictionary, i: int, fault: String, number: String, day: int, rng: RandomNumberGenerator, soon: bool, struck: bool) -> Dictionary:
	var unit: Dictionary = row.units[i].duplicate(true)
	# Always the same number of draws, so one instrument's mistake never changes the next one.
	var late: int = rng.randi_range(3, 40)
	var ahead: int = rng.randi_range(25, 170)
	var near: int = rng.randi_range(1, 3)
	var stray: String = row.strays[rng.randi_range(0, row.strays.size() - 1)]
	var by: String = row.initials[rng.randi_range(0, row.initials.size() - 1)]
	var fell: int = maxi(day - rng.randi_range(4, 12), 1)
	var off: float = (1 if rng.randf() < 0.5 else -1) * rng.randi_range(3, 9) * pow(10.0, -float(unit.dec))
	unit.fault = fault
	unit.soon = soon
	unit.struck = struck
	unit.fell_day = fell
	unit.sticker = {} if fault == "no_sticker" else {
		"no": stray if fault == "wrong_sticker" else unit.no,
		"due": maxi(day - late, 1) if fault == "expired" else day + (near if soon else ahead),
	}
	unit.cert = {} if fault == "no_cert" else {
		"no": stray if fault == "wrong_cert" else unit.no,
		"number": number,
		"span": value(unit, unit.lo, true) if unit.lo == unit.hi else "%s to %s" % [value(unit, unit.lo, true), value(unit, unit.hi, true)],
		"give": "" if fault == "no_give" else "%s %s" % [SP811.number(unit.give, int(unit.gdec)), unit.unit],
	}
	var read: float = unit.over if fault == "range" else unit.read
	unit.book = {
		"day": day + 1 if fault == "ahead" else maxi(day - 1, 1),
		"words": bare(unit, read) if fault == "no_unit" else value(unit, read),
		"old": value(unit, read + off) if struck or fault == "scribble" else "",
		"blot": fault == "scribble",
		"by": "" if fault == "no_name" else by,
	}
	unit.used = { "how": unit.use, "where": unit.spot }
	match fault:
		"range":
			unit.used.how = unit.over_use
		"worn":
			unit.used = { "how": unit.worn_use, "where": "The other ones are compared with it, too." }
		"draft":
			unit.used.where = "It stands right under the air vent. The paper next to it keeps moving."
		"heat":
			unit.used.where = "It hangs right beside the %s, and the %s is on." % [unit.warm, unit.warm]
		"level":
			unit.used.where = "It stands on a slope. The bubble is outside its ring."
		"dropped":
			unit.used.where = "A note is taped to it: “%s on Day %s. Still in use.”" % [unit.fell, SP811.integer(fell)]
	return unit


static func bare(unit: Dictionary, amount: float) -> String:
	return SP811.number(amount, int(unit.dec))


## An amount with its unit. A whole one on a certificate goes without decimals.
static func value(unit: Dictionary, amount: float, whole: bool = false) -> String:
	return "%s %s" % [SP811.number(amount, 0 if whole else int(unit.dec)), unit.unit]


## What was wrong with it, in plain words.
static func fact(unit: Dictionary, day: int) -> String:
	if unit.fault == "":
		return ""
	return text("facts/" + unit.fault).format({
		"no": unit.no, "today": SP811.integer(day), "tomorrow": SP811.integer(day + 1), "due": SP811.integer(unit.sticker.get("due", 0)),
		"other": unit.cert.get("no", "") if unit.fault == "wrong_cert" else unit.sticker.get("no", ""),
		"hi": value(unit, unit.hi, true), "over": value(unit, unit.get("over", 0.0)), "bare": unit.book.words,
		"warm": unit.get("warm", ""), "job": unit.get("job", ""), "fell": unit.fell, "fell_day": SP811.integer(unit.fell_day),
	})


# --- How it went -------------------------------------------------------------------------------

static func pair_of(words: String) -> Array[int]:
	var out: Array[int] = []
	for part: String in words.split("-"):
		if part.is_valid_int():
			out.append(part.to_int())
	if out.size() != 2:
		out.clear()
	return out


static func is_pair(words: String) -> bool:
	var two: Array[int] = pair_of(words)
	return not two.is_empty() and two[0] >= 0 and two[0] < HALF and two[1] >= HALF and two[1] < UNITS and words == "%d-%d" % two


## found, noticed (the right one, for another reason), missed, false (it was in order) or "".
static func verdict(unit: Dictionary, mark: String, paired: bool) -> String:
	if unit.fault != "":
		if mark in FAULTS[unit.fault]:
			return "found"
		return "missed" if mark == "ok" else "noticed"
	return "" if mark == "ok" or (paired and mark == "cert") else "false"


## The answer to a signed list: { share, rows, found, faults }. A row is { unit, verdict, fact, says,
## extra }. The certificate numbers are the last row, with unit -1.
static func answer(world_seed: int, visit: Dictionary) -> Dictionary:
	var made: Dictionary = room(world_seed, visit.n, visit.place, visit.day)
	var says: Dictionary = place(visit.place).says
	var two: Array[int] = pair_of(made.pair)
	var share: float = 1.0
	var rows: Array[Dictionary] = []
	var found: int = 0
	var faults: int = 0
	for i: int in UNITS:
		var unit: Dictionary = made.units[i]
		var got: String = verdict(unit, visit.marks[i], i in two)
		faults += int(unit.fault != "")
		found += int(got == "found" or got == "noticed")
		if got == "missed" or got == "false":
			share -= num("MISS")
		elif got == "noticed":
			share -= num("WRONG_PART")
		if got == "":
			continue
		var extra: String = ""
		if got == "false":
			extra = line("fine")
			if visit.marks[i] == "sticker" and unit.soon:
				extra = line("soon").format({ "due": SP811.integer(unit.sticker.due), "today": SP811.integer(visit.day) })
			elif visit.marks[i] == "book" and unit.struck:
				extra = line("struck")
		rows.append({ "unit": i, "verdict": got, "fact": fact(unit, visit.day), "says": says.get(unit.fault, ""), "extra": extra })
	if not two.is_empty():
		faults += 1
		var right: bool = visit.pair == made.pair
		found += int(right)
		rows.append({ "unit": -1, "verdict": "found" if right else "missed", "says": says.pair, "extra": line("pair_wrong") if not right and visit.pair != NONE else "",
			"fact": text("facts/pair").format({ "a": made.units[two[0]].name, "b": made.units[two[1]].name.to_lower(), "cert": made.units[two[0]].cert.number }) })
	elif visit.pair != NONE:
		rows.append({ "unit": -1, "verdict": "false", "says": "", "fact": "", "extra": line("pair_false") })
	if visit.pair != made.pair:
		share -= num("MISS")
	return { "share": clampf(share, num("FLOOR"), 1.0), "rows": rows, "found": found, "faults": faults }


# --- The one command ---------------------------------------------------------------------------

static func _reply(ok: bool, said: String, done: bool = false) -> Dictionary:
	return { "ok": ok, "line": said, "done": done }


## Whether `who` stands at the door of this lab. The host's own view, never the sender's word.
static func is_near(farm: Node, who: String, row: Dictionary) -> bool:
	if who == "" or who not in farm.players_present():
		return false
	var walkers: Node = farm._walkers()
	if row.has("moon"):
		var moon: String = row.moon
		var pose: Array = walkers.moon_poses(moon).get(who, [])
		var trip: Dictionary = farm.shuttle_trips.get(who, {})
		if farm.place_of(who) != moon or farm.depth_of(who) != 0 or walkers.is_riding(who) or trip.get("moon") != moon \
				or trip.get("ends_at", 0.0) <= GameClock.elapsed_days or not walkers.is_pose(pose):
			return false
		var at: Vector3 = walkers.spot(pose)
		return Vector2(at.x - row.spot[0], at.z - row.spot[1]).length() <= row.reach
	if farm.robots.has(who) or not walkers.is_in_area(who, BurrowEnd.ID):
		return false
	var stands: Vector3 = walkers.spot(walkers.in_area[who].pose)
	var door: Vector3 = WalkArea.get_area(BurrowEnd.ID).cell_to_world(BurrowEnd.CELLS[row.station])
	return Vector2(stands.x - door.x, stands.z - door.z).length() <= WalkArea.REACH_M


static func has_board(visit: Dictionary, who: String) -> bool:
	return who != "" and who in visit.hold.values()


static func is_looked_over(visit: Dictionary) -> bool:
	return not "" in visit.marks


static func do_step(farm: Node, who: String, job: String, visit: int, unit: int, pick: String) -> Dictionary:
	if FarmCommands.guest:
		return _reply(false, line("not_host"))
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return _reply(false, line("players_only"))
	if job not in JOBS:
		return _reply(false, line("no_such"))
	var open: Dictionary = open_visit(farm)
	if open.is_empty() or open.n != visit:
		# A late press on a list that is already signed is answered and changes nothing.
		var over: bool = job in ["sign", "leave"] and last_visit(farm).get("n", 0) == visit
		return _reply(over, line("signed") if over else line("late"), over)
	if job == "leave":
		return _leave(farm, open, who)
	var row: Dictionary = place(open.place)
	if not is_near(farm, who, row):
		return _reply(false, line("too_far"))
	if job == "take":
		return _take(farm, open, who, row, pick)
	if not has_board(open, who):
		return _reply(false, line("need_board"))
	var all: bool = is_looked_over(open)
	match job:
		"mark":
			if unit < 0 or unit >= UNITS or pick not in PARTS:
				return _reply(false, line("no_such"))
			if not all and open.hold[SIDES[int(unit >= HALF)]] != who:
				return _reply(false, line("not_your_half"))
			if open.marks[unit] != pick:
				open.marks[unit] = pick
				_rewritten(farm, open)
			return _reply(true, line("marked"))
		"pair":
			if not all:
				return _reply(false, line("not_all"))
			if pick != NONE and not is_pair(pick):
				return _reply(false, line("no_such"))
			if open.pair != pick:
				open.pair = pick
				_rewritten(farm, open)
			return _reply(true, line("paired"))
	if not all or open.pair == "":
		return _reply(false, line("not_all"))
	if unit != open.rev:
		return _reply(false, line("changed"))
	if who not in open.signed:
		open.signed.append(who)
		farm.gem_pouch_changed.emit()
	var waiting: bool = _holders(farm, open, row).any(func(id: String) -> bool: return id not in open.signed)
	if waiting:
		return _reply(true, line("signed_wait"))
	var alone: bool = open.signed.size() == 1
	_settle(farm, open, who)
	return _reply(true, line("signed_alone" if alone else "signed"), true)


## A list that changed has to be signed again.
static func _rewritten(farm: Node, open: Dictionary) -> void:
	open.rev += 1
	open.signed.clear()
	farm.gem_pouch_changed.emit()


static func _take(farm: Node, open: Dictionary, who: String, row: Dictionary, side: String) -> Dictionary:
	if side not in SIDES:
		return _reply(false, line("no_such"))
	var other: String = open.hold[SIDES[1 - SIDES.find(side)]]
	var holder: String = open.hold[side]
	if holder == who:
		return _reply(true, line("taken"))
	# One who walked off gives it up, and so does one who has both.
	if holder != "" and holder != other and is_near(farm, holder, row):
		return _reply(false, line("board_taken"))
	open.hold[side] = who
	if open.day == 0:
		open.day = GameClock.get_day_index()
	farm.gem_pouch_changed.emit()
	return _reply(true, line("taken"))


## Those who still stand here with a clipboard.
static func _holders(farm: Node, open: Dictionary, row: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id: String in open.hold.values():
		if id != "" and id not in out and is_near(farm, id, row):
			out.append(id)
	return out


## Puts a clipboard down. Its marks stay, and so does a signature. When the other one has already
## signed, nobody is left to wait for.
static func _leave(farm: Node, open: Dictionary, who: String) -> Dictionary:
	if not has_board(open, who):
		return _reply(true, line("left"))
	for side: String in SIDES:
		if open.hold[side] == who:
			open.hold[side] = ""
	var still: Array[String] = _holders(farm, open, place(open.place))
	if not still.is_empty() and still.all(func(id: String) -> bool: return id in open.signed):
		_settle(farm, open, still[0])
		return _reply(true, line("left"), true)
	farm.gem_pouch_changed.emit()
	return _reply(true, line("left"))


## Pays once: the visit is closed in the same step.
static func _settle(farm: Node, open: Dictionary, who: String) -> void:
	var state: Dictionary = farm.lab_visits
	var share: float = answer(farm.world_seed, open).share
	var paid: int = roundi(num("PAY_CR") * share)
	var xp: int = farm.lab_xp
	state.open = {}
	state.next = GameClock.get_day_index() + int(num("EVERY_DAYS"))
	farm.add_credits(paid)
	farm._award_lab_xp(XP_SOURCE, who, share)
	state.last = { "place": open.place, "n": open.n, "day": open.day, "marks": open.marks, "pair": open.pair, "paid": paid, "xp": farm.lab_xp - xp }
	farm.gem_pouch_changed.emit()


# --- The save ----------------------------------------------------------------------------------

static func _whole(raw: Variant, least: int) -> bool:
	return raw is int and raw >= least and raw <= MOST


static func _marks_ok(raw: Variant, done: bool) -> bool:
	return raw is Array and raw.size() == UNITS and raw.all(func(mark: Variant) -> bool: return mark is String and (mark in PARTS or mark == "" and not done))


static func _pair_ok(raw: Variant, done: bool) -> bool:
	return raw is String and (raw == NONE or is_pair(raw) or raw == "" and not done)


## "" when a saved `lab_visits` can be used.
static func problem(raw: Variant) -> String:
	const BAD: String = "are not valid."
	if not raw is Dictionary:
		return BAD
	if raw.is_empty():
		return ""
	if raw.size() != 5 or not raw.has_all(["next", "n", "seen", "open", "last"]) or not _whole(raw.next, 0) or not _whole(raw.n, 0) \
			or not raw.seen is Array or not raw.seen.all(func(id: Variant) -> bool: return id is String) or not raw.open is Dictionary or not raw.last is Dictionary:
		return BAD
	var open: Dictionary = raw.open
	if not open.is_empty():
		if open.size() != OPEN_KEYS.size() or not open.has_all(OPEN_KEYS) or not open.place is String or place(open.place).is_empty() or not _whole(open.n, 1) or open.n != raw.n \
				or not _whole(open.day, 0) or not _whole(open.rev, 0) or not _marks_ok(open.marks, false) or not _pair_ok(open.pair, false) \
				or not open.signed is Array or not open.signed.all(func(id: Variant) -> bool: return id is String) \
				or not open.hold is Dictionary or open.hold.size() != 2 or not open.hold.has_all(SIDES) or not open.hold.values().all(func(id: Variant) -> bool: return id is String):
			return BAD
		if open.day == 0 and open.marks.any(func(mark: String) -> bool: return mark != ""):
			return BAD
	var last: Dictionary = raw.last
	if not last.is_empty() and (last.size() != LAST_KEYS.size() or not last.has_all(LAST_KEYS) or not last.place is String or place(last.place).is_empty() or not _whole(last.n, 1) or last.n > raw.n \
			or not _whole(last.day, 1) or last.day > raw.next or not _whole(last.paid, 0) or not _whole(last.xp, 0) or not _marks_ok(last.marks, true) or not _pair_ok(last.pair, true)):
		return BAD
	return ""
