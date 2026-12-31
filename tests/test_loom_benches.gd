extends RefCounted
## Remote bench calibrations from the Loom and the phone Loom (slice 69c).
## Each test pins the state it reads, then hands the work to a body that returns early;
## the restore runs after the body whatever it returned.

const PHONE_SCENE: PackedScene = preload("res://ui/field_phone_hud.tscn")
const BENCH_SCENE: PackedScene = preload("res://ui/cal_bench_ui.tscn")
const FARM_SCENE: PackedScene = preload("res://scenes/main_farm.tscn")
const TUNNELS_SCENE: PackedScene = preload("res://scenes/basalt_tunnels.tscn")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
const SETTINGS_PATH: String = "user://test_loom_benches_settings.cfg"
const HOST: String = "player_1"
const GUEST: String = "player_2"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Saves what the tests change and pins what they read: day 10 at 06:00, the host the only
## player, at the farm, nothing at OIRM, lab level 40, both standards owned, bench games off.
func _pin() -> Dictionary:
	var saved: Dictionary = {
		"held": SaveGame.snapshot(),
		"day": GameClock.elapsed_days,
		"player": GameState.local_player_id,
		"guest": FarmCommands.guest,
		"remote": FarmCommands.remote,
		"players": CoopSession.players.duplicate(),
		"places": GameState.player_places.duplicate(true),
		"waits": GameClock.morning_waits,
		"fake": SceneSwitcher.fake_scene_path,
		"hook": SceneSwitcher.swap_hook,
		"settings": MinigameSettings.path,
		"standard_mpe": {},
	}
	GameClock.elapsed_days = 10.0
	GameClock.morning_waits = false
	CoopSession.players.assign([HOST])
	GameState.local_player_id = HOST
	FarmCommands.guest = false
	GameState.player_places.clear()
	GameState.at_oirm.clear()
	GameState.lab_xp = GameState.xp_for_level(48)
	for sensor: DriftingSensor in [GameState.hygrometer, GameState.steering]:
		GameState.owned_standards[sensor.calibrated_by] = 0
		sensor.last_cal_day = 0
		sensor.cal_due_day = 20
	GameState.contract_state = "active"
	GameState.contract_run = 0
	SceneSwitcher.fake_scene_path = ""
	MinigameSettings.path = SETTINGS_PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	MinigameSettings._file = null
	MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
	return saved


func _unpin(saved: Dictionary) -> String:
	GameClock.elapsed_days = saved["day"]
	GameClock.morning_waits = saved["waits"]
	GameState.local_player_id = saved["player"]
	FarmCommands.guest = saved["guest"]
	var remote: Callable = saved["remote"]
	FarmCommands.remote = remote
	CoopSession.players.assign(saved["players"])
	GameState.player_places = saved["places"]
	SceneSwitcher.fake_scene_path = saved["fake"]
	var hook: Callable = saved["hook"]
	SceneSwitcher.swap_hook = hook
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	MinigameSettings.path = saved["settings"]
	MinigameSettings._file = null
	for id: String in saved["standard_mpe"]:
		GameState.get_sensor(id).mpe = saved["standard_mpe"][id]
	return SaveGame.restore(saved["held"])


func _wired_loom() -> Array:
	var bench: CalBenchUI = BENCH_SCENE.instantiate() as CalBenchUI
	_tree().root.add_child(bench)
	var loom := LoomUI.new()
	loom.bench_ui = bench
	_tree().root.add_child(loom)
	loom.open()
	return [loom, bench]


func _free_all(nodes: Array) -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()


## Presses CALIBRATE in the Loom, then the bench's own button; returns why it did not get
## there, or "".
func _calibrate_through_bench(loom: LoomUI, bench: CalBenchUI, id: String) -> String:
	# One active job, so "no job rows" in the Loom visit cannot pass for lack of any.
	var job_row: String = CalBenchUI.JOB_PREFIX + "loom_visit_job"
	GameState.active_jobs.append({"job_id": "loom_visit_job", "item": "test item", "customer": "test customer"})
	loom._calibrate(id)
	if loom.visible or not bench.visible or bench._current_id != id:
		GameState.active_jobs.pop_back()
		return "The Loom must hand %s to the bench and step aside." % id
	if not bench._instrument_option.has_focus():
		GameState.active_jobs.pop_back()
		return "The bench must keep the focus it took when the Loom steps aside."
	for listed: String in bench._ids:
		if listed.begins_with(CalBenchUI.JOB_PREFIX):
			GameState.active_jobs.pop_back()
			return "A bench visit from the Loom must list no job rows."
	await bench._on_calibrate_pressed()
	bench.close()
	if bench.visible or not loom.visible:
		GameState.active_jobs.pop_back()
		return "Closing the bench opened from the Loom must bring the Loom back."
	if bench.instruments_only:
		GameState.active_jobs.pop_back()
		return "Closing the bench must clear the instruments-only mode."
	# A later physical visit rebuilds the list and shows the job again.
	bench.open(id)
	var has_job: bool = bench.visible and bench._ids.has(job_row)
	bench.close()
	GameState.active_jobs.pop_back()
	if not has_job:
		return "A physical bench visit after a Loom visit must open and list the job rows."
	return ""


func _host_reason(id: String, player: String) -> String:
	var answer: Variant = FarmCommands.execute(player, &"calibrate_at_bench", [id])
	return str((answer as Dictionary).get("reason", "")) if answer is Dictionary else ""


func _second_contract_count() -> int:
	for quest: Dictionary in QuestEngine.quests():
		if str(quest["id"]) == "second_contract":
			var step: Dictionary = quest["steps"][0]
			return QuestEngine._count_rows(GameState, "cal_log", step["where"])
	return -1


func test_protocol_unchanged() -> String:
	if CoopSession.PROTOCOL != ProtocolPin.EXPECTED:
		return "CoopSession.PROTOCOL is %d, expected %d." % [CoopSession.PROTOCOL, ProtocolPin.EXPECTED]
	return ""


func test_benches_section_lists_right_instruments() -> String:
	var saved: Dictionary = _pin()
	var problem: String = _body_instrument_list()
	var back: String = _unpin(saved)
	return problem if problem != "" else back


func _body_instrument_list() -> String:
	var made: Array = _wired_loom()
	var loom: LoomUI = made[0]
	var bench: CalBenchUI = made[1]
	bench.open()
	var shown: Array[String] = []
	for id: String in bench._ids:
		if not id.begins_with(CalBenchUI.JOB_PREFIX):
			shown.append(id)
	var listed: Array = loom._bench_buttons.keys()
	var problem: String = ""
	if listed != shown:
		problem = "The Loom's Benches must list what CalBenchUI lists: %s vs %s." % [listed, shown]
	elif loom._bench_buttons[GameState.HYGROMETER_ID].disabled:
		problem = "Hygrometer should be enabled when its standard is on the colony."
	elif not loom._bench_buttons["humidity_generator"].disabled:
		problem = "OIRM-only standard should be listed as disabled."
	_free_all(made)
	return problem


func test_rows_update_in_place_and_keep_focus() -> String:
	var saved: Dictionary = _pin()
	var problem: String = _body_rows_in_place()
	var back: String = _unpin(saved)
	return problem if problem != "" else back


func _body_rows_in_place() -> String:
	var made: Array = _wired_loom()
	var loom: LoomUI = made[0]
	var row: Button = loom._bench_buttons[GameState.HYGROMETER_ID]
	row.grab_focus()
	var problem: String = ""
	# A change that leaves the list as it was updates the rows where they are.
	GameState.at_oirm["humidity_generator"] = 99
	GameState.oirm_changed.emit()
	if loom._bench_buttons[GameState.HYGROMETER_ID] != row:
		problem = "A refresh must not free the bench rows when the list is the same."
	elif not row.disabled or not loom._bench_labels[GameState.HYGROMETER_ID].text.contains("at OIRM"):
		problem = "The row should disable with the OIRM reason."
	GameState.at_oirm.clear()
	GameState.oirm_changed.emit()
	if problem == "":
		row.grab_focus()
		GameState.upgrades_changed.emit()
		GameState.robots_changed.emit()
		GameState.quests_changed.emit()
		if not row.has_focus():
			problem = "A focused CALIBRATE must keep focus across the refresh signals."
	# A new standard changes the list: the rows are rebuilt and focus comes back to its row.
	if problem == "":
		var extra: String = ""
		for id: String in GameState.all_standard_ids():
			if not GameState.owned_standards.has(id):
				extra = id
				break
		if extra == "":
			_free_all(made)
			return "Precondition: a standard that is not owned yet."
		GameState.owned_standards[extra] = 0
		GameState.upgrades_changed.emit()
		var rebuilt: Button = loom._bench_buttons[GameState.HYGROMETER_ID]
		if loom._bench_buttons.keys() != LoomUI.bench_instrument_ids() or not loom._bench_buttons.has(extra):
			problem = "The rows must follow the instrument list, including the new standard %s." % extra
		elif rebuilt == row or row.is_inside_tree():
			problem = "A changed instrument list must rebuild the rows."
		elif not rebuilt.has_focus():
			problem = "Focus must come back to the same instrument's row after a rebuild."
	_free_all(made)
	return problem


func test_remote_calibration_record_and_contract() -> String:
	var saved: Dictionary = _pin()
	var problem: String = await _body_record_and_contract()
	var back: String = _unpin(saved)
	return problem if problem != "" else back


func _body_record_and_contract() -> String:
	var made: Array = _wired_loom()
	var loom: LoomUI = made[0]
	var bench: CalBenchUI = made[1]
	var log_before: int = GameState.cal_log.size()
	var counted_before: int = _second_contract_count()
	var problem: String = await _calibrate_through_bench(loom, bench, GameState.STEERING_ID)
	if problem != "":
		_free_all(made)
		return problem
	if GameState.cal_log.size() != log_before + 1:
		_free_all(made)
		return "A calibration handed from the Loom to the bench must append a cal_log record."
	var rec: Dictionary = GameState.cal_log.back()
	if str(rec.get("performed_by", "?")) != HOST or str(rec.get("programmed_by", "?")) != "":
		problem = "The record must have performed_by = %s and programmed_by = '': %s" % [HOST, rec]
	elif not bool(rec.get("traceable", false)) or not bool(rec.get("on_time", false)) or not bool(rec.get("interval_evidence", false)):
		problem = "Precondition: the record should be traceable, on time and with interval evidence."
	elif GameState.contract_run != 1:
		problem = "The calibration must count toward the OIRM contract_run (got %d)." % GameState.contract_run
	elif _second_contract_count() != counted_before + 1:
		problem = "The calibration must count toward The Second Contract's step (%d to %d)." % [counted_before, _second_contract_count()]
	_free_all(made)
	return problem


func test_guest_remote_calibration_is_the_guests_own() -> String:
	var saved: Dictionary = _pin()
	var problem: String = await _body_guest()
	var back: String = _unpin(saved)
	return problem if problem != "" else back


func _body_guest() -> String:
	# The host is player_1 and the guest's connection says player_2: the record can name
	# the guest only if the host stamps the connection's id, not its own.
	var sent: Array = []
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		sent.append([action, arguments.duplicate()])
		FarmCommands.guest = false
		var answer: Variant = FarmCommands.execute(GUEST, action, arguments)
		FarmCommands.guest = true
		return answer
	GameState.player_places[GUEST] = [ZonePresence.DOME, 0]
	var made: Array = _wired_loom()
	var loom: LoomUI = made[0]
	var bench: CalBenchUI = made[1]
	var log_before: int = GameState.cal_log.size()
	var problem: String = await _calibrate_through_bench(loom, bench, GameState.HYGROMETER_ID)
	if problem != "":
		_free_all(made)
		return problem
	var asked: Array = []
	for one: Array in sent:
		if one[0] == &"calibrate_at_bench":
			asked.append(one[1])
	if asked != [[GameState.HYGROMETER_ID]]:
		problem = "A guest must send only the instrument id (no performer): %s." % [asked]
	elif GameState.cal_log.size() != log_before + 1:
		problem = "The host should append the guest's record."
	else:
		var rec: Dictionary = GameState.cal_log.back()
		if str(rec.get("performed_by", "?")) != GUEST or GameState.local_player_id == GUEST:
			problem = "The record must name the guest's connection (%s), not the host: %s" % [GUEST, rec.get("performed_by")]
		elif str(rec.get("programmed_by", "?")) != "":
			problem = "The guest's record must have programmed_by = ''."
		elif GameState.contract_run != 1:
			problem = "The guest's calibration must count toward contract_run (got %d)." % GameState.contract_run
	_free_all(made)
	return problem


func test_bench_problem_matches_the_host() -> String:
	var saved: Dictionary = _pin()
	var problem: String = _body_parity(saved)
	var back: String = _unpin(saved)
	return problem if problem != "" else back


## For each case: what the Loom shows (bench_problem), what the host answers, what a Loom
## press leaves in its note. All three are the same non-empty reason.
func _body_parity(saved: Dictionary) -> String:
	var made: Array = _wired_loom()
	var loom: LoomUI = made[0]
	var hygro: String = GameState.HYGROMETER_ID
	var standard_id: String = GameState.hygrometer.calibrated_by
	var cases: Array[Dictionary] = []
	cases.append({ "name": "OIRM-only standard", "id": "humidity_generator", "setup": func() -> void: pass })
	cases.append({ "name": "standard at OIRM", "id": hygro, "setup": func() -> void: GameState.at_oirm[standard_id] = 99 })
	cases.append({ "name": "standard missing", "id": hygro, "setup": func() -> void: GameState.owned_standards.erase(standard_id) })
	cases.append({ "name": "TUR under floor", "id": hygro, "setup": func() -> void:
		var standard: DriftingSensor = GameState.get_sensor(standard_id)
		saved["standard_mpe"][standard_id] = standard.mpe
		standard.mpe = standard.mpe * 1000.0 + 1000.0 })
	cases.append({ "name": "past 06:00 with friends in", "id": hygro, "setup": func() -> void:
		CoopSession.players.assign([HOST, GUEST])
		GameClock.morning_waits = true
		GameClock.elapsed_days = 10.99 })
	cases.append({ "name": "past 06:00 with the standard at OIRM", "id": hygro, "setup": func() -> void:
		GameState.at_oirm[standard_id] = 99
		CoopSession.players.assign([HOST, GUEST])
		GameClock.morning_waits = true
		GameClock.elapsed_days = 10.99 })
	cases.append({ "name": "on a moon, past 06:00, standard at OIRM", "id": hygro, "setup": func() -> void:
		GameState.at_oirm[standard_id] = 99
		CoopSession.players.assign([HOST, GUEST])
		GameClock.morning_waits = true
		GameClock.elapsed_days = 10.99
		GameState.player_places[HOST] = [Shuttle.PHOBOS, 0] })
	cases.append({ "name": "on a moon", "id": hygro, "setup": func() -> void: GameState.player_places[HOST] = [Shuttle.PHOBOS, 0] })
	for one: Dictionary in cases:
		var held: Dictionary = SaveGame.snapshot()
		var before_mpe: Dictionary = (saved["standard_mpe"] as Dictionary).duplicate()
		var setup: Callable = one["setup"]
		setup.call()
		var id: String = one["id"]
		var shown: String = GameState.bench_problem(id, HOST)
		var host: String = _host_reason(id, HOST)
		loom._bench_note.text = ""
		# A unit whose standard left the colony has no row to press.
		var listed: bool = id in LoomUI.bench_instrument_ids()
		loom._calibrate(id)
		var note: String = loom._bench_note.text if listed else shown
		var visible_now: bool = loom.visible
		for sensor_id: String in saved["standard_mpe"]:
			GameState.get_sensor(sensor_id).mpe = saved["standard_mpe"][sensor_id]
		saved["standard_mpe"] = before_mpe
		GameState.player_places.clear()
		CoopSession.players.assign([HOST])
		GameClock.morning_waits = false
		GameClock.elapsed_days = 10.0
		var back: String = SaveGame.restore(held)
		var name: String = one["name"]
		if back != "":
			_free_all(made)
			return back
		if shown == "" or shown != host:
			_free_all(made)
			return "%s: bench_problem '%s' must equal the host's '%s'." % [name, shown, host]
		if note != shown or not visible_now:
			_free_all(made)
			return "%s: pressing CALIBRATE must leave the note '%s' and keep the Loom open (note '%s')." % [name, shown, note]
	_free_all(made)
	return ""


func test_no_refusal_when_the_bench_would_accept() -> String:
	var saved: Dictionary = _pin()
	var shown: String = GameState.bench_problem(GameState.HYGROMETER_ID, HOST)
	var log_before: int = GameState.cal_log.size()
	var host: String = _host_reason(GameState.HYGROMETER_ID, HOST)
	var logged: int = GameState.cal_log.size() - log_before
	var back: String = _unpin(saved)
	if shown != "" or host != "":
		return "A pinned, in-service hygrometer should have no refusal: '%s' / '%s'." % [shown, host]
	if logged != 1:
		return "The host should have calibrated (one cal_log row), not just answered with no reason (%d rows)." % logged
	return back


func test_loom_without_a_bench_calibrates_nothing() -> String:
	var saved: Dictionary = _pin()
	var loom := LoomUI.new()
	_tree().root.add_child(loom)
	loom.open()
	var log_before: int = GameState.cal_log.size()
	await loom._calibrate(GameState.HYGROMETER_ID)
	var calibrated: bool = GameState.cal_log.size() != log_before
	var note: String = loom._bench_note.text
	loom.free()
	var back: String = _unpin(saved)
	if calibrated or note == "":
		return "With no bench wired the Loom must refuse with a note, never calibrate."
	return back


func test_bench_visits_hide_and_return_only_when_started_here() -> String:
	var saved: Dictionary = _pin()
	var problem: String = _body_visits()
	var back: String = _unpin(saved)
	return problem if problem != "" else back


## The Loom steps aside only for a bench that opened, and only a visit it started brings
## it back.
func _body_visits() -> String:
	var bench: CalBenchUI = BENCH_SCENE.instantiate() as CalBenchUI
	_tree().root.add_child(bench)
	var loom := LoomUI.new()
	loom.bench_ui = bench
	_tree().root.add_child(loom)
	loom.open()
	# Refused before the bench is asked: the Loom stays, with no return pending.
	GameState.at_oirm["humidity_generator"] = 99
	loom._calibrate(GameState.HYGROMETER_ID)
	var problem: String = ""
	if not loom.visible or bench.visible or loom._returning:
		problem = "A refused CALIBRATE must leave the Loom open and no return armed."
	GameState.at_oirm.clear()
	if problem == "":
		# The bench closing without the Loom having opened it must not pop the Loom open.
		loom.hide()
		bench.open(GameState.HYGROMETER_ID)
		bench.close()
		if loom.visible:
			problem = "A physical bench closing must not reopen the Loom."
	if problem == "":
		# Two visits in a row each come back to the Loom, with no return left pending.
		loom.open()
		for i: int in 2:
			loom._calibrate(GameState.HYGROMETER_ID)
			bench.close()
		if not loom.visible or loom._returning:
			problem = "Each CALIBRATE visit must return to the Loom once, leaving nothing pending."
	if problem == "":
		# After Loom visits, a physical open and close still must not bring the Loom back.
		loom.hide()
		bench.open(GameState.HYGROMETER_ID)
		bench.close()
		if loom.visible or bench.instruments_only:
			problem = "A physical bench visit after Loom visits must not reopen the Loom or keep the instruments-only mode."
	_free_all([bench, loom])
	return problem


func test_bench_close_clears_instruments_only_itself() -> String:
	var saved: Dictionary = _pin()
	var bench: CalBenchUI = BENCH_SCENE.instantiate() as CalBenchUI
	_tree().root.add_child(bench)
	bench.instruments_only = true
	bench.open(GameState.HYGROMETER_ID)
	bench.close()
	var problem: String = "" if not bench.instruments_only else "CalBenchUI.close() must clear instruments_only by itself."
	_free_all([bench])
	var back: String = _unpin(saved)
	return problem if problem != "" else back


func test_phone_loom_relay_dish_and_lab_gate() -> String:
	var saved: Dictionary = _pin()
	var problem: String = _body_phone_gate()
	var back: String = _unpin(saved)
	return problem if problem != "" else back


func _body_phone_gate() -> String:
	var phone: FieldPhoneHUD = PHONE_SCENE.instantiate() as FieldPhoneHUD
	_tree().root.add_child(phone)
	var problem: String = ""
	GameState.lab_xp = 0
	GameState.lab_gates_kept.clear()
	GameState.quest_state.erase(GameState.GOSSAMER_QUEST_ID)
	GameState.lab_xp_changed.emit()
	if not phone._loom_button.disabled or phone._loom_button.text != "LOOM (needs lab level 40)":
		problem = "Phone Loom must be locked with the lab gate note below level 40: '%s'." % phone._loom_button.text
	GameState.lab_xp = GameState.xp_for_level(40)
	GameState.lab_xp_changed.emit()
	if problem == "" and (not phone._loom_button.disabled or not phone._loom_button.text.contains("Gossamer Link")):
		problem = "Phone Loom must stay locked before the relay dish (The Gossamer Link)."
	GameState.lab_xp = GameState.xp_for_level(48)
	GameState.quest_state[GameState.GOSSAMER_QUEST_ID] = { "done": 10, "steps_done": ["seat_silk", "calibrate_dish"] }
	GameState.quests_changed.emit()
	if problem == "" and (phone._loom_button.disabled or phone._loom_button.text != "LOOM  [%s]" % Controls.short_prompt(&"open_loom")):
		problem = "Phone Loom must unlock once The Gossamer Link is done and the lab gate is open."
	GameState.lab_xp = 0
	GameState.lab_xp_changed.emit()
	if problem == "" and (not phone._loom_button.disabled or not phone._loom_button.text.contains("needs lab level 40")):
		problem = "Phone Loom must still enforce the lab gate with the quest done."
	GameState.lab_xp = GameState.xp_for_level(48)
	GameState.lab_xp_changed.emit()
	var pressed_count: Array[int] = [0]
	phone.loom_pressed.connect(func() -> void: pressed_count[0] += 1)
	phone._loom_button.pressed.emit()
	if problem == "" and pressed_count[0] != 1:
		problem = "Pressing the unlocked LOOM button should emit loom_pressed."
	phone.free()
	return problem


func test_drive_from_the_phone_is_for_the_dome_only() -> String:
	var saved: Dictionary = _pin()
	var problem: String = _body_drive()
	var back: String = _unpin(saved)
	return problem if problem != "" else back


func _body_drive() -> String:
	var loom := LoomUI.new()
	_tree().root.add_child(loom)
	var own: String = GameState.rover_for(HOST)
	var swaps: Array[String] = []
	SceneSwitcher.swap_hook = func(path: String) -> void: swaps.append(path)
	var saved_pending: bool = SceneSwitcher._airlock_pending
	var saved_travel: bool = FastTravel.pending
	var saved_drivers: Dictionary = CoopRovers._drivers.duplicate()
	var saved_zone: String = GameState.rover_zone
	CoopRovers._drivers.clear()
	var problem: String = ""
	# On the farm: already there.
	SceneSwitcher.fake_scene_path = SceneSwitcher.FARM_SCENE
	loom.open()
	if not loom._drive_buttons[own].disabled or not loom._status_labels[own].text.contains("Already here."):
		problem = "Drive should say 'Already here.' on the farm."
	# In a zone: there is no airlock to take, so Drive is off, with a reason, and does nothing.
	SceneSwitcher.fake_scene_path = SceneSwitcher.scene_for_zone(GameState.TUNNELS_ZONE)
	loom._refresh()
	if problem == "" and (not loom._drive_buttons[own].disabled or not loom._status_labels[own].text.contains("Drive from the dome console.")):
		problem = "Drive should be off with a reason outside the dome."
	loom._drive(own)
	if problem == "" and not swaps.is_empty():
		problem = "Pressing Drive outside the dome must not change scene."
	# On the farm and in a zone the field rover (parked in a zone) is off too, for every rover.
	var field: String = GameState.TUNNEL_ROVER
	GameState.rover_zone = GameState.TUNNELS_ZONE
	var day_before_field: float = GameClock.elapsed_days
	GameClock.elapsed_days = 10.5
	for scene_path: String in [SceneSwitcher.FARM_SCENE, SceneSwitcher.scene_for_zone(MineDepth.ZONE)]:
		SceneSwitcher.fake_scene_path = scene_path
		loom._refresh()
		if problem == "" and (not loom._rover_ids().has(field) or not loom._drive_buttons[field].disabled or not loom._status_labels[field].text.contains("Drive from the dome console.")):
			problem = "The field rover's Drive must be off with the dome reason in %s." % scene_path
		loom._drive(field)
		if problem == "" and not swaps.is_empty():
			problem = "Pressing the field rover's Drive in %s must not change scene." % scene_path
	GameClock.elapsed_days = day_before_field
	# In the dome: enabled, and pressing it airlocks out to the farm.
	SceneSwitcher.fake_scene_path = SceneSwitcher.DOME_SCENE
	loom._refresh()
	if problem == "" and loom._drive_buttons[own].disabled:
		problem = "Drive should be enabled in the dome."
	if problem == "":
		loom._drive_buttons[own].pressed.emit()
		if swaps != [SceneSwitcher.FARM_SCENE]:
			problem = "Drive from the dome should airlock to the farm: %s." % [swaps]
	loom.free()
	SceneSwitcher._airlock_pending = saved_pending
	FastTravel.pending = saved_travel
	CoopRovers._drivers = saved_drivers
	GameState.rover_zone = saved_zone
	return problem


## The farm and the tunnels wire the phone's LOOM button to a Loom with the bench and the
## card editor; it opens at level 40 with the dish and says why not otherwise.
func test_scenes_wire_the_phone_loom() -> String:
	var saved: Dictionary = _pin()
	var problem: String = ""
	for scene: PackedScene in [FARM_SCENE, TUNNELS_SCENE]:
		var root: Node = scene.instantiate()
		_tree().root.add_child(root)
		var loom: LoomUI = root.find_child("LoomUI", true, false) as LoomUI
		var hud: FieldPhoneHUD = root.find_child("FieldPhoneHUD", true, false) as FieldPhoneHUD
		if loom == null or hud == null or loom.bench_ui == null or loom.robots_ui == null:
			problem = "%s must have a LoomUI with a bench and a card editor beside the phone." % root.name
		else:
			GameState.quest_state[GameState.GOSSAMER_QUEST_ID] = { "done": 10, "steps_done": ["seat_silk", "calibrate_dish"] }
			GameState.lab_gates_kept.clear()
			GameState.lab_xp = 0
			hud.loom_pressed.emit()
			var locked_open: bool = loom.visible
			GameState.lab_xp = GameState.xp_for_level(48)
			GameState.quest_state.erase(GameState.GOSSAMER_QUEST_ID)
			hud.loom_pressed.emit()
			var dish_locked_open: bool = loom.visible
			GameState.quest_state[GameState.GOSSAMER_QUEST_ID] = { "done": 10, "steps_done": ["seat_silk", "calibrate_dish"] }
			GameState.lab_xp = GameState.xp_for_level(48)
			hud.loom_pressed.emit()
			var unlocked_open: bool = loom.visible
			loom.hide()
			var blocker := Control.new()
			blocker.add_to_group(QuestsUI.MODAL_GROUP)
			root.add_child(blocker)
			hud.loom_pressed.emit()
			var blocked_open: bool = loom.visible
			blocker.free()
			if locked_open or dish_locked_open or not unlocked_open or blocked_open:
				problem = "%s: the phone Loom should open only when unlocked and no other panel is up." % root.name
		root.free()
		if problem != "":
			break
	var back: String = _unpin(saved)
	return problem if problem != "" else back
