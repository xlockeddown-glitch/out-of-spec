extends RefCounted
## Slice 484: The Stone That Quit and How Much Lake in co-op: shared quests, five drops by two
## players, wait refused with a friend there, and a guest's wrong answer moving the clock once.

const Net: GDScript = preload("res://tests/test_pucker_coop.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const UP: String = "pucker_up"
const TEN: String = "ten_times_sourer"
const STONE: String = "the_stone_that_quit"
const LAKE: String = "how_much_lake"

var _net: RefCounted


func test_quests_three_and_four_shared_in_coop() -> String:
	_net = Net.new()
	return _net._play(_play_q34)


func _open(farm: GameStateScript, id: String) -> void:
	farm.quest_state[id] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}


func _done(farm: GameStateScript, id: String) -> void:
	farm.quest_state[id] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [farm.local_player_id], "done": 1}


func _stand(who: String, at: Vector2) -> void:
	_net._host_end.commands.walkers.stand(who, Vector3(at.x, 0.0, at.y))


func _agree(farm: GameStateScript, copy: GameStateScript, mark: String) -> String:
	_net._now += 1000000
	_net._host_sync.tick(_net._now)
	if not _net._both(func() -> bool: return copy.pucker_state == farm.pucker_state):
		return "The guest has %s, the host %s." % [copy.pucker_state, farm.pucker_state]
	return "" if farm.pucker_stage == mark else "Expected mark '%s', got %s." % [mark, farm.pucker_state]


func _guest_does(guest: Node, at: Vector2, job: String, value: String) -> String:
	_stand((guest.commands.state as GameStateScript).local_player_id, at)
	return str(_net._ask(guest, &"pucker_do", [job, value]))


## The guest presses twice before the host has answered. The first counts, for `days`.
func _double_press(farm: GameStateScript, guest: Node, job: String, value: String, days: float) -> String:
	_stand((guest.commands.state as GameStateScript).local_player_id, PuckerCase.ODILE_AT)
	for link: Dictionary in _net._host_end._links.values():
		link["tokens"] = float(Net.SessionScript.BURST)
	var before: float = GameClock.elapsed_days
	var told: Array[int] = [0]
	var tell: Callable = func() -> void: told[0] += 1
	farm.pucker_changed.connect(tell)
	FarmCommands.guest = true
	guest.commands.guest = true
	var first: Array = _net._request(guest, &"pucker_do", [job, value])
	var second: Array = _net._request(guest, &"pucker_do", [job, value])
	FarmCommands.guest = false
	var answered: bool = _net._both(func() -> bool: return not first.is_empty() and not second.is_empty())
	# Anything still on its way would show now.
	var until: int = Time.get_ticks_msec() + 100
	_net._both(func() -> bool: return Time.get_ticks_msec() > until)
	farm.pucker_changed.disconnect(tell)
	if not answered or first[0] != "" or second[0] != FarmCommands.WAITING_TEXT:
		return "Two presses of %s '%s' were answered %s and %s." % [job, value, first, second]
	if told[0] != 1 or not is_equal_approx(GameClock.elapsed_days, before + days):
		return "Two presses of %s '%s' counted %d times and took %.2f h." % [job, value, told[0], (GameClock.elapsed_days - before) * 24.0]
	return ""


func _host_does(farm: GameStateScript, at: Vector2, job: String, value: String) -> String:
	_stand(farm.local_player_id, at)
	FarmCommands.guest = false
	return farm.pucker_do(job, value, farm.local_player_id)


func _play_q34(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var chair: Vector2 = PuckerCase.ODILE_AT
	var drum_spot: Vector2 = PuckerLook.DRUM_AT + Vector2(0.0, PuckerCase.PAN_CLEAR_M + 0.5)
	var sound_spot: Vector2 = PuckerCase.sound_at()
	_done(farm, UP)
	_done(farm, TEN)
	farm.pucker_state = {"mark": "q2", "day": GameClock.get_day_index()}
	_open(farm, STONE)
	if _host_does(farm, drum_spot, "weigh", "") != "":
		return "Host could not weigh basket in."
	var why: String = _agree(farm, copy, "q2")
	if why != "":
		return why
	# wait is refused with a friend there, and the clock stands still.
	var clock_before: float = GameClock.elapsed_days
	if _guest_does(guest, chair, "wait", "") != PuckerCase.line("wait_coop") or GameClock.elapsed_days != clock_before:
		return "wait should be refused in co-op without moving the clock."
	GameClock.elapsed_days += 1.0
	if _guest_does(guest, drum_spot, "weigh", "") != "":
		return "Guest could not weigh basket out."
	why = _agree(farm, copy, "basket")
	if why != "":
		return why
	# Guest's wrong answer moves the host's clock once.
	var hour: float = PuckerCase.WRONG_HOURS / GameClock.HOURS_PER_DAY
	var before_wrong: float = GameClock.elapsed_days
	if _guest_does(guest, chair, "why", "stone") != "":
		return "Guest's wrong answer should be taken."
	if not is_equal_approx(GameClock.elapsed_days - before_wrong, hour):
		return "Guest's wrong answer should move clock once."
	why = _agree(farm, copy, "basket")
	if why != "":
		return why
	# A double press of a wrong answer: the second one goes nowhere, so one hour and one miss.
	why = _double_press(farm, guest, "why", "stone", hour)
	if why == "":
		why = _agree(farm, copy, "basket")
	if why != "":
		return why
	if _host_does(farm, chair, "why", "coat") != "" or _guest_does(guest, drum_spot, "drum", "") != "":
		return "Could not advance through why and drum."
	GameClock.elapsed_days += 1.0
	if _host_does(farm, drum_spot, "weigh", "") != "":
		return "Host could not weigh drum."
	why = _agree(farm, copy, "q3")
	if why != "":
		return why
	_open(farm, LAKE)
	if _guest_does(guest, sound_spot, "line", "") != "":
		return "Guest could not hold line to stick."
	why = _agree(farm, copy, "line")
	if why != "":
		return why
	# Both players ask for the same square "a": first counts, second is refused free.
	if _host_does(farm, sound_spot, "drop", "a") != "":
		return "Host could not drop square a."
	if _guest_does(guest, sound_spot, "drop", "a") != PuckerCase.line("drop_twice"):
		return "Second ask for square a should be refused free."
	if _guest_does(guest, sound_spot, "drop", "b") != "" or _host_does(farm, sound_spot, "drop", "c") != "" \
			or _guest_does(guest, sound_spot, "drop", "d") != "" or _host_does(farm, sound_spot, "drop", "e") != "":
		return "Remaining four drops by two players failed."
	why = _agree(farm, copy, "drops")
	if why != "":
		return why
	why = _double_press(farm, guest, "volume", "85", hour)
	if why == "":
		why = _double_press(farm, guest, "volume", "339", 0.0)
	if why != "":
		return why
	why = _agree(farm, copy, "q4")
	if why == "" and int(farm.quest_state[LAKE]["done"]) < 0:
		why = "How Much Lake should be done at once."
	return why
