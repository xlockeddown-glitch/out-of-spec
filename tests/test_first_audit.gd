extends RefCounted
## Slice 1071: a new player's first audit is fair. The dome says which tool is out of date and that a
## farm starts that way, MASA says what "traceable" means while there is still time to do it, and the
## first failed audit costs nothing.

const State := preload("res://tests/test_planboard_kestrel_ui.gd")
const Dome := preload("res://scenes/dome_interior.tscn")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const AUDIT_EVE: String = "masa_audit_eve"
const HOST: String = "player_1"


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


func _to_day(farm: GameStateScript, day: int) -> void:
	while GameClock.get_day_index() < day:
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0
		farm._on_day_started(GameClock.get_day_index())


func _calibrate(farm: GameStateScript, id: String) -> String:
	var record: Dictionary = farm.calibrate(id, HOST)
	return "" if record.get("traceable", false) else "Setup: the %s has no traceable calibration: %s" % [id, record]


func test_masa_explains_the_first_audit_two_days_before() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var audit: int = farm.next_audit_day(1)
		_to_day(farm, audit - 2)
		if not farm.quest_state.has(AUDIT_EVE):
			return "Two days before the audit nobody has asked for anything."
		var said: String = "\n".join(farm.phone_log)
		for words: String in ["first audit is on day %d." % audit, "Traceable means the reference you used was in date."]:
			if not words in said:
				return "'%s' is missing from:\n%s" % [words, said]
		return "")


func test_tools_calibrated_before_masa_asks_count() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_to_day(farm, 2)
		for id: String in [farm.HYGROMETER_ID, farm.SOIL_PROBE_ID]:
			var problem: String = _calibrate(farm, id)
			if problem != "":
				return problem
		farm.update_quests([], false)
		_to_day(farm, 3)
		if not QuestEngine.is_done(farm, AUDIT_EVE):
			return "MASA asks again for what was done the day before."
		var said: String = "\n".join(farm.phone_log)
		return "" if "You have already calibrated two tools" in said and not "please have two" in said else "MASA's words do not fit:\n%s" % said)


## The player did both tools MASA asked for, and drove the steering out of tolerance on the way.
func test_the_first_failed_audit_costs_nothing() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var audit: int = farm.next_audit_day(1)
		_to_day(farm, 2)
		for id: String in [farm.HYGROMETER_ID, farm.SOIL_PROBE_ID]:
			var problem: String = _calibrate(farm, id)
			if problem != "":
				return problem
		_to_day(farm, audit - 1)
		var steering: DriftingSensor = farm.get_sensor(farm.STEERING_ID)
		steering.error = steering.mpe * 1.5
		var credits: int = farm.credits
		var trust: int = farm.credibility
		GameClock.elapsed_days = float(audit - 1)
		farm._run_audit(audit)
		var report: Dictionary = farm.audit_log[-1]
		if not report.get("warning", false):
			return "Setup: this audit should fail and be a warning: %s" % report
		for line: Dictionary in report["lines"]:
			if line["violation"] and line["instrument_id"] != farm.STEERING_ID:
				return "The %s failed too, and nobody told the player about it." % line["instrument_id"]
		if farm.credits != credits or farm.credibility != trust:
			return "It cost %d CR and %d trust." % [credits - farm.credits, trust - farm.credibility]
		return "" if not "Trust -" in "\n".join(farm.phone_log) else "The phone still says that trust was lost.")


func test_the_dome_names_the_tool_that_arrived_out_of_date() -> String:
	return await State.new()._with_state(func() -> String:
		var tool: DriftingSensor = GameState.hygrometer
		var was: Array = [tool.cal_due_day, tool.error, tool.observed_error, GameState.cal_log.duplicate()]
		GameState.cal_log.clear()
		tool.cal_due_day = 0
		tool.observed_error = tool.mpe * 1.5
		var room: Node = Dome.instantiate()
		(Engine.get_main_loop() as SceneTree).root.add_child(room)
		await room.get_tree().process_frame
		await room.get_tree().process_frame
		room.walk.hint_left = 0.0
		var value: Label = room.get_node("%HygroLabel")
		var band: Label = room.get_node("%HygroBandLabel")
		var card: Control = room.get_node("UI/StatusPanel")
		var new_farm: Array = [value.text, band.text, room._plain_hint(), card.size.x]
		tool.cal_due_day = 12
		GameClock.elapsed_days = 199.0
		room._refresh_status()
		await room.get_tree().process_frame
		var late: Array = [value.text, band.text, room._plain_hint(), card.size.x]
		room.free()
		tool.cal_due_day = was[0]
		tool.error = was[1]
		tool.observed_error = was[2]
		GameState.cal_log.assign(was[3])
		if not "hygrometer" in new_farm[0] or new_farm[1] != "The hygrometer arrived with its calibration out of date, which is normal.":
			return "A new farm's dome says '%s', '%s'." % [new_farm[0], new_farm[1]]
		if not str(new_farm[2]).begins_with("Calibrate the hygrometer at the calibration bench"):
			return "It does not say what to do: " + new_farm[2]
		if not "hygrometer" in late[0] or not "OVERDUE since day 13" in late[1] or "normal" in late[1] or "Calibrate the hygrometer" in late[2]:
			return "Overdue later on it says '%s', '%s', '%s'." % [late[0], late[1], late[2]]
		return "" if new_farm[3] <= 560.0 and late[3] <= 560.0 else "The words make the card wider: %s and %s." % [new_farm[3], late[3]])
