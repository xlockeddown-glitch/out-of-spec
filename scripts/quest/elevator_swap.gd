class_name ElevatorSwap
extends RefCounted
## The two barometers change places (slice 536a): which one travels upstairs, the two pairs of
## readings at the hotel, and the host's rules for turning them round and for the answer at the
## hotel's desk. The middle of the two heights is right whatever is wrong with either barometer.

const QUEST_ID: String = "tenants_meeting"
const ROOM_ID: String = "elevator_f2"
## The hotel's height with fair air, the first one upstairs and then the second. Only for the hint
## of a number that was paid for when its pairs have gone. [PLACEHOLDER]
const FAIR_M: Array[float] = [2845.0, 2291.0]


static func line(key: String) -> String:
	return ElevatorSheet.line(key)


static func _no(why: String) -> Dictionary:
	return { "ok": false, "line": why }


static func other(meter: String) -> String:
	return ElevatorCase.FIRST if meter == ElevatorCase.SECOND else ElevatorCase.SECOND


## The barometer that travels with the party. Friends share it.
static func up_of(state: Dictionary) -> String:
	return str(state.get("up", ElevatorCase.FIRST))


## The one that stays down.
static func bottom_meter(state: Dictionary) -> String:
	return other(up_of(state))


## Whether the hotel's question has been put at all.
static func open(farm: Node) -> bool:
	return farm.elevator_state["stage"] == "measured" and farm.quest_state.has(QUEST_ID)


## Whether it still waits for its answer.
static func asked(farm: Node) -> bool:
	return open(farm) and int(farm.elevator_state["swap"]) == 0


## What a page showed, for the host to compare.
static func seen_text(second_at: String, up: String) -> String:
	return "%s,%s" % [second_at, up]


# --- The sum ------------------------------------------------------------------

## The hotel's newest outside reading by `top_meter` that has a lobby reading by the OTHER one
## within SHEET_MIN, as copies { top, bottom, apart }, or {}. The same barometer at both ends says
## nothing about its own fault, so such a reading never hides the right one.
static func pair_for(readings: Array, top_meter: String) -> Dictionary:
	return pair_rows_for(readings, top_meter).duplicate(true)


## pair_for() with the very rows of `readings`, for add_reading().
static func pair_rows_for(readings: Array, top_meter: String) -> Dictionary:
	var best: Dictionary = {}
	for top: Dictionary in readings:
		if not top["port"] or top["place"] != ElevatorCase.SWAP_AT or top["meter"] != top_meter:
			continue
		if not best.is_empty() and int(top["at"]) < int(best["top"]["at"]):
			continue
		var bottom: Dictionary = {}
		var apart: int = 0
		for row: Dictionary in readings:
			if not row["port"] or row["place"] != ElevatorCase.LOBBY or row["meter"] != other(top_meter):
				continue
			var gap: int = absi(int(row["at"]) - int(top["at"]))
			if gap > ElevatorCase.SHEET_MIN:
				continue
			if bottom.is_empty() or gap < apart or (gap == apart and row["at"] >= bottom["at"]):
				bottom = row
				apart = gap
		if not bottom.is_empty():
			best = { "top": top, "bottom": bottom, "apart": apart }
	return best


static func height_of(found: Dictionary) -> float:
	return ElevatorCase.height_m(found["bottom"]["pa"], found["top"]["pa"])


## Both heights, in the order of METERS, or [] while one way is missing.
static func heights(readings: Array) -> Array[float]:
	var out: Array[float] = []
	for meter: String in ElevatorCase.METERS:
		var found: Dictionary = pair_for(readings, meter)
		if found.is_empty():
			return []
		out.append(height_of(found))
	return out


## {} when right, else what is wrong with `value`, held against the two heights.
static func slip_for(singles: Array[float], value: Variant) -> Dictionary:
	var height: float = ElevatorCase._number(value)
	if height >= ElevatorCase.SWAP_M.x and height <= ElevatorCase.SWAP_M.y:
		return {}
	var off_middle: float = absf(height - (singles[0] + singles[1]) / 2.0)
	if absf(height - singles[0]) < off_middle or absf(height - singles[1]) < off_middle:
		return { "slip": "one_way" }
	return { "slip": "off" }


## The words the last wrong number was paid for, or "". From the saved book alone, so they are the
## same after a load and for a friend who comes later.
static func paid_hint(state: Dictionary) -> String:
	var wrong: int = int(state.get("swap_wrong", 0))
	if wrong == 0:
		return ""
	var singles: Array[float] = heights(state["readings"])
	var slip: Dictionary = slip_for(FAIR_M if singles.is_empty() else singles, wrong)
	return ElevatorCase.hint("swap", slip if not slip.is_empty() else { "slip": "off" })


# --- The host -----------------------------------------------------------------

## elevator_leave "swap". ElevatorBottom.leave has already seen that `who` stands at the lobby's port.
static func swap(farm: Node, seen: String) -> Dictionary:
	var state: Dictionary = farm.elevator_state
	if int(state["swap"]) != 0:
		return _no(line("swap_filed"))
	if not open(farm):
		return _no(line("not_yet"))
	var second_at: String = str(state["second_at"])
	if second_at not in ["", ElevatorCase.LOBBY]:
		return _no(line("swap_held").format({ "who": CoopUI.player_name(second_at, farm) }))
	if int(state["recorder_from"]) >= 0:
		return _no(line("recorder_first"))
	if not state["matched"] or second_at == "":
		return _no(line("not_yet"))
	# Two friends who press at once turn it round once, not there and back.
	if seen != seen_text(second_at, up_of(state)):
		return _no(line("changed"))
	state["up"] = bottom_meter(state)
	farm.elevator_changed.emit()
	return { "ok": true, "line": line("swapped_" + str(state["up"])) }


## elevator_answer "swap" from somebody on the hotel's floor. ElevatorSheet.answer has seen who it is.
static func answer(farm: Node, who: String, sent: String) -> Dictionary:
	if not ElevatorSheet._near(farm, who, ROOM_ID, "desk"):
		return _no(line("near_desk"))
	var state: Dictionary = farm.elevator_state
	if int(state["swap"]) != 0:
		return { "ok": true, "line": line("swap_filed") }
	if not open(farm):
		return _no(line("not_yet"))
	var value: int = number_in(sent)
	if value == 0:
		return _no(line("bad_number"))
	var singles: Array[float] = heights(state["readings"])
	if singles.is_empty():
		return _no(ElevatorCase.hint("swap", { "slip": "one_way" }))
	# This very number was paid for: the same words again, free, on a full evening too.
	if value == int(state["swap_wrong"]):
		return _no(paid_hint(state))
	# Before the judging, right and wrong alike: a full evening gives nothing away.
	if GameClock.waits_within(ElevatorSheet.HOUR):
		return _no(GameState.NO_TIME_TONIGHT)
	var slip: Dictionary = slip_for(singles, value)
	if not slip.is_empty():
		state["swap_wrong"] = value
		state["miss"] = mini(int(state["miss"]) + 1, ElevatorCase.MAX_MISS)
		farm.elevator_changed.emit()
		GameClock.advance(ElevatorSheet.HOUR)
		return { "ok": false, "line": ElevatorCase.hint("swap", slip), "cost": true }
	state["swap"] = value
	state["swap_wrong"] = 0
	state["up"] = ElevatorCase.FIRST
	state["recorder_from"] = -1
	state["second_at"] = ElevatorCase.LOBBY
	ElevatorMeeting.set_molt_day(farm)
	farm.elevator_changed.emit()
	return { "ok": true, "line": line("swap_right") }


## The whole number from 1 to 9999 in a text of plain digits, or 0.
static func number_in(sent: String) -> int:
	if sent.length() < 1 or sent.length() > 4:
		return 0
	for i: int in sent.length():
		if sent.unicode_at(i) < 48 or sent.unicode_at(i) > 57:
			return 0
	return sent.to_int()
