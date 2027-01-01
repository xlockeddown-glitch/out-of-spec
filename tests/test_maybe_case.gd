extends "res://tests/coop_net.gd"
## The Maybe (slice 376).

const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const OTHER: String = "player_2"
const AIR: String = "air_mail"
const NOSE: String = "second_nose"
const HEAT: String = "hiccuping_heater"
const CANNON: String = "seed_cannon"
const DOOR: String = "the_noon_door"
const DUEL: String = "the_great_turnip_duel"
const AGREE: String = "everyone_agrees"
const ALL: Array[String] = [AIR, NOSE, HEAT, CANNON, DOOR, DUEL, AGREE]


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
	if MaybeCase.episodes().size() != 7 or DataManager.get_number(&"maybe_cases", "wrong_hours", 0.0) != 1.0:
		return "Expected seven episodes and one hour per wrong card."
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
				var step: float = MaybeCase.kinds_of(story, test).resolution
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
	if story.needs.has("day_parts"):
		# Every day-part test once now, then again after tea (slice 378: the door needs two).
		for test: String in story.needs.day_parts:
			if farm.maybe_read(test) != "":
				return "Couldn't read %s in the %s." % [test, MaybeCase.day_part(GameClock.get_hour())]
		if farm.maybe_tea() != "":
			return "Couldn't wait for the next part of the day."
		for test: String in story.needs.day_parts:
			if farm.maybe_read(test) != "":
				return "Couldn't read %s in the %s." % [test, MaybeCase.day_part(GameClock.get_hour())]
	elif id == NOSE:
		if farm.maybe_read("from_left") != "" or farm.maybe_name_cause("backlash") != story.needs.hint:
			return "The other direction should still be needed."
		if farm.maybe_read("from_right") != "":
			return "Couldn't measure the two dots."
	else:
		# Slice 377: every later episode needs its listed tests compared.
		for test: String in story.needs.tests:
			if farm.maybe_read(test) != "":
				return "Couldn't read " + test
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
		if state.solved != [AIR, NOSE] or state.sign != "yes" or MaybeCase.unlocked(state) != "hiccuping_heater" or farm.skill_xp("calibration") != 2 * xp:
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
			# Four wrong cards an episode: start each one at 08:00 the same day (slice 377).
			GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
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
			&"maybe_fix": ["re_zero"], &"maybe_tea": [], &"maybe_sign_out": ["wall"] }
		for action: StringName in actions:
			if action not in CoopWalkers.ON_FOOT or commands.execute(OTHER, action, actions[action]) != MaybeCase.WALK_IN:
				return "Missing action or wrong reach for " + str(action)
			# A String more on a LatePress action is the key of its page. It names nobody.
			var more: Array = [HOST, HOST] if LatePress.TAKES.has(action) else [HOST]
			if commands.problem(action, actions[action] + more) == "":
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
		guest.state = farm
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


# --- Slice 377: the heater, the seed cannon and the Wall of Sorry --------------

func _right(story: Dictionary, deck: String) -> String:
	for card: Dictionary in story[deck]:
		if card.get("right", false):
			return card.id
	return ""


func _solve(farm: GameStateScript, id: String) -> String:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	var why := _evidence(farm, id)
	var story := MaybeCase.episode(id)
	if why == "":
		why = farm.maybe_name_cause(_right(story, "causes"))
	if why == "":
		why = farm.maybe_fix(_right(story, "fixes"))
	if why == "":
		why = farm.maybe_read(story.retest.test)
	return why


## Solved up to (not including) `id`, the way an older save would hold it.
func _solved_before(id: String) -> Dictionary:
	var state := MaybeCase.clean()
	for story: Dictionary in MaybeCase.episodes():
		if story.id == id:
			break
		state.solved.append(story.id)
	state.sign = "yes" if not state.solved.is_empty() else "maybe"
	return state


func test_data_for_every_episode() -> String:
	var after: String = ""
	var machines: Array[String] = []
	var stories := MaybeCase.episodes()
	for i: int in stories.size():
		var story: Dictionary = stories[i]
		if story.after != after or story.number != i + 1 or story.machine in machines:
			return "Episodes must chain in list order with their own machine: " + story.id
		after = story.id
		machines.append(story.machine)
		for key: String in ["mistake", "lesson"]:
			if not story.get("sorry", {}).get(key, "") is String or story.sorry[key].strip_edges() == "":
				return "Missing sorry %s on %s." % [key, story.id]
		for key: String in ["id", "name", "about"]:
			if str(story.kit.get(key, "")).strip_edges() == "":
				return "Missing kit %s on %s." % [key, story.id]
		if str(story.needs.get("hint", "")).strip_edges() == "" or str(story.get("phone", "")) == "" or not MaybeCase.is_invitation(story.phone):
			return "Missing hint or phone line on " + story.id
		var parts: Dictionary = story.needs.get("day_parts", {})
		# A lone day-part test keeps the one-line summary, so only a pair needs short names.
		for id: String in story.needs.get("tests", []) + (parts.keys() if parts.size() > 1 else []):
			if str(MaybeCase._find(story.tests, id).get("short", "")) == "":
				return "A needed test has no short name: " + id
		# Every wrong card, cause or fix, points at a test to try next (slice 378).
		for card: Dictionary in story.causes + story.fixes:
			if not card.get("right", false) and MaybeCase._find(story.tests, card.get("points_to", "")).is_empty():
				return "Wrong card without a real test to point at: " + card.id
		# A test's own kinds only change known keys, and keep a positive resolution.
		if MaybeCase.kinds_problem(story) != "":
			return "%s: %s" % [story.id, MaybeCase.kinds_problem(story)]
		for test: Dictionary in story.tests:
			var extra: Variant = test.get("kinds", {})
			if not extra is Dictionary or not extra.keys().all(func(key: Variant) -> bool: return key in MaybeCase.KIND_KEYS) \
					or not MaybeCase.kinds_of(story, test).resolution > 0.0:
				return "Bad kinds on " + test.id
		if _right(story, "causes") == "" or _right(story, "fixes") == "" or MaybeCase._find(story.tests, story.retest.test).is_empty():
			return "No right path on " + story.id
	return ""


func test_heater_and_cannon_from_invitation_to_solved() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		var state := farm.maybe_state
		for id: String in [AIR, NOSE]:
			var why := _solve(farm, id)
			if why != "":
				return why
		var why := _invitation_to_solved(farm, [HEAT, CANNON])
		if why != "":
			return why
		var kit := MaybeCase.kit(state)
		if MaybeCase.unlocked(state) != DOOR or kit.size() != 4 or kit[2].id != "finer_look" or kit[3].id != "ten_shots":
			return "Wrong next case or kit after the cannon."
		return MaybeCase.problem(state)
	)


## Slice 378.
func test_door_and_duel_from_invitation_to_solved() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		var state := farm.maybe_state
		for id: String in [AIR, NOSE, HEAT, CANNON]:
			var why := _solve(farm, id)
			if why != "":
				return why
		var why := _invitation_to_solved(farm, [DOOR, DUEL])
		if why != "":
			return why
		var kit := MaybeCase.kit(state)
		if MaybeCase.unlocked(state) != AGREE or kit.size() != 6 or kit[2].id != "finer_look" or kit[3].id != "ten_shots" \
				or kit[4].id != "temperature_note" or kit[5].id != "wobble_check":
			return "Wrong finish or kit."
		if state.solved != [AIR, NOSE, HEAT, CANNON, DOOR, DUEL]:
			return "Wrong solved order: %s" % [state.solved]
		return MaybeCase.problem(state)
	)


## Two episodes in a row, each from its phone call to the retest (slices 377 and 378).
func _invitation_to_solved(farm: GameStateScript, ids: Array[String]) -> String:
	var state := farm.maybe_state
	var hour: float = DataManager.get_number(&"maybe_cases", "wrong_hours", 0.0)
	for id: String in ids:
		var story := MaybeCase.episode(id)
		if MaybeCase.unlocked(state) != id or farm.phone_log.count(story.phone) != 1 \
				or (ids.size() > 1 and farm.maybe_open(ids[1 - ids.find(id)]) == ""):
			return "Missing invitation or wrong unlock for " + id
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
		var why := _evidence(farm, id)
		if why != "" or MaybeCase.problem(state) != "":
			return "%s evidence: %s %s" % [id, why, MaybeCase.problem(state)]
		var rows: Array = state.case.readings
		if id == HEAT and (rows[0].values != [21.0] or rows[0].reference != 21.4 or rows[1].values != [22.0] or rows[1].reference != 21.6):
			return "The dial should only show whole degrees: %s" % [rows]
		if id == CANNON:
			if rows[0].values.size() != 10 or rows[0].values.min() == rows[0].values.max():
				return "Ten shots on one setting should scatter."
			for sample: float in rows[0].values:
				if sample not in [110.0, 120.0, 130.0]:
					return "A shot landed off the 10 cm grid or too far: %s" % sample
		if id == DUEL:
			# Ten rounds of each repeat test, on the scale's 0.05 kg grid, and the rounds must not be flat.
			var by_test: Dictionary = {}
			for row: Dictionary in rows:
				by_test[row.test] = row
			if not by_test.has("duel_rounds") or not by_test.has("check_weight"):
				return "The duel needs both repeat tests: %s" % [rows]
			for test_id: String in ["duel_rounds", "check_weight"]:
				var samples: Array = by_test[test_id].values
				if samples.size() != 10:
					return "%s should give ten rounds: %s" % [test_id, samples]
				for sample: float in samples:
					if absf(sample - snappedf(sample, 0.05)) > 0.000001 or absf(sample - snappedf(by_test[test_id].reference, 0.05)) > 0.0501:
						return "A %s round landed off the 0.05 kg grid or too far: %s" % [test_id, sample]
			if by_test.duel_rounds.values.min() == by_test.duel_rounds.values.max():
				return "The duel rounds should scatter."
		if id == DOOR:
			# Width and temperature, morning and midday, each on its own scale.
			var want: Array = [["door_width", "morning", 1199.5], ["door_temp", "morning", 12.0],
				["door_width", "midday", 1200.7], ["door_temp", "midday", 32.0]]
			for i: int in want.size():
				if rows.size() != 4 or [rows[i].test, rows[i].part] != want[i].slice(0, 2) or not is_equal_approx(rows[i].values[0], want[i][2]):
					return "The door should read narrow and cool, then wide and warm: %s" % [rows]
		# Each wrong cause costs the hour, then its lead reads centred on the truth.
		for card: Dictionary in story.causes:
			if card.get("right", false):
				continue
			var start: float = GameClock.elapsed_days
			if farm.maybe_name_cause(card.id) != "" or not is_equal_approx((GameClock.elapsed_days - start) * 24.0, hour):
				return "Wrong cost for " + card.id
			if card.id not in state.case.clues or state.sign != "oops" or farm.maybe_read(card.points_to) != "":
				return "No clue or lead for " + card.id
			var lead: Dictionary = rows.back()
			var middle: float = 0.0
			for sample: float in lead.values:
				middle += sample / lead.values.size()
			var step: float = MaybeCase.kinds_of(story, MaybeCase._find(story.tests, lead.test)).resolution
			# Slice 379: the choir reads 12.0 high in ice water, and says so.
			var truth: float = lead.reference + (12.0 if lead.test == "ice_check" else 0.0)
			if absf(middle - truth) > step + 0.000001:
				return "The lead for %s should be centred on the truth: %s" % [card.id, lead.values]
			if MaybeCase.problem(state) != "":
				return "Bad state after %s: %s" % [card.id, MaybeCase.problem(state)]
		for card: Dictionary in story.fixes:
			if not card.get("right", false) and farm.maybe_fix(card.id) != "That step isn't open.":
				return "A fix before the cause."
		if farm.maybe_name_cause(_right(story, "causes")) != "" or state.case.stage != "fix" or MaybeCase.problem(state) != "":
			return "Couldn't name the right cause."
		for card: Dictionary in story.fixes:
			if card.get("right", false):
				continue
			if farm.maybe_fix(card.id) != "" or card.id not in state.case.fixes_out or card.id not in state.case.clues:
				return "Wrong fix missed its clue: " + card.id
			if farm.maybe_read(card.points_to) != "" or rows.back().test != card.points_to or MaybeCase.problem(state) != "":
				return "Couldn't follow the lead for " + card.id
		if farm.maybe_fix(_right(story, "fixes")) != "" or state.case.stage != "retest" or state.sign != "maybe":
			return "Couldn't fix " + id
		# After the fix every other test reads true, except the door's thermometer: the shed is still warm (slice 402).
		var other: Dictionary = story.tests[0] if story.tests[1].id == story.retest.test else story.tests[1]
		if id == AGREE:
			other = MaybeCase._find(story.tests, "ice_check") # It read 12.0 before; two singers always agreed.
		var truth: float = other.reference if id != DOOR else other.reads[MaybeCase.day_part(GameClock.get_hour())]
		if farm.maybe_read(other.id) != "" or rows.back().values.min() != truth or rows.back().values.max() != truth:
			return "A repaired %s should read true." % id
		if MaybeCase.problem(state) != "":
			return "Retest save invalid: " + MaybeCase.problem(state)
		if farm.maybe_read(story.retest.test) != "" or state.solved.back() != id or state.sign != "yes" or state.open != "":
			return "The retest didn't close " + id
		if MaybeCase.problem(state) != "":
			return "Solved save invalid: " + MaybeCase.problem(state)
	return ""


func test_heater_and_cannon_save_and_join_at_each_stage() -> String:
	for id: String in [HEAT, CANNON, DOOR, DUEL, AGREE]:
		var problem := _with_farm(func(farm: GameStateScript, commands: CommandsScript) -> String:
			var story := MaybeCase.episode(id)
			farm.maybe_state = _solved_before(id)
			if MaybeCase.problem(farm.maybe_state) != "":
				return "An old save with %s solved was refused." % [farm.maybe_state.solved]
			var why := _evidence(farm, id)
			if why != "":
				return why
			commands.walkers.enter_area(OTHER, MaybeCase.AREA)
			var wrong: String = story.causes[1].id if not story.causes[1].get("right", false) else story.causes[0].id
			for stage: String in ["look", "fix", "retest"]:
				match stage:
					"look": farm.maybe_name_cause(wrong)
					"fix": farm.maybe_name_cause(_right(story, "causes"))
					"retest": farm.maybe_fix(_right(story, "fixes"))
				farm.maybe_hold_bench(true, OTHER)
				farm.maybe_read(story.tests[-1].id)
				var expected := farm.maybe_state.duplicate(true)
				if expected.case.stage != stage or MaybeCase.problem(expected) != "":
					return "Bad state at %s: %s" % [stage, MaybeCase.problem(expected)]
				# The real save file.
				var path: String = "user://test_maybe_%s_%s.save" % [id, Time.get_ticks_usec()]
				why = SaveGame._write_data({"farm": farm.farm_to_dict(), "clock": {"elapsed_days": GameClock.elapsed_days}}, path)
				var decoded: Dictionary = SaveGame.read_file(path) if why == "" else {"problem": why}
				DirAccess.remove_absolute(path)
				if decoded.has("problem"):
					return decoded.problem
				farm.maybe_state = MaybeCase.clean()
				why = farm.farm_from_dict(decoded.data.farm)
				if why != "" or farm.maybe_state != expected or farm.maybe_holder != "":
					return "Bad reload at %s. %s" % [stage, why]
				# A guest joining now gets the whole notebook.
				var guest: GameStateScript = GameStateScript.new()
				guest.build_registry()
				FarmCommands.guest = true
				why = FarmSync.join(FarmSync.capture(farm), guest)
				FarmCommands.guest = false
				var copy: Dictionary = guest.maybe_state.duplicate(true)
				guest.free()
				if why != "" or copy != expected:
					return "A joining guest lost the case at %s. %s" % [stage, why]
			if farm.maybe_read(story.retest.test) != "" or farm.maybe_state.solved.back() != id:
				return "Couldn't finish after reloading."
			return ""
		)
		if problem != "":
			return id + ": " + problem
	return ""


func test_heater_and_cannon_bad_saves() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		for good: Array in [[AIR], [AIR, NOSE]]:
			var state := MaybeCase.clean()
			state.solved.assign(good)
			state.sign = "yes"
			var saved := farm.farm_to_dict()
			saved.maybe_state = state
			if farm.farm_from_dict(saved) != "" or farm.maybe_state.solved != good:
				return "An old save with %s didn't load." % [good]
			if MaybeCase.unlocked(farm.maybe_state) != (NOSE if good.size() == 1 else HEAT):
				return "Wrong next case after %s." % [good]
		var heater := _solved_before(HEAT)
		heater.open = HEAT
		heater.sign = "maybe"
		heater.case = MaybeCase._new_case()
		var cases: Array = []
		for change: Dictionary in [{ "solved": [AIR] }, { "solved": [] }, { "open": CANNON }]:
			cases.append(heater.merged(change, true))
		for solved: Array in [[HEAT], [AIR, HEAT], [AIR, NOSE, CANNON], [AIR, NOSE, CANNON, HEAT], [AIR, HEAT, NOSE, CANNON],
				[AIR, NOSE, HEAT, HEAT], [NOSE, AIR, HEAT, CANNON]]:
			cases.append({ "open": "", "solved": solved, "sign": "yes", "case": {} })
		# Readings the machines can't give: the fine value on the whole-degree dial, nine shots, a far shot.
		var row := { "test": "fine_beside", "day": 7, "part": "morning", "values": [21.4], "reference": 21.4,
			"by": HOST, "with": "", "compared": true }
		var bad := heater.duplicate(true)
		bad.case.readings.append(row)
		cases.append(bad)
		var cannon := _solved_before(CANNON)
		cannon.open = CANNON
		cannon.sign = "maybe"
		cannon.case = MaybeCase._new_case()
		var shots: Array = []
		shots.resize(10)
		shots.fill(120.0)
		var good_row := { "test": "ten_shots", "day": 7, "part": "morning", "values": shots, "reference": 120.0,
			"by": HOST, "with": "", "compared": true }
		var ok := cannon.duplicate(true)
		ok.case.readings.append(good_row.duplicate(true))
		if MaybeCase.problem(ok) != "":
			return "Refused a good cannon row: " + MaybeCase.problem(ok)
		for values: Array in [shots.slice(1), shots.slice(0, 9) + [140.0], shots.slice(0, 9) + [125.0]]:
			bad = cannon.duplicate(true)
			bad.case.readings.append(good_row.merged({ "values": values }, true))
			cases.append(bad)
		for state: Variant in cases:
			if MaybeCase.problem(state) == "":
				return "Accepted bad save %s." % [state]
		return ""
	)


# --- Slice 378: the noon door and the turnip duel ------------------------------

func _door_state() -> Dictionary:
	var state := _solved_before(DOOR)
	state.open = DOOR
	state.sign = "maybe"
	state.case = MaybeCase._new_case()
	return state


func test_door_rows_keep_their_own_steps() -> String:
	var story := MaybeCase.episode(DOOR)
	var temp := MaybeCase._find(story.tests, "door_temp")
	var width := MaybeCase._find(story.tests, "door_width")
	if MaybeCase.kinds_of(story, temp).resolution != 0.5 or MaybeCase.kinds_of(story, width).resolution != 0.1 \
			or MaybeCase.kinds_of(story, temp).unit != "°C" or MaybeCase.kinds_of(story, width).unit != "mm":
		return "The thermometer should read on its own 0.5 °C steps."
	# Readings the door can give, then ones it can't: off the 0.5 °C or 0.1 mm grid, or not its reading.
	var good := [["door_temp", "midday", 32.0, 20.0], ["door_temp", "morning", 12.0, 20.0],
		["door_width", "morning", 1199.5, 1200.0], ["door_width", "midday", 1200.7, 1200.0]]
	var bad := [["door_temp", "midday", 32.2, 20.0], ["door_temp", "morning", 12.5, 20.0],
		["door_width", "morning", 1199.55, 1200.0], ["door_width", "midday", 1200.6, 1200.0]]
	for i: int in good.size() + bad.size():
		var pick: Array = good[i] if i < good.size() else bad[i - good.size()]
		var state := _door_state()
		state.case.readings.append({ "test": pick[0], "day": 7, "part": pick[1], "values": [pick[2]], "reference": pick[3],
			"by": HOST, "with": "", "compared": true })
		if (MaybeCase.problem(state) == "") != (i < good.size()):
			return "Wrong verdict on %s: %s" % [pick, MaybeCase.problem(state)]
	# The evening part, the duel's 0.05 kg grid, an uncompared row, and a retest.
	var door_cases: Array = [
		[_one_row("door_width", "evening", 1199.9, 1200.0), true],
		[_one_row("door_temp", "evening", 18.0, 20.0), true],
		[_one_row("door_temp", "evening", 18.2, 20.0), false],
		[_one_row("door_width", "midday", 1200.7, 1200.0, OTHER, false), true],
	]
	for pick: Array in door_cases:
		var state := _door_state()
		state.case.readings.append(pick[0])
		if (MaybeCase.problem(state) == "") != pick[1]:
			return "Wrong verdict on the door row %s: %s" % [pick[0], MaybeCase.problem(state)]
	var duel_story := MaybeCase.episode(DUEL)
	var rounds: Array = []
	rounds.resize(10)
	for pick: Array in [[0.05, true], [-0.05, true], [0.0, true], [0.02, false], [2.01, false], [0.1, false]]:
		var state := _solved_before(DUEL)
		state.open = DUEL
		state.sign = "maybe"
		state.case = MaybeCase._new_case()
		rounds.fill(pick[0])
		state.case.readings.append(_one_row("duel_rounds", "morning", 0.0, 0.02).merged({ "values": rounds.duplicate() }, true))
		if (MaybeCase.problem(state) == "") != pick[1]:
			return "Wrong verdict on duel rounds of %s: %s" % [pick[0], MaybeCase.problem(state)]
	# A retest save: the door's other tests may read the reference, the retested one may not.
	for pick: Array in [["door_temp", 20.0, true], ["door_width", 1200.0, false]]:
		var state := _door_state()
		state.case.merge({ "stage": "retest", "cause": "door_grows", "fix": "cut_for_20" }, true)
		for witness: Dictionary in story.witnesses:
			state.case.heard.append(witness.id)
		for good_pick: Array in good:
			state.case.readings.append(_one_row(good_pick[0], good_pick[1], good_pick[2], good_pick[3]))
		state.case.readings.append(_one_row(pick[0], "evening", pick[1], pick[1]))
		if (MaybeCase.problem(state) == "") != pick[2]:
			return "Wrong verdict on a retest row %s: %s" % [pick, MaybeCase.problem(state)]
	# Broken unit data comes back as a reason, never a crash; the real episodes are clean.
	for episode: Dictionary in MaybeCase.episodes():
		if MaybeCase.kinds_problem(episode) != "":
			return "Real episode %s has unit trouble: %s" % [episode.id, MaybeCase.kinds_problem(episode)]
	var broken: Array = []
	var no_kinds := story.duplicate(true)
	no_kinds.erase("kinds")
	var no_tests := story.duplicate(true)
	no_tests.erase("tests")
	var odd_kinds := story.duplicate(true)
	odd_kinds.tests[0].kinds = "mm"
	var unknown := story.duplicate(true)
	unknown.tests[0].kinds = { "colour": "red" }
	var zero := story.duplicate(true)
	zero.kinds.resolution = 0
	var missing := story.duplicate(true)
	missing.kinds.erase("resolution")
	var negative := story.duplicate(true)
	negative.tests[1].kinds.resolution = -0.5
	var odd_test := story.duplicate(true)
	odd_test.tests[0] = "door_width"
	broken.append_array([no_kinds, no_tests, odd_kinds, unknown, zero, missing, negative, odd_test])
	for i: int in broken.size():
		if MaybeCase.kinds_problem(broken[i]) == "":
			return "Broken unit data %d was accepted: %s" % [i, broken[i].keys()]
	# Every key is checked, on the episode or on one test, and the reason names the test and the key (slice 402).
	for pick: Array in [["unit", ""], ["unit", "  "], ["unit", 5], ["unit", null], ["machine_label", ""], ["machine_label", ["Door"]],
			["bench_label", "\t"], ["bench_label", null], ["decimals", -1], ["decimals", 1.5], ["decimals", "1"], ["decimals", true],
			["decimals", null], ["decimals", MaybeCase.MAX_DECIMALS + 1], ["resolution", "0.1"], ["resolution", INF]]:
		for on_test: bool in [false, true]:
			var bad_story := story.duplicate(true)
			var kinds: Dictionary = bad_story.tests[1].kinds if on_test else bad_story.kinds
			kinds[pick[0]] = pick[1]
			if pick[1] == null and not on_test:
				kinds.erase(pick[0])
			var why := MaybeCase.kinds_problem(bad_story)
			var named: String = "door_temp" if on_test else "door_width"
			if pick[0] not in why or named not in why:
				return "%s on %s should say so: '%s'" % [pick, named, why]
	for decimals: Variant in [0, 2, 2.0, MaybeCase.MAX_DECIMALS]:
		var fine := story.duplicate(true)
		fine.kinds.decimals = decimals
		if MaybeCase.kinds_problem(fine) != "":
			return "%s decimals should be fine: %s" % [decimals, MaybeCase.kinds_problem(fine)]
	if duel_story.kinds.resolution != 0.05:
		return "The duel scale should read in 0.05 kg steps."
	return ""


func _one_row(test: String, part: String, value: float, reference: float, with: String = "", compared: bool = true) -> Dictionary:
	return { "test": test, "day": 7, "part": part, "values": [value], "reference": reference,
		"by": HOST, "with": with, "compared": compared }


func test_a_skipped_door_is_refused() -> String:
	var duel := _solved_before(DUEL)
	if MaybeCase.problem(duel) != "" or duel.solved.back() != DOOR:
		return "Solved up to the door should load: " + MaybeCase.problem(duel)
	var cases: Array = [
		{ "open": "", "solved": [AIR, NOSE, HEAT, CANNON, DUEL], "sign": "yes", "case": {} },
		{ "open": "", "solved": [AIR, NOSE, HEAT, CANNON, DUEL, DOOR], "sign": "yes", "case": {} },
		_door_state().merged({ "open": DUEL }, true),
	]
	for state: Dictionary in cases:
		if MaybeCase.problem(state) == "":
			return "Accepted the duel before the door: %s" % [state]
	return ""


# --- Slice 379: episode 7 and the ending ---------------------------------------

func _solve_all(farm: GameStateScript) -> String:
	for id: String in ALL:
		var why := _solve(farm, id)
		if why != "":
			return "%s: %s" % [id, why]
	return ""


func _all_solved_state() -> Dictionary:
	var state := MaybeCase.clean()
	state.solved.assign(ALL)
	state.sign = "yes"
	return state


## Slice 379.
func test_everyone_agrees_from_invitation_to_solved() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		var state := farm.maybe_state
		for id: String in [AIR, NOSE, HEAT, CANNON, DOOR, DUEL]:
			var why := _solve(farm, id)
			if why != "":
				return why
		var story := MaybeCase.episode(AGREE)
		if story.after != DUEL or story.machine != "choir" or story.kinds.unit != "°C":
			return "Episode 7 should follow the duel with its own machine."
		var why := _invitation_to_solved(farm, [AGREE])
		if why != "":
			return why
		var kit := MaybeCase.kit(state)
		if MaybeCase.unlocked(state) != "" or kit.size() != 7 or kit[6].id != "outside_check" or state.solved != ALL:
			return "Wrong finish, kit or solved order: %s" % [state.solved]
		return MaybeCase.problem(state)
	)


## Slice 379: two of the choir in one mug agree exactly.
func test_two_singers_agree() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		farm.maybe_state = _solved_before(AGREE)
		var why := _evidence(farm, AGREE)
		if why != "" or farm.maybe_read("two_singers") != "":
			return "Couldn't read the two singers. " + why
		var row: Dictionary = farm.maybe_state.case.readings.back()
		if row.test != "two_singers" or row.values != [0.0] or row.reference != 0.0:
			return "Two thermometers in one mug should differ by 0.0: %s" % [row]
		return MaybeCase.problem(farm.maybe_state)
	)


## Slice 379.
func test_the_ending_phone_call_comes_once() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		var line: String = MaybeCase.ending().phone
		if not MaybeCase.is_invitation(line) or MaybeCase.ending_open(farm):
			return "The ending call should be known, and the form not open yet."
		farm.maybe_state = _solved_before(AGREE)
		var why := _solve(farm, AGREE)
		if why != "" or farm.phone_log.count(line) != 1:
			return "The ending call should come once. %s" % why
		if not MaybeCase.ending_open(farm) or MaybeCase.unlocked(farm.maybe_state) != "":
			return "The form should be open once all seven are solved."
		return ""
	)


## Slice 379.
func test_each_choice_signs_the_form() -> String:
	for choice: Dictionary in MaybeCase.ending().choices:
		var problem := _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
			var why := _solve_all(farm)
			if why != "":
				return why
			var xp: int = farm.skill_xp("calibration")
			var changes: Array = []
			farm.maybe_changed.connect(func() -> void: changes.append(farm.maybe_ending))
			farm.npc_moods["tibby"] = {"mood": "steady", "strength": 0, "reason": "Test", "fired": {}}
			if farm.maybe_sign_out(choice.id) != "" or farm.maybe_ending != choice.id or changes != [choice.id]:
				return "Couldn't sign, or the change wasn't announced."
			if MaybeCase.ending_open(farm) or farm.skill_xp("calibration") != xp or farm.npc_mood("tibby").mood != "upbeat":
				return "Signing should close the form, pay nothing and cheer Tibby up."
			return MaybeCase.problem(farm.maybe_state)
		)
		if problem != "":
			return "%s: %s" % [choice.id, problem]
	return ""


## Slice 379: every refusal leaves the farm exactly as it was.
func test_the_form_refusals_change_nothing() -> String:
	return _with_farm(func(farm: GameStateScript, commands: CommandsScript) -> String:
		var notice: Array = ["There's nothing to sign yet.", "Choose one of the two.", MaybeCase.WALK_IN, "Only the host can change a case.",
			"The form is already signed."]
		if farm.maybe_sign_out("wall") != notice[0]:
			return "Signed before any case."
		for id: String in [AIR, NOSE, HEAT, CANNON, DOOR, DUEL]:
			_solve(farm, id)
		var waiting := farm.maybe_state.duplicate(true)
		if farm.maybe_open(AGREE) != "" or farm.maybe_sign_out("wall") != notice[0] or MaybeCase.ending_open(farm):
			return "Signed with a case open."
		farm.maybe_state = waiting
		var why := _solve(farm, AGREE)
		if why != "":
			return why
		var before := farm.maybe_state.duplicate(true)
		var mood: Dictionary = farm.npc_mood("tibby").duplicate(true)
		if commands.execute(OTHER, &"maybe_sign_out", ["wall"]) != notice[2]:
			return "Signed from outside."
		for pick: String in ["", "frame", "Wall"]:
			if farm.maybe_sign_out(pick) != notice[1]:
				return "Accepted the choice '%s'." % pick
		FarmCommands.guest = true
		var guest_reply: String = farm.maybe_sign_out("wall")
		FarmCommands.guest = false
		if guest_reply != notice[3] or farm.maybe_ending != "" or farm.maybe_state != before or farm.npc_mood("tibby") != mood:
			return "A refusal changed something."
		if farm.maybe_sign_out("lesson") != "":
			return "Couldn't sign."
		for pick: String in ["lesson", "wall"]:
			if farm.maybe_sign_out(pick) != notice[4] or farm.maybe_ending != "lesson":
				return "A second signature went through."
		return ""
	)


## Slice 379.
func test_the_ending_block_is_checked() -> String:
	var block: Dictionary = MaybeCase.ending()
	if MaybeCase.ending_problem(block) != "":
		return "The real ending was refused: " + MaybeCase.ending_problem(block)
	var one := block.duplicate(true)
	one.choices = [block.choices[0]]
	var same := block.duplicate(true)
	same.choices[1].id = same.choices[0].id
	var no_plaque := block.duplicate(true)
	no_plaque.choices[0].erase("plaque")
	var no_lines := block.duplicate(true)
	no_lines.closing = []
	var blank := block.duplicate(true)
	blank.opening = ["Hello", " "]
	var unknown := block.duplicate(true)
	unknown.after = "missing"
	var cases: Array = [null, [], one, same, no_plaque, no_lines, blank, unknown]
	for key: String in ["title", "phone", "confirm", "works", "tea", "opening", "closing", "choices", "after"]:
		var gap := block.duplicate(true)
		gap.erase(key)
		cases.append(gap)
	for bad: Variant in cases:
		if MaybeCase.ending_problem(bad) == "":
			return "Accepted a bad ending: %s" % [bad]
	return ""


func _ending_save(farm: GameStateScript, state: Variant, ending: Variant) -> Dictionary:
	var saved: Dictionary = farm.farm_to_dict()
	saved.erase("maybe_state")
	saved.erase("maybe_ending")
	if state != null:
		saved.maybe_state = state
	if ending != null:
		saved.maybe_ending = ending
	return saved


## Slice 379: "", "wall" and "lesson" go through the real save file and a joining guest.
func test_the_ending_saves_and_joins() -> String:
	for choice: String in ["", "wall", "lesson"]:
		var problem := _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
			farm.maybe_state = _all_solved_state()
			farm.maybe_ending = choice
			var path: String = "user://test_maybe_ending_%s.save" % Time.get_ticks_usec()
			var why := SaveGame._write_data({"farm": farm.farm_to_dict(), "clock": {"elapsed_days": GameClock.elapsed_days}}, path)
			var decoded: Dictionary = SaveGame.read_file(path) if why == "" else {"problem": why}
			DirAccess.remove_absolute(path)
			if decoded.has("problem"):
				return decoded.problem
			farm.maybe_ending = "junk"
			why = farm.farm_from_dict(decoded.data.farm)
			if why != "" or farm.maybe_ending != choice or farm.maybe_state != _all_solved_state():
				return "Bad reload. " + why
			var guest: GameStateScript = GameStateScript.new()
			guest.build_registry()
			FarmCommands.guest = true
			why = FarmSync.join(FarmSync.capture(farm), guest)
			FarmCommands.guest = false
			var got: String = guest.maybe_ending
			guest.free()
			return "A joining guest got '%s'. %s" % [got, why] if why != "" or got != choice else ""
		)
		if problem != "":
			return "'%s': %s" % [choice, problem]
	return ""


## Slice 379: saves from before the ending, and saves that can't be right.
func test_old_and_bad_ending_saves() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		var all := _all_solved_state()
		for state: Variant in [null, _solved_before(AGREE), all]:
			var saved := _ending_save(farm, state, null)
			farm.maybe_ending = "wall"
			if farm.farm_from_dict(saved) != "" or farm.maybe_ending != "":
				return "An old save without the ending should load with none."
		for ending: Variant in ["", "wall", "lesson"]:
			if farm.farm_dict_problem(_ending_save(farm, all, ending)) != "":
				return "Refused a good ending '%s'." % [ending]
		var open_one := _solved_before(AGREE)
		open_one.open = AGREE
		open_one.sign = "maybe"
		open_one.case = MaybeCase._new_case()
		var bad: Array = [[all, 3], [all, "nope"], [all, null], [all, ["wall"]], [all, "Wall"], [_solved_before(AGREE), "wall"],
			[open_one, "lesson"], [null, "wall"], [MaybeCase.clean(), "lesson"]]
		for pair: Array in bad:
			var saved := _ending_save(farm, pair[0], pair[1])
			if pair[1] == null:
				saved.maybe_ending = null
			if farm.farm_dict_problem(saved) == "":
				return "Accepted a bad ending save %s." % [pair]
		return ""
	)


# --- Slice 402: loose ends -------------------------------------------------------

## Run `body` as if only the first `count` cases had shipped.
func _with_cases(count: int, body: Callable) -> String:
	var sections: Dictionary = DataManager._records[&"maybe_cases"]
	var all: Dictionary = sections["episodes"]
	var some: Dictionary = {}
	for id: Variant in all.keys().slice(0, count):
		some[id] = all[id]
	sections["episodes"] = some
	var result: Variant = body.call()
	sections["episodes"] = all
	return result if result is String else "The test stopped early."


func _other_news(farm: GameStateScript) -> void:
	for i: int in farm.PHONE_LOG_MAX:
		farm.post_phone("Other news")


func _reloaded(farm: GameStateScript) -> String:
	return farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))


## A farm that had solved everything hears about a case that ships later, once.
func test_a_case_that_ships_later_rings_once() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		MaybeCase.invite(farm)
		var why := _with_cases(6, func() -> String:
			for id: String in [AIR, NOSE, HEAT, CANNON, DOOR, DUEL]:
				var stuck := _solve(farm, id)
				if stuck != "":
					return stuck
			return "")
		if why != "":
			return why
		_other_news(farm)
		var line: String = MaybeCase.episode(AGREE).phone
		if _reloaded(farm) != "" or line in farm.phone_log:
			return "The farm should load without the new call."
		for day: int in 3:
			MaybeCase.invite(farm)
			if farm.phone_log.count(line) != 1:
				return "The new case should ring once, not %d times." % farm.phone_log.count(line)
		_other_news(farm)
		for when: String in ["before", "after"]:
			MaybeCase.invite(farm)
			if line in farm.phone_log:
				return "The new case rang again %s a load." % when
			if _reloaded(farm) != "":
				return "The farm didn't load."
		why = _solve(farm, AGREE)
		MaybeCase.invite(farm)
		return why if line not in farm.phone_log else "The case rang after it was solved."
	)


## A farm from before slice 402 with nothing left to solve is owed the next case from its first morning on.
func test_an_older_finished_farm_is_owed_a_call() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		var why := _with_cases(6, func() -> String:
			farm.maybe_state = _solved_before("")
			farm.maybe_invited = true
			_other_news(farm)
			var calls: int = farm.phone_count
			MaybeCase.invite(farm)
			return "" if farm.phone_count == calls and _reloaded(farm) == "" else "Rang with every case solved.")
		if why != "":
			return why
		for day: int in 2:
			MaybeCase.invite(farm)
			if farm.phone_log.count(MaybeCase.episode(AGREE).phone) != 1:
				return "The new case should ring once."
		return ""
	)


## A save from before slice 402 always says invited. The phone log shows whether the next call ever came.
func test_an_older_farm_hears_the_call_it_missed() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		var last: String = MaybeCase.episode(NOSE).phone
		var next: String = MaybeCase.episode(HEAT).phone
		farm.maybe_state = _solved_before(HEAT)
		farm.maybe_invited = true
		_other_news(farm)
		MaybeCase.invite(farm)
		if next in farm.phone_log:
			return "With neither call in the log, the next one may have come already."
		farm.post_phone(last)
		if _reloaded(farm) != "":
			return "The older farm didn't load."
		for day: int in 3:
			MaybeCase.invite(farm)
			if farm.phone_log.count(next) != 1:
				return "The missed call should come once, not %d times." % farm.phone_log.count(next)
		for i: int in farm.PHONE_LOG_MAX:
			farm.post_phone("Other news")
			MaybeCase.invite(farm)
			if farm.phone_log.count(next) > 1 or farm.phone_log.back() != "Other news":
				return "The call came again as the log rolled over."
		return ""
	)


func test_a_solved_case_rings_the_next_only_once() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		# Nobody was invited to this first case.
		for id: String in [AIR, NOSE]:
			var why := _solve(farm, id)
			if why != "":
				return why
			var line: String = MaybeCase.episode(MaybeCase.unlocked(farm.maybe_state)).phone
			MaybeCase.invite(farm)
			if farm.phone_log.count(line) != 1:
				return "The next case should ring once after " + id
			_other_news(farm)
			MaybeCase.invite(farm)
			if line in farm.phone_log:
				return "The next case rang again after " + id
		return ""
	)


## In the first two cases too, each wrong fix leads to a test that shows why it was wrong.
func test_wrong_fix_leads_in_the_first_two_cases() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		# Card, its lead, and how far that test is off the truth at midday.
		var want: Dictionary = {
			AIR: [["softer_spring", "known_weight", 0.3], ["ceiling_net", "empty_scale", 0.3]],
			NOSE: [["oil_gears", "from_right", 1.2], ["paint_over", "from_left", -1.2]],
		}
		for id: String in want:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
			var story := MaybeCase.episode(id)
			var why := _evidence(farm, id)
			if why == "":
				why = farm.maybe_name_cause(_right(story, "causes"))
			if why != "":
				return "%s: %s" % [id, why]
			for pick: Array in want[id]:
				var card := MaybeCase._find(story.fixes, pick[0])
				if card.get("points_to", "") != pick[1]:
					return "%s should lead to %s." % pick.slice(0, 2)
				if farm.maybe_fix(card.id) != "" or farm.maybe_read(card.points_to) != "":
					return "Couldn't follow the lead for " + card.id
				var row: Dictionary = farm.maybe_state.case.readings.back()
				if row.test != pick[1] or not is_equal_approx(row.values[0] - row.reference, pick[2]):
					return "%s should still read %s off: %s" % [pick[1], pick[2], row]
				if MaybeCase.problem(farm.maybe_state) != "":
					return "Bad state after %s: %s" % [card.id, MaybeCase.problem(farm.maybe_state)]
			why = farm.maybe_fix(_right(story, "fixes"))
			if why == "":
				why = farm.maybe_read(story.retest.test)
			if why != "" or farm.maybe_state.solved.back() != id:
				return "Couldn't finish %s: %s" % [id, why]
		return ""
	)


## No lead or clue on a wrong card gives away the right fix.
func test_wrong_cards_never_name_the_right_fix() -> String:
	for story: Dictionary in MaybeCase.episodes():
		var right: String = MaybeCase._find(story.fixes, _right(story, "fixes")).name.to_lower()
		for card: Dictionary in story.causes + story.fixes:
			if card.get("right", false):
				continue
			var lead := MaybeCase._find(story.tests, card.get("points_to", ""))
			if lead.is_empty() or right in (lead.label + " " + lead.about + " " + card.wrong).to_lower():
				return "Missing lead, or it names the fix: " + card.id
	return ""


## The fix can't cool the shed: the door's thermometer still follows the day, alike on every farm, and saves.
func test_the_fixed_door_still_warms_up() -> String:
	var seen: Array = []
	for seed_value: int in [376, 402]:
		var problem := _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
			farm.set_world_seed(seed_value)
			farm.maybe_state = _solved_before(DOOR)
			var story := MaybeCase.episode(DOOR)
			var why := _evidence(farm, DOOR)
			if why == "":
				why = farm.maybe_name_cause(_right(story, "causes"))
			if why == "":
				why = farm.maybe_fix(_right(story, "fixes"))
			if why != "":
				return why
			var reads: Array = []
			for hour: float in [8.0, 12.0, 18.0]:
				GameClock.elapsed_days = GameClock.elapsed_at_hour(8, hour)
				for test: String in ["door_temp", "frame_opening"]:
					if farm.maybe_read(test) != "":
						return "Couldn't read %s after the fix." % test
					reads.append(farm.maybe_state.case.readings.back().values[0])
			if reads != [12.0, 1200.0, 32.0, 1200.0, 18.0, 1200.0]:
				return "The door should warm up at noon and the frame shouldn't: %s" % [reads]
			seen.append(reads)
			var kept := farm.maybe_state.duplicate(true)
			if _reloaded(farm) != "" or farm.maybe_state != kept:
				return "The readings after the fix didn't save."
			# An older save read a flat 20.0 here, and still loads.
			farm.maybe_state.case.readings.append(_one_row("door_temp", "midday", 20.0, 20.0))
			if _reloaded(farm) != "":
				return "An older reading after the fix was refused."
			GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 12.0)
			if farm.maybe_read(story.retest.test) != "" or farm.maybe_state.solved.back() != DOOR:
				return "The door didn't close."
			return ""
		)
		if problem != "":
			return problem
	return "" if seen[0] == seen[1] else "Two farms read the door differently: %s" % [seen]
