class_name ElevatorBottom
extends RefCounted
## Host rules for the second barometer, holding the bottom, matching and the recorder tape
## (slice 535). All three commands are free and never advance the clock.

const QUEST_ID: String = "someone_stays_down"
const TAPE_STEP: int = 5
const TAPE_LINES: int = 5
const TAPE_MAX_GAP: int = 2
const MATCH_GIVE: int = 1


static func line(key: String) -> String:
	return ElevatorSheet.line(key)


## A line that names the barometer that stays down. For the first one it is "<key>_first".
static func bottom_line(state: Dictionary, key: String) -> String:
	return line(key + "_first" if ElevatorSwap.bottom_meter(state) == ElevatorCase.FIRST else key)


static func _no(why: String) -> Dictionary:
	return { "ok": false, "line": why }


static func _yes(words: String) -> Dictionary:
	return { "ok": true, "line": words }


## A hold counts only while the holder is present, on foot, in the lobby and in reach of the port.
## Called first in every elevator command and whenever a walker in the lobby moves, leaves or drops out.
static func check_hold(farm: Node) -> bool:
	if FarmCommands.guest or farm == null:
		return false
	var state: Dictionary = farm.elevator_state
	var holder: String = str(state["second_at"])
	if holder == "" or holder == ElevatorCase.LOBBY:
		return false
	var walkers: Node = farm._walkers()
	if holder in farm.players_present() and holder != farm.MANAGER_ID and not farm.robots.has(holder) \
			and not walkers.is_riding(holder) and walkers._area_of(holder) == ElevatorRooms.LOBBY_ID \
			and ElevatorSheet._near(farm, holder, ElevatorRooms.LOBBY_ID, "port"):
		return false
	state["second_at"] = ElevatorCase.LOBBY
	farm.elevator_changed.emit()
	return true


static func leave(farm: Node, who: String, how: String, seen: String) -> Dictionary:
	check_hold(farm)
	var why: String = ElevatorSheet._who_problem(farm, who)
	if why != "":
		return _no(why)
	if how not in ["fetch", "hold", "let_go", "record", "stop", "swap"]:
		return _no(line("unknown_how"))
	var room: String = farm._walkers()._area_of(who)
	if how == "fetch":
		if room != ElevatorRooms.LOBBY_ID:
			return _no(line("wrong_room"))
		if not ElevatorSheet._near(farm, who, ElevatorRooms.LOBBY_ID, "rack"):
			return _no(ElevatorQuests.line("near"))
	else:
		if room != ElevatorRooms.LOBBY_ID:
			return _no(line("wrong_room"))
		if not ElevatorSheet._near(farm, who, ElevatorRooms.LOBBY_ID, "port"):
			return _no(line("near_port"))
	if how == "swap":
		return ElevatorSwap.swap(farm, seen)
	var state: Dictionary = farm.elevator_state
	# A repeat of what is already so answers ok and writes nothing; checked before `seen`.
	if (how == "fetch" and state["second_at"] != "") \
			or (how == "hold" and state["second_at"] == who) \
			or (how == "let_go" and state["second_at"] == ElevatorCase.LOBBY) \
			or (how == "record" and int(state["recorder_from"]) >= 0) \
			or (how == "stop" and int(state["recorder_from"]) < 0):
		var key: String = { "fetch": "fetched", "hold": "holding", "let_go": "let_go", "record": "recording", "stop": "stopped" }[how]
		return _yes(bottom_line(state, key) if how in ["hold", "let_go"] else line(key))
	if seen != str(state["second_at"]):
		return _no(line("changed"))
	match how:
		"fetch":
			if state["stage"] != "ordered" or not farm.quest_state.has(QUEST_ID):
				return _no(line("not_yet"))
			state["second_at"] = ElevatorCase.LOBBY
			state["front_from"] = ElevatorCase.minute_at(GameClock.elapsed_days)
			farm.elevator_changed.emit()
			return _yes(line("fetched"))
		"hold":
			if state["second_at"] == "":
				return _no(line("second"))
			if int(state["recorder_from"]) >= 0:
				return _no(bottom_line(state, "recorder_on"))
			state["second_at"] = who
			farm.elevator_changed.emit()
			return _yes(bottom_line(state, "holding"))
		"let_go":
			if state["second_at"] != who:
				return _no(bottom_line(state, "not_holder"))
			state["second_at"] = ElevatorCase.LOBBY
			farm.elevator_changed.emit()
			return _yes(bottom_line(state, "let_go"))
		"record":
			if state["second_at"] != ElevatorCase.LOBBY:
				return _no(line("second") if state["second_at"] == "" else line(ElevatorSwap.bottom_meter(state) + "_held").format({ "who": CoopUI.player_name(state["second_at"], farm) }))
			state["recorder_from"] = ElevatorCase.minute_at(GameClock.elapsed_days)
			farm.elevator_changed.emit()
			return _yes(line("recording"))
		"stop":
			state["recorder_from"] = -1
			farm.elevator_changed.emit()
			return _yes(line("stopped"))
	return _no(line("unknown_how"))


static func match_meters(farm: Node, who: String, pa: int) -> Dictionary:
	check_hold(farm)
	var why: String = ElevatorSheet._who_problem(farm, who)
	if why != "":
		return _no(why)
	var room: String = farm._walkers()._area_of(who)
	if room != ElevatorRooms.LOBBY_ID:
		return _no(line("wrong_room"))
	if not ElevatorSheet._near(farm, who, ElevatorRooms.LOBBY_ID, "port"):
		return _no(line("near_port"))
	var state: Dictionary = farm.elevator_state
	if not ElevatorCar.runs(state):
		return _no(ElevatorRoom.say("port"))
	if state["second_at"] == "":
		return _no(line("second"))
	if state["matched"]:
		return _yes(line("met"))
	var pair: Dictionary = _newest_lobby_pair(state["readings"])
	if pair.is_empty():
		return _no(line("match_missing"))
	var diff: int = int(pair["second"]["pa"]) - int(pair["first"]["pa"])
	if pa >= diff - MATCH_GIVE and pa <= diff + MATCH_GIVE:
		state["matched"] = true
		farm.elevator_changed.emit()
		return _yes(line("matched"))
	var said: Dictionary = _no(line("match_wrong"))
	said["wrong"] = true  # The page clears the choice for this, not for a refusal.
	return said


## The newest pair of a FIRST and a SECOND outside reading at the lobby port at most SHEET_MIN apart.
static func _newest_lobby_pair(readings: Array) -> Dictionary:
	var best_first: Dictionary = {}
	var best_second: Dictionary = {}
	var best_max: int = -1
	var best_gap: int = ElevatorCase.SHEET_MIN + 1
	for i: int in range(readings.size() - 1, -1, -1):
		var a: Dictionary = readings[i]
		if not a["port"] or a["place"] != ElevatorCase.LOBBY or a["meter"] != ElevatorCase.FIRST:
			continue
		for j: int in range(readings.size() - 1, -1, -1):
			var b: Dictionary = readings[j]
			if not b["port"] or b["place"] != ElevatorCase.LOBBY or b["meter"] != ElevatorCase.SECOND:
				continue
			var gap: int = absi(int(a["at"]) - int(b["at"]))
			if gap > ElevatorCase.SHEET_MIN:
				continue
			var top_at: int = maxi(int(a["at"]), int(b["at"]))
			if top_at > best_max or (top_at == best_max and gap < best_gap):
				best_max = top_at
				best_gap = gap
				best_first = a
				best_second = b
	if best_first.is_empty():
		return {}
	return { "first": best_first, "second": best_second }


static func tape(farm: Node, who: String, place: String, top_at: int, line_min: int) -> Dictionary:
	check_hold(farm)
	var why: String = ElevatorSheet._who_problem(farm, who)
	if why != "":
		return _no(why)
	var state: Dictionary = farm.elevator_state
	var room: String = farm._walkers()._area_of(who)
	if room == ElevatorRooms.CAR_ID and ElevatorCar.moving(state["car"], GameClock.elapsed_days):
		return _no(ElevatorCar.line("moving"))
	if not (ElevatorRooms.CELLS[room] as Dictionary).has("port"):
		return _no(line("wrong_room"))
	if not ElevatorSheet._near(farm, who, room, "port"):
		return _no(line("near_port"))
	if not ElevatorCar.runs(state):
		return _no(ElevatorRoom.say("port"))
	var down: String = ElevatorSwap.bottom_meter(state)
	var rec_from: int = int(state["recorder_from"])
	if rec_from < 0:
		return _no(line("no_tape"))
	if place not in ElevatorCase.FLOORS:
		return _no(line("bad_place"))
	var newest_at: int = newest_outside_at(state["readings"], place)
	if newest_at < 0:
		return _no(line("no_top"))
	if top_at != newest_at:
		return _no(line("newer_top"))
	var now: int = ElevatorCase.minute_at(GameClock.elapsed_days)
	if line_min == -1:
		var nearest: int = rec_from + roundi(float(top_at - rec_from) / float(TAPE_STEP)) * TAPE_STEP
		if nearest < rec_from:
			return _no(line("older_than_tape"))
		if nearest > now:
			return _no(line("pen_not_round"))
		var count: int = mini(TAPE_LINES, (now - rec_from) / TAPE_STEP + 1)
		var row_idx: int = posmod(hash("%s:%d" % [place, top_at]), TAPE_LINES)
		var start: int = nearest - row_idx * TAPE_STEP
		var max_start: int = rec_from + ((now - rec_from) / TAPE_STEP - (count - 1)) * TAPE_STEP
		start = maxi(rec_from, mini(start, max_start))
		var parts: PackedStringArray = []
		for k: int in count:
			var m: int = start + k * TAPE_STEP
			var pa: int = ElevatorCase.read_pa(farm.world_seed, ElevatorCase.LOBBY, down, true, m, state["front_from"])
			parts.append("%d=%d" % [m, pa])
		return { "ok": true, "line": "", "tape": ",".join(parts) }
	if line_min < -1:
		return _no(line("bad_line"))
	if line_min < rec_from:
		return _no(line("older_than_tape"))
	if line_min > now:
		return _no(line("pen_not_round"))
	if (line_min - rec_from) % TAPE_STEP != 0:
		return _no(line("bad_line"))
	var gap: int = absi(line_min - top_at)
	if gap > TAPE_MAX_GAP:
		return _no(line("line_off").format({ "minutes": SP811.integer(gap) }))
	for old: Dictionary in state["readings"]:
		if old["place"] == ElevatorCase.LOBBY and old["meter"] == down and old["port"] and int(old["at"]) == line_min:
			return { "ok": true, "line": "", "row": old.duplicate(true) }
	var row: Dictionary = {
		"place": ElevatorCase.LOBBY,
		"meter": down,
		"port": true,
		"pa": ElevatorCase.read_pa(farm.world_seed, ElevatorCase.LOBBY, down, true, line_min, state["front_from"]),
		"at": line_min,
		"by": "recorder",
	}
	ElevatorCase.add_reading(state["readings"], row)
	farm.elevator_changed.emit()
	return { "ok": true, "line": "", "row": row.duplicate(true) }


## The minute of the newest outside reading at `place`, or -1.
static func newest_outside_at(readings: Array, place: String) -> int:
	var newest: int = -1
	for row: Dictionary in readings:
		if row["port"] and row["place"] == place and int(row["at"]) > newest:
			newest = int(row["at"])
	return newest
