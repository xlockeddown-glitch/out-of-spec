extends "res://tests/coop_farm.gd"

const HOST := GameState.HOST_PLAYER_ID
const PAL := "player_2"
const OTHER := "player_3"


func _cut(id: String = "ruby", day: int = 3) -> Dictionary:
	return {"gem": id, "carat_tenths": 30, "clarity": 812, "place": "mine_crawl", "day": day,
		"clean": true, "named": id, "cut_tenths": 18, "cut_grade": 90, "density": 400}


func _with(body: Callable) -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(982)
	for who: String in [HOST, PAL, OTHER]:
		farm.player_places[who] = [ZonePresence.DOME, 0]
	var problem: Variant = body.call(farm)
	farm.free()
	return problem if problem is String else "The case check stopped early."


func _total(farm: Node) -> int:
	var count := 0
	for who: String in farm.gem_state:
		count += Gems.pouch(farm, who).size()
	for row: Dictionary in farm.gem_case.values():
		count += int(not row.is_empty())
	return count


func test_swaps_and_refusals_preserve_every_stone() -> String:
	return _with(func(farm: GameStateScript) -> String:
		var one := _cut()
		var two := _cut("ruby", 4)
		var rough := _cut("ruby", 5)
		rough.erase("cut_tenths")
		rough.erase("cut_grade")
		var full := [two, rough]
		while full.size() < Gems.limit():
			full.append(_cut("opal", full.size()))
		farm.gem_state = {PAL: {"stones": [one]}, HOST: {"stones": full}, OTHER: {"stones": [_cut("ruby", 6)]}}
		var total := _total(farm)
		var counts: Array[int] = []
		farm.gem_pouch_changed.connect(func() -> void: counts.append(_total(farm)))
		if farm.gem_case_put(Gems.stamp(one), PAL) != "" or farm.gem_case.ruby != one.merged({"by": PAL}):
			return "The cushion did not keep the whole row."
		var before := farm.gem_state.duplicate(true)
		var owner := CoopUI.player_name(PAL, farm)
		if not owner in farm.gem_case_take("ruby", Gems.stamp(one), OTHER) or not owner in farm.gem_case_put(Gems.stamp(_cut("ruby", 6)), OTHER):
			return "Another player could take or replace the stone."
		if farm.gem_case_put(Gems.stamp(rough), HOST) != GemCase.UNCUT or farm.gem_case_take("ruby", Gems.stamp(one), HOST) != GemCase.FULL:
			return "An uncut stone went in, or a full pouch took a stone."
		if farm.gem_case_put(Gems.stamp(one), PAL) != Gems.STALE_TEXT or farm.gem_case_take("opal", Gems.stamp(one), PAL) != Gems.STALE_TEXT:
			return "A repeated put or a wrong cushion worked."
		if before != farm.gem_state or farm.gem_case_put(Gems.stamp(two), HOST) != "":
			return "A refusal moved a stone or the full pouch blocked a swap."
		if farm.gem_case.ruby != two.merged({"by": HOST}) or full[0] != one or full.size() != Gems.limit():
			return "The swap lost a field or left the former owner on the row."
		if farm.gem_case_put(Gems.stamp(two), HOST) != Gems.STALE_TEXT or farm.gem_case_take("ruby", Gems.stamp(one), HOST) != Gems.STALE_TEXT:
			return "A stale card moved the new stone."
		return "" if counts == [total, total] and _total(farm) == total else "A transfer changed the total.")


func test_guest_commands_and_first_display_xp() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		var stone := _cut("watermelon_tourmaline")
		stone.place = "singing_cave"
		var stamp := Gems.stamp(stone)
		var xp := int(GemCase.data.first_xp)
		farm.gem_state[who] = {"stones": [stone, _cut()]}
		var told: Array[bool] = []
		copy.gem_pouch_changed.connect(func() -> void: told.append(copy.gem_case.get(stone.gem, {}).is_empty()))
		farm.player_places[who] = [ZonePresence.FARM, 0]
		if _works(guest, &"gem_case_put", [stamp]) != GemCase.NOT_HERE:
			return "The case worked outside the dome."
		farm.player_places[who] = [ZonePresence.DOME, 0]
		for round_number: int in 2:
			if _works(guest, &"gem_case_put", [stamp]) != "" or _works(guest, &"gem_case_put", [stamp]) != Gems.STALE_TEXT:
				return "The host did not accept the first put and refuse the repeat."
			if xp <= 0 or farm.skill_xp("prospecting", who) != xp or farm.skill_xp("prospecting", HOST) != 0:
				return "The first display paid the wrong player or paid twice."
			_now += 1000000
			_host_sync.tick(_now)
			if not _both(func() -> bool: return copy.gem_state == farm.gem_state) or told.is_empty() or told.back():
				return "The guest missed a display."
			if _works(guest, &"gem_case_take", [stone.gem, stamp]) != "" or _works(guest, &"gem_case_take", [stone.gem, stamp]) != Gems.STALE_TEXT:
				return "The guest could not take exactly one stone."
			if Gems.pouch(farm, who).back() != stone or _total(farm) != 2:
				return "The guest lost a stone."
			_now += 1000000
			_host_sync.tick(_now)
			if not _both(func() -> bool: return copy.gem_state == farm.gem_state) or not told.back():
				return "The guest missed a removal."
		return "" if _works(guest, &"gem_case_put", [Gems.stamp(_cut())]) == "" and farm.skill_xp("prospecting", who) == xp * 2 else "A second gem paid nothing.")


func test_the_host_can_recover_a_forgotten_guests_stone_after_load() -> String:
	return _with(func(farm: GameStateScript) -> String:
		farm.guest_ids["old"] = PAL
		farm.gem_state[PAL] = {"stones": [_cut(), _cut("opal")]}
		var stamp := Gems.stamp(_cut())
		if farm.gem_case_put(stamp, PAL) != "":
			return "The guest could not put in a stone."
		farm._forget_a_guest([HOST] as Array[String])
		# Through the bytes a save file holds.
		var whole: Dictionary = SaveGame.snapshot()
		whole.farm = farm.farm_to_dict()
		var found: Dictionary = SaveGame.from_file_bytes(SaveGame.to_file_bytes(whole), "Test")
		if not found.has("data"):
			return found.problem
		var saved: Dictionary = found.data.farm
		if farm.farm_from_dict(saved) != "" or farm.gem_state.has(PAL) or farm.gem_case.get("ruby", {}).get("by") != PAL:
			return "The stone did not survive a forgotten guest and a load."
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		if farm.gem_case_take("ruby", stamp, HOST) != "" or Gems.pouch(farm, HOST) != [_cut()]:
			return "The host could not collect the stone."
		if farm.farm_from_dict(farm.farm_to_dict()) != "":
			return "An empty cushion did not load."
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		if farm.gem_case_put(stamp, HOST) != "" or farm.skill_xp("prospecting", HOST) != 0:
			return "The farm forgot its first ruby."
		saved.gem_state.erase(GemCase.KEY)
		return "" if farm.farm_from_dict(saved) == "" and farm.gem_case.is_empty() else "An older save did not clear the case.")


func test_invalid_cushions_do_not_load() -> String:
	return _with(func(farm: GameStateScript) -> String:
		var row := _cut().merged({"by": PAL})
		var rough := row.duplicate()
		rough.erase("cut_grade")
		rough.erase("cut_tenths")
		var saved := farm.farm_to_dict()
		for bad: Variant in [[], {"glass": {}}, {"opal": row}, {"ruby": rough}, {"ruby": _cut()}, {"ruby": 1},
				{"ruby": row.merged({"by": 2}, true)}, {"ruby": row.merged({"by": ""}, true)},
				{"ruby": row.merged({"density": -1}, true)}, {"ruby": row.merged({"cut_tenths": 31}, true)},
				{"ruby": row.merged({"extra": true})}]:
			saved.gem_state[GemCase.KEY] = bad
			if farm.farm_from_dict(saved) == "" or not farm.gem_case.is_empty():
				return "A broken case loaded: %s" % [bad]
		return "")


func test_a_displayed_find_cannot_also_be_in_a_pouch() -> String:
	return _with(func(farm: GameStateScript) -> String:
		var spot := ""
		for i: int in 500:
			spot = "spot%d" % i
			Gems.find(farm, "mine_crawl", spot, PAL)
			if not Gems.pouch(farm, PAL).is_empty():
				break
		if Gems.pouch(farm, PAL).is_empty():
			return "The setup found no stone."
		var found: Dictionary = Gems.pouch(farm, PAL)[0]
		var rough := found.duplicate()
		found.merge({"named": found.gem, "clean": true, "cut_grade": 90, "cut_tenths": 5})
		if farm.gem_case_put(Gems.stamp(found), PAL) != "":
			return "The cut stone did not go on display."
		Gems.find(farm, "mine_crawl", spot, HOST)
		if _total(farm) != 1:
			return "The same spot gave its stone twice."
		var saved := farm.farm_to_dict()
		saved.gem_state[HOST] = {"stones": [rough]}
		return "" if farm.farm_from_dict(saved) != "" and _total(farm) == 1 else "A second copy loaded in a pouch.")
