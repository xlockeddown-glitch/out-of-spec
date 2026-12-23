extends RefCounted
## Slice 485: One Drop at a Time in co-op: one quest for both, either player moves the fish's
## home until the pour, and two pours at once count once.

const Net: GDScript = preload("res://tests/test_pucker_coop.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const UP: String = "pucker_up"
const TEN: String = "ten_times_sourer"
const STONE: String = "the_stone_that_quit"
const LAKE: String = "how_much_lake"
const DROP: String = "one_drop_at_a_time"

var _net: RefCounted


func test_quest_five_is_shared_in_coop() -> String:
	_net = Net.new()
	return _net._play(_play_q5)


func _done(farm: GameStateScript, id: String) -> void:
	farm.quest_state[id] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [farm.local_player_id], "done": 1}


func _stand(who: String, at: Vector2) -> void:
	_net._host_end.commands.walkers.stand(who, Vector3(at.x, 0.0, at.y))


func _agree(farm: GameStateScript, copy: GameStateScript, mark: String) -> String:
	_net._now += 1000000
	_net._host_sync.tick(_net._now)
	if not _net._both(func() -> bool: return copy.pucker_state == farm.pucker_state and copy.quest_state.get(DROP) == farm.quest_state.get(DROP)):
		return "The guest has %s, the host %s." % [copy.pucker_state, farm.pucker_state]
	return "" if farm.pucker_stage == mark else "Expected mark '%s', got %s." % [mark, farm.pucker_state]


func _guest_does(guest: Node, at: Vector2, job: String, value: String) -> String:
	_stand((guest.commands.state as GameStateScript).local_player_id, at)
	return str(_net._ask(guest, &"pucker_do", [job, value]))


func _host_does(farm: GameStateScript, at: Vector2, job: String, value: String) -> String:
	_stand(farm.local_player_id, at)
	FarmCommands.guest = false
	return farm.pucker_do(job, value, farm.local_player_id)


## The guest's pour is on its way when the host pours.
func _both_pour(farm: GameStateScript, guest: Node) -> String:
	var gid: String = (guest.commands.state as GameStateScript).local_player_id
	_stand(gid, PuckerCase.sound_at())
	for link: Dictionary in _net._host_end._links.values():
		link["tokens"] = float(Net.SessionScript.BURST)
	var xp: int = farm.lab_xp
	var told: Array[int] = [0]
	var tell: Callable = func() -> void: told[0] += 1
	farm.pucker_changed.connect(tell)
	FarmCommands.guest = true
	guest.commands.guest = true
	var asked: Array = _net._request(guest, &"pucker_do", ["pour", ""])
	FarmCommands.guest = false
	var hosts: String = _host_does(farm, PuckerCase.sound_at(), "pour", "")
	var answered: bool = _net._both(func() -> bool: return not asked.is_empty())
	farm.pucker_changed.disconnect(tell)
	if hosts != "" or not answered or asked[0] != PuckerCase.line("done_already"):
		return "Two pours at once were answered '%s' and %s." % [hosts, asked]
	if told[0] != 1 or farm.lab_xp - xp != 110:
		return "Two pours counted %d times and gave %d lab XP." % [told[0], farm.lab_xp - xp]
	for who: String in [farm.local_player_id, gid]:
		var points: int = int((farm.quest_points.get(who, {}) as Dictionary).get(DROP, 0))
		if points != 1:
			return "%s has %d quest points, not 1." % [who, points]
	return ""


func _play_q5(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var chair: Vector2 = PuckerCase.ODILE_AT
	for id: String in [UP, TEN, STONE, LAKE]:
		_done(farm, id)
	farm.quest_state[DROP] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
	farm.pucker_state = {"mark": "q4", "day": GameClock.get_day_index()}
	var end_reading: String = "%.1f" % (DataManager.get_number(&"pucker", "tube_start_ml", NAN) + PuckerCase.dose_ml())
	var said: String = _guest_does(guest, chair, "titrate", end_reading)
	if said != "":
		return "The guest could not titrate: %s" % said
	var why: String = _agree(farm, copy, "titrated")
	if why != "":
		return why
	said = _host_does(farm, chair, "dose", "%s:%s" % [PuckerCase.dose_choices()[2], PuckerCase.doubt_choices()[1]])
	if said != "":
		return "The host could not weigh the dose: %s" % said
	why = _agree(farm, copy, "dosed")
	if why != "":
		return why
	# Both choose, and whoever pressed last has it, on both farms.
	for press: Array in [["guest", "cove"], ["host", "drip"], ["guest", "cove"], ["guest", "drip"], ["host", "cove"], ["guest", "drip"]]:
		said = _guest_does(guest, chair, "refuge", press[1]) if press[0] == "guest" else _host_does(farm, chair, "refuge", press[1])
		if said != "":
			return "The %s could not choose '%s': %s" % [press[0], press[1], said]
		why = _agree(farm, copy, "refuge")
		if why != "":
			return why
		if PuckerCase.refuge_of(farm.pucker_state) != press[1] or PuckerCase.refuge_of(copy.pucker_state) != press[1]:
			return "After the %s chose '%s' the farms have %s and %s." % [press[0], press[1], farm.pucker_state, copy.pucker_state]
	said = _guest_does(guest, chair, "guess", "less")
	if said != "" or _host_does(farm, chair, "guess", "half") != PuckerCase.line("done_already"):
		return "Only the first guess should count: '%s', %s." % [said, farm.pucker_state]
	why = _agree(farm, copy, "refuge")
	if why == "":
		if _host_does(farm, chair, "refuge", "cove") != "" or _guest_does(guest, chair, "refuge", "drip") != "":
			return "Both players should be able to move the fish until the pour."
		why = _agree(farm, copy, "refuge")
	if why == "":
		why = _both_pour(farm, guest)
	if why == "":
		why = _agree(farm, copy, "q5")
	if why != "":
		return why
	if int(farm.quest_state[DROP]["done"]) < 0:
		return "One Drop at a Time should be done."
	var poured: Dictionary = farm.pucker_state.duplicate(true)
	if _guest_does(guest, chair, "refuge", "cove") != PuckerCase.line("done_already") or farm.pucker_state != poured:
		return "After the pour the guest's move should be refused: %s" % [farm.pucker_state]
	why = _agree(farm, copy, "q5")
	if why == "" and PuckerCase.refuge_of(copy.pucker_state) != "drip":
		why = "The guest lost the fish's home: %s" % [copy.pucker_state]
	return why
