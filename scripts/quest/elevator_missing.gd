class_name ElevatorMissing
extends RefCounted
## "The Missing Floor" (slice 537): the host's rules for how much shaft is left over, for why no
## excuse covers it and for how high the last stop is, and Merritt's lines about it. Every reply is
## { ok, line }, and one that cost an hour says so with `cost`.

const QUEST_ID: String = "the_missing_floor"
## ElevatorSheet.answer() has seen who asks and where from before it hands these on.
const WHATS: Array[String] = ["left", "why", "stop"]
## All five excuses were given their most, or it is only an error.
const WHYS: Array[String] = ["most", "error"]


static func line(key: String) -> String:
	return ElevatorRooms.word("missing/" + key)


static func _no(why: String) -> Dictionary:
	return { "ok": false, "line": why }


static func _yes(words: String) -> Dictionary:
	return { "ok": true, "line": words }


## Whether the card opens this quest's page.
static func open(farm: Node) -> bool:
	return farm.quest_state.has(QUEST_ID) and ElevatorCase.ORDER.find(farm.elevator_state["stage"]) >= ElevatorCase.ORDER.find("agreed")


## The words the last wrong number of `what` ("left" or "stop") was paid for, or "". From the saved
## number alone, so they are the same after a load and for a friend who comes later.
static func paid_hint(state: Dictionary, what: String) -> String:
	var wrong: int = int(state.get(what + "_wrong", 0))
	return "" if wrong == 0 else hint_for(what, wrong)


## What this number is told: "" for a right one.
static func hint_for(what: String, value: int) -> String:
	return ElevatorCase.hint(what, _slip(what, value))


static func _slip(what: String, value: int) -> Dictionary:
	return ElevatorCase.left_slip(value) if what == "left" else ElevatorCase.stop_slip(value)


## What "it is only an error" or "I gave them all their most" is answered with.
static func why_words(sent: String) -> String:
	var found: String = line("why_right")
	if sent == "most":
		return found
	return "%s %s" % [line("why_gap").format({ "total": SP811.integer(ElevatorCase.excuse_total()) }), found]


## Merritt at the last stop: one line more for each thing this farm has looked at. Nothing says
## that one was missed.
static func closing_lines(state: Dictionary) -> Array[String]:
	var out: Array[String] = [line("five")]
	for clue: String in ElevatorCase.CLUES:
		if clue in state["seen"]:
			out.append(line("clue_" + clue))
	if ElevatorCase.CLUES.all(func(clue: String) -> bool: return clue in state["seen"]):
		out.append(line("clue_all"))
	# `stops` is where a look at a plate is kept; the top is written separately in `plates`.
	if ElevatorCase.FLOORS.all(func(place: String) -> bool: return place in state["stops"]):
		out.append(line("dates"))
	return out


static func answer(farm: Node, what: String, sent: String) -> Dictionary:
	var state: Dictionary = farm.elevator_state
	if not farm.quest_state.has(QUEST_ID):
		return _no(ElevatorSheet.line("not_yet"))
	var at: int = ElevatorCase.ORDER.find(state["stage"])
	if at < ElevatorCase.ORDER.find("agreed"):
		return _no(line("first_tenants"))
	# A part a friend has already done is free, and says so.
	if at > ElevatorCase.ORDER.find("agreed") or (what == "left" and int(state["left"]) != 0):
		return _yes(line("done_" + what))
	if what != "left" and int(state["left"]) == 0:
		return _no(line("first_left"))
	if what == "why":
		return _why(farm, sent)
	if what == "stop" and not state["why"]:
		return _no(line("first_why"))
	var value: int = ElevatorSwap.number_in(sent)
	if value == 0:
		return _no(ElevatorSheet.line("bad_number"))
	# This very number was paid for: the same words again, free, on a full evening too.
	if value == int(state[what + "_wrong"]):
		return _no(paid_hint(state, what))
	# Before the judging, right and wrong alike: a full evening gives nothing away.
	if GameClock.waits_within(ElevatorSheet.HOUR):
		return _no(GameState.NO_TIME_TONIGHT)
	var slip: Dictionary = _slip(what, value)
	if not slip.is_empty():
		state[what + "_wrong"] = value
		state["miss"] = mini(int(state["miss"]) + 1, ElevatorCase.MAX_MISS)
		farm.elevator_changed.emit()
		GameClock.advance(ElevatorSheet.HOUR)
		return { "ok": false, "line": ElevatorCase.hint(what, slip), "cost": true }
	state[what + "_wrong"] = 0
	if what == "left":
		state["left"] = value
	else:
		state["stage"] = "counted"
	farm.elevator_changed.emit()
	return _yes(line("right_" + what))


## Free, without the clock, and with nothing to get wrong.
static func _why(farm: Node, sent: String) -> Dictionary:
	if sent not in WHYS:
		return _no(line("bad_why"))
	var state: Dictionary = farm.elevator_state
	if not state["why"]:
		state["why"] = true
		farm.elevator_changed.emit()
	return _yes(why_words(sent))
