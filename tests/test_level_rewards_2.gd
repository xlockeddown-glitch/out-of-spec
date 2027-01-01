extends "res://tests/coop_farm.gd"

const HOST: String = GameState.HOST_PLAYER_ID
const LEVELS: Array[int] = [9, 10, 19, 20, 29, 30, 44, 45, 59, 60]


func _levels(farm: GameStateScript, who: String, skill: String, level: int) -> void:
	farm.player_skill_xp = {HOST: {skill: farm.xp_for_level(69 - level)}, who: {skill: farm.xp_for_level(level)}}
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)


func test_vent_trail() -> String:
	return preload("res://tests/test_level_rewards.gd").new()._visit(func(scene: WalkAreaScene, who: String) -> String:
		GameState.give_skill_xp("navigation", GameState.xp_for_level(9), who)
		if GameState.take_skill_step("stride", who) != "":
			return "No On Foot path."
		for level: int in LEVELS:
			GameState.give_skill_xp("navigation", GameState.xp_for_level(level) - GameState.skill_xp("navigation", who), who)
			var scale: float = 2.0 if level >= 60 else 1.75 if level >= 45 else 1.5 if level >= 30 else 1.0
			if not is_equal_approx(scene.vent_map.trail_radius(), VentMap.PX * 0.17 * scale):
				return "Wrong trail at %d." % level
		var farm: GameStateScript = GameStateScript.new()
		farm.player_skill_xp = GameState.player_skill_xp.duplicate(true)
		farm.skill_picks = GameState.skill_picks.duplicate(true)
		farm.add_walk_distance(95.0, who)
		var gained: int = farm.skill_xp("stamina", who)
		farm.free()
		return "" if gained == 1 else "The wider trail lost Stride.", VentMaze.ID)


func test_case_press_limits() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		preload("res://tests/test_stray_cases.gd").new()._stand(farm, who)
		var day: int = GameClock.get_day_index()
		var limits: Array = [
			[[11, 17], [13, 20], [13, 20], [13, 21], [13, 21], [14, 22], [14, 22], [15, 24], [15, 24], [17, 26]],
			[[17, 27], [20, 31], [20, 31], [21, 33], [21, 33], [22, 35], [22, 35], [24, 38], [24, 38], [26, 41]]]
		for which: int in 2:
			var keys: String = "".join(StrayCases.pins(farm.world_seed, day, which))
			for i: int in LEVELS.size():
				var clean: int = limits[which][i][0]
				var tidy: int = limits[which][i][1]
				for count: int in [clean, clean + 1, tidy, tidy + 1]:
					farm.stray_cases = {}
					_levels(farm, who, "bypass", LEVELS[i])
					var presses: String = keys.right(1).repeat(count - keys.length()) + keys
					var grade: String = "clean" if count <= clean else "tidy" if count <= tidy else "open"
					var answer: Dictionary = _ask(guest, &"open_stray_case", [day, which, presses, grade])
					if answer.get("grade") != grade:
						return "Bypass %d, case %d, %d presses got %s." % [LEVELS[i], which, count, answer]
		return "")


## The guest's copy is one level behind (its claim is too low), or the claim is simply too good.
func test_the_host_grades_cases_and_lamps_itself() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		var day: int = GameClock.get_day_index()
		preload("res://tests/test_stray_cases.gd").new()._stand(farm, who)
		var keys: String = "".join(StrayCases.pins(farm.world_seed, day, 1))
		# Host level, presses, claim ("" is an honest guest one level behind), the host's grade.
		for row: Array in [[10, 20, "", "clean"], [10, 31, "", "tidy"], [60, 26, "", "clean"], [60, 41, "", "tidy"],
				[9, 18, "clean", "tidy"], [9, 28, "clean", "open"], [60, 42, "clean", "open"], [60, 55, "tidy", "open"]]:
			farm.stray_cases = {}
			copy.player_skill_xp = {who: {"bypass": copy.xp_for_level(row[0] - 1)}}
			var claim: String = row[2] if row[2] != "" else StrayCases.grade(7, row[1], copy.skill_perk("case_presses", who))
			_levels(farm, who, "bypass", row[0])
			var before: int = farm.skill_xp("bypass", who)
			var reply: Dictionary = _ask(guest, &"open_stray_case", [day, 1, keys.right(1).repeat(row[1] - 7) + keys, claim])
			if claim == row[3] or not reply.ok or reply.grade != row[3]:
				return "Case %s, claim %s got %s." % [row, claim, reply]
			if farm.stray_cases.players[who].clean != int(row[3] == "clean") \
					or farm.skill_xp("bypass", who) - before != {"clean": 3, "tidy": 2, "open": 1}[row[3]]:
				return "Case %s was saved or paid as another grade." % [row]
		Trip.stand(farm, who, Lamps.AT)
		# Host level, touches for each fault, claim, the host's grade.
		for row: Array in [[30, 6, "", "neat"], [29, 5, "neat", "tidy"], [29, 7, "neat", "done"], [30, 7, "neat", "done"]]:
			farm.lamp_strings = {}
			copy.player_skill_xp = {who: {"electrics": copy.xp_for_level(row[0] - 1)}}
			var job: Lamps = Lamps.new(Lamps.draw(farm.world_seed, day, 0))
			for i: int in row[1] * job.faults:
				job.touch(1)
			for lamp: int in job.dead.duplicate():
				job.swap(lamp)
			var claim: String = row[2] if row[2] != "" else job.grade(copy.skill_perk("tidy_neat", who) > 0)
			_levels(farm, who, "electrics", row[0])
			var reply: Dictionary = _ask(guest, &"mend_lamps", [day, 0, job.history, claim])
			if claim == row[3] or not reply.ok or reply.grade != row[3] or reply.xp != {"neat": 3, "tidy": 2, "done": 1}[row[3]] \
					or farm.lamp_strings.players[who].neat != int(row[3] == "neat"):
				return "Lamps %s, claim %s got %s." % [row, claim, reply]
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
		var middle: int = 0
		for day: int in 3000:
			for i: int in 3:
				var ordinary: bool = OldShapes.layer(384, day, i, 44) != 3
				var rare: bool = OldShapes.layer(384, day, i, 60, false, 1.5) == 3
				if not ordinary and not rare:
					return "Lost a rare patch."
				counts[0] += int(not ordinary)
				counts[1] += int(rare)
				middle += int(OldShapes.layer(384, day, i, 45, false, 1.25) == 3)
				if ordinary and rare and bonus_day < 0:
					bonus_day = day
					slot = i
		if bonus_day < 0 or absi(counts[0] - 1000) > 100 or absi(counts[1] - 1500) > 100 or absi(middle - 1250) > 100:
			return "Wrong rare odds %s, %d at 45." % [counts, middle]
		GameClock.elapsed_days = GameClock.elapsed_at_hour(bonus_day, 9)
		var sites: Array[Vector2] = OldShapes.sites(384, bonus_day)
		if sites.size() <= slot:
			return "No bonus patch."
		for id: String in [HOST, who]:
			_walk(id, sites[slot])
		_levels(farm, who, "archaeology", 44)
		if farm.shape_start(slot, bonus_day, 3, true, who).get("band") != 0:
			return "Rare too soon."
		farm.shape_cancel(who)
		_levels(farm, who, "archaeology", 60)
		farm.player_skill_xp[HOST].archaeology = farm.xp_for_level(44)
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
			# Two points for a chat and five for a gift, each spread in tenths over the ten days.
			var chatted: int = [20, 22, 22, 23, 23, 24, 24, 25, 25, 26][i]
			var given: int = [50, 55, 55, 58, 58, 60, 60, 63, 63, 65][i]
			var bond: int = NpcMoods.bond(farm, "bram", who).friendship
			if chats != chatted or xp != chats or bond != chatted + given:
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
			farm.shuttle_trips.clear()
			farm.player_places.clear()
			var copy: GameStateScript = guest.commands.state
			_host_sync.send_farm()
			if not _both(func() -> bool: return copy.player_skill_xp == farm.player_skill_xp):
				return "The guest missed the new levels."
			GameState.player_skill_xp = copy.player_skill_xp.duplicate(true)
			_walk(HOST, Shuttle.TERMINAL_AT)
			_walk(who, Shuttle.TERMINAL_AT)
			var fare: int = [40, 38, 38, 37, 37, 36, 36, 35, 35, 34][i]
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
	for broken: Dictionary in [{"steps": [null]}, {"skill": "navigation"}, {"id": []}, {"steps": [{"level": 60, "value": NAN}]}]:
		rows[&"shuttle_fare"] = good.merged(broken, true)
		if farm.expedition_cost(2, HOST).fare != 2 * Shuttle.fare() or "%" in farm.skill_up_text("piloting", 60):
			error = "A broken fare gave or promised a discount."
	rows[&"shuttle_fare"] = good
	farm.free()
	return error


func test_weights_share_answers_but_not_hints_or_limits() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		farm.credits = 5000
		farm.shuttle_licensed = true
		farm.lab_xp = farm.xp_for_level(40)
		_walk(HOST, Shuttle.TERMINAL_AT)
		_walk(who, Shuttle.TERMINAL_AT)
		GameClock.elapsed_days = preload("res://tests/test_shuttle_ui.gd").new()._open_haul_day(Shuttle.BELT)
		var total: int = Shuttle.haul_cost(Shuttle.BELT, 2, farm.camp_supplies).total
		var issue: String = farm.book_long_haul(Shuttle.BELT, [HOST, who], total, HOST)
		if issue != "":
			return issue
		var day: int = GameClock.get_day_index()
		var at: Vector3 = FalseWeight.TABLE
		farm.walkers_node._moon_walked(who, [at.x, at.y, at.z, 0.0, 0.0, CoopWalkers.moon_tag(Shuttle.BELT)], Time.get_ticks_msec())
		for i: int in LEVELS.size():
			farm.false_weights = {}
			_levels(farm, who, "metrology_theory", LEVELS[i])
			copy.player_skill_xp = farm.player_skill_xp.duplicate(true)
			for kind: int in 3:
				var game: FalseWeight = FalseWeight.puzzle(copy, who, day, kind)
				var expected: int = [9, 6, 6, 6, 6, 5, 5, 4, 4, 4][i] - int(kind == 1)
				if game.count() != expected or game.hidden != FalseWeight.puzzle(farm, HOST, day, kind).hidden:
					return "Wrong hint or answer at %d." % LEVELS[i]
				# Compare each suspect to a known true weight when the hints supply one.
				var proof: String = FalseWeight.plan(game.hidden, kind)
				if 0 in game.marks:
					var good: int = 1 << game.marks.find(0)
					for index: int in game.marks.size():
						if game.marks[index] and game.count() > 1:
							game.weigh(1 << index, good)
					proof = game.proof
				var args: Array = [day, kind, absi(game.hidden), proof]
				var answer: Variant = _ask(guest, &"solve_false_weight", args)
				if (answer == "") != (kind < 2 or LEVELS[i] >= 60):
					return "Weight %d at %d got '%s'." % [kind, LEVELS[i], answer]
				if answer == "":
					var again: Variant = _ask(guest, &"solve_false_weight", args)
					if again != FalseWeight.SAVED or farm.false_weights.total != kind + 1:
						return "Weight %d at %d repeated with %s, %s." % [kind, LEVELS[i], again, farm.false_weights]
		var book: Dictionary = farm.false_weights
		_host_sync.send_farm()
		if not _both(func() -> bool: return copy.false_weights == book):
			return "The guest lost a stamp."
		return "" if book.total == 3 and FalseWeight.valid(book) else "Lost the extra weight.")


func test_the_extra_weight_keeps_its_own_answer() -> String:
	for world: int in [1, 8, 23, 384, 807, 9001, 123456]:
		for start: int in [0, 100]:
			var gaps: Dictionary = {}
			var matches: int = 0
			for day: int in range(start, start + 9):
				var easy: int = FalseWeight.answer(world, day, 0)
				var extra: int = FalseWeight.answer(world, day, 2)
				gaps[posmod(extra - easy, 9)] = true
				matches += int(easy == extra)
			if gaps.size() != 9 or matches > 1:
				return "Seed %d: %d gaps and %d matches in nine days." % [world, gaps.size(), matches]
	return ""


const NUMBERS: Dictionary = {
	"navigation": ["", "1.5 times", "1.75 times", "2 times"],
	"bypass": ["15 %", "22 %", "30 %", "40 %", "50 %"],
	"electrics": ["1 extra", "1 neat", "1 more", "2 extra"],
	"archaeology": ["", "", "1.25 times", "1.5 times"],
	"relationships": ["10 %", "15 %", "20 %", "25 %", "30 %"],
	"piloting": ["5 %", "7.5 %", "10 %", "12.5 %", "15 %"],
	"metrology_theory": ["1/3", "1/2", "3/5", "1 extra"],
}


func test_all_announcements_fit_the_large_phone() -> String:
	var rewards := preload("res://tests/test_level_rewards.gd")
	var sizing := preload("res://tests/test_text_size.gd").new()
	return await sizing._on_a_farm(1.25, func(holder: Node) -> String:
		var hud: FieldPhoneHUD = sizing.HudScene.instantiate()
		holder.add_child(hud)
		hud.set_page(FieldPhoneHUD.Page.COMMS, false)
		var farm: GameStateScript = GameStateScript.new()
		var messages: Array[String] = []
		farm.skill_leveled.connect(func(_who: String, skill: String, level: int) -> void:
			messages.append(farm.skill_up_text(skill, level)))
		var errors: Array[String] = []
		for skill: String in NUMBERS:
			var rows: Array = DataManager.get_record(&"skills", skill, "skills").milestones
			for i: int in NUMBERS[skill].size():
				var number: String = NUMBERS[skill][i]
				var level: int = rows[i].level
				var words: String = rows[i].text
				farm.player_skill_xp = {HOST: {skill: farm.xp_for_level(level)}}
				if not words in farm.skill_effects_text(skill, HOST) or (number != "" and not number in words):
					errors.append("Missing %s on %s at %d." % [number, skill, level])
				if number == "":
					continue
				for before: int in [level - 1, 1]:
					farm.announce_skill_level(HOST, skill, before, level)
					var line: String = messages.back()
					hud._log_lines.clear()
					hud.push_log(line)
					await sizing._frames(4)
					var misfit: String = rewards.newest_message_problem(hud, line)
					if not words in line or misfit != "":
						errors.append("Phone clipped or lost %s: %s" % [line, misfit])
		farm.free()
		return "\n".join(errors))


func test_overnight_fares_keep_the_supplies() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var times := preload("res://tests/test_shuttle_ui.gd").new()
		farm.shuttle_licensed = true
		farm.lab_xp = farm.xp_for_level(40)
		var quest: Dictionary = DataManager.get_record(QuestEngine.TABLE, GameState.EXPEDITION_QUEST, QuestEngine.SECTION)
		farm.player_quest_state[who] = {GameState.EXPEDITION_QUEST: QuestEngine._accepted(farm, quest, [HOST, who], who)}
		for place: String in [Shuttle.BELT, Shuttle.DEIMOS]:
			_levels(farm, who, "piloting", 60)
			farm.shuttle_trips.clear()
			farm.player_places.clear()
			farm.camp_supplies = 1
			_walk(HOST, Shuttle.TERMINAL_AT)
			_walk(who, Shuttle.TERMINAL_AT)
			var belt: bool = place == Shuttle.BELT
			GameClock.elapsed_days = times._open_haul_day(place) if belt else times._fitting_deimos_day()
			var seat: int = 128 if belt else 34
			var nights: int = Shuttle.haul_nights(place) if belt else Shuttle.expedition_nights()
			var total: int = seat * 2 + (nights * 2 - 1) * Camp.SUPPLY_COST_CREDITS
			var action: StringName = &"book_long_haul" if belt else &"book_expedition"
			farm.credits = total
			if _ask(guest, action, [place, [who, HOST], total + 1]) == "" or farm.credits != total:
				return "A stale fare went through."
			var reply: Variant = _ask(guest, action, [place, [who, HOST], total])
			if reply != "" or farm.credits != 0 or farm.camp_supplies != 2 * nights:
				return "Wrong cost for %s. %s" % [place, reply]
		return "")
