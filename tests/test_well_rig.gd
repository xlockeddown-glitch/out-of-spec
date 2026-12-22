extends "res://tests/coop_net.gd"
## The Marmalade Patch drill rig, rules and saves (slice 384).

const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SEED: int = 384
const WD1: String = "reference_gauge"


func _with_farm(body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var waits: bool = GameClock.morning_waits
	var guest: bool = FarmCommands.guest
	var was_open: bool = SaveGame.farm_open
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	FarmCommands.guest = false
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(SEED)
	farm.reset_credibility()
	farm.steering.error = 0.0
	var walkers: WalkersScript = WalkersScript.new()
	walkers.farm = farm
	walkers.session = CoopSession
	farm.walkers_node = walkers
	var commands: CommandsScript = CommandsScript.new()
	commands.state = farm
	commands.walkers = walkers
	var result: Variant = body.call(farm, walkers)
	commands.free()
	walkers.free()
	farm.free()
	GameClock.elapsed_days = elapsed
	GameClock.morning_waits = waits
	FarmCommands.guest = guest
	SaveGame.farm_open = was_open
	return result if result is String else "The test stopped early."


static func _at3(at: Vector2) -> Vector3:
	return Vector3(at.x, 0.0, at.y)


func _walk(walkers: Node, who: String, at: Vector2) -> void:
	walkers.stand(who, _at3(at))


## A good stake on this farm's real first seam; returns the seam.
func _stake(farm: GameStateScript) -> Vector2:
	var seam := Vector2(ClaimCase.ensure_secret(farm).seams[0][0], ClaimCase.ensure_secret(farm).seams[0][1])
	farm.claim_state.stake = { "good": true, "seam": [seam.x, seam.y] }
	return seam


func _says(answer: Dictionary) -> String:
	return str(answer.line)


## Stake, stand at the seam, set up, and stand by the rig. Returns "" or why not.
func _up(farm: GameStateScript, walkers: Node, offset: float = 0.0) -> String:
	var seam: Vector2 = _stake(farm)
	_walk(walkers, HOST, seam)
	var answer: Dictionary = farm.well_setup(HOST)
	if not answer.ok:
		return _says(answer)
	if offset != 0.0:
		farm.well_secret = { "offset": offset }
		WellRig._redial(farm)
	_walk(walkers, HOST, Vector2(farm.well_state.site[0], farm.well_state.site[1]))
	return ""


func _bolted(farm: GameStateScript, walkers: Node, offset: float = 18.0) -> String:
	var why: String = _up(farm, walkers, offset)
	if why == "":
		why = _says(farm.well_bolt(HOST))
		why = "" if farm.well_state.stage == "bolted" else why
	return why


## A rig put straight into the state (no seam, no pad search), bolted, with this offset.
func _fake(farm: GameStateScript, walkers: Node, offset: float, stage: String = "bolted") -> void:
	var cell0 := Vector2i(9, 9)
	var site: Vector2 = WellRig.site_of(cell0)
	farm.well_state = { "stage": stage, "site": [site.x, site.y], "cell0": [cell0.x, cell0.y], "valve": 0, "pipes": 0,
		"depth": 0, "mud": WellRig.whole("MUD_MAX"), "tries": 0, "burps": 0, "cracks": 0, "trim": 0.0, "dial": 0.0,
		"ref": -1.0, "last": "", "hours": 0.0 }
	farm.well_secret = { "offset": offset }
	WellRig._redial(farm)
	_walk(walkers, HOST, site)


func _valve_where(farm: GameStateScript, want: StringName, green: int = -1) -> int:
	var probe: Dictionary = farm.well_state.duplicate()
	var offset: float = float(farm.well_secret.get("offset", 0.0))
	for notch: int in WellRig.whole("VALVE_MAX") + 1:
		probe.valve = notch
		if WellRig.band(probe) != want:
			continue
		if green >= 0:
			var shown: float = WellRig.dial_for(probe, offset)
			if (shown >= WellRig.band_lo() and shown <= WellRig.band_hi()) != (green == 1):
				continue
		return notch
	return -1


## The notch whose true pressure is nearest `target`.
func _valve_near(farm: GameStateScript, target: float) -> int:
	var probe: Dictionary = farm.well_state.duplicate()
	var best: int = 0
	var gap: float = INF
	for notch: int in WellRig.whole("VALVE_MAX") + 1:
		probe.valve = notch
		if absf(WellRig.true_kpa(probe) - target) < gap:
			gap = absf(WellRig.true_kpa(probe) - target)
			best = notch
	return best


func _turn_to(farm: GameStateScript, notch: int) -> void:
	farm.well_valve(notch, HOST)


## Valve to mid-band by the TRUE pressure, push, pipe: one whole section.
func _section(farm: GameStateScript) -> String:
	_turn_to(farm, _valve_near(farm, 120.0))
	var pushed: Dictionary = farm.well_push(-1, -1, -1, false, HOST)
	if not pushed.ok or farm.well_state.last != "ok":
		return "A mid-band push should drill: %s" % [pushed.line]
	var piped: Dictionary = farm.well_pipe(HOST)
	return "" if piped.ok else _says(piped)


# --- Tests ------------------------------------------------------------------------

func test_setup_needs_a_stake_and_the_player_near() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		if not (WellRig.legal(farm) as Array).is_empty():
			return "No stake, nothing legal."
		var seam: Vector2 = Vector2(ClaimCase.ensure_secret(farm).seams[0][0], ClaimCase.ensure_secret(farm).seams[0][1])
		_walk(walkers, HOST, seam)
		var answer: Dictionary = farm.well_setup(HOST)
		if answer.ok or answer.line != WellRig.line("need_stake") or WellRig.has_rig(farm.well_state):
			return "Setting up with no stake should say so: %s" % [answer.line]
		_stake(farm)
		if WellRig.legal(farm) != ["setup"]:
			return "A good stake should make setup the one job: %s" % [WellRig.legal(farm)]
		_walk(walkers, HOST, seam + Vector2(WellRig.REACH_M + 2.0, 0.0))
		answer = farm.well_setup(HOST)
		if answer.ok or answer.line != WellRig.line("too_far"):
			return "Too far from the seam: %s" % [answer.line]
		walkers.out.erase(HOST)
		answer = farm.well_setup(HOST)
		if answer.ok or answer.line != WellRig.line("on_foot"):
			return "Not on foot: %s" % [answer.line]
		_walk(walkers, HOST, seam)
		answer = farm.well_setup(HOST)
		if not answer.ok or not WellRig.has_rig(farm.well_state):
			return "Setting up at the seam should work: %s" % [answer.line]
		var keys: Array = farm.well_state.keys()
		if keys != WellRig.KEYS:
			return "The rig's state should hold exactly the keys in order: %s" % [keys]
		var state: Dictionary = farm.well_state
		if state.stage != "set" or state.mud != WellRig.whole("MUD_MAX") or state.depth != 0 or state.pipes != 0 \
				or state.valve != 0 or state.tries != 0 or float(state.ref) != -1.0 or float(state.trim) != 0.0:
			return "A fresh rig should be clean: %s" % [state]
		if WellRig.problem(state) != "":
			return "A fresh rig should be a valid state: " + WellRig.problem(state)
		if Vector2(state.site[0], state.site[1]).distance_to(seam) > 8.0:
			return "The rig should stand near the seam."
		if float(state.dial) != WellRig.dial_for(state, float(farm.well_secret.offset)):
			return "The dial should be drawn at set-up."
		if farm.well_setup(HOST).line != WellRig.line("rig_up"):
			return "A second set-up should be refused."
		if not (answer.view.legal as Array).has("bolt") or answer.view.rig != true:
			return "The reply's view should show the rig and bolt as legal."
		return ""
	)


func test_who_may_work_it() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var seam: Vector2 = _stake(farm)
		_walk(walkers, HOST, seam)
		farm.robots["rover_bot"] = {}
		for who: String in [farm.MANAGER_ID, "rover_bot"]:
			if farm.well_setup(who).line != WellRig.line("players_only"):
				return "%s should not set the rig up." % who
		FarmCommands.guest = true
		var refused: Dictionary = farm.well_setup(HOST)
		FarmCommands.guest = false
		if refused.ok or refused.line != WellRig.line("not_host") or WellRig.has_rig(farm.well_state):
			return "A guest's direct call should be refused with the not_host line."
		var why: String = _bolted(farm, walkers)
		if why != "":
			return why
		var calls: Array = [
			func(who: String) -> Dictionary: return farm.well_bolt(who),
			func(who: String) -> Dictionary: return farm.well_check(who),
			func(who: String) -> Dictionary: return farm.well_trim(who),
			func(who: String) -> Dictionary: return farm.well_valve(3, who),
			func(who: String) -> Dictionary: return farm.well_listen(false, who),
			func(who: String) -> Dictionary: return farm.well_push(-1, -1, -1, false, who),
			func(who: String) -> Dictionary: return farm.well_pipe(who),
			func(who: String) -> Dictionary: return farm.well_reset(-1, -1, -1, who)]
		var before: Dictionary = farm.well_state.duplicate(true)
		for call: Callable in calls:
			if call.call(farm.MANAGER_ID).line != WellRig.line("players_only") or call.call("rover_bot").line != WellRig.line("players_only"):
				return "Managers and robots should be refused on every job."
			FarmCommands.guest = true
			var said: Dictionary = call.call(HOST)
			FarmCommands.guest = false
			if said.ok or said.line != WellRig.line("not_host"):
				return "A guest should get not_host on every job."
		if farm.well_state != before:
			return "Refusals must not change the rig."
		return ""
	)


func test_distance_and_foot_rule_after_setup() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _up(farm, walkers, 18.0)
		if why != "":
			return why
		var site := Vector2(farm.well_state.site[0], farm.well_state.site[1])
		_walk(walkers, HOST, site + Vector2(WellRig.REACH_M + 1.0, 0.0))
		for job: Dictionary in [farm.well_bolt(HOST), farm.well_listen(false, HOST), farm.well_valve(2, HOST)]:
			if job.ok or job.line != WellRig.line("too_far"):
				return "Too far from the rig should be refused: %s" % [job.line]
		walkers.out.erase(HOST)
		if farm.well_listen(false, HOST).line != WellRig.line("on_foot"):
			return "Not on foot should be refused."
		if farm.well_state.stage != "set" or farm.well_state.valve != 0:
			return "Refused jobs should change nothing."
		return ""
	)


func test_push_needs_the_rig_bolted_first() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _up(farm, walkers, 18.0)
		if why != "":
			return why
		if farm.well_push(-1, -1, -1, false, HOST).line != WellRig.line("need_bolted") or farm.well_state.tries != 0:
			return "Push before bolting should be refused."
		if farm.well_reset(-1, -1, -1, HOST).line != WellRig.line("no_reset") or farm.well_pipe(HOST).ok:
			return "Reset and pipe before bolting should be refused."
		var legal: Array = WellRig.legal(farm)
		if legal != ["bolt", "valve", "listen"]:
			return "A set rig can bolt, turn the valve and listen: %s" % [legal]
		if not farm.well_valve(4, HOST).ok or not farm.well_listen(false, HOST).ok:
			return "The valve and listening work before bolting."
		var said: Dictionary = farm.well_bolt(HOST)
		if not said.ok or farm.well_state.stage != "bolted" or said.line != WellRig.line("bolted"):
			return "Bolting should work: %s" % [said.line]
		if farm.well_bolt(HOST).line != WellRig.line("need_set"):
			return "Bolting twice should be refused."
		return ""
	)


func test_a_needle_in_the_green_never_drills() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var signs: Dictionary = {}
		var seen: int = 0
		var offsets: Array[float] = [WellRig.num("OFFSET_MIN"), WellRig.num("OFFSET_MAX"), 25.0, 27.3]
		for seed_value: int in range(1, 41):
			farm.world_seed = seed_value
			farm.well_secret = {}
			_fake(farm, walkers, 0.0)
			farm.well_secret = {}
			var drawn: float = float(WellRig.ensure_secret(farm).offset)
			if absf(drawn) < WellRig.num("OFFSET_MIN") - 0.051 or absf(drawn) > WellRig.num("OFFSET_MAX") + 0.051:
				return "Seed %d drew an offset of %s." % [seed_value, drawn]
			signs[drawn > 0.0] = true
			offsets.append(drawn)
		for offset: float in offsets:
			for sign_value: float in [1.0, -1.0]:
				_fake(farm, walkers, sign_value * offset)
				for notch: int in WellRig.whole("VALVE_MAX") + 1:
					farm.well_valve(notch, HOST)
					if not WellRig.dial_in_band(farm.well_state):
						continue
					seen += 1
					if WellRig.band(farm.well_state) == GaugeRules.IN:
						return "Offset %s, notch %d: the dial reads green and the well is truly in band." % [sign_value * offset, notch]
					var tries: int = int(farm.well_state.tries)
					var pushed: Dictionary = farm.well_push(-1, -1, -1, false, HOST)
					if not pushed.ok or farm.well_state.last == "ok" or farm.well_state.depth != 0 or farm.well_state.tries != tries + 1:
						return "Offset %s, notch %d: a green dial drilled." % [sign_value * offset, notch]
					if farm.well_state.stage == "bolted" and farm.well_state.mud < WellRig.whole("MUD_MAX"):
						farm.well_reset(-1, -1, -1, HOST)
		if seen < 20:
			return "The sweep reached only %d green-dial notches." % seen
		if signs.size() != 2:
			return "The sweep should see both signs of offset."
		if WellRig.draw_secret(5) != WellRig.draw_secret(5):
			return "The same seed should draw the same offset."
		return ""
	)


func test_burp_crack_and_ok_follow_the_true_pressure() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _bolted(farm, walkers, 18.0)
		if why != "":
			return why
		# Positive offset: a low true pressure can still show green.
		var low_green: int = _valve_where(farm, GaugeRules.LOW, 1)
		var low_grey: int = _valve_where(farm, GaugeRules.LOW, 0)
		if low_green < 0 or low_grey < 0:
			return "The test needs a low valve that shows green and one that doesn't."
		_turn_to(farm, low_grey)
		var said: Dictionary = farm.well_push(-1, -1, -1, false, HOST)
		if not said.ok or farm.well_state.last != "burp" or said.line != WellRig.line("burp") or farm.well_state.depth != 0:
			return "A low, grey push should burp: %s" % [said.line]
		if farm.well_state.tries != 1 or farm.well_state.burps != 1 or farm.well_state.mud != 6:
			return "A burp counts a try and a burp and costs no mud."
		_turn_to(farm, low_green)
		said = farm.well_push(-1, -1, -1, false, HOST)
		if farm.well_state.last != "burp_green" or said.line != WellRig.line("burp_green") or farm.well_state.burps != 2:
			return "A low push on a green dial should burp_green: %s" % [said.line]
		var high: int = _valve_where(farm, GaugeRules.HIGH)
		_turn_to(farm, high)
		said = farm.well_push(-1, -1, -1, false, HOST)
		if farm.well_state.last != "crack" or farm.well_state.mud != 3 or farm.well_state.cracks != 1 or farm.well_state.tries != 3:
			return "A high push should crack and cost 3 mud: %s" % [farm.well_state]
		if said.line.contains(WellRig.line("crack_green")):
			return "The grey high push should not say the gauge showed green."
		if farm.well_state.depth != 0:
			return "A crack drills nothing."
		var mid: int = _valve_near(farm, 120.0)
		_turn_to(farm, mid)
		said = farm.well_push(-1, -1, -1, false, HOST)
		if farm.well_state.last != "ok" or farm.well_state.depth != 1 or farm.well_state.stage != "drilling" or said.line != WellRig.line("drilled"):
			return "A true in-band push should drill: %s" % [farm.well_state]
		if farm.well_state.tries != 3:
			return "A good push is not a failed try."
		var again: Dictionary = farm.well_push(-1, -1, -1, false, HOST)
		if again.ok or again.line != WellRig.line("pipe_first"):
			return "Drilling on before piping should be refused: %s" % [again.line]
		if WellRig.problem(farm.well_state) != "":
			return WellRig.problem(farm.well_state)
		return ""
	)


func test_a_crack_on_a_green_dial_says_so() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _bolted(farm, walkers, -18.0)
		if why != "":
			return why
		var notch: int = _valve_where(farm, GaugeRules.HIGH, 1)
		if notch < 0:
			return "A negative offset should leave a high valve that shows green."
		_turn_to(farm, notch)
		var said: Dictionary = farm.well_push(-1, -1, -1, false, HOST)
		if farm.well_state.last != "crack" or not said.line.contains(WellRig.line("crack_green")):
			return "A crack on a green dial should say the gauge reads low: %s" % [said.line]
		return ""
	)


func test_mud_runs_out_and_the_hole_is_ruined() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _bolted(farm, walkers, 18.0)
		if why != "":
			return why
		why = _section(farm)
		if why != "":
			return why
		_turn_to(farm, 20)
		farm.well_push(-1, -1, -1, false, HOST)
		if farm.well_state.mud != 3 or farm.well_state.last != "crack":
			return "The first crack leaves 3 mud: %s" % [farm.well_state]
		var said: Dictionary = farm.well_push(-1, -1, -1, false, HOST)
		var state: Dictionary = farm.well_state
		if state.last != "ruined" or state.stage != "bolted" or state.depth != 0 or state.pipes != 0 or state.mud != 6 \
				or float(state.ref) != -1.0 or not said.line.contains(WellRig.line("ruined")):
			return "Mud at 0 should ruin the hole and start over: %s" % [state]
		if state.cracks != 2 or state.tries != 2:
			return "The tries and cracks stay counted."
		if WellRig.problem(state) != "":
			return WellRig.problem(state)
		var legal: Array = WellRig.legal(farm)
		if not legal.has("push") or not legal.has("reset"):
			return "After a ruin the rig can push and reset: %s" % [legal]
		return ""
	)


func test_listening_follows_the_true_band() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _bolted(farm, walkers, 22.0)
		if why != "":
			return why
		var seen: Dictionary = {}
		for notch: int in WellRig.whole("VALVE_MAX") + 1:
			_turn_to(farm, notch)
			var said: Dictionary = farm.well_listen(false, HOST)
			var want: String = "listen_" + str(WellRig.band(farm.well_state))
			if not said.ok or farm.well_state.last != want or said.line != WellRig.line(want):
				return "Notch %d should sound %s: %s" % [notch, want, said.line]
			seen[want] = true
		if seen.size() != 3:
			return "Listening should be heard low, in and high across the valve."
		var want_hours: float = 1.0 + (WellRig.whole("VALVE_MAX") + 1) * WellRig.hours_for("listen")
		if farm.well_state.tries != 0 or absf(farm.well_state.hours - want_hours) > 0.001:
			return "Listening costs no try and %s h each (bolting took 1 h): %s." % [WellRig.hours_for("listen"), farm.well_state.hours]
		return ""
	)


func test_check_and_trim_make_a_green_dial_true() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _bolted(farm, walkers, 18.0)
		if why != "":
			return why
		farm.owned_standards.erase(WD1)
		var said: Dictionary = farm.well_check(HOST)
		if said.ok or said.line != WellRig.line("no_wd1") or WellRig.legal(farm).has("check"):
			return "Checking with no WD-1 should be refused."
		farm.owned_standards[WD1] = 0
		if not WellRig.legal(farm).has("check") or WellRig.legal(farm).has("trim"):
			return "With a WD-1, check is legal and trim waits for a reading."
		if farm.well_trim(HOST).line != WellRig.line("check_first"):
			return "Trim before a check should be refused."
		_turn_to(farm, _valve_near(farm, 120.0))
		said = farm.well_check(HOST)
		var truth: float = WellRig.true_kpa(farm.well_state)
		if not said.ok or absf(float(farm.well_state.ref) - truth) > 2.0:
			return "The WD-1 should read the true pressure (%s vs %s)." % [farm.well_state.ref, truth]
		if absf(float(farm.well_state.dial) - float(farm.well_state.ref)) < 10.0 or not said.line.contains(WellRig.line("word_high")):
			return "An 18 kPa lie should show up in the check: %s" % [said.line]
		if not WellRig.legal(farm).has("trim") or not farm.well_state.ref >= 0.0:
			return "Trim should be legal after a check."
		said = farm.well_trim(HOST)
		if not said.ok or absf(float(farm.well_state.dial) - float(farm.well_state.ref)) > WellRig.num("AGREE_KPA"):
			return "After the trim the dial should agree with the WD-1: %s" % [farm.well_state]
		# Every notch now: a green dial is a truly in-band pressure, and a grey one is not.
		for notch: int in WellRig.whole("VALVE_MAX") + 1:
			farm.well_valve(notch, HOST)
			var t: float = WellRig.true_kpa(farm.well_state)
			var green: bool = WellRig.dial_in_band(farm.well_state)
			if t >= 112.0 and t <= 128.0 and not green:
				return "Notch %d (%s kPa true) should show green after a trim." % [notch, t]
			if (t <= 107.0 or t >= 133.0) and green:
				return "Notch %d (%s kPa true) should not show green after a trim." % [notch, t]
		if float(farm.well_state.ref) != -1.0:
			return "Turning the valve makes the WD-1 reading stale."
		if farm.well_trim(HOST).line != WellRig.line("check_first"):
			return "A trim at a new valve setting needs a new check."
		return ""
	)


func test_an_honest_dial_agrees_with_the_wd1() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _bolted(farm, walkers, 18.0)
		if why != "":
			return why
		farm.owned_standards[WD1] = 0
		farm.well_state.trim = -18.0
		_turn_to(farm, 12)
		var said: Dictionary = farm.well_check(HOST)
		if not said.ok or said.line != WellRig.line("check_agree") % [SP811.number(farm.well_state.ref, 1), SP811.number(farm.well_state.dial, 0)]:
			return "A gauge already trimmed should agree: %s" % [said.line]
		return ""
	)


func test_a_full_run_to_done() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _bolted(farm, walkers, -20.0)
		if why != "":
			return why
		if farm.well_pipe(HOST).line != WellRig.line("need_drilled"):
			return "No pipe before a section is drilled."
		for section: int in WellRig.whole("SECTIONS"):
			why = _section(farm)
			if why != "":
				return "Section %d: %s" % [section, why]
			if farm.well_state.pipes != section + 1 or float(farm.well_state.ref) != -1.0:
				return "Piping counts the section and clears the WD-1 reading."
			if WellRig.problem(farm.well_state) != "":
				return WellRig.problem(farm.well_state)
		var state: Dictionary = farm.well_state
		if state.stage != "done" or state.depth != 3 or state.pipes != 3:
			return "Three sections should finish the well: %s" % [state]
		var want_hours: float = WellRig.hours_for("bolt") + 3.0 * (WellRig.hours_for("push") + WellRig.hours_for("pipe"))
		if absf(float(state.hours) - want_hours) > 0.001:
			return "The jobs should add up to %s h, got %s." % [want_hours, state.hours]
		if not (WellRig.legal(farm) as Array).is_empty():
			return "A done well has no jobs: %s" % [WellRig.legal(farm)]
		for answer: Dictionary in [farm.well_push(-1, -1, -1, false, HOST), farm.well_valve(3, HOST), farm.well_listen(false, HOST), farm.well_reset(-1, -1, -1, HOST),
				farm.well_bolt(HOST), farm.well_pipe(HOST)]:
			if answer.ok or answer.line != WellRig.line("done_already"):
				return "A done well stays capped: %s" % [answer.line]
		if farm.well_setup(HOST).line != WellRig.line("rig_up"):
			return "No second rig."
		return ""
	)


func test_the_back_pressure_of_each_pipe() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_fake(farm, walkers, 18.0)
		farm.well_state.valve = 10
		var base: float = WellRig.true_kpa(farm.well_state)
		farm.well_state.pipes = 2
		farm.well_state.depth = 2
		if absf(WellRig.true_kpa(farm.well_state) - (base + 2.0 * WellRig.num("PIPE_KPA"))) > 0.001:
			return "Each pipe adds PIPE_KPA of back-pressure."
		if base != 60.0 + 10.0 * 5.0:
			return "True pressure is 60 + 5 per notch."
		return ""
	)


func test_reset_keeps_the_trim() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _bolted(farm, walkers, 18.0)
		if why != "":
			return why
		farm.owned_standards[WD1] = 0
		_turn_to(farm, _valve_near(farm, 120.0))
		farm.well_check(HOST)
		farm.well_trim(HOST)
		var trim: float = float(farm.well_state.trim)
		if trim == 0.0:
			return "The trim should have moved."
		farm.well_push(-1, -1, -1, false, HOST)
		_turn_to(farm, 20)
		farm.well_push(-1, -1, -1, false, HOST)
		var tries: int = farm.well_state.tries
		var said: Dictionary = farm.well_reset(-1, -1, -1, HOST)
		var state: Dictionary = farm.well_state
		if not said.ok or state.stage != "bolted" or state.depth != 0 or state.pipes != 0 or state.valve != 0 or state.mud != 6 \
				or float(state.ref) != -1.0 or state.last != "":
			return "Reset should start from the top: %s" % [state]
		if float(state.trim) != trim or state.tries != tries:
			return "Reset keeps the trim and the tally."
		if float(state.dial) != WellRig.dial_for(state, 18.0):
			return "Reset redraws the dial."
		if WellRig.problem(state) != "":
			return WellRig.problem(state)
		return ""
	)


func test_hours_are_spent_and_a_late_day_refuses() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _bolted(farm, walkers, 18.0)
		if why != "":
			return why
		farm.owned_standards[WD1] = 0
		_turn_to(farm, _valve_near(farm, 120.0))
		var start: float = GameClock.elapsed_days
		var spent: float = farm.well_state.hours
		if absf(spent - WellRig.hours_for("bolt")) > 0.001:
			return "Bolting took %s h." % spent
		var steps: Array = [["check", farm.well_check], ["trim", farm.well_trim], ["push", func(who: String) -> Dictionary: return farm.well_push(-1, -1, -1, false, who)], ["pipe", farm.well_pipe],
			["listen", func(who: String) -> Dictionary: return farm.well_listen(false, who)]]
		for step: Array in steps:
			var before: float = GameClock.elapsed_days
			var answer: Dictionary = (step[1] as Callable).call(HOST)
			if not answer.ok:
				return "%s: %s" % [step[0], answer.line]
			var used: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
			if absf(used - WellRig.hours_for(step[0])) > 0.001:
				return "%s should take %s h of the clock, took %s." % [step[0], WellRig.hours_for(step[0]), used]
		if absf((GameClock.elapsed_days - start) * GameClock.HOURS_PER_DAY - 2.5) > 0.001:
			return "Check, trim, push, pipe and listen take 2.5 h."
		if WellRig.hours_for("listen") != 0.5:
			return "Listening costs 0.5 h."
		# The valve is free.
		var mark: float = GameClock.elapsed_days
		farm.well_valve(3, HOST)
		if GameClock.elapsed_days != mark:
			return "The valve takes no time."
		# Late: 05:30 with the morning waiting.
		GameClock.morning_waits = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 5.5)
		var late: float = GameClock.elapsed_days
		var snapshot: Dictionary = farm.well_state.duplicate(true)
		farm.well_valve(farm.well_state.valve, HOST)
		snapshot.dial = farm.well_state.dial
		for job: Dictionary in [farm.well_push(-1, -1, -1, false, HOST), farm.well_reset(-1, -1, -1, HOST), farm.well_listen(false, HOST)]:
			if job.ok or job.line != GameState.NO_TIME_TONIGHT:
				return "A job the night can't take should be refused with NO_TIME_TONIGHT: %s" % [job.line]
		if farm.well_state != snapshot or GameClock.elapsed_days != late:
			return "A refused job spends nothing and changes nothing."
		# A job that fits still works.
		if not farm.well_valve(4, HOST).ok:
			return "The free valve still works late."
		# With nobody waiting for the morning, listening works late and costs its half hour.
		GameClock.morning_waits = false
		var hours_before: float = farm.well_state.hours
		if not farm.well_listen(false, HOST).ok or absf(farm.well_state.hours - hours_before - 0.5) > 0.001:
			return "Listening late with no morning waiting should work and cost 0.5 h."
		return ""
	)


func test_bolting_refused_by_the_night_stays_set() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _up(farm, walkers, 18.0)
		if why != "":
			return why
		GameClock.morning_waits = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 5.5)
		var said: Dictionary = farm.well_bolt(HOST)
		GameClock.morning_waits = false
		if said.ok or said.line != GameState.NO_TIME_TONIGHT or farm.well_state.stage != "set" or farm.well_state.hours != 0.0:
			return "Bolting late should be refused and leave the rig set: %s" % [said.line]
		return ""
	)


func test_there_is_never_a_dead_end() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var rng := RandomNumberGenerator.new()
		rng.seed = 384
		farm.owned_standards[WD1] = 0
		for run: int in 12:
			farm.world_seed = 100 + run
			farm.well_secret = {}
			_fake(farm, walkers, 0.0, "set")
			farm.well_secret = {}
			WellRig.ensure_secret(farm)
			WellRig._redial(farm)
			var steps: int = 0
			while farm.well_state.stage != "done" and steps < 1500:
				steps += 1
				var legal: Array = WellRig.legal(farm)
				var stage: String = farm.well_state.stage
				if stage != "set" and not (legal.has("reset") and (legal.has("push") or legal.has("pipe"))):
					return "Run %d: stage %s is a dead end: %s" % [run, stage, legal]
				if stage == "set" and not legal.has("bolt"):
					return "A set rig can always be bolted."
				var job: String = legal[rng.randi() % legal.size()]
				var answer: Dictionary = {}
				match job:
					"bolt": answer = farm.well_bolt(HOST)
					"valve": answer = farm.well_valve(rng.randi_range(0, 20), HOST)
					"listen": answer = farm.well_listen(false, HOST)
					"check": answer = farm.well_check(HOST)
					"trim": answer = farm.well_trim(HOST)
					"push": answer = farm.well_push(-1, -1, -1, false, HOST)
					"pipe": answer = farm.well_pipe(HOST)
					"reset": answer = farm.well_reset(-1, -1, -1, HOST)
				if not answer.ok:
					return "Run %d: a legal job (%s) was refused: %s" % [run, job, answer.line]
				if WellRig.problem(farm.well_state) != "":
					return "Run %d after %s: %s" % [run, job, WellRig.problem(farm.well_state)]
				# Bias towards finishing so a run ends: now and then do the right thing.
				if steps % 3 == 0 and farm.well_state.stage in ["bolted", "drilling"]:
					farm.well_valve(_valve_near(farm, 120.0), HOST)
					if farm.well_state.depth == farm.well_state.pipes:
						farm.well_push(-1, -1, -1, false, HOST)
					else:
						farm.well_pipe(HOST)
			if farm.well_state.stage != "done":
				return "Run %d never finished in %d steps." % [run, steps]
		return ""
	)


func test_problem_accepts_a_good_state_and_rejects_bad_ones() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _bolted(farm, walkers, 18.0)
		if why != "":
			return why
		_turn_to(farm, _valve_near(farm, 120.0))
		farm.well_push(-1, -1, -1, false, HOST)
		farm.well_pipe(HOST)
		farm.well_push(-1, -1, -1, false, HOST)
		var good: Dictionary = farm.well_state.duplicate(true)
		if WellRig.problem(good) != "" or WellRig.problem({}) != "":
			return "A good state and the empty state should pass: " + WellRig.problem(good)
		var cases: Array = [null, [], "x", 5]
		var missing: Dictionary = good.duplicate()
		missing.erase("mud")
		cases.append(missing)
		cases.append(good.merged({ "junk": 1 }, true))
		for change: Dictionary in [{ "stage": "lost" }, { "stage": 3 }, { "stage": "set" }, { "stage": "done" },
				{ "site": [1.0] }, { "site": [999.0, 999.0] }, { "site": "x" }, { "cell0": [9.5, 9] },
				{ "valve": 21 }, { "valve": -1 }, { "valve": 3.0 }, { "pipes": 4 }, { "pipes": 0 }, { "depth": 0 }, { "depth": 3 },
				{ "mud": 0 }, { "mud": 7 }, { "mud": 2.0 }, { "tries": -1 }, { "tries": "1" }, { "burps": 5 }, { "cracks": 5 },
				{ "trim": NAN }, { "trim": "0" }, { "dial": 251.0 }, { "dial": -1.0 }, { "dial": NAN }, { "ref": -2.0 }, { "ref": 300.0 },
				{ "ref": INF }, { "last": "nope" }, { "last": 4 }, { "hours": -0.5 }, { "hours": "1" }]:
			cases.append(good.merged(change, true))
		for bad: Variant in cases:
			if WellRig.problem(bad) == "":
				return "Accepted a bad well_state: %s" % [bad]
		# Stage and depth have to agree.
		var drilling: Dictionary = good.merged({ "stage": "drilling", "depth": 1, "pipes": 0 }, true)
		if WellRig.problem(drilling) != "":
			return "Drilling one section is valid: " + WellRig.problem(drilling)
		var done: Dictionary = good.merged({ "stage": "done", "depth": 3, "pipes": 3 }, true)
		if WellRig.problem(done) != "":
			return "A done well is valid: " + WellRig.problem(done)
		var drilling_done: Dictionary = good.merged({ "stage": "drilling", "depth": 3, "pipes": 3 }, true)
		if WellRig.problem(drilling_done) == "":
			return "A drilling well with every pipe in is not valid."
		var bolted_deep: Dictionary = good.merged({ "stage": "bolted", "depth": 1, "pipes": 1 }, true)
		if WellRig.problem(bolted_deep) == "":
			return "A bolted rig with sections drilled is not valid."
		return ""
	)


func test_secret_problem() -> String:
	for ok: Variant in [{}, { "offset": 25.0 }, { "offset": -27.5 }, { "offset": 21.0 }, { "offset": -30.0 }, { "offset": 24 }]:
		if WellRig.secret_problem(ok) != "":
			return "Should accept %s: %s" % [ok, WellRig.secret_problem(ok)]
	for bad: Variant in [null, [], "x", { "offset": 5.0 }, { "offset": 17.0 }, { "offset": -14.0 }, { "offset": 0.0 }, { "offset": 40.0 }, { "offset": -40.0 }, { "offset": "17" },
			{ "offset": NAN }, { "offset": 17.0, "junk": 1 }, { "junk": 17.0 }]:
		if WellRig.secret_problem(bad) == "":
			return "Should refuse %s." % [bad]
	for seed_value: int in range(1, 60):
		var drawn: Dictionary = WellRig.draw_secret(seed_value)
		if WellRig.secret_problem(drawn) != "":
			return "Seed %d drew a bad secret." % seed_value
	return ""


func test_a_guest_never_draws_the_secret() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		FarmCommands.guest = true
		var drawn: Dictionary = WellRig.ensure_secret(farm)
		FarmCommands.guest = false
		if not drawn.is_empty() or not farm.well_secret.is_empty():
			return "A guest should not draw the offset."
		if WellRig.ensure_secret(farm).is_empty() or farm.well_secret.is_empty():
			return "The host draws it on need."
		return ""
	)


func test_old_save_and_save_round_trip() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _bolted(farm, walkers, 25.0)
		if why != "":
			return why
		farm.owned_standards[WD1] = 0
		_turn_to(farm, _valve_near(farm, 120.0))
		farm.well_check(HOST)
		farm.well_trim(HOST)
		farm.well_push(-1, -1, -1, false, HOST)
		var state: Dictionary = farm.well_state.duplicate(true)
		var secret: Dictionary = farm.well_secret.duplicate(true)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		if not saved.has("well_state") or not saved.has("well_secret"):
			return "The save should carry the rig and its secret."
		saved.claim_state = ClaimCase.clean()  # the faked stake has no lines behind it
		farm.well_state = {}
		farm.well_secret = {}
		if farm.farm_dict_problem(saved) != "" or farm.farm_from_dict(saved) != "":
			return "A good save should load: " + farm.farm_dict_problem(saved)
		if farm.well_state != state or farm.well_secret != secret:
			return "The rig and its secret should survive a save: %s" % [farm.well_state]
		_walk(walkers, HOST, Vector2(state.site[0], state.site[1]))
		if not farm.well_pipe(HOST).ok or float(farm.well_state.dial) != WellRig.dial_for(farm.well_state, 25.0):
			return "The loaded rig should keep working with the same offset."
		# Bad saves.
		var bad_state: Dictionary = saved.duplicate(true)
		bad_state.well_state = state.merged({ "valve": 99 }, true)
		if farm.farm_dict_problem(bad_state) == "":
			return "A bad well_state should be refused by the save check."
		var bad_secret: Dictionary = saved.duplicate(true)
		bad_secret.well_secret = { "offset": 2.0 }
		if farm.farm_dict_problem(bad_secret) == "":
			return "A bad well_secret should be refused by the save check."
		# An old save with neither key starts with no rig.
		var old: Dictionary = saved.duplicate(true)
		old.erase("well_state")
		old.erase("well_secret")
		if farm.farm_dict_problem(old) != "" or farm.farm_from_dict(old) != "":
			return "An old save should load."
		if not farm.well_state.is_empty() or not farm.well_secret.is_empty():
			return "An old save should start with no rig."
		return ""
	)


func test_well_changed_fires_on_each_job() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var count: Array = [0]
		farm.well_changed.connect(func() -> void: count[0] += 1)
		var why: String = _bolted(farm, walkers, 18.0)
		if why != "" or count[0] != 2:
			return "Set-up and bolting should each say the rig changed (%d)." % count[0]
		farm.well_valve(5, HOST)
		farm.well_listen(false, HOST)
		farm.well_push(-1, -1, -1, false, HOST)
		if count[0] != 5:
			return "Every successful job emits well_changed (%d)." % count[0]
		var before: int = count[0]
		farm.well_pipe(HOST)  # refused: nothing drilled
		if count[0] != before:
			return "A refusal should not emit."
		return ""
	)


func test_a_stale_push_or_reset_is_refused_and_costs_nothing() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _bolted(farm, walkers, 25.0)
		if why != "":
			return why
		_turn_to(farm, _valve_near(farm, 120.0))
		var valve: int = int(farm.well_state.valve)
		var before: Dictionary = farm.well_state.duplicate(true)
		var day: float = GameClock.elapsed_days
		for seen: Array in [[valve + 1, 0, 0], [valve, 1, 0], [valve, 0, 1]]:
			for answer: Dictionary in [farm.well_push(seen[0], seen[1], seen[2], false, HOST), farm.well_reset(seen[0], seen[1], seen[2], HOST)]:
				if answer.ok or answer.line != WellRig.line("moved_on") or WellRig.line("moved_on") == "":
					return "A stale or bad %s should be refused with moved_on: %s" % [seen, answer.line]
			if farm.well_state != before or GameClock.elapsed_days != day:
				return "A refused stale job changed the state or spent time (%s)." % [seen]
		var pushed: Dictionary = farm.well_push(valve, 0, 0, false, HOST)
		if not pushed.ok or farm.well_state.depth != 1:
			return "A matching push should drill: %s" % [pushed.line]
		if farm.well_reset(valve, 0, 0, HOST).ok:
			return "A reset that saw the well before the drill is stale."
		var mud: int = int(farm.well_state.mud)
		if farm.well_state.depth != 1 or farm.well_state.mud != mud:
			return "A stale reset changed the well."
		var reset: Dictionary = farm.well_reset(valve, 0, 1, HOST)
		if not reset.ok or farm.well_state.depth != 0 or farm.well_state.valve != 0:
			return "A matching reset should pull the rig down: %s" % [reset.line]
		# An empty `seen` is a direct call: the rules judge it as before.
		if not farm.well_push(-1, -1, -1, false, HOST).ok:
			return "A direct push without `seen` still works."
		return ""
	)


func test_a_malformed_seen_never_matches_and_costs_nothing() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _bolted(farm, walkers, 25.0)
		if why != "":
			return why
		_turn_to(farm, _valve_near(farm, 120.0))
		var valve: int = int(farm.well_state.valve)
		var before: Dictionary = farm.well_state.duplicate(true)
		var day: float = GameClock.elapsed_days
		# What `_stale` sees if a bad array ever reaches the rules (the typed wrappers can't send one).
		for bad: Array in [[valve, 0], [valve, 0, 0, 0], [str(valve), 0, 0], [float(valve), 0, 0], [null, 0, 0], [[valve], 0, 0]]:
			for answer: Dictionary in [WellRig.push(farm, HOST, bad), WellRig.reset(farm, HOST, bad)]:
				if answer.ok or answer.line != WellRig.line("moved_on"):
					return "A malformed seen %s should be refused with moved_on: %s" % [bad, answer.line]
			if farm.well_state != before or GameClock.elapsed_days != day:
				return "A refused malformed job changed the state or spent time (%s)." % [bad]
		return ""
	)


func test_a_hostile_well_state_is_refused_even_by_a_guest() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _bolted(farm, walkers, 25.0)
		if why != "":
			return why
		var good: Dictionary = farm.well_state.duplicate(true)
		# A far pad comes with its own matching `site`, so only the bound on the cell can refuse it.
		var far_east: Vector2 = WellRig.site_of(Vector2i(1000000, 0))
		var far_north: Vector2 = WellRig.site_of(Vector2i(0, -513))
		var hostile: Array[Dictionary] = [{ "trim": 1e300 }, { "trim": 2.0 * WellRig.num("OFFSET_MAX") + 6.0 },
			{ "cell0": [1000000, 0], "site": [far_east.x, far_east.y] }, { "cell0": [0, -513], "site": [far_north.x, far_north.y] },
			{ "dial": NAN }, { "hours": INF }, { "ref": NAN }, { "trim": INF }]
		for change: Dictionary in hostile:
			if WellRig.problem(good.merged(change, true)) == "":
				return "problem() accepted %s." % [change]
		if WellRig.problem(good.merged({ "trim": 2.0 * WellRig.num("OFFSET_MAX") + 4.0 }, true)) != "":
			return "A trim within twice the largest offset is fine."
		var saved: Dictionary = farm.farm_to_dict()
		saved.claim_state = ClaimCase.clean()
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		FarmCommands.guest = true
		var refused: Array[String] = []
		for change: Dictionary in hostile:
			var bad: Dictionary = bytes_to_var(var_to_bytes(saved.duplicate(true)))
			bad.well_state = good.merged(change, true)
			refused.append(guest.farm_from_dict(bad))
		FarmCommands.guest = false
		var kept: bool = guest.well_state.is_empty()
		guest.free()
		if refused.has("") or not kept:
			return "A guest took a hostile well_state: %s (kept empty: %s)." % [refused, kept]
		return ""
	)


func test_reset_then_push_late_in_the_day() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _bolted(farm, walkers, 25.0)
		if why != "":
			return why
		_turn_to(farm, _valve_near(farm, 120.0))
		var valve: int = int(farm.well_state.valve)
		if not farm.well_push(valve, 0, 0, false, HOST).ok:
			return "The first push should work."
		GameClock.morning_waits = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 5.5)
		var late: float = GameClock.elapsed_days
		var snapshot: Dictionary = farm.well_state.duplicate(true)
		var answer: Dictionary = farm.well_reset(-1, -1, -1, HOST)
		if answer.ok or answer.line != GameState.NO_TIME_TONIGHT:
			return "Late, with the morning waiting, a reset is refused: %s" % [answer.line]
		if farm.well_state != snapshot or GameClock.elapsed_days != late:
			return "A late refusal spends nothing."
		GameClock.morning_waits = false
		if not farm.well_reset(-1, -1, -1, HOST).ok or farm.well_state.depth != 0:
			return "With nobody waiting, a late reset works."
		_turn_to(farm, _valve_near(farm, 120.0))
		GameClock.elapsed_days = late
		GameClock.morning_waits = true
		var before_push: Dictionary = farm.well_state.duplicate(true)
		answer = farm.well_push(-1, -1, -1, false, HOST)
		if answer.ok or answer.line != GameState.NO_TIME_TONIGHT or farm.well_state != before_push:
			return "Late, the morning waiting, a push is refused and changes nothing: %s" % [answer.line]
		GameClock.morning_waits = false
		if not farm.well_push(-1, -1, -1, false, HOST).ok or farm.well_state.depth != 1:
			return "With nobody waiting, a late push works after the reset."
		return ""
	)


# --- The salt (slice 398) ------------------------------------------------------

func test_setting_up_the_rig_salts_the_offset() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var seen: Dictionary = {}
		var start: float = GameClock.elapsed_days
		for i: int in 8:
			GameClock.elapsed_days = start
			farm.well_state = WellRig.clean()
			farm.well_secret = {}
			var why: String = _up(farm, walkers)
			if why != "":
				return why
			if WellRig.secret_problem(farm.well_secret) != "":
				return "Set-up drew a bad offset."
			seen[farm.well_secret.offset] = true
		# Offsets are tenths, so two farms can match; the seed alone would give one value.
		if seen.size() < 4:
			return "Farms with one seed should not share one offset."
		return ""
	)


func test_saved_and_older_rigs_keep_their_offset() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		for old: bool in [false, true]:
			farm.well_state = WellRig.clean()
			farm.well_secret = WellRig.draw_secret(SEED) if old else {}
			var why: String = _up(farm, walkers)
			if why != "":
				return why
			if old and farm.well_secret != WellRig.draw_secret(SEED):
				return "Set-up should not redraw a saved offset."
			var kept: Dictionary = farm.well_secret.duplicate()
			var dial: float = farm.well_state.dial
			farm.claim_state = ClaimCase.clean()  # the faked stake has no lines behind it
			why = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
			WellRig._redial(farm)
			if why != "" or farm.well_secret != kept or farm.well_state.dial != dial:
				return "A rig mid-quest should load with the same offset: " + why
		farm.well_secret = {}
		if WellRig.ensure_secret(farm) != WellRig.draw_secret(SEED):
			return "A standing rig with a lost offset should not get a new answer."
		return ""
	)


func test_a_guest_is_sent_nothing_of_the_offset() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _up(farm, walkers)
		if why != "":
			return why
		farm.claim_state = ClaimCase.clean()  # the faked stake has no lines behind it
		var first: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync").data.farm
		farm.well_secret = { "offset": -farm.well_secret.offset }
		var second: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync").data.farm
		if first.has("well_secret") or var_to_bytes(first) != var_to_bytes(second):
			return "What a guest gets should not depend on the offset."
		return ""
	)
