extends RefCounted
## "You are the auditors now" (slice 1200): when a lab asks, what is wrong in its room, how the two
## lists become one, the pay and the save.

const Base: GDScript = preload("res://tests/test_form_t4.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SEEDS: int = 60
const VISITS: int = 12

var _base: Base = Base.new()


## A farm on day 30 that passed the master audit on day 28, with Burrow End's door open to it.
func _with_farm(body: Callable) -> String:
	return _base._with_farm(func(farm: Node) -> String:
		Base.set_day(30)
		pass_audit(farm, 28)
		farm.burrow_end_state = BurrowCase.clean()
		farm.burrow_end_state.merge({ "stage": "met", "day": 20, "hatched": ["curlyhair"] }, true)
		return body.call(farm))


static func pass_audit(farm: Node, day: int) -> void:
	farm.master_audit_passed = true
	farm.master_audit = { "status": "passed", "start_day": maxi(day - 3, 0), "days_done": GameState.MASTER_AUDIT_MORNINGS, "cooldown_until": 0, "passed_day": day }


static func at_door(farm: Node, who: String, station: String = "back_room") -> void:
	var at: Vector3 = WalkArea.get_area(BurrowEnd.ID).cell_to_world(BurrowEnd.CELLS[station])
	farm._walkers().in_area[who] = { "area": BurrowEnd.ID, "pose": [at.x, at.y, at.z, 0.0, 0.0] }


## The list with nothing wrong on it.
static func best(farm: Node) -> Array[String]:
	var open: Dictionary = LabVisits.open_visit(farm)
	var out: Array[String] = []
	for unit: Dictionary in LabVisits.room(farm.world_seed, open.n, open.place, maxi(open.day, GameClock.get_day_index())).units:
		out.append("ok" if unit.fault == "" else LabVisits.FAULTS[unit.fault][0])
	return out


static func best_pair(farm: Node) -> String:
	var open: Dictionary = LabVisits.open_visit(farm)
	return LabVisits.room(farm.world_seed, open.n, open.place, maxi(open.day, 1)).pair


func _do(farm: Node, job: String, unit: int = 0, pick: String = "", who: String = HOST) -> Dictionary:
	return farm.lab_visit_step(job, LabVisits.open_visit(farm).get("n", farm.lab_visits.get("n", 0)), unit, pick, who)


## Both halves, every mark and the numbers, by one player.
func _write(farm: Node, marks: Array[String], pair: String) -> String:
	for side: String in LabVisits.SIDES:
		if not _do(farm, "take", 0, side).ok:
			return "The %s clipboard was not taken." % side
	for i: int in marks.size():
		var said: Dictionary = _do(farm, "mark", i, marks[i])
		if not said.ok:
			return "Mark %d: %s" % [i, said]
	var paired: Dictionary = _do(farm, "pair", 0, pair)
	return "" if paired.ok else str(paired)


func _sign(farm: Node, who: String = HOST) -> Dictionary:
	return _do(farm, "sign", LabVisits.open_visit(farm).get("rev", 0), "", who)


## What somebody finds who only reads what lies in the room, and never the answer.
func _seen(unit: Dictionary, row: Dictionary, day: int) -> Array[String]:
	var out: Array[String] = []
	if unit.sticker.is_empty():
		out.append("no_sticker")
	elif unit.sticker.no != unit.no:
		out.append("wrong_sticker")
	elif unit.sticker.due < day:
		out.append("expired")
	if unit.cert.is_empty():
		out.append("no_cert")
	else:
		if unit.cert.no != unit.no:
			out.append("wrong_cert")
		if unit.cert.give == "":
			out.append("no_give")
	if not unit.book.words.ends_with(" " + unit.unit):
		out.append("no_unit")
	if unit.book.blot:
		out.append("scribble")
	if unit.book.by == "":
		out.append("no_name")
	if unit.book.day > day:
		out.append("ahead")
	if absf(unit.book.words.to_float()) > 0.0 and unit.has("over") and unit.book.words.begins_with(SP811.number(unit.over, int(unit.dec))):
		out.append("range")
	if unit.used.where != row.spot and unit.used.how == row.use:
		for word: Array in [["air vent", "draft"], ["slope", "level"], ["A note is taped", "dropped"], ["hangs right beside", "heat"]]:
			if word[0] in unit.used.where:
				out.append(word[1])
	elif unit.used.how == row.get("worn_use", "-"):
		out.append("worn")
	return out


func test_every_mistake_can_be_seen_and_nothing_else_looks_like_one() -> String:
	var met: Dictionary = {}
	for place: Dictionary in LabVisits.places():
		if place.units.size() != LabVisits.UNITS:
			return "%s needs %d instruments." % [place.id, LabVisits.UNITS]
		for world_seed: int in SEEDS:
			for n: int in range(1, VISITS + 1):
				var day: int = 20 + n * 10
				var made: Dictionary = LabVisits.room(world_seed, n, place.id, day)
				var halves: Array[int] = [0, 0]
				for i: int in LabVisits.UNITS:
					var unit: Dictionary = made.units[i]
					var want: Array[String] = []
					if unit.fault != "":
						want.append(unit.fault)
						met[unit.fault] = met.get(unit.fault, 0) + 1
						halves[int(i >= LabVisits.HALF)] += 1
						if LabVisits.fact(unit, day) == "" or "{" in LabVisits.fact(unit, day) or place.says.get(unit.fault, "") == "":
							return "%s has no words for %s: %s" % [place.id, unit.fault, LabVisits.fact(unit, day)]
					var seen: Array[String] = _seen(unit, place.units[i], day)
					if seen != want:
						return "%s seed %d visit %d, %s: in the room %s, in the answer %s." % [place.id, world_seed, n, unit.name, seen, want]
				if halves[0] + halves[1] != int(LabVisits.num("FAULTS")) or halves.max() > 2:
					return "%s seed %d visit %d has %s mistakes." % [place.id, world_seed, n, halves]
				var same: Array[String] = []
				for a: int in LabVisits.HALF:
					for b: int in range(LabVisits.HALF, LabVisits.UNITS):
						if made.units[a].cert.get("number", "a") == made.units[b].cert.get("number", "b"):
							same.append("%d-%d" % [a, b])
				if same != ([] as Array[String] if made.pair == LabVisits.NONE else [made.pair] as Array[String]):
					return "The shared number is %s, the answer says %s." % [same, made.pair]
	for fault: String in LabVisits.FAULTS:
		if not met.has(fault):
			return "%s never happens." % fault
	return ""


## The range of a certificate holds everything the unit is used for, except in the one mistake.
func test_the_numbers_are_true() -> String:
	for place: Dictionary in LabVisits.places():
		for unit: Dictionary in place.units:
			if unit.read < unit.lo or unit.read > unit.hi or unit.give <= 0.0:
				return "%s: %s" % [place.id, unit]
			if unit.has("over") and unit.over <= unit.hi:
				return "%s's reading outside the range is inside it." % unit.name
			if unit.has("worn_use") != ("worn" in unit.get("can", [])):
				return "%s: only a reference can be worn by daily use." % unit.name
	return ""


## A reference has to fit what is compared with it: a weight inside every scale's range and truer than
## the scale, a thermometer or pressure gauge over the whole range of the others.
func test_a_reference_fits_what_it_checks() -> String:
	for place: Dictionary in LabVisits.places():
		for reference: Dictionary in place.units.filter(func(unit: Dictionary) -> bool: return unit.get("ref", false)):
			var checked: int = 0
			for unit: Dictionary in place.units:
				if unit.get("ref", false) or unit.unit != reference.unit:
					continue
				checked += 1
				var one: bool = reference.lo == reference.hi
				if one and (reference.lo < unit.lo or reference.hi > unit.hi) or not one and (reference.lo > unit.lo or reference.hi < unit.hi):
					return "%s: %s can't check %s from %s to %s." % [place.id, reference.no, unit.no, unit.lo, unit.hi]
				if reference.give * 3.0 > unit.give:
					return "%s: %s is no truer than %s." % [place.id, reference.no, unit.no]
			if checked == 0:
				return "%s checks nothing." % reference.no
	return ""


## The host keeps the day of the visit, so no fact may call it today.
func test_the_facts_name_the_day_of_the_visit() -> String:
	for key: String in ["facts/expired", "facts/ahead", "lines/soon", "lines/ui/today"]:
		var words: String = LabVisits.text(key)
		if "his visit is for Day {" not in words or "oday is" in words:
			return "%s: %s" % [key, words]
	return ""


## A player may make the whole visit alone, so nobody is thanked or asked as two.
func test_the_hosts_of_a_visit_speak_to_one_or_two() -> String:
	for place: Dictionary in LabVisits.places():
		for key: String in ["phone", "phone_again", "close_all", "close_some", "close_none"]:
			var words: String = str(place.get(key, "")).to_lower()
			if "both" in words or "you two" in words or "two of you" in words:
				return "%s %s: %s" % [place.id, key, words]
	return ""


func test_the_next_visit_brings_other_mistakes() -> String:
	for place: Dictionary in LabVisits.places():
		for world_seed: int in SEEDS:
			for n: int in range(1, VISITS):
				var one: Array[String] = LabVisits.kinds(world_seed, n, place)
				var two: Array[String] = LabVisits.kinds(world_seed, n + 1, place)
				if one.any(func(kind: String) -> bool: return kind in two) or one.size() != 4:
					return "Visits %d and %d at %s: %s and %s." % [n, n + 1, place.id, one, two]
	return ""


func test_a_lab_asks_after_the_audit_and_every_ten_days() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.master_audit_passed = false
		LabVisits.dawn(farm, 30)
		if not farm.lab_visits.is_empty():
			return "Nobody asks before the audit."
		pass_audit(farm, 29)
		LabVisits.dawn(farm, 30)
		if not LabVisits.open_visit(farm).is_empty():
			return "The first lab asks two days after."
		LabVisits.dawn(farm, 31)
		var open: Dictionary = LabVisits.open_visit(farm)
		if open.get("place") != BurrowEnd.ID or open.n != 1:
			return "Burrow End is the only one that can be reached: %s" % open
		var said: String = farm.phone_log.back()
		if not said.begins_with("TADDY MARROW: ") or "{" in said or not "400" in said:
			return "The phone: %s" % said
		var calls: int = farm.phone_count
		LabVisits.dawn(farm, 50)
		if farm.phone_count != calls or LabVisits.open_visit(farm).n != 1:
			return "An open request waits and is not asked twice."
		Base.set_day(50)
		at_door(farm, HOST)
		var wrong: String = _write(farm, best(farm), best_pair(farm))
		if wrong != "":
			return wrong
		if not _sign(farm).done or farm.lab_visits.next != 60:
			return "The next one is ten days later: %s" % farm.lab_visits
		farm.shuttle_licensed = true
		LabVisits.dawn(farm, 59)
		if not LabVisits.open_visit(farm).is_empty():
			return "Day 59 is too early."
		LabVisits.dawn(farm, 60)
		return "" if LabVisits.open_visit(farm).get("place") == "phobos" else "The labs take turns.")


func test_an_old_save_is_asked_the_next_morning() -> String:
	return _with_farm(func(farm: Node) -> String:
		pass_audit(farm, 3)
		farm.master_audit.passed_day = -1
		var data: Dictionary = farm.farm_to_dict()
		data.gem_state.erase(LabVisits.KEY)
		var problem: String = farm.farm_from_dict(data)
		if problem != "" or not farm.lab_visits.is_empty():
			return "A save from before must load with no visits: %s" % problem
		LabVisits.dawn(farm, 31)
		return "" if not LabVisits.open_visit(farm).is_empty() else "A farm that passed long ago should be asked at once.")


func test_one_player_does_it_alone_and_is_paid_once() -> String:
	return _with_farm(func(farm: Node) -> String:
		LabVisits.dawn(farm, 30)
		if _do(farm, "take", 0, "left").ok:
			return "The lab is behind its door, not in the dome."
		at_door(farm, HOST, "bench")
		if _do(farm, "take", 0, "left").line != LabVisits.line("too_far"):
			return "The bench is not the door."
		at_door(farm, HOST)
		if _do(farm, "mark", 0, "ok").line != LabVisits.line("need_board"):
			return "A clipboard comes first."
		var credits: int = farm.credits
		var xp: int = farm.lab_xp
		var ids: Array = farm.unit_ids()
		var sensors: PackedByteArray = var_to_bytes(farm.sensors_to_dict())
		if _sign(farm).ok:
			return "An empty list can't be signed."
		var wrong: String = _write(farm, best(farm), best_pair(farm))
		if wrong != "":
			return wrong
		if farm.unit_ids() != ids or var_to_bytes(farm.sensors_to_dict()) != sensors or not farm.certainty_state.is_empty():
			return "The lab's instruments must never be the farm's."
		var done: Dictionary = _sign(farm)
		var last: Dictionary = LabVisits.last_visit(farm)
		if not done.done or farm.credits != credits + 400 or last.paid != 400 or last.xp < 150 or farm.lab_xp != xp + last.xp:
			return "All found pays 400 CR and at least 150 XP: %s, %s" % [done, last]
		for job: String in ["sign", "leave", "mark", "take", "pair"]:
			if farm.lab_visit_step(job, 1, 0, "left").ok != (job in ["sign", "leave"]):
				return "A late %s was answered wrongly." % job
		if farm.credits != credits + 400 or farm.lab_xp != xp + last.xp:
			return "It paid twice."
		var told: Dictionary = LabVisits.answer(farm.world_seed, last)
		return "" if told.found == told.faults and told.share == 1.0 else "Everything was found: %s" % told)


func test_a_poor_list_is_still_paid_and_says_what_was_there() -> String:
	return _with_farm(func(farm: Node) -> String:
		LabVisits.dawn(farm, 30)
		at_door(farm, HOST)
		var right: Array[String] = best(farm)
		var all_ok: Array[String] = []
		all_ok.resize(LabVisits.UNITS)
		all_ok.fill("ok")
		var credits: int = farm.credits
		var wrong: String = _write(farm, all_ok, LabVisits.NONE)
		if wrong != "":
			return wrong
		_sign(farm)
		var told: Dictionary = LabVisits.answer(farm.world_seed, LabVisits.last_visit(farm))
		if farm.credits - credits < 240 or farm.credits - credits >= 400 or told.found != 0:
			return "Nothing found still pays a part: %d CR, %s" % [farm.credits - credits, told]
		for i: int in LabVisits.UNITS:
			var rows: Array = told.rows.filter(func(row: Dictionary) -> bool: return row.unit == i)
			if rows.size() != int(right[i] != "ok") or (not rows.is_empty() and (rows[0].verdict != "missed" or rows[0].fact == "" or rows[0].says == "")):
				return "The answer names every missed one: %s" % [told.rows]
		return "")


func test_verdicts_are_fair() -> String:
	var fine: Dictionary = { "fault": "" }
	for row: Array in [[fine, "ok", false, ""], [fine, "cert", false, "false"], [fine, "cert", true, ""], [fine, "book", true, "false"],
			[{ "fault": "range" }, "use", false, "found"], [{ "fault": "range" }, "book", false, "found"], [{ "fault": "range" }, "cert", false, "found"],
			[{ "fault": "expired" }, "cert", false, "noticed"], [{ "fault": "expired" }, "ok", false, "missed"]]:
		if LabVisits.verdict(row[0], row[1], row[2]) != row[3]:
			return "%s gave %s." % [row, LabVisits.verdict(row[0], row[1], row[2])]
	return ""


func test_a_changed_list_is_signed_again() -> String:
	return _with_farm(func(farm: Node) -> String:
		LabVisits.dawn(farm, 30)
		at_door(farm, HOST)
		var wrong: String = _write(farm, best(farm), LabVisits.NONE)
		if wrong != "":
			return wrong
		var old: int = LabVisits.open_visit(farm).rev
		farm.lab_visits.open.signed.append("player_2")
		_do(farm, "mark", 0, "book" if LabVisits.open_visit(farm).marks[0] != "book" else "use")
		if not farm.lab_visits.open.signed.is_empty():
			return "A name under the old list doesn't count for the new one."
		if _do(farm, "sign", old).line != LabVisits.line("changed") or LabVisits.open_visit(farm).is_empty():
			return "Nobody signs a list they haven't seen."
		return "" if _sign(farm).done else "The new list can be signed.")


func test_an_open_visit_survives_a_save_and_a_bad_one_is_turned_away() -> String:
	return _with_farm(func(farm: Node) -> String:
		LabVisits.dawn(farm, 30)
		at_door(farm, HOST)
		_do(farm, "take", 0, "left")
		_do(farm, "mark", 2, "book")
		var held: Dictionary = farm.lab_visits.duplicate(true)
		var data: Dictionary = str_to_var(var_to_str(farm.farm_to_dict()))
		farm.lab_visits = {}
		var problem: String = farm.farm_from_dict(data)
		if problem != "" or farm.lab_visits != held:
			return "Loaded %s: %s" % [farm.lab_visits, problem]
		GameClock.elapsed_days += 3.0
		at_door(farm, HOST)
		if not _do(farm, "mark", 1, "ok").ok or LabVisits.open_visit(farm).day != 30:
			return "The same room goes on after the load: %s" % farm.lab_visits
		for bad: Callable in [
				func(raw: Dictionary) -> void: raw.open.marks = ["ok"],
				func(raw: Dictionary) -> void: raw.open.marks[0] = "maybe",
				func(raw: Dictionary) -> void: raw.open.place = "nowhere",
				func(raw: Dictionary) -> void: raw.open.pair = "5-2",
				func(raw: Dictionary) -> void: raw.open.hold = { "left": 3, "right": "" },
				func(raw: Dictionary) -> void: raw.open.n = 7,
				func(raw: Dictionary) -> void: raw.next = -1,
				func(raw: Dictionary) -> void: raw.erase("last")]:
			var raw: Dictionary = farm.lab_visits.duplicate(true)
			bad.call(raw)
			if LabVisits.problem(raw) == "":
				return "This must not load: %s" % raw
			var damaged: Dictionary = farm.farm_to_dict()
			damaged.gem_state[LabVisits.KEY] = raw
			if farm.farm_from_dict(damaged) == "":
				return "A save with this must not load: %s" % raw
		var far: Dictionary = farm.lab_visits.duplicate(true)
		far.last = { "place": far.open.place, "n": 1, "day": far.next, "marks": ["ok", "ok", "ok", "ok", "ok", "ok", "ok", "ok"], "pair": "none", "paid": 240, "xp": 0 }
		if LabVisits.problem(far) != "":
			return "This must load: %s" % far
		far.last.day = far.next + 1
		if LabVisits.problem(far) == "":
			return "A visit signed after the next one is due must not load."
		farm.lab_visits = LabVisits.begin(100000)
		LabVisits.dawn(farm, 40)
		LabVisits.dawn(farm, 50)
		if LabVisits.open_visit(farm).is_empty():
			return "A request in the far future never comes: %s" % farm.lab_visits
		return "")


func test_the_phone_lists_it_under_today() -> String:
	return _with_farm(func(farm: Node) -> String:
		var ours := func() -> Array: return WhatNow.shortlist(farm, HOST, [] as Array[String]).filter(func(row: Dictionary) -> bool: return str(row.id).begins_with("visit/"))
		if not ours.call().is_empty():
			return "Nobody asked yet."
		LabVisits.dawn(farm, 30)
		var rows: Array = ours.call()
		if rows.size() != 1 or "{" in rows[0].text + rows[0].why or not "Burrow End" in rows[0].why:
			return "WHAT NOW: %s" % [rows]
		if WhatNow._done(farm, HOST, rows[0]):
			return "It is not done yet."
		at_door(farm, HOST)
		_write(farm, best(farm), best_pair(farm))
		_sign(farm)
		return "" if ours.call().is_empty() and WhatNow._done(farm, HOST, rows[0]) else "A signed visit is done.")
