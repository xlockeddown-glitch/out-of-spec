extends "res://tests/coop_net.gd"
## The Marmalade Patch over a real connection (slice 381).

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


## Sends the farm. True once these guests have the host's side quests, as a player sees the page before pressing.
func _see(ends: Array) -> bool:
	var farm: Node = _host_end.commands.state
	_host_sync.send_farm()
	return _both(func() -> bool: return ends.all(func(end: Node) -> bool: return end.commands.state.side_state == farm.side_state))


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
	farm.set_world_seed(381)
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


## The host hangs up on a guest that sends faster than a hand could (CoopSession.BURST, then RATE a
## second). These tests do, so each request starts from a full allowance.
func _ask(end: Node, action: StringName, args: Array = []) -> Variant:
	for link: Dictionary in _host_end._links.values():
		link["tokens"] = float(SessionScript.BURST)
	var got: Array = _request(end, action, args)
	if not _both(func() -> bool: return not got.is_empty()):
		return "No answer to %s." % action
	return got[0]


func _does(end: Node, action: StringName, args: Array = []) -> String:
	var answer: Variant = _ask(end, action, args)
	return answer if answer is String else "%s answered %s." % [action, answer]


func _same(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.claim_state == farm.claim_state)


## The host decides where everyone is: on foot at a spot, or in a parked rover.
func _walk(who: String, at: Vector2) -> void:
	_host_end.commands.walkers.stand(who, Vector3(at.x, 0.0, at.y))


func _park(who: String, at: Vector2) -> void:
	var farm: GameStateScript = _host_end.commands.state
	_host_end.commands.walkers.out.erase(who)
	farm.rover_transforms[farm.rover_for(who)] = Transform3D(Basis.IDENTITY, Vector3(at.x, 0.0, at.y))


func _spots(seam: Vector2) -> Array[Vector2]:
	var toward: Vector2 = (ClaimCase.CENTER - seam).normalized()
	for turn: float in [45.0, 40.0, 50.0, 35.0, 55.0]:
		var a: Vector2 = seam + toward.rotated(deg_to_rad(turn)) * 20.0
		var b: Vector2 = seam + toward.rotated(deg_to_rad(turn - 90.0)) * 20.0
		var ok: bool = true
		for at: Vector2 in [a, b]:
			ok = ok and at.distance_to(ClaimCase.CENTER) <= ClaimCase.FIELD_M - 0.5 and at.distance_to(ClaimCase.MARK_AT) > ClaimCase.MARK_M + 0.5
		if ok:
			return [a, b]
	return []


func _right(farm: GameStateScript) -> int:
	var options: Array[Dictionary] = ClaimCase.weigh_options(farm.claim_state, farm.world_seed)
	for i: int in options.size():
		if options[i].kind == ClaimCase.RIGHT_WEIGH:
			return i
	return -1


func _secret_hidden(farm: GameStateScript, guest: Node) -> String:
	if not (guest.commands.state as GameStateScript).claim_secret.is_empty():
		return "The guest's copy holds the seams."
	var sent: String = var_to_str(SaveGame.from_bytes(FarmSync.capture(farm), "sync"))
	if sent.contains("claim_secret") or not sent.contains("claim_state"):
		return "The sync sends the secret, or not the claim."
	return ""


func test_guest_plays_the_claim_through_the_host() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		var hid: String = farm.local_player_id
		_walk(gid, ClaimCase.PUDDLE_AT)
		if _does(guest, &"claim_scoop") == "":
			return "The guest scooped before meeting Roz."
		_walk(gid, ClaimCase.ROZ_AT)
		var why: String = _does(guest, &"talk_to_npc", ["roz"])
		if why != "" or not farm.claim_state.met:
			return "The guest couldn't meet Roz: " + why
		_walk(gid, ClaimCase.PUDDLE_AT)
		why = _does(guest, &"claim_scoop")
		_walk(gid, ClaimCase.BOARD_AT)
		if why == "":
			why = _does(guest, &"claim_hook", ["empty"])
		if why == "":
			why = _does(guest, &"claim_hook", ["tin"])
		if why == "":
			why = _does(guest, &"claim_weigh", [_right(farm)])
		if why != "" or not _same(guest) or copy.claim_stage != "weighed":
			return "The guest couldn't weigh: " + why
		if not copy.quest_state.has("two_lines_and_a_stake") or not copy.claim_state.readings.has("tin"):
			return "The guest should see the readings and the next quest."
		var hidden: String = _secret_hidden(farm, guest)
		if hidden != "":
			return hidden
		var seam := Vector2(farm.claim_secret.seams[0][0], farm.claim_secret.seams[0][1])
		var spots: Array[Vector2] = _spots(seam)
		_park(hid, spots[0])
		_park(gid, spots[1])
		var mine: Dictionary = farm.claim_survey(hid)
		var theirs: Variant = _ask(guest, &"claim_survey")
		if mine.refused or not theirs is Dictionary or theirs.refused or theirs.replaced != -1:
			return "Each player should shoot one line: %s" % [theirs]
		# The guest's own copy has not caught up yet: the reply alone must say it is the second line.
		if ClaimPatch.survey_log(theirs).back() != ClaimCase.line("roz_second_line") or ClaimPatch.survey_log(mine).back() != ClaimCase.line("roz_first_line"):
			return "Roz should answer a first line and then a second: %s" % [theirs]
		var keys: Array = theirs.keys()
		keys.sort()
		if keys != ["bearing", "from", "kind", "lines", "mpe", "problem", "refused", "replaced"]:
			return "The guest's answer should hold no more than it may see: %s" % [keys]
		if not _same(guest) or copy.claim_state.lines.size() != 2 or copy.claim_stage != "lined":
			return "The guest should see both lines."
		var cross: Vector2 = ClaimCase.crossing(copy.claim_state.lines)
		for end_farm: GameStateScript in [farm, copy]:
			var before: Dictionary = ClaimCase.board_view(end_farm)
			if before.seam != [] or before.true_bearings != [] or before.encoder != [] or before.has("hook_offset_kg") or before.has("claim_secret"):
				return "The board shows the secret before a good stake: %s" % before
		_walk(gid, cross + Vector2(4.0, 0.0))
		if _does(guest, &"claim_plant") == "":
			return "The guest planted 4 m off the crossing."
		_walk(gid, cross)
		why = _does(guest, &"claim_plant")
		if why != "" or not _same(guest) or not copy.claim_state.stake.get("good", false) or copy.claim_stage != "staked":
			return "The guest's stake should be good: " + why
		var view: Dictionary = ClaimCase.board_view(copy)
		if view.seam != copy.claim_state.stake.seam or Vector2(view.seam[0], view.seam[1]).distance_to(seam) > 1e-3 \
				or (view.true_bearings as Array).size() != 2 or (view.encoder as Array).size() != 2:
			return "After a good stake the guest's board shows the seam and true bearings: %s" % view
		if int(copy.quest_state.two_lines_and_a_stake.get("done", -1)) < 0:
			return "The guest should see the quest done."
		return _secret_hidden(farm, guest)
	)


func test_late_guest_sees_the_claim_and_never_the_secret() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var hid: String = farm.local_player_id
		_walk(hid, ClaimCase.ROZ_AT)
		var why: String = farm.talk_to_npc("roz", hid)
		_walk(hid, ClaimCase.PUDDLE_AT)
		if why == "":
			why = farm.claim_scoop(hid)
		_walk(hid, ClaimCase.BOARD_AT)
		if why == "":
			why = farm.claim_hook("tin", hid)
		if why != "":
			return why
		var late: Node = _join()
		if late == null:
			return "The late guest got no farm."
		var copy: GameStateScript = late.commands.state
		if copy.claim_state != farm.claim_state or copy.claim_stage != "scooped":
			return "The late guest should see the claim as it is."
		if not copy.claim_secret.is_empty() or not (guest.commands.state as GameStateScript).claim_secret.is_empty():
			return "A guest got the secret."
		_walk(copy.local_player_id, ClaimCase.BOARD_AT)
		why = _does(late, &"claim_hook", ["empty"])
		if why != "" or not _same(late) or copy.claim_state.hook != ["tin", "empty"]:
			return "The late guest's reading didn't reach everyone: " + why
		return _secret_hidden(farm, late)
	)


## Both ends' requests are on the wire before the host reads either. Their answers, or [] if one is lost.
func _race(one: Node, two: Node, action: StringName, args: Array = []) -> Array:
	var first: Array = _request(one, action, args)
	var second: Array = _request(two, action, args)
	if not _both(func() -> bool: return not first.is_empty() and not second.is_empty()):
		return []
	return [first[0], second[0]]


## "" when exactly one of `answers` won and the other was told `why`.
func _one_won(what: String, answers: Array, why: String) -> String:
	var farm: GameStateScript = _host_end.commands.state
	if ClaimCase.problem(farm.claim_state) != "":
		return "%s at once broke the claim: %s" % [what, ClaimCase.problem(farm.claim_state)]
	return "" if answers.size() == 2 and answers.count("") == 1 and answers.has(why) else "%s at once answered %s." % [what, answers]


func test_two_players_at_once() -> String:
	return _play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _join()
		if two == null:
			return "The second guest got no farm."
		CoopSession.players.assign(_host_end.players)
		var hid: String = farm.local_player_id
		var ids: Array[String] = []
		for end: Node in [one, two]:
			ids.append((end.commands.state as GameStateScript).local_player_id)
		_walk(hid, ClaimCase.ROZ_AT)
		var why: String = farm.talk_to_npc("roz", hid)
		for id: String in ids:
			_walk(id, ClaimCase.PUDDLE_AT)
		if why == "":
			why = _one_won("Scooping", _race(one, two, &"claim_scoop"), ClaimCase.line("scooped_already"))
		if why != "":
			return why
		for id: String in ids:
			_walk(id, ClaimCase.BOARD_AT)
		if _race(one, two, &"claim_hook", ["tin"]) != ["", ""] or farm.claim_state.hook != ["tin"] or ClaimCase.problem(farm.claim_state) != "":
			return "Hanging the tin at once should read it once: %s" % farm.claim_state
		why = _does(one, &"claim_hook", ["empty"])
		if why == "":
			why = _one_won("Weighing", _race(one, two, &"claim_weigh", [_right(farm)]), ClaimCase.line("weighed_already"))
		if why != "":
			return why
		var seam := Vector2(farm.claim_secret.seams[0][0], farm.claim_secret.seams[0][1])
		var spots: Array[Vector2] = _spots(seam)
		for i: int in 2:
			_park(ids[i], spots[0] + Vector2(i, 0.0))
		var shots: Array = _race(one, two, &"claim_survey")
		if shots.size() != 2 or shots[0].refused or shots[1].refused or farm.claim_state.lines.size() != 1:
			return "Two lines from one place at once should leave one: %s" % [shots]
		_park(ids[1], spots[1])
		shots = _race(one, two, &"claim_survey")
		if shots.size() != 2 or shots[0].refused or shots[1].refused or farm.claim_state.lines.size() != 2 or ClaimCase.problem(farm.claim_state) != "":
			return "Two lines from two places at once should both stand: %s" % [shots]
		for id: String in ids:
			_walk(id, ClaimCase.crossing(farm.claim_state.lines))
		why = _one_won("Planting", _race(one, two, &"claim_plant"), ClaimCase.line("staked_already"))
		if why == "" and (farm.claim_state.tries != 1 or not farm.claim_state.stake.good):
			why = "Planting at once should leave one good stake: %s" % farm.claim_state
		return why
	)


func test_the_host_finishes_after_a_guest_leaves() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var hid: String = farm.local_player_id
		var gid: String = (guest.commands.state as GameStateScript).local_player_id
		_walk(hid, ClaimCase.ROZ_AT)
		var why: String = farm.talk_to_npc("roz", hid)
		_walk(hid, ClaimCase.PUDDLE_AT)
		if why == "":
			why = farm.claim_scoop(hid)
		_walk(hid, ClaimCase.BOARD_AT)
		for which: String in ["empty", "tin"]:
			if why == "":
				why = farm.claim_hook(which, hid)
		if why == "":
			why = farm.claim_weigh(_right(farm), hid)
		if why != "":
			return why
		var spots: Array[Vector2] = _spots(Vector2(farm.claim_secret.seams[0][0], farm.claim_secret.seams[0][1]))
		_park(gid, spots[0])
		var line: Variant = _ask(guest, &"claim_survey")
		if not line is Dictionary or line.refused:
			return "The guest couldn't shoot the first line: %s" % [line]
		guest.leave()
		if not _both(func() -> bool: return _host_end.players.size() == 1):
			return "The guest didn't leave."
		_stopped.clear()
		if farm.claim_state.lines.size() != 1:
			return "The guest's line should stay when they leave."
		_park(hid, spots[1])
		var mine: Dictionary = farm.claim_survey(hid)
		if mine.refused or mine.lines != 2:
			return "The host couldn't shoot the second line: %s" % mine
		_walk(hid, ClaimCase.crossing(farm.claim_state.lines))
		why = farm.claim_plant(hid)
		return "" if why == "" and farm.claim_state.stake.good else "The host couldn't finish: %s %s" % [why, farm.claim_state.stake]
	)


func test_no_synced_field_list_names_the_secret() -> String:
	for changed: StringName in FarmSync.SHOWN_BY:
		if (FarmSync.SHOWN_BY[changed] as Array).has("claim_secret"):
			return "%s sends the claim's secret." % changed
	return "" if FarmSync.SHOWN_BY[&"claim_changed"] == ["claim_state"] else "claim_changed should show claim_state alone."
