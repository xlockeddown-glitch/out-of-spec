extends RefCounted

const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const Commands: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const Net: GDScript = preload("res://tests/test_star_coop.gd")
const UNITS: Array[String] = ["terrarium_thermometer", "dome_pressure", "rover_tire_pressure",
	"relay_timebase", "field_hanging_scale", "inertial_balance", "soil_probe"]
const ID: String = "soil_probe"
const CAL: StringName = &"calibrate_at_bench"


func _run(body: Callable) -> String:
	var saved: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	var farm: Farm = Farm.new()
	farm.build_registry()
	farm.player_places["player_2"] = [ZonePresence.DOME, 0]
	var commands: Commands = Commands.new()
	commands.state = farm
	var result: Variant = body.call(farm, commands)
	commands.free()
	farm.free()
	GameClock.elapsed_days = saved
	return result if result is String else "The test stopped early."


func test_only_the_seven_can_set_a_grade_at_the_bench() -> String:
	return _run(func(farm: Farm, commands: Commands) -> String:
		for id: String in farm.sensors:
			var unit: DriftingSensor = farm.get_sensor(id)
			if unit.grade_due() != (id in UNITS):
				return "Wrong eligibility for " + id
		# The pressure controller takes over the dome. Olympus caches supply both tier 3 standards.
		for standard: String in ["field_meter_dc", "reference_gauge", "pressure_controller", "rubidium_reference"]:
			farm._grant_found_standard(standard)
		for id: String in UNITS:
			if id not in farm.bench_unit_ids() or MinigameScore.games_in_data(id).is_empty():
				return "Missing bench game for " + id
			var reply: Dictionary = commands.execute("player_1", CAL, [id, 98])
			if reply.get("unit_grade") != "Once-in-a-Sol" or reply.get("grade") != "Reference":
				return "Could not grade %s at the bench: %s" % [id, reply]
		return "")


func test_each_limit_skip_and_second_calibration() -> String:
	for row: Array in [[-1, "Standard"], [0, "Standard"], [59, "Standard"], [60, "Good"], [79, "Good"],
			[80, "Fine"], [94, "Fine"], [95, "Reference"], [97, "Reference"], [98, "Once-in-a-Sol"], [100, "Once-in-a-Sol"]]:
		var problem: String = _run(func(farm: Farm, commands: Commands) -> String:
			var unit: DriftingSensor = farm.get_sensor(ID)
			farm.player_loadouts["player_2"] = {"name": "Sprout"}
			var args: Array = [ID] if row[0] < 0 else [ID, row[0]]
			var answer: Dictionary = commands.execute("player_2", CAL, args)
			if answer.get("unit_grade") != row[1] or answer.get("graded_name") != "Sprout":
				return "Wrong reveal for %s: %s" % [row, answer]
			if farm.cal_log.back().has("unit_grade") or farm.cal_log.back().has("zero_score"):
				return "The reveal and raw score belong only on the reply."
			MinigameScore.arm(farm, ID, 80)
			var later: Dictionary = farm.calibrate_at_bench(ID)
			if later.get("grade") != "Fine" or later.has("unit_grade") or unit.first_grade != row[1] \
					or unit.graded_by != "player_2" or unit.graded_name != "Sprout":
				return "Second calibration rewrote the first for %s." % [row]
			return "")
		if problem != "":
			return problem
	return ""


func test_refusal_adjustment_and_manager_leave_the_game_due() -> String:
	return _run(func(farm: Farm, commands: Commands) -> String:
		var sensor: DriftingSensor = farm.get_sensor(ID)
		farm.at_oirm[sensor.calibrated_by] = 2
		var refused: Dictionary = commands.execute("player_1", CAL, [ID, 99])
		if not refused.get("refused", false) or not sensor.grade_due():
			return "A refused calibration used the chance."
		farm.at_oirm.clear()
		farm.calibrate(ID, "", false)
		var manager: Dictionary = farm.calibrate(ID, farm.MANAGER_ID)
		if not manager.get("traceable", false) or not sensor.grade_due():
			return "The Manager or remote zero settled a grade."
		farm.get_sensor(sensor.calibrated_by).cal_due_day = -1
		var adjusted: Dictionary = commands.execute("player_1", CAL, [ID, 99])
		if adjusted.get("traceable", true) or not sensor.grade_due() or sensor.graded_by != "":
			return "An adjustment settled a grade."
		return "")


func test_guests_race_and_a_late_joiner_gets_the_winner() -> String:
	var net: Net = Net.new()
	return net._play(func(farm: Node, one: Node) -> String:
		var two: Node = net._join()
		if two == null:
			return "Second guest could not join."
		CoopSession.players.assign(net._host_end.players)
		for id: String in ["player_2", "player_3"]:
			net._host_end.commands.state.player_places[id] = [ZonePresence.DOME, 0]
		farm.get_sensor("gravimetric_kit").cal_due_day = 1000
		for link: Dictionary in net._host_end._links.values():
			link.tokens = float(net._host_end.BURST)
		var replies: Array = net._race(one, two, CAL, [ID, 95])
		var winner: String = ""
		for answer: Dictionary in replies:
			if answer.has("unit_grade"):
				if winner != "" or answer.unit_grade != "Reference" or answer.graded_name != answer.performed_name:
					return "Bad or duplicate reveal: %s" % [replies]
				winner = answer.performed_by
		if replies.size() != 2 or winner == "" or farm.get_sensor(ID).graded_by != winner:
			return "Expected one guest to settle it: %s" % [replies]
		net._host_sync.tick(1000000)
		if not net._both(func() -> bool:
				return one.commands.state.get_sensor(ID).graded_by == winner and two.commands.state.get_sensor(ID).graded_by == winner):
			return "The guests missed the grade update."
		var late: Node = net._join()
		if late == null or late.commands.state.get_sensor(ID).to_dict() != farm.get_sensor(ID).to_dict():
			return "Late joiner missed the settled unit."
		return "")


const BenchTest: GDScript = preload("res://tests/test_bench_glitches.gd")


func _fits(bench: CalBenchUI) -> String:
	for frame: int in 5:
		await bench.get_tree().process_frame
	var panel: Control = bench.get_node("Panel")
	var view: Rect2 = bench.get_viewport_rect().grow(1.0)
	if not view.encloses(panel.get_global_rect()) or panel.get_combined_minimum_size().y > view.size.y:
		var widths: Array[String] = []
		for child: Control in bench._instrument_option.get_parent().get_children():
			if child.visible:
				widths.append("%s %d" % [child.name, child.size.x])
		return "The bench exceeds %s: %s (%s)." % [view, panel.get_global_rect(), widths]
	for label: Label in [bench._grade_line, bench._unit_grade, bench._result_label]:
		if label.visible and (not view.encloses(label.get_global_rect()) or label.get_visible_line_count() < label.get_line_count()):
			return "Clipped text: " + label.text
	return ""


func test_largest_bench_warning_interruption_reveal_and_reopening() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var before: float = root.content_scale_factor
	root.content_scale_factor = GameSettings.TEXT_SIZES.back()
	var problem: String = await BenchTest.new()._at_bench(func() -> void:
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		MinigameSettings.mark_practiced(MinigameScore.SET_THE_ZERO),
		func(bench: CalBenchUI) -> String:
			bench.open(ID)
			var why: String = await _fits(bench)
			if why != "" or not bench._grade_line.visible or not "Only a paid overhaul can improve it." in bench._grade_line.text:
				return "Missing first warning. " + why
			bench._on_calibrate_pressed()
			if not bench._zero_game.is_playing():
				return "The bench never offered the game."
			bench.close()
			if not GameState.get_sensor(ID).grade_due():
				return "Closing the game spent the grade."
			bench.open(ID)
			bench._on_calibrate_pressed()
			bench._zero_game._finish(98)
			why = await _fits(bench)
			var line: String = bench._grade_line.text
			if why != "" or not bench._grade_line.visible or not "Once-in-a-Sol" in line \
					or not CoopUI.player_name(GameState.local_player_id) in line or not "Grade: Reference" in bench._result_label.text:
				return "Missing or clipped reveal: %s / %s. %s" % [line, bench._result_label.text, why]
			bench.open(ID)
			if bench._grade_line.visible or bench._unit_grade.text != "Unit grade: Once-in-a-Sol" \
					or not "Grade: Reference" in bench._result_label.text:
				return "The unit and latest calibration need distinct grades."
			return await _fits(bench))
	root.content_scale_factor = before
	return problem


func test_overhaul_improves_or_keeps_the_grade_and_signer() -> String:
	for score: int in [100, 95, 80, 59, -1]:
		var why: String = _run(func(farm: Farm, commands: Commands) -> String:
			var sensor: DriftingSensor = farm.get_sensor(ID)
			farm.credits = 2400
			commands.execute("player_1", CAL, [ID, 80])
			var rate: float = sensor.daily_drift()
			var bought: String = commands.execute("player_2", &"overhaul_unit", [ID])
			if bought != "" or farm.credits != 1600 or sensor.first_grade != "Fine" or sensor.daily_drift() != rate:
				return "Payment changed the grade or drift: " + bought
			if not sensor.grade_due() or not MinigameScore.is_due(farm, ID, "player_2", false) \
					or MinigameScore.allowed(farm, ID, "player_2", 95) != 95:
				return "The paid game was lost."
			if commands.execute("player_2", &"overhaul_unit", [ID]) == "" or farm.credits != 1600:
				return "Paid twice before trying."
			farm.calibrate(ID, farm.MANAGER_ID)
			farm.at_oirm[sensor.calibrated_by] = 3
			commands.execute("player_1", CAL, [ID, 100])
			farm.at_oirm.clear()
			if not sensor.grade_due():
				return "A refusal or the Manager spent the chance."
			var args: Array = [ID] if score < 0 else [ID, score]
			var answer: Dictionary = commands.execute("player_2", CAL, args)
			var best: String = "Once-in-a-Sol" if score == 100 else "Reference" if score == 95 else "Fine"
			var who: String = "player_2" if score > 80 else "player_1"
			if sensor.first_grade != best or sensor.graded_by != who or sensor.grade_due() \
					or answer.get("unit_grade") != best or answer.get("graded_name") != CoopUI.player_name(who, farm):
				return "Wrong result for retry %d: %s." % [score, answer]
			if commands.execute("player_1", &"overhaul_unit", [ID]) == "" or farm.credits != 1600:
				return "The used chance was sold again."
			return "")
		if why != "":
			return why
	return ""


func test_overhaul_refusals_are_free() -> String:
	return _run(func(farm: Farm, commands: Commands) -> String:
		farm.credits = 800
		for id: String in [ID, "hygrometer", "missing", "gravimetric_kit"]:
			if commands.execute("player_1", &"overhaul_unit", [id]) == "" or farm.credits != 800:
				return "Could buy an overhaul for " + id
		commands.execute("player_1", CAL, [ID, 100])
		if commands.execute("player_1", &"overhaul_unit", [ID]) == "" or farm.credits != 800:
			return "The best grade was sold a retry."
		commands.execute("player_1", CAL, ["field_hanging_scale"])
		farm.credits = 799
		var refused: String = commands.execute("player_1", &"overhaul_unit", ["field_hanging_scale"])
		if not refused.contains("800 CR") or farm.credits != 799 or farm.get_sensor("field_hanging_scale").grade_due():
			return "Insufficient funds should leave the offer alone: " + refused
		for args: Array in [[{}], [ID, 0], [ID, "player_3"]]:
			if commands.problem(&"overhaul_unit", args) == "":
				return "The host accepted a forged price, player or instrument."
		return "")


func test_guests_race_for_one_overhaul_and_sync_it() -> String:
	var net: Net = Net.new()
	return net._play(func(farm: Node, one: Node) -> String:
		farm.get_sensor("gravimetric_kit").cal_due_day = 1000
		farm.calibrate(ID)
		farm.credits = 1600
		var two: Node = net._join()
		if two == null:
			return "Second guest could not join."
		CoopSession.players.assign(net._host_end.players)
		for id: String in ["player_2", "player_3"]:
			net._host_end.commands.state.player_places[id] = [ZonePresence.DOME, 0]
		for link: Dictionary in net._host_end._links.values():
			link.tokens = float(net._host_end.BURST)
		var replies: Array = net._race(one, two, &"overhaul_unit", [ID])
		if replies.size() != 2 or replies.count("") != 1 or farm.credits != 800:
			return "Expected one purchase: %s" % [replies]
		net._host_sync.tick(1000000)
		if not net._both(func() -> bool:
				return one.commands.state.credits == 800 and two.commands.state.get_sensor(ID).overhaul == "pending"):
			return "The payment or chance failed to sync."
		var reply: Dictionary = net._ask(one, CAL, [ID, 98])
		var late: Node = net._join()
		if reply.get("unit_grade") != "Once-in-a-Sol" or late == null or late.commands.state.get_sensor(ID).overhaul != "used":
			return "The guest's second chance did not stick."
		return "")


func test_a_guest_calibrating_without_a_score_spends_the_paid_try() -> String:
	var net: Net = Net.new()
	return net._play(func(farm: Node, guest: Node) -> String:
		net._host_end.commands.state.player_places["player_2"] = [ZonePresence.DOME, 0]
		farm.get_sensor("gravimetric_kit").cal_due_day = 1000
		var first: Dictionary = net._host_end.commands.execute("player_1", CAL, [ID, 60])
		if first.get("unit_grade") != "Good":
			return "The host should start with Good."
		farm.credits = 800
		if net._ask(guest, &"overhaul_unit", [ID]) != "":
			return "The guest could not buy the retry."
		var reply: Variant = net._ask(guest, CAL, [ID])
		var late: Node = net._join()
		if late == null or not reply is Dictionary or reply.get("unit_grade") != "Good":
			return "Skipping should leave Good."
		var unit: DriftingSensor = late.commands.state.get_sensor(ID)
		return "" if unit.first_grade == "Good" and unit.overhaul == "used" else "The skipped retry came back.")


func test_overhaul_confirmation_focus_and_paid_hint() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var before: float = root.content_scale_factor
	root.content_scale_factor = GameSettings.TEXT_SIZES.back()
	var problem: String = await BenchTest.new()._at_bench(func() -> void:
		GameState.calibrate(ID)
		GameState.credits = 800,
		func(bench: CalBenchUI) -> String:
			bench.open(ID)
			if not bench._overhaul.visible or bench._pay.visible:
				return "Missing overhaul offer."
			bench._overhaul.pressed.emit()
			var warning: String = "Turn the bench games on before you calibrate. With games off, the try you paid for is used up without a score."
			if bench._grade_line.text != warning:
				return "No warning before payment."
			bench._on_game_mode_picked(bench._game_option.get_item_index(MinigameSettings.Mode.STANDARD))
			if not bench._pay.visible or not bench._grade_line.text.begins_with("One more try?"):
				return "Changing mode lost the confirmation."
			bench._on_game_mode_picked(bench._game_option.get_item_index(MinigameSettings.Mode.OFF))
			if bench._grade_line.text != warning:
				return "Switching games off should bring back the warning."
			var why: String = await _fits(bench)
			if why != "" or not bench._pay.visible or not "800 CR" in bench._pay.text or bench._pay.has_focus():
				return "The price and a safe focus must come first. " + why
			bench._overhaul.pressed.emit()
			if bench._pay.visible or GameState.credits != 800:
				return "A second press spent money."
			bench._overhaul.pressed.emit()
			bench._pay.pressed.emit()
			if GameState.credits != 0 or bench._pay.visible or not bench._instrument_option.has_focus():
				return "Payment did not land safely."
			bench.close()
			var owner: String = GameState.local_player_id
			GameState.local_player_id = "player_2"
			bench.open(ID)
			var off: bool = bench._grade_line.visible and bench._grade_line.text == warning and not bench._overhaul.visible
			bench._on_game_mode_picked(bench._game_option.get_item_index(MinigameSettings.Mode.STANDARD))
			var on: bool = bench._grade_line.text.begins_with("Overhaul paid.")
			bench._on_game_mode_picked(bench._game_option.get_item_index(MinigameSettings.Mode.OFF))
			GameState.local_player_id = owner
			if not off or not on or bench._grade_line.text != warning:
				return "The paid chance should follow the guest's game mode."
			return await _fits(bench))
	root.content_scale_factor = before
	return problem


## Runs body(bench, bystander) with the calibrator's bench and a second one open on the same
## instrument, as a player who only sees the farm change. The bench is not wired to the settle.
func _two_benches(sync_after: bool, body: Callable) -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var problem: String = await BenchTest.new()._at_bench(func() -> void:
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		MinigameSettings.mark_practiced(MinigameScore.SET_THE_ZERO),
		func(bench: CalBenchUI) -> String:
			var bystander: CalBenchUI = BenchTest.BENCH.instantiate()
			root.add_child(bystander)
			bystander.open(ID)
			bench.open(ID)
			bench._on_calibrate_pressed()
			if not bench._zero_game.is_playing() or not GameState.get_sensor(ID).grade_due():
				bystander.queue_free()
				return "The bench never offered the game."
			# The host's answer comes first for this player and the sync after it, or the other way round.
			if sync_after:
				GameState.calibration_recorded.disconnect(bench._grade_changed)
			bench._zero_game._finish(98)
			for frame: int in 5:
				await bench.get_tree().process_frame
			var why: String = await body.call(bench, bystander)
			if sync_after and not GameState.calibration_recorded.is_connected(bench._grade_changed):
				GameState.calibration_recorded.connect(bench._grade_changed)
			root.remove_child(bystander)
			bystander.free()
			return why)
	return problem


func _reveals(bench: CalBenchUI) -> int:
	return bench._grade_line.text.count("Graded by") if bench._grade_line.visible else 0


func test_the_calibrator_sees_the_reveal_once_when_the_sync_came_first() -> String:
	return await _two_benches(false, func(bench: CalBenchUI, bystander: CalBenchUI) -> String:
		var sensor: DriftingSensor = GameState.get_sensor(ID)
		if sensor.grade_due() or sensor.first_grade != MinigameScore.RARE:
			return "The grade did not settle: " + sensor.first_grade
		# The sync (calibration_recorded) reached the bench before its own reply.
		if _reveals(bench) != 1 or not "Once-in-a-Sol" in bench._grade_line.text \
				or bench._unit_grade.text != "Unit grade: Once-in-a-Sol":
			return "The calibrator lost the reveal: %s / %s" % [bench._grade_line.text, bench._unit_grade.text]
		GameState.calibration_recorded.emit(GameState.cal_log[-1])
		if _reveals(bench) != 1:
			return "A later sync changed the reveal: " + bench._grade_line.text
		return "")


func test_a_sync_after_the_reply_neither_wipes_nor_repeats_the_reveal() -> String:
	return await _two_benches(true, func(bench: CalBenchUI, _bystander: CalBenchUI) -> String:
		if _reveals(bench) != 1:
			return "The reply alone must show the reveal: " + bench._grade_line.text
		var shown: String = bench._grade_line.text
		GameState.calibration_recorded.connect(bench._grade_changed)
		for times: int in 2:
			GameState.calibration_recorded.emit(GameState.cal_log[-1])
		GameState.calibration_recorded.disconnect(bench._grade_changed)
		if _reveals(bench) != 1 or bench._grade_line.text != shown or not bench._showing_reveal \
				or bench._unit_grade.text != "Unit grade: Once-in-a-Sol":
			return "The sync wiped or repeated the reveal: %s" % bench._grade_line.text
		return "")


func test_a_bystander_with_the_instrument_open_sees_the_grade_and_no_reveal() -> String:
	for sync_after: bool in [false, true]:
		var why: String = await _two_benches(sync_after, func(_bench: CalBenchUI, bystander: CalBenchUI) -> String:
			if sync_after:
				GameState.calibration_recorded.emit(GameState.cal_log[-1])
			if bystander._unit_grade.text != "Unit grade: Once-in-a-Sol" or not bystander._unit_grade.visible:
				return "The bystander missed the settled grade: " + bystander._unit_grade.text
			if bystander._grade_line.visible or bystander._showing_reveal or "Graded by" in bystander._grade_line.text:
				return "The bystander got a reveal: " + bystander._grade_line.text
			return "")
		if why != "":
			return why
	return ""


const FarmTests: GDScript = preload("res://tests/test_farm_sync.gd")
const SyncPart: GDScript = preload("res://scripts/autoload/FarmSync.gd")


func test_an_old_save_with_a_long_log_loads_as_standard() -> String:
	var helper: RefCounted = FarmTests.new()
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	var gs: Node = helper._make_state()
	var other: Node = helper._make_state()
	gs.lab_gates_kept = gs.all_lab_gate_ids()
	gs.buy_standard("reference_gauge")
	MinigameScore.arm(gs, ID, 80)
	gs.calibrate(ID)
	var book: Dictionary = gs.farm_to_dict()
	var first: Dictionary = book.cal_log[0]
	# The probe's only traceable calibration is the very first record; hundreds of others follow it.
	for count: int in 400:
		var later: Dictionary = first.duplicate(true)
		later.instrument_id = UNITS[count % 5]
		later.traceable = count % 2 == 0
		book.cal_log.append(later)
	for unit: Dictionary in book.sensors.values():
		for key: String in ["first_grade", "graded_by", "graded_name", "overhaul"]:
			unit.erase(key)
	var problem: String = other.farm_from_dict(book)
	if other.cal_log.size() != book.cal_log.size():
		problem += " The long log was cut to %d." % other.cal_log.size()
	var unit: DriftingSensor = other.get_sensor(ID)
	if unit.first_grade != MinigameScore.STANDARD_GRADE or unit.graded_name != "" or unit.graded_by != "" or unit.grade_due():
		problem += " Old calibration: %s by '%s'." % [unit.first_grade, unit.graded_name]
	other.free()
	gs.free()
	GameClock.elapsed_days = held
	return problem


func test_a_partial_sync_lands_the_grade_with_its_log_entry() -> String:
	var helper: RefCounted = FarmTests.new()
	return helper._as_guest(func(host: Node, guest: Node, bytes: PackedByteArray) -> String:
		FarmCommands.guest = false
		host.local_player_id = "player_1"
		guest.local_player_id = "player_2"
		var sensor: DriftingSensor = host.get_sensor(ID)
		sensor.first_grade = MinigameScore.UNGRADED
		sensor.graded_by = ""
		sensor.graded_name = ""
		host.get_sensor(ID).cal_due_day = 1000
		var full: PackedByteArray = SyncPart.capture(host)
		FarmCommands.guest = true
		var problem: String = SyncPart.join(full, guest)
		FarmCommands.guest = false
		if problem != "" or not guest.get_sensor(ID).grade_due():
			return "The guest should start ungraded. " + problem
		var had: Dictionary = SyncPart.marks_of(SyncPart.snapshot(host))
		var logged: int = guest.cal_log.size()
		MinigameScore.arm(host, ID, 98)
		var answer: Dictionary = host.calibrate_at_bench(ID, "player_1")
		var taken: Dictionary = SyncPart.snapshot(host)
		var again: Array[String] = []
		var part: PackedByteArray = SyncPart.part(taken, SyncPart.marks_of(taken), had, again, host)
		var heard: Array = []
		guest.calibration_recorded.connect(func(record: Dictionary) -> void: heard.append(record))
		FarmCommands.guest = true
		problem = SyncPart.update_part(part, guest)
		var landed: DriftingSensor = guest.get_sensor(ID)
		if problem != "" or guest.cal_log.size() != logged + 1 or heard.size() != 1:
			return "The part did not land: %s (%d logged, %d heard)" % [problem, guest.cal_log.size() - logged, heard.size()]
		if landed.first_grade != answer.unit_grade or landed.first_grade == MinigameScore.STANDARD_GRADE \
				or landed.graded_by != "player_1" or landed.graded_name != host.get_sensor(ID).graded_name or landed.grade_due():
			return "Wrong grade from the part: %s by '%s' (%s)" % [landed.first_grade, landed.graded_by, answer.get("unit_grade")]
		if heard[0].has("unit_grade") or var_to_str(taken.cal_log).contains("graded_name"):
			return "Reveal data travelled in the synced log: %s" % [heard[0]]
		return "")
