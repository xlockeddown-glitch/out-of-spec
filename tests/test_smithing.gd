extends "res://tests/coop_farm.gd"
## The smith's rules: the two heat curves, the four commands, saves and co-op.

const ME := GameState.HOST_PLAYER_ID
const FRIEND := "player_2"

var _commands: Node


## Runs `body` on a farm that owns the thermometer, with the host in the dome.
func _with(body: Callable, owned: bool = true) -> String:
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
	var problem: String = gs.buy_standard(Smithing.STANDARD_ID) if owned else ""
	if problem == "":
		if owned:
			gs.calibrate(Smithing.ID)
			gs.get_sensor(Smithing.ID).error = 0.0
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


func _forge(kind: String = "hoe", harden: int = 795, temper: int = 332, shape: int = 80) -> String:
	return _ask_host(&"forge_tool", [kind, harden, temper, shape])


func _friend(gs: GameStateScript) -> void:
	CoopSession.players.assign([ME, FRIEND])
	gs.guest_ids["friend"] = FRIEND
	gs.player_places[FRIEND] = [ZonePresence.DOME, 0]


func _held(gs: GameStateScript) -> Array:
	return [gs.crystal_ore, gs.stone, gs.gem_state.duplicate(true), gs.skill_xp("smithing", ME)]


## The temper reading that puts fully hard steel in the middle of a kind's band.
func _middle(kind: String) -> int:
	var band: Array = Smithing.numbers().kinds[kind].band_hrc
	return roundi(150.0 + (65.0 - (float(band[0]) + float(band[1])) / 2.0) * 14.0)


func _inside(kind: String, hrc: float) -> bool:
	var band: Array = Smithing.numbers().kinds[kind].band_hrc
	return hrc >= float(band[0]) and hrc <= float(band[1])


func test_the_two_curves_at_every_corner() -> String:
	for point: Array in [[0.0, 25.0], [700.0, 25.0], [735.0, 42.5], [769.0, 59.5], [770.0, 65.0], [820.0, 65.0], [900.0, 65.0]]:
		if not is_equal_approx(Smithing.quenched(point[0]), point[1]):
			return "Hardened at %s it comes out at %s." % [point[0], Smithing.quenched(point[0])]
	for point: Array in [[65.0, 0.0, 65.0], [65.0, 150.0, 65.0], [65.0, 500.0, 40.0], [65.0, 640.0, 30.0], [65.0, 1000.0, 20.0], [25.0, 500.0, 20.0]]:
		if not is_equal_approx(Smithing.tempered(point[0], point[1]), point[2]):
			return "Tempered at %s, %s HRC became %s." % [point[1], point[0], Smithing.tempered(point[0], point[1])]
	for point: Array in [[820.0, 0], [821.0, 0], [822.0, 1], [840.0, 10]]:
		if Smithing.shape_lost(point[0]) != point[1]:
			return "Heat %s took %d shape." % [point[0], Smithing.shape_lost(point[0])]
	return ""


func test_the_thermometer_and_its_set() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var unit: DriftingSensor = gs.get_sensor(Smithing.ID)
		var cells: DriftingSensor = gs.get_sensor(Smithing.STANDARD_ID)
		var days: float = unit.mpe / unit.daily_drift_rate
		if unit.resolution != 1.0 or unit.mpe != 8.0 or days < 9.0 or days > 11.0 or unit.calibrated_by != Smithing.STANDARD_ID:
			return "The thermometer's figures are wrong."
		if cells.tier != 1 or cells.price_credits != 250 or cells.price_ore != 2 or cells.seller != "bram":
			return "The set is not sold like the angle block."
		return "")


func test_a_right_thermometer_reaches_every_band() -> String:
	return _with(func(gs: GameStateScript) -> String:
		for kind: String in Smithing.numbers().kinds:
			gs.gem_state.clear()
			var said: String = _forge(kind, 795, _middle(kind), 80)
			var row: Dictionary = Smithing.rows(gs, ME)[0] if Smithing.rows(gs, ME).size() == 1 else {}
			if not Smithing.worked(said) or row.is_empty() or not _inside(kind, row.hard_tenths / 10.0) or row.shape != 80:
				return "A %s came out as %s: '%s'." % [kind, row, said]
		return "")


func test_a_drifted_thermometer_spoils_the_steel() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var sensor: DriftingSensor = gs.get_sensor(Smithing.ID)
		for kind: String in Smithing.numbers().kinds:
			# Aiming for the middle of everything does not save a tool from a wrong thermometer,
			# whatever hardening heat the player reads off it.
			for off: float in [25.0, -25.0]:
				sensor.error = off
				for reading: int in range(770, 821):
					gs.gem_state.clear()
					gs.stone = 200
					gs.crystal_ore = 200
					_forge(kind, reading, _middle(kind), 80)
					if _inside(kind, Smithing.rows(gs, ME)[0].hard_tenths / 10.0):
						return "A %s hardened at a reading of %d, %s off, stayed in its band." % [kind, reading, off]
			# One within its limit still makes a good tool.
			for off: float in [8.0, -8.0]:
				gs.gem_state.clear()
				sensor.error = off
				_forge(kind, 795, _middle(kind), 80)
				if not _inside(kind, Smithing.rows(gs, ME)[0].hard_tenths / 10.0):
					return "A %s made with a thermometer %s off missed its band." % [kind, off]
			# Reading low by 25 near the top of the window: the steel overheats and loses shape.
			gs.gem_state.clear()
			sensor.error = -25.0
			_forge(kind, 820, _middle(kind), 80)
			if Smithing.rows(gs, ME)[0].shape != 68:
				return "An overheated %s kept shape %d." % [kind, Smithing.rows(gs, ME)[0].shape]
		return "")


func test_refusals_name_what_is_missing_and_change_nothing() -> String:
	var unowned: String = _with(func(gs: GameStateScript) -> String:
		var before: Array = _held(gs)
		var said: String = _forge()
		return "" if said == Smithing.NOT_OWNED and _held(gs) == before else "Unowned: '%s'." % said, false)
	if unowned != "":
		return unowned
	return _with(func(gs: GameStateScript) -> String:
		var before: Array = _held(gs)
		for bad: Array in [["sword", 795, 332, 80], ["hoe", -1, 332, 80], ["hoe", 1201, 332, 80], ["hoe", 795, -1, 80],
				["hoe", 795, 701, 80], ["hoe", 795, 332, -1], ["hoe", 795, 332, 101], ["hoe", INF, 332, 80],
				["hoe", NAN, 332, 80], ["hoe", "795", 332, 80], ["hoe", 795, INF, 80], ["hoe", 795, 332, NAN], [7, 795, 332, 80]]:
			var said: String = _ask_host(&"forge_tool", bad)
			if Smithing.worked(said) or said == "" or _held(gs) != before:
				return "%s was accepted: '%s'." % [bad, said]
		for action: Array in [[&"reforge_tool", [9, 795, 332, 80]], [&"give_tool", [9, FRIEND]], [&"scrap_tool", [9]]]:
			if _ask_host(action[0], action[1]) != Smithing.NO_TOOL or _held(gs) != before:
				return "%s worked on a tool that is not there." % action[0]
		gs.set_tag_out(Smithing.ID, true)
		var tagged: String = TagOut.refusal(gs, Smithing.ID)
		if tagged == "" or _forge() != tagged or _held(gs) != before:
			return "A tagged thermometer was used."
		gs.set_tag_out(Smithing.ID, false)
		gs.player_places[ME] = ["farm", 0]
		if _forge() != Smithing.NOT_HERE or _held(gs) != before:
			return "The forge worked from outside the dome."
		gs.player_places[ME] = [ZonePresence.DOME, 0]
		gs.player_skill_xp.erase(ME)
		before = _held(gs)
		for kind: Array in [["watering_can", 5], ["pickaxe", 10], ["lantern", 15]]:
			var said: String = _forge(kind[0])
			if not said.begins_with("You need Smithing %d" % kind[1]) or _held(gs) != before:
				return "Level refusal for %s: '%s'." % [kind[0], said]
		gs.stone = 1
		var short: String = _forge()
		if not short.begins_with("You need 2 ") or gs.stone != 1 or not Smithing.rows(gs, ME).is_empty():
			return "Materials refusal: '%s'." % short
		gs.stone = 200
		gs.player_skill_xp[ME] = {"smithing": gs.xp_for_level(20)}
		_forge("pickaxe", 795, _middle("pickaxe"), 80)
		var id: int = Smithing.rows(gs, ME)[0].id
		gs.stone = 0
		before = _held(gs)
		var bare: String = _ask_host(&"reforge_tool", [id, 795, 332, 80])
		if not bare.begins_with("You need 1 ") or _held(gs) != before:
			return "Reforging without stone: '%s'." % bare
		gs.stone = 10
		_friend(gs)
		if not Smithing.worked(_ask_host(&"give_tool", [id, FRIEND])):
			return "The pickaxe could not be given."
		before = _held(gs)
		var low: String = gs.reforge_tool(id, 795, 332, 80, FRIEND)
		if not low.begins_with("You need Smithing 10") or _held(gs) != before:
			return "A received pickaxe was reforged below its level: '%s'." % low
		return "")


func test_a_full_store_keeps_the_tool() -> String:
	return _with(func(gs: GameStateScript) -> String:
		_forge("pickaxe", 795, _middle("pickaxe"), 80)
		var id: int = Smithing.rows(gs, ME)[0].id
		for store: Array in [["stone", StonePieces.MAX_STONE], ["crystal_ore", WalkAreaState.COUNT_MAX]]:
			gs.stone = 0
			gs.crystal_ore = 0
			gs.set(store[0], store[1])
			var before: Array = _held(gs)
			var said: String = _ask_host(&"scrap_tool", [id])
			if said != TradeRules.room_problem(gs, store[0], 1) or said == "" or _held(gs) != before \
					or Smithing.rows(gs, ME).size() != 1:
				return "Scrapping at the %s cap: '%s'." % [store[0], said]
		gs.crystal_ore = 0
		gs.stone = StonePieces.MAX_STONE - 1
		if not Smithing.worked(_ask_host(&"scrap_tool", [id])) or gs.stone != StonePieces.MAX_STONE:
			return "Scrapping up to the cap was refused."
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var problem: String = other.farm_from_dict(bytes_to_var(var_to_bytes(gs.farm_to_dict())))
		other.free()
		return "" if problem == "" else "The farm at the cap did not load: " + problem)


func test_materials_xp_and_no_hint_of_the_hardness() -> String:
	return _with(func(gs: GameStateScript) -> String:
		gs.player_skill_xp.erase(ME)
		gs.get_sensor(Smithing.ID).error = 6.0
		var said: PackedStringArray = [_forge("hoe", 795, 332, 100)]
		if gs.stone != 198 or gs.crystal_ore != 199 - int(gs.get_sensor(Smithing.STANDARD_ID).price_ore):
			return "The hoe did not cost 2 stone and 1 ore once: %d %d." % [gs.stone, gs.crystal_ore]
		if gs.skill_xp("smithing", ME) != 50:
			return "A well shaped hoe gave %d XP." % gs.skill_xp("smithing", ME)
		var row: Dictionary = Smithing.rows(gs, ME)[0]
		var hard: Array[int] = [row.hard_tenths]
		said.append(_ask_host(&"reforge_tool", [row.id, 795, 332, 0]))
		hard.append(Smithing.rows(gs, ME)[0].hard_tenths)
		for line: String in said:
			if not line.ends_with(Smithing.FINISHED):
				return "An unfinished answer: '%s'." % line
		_friend(gs)
		said.append(_ask_host(&"give_tool", [row.id, ME]))
		said.append(_ask_host(&"forge_tool", ["sword", 795, 332, 80]))
		said.append(_ask_host(&"forge_tool", ["hoe", -1, 332, 80]))
		said.append(_ask_host(&"forge_tool", ["hoe", 795, -1, 80]))
		said.append(_ask_host(&"forge_tool", ["hoe", 795, 332, -1]))
		said.append(_ask_host(&"forge_tool", ["lantern", 795, 332, 80]))
		gs.player_places[ME] = ["farm", 0]
		said.append(_ask_host(&"scrap_tool", [row.id]))
		gs.player_places[ME] = [ZonePresence.DOME, 0]
		gs.player_places[FRIEND] = ["farm", 0]
		said.append(_ask_host(&"give_tool", [row.id, FRIEND]))
		gs.player_places[FRIEND] = [ZonePresence.DOME, 0]
		said.append(_ask_host(&"give_tool", [row.id, FRIEND]))
		said.append(_ask_host(&"give_tool", [row.id, FRIEND]))
		_forge()
		var second: int = Smithing.rows(gs, ME)[0].id
		hard.append(Smithing.rows(gs, ME)[0].hard_tenths)
		said.append(_ask_host(&"scrap_tool", [second]))
		said.append_array(PackedStringArray(gs.phone_log))
		for line: String in said:
			for value: int in hard:
				if line.contains(str(value)) or line.contains(str(value / 10)):
					return "A message shows the hardness: '%s'." % line
			if line.contains("HRC") or line.containsn("hardness is") or line.containsn("drift"):
				return "A message says too much: '%s'." % line
		return "")


func test_reforge_keeps_the_tool_and_limits_the_xp() -> String:
	return _with(func(gs: GameStateScript) -> String:
		_forge()
		var id: int = Smithing.rows(gs, ME)[0].id
		var stone: int = gs.stone
		var ore: int = gs.crystal_ore
		var start: int = gs.skill_xp("smithing", ME)
		for i: int in 4:
			if not Smithing.worked(_ask_host(&"reforge_tool", [id, 0, 700, 50])):
				return "Reforge %d was refused." % i
		if Smithing.rows(gs, ME).size() != 1 or gs.stone != stone - 4 or gs.crystal_ore != ore:
			return "Reforging lost the tool or took the wrong materials."
		var gained: int = gs.skill_xp("smithing", ME) - start
		if gained != 3 * roundi(10.0 * 1.125):
			return "Four reforges in a day gave %d XP." % gained
		GameClock.elapsed_days += 1.0
		_ask_host(&"reforge_tool", [id, 795, 332, 50])
		return "" if gs.skill_xp("smithing", ME) - start > gained else "A new day gave no XP.")


func test_give_scrap_and_a_full_rack() -> String:
	return _with(func(gs: GameStateScript) -> String:
		_friend(gs)
		_forge()
		var id: int = Smithing.rows(gs, ME)[0].id
		if _ask_host(&"give_tool", [id, ME]) != Smithing.OWN_TOOL:
			return "A tool was given to its owner."
		gs.player_places[FRIEND] = ["farm", 0]
		if _ask_host(&"give_tool", [id, FRIEND]) != Smithing.NOT_A_FRIEND:
			return "A tool reached somebody outside the dome."
		gs.player_places[FRIEND] = [ZonePresence.DOME, 0]
		if not Smithing.worked(_ask_host(&"give_tool", [id, FRIEND])) or not Smithing.rows(gs, ME).is_empty() \
				or Smithing.rows(gs, FRIEND)[0].maker != ME:
			return "The gift lost the tool or its maker."
		_forge()
		var second: int = Smithing.rows(gs, ME)[0].id
		if second == id:
			return "Two tools share a number."
		var full: Array = []
		for i: int in 12:
			full.append(Smithing.rows(gs, ME)[0].merged({"id": 100 + i}, true))
		gs.gem_state[Smithing.KEY].tools[FRIEND] = full
		if _ask_host(&"give_tool", [second, FRIEND]) != Smithing.THEIR_FULL or Smithing.rows(gs, ME).size() != 1:
			return "A full rack took another tool."
		gs.gem_state[Smithing.KEY].tools[ME] = full.duplicate(true)
		if _forge() != Smithing.FULL:
			return "A thirteenth tool was forged."
		var stone: int = gs.stone
		var ore: int = gs.crystal_ore
		var said: String = _ask_host(&"scrap_tool", [100])
		if not Smithing.worked(said) or gs.stone != stone + 1 or gs.crystal_ore != ore or Smithing.rows(gs, ME).size() != 11:
			return "Scrapping a hoe gave back the wrong amount: '%s'." % said
		var kept: Array[String] = [ME]
		gs._forget_a_guest(kept)
		return "" if Smithing.rows(gs, FRIEND).is_empty() else "A forgotten guest kept their tools.")


func test_saves_keep_tools_and_refuse_broken_ones() -> String:
	return _with(func(gs: GameStateScript) -> String:
		_forge()
		_ask_host(&"reforge_tool", [1, 795, 332, 80])
		var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var problem: String = ""
		if other.farm_from_dict(saved.duplicate(true)) != "" or other.smith_tools != gs.smith_tools:
			problem = "A save lost a tool."
		for bad: Array in [["id", 0], ["id", 2], ["id", 1.5], ["kind", "sword"], ["kind", 1], ["maker", ""], ["maker_name", 3],
				["day", -1], ["day", INF], ["hard_tenths", 199], ["hard_tenths", 701], ["hard_tenths", NAN], ["shape", -1], ["shape", 101], ["extra", 1]]:
			var data: Dictionary = saved.duplicate(true)
			data.gem_state[Smithing.KEY].tools[ME][0][bad[0]] = bad[1]
			if other.farm_from_dict(data) == "":
				problem = "A save with %s loaded." % [bad]
		for bad: Array in [["next", 0], ["next", 1], ["next", 1.5], ["next", "2"], ["reforged", []], ["reforged", {ME: 1}],
				["reforged", {"": {"day": 1, "count": 1}}], ["reforged", {ME: {"day": -1, "count": 1}}],
				["reforged", {ME: {"day": 1, "count": -1}}], ["reforged", {ME: {"day": 1, "count": 1.5}}],
				["reforged", {ME: {"day": 1}}], ["reforged", {ME: {"day": 1, "count": 1, "extra": 1}}]]:
			var data: Dictionary = saved.duplicate(true)
			data.gem_state[Smithing.KEY][bad[0]] = bad[1]
			if other.farm_from_dict(data) == "":
				problem = "A save with %s loaded." % [bad]
		var twice: Dictionary = saved.duplicate(true)
		twice.gem_state[Smithing.KEY].tools[FRIEND] = twice.gem_state[Smithing.KEY].tools[ME].duplicate(true)
		if other.farm_from_dict(twice) == "":
			problem = "Two tools with one number loaded."
		var long: Dictionary = saved.duplicate(true)
		var rack: Array = long.gem_state[Smithing.KEY].tools[ME]
		long.gem_state[Smithing.KEY].next = 100
		for i: int in 12:
			rack.append(rack[0].merged({"id": 10 + i}, true))
		if other.farm_from_dict(long) == "":
			problem = "A rack of thirteen loaded."
		var old: Dictionary = saved.duplicate(true)
		old.gem_state.erase(Smithing.KEY)
		old.player_skill_xp[ME] = {"agronomy": 100}
		if other.farm_from_dict(old) != "" or not other.smith_tools.is_empty() or other.skill_level("smithing", ME) != 1 \
				or other.player_skill_xp[ME].get("agronomy") != 100:
			problem = "An old save did not load with no tools and level 1."
		other.free()
		return problem)


func test_a_guest_forges_and_hands_over() -> String:
	return _play(func(gs: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var friend: String = copy.local_player_id
		gs.credits = 5000
		gs.crystal_ore = 50
		gs.stone = 50
		gs.tier1_unlocked = true
		gs.lab_xp = gs.xp_for_level(20)
		var bought: String = gs.buy_standard(Smithing.STANDARD_ID)
		if bought != "":
			return "The set was not sold: " + bought
		gs.calibrate(Smithing.ID)
		gs.player_places[ME] = [ZonePresence.DOME, 0]
		gs.player_places[friend] = ["farm", 0]
		if _works(guest, &"forge_tool", ["hoe", 795, 332, 80]) != Smithing.NOT_HERE or gs.stone != 50:
			return "A guest forged from outside the dome."
		gs.player_places[friend] = [ZonePresence.DOME, 0]
		var said: String = _works(guest, &"forge_tool", ["hoe", 795, 332, 80])
		if not said.ends_with(Smithing.FINISHED) or Smithing.rows(gs, friend).size() != 1 or gs.stone != 48 \
				or Smithing.rows(gs, friend)[0].maker != friend:
			return "The guest's hoe failed: '%s'." % said
		var id: int = Smithing.rows(gs, friend)[0].id
		said = _works(guest, &"give_tool", [id, ME])
		if not said.begins_with(Smithing.DONE) or Smithing.rows(gs, ME).size() != 1 or not Smithing.rows(gs, friend).is_empty():
			return "The guest's gift failed: '%s'." % said
		_now += 1000000
		_host_sync.tick(_now)
		return "" if _both(func() -> bool: return copy.smith_tools == gs.smith_tools) else "The tools did not reach the guest.")


func test_a_farm_without_it_has_no_new_chore() -> String:
	return _with(func(gs: GameStateScript) -> String:
		while GameClock.get_day_index() < 60:
			GameClock.elapsed_days += 1.0
			gs._on_time_advanced(1.0)
		if gs.is_in_service(Smithing.ID) or Smithing.STANDARD_ID in gs.standard_ids():
			return "It came into service by itself."
		gs.audit_grace_used = true
		gs._run_audit(60)
		for line: Dictionary in gs.audit_log[-1]["lines"]:
			if line["instrument_id"] in [Smithing.ID, Smithing.STANDARD_ID]:
				return "The audit looked at %s." % line["instrument_id"]
		for line: String in gs.phone_log:
			if line.containsn("forge thermometer") or line.containsn("melting point"):
				return "The phone said: " + line
		return "", false)
