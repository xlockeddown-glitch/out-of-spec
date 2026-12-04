extends RefCounted
## Remote bench calibrations from the Loom and the phone Loom (slice 69c).

const PHONE_SCENE: PackedScene = preload("res://ui/field_phone_hud.tscn")
const BENCH_SCENE: PackedScene = preload("res://ui/cal_bench_ui.tscn")


func test_protocol_unchanged() -> String:
	if CoopSession.PROTOCOL != 79:
		return "CoopSession.PROTOCOL is %d, expected 79 (no new command or synced field)." % CoopSession.PROTOCOL
	return ""


func test_benches_section_lists_right_instruments() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var loom := LoomUI.new()
	tree.root.add_child(loom)
	loom.open()
	var problem: String = ""
	var expected: Array[String] = GameState.bench_unit_ids() + GameState.standard_ids()
	if LoomUI.bench_instrument_ids() != expected:
		problem = "LoomUI.bench_instrument_ids should match bench_unit_ids + standard_ids."
	elif loom._bench_buttons.keys() != expected:
		problem = "LoomUI Benches section should list the same instruments as CalBenchUI."
	elif not loom._bench_buttons.has(GameState.HYGROMETER_ID) or loom._bench_buttons[GameState.HYGROMETER_ID].disabled:
		problem = "Hygrometer should be listed and enabled when its standard is on the colony."
	elif not loom._bench_buttons.has("humidity_generator") or not loom._bench_buttons["humidity_generator"].disabled:
		problem = "OIRM-only standard should be listed as disabled in Benches."
	if problem == "":
		GameState.at_oirm["humidity_generator"] = 99
		GameState.oirm_changed.emit()
		if not loom._bench_buttons[GameState.HYGROMETER_ID].disabled or not loom._bench_labels[GameState.HYGROMETER_ID].text.contains("at OIRM"):
			problem = "Hygrometer should disable with OIRM reason when its standard is at OIRM."
	loom.free()
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_remote_calibration_record_and_contract() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_day: float = GameClock.elapsed_days
	var saved_player: String = GameState.local_player_id
	GameClock.elapsed_days = 10.0
	GameState.local_player_id = "player_1"
	GameState.lab_xp = GameState.xp_for_level(40)
	GameState.hygrometer.last_cal_day = 0
	GameState.hygrometer.cal_due_day = 20
	GameState.steering.last_cal_day = 0
	GameState.steering.cal_due_day = 20
	GameState.contract_state = "active"
	GameState.contract_run = 0
	var count_before: int = GameState.cal_log.size()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var loom := LoomUI.new()
	tree.root.add_child(loom)
	loom.open()
	var problem: String = ""
	await loom._calibrate(GameState.HYGROMETER_ID)
	if GameState.cal_log.size() != count_before + 1:
		problem = "Remote calibration from the Loom should append a cal_log record."
	else:
		var rec: Dictionary = GameState.cal_log.back()
		if str(rec.get("performed_by", "")) != "player_1" or str(rec.get("programmed_by", "")) != "":
			problem = "Remote calibration must record performed_by = player_1 and programmed_by = ''."
		elif not bool(rec.get("traceable", false)) or not bool(rec.get("on_time", false)):
			problem = "Precondition: remote calibration should be traceable and on time."
		elif GameState.contract_run != 1:
			problem = "Remote calibration must count toward OIRM contract_run (got %d)." % GameState.contract_run
	if problem == "":
		# The Second Contract counts cal_log rows (traceable, on time, interval evidence, by a
		# player's own hand, programmed_by ""): the remote record must be such a row.
		GameState.contract_state = "complete"
		await loom._calibrate(GameState.STEERING_ID)
		var row: Dictionary = GameState.cal_log.back()
		var counts: bool = bool(row.get("traceable", false)) and bool(row.get("on_time", false))
		counts = counts and bool(row.get("interval_evidence", false))
		counts = counts and str(row.get("performed_by", "")) == "player_1" and str(row.get("programmed_by", "x")) == ""
		if str(row.get("instrument_id", "")) != GameState.STEERING_ID or not counts:
			problem = "A remote calibration must be a cal_log row that counts toward second_contract: %s" % [row]
	loom.free()
	GameState.local_player_id = saved_player
	GameClock.elapsed_days = saved_day
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_guest_remote_calibration_and_contract() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_day: float = GameClock.elapsed_days
	var saved_player: String = GameState.local_player_id
	var saved_guest: bool = FarmCommands.guest
	var saved_remote: Callable = FarmCommands.remote
	GameClock.elapsed_days = 10.0
	GameState.local_player_id = "player_2"
	GameState.hygrometer.last_cal_day = 0
	GameState.hygrometer.cal_due_day = 20
	GameState.contract_state = "active"
	GameState.contract_run = 0
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		FarmCommands.guest = false
		var answer: Variant = FarmCommands.execute("player_2", action, arguments)
		FarmCommands.guest = true
		return answer
	var count_before: int = GameState.cal_log.size()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var loom := LoomUI.new()
	tree.root.add_child(loom)
	loom.open()
	var problem: String = ""
	await loom._calibrate(GameState.HYGROMETER_ID)
	if GameState.cal_log.size() != count_before + 1:
		problem = "Guest remote calibration should append a cal_log record on the host."
	else:
		var rec: Dictionary = GameState.cal_log.back()
		if str(rec.get("performed_by", "")) != "player_2" or str(rec.get("programmed_by", "")) != "":
			problem = "Guest remote calibration must record performed_by = player_2 and programmed_by = ''."
		elif GameState.contract_run != 1:
			problem = "Guest remote calibration must count toward OIRM contract_run (got %d)." % GameState.contract_run
	loom.free()
	FarmCommands.remote = saved_remote
	FarmCommands.guest = saved_guest
	GameState.local_player_id = saved_player
	GameClock.elapsed_days = saved_day
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_host_refuses_same_cases_as_bench_and_handoff() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_day: float = GameClock.elapsed_days
	var saved_players: Array[String] = CoopSession.players.duplicate()
	var saved_places: Dictionary = GameState.player_places.duplicate(true)
	var saved_waits: bool = GameClock.morning_waits
	GameClock.elapsed_days = 10.0
	var count_before: int = GameState.cal_log.size()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var loom := LoomUI.new()
	tree.root.add_child(loom)
	loom.open()
	var problem: String = ""
	# 1. OIRM-only standard refused.
	await loom._calibrate("humidity_generator")
	if GameState.cal_log.size() != count_before or loom._bench_note.text == "":
		problem = "Remote calibration of an OIRM-only standard must be refused."
	# 2. Standard at OIRM refused.
	if problem == "":
		GameState.at_oirm["humidity_generator"] = 99
		await loom._calibrate(GameState.HYGROMETER_ID)
		if GameState.cal_log.size() != count_before or not loom._bench_note.text.contains("at OIRM"):
			problem = "Remote calibration with standard at OIRM must be refused."
		GameState.at_oirm.erase("humidity_generator")
	# 3. Past 06:00 with friends in refused.
	if problem == "":
		CoopSession.players = ["player_1", "player_2"]
		GameClock.morning_waits = true
		GameClock.elapsed_days = 10.99
		await loom._calibrate(GameState.HYGROMETER_ID)
		if GameState.cal_log.size() != count_before or loom._bench_note.text != GameState.NO_TIME_TONIGHT:
			problem = "Remote calibration past 06:00 with friends in must be refused."
		CoopSession.players.assign(saved_players)
		GameClock.morning_waits = saved_waits
		GameClock.elapsed_days = 10.0
	# 4. On a moon refused by FarmCommands.
	if problem == "":
		GameState.player_places[GameState.local_player_id] = [Shuttle.PHOBOS, 0]
		await loom._calibrate(GameState.HYGROMETER_ID)
		if GameState.cal_log.size() != count_before or loom._bench_note.text != FarmCommands.MOON_REFUSAL:
			problem = "Remote calibration while on a moon must be refused."
		GameState.player_places.erase(GameState.local_player_id)
	# 5. CalBenchUI handoff and return when bench_ui is wired.
	if problem == "":
		var bench: CalBenchUI = BENCH_SCENE.instantiate() as CalBenchUI
		tree.root.add_child(bench)
		loom.bench_ui = bench
		loom.open()
		loom._calibrate(GameState.HYGROMETER_ID)
		if loom.visible or not bench.visible or bench._current_id != GameState.HYGROMETER_ID:
			problem = "Calibrating from LoomUI with bench_ui should hide LoomUI and open CalBenchUI for that instrument."
		else:
			bench.close()
			if bench.visible or not loom.visible:
				problem = "Closing CalBenchUI opened from LoomUI should return to LoomUI."
		bench.free()
	loom.free()
	GameState.player_places = saved_places
	CoopSession.players.assign(saved_players)
	GameClock.morning_waits = saved_waits
	GameClock.elapsed_days = saved_day
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func test_phone_loom_relay_dish_and_lab_gate() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved_fake: String = SceneSwitcher.fake_scene_path
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var phone: FieldPhoneHUD = PHONE_SCENE.instantiate() as FieldPhoneHUD
	tree.root.add_child(phone)
	var problem: String = ""
	# Below lab level 40 and before relay dish.
	GameState.lab_xp = 0
	GameState.lab_gates_kept.clear()
	GameState.quest_state.erase(GameState.GOSSAMER_QUEST_ID)
	GameState.lab_xp_changed.emit()
	if not phone._loom_button.disabled or not phone._loom_button.text.contains("needs lab level 40"):
		problem = "Phone Loom must be locked with lab gate note below level 40."
	# At level 40+, before relay dish (The Gossamer Link).
	if problem == "":
		GameState.lab_xp = GameState.xp_for_level(40)
		GameState.lab_xp_changed.emit()
		if not phone._loom_button.disabled or not phone._loom_button.text.contains("Gossamer Link"):
			problem = "Phone Loom must stay locked before the relay dish (The Gossamer Link)."
	# After relay dish and at level 48: unlocked.
	if problem == "":
		GameState.lab_xp = GameState.xp_for_level(48)
		GameState.quest_state[GameState.GOSSAMER_QUEST_ID] = { "done": 10, "steps_done": ["seat_silk", "calibrate_dish"] }
		GameState.quests_changed.emit()
		if phone._loom_button.disabled or phone._loom_button.text != "LOOM":
			problem = "Phone Loom must unlock once The Gossamer Link is done and lab gate is open."
	# Lab gate still applies on the phone even if quest_state has gossamer_link done.
	if problem == "":
		GameState.lab_xp = 0
		GameState.lab_xp_changed.emit()
		if not phone._loom_button.disabled or not phone._loom_button.text.contains("needs lab level 40"):
			problem = "Phone Loom must still enforce the lab_gate_open 'loom' check."
	# Pressing unlocked LOOM button emits loom_pressed.
	if problem == "":
		GameState.lab_xp = GameState.xp_for_level(48)
		GameState.lab_xp_changed.emit()
		var pressed_count: Array[int] = [0]
		phone.loom_pressed.connect(func() -> void: pressed_count[0] += 1)
		phone._loom_button.pressed.emit()
		if pressed_count[0] != 1:
			problem = "Pressing unlocked LOOM button on phone should emit loom_pressed."
	# Drive from phone disables with 'Already here.' when already in the target scene.
	if problem == "":
		var loom := LoomUI.new()
		tree.root.add_child(loom)
		var own: String = GameState.rover_for(GameState.local_player_id)
		SceneSwitcher.fake_scene_path = SceneSwitcher.FARM_SCENE
		loom.open()
		if not loom._drive_buttons[own].disabled or not loom._status_labels[own].text.contains("Already here."):
			problem = "Drive for own rover should be disabled with 'Already here.' when already on the farm."
		SceneSwitcher.fake_scene_path = SceneSwitcher.DOME_SCENE
		loom._refresh()
		if loom._drive_buttons[own].disabled:
			problem = "Drive for own rover should be enabled from the dome."
		loom.free()
	phone.free()
	SceneSwitcher.fake_scene_path = saved_fake
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back
