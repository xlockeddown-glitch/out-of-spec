extends "res://tests/coop_farm.gd"
## The hardness tester: one reading, the band, practice, and saves.

const ME := GameState.HOST_PLAYER_ID
const FRIEND := "player_2"
const IN_RANGE := "The tester reads 52.0 HRC. A hoe works best between 50.5 and 53.5 HRC. This one is in range."
const TOO_HARD_LINE := "The tester reads 54.0 HRC. A hoe works best between 50.5 and 53.5 HRC. This one reads too hard."
const TOO_SOFT_LINE := "The tester reads 50.0 HRC. A hoe works best between 50.5 and 53.5 HRC. This one reads too soft."

var _commands: Node


func _with(body: Callable, block: bool = true) -> String:
	var held: Array = [GameClock.elapsed_days, FarmCommands.guest]
	var beds: Array[String] = CoopBeds.in_bed.duplicate()
	var players: Array[String] = CoopSession.players.duplicate()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 8.0)
	FarmCommands.guest = false
	var gs: GameStateScript = GameStateScript.new()
	_commands = CommandsScript.new()
	_commands.state = gs
	gs.build_registry()
	gs.set_world_seed(2026)
	gs.reset_credibility()
	gs.credits = 5000
	gs.crystal_ore = 200
	gs.stone = 200
	gs.tier1_unlocked = true
	gs.lab_xp = gs.xp_for_level(20)
	gs.player_skill_xp[ME] = {"smithing": gs.xp_for_level(20)}
	gs.player_places[ME] = [ZonePresence.DOME, 0]
	var problem: String = gs.buy_standard(Smithing.STANDARD_ID)
	if problem == "":
		gs.calibrate(Smithing.ID)
		gs.get_sensor(Smithing.ID).error = 0.0
		if block:
			problem = gs.buy_standard(Smithing.BLOCK_ID)
			if problem == "":
				gs.get_sensor(Smithing.TESTER_ID).error = 0.0
		if problem == "":
			problem = body.call(gs)
	_commands.free()
	gs.free()
	CoopSession.players.assign(players)
	CoopBeds.in_bed.assign(beds)
	GameClock.elapsed_days = held[0]
	FarmCommands.guest = held[1]
	return problem


func _ask_host(action: StringName, args: Array) -> String:
	return str(_commands.execute(ME, action, args))


func _forge() -> String:
	return _ask_host(&"forge_tool", ["hoe", 795, 332, 80])


func _friend(gs: GameStateScript) -> void:
	CoopSession.players.assign([ME, FRIEND])
	gs.guest_ids["friend"] = FRIEND
	gs.player_places[FRIEND] = [ZonePresence.DOME, 0]
	gs.player_skill_xp[FRIEND] = {"smithing": gs.xp_for_level(20)}


func _tool(gs: GameStateScript, who: String, tool_id: int) -> Dictionary:
	for row: Dictionary in Smithing.rows(gs, who):
		if int(row.id) == tool_id:
			return row
	return {}


func _held(gs: GameStateScript) -> Array:
	return [gs.gem_state.duplicate(true), gs.skill_xp("smithing", ME), gs.stone, gs.crystal_ore]


func test_the_reading_and_the_three_sentences() -> String:
	return _with(func(gs: GameStateScript) -> String:
		if not Smithing.worked(_forge()):
			return "The hoe was not forged."
		var row: Dictionary = Smithing.rows(gs, ME)[0]
		var tester: DriftingSensor = gs.get_sensor(Smithing.TESTER_ID)
		if row.hard_tenths != 520:
			return "The hoe's steel is %s." % row
		for example: Array in [[0.0, 520, IN_RANGE], [2.0, 540, TOO_HARD_LINE], [-2.0, 500, TOO_SOFT_LINE]]:
			tester.error = example[0]
			var said: String = _ask_host(&"test_tool", [row.id])
			if said != example[2] or _tool(gs, ME, row.id).tested_tenths != example[1]:
				return "The tester said '%s' at error %s." % [said, example[0]]
			if _ask_host(&"test_tool", [row.id]) != said or not Smithing.in_range(_tool(gs, ME, row.id)):
				return "The reading or the steel's range changed."
		for steel: Array in [[504, false], [505, true], [535, true], [536, false]]:
			if Smithing.in_range({"kind": "hoe", "hard_tenths": steel[0]}) != steel[1]:
				return "A hoe at %d tenths was judged wrongly." % steel[0]
		# The reading says 520, but the steel itself is too soft or too hard.
		for steel: Array in [[450, 7.0], [600, -8.0]]:
			gs.gem_state[Smithing.KEY]["tools"][ME][0]["hard_tenths"] = steel[0]
			tester.max_error = 200.0
			tester.error = steel[1]
			if _ask_host(&"test_tool", [row.id]) != IN_RANGE or _tool(gs, ME, row.id).tested_tenths != 520:
				return "The drifted tester did not read 520 on steel at %d tenths." % steel[0]
			if Smithing.in_range(_tool(gs, ME, row.id)):
				return "Steel at %d tenths passed on a drifted reading." % steel[0]
		gs.gem_state[Smithing.KEY]["tools"][ME][0]["hard_tenths"] = 520
		tester.max_error = 200.0
		for example: Array in [[80.0, 1000], [-80.0, 0]]:
			tester.error = example[0]
			_ask_host(&"test_tool", [row.id])
			if _tool(gs, ME, row.id).tested_tenths != example[1]:
				return "The reading was not clamped."
		return "")


func test_every_refusal_changes_nothing() -> String:
	return _with(func(gs: GameStateScript) -> String:
		if not Smithing.worked(_forge()):
			return "The hoe was not forged."
		var id: int = Smithing.rows(gs, ME)[0].id
		_friend(gs)
		gs.player_places[ME] = ["farm", 0]
		var held: Array = _held(gs)
		if _ask_host(&"test_tool", [id]) != Smithing.TEST_NOT_HERE or _held(gs) != held:
			return "Testing outside the dome changed the farm."
		gs.player_places[ME] = [ZonePresence.DOME, 0]
		if gs.set_tag_out(Smithing.TESTER_ID, true) != "":
			return "The tag did not go on."
		var tagged: String = TagOut.refusal(gs, Smithing.TESTER_ID)
		if tagged == "" or _ask_host(&"test_tool", [id]) != tagged or _held(gs) != held:
			return "A tagged tester gave a reading or changed the farm."
		var cal: Dictionary = gs.calibrate(Smithing.TESTER_ID)
		if not cal.get("traceable", false) or cal.get("standard_id") != Smithing.BLOCK_ID or gs.is_tagged(Smithing.TESTER_ID):
			return "Calibrating against the block did not clear the tag."
		if not Smithing.worked(_ask_host(&"give_tool", [id, FRIEND])):
			return "The hoe was not given."
		held = _held(gs)
		for missing: int in [99, id]:
			if _ask_host(&"test_tool", [missing]) != Smithing.NO_TOOL or _held(gs) != held:
				return "Testing a missing or borrowed ID changed the farm."
		return "")


func test_practice_once_per_tool_up_to_three_a_day() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var ids: Array[int] = []
		for n: int in 4:
			if not Smithing.worked(_forge()):
				return "Forge %d failed." % n
			ids.append(int(Smithing.rows(gs, ME).back().id))
		var start: int = gs.skill_xp("smithing", ME)
		for go: int in 2:
			if not Smithing.worked(_ask_host(&"test_tool", [ids[0]])):
				return "The first hoe gave no reading."
			if gs.skill_xp("smithing", ME) != start + 10 or int(gs.gem_state[Smithing.KEY][Smithing.TESTED][ME].count) != 1:
				return "Test %d of the first hoe paid or counted wrongly." % (go + 1)
		for id: int in ids:
			if not Smithing.worked(_ask_host(&"test_tool", [id])) or not _tool(gs, ME, id).has("tested_day"):
				return "Test %d gave no reading." % id
		if not Smithing.worked(_ask_host(&"test_tool", [ids[0]])) or gs.skill_xp("smithing", ME) != start + 30:
			return "The first tests did not pay exactly three times."
		GameClock.elapsed_days += 1.0
		_ask_host(&"test_tool", [ids[3]])
		if gs.skill_xp("smithing", ME) != start + 30:
			return "Retesting the next day paid XP."
		if not Smithing.worked(_ask_host(&"reforge_tool", [ids[3], 795, 332, 80])):
			return "The hoe was not reforged."
		var cleared: Dictionary = _tool(gs, ME, ids[3])
		if cleared.has("tested_tenths") or cleared.has("tested_day"):
			return "Reforging left the old reading."
		var after: int = gs.skill_xp("smithing", ME)
		if not Smithing.worked(_ask_host(&"test_tool", [ids[3]])) or gs.skill_xp("smithing", ME) - after != 10:
			return "A new day after reforging gave %d XP." % [gs.skill_xp("smithing", ME) - after]
		var today: Dictionary = gs.gem_state[Smithing.KEY][Smithing.TESTED][ME]
		return "" if int(today.count) == 1 and int(today.day) == GameClock.get_day_index() else "The new day counted %s." % today)


func test_reforge_clears_the_reading_and_giving_keeps_it() -> String:
	return _with(func(gs: GameStateScript) -> String:
		_friend(gs)
		if not Smithing.worked(_forge()) or not Smithing.worked(_ask_host(&"test_tool", [1])):
			return "The first hoe was not tested."
		var read: Dictionary = _tool(gs, ME, 1)
		if not Smithing.worked(_ask_host(&"give_tool", [1, FRIEND])):
			return "The hoe was not given."
		var gift: Dictionary = _tool(gs, FRIEND, 1)
		if gift.get("tested_tenths") != read.tested_tenths or gift.get("tested_day") != read.tested_day:
			return "Giving dropped the reading."
		var xp: int = gs.skill_xp("smithing", FRIEND)
		if not Smithing.worked(str(_commands.execute(FRIEND, &"test_tool", [1]))) or gs.skill_xp("smithing", FRIEND) != xp:
			return "A second test of a given hoe paid the new owner."
		if not Smithing.worked(str(_commands.execute(FRIEND, &"reforge_tool", [1, 795, 332, 80]))):
			return "The friend could not reforge."
		var cleared: Dictionary = _tool(gs, FRIEND, 1)
		if cleared.has("tested_tenths") or cleared.has("tested_day"):
			return "Reforging left the reading on the gift."
		if not Smithing.worked(_forge()):
			return "The second hoe was not forged."
		var second: int = int(Smithing.rows(gs, ME)[0].id)
		if not Smithing.worked(_ask_host(&"give_tool", [second, FRIEND])):
			return "The second hoe was not given."
		if not Smithing.worked(str(_commands.execute(FRIEND, &"test_tool", [second]))):
			return "The friend could not test their hoe."
		if not gs.gem_state[Smithing.KEY][Smithing.TESTED].has(FRIEND):
			return "The friend's practice was not counted."
		var kept: Array[String] = [ME]
		gs._forget_a_guest(kept)
		var book: Dictionary = gs.gem_state[Smithing.KEY]
		if book.tools.has(FRIEND) or book.get(Smithing.TESTED, {}).has(FRIEND) or not book[Smithing.TESTED].has(ME):
			return "Leaving kept the friend's count, or dropped the host's."
		return "")


func test_saves_old_books_and_broken_ones() -> String:
	return _with(func(gs: GameStateScript) -> String:
		if not Smithing.worked(_forge()) or not Smithing.worked(_ask_host(&"reforge_tool", [1, 795, 332, 80])):
			return "The hoe was not reforged."
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var problem: String = _check_saves(gs, other)
		other.free()
		return problem)


func _check_saves(gs: GameStateScript, other: GameStateScript) -> String:
	var old: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	old.sensors.erase(Smithing.TESTER_ID)
	old.sensors.erase(Smithing.BLOCK_ID)
	old.owned_standards.erase(Smithing.BLOCK_ID)
	old.certificate_log = old.certificate_log.filter(func(cert: Dictionary) -> bool: return cert.standard_id != Smithing.BLOCK_ID)
	if other.farm_from_dict(old) != "" or other.smith_tools != gs.smith_tools or other.is_in_service(Smithing.TESTER_ID):
		return "The save from before the tester did not load."
	if not Smithing.worked(_ask_host(&"test_tool", [1])):
		return "The hoe was not tested."
	var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	if other.farm_from_dict(saved.duplicate(true)) != "" or other.gem_state[Smithing.KEY] != saved.gem_state[Smithing.KEY]:
		return "The save lost the reading or the count."
	for field: String in ["tested_tenths", "tested_day"]:
		var data: Dictionary = saved.duplicate(true)
		data.gem_state[Smithing.KEY].tools[ME][0].erase(field)
		if other.farm_from_dict(data) == "":
			return "A reading missing %s loaded." % field
	for bad: Dictionary in [{"tested_tenths": -1}, {"tested_tenths": 1001}, {"tested_tenths": 520.0},
			{"tested_day": -1}, {"tested_day": 1.5}, {"extra": 1}]:
		var data: Dictionary = saved.duplicate(true)
		data.gem_state[Smithing.KEY].tools[ME][0].merge(bad, true)
		if other.farm_from_dict(data) == "":
			return "A reading with %s loaded." % bad
	for bad: Variant in [[], {ME: {"day": 1}}, {ME: {"day": 1, "count": 1.5}}]:
		var data: Dictionary = saved.duplicate(true)
		data.gem_state[Smithing.KEY][Smithing.TESTED] = bad
		if other.farm_from_dict(data) == "":
			return "A count of %s loaded." % [bad]
	return ""


func test_a_guest_standing_in_the_dome() -> String:
	return _play(func(gs: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var friend: String = copy.local_player_id
		if friend not in CoopSession.players or not gs.guest_ids.values().has(friend):
			return "The guest is not in the session."
		gs.credits = 5000
		gs.crystal_ore = 50
		gs.stone = 50
		gs.tier1_unlocked = true
		gs.lab_xp = gs.xp_for_level(20)
		if gs.buy_standard(Smithing.STANDARD_ID) != "" or gs.buy_standard(Smithing.BLOCK_ID) != "":
			return "Bram did not sell the set or the block."
		gs.calibrate(Smithing.ID)
		gs.get_sensor(Smithing.ID).error = 0.0
		gs.get_sensor(Smithing.TESTER_ID).error = 0.0
		gs.player_places[ME] = [ZonePresence.DOME, 0]
		gs.player_places[friend] = [ZonePresence.DOME, 0]
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.place_of(friend) == ZonePresence.DOME):
			return "The guest's visit did not arrive."
		_walkers[1].dome_moved(Vector3(0, 0, 1), 0.0, 0.0)
		if not _both(func() -> bool:
			_walkers[0].tick(Time.get_ticks_msec())
			return _walkers[0].in_dome.has(friend)):
			return "The guest is not standing in the dome."
		var made: String = _works(guest, &"forge_tool", ["hoe", 795, 332, 80])
		if not made.ends_with(Smithing.FINISHED):
			return "The guest could not forge: '%s'." % made
		var id: int = int(Smithing.rows(gs, friend)[0].id)
		var said: String = _works(guest, &"test_tool", [id])
		var after: Dictionary = _tool(gs, friend, id)
		if said != IN_RANGE or after.get("tested_tenths") != 520 or not after.has("tested_day"):
			return "The reading was '%s' on %s." % [said, after]
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.smith_tools == gs.smith_tools):
			return "The reading did not reach the guest."
		var theirs: Dictionary = _tool(copy, friend, id)
		return "" if theirs.get("tested_tenths") == 520 and theirs.get("tested_day") == after.tested_day \
				else "The guest's copy lost the reading.")


func test_the_audit_judges_the_tester_like_any_instrument() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var tester: DriftingSensor = gs.get_sensor(Smithing.TESTER_ID)
		tester.error = 1.25
		gs.audit_grace_used = true
		gs._run_audit(GameClock.get_day_index())
		for line: Dictionary in gs.audit_log[-1].lines:
			if line.instrument_id == Smithing.TESTER_ID:
				return "" if line.out_of_tolerance else "The audit passed a tester 1.25 HRC off."
		return "The audit skipped the owned tester.")


func test_an_unowned_tester_is_refused_and_skipped_in_audits() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var made: String = _forge()
		if not Smithing.worked(made):
			return "The hoe was not forged."
		var held: Array = _held(gs)
		if _ask_host(&"test_tool", [1]) != Smithing.TEST_NOT_OWNED or _held(gs) != held:
			return "Testing without the block changed the farm."
		while GameClock.get_day_index() < 60:
			GameClock.elapsed_days += 1.0
			gs._on_time_advanced(1.0)
		if gs.is_in_service(Smithing.TESTER_ID) or Smithing.BLOCK_ID in gs.standard_ids():
			return "The tester came into service by itself."
		gs.audit_grace_used = true
		gs._run_audit(60)
		for line: Dictionary in gs.audit_log[-1]["lines"]:
			if line["instrument_id"] in [Smithing.TESTER_ID, Smithing.BLOCK_ID]:
				return "The audit looked at %s." % line["instrument_id"]
		for line: String in gs.phone_log:
			if line.containsn("hardness"):
				return "The phone named it: " + line
		return "", false)
