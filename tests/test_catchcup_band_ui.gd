extends RefCounted

const METER_SIZE: Vector2 = Vector2(300, 40)
const SETTLE_WAIT: float = BandMeter.SETTLE_SECONDS + 0.15


func _find_button(node: Node, caption: String) -> Button:
	var button: Button = node as Button
	if button != null:
		if button.text == caption or (caption == "LEAVE" and button.text.begins_with(caption)):
			return button
	for child: Node in node.get_children():
		var found: Button = _find_button(child, caption)
		if found != null:
			return found
	return null


func _reading_matches(cup: CatchCupUI, expected: float) -> bool:
	return is_equal_approx(cup.reading_pct, expected) and cup._reading != null \
		and cup._reading.text.contains(" %d %%" % int(expected))


func test_catch_cup_open_and_reopen() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var cup: CatchCupUI = CatchCupUI.new()
	tree.root.add_child(cup)
	var problem: String = ""
	if cup.visible:
		problem = "The catch cup should start hidden."
	elif not cup.is_in_group(QuestsUI.MODAL_GROUP):
		problem = "The catch cup should join the modal group."
	else:
		cup.reading_pct = 12.0
		cup.open()
		var mist: Button = _find_button(cup, "MIST")
		if not cup.visible or not _reading_matches(cup, CatchCupUI.START_PCT):
			problem = "Opening should show the cup and display the starting reading."
		elif mist == null:
			problem = "The cup should have a MIST button."
		else:
			mist.pressed.emit()
			cup.hide()
			cup.open()
			if not cup.visible or not _reading_matches(cup, CatchCupUI.START_PCT):
				problem = "Reopening should restore and display the starting reading."
	cup.free()
	return problem


func test_catch_cup_adjusts_and_clamps_reading() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var cup: CatchCupUI = CatchCupUI.new()
	tree.root.add_child(cup)
	cup.open()
	var mist: Button = _find_button(cup, "MIST")
	var vent: Button = _find_button(cup, "VENT")
	var problem: String = ""
	if mist == null or vent == null:
		problem = "The cup should have MIST and VENT buttons."
	else:
		var misted: float = CatchCupUI.START_PCT + CatchCupUI.MIST_PCT
		mist.pressed.emit()
		if not _reading_matches(cup, misted):
			problem = "MIST should add MIST_PCT and update the reading label."
		vent.pressed.emit()
		if problem.is_empty() and not _reading_matches(cup, misted - CatchCupUI.VENT_PCT):
			problem = "VENT should subtract VENT_PCT and update the reading label."
		for press_index: int in range(ceili(100.0 / CatchCupUI.MIST_PCT) + 1):
			mist.pressed.emit()
		if problem.is_empty() and not _reading_matches(cup, 100.0):
			problem = "Repeated MIST presses should clamp the reading and label at 100%."
		for press_index: int in range(ceili(100.0 / CatchCupUI.VENT_PCT) + 1):
			vent.pressed.emit()
		if problem.is_empty() and not _reading_matches(cup, 0.0):
			problem = "Repeated VENT presses should clamp the reading and label at 0%."
	cup.free()
	return problem


func test_catch_cup_close_and_leave() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var cup: CatchCupUI = CatchCupUI.new()
	tree.root.add_child(cup)
	var readings: Array[float] = []
	cup.closed.connect(func(reading: float) -> void: readings.append(reading))
	var close_button: Button = _find_button(cup, "CLOSE THE CUP")
	var leave: Button = _find_button(cup, "LEAVE")
	var mist: Button = _find_button(cup, "MIST")
	var problem: String = ""
	if close_button == null or leave == null or mist == null:
		problem = "The cup should have CLOSE THE CUP, LEAVE, and MIST buttons."
	else:
		cup.open()
		mist.pressed.emit()
		var expected: float = cup.reading_pct
		close_button.pressed.emit()
		if cup.visible or readings != [expected]:
			problem = "CLOSE THE CUP should hide the cup and emit the current reading once."
		cup.open()
		leave.pressed.emit()
		if problem.is_empty() and (cup.visible or readings != [expected]):
			problem = "LEAVE should hide the cup without emitting closed."
	cup.free()
	return problem


func test_catch_cup_cancel() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var cup: CatchCupUI = CatchCupUI.new()
	tree.root.add_child(cup)
	var readings: Array[float] = []
	cup.closed.connect(func(reading: float) -> void: readings.append(reading))
	var cancel: InputEventAction = InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	cup.open()
	cup._unhandled_input(cancel)
	var problem: String = ""
	if cup.visible or not readings.is_empty():
		problem = "Cancel should hide the open cup without emitting closed."
	else:
		var before: float = cup.reading_pct
		cup._unhandled_input(cancel)
		if cup.visible or cup.reading_pct != before or not readings.is_empty():
			problem = "Cancel should leave the hidden cup unchanged."
	cup.free()
	return problem


func test_catch_cup_calibration_label() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var cup: CatchCupUI = CatchCupUI.new()
	tree.root.add_child(cup)
	var sensor: DriftingSensor = GameState.hygrometer
	var saved_due_day: int = sensor.cal_due_day
	var day: int = GameClock.get_day_index()
	sensor.cal_due_day = day
	cup.open()
	var problem: String = ""
	if cup._band == null or not cup._band.text.contains("cal due day %d" % day):
		problem = "Calibration should still show its due date on the last valid day."
	sensor.cal_due_day = day - 1
	cup.open()
	if problem.is_empty() and not cup._band.text.contains("CAL OVERDUE since day %d" % day):
		problem = "Past-due calibration should show the first overdue day."
	sensor.cal_due_day = saved_due_day
	cup.free()
	return problem


func test_band_meter_mpe_clamps() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var meter: BandMeter = BandMeter.new()
	tree.root.add_child(meter)
	var problem: String = ""
	meter.mpe = 0.0
	if meter.mpe != 0.0001:
		problem = "Zero MPE should clamp to 0.0001."
	meter.mpe = -2.0
	if problem.is_empty() and meter.mpe != 0.0001:
		problem = "Negative MPE should clamp to 0.0001."
	meter.free()
	return problem


func test_band_meter_maps_scale_positions() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var meter: BandMeter = BandMeter.new()
	meter.size = METER_SIZE
	meter.mpe = 2.0
	var span: float = meter.mpe * meter.span_mpe
	tree.root.add_child(meter)
	var problem: String = ""
	if not is_equal_approx(meter._x(0.0), meter.size.x / 2.0):
		problem = "Zero should map to the center of the meter."
	elif not is_equal_approx(meter._x(span), meter.size.x) or not is_zero_approx(meter._x(-span)):
		problem = "The positive and negative span should map to the right and left ends."
	elif not is_equal_approx(meter._x(2.0 * span), meter.size.x) or not is_zero_approx(meter._x(-2.0 * span)):
		problem = "Values beyond the span should clamp to the corresponding end."
	meter.free()
	return problem


func test_band_meter_jumps_outside_tree_or_when_hidden() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var meter: BandMeter = BandMeter.new()
	meter.size = METER_SIZE
	meter.value = 0.8
	var problem: String = ""
	if not is_equal_approx(meter._shown, meter.value):
		problem = "A detached meter should immediately show the new value."
	tree.root.add_child(meter)
	meter.visible = false
	meter.value = -0.9
	if problem.is_empty() and not is_equal_approx(meter._shown, meter.value):
		problem = "A hidden meter should immediately show the new value."
	meter.free()
	return problem


func test_band_meter_visible_value_settles() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var meter: BandMeter = BandMeter.new()
	meter.size = METER_SIZE
	tree.root.add_child(meter)
	meter.value = 0.8
	var problem: String = ""
	if not is_zero_approx(meter._shown):
		problem = "A visible meter should start settling from its previous reading."
	await tree.create_timer(SETTLE_WAIT).timeout
	if problem.is_empty() and not is_equal_approx(meter._shown, meter.value):
		problem = "The visible needle should reach the new reading after settling."
	meter.free()
	return problem


func test_band_meter_needle_returns_from_zero() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var meter: BandMeter = BandMeter.new()
	meter.size = METER_SIZE
	tree.root.add_child(meter)
	meter.show_needle = false
	meter.value = 0.9
	var problem: String = ""
	if not is_equal_approx(meter._shown, meter.value):
		problem = "With the needle off, the meter should update immediately."
	meter.show_needle = true
	if problem.is_empty() and not is_zero_approx(meter._shown):
		problem = "Turning the needle back on should start it at zero."
	await tree.create_timer(SETTLE_WAIT).timeout
	if problem.is_empty() and not is_equal_approx(meter._shown, meter.value):
		problem = "The returning needle should settle at the current reading."
	meter.free()
	return problem


func test_band_meter_replaces_in_flight_tween() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var meter: BandMeter = BandMeter.new()
	meter.size = METER_SIZE
	tree.root.add_child(meter)
	meter.value = 1.0
	var first_tween: Tween = meter._tween
	# Step the tween by hand so a slow frame cannot finish it before the check.
	if first_tween != null:
		first_tween.custom_step(BandMeter.SETTLE_SECONDS / 3.0)
	var problem: String = ""
	if first_tween == null or not first_tween.is_running() or meter._shown <= 0.0 or meter._shown >= 1.0:
		problem = "The first reading should be mid-settle before changing the target."
	meter.value = -0.75
	if problem.is_empty() and first_tween.is_valid():
		problem = "Changing the target should kill the in-flight tween."
	await tree.create_timer(SETTLE_WAIT).timeout
	if problem.is_empty() and not is_equal_approx(meter._shown, -0.75):
		problem = "The replacement tween should settle at the second reading."
	meter.free()
	return problem


func test_band_meter_draws_beyond_span() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var meter: BandMeter = BandMeter.new()
	meter.size = METER_SIZE
	meter.value = 2.0 * meter.mpe * meter.span_mpe
	var draws: Array[bool] = []
	meter.draw.connect(func() -> void: draws.append(true))
	tree.root.add_child(meter)
	meter.queue_redraw()
	await tree.process_frame
	await tree.process_frame
	var problem: String = ""
	if draws.is_empty():
		problem = "The meter should draw with a reading beyond its span."
	draws.clear()
	meter.value = -2.0 * meter.mpe * meter.span_mpe
	# The meter is in the tree, so the needle settles: finish that before drawing.
	if meter._tween != null:
		meter._tween.custom_step(BandMeter.SETTLE_SECONDS)
	if problem.is_empty() and not meter._shown < -meter.mpe * meter.span_mpe:
		problem = "The needle should settle below the span before the redraw."
	draws.clear()
	meter.queue_redraw()
	await tree.process_frame
	await tree.process_frame
	if problem.is_empty() and draws.is_empty():
		problem = "The meter should draw with a reading below its span."
	meter.free()
	return problem
