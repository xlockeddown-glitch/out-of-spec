extends RefCounted
## Slice 486: Fan Nine in co-op: one quest for both, each measures a drain, and two presses on
## the fan at once count once.

const Net: GDScript = preload("res://tests/test_pucker_coop.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const FAN: String = "fan_nine"
const DONE_BEFORE: Array[String] = ["pucker_up", "ten_times_sourer", "the_stone_that_quit", "how_much_lake", "one_drop_at_a_time"]

var _net: RefCounted


func test_fan_nine_is_shared_in_coop() -> String:
	_net = Net.new()
	return _net._play(_play_q6)


func _stand(who: String, at: Vector2) -> void:
	_net._host_end.commands.walkers.stand(who, Vector3(at.x, 0.0, at.y))


func _pipe(id: String) -> Vector2:
	return PuckerLook.pipe_at(id) + Vector2(0.0, 0.7)


func _door() -> Vector2:
	return PuckerLook.doorway_at() + Vector2(0.0, 1.1)


func _agree(farm: GameStateScript, copy: GameStateScript, mark: String) -> String:
	_net._now += 1000000
	_net._host_sync.tick(_net._now)
	if not _net._both(func() -> bool: return copy.pucker_state == farm.pucker_state and copy.quest_state.get(FAN) == farm.quest_state.get(FAN)):
		return "The guest has %s, the host %s." % [copy.pucker_state, farm.pucker_state]
	return "" if farm.pucker_stage == mark else "Expected mark '%s', got %s." % [mark, farm.pucker_state]


func _guest_does(guest: Node, at: Vector2, job: String, value: String) -> String:
	_stand((guest.commands.state as GameStateScript).local_player_id, at)
	return str(_net._ask(guest, &"pucker_do", [job, value]))


func _host_does(farm: GameStateScript, at: Vector2, job: String, value: String) -> String:
	_stand(farm.local_player_id, at)
	FarmCommands.guest = false
	return farm.pucker_do(job, value, farm.local_player_id)


## The hum as an ear beside the headwall gets it on this farm.
func _hum(state: Dictionary) -> float:
	return PuckerSounds.share(&"hum", PuckerCase.stage(state), PuckerLook.HEADWALL_AT, PuckerCase.fan_on(state))


func _both_see(farm: GameStateScript, copy: GameStateScript, miss: String) -> String:
	for state: Dictionary in [farm.pucker_state, copy.pucker_state]:
		if PuckerCase.view(state)["hint"] != PuckerCase.hint(miss) or PuckerCase.hint(miss) == "":
			return "Both should see the hint '%s': %s." % [miss, state]
	return ""


## The guest's press on the fan is on its way when the host presses it.
func _both_press(farm: GameStateScript, guest: Node) -> String:
	_stand((guest.commands.state as GameStateScript).local_player_id, _door())
	for link: Dictionary in _net._host_end._links.values():
		link["tokens"] = float(Net.SessionScript.BURST)
	var told: Array[int] = [0]
	var tell: Callable = func() -> void: told[0] += 1
	farm.pucker_changed.connect(tell)
	FarmCommands.guest = true
	guest.commands.guest = true
	var asked: Array = _net._request(guest, &"pucker_do", ["fan", ""])
	FarmCommands.guest = false
	var hosts: String = _host_does(farm, _door(), "fan", "")
	var answered: bool = _net._both(func() -> bool: return not asked.is_empty())
	farm.pucker_changed.disconnect(tell)
	if hosts != "" or not answered or asked[0] != PuckerCase.line("done_already"):
		return "Two presses at once were answered '%s' and %s." % [hosts, asked]
	if told[0] != 1:
		return "Two presses counted %d times." % told[0]
	return ""


func _play_q6(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var gid: String = copy.local_player_id
	var chair: Vector2 = PuckerCase.ODILE_AT
	for id: String in DONE_BEFORE:
		farm.quest_state[id] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [farm.local_player_id], "done": 1}
	farm.quest_state[FAN] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
	farm.pucker_state = {"mark": "q5", "day": GameClock.get_day_index()}
	farm.sticks_state = {"step": 3, "boots": true, "met": true, "read": false, "said": "", "day": -1}
	var said: Array[String] = []
	farm.phone_message.connect(func(text: String) -> void: said.append(text))
	var xp: int = farm.lab_xp

	var got: String = _guest_does(guest, chair, "log", "35")
	if got != "":
		return "The guest could not answer the log: %s" % got
	var why: String = _agree(farm, copy, "q5")
	if why == "":
		why = _both_see(farm, copy, "first")
	if why != "":
		return why
	got = _guest_does(guest, chair, "log", "9")
	why = _agree(farm, copy, "log") if got == "" else "The guest was refused the log: %s" % got
	if why != "":
		return why

	var drains: Dictionary = QuestGuide.where_is(QuestGuide._place_for_quest(copy, gid, FAN))
	if drains.get("at") != PuckerLook.pipe_at("7") or drains.within_m > PuckerCase.PIPE_M:
		return "The guest's arrow misses the middle drain."
	for press: Array in [["guest", "4", "log"], ["host", "7", "log"], ["guest", "9", "drains"]]:
		got = _guest_does(guest, _pipe(press[1]), "probe", press[1]) if press[0] == "guest" else _host_does(farm, _pipe(press[1]), "probe", press[1])
		if got != "":
			return "The %s could not measure drain %s: %s" % [press[0], press[1], got]
		why = _agree(farm, copy, press[2])
		if why != "":
			return why

	got = _host_does(farm, chair, "door", "7")
	why = _agree(farm, copy, "drains") if got == "" else "The host was refused Seven: %s" % got
	if why == "":
		why = _both_see(farm, copy, "seven")
	if why != "":
		return why
	got = _guest_does(guest, chair, "door", "9")
	why = _agree(farm, copy, "door") if got == "" else "The guest was refused Nine: %s" % got
	if why != "":
		return why

	var door: Dictionary = QuestGuide.where_is(QuestGuide._place_for_quest(farm, farm.local_player_id, FAN))
	if door.get("at") != PuckerLook.doorway_at() or door.within_m > PuckerCase.DOOR_M:
		return "The host's arrow misses the headwall door."
	if _hum(copy.pucker_state) <= 0.0:
		return "The guest should hear the hum at the open door."
	why = _both_press(farm, guest)
	if why == "":
		why = _agree(farm, copy, "door")
	if why != "":
		return why
	if copy.pucker_state.get("fan_off") != true or _hum(copy.pucker_state) != 0.0:
		return "The guest's hum did not stop: %s." % [copy.pucker_state]

	got = _guest_does(guest, _door(), "gate", "")
	why = _agree(farm, copy, "q6") if got == "" else "The guest could not shut the gate: %s" % got
	if why != "":
		return why
	for start: String in ["AGGIE: ", "ODILE: " + PuckerCase.line("say_fan_odile"), "WENDELL: "]:
		for log_lines: Array in [said, copy.phone_log]:
			var voice: int = log_lines.filter(func(text: String) -> bool: return text.begins_with(start)).size()
			if voice != 1:
				return "'%s' was posted %d times: %s" % [start, voice, log_lines]
	if int(farm.quest_state[FAN]["done"]) < 0 or farm.lab_xp - xp != 130:
		return "Fan Nine should be done for 130 lab XP, got %d." % (farm.lab_xp - xp)
	for who: String in [farm.local_player_id, gid]:
		var points: int = int((farm.quest_points.get(who, {}) as Dictionary).get(FAN, 0))
		if points != 1:
			return "%s has %d quest points, not 1." % [who, points]
	return ""
