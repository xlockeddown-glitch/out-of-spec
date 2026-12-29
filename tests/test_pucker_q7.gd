extends RefCounted
## Opening Day, from Odile's four jars to the open lake. Use Fan Nine's isolated farms and clock.

const State := preload("res://scripts/autoload/GameState.gd")
const Farms := preload("res://tests/test_pucker_q6.gd")
const ME: String = GameState.HOST_PLAYER_ID
const QUEST: String = "opening_day"
const CHAIR: String = "decor_lifeguard_chair"
const BEFORE: Array[String] = ["pucker_up", "ten_times_sourer", "the_stone_that_quit", "how_much_lake", "one_drop_at_a_time", "fan_nine"]
const STEPS: Array[String] = ["jars", "poured", "clear", "stocked", "q7"]
## Mark, job, value, next mark, steps ticked.
const PLAY: Array = [
	["q6", "jar", "b", "jars", 1], ["jars", "pour_most", "", "jars", 1],
	["jars", "retitrate", "1.1", "poured", 2], ["poured", "top_up", "2.9", "clear", 3],
	["clear", "stock", "", "stocked", 4], ["stocked", "open", "", "q7", 5],
]
const WRONG: Array = [
	["q6", "jar", "a", "jar_a"], ["q6", "jar", "c", "jar_c"], ["q6", "jar", "d", "jar_d"],
	["poured", "top_up", "2.6", "sum"], ["poured", "top_up", "13.2", "whole"],
]

var _farms := Farms.new()


func _at(mark: String, most: bool = false) -> State:
	var farm: State = _farms._farm(40)
	_farms._done_before(farm, BEFORE)
	farm.pucker_state = {"mark": mark, "day": 1, "refuge": "drip"}
	if most:
		farm.pucker_state["most"] = true
	farm.update_quests()
	return farm


static func place(job: String) -> Vector2:
	return PuckerCase.sound_at() if job in ["pour_most", "stock"] else PuckerCase.ODILE_AT


func _do(farm: State, job: String, value: String = "") -> String:
	_farms._stand(farm, place(job))
	return farm.pucker_do(job, value, ME)


func test_lime_and_trout_name_the_east_shore_before_the_dock_exists() -> String:
	var lines: Array[String] = [PuckerCase.line("now_jars"), PuckerCase.line("done_jars"), PuckerCase.line("now_clear")]
	for step: Dictionary in DataManager.get_record(&"quests", QUEST, "quests").steps:
		if step.id in ["poured", "stocked"]:
			lines.append(QuestEngine.step_text(step))
	for line: String in lines:
		if "dock" in line or "sounding" not in line or "east shore" not in line:
			return "Wrong shore directions: " + line
	return ""


func test_level_and_fan_gate() -> String:
	return _farms._with(func() -> String:
		for row: Array in [[39, true, false], [40, false, false], [40, true, true]]:
			var farm: State = _farms._farm(row[0])
			_farms._done_before(farm, BEFORE if row[1] else BEFORE.slice(0, -1))
			farm.pucker_state = {"mark": "q6" if row[1] else "door", "day": 1}
			farm.update_quests()
			if farm.quest_state.has(QUEST) != row[2] or PuckerCase.bench_open(farm) != row[2]:
				return "Wrong offer or page at level %d with Fan Nine done = %s." % [row[0], row[1]]
		return "")


func test_readings_and_sums() -> String:
	var raw: Dictionary = DataManager.get_value(&"pucker", "opening_day", {})
	var view: Dictionary = PuckerCase.view({"mark": "q6"})
	if view.rows.size() != 4 or not "hour" in view.lead or not "0.1 mg/L" in view.lead:
		return "The jars need four readings, the limit and the price."
	for i: int in 4:
		var id: String = ["a", "b", "c", "d"][i]
		var jar: Dictionary = raw.jars[id]
		var row: Dictionary = view.rows[i]
		if (jar.aluminum_mg_l < raw.limit_mg_l) != (id == "b") or view.picks[0].choices[i].id != id:
			return "Wrong trout limit or order at %s." % id
		if not SP811.number(jar.ph, 1) in row.name or not SP811.number(jar.lime_mmol_l, 1) in row.note or not SP811.number(jar.aluminum_mg_l, 2) in row.value:
			return "Jar %s lost a reading." % id
	var curve: Array = raw.jar_curve
	var ml: float = curve[3][0]
	var acid: float = ml * DataManager.get_number(&"pucker", "base_mol_l", NAN) * 1000.0 / DataManager.get_number(&"pucker", "jar_ml", NAN)
	var scale: float = PuckerCase.lake_volume_m3() * raw.lime_g_mol / (1000.0 * raw.sack_pure * raw.acid_per_lime)
	var full: float = scale * raw.jars.b.lime_mmol_l
	var most: float = full * raw.first_share
	var add: float = scale * acid
	if not is_equal_approx(full, PuckerCase.full_kg()) or not is_equal_approx(most, PuckerCase.most_kg()) or not is_equal_approx(add, PuckerCase.top_up_kg()):
		return "The lime sums don't follow the readings."
	if "%.1f %.1f %.1f %.1f" % [full, most, add, snappedf(full, 0.1) - snappedf(most, 0.1)] != "13.2 10.6 2.9 2.6":
		return "Wrong full, first, new or leftover dose."
	view = PuckerCase.view({"mark": "poured"})
	if not "hour" in view.lead or not "0.22 mmol/L" in view.rows[0].value or not "339.2" in view.rows[1].value or "2.9" in view.lead:
		return "The last page needs the second reading and the volume, leaving the sum to the player."
	for i: int in 3:
		if view.picks[0].choices[i].id != ["2.6", "2.9", "13.2"][i]:
			return "The weights are out of order."
	if PuckerCase.dose_ml() != 10.0 or PuckerCase.jar_ph(0.0) != 3.5 or PuckerCase.jar_ph(10.0) != 7.0:
		return "The first tube changed."
	if not is_equal_approx(PuckerCase.dose_ml(curve), 1.1) or not is_equal_approx(PuckerCase.jar_ph(1.0, curve), 6.7):
		return "The second curve misses neutral or its slope."
	return ""


func test_from_four_jars_to_open_and_back_from_a_save() -> String:
	return _farms._with(func() -> String:
		var farm: State = _at("q6")
		var xp: int = farm.lab_xp
		var credits: int = farm.credits
		var start: float = GameClock.elapsed_days
		var said: Array[String] = _farms._said(farm)
		for row: Array in PLAY:
			var job: String = row[1]
			var bench: bool = job in ["jar", "retitrate", "top_up"]
			var shore: bool = job in ["pour_most", "stock"]
			var target: Dictionary = QuestGuide.where_is(QuestGuide._place_for_quest(farm, ME, QUEST))
			if target.get("at") != place(job) or (shore and target.within_m > PuckerCase.SOUND_M):
				return "The guide misses %s at %s." % [job, target]
			var use: Dictionary = PuckerCase.use_at(farm, target.at) if shore else {}
			if PuckerCase.bench_open(farm) != bench or use.get("job", "") != (job if shore else ""):
				return "Wrong page or shore action before %s." % job
			if PuckerCase.stage(farm.pucker_state) != 6 or PuckerCase.features(farm.pucker_state) != PuckerCase.features({"mark": "q6", "refuge": "drip"}):
				return "The lake changed before opening."
			var why: String = _do(farm, job, row[2])
			if why != "" or farm.pucker_stage != row[3] or farm.quest_state[QUEST].steps_done != STEPS.slice(0, row[4]):
				return "%s gave '%s', %s." % [job, why, farm.pucker_state]
			if farm.pucker_state.has("most") != (job == "pour_most") or farm.pucker_refuge != "drip" or GameClock.elapsed_days != start:
				return "%s lost the refuge, kept the wrong pour or spent time." % job
		for mark: String in STEPS:
			var words: String = PuckerCase.line("done_" + mark).format(PuckerCase._done_words())
			if words == "" or "{" in words or said.count("ODILE: " + words) != 1:
				return "Missing or repeated words for %s." % mark
		if PuckerCase.stage(farm.pucker_state) != 7 or farm.lab_xp != xp + 150 or farm.credits != credits or farm.quest_points[ME][QUEST] != 1 or farm.decor_stock(CHAIR) != 1:
			return "Wrong stage or rewards."
		var loaded: State = _farms._farm()
		var why: String = loaded.farm_from_dict(_farms._save(farm))
		loaded.update_quests_on_load()
		if why != "" or loaded.decor_stock(CHAIR) != 1 or loaded.lab_xp != farm.lab_xp or GameClock.elapsed_days != start:
			return "A reload lost or repeated the prize: %s." % why
		return "")


func test_only_b_and_the_second_sum_pass() -> String:
	return _farms._with(func() -> String:
		for row: Array in WRONG:
			var farm: State = _at(row[0])
			var start: float = GameClock.elapsed_days
			var seen: Array = []
			farm.pucker_changed.connect(func() -> void: seen.append([GameClock.elapsed_days, farm.pucker_state.get("miss")]))
			var why: String = _do(farm, row[1], row[2])
			if why != "" or farm.pucker_stage != row[0] or seen != [[start, row[3]]] or not is_equal_approx((GameClock.elapsed_days - start) * 24.0, 1.0):
				return "%s %s should miss once before the hour passes, got %s." % [row[1], row[2], seen]
			var hint: String = PuckerCase.view(farm.pucker_state).hint
			var loaded: State = _farms._farm()
			if hint == "" or hint != PuckerCase.hint(row[3]) or loaded.farm_from_dict(_farms._save(farm)) != "" or PuckerCase.view(loaded.pucker_state).hint != hint:
				return "Lost the hint for %s." % row[3]
		return "")


## Two players in one host frame pay one hour between them, and the second learns nothing. The same
## player again, or a friend a frame later, pays in full.
func test_only_a_friend_in_the_same_frame_is_spared() -> String:
	return _farms._with(func() -> String:
		var friend: String = "friend"
		for row: Array in [["q6", "jar", "c", "a", "b"], ["poured", "top_up", "2.6", "13.2", "2.9"]]:
			var farm: State = _at(row[0])
			_farms._stand(farm, PuckerCase.ODILE_AT)
			farm.walkers_node.stand(friend, Vector3(PuckerCase.ODILE_AT.x, 0.0, PuckerCase.ODILE_AT.y))
			var start: float = GameClock.elapsed_days
			var hours: Callable = func() -> int: return roundi((GameClock.elapsed_days - start) * 24.0)
			if farm.pucker_do(row[1], row[2], ME) != "" or farm.pucker_do(row[1], row[3], ME) != "" or hours.call() != 2:
				return "One player's quick second answer at %s cost %d h in all." % [row[0], hours.call()]
			var hint: String = PuckerCase.view(farm.pucker_state).hint
			for value: String in [row[2], row[4]]:
				if farm.pucker_do(row[1], value, friend) != PuckerCase.line("answered_first") or hours.call() != 2 or PuckerCase.view(farm.pucker_state).hint != hint:
					return "A friend's %s in the same frame told them something or cost time." % value
			# The next frame.
			farm.get_meta(&"pucker_miss").frame -= 1
			if farm.pucker_do(row[1], row[2], friend) != "" or hours.call() != 3 or PuckerCase.view(farm.pucker_state).hint == hint:
				return "A friend's answer a frame later at %s was free." % row[0]
		return "")


func test_both_tubes_and_their_free_stops() -> String:
	return _farms._with(func() -> String:
		var start: float = GameClock.elapsed_days
		for row: Array in [["q4", "titrate", 10.3, "titrated"], ["jars", "retitrate", 1.1, "poured"]]:
			for taps: int in [-2, -1, 0, 1, 2]:
				var farm: State = _at(row[0], row[0] == "jars")
				farm.quest_state["one_drop_at_a_time"].done = -1
				var before: Dictionary = _farms._save(farm)
				var ml: String = "%.1f" % (row[2] + 0.1 * taps)
				var why: String = _do(farm, row[1], ml)
				if absi(taps) == 2:
					if why != PuckerCase.line("titrate_short" if taps < 0 else "titrate_over") or before != _farms._save(farm):
						return "A free stop at %s mL gave %s." % [ml, why]
				elif why != "" or farm.pucker_stage != row[3]:
					return "%s should accept %s mL." % [row[1], ml]
				if GameClock.elapsed_days != start:
					return "A drip cost time."
		return "")


## The page's reading is the average of three jars, so it is true whichever stop the player took.
func test_the_last_page_fits_each_reading() -> String:
	return _farms._with(func() -> String:
		var start: float = GameClock.elapsed_days
		for ml: String in ["1.0", "1.1", "1.2"]:
			var farm: State = _at("jars", true)
			if _do(farm, "retitrate", ml) != "":
				return "%s mL should be taken." % ml
			var lead: String = PuckerCase.view(farm.pucker_state).lead
			var others: float = 3.0 * 1.1 - float(ml)
			if not "two more jars" in lead or not "three average 1.10 mL" in lead or others < 1.0 + 1.0 or others > 1.2 + 1.2:
				return "After %s mL the page says: %s" % [ml, lead]
			if _do(farm, "top_up", "2.9") != "" or farm.pucker_stage != "clear" or GameClock.elapsed_days != start:
				return "2.9 kg should be right after %s mL." % ml
		return "")


func _free(farm: State, job: String, value: String, expected: String) -> String:
	var before: Dictionary = _farms._save(farm)
	var now: float = GameClock.elapsed_days
	var got: String = farm.pucker_do(job, value, ME)
	if got == "" or got != expected or _farms._save(farm) != before or GameClock.elapsed_days != now:
		return "%s '%s' at %s should be free with '%s', got '%s'." % [job, value, farm.pucker_stage, expected, got]
	return ""


func test_evening_refuses_all_cards_in_the_same_words() -> String:
	return _farms._with(func() -> String:
		for row: Array in WRONG + [PLAY[0], PLAY[3]]:
			var farm: State = _at(row[0])
			_farms._stand(farm, PuckerCase.ODILE_AT)
			GameClock.morning_waits = true
			GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 5.5)
			for check: Array in [["?", PuckerCase.line("bad_value")], [row[2], State.NO_TIME_TONIGHT]]:
				var why: String = _free(farm, row[1], check[0], check[1])
				if why != "":
					return why
		return "")


func test_all_free_refusals() -> String:
	return _farms._with(func() -> String:
		var farm: State = _at("q6")
		for row: Array in PLAY:
			var job: String = row[1]
			_farms._stand(farm, place(job))
			for mark: String in PuckerCase.ORDER:
				if mark == row[0]:
					continue
				farm.pucker_state = {"mark": mark, "day": 1}
				var expected: String = "not_yet" if PuckerCase.ORDER.find(mark) < PuckerCase.ORDER.find(row[0]) else "done_already"
				var why: String = _free(farm, job, row[2], PuckerCase.line(expected))
				if why != "":
					return why
			farm.pucker_state = {"mark": row[0], "day": 1}
			var shore: bool = job in ["pour_most", "stock"]
			for check: String in ["not_yet", "done_already", "bad_value", "not_host", "not_asked", "on_foot", "far"]:
				if (check == "not_yet" and job != "retitrate") or (check == "done_already" and job != "pour_most") or (check == "on_foot" and not shore):
					continue
				if row[0] == "jars":
					farm.pucker_state.erase("most")
					if (job == "retitrate" and check != "not_yet") or check == "done_already":
						farm.pucker_state["most"] = true
				var entry: Dictionary = farm.quest_state[QUEST]
				if check == "not_asked":
					farm.quest_state.erase(QUEST)
				_farms._stand(farm, Vector2.ZERO if check == "far" else place(job))
				if check == "on_foot":
					farm.walkers_node.out.erase(ME)
				FarmCommands.guest = check == "not_host"
				var expected: String = ("sound_far" if shore else "too_far") if check == "far" else check
				var why: String = _free(farm, job, "?" if check == "bad_value" else row[2], PuckerCase.line(expected))
				FarmCommands.guest = false
				farm.quest_state[QUEST] = entry
				if why != "":
					return why
		return "")


func test_crate_and_note() -> String:
	return _farms._with(func() -> String:
		for met: bool in [false, true]:
			var farm: State = _at("clear")
			if met:
				_farms._done_before(farm, ["somethings_biting"])
			var said: Array[String] = _farms._said(farm)
			if _do(farm, "stock") != "" or _do(farm, "stock") != PuckerCase.line("done_already"):
				return "The crate should open once."
			if said.count("RICK: " + PuckerCase.line("say_stock_rick")) != int(met) or said.count(PuckerCase.line("say_stock_note")) != int(not met):
				return "Wrong delivery: %s." % [said]
		return "")


func test_only_the_right_mark_can_keep_a_pour_or_miss() -> String:
	for mark: String in PuckerCase.ORDER:
		var state: Dictionary = {"mark": mark, "day": 1}
		if PuckerCase.problem(state) != "":
			return "A bare %s should still load." % mark
		for value: Variant in [true, false, 1, "true", 1e300, null]:
			var valid: bool = mark == "jars" and value is bool and value
			if (PuckerCase.problem(state.merged({"most": value})) == "") != valid:
				return "Wrong most check at %s for %s." % [mark, value]
		for row: Array in WRONG:
			if (PuckerCase.problem(state.merged({"miss": row[3]})) == "") != (row[0] == mark):
				return "Wrong miss check at %s for %s." % [mark, row[3]]
		for day: Variant in [1e300, 1.0, INF, NAN, -1, PuckerCase.MAX_DAY + 1]:
			if PuckerCase.problem({"mark": mark, "day": day}) == "":
				return "Invalid day at %s." % mark
	return ""


func test_a_save_that_already_reached_q7_settles_only_once() -> String:
	return _farms._with(func() -> String:
		var farm: State = _farms._farm(40)
		_farms._done_before(farm, BEFORE)
		farm.pucker_state = {"mark": "q7", "day": 1}
		var xp: int = farm.lab_xp
		var start: float = GameClock.elapsed_days
		for load_number: int in 2:
			var saved: Dictionary = _farms._save(farm)
			if load_number == 0:
				saved.quests_known.erase(QUEST)
			farm = _farms._farm()
			var said: Array[String] = _farms._said(farm)
			var why: String = farm.farm_from_dict(saved)
			farm.update_quests_on_load()
			if why != "" or not QuestEngine.is_done(farm, QUEST) or farm.lab_xp != xp + 150 or farm.decor_stock(CHAIR) != 1:
				return "Old q7 load %d: %s, XP %d, chairs %d." % [load_number, why, farm.lab_xp - xp, farm.decor_stock(CHAIR)]
			if GameClock.elapsed_days != start or "ODILE: " + PuckerCase.line("done_q7") in said:
				return "The load replayed opening."
		return "")


func test_the_raft_takes_lime_and_trout_only_for_a_nearby_change() -> String:
	var stages := preload("res://tests/test_pucker_stages.gd").new()
	return stages._on_a_lake(func(root: Node3D) -> String:
		var lake := PuckerLake.new()
		root.add_child(lake)
		var view := lake.view as PuckerLook.View
		for trip: Array in [["jars", {"mark": "jars", "day": 1, "most": true}], ["clear", {"mark": "stocked", "day": 1}]]:
			for mode: String in ["near", "far", "load", "reduced"]:
				GameSettings.set_reduced_effects(mode == "reduced")
				CoopWalkers.stand(GameState.local_player_id, PuckerLook.on_ground(Vector2.ZERO if mode == "far" else PuckerCase.sound_at()))
				GameState.pucker_state = {"mark": trip[0], "day": 1}
				lake._on_farm_loaded()
				GameState.pucker_state = trip[1]
				if mode == "load":
					lake._on_farm_loaded()
				GameState.pucker_changed.emit()
				if (view._raft_s >= 0.0) != (mode == "near") or view.current_stage != 6:
					return "Wrong raft or stage for %s, %s." % [trip[0], mode]
				if mode == "near":
					stages._run(view, PuckerLook.RAFT_DROP_S * 0.5)
					var raft: Node3D = view._features["raft"].get_node("RaftSpot")
					if Vector2(raft.position.x, raft.position.z).distance_to(PuckerLake.CENTER) > 0.05:
						return "The raft didn't reach the middle."
					stages._run(view, PuckerLook.RAFT_DROP_S)
					GameState.pucker_changed.emit()
					if view._raft_s >= 0.0:
						return "The same news sent the raft out twice."
		GameSettings.set_reduced_effects(false)
		return "")
