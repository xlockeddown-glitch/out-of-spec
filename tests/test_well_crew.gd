extends "res://tests/coop_farm.gd"
## Two players on the Marmalade Patch drill rig: one on the drill, one on the valve. The rules on
## one machine first, then the same over a real connection.

const HOST: String = GameState.HOST_PLAYER_ID
const PAL: String = "player_2"
const THIRD: String = "player_3"
const CELL0 := Vector2i(9, 9)


func _with_rig(body: Callable, offset: float = 25.0, players: Array[String] = [HOST, PAL, THIRD]) -> String:
	var elapsed: float = GameClock.elapsed_days
	var waits: bool = GameClock.morning_waits
	var guest: bool = FarmCommands.guest
	var was_open: bool = SaveGame.farm_open
	var held: Array[String] = CoopSession.players.duplicate()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)  # [PLACEHOLDER] test clock
	GameClock.morning_waits = false
	FarmCommands.guest = false
	CoopSession.players.assign(players)
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(384)
	var walkers: Node = WalkersScript.new()
	walkers.farm = farm
	walkers.session = CoopSession
	farm.walkers_node = walkers
	_raise(farm, offset)
	for who: String in players:
		_put(farm, who)
	var result: Variant = body.call(farm)
	walkers.free()
	farm.free()
	CoopSession.players.assign(held)
	GameClock.elapsed_days = elapsed
	GameClock.morning_waits = waits
	FarmCommands.guest = guest
	SaveGame.farm_open = was_open
	return result if result is String else "The test stopped early."


func _raise(farm: GameStateScript, offset: float, stage: String = "bolted") -> void:
	var site: Vector2 = WellRig.site_of(CELL0)
	farm.well_state = { "stage": stage, "site": [site.x, site.y], "cell0": [CELL0.x, CELL0.y], "valve": 12, "pipes": 0,
		"depth": 0, "mud": WellRig.whole("MUD_MAX"), "tries": 0, "burps": 0, "cracks": 0, "trim": 0.0, "dial": 0.0,
		"ref": -1.0, "last": "", "hours": 0.0 }
	farm.well_secret = { "offset": offset }
	WellRig._redial(farm)


func _put(farm: GameStateScript, who: String, off: Vector2 = Vector2.ZERO) -> void:
	var at: Vector2 = WellRig.site_of(CELL0) + off
	farm.walkers_node.stand(who, Vector3(at.x, 0.0, at.y))


func _crew(farm: GameStateScript) -> String:
	for step: Array in [["drill", HOST], ["valve", PAL]]:
		var said: Dictionary = farm.well_station(step[0], step[1])
		if not said.ok:
			return "%s couldn't take the %s: %s" % [step[1], step[0], said.line]
	return "" if WellRig.crewed(farm) else "Two at their stations should be a crew."


## The notch that puts the line, kick and all, nearest the middle of the band.
func _right(farm: GameStateScript) -> int:
	var probe: Dictionary = farm.well_state.duplicate()
	var best: int = 0
	var gap: float = INF
	var middle: float = (WellRig.band_lo() + WellRig.band_hi()) * 0.5
	for notch: int in WellRig.whole("VALVE_MAX") + 1:
		probe.valve = notch
		var off: float = absf(WellRig.true_kpa(probe) + farm.well_kick * WellRig.num("STEP_KPA") - middle)
		if off < gap:
			gap = off
			best = notch
	return best


# --- The rules --------------------------------------------------------------------

func test_alone_there_are_no_stations_and_the_rig_is_as_it_was() -> String:
	return _with_rig(func(farm: GameStateScript) -> String:
		var mine: Array[String] = WellRig.legal(farm, HOST)
		if mine != WellRig.legal(farm):
			return "Alone, the screen should offer the rig's own jobs and no more: %s" % [mine]
		var said: Dictionary = farm.well_station("drill", HOST)
		if said.ok or said.line != WellRig.line("crew_alone") or not farm.well_crew.is_empty():
			return "A station should need a friend: %s" % said.line
		said = farm.well_lean(-1, -1, -1, HOST)
		if said.ok or said.line != WellRig.line("need_crew"):
			return "Nobody starts a crewed section alone: %s" % said.line
		var hours: float = farm.well_state.hours
		said = farm.well_push(-1, -1, -1, false, HOST)
		if not said.ok or farm.well_state.last != "ok" or farm.well_state.depth != 1 or farm.well_state.hours - hours != WellRig.hours_for("push"):
			return "One press should still drill alone, for the full hour: %s" % [farm.well_state]
		farm.well_listen(false, HOST)
		if farm.well_state.last != "listen_in" or farm.well_state.hours - hours != WellRig.hours_for("push") + WellRig.hours_for("listen"):
			return "Listening alone should still take its time."
		farm.well_pipe(HOST)
		return "" if farm.well_state.hours - hours == WellRig.hours_for("push") + WellRig.hours_for("listen") + WellRig.hours_for("pipe") else "A pipe alone should still take its time."
	, 25.0, [HOST])


func test_friends_can_still_take_turns_without_stations() -> String:
	return _with_rig(func(farm: GameStateScript) -> String:
		farm.well_valve(11, PAL)
		var said: Dictionary = farm.well_push(-1, -1, -1, false, HOST)
		if not said.ok or farm.well_state.last != "ok":
			return "With no stations taken, taking turns should work as before: %s" % said.line
		farm.well_station("valve", PAL)
		if not farm.well_pipe(HOST).ok or not farm.well_valve(12, PAL).ok:
			return "One station taken should leave the drill's jobs open."
		return "" if farm.well_push(-1, -1, -1, false, PAL).ok else "The one player at a station can still drill."
	)


func test_a_held_station_keeps_its_jobs_and_names_its_holder() -> String:
	return _with_rig(func(farm: GameStateScript) -> String:
		farm.owned_standards["reference_gauge"] = 0
		var why: String = _crew(farm)
		if why != "":
			return why
		var before: Dictionary = farm.well_state.duplicate(true)
		var hands: Dictionary = farm.well_crew.duplicate()
		var on_drill: String = WellRig.line("station_taken_drill") % CoopUI.player_name(HOST)
		var on_valve: String = WellRig.line("station_taken_valve") % CoopUI.player_name(PAL)
		for who: String in [PAL, THIRD]:
			for said: Dictionary in [farm.well_listen(false, who), farm.well_push(-1, -1, -1, false, who), farm.well_lean(-1, -1, -1, who),
					farm.well_pipe(who), farm.well_reset(-1, -1, -1, who)]:
				if said.ok or said.line != on_drill:
					return "%s should be told who is on the drill: %s" % [who, said.line]
		for who: String in [HOST, THIRD]:
			for said: Dictionary in [farm.well_valve(3, who), farm.well_check(who), farm.well_trim(who)]:
				if said.ok or said.line != on_valve:
					return "%s should be told who is on the valve: %s" % [who, said.line]
		if farm.well_station("drill", THIRD).ok or farm.well_station("valve", HOST).ok:
			return "A held station can't be taken."
		if farm.well_state != before or farm.well_crew != hands:
			return "A refusal should change nothing."
		if WellRig.legal(farm, THIRD) != []:
			return "A third player should be offered nothing: %s" % [WellRig.legal(farm, THIRD)]
		if WellRig.legal(farm, PAL) != ["valve", "check", "let_go"] or WellRig.legal(farm, HOST) != ["listen", "lean", "reset", "let_go"]:
			return "Each hand should see their own jobs: %s and %s" % [WellRig.legal(farm, PAL), WellRig.legal(farm, HOST)]
		var push: Dictionary = farm.well_push(-1, -1, -1, false, HOST)
		return "" if not push.ok and push.line == WellRig.line("lean_first") else "A crewed section starts before it finishes."
	)


func test_the_drill_hand_feels_the_truth_free_and_only_they_are_told() -> String:
	return _with_rig(func(farm: GameStateScript) -> String:
		var why: String = _crew(farm)
		if why != "":
			return why
		# The gauge reads 25 kPa high: green on the dial is too low in truth.
		for row: Array in [[7, "feel_low", true], [12, "feel_in", false], [19, "feel_high", false]]:
			farm.well_valve(row[0], PAL)
			if WellRig.dial_in_band(farm.well_state) != row[2]:
				return "The test's lying dial is off at notch %d." % row[0]
			var before: Dictionary = farm.well_state.duplicate(true)
			var day: float = GameClock.elapsed_days
			var said: Dictionary = farm.well_listen(false, HOST)
			if said.line != WellRig.line(row[1]):
				return "At notch %d the rod said: %s" % [row[0], said.line]
			if farm.well_state != before or GameClock.elapsed_days != day:
				return "Feeling the rod should cost nothing and leave no trace for the others."
			if var_to_str(said.view).contains("feel"):
				return "The feel is told in the line alone."
		return ""
	)


func test_a_crewed_section_kicks_and_two_hands_bring_it_back() -> String:
	return _with_rig(func(farm: GameStateScript) -> String:
		var why: String = _crew(farm)
		if why != "":
			return why
		var saved_dial: float = farm.well_state.dial
		var before: Dictionary = farm.well_state.duplicate(true)
		var said: Dictionary = farm.well_lean(12, 0, 0, HOST)
		if not said.ok or not WellRig.running(farm):
			return "The drill hand couldn't start: " + said.line
		if absi(farm.well_kick) < WellRig.whole("KICK_MIN") or absi(farm.well_kick) > WellRig.whole("KICK_MAX"):
			return "The kick should be 3 or 4 notches: %d" % farm.well_kick
		if farm.well_state != before or farm.well_state.dial != saved_dial:
			return "Starting should spend nothing, and the kick should stay out of the saved state."
		var jump: float = WellRig.shown_dial(farm) - saved_dial
		if jump != farm.well_kick * WellRig.num("STEP_KPA") or WellRig.view(farm, PAL).dial != WellRig.shown_dial(farm):
			return "The valve hand's dial should jump with the line: %s" % jump
		if farm.well_lean(-1, -1, -1, HOST).ok or farm.well_check(PAL).ok or farm.well_reset(-1, -1, -1, HOST).ok:
			return "While the bit turns there is only the valve, the feel and the finish."
		if farm.well_listen(false, HOST).line == WellRig.line("feel_in"):
			return "From the middle of the band, the kick should throw the line out."
		if farm.well_push(12, 1, 0, true, HOST).line != WellRig.line("moved_on"):
			return "A finish from an old screen should be refused."
		farm.well_valve(_right(farm), PAL)
		if farm.well_listen(false, HOST).line != WellRig.line("feel_in"):
			return "The valve should be able to answer the kick."
		said = farm.well_push(-1, -1, -1, false, HOST)
		if farm.well_state.last != "ok" or farm.well_state.depth != 1 or WellRig.running(farm) or farm.well_kick != 0:
			return "Finishing in the band should drill the section: %s" % said.line
		if farm.well_state.hours != WellRig.hours_for("crew_push"):
			return "A crewed section should take the crew's time: %s" % farm.well_state.hours
		farm.well_pipe(HOST)
		return "" if farm.well_state.pipes == 1 and farm.well_state.hours == WellRig.hours_for("crew_push") + WellRig.hours_for("crew_pipe") else "A crewed pipe should take the crew's time."
	)


func test_finishing_without_the_valve_hand_burps_or_cracks() -> String:
	return _with_rig(func(farm: GameStateScript) -> String:
		var why: String = _crew(farm)
		if why != "":
			return why
		farm.well_lean(-1, -1, -1, HOST)
		var up: bool = farm.well_kick > 0
		farm.well_push(-1, -1, -1, false, HOST)
		var state: Dictionary = farm.well_state
		if state.depth != 0 or state.tries != 1 or state.burps != (0 if up else 1) or state.cracks != (1 if up else 0):
			return "An unanswered kick of %s should fail by the true line: %s" % ["up" if up else "down", state]
		return "" if WellRig.problem(state) == "" and WellRig.crewed(farm) else "The crew should stay, on a good rig."
	)


func test_the_kick_is_always_answerable_and_never_rerolled() -> String:
	return _with_rig(func(farm: GameStateScript) -> String:
		var why: String = _crew(farm)
		if why != "":
			return why
		var ways: Dictionary = {}
		for seed_value: int in 40:
			farm.world_seed = seed_value
			for pipes: int in WellRig.whole("SECTIONS"):
				farm.well_state.pipes = pipes
				farm.well_state.depth = pipes
				farm.well_state.stage = "drilling" if pipes > 0 else "bolted"
				farm.well_state.valve = _right(farm)
				farm.well_lean(-1, -1, -1, HOST)
				var kick: int = farm.well_kick
				ways[signi(kick)] = true
				if farm.well_listen(false, HOST).line == WellRig.line("feel_in"):
					return "Seed %d, pipe %d: a kick of %d left the line in the band." % [seed_value, pipes, kick]
				farm.well_valve(_right(farm), PAL)
				if farm.well_listen(false, HOST).line != WellRig.line("feel_in"):
					return "Seed %d, pipe %d: no notch answers a kick of %d." % [seed_value, pipes, kick]
				farm.well_station("", PAL)
				if WellRig.running(farm) or farm.well_kick != 0:
					return "Letting go should end the section."
				farm.well_station("valve", PAL)
				farm.well_lean(-1, -1, -1, HOST)
				if farm.well_kick != kick:
					return "Letting go and starting again threw a new kick: %d, then %d." % [kick, farm.well_kick]
				farm.well_station("", PAL)
				farm.well_station("valve", PAL)
		return "" if ways.has(1) and ways.has(-1) else "The kick should go both ways."
	)


func test_a_feel_never_turns_into_a_paid_listen() -> String:
	return _with_rig(func(farm: GameStateScript) -> String:
		var why: String = _crew(farm)
		if why != "":
			return why
		farm.well_lean(-1, -1, -1, HOST)
		if not farm.well_listen(true, HOST).ok:
			return "With both hands on, the feel should work."
		farm.well_station("", PAL)
		var before: Dictionary = farm.well_state.duplicate(true)
		var said: Dictionary = farm.well_listen(true, HOST)
		if said.ok or said.line != WellRig.line("moved_on") or farm.well_state != before:
			return "A feel pressed as the valve hand left should cost nothing: %s" % [said]
		said = farm.well_listen(false, HOST)
		return "" if said.ok and farm.well_state.hours > before.hours else "A listen alone should still work and cost its time: %s" % [said]
	)


func test_two_hands_finish_the_well() -> String:
	return _with_rig(func(farm: GameStateScript) -> String:
		var why: String = _crew(farm)
		if why != "":
			return why
		for section: int in WellRig.whole("SECTIONS"):
			farm.well_lean(-1, -1, -1, HOST)
			# The valve hand knows only the dial, the drill hand only the feel: they talk it in.
			var turns: int = 0
			while farm.well_listen(false, HOST).line != WellRig.line("feel_in") and turns < 30:
				var by: int = 1 if farm.well_listen(false, HOST).line == WellRig.line("feel_low") else -1
				farm.well_valve(farm.well_state.valve + by, PAL)
				turns += 1
			if not farm.well_push(-1, -1, -1, false, HOST).ok or farm.well_state.last != "ok" or not farm.well_pipe(HOST).ok:
				return "Section %d failed: %s" % [section, farm.well_state]
		if farm.well_state.stage != "done" or farm.well_state.tries != 0 or not farm.well_crew.is_empty():
			return "The well should be capped with no miss, and the stations empty: %s" % [farm.well_state]
		var alone: float = WellRig.whole("SECTIONS") * (WellRig.hours_for("push") + WellRig.hours_for("pipe"))
		return "" if farm.well_state.hours * 2.0 == alone else "Two should halve the drilling time."
	, -28.0)


func test_leaving_lets_go_and_costs_nothing() -> String:
	return _with_rig(func(farm: GameStateScript) -> String:
		var changes: Array = [0]
		farm.well_changed.connect(func() -> void: changes[0] += 1)
		var ways: Dictionary = {
			"walks off": func(who: String) -> void: _put(farm, who, Vector2(WellRig.REACH_M + WellRig.CREW_SLACK_M + 0.5, 0.0)),
			"gets in a rover": func(who: String) -> void: farm.walkers_node.out.erase(who),
			"leaves the game": func(who: String) -> void: CoopSession.players.erase(who),
		}
		for way: String in ways:
			for who: String in [PAL, HOST]:
				if who == HOST and way == "leaves the game":
					continue
				CoopSession.players.assign([HOST, PAL, THIRD])
				for back: String in [HOST, PAL, THIRD]:
					_put(farm, back)
				farm.well_crew = {}
				var why: String = _crew(farm)
				if why != "":
					return "%s, %s: %s" % [who, way, why]
				farm.well_lean(-1, -1, -1, HOST)
				var before: Dictionary = farm.well_state.duplicate(true)
				var day: float = GameClock.elapsed_days
				var seen: int = changes[0]
				(ways[way] as Callable).call(who)
				farm._on_time_advanced(0.0)
				var station: String = "valve" if who == PAL else "drill"
				if WellRig.running(farm) or farm.well_kick != 0 or WellRig.holder(farm, station) != "" or changes[0] == seen:
					return "%s %s, and is still at the rig: %s" % [who, way, farm.well_crew]
				if farm.well_state != before or GameClock.elapsed_days != day:
					return "Losing a hand should cost nothing: %s %s" % [who, way]
				if not farm.well_station(station, THIRD).ok:
					return "The third player should be able to step in."
		return ""
	)


func test_a_finish_pressed_as_the_other_hand_leaves_drills_nothing() -> String:
	return _with_rig(func(farm: GameStateScript) -> String:
		var why: String = _crew(farm)
		if why != "":
			return why
		farm.well_lean(-1, -1, -1, HOST)
		var before: Dictionary = farm.well_state.duplicate(true)
		var day: float = GameClock.elapsed_days
		if farm.well_push(12, 0, 0, false, HOST).line != WellRig.line("moved_on") or not WellRig.running(farm):
			return "A press from before the section began should be refused."
		farm.well_station("", PAL)
		var said: Dictionary = farm.well_push(12, 0, 0, true, HOST)
		if said.ok or said.line != WellRig.line("moved_on"):
			return "The finish should be refused once the valve hand is gone: %s" % [said]
		if farm.well_state != before or GameClock.elapsed_days != day:
			return "The refused finish should cost nothing: %s" % [farm.well_state]
		return "" if farm.well_push(12, 0, 0, false, HOST).ok else "Drilling alone, on purpose, should still work."
	)


func test_a_step_aside_keeps_the_station_and_a_lone_player_gets_the_rig_back() -> String:
	return _with_rig(func(farm: GameStateScript) -> String:
		var why: String = _crew(farm)
		if why != "":
			return why
		_put(farm, PAL, Vector2(WellRig.REACH_M + WellRig.CREW_SLACK_M * 0.5, 0.0))
		farm._on_time_advanced(0.0)
		if WellRig.holder(farm, "valve") != PAL:
			return "A step aside should not lose the station."
		CoopSession.players.assign([HOST])
		farm._on_time_advanced(0.0)
		if not farm.well_crew.is_empty():
			return "With nobody else here there are no stations: %s" % [farm.well_crew]
		return "" if farm.well_push(-1, -1, -1, false, HOST).ok else "The one left should drill alone."
	, 25.0, [HOST, PAL])


func test_a_save_in_the_middle_loads_as_not_started() -> String:
	return _with_rig(func(farm: GameStateScript) -> String:
		var why: String = _crew(farm)
		if why != "":
			return why
		farm.well_lean(-1, -1, -1, HOST)
		farm.well_valve(15, PAL)
		var data: Dictionary = farm.farm_to_dict()
		if data.has("well_crew") or data.has("well_kick"):
			return "The stations and the kick are just for this visit."
		var fresh: GameStateScript = GameStateScript.new()
		fresh.build_registry()
		fresh.well_crew = farm.well_crew.duplicate()
		fresh.well_kick = 4
		var got: String = fresh.farm_dict_problem(data)
		if got == "":
			fresh.farm_from_dict(data)
			if not fresh.well_crew.is_empty() or fresh.well_kick != 0:
				got = "A load should empty the stations."
			elif fresh.well_state != farm.well_state or fresh.well_state.valve != 15 or fresh.well_state.depth != 0:
				got = "The rig should load as it stood: %s" % [fresh.well_state]
			elif fresh.well_state.dial != WellRig.dial_for(fresh.well_state, 25.0):
				got = "The saved dial should hold no kick: %s" % fresh.well_state.dial
		fresh.free()
		return got
	)


func test_a_late_day_starts_no_section_and_a_bad_station_is_refused() -> String:
	return _with_rig(func(farm: GameStateScript) -> String:
		if farm.well_station("roof", HOST).line != WellRig.line("no_station"):
			return "There is no such station."
		if farm.well_station("drill", GameState.MANAGER_ID).line != WellRig.line("players_only"):
			return "Tibby has no station."
		_put(farm, THIRD, Vector2(WellRig.REACH_M + 2.0, 0.0))
		if farm.well_station("drill", THIRD).line != WellRig.line("too_far"):
			return "A station is taken at the rig."
		var why: String = _crew(farm)
		if why != "":
			return why
		GameClock.elapsed_days = GameClock.elapsed_at_hour(8, 5.9)  # [PLACEHOLDER] just before morning
		GameClock.morning_waits = true
		var said: Dictionary = farm.well_lean(-1, -1, -1, HOST)
		GameClock.morning_waits = false
		return "" if said.line == GameState.NO_TIME_TONIGHT and not WellRig.running(farm) else "No section should start this late: %s" % said.line
	)


func test_a_bad_crew_from_a_host_is_refused() -> String:
	for good: Dictionary in [{}, { "drill": HOST, "valve": "", "run": false, "dial": 0.0 }, { "drill": HOST, "valve": PAL, "run": true, "dial": 140.0 }]:
		if WellRig.crew_problem(good) != "":
			return "A good crew was refused: %s" % WellRig.crew_problem(good)
	for bad: Variant in [null, [], { "drill": HOST }, { "drill": 1, "valve": PAL, "run": false, "dial": 0.0 },
			{ "drill": HOST, "valve": HOST, "run": false, "dial": 0.0 }, { "drill": HOST, "valve": "", "run": true, "dial": 0.0 },
			{ "drill": HOST, "valve": PAL, "run": 1, "dial": 0.0 }, { "drill": HOST, "valve": PAL, "run": true, "dial": NAN },
			{ "drill": HOST, "valve": PAL, "run": true, "dial": -1.0 }, { "drill": "x".repeat(65), "valve": PAL, "run": false, "dial": 0.0 },
			{ "drill": HOST, "valve": PAL, "run": false, "dial": 0.0, "kick": 3 }]:
		if WellRig.crew_problem(bad) == "":
			return "A bad crew was taken: %s" % [bad]
	return ""


# --- Over a real connection -------------------------------------------------------

func _shown(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	return _same(guest) and _both(func() -> bool: return copy.well_crew == farm.well_crew)


func test_a_guest_crews_with_the_host_and_a_third_player_watches() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var hid: String = farm.local_player_id
		var gid: String = guest.commands.state.local_player_id
		var third: Node = _join()
		if third == null:
			return "The third player got no farm."
		CoopSession.players.assign(_host_end.players)
		var tid: String = third.commands.state.local_player_id
		_raise(farm, 25.0)
		var site: Vector2 = WellRig.site_of(CELL0)
		for who: String in [hid, gid, tid]:
			_walk(who, site)
		if not farm.well_station("valve", hid).ok:
			return "The host couldn't take the valve."
		var why: String = _works(guest, &"well_station", ["drill"])
		if why == "":
			why = _works(guest, &"well_lean", [12, 0, 0])
		if why != "":
			return "The guest couldn't take the drill and start: " + why
		for end: Node in [guest, third]:
			if not _shown(end) or not WellRig.running(end.commands.state):
				return "Everyone should see the section under way."
			if end.commands.state.well_kick != 0 or not end.commands.state.well_secret.is_empty():
				return "The kick and the offset are the host's alone."
			if WellRig.view(end.commands.state, tid).dial != farm.well_crew.dial:
				return "The dial they see should be the host's."
		var sent: String = var_to_str(SaveGame.from_bytes(FarmSync.capture(farm), "sync"))
		if sent.contains("well_kick") or sent.contains("well_secret") or not sent.contains("well_crew"):
			return "The sync should send who is on the rig, never the kick or the offset."
		var state_now: Dictionary = farm.well_state.duplicate(true)
		for step: Array in [[&"well_push", [12, 0, 0, true]], [&"well_valve", [3]], [&"well_listen", [true]], [&"well_station", ["drill"]]]:
			if _works(third, step[0], step[1]) == "" or farm.well_state != state_now:
				return "The third player should not be able to interfere: %s" % step[0]
		var felt: Variant = _ask(guest, &"well_listen", [true])
		if not felt is Dictionary or felt.line == WellRig.line("feel_in"):
			return "The guest should feel the kick: %s" % [felt]
		farm.well_valve(_right(farm), hid)
		felt = _ask(guest, &"well_listen", [true])
		if felt.line != WellRig.line("feel_in") or not _shown(guest):
			return "The guest should feel it come right: %s" % [felt]
		if _works(guest, &"well_push", [12, 0, 0, true]) != WellRig.line("moved_on"):
			return "A finish from before the valve moved should be refused by the host."
		why = _works(guest, &"well_push", [farm.well_state.valve, 0, 0, true])
		if why != "" or farm.well_state.depth != 1 or not _shown(third) or third.commands.state.well_state.depth != 1:
			return "The guest should finish, and the third player see it drilled: " + why
		why = _works(guest, &"well_pipe")
		if why == "":
			why = _works(guest, &"well_lean", [farm.well_state.valve, 1, 1])
		if why != "":
			return "The guest couldn't pipe and start the next section: " + why
		farm.well_station("", hid)
		state_now = farm.well_state.duplicate(true)
		if _works(guest, &"well_push", [farm.well_state.valve, 1, 1, true]) != WellRig.line("moved_on") or farm.well_state != state_now:
			return "The guest's finish should be refused once the host let go of the valve."
		return ""
	)


func test_a_guest_leaves_and_another_joins_in_the_middle() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var hid: String = farm.local_player_id
		var third: Node = _join()
		if third == null:
			return "The third player got no farm."
		CoopSession.players.assign(_host_end.players)
		_raise(farm, 25.0)
		var site: Vector2 = WellRig.site_of(CELL0)
		var tid: String = third.commands.state.local_player_id
		for who: String in [hid, tid]:
			_walk(who, site)
		farm.well_station("drill", hid)
		var why: String = _works(third, &"well_station", ["valve"])
		if why != "" or not farm.well_lean(-1, -1, -1, hid).ok:
			return "The two couldn't start: " + why
		var before: Dictionary = farm.well_state.duplicate(true)
		var late: Node = _join()
		if late == null:
			return "The late player got no farm."
		if not WellRig.running(late.commands.state) or late.commands.state.well_crew != farm.well_crew:
			return "Someone joining in the middle should see the section under way: %s" % [late.commands.state.well_crew]
		# The valve hand drops out.
		third.leave()
		if not _both(func() -> bool: return not tid in _host_end.players):
			return "The host should notice them leave."
		CoopSession.players.assign(_host_end.players)
		WellRig.tidy(farm)
		if WellRig.running(farm) or WellRig.holder(farm, "valve") != "" or WellRig.holder(farm, "drill") != hid:
			return "The valve should be free and the section over: %s" % [farm.well_crew]
		if farm.well_state != before:
			return "A friend dropping out should cost nothing."
		if not _shown(late) or not _shown(guest):
			return "Everyone should see the valve free."
		_walk(late.commands.state.local_player_id, site)
		why = _works(late, &"well_station", ["valve"])
		return "" if why == "" and farm.well_lean(-1, -1, -1, hid).ok else "The late player should be able to step in: " + why
	)


func test_a_guests_own_direct_call_is_refused() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		_raise(farm, 25.0)
		_walk(copy.local_player_id, WellRig.site_of(CELL0))
		if not _shown(guest):
			return "The guest should see the rig."
		FarmCommands.guest = true
		var took: Dictionary = copy.well_station("drill", copy.local_player_id)
		var leaned: Dictionary = copy.well_lean(-1, -1, -1, copy.local_player_id)
		FarmCommands.guest = false
		if took.ok or leaned.ok or took.line != WellRig.line("not_host") or not copy.well_crew.is_empty():
			return "The host decides who is at the rig: %s, %s" % [took.line, leaned.line]
		for bad: Array in [[1], [null], ["drill", "valve"], []]:
			if _works(guest, &"well_station", bad) == "" or not farm.well_crew.is_empty():
				return "A malformed station should be refused: %s" % [bad]
		return ""
	)
