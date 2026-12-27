extends "res://tests/coop_farm.gd"

const HOST: String = GameState.HOST_PLAYER_ID
const LEVELS: Array[int] = [9, 10, 29, 30, 59, 60]


func _levels(farm: GameStateScript, who: String, skill: String, level: int) -> void:
	farm.player_skill_xp = {HOST: {skill: farm.xp_for_level(69 - level)}, who: {skill: farm.xp_for_level(level)}}
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)


func test_vent_trail() -> String:
	return preload("res://tests/test_level_rewards.gd").new()._visit(func(scene: WalkAreaScene, who: String) -> String:
		for level: int in LEVELS:
			GameState.give_skill_xp("navigation", GameState.xp_for_level(level) - GameState.skill_xp("navigation", who), who)
			var scale: float = 2.0 if level >= 60 else 1.5 if level >= 30 else 1.0
			if not is_equal_approx(scene.vent_map.trail_radius(), VentMap.PX * 0.17 * scale):
				return "Wrong trail at %d." % level
		return "", VentMaze.ID)


func test_case_press_limits() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		preload("res://tests/test_stray_cases.gd").new()._stand(farm, who)
		var day: int = GameClock.get_day_index()
		var keys: String = "".join(StrayCases.pins(farm.world_seed, day, 0))
		for i: int in LEVELS.size():
			var factor: float = [1.0, 1.15, 1.15, 1.3, 1.3, 1.5][i]
			var clean: int = roundi(11 * factor)
			var tidy: int = roundi(17 * factor)
			for count: int in [clean, clean + 1, tidy, tidy + 1]:
				farm.stray_cases = {}
				_levels(farm, who, "bypass", LEVELS[i])
				var presses: String = keys.right(1).repeat(count - 5) + keys
				var grade: String = "clean" if count <= clean else "tidy" if count <= tidy else "open"
				var answer: Dictionary = _ask(guest, &"open_stray_case", [day, 0, presses, grade])
				if answer.get("grade") != grade:
					return "Bypass %d, %d presses got %s." % [LEVELS[i], count, answer]
		return "")


const Lamps: GDScript = preload("res://scripts/world/lamp_strings.gd")
const Trip: GDScript = preload("res://tests/test_twelve_hundred_tall.gd")


func test_lamp_box_and_tidy_grade() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		Trip.stand(farm, who, Lamps.AT)
		var day: int = GameClock.get_day_index()
		for level: int in LEVELS:
			farm.lamp_strings = {}
			var daily: int = 3 + int(level >= 10) + int(level >= 60)
			for slot: int in daily + 1:
				_levels(farm, who, "electrics", level)
				var job: Lamps = Lamps.new(Lamps.draw(farm.world_seed, day, slot))
				for i: int in 5 * job.faults:
					job.touch(1)
				for lamp: int in job.dead.duplicate():
					job.swap(lamp)
				var grade: String = "neat" if level >= 30 else "tidy"
				var reply: Dictionary = _ask(guest, &"mend_lamps", [day, slot, job.history, grade])
				if reply.ok != (slot < daily) or (reply.ok and reply.xp != (3 if level >= 30 else 2)):
					return "Electrics %d, slot %d got %s." % [level, slot, reply]
			if not Lamps.valid(farm.lamp_strings) or farm.lamp_strings.players[who].neat != (daily if level >= 30 else 0):
				return "Wrong saved strings at %d." % level
		return "")


func test_rare_patch_is_personal_and_stays_brushed() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var bonus_day: int = -1
		var slot: int = -1
		var counts: Array[int] = [0, 0]
		for day: int in 3000:
			for i: int in 3:
				var ordinary: bool = OldShapes.layer(384, day, i, 59) != 3
				var rare: bool = OldShapes.layer(384, day, i, 60, false, 1.5) == 3
				if not ordinary and not rare:
					return "Lost a rare patch."
				counts[0] += int(not ordinary)
				counts[1] += int(rare)
				if ordinary and rare and bonus_day < 0:
					bonus_day = day
					slot = i
		if bonus_day < 0 or absi(counts[0] - 1000) > 100 or absi(counts[1] - 1500) > 100:
			return "Wrong rare odds %s." % [counts]
		GameClock.elapsed_days = GameClock.elapsed_at_hour(bonus_day, 9)
		var sites: Array[Vector2] = OldShapes.sites(384, bonus_day)
		if sites.size() <= slot:
			return "No bonus patch."
		for id: String in [HOST, who]:
			_walk(id, sites[slot])
		_levels(farm, who, "archaeology", 59)
		if farm.shape_start(slot, bonus_day, 3, true, who).get("band") != 0:
			return "Rare too soon."
		farm.shape_cancel(who)
		_levels(farm, who, "archaeology", 60)
		farm.player_skill_xp[HOST].archaeology = farm.xp_for_level(59)
		if farm.shape_quick(slot, bonus_day, who).ok or not farm.shape_quick(slot, bonus_day, HOST).ok:
			return "Wrong player needs a careful hand."
		var turn: Dictionary = farm.shape_start(slot, bonus_day, MinigameSettings.Mode.OFF, true, who)
		if turn.get("band") != 3 or not farm.shape_finish(turn.ticket, MiningBar.OFF_SCORE, who).ok:
			return "Missing rare turn."
		farm.player_skill_xp[HOST].archaeology = farm.xp_for_level(60)
		return "" if not farm.shape_start(slot, bonus_day, 3, true, HOST).ok else "Leveling reopened a find.")


func test_chats_gifts_and_chimes_over_ten_days() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		for i: int in LEVELS.size():
			farm.npc_bonds = {}
			var chats: int = 0
			var xp: int = 0
			for day: int in range(i * 10, i * 10 + 10):
				GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 9)
				_levels(farm, who, "relationships", LEVELS[i])
				farm.player_places.erase(who)
				farm.walkers_node.on_moon.erase(who)
				var before: int = NpcMoods.bond(farm, "bram", who).friendship
				if farm.talk_to_npc("bram", who) != "" or farm.talk_to_npc("bram", who) != "":
					return "No chat."
				chats += NpcMoods.bond(farm, "bram", who).friendship - before
				farm.harvest_bin.append({"crop_id": "biscuit_reed"})
				if farm.npc_gift("bram", "biscuit_reed", who) != "":
					return "No gift."
				Trip.stand(farm, who, GameState.Chimes.AT)
				var prior: int = farm.skill_xp("relationships", who)
				var reply: Dictionary = farm.play_it_back(day, 0, GameState.Chimes.tune(384, day, 0), who)
				if not reply.ok or reply.xp != farm.skill_xp("relationships", who) - prior:
					return "Chime receipt disagrees with XP."
				xp += reply.xp
			var factor: int = [10, 11, 11, 12, 12, 13][i]
			var bond: int = NpcMoods.bond(farm, "bram", who).friendship
			if chats != 2 * factor or xp != chats or bond != 7 * factor:
				return "Relationships %d got %d chats, %d total and %d XP." % [LEVELS[i], chats, bond, xp]
		return "")


func test_shuttle_page_matches_guest_booking() -> String:
	var previous: String = GameState.local_player_id
	var xp: Dictionary = GameState.player_skill_xp
	var error: String = _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		GameState.local_player_id = who
		GameClock.elapsed_days = 3.0 / 24.0
		farm.shuttle_licensed = true
		for i: int in LEVELS.size():
			_levels(farm, who, "piloting", LEVELS[i])
			GameState.player_skill_xp = farm.player_skill_xp.duplicate(true)
			farm.shuttle_trips.clear()
			farm.player_places.clear()
			_walk(HOST, Shuttle.TERMINAL_AT)
			_walk(who, Shuttle.TERMINAL_AT)
			var fare: int = [40, 38, 38, 36, 36, 34][i]
			var party: Array[String] = ["Guest"]
			var lines: Array[String] = ShuttleUI.party_lines(true, party)
			var page: ShuttleUI = preload("res://tests/test_shuttle_ui.gd").new()._open_panel()
			page._party_ids.assign([who, HOST])
			page._refresh_moon_books()
			var price: String = page._moon_cards[Shuttle.DEIMOS].price.text
			page.free()
			if lines[0] != Shuttle.text("terminal_fare") % str(fare) or lines[2] != Shuttle.text("terminal_total") % str(2 * fare) or price != "%d CR" % (2 * fare):
				return "Piloting %d showed %s and %s." % [LEVELS[i], lines, price]
			farm.credits = 2 * fare - 1
			var args: Array = [Shuttle.DEIMOS, [who, HOST]]
			if _ask(guest, &"book_shuttle", args) == "" or farm.credits != 2 * fare - 1:
				return "Short fare accepted."
			farm.credits += 1
			var reply: Variant = _ask(guest, &"book_shuttle", args)
			if reply != "" or farm.credits != 0:
				return "Piloting %d left %d CR. %s" % [LEVELS[i], farm.credits, reply]
		return "")
	GameState.local_player_id = previous
	GameState.player_skill_xp = xp
	return error


func test_bad_fare_keeps_base_price() -> String:
	var rows: Dictionary = DataManager._records[&"skills"]["perks"]
	var good: Dictionary = rows[&"shuttle_fare"]
	var farm: GameStateScript = GameStateScript.new()
	farm.player_skill_xp = {HOST: {"piloting": farm.xp_for_level(60)}}
	var error: String = ""
	for broken: Dictionary in [{"steps": [null]}, {"skill": "navigation"}, {"steps": [{"level": 60, "value": NAN}]}]:
		rows[&"shuttle_fare"] = good.merged(broken, true)
		if farm.expedition_cost(2, HOST).fare != 2 * Shuttle.fare() or "%" in farm.skill_up_text("piloting", 60):
			error = "A broken fare gave or promised a discount."
	rows[&"shuttle_fare"] = good
	farm.free()
	return error
