extends "res://tests/coop_net.gd"
## Orin's survey over a real connection (slice 406). The guest measures, answers and digs
## through the host, and never holds where a pin really is.

const SEED: int = 406
const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")

var _host_end: Node
var _host_sync: Node
var _syncs: Array[Node] = []
var _walkers: Array[Node] = []
var _stopped: Array[String] = []
var _days: Dictionary = {}
var _now: int = 0


func _both(done: Callable) -> bool:
	var deadline: int = Time.get_ticks_msec() + 3000
	var ok: bool = false
	while not ok and Time.get_ticks_msec() < deadline:
		FarmCommands.guest = false
		_host_end.poll()
		var host_day: float = GameClock.elapsed_days
		FarmCommands.guest = true
		for end: Node in _sessions:
			if end != _host_end:
				GameClock.elapsed_days = _days.get(end, host_day)
				end.poll()
				_days[end] = GameClock.elapsed_days
		FarmCommands.guest = false
		GameClock.elapsed_days = host_day
		ok = done.call()
		OS.delay_msec(1)
	return ok


func _watch(end: Node) -> Node:
	var sync: Node = SyncScript.new()
	var farm: GameStateScript = end.commands.state
	sync.start(end, farm)
	sync.stopped.connect(func(message: String) -> void: _stopped.append(message))
	_syncs.append(sync)
	var walkers: Node = WalkersScript.new()
	walkers.start(end, farm, null)
	farm.walkers_node = walkers
	end.commands.walkers = walkers
	_walkers.append(walkers)
	return sync


func _join() -> Node:
	var end: Node = _session()
	var sync: Node = _watch(end)
	end.join(LOCAL, _host_end.port())
	return end if _both(func() -> bool: return sync.has_farm()) else null


func _play(body: Callable) -> String:
	var held_guest: bool = FarmCommands.guest
	var held_day: float = GameClock.elapsed_days
	var held_speed: float = GameClock.seconds_per_day
	var held_paused: bool = GameClock.paused
	var held_waits: bool = GameClock.morning_waits
	var held_open: bool = SaveGame.farm_open
	var held_players: Array[String] = CoopSession.players.duplicate()
	var held_beds: Array[String] = CoopBeds.in_bed.duplicate()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)  # [PLACEHOLDER] test clock
	GameClock.morning_waits = false
	GameClock.paused = true
	SaveGame.farm_open = false
	FarmCommands.guest = false
	_host_end = _host()
	_host_sync = _watch(_host_end)
	var farm: GameStateScript = _host_end.commands.state
	farm.set_world_seed(SEED)
	farm.reset_credibility()
	farm.steering.error = 0.0
	var guest: Node = _join()
	var problem: String = "The guest got no farm: %s" % [_stopped]
	if guest != null:
		CoopSession.players.assign(_host_end.players)
		var result: Variant = body.call(farm, guest)
		problem = result if result is String else "The test stopped early."
	if problem == "" and not _stopped.is_empty():
		problem = "A guest dropped: %s" % [_stopped]
	for node: Node in _walkers + _syncs:
		node.free()
	_walkers.clear()
	_syncs.clear()
	_days.clear()
	_stopped.clear()
	problem = _finish(problem)
	CoopSession.players.assign(held_players)
	CoopBeds.in_bed.assign(held_beds)
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held_day
	GameClock.seconds_per_day = held_speed
	GameClock.paused = held_paused
	GameClock.morning_waits = held_waits
	SaveGame.farm_open = held_open
	return problem


func _ask(end: Node, action: StringName, args: Array = []) -> Variant:
	var got: Array = _request(end, action, args)
	if not _both(func() -> bool: return not got.is_empty()):
		return "No answer to %s." % action
	return got[0]


## "" when the host took it, else what it said.
func _does(end: Node, action: StringName, args: Array = []) -> String:
	var answer: Variant = _ask(end, action, args)
	if not answer is Dictionary or not answer.has("ok"):
		return "%s answered %s." % [action, answer]
	var keys: Array = answer.keys()
	keys.sort()
	if keys != ["line", "ok"]:
		return "%s answered more than a line: %s" % [action, keys]
	return "" if answer.ok else "%s: %s" % [action, answer.line]


func _same(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.survey_state == farm.survey_state and copy.quest_state == farm.quest_state)


func _walk(who: String, at: Vector2) -> void:
	_host_end.commands.walkers.stand(who, Vector3(at.x, 0.0, at.y))


## Orin's beacons are out, so he phones about the pins.
func _ask_for_it(farm: GameStateScript) -> void:
	farm.beacons_placed.assign(LavaHub.SPOTS.keys())
	farm.quest_state["beacon_run"] = { "accepted": 5, "steps_done": ["place"], "base": {}, "shown": {}, "players": [], "done": 5 }
	if QuestEngine.update(farm, farm.players_present(), true, {}, SurveyCase.QUESTS):
		farm.quests_changed.emit()


func _sent(farm: GameStateScript) -> String:
	return var_to_str(SaveGame.from_bytes(FarmSync.capture(farm), "sync"))


## The guest holds no secret, the host sends the same farm wherever the pins really are, and
## the mark is only what the shared readings give. (Looking for the pins' numbers in the sync
## fails by chance: a good mark is within metres of the pin and can share a coordinate.)
func _secret_hidden(farm: GameStateScript, guest: Node) -> String:
	if not (guest.commands.state as GameStateScript).survey_secret.is_empty():
		return "The guest's copy holds the pins."
	if farm.survey_secret.is_empty():
		return "The host should have drawn the pins by now."
	var sent: String = _sent(farm)
	if sent.contains("survey_secret") or not sent.contains("survey_state"):
		return "The sync sends the secret, or not the survey."
	var real: Dictionary = farm.survey_secret
	farm.survey_secret = SurveyCase.draw_secret(SEED)
	var elsewhere: String = _sent(farm)
	var moved: bool = farm.survey_secret != real
	farm.survey_secret = real
	if not moved or elsewhere != sent:
		return "What the host sends should be the same wherever the pins really are."
	var state: Dictionary = guest.commands.state.survey_state
	if not (state.answer as Dictionary).is_empty():
		var given: Dictionary = SurveyCase.fit(state.answer.kind, SurveyCase.kept(state))
		if state.answer.at != given.at or state.answer.radius != given.radius:
			return "The mark should come from the shared readings alone."
	return ""


func _foot(farm: GameStateScript, pin: int) -> Vector2:
	return SurveyCase.pin_spot(SurveyCase.sight_of(farm.survey_state, pin))


func test_guest_plays_the_survey_through_the_host() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		_walk(gid, SurveyCase.cross_at(1))
		if _does(guest, &"survey_sight") == "":
			return "The guest sighted before Orin asked."
		_ask_for_it(farm)
		if not _same(guest) or not SurveyCase.open(copy):
			return "The guest should see Orin's quest."
		for pin: int in SurveyCase.FLAGGED:
			_walk(gid, SurveyCase.cross_at(pin))
			var why: String = _does(guest, &"survey_sight")
			if why != "":
				return why
		if not _same(guest) or copy.survey_stage != "sighted" or copy.survey_state.sights.size() != 4:
			return "The guest should see four arrows."
		var hidden: String = _secret_hidden(farm, guest)
		if hidden != "":
			return hidden
		_walk(gid, _foot(copy, SurveyCase.ROZ_PIN))
		var said: String = _does(guest, &"survey_look")
		_walk(gid, SurveyCase.cross_at(SurveyCase.BURIED))
		if said == "":
			said = _does(guest, &"survey_answer", ["turn"])
		if said != "" or not _same(guest) or copy.survey_stage != "marked":
			return "The guest couldn't answer: " + said
		_walk(gid, SurveyCase._v(copy.survey_state.answer.at))
		said = _does(guest, &"survey_dig")
		if said != "" or not _same(guest) or copy.survey_state.found or copy.survey_state.holes.size() != 1 or copy.survey_state.miss != "turn":
			return "A wrong answer should dig an empty hole for everyone: " + said
		_walk(gid, SurveyCase.cross_at(SurveyCase.BURIED))
		said = _does(guest, &"survey_leave_out", [SurveyCase.ROZ_PIN, true])
		if said == "":
			said = _does(guest, &"survey_answer", [SurveyCase.RIGHT_KIND])
		if said != "" or not _same(guest):
			return "The guest couldn't leave Roz's pin out: " + said
		_walk(gid, SurveyCase._v(copy.survey_state.answer.at))
		said = _does(guest, &"survey_dig")
		if said != "" or not _same(guest) or copy.survey_stage != "found":
			return "The guest should find the tin: " + said
		hidden = _secret_hidden(farm, guest)
		if hidden != "":
			return hidden
		farm._set_place(gid, SurveyCase.TUNNELS, 1)
		if not _same(guest) or copy.survey_stage != "told" or int(copy.quest_state[SurveyCase.QUEST_ID].done) < 0:
			return "Orin should call the guest in the tunnels and end the quest."
		return _secret_hidden(farm, guest)
	)


func test_late_guest_sees_the_survey_and_never_the_secret() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_ask_for_it(farm)
		var hid: String = farm.local_player_id
		for pin: int in [1, 2, 3]:
			_walk(hid, SurveyCase.cross_at(pin))
			if not farm.survey_sight(hid).ok:
				return "The host couldn't sight pin %d." % pin
		var late: Node = _join()
		if late == null:
			return "The late guest got no farm."
		CoopSession.players.assign(_host_end.players)
		var copy: GameStateScript = late.commands.state
		if copy.survey_state != farm.survey_state or copy.survey_stage != "sighting" or not SurveyCase.open(copy):
			return "The late guest should see the survey as it is."
		_walk(copy.local_player_id, SurveyCase.cross_at(4))
		var why: String = _does(late, &"survey_sight")
		if why != "" or not _same(late) or not _same(guest) or copy.survey_stage != "sighted":
			return "The late guest's arrow should reach everyone: " + why
		why = _secret_hidden(farm, late)
		return why if why != "" else _secret_hidden(farm, guest)
	)


## Both ends' requests are on the wire before the host reads either. Their answers, or [] if one is lost.
func _race(one: Node, two: Node, action: StringName, args: Array = []) -> Array:
	var first: Array = _request(one, action, args)
	var second: Array = _request(two, action, args)
	if not _both(func() -> bool: return not first.is_empty() and not second.is_empty()):
		return []
	return [first[0], second[0]]


## "" when exactly one of `answers` was taken and the other was told `why`.
func _one_won(what: String, answers: Array, why: String) -> String:
	var farm: GameStateScript = _host_end.commands.state
	if SurveyCase.problem(farm.survey_state) != "":
		return "%s at once broke the survey: %s" % [what, SurveyCase.problem(farm.survey_state)]
	var won: int = answers.filter(func(said: Dictionary) -> bool: return said.ok).size()
	var told: bool = answers.any(func(said: Dictionary) -> bool: return not said.ok and said.line == why)
	return "" if answers.size() == 2 and won == 1 and told else "%s at once answered %s." % [what, answers]


func test_two_guests_at_once() -> String:
	return _play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _join()
		if two == null:
			return "The second guest got no farm."
		CoopSession.players.assign(_host_end.players)
		_ask_for_it(farm)
		var ids: Array[String] = []
		for end: Node in [one, two]:
			ids.append((end.commands.state as GameStateScript).local_player_id)
		for pin: int in SurveyCase.FLAGGED:
			for id: String in ids:
				_walk(id, SurveyCase.cross_at(pin))
			var why: String = _one_won("Sighting", _race(one, two, &"survey_sight"), SurveyCase.line("sighted_already"))
			if why != "":
				return why
		for id: String in ids:
			_walk(id, _foot(farm, SurveyCase.ROZ_PIN))
		var looks: Array = _race(one, two, &"survey_look")
		if looks.size() != 2 or not looks[0].ok or not looks[1].ok or farm.survey_state.feet != [SurveyCase.ROZ_PIN]:
			return "Both may look at the same foot: %s" % [looks]
		for id: String in ids:
			_walk(id, SurveyCase.cross_at(SurveyCase.BURIED))
		var outs: Array = _race(one, two, &"survey_leave_out", [SurveyCase.ROZ_PIN, true])
		if outs.size() != 2 or farm.survey_state.left_out != [SurveyCase.ROZ_PIN]:
			return "Leaving a pin out twice at once leaves it out once: %s" % [farm.survey_state.left_out]
		_race(one, two, &"survey_answer", [SurveyCase.RIGHT_KIND])
		for id: String in ids:
			_walk(id, SurveyCase._v(farm.survey_state.answer.at))
		var dug: String = _one_won("Digging", _race(one, two, &"survey_dig"), SurveyCase.line("found_already"))
		return dug if dug != "" or (farm.survey_state.found and farm.survey_state.tries == 1) else "One dig should find it once."
	)


func test_no_synced_field_list_names_the_secret() -> String:
	for changed: StringName in FarmSync.SHOWN_BY:
		if (FarmSync.SHOWN_BY[changed] as Array).has("survey_secret"):
			return "%s sends the survey's secret." % changed
	return "" if FarmSync.SHOWN_BY[&"survey_changed"] == ["survey_state"] else "survey_changed should show survey_state alone."
