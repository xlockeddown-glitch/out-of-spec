extends RefCounted
## The first weeks' pace (QuestQueue): at most two new things a morning, no act asked for
## twice, nothing open ever closed, and every quest still within reach. A farm is played by
## its real mornings (_on_day_started), by someone who does nothing or who does each job the
## day it comes.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"
const MOON_STORIES := HullabalooCase.QUESTS + [LoudCase.QUEST_ID, KnobCase.QUEST_ID, "twelve_hundred_tall", "geralds_thirty", "west_lot", "south_lot", "east_lot", "far_south_lot", "the_hill_breathes", "eight_months_late", "nine_out_of_ten", "six_minutes_for_the_mail", "bird_in_the_wall", "weighing_asterisk", "the_goat_ate_the_small_print", "a_small_cloud", "the_tray_that_stood_still", "soup_for_a_spider", "seven_watches", "nana_says_its_in_tune", "colder_said_the_robot", "the_honest_dipstick", "soup_for_two", "the_well_that_wandered", "the_wrong_green_stone", "pims_big_tunnel", "the_frostline_clock", "a_hands_width", "thousand_year_glow", "gerald_underground", "sorry_bolt", "which_winter", "warm_for_six_hours", "how_thick_is_the_ice", "a_lamp_for_one_pea", "nana_was_not_speeding", "the_tank_that_wasnt_leaking", "the_soup_is_never_hot", "wendells_ruler", "thank_you_bed_114", "nearest_the_peg", "posy_waved_at_a_cloud", "room_for_everyone", "eleven_hooks", "green_hats"] + ["who_pulls_harder", "nobody_slides", "how_far_the_snail_went", "catch_the_stick"]
## Quests that a lab level opens together with others, so they take turns.
const LAB_TURNS: Array[String] = ["old_props", "something_knocks_back", "bring_a_poncho", "going_up", "someone_stays_down"]
const STARTERS: Array[String] = ["first_water", "read_the_probe"]


func _farm(body: Callable) -> String:
	var saved: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	var farm: GameStateScript = GameStateScript.new()
	farm._set_up_farm(77)
	farm.update_quests()
	var out: Variant = body.call(farm)
	farm.free()
	GameClock.elapsed_days = saved
	return out if out is String else "The test did not return a String."


func _morning(farm: GameStateScript) -> void:
	GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0
	farm._on_day_started(GameClock.get_day_index())


func _to_day(farm: GameStateScript, day: int) -> void:
	while GameClock.get_day_index() < day:
		_morning(farm)


## The open quests, without the one of whoever is showing a small game (_visits).
func _open(farm: GameStateScript) -> Array[String]:
	var out: Array[String] = []
	for id: String in farm.quest_state:
		if int(farm.quest_state[id]["done"]) < 0 and ShownFirst.visit(id).is_empty():
			out.append(id)
	return out


## The open quests of visitors who show a small game. They are side quests with a pace of their own
## (ShownFirst): one visitor at a time, beside what the morning brings.
func _visits(farm: GameStateScript) -> Array:
	return farm.quest_state.keys().filter(func(id: String) -> bool: return int(farm.quest_state[id]["done"]) < 0 and not ShownFirst.visit(id).is_empty())


## The farm's quests that came this morning and still ask for something.
func _fresh(farm: GameStateScript) -> Array[String]:
	return _open(farm).filter(func(id: String) -> bool: return int(farm.quest_state[id]["accepted"]) == GameClock.get_day_index())


func _calibrated(farm: GameStateScript, id: String, by: String = HOST) -> void:
	farm.cal_log.append({ "instrument_id": id, "traceable": true, "performed_by": by, "day": GameClock.get_day_index() })


func _count(farm: GameStateScript, counter: String, times: int = 1, who: String = HOST) -> void:
	for _i: int in times:
		farm._count_quest_action(who, counter)


## Does one step as a player would leave it on record. False for one a test can't do.
func _do(farm: GameStateScript, step: Dictionary) -> bool:
	match str(step["check"]):
		"counter":
			if step["counter"] == QuestEngine.SOLD_IN_SPEC:
				farm.crops_sold_in_spec["dust_turnip"] = int(farm.crops_sold_in_spec.get("dust_turnip", 0)) + 1
				return true
			if step["counter"] == "plant_crop":
				_count(farm, "till")
			_count(farm, step["counter"], int(step.get("at_least", 1)))
			return true
		"count":
			if step["log"] != "cal_log":
				return false
			var where: Dictionary = step["where"]
			if where.get("traceable") == false:
				farm.zero_steering(HOST)
			else:
				for i: int in int(step.get("at_least", 1)):
					_calibrated(farm, str(where.get("instrument_id", "hygrometer")))
			return true
		"caught_species":
			farm.catch_species(step["species"], "wild")
			return true
	return false


## Does every open job of the farm it can. What it did is added to `asked`: act -> how often.
func _work(farm: GameStateScript, asked: Dictionary) -> void:
	for _round: int in 10:
		var did: bool = false
		for id: String in _open(farm):
			var entry: Dictionary = farm.quest_state[id]
			for step: Dictionary in DataManager.get_record(&"quests", id, "quests")["steps"]:
				if step["id"] in entry["steps_done"]:
					continue
				if _do(farm, step):
					did = true
					var act: String = str(step.get("counter", (step.get("where", {}) as Dictionary).get("instrument_id", step["check"])))
					asked[act] = int(asked.get(act, 0)) + 1
				break
			farm.update_quests([], false)
		if not did:
			return


# --- The table ------------------------------------------------------------------

func test_a_farm_where_nobody_does_anything() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		if _open(farm) != STARTERS:
			return "Day 1 must ask to plant and to read the probe, in that order: %s" % [_open(farm)]
		var before: Array[String] = _open(farm)
		var most: Dictionary = { 1: 2, 2: 4, 3: 5, 4: 6, 5: 7, 8: 7 }
		for day: int in range(2, 31):
			_morning(farm)
			if _fresh(farm).size() > QuestQueue.number("new_a_morning"):
				return "Day %d brought %s." % [day, _fresh(farm)]
			if day == 2 and _fresh(farm) != (["first_calibration"] as Array[String]):
				return "Day 2 brought %s." % [_fresh(farm)]
			if _visits(farm) != ["ilses_stone"]:
				return "On day %d these visitors wait: %s." % [day, _visits(farm)]
			for id: String in before:
				if not farm.quest_state.has(id):
					return "%s was taken away on day %d." % [id, day]
			before.assign(farm.quest_state.keys())
			if _open(farm).size() > int(most.get(day, 12)):
				return "Day %d has %d open: %s" % [day, _open(farm).size(), _open(farm)]
			for quest: Dictionary in QuestEngine.quests():
				# The Hullabaloo Run waits for a real Phobos trip, even in the morning queue.
				if quest["id"] in MOON_STORIES:
					if farm.quest_state.has(quest["id"]):
						return "%s came before any Phobos visit." % quest["id"]
					continue
				if quest["id"] in LAB_TURNS:
					continue
				if day >= 16 and QuestQueue.is_queued(quest) and not farm.quest_state.has(quest["id"]):
					return "%s was still waiting on day %d." % [quest["id"], day]
		if farm.quest_state.has(RecoveryChain.QUEST) or farm.recal_state["offered"]:
			return "The Long Recal came to a farm that never calibrated anything."
		return "")


func test_a_farm_that_does_each_job_the_day_it_comes() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var asked: Dictionary = {}
		_work(farm, asked)
		for day: int in range(2, 31):
			_morning(farm)
			# From day 5 the lab's level opens quests of its own, which nothing holds back.
			if day <= 4 and (_fresh(farm).size() > QuestQueue.number("new_a_morning") or _open(farm).size() > 3):
				return "Day %d brought %s, with %s open." % [day, _fresh(farm), _open(farm)]
			_work(farm, asked)
		for act: String in ["read_probe", "soil_probe", "hygrometer"]:
			# The hygrometer is the test's pick for "any instrument": First Calibration, and Audit Eve's own.
			var most: int = 2 if act == "hygrometer" else 1
			if int(asked.get(act, 0)) > most:
				return "%s was asked for %d times." % [act, asked[act]]
		if asked.has("till"):
			return "A plot already tilled was asked for again."
		for quest: Dictionary in QuestEngine.quests():
			if quest["id"] in MOON_STORIES:
				if farm.quest_state.has(quest["id"]):
					return "%s came before any Phobos visit." % quest["id"]
				continue
			if quest["id"] in LAB_TURNS:
				continue
			if (QuestQueue.is_queued(quest) or quest.has("after")) and not farm.quest_state.has(quest["id"]):
				return "%s never came." % quest["id"]
		for id: String in ["first_water", "read_the_probe", "first_calibration", "thirsty_probe", "masa_public_lease", "masa_as_found", "masa_sticky_catch", "masa_audit_eve", "warmly_dispatch"]:
			if not QuestEngine.is_done(farm, id):
				return "%s was not done by day 30." % id
		return "")


# --- One job, one ask -------------------------------------------------------------

func test_masa_thanks_for_what_lin_asked_first() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_morning(farm)
		if farm.quest_state.has("masa_public_lease"):
			return "MASA asked for the probe while Lin's ask was open."
		_count(farm, "till")
		_count(farm, "plant_crop")
		_count(farm, "read_probe")
		farm.update_quests([], false)
		var credits: int = farm.credits
		_morning(farm)
		var lines: String = "\n".join(farm.phone_log)
		if not QuestEngine.is_done(farm, "masa_public_lease") or farm.credits < credits + 40:
			return "MASA did not file what was done."
		if not "MASA: Welcome to Pavonis Shelf." in lines or "New quest, Public-Lease Orientation" in lines:
			return "MASA must welcome and thank, and ask for nothing:\n%s" % lines
		return "")


func test_masa_takes_the_soil_probe_calibration_lin_asked_for() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_morning(farm)
		_calibrated(farm, "hygrometer")
		var cell := Vector3i(farm.FIELD.position.x, 0, farm.FIELD.position.y)
		if not farm.till(cell, HOST) or farm.plant_crop(cell, "biscuit_reed", 0, HOST) != "":
			return "Setup needs just a reed growing."
		farm.update_quests([], false)
		_morning(farm)
		_calibrated(farm, "soil_probe")
		farm.update_quests([], false)
		if QuestEngine.is_done(farm, "thirsty_probe") or farm.quest_state["thirsty_probe"]["steps_done"] != ["kit", "cal"]:
			return "The test needs Lin's quest at its last step: %s" % [farm.quest_state["thirsty_probe"]]
		var pinned: Dictionary = QuestLog.sections(QuestLog.of(farm, HOST)[QuestLog.OPEN], "thirsty_probe").pinned
		var words: String = QuestLog.step_text(pinned)
		for part: String in ["Plant", "Dust Turnip", "4 days", "in-spec", "Bram's bay"]:
			if part not in words:
				return "With only a reed growing, the pin left out %s: %s" % [part, words]
		_morning(farm)
		var lines: String = "\n".join(farm.phone_log)
		if not QuestEngine.is_done(farm, "masa_as_found") or not "MASA: We saw your soil-probe calibration" in lines:
			return "MASA did not take the calibration on record."
		return "" if not "New quest, As-Found" in lines else "MASA asked for it again.")


func test_the_thirsty_probe_waits_for_a_plant_and_keeps_its_own_words() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_morning(farm)
		_calibrated(farm, "hygrometer")
		farm.update_quests([], false)
		_morning(farm)
		if farm.quest_state.has("thirsty_probe"):
			return "Lin spoke of a turnip before anything was planted."
		var thanks: String = QuestEngine.phone_line("npcs/lin/quests/first_calibration_done")
		if "first seed" not in thanks or "morning" not in thanks or "The Thirsty Probe" not in thanks or thanks not in "\n".join(farm.phone_log):
			return "Lin's thanks should explain when The Thirsty Probe comes: " + thanks
		_count(farm, "plant_crop")
		farm.update_quests([], false)
		if farm.quest_state.has("thirsty_probe"):
			return "Planting should wait for a morning offer."
		_morning(farm)
		if farm.quest_state["thirsty_probe"]["steps_done"] != ["kit"] or not "New quest, The Thirsty Probe. The irrigation" in "\n".join(farm.phone_log):
			return "Owning the kit is not having calibrated: %s" % [farm.quest_state["thirsty_probe"]]
		if farm.quest_state.has("masa_as_found"):
			return "MASA asked for the soil probe while Lin's ask was open."
		# The hygrometer was the first calibration, so MASA starts at the catch.
		while GameClock.get_day_index() < 7 and not farm.quest_state.has("masa_sticky_catch"):
			_morning(farm)  # One new story a morning in the first week, so it waits its turn.
		if not farm.quest_state.has("masa_sticky_catch"):
			return "The Sticky Catch did not come in the first week."
		if farm.quest_state["masa_sticky_catch"]["steps_done"] != ["calibrate"] or not "you have calibrated it since" in "\n".join(farm.phone_log):
			return "The Sticky Catch asked for the hygrometer again: %s" % [farm.quest_state["masa_sticky_catch"]]
		return "")


func test_the_managers_calibration_is_nobodys_answer() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_morning(farm)
		_calibrated(farm, "hygrometer", farm.MANAGER_ID)
		_calibrated(farm, "soil_probe", farm.MANAGER_ID)
		_count(farm, "plant_crop")
		_morning(farm)
		if farm.quest_state.has("thirsty_probe") or farm.quest_state.has("masa_sticky_catch"):
			return "The Manager's rows moved the player's quests."
		_morning(farm)
		_calibrated(farm, "hygrometer", farm.MANAGER_ID)
		_calibrated(farm, "soil_probe", farm.MANAGER_ID)
		farm.update_quests([], false)
		return "" if farm.quest_state["masa_audit_eve"]["shown"] == {} else "The Manager did Audit Eve's work.")


func test_a_first_quest_that_can_not_come_is_not_waited_for() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.quest_state.clear()
		GameClock.elapsed_days = 5.0
		farm.update_quests()
		_morning(farm)
		_morning(farm)
		for id: String in ["thirsty_probe", "masa_public_lease", "masa_sticky_catch"]:
			if not farm.quest_state.has(id):
				return "%s waits for a quest whose day is past." % id
		return "" if not farm.quest_state.has("masa_as_found") else "As-Found must still wait for Lin's calibration.")


# --- The queue's edges ------------------------------------------------------------

func test_an_old_farm_can_start_both_stories_without_lins_starter_jobs() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		GameClock.elapsed_days = 5.0
		farm.quest_state.clear()
		farm.quests_known.clear()
		farm.lab_xp = farm.xp_for_level(8)
		_calibrated(farm, "soil_probe", farm.MANAGER_ID)
		farm.update_quests_on_load()
		if farm.quest_state.has("bad_air_good_ground"):
			return "The Manager cannot do Lin's calibration for the players."
		_calibrated(farm, "soil_probe")
		farm.update_quests()
		if "bad_air_good_ground" not in _open(farm):
			return "A player calibrated at lab level 8 but Odalys did not call."
		farm.lab_xp = farm.xp_for_level(24)
		farm.credibility = 30
		farm.update_quests()
		if farm.quest_state.has("everything_is_lovely"):
			return "The Quiet House should wait for a probe reading."
		_count(farm, "read_probe")
		farm.update_quests()
		if "everything_is_lovely" not in _open(farm):
			return "Reading the probe at Trusted and lab level 24 should open the Quiet House."
		return "" if not farm.quest_state.has("first_calibration") and not farm.quest_state.has("read_the_probe") else "Expired starters came back.")


func test_waiting_for_the_audit_has_no_next_or_arrow() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.tractor_job = GameState.TRACTOR_JOB_DONE
		_morning(farm)
		_count(farm, "plant_crop")
		_count(farm, "read_probe")
		_calibrated(farm, "hygrometer")
		farm.update_quests([], false)
		for day: int in [3, 4]:
			_to_day(farm, day)
			if "warmly_dispatch" not in _open(farm) or QuestGuide.suggested(farm, HOST) != "":
				return "On day %d the audit should stay open without a NEXT job." % day
			if QuestGuide._place_for_quest(farm, HOST, "warmly_dispatch") != "":
				return "Even pinned, the audit should have no arrow."
		return "")


func test_the_word_about_the_audit_is_never_held_back() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		# Seven open already, all from today.
		_to_day(farm, 3)
		for id: String in ["beacon_run", "to_the_click", "a_clean_line"]:
			farm.quest_state[id] = QuestEngine._accepted(farm, DataManager.get_record(&"quests", id, "quests"), [HOST] as Array[String])
		_morning(farm)
		return "" if farm.quest_state.has("masa_audit_eve") else "Audit Eve was held back on the eve of the audit.")


func test_what_is_done_already_needs_no_room() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.quest_state.erase("warmly_dispatch")
		for id: String in ["beacon_run", "to_the_click", "a_clean_line", "gossamer_link"]:
			farm.quest_state[id] = QuestEngine._accepted(farm, DataManager.get_record(&"quests", id, "quests"), [HOST] as Array[String])
		farm.update_quests()
		if farm.quest_state.has("warmly_dispatch"):
			return "The test needs a full farm."
		farm.audit_log.append({ "day": 1 })
		farm.update_quests()
		return "" if QuestEngine.is_done(farm, "warmly_dispatch") else "Odalys must not wait to say that the audit is on file.")


func test_a_second_look_the_same_morning_brings_nothing_more() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		for _day: int in 4:
			var before: Dictionary = farm.quest_state.duplicate(true)
			farm.update_quests()
			farm.update_quests()
			if farm.quest_state != before:
				return "Looking again on day %d changed the quests." % GameClock.get_day_index()
			_morning(farm)
		return "")


func test_meeting_roz_opens_her_quest_whatever_waits() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_to_day(farm, 4)
		if farm.quest_state.has("something_orange"):
			return "The farm was full, so Roz's quest should wait."
		farm.claim_quests()
		return "" if farm.quest_state.has("something_orange") else "A player at the claim must get the quest at once.")


func test_first_calibration_comes_on_day_two_and_not_from_the_board_before() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		QuestEngine.offer_board(farm, [HOST] as Array[String])
		if farm.quest_state.has("first_calibration"):
			return "The board gave First Calibration on day 1."
		_calibrated(farm, "field_scale")
		_morning(farm)
		return "" if QuestEngine.is_done(farm, "first_calibration") else "A calibration made on day 1 must count on day 2.")


func test_the_long_recal_waits_for_a_first_calibration() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_to_day(farm, 12)
		farm.exposure_tier = 3
		if DriftExposure.tier_for(DriftExposure.of(farm, 12)["pct"]) < 2:
			return "The test needs a farm that has slid."
		RecoveryChain.offer(farm, 12)
		_calibrated(farm, "hygrometer", farm.MANAGER_ID)
		RecoveryChain.offer(farm, 12)
		if farm.recal_state["offered"]:
			return "It was offered to a farm whose players never calibrated."
		_calibrated(farm, "hygrometer")
		RecoveryChain.offer(farm, 12)
		return "" if farm.recal_state["offered"] else "It must be offered once there is something to come back to.")


# --- Older saves and friends ------------------------------------------------------

## Fourteen open, as a day-4 farm had them before the queue. The day-5 audit settles two.
func test_an_older_save_keeps_every_quest_it_has() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		GameClock.elapsed_days = 3.0
		var had: Array[String] = ["every_sticker_counts", "first_water", "read_the_probe", "first_calibration", "warmly_dispatch",
			"masa_public_lease", "thirsty_probe", "masa_as_found", "masa_sticky_catch", "masa_pulling_to_starboard",
			"masa_silk_in_the_uplink", "masa_audit_eve", "something_orange", "somethings_biting"]
		farm.quest_state.clear()
		for id: String in had:
			farm.quest_state[id] = QuestEngine._accepted(farm, DataManager.get_record(&"quests", id, "quests"), [HOST] as Array[String])
		farm.quests_known = QuestEngine.all_ids()
		var loaded: GameStateScript = GameStateScript.new()
		var problem: String = loaded.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
		loaded.update_quests_on_load()
		var out: String = problem
		if out == "" and _open(loaded) != had:
			out = "The load left %s open." % [_open(loaded)]
		for _day: int in 6:
			_morning(loaded)
		for id: String in had:
			if out == "" and not id in ["warmly_dispatch", "every_sticker_counts"] and not id in _open(loaded):
				out = "%s closed by itself." % id
		if out == "":
			var asked: Dictionary = {}
			_work(loaded, asked)
			for id: String in ["masa_public_lease", "masa_as_found", "masa_sticky_catch", "thirsty_probe"]:
				if not QuestEngine.is_done(loaded, id):
					out = "%s could not be finished on an older save." % id
		loaded.free()
		return out)


func test_a_friend_who_joins_on_day_three_changes_nothing_of_the_queue() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var both: Array[String] = [HOST, GUEST]
		_to_day(farm, 3)
		farm.action_counts[GUEST] = {}
		farm.guest_ids["x".sha256_text()] = GUEST
		var before: Array[String] = _open(farm)
		farm.update_quests(both)
		if _open(farm) != before:
			return "A second player brought more farm quests."
		_count(farm, "till", 1, GUEST)
		_count(farm, "plant_crop", 1, GUEST)
		_count(farm, "read_probe", 1, GUEST)
		farm.update_quests(both)
		if not QuestEngine.is_done(farm, "read_the_probe") or not QuestEngine.is_done(farm, "masa_public_lease"):
			return "What the friend did must count for the farm's quests."
		if _fresh(farm).size() > QuestQueue.number("new_a_morning"):
			return "Two players got %s in a morning." % [_fresh(farm)]
		return "")


# --- The data ----------------------------------------------------------------------

## Walks the whole tree: gates on quests and `after` both, from a new farm.
func test_every_quest_can_still_be_reached() -> String:
	var within: Dictionary = {}
	var left: Array[Dictionary] = QuestEngine.quests()
	var moved: bool = true
	while moved:
		moved = false
		for quest: Dictionary in left.duplicate():
			var first: Array = (quest.get("after", {}) as Dictionary).keys()
			var gate: Variant = (quest.get("gates", {}) as Dictionary).get("quest_done", [])
			first.append_array(gate if gate is Array else [gate])
			if first.all(func(id: String) -> bool: return within.has(id)):
				within[quest["id"]] = true
				left.erase(quest)
				moved = true
	return "" if left.is_empty() else "Out of reach: %s" % [left.map(func(quest: Dictionary) -> String: return quest["id"])]


func test_what_waits_and_what_does_not() -> String:
	var queued: Array[String] = []
	for quest: Dictionary in QuestEngine.quests():
		if QuestQueue.is_queued(quest):
			queued.append(quest["id"])
			if not (quest.get("gates", {}) as Dictionary).is_empty() and quest["id"] not in MOON_STORIES and quest["id"] not in LAB_TURNS:
				return "%s has gates and is queued." % quest["id"]
	for id: String in MOON_STORIES:
		if id not in queued:
			return "%s must be queued as a Hullabaloo story quest." % id
	for id: String in LAB_TURNS:
		var quest: Dictionary = DataManager.get_record(&"quests", id, "quests")
		if id not in queued or quest.has("closed_when") or str(quest["offer"]["when"]) != "always":
			return "%s opens with others at a lab level. It must wait its turn, and have no last day to miss." % id
	for id: String in ["warmly_dispatch", "masa_pulling_to_starboard", "masa_silk_in_the_uplink", "something_orange", "somethings_biting"]:
		if not id in queued:
			return "%s opens by its day alone and must wait its turn." % id
	for id: String in ["first_water", "first_calibration", "masa_audit_eve", RecoveryChain.QUEST, "daily_lin_reeds", "masa_sticky_catch", "beacon_run", "door_grease", "short_measure", "twenty_bricks", "dados_picture_wall", "sunshine_for_lunch", "tea_trolley_falls_over", "dancing_teacups", "who_was_here_last_night", "penhallow_double_nine", "penhallow_window_jam", "upshaw_stool_mark", "r1_reads_light", "stand_in_a_line"]:
		if id in queued:
			return "%s must never be held back." % id
	return ""


func test_wrong_data_is_refused() -> String:
	var good: Dictionary = DataManager.get_record(&"quests", "masa_as_found", "quests").duplicate(true)
	if QuestEngine.data_problem(good) != "":
		return QuestEngine.data_problem(good)
	for row: Array in [["queue", 1], ["after", []], ["after", {}], ["after", { "nobody": "" }], ["after", { "masa_as_found": "" }],
			["after", { "thirsty_probe": "nothing" }], ["after", { "missing_blocks": "" }], ["offer_line_ahead", ""]]:
		var bad: Dictionary = good.duplicate(true)
		bad[row[0]] = row[1]
		if not str(row[0]) in QuestEngine.data_problem(bad):
			return "%s = %s passed: '%s'" % [row[0], row[1], QuestEngine.data_problem(bad)]
	return ""


# --- Another rule that holds quests back --------------------------------------------

func _story(id: String, giver: String, more: Dictionary = {}) -> Dictionary:
	var quest: Dictionary = { "id": id, "kind": "story", "giver": giver, "title": "Test " + id, "scope": "farm", "gates": {}, "offer": { "when": "always" },
		"steps": [{ "id": "ore", "text": "Have ore.", "check": "counter", "counter": id }], "rewards": { "credits": 10 } }
	quest.merge(more, true)
	return quest


## Bram hands out one story quest at a time (QuestEngine.giver_is_busy, small wrongs part
## five). Holds with and without that rule: nothing is offered twice, nothing is lost, and what
## his rule holds back does not stop the queue behind it.
func test_the_queue_and_brams_one_at_a_time_hold_nothing_back_twice() -> String:
	var one_at_a_time: bool = (QuestEngine as Script).get_script_method_list().any(func(method: Dictionary) -> bool: return method["name"] == "giver_is_busy")
	var table: Dictionary = DataManager._records[&"quests"]
	var shipped: Dictionary = table["quests"]
	var act: Dictionary = { "offer": { "when": "stat_at_least", "stat": "crystal_ore", "at_least": 1 } }
	var mine: Dictionary = {}
	for quest: Dictionary in [_story("bram_1", "bram"), _story("bram_2", "bram"), _story("lin_1", "lin"), _story("lin_2", "lin"), _story("bram_act", "bram", act)]:
		mine[StringName(quest["id"])] = quest
	table["quests"] = mine
	var out: String = _farm(func(farm: GameStateScript) -> String:
		var said: Array[String] = []  # The phone keeps 40 lines; this keeps them all.
		farm.phone_message.connect(func(line: String) -> void: said.append(line))
		farm.quest_state.clear()
		farm.update_quests()
		var second: String = "lin_1" if one_at_a_time else "bram_2"
		if _open(farm) != (["bram_1", second] as Array[String]):
			return "The first morning brought %s." % [_open(farm)]
		farm.crystal_ore = 1
		for _day: int in 12:
			_morning(farm)
			if _fresh(farm).size() > QuestQueue.number("new_a_morning") + 1:
				return "A morning brought %s." % [_fresh(farm)]
			if one_at_a_time and _open(farm).filter(func(id: String) -> bool: return id.begins_with("bram")).size() > 1:
				return "Bram has two open: %s" % [_open(farm)]
			var first: String = _open(farm)[0] if not _open(farm).is_empty() else ""
			if first != "":
				_count(farm, first)
				farm.update_quests([], false)
		for id: String in ["bram_1", "bram_2", "lin_1", "lin_2", "bram_act"]:
			if not QuestEngine.is_done(farm, id):
				return "%s was held back for good." % id
			var times: int = said.filter(func(line: String) -> bool: return line.contains("New quest, Test %s." % id)).size()
			if times != 1:
				return "%s was offered %d times." % [id, times]
		return "")
	table["quests"] = shipped
	return out


# --- What the player began, the numbers, and robots -------------------------------

## A full farm, and the player catches Rick's fish on day 5: he can be told that same day.
func test_a_river_fish_opens_ricks_quest_that_same_day() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_to_day(farm, 5)
		if _open(farm).size() < QuestQueue.number("full_at") or farm.quest_state.has("somethings_biting"):
			return "The test needs a full farm that Rick has not called yet: %s" % [_open(farm)]
		var before: Array[String] = _open(farm)
		_catch_a_river_fish(farm)
		farm.update_quests([], false)
		if not DownstreamCase.can_tell(farm, "smell") or DownstreamCase.topics(farm, HOST).is_empty():
			return "The fish is caught and Rick can not be told."
		before.append("somethings_biting")
		return "" if _open(farm) == before else "The fish brought more than Rick's quest: %s" % [_open(farm)])


func test_a_fish_before_ricks_first_day_waits_for_that_day() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_catch_a_river_fish(farm)
		for day: int in [1, 2, 3, 4]:
			_to_day(farm, day)
			farm.update_quests([], false)
			if farm.quest_state.has("somethings_biting") != (day == 4):
				return "Rick's quest on day %d: %s" % [day, farm.quest_state.has("somethings_biting")]
		return "" if DownstreamCase.can_tell(farm, "smell") else "Rick can not be told of a fish caught early.")


func _catch_a_river_fish(farm: GameStateScript) -> void:
	for name: StringName in Fishing.species_ids():
		if String(name) != DownstreamCase.OLD_ONE and Fishing.WEST_RIVER in (Fishing.species(String(name)).get("spots", []) as Array):
			Fishing.record_catch(farm, HOST, { "species": String(name), "length_cm": 20.0, "weight_kg": 0.5, "stars": 1 })
			return


## MASA's two: what the player did before the quest came brings it past a full farm, and counts.
func test_what_the_player_began_does_not_wait() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_calibrated(farm, "rover_steering_encoder")
		farm.cal_log.back()["traceable"] = false
		_to_day(farm, 4)
		if farm.quest_state["masa_pulling_to_starboard"]["steps_done"] != ["zero"]:
			return "The steering was zeroed already: %s" % [farm.quest_state["masa_pulling_to_starboard"]]
		_count(farm, "collect_spool")
		_morning(farm)
		if not farm.quest_state.has("masa_silk_in_the_uplink"):
			return "A spool is collected, and Silk in the Uplink still waits for room."
		if farm.quest_state["masa_silk_in_the_uplink"]["steps_done"] != ["collect"]:
			return "The spool was collected already: %s" % [farm.quest_state["masa_silk_in_the_uplink"]]
		return "")


## An older save's `base` may count a robot's rows, which the step no longer does.
func test_an_older_saves_base_never_asks_for_more() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_to_day(farm, 1)
		var quest: Dictionary = DataManager.get_record(&"quests", "thirsty_probe", "quests")
		farm.quest_state["thirsty_probe"] = QuestEngine._accepted(farm, quest, [HOST] as Array[String])
		farm.quest_state["thirsty_probe"]["base"]["cal"] = 7
		farm.quests_known = QuestEngine.all_ids()
		farm.update_quests_on_load()
		var entry: Dictionary = farm.quest_state["thirsty_probe"]
		if entry["base"]["cal"] != 0:
			return "The load left a base of %s." % entry["base"]["cal"]
		_calibrated(farm, "soil_probe")
		var step: Dictionary = (quest["steps"] as Array).filter(func(one: Dictionary) -> bool: return one["id"] == "cal")[0]
		return "" if QuestEngine.step_count(farm, step, entry, [HOST] as Array[String]) == 1 else "The next calibration did not count.")


func test_the_numbers_are_the_datas() -> String:
	var raw: Dictionary = DataManager._raw[QuestEngine.TABLE]
	var shipped: Variant = raw.get("pace")
	if QuestQueue.pace_problem(shipped) != "":
		return QuestQueue.pace_problem(shipped)
	raw["pace"] = { "new_a_morning": 1, "full_at": 5, "full_wait_days": 3 }
	var out: String = _farm(func(farm: GameStateScript) -> String:
		_morning(farm)
		return "" if _fresh(farm) == (["first_calibration"] as Array[String]) else "One a morning, and day 2 brought %s." % [_fresh(farm)])
	for wrong: Variant in [0, -1, 1.5, "2", null, true]:
		raw["pace"] = { "new_a_morning": wrong, "full_at": 5, "full_wait_days": 3 }
		if not "new_a_morning" in QuestQueue.pace_problem(raw["pace"]) or QuestQueue.number("new_a_morning") != 2:
			out = "new_a_morning = %s passed." % [wrong]
	raw["pace"] = shipped
	return out if QuestQueue.pace_problem(null) != "" else "A file with no pace passed."


func test_a_file_with_a_bad_pace_does_not_load() -> String:
	const PATH: String = "user://bad_pace_quests.json"
	var raw: Variant = DataManager._raw[QuestEngine.TABLE]
	var records: Variant = DataManager._records[QuestEngine.TABLE]
	var bad: Dictionary = (raw as Dictionary).duplicate(true)
	bad["pace"]["full_at"] = 0
	FileAccess.open(PATH, FileAccess.WRITE).store_string(JSON.stringify(bad))
	var loaded: bool = DataManager._load_table(QuestEngine.TABLE, PATH)
	DataManager._raw[QuestEngine.TABLE] = raw
	DataManager._records[QuestEngine.TABLE] = records
	DirAccess.remove_absolute(PATH)
	return "full_at 0 loaded." if loaded else ""


func test_a_robots_calibration_is_nobodys_answer() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var by_robot: Callable = func() -> void:
			for id: String in ["hygrometer", "soil_probe", "rover_steering_encoder", "rover_tire_pressure"]:
				_calibrated(farm, id, "robot_1")
				farm.cal_log.back()["programmed_by"] = HOST
		by_robot.call()
		_to_day(farm, 4)
		by_robot.call()
		farm.update_quests([], false)
		if farm.quest_state["masa_audit_eve"]["shown"] != {}:
			return "A robot did Audit Eve's work."
		for id: String in ["masa_as_found", "masa_sticky_catch", "masa_pulling_to_starboard", "masa_torque_tires_tier1"]:
			for step: Dictionary in DataManager.get_record(&"quests", id, "quests")["steps"]:
				if step["check"] == "count" and QuestEngine.check_value(farm, step, [HOST] as Array[String]) != 0:
					return "A robot's calibration ticks %s, step %s." % [id, step["id"]]
		_to_day(farm, 12)
		farm.exposure_tier = 3
		if DriftExposure.tier_for(DriftExposure.of(farm, 12)["pct"]) < 2:
			return "The test needs a farm that has slid."
		RecoveryChain.offer(farm, 12)
		return "" if not farm.recal_state["offered"] else "A robot's calibration opened The Long Recal.")


# --- Lab levels that open several quests at once (slice 1146) -------------------------

## A farm at `level` that has finished everything but `new_ones` and `busy` other quests.
func _at_lab(farm: GameStateScript, level: int, new_ones: Array[String], busy: int = 0) -> void:
	var open: int = busy
	farm.quest_state.clear()
	for quest: Dictionary in QuestEngine.quests():
		var id: String = quest["id"]
		if str(quest.get("scope", "farm")) != "farm" or QuestEngine.is_daily(quest) or id in new_ones:
			continue
		var entry: Dictionary = QuestEngine._accepted(farm, quest, [HOST] as Array[String])
		entry["accepted"] = 0
		if open > 0 and not quest.get("side", false) and not id in ["first_water", "floor_by_floor", "the_gate_key", "beacon_run"] \
				and (quest["steps"] as Array).all(func(step: Dictionary) -> bool: return step["check"] == "counter"):
			open -= 1
		else:
			entry["done"] = 0
			entry["steps_done"] = (quest["steps"] as Array).map(func(step: Dictionary) -> String: return step["id"])
		farm.quest_state[id] = entry
	farm.beacons_placed.assign(LavaHub.SPOTS.keys())
	farm.credibility = 9999
	farm.lab_xp = farm.xp_for_level(level)
	# Long past the first week, which has a pace of its own (FirstWeek).
	GameClock.elapsed_days = 30.0
	farm.action_counts.clear()


## Mornings until all of `ids` have come, or a line starting with "!" if one brought too many.
func _turns(farm: GameStateScript, ids: Array[String], most_days: int) -> String:
	var days: Array[String] = []
	for day: int in most_days:
		_morning(farm)
		var came: Array[String] = _fresh(farm)
		days.append(", ".join(came))
		if came.size() > QuestQueue.number("new_a_morning"):
			return "A morning brought %s." % [came]
		# A friend who is there the same morning brings no more.
		farm.update_quests([HOST, GUEST] as Array[String])
		if _fresh(farm) != came:
			return "With a friend there, %s became %s." % [came, _fresh(farm)]
		if ids.all(func(id: String) -> bool: return farm.quest_state.has(id)):
			return ""
	return "After %d mornings not all of %s had come: %s" % [most_days, ids, days]


func test_lab_12_and_lab_20_bring_their_quests_in_turns() -> String:
	var at_12: Array[String] = ["paperwork_from_orbit", "old_props", "something_knocks_back", "going_up"]
	var at_20: Array[String] = ["greenhouse_four", "shuttle_exam", "someone_stays_down"]
	for pair: Array in [[12, at_12], [20, at_20]]:
		var ids: Array[String] = pair[1]
		var problem: String = _farm(func(farm: GameStateScript) -> String:
			_at_lab(farm, pair[0], ids)
			return _turns(farm, ids, 2))
		if problem == "":
			problem = _farm(func(farm: GameStateScript) -> String:
				_at_lab(farm, pair[0], ids, QuestQueue.number("full_at"))
				if _open(farm).size() != QuestQueue.number("full_at"):
					return "The busy farm has %s open." % [_open(farm)]
				return _turns(farm, ids, 1 + 3 * QuestQueue.number("full_wait_days")))
		if problem != "":
			return "Lab level %d: %s" % [pair[0], problem]
	return ""


## The next quest of a line comes when the one before it is done, as it did.
func test_the_elevators_next_floor_waits_for_no_queue() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_at_lab(farm, 16, ["going_up", "floor_by_floor"] as Array[String], QuestQueue.number("full_at"))
		for _day: int in QuestQueue.number("full_wait_days"):
			_morning(farm)
		if not "going_up" in _open(farm) or farm.quest_state.has("floor_by_floor"):
			return "The first mornings left %s open." % [_open(farm)]
		farm.quest_state["going_up"]["done"] = GameClock.get_day_index()
		_morning(farm)
		return "" if "floor_by_floor" in _open(farm) else "The second elevator quest waited for a full farm.")


## A farm saved with all of them open keeps them, and one saved at the level without them gets them in turns.
func test_an_older_save_at_a_lab_level_keeps_its_quests() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var ids: Array[String] = ["paperwork_from_orbit", "old_props", "something_knocks_back", "bring_a_poncho", "going_up"]
		# These three need no quest before them, so this farm has met all they ask.
		var turns: Array[String] = ["paperwork_from_orbit", "bring_a_poncho", "going_up"]
		_at_lab(farm, 15, ids)
		# Many quests say more in a save than their entry, so this farm keeps the ones of the calendar alone.
		for id: String in farm.quest_state.keys():
			var quest: Dictionary = DataManager.get_record(&"quests", id, "quests")
			if not QuestQueue.is_queued(quest) or quest.get("side", false) or not quest["offer"]["when"] in ["always", "day_at_least"]:
				farm.quest_state.erase(id)
		farm.beacons_placed.clear()
		for had: bool in [true, false]:
			for id: String in ids:
				if had:
					farm.quest_state[id] = QuestEngine._accepted(farm, DataManager.get_record(&"quests", id, "quests"), [HOST] as Array[String])
				else:
					farm.quest_state.erase(id)
			farm.quests_known = QuestEngine.all_ids()
			var loaded: GameStateScript = GameStateScript.new()
			var problem: String = loaded.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
			loaded.update_quests_on_load()
			var open: Array[String] = _open(loaded)
			if problem == "" and had and not ids.all(func(id: String) -> bool: return id in open):
				problem = "The load left %s open." % [open]
			if problem == "" and not had:
				for _day: int in 12 * QuestQueue.number("full_wait_days"):
					_morning(loaded)
					var came: Array[String] = _fresh(loaded).filter(func(id: String) -> bool: return id in turns)
					if came.size() > QuestQueue.number("new_a_morning"):
						problem = "A morning after the load brought %s." % [came]
				if problem == "" and not turns.all(func(id: String) -> bool: return loaded.quest_state.has(id)):
					problem = "Not all of %s came after the load." % [turns]
			loaded.free()
			if problem != "":
				return problem
		return "")

func test_the_tunnel_jobs_wait_for_a_visit_without_using_the_queue() -> String:
	for zone: String in TunnelBench.JOBS:
		var id: String = TunnelBench.JOBS[zone]
		var quest: Dictionary = DataManager.get_record(&"quests", id, "quests")
		if QuestQueue.is_queued(quest) or quest.offer != {"when": "zone_visited", "zone": zone}:
			return id + " no longer opens on the hub visit."
	return ""
