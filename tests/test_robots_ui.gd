extends RefCounted
## Headless click tests for RobotsUI (scripts/ui/robots_ui.gd).
## Restores every global it touches and frees every node/GameState it creates.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const STANDARD: String = "torque_standard"
const SENSORS: Array[String] = [
	"robot_joint_encoder@TR-1",
	"robot_grip_torque@TR-1",
	"robot_tank_pressure@TR-1",
	"robot_soil_probe@TR-1",
]


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _frame() -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame


## A press with a pad or a key comes from the button that has the focus.
func _press(button: Button) -> void:
	button.grab_focus()
	button.pressed.emit()
	await _frame()


func _globals() -> Dictionary:
	var std_state: Dictionary = {}
	for sid: String in GameState.standard_ids():
		var s: DriftingSensor = GameState.get_sensor(sid)
		if s != null:
			std_state[sid] = { "due": s.cal_due_day, "error": s.error }
	var held: Dictionary = {
		"clock": GameClock.elapsed_days,
		"credits": GameState.credits,
		"ore": GameState.crystal_ore,
		"spools": GameState.optical_silk_spools,
		"species": GameState._spool_species.duplicate(),
		"tier1": GameState.tier1_unlocked,
		"lab_xp": GameState.lab_xp,
		"kept": GameState.lab_gates_kept.duplicate(),
		"skills": GameState.player_skill_xp.duplicate(true),
		"standards": GameState.owned_standards.duplicate(true),
		"certs": GameState.certificates.duplicate(true),
		"oirm": GameState.at_oirm.duplicate(true),
		"robots": GameState.robots.duplicate(true),
		"cal_records": GameState.last_cal_records.duplicate(true),
		"suspects": GameState.suspect_units.duplicate(true),
		"uplinks": GameState.rover_uplinks.duplicate(true),
		"local_id": GameState.local_player_id,
		"override_day": GameState.last_interlock_override_day,
		"actions": GameState.action_counts.duplicate(true),
		"std_state": std_state,
		"guest": FarmCommands.guest,
		"remote": FarmCommands.remote,
	}
	GameClock.elapsed_days = 6.0
	GameState.local_player_id = "player_1"
	GameState.lab_gates_kept = GameState.all_lab_gate_ids()
	GameState.credits = 100000
	GameState.crystal_ore = 100
	GameState.optical_silk_spools = 3
	GameState._spool_species.assign([&"a", &"b", &"c"])
	GameState.tier1_unlocked = true
	GameState.robots = {}
	GameState._sync_robot_sensors(GameState.robots)
	GameState.last_cal_records = {}
	GameState.suspect_units = {}
	GameState.rover_uplinks = {}
	GameState.at_oirm = {}
	GameState.player_skill_xp = {}
	_own(STANDARD)
	_own("rotary_table")
	_own("reference_gauge")
	_own("field_meter_dc")
	FarmCommands.guest = false
	FarmCommands.remote = Callable()
	return held


func _put_back(held: Dictionary) -> void:
	GameClock.elapsed_days = float(held["clock"])
	GameState.credits = int(held["credits"])
	GameState.crystal_ore = int(held["ore"])
	GameState.optical_silk_spools = int(held["spools"])
	GameState._spool_species.assign(held["species"])
	GameState.tier1_unlocked = bool(held["tier1"])
	GameState.lab_xp = int(held["lab_xp"])
	GameState.lab_gates_kept.assign(held["kept"])
	GameState.player_skill_xp = held["skills"]
	GameState.owned_standards = held["standards"]
	GameState.certificates = held["certs"]
	GameState.at_oirm = held["oirm"]
	GameState.robots = held["robots"]
	GameState._sync_robot_sensors(GameState.robots)
	GameState.last_cal_records = held["cal_records"]
	GameState.suspect_units = held["suspects"]
	GameState.rover_uplinks = held["uplinks"]
	GameState.local_player_id = str(held["local_id"])
	GameState.last_interlock_override_day = int(held["override_day"])
	GameState.action_counts = held["actions"]
	var std_state: Dictionary = held["std_state"]
	for sid: String in std_state:
		var s: DriftingSensor = GameState.get_sensor(sid)
		if s != null:
			s.cal_due_day = int(std_state[sid]["due"])
			s.error = float(std_state[sid]["error"])
	FarmCommands.guest = bool(held["guest"])
	FarmCommands.remote = held["remote"]


func _own(id: String) -> void:
	GameState.owned_standards[id] = 0
	GameState.get_sensor(id).cal_due_day = 1000
	GameState.certificates[id] = { "id": "TEST-" + id, "standard_id": id }


func _set_skill(skill_id: String, level: int, player_id: String = "player_1") -> void:
	(GameState.player_skill_xp.get_or_add(player_id, {}) as Dictionary)[skill_id] = GameState.xp_for_level(level)


func _make_commissioning_robot() -> void:
	GameState.build_robot("trellis")
	GameClock.elapsed_days = 7.0
	GameState._finish_robot_builds(8)


func _calibrate_all_sensors() -> String:
	for id: String in SENSORS:
		var record: Dictionary = GameState.calibrate(id)
		if record.get("refused", false) or record.get("result", "") != CalUncertainty.PASS or not record.get("traceable", false):
			return "Failed to calibrate %s: %s" % [id, record]
	return ""


func _make_released_robot() -> String:
	_make_commissioning_robot()
	var problem: String = _calibrate_all_sensors()
	if problem != "":
		return problem
	return GameState.release_robot("TR-1")


func _build_snapshot() -> Array:
	return [GameState.robots.size(), GameState.credits, GameState.crystal_ore, GameState.optical_silk_spools]


## Presses BUILD once on a cleared result line and checks the refusal text, unchanged
## robots/credits/ore/spools, and that the button was not armed.
func _build_refusal(ui: RobotsUI, needle: String) -> String:
	var before: Array = _build_snapshot()
	var btn: Button = _find_button(ui._rows, "BUILD Trellis")
	if btn == null:
		return "Missing BUILD Trellis button for refusal '%s'." % needle
	ui._result.text = ""
	await _press(btn)
	if not needle in ui._result.text:
		return "Expected refusal containing '%s', got '%s'." % [needle, ui._result.text]
	if _build_snapshot() != before:
		return "Refusal '%s' changed robots/credits/ore/spools: %s -> %s" % [needle, before, _build_snapshot()]
	if _find_button(ui._rows, "PRESS AGAIN TO BUILD") != null:
		return "Refusal '%s' must not arm the build button." % needle
	return ""


func _open_ui(cards_only: bool = false) -> RobotsUI:
	var ui := RobotsUI.new()
	ui.cards_only = cards_only
	_root().add_child(ui)
	ui.open()
	return ui


func _close_ui(ui: RobotsUI) -> void:
	_root().remove_child(ui)
	ui.free()


func _find_button(node: Node, prefix: String) -> Button:
	var btn := node as Button
	if btn != null and btn.text.begins_with(prefix):
		return btn
	for child: Node in node.get_children():
		var found: Button = _find_button(child, prefix)
		if found != null:
			return found
	return null


func _row_texts(ui: RobotsUI) -> Array[String]:
	var out: Array[String] = []
	for child: Node in ui._rows.find_children("*", "", true, false):
		if child is Label:
			out.append((child as Label).text)
		elif child is Button:
			out.append((child as Button).text)
	return out


func _all_texts(ui: RobotsUI) -> Array[String]:
	var out: Array[String] = []
	for node: Node in ui._rows.find_children("*", "", true, false):
		if node is Label:
			out.append((node as Label).text)
		elif node is Button:
			out.append((node as Button).text)
	return out


func _has_text(ui: RobotsUI, needle: String) -> bool:
	for text: String in _row_texts(ui):
		if needle in text:
			return true
	return false


class CountingBench extends CalBenchUI:
	var visits: int = 0

	func _read_robot_papers() -> void:
		visits += 1
		super()


func test_a_new_sensor_checks_the_log_once_per_selection() -> String:
	var held: Dictionary = _globals()
	var log_before: Array[Dictionary] = GameState.cal_log
	GameState.cal_log = []
	for i: int in 100:
		GameState.cal_log.append({"instrument_id": "hygrometer", "day": i})
	_make_commissioning_robot()
	var scene: Control = preload("res://ui/cal_bench_ui.tscn").instantiate()
	scene.set_script(CountingBench)
	var bench := scene as CountingBench
	_root().add_child(bench)
	bench.open(SENSORS[0])
	var shown: String = bench._result_label.text
	for i: int in 5:
		bench._on_time_advanced()
	var problem: String = ""
	if bench._current_id != SENSORS[0] or bench.visits != 1 or bench._risk != "" or shown != bench._result_label.text:
		problem = "An uncalibrated sensor changed or read the log %d times." % bench.visits
	bench._zero_game.show()
	GameState.cal_log.append({"instrument_id": "hygrometer", "day": 101})
	bench._on_time_advanced()
	if bench.visits != 1:
		problem = "A game in progress must wait to read new papers."
	bench._zero_game.hide()
	bench._on_time_advanced()
	if bench.visits != 2:
		problem = "The new log entry did not invalidate the lookup."
	bench._on_instrument_selected(bench._ids.find(SENSORS[1]))
	if bench.visits != 3:
		problem = "A different sensor needs its own lookup."
	bench.close()
	bench.free()
	GameState.cal_log = log_before
	_put_back(held)
	return problem


func test_open_close_esc_and_owned_robots() -> String:
	var held: Dictionary = _globals()
	var problem: String = ""
	var ui := RobotsUI.new()
	_root().add_child(ui)
	if ui.visible:
		problem = "RobotsUI should start hidden."
	elif not ui.is_in_group(QuestsUI.MODAL_GROUP):
		problem = "RobotsUI should join the modal group."
	var closed_count: Array[int] = [0]
	ui.closed.connect(func() -> void: closed_count[0] += 1)

	# Esc while hidden must not emit closed.
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	ui._unhandled_input(esc)
	if problem == "" and (ui.visible or closed_count[0] != 0):
		problem = "Esc while hidden should do nothing."

	# Populate a released robot and an assembling robot, then open.
	if problem == "":
		problem = _make_released_robot()
	if problem == "":
		_set_skill("robotics", 10)
		GameState.build_robot("trellis")
		ui.open()
		var expected_funds: String = "You have %s CR, %s crystal ore and %s silk." % [
			SP811.integer(GameState.credits), SP811.integer(GameState.crystal_ore), GameState.spool_count_text()]
		if not ui.visible or ui._funds.text != expected_funds:
			problem = "Opening should show the panel and match funds: '%s'" % ui._funds.text
		elif not _has_text(ui, "Trellis TR-1: released"):
			problem = "Open panel should show released TR-1: %s" % [_row_texts(ui)]
		elif not _has_text(ui, "Trellis TR-2: being assembled, ready on the morning of day"):
			problem = "Open panel should show assembling TR-2: %s" % [_row_texts(ui)]

	# Ordinary key must leave the panel open.
	if problem == "":
		var key_h := InputEventKey.new()
		key_h.keycode = KEY_H
		key_h.pressed = true
		ui._unhandled_input(key_h)
		if not ui.visible or closed_count[0] != 0:
			problem = "An ordinary key must leave RobotsUI open."

	# Close button hides and emits closed once.
	if problem == "":
		await _press(ui._close_button)
		if ui.visible or closed_count[0] != 1:
			problem = "Close button should hide RobotsUI and emit closed once."

	# Reopen and close via Esc / ui_cancel.
	if problem == "":
		ui.open()
		ui._unhandled_input(esc)
		if ui.visible or closed_count[0] != 2:
			problem = "Esc should hide RobotsUI and emit closed."

	_close_ui(ui)

	# cards_only mode (Loom): full width, no funds/order rows, only released robots.
	if problem == "":
		var loom: RobotsUI = _open_ui(true)
		var center: CenterContainer = loom.get_child(0) as CenterContainer
		if not is_equal_approx(center.anchor_right, 1.0):
			problem = "cards_only mode should span full width."
		elif loom._funds != null:
			problem = "cards_only mode should not create a funds label."
		elif _find_button(loom._rows, "BUILD ") != null or _has_text(loom, "TR-2"):
			problem = "cards_only mode should hide order buttons and assembling robots."
		elif not _has_text(loom, "Trellis TR-1"):
			problem = "cards_only mode should show released TR-1."
		_close_ui(loom)

	if problem == "":
		GameState.robots.clear()
		GameState._sync_robot_sensors(GameState.robots)
		var empty_loom: RobotsUI = _open_ui(true)
		if not _has_text(empty_loom, "You have no released robots yet."):
			problem = "Empty cards_only mode should say 'You have no released robots yet.'"
		_close_ui(empty_loom)

	_put_back(held)
	return problem


func test_order_robot_two_press_happy_path_and_refusals() -> String:
	var held: Dictionary = _globals()
	var problem: String = ""
	var ui: RobotsUI = _open_ui()

	# Happy path: two presses required to build.
	var build_btn: Button = _find_button(ui._rows, "BUILD Trellis")
	if build_btn == null:
		problem = "Missing BUILD Trellis button."
	else:
		var credits_before: int = GameState.credits
		var ore_before: int = GameState.crystal_ore
		var spools_before: int = GameState.optical_silk_spools
		await _press(build_btn)
		var armed_btn: Button = _find_button(ui._rows, "PRESS AGAIN TO BUILD: Trellis")
		if armed_btn == null or not GameState.robots.is_empty():
			problem = "First press should arm the build button without ordering."
		else:
			await _press(armed_btn)
			if not GameState.robots.has("TR-1") or GameState.robots["TR-1"]["state"] != "assembling":
				problem = "Second press should order TR-1 in assembling state."
			elif GameState.credits >= credits_before or GameState.crystal_ore >= ore_before or GameState.optical_silk_spools >= spools_before:
				problem = "Ordering should deduct credits, ore, and a silk spool."
			elif ui._result.text != "Ordered.":
				problem = "Expected 'Ordered.' result, got '%s'." % ui._result.text

	# Refusal 1: cannot order while another robot is assembling.
	if problem == "":
		problem = await _build_refusal(ui, "still being assembled")

	# Finish TR-1 assembly so we can test resource, standard, gate, and skill guards.
	if problem == "":
		GameClock.elapsed_days = 7.0
		GameState._finish_robot_builds(8)

	# Refusal 2: Robotics level too low for a second robot.
	if problem == "":
		problem = await _build_refusal(ui, "Robotics")

	# Grant Robotics 10, test lab gate closed.
	if problem == "":
		_set_skill("robotics", 10)
		GameState.lab_gates_kept.clear()
		GameState.lab_xp = 0
		problem = await _build_refusal(ui, "lab level")
		GameState.lab_gates_kept = GameState.all_lab_gate_ids()

	# Refusal 3: missing required standard, at OIRM, overdue.
	if problem == "":
		GameState.owned_standards.erase(STANDARD)
		problem = await _build_refusal(ui, "Needs the")
		_own(STANDARD)
	if problem == "":
		GameState.at_oirm[STANDARD] = 9
		problem = await _build_refusal(ui, "OIRM")
		GameState.at_oirm.erase(STANDARD)
	if problem == "":
		GameState.get_sensor(STANDARD).cal_due_day = 0
		problem = await _build_refusal(ui, "overdue")
		GameState.get_sensor(STANDARD).cal_due_day = 1000

	# Refusal 4: insufficient credits, ore, spools.
	if problem == "":
		GameState.credits = 0
		problem = await _build_refusal(ui, "Costs")
		GameState.credits = 100000
	if problem == "":
		GameState.crystal_ore = 0
		problem = await _build_refusal(ui, "Costs")
		GameState.crystal_ore = 100
	if problem == "":
		GameState.optical_silk_spools = 0
		problem = await _build_refusal(ui, "Costs")

	_close_ui(ui)
	_put_back(held)
	return problem


func test_commissioning_and_release_happy_path_and_refusals() -> String:
	var held: Dictionary = _globals()
	var problem: String = ""
	_make_commissioning_robot()
	var ui: RobotsUI = _open_ui()

	if not _has_text(ui, "Trellis TR-1: commissioning") or not _has_text(ui, ": not calibrated"):
		problem = "Commissioning robot should list uncalibrated sensors: %s" % [_row_texts(ui)]

	# Refusal: uncalibrated sensors block release.
	if problem == "":
		var rel: Button = _find_button(ui._rows, "RELEASE Trellis TR-1")
		if rel == null:
			problem = "Missing RELEASE button."
		else:
			await _press(rel)
			if not "Not ready:" in ui._result.text or GameState.robots["TR-1"]["state"] != "commissioning":
				problem = "Release must be refused while sensors are uncalibrated: '%s'" % ui._result.text

	# Calibrate all sensors; calibration_recorded should refresh the panel to 'ready'.
	if problem == "":
		problem = _calibrate_all_sensors()
		await _frame()
		if problem == "" and not _has_text(ui, ": ready"):
			problem = "Calibrating sensors should refresh commissioning rows to ready: %s" % [_row_texts(ui)]

	# Refusal: suspect sensor blocks release.
	if problem == "":
		GameState.suspect_units[SENSORS[0]] = 6
		ui.open()
		await _press(_find_button(ui._rows, "RELEASE Trellis TR-1"))
		if not "suspect" in ui._result.text or GameState.robots["TR-1"]["state"] != "commissioning":
			problem = "Suspect sensor must block release: '%s'" % ui._result.text
		GameState.suspect_units.clear()

	# Happy path: release succeeds and updates GameState + Robotics XP.
	if problem == "":
		ui.open()
		var xp_before: int = GameState.skill_xp("robotics")
		await _press(_find_button(ui._rows, "RELEASE Trellis TR-1"))
		if GameState.robots["TR-1"]["state"] != "released":
			problem = "Release click should set TR-1 state to released."
		elif GameState.skill_xp("robotics") <= xp_before:
			problem = "Releasing TR-1 should award Robotics XP."
		elif ui._result.text != "Released.":
			problem = "Expected 'Released.' result, got '%s'." % ui._result.text

	_close_ui(ui)
	_put_back(held)
	return problem


func test_interlock_override_and_arm_happy_path_and_refusals() -> String:
	var held: Dictionary = _globals()
	var problem: String = _make_released_robot()
	var ui: RobotsUI = _open_ui()

	if problem == "" and _find_button(ui._rows, "OVERRIDE INTERLOCK") != null:
		problem = "In-tolerance released robot should not show OVERRIDE INTERLOCK."

	# Trip a sensor out of tolerance.
	if problem == "":
		var bad: DriftingSensor = GameState.get_sensor(SENSORS[1])
		bad.error = bad.mpe * 1.5
		ui.open()
		if not _has_text(ui, "out of tolerance, so it has stopped work."):
			problem = "Tripped sensor should show that it has stopped: %s" % [_row_texts(ui)]

	# Refusal: no relay LOS prevents overriding (after 2nd press).
	if problem == "":
		GameState.rover_uplinks = { "rover_1": false }
		await _press(_find_button(ui._rows, "OVERRIDE INTERLOCK"))
		var armed: Button = _find_button(ui._rows, "PRESS AGAIN TO OVERRIDE INTERLOCK")
		if armed == null:
			problem = "First press should arm OVERRIDE INTERLOCK."
		else:
			await _press(armed)
			if not "No line of sight" in ui._result.text or GameState.is_interlock_overridden("TR-1"):
				problem = "No LOS should refuse interlock override: '%s'" % ui._result.text
		GameState.rover_uplinks = {}

	# Happy path: two presses override interlock.
	if problem == "":
		await _press(_find_button(ui._rows, "OVERRIDE INTERLOCK"))
		await _press(_find_button(ui._rows, "PRESS AGAIN TO OVERRIDE INTERLOCK"))
		if not GameState.is_interlock_overridden("TR-1") or not bool(GameState.robots["TR-1"].get("override_logged", false)):
			problem = "Second press should override interlock and log it."
		elif ui._result.text != "Interlock overridden.":
			problem = "Expected 'Interlock overridden.', got '%s'." % ui._result.text
		elif not _has_text(ui, "INTERLOCK OVERRIDDEN"):
			problem = "Panel should show INTERLOCK OVERRIDDEN status."

	# Refusal: no LOS prevents arming interlock.
	if problem == "":
		GameState.rover_uplinks = { "rover_1": false }
		await _press(_find_button(ui._rows, "ARM INTERLOCK"))
		if not "No line of sight" in ui._result.text or not GameState.is_interlock_overridden("TR-1"):
			problem = "No LOS should refuse arming interlock: '%s'" % ui._result.text
		GameState.rover_uplinks = {}

	# Happy path: single press arms interlock.
	if problem == "":
		await _press(_find_button(ui._rows, "ARM INTERLOCK"))
		if GameState.is_interlock_overridden("TR-1") or ui._result.text != "Interlock armed.":
			problem = "ARM INTERLOCK should clear override and say 'Interlock armed.'"

	_close_ui(ui)
	_put_back(held)
	return problem


func test_job_cards_add_remove_and_gates() -> String:
	var held: Dictionary = _globals()
	var problem: String = _make_released_robot()
	# Releasing a robot earns Robotics XP, so pin Robotics to level 1 for the gate labels.
	_set_skill("robotics", 1)
	var ui: RobotsUI = _open_ui()

	# Gate labels when Robotics is 1 (collect_spool and calibrate gated).
	if problem == "":
		if not _has_text(ui, "COLLECT SPOOL cards need Robotics level 2."):
			problem = "Expected COLLECT SPOOL skill gate label: %s" % [_row_texts(ui)]
		elif not _has_text(ui, "CALIBRATE cards need Robotics level 15"):
			problem = "Expected CALIBRATE skill gate label: %s" % [_row_texts(ui)]
		elif _find_button(ui._rows, "ADD CARD: COLLECT SPOOL") != null or _find_button(ui._rows, "ADD CARD: CALIBRATE") != null:
			problem = "Skill-gated COLLECT SPOOL / CALIBRATE ADD CARD buttons must be hidden at Robotics 1."

	# Refusal: no LOS prevents adding a card.
	if problem == "":
		GameState.rover_uplinks = { "rover_1": false }
		await _press(_find_button(ui._rows, "ADD CARD: WATER all plots at 06:00"))
		if not "No line of sight" in ui._result.text or not GameState.robot_cards("TR-1").is_empty():
			problem = "No LOS should refuse adding WATER card: '%s'" % ui._result.text
		GameState.rover_uplinks = {}

	# Happy path: add WATER clock card, hitting 1-slot cap, then remove it.
	if problem == "":
		await _press(_find_button(ui._rows, "ADD CARD: WATER all plots at 06:00"))
		var cards: Array = GameState.robot_cards("TR-1")
		if cards.size() != 1 or cards[0]["job"] != GameState.JOB_WATER or cards[0]["trigger"] != "clock":
			problem = "WATER clock card should be added to GameState."
		elif ui._result.text != "Card added.":
			problem = "Expected 'Card added.', got '%s'." % ui._result.text
		elif _find_button(ui._rows, "ADD CARD:") != null:
			problem = "Full job slots should hide ADD CARD buttons."

	# Refusal: no LOS prevents removing a card.
	if problem == "":
		GameState.rover_uplinks = { "rover_1": false }
		await _press(_find_button(ui._rows, "REMOVE CARD 1:"))
		if not "No line of sight" in ui._result.text or GameState.robot_cards("TR-1").size() != 1:
			problem = "No LOS should refuse removing card: '%s'" % ui._result.text
		GameState.rover_uplinks = {}

	# Happy path: remove card.
	if problem == "":
		await _press(_find_button(ui._rows, "REMOVE CARD 1:"))
		if not GameState.robot_cards("TR-1").is_empty() or ui._result.text != "Card removed.":
			problem = "REMOVE CARD should remove card from GameState."

	# Missing reference_gauge hides WATER buttons and shows gate text.
	if problem == "":
		GameState.owned_standards.erase("reference_gauge")
		ui.open()
		if _find_button(ui._rows, "ADD CARD: WATER") != null or not _has_text(ui, "The WATER card needs a"):
			problem = "Missing reference_gauge should gate WATER cards."
		_own("reference_gauge")

	# Raise Robotics to 15 and Calibration to 10 (2 slots); test COLLECT SPOOL and CALIBRATE cards.
	if problem == "":
		_set_skill("robotics", 15)
		_set_skill("calibration", 10)
		ui.open()
		var spool_btn: Button = _find_button(ui._rows, "ADD CARD: COLLECT SPOOL")
		if spool_btn == null:
			problem = "Expected ADD CARD: COLLECT SPOOL button at Robotics 15."
		else:
			await _press(spool_btn)
			if GameState.robot_cards("TR-1").size() != 1 or GameState.robot_cards("TR-1")[0]["job"] != GameState.JOB_COLLECT:
				problem = "COLLECT SPOOL card should be added to GameState."
			elif _find_button(ui._rows, "ADD CARD: COLLECT SPOOL") != null:
				problem = "Duplicate COLLECT SPOOL button should be hidden."

	if problem == "":
		var cal_btn: Button = _find_button(ui._rows, "ADD CARD: CALIBRATE ")
		if cal_btn == null:
			problem = "Expected an ADD CARD: CALIBRATE button."
		else:
			await _press(cal_btn)
			if GameState.robot_cards("TR-1").size() != 2 or GameState.robot_cards("TR-1")[1]["job"] != GameState.JOB_CALIBRATE:
				problem = "CALIBRATE card should be added to GameState."

	# Clean up cards and verify gap text for robot's own sensors.
	if problem == "":
		GameState.robots["TR-1"]["cards"] = []
		ui.open()
		if not _has_text(ui, "A robot never calibrates itself."):
			problem = "Expected calibrate gap explanation for robot's own sensors."

	_close_ui(ui)
	_put_back(held)
	return problem


func test_cosmetics_paint_and_nameplate_happy_path_and_gate() -> String:
	var held: Dictionary = _globals()
	var problem: String = _make_released_robot()
	GameState.lab_gates_kept.clear()
	GameState.lab_xp = GameState.xp_for_level(84)
	var ui: RobotsUI = _open_ui()

	if problem == "" and (_find_button(ui._rows, "PAINT ") != null or _find_button(ui._rows, "SET NAMEPLATE") != null):
		problem = "Cosmetic controls must stay hidden below lab level 85."

	if problem == "":
		GameState.lab_xp = GameState.xp_for_level(85)
		ui.open()
		var paint_btn: Button = _find_button(ui._rows, "PAINT ")
		if paint_btn == null:
			problem = "Expected PAINT button at lab level 85."
		else:
			var before_paint: String = GameState.robot_paint("TR-1")
			await _press(paint_btn)
			if GameState.robot_paint("TR-1") != Cosmetics.next_robot_paint(before_paint) or ui._result.text != "Paint updated.":
				problem = "PAINT click should cycle robot paint in GameState."

	# Nameplate via LineEdit + SET NAMEPLATE (including sanitization & 12-char cap).
	if problem == "":
		var field: LineEdit = ui._rows.find_children("*", "LineEdit", true, false)[0] as LineEdit
		field.text = "  [Sparky\u200B1234567  "
		await _press(_find_button(ui._rows, "SET NAMEPLATE"))
		# LineEdit.max_length (12) trims the raw text before sanitizing: the blanks, "[" and the
		# zero-width mark count toward 12, so only "Sparky12" is left once they are stripped.
		if Cosmetics.clean_nameplate("  [Sparky\u200B1234567890  ") != "Sparky123456":
			problem = "clean_nameplate should strip marks and cap at 12 characters."
		elif GameState.robot_display_name("TR-1") != "Sparky12" or ui._result.text != "Nameplate updated.":
			problem = "SET NAMEPLATE should sanitize, cap, and save nameplate: '%s'" % GameState.robot_display_name("TR-1")

	# Nameplate via TYPE -> PadKeyboard -> DONE -> SET NAMEPLATE.
	if problem == "":
		await _press(_find_button(ui._rows, "TYPE"))
		if not ui._keyboard.visible:
			problem = "TYPE button should open PadKeyboard."
		else:
			var back_btn: Button = ui._keyboard.find_child("Key_4_1", true, false) as Button
			var done_btn: Button = ui._keyboard.find_child("Key_4_2", true, false) as Button
			await _press(back_btn)
			await _press(done_btn)
			await _press(_find_button(ui._rows, "SET NAMEPLATE"))
			if GameState.robot_display_name("TR-1") != "Sparky1":
				problem = "PadKeyboard edit + SET NAMEPLATE should update display name: '%s'" % GameState.robot_display_name("TR-1")

	_close_ui(ui)
	_put_back(held)
	return problem


func test_guest_buttons_send_only_the_field_edited_and_the_card_shown() -> String:
	var held: Dictionary = _globals()
	var problem: String = _make_released_robot()
	_set_skill("robotics", 15)
	_set_skill("calibration", 10)
	if problem == "":
		problem = GameState.add_robot_card("TR-1", "clock")
	if problem == "":
		problem = GameState.add_robot_calibrate_card("TR-1", "rover_tire_pressure")
	if problem == "":
		var kind: String = GameState.robot_card_kind(GameState.robot_cards("TR-1")[1])
		var paint: String = Cosmetics.next_robot_paint(GameState.robot_paint("TR-1"))
		var sent: Array = []
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, args: Array) -> String:
			sent.append([action, args.duplicate()])
			return ""
		var ui: RobotsUI = _open_ui()
		await _press(_find_button(ui._rows, "PAINT "))
		(ui._find_row("TR-1 name") as LineEdit).text = "Sparky"
		await _press(_find_button(ui._rows, "SET NAMEPLATE"))
		await _press(_find_button(ui._rows, "CARD 2, CHANGE TO: " + JigProposal.line("signing/ask")))
		await _press(_find_button(ui._rows, "REMOVE CARD 2:"))
		if sent != [
			[&"set_robot_cosmetic", ["TR-1", paint, GameState.KEEP_ROBOT_FIELD]],
			[&"set_robot_cosmetic", ["TR-1", GameState.KEEP_ROBOT_FIELD, "Sparky"]],
			[&"set_robot_card_signing", ["TR-1", 1, "ask", kind]],
			[&"remove_robot_card", ["TR-1", 1, kind]],
		]:
			problem = "Robot buttons sent the wrong edits or card: %s" % [sent]
		_close_ui(ui)
	_put_back(held)
	return problem


func test_coop_guest_behavior_and_player_facing_text() -> String:
	var held: Dictionary = _globals()
	var problem: String = _make_released_robot()
	var ui: RobotsUI = _open_ui()

	# Disconnected guest gets refusal and does not mutate GameState.
	FarmCommands.guest = true
	FarmCommands.remote = Callable()
	if problem == "":
		ui._result.text = ""
		await _press(_find_button(ui._rows, "ADD CARD: WATER all plots at 06:00"))
	if problem == "" and (ui._result.text != "Not connected to the host." or not GameState.robot_cards("TR-1").is_empty()):
		problem = "Disconnected guest should see 'Not connected to the host.': '%s'" % ui._result.text

	# Connected guest: host executes for guest ("player_2").
	if problem == "":
		var host_gs: GameStateScript = GameStateScript.new()
		host_gs.build_registry()
		host_gs.lab_gates_kept = host_gs.all_lab_gate_ids()
		host_gs.credits = 100000
		host_gs.crystal_ore = 100
		host_gs.optical_silk_spools = 3
		host_gs._spool_species.assign([&"a", &"b", &"c"])
		host_gs.tier1_unlocked = true
		for sid: String in [STANDARD, "rotary_table", "reference_gauge", "field_meter_dc"]:
			host_gs.owned_standards[sid] = 0
			host_gs.get_sensor(sid).cal_due_day = 1000
			host_gs.certificates[sid] = { "id": "TEST-" + sid, "standard_id": sid }
		host_gs.build_robot("trellis")
		# The local robot helper already moved the clock to day 7, so this order is due after day 8.
		# Finish it by looking ahead; the host allows only one build at a time.
		host_gs._finish_robot_builds(GameClock.get_day_index() + 30)
		(host_gs.player_skill_xp.get_or_add("player_1", {}) as Dictionary)["robotics"] = host_gs.xp_for_level(10)

		var host_cmd: Node = CommandsScript.new()
		host_cmd.state = host_gs
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			return host_cmd.execute("player_2", action, args)

		# The local pre-check passes (player_2 is Robotics 10 here), so the press is sent to the host,
		# where player_2 is still Robotics 1 (only player_1 has 10 there): the host must refuse.
		GameState.local_player_id = "player_2"
		_set_skill("robotics", 10, "player_2")
		ui.open()
		var host_credits: int = host_gs.credits
		await _press(_find_button(ui._rows, "BUILD Trellis"))
		var armed_btn: Button = _find_button(ui._rows, "PRESS AGAIN TO BUILD: Trellis")
		if armed_btn == null:
			problem = "Local guest pre-check should pass and arm BUILD: '%s'" % ui._result.text
		else:
			await _press(armed_btn)
			if not "Robotics level 10" in ui._result.text or host_gs.robots.size() != 1 or host_gs.credits != host_credits:
				problem = "Host should refuse guest at Robotics 1 (not the host player's skill): '%s'" % ui._result.text

		# Guest with Robotics 10 orders 2nd robot on host.
		if problem == "":
			(host_gs.player_skill_xp.get_or_add("player_2", {}) as Dictionary)["robotics"] = host_gs.xp_for_level(10)
			ui.open()
			await _press(_find_button(ui._rows, "BUILD Trellis"))
			await _press(_find_button(ui._rows, "PRESS AGAIN TO BUILD: Trellis"))
			if host_gs.robots.size() != 2 or ui._result.text != "Ordered.":
				problem = "Guest with Robotics 10 should order 2nd robot on host: '%s'" % ui._result.text

		host_cmd.free()
		host_gs.free()

	# Player-facing text must not leak raw internal sensor IDs or key prompts, with sensor rows
	# really shown: TR-2 is commissioning (all four sensors listed) and a TR-1 sensor is out of tolerance.
	FarmCommands.guest = false
	FarmCommands.remote = Callable()
	if problem == "":
		GameState.build_robot("trellis")
		GameState._finish_robot_builds(GameClock.get_day_index() + 30)
		var bad: DriftingSensor = GameState.get_sensor(SENSORS[1])
		bad.error = bad.mpe * 1.5
		ui.open()
		var texts: Array[String] = _all_texts(ui)
		if not _has_text(ui, "Trellis TR-2: commissioning") or not _has_text(ui, "out of tolerance"):
			problem = "Leak check needs commissioning sensor rows and a tripped sensor: %s" % [texts]
		else:
			var sensor_rows: int = 0
			for text: String in texts:
				if ": not calibrated" in text:
					sensor_rows += 1
			if sensor_rows < 4:
				problem = "Expected the four TR-2 sensor rows to be shown, got %d: %s" % [sensor_rows, texts]
			for text: String in texts:
				if problem != "":
					break
				for sid: String in SENSORS:
					if sid in text or sid.get_slice("@", 0) in text:
						problem = "Raw sensor id '%s' leaked in text: '%s'" % [sid, text]
						break
				if "press E" in text or "(E)" in text:
					problem = "Key prompt in text: '%s'" % text

	_close_ui(ui)
	_put_back(held)
	return problem
