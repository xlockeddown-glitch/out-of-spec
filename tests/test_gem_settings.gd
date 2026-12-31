extends "res://tests/coop_farm.gd"
## A cut gem set in a player's own tool, and the one tool they carry.

const ME := GameState.HOST_PLAYER_ID
const FRIEND := "player_2"
const BENEFITS := {
	"ruby": "suit_wear", "star_sapphire": "suit_wear", "peridot": "ore", "emerald": "ore",
	"tidestone": "water", "opal": "water", "frostlight": "heat", "emberheart": "cold",
	"ringlight": "light", "cats_eye": "light", "duskglass": "stamina", "dustrose": "stamina",
	"alexandrite": "stamina", "watermelon_tourmaline": "stamina",
}


func _cut(id: String = "ruby", day: int = 3, grade: int = 80) -> Dictionary:
	return {"gem": id, "carat_tenths": 30, "clarity": 500, "place": "mine_crawl", "day": day,
		"clean": true, "named": id, "cut_tenths": 18, "cut_grade": grade, "density": 400}


func _own(gs: GameStateScript) -> String:
	gs.credits = 5000
	gs.crystal_ore = 200
	gs.stone = 200
	gs.tier1_unlocked = true
	gs.lab_xp = gs.xp_for_level(20)
	gs.player_skill_xp[ME] = {"smithing": gs.xp_for_level(20)}
	gs.player_places[ME] = [ZonePresence.DOME, 0]
	var bought := gs.buy_standard(Smithing.STANDARD_ID)
	if bought != "":
		return bought
	gs.calibrate(Smithing.ID)
	gs.get_sensor(Smithing.ID).error = 0.0
	return ""


func _local(body: Callable, owned: bool = true) -> String:
	var held: Array = [GameClock.elapsed_days, FarmCommands.guest]
	var players: Array[String] = CoopSession.players.duplicate()
	var beds: Array[String] = CoopBeds.in_bed.duplicate()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 8.0)
	FarmCommands.guest = false
	var gs: GameStateScript = GameStateScript.new()
	var commands: Node = CommandsScript.new()
	commands.state = gs
	gs.build_registry()
	gs.set_world_seed(979)
	gs.reset_credibility()
	var problem := _own(gs) if owned else ""
	if problem == "" and not owned:
		gs.player_places[ME] = [ZonePresence.DOME, 0]
	if problem == "":
		problem = body.call(gs, commands)
	commands.free()
	gs.free()
	CoopSession.players.assign(players)
	CoopBeds.in_bed.assign(beds)
	GameClock.elapsed_days = held[0]
	FarmCommands.guest = held[1]
	return problem


func _host_ask(commands: Node, action: StringName, args: Array, who: String = ME) -> String:
	return str(commands.execute(who, action, args))


func _friend(gs: GameStateScript) -> void:
	CoopSession.players.assign([ME, FRIEND])
	gs.guest_ids["pal"] = FRIEND
	gs.player_places[FRIEND] = [ZonePresence.DOME, 0]
	gs.player_places[ME] = [ZonePresence.DOME, 0]


func _held(gs: GameStateScript) -> Array:
	return [gs.gem_state.duplicate(true), gs.stone, gs.crystal_ore, gs.skill_xp("smithing", ME), gs.credits]


func _forge(commands: Node, who: String = ME) -> String:
	return _host_ask(commands, &"forge_tool", ["hoe", 795, 332, 80], who)


func test_the_host_sets_and_takes_a_gem() -> String:
	return _local(func(gs: GameStateScript, commands: Node) -> String:
		if not Smithing.worked(_forge(commands)) or Smithing.rows(gs, ME).size() != 1:
			return "The hoe was not forged."
		var stone := _cut()
		gs.gem_state[ME] = {"stones": [stone, _cut("opal", 4)]}
		var id: int = Smithing.rows(gs, ME)[0].id
		var xp: int = gs.skill_xp("smithing", ME)
		var credits: int = gs.credits
		if _host_ask(commands, &"set_gem", [id, Gems.stamp(stone)]) != "" or Smithing.rows(gs, ME)[0].get("gem") != stone:
			return "The host did not set the whole stone."
		if Gems.pouch(gs, ME) != [_cut("opal", 4)] or gs.skill_xp("smithing", ME) != xp or gs.credits != credits:
			return "Setting a gem changed the other stone, the practice, or the credits."
		if _host_ask(commands, &"unset_gem", [id]) != "" or Gems.pouch(gs, ME).back() != stone or Smithing.rows(gs, ME)[0].has("gem"):
			return "The host did not get the same stone back."
		return "" if Gems.pouch(gs, ME)[0] == _cut("opal", 4) else "The other stone moved.")


func test_a_guest_sets_and_takes_a_gem() -> String:
	return _play(func(gs: GameStateScript, guest: Node) -> String:
		var owned := _own(gs)
		if owned != "":
			return owned
		var friend: String = guest.commands.state.local_player_id
		gs.player_places[friend] = [ZonePresence.DOME, 0]
		var stone := _cut("emerald", 6, 40)
		gs.gem_state[friend] = {"stones": [stone]}
		if _works(guest, &"forge_tool", ["hoe", 795, 332, 80]) == "" or Smithing.rows(gs, friend).size() != 1:
			return "The guest forged nothing."
		var id: int = Smithing.rows(gs, friend)[0].id
		gs.player_places[friend] = [ZonePresence.FARM, 0]
		if _works(guest, &"set_gem", [id, Gems.stamp(stone)]) != Smithing.NOT_HERE or Gems.pouch(gs, friend) != [stone]:
			return "A guest set a gem outside the dome."
		gs.player_places[friend] = [ZonePresence.DOME, 0]
		var xp: int = gs.skill_xp("smithing", friend)
		if _works(guest, &"set_gem", [id, Gems.stamp(stone)]) != "" or Smithing.rows(gs, friend)[0].get("gem") != stone \
				or not Gems.pouch(gs, friend).is_empty() or gs.skill_xp("smithing", friend) != xp:
			return "The guest's stone did not move into the tool."
		if _works(guest, &"unset_gem", [id]) != "" or Gems.pouch(gs, friend) != [stone] or Smithing.rows(gs, friend)[0].has("gem"):
			return "The guest did not get the stone back."
		if _works(guest, &"carry_tool", [id]) != "" or gs.gem_state[Smithing.KEY].carried != {friend: id}:
			return "The guest did not carry the tool."
		_now += 1000000
		_host_sync.tick(_now)
		var copy: GameStateScript = guest.commands.state
		return "" if _both(func() -> bool: return copy.gem_state == gs.gem_state) else "The guest's copy kept the stone.")


func test_refusals_leave_the_pouch_and_the_tool() -> String:
	return _local(func(gs: GameStateScript, commands: Node) -> String:
		if not Smithing.worked(_forge(commands)):
			return "The hoe was not forged."
		var id: int = Smithing.rows(gs, ME)[0].id
		var rough := _cut("ruby", 8)
		rough.erase("cut_tenths")
		rough.erase("cut_grade")
		var stone := _cut()
		gs.gem_state[ME] = {"stones": [rough, stone]}
		_friend(gs)
		gs.gem_state[FRIEND] = {"stones": [_cut("opal")]}
		var before := _held(gs)
		gs.player_places[ME] = [ZonePresence.FARM, 0]
		if _host_ask(commands, &"set_gem", [id, Gems.stamp(stone)]) != Smithing.NOT_HERE or _held(gs) != before:
			return "Setting worked outside the dome."
		if _host_ask(commands, &"unset_gem", [id]) != Smithing.NOT_HERE or _held(gs) != before:
			return "The tool could be opened outside the dome."
		gs.player_places[ME] = [ZonePresence.DOME, 0]
		if _host_ask(commands, &"set_gem", [99, Gems.stamp(stone)]) != Smithing.NO_TOOL or _held(gs) != before:
			return "A missing tool took a stone."
		if _host_ask(commands, &"set_gem", [id, Gems.stamp(stone)], FRIEND) != Smithing.NO_TOOL or _held(gs) != before:
			return "A guest could set a stone in the host's tool."
		if _host_ask(commands, &"set_gem", [id, Gems.stamp(_cut("opal"))]) != Gems.STALE_TEXT or _held(gs) != before:
			return "The host took a stone from the guest's pouch."
		if _host_ask(commands, &"set_gem", [id, Gems.stamp(rough)]) != Smithing.NOT_CUT or _held(gs) != before:
			return "An uncut stone was set."
		if _host_ask(commands, &"set_gem", [id, "gone"]) != Gems.STALE_TEXT or _held(gs) != before:
			return "A missing stamp was set."
		if _host_ask(commands, &"unset_gem", [id]) != Smithing.NOT_SET or _held(gs) != before:
			return "An empty tool gave up a stone."
		if _host_ask(commands, &"set_gem", [id, Gems.stamp(stone)]) != "":
			return "The cut stone did not set."
		before = _held(gs)
		if _host_ask(commands, &"set_gem", [id, Gems.stamp(rough)]) != Smithing.ALREADY_SET or _held(gs) != before:
			return "A second stone replaced the first."
		if _host_ask(commands, &"unset_gem", [id], FRIEND) != Smithing.NO_TOOL or _held(gs) != before:
			return "A guest took the stone out of the host's tool."
		if _host_ask(commands, &"carry_tool", [id], FRIEND) != Smithing.NO_TOOL or _held(gs) != before:
			return "A guest carried the host's tool."
		return "")


func test_no_thermometer_and_a_full_pouch() -> String:
	var bare := _local(func(gs: GameStateScript, commands: Node) -> String:
		gs.gem_state[ME] = {"stones": [_cut()]}
		gs.gem_state[Smithing.KEY] = {"next": 2, "reforged": {}, "tools": {ME: [{"id": 1, "kind": "hoe", "maker": ME,
			"maker_name": "Doc", "day": 0, "hard_tenths": 520, "shape": 80}]}}
		var before := _held(gs)
		if _host_ask(commands, &"set_gem", [1, Gems.stamp(_cut())]) != Smithing.NOT_OWNED or _held(gs) != before:
			return "A farm without the thermometer set a gem."
		if _host_ask(commands, &"unset_gem", [1]) != Smithing.NOT_OWNED or _held(gs) != before:
			return "A farm without the thermometer took a gem out."
		return "", false)
	if bare != "":
		return bare
	return _local(func(gs: GameStateScript, commands: Node) -> String:
		if not Smithing.worked(_forge(commands)):
			return "The hoe was not forged."
		var id: int = Smithing.rows(gs, ME)[0].id
		var stone := _cut()
		gs.gem_state[ME] = {"stones": [stone]}
		if _host_ask(commands, &"set_gem", [id, Gems.stamp(stone)]) != "":
			return "The stone did not set."
		var packed: Array = []
		for day: int in Gems.limit():
			packed.append(_cut("opal", 20 + day))
		gs.gem_state[ME] = {"stones": packed}
		var before := _held(gs)
		if _host_ask(commands, &"unset_gem", [id]) != GemCase.FULL or _held(gs) != before:
			return "A full pouch took the stone back."
		gs.gem_state[ME].stones.pop_back()
		if _host_ask(commands, &"unset_gem", [id]) != "" or Gems.pouch(gs, ME).back() != stone:
			return "A pouch with one free place did not take the stone."
		return "")


func test_a_farm_full_of_pouches_keeps_the_stone_in_the_tool() -> String:
	return _local(func(gs: GameStateScript, commands: Node) -> String:
		if not Smithing.worked(_forge(commands)):
			return "The hoe was not forged."
		var id: int = Smithing.rows(gs, ME)[0].id
		Smithing.rows(gs, ME)[0]["gem"] = _cut()
		gs.gem_state.erase(ME)
		for i: int in Cooking.MAX_PLAYERS_SAVED:
			gs.gem_state["player_%d" % (i + 10)] = {"stones": [_cut("opal")]}
		var before := _held(gs)
		if _host_ask(commands, &"unset_gem", [id]) != Smithing.NO_POUCH_ROOM or _held(gs) != before:
			return "A stone came out with no pouch to go in."
		gs.gem_state.erase("player_10")
		return "" if _host_ask(commands, &"unset_gem", [id]) == "" and Gems.pouch(gs, ME) == [_cut()] else "The stone did not come out once there was room.")


func test_only_work_that_happened_gets_a_player_out_of_bed() -> String:
	var beds: Array[String] = CoopBeds.in_bed.duplicate()
	var said := _local(func(gs: GameStateScript, commands: Node) -> String:
		if not Smithing.worked(_forge(commands)):
			return "The hoe was not forged."
		var id: int = Smithing.rows(gs, ME)[0].id
		var stone := _cut()
		gs.gem_state[ME] = {"stones": [stone]}
		for ask: Array in [[&"set_gem", [id, "gone"], [id, Gems.stamp(stone)]], [&"carry_tool", [99], [id]], [&"unset_gem", [99], [id]]]:
			CoopBeds.in_bed.assign([ME])
			if _host_ask(commands, ask[0], ask[1]) == "" or not ME in CoopBeds.in_bed:
				return "A refused %s got the player out of bed." % ask[0]
			if _host_ask(commands, ask[0], ask[2]) != "" or ME in CoopBeds.in_bed:
				return "%s left the player in bed." % ask[0]
		return "")
	CoopBeds.in_bed.assign(beds)
	return said


func test_scrap_give_and_rework_keep_the_stone() -> String:
	return _local(func(gs: GameStateScript, commands: Node) -> String:
		_friend(gs)
		if not Smithing.worked(_forge(commands)) or not Smithing.worked(_forge(commands)):
			return "The hoes were not forged."
		var first: int = Smithing.rows(gs, ME)[0].id
		var second: int = Smithing.rows(gs, ME)[1].id
		var stone := _cut()
		gs.gem_state[ME] = {"stones": [stone]}
		if _host_ask(commands, &"set_gem", [first, Gems.stamp(stone)]) != "":
			return "The stone did not set."
		var before := _held(gs)
		if _host_ask(commands, &"scrap_tool", [first]) != Smithing.GEM_OUT_SCRAP or _held(gs) != before:
			return "Scrapping destroyed a set stone."
		if _host_ask(commands, &"give_tool", [first, FRIEND]) != Smithing.GEM_OUT_GIVE or _held(gs) != before:
			return "Giving away lost a set stone."
		var gem: Dictionary = Smithing.rows(gs, ME)[0].gem.duplicate(true)
		if not Smithing.worked(_host_ask(commands, &"reforge_tool", [first, 795, 200, 40])) or Smithing.rows(gs, ME)[0].gem != gem:
			return "Rework changed the gem."
		if _host_ask(commands, &"carry_tool", [first]) != "" or _host_ask(commands, &"unset_gem", [first]) != "":
			return "The gem could not come back out after rework."
		if gs.gem_state[Smithing.KEY].carried.get(ME) != first:
			return "Taking out the stone put the tool back."
		if not Smithing.worked(_host_ask(commands, &"give_tool", [first, FRIEND])) or gs.gem_state[Smithing.KEY].carried.has(ME):
			return "Giving the carried tool left it carried."
		if _host_ask(commands, &"carry_tool", [second]) != "" or not Smithing.worked(_host_ask(commands, &"scrap_tool", [second])):
			return "The second tool did not scrap."
		return "" if not gs.gem_state[Smithing.KEY].carried.has(ME) else "Scrapping the carried tool left it carried.")


func test_a_set_stone_is_not_found_again() -> String:
	return _local(func(gs: GameStateScript, commands: Node) -> String:
		if not Smithing.worked(_forge(commands)):
			return "The hoe was not forged."
		var spot := ""
		for i: int in 800:
			spot = "heap%d" % i
			Gems.find(gs, "mine_crawl", spot, ME)
			if not Gems.pouch(gs, ME).is_empty():
				break
		if Gems.pouch(gs, ME).is_empty():
			return "The setup found no stone."
		var found: Dictionary = Gems.pouch(gs, ME)[0]
		found.merge({"named": found.gem, "clean": true, "cut_grade": 70, "cut_tenths": mini(5, int(found.carat_tenths))})
		var id: int = Smithing.rows(gs, ME)[0].id
		if _host_ask(commands, &"set_gem", [id, Gems.stamp(found)]) != "" or not Gems.pouch(gs, ME).is_empty():
			return "The found stone did not set."
		Gems.find(gs, "mine_crawl", spot, FRIEND)
		if not Gems.pouch(gs, FRIEND).is_empty() or Smithing.rows(gs, ME)[0].gem.gem != found.gem:
			return "The same spot gave its stone again."
		var later := 0
		for i: int in 800:
			Gems.find(gs, "mine_crawl", "other%d" % i, ME)
			later = Gems.pouch(gs, ME).size()
			if later > 0:
				break
		return "" if later == 1 else "A new spot found nothing.")


func test_carry_is_one_tool_and_only_in_the_dome() -> String:
	return _local(func(gs: GameStateScript, commands: Node) -> String:
		if not Smithing.worked(_forge(commands)) or not Smithing.worked(_forge(commands)):
			return "The hoes were not forged."
		var first: int = Smithing.rows(gs, ME)[0].id
		var second: int = Smithing.rows(gs, ME)[1].id
		var before := _held(gs)
		if _host_ask(commands, &"carry_tool", [0]) != "" or _held(gs) != before:
			return "Carrying nothing changed the book."
		if _host_ask(commands, &"carry_tool", [9]) != Smithing.NO_TOOL or _held(gs) != before:
			return "A missing tool was carried."
		gs.player_places[ME] = [ZonePresence.FARM, 0]
		if _host_ask(commands, &"carry_tool", [first]) != Smithing.CARRY_NOT_HERE or _held(gs) != before:
			return "A tool was picked up outside the dome."
		gs.player_places[ME] = [ZonePresence.DOME, 0]
		if _host_ask(commands, &"carry_tool", [first]) != "" or gs.gem_state[Smithing.KEY].carried.get(ME) != first:
			return "The first tool was not carried."
		if _host_ask(commands, &"carry_tool", [second]) != "" or gs.gem_state[Smithing.KEY].carried != {ME: second}:
			return "The player carried two tools."
		var xp: int = gs.skill_xp("smithing", ME)
		if _host_ask(commands, &"carry_tool", [0]) != "" or gs.gem_state[Smithing.KEY].carried.has(ME) or gs.skill_xp("smithing", ME) != xp:
			return "Putting the tool back paid practice or left it carried."
		if not Smithing.benefit(gs, ME).is_empty():
			return "A tool that is not carried gave a benefit."
		return "")


func test_every_gem_has_one_benefit_and_the_strength() -> String:
	return _local(func(gs: GameStateScript, commands: Node) -> String:
		var book: Dictionary = Smithing.numbers().gem_benefits
		if float(book.grade_at_zero) != 0.5 or float(book.out_of_range) != 0.7:
			return "The grade line or the out-of-range factor moved."
		if book.gems.size() != BENEFITS.size() or Gems.data().gems.size() != BENEFITS.size():
			return "A gem is missing a benefit, or a benefit has no gem."
		for id: String in Gems.data().gems:
			if not book.gems.has(id) or book.gems[id].kind != BENEFITS.get(id):
				return "%s is not the benefit in the book." % id
			if float(book.gems[id].best) < 0.10 or float(book.gems[id].best) > 0.25:
				return "%s is outside 0.10 to 0.25." % id
		if not Smithing.worked(_forge(commands)):
			return "The hoe was not forged."
		var id: int = Smithing.rows(gs, ME)[0].id
		var row: Dictionary = Smithing.rows(gs, ME)[0]
		if _host_ask(commands, &"carry_tool", [id]) != "" or not Smithing.benefit(gs, ME).is_empty():
			return "A carried tool with no gem gave a benefit."
		for gem: String in BENEFITS:
			var best: float = float(book.gems[gem].best)
			for grade: int in [0, 50, 100]:
				for ranged: bool in [true, false]:
					row["gem"] = {"gem": gem, "cut_grade": grade}
					row["hard_tenths"] = 520 if ranged else 200
					row["tested_tenths"] = 200 if ranged else 520
					var got := Smithing.benefit(gs, ME)
					var want := best * (0.5 + 0.5 * float(grade) / 100.0) * (1.0 if ranged else 0.7)
					if got.get("kind") != BENEFITS[gem] or not is_equal_approx(float(got.share), want):
						return "%s at grade %d gave %s." % [gem, grade, got]
					var up := Smithing.benefit_best(gem)
					if up.get("kind") != BENEFITS[gem] or not is_equal_approx(float(up.share), best):
						return "The up-to share for %s was %s." % [gem, up]
		row["gem"] = {"gem": "opal", "cut_grade": 100}
		row["hard_tenths"] = 520
		var carried := Smithing.benefit(gs, ME)
		var other := {"id": 9, "kind": "pickaxe", "maker": ME, "maker_name": "Doc", "day": 0, "hard_tenths": 560, "shape": 80,
			"gem": {"gem": "ruby", "cut_grade": 100}}
		Smithing.rows(gs, ME).append(other)
		if Smithing.benefit(gs, ME) != carried:
			return "A second set gem changed the carried benefit."
		return "")


func test_saves_round_trip_and_refuse_a_broken_book() -> String:
	return _local(func(gs: GameStateScript, commands: Node) -> String:
		if not Smithing.worked(_forge(commands)):
			return "The hoe was not forged."
		var stone := _cut("ruby", 3, 100)
		gs.gem_state[ME] = {"stones": [stone]}
		var id: int = Smithing.rows(gs, ME)[0].id
		if _host_ask(commands, &"set_gem", [id, Gems.stamp(stone)]) != "" or _host_ask(commands, &"carry_tool", [id]) != "":
			return "The save had nothing to keep."
		var whole := _file(gs)
		if whole.is_empty():
			return "The save did not pack."
		var again: GameStateScript = GameStateScript.new()
		again.build_registry()
		var problem := again.farm_from_dict(whole.farm)
		if problem != "" or again.smith_tools[ME][0].get("gem") != stone or again.gem_state[Smithing.KEY].carried.get(ME) != id:
			again.free()
			return "The load lost the gem or the carried tool: %s" % problem
		again.free()
		var old: Dictionary = _snapshot(gs)
		old.farm.gem_state[Smithing.KEY].erase(Smithing.CARRIED)
		old.farm.gem_state[Smithing.KEY].tools[ME][0].erase("gem")
		var old_file := _unpack(old)
		if not old_file.has("data"):
			return "An old save did not pack: %s" % old_file.get("problem", "")
		if gs.farm_from_dict(old_file.data.farm) != "" or gs.smith_tools[ME][0].has("gem") or gs.gem_state[Smithing.KEY].has(Smithing.CARRIED):
			return "An old save did not load."
		var rough := stone.duplicate(true)
		rough.erase("cut_tenths")
		rough.erase("cut_grade")
		var twin := stone.duplicate(true)
		var cases: Array = [
			["gem", 4, "not known"],
			["gem", stone.merged({"cut_grade": 101}, true), "cut that is not valid"],
			["gem", rough, "not cut"],
			["carried", {ME: 99}, "not on that rack"],
			["carried", {FRIEND: id}, "not on that rack"],
			["carried", {ME: float(id)}, "not on that rack"],
			["carried", [], "book that is not known"],
		]
		for bad: Array in cases:
			var broken: Dictionary = _snapshot(gs)
			if bad[0] == "gem":
				broken.farm.gem_state[Smithing.KEY].tools[ME][0]["gem"] = bad[1]
				broken.farm.gem_state[Smithing.KEY][Smithing.CARRIED] = {ME: id}
			else:
				broken.farm.gem_state[Smithing.KEY][Smithing.CARRIED] = bad[1]
			var refused := _unpack(broken)
			if not str(refused.get("problem", "")).contains(bad[2]):
				return "A save with %s should be refused: %s" % [bad[1], refused.get("problem", "It loaded.")]
		var pouch: Dictionary = _snapshot(gs)
		pouch.farm.gem_state[ME] = {"stones": [twin]}
		pouch.farm.gem_state[Smithing.KEY].tools[ME][0]["gem"] = twin
		if not str(_unpack(pouch).get("problem", "")).contains("a tool and a pouch"):
			return "The same stone loaded in a tool and a pouch."
		var shown: Dictionary = _snapshot(gs)
		shown.farm.gem_state[Smithing.KEY].tools[ME][0]["gem"] = twin
		shown.farm.gem_state[GemCase.KEY] = {"ruby": twin.merged({"by": ME})}
		if not str(_unpack(shown).get("problem", "")).contains("a tool and the case"):
			return "The same stone loaded in a tool and the case."
		var twice: Dictionary = _snapshot(gs)
		twice.farm.gem_state[Smithing.KEY].next = 3
		twice.farm.gem_state[Smithing.KEY].tools[ME].append(Smithing.rows(gs, ME)[0].merged({"id": 2, "gem": twin}, true))
		twice.farm.gem_state[Smithing.KEY].tools[ME][0]["gem"] = twin
		return "" if str(_unpack(twice).get("problem", "")).contains("two tools") else "One stone loaded in two tools.")


func test_a_forgotten_guest_leaves_no_carried_tool() -> String:
	return _local(func(gs: GameStateScript, commands: Node) -> String:
		_friend(gs)
		if not Smithing.worked(_forge(commands, FRIEND)):
			return "The guest forged nothing."
		var id: int = Smithing.rows(gs, FRIEND)[0].id
		var stone := _cut("opal", 11)
		gs.gem_state[FRIEND] = {"stones": [stone]}
		if _host_ask(commands, &"set_gem", [id, Gems.stamp(stone)], FRIEND) != "" or _host_ask(commands, &"carry_tool", [id], FRIEND) != "":
			return "The guest did not set and carry the tool."
		if not Smithing.worked(_forge(commands)):
			return "The host forged nothing."
		if _host_ask(commands, &"carry_tool", [Smithing.rows(gs, ME)[0].id]) != "":
			return "The host is not carrying a tool."
		gs._forget_a_guest([ME])
		var book: Dictionary = gs.gem_state.get(Smithing.KEY, {})
		if not Smithing.rows(gs, FRIEND).is_empty() or book.get(Smithing.CARRIED, {}).has(FRIEND):
			return "A forgotten guest kept a tool or a carried id."
		return "" if book.get(Smithing.CARRIED, {}).get(ME) == Smithing.rows(gs, ME)[0].id else "The host's carried tool was cleared.")


func test_the_longest_stamp_crosses_the_network() -> String:
	var stamp := "x".repeat(CoopSession.MAX_GEM_TEXT)
	var arguments := [1, stamp]
	if not CoopSession.plain_arguments(arguments, CoopSession.MAX_PLAYERS, "set_gem"):
		return "A stamp of %d letters was refused." % CoopSession.MAX_GEM_TEXT
	arguments[1] = stamp + "x"
	if CoopSession.plain_arguments(arguments, CoopSession.MAX_PLAYERS, "set_gem"):
		return "A stamp past %d letters was allowed." % CoopSession.MAX_GEM_TEXT
	if CoopSession.plain_arguments([stamp, stamp], CoopSession.MAX_PLAYERS, "set_gem"):
		return "A long text was allowed in the tool id."
	return _play(func(gs: GameStateScript, guest: Node) -> String:
		var owned := _own(gs)
		if owned != "":
			return owned
		var friend: String = guest.commands.state.local_player_id
		gs.player_places[friend] = [ZonePresence.DOME, 0]
		if not _works(guest, &"forge_tool", ["hoe", 795, 332, 80]).ends_with(Smithing.FINISHED):
			return "The guest forged nothing."
		var id: int = Smithing.rows(gs, friend)[0].id
		var stone := _cut("watermelon_tourmaline", 1000000000, 100)
		var gap := CoopSession.MAX_GEM_TEXT - Gems.stamp(stone).length()
		if gap < 1:
			return "The fixture is already past the stamp limit."
		stone.place += "x".repeat(gap)
		var seen := Gems.stamp(stone)
		if seen.length() != CoopSession.MAX_GEM_TEXT or seen.length() <= CoopSession.MAX_TEXT:
			return "The stamp is %d letters." % seen.length()
		gs.gem_state[friend] = {"stones": [stone]}
		if _works(guest, &"set_gem", [id, seen]) != "" or Smithing.rows(gs, friend)[0].get("gem") != stone:
			return "The host refused the longest stamp."
		return "")


func _snapshot(gs: GameStateScript) -> Dictionary:
	var whole: Dictionary = SaveGame.snapshot()
	whole.farm = gs.farm_to_dict()
	return whole


func _unpack(whole: Dictionary) -> Dictionary:
	return SaveGame.from_file_bytes(SaveGame.to_file_bytes(whole), "Test")


func _file(gs: GameStateScript) -> Dictionary:
	var found := _unpack(_snapshot(gs))
	return found.data if found.has("data") else {}
