extends RefCounted
## Follow the advice on a farm whose papers all lapsed, including both field visits.

const Recal: GDScript = preload("res://tests/test_long_recal.gd")
const Days: GDScript = preload("res://tests/test_form_t4.gd")
const PanelTests: GDScript = preload("res://tests/test_long_recal_ui.gd")
const PhoneTests: GDScript = preload("res://tests/test_small_phone.gd")
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const GAUGE: String = GameState.FUEL_GAUGE_ID
const METER: String = GameState.PUMP_METER_ID


func _check(farm: Node, place: String, brief: String, words: String, id: String = "") -> String:
	var step: Dictionary = RecoveryChain.next_step(farm)
	if step.place != place or step.short != brief or not words in step.text or step.instrument != id:
		return "Expected %s at '%s' for %s, got %s." % [brief, place, id, step]
	if step.step < 1 or step.step > step.of or step.short == step.text:
		return "Bad count or no short form: %s." % step
	return ""


func test_from_offer_to_stamp() -> String:
	return Recal.new()._with_farm(func(farm: Node) -> String:
		Recal.let_slide(farm)
		var why: String = _check(farm, "cal_lab", "Start at the lab", "Take on")
		if why != "" or not farm.recal_start([]).ok:
			return why if why != "" else "Could not start."
		var first: String = RecoveryChain.to_send(farm)[0]
		why = _check(farm, "cal_lab", "Send standards up", "lab bench", first)
		if why != "" or not farm.recal_send().ok:
			return why if why != "" else "Could not send."
		why = _check(farm, "", "Back on day 42", "other things", first)
		if why != "" or RecoveryChain.work(farm)[Recal.HYGRO] != "wait":
			return why if why != "" else "The hygrometer needs its standard."
		Days.sleep(farm)
		farm.player_places.erase(HOST)
		farm.park_rover(farm.ROVER, Transform3D(Basis.IDENTITY, FarmFuel.PUMP_SPOT))
		farm.walkers_node.stand(HOST, FarmFuel.PUMP_SPOT)
		farm.farm_fuel_tank = FarmFuel.TANK_CAPACITY_L
		for id: String in RecoveryChain.members(farm):
			if farm.get_sensor(id).role == "standard":
				continue
			var before: Dictionary = RecoveryChain.next_step(farm)
			match id:
				GAUGE:
					why = _check(farm, "tractor", "Dip the tank", "by the rover", id)
					if why == "" and not farm.dip_fuel_tank(farm.ROVER, HOST) is Dictionary:
						return "Could not dip."
					if why == "":
						why = _check(farm, "dipped_tractor", "Calibrate fuel gauge", "today", id)
					if why == "":
						why = farm.calibrate_fuel_gauge(farm.ROVER, HOST)
				METER:
					why = _check(farm, "fuel_pump", "Test pump meter", "Prove the meter", id)
					if why == "" and not farm.prove_pump_meter(HOST).ok:
						return "Could not prove."
					if why == "":
						why = _check(farm, "fuel_pump", "Adjust pump meter", "today", id)
					if why == "":
						why = farm.adjust_pump_meter(HOST)
				_:
					why = _check(farm, "cal_lab", "Calibrate " + farm.instrument_name(id), "lab bench", id)
					if why == "" and not farm.calibrate(id, HOST).get("traceable", false):
						return "Could not calibrate " + id
			if why != "":
				return why
			if id in [GAUGE, METER] and RecoveryChain.row_text(farm, id, "done").count(RecoveryChain.line("row_done")) != 2:
				return "Show both checks after finishing " + id
			if RecoveryChain.next_step(farm).step <= before.step:
				return "No progress after " + id
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		why = _check(farm, "cal_lab", "Ask for audit at lab", "strict audit")
		if why != "" or not farm.recal_ask().ok:
			return why if why != "" else "Could not book."
		why = _check(farm, "", "Audit day 43, 06:00", "other things")
		if why != "":
			return why
		Days.sleep(farm)
		return "" if farm.recal_stage == "stamped" and RecoveryChain.next_step(farm).is_empty() else "Passed, so nothing is left to do.")


func test_papers_only_and_work_before_waits() -> String:
	return Recal.new()._with_farm(func(farm: Node) -> String:
		var why: String = Recal.to_clean(farm)
		if why != "":
			return why
		var clean: Dictionary = RecoveryChain.next_step(farm)
		farm.get_sensor(Recal.HYGRO).error = 100.0
		if RecoveryChain.next_step(farm) != clean:
			return "A hidden fault changed the advice."
		farm.set_tag_out(Recal.HYGRO, true)
		farm.at_oirm[Recal.KIT] = Recal.today() + 1
		why = _check(farm, "cal_lab", "Untag Hygrometer", "tag off", Recal.HYGRO)
		if why != "":
			return why
		farm.at_oirm.clear()
		farm.set_tag_out(Recal.HYGRO, false)
		farm.get_sensor(Recal.HYGRO).cal_due_day = Recal.today()
		return _check(farm, "cal_lab", "Calibrate Hygrometer", "lab bench", Recal.HYGRO))


func test_both_first_parts_expire_at_dawn() -> String:
	return Recal.new()._with_farm(func(farm: Node) -> String:
		var why: String = Recal.to_clean(farm)
		if why != "":
			return why
		farm.player_places.erase(HOST)
		farm.park_rover(farm.ROVER, Transform3D(Basis.IDENTITY, FarmFuel.PUMP_SPOT))
		farm.walkers_node.stand(HOST, FarmFuel.PUMP_SPOT)
		farm.farm_fuel_tank = FarmFuel.TANK_CAPACITY_L
		for id: String in [GAUGE, METER]:
			farm.suspect_units[id] = Recal.today()
		if not farm.dip_fuel_tank(farm.ROVER, HOST) is Dictionary or not farm.prove_pump_meter(HOST).ok:
			return "Both first parts should work."
		var rows: Dictionary = RecoveryChain.work(farm)
		if rows[GAUGE] != "gauge" or rows[METER] != "adjust":
			return "Finish both today: %s." % rows
		Days.sleep(farm)
		rows = RecoveryChain.work(farm)
		return "" if rows[GAUGE] == "dip" and rows[METER] == "prove" else "Start both over: %s." % rows)


func test_full_step_on_tasks_and_short_step_on_watch() -> String:
	var panels: PanelTests = PanelTests.new()
	return await _guided(func(bench: CalBenchUI) -> String:
		GameState.recal_start([], GameState.local_player_id)
		Recal.in_order(GameState)
		GameState.suspect_units[GAUGE] = Recal.today()
		for size: float in [1.0, 1.15, 1.25]:
			var why: String = await TextSize.new()._at(size, func() -> String:
				var hud: FieldPhoneHUD = PanelTests.HUD.instantiate()
				bench.get_tree().root.add_child(hud)
				hud.set_page(FieldPhoneHUD.Page.TASKS, false)
				var laid: String = await _until_task_letters(hud)
				var result: String = laid if laid != "" else _tasks_fit(hud)
				GameSettings.toggle_phone()
				await panels._frames()
				var brief: String = RecoveryChain.next_step(GameState).short
				var watch: Label = hud.strip.priority
				if watch.text != "Dip the tank" or not PhoneTests.new()._drawn(hud.strip, watch, brief):
					var watch_fault: String = "Watch at %s: '%s' instead of '%s'." % [size, watch.text, brief]
					result = watch_fault if result == "" else result + "\n" + watch_fault
				if result == "":
					result = await _watch_fits_and_yields(hud, size)
				hud.queue_free()
				await panels._frames()
				return result)
			if why != "":
				return why
		return "")


## At the bench with the Long Recal pinned and the errand with the first tractor done.
func _guided(body: Callable) -> String:
	const Guides: GDScript = preload("res://tests/test_quest_guide.gd")
	var guides: Guides = Guides.new()
	return await PanelTests.new()._at_bench(func(bench: CalBenchUI) -> String:
		return await guides._apart(func() -> String:
			guides._pin(RecoveryChain.QUEST)
			return await body.call(bench)))


## The longest names stay whole and readable. Warnings and another pin come before the Long Recal.
func _watch_fits_and_yields(hud: FieldPhoneHUD, size: float) -> String:
	var watch: Label = hud.strip.priority
	var dues: Dictionary = {}
	for id: String in RecoveryChain.members(GameState):
		dues[id] = GameState.get_sensor(id).cal_due_day
	var why: String = ""
	for id: String in GameState.unit_ids():
		for key: String in ["short_tag", "short_bench", "short_wait", "short_send_one"]:
			hud._recal_short = PlayerText.glue(RecoveryChain.line(key) % GameState.instrument_name(id))
			hud._refresh_strip()
			if watch.text != hud._recal_short or not PhoneTests.new()._drawn(hud.strip, watch, watch.text) or watch.scale.x < hud.strip.SQUEEZE_MIN - 0.001:
				why = "Watch at %s cuts '%s' (scale %s)." % [size, watch.text, watch.scale.x]
	hud._refresh_exposure()
	hud._refresh_strip()
	hud._silk_warning = true
	hud._refresh_strip()
	if watch.text != "Silk worn":
		why = "One warning, and the Long Recal is none: '%s'." % watch.text
	hud._silk_warning = false
	hud._refresh_strip()
	if watch.text != hud._recal_short:
		why = "The goal comes back after a warning: '%s'." % watch.text
	GameState.quest_state["masa_public_lease"] = GameState.quest_state[RecoveryChain.QUEST].duplicate(true)
	QuestPin.pin("masa_public_lease")
	GameState.quests_changed.emit()
	if hud._recal_short in watch.text or watch.text == "":
		why = "Another pin's step is the goal: '%s'." % watch.text
	QuestPin.pin(RecoveryChain.QUEST)
	GameState.quest_state.erase("masa_public_lease")
	GameState.quests_changed.emit()
	return why


## get_character_bounds has no area until the label has been laid out. Wait for
## every label used by the fit check before measuring the whole line.
func _until_task_letters(hud: FieldPhoneHUD) -> String:
	var labels: Array[Label] = [hud._recal_title, hud._recal_step, hud._recal_label]
	var has_letters := func(label: Label) -> bool:
		return not label.text.is_empty() and label.get_line_count() >= 1 and label.get_character_bounds(0).has_area()
	var deadline: SceneTreeTimer = hud.get_tree().create_timer(2.0)
	while deadline.time_left > 0.0:
		await hud.get_tree().process_frame
		if labels.all(has_letters):
			return ""
	return "The task line did not lay out in time."


func _tasks_fit(hud: FieldPhoneHUD) -> String:
	var step: Dictionary = RecoveryChain.next_step(GameState)
	if hud._recal_title.text != "LONG RECAL  %d of %d" % [step.step, step.of] or hud._recal_step.text != PlayerText.glue(step.text):
		return "Tasks lost the count or the next step."
	for label: Label in [hud._recal_title, hud._recal_step, hud._recal_label]:
		if not label.is_visible_in_tree() or not hud._page_scroll.get_global_rect().encloses(label.get_global_rect()):
			return "Tasks cut off " + label.text
		if label == hud._recal_step and label.get_line_count() > 2:
			return "More than two lines: " + label.text
		for i: int in label.text.length():
			if label.text[i].strip_edges() == "":
				continue
			var box: Rect2 = label.get_character_bounds(i)
			if not box.has_area() or not Rect2(Vector2.ZERO, label.size).grow(1).encloses(box):
				return "Tasks clipped letter %d in %s." % [i, label.text]
	return ""


func test_two_tractors_the_pump_waits_and_another_pin() -> String:
	const Guides: GDScript = preload("res://tests/test_quest_guide.gd")
	var guides: Guides = Guides.new()
	return await PanelTests.new()._at_bench(func(_bench: CalBenchUI) -> String:
		return await guides._apart(func() -> String:
			guides._pin(RecoveryChain.QUEST)
			if QuestGuide.pinned_place(GameState, HOST) != "cal_lab":
				return "Take the job at the lab."
			Recal.in_order(GameState, true)
			GameState.get_sensor(Recal.HUMIDITY).cal_due_day = Recal.today() - 1
			if not GameState.recal_start([], HOST).ok or not GameState.recal_send(HOST).ok:
				return "Could not send the humidity standard."
			if QuestGuide.pinned_place(GameState, HOST) != "" or not SurveyUI.SurveyMap.recal_mark().is_empty():
				return "No arrow or mark while away: %s." % RecoveryChain.next_step(GameState)
			GameState._receive_oirm_returns(Recal.today() + 1)
			Recal.in_order(GameState)
			GameState.suspect_units[GAUGE] = Recal.today()
			var x: float = 30.0
			for who: String in [HOST, "player_2"]:
				GameState.local_player_id = who
				GameState.park_rover(GameState.rover_for(who), Transform3D(Basis.IDENTITY, Vector3(x, 0, 24)))
				var why: String = _aim(Vector2(x, 24))
				if why != "":
					return who + ": " + why
				x += 10.0
			GameState.local_player_id = HOST
			GameState.suspect_units.erase(GAUGE)
			GameState.suspect_units[METER] = Recal.today()
			GameState.farm_fuel_tank = FarmFuel.TANK_CAPACITY_L
			var why: String = _aim(Vector2(FarmFuel.PUMP_SPOT.x, FarmFuel.PUMP_SPOT.z))
			if why != "":
				return why
			guides._pin("masa_public_lease", ["till"])
			if QuestGuide.pinned_place(GameState, HOST) != "soil_probe" or not SurveyUI.SurveyMap.recal_mark().is_empty():
				return "The other pin wins."
			QuestPin.pin(RecoveryChain.QUEST)
			GameState.recal_state.audit = Recal.today() + 1
			if QuestGuide.pinned_place(GameState, HOST) != "fuel_pump":
				return "The meter can still be put right before the audit."
			GameState.suspect_units.erase(METER)
			return "" if QuestGuide.pinned_place(GameState, HOST) == "" else "No arrow during the audit wait."))


func _aim(target: Vector2) -> String:
	var place: String = QuestGuide.pinned_place(GameState, GameState.local_player_id)
	var arrow: Dictionary = QuestGuide.showing(place, Vector2(80, 80))
	var mark: Dictionary = SurveyUI.SurveyMap.recal_mark()
	if arrow.get("at") != target or mark.get("at") != target:
		return "Aim at %s, got %s and %s." % [target, arrow, mark]
	return ""


func test_bench_button_and_field_rows_follow_the_phone() -> String:
	var panels: PanelTests = PanelTests.new()
	return await panels._at_bench(func(bench: CalBenchUI) -> String:
		var panel: LongRecalUI = bench._recal
		bench._on_recal_pressed()
		panel.button_for("start").pressed.emit()
		await panels._frames()
		var hud: FieldPhoneHUD = PanelTests.HUD.instantiate()
		bench.get_tree().root.add_child(hud)
		var why: String = await _compare(bench, hud, panels)
		hud.queue_free()
		return why)


func _compare(bench: CalBenchUI, hud: FieldPhoneHUD, panels: PanelTests) -> String:
	var panel: LongRecalUI = bench._recal
	if panel._next.text != hud._recal_step.text or panel.button_for("send") == null:
		return "The page and phone should both say to send."
	Recal.in_order(GameState)
	GameState.set_tag_out(Recal.PROBE, true)
	await panels._frames()
	var lift: Button = panel.button_for("untag:" + Recal.PROBE)
	if lift == null or hud._recal_step.text != panel._next.text:
		return "Missing tag action."
	lift.pressed.emit()
	await panels._frames()
	if GameState.is_tagged(Recal.PROBE) or panel.button_for("ask").disabled:
		return "Could not lift the tag."
	GameState.suspect_units[Recal.PROBE] = Recal.today()
	GameState.recal_changed.emit()
	panel.button_for("bench:" + Recal.PROBE).pressed.emit()
	if panel.visible or bench._current_id != Recal.PROBE or not bench._instrument_option.has_focus():
		return "Show the probe on the bench without starting work."
	GameState.suspect_units.erase(Recal.PROBE)
	GameState.suspect_units[GAUGE] = Recal.today()
	GameState.suspect_units[METER] = Recal.today()
	GameState.recal_changed.emit()
	bench._on_recal_pressed()
	GameState._fuel_dips[GameState.ROVER] = Recal.today()
	GameState.farm_fuel_proving = {"day": Recal.today()}
	GameState.fuel_changed.emit()
	if panel._next.text != hud._recal_step.text or not "today" in panel._next.text:
		return "The page and phone should see the dip."
	for id: String in [GAUGE, METER]:
		var half: String = RecoveryChain.row_text(GameState, id)
		if not "(done) 1. " in half or half.count("(done)") != 1:
			return "Only the first step of %s is done: %s" % [id, half]
	Days.set_day(Recal.today() + 1)
	for id: String in [GAUGE, METER]:
		var words: String = RecoveryChain.row_text(GameState, id)
		if RecoveryChain.line("row_done") in words or not "dawn" in words:
			return "Missing restart at dawn for " + id
	return ""


func test_sign_buttons_fit_each_screen_and_text_size() -> String:
	const Screens: GDScript = preload("res://tests/test_wide_screens.gd")
	var screens: Screens = Screens.new()
	var checks: TextSize = TextSize.new()
	var tests: PanelTests = PanelTests.new()
	return await tests._at_bench(func(bench: CalBenchUI) -> String:
		GameState.set_world_seed(514)
		var panel: LongRecalUI = bench._recal
		var root: Window = bench.get_tree().root
		var held: float = root.content_scale_factor
		var sizes: Array[Vector2i] = [Screens.WIDE]
		for shape: Array in Screens.SHAPES:
			sizes.append(shape[1])
		for size: Vector2i in sizes:
			for factor: float in [1.0, 1.15, 1.25]:
				root.content_scale_factor = factor
				var why: String = await screens._shaped(size, func() -> String:
					for up: bool in [false, true]:
						GameState.burrow_end_state = BurrowCase.clean()
						if up:
							GameState.burrow_end_state["sign"] = PanelTests.Recal.today()
						else:
							GameState.burrow_end_state["rogue_mornings"] = ZoneSign.MORNINGS
						GameState.burrow_end_changed.emit()
						panel.open()
						await tests._frames()
						var spot: Rect2 = panel.button_for("zone").get_global_rect()
						for armed: bool in [false, true]:
							if armed:
								panel.button_for("zone").pressed.emit()
								await tests._frames()
							var out: String = checks._outside(panel)
							if out != "":
								return out
							if panel._panel.get_global_rect().grow(28).intersects(panel._sign.get_global_rect(), true):
								return "The sign or its shadow meets the page."
							var first: Button = panel.button_for("zone")
							var yes: Button = panel.button_for("zone_yes")
							if first.disabled or yes.disabled == armed or not first.is_visible_in_tree() or not yes.is_visible_in_tree():
								return "Check both sign buttons with the sign %s." % ("up" if up else "down")
							if first.get_global_rect() != spot or spot.intersects(yes.get_global_rect()):
								return "The sign button moved or met Yes."
						panel.close()
					return "")
				panel.close()
				root.content_scale_factor = held
				if why != "":
					return "At %s with text %s, %s" % [size, factor, why]
		return "")


func test_a_friends_drive_keeps_my_dip_but_a_load_forgets_it() -> String:
	return Recal.new()._with_farm(func(farm: Node) -> String:
		var mine: String = farm.rover_for(HOST)
		var other: String = farm.rover_for("player_2")
		farm.park_rover(mine, Transform3D(Basis.IDENTITY, FarmFuel.PUMP_SPOT))
		farm.player_places.erase(HOST)
		farm.walkers_node.stand(HOST, FarmFuel.PUMP_SPOT)
		if not farm.dip_fuel_tank(mine, HOST) is Dictionary:
			return "Could not dip."
		var update: Dictionary = farm.farm_to_dict().duplicate(true)
		FarmCommands.guest = true
		update.rover_fuel[other] = RoverFuel.TANK_L / 2.0
		farm.put_farm(update, {"rover_fuel": true})
		if not RecoveryChain.first_done(farm, GAUGE):
			return "A friend's drive erased my dip."
		update.rover_fuel[mine] = RoverFuel.TANK_L / 2.0
		farm.put_farm(update, {"rover_fuel": true})
		if RecoveryChain.first_done(farm, GAUGE):
			return "Our own tank changed."
		farm._fuel_dips[mine] = Recal.today()
		farm.put_farm(update)
		return "A full load kept a dip." if RecoveryChain.first_done(farm, GAUGE) else "")


func test_the_dip_of_any_tractor_counts_and_the_arrow_goes_there() -> String:
	return await _guided(func(_bench: CalBenchUI) -> String:
		Recal.in_order(GameState, true)
		GameState.recal_start([], HOST)
		Recal.in_order(GameState)
		GameState.suspect_units[GAUGE] = Recal.today()
		var other: String = GameState.rover_for("player_2")
		GameState.park_rover(GameState.rover_for(HOST), Transform3D(Basis.IDENTITY, Vector3(30, 0, 24)))
		GameState.park_rover(other, Transform3D(Basis.IDENTITY, Vector3(40, 0, 24)))
		var why: String = _aim(Vector2(30, 24))
		if why != "":
			return "Dip your own: " + why
		GameState._fuel_dips[other] = Recal.today()
		if RecoveryChain.work(GameState)[GAUGE] != "gauge":
			return "Any tractor's dip will do, as the game takes it."
		why = _aim(Vector2(40, 24))
		if why == "" and QuestGuide.where_is("dipped_tractor").name != QuestGuide.DIPPED_TRACTOR:
			why = "It is not your tractor."
		GameState._fuel_dips.erase(other)
		return why)


func test_what_failed_the_strict_audit_is_done_again_though_its_papers_hold() -> String:
	return Recal.new()._with_farm(func(farm: Node) -> String:
		var why: String = Recal.to_clean(farm)
		if why != "":
			return why
		farm.get_sensor(Recal.HYGRO).error = 100.0
		if RecoveryChain.next_step(farm).action != "ask":
			return "Nobody knows of the fault yet."
		var other: Dictionary = {}
		if not farm.recal_ask().ok:
			return "Could not book."
		RecoveryChain.dawn(farm, int(farm.recal_state.audit))
		if not farm.recal_state.found.any(func(row: Dictionary) -> bool: return row.id == Recal.HYGRO):
			return "The audit should find it: %s" % [farm.recal_state.found]
		if RecoveryChain.ask_problem(farm) != "":
			return "The host takes another audit as before."
		why = _check(farm, "cal_lab", "Calibrate Hygrometer", "lab bench", Recal.HYGRO)
		if why != "":
			return why
		if not "failed the last strict audit" in RecoveryChain.row_text(farm, Recal.HYGRO, "bench"):
			return "The row says why."
		other = {"id": Recal.PROBE, "text": "kept", "fine": 0}
		farm.recal_state.found.append(other)
		if not farm.calibrate(Recal.HYGRO, "", true, 0.0, "", true).get("traceable", false):
			return "Could not calibrate."
		if farm.recal_state.found != [other] or RecoveryChain.next_step(farm).action != "ask":
			return "Calibrated, it leaves the list and the audit is next: %s" % RecoveryChain.next_step(farm)
		return "")


func test_a_standard_that_failed_goes_up_again() -> String:
	return Recal.new()._with_farm(func(farm: Node) -> String:
		var why: String = Recal.to_clean(farm)
		if why != "":
			return why
		var id: String = ""
		for each: String in farm.standard_ids():
			if not farm.get_sensor(each).relay_disciplined and not farm.has_bench_reference(each):
				id = each
				break
		farm.recal_state.found.append({"id": id, "text": RecoveryChain.line("found_reading") % ["5", "9", "x"], "fine": 0})
		farm.credits = 0
		if RecoveryChain.work(farm)[id] != "earn_trip":
			return "No credits for the fee: %s" % RecoveryChain.work(farm)[id]
		farm.credits = 5000
		var step: Dictionary = RecoveryChain.next_step(farm)
		if step.action != "send_one" or step.instrument != id:
			return "Send it by the ordinary way: %s" % step
		farm.recal_state.audit = Recal.today() + 1
		if RecoveryChain.next_step(farm).action != "send_one":
			return "With an audit booked, a standard that is away costs no fine."
		farm.credits = 0
		if RecoveryChain.next_step(farm).action != "audit":
			return "Without the fee there is only the booked audit to wait for."
		farm.credits = 5000
		farm.recal_state.audit = -1
		var sent: Dictionary = farm.send_to_oirm(id)
		if not sent.ok:
			return "The advice must work: %s" % sent.reason
		farm.at_oirm.clear()
		farm.oirm_calibrate(id, Recal.today())
		return "" if farm.recal_state.found.is_empty() and RecoveryChain.next_step(farm).action == "ask" else "Certified, it is right again.")


func test_a_failed_standard_with_no_account_is_too_late_once_the_audit_is_booked() -> String:
	return Recal.new()._with_farm(func(farm: Node) -> String:
		const ID: String = "reference_gauge"
		farm.owned_standards[ID] = Recal.today()
		var why: String = Recal.to_clean(farm)
		if why != "":
			return why
		farm.recal_state.found.append({"id": ID, "text": RecoveryChain.line("found_reading") % ["5", "9", "x"], "fine": 0})
		farm.credits = 5000
		farm.lab_xp = 0
		if farm.has_oirm_account() or farm.lab_gate_open("oirm_account"):
			return "The test needs a lab with no account."
		if RecoveryChain.work(farm)[ID] != "earn_level":
			return "With no audit booked there is time to earn the level: %s" % RecoveryChain.work(farm)[ID]
		farm.recal_state.audit = Recal.today() + 1
		if RecoveryChain.work(farm)[ID] != "late" or RecoveryChain.next_step(farm).action != "audit":
			return "Credits alone can't send it before the audit: %s" % RecoveryChain.next_step(farm)
		if not "after this one" in RecoveryChain.row_text(farm, ID, "late"):
			return "The row says when to send it."
		farm.lab_xp = farm.xp_for_level(farm.lab_gate_level("oirm_account"))
		return "" if RecoveryChain.work(farm)[ID] == "send_one" else "With the gate open it can go now.")


func test_an_empty_farm_tank_has_its_own_steps() -> String:
	return Recal.new()._with_farm(func(farm: Node) -> String:
		var why: String = Recal.to_clean(farm)
		if why != "":
			return why
		farm.suspect_units[METER] = Recal.today()
		farm.farm_fuel_tank = 0.0
		farm.farm_fuel_pending = 0.0
		farm.credits = FarmFuel.BULK_ORDER_PRICE_CR
		why = _check(farm, "fuel_pump", "Order fuel at the pump", "Order a load", METER)
		if why != "":
			return why
		why = farm.order_bulk_fuel(HOST)
		if why != "":
			return "The advice must work: " + why
		why = _check(farm, "", "Fuel comes tomorrow", "tomorrow morning", METER)
		if why != "":
			return why
		farm.suspect_units[Recal.HYGRO] = Recal.today()
		why = _check(farm, "cal_lab", "Calibrate Hygrometer", "lab bench", Recal.HYGRO)
		if why != "":
			return "A wait hides other work: " + why
		farm.suspect_units.erase(Recal.HYGRO)
		farm.farm_fuel_pending = 0.0
		farm.credits = RoverFuel.CAN_PRICE_CR
		why = _check(farm, "bram_bay", "Get a fuel can", "from Bram", METER)
		if why != "":
			return why
		farm.credits = 0
		farm.rover_fuel[farm.ROVER] = RoverFuel.TANK_L
		why = _check(farm, "", "Earn CR for fuel", "30 CR", METER)
		if why != "":
			return why
		farm.rover_cans[farm.ROVER] = RoverFuel.CAN_L
		why = _check(farm, "tractor", "Take can from rover", "Take the can", METER)
		if why != "":
			return why
		farm.rover_cans[farm.ROVER] = 0.0
		farm.fuel_in_hand[HOST] = RoverFuel.CAN_L
		why = _check(farm, "fuel_pump", "Pour can into farm tank", "farm fuel pump", METER)
		if why != "":
			return why
		# Whatever the hidden error, no step may be refused: the least fuel it calls enough is enough.
		farm.fuel_in_hand.erase(HOST)
		farm.farm_fuel_tank = 11.2
		farm.player_places.erase(HOST)
		farm.walkers_node.stand(HOST, FarmFuel.PUMP_SPOT)
		why = _check(farm, "fuel_pump", "Test pump meter", "Prove the meter", METER)
		return why if why != "" or farm.prove_pump_meter(HOST).ok else "It said to test the meter, and the pump refused.")


func test_a_tag_comes_off_when_its_reference_is_not_here() -> String:
	return Recal.new()._with_farm(func(farm: Node) -> String:
		var why: String = Recal.to_clean(farm)
		if why != "":
			return why
		farm.set_tag_out(Recal.KIT, true)
		var unowned: String = farm.get_sensor(farm.FM3_ID).calibrated_by
		if farm.get_sensor(unowned) == null or unowned in farm.standard_ids() or farm.certificates.has(unowned):
			return "The test needs a real standard that this farm doesn't own."
		farm.get_sensor(Recal.KIT).calibrated_by = unowned
		return _check(farm, "cal_lab", "Untag " + farm.instrument_name(Recal.KIT), "tag off", Recal.KIT))


func test_work_that_turns_up_after_booking() -> String:
	return await PanelTests.new()._at_bench(func(bench: CalBenchUI) -> String:
		GameState.recal_start([], GameState.local_player_id)
		Recal.in_order(GameState)
		if not GameState.recal_ask(GameState.local_player_id).ok:
			return "Could not book."
		var panel: LongRecalUI = bench._recal
		bench._on_recal_pressed()
		if RecoveryChain.next_step(GameState).action != "audit" or panel.button_for("ask") != null:
			return "Booked, and all in order."
		GameState.set_tag_out(Recal.PROBE, true)
		await PanelTests.new()._frames()
		var lift: Button = panel.button_for("untag:" + Recal.PROBE)
		if lift == null:
			return "A tag after booking can come off here."
		GameState.set_tag_out(Recal.PROBE, false)
		GameState.suspect_units[Recal.PROBE] = Recal.today()
		GameState.recal_changed.emit()
		if panel.button_for("bench:" + Recal.PROBE) == null:
			return "A recall after booking can be put right."
		GameState.suspect_units.erase(Recal.PROBE)
		return "" if RecoveryChain.next_step(GameState).action == "audit" else "Then wait for the audit.")


func test_a_refresh_moves_neither_focus_nor_scroll() -> String:
	var tests: PanelTests = PanelTests.new()
	return await tests._at_bench(func(bench: CalBenchUI) -> String:
		GameState.recal_start([], GameState.local_player_id)
		var panel: LongRecalUI = bench._recal
		bench._on_recal_pressed()
		await tests._frames()
		var stops: Array[Control] = []
		for each: Node in panel._rows.find_children("*", "Control", true, false):
			if each is Control and (each as Control).focus_mode == Control.FOCUS_ALL:
				stops.append(each)
		# Down from the first line, a pad must come past every one.
		stops[0].grab_focus()
		var seen: Array[Control] = [stops[0]]
		for i: int in stops.size() + 4:
			var here: Control = panel.get_viewport().gui_get_focus_owner()
			var next: Control = here.find_valid_focus_neighbor(SIDE_BOTTOM)
			if next == null or next in seen:
				break
			next.grab_focus()
			seen.append(next)
		for stop: Control in stops:
			if not stop in seen:
				return "A pad can't reach '%s'." % stop.get(&"text")
		var mid: Control = stops[stops.size() / 2 + 2]
		mid.grab_focus()
		await tests._frames()
		var held: String = str(mid.get_meta(&"job"))
		var scroll: int = panel._scroll.scroll_vertical
		if scroll <= 0:
			return "The list should scroll."
		GameState.farm_fuel_changed.emit()
		GameState.credits_changed.emit(GameState.credits)
		await tests._frames()
		var now: Control = panel.get_viewport().gui_get_focus_owner()
		if str(now.get_meta(&"job", "")) != held or panel._scroll.scroll_vertical != scroll:
			return "A refresh moved it from '%s' at %d to '%s' at %d." % [held, scroll, now.get_meta(&"job", ""), panel._scroll.scroll_vertical]
		return "")


func test_closing_the_page_does_not_stop_the_tags_coming_off() -> String:
	var tests: PanelTests = PanelTests.new()
	return await tests._at_bench(func(bench: CalBenchUI) -> String:
		var panel: LongRecalUI = bench._recal
		var remote: Callable = FarmCommands.remote
		for load_farm: bool in [false, true]:
			bench._on_recal_pressed()
			var left: Array[String] = RecoveryChain.to_tag(GameState)
			var packed: Array = RecoveryChain.pack(left)
			var over: int = left.filter(func(id: String) -> bool: return not id in RecoveryChain.unpack(packed)).size()
			if over == 0:
				left.append("one_too_many")
				over = 1
			panel._left.assign(left)
			var lifted: Array = []
			FarmCommands.guest = true
			FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
				await tests._frames(1)
				if action == &"set_tag_out":
					lifted.append(args[0])
				return {"ok": true, "line": "Started."}
			panel._job("start")
			if load_farm:
				panel._reset()
			else:
				panel.close()
			await tests._frames(4 + over * 3)
			FarmCommands.guest = false
			FarmCommands.remote = remote
			if lifted.size() != (0 if load_farm else over):
				return "%s: %d tags of %d came off." % ["After a load" if load_farm else "After CLOSE", lifted.size(), over]
		return "")
