class_name BurrowBook
extends RefCounted
## Dusk rounds and the keeper's card. Only the host writes either. The numbers are [PLACEHOLDER].

const EVENINGS: int = 3
const CLOSED_DAYS: int = 4
const CYCLE: int = CLOSED_DAYS * 5
const YOUNG: int = 6
const CARD_DAYS: int = 7


## Doors are numbered from one, like the mouths in the room. Draw the start of a
## four-day spell once per door, so midnight and joining a farm change nothing.
static func is_closed(kind: String, door: int, day: int) -> bool:
	var shift: int = floori(SpiderCare._draw("%s door %d" % [kind, door], 0) * CYCLE)
	return posmod(day - shift, CYCLE) < CLOSED_DAYS


static func at_home(kind: String, doors: int, day: int) -> int:
	if SpiderHabits.part_now(kind) == SpiderHabits.Part.DAY:
		return 0
	var seen: int = 0
	for door: int in range(1, doors + 1):
		if not is_closed(kind, door, day):
			seen += 1
	return seen


## The last story round can already occupy today's line for the only settled group.
static func doors_open(farm: Node, day: int) -> bool:
	var book: Dictionary = farm.burrow_end_state
	if farm.burrow_end_stage != "counted" or book.get("doors_day", -1) == day or day > BurrowCase.MAX_DAY:
		return false
	for kind: String in book.homes:
		var rows: Array = book.rounds.get(kind, [])
		if BurrowHomes.progress(book.homes[kind]) >= 1.0 and (rows.is_empty() or rows.back().day != day):
			return true
	return false


static func count(farm: Node, who: String, kind: String, day: int, seen: int) -> Dictionary:
	var why: String = BurrowSoil._guard(farm, who, "bays")
	if why != "":
		return BurrowSoil._reply(false, why)
	if kind not in BurrowSoil.KINDS:
		return BurrowSoil._reply(false, BurrowCase.line("home/kind"))
	var home: Dictionary = farm.burrow_end_state["homes"].get(kind, {})
	if home.is_empty() or BurrowHomes.progress(home) < 1.0:
		return BurrowSoil._reply(false, BurrowCase.line("round/wait"))
	if SpiderHabits.part_now(kind) == SpiderHabits.Part.DAY:
		return BurrowSoil._reply(false, BurrowCase.line("round/dusk"))
	if day != GameClock.get_day_index() or day > BurrowCase.MAX_DAY:
		return BurrowSoil._reply(false, BurrowCase.line("round/day"))
	if seen < 0 or seen > home["count"]:
		return BurrowSoil._reply(false, BurrowCase.line("round/bad"))
	var rounds: Dictionary = farm.burrow_end_state["rounds"]
	var rows: Array = rounds.get(kind, [])
	# The third story entry still belongs to the story.
	var daily: bool = doors_open(farm, day)
	var paid: bool = farm.burrow_end_state.get("doors_day", -1) == day
	var done: String = BurrowCase.line("round/done") % seen
	if not rows.is_empty() and rows.back()["day"] == day:
		if rows.back()["seen"] != seen:
			return BurrowSoil._reply(false, BurrowCase.line("round/written"))
		return BurrowSoil._reply(not paid, BurrowCase.line("round/logged") if paid else done)
	if paid:
		return BurrowSoil._reply(false, BurrowCase.line("round/logged"))
	if seen != at_home(kind, home["count"], day):
		return BurrowSoil._reply(false, BurrowCase.line("round/wrong"))
	rows.append({ "day": day, "seen": seen })
	if rows.size() > EVENINGS:
		rows.pop_front()
	rounds[kind] = rows
	if daily:
		farm.burrow_end_state.doors_day = day
		farm._award_xp("count_doors", who)
		done = BurrowCase.line("round/logged")
	elif rows.size() == EVENINGS and farm.burrow_end_stage == "walkout":
		BurrowCase.move_on(farm, "counted", day)
	farm.burrow_end_changed.emit()
	return BurrowSoil._reply(true, done)


## An unanswered card comes down after a week. A full one stays a week from sending.
static func dawn(farm: Node, day: int) -> void:
	if FarmCommands.guest or BurrowCase.ORDER.find(farm.burrow_end_stage) < BurrowCase.ORDER.find("walkout"):
		return
	var last: Dictionary = farm.burrow_end_state["order"]
	if not last.is_empty() and day < maxi(last["day"], last["filled"]) + CARD_DAYS:
		return
	var kinds: Array = farm.burrow_end_state["hatched"].filter(func(id: String) -> bool: return not id.contains("+"))
	var number: int = last.get("number", 0) + 1
	if kinds.is_empty() or number > BurrowCase.MAX_DAY or day > BurrowCase.MAX_DAY:
		return
	var next: int = (kinds.find(last.get("kind", "")) + 1) % kinds.size()
	farm.burrow_end_state["order"] = { "number": number, "kind": kinds[next], "day": day, "filled": 0 }
	if last.is_empty():
		farm.post_phone(BurrowCase.line("order/phone"))
	farm.burrow_end_changed.emit()


static func order(farm: Node, who: String, number: int, kind: String) -> Dictionary:
	var why: String = BurrowSoil._guard(farm, who, "cards")
	if why != "":
		return BurrowSoil._reply(false, why)
	var card: Dictionary = farm.burrow_end_state["order"]
	if card.is_empty():
		return BurrowSoil._reply(false, BurrowCase.line("order/none"))
	if card["number"] != number or card["kind"] != kind:
		return BurrowSoil._reply(false, BurrowCase.line("order/changed"))
	if card["filled"] != 0:
		return BurrowSoil._reply(true, BurrowCase.line("order/already"))
	var rack: Dictionary = farm.pairing_state["slings"]
	var left: int = int(rack.get(kind, 0)) - YOUNG
	if left < 0:
		return BurrowSoil._reply(false, BurrowCase.line("order/short"))
	if left == 0:
		rack.erase(kind)
	else:
		rack[kind] = left
	card["filled"] = GameClock.get_day_index()
	var pay: int = YOUNG * Pairing.sling_credits(kind)
	farm.add_credits(pay)
	BurrowCase.sold(farm, YOUNG, false)
	farm.pairing_changed.emit()
	farm.burrow_end_changed.emit()
	return BurrowSoil._reply(true, BurrowCase.line("order/done") % pay)


## After homes and hatched have passed. Equal days can follow a clock repair.
static func problem(state: Dictionary) -> String:
	const BAD: String = "'burrow_end_state' has a bad %s."
	if state.has("doors_day") and (state.stage != "counted" or not BurrowSoil._whole(state.doors_day, 0, BurrowCase.MAX_DAY)):
		return BAD % "doors day"
	var rounds: Variant = state["rounds"]
	if not rounds is Dictionary:
		return BAD % "rounds"
	var full: bool = false
	for kind: Variant in rounds:
		if not kind is String or not state["homes"].has(kind) or state["homes"][kind]["walk"] < 0.0:
			return BAD % "round kind"
		var rows: Variant = rounds[kind]
		if not rows is Array or rows.is_empty() or rows.size() > EVENINGS:
			return BAD % "round length"
		var earliest: int = 1
		for row: Variant in rows:
			if not BurrowSoil._has_just(row, ["day", "seen"]) \
					or not BurrowSoil._whole(row["day"], earliest, BurrowCase.MAX_DAY) \
					or not BurrowSoil._whole(row["seen"], 0, state["homes"][kind]["count"]):
				return BAD % "round"
			earliest = row["day"]
		full = full or rows.size() == EVENINGS
	if state["stage"] == "counted" and not full:
		return BAD % "counted stage"
	var card: Variant = state["order"]
	if card is Dictionary and card.is_empty():
		return ""
	if BurrowCase.ORDER.find(state["stage"]) < BurrowCase.ORDER.find("walkout") \
			or not BurrowSoil._has_just(card, ["number", "kind", "day", "filled"]) \
			or not BurrowSoil._whole(card["number"], 1, BurrowCase.MAX_DAY) \
			or not card["kind"] is String or card["kind"] not in state["hatched"] \
			or not BurrowSoil._whole(card["day"], 1, BurrowCase.MAX_DAY) \
			or typeof(card["filled"]) != TYPE_INT \
			or (card["filled"] != 0 and not BurrowSoil._whole(card["filled"], card["day"], BurrowCase.MAX_DAY)):
		return BAD % "order"
	return ""


static func mend(state: Dictionary, today: int) -> bool:
	var changed: bool = false
	if state.get("doors_day", -1) > today:
		state.doors_day = today
		changed = true
	for rows: Array in state["rounds"].values():
		for row: Dictionary in rows:
			if row["day"] > today:
				row["day"] = today
				changed = true
	var card: Dictionary = state["order"]
	for key: String in ["day", "filled"]:
		if card.get(key, 0) > today:
			card[key] = today
			changed = true
	return changed
