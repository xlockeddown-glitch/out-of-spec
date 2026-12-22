extends "res://tests/coop_net.gd"
## The Maybe over a real connection (slice 376).

const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const AIR: String = "air_mail"
const READ: String = "empty_scale"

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


func _stand(end: Node) -> void:
	# The players have already walked in.
	var who: String = end.commands.state.local_player_id
	_host_end.commands.walkers.enter_area(who, MaybeCase.AREA)
	if end != _host_end:
		end.commands.walkers.enter_area(who, MaybeCase.AREA)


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
	farm.set_world_seed(376)
	farm.reset_credibility()
	_stand(_host_end)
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


## The host hangs up on a guest that sends faster than a hand could (CoopSession.BURST,
## then RATE a second). The test presses far faster than a hand, and by the last case of
## the duel the allowance was down to about 2 of 20, so it only passed when a slow machine
## let the clock refill it. Each press starts from a full allowance instead (slice 378).
func _refill() -> void:
	for link: Dictionary in _host_end._links.values():
		link["tokens"] = float(SessionScript.BURST)


func _does(end: Node, action: StringName, args: Array = []) -> String:
	_refill()
	var got: Array = _request(end, action, args)
	if not _both(func() -> bool: return not got.is_empty()):
		return "No answer to %s." % action
	return got[0]


func _same(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.maybe_state == farm.maybe_state and copy.maybe_holder == farm.maybe_holder \
			and copy.maybe_ending == farm.maybe_ending)


func _steps(end: Node, steps: Array) -> String:
	for step: Array in steps:
		var answer: String = _does(end, step[0], step[1])
		if answer != "":
			return "%s: %s" % [step[0], answer]
	return ""


func _evidence(end: Node) -> String:
	return _steps(end, [[&"maybe_open", [AIR]], [&"maybe_hear", ["bram"]],
		[&"maybe_hear", ["lin"]], [&"maybe_read", [READ]], [&"maybe_compare", [0]],
		[&"maybe_tea", []], [&"maybe_read", [READ]], [&"maybe_compare", [1]]])


func test_guest_solves_air_mail_and_both_ends_get_paid() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_stand(guest)
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		var hid: String = farm.local_player_id
		var why: String = _does(_host_end, &"maybe_hold_bench", [true])
		if why == "":
			why = _evidence(guest)
		if why != "":
			return why
		if not _same(guest) or farm.maybe_state.case.heard != ["bram", "lin"]:
			return "The notebook did not reach both players."
		for row: Dictionary in farm.maybe_state.case.readings:
			if row.by != gid or row.with != hid or not row.compared:
				return "The guest's comparison or identity was lost."
		var day: float = GameClock.elapsed_days
		why = _does(guest, &"maybe_name_cause", ["sticky_pan"])
		if why != "" or not _same(guest) or farm.maybe_state.sign != "oops" or copy.maybe_state.case.clues != ["sticky_pan"]:
			return "The wrong cause did not bring OOPS and a clue: " + why
		if not is_equal_approx(GameClock.elapsed_days - day, 1.0 / GameClock.HOURS_PER_DAY) or not is_equal_approx(_days[guest], GameClock.elapsed_days):
			return "The wrong cause did not cost an hour on both ends."
		var host_xp: int = farm.skill_xp("calibration", hid)
		var guest_xp: int = farm.skill_xp("calibration", gid)
		why = _steps(guest, [[&"maybe_name_cause", ["zero_drift"]], [&"maybe_fix", ["re_zero"]], [&"maybe_read", [READ]]])
		if why != "" or not _same(guest) or copy.maybe_state.sign != "yes" or farm.maybe_state.solved != [AIR]:
			return "The guest did not solve Air Mail: " + why
		var xp: int = DataManager.get_record(&"skills", &"calibrate_player", "xp_sources").xp
		for player: String in [hid, gid]:
			var expected: int = (host_xp if player == hid else guest_xp) + xp
			if farm.skill_xp("calibration", player) != expected or copy.skill_xp("calibration", player) != expected:
				return "The retest did not pay " + player
		return "")


func test_guest_holds_compares_and_leaves_the_bench() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_stand(guest)
		var gid: String = guest.commands.state.local_player_id
		var why: String = _steps(guest, [[&"maybe_open", [AIR]], [&"maybe_hold_bench", [true]]])
		if why == "":
			why = _does(_host_end, &"maybe_read", [READ])
		if why != "" or not _same(guest) or farm.maybe_holder != gid:
			return "Could not read with the guest: " + why
		var row: Dictionary = farm.maybe_state.case.readings[0]
		if row.by != farm.local_player_id or row.with != gid or row.compared:
			return "The partner's row should wait for Compare."
		if _does(guest, &"maybe_compare", [0]) != "" or not _same(guest) or not row.compared:
			return "Compare did not reach both ends."
		guest.commands.walkers.leave_area(gid)
		if not _both(func() -> bool: return not _host_end.commands.walkers.is_in_area(gid)):
			return "The host missed the guest leaving."
		if farm.maybe_holder != "" or not _same(guest):
			return "Tibby did not take back the bench."
		return "")


func test_guest_outside_is_refused_every_command() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var before: Dictionary = farm.maybe_state.duplicate(true)
		var day: float = GameClock.elapsed_days
		for step: Array in [[&"maybe_open", [AIR]], [&"maybe_hear", ["bram"]], [&"maybe_hold_bench", [true]],
				[&"maybe_hold_bench", [false]], [&"maybe_read", [READ]], [&"maybe_compare", [0]],
				[&"maybe_name_cause", ["zero_drift"]], [&"maybe_fix", ["re_zero"]], [&"maybe_tea", []], [&"maybe_sign_out", ["wall"]]]:
			var answer: String = _does(guest, step[0], step[1])
			if answer != MaybeCase.WALK_IN:
				return "%s outside answered %s." % [step[0], answer]
			if farm.maybe_state != before or farm.maybe_holder != "" or GameClock.elapsed_days != day:
				return "A refused command changed the case or clock."
		return "")


func _mid_case(guest: Node) -> String:
	_stand(guest)
	var why: String = _evidence(_host_end)
	if why == "":
		why = _steps(_host_end, [[&"maybe_name_cause", ["sticky_pan"]], [&"maybe_name_cause", ["zero_drift"]]])
	if why == "":
		why = _does(guest, &"maybe_hold_bench", [true])
	if why == "":
		why = _does(_host_end, &"maybe_read", ["same_again"])
	return why


func test_late_guest_joins_a_case_at_fix_with_a_waiting_reading() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var why: String = _mid_case(guest)
		if why != "" or not _same(guest):
			return "Could not set up the case: " + why
		var late: Node = _join()
		if late == null:
			return "Late join failed: %s" % [_stopped]
		var copy: GameStateScript = late.commands.state
		if copy.maybe_state != farm.maybe_state or copy.maybe_holder != guest.commands.state.local_player_id:
			return "Late join lost the notebook or holder."
		var book: Dictionary = copy.maybe_state.case
		if book.stage != "fix" or book.clues != ["sticky_pan"] or book.readings.back().compared or copy.maybe_state.sign != "oops":
			return "Late join missed the stage, clue, sign or waiting reading."
		_stand(late)
		CoopSession.players.assign(_host_end.players)
		why = _steps(late, [[&"maybe_compare", [2]], [&"maybe_fix", ["re_zero"]]])
		if why == "":
			why = _does(_host_end, &"maybe_read", [READ])
		if why != "" or not _same(late) or not _same(guest) or farm.maybe_state.sign != "yes":
			return "The late guest could not finish with the host: " + why
		return "")


func test_save_load_and_refuse_tampered_cases() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var why: String = _mid_case(guest)
		if why != "":
			return why
		var saved: Dictionary = {"farm": farm.farm_to_dict(), "clock": {"elapsed_days": GameClock.elapsed_days}}
		var path: String = "user://test_maybe_%s.save" % Time.get_ticks_usec()
		why = SaveGame._write_data(saved, path)
		if why != "":
			return why
		var decoded: Dictionary = SaveGame.read_file(path)
		DirAccess.remove_absolute(path)
		if decoded.has("problem"):
			return decoded.problem
		var fresh: GameStateScript = GameStateScript.new()
		fresh.build_registry()
		var walkers: Node = WalkersScript.new()
		walkers.session = _host_end
		walkers.farm = fresh
		fresh.walkers_node = walkers
		why = _check_loaded(farm, fresh, walkers, decoded.data.farm)
		walkers.free()
		fresh.free()
		return why)


func _check_loaded(farm: GameStateScript, fresh: GameStateScript, walkers: Node, saved: Dictionary) -> String:
	if saved.has("maybe_holder"):
		return "The holder was saved."
	var why: String = fresh.farm_from_dict(saved)
	if why != "" or fresh.maybe_state != farm.maybe_state or fresh.maybe_holder != "":
		return "The case did not survive loading: " + why
	var before: Dictionary = fresh.farm_to_dict()
	var bad_order: Dictionary = saved.duplicate(true)
	bad_order.maybe_state.solved = ["second_nose", AIR]
	var bad_card: Dictionary = saved.duplicate(true)
	bad_card.maybe_state.case.cause = "unknown"
	var bad_value: Dictionary = saved.duplicate(true)
	bad_value.maybe_state.case.readings[0].values = [999.0]  # [PLACEHOLDER] impossible reading
	var too_many: Dictionary = saved.duplicate(true)
	while too_many.maybe_state.case.readings.size() <= MaybeCase.MAX_ROWS:
		too_many.maybe_state.case.readings.append(too_many.maybe_state.case.readings[0].duplicate(true))
	var no_evidence: Dictionary = saved.duplicate(true)
	no_evidence.maybe_state.case.heard.clear()
	for pair: Array in [[bad_order, "solved list"], [bad_card, "right cause"], [bad_value, "bad reading"],
			[too_many, "too many readings"], [no_evidence, "without the evidence"]]:
		why = fresh.farm_from_dict(pair[0])
		if not why.contains("maybe_state") or not why.contains(pair[1]) or fresh.farm_to_dict() != before or fresh.maybe_holder != "":
			return "Bad save was accepted, unclear or changed the farm: " + why
	walkers.enter_area(fresh.local_player_id, MaybeCase.AREA)
	if fresh.maybe_compare(2) != "" or fresh.maybe_fix("re_zero") != "" or fresh.maybe_read(READ) != "" or fresh.maybe_state.sign != "yes":
		return "Could not finish the loaded case."
	var old: Dictionary = saved.duplicate(true)
	old.erase("maybe_state")
	why = fresh.farm_from_dict(old)
	return "" if why == "" and fresh.maybe_state == MaybeCase.clean() else "An old save did not start clean: " + why


## Slice 377: the guest reads at the machine, the host holds the bench end and compares.
func test_heater_and_cannon_with_two_players() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_stand(guest)
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		var hid: String = farm.local_player_id
		farm.maybe_state.solved.assign([AIR])
		farm.maybe_state.sign = "yes"
		if not _same(guest):
			return "The guest missed the old solved cases."
		var xp: int = DataManager.get_record(&"skills", &"calibrate_player", "xp_sources").xp
		# With the guest's Air Mail test above, a guest solves all seven (slice 402).
		for id: String in ["second_nose", "hiccuping_heater", "seed_cannon", "the_noon_door", "the_great_turnip_duel", "everyone_agrees"]:
			var story: Dictionary = MaybeCase.episode(id)
			# Slice 378: the door is read twice, either side of a cup of tea, from a fresh morning.
			var reads: Array = story.needs.get("tests", [])
			if story.needs.has("day_parts"):
				GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index() + 1, 8.0)
				reads = story.needs.day_parts.keys() + ["tea"] + story.needs.day_parts.keys()
			var why: String = _steps(guest, [[&"maybe_open", [id]], [&"maybe_hear", [story.witnesses[0].id]],
				[&"maybe_hear", [story.witnesses[1].id]]])
			if why == "":
				why = _does(_host_end, &"maybe_hold_bench", [true])
			for test: String in reads:
				if why == "" and test == "tea":
					why = _does(guest, &"maybe_tea", [])
					continue
				if why == "":
					why = _does(guest, &"maybe_read", [test])
				if why == "":
					why = _does(_host_end, &"maybe_compare", [farm.maybe_state.case.readings.size() - 1])
			if why != "" or not _same(guest):
				return "%s: couldn't gather evidence: %s" % [id, why]
			for row: Dictionary in copy.maybe_state.case.readings:
				if row.by != gid or row.with != hid or not row.compared:
					return "%s: wrong reader, holder or comparison." % id
			var wrong: String = story.causes[2].id
			why = _does(guest, &"maybe_name_cause", [wrong])
			if why != "" or not _same(guest) or copy.maybe_state.sign != "oops" or copy.maybe_state.case.clues != [wrong]:
				return "%s: the wrong cause gave no clue: %s" % [id, why]
			var host_xp: int = farm.skill_xp("calibration", hid)
			var guest_xp: int = farm.skill_xp("calibration", gid)
			var right: Array[String] = []
			for deck: String in ["causes", "fixes"]:
				for card: Dictionary in story[deck]:
					if card.get("right", false):
						right.append(card.id)
			why = _steps(guest, [[&"maybe_name_cause", [right[0]]], [&"maybe_fix", [right[1]]]])
			if why == "" and id == "the_noon_door":
				# Slice 402: the fixed door still warms up, and both players see the same number.
				why = _does(guest, &"maybe_read", ["door_temp"])
				if why == "" and (not _same(guest) or copy.maybe_state.case.readings.back().values != [32.0]):
					why = "wrong noon temperature after the fix: %s" % [copy.maybe_state.case.readings.back()]
			if why == "":
				why = _does(guest, &"maybe_read", [story.retest.test])
			if why != "" or not _same(guest) or copy.maybe_state.solved.back() != id or copy.maybe_state.sign != "yes":
				return "%s: the guest couldn't finish: %s" % [id, why]
			for player: String in [hid, gid]:
				var expected: int = (host_xp if player == hid else guest_xp) + xp
				if farm.skill_xp("calibration", player) != expected or copy.skill_xp("calibration", player) != expected:
					return "%s: the retest didn't pay %s." % [id, player]
			if _does(_host_end, &"maybe_hold_bench", [false]) != "":
				return "Couldn't let go of the bench."
		if MaybeCase.unlocked(copy.maybe_state) != "":
			return "Expected every case solved."
		## The wall is drawn from the guest's synchronised copy: one card per solved case, in order.
		var cards: Array = copy.maybe_state.solved.map(func(id: String) -> String: return MaybeCase.episode(id).sorry.lesson)
		if copy.maybe_state.solved != [AIR, "second_nose", "hiccuping_heater", "seed_cannon", "the_noon_door", "the_great_turnip_duel", "everyone_agrees"] \
				or "" in cards or cards.size() != 7:
			return "The guest's wall would not show all seven cards."
		return "")


# --- Slice 379: the form on the case board --------------------------------------

func _all_solved(farm: GameStateScript) -> void:
	farm.maybe_state.solved.assign(MaybeCase.episodes().map(func(story: Dictionary) -> String: return story.id))
	farm.maybe_state.sign = "yes"


## Slice 379.
func test_a_guest_signs_the_form_once() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_stand(guest)
		_all_solved(farm)
		if not _same(guest) or not MaybeCase.ending_open(guest.commands.state):
			return "The guest missed the open form."
		if _does(guest, &"maybe_sign_out", ["lesson"]) != "" or not _same(guest):
			return "The guest couldn't sign."
		if farm.maybe_ending != "lesson" or guest.commands.state.maybe_ending != "lesson":
			return "The choice didn't reach both ends."
		var before: Dictionary = farm.maybe_state.duplicate(true)
		for pick: String in ["wall", "lesson"]:
			if _does(guest, &"maybe_sign_out", [pick]) != "The form is already signed." or not _same(guest):
				return "A second signature was accepted for " + pick
		if farm.maybe_ending != "lesson" or farm.maybe_state != before:
			return "A refused signature changed the form."
		return "")


## Slice 379.
func test_the_host_signs_and_the_guest_sees_it() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_stand(guest)
		_all_solved(farm)
		if _does(_host_end, &"maybe_sign_out", ["wall"]) != "" or not _same(guest) or guest.commands.state.maybe_ending != "wall":
			return "The guest in the shed missed the host's choice."
		if _does(guest, &"maybe_sign_out", ["lesson"]) != "The form is already signed." or not _same(guest) or farm.maybe_ending != "wall":
			return "The guest signed over the host's choice."
		return "")


## Slice 379: a message with the wrong shape never reaches the form.
func test_a_malformed_signature_is_refused() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_stand(guest)
		_all_solved(farm)
		for bad: Array in [[], [123], [null], [["wall"]], ["wall", "lesson"]]:
			if _host_end.commands.problem(&"maybe_sign_out", bad) == "":
				return "The host would take %s." % [bad]
		if _host_end.commands.problem(&"maybe_sign_out", ["wall"]) != "" or farm.maybe_ending != "":
			return "A good signature was refused, or a check signed the form."
		return "")


## Slice 379.
func test_a_late_joiner_gets_the_ending() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_all_solved(farm)
		if _does(_host_end, &"maybe_sign_out", ["lesson"]) != "":
			return "The host couldn't sign."
		var late: Node = _join()
		if late == null or late.commands.state.maybe_ending != "lesson" or late.commands.state.maybe_state != farm.maybe_state:
			return "A late joiner missed the choice."
		return "")


## Slice 379.
func test_a_guest_outside_cannot_sign() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_all_solved(farm)
		var before: Dictionary = farm.maybe_state.duplicate(true)
		for pick: String in ["wall", "lesson", "nonsense"]:
			if _does(guest, &"maybe_sign_out", [pick]) != MaybeCase.WALK_IN:
				return "A guest outside signed or got the wrong answer for " + pick
		if farm.maybe_ending != "" or farm.maybe_state != before or guest.commands.state.maybe_ending != "":
			return "A refused signature changed the form."
		return "")


func test_every_command_works_in_every_tibby_mood() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_stand(guest)
		var moods: Dictionary = NpcMoods.definition("tibby").moods
		var start: float = GameClock.elapsed_days
		var expected: Dictionary = {}
		for mood: String in moods:
			GameClock.elapsed_days = start
			farm.maybe_state = MaybeCase.clean()
			farm.maybe_holder = ""
			var steps: Array = [[&"maybe_open", [AIR]], [&"maybe_hear", ["bram"]], [&"maybe_hear", ["lin"]],
				[&"maybe_hold_bench", [true]], [&"maybe_hold_bench", [false]], [&"maybe_read", [READ]],
				[&"maybe_compare", [0]], [&"maybe_tea", []], [&"maybe_read", [READ]],
				[&"maybe_compare", [1]], [&"maybe_name_cause", ["sticky_pan"]],
				[&"maybe_name_cause", ["zero_drift"]], [&"maybe_fix", ["softer_spring"]],
				[&"maybe_fix", ["re_zero"]], [&"maybe_read", [READ]]]
			for index: int in steps.size():
				var step: Array = steps[index]
				farm.npc_moods["tibby"] = {"mood": mood, "strength": 0 if mood == "steady" else 100, "reason": "Test", "fired": {}}
				# Keep the repeated presses inside the session's rate limit.
				OS.delay_msec(ceili(1000.0 / SessionScript.RATE))
				var answer: String = _does(guest, step[0], step[1])
				if answer != "" or not _same(guest):
					return "%s in %s: %s" % [step[0], mood, answer]
				var notebook: Dictionary = farm.maybe_state.duplicate(true)
				if expected.has(index) and expected[index] != notebook:
					return "%s changed the notebook in %s." % [step[0], mood]
				expected[index] = notebook
			if farm.maybe_state.sign != "yes":
				return "Could not finish in " + mood
		return "")
