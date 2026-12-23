extends RefCounted
## Slice 483: the first two lake quests with a guest: the work is shared, a wrong answer shows its
## hint to both, and a spot is judged by where the guest stands.

## The two farms and the wire between them, as slice 481's test sets them up.
const Net: GDScript = preload("res://tests/test_pucker_coop.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const UP: String = "pucker_up"
const TEN: String = "ten_times_sourer"

var _net: RefCounted


func test_quest_one_shared_by_a_guest_and_the_host() -> String:
	_net = Net.new()
	return _net._play(_quest_one)


func test_quest_two_shared_by_a_guest_and_the_host() -> String:
	_net = Net.new()
	return _net._play(_quest_two)


func _open(farm: GameStateScript, id: String) -> void:
	farm.quest_state[id] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}


func _stand(who: String, at: Vector2) -> void:
	_net._host_end.commands.walkers.stand(who, Vector3(at.x, 0.0, at.y))


## "" once the guest's lake is the host's, at `mark`.
func _agree(farm: GameStateScript, copy: GameStateScript, mark: String) -> String:
	_net._now += 1000000
	_net._host_sync.tick(_net._now)
	if not _net._both(func() -> bool: return copy.pucker_state == farm.pucker_state):
		return "The guest has %s, the host %s." % [copy.pucker_state, farm.pucker_state]
	return "" if farm.pucker_stage == mark else "Expected mark '%s', got %s." % [mark, farm.pucker_state]


func _guest_does(guest: Node, at: Vector2, job: String, value: String) -> String:
	_stand((guest.commands.state as GameStateScript).local_player_id, at)
	return str(_net._ask(guest, &"pucker_do", [job, value]))


func _host_does(farm: GameStateScript, at: Vector2, job: String, value: String) -> String:
	_stand(farm.local_player_id, at)
	FarmCommands.guest = false
	return farm.pucker_do(job, value, farm.local_player_id)


func _quest_one(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var gid: String = copy.local_player_id
	var chair: Vector2 = PuckerCase.ODILE_AT
	_open(farm, UP)
	if _host_does(farm, chair, "meet", "") != "":
		return "The host could not meet her."
	var odd: String = ""
	for id: StringName in Fishing.page_ids("pucker"):
		if Fishing.species(id).get("release", false):
			odd = String(id)
			break
	# The guest's own fish, in the guest's own log.
	Fishing.record_catch(farm, gid, {"species": odd, "length_cm": 20.0, "weight_kg": 0.2, "stars": 1, "size_pos": 0.5})
	PuckerCase.landed(farm)
	var why: String = _agree(farm, copy, "fished")
	if why != "":
		return why
	var hour: float = PuckerCase.WRONG_HOURS / GameClock.HOURS_PER_DAY
	var before: float = GameClock.elapsed_days
	if _guest_does(guest, chair, "bottles", "7+10") != "":
		return "The guest's wrong answer should be taken."
	if not is_equal_approx(GameClock.elapsed_days - before, hour):
		return "A guest's wrong answer should cost one hour once, not %s days." % (GameClock.elapsed_days - before)
	why = _agree(farm, copy, "fished")
	if why != "":
		return why
	var hint: String = PuckerCase.view(farm.pucker_state).hint
	if hint == "" or PuckerCase.view(copy.pucker_state).hint != hint or hint != PuckerCase.hint("7_10"):
		return "Both should see the hint for that answer."
	# Too far for the guest, though the host is right by the chair.
	_stand(farm.local_player_id, chair)
	if _guest_does(guest, chair + Vector2(0.0, PuckerCase.TALK_M + 2.0), "bottles", "3+7") != PuckerCase.line("too_far"):
		return "The guest is judged by where the guest stands."
	if _host_does(farm, chair, "bottles", "3+7") != "":
		return "The host's right answer should be taken."
	why = _agree(farm, copy, "set")
	if why != "":
		return why
	if copy.pucker_state.has("miss"):
		return "The hint should be gone on both sides."
	if _guest_does(guest, chair, "lake_ph", PuckerCase.lake_value("3+7")) != "":
		return "The guest's right answer should be taken."
	why = _agree(farm, copy, "q1")
	if why == "" and int(farm.quest_state[UP]["done"]) < 0:
		why = "Pucker Up should be done the same moment."
	return why


func _quest_two(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	farm.pucker_state = {"mark": "q1", "day": 1}
	_open(farm, TEN)
	var rust: Vector2 = PuckerCase.stream_at("rust")
	var middling: Vector2 = PuckerCase.stream_at("middling")
	var clean: Vector2 = PuckerCase.stream_at("clean")
	# The host is at the Rust; the guest, by the Clean, can't measure the Rust.
	_stand(farm.local_player_id, rust)
	if _guest_does(guest, clean, "flow", "rust") != PuckerCase.line("stream_far"):
		return "The guest at another stream should be refused."
	if _host_does(farm, rust, "flow", "rust") != "" or _guest_does(guest, middling, "flow", "middling") != "":
		return "Two players at two streams should both count."
	if farm.pucker_state.get("flows") != ["rust", "middling"]:
		return "Both streams should be kept: %s" % farm.pucker_state
	var why: String = _agree(farm, copy, "q1")
	if why != "":
		return why
	if _guest_does(guest, rust, "flow", "rust") != PuckerCase.line("stream_twice"):
		return "A stream the host measured is done for the guest too."
	if _guest_does(guest, clean, "flow", "clean") != "":
		return "The third stream should be taken."
	why = _agree(farm, copy, "flows")
	if why != "":
		return why
	for step: Array in [[true, clean, "clean"], [false, rust, "rust"], [true, middling, "middling"]]:
		var said: String = _guest_does(guest, step[1], "ph", step[2]) if step[0] else _host_does(farm, step[1], "ph", step[2])
		if said != "":
			return "The meter at %s was refused: %s" % [step[2], said]
	why = _agree(farm, copy, "sours")
	if why != "":
		return why
	if _guest_does(guest, PuckerCase.ODILE_AT, "culprit", "rust:100") != "":
		return "The guest's right answer should be taken."
	why = _agree(farm, copy, "culprit")
	if why != "":
		return why
	# The host stands where the pan goes: the guest can't set it down on anybody.
	_stand(farm.local_player_id, PuckerLook.PAN_AT)
	var beside: Vector2 = PuckerLook.PAN_AT + Vector2(0.0, PuckerCase.PAN_CLEAR_M + 0.5)
	if _guest_does(guest, beside, "pan", "") != PuckerCase.line("step_back"):
		return "The pan should wait for the host to step back."
	_stand(farm.local_player_id, PuckerCase.ODILE_AT)
	if _guest_does(guest, beside, "pan", "") != "":
		return "The pan should go down."
	why = _agree(farm, copy, "q2")
	if why == "" and int(farm.quest_state[TEN]["done"]) < 0:
		why = "Ten Times Sourer should be done the same moment."
	return why
