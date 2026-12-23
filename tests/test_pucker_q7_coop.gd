extends RefCounted
## Opening Day across two live sessions. The guest can finish it alone or race the host.

const Net := preload("res://tests/test_pucker_coop.gd")
const Day := preload("res://tests/test_pucker_q7.gd")
const State := preload("res://scripts/autoload/GameState.gd")

var _net: RefCounted


func test_guest_does_every_job() -> String:
	_net = Net.new()
	return _net._play(_play.bind(false))


func test_two_players_press_at_once() -> String:
	_net = Net.new()
	return _net._play(_play.bind(true))


func _stand(who: String, job: String) -> void:
	var at: Vector2 = Day.place(job)
	_net._host_end.commands.walkers.stand(who, Vector3(at.x, 0.0, at.y))


func _agree(farm: State, copy: State) -> bool:
	_net._now += 1000000
	_net._host_sync.tick(_net._now)
	return _net._both(func() -> bool:
		return copy.pucker_state == farm.pucker_state and copy.quest_state.get(Day.QUEST) == farm.quest_state.get(Day.QUEST) and copy.decor_found == farm.decor_found)


## The guest has already sent a command when the host answers the same page.
func _race(farm: State, guest: Node, job: String, value: String, late: String = "done_already") -> String:
	_stand(farm.local_player_id, job)
	for link: Dictionary in _net._host_end._links.values():
		link["tokens"] = float(Net.SessionScript.BURST)
	var changes: Array = []
	var note: Callable = func() -> void: changes.append(farm.pucker_stage)
	farm.pucker_changed.connect(note)
	FarmCommands.guest = true
	guest.commands.guest = true
	var answer: Array = _net._request(guest, &"pucker_do", [job, value])
	FarmCommands.guest = false
	var host: String = farm.pucker_do(job, value, farm.local_player_id)
	var answered: bool = _net._both(func() -> bool: return not answer.is_empty())
	farm.pucker_changed.disconnect(note)
	if not answered or host != "" or answer != [PuckerCase.line(late)] or changes.size() != 1:
		return "%s race gave host '%s', guest %s and changes %s." % [job, host, answer, changes]
	return ""


func _play(farm: State, guest: Node, race: bool) -> String:
	var copy: State = guest.commands.state
	var gid: String = copy.local_player_id
	for id: String in Day.BEFORE:
		farm.quest_state[id] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [farm.local_player_id], "done": 1}
	farm.quest_state[Day.QUEST] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
	farm.pucker_state = {"mark": "q6", "day": 1, "refuge": "drip"}
	var xp: int = farm.lab_xp
	if not _agree(farm, copy):
		return "The guest didn't get Opening Day."
	for row: Array in Day.PLAY:
		var job: String = row[1]
		_stand(gid, job)
		if job in ["jar", "top_up"]:
			var wrong: Array = Day.WRONG[1 if job == "jar" else 3]
			var now: float = GameClock.elapsed_days
			var reply: Variant = _race(farm, guest, job, wrong[2], "answered_first") if race else _net._ask(guest, &"pucker_do", [job, wrong[2]])
			if reply != "" or not _agree(farm, copy) or PuckerCase.view(copy.pucker_state).hint != PuckerCase.hint(wrong[3]):
				return "The guest missed the hint for %s: %s." % [job, reply]
			if not is_equal_approx((GameClock.elapsed_days - now) * 24.0, 1.0):
				return "The guest's wrong card should cost one hour."
		var before: float = GameClock.elapsed_days
		var why: String
		if race and job in ["jar", "pour_most", "top_up", "open"]:
			why = _race(farm, guest, job, row[2])
		else:
			why = str(_net._ask(guest, &"pucker_do", [job, row[2]]))
		if why != "" or not _agree(farm, copy) or copy.pucker_stage != row[3] or GameClock.elapsed_days != before:
			return "%s: '%s', host %s, guest %s." % [job, why, farm.pucker_state, copy.pucker_state]
	var loaded := State.new()
	loaded.build_registry()
	var problem: String = loaded.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
	if problem == "":
		loaded.update_quests_on_load()
		for state: State in [farm, copy, loaded]:
			if not QuestEngine.is_done(state, Day.QUEST) or state.lab_xp != xp + 150 or state.decor_stock(Day.CHAIR) != 1:
				problem = "Expected one chair and 150 XP, got %s and %s." % [state.decor_stock(Day.CHAIR), state.lab_xp - xp]
			for who: String in [farm.local_player_id, gid]:
				if state.quest_points.get(who, {}).get(Day.QUEST, 0) != 1:
					problem = "Expected one Opening Day point for %s." % who
	loaded.free()
	return problem
