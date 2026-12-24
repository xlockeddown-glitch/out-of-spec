class_name ElevatorSheet
extends RefCounted
## Host rules for reading the air at a port or gauge and for the answers at the commissioning
## card (slice 533). Every reply is { ok, line }. A reading adds its row as a copy, and an answer
## that cost an hour says so with `cost`. The free refusals come first, in the same order for all.

const HOUR: float = 1.0 / 24.0
const MOST_M: int = 9999
## Slips that are about how the air was read, not about the answer: they cost nothing.
const HOW: Array[String] = ["room", "late", "missing", "no_height", "unmatched"]


static func line(key: String) -> String:
	return ElevatorRooms.word("reading/" + key)


static func _no(why: String) -> Dictionary:
	return { "ok": false, "line": why }


## Which barometer is at hand. Friends share the one that is up wherever they are. The other one is
## only at the lobby's own port when it is hanging there or held by `who`: never in the car, also
## while that stands at the lobby.
static func has_meter(state: Dictionary, who: String, room: String, meter: String) -> bool:
	if meter == ElevatorSwap.up_of(state):
		return true
	return room == ElevatorRooms.LOBBY_ID and state["second_at"] in [ElevatorCase.LOBBY, who]


static func filed(state: Dictionary) -> bool:
	return ElevatorCase.ORDER.find(state.stage) >= ElevatorCase.ORDER.find("measured")


## Whether `who` stands at `station` of the room they are in.
static func _near(farm: Node, who: String, room: String, station: String) -> bool:
	var walkers: Node = farm._walkers()
	var target: Vector3 = WalkArea.get_area(room).cell_to_world(ElevatorRooms.CELLS[room][station])
	return walkers.spot(walkers.in_area[who].pose).distance_to(target) <= WalkArea.REACH_M


static func _who_problem(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return ElevatorCar.line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present() or farm._walkers().is_riding(who):
		return ElevatorCar.line("players_only")
	return "" if ElevatorRooms.has(farm._walkers()._area_of(who)) else line("wrong_room")


static func _read_problem(farm: Node, who: String, meter: String, port: bool) -> String:
	var why: String = _who_problem(farm, who)
	if why != "":
		return why
	var state: Dictionary = farm.elevator_state
	var room: String = farm._walkers()._area_of(who)
	if room == ElevatorRooms.CAR_ID and ElevatorCar.moving(state.car, GameClock.elapsed_days):
		return ElevatorCar.line("moving")
	var station: String = "port" if port else "gauge"
	if not (ElevatorRooms.CELLS[room] as Dictionary).has(station):
		return line("no_gauge")
	if not _near(farm, who, room, station):
		return line("near_" + station)
	if not ElevatorCar.runs(state):
		return ElevatorRoom.say(station)
	if meter not in ElevatorCase.METERS:
		return line("no_meter")
	var place: String = _place_of(state, room)
	if not has_meter(state, who, room, meter):
		if state["second_at"] == "":
			return line("second")
		if state["second_at"] == ElevatorCase.LOBBY:
			return line(meter + "_lobby")
		return line(meter + "_held").format({ "who": CoopUI.player_name(state["second_at"], farm) })
	# A save with a reading from up there before the count would be turned away.
	if place == ElevatorCase.TOP and not ElevatorCar.counted(state):
		return line("top")
	return ""


## The room's own place; in the car, the floor it stands at.
static func _place_of(state: Dictionary, room: String) -> String:
	if room == ElevatorRooms.CAR_ID:
		return ElevatorCar.stands_at(state.car, GameClock.elapsed_days)
	return ElevatorRooms.place_of_id(room)


static func read(farm: Node, who: String, meter: String, port: bool) -> Dictionary:
	ElevatorBottom.check_hold(farm)
	var why: String = _read_problem(farm, who, meter, port)
	if why != "":
		return _no(why)
	var state: Dictionary = farm.elevator_state
	var place: String = _place_of(state, farm._walkers()._area_of(who))
	var minute: int = ElevatorCase.minute_at(GameClock.elapsed_days)
	var row: Dictionary = {}
	var changed: bool = false
	for old: Dictionary in state.readings:
		if old.place == place and old.meter == meter and old.port == port and old.at == minute:
			row = old
			break
	if row.is_empty():
		row = { "place": place, "meter": meter, "port": port,
			"pa": ElevatorCase.read_pa(farm.world_seed, place, meter, port, minute, state.front_from),
			"at": minute, "by": who }
		ElevatorCase.add_reading(state.readings, row)
		changed = true
	var bottom_row: Dictionary = {}
	var holder: String = str(state["second_at"])
	var down: String = ElevatorSwap.bottom_meter(state)
	if port and place != ElevatorCase.LOBBY and holder != "" and holder != ElevatorCase.LOBBY:
		for old: Dictionary in state.readings:
			if old.place == ElevatorCase.LOBBY and old.meter == down and old.port and old.at == minute:
				bottom_row = old
				break
		if bottom_row.is_empty():
			bottom_row = { "place": ElevatorCase.LOBBY, "meter": down, "port": true,
				"pa": ElevatorCase.read_pa(farm.world_seed, ElevatorCase.LOBBY, down, true, minute, state.front_from),
				"at": minute, "by": holder }
			ElevatorCase.add_reading(state.readings, bottom_row)
			changed = true
	if changed:
		farm.elevator_changed.emit()
	var reply: Dictionary = { "ok": true, "line": "", "row": row.duplicate(true) }
	if not bottom_row.is_empty():
		reply["bottom"] = bottom_row.duplicate(true)
	return reply


## Why an answer is not even looked at, or "". `values` is what unpacked() made of the text.
static func _answer_problem(farm: Node, who: String, what: String, values: Variant) -> String:
	var why: String = _who_problem(farm, who)
	if why != "":
		return why
	if farm._walkers()._area_of(who) != ElevatorRooms.LOBBY_ID or not _near(farm, who, ElevatorRooms.LOBBY_ID, "card"):
		return line("card_only")
	var state: Dictionary = farm.elevator_state
	if not ElevatorCar.runs(state):
		return ElevatorRoom.say("card")
	match what:
		"order":
			if state.stage != "running":
				return line("filed")
			return "" if order_ok(values) else line("bad_order")
		"sheet":
			if state.stage != "ordered":
				return line("order_first" if state.stage == "running" else "filed")
			return "" if sheet_ok(values) else line("bad_sheet")
		"swap":  # Answered at the hotel's desk: ElevatorSwap.answer().
			return line("not_yet")
		"left", "why", "stop":  # The rest is ElevatorMissing's.
			return ""
	return line("no_answer")


## An answer as one short text, "f1,f3,..." or "f1=800,f2=...". The session hangs up on a guest
## whose command holds a list of five or a dictionary (CoopSession.plain_arguments).
static func packed(values: Variant) -> String:
	if values is Array:
		return ",".join(PackedStringArray(values))
	return ",".join(PackedStringArray((values as Dictionary).keys().map(func(place: String) -> String: return "%s=%d" % [place, values[place]])))


## The list or the heights in a text of packed(), or null.
static func unpacked(values: String) -> Variant:
	if values.length() > CoopSession.MAX_TEXT:
		return null
	var parts: PackedStringArray = values.split(",")
	if not values.contains("="):
		return Array(parts)
	var out: Dictionary = {}
	for part: String in parts:
		var pair: PackedStringArray = part.split("=")
		if pair.size() != 2 or out.has(pair[0]) or not pair[1].is_valid_int() or pair[1].length() > 4:
			return null
		out[pair[0]] = pair[1].to_int()
	return out


## Exactly the five floors, each once. Types first: comparing a stranger's value may fail.
static func order_ok(values: Variant) -> bool:
	if not values is Array or (values as Array).size() != ElevatorCase.FLOORS.size():
		return false
	var seen: Array[String] = []
	for value: Variant in values:
		if typeof(value) != TYPE_STRING or value not in ElevatorCase.FLOORS or value in seen:
			return false
		seen.append(value)
	return true


## Exactly the five floors, each with a whole number of meters.
static func sheet_ok(values: Variant) -> bool:
	if not values is Dictionary or (values as Dictionary).size() != ElevatorCase.FLOORS.size():
		return false
	for key: Variant in values:
		if typeof(key) != TYPE_STRING or key not in ElevatorCase.FLOORS:
			return false
		if typeof(values[key]) != TYPE_INT or values[key] < 0 or values[key] > MOST_M:
			return false
	return true


## The words that cost an hour, worked out from the heights in `wrong`, or "". A floor read again
## since then may have no pair just now; the hint was paid for all the same, so then it is worked
## out from fair readings of all floors.
static func paid_hint(state: Dictionary) -> String:
	var wrong: Dictionary = state["wrong"]
	if wrong.is_empty():
		return ""
	var slip: Dictionary = ElevatorCase.sheet_slip(state, wrong)
	if slip.get("slip", "") in HOW:
		var rows: Array = [_fair_row(ElevatorCase.LOBBY, ElevatorCase.SECOND)]
		for place: String in ElevatorCase.FLOORS:
			rows.append(_fair_row(place, ElevatorCase.FIRST))
		slip = ElevatorCase.sheet_slip({ "matched": true, "readings": rows }, wrong)
	return ElevatorCase.hint("sheet", slip)


static func _fair_row(place: String, meter: String) -> Dictionary:
	return { "place": place, "meter": meter, "port": true, "at": 0, "by": "",
		"pa": roundi(ElevatorCase.outside_pa(place, 0, -1) + ElevatorCase.offset_of(meter)) }


static func answer(farm: Node, who: String, what: String, sent: String) -> Dictionary:
	ElevatorBottom.check_hold(farm)
	if what == "swap" and _who_problem(farm, who) == "" and farm._walkers()._area_of(who) == ElevatorSwap.ROOM_ID:
		return ElevatorSwap.answer(farm, who, sent)
	var values: Variant = unpacked(sent)
	var why: String = _answer_problem(farm, who, what, values)
	if why != "":
		return _no(why)
	if what in ElevatorMissing.WHATS:
		return ElevatorMissing.answer(farm, what, sent)
	var state: Dictionary = farm.elevator_state
	# These very heights were paid for: the same words again, free, on a full evening too.
	if what == "sheet" and values == state["wrong"]:
		var paid: String = paid_hint(state)
		if paid != "":
			return _no(paid)
	# Before the judging, right and wrong alike: a full evening gives nothing away.
	if GameClock.waits_within(HOUR):
		return _no(GameState.NO_TIME_TONIGHT)
	var slip: Dictionary = ElevatorCase.order_slip(state.readings, values) if what == "order" else ElevatorCase.sheet_slip(state, values)
	if not slip.is_empty():
		var said: Dictionary = _no(ElevatorCase.hint(what, slip))
		if slip.slip in HOW:
			return said
		if what == "sheet":
			var wrong_copy: Dictionary = {}
			for place: String in ElevatorCase.FLOORS:
				wrong_copy[place] = int(values[place])
			state["wrong"] = wrong_copy
		state.miss = mini(int(state.miss) + 1, ElevatorCase.MAX_MISS)
		farm.elevator_changed.emit()
		GameClock.advance(HOUR)
		said["cost"] = true
		return said
	if what == "order":
		state.stage = "ordered"
	else:
		var sheet: Dictionary = {}
		for place: String in ElevatorCase.FLOORS:
			sheet[place] = int(values[place])
		state.sheet = sheet
		state["wrong"] = {}
		state.front_from = -1
		state.recorder_from = -1
		state.second_at = ElevatorCase.LOBBY
		state.stage = "measured"
	farm.elevator_changed.emit()
	return { "ok": true, "line": line("order_right" if what == "order" else "sheet_right") }
