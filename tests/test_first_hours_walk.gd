extends RefCounted
## The first hours in order, as a new player has them (slice 1267): a next job is always there, a
## job that is done on arrival says so once, and the phone names the end of the day.

const Pace: GDScript = preload("res://tests/test_quest_pace.gd")
const Now: GDScript = preload("res://tests/test_what_now.gd")
const HOST: String = "player_1"
const NOBODY: Array[String] = []


func _phone_text(farm: Node) -> String:
	return "\n".join(farm.phone_log)


func test_first_calibration_follows_the_probe_on_the_same_day() -> String:
	var pace: RefCounted = Pace.new()
	return pace._farm(func(farm: Node) -> String:
		pace._count(farm, "till")
		pace._count(farm, "plant_crop")
		farm.update_quests(NOBODY, false)
		if farm.quest_state.has("first_calibration"):
			return "First Calibration came before the probe was read."
		pace._count(farm, "read_probe")
		farm.update_quests(NOBODY, false)
		farm.update_quests(NOBODY, false)
		if not QuestEngine.is_done(farm, "read_the_probe"):
			return "Reading the probe should finish Read the Probe."
		if not farm.quest_state.has("first_calibration") or QuestEngine.is_done(farm, "first_calibration"):
			return "First Calibration should be open as soon as the probe is read, still on day 1."
		return "")


func test_lin_does_not_ask_for_a_first_seed_that_is_in_the_ground() -> String:
	var pace: RefCounted = Pace.new()
	return pace._farm(func(farm: Node) -> String:
		pace._count(farm, "read_probe")
		farm.update_quests(NOBODY, false)
		farm.plantings[Vector3i(1, 0, 1)] = {"crop_id": "dust_turnip", "days_grown": 0, "out_of_band_days": 0, "setpoint": 0.2}
		pace._calibrated(farm, "hygrometer")
		farm.update_quests(NOBODY, false)
		farm.update_quests(NOBODY, false)
		var said: String = _phone_text(farm)
		if not QuestEngine.is_done(farm, "first_calibration"):
			return "A calibration should finish First Calibration."
		if QuestEngine.phone_line("npcs/lin/quests/first_calibration_planted") not in said:
			return "Lin should say the next job comes in the morning."
		return "" if "first seed" not in said else "Lin asked for a first seed with one in the ground.")


func test_a_masa_job_done_on_arrival_says_so_once() -> String:
	var pace: RefCounted = Pace.new()
	return pace._farm(func(farm: Node) -> String:
		for counter: String in ["till", "plant_crop", "read_probe"]:
			pace._count(farm, counter)
		pace._calibrated(farm, "hygrometer")
		farm.update_quests(NOBODY, false)
		pace._morning(farm)
		pace._calibrated(farm, "soil_probe")
		farm.update_quests(NOBODY, false)
		pace._to_day(farm, 7)  # Such jobs come one a morning (slice 1270).
		for id: String in ["masa_public_lease", "masa_as_found"]:
			var quest: Dictionary = DataManager.get_record(&"quests", id, "quests")
			var said: String = _phone_text(farm)
			if not QuestEngine.is_done(farm, id):
				return "%s should be done as it arrives." % id
			if quest.offer_line_ahead not in said or QuestEngine.phone_line(quest.rewards.phone) in said:
				return "%s should send its one message and no second one." % id
			if int(quest.rewards.credits) <= 0:
				return "%s should still pay." % id
		return "")


func test_the_phone_names_bed_when_the_first_jobs_are_done() -> String:
	return await Now.new()._farm_phone(func(_keys: RefCounted, hud: FieldPhoneHUD) -> String:
		hud._process(2.0)
		if hud._ideas[0].id == WhatNow.BED:
			return "Bed came up before the first jobs were done."
		GameState.quest_state = {"first_calibration": {"accepted": 1, "done": 1, "steps_done": ["calibrate"]}}
		GameState.plantings = {}
		var rows: Array[Dictionary] = [WhatNow._idea("Little", "stone", "Look for a stone", "Pretty")]
		if not WhatNow._bedtime(GameState, 1, rows):
			return "With only a stone to look for, the phone should name the end of the day."
		rows.append(WhatNow._idea("Farm", "water", "Water", "Dry"))
		if WhatNow._bedtime(GameState, 1, rows):
			return "With a chore left, it is not bedtime."
		rows.resize(1)
		if WhatNow._bedtime(GameState, FirstDays.length() + 1, rows):
			return "After the first days nobody needs telling."
		hud._ideas = [WhatNow._idea("Rest", WhatNow.BED, "Today's work is done", "Go to bed")] as Array[Dictionary]
		if hud.early_idea().get("id", "") != WhatNow.BED:
			return "The phone should show the bed line."
		return "")


func test_the_bench_opens_on_the_instrument_the_quest_asks_for() -> String:
	return await Now.new()._farm_phone(func(_keys: RefCounted, _hud: FieldPhoneHUD) -> String:
		if QuestGuide.bench_instrument(GameState, HOST) != "hygrometer":
			return "With no quest the bench should open on the hygrometer."
		GameState.quest_state = {"thirsty_probe": {"accepted": 2, "done": -1, "steps_done": ["kit"]}}
		GameState.quests_changed.emit()
		QuestPin.pin("thirsty_probe")
		var got: String = QuestGuide.bench_instrument(GameState, HOST)
		QuestPin.pin("")
		return "" if got == "soil_probe" else "The Thirsty Probe should open the bench on the soil probe, not %s." % got)


func test_the_arrow_goes_to_the_plot_until_there_is_a_crate_to_sell() -> String:
	return await Now.new()._farm_phone(func(_keys: RefCounted, _hud: FieldPhoneHUD) -> String:
		GameState.quest_state = {"thirsty_probe": {"accepted": 2, "done": -1, "steps_done": ["kit", "cal"]}}
		# A gift in the bin has no crop name, and it is not a crate for Lin.
		GameState.harvest_bin.assign([{"gift_id": "egg"}])
		var first: String = QuestGuide._place_for_quest(GameState, HOST, "thirsty_probe")
		GameState.harvest_bin.append({"crop_id": "dust_turnip", "in_spec": true})
		var then: String = QuestGuide._place_for_quest(GameState, HOST, "thirsty_probe")
		GameState.harvest_bin.clear()
		return "" if first == "farm" and then == "bram_bay" else "The plot first and then the bay, not %s and %s." % [first, then])


func test_the_steering_job_leads_to_the_rover() -> String:
	return "" if QuestGuide.place_of("masa_pulling_to_starboard", "zero") == "tractor" else "The arrow should lead to your own rover."


func test_lins_first_job_leads_before_newer_ones() -> String:
	return await Now.new()._farm_phone(func(_keys: RefCounted, _hud: FieldPhoneHUD) -> String:
		GameState.harvest_bin.clear()
		GameState.plantings = {}
		GameState.quest_state = {
			"thirsty_probe": {"accepted": 2, "done": -1, "steps_done": ["kit", "cal"]},
			"masa_pulling_to_starboard": {"accepted": 3, "done": -1, "steps_done": []},
		}
		var lead: String = QuestLead.of(GameState, HOST)
		if lead != "thirsty_probe":
			return "The turnip should be planted before the steering job leads, not %s." % lead
		GameState.plantings = {Vector3i(1, 0, 1): {"crop_id": "dust_turnip", "planted_day": 3, "planted_at": 3.0, "days_grown": 0, "setpoint": 0.25, "out_of_band_days": 0, "out_today": false, "advance": 0}}
		lead = QuestLead.of(GameState, HOST)
		GameState.plantings = {}
		return "" if lead == "masa_pulling_to_starboard" else "While the turnip grows the newer job should lead, not %s." % lead)
