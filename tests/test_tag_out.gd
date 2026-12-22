extends "res://tests/coop_farm.gd"
## Tag Out (slice 410): who may tag what, what is saved and what a guest sees, how a tag
## comes off, what the audits make of it, and the panel. What each instrument stops is in
## test_tag_out_functions.gd.

const HYGRO: String = "hygrometer"
const STEERING: String = "rover_steering_encoder"


func _farm(body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var farm: GameStateScript = GameStateScript.new()
	farm._set_up_farm(410)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(0, 8.0)
	var out: Variant = body.call(farm)
	farm.free()
	GameClock.elapsed_days = elapsed
	return out if out is String else "The test stopped early."


func _all(farm: GameStateScript) -> Array[String]:
	return farm.unit_ids() + farm.standard_ids()


func test_a_tag_goes_on_and_off_and_the_exposure_drops_at_once() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.hygrometer.cal_due_day = -100
		var told: Array[int] = [0]
		var said: Array[String] = []
		farm.drift_exposure_changed.connect(func() -> void: told[0] += 1)
		farm.phone_message.connect(func(text: String) -> void: said.append(text))
		var before: float = DriftExposure.of(farm, 0, farm.tagged_out())["pct"]
		var line: String = farm.exposure_text()
		if farm.set_tag_out(HYGRO, true) != "" or not farm.is_tagged(HYGRO) or told[0] != 1:
			return "The tag did not go on, or was told %d times." % told[0]
		if DriftExposure.of(farm, 0, farm.tagged_out())["pct"] >= before or farm.exposure_text() == line:
			return "The exposure did not drop: %s" % farm.exposure_text()
		if said.size() != 1 or not said[0].contains(farm.instrument_name(HYGRO, true)) or not said[0].contains(TagOut.TAG) \
				or not said[0].contains(TagOut.STOPS[HYGRO]):
			return "The phone said %s." % [said]
		if farm.set_tag_out(HYGRO, true) == "":
			return "It was tagged twice."
		if farm.set_tag_out(HYGRO, false) != "" or farm.is_tagged(HYGRO) or told[0] != 2:
			return "The tag did not come off."
		if DriftExposure.of(farm, 0, farm.tagged_out())["pct"] != before:
			return "The exposure did not come back."
		return "" if farm.set_tag_out(HYGRO, false) != "" else "A tag came off twice.")


func test_what_cannot_be_tagged() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var standard: String = farm.standard_ids()[0]
		farm.at_oirm[standard] = 9
		var bad: Array[String] = ["", "no_such_thing", standard]
		for id: String in farm.all_unit_ids() + farm.all_standard_ids():
			if not id in farm.bench_unit_ids() + farm.standard_ids():
				bad.append(id)
		if bad.size() < 4:
			return "Nothing in the data is out of service on a new farm."
		for id: String in bad:
			if farm.set_tag_out(id, true) == "" or not farm.tagged_instruments.is_empty():
				return "'%s' was tagged." % id
		return "")


func test_every_instrument_says_what_stops_before_it_is_tagged() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		for id: String in farm.all_unit_ids():
			if not TagOut.STOPS.has(id.get_slice("@", 0)):
				return "%s does not say what stops." % id
		for model: String in ["robot_joint_encoder", "robot_grip_torque", "robot_tank_pressure", "robot_soil_probe"]:
			if not TagOut.STOPS.has(model):
				return "%s does not say what stops." % model
		for id: String in _all(farm):
			var text: String = TagOut.warning(farm, id)
			if not text.contains("calibrated") or not text.contains(TagOut.AUDIT_TEXT):
				return "%s: '%s'" % [id, text]
		return "" if TagOut.STOPS["soil_probe"].contains("CROPS STOP GROWING") else "No warning about crops.")


func test_a_traceable_calibration_lifts_the_tag_and_zeroing_does_not() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.set_tag_out(HYGRO, true)
		var record: Dictionary = farm.calibrate(HYGRO)
		if record.is_empty() or record.get("refused", false) or farm.is_tagged(HYGRO):
			return "Calibrating did not lift it: %s" % record
		farm.set_tag_out(STEERING, true)
		farm.calibrate(STEERING, "", false)
		if not farm.is_tagged(STEERING):
			return "An untraceable zero lifted the tag."
		return "")


func test_nothing_said_about_a_tag_depends_on_hidden_drift() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		for id: String in _all(farm):
			var sensor: DriftingSensor = farm.get_sensor(id)
			var kept: float = sensor.error
			var heard: Array = []
			for error: float in [0.0, sensor.mpe * 50.0]:
				sensor.error = error
				var said: Array = [TagOut.warning(farm, id), TagOut.sticker(farm, id, 0)]
				var hear: Callable = func(text: String) -> void: said.append(text)
				farm.phone_message.connect(hear)
				said.append(farm.set_tag_out(id, true))
				said.append(TagOut.tag_text(farm, id, 0))
				said.append(farm.is_molt_paused())
				said.append(TagOutUI.rows(farm, 0))
				farm.set_tag_out(id, false)
				farm.phone_message.disconnect(hear)
				heard.append(said)
			sensor.error = kept
			var climate: bool = id in [farm.HYGROMETER_ID, farm.THERMOMETER_ID]
			if climate and heard[0][5] != true and heard[1][5] != true:
				return "%s: molts carry on under a tag." % id
			if heard[0] != heard[1]:
				return "%s: %s against %s" % [id, heard[0], heard[1]]
		return "")


func test_save_load_an_old_save_and_bad_data() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.set_tag_out(HYGRO, true)
		farm.set_tag_out(farm.standard_ids()[0], true)
		var saved: Dictionary = farm.farm_to_dict()
		var other: GameStateScript = GameStateScript.new()
		other._set_up_farm(411)
		var problem: String = other.farm_from_dict(saved.duplicate(true))
		if problem == "" and other.tagged_instruments != farm.tagged_instruments:
			problem = "Loaded %s." % [other.tagged_instruments]
		var old: Dictionary = saved.duplicate(true)
		old.erase("tagged_instruments")
		if problem == "":
			problem = other.farm_from_dict(old)
		if problem == "" and not other.tagged_instruments.is_empty():
			problem = "An old save came with tags."
		for bad: Variant in [HYGRO, null, 3, [3], [null], ["no_such_thing"], [HYGRO, HYGRO], { HYGRO: true }]:
			var broken: Dictionary = saved.duplicate(true)
			broken["tagged_instruments"] = bad
			if problem == "" and farm.farm_dict_problem(broken) == "":
				problem = "%s loads." % [bad]
		other.free()
		return problem)


func test_a_guest_tags_through_the_host_and_sees_it() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var theirs: GameStateScript = guest.commands.state
		farm.hygrometer.cal_due_day = -100
		var told: Array[int] = [0]
		theirs.drift_exposure_changed.connect(func() -> void: told[0] += 1)
		for on: bool in [true, false]:
			told[0] = 0
			FarmCommands.guest = true
			var answer: Array = _request(guest, &"set_tag_out", [HYGRO, on])
			FarmCommands.guest = false
			if not _both(func() -> bool: return not answer.is_empty()) or answer != [""]:
				return "The host answered %s." % [answer]
			if farm.is_tagged(HYGRO) != on:
				return "The host's farm has the tag %s." % farm.is_tagged(HYGRO)
			_now += 1000000
			_host_sync.tick(_now)
			if not _both(func() -> bool: return theirs.is_tagged(HYGRO) == on and told[0] > 0):
				return "The guest was not shown the tag going %s." % ("on" if on else "off")
			if theirs.exposure_text() != farm.exposure_text():
				return "Guest '%s', host '%s'." % [theirs.exposure_text(), farm.exposure_text()]
		return "")


func test_bad_requests_are_refused() -> String:
	return _play(func(farm: GameStateScript, _guest_end: Node) -> String:
		var commands: Node = _host_end.commands
		for bad: Array in [[], [HYGRO], [HYGRO, 1], [3, true], [null, true], [HYGRO, true, "player_9"], ["nothing", true]]:
			var answer: Variant = commands.execute("player_2", &"set_tag_out", bad)
			if answer is String and answer == "" or not farm.tagged_instruments.is_empty():
				return "%s was taken: %s" % [bad, answer]
		return "")


func test_an_audit_does_not_judge_a_tagged_instrument_or_call_the_farm_clean() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var reports: Array[Dictionary] = []
		farm.audit_completed.connect(func(report: Dictionary) -> void: reports.append(report))
		# Everything long overdue: a fail for each, unless every one is tagged.
		for id: String in _all(farm):
			farm.get_sensor(id).cal_due_day = -100
		farm._run_audit(5)
		for id: String in _all(farm):
			farm.set_tag_out(id, true)
		var credits: int = farm.credits
		var credibility: int = farm.credibility
		farm._run_audit(6)
		if reports.size() != 2 or reports[0]["passed"] or not reports[1]["passed"]:
			return "Reports: %s" % [reports.map(func(r: Dictionary) -> bool: return r["passed"])]
		if reports[1]["tagged"].size() != _all(farm).size() or farm.credits != credits:
			return "Tagged %s, credits %d from %d." % [reports[1]["tagged"], farm.credits, credits]
		return "" if farm.credibility <= credibility else "A farm of tags earned clean-audit credibility.")


# --- The panel --------------------------------------------------------------------

func _action(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


func _panel(body: Callable) -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var kept: Dictionary = SaveGame.snapshot()
	var blocked: bool = RoverController.input_blocked
	RoverController.input_blocked = false
	GameState.tagged_instruments.clear()
	var view := TagOutUI.new()
	tree.root.add_child(view)
	var out: Variant = await body.call(view)
	view.free()
	var left: bool = RoverController.input_blocked
	RoverController.input_blocked = blocked
	var back: String = SaveGame.restore(kept)
	var problem: String = out if out is String else "The test stopped early."
	if problem == "" and left:
		problem = "The rover is still held after the panel is gone."
	return problem if problem != "" else back


func _row(view: TagOutUI, id: String) -> Button:
	for child: Node in view._rows.get_children():
		if str(child.get_meta(&"row", "")) == id:
			return child as Button
	return null


func test_the_panel_warns_first_and_tags_on_the_second_click() -> String:
	return await _panel(func(view: TagOutUI) -> String:
		view._unhandled_input(_action(&"open_tags"))
		if not view.visible or not RoverController.input_blocked:
			return "The key did not open it, or the rover still answers."
		if view._rows.get_child_count() != GameState.bench_unit_ids().size() + GameState.standard_ids().size():
			return "%d rows." % view._rows.get_child_count()
		_row(view, HYGRO).pressed.emit()
		if GameState.is_tagged(HYGRO) or not view._note.text.contains(TagOut.STOPS[HYGRO]):
			return "One click tagged it, or did not warn: '%s'" % view._note.text
		if not _row(view, HYGRO).text.contains("CONFIRM"):
			return "The row reads '%s'." % _row(view, HYGRO).text
		view._unhandled_input(_action(&"ui_cancel"))
		if not view.visible or _row(view, HYGRO).text.contains("CONFIRM"):
			return "Cancel did not take the question back."
		_row(view, HYGRO).pressed.emit()
		_row(view, HYGRO).pressed.emit()
		if not GameState.is_tagged(HYGRO) or not _row(view, HYGRO).text.contains(TagOut.TAG):
			return "The second click did not tag it."
		_row(view, HYGRO).pressed.emit()
		if GameState.is_tagged(HYGRO):
			return "One click did not take it off."
		view._unhandled_input(_action(&"ui_cancel"))
		return "" if not view.visible and not RoverController.input_blocked else "Cancel did not close it.")


func test_the_pad_reaches_every_row_and_focus_stays_on_it() -> String:
	return await _panel(func(view: TagOutUI) -> String:
		view.open()
		var row: Button = _row(view, HYGRO)
		row.grab_focus()
		row.pressed.emit()
		var focused: Control = view.get_viewport().gui_get_focus_owner()
		if focused != _row(view, HYGRO):
			return "The warning moved the focus to %s." % focused
		for child: Node in view._rows.get_children():
			if (child as Button).focus_mode != Control.FOCUS_ALL:
				return "%s cannot take focus." % child
		# The other player tags it before the second click: there is nothing left to confirm.
		GameState.set_tag_out(HYGRO, true)
		return "" if view._asked == "" and _row(view, HYGRO).text.contains("TAKE THE TAG OFF") else "Still asking.")


func test_the_red_tag_shows_only_while_tagged() -> String:
	return await _panel(func(view: TagOutUI) -> String:
		var holder := Node3D.new()
		view.add_child(holder)
		var tag: RedTag = RedTag.hang(holder, HYGRO, Vector3.ZERO)
		var seen: Array[bool] = [tag.visible]
		GameState.set_tag_out(HYGRO, true)
		seen.append(tag.visible)
		GameState.set_tag_out(HYGRO, false)
		seen.append(tag.visible)
		return "" if seen == ([false, true, false] as Array[bool]) else "Seen: %s" % [seen])


func test_the_phone_shows_no_number_for_a_tagged_gauge() -> String:
	return await _panel(func(view: TagOutUI) -> String:
		var hud: FieldPhoneHUD = (load("res://ui/field_phone_hud.tscn") as PackedScene).instantiate()
		view.add_child(hud)
		hud.set_drift(1.25, DriftingSensor.Band.OUT_OF_TOLERANCE)
		hud.set_fuel(12.0)
		var live: String = hud._drift_value.text
		var fuel: String = hud._fuel_label.text
		GameState.set_tag_out(STEERING, true)
		if hud._drift_value.text != TagOut.NO_READING:
			return "Tagged steering reads '%s'." % hud._drift_value.text
		hud.set_drift(2.5, DriftingSensor.Band.OUT_OF_TOLERANCE)
		if hud._drift_value.text != TagOut.NO_READING:
			return "A new drift showed through the tag."
		GameState.set_tag_out(STEERING, false)
		if hud._drift_value.text in [TagOut.NO_READING, live]:
			return "Off again it reads '%s'." % hud._drift_value.text
		GameState.set_tag_out(GameState.FUEL_GAUGE_ID, true)
		hud.set_fuel(12.0)
		return "" if hud._fuel_label.text != fuel and not hud._fuel_label.text.contains("12") else "Fuel reads '%s'." % hud._fuel_label.text)


func test_the_dome_shows_no_reading_and_no_band_for_a_tagged_hygrometer() -> String:
	return await _panel(func(view: TagOutUI) -> String:
		GameState.hygrometer.observed_error = 40.0
		var dome: Node = (load("res://scenes/dome_interior.tscn") as PackedScene).instantiate()
		view.add_child(dome)
		var value: Label = dome.get_node("%HygroLabel")
		var band: Label = dome.get_node("%HygroBandLabel")
		var led: StandardMaterial3D = (dome.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Terrarium)[0] as Terrarium)._led_mat
		await _two_frames()
		var live: String = value.text
		if live.contains(TagOut.NO_READING) or live == "":
			return "Before the tag it reads '%s'." % live
		GameState.set_tag_out(HYGRO, true)
		await _two_frames()
		if not value.text.ends_with(TagOut.NO_READING) or band.text != TagOut.TAG:
			return "Tagged it reads '%s', '%s'." % [value.text, band.text]
		if led.albedo_color != Color.DIM_GRAY:
			return "The terrarium light still shows a band: %s" % led.albedo_color
		GameState.set_tag_out(HYGRO, false)
		await _two_frames()
		return "" if value.text == live else "Off again it reads '%s', not '%s'." % [value.text, live])


func test_an_open_catch_cup_blanks_when_someone_tags_the_hygrometer() -> String:
	return await _panel(func(view: TagOutUI) -> String:
		var cup := CatchCupUI.new()
		view.add_child(cup)
		cup.open()
		var live: String = cup._reading.text
		GameState.set_tag_out(HYGRO, true)
		if not cup._reading.text.ends_with(TagOut.NO_READING) or cup._band.text != TagOut.TAG:
			return "Tagged, the open cup shows '%s', '%s'." % [cup._reading.text, cup._band.text]
		GameState.set_tag_out(HYGRO, false)
		return "" if cup._reading.text == live else "Off again it shows '%s'." % cup._reading.text)


func test_the_cab_light_shows_no_band_for_tagged_steering() -> String:
	return await _panel(func(view: TagOutUI) -> String:
		var light := CabReadout.new()
		view.add_child(light)
		GameState.steering.observed_error = GameState.steering.mpe * 3.0
		GameState.set_tag_out(STEERING, true)
		light._refresh()
		if light._mat.albedo_color != Color.DIM_GRAY:
			return "Tagged it shows %s." % light._mat.albedo_color
		GameState.set_tag_out(STEERING, false)
		light._refresh()
		return "" if light._mat.albedo_color != Color.DIM_GRAY else "It did not come back.")


## Out of tolerance the light blinks. With reduced effects it is red and never goes dark, and a
## change of the setting counts at once.
func test_the_cab_light_is_steady_with_reduced_effects() -> String:
	var held_path: String = GameSettings.path
	GameSettings.path = "user://test_cab_light_settings.cfg"
	var out: String = await _panel(func(view: TagOutUI) -> String:
		var light := CabReadout.new()
		view.add_child(light)
		light.set_process(false)
		GameState.set_tag_out(STEERING, false)
		GameState.steering.error = GameState.steering.mpe * 2.0
		for calm: bool in [false, true, false]:
			GameSettings.set_reduced_effects(calm)
			var dark: int = 0
			for step: int in 20:
				light._process(1.0 / CabReadout.BLINK_HZ / 10.0)
				if light._mat.emission == Color.BLACK:
					dark += 1
				elif light._mat.emission != DriftingSensor.band_color(DriftingSensor.Band.OUT_OF_TOLERANCE):
					return "It should be red, shows %s." % light._mat.emission
			if (dark == 0) != calm:
				return "Reduced effects %s: dark in %d of 20 looks." % [calm, dark]
		return "")
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = held_path
	return out


func test_the_pump_and_the_tool_roll_say_an_instrument_is_tagged() -> String:
	return await _panel(func(_view: TagOutUI) -> String:
		GameState.set_tag_out(GameState.PUMP_METER_ID, true)
		var lines: PackedStringArray = FarmPumpUI.reading_lines(GameState, 123.4)
		if lines[0].contains("123") or not lines[0].contains(TagOut.TAG):
			return "The pump panel reads '%s'." % lines[0]
		var states: Dictionary = FarmPumpUI.button_states(GameState, GameState.local_player_id)
		for key: StringName in [&"tractor_fill", &"tractor_5"]:
			if states.has(key) and states[key]["reason"] == "":
				return "%s can still be pressed." % key
		GameState.set_tag_out(GameState.SOIL_PROBE_ID, true)
		for slot: Dictionary in ToolRollUI.slots(ToolRollUI.TAB_TOOLS):
			if str(slot).contains("soil_probe"):
				return "" if str(slot).contains(TagOut.TAG) else "The tool roll says %s." % slot
		return "The probe is not in the tool roll.")


func test_a_pass_with_a_tag_on_hangs_no_certificate() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		farm.audit_log.assign([{ "day": 1, "passed": true, "tagged": [HYGRO] }, { "day": 2, "passed": true, "tagged": [] }, { "day": 3, "passed": true }])
		var days: Array = CertificateWall.earned_from(farm).map(func(c: Dictionary) -> int: return c["day"])
		return "" if days == [2, 3] else "Certificates for days %s." % [days])


## `process_frame` fires before the nodes draw, so one frame is not enough.
func _two_frames() -> void:
	for i: int in 2:
		await (Engine.get_main_loop() as SceneTree).process_frame
