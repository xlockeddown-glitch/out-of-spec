extends "res://tests/coop_net.gd"
## The Maybe (slice 376).

const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const OTHER: String = "player_2"
const AIR: String = "air_mail"
const NOSE: String = "second_nose"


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
	farm.set_world_seed(376)
	farm.reset_credibility()
	var walkers: WalkersScript = WalkersScript.new()
	walkers.farm = farm
	walkers.session = CoopSession
	farm.walkers_node = walkers
	var commands: CommandsScript = CommandsScript.new()
	commands.state = farm
	commands.walkers = walkers
	walkers.area_moved(MaybeCase.AREA, Vector3.ZERO, 0.0, 0.0)
	var result: Variant = body.call(farm, commands)
	commands.free()
	walkers.free()
	farm.free()
	GameClock.elapsed_days = elapsed
	GameClock.morning_waits = waits
	FarmCommands.guest = guest
	SaveGame.farm_open = was_open
	return result if result is String else "The test stopped early."


func test_episodes_and_cards() -> String:
	if MaybeCase.episodes().size() != 2 or DataManager.get_number(&"maybe_cases", "wrong_hours", 0.0) != 1.0:
		return "Expected both episodes and one hour per wrong card."
	for story: Dictionary in MaybeCase.episodes():
		var tests: Array[String] = []
		var ids: Array[String] = []
		for test: Dictionary in story.tests:
			if test.id in tests:
				return "Duplicate test."
			tests.append(test.id)
		if story.retest.test not in tests or story.needs.witnesses != story.witnesses.size():
			return "Bad retest or witness count."
		for id: String in story.needs.get("tests", []):
			if id not in tests:
				return "Unknown required test."
		for id: String in story.needs.get("day_parts", {}):
			if id not in tests or story.needs.day_parts[id] != 2:
				return "Bad day part requirement."
		for deck: String in ["causes", "fixes"]:
			var right: int = 0
			for card: Dictionary in story[deck]:
				if card.id in ids or (card.has("points_to") and card.points_to not in tests):
					return "Duplicate card or bad lead."
				ids.append(card.id)
				if card.get("right", false):
					right += 1
				elif card.get("wrong", "").strip_edges() == "":
					return "No clue on " + card.id
			if story[deck].size() != 3 or right != 1:
				return "Expected three cards and one right answer."
	return ""


func test_day_parts_and_repeatability() -> String:
	for pair: Array in [[0.0, "evening"], [5.0, "evening"], [5.99, "evening"], [6.0, "morning"], [10.99, "morning"],
			[11.0, "midday"], [15.99, "midday"], [16.0, "evening"], [23.99, "evening"]]:
		if MaybeCase.day_part(pair[0]) != pair[1]:
			return "Wrong part at %s." % pair[0]
	if MaybeCase.next_part(23.0) != "morning" or MaybeCase.hours_to_next_part(23.0) != 7.0:
		return "The next morning starts at six."
	for story: Dictionary in MaybeCase.episodes():
		for test: Dictionary in story.tests:
			for part: String in MaybeCase.PARTS:
				var base: float = test.reads[part] if test.reads is Dictionary else test.reads
				var step: float = story.kinds.resolution
				var varied: bool = false
				for i: int in 12:
					var reads := MaybeCase.values(story, test, part, i)
					if reads != MaybeCase.values(story, test, part, i) or reads.size() != test.get("repeats", 1):
						return "Bad repeat count or seed."
					for sample: float in reads:
						if not is_equal_approx(sample, snappedf(sample, step)) or absf(sample - base) > step + 0.000001:
							return "Reading beyond one step or off the scale."
						varied = varied or not is_equal_approx(sample, base)
				if varied != test.has("repeats"):
					return "Only repeats should wobble."
	return ""


func _evidence(farm: GameStateScript, id: String) -> String:
	var why := farm.maybe_open(id)
	if why != "":
		return why
	var story := MaybeCase.episode(id)
	for witness: Dictionary in story.witnesses:
		if farm.maybe_hear(witness.id) != "":
			return "Couldn't ask " + witness.id
	if id == AIR:
		if farm.maybe_read("empty_scale") != "" or farm.maybe_tea() != "" or farm.maybe_read("empty_scale") != "":
			return "Couldn't weigh nothing twice."
	else:
		if farm.maybe_read("from_left") != "" or farm.maybe_name_cause("backlash") != story.needs.hint:
			return "The other direction should still be needed."
		if farm.maybe_read("from_right") != "":
			return "Couldn't measure the two dots."
	return MaybeCase.needs_problem(farm.maybe_state)


func test_both_episodes_and_the_faults() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		var state := farm.maybe_state
		if farm.maybe_open(NOSE) == "" or MaybeCase.unlocked(state) != AIR:
			return "Second Nose was open too soon."
		if farm.maybe_open(AIR) != "" or farm.maybe_open(AIR) == "" or farm.maybe_name_cause("zero_drift") == "":
			return "The open case or the witnesses didn't matter."
		if farm.maybe_hear("lin") != "" or farm.maybe_hear("lin") != "" or farm.maybe_hear("bram") != "" or state.case.heard != ["lin", "bram"]:
			return "Witnesses should work in either order and only count once."
		var start: float = GameClock.elapsed_days
		var rows: Array = state.case.readings
		if farm.maybe_read("empty_scale") != "" or farm.maybe_read("empty_scale") != "" or GameClock.elapsed_days != start:
			return "Taking a reading should cost no time."
		if rows[0].with != "" or not rows[0].compared or rows[0].by != HOST or rows[0].day != 7:
			return "Tibby should help a lone reader."
		if farm.maybe_name_cause("zero_drift") != MaybeCase.episode(AIR).needs.hint:
			return "Two morning readings counted as different times."
		if farm.maybe_tea() != "" or not is_equal_approx(GameClock.get_hour(), 11.0) or farm.maybe_read("empty_scale") != "":
			return "Tea didn't reach midday."
		if rows[0].values != [0.0] or rows[2].part != "midday" or not is_equal_approx(rows[2].values[0], 0.3):
			return "The empty pan didn't drift."
		if farm.maybe_name_cause("zero_drift") != "" or farm.maybe_read("known_weight") != "" or not is_equal_approx(rows.back().values[0], 5.3):
			return "Naming the fault shouldn't fix it."
		if farm.maybe_fix("re_zero") != "" or farm.maybe_read("same_again") != "" or rows.back().values != [5.0, 5.0, 5.0]:
			return "The repaired scale should read true even on repeats."
		if farm.maybe_read("empty_scale") != "" or state.sign != "yes" or state.open != "" or state.case != {} or state.solved != [AIR]:
			return "The retest didn't close Air Mail."
		var xp: int = farm.skill_xp("calibration")
		if xp != DataManager.get_record(&"skills", &"calibrate_player", "xp_sources").xp or farm.maybe_open(AIR) == "" or MaybeCase.unlocked(state) != NOSE:
			return "Missing XP or wrong unlock."
		var why := _evidence(farm, NOSE)
		if why != "" or state.sign != "maybe":
			return "Couldn't start Second Nose. " + why
		rows = state.case.readings
		if not is_equal_approx(rows[0].values[0], 248.8) or not is_equal_approx(rows[1].values[0], 251.2):
			return "The arm should miss on opposite sides."
		if farm.maybe_name_cause("backlash") != "" or farm.maybe_fix("one_side") != "" or farm.maybe_read("from_right") != "":
			return "Couldn't fix the arm."
		var kit := MaybeCase.kit(state)
		if state.solved != [AIR, NOSE] or state.sign != "yes" or MaybeCase.unlocked(state) != "" or farm.skill_xp("calibration") != 2 * xp:
			return "Wrong finish or payment."
		if kit.size() != 2 or kit[0].id != "zero_check" or kit[1].id != "both_ways":
			return "Missing kit."
		return MaybeCase.problem(state)
	)


func test_tibbys_mood_never_changes_the_case() -> String:
	var notebooks: Array[Dictionary] = []
	for mood: String in NpcMoods.definition("tibby").moods:
		var problem := _with_farm(func(farm: GameStateScript, commands: CommandsScript) -> String:
			farm.npc_moods["tibby"] = {"mood": mood, "strength": 0 if mood == "steady" else 100, "reason": "Test", "fired": {}}
			if farm.npc_price_scale("tibby") != 1.0 or farm.npc_reach_problem("tibby", OTHER) != MaybeCase.WALK_IN:
				return "Unexpected price or reach."
			if commands.execute(OTHER, &"talk_to_npc", ["tibby"]) != MaybeCase.WALK_IN or farm.talked_today("tibby", OTHER):
				return "Talked to Tibby from outside."
			commands.walkers.enter_area(OTHER, MaybeCase.AREA)
			if farm.talk_to_npc("tibby", OTHER) != "" or farm.maybe_hold_bench(true, OTHER) != "":
				return "Couldn't talk or help inside."
			if farm.maybe_open(AIR) != "" or farm.maybe_hear("lin") != "" or farm.maybe_hear("bram") != "":
				return "Couldn't start the case."
			if farm.maybe_read("empty_scale") != "" or farm.maybe_tea() != "" or farm.maybe_read("empty_scale") != "":
				return "Couldn't take readings."
			if farm.maybe_compare(0) != "" or farm.maybe_compare(1) != "" or farm.maybe_name_cause("zero_drift") != "" or farm.maybe_fix("re_zero") != "":
				return "Couldn't compare or fix."
			notebooks.append(farm.maybe_state.duplicate(true))
			if notebooks.back() != notebooks.front() or farm.npc_mood("tibby").mood != mood:
				return "The readings or the starting mood changed."
			if farm.maybe_read("empty_scale") != "" or farm.maybe_state.sign != "yes" or farm.npc_mood("tibby").mood != "upbeat":
				return "The retest should close the case and cheer Tibby up."
			return ""
		)
		if problem != "":
			return mood + ": " + problem
	return ""


func test_every_wrong_card_then_solve() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		var friendship: int = -1
		for story: Dictionary in MaybeCase.episodes():
			var why := _evidence(farm, story.id)
			if why != "":
				return why
			var clues: Array[String] = []
			for deck: String in ["causes", "fixes"]:
				var choose: Callable = farm.maybe_name_cause if deck == "causes" else farm.maybe_fix
				var right: String = ""
				for card: Dictionary in story[deck]:
					if card.get("right", false):
						right = card.id
						continue
					var start: float = GameClock.elapsed_days
					if choose.call(card.id) != "" or not is_equal_approx((GameClock.elapsed_days - start) * 24.0, 1.0):
						return "Wrong cost for " + card.id
					clues.append(card.id)
					var state := farm.maybe_state
					if state.sign != "oops" or state.open != story.id or state.case.clues != clues or card.id not in state.case[deck + "_out"]:
						return "Missing clue for " + card.id
					if farm.npc_mood("tibby").mood != "frazzled":
						return "Tibby missed the wrong card " + card.id
					var before := state.duplicate(true)
					start = GameClock.elapsed_days
					if choose.call(card.id) == "" or state != before or start != GameClock.elapsed_days or MaybeCase.problem(state) != "":
						return "Bad repeat or invalid save for " + card.id
				if choose.call(right) != "":
					return "Ran out of chances."
			if farm.maybe_state.sign != "maybe" or farm.maybe_read(story.retest.test) != "" or farm.maybe_state.sign != "yes":
				return "The retest should still work."
			if farm.npc_mood("tibby").mood != "upbeat":
				return "Tibby missed the retest."
			var bond := NpcMoods.bond(farm, "tibby", HOST)
			if friendship >= 0 and bond.friendship != friendship:
				return "The same retest trigger gave friendship twice in a day."
			friendship = bond.friendship
		return ""
	)


func test_tea_and_no_time_tonight() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		var why := _evidence(farm, AIR)
		if why != "":
			return why
		if farm.maybe_tea() != "" or not is_equal_approx(GameClock.get_hour(), 16.0):
			return "Tea didn't reach evening."
		var start: float = GameClock.elapsed_days
		if farm.maybe_tea() == "" or GameClock.elapsed_days != start:
			return "Tea skipped the night."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 5.5)
		GameClock.morning_waits = true
		start = GameClock.elapsed_days
		var before := farm.maybe_state.duplicate(true)
		if farm.maybe_tea() != GameState.NO_TIME_TONIGHT or farm.maybe_name_cause("sticky_pan") != GameState.NO_TIME_TONIGHT:
			return "Tea or a wrong cause ran past morning."
		if start != GameClock.elapsed_days or before != farm.maybe_state or farm.maybe_name_cause("zero_drift") != "":
			return "Refused cause changed something or blocked the right card."
		before = farm.maybe_state.duplicate(true)
		if farm.maybe_fix("ceiling_net") != GameState.NO_TIME_TONIGHT or start != GameClock.elapsed_days or before != farm.maybe_state:
			return "Refused fix changed something."
		return ""
	)


func test_every_command_needs_the_shed_and_the_host() -> String:
	return _with_farm(func(farm: GameStateScript, commands: CommandsScript) -> String:
		var actions := { &"maybe_open": [AIR], &"maybe_hear": ["lin"], &"maybe_hold_bench": [true],
			&"maybe_read": ["empty_scale"], &"maybe_compare": [0], &"maybe_name_cause": ["zero_drift"],
			&"maybe_fix": ["re_zero"], &"maybe_tea": [] }
		for action: StringName in actions:
			if action not in CoopWalkers.ON_FOOT or commands.execute(OTHER, action, actions[action]) != MaybeCase.WALK_IN:
				return "Missing action or wrong reach for " + str(action)
			if commands.problem(action, actions[action] + [HOST]) == "":
				return "Accepted a forged sender."
		farm.robots["TR-1"] = {}
		commands.walkers.enter_area("TR-1", MaybeCase.AREA)
		if farm.maybe_open(AIR, "TR-1") != MaybeCase.WALK_IN:
			return "A robot opened a case."
		FarmCommands.guest = true
		for action: StringName in actions:
			if farm.callv(action, actions[action]) == "":
				return "Guest ran " + str(action)
		return ""
	)


func test_two_ends_compare_and_share_xp() -> String:
	return _with_farm(func(farm: GameStateScript, commands: CommandsScript) -> String:
		commands.walkers.enter_area(OTHER, MaybeCase.AREA)
		if commands.execute(OTHER, &"maybe_open", [AIR]) != "" or farm.maybe_hear("bram") != "" or farm.maybe_hear("lin") != "":
			return "Couldn't open the shared case."
		if farm.maybe_hold_bench(true) != "" or not farm.maybe_hold_bench(true, OTHER).contains(HOST) or farm.maybe_hold_bench(false, OTHER) == "":
			return "The bench should belong to one holder."
		if farm.maybe_read("empty_scale") != "You're holding the bench end. Let go first.":
			return "The holder could read."
		if commands.execute(OTHER, &"maybe_read", ["empty_scale"]) != "" or farm.maybe_tea() != "" or farm.maybe_read("empty_scale", OTHER) != "":
			return "The second player couldn't read."
		for row: Dictionary in farm.maybe_state.case.readings:
			if row.by != OTHER or row.with != HOST or row.compared:
				return "Wrong sender, bench end or comparison."
		if farm.maybe_compare(-1) == "" or farm.maybe_compare(2) == "" or farm.maybe_compare(0) != "" or farm.maybe_name_cause("zero_drift") == "":
			return "A missing comparison counted."
		if farm.maybe_compare(1, OTHER) != "" or farm.maybe_name_cause("zero_drift") != "" or farm.maybe_fix("re_zero") != "":
			return "Either player should be able to compare."
		if farm.maybe_read("empty_scale", OTHER) != "" or farm.skill_xp("calibration", HOST) <= 0 or farm.skill_xp("calibration", HOST) != farm.skill_xp("calibration", OTHER):
			return "The retest didn't pay both players."
		return ""
	)


func test_guest_requests_use_the_senders_id() -> String:
	return _with_farm(func(farm: GameStateScript, commands: CommandsScript) -> String:
		commands.walkers.enter_area(OTHER, MaybeCase.AREA)
		var guest: Node = CommandsScript.new()
		guest.guest = true
		guest.remote = func(action: StringName, args: Array) -> Variant:
			return commands.execute(OTHER, action, args)
		var opened: String = guest.request(&"maybe_open", [AIR])
		var read: String = guest.request(&"maybe_read", ["empty_scale"])
		guest.free()
		if opened != "" or read != "" or farm.maybe_state.case.readings[0].by != OTHER:
			return "The host must use the sender for the reading."
		return ""
	)


func test_leaving_releases_the_bench() -> String:
	return _with_farm(func(farm: GameStateScript, commands: CommandsScript) -> String:
		farm.maybe_open(AIR)
		for exit_kind: String in ["walk", "change", "disconnect"]:
			commands.walkers.enter_area(OTHER, MaybeCase.AREA)
			if commands.execute(OTHER, &"maybe_hold_bench", [true]) != "" or farm.maybe_holder != OTHER:
				return "Couldn't hold the bench."
			match exit_kind:
				"walk": commands.walkers.leave_area(OTHER)
				"change": commands.walkers.enter_area(OTHER, "elsewhere")
				"disconnect": commands.walkers._on_player_left(OTHER)
			if farm.maybe_holder != "" or farm.maybe_read("empty_scale") != "" or farm.maybe_state.case.readings.back().with != "":
				return "Tibby didn't take over after " + exit_kind
		return ""
	)


func test_trimming_keeps_each_part_and_its_last_comparison() -> String:
	return _with_farm(func(farm: GameStateScript, commands: CommandsScript) -> String:
		var why := _evidence(farm, AIR)
		if why != "":
			return why
		commands.walkers.enter_area(OTHER, MaybeCase.AREA)
		farm.maybe_hold_bench(true, OTHER)
		var rows: Array = farm.maybe_state.case.readings
		for i: int in 50:
			if farm.maybe_read("empty_scale" if i < 35 else "same_again") != "":
				return "Could not repeat a test."
			if rows.size() > 24 or MaybeCase.needs_problem(farm.maybe_state) != "":
				return "An old comparison was lost."
		if rows.size() != 24 or rows[0].part != "morning" or rows[1].part != "midday":
			return "Bad trim or lost the only morning reading."
		var counts := {}
		for row: Dictionary in rows:
			counts[row.test] = counts.get(row.test, 0) + 1
		if counts != { "empty_scale": 12, "same_again": 12 }:
			return "Didn't trim the most frequent test."
		return farm.maybe_name_cause("zero_drift")
	)


func test_save_at_each_stage_and_old_save() -> String:
	return _with_farm(func(farm: GameStateScript, commands: CommandsScript) -> String:
		var why := _evidence(farm, AIR)
		if why != "":
			return why
		commands.walkers.enter_area(OTHER, MaybeCase.AREA)
		for stage: String in ["look", "fix", "retest"]:
			match stage:
				"look": farm.maybe_name_cause("sticky_pan")
				"fix": farm.maybe_name_cause("zero_drift")
				"retest": farm.maybe_fix("re_zero")
			farm.maybe_hold_bench(true, OTHER)
			farm.maybe_read("same_again")
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			if saved.has("maybe_holder") or saved.maybe_state.case.stage != stage or farm.maybe_holder != OTHER:
				return "Bad save at " + stage
			var expected := farm.maybe_state.duplicate(true)
			farm.maybe_state = MaybeCase.clean()
			why = farm.farm_from_dict(saved)
			if why != "" or farm.maybe_state != expected or farm.maybe_holder != "":
				return "Bad reload at %s. %s" % [stage, why]
			farm.maybe_state = MaybeCase.clean()
			farm.put_farm(saved)
			if farm.maybe_state != expected:
				return "Lost a late joiner's case."
		var old := farm.farm_to_dict()
		old.erase("maybe_state")
		if farm.farm_from_dict(old) != "" or farm.maybe_state != MaybeCase.clean():
			return "An old save should start clean."
		return ""
	)


func test_holder_and_notebook_sync_to_a_guest() -> String:
	return _with_farm(func(farm: GameStateScript, commands: CommandsScript) -> String:
		commands.walkers.enter_area(OTHER, MaybeCase.AREA)
		farm.maybe_open(AIR)
		farm.maybe_hold_bench(true, OTHER)
		farm.maybe_read("empty_scale")
		var joined := FarmSync.capture(farm)
		commands.walkers.leave_area(OTHER)
		var left := FarmSync.capture(farm)
		farm.maybe_compare(0)
		var compared := FarmSync.capture(farm)
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		FarmCommands.guest = true
		var why := FarmSync.join(joined, guest)
		if why == "" and (guest.maybe_holder != OTHER or guest.maybe_state.case.readings[0].compared):
			why = "A new guest missed the holder or the unconfirmed row."
		var changes: Array = []
		guest.maybe_changed.connect(func() -> void: changes.append(guest.maybe_holder))
		for packet: PackedByteArray in [left, compared, compared]:
			if why == "":
				why = FarmSync.update(packet, guest)
		if why == "" and (changes != ["", ""] or guest.maybe_state != farm.maybe_state):
			why = "The holder and comparison must each show once."
		guest.free()
		return why
	)


func test_junk_saves_are_refused() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		var why := _evidence(farm, AIR)
		if why != "":
			return why
		var saved := farm.farm_to_dict()
		var good: Dictionary = saved.maybe_state
		var cases: Array = [null, [], {}, { "open": NOSE, "solved": [], "case": good.case, "sign": "maybe" }]
		for change: Dictionary in [{ "junk": true }, { "solved": [AIR] }, { "solved": [NOSE] },
				{ "open": "missing" }, { "sign": "yes" }, { "solved": [AIR, AIR] }, { "case": [] }]:
			cases.append(good.merged(change, true))
		for change: Dictionary in [{ "junk": true }, { "heard": ["lin", "lin"] }, { "heard": ["vance"] },
				{ "stage": "fix" }, { "stage": "retest", "cause": "zero_drift" }, { "stage": "gone" },
				{ "cause": "zero_drift" }, { "fix": "re_zero" }, { "stage": "fix", "cause": "sticky_pan" },
				{ "clues": ["sticky_pan"] }, { "causes_out": ["zero_drift"] }, { "readings": ["bad"] }]:
			cases.append(good.merged({ "case": good.case.merged(change, true) }, true))
		for change: Dictionary in [{ "junk": true }, { "values": [INF] }, { "values": [] }, { "values": ["0"] },
				{ "values": [0.01] }, { "by": GameState.MANAGER_ID }, { "with": " " },
				{ "test": "from_left" }, { "reference": 5.0 }, { "day": 1.5 }, { "part": "noon" },
				{ "by": "" }, { "with": HOST }, { "compared": false }, { "compared": 1 }]:
			var bad := good.duplicate(true)
			bad.case.readings[0].merge(change, true)
			cases.append(bad)
		for bad: Variant in cases:
			saved.maybe_state = bad
			if MaybeCase.problem(bad) == "" or farm.farm_dict_problem(saved) == "":
				return "Accepted bad save %s." % [bad]
		return ""
	)


## Before 06:00 it is still last night's game day, so a reading then is an evening one (review, slice 376).
func test_a_pre_dawn_reading_is_an_evening_reading() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		var story := MaybeCase.episode(AIR)
		if farm.maybe_open(AIR) != "":
			return "Couldn't open Air Mail."
		for witness: Dictionary in story.witnesses:
			farm.maybe_hear(witness.id)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 5.5)
		if farm.maybe_read("empty_scale") != "":
			return "Couldn't weigh nothing before dawn."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 16.5)
		if farm.maybe_read("empty_scale") != "":
			return "Couldn't weigh nothing in the evening."
		var rows: Array = farm.maybe_state.case.readings
		if rows[0].part != "evening" or rows[0].values != rows[1].values:
			return "A 05:30 reading should match the evening one: %s." % [rows]
		if MaybeCase.needs_problem(farm.maybe_state) != story.needs.hint:
			return "Two evening readings must not unlock the cause cards."
		return ""
	)
