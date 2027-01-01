extends RefCounted
## The reliability page (Reliability, ReliabilityUI): its mathematics against known answers and against
## a slow count, which records it counts, and that it says nothing it can't know.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const SCALE: String = "field_hanging_scale"
const HYGRO: String = "hygrometer"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## A calibration on time, after `days` of an interval of `interval`, that found `share` of an MPE of 5.
static func _record(share: float, days: int = 5, interval: int = 5, changes: Dictionary = {}) -> Dictionary:
	var limit: float = sqrt(25.0 - 0.8 * 0.8)
	var record: Dictionary = {
		"instrument_id": HYGRO, "mpe": 5.0, "as_found": share * 5.0, "as_found_in_tolerance": absf(share) <= 1.0, "as_left": 0.1,
		"day": 9, "due_day": 14, "on_time": true, "half_run": true, "interval_evidence": true, "days_in_service": days,
		"previous_interval_days": interval, "interval_days": interval + 2, "standard_id": "humidity_generator", "standard_uncertainty": 0.8,
		"tur": 6.25, "acceptance_limit": limit, "result": CalUncertainty.classify(share * 5.0, 5.0, limit), "traceable": true,
		"standard_certificate": "OIRM-0002", "suspect": false }
	record.merge(changes, true)
	return record


static func _log(records: Array) -> Array[Dictionary]:
	var log: Array[Dictionary] = []
	log.assign(records)
	return log


static func _times(count: int, record: Dictionary) -> Array:
	return range(count).map(func(_i: int) -> Dictionary: return record.duplicate())


static func _off(got: float, want: float, by: float) -> bool:
	return absf(got - want) > by


# --- The mathematics --------------------------------------------------------------------

func test_the_normal_distribution() -> String:
	for pair: Array in [[0.0, 0.5], [1.0, 0.8413447], [-1.0, 0.1586553], [1.959964, 0.975], [-3.0, 0.0013499]]:
		if _off(Reliability.normal(pair[0]), pair[1], 1e-6):
			return "At %s: %s, want %s." % [pair[0], Reliability.normal(pair[0]), pair[1]]
	return ""


## Known answers that can be worked out by hand: with no failure in n the lower limit is 0.05^(1/n),
## and 59 is the fewest without a failure that shows 95 % with 95 % confidence on one side.
func test_the_binomial_limits() -> String:
	for n: int in [1, 5, 10, 59, 400]:
		var ends: Array[float] = Reliability.limits(n, n)
		if _off(ends[0], pow(0.05, 1.0 / n), 1e-9) or ends[1] != 1.0:
			return "%d of %d: %s" % [n, n, ends]
		ends = Reliability.limits(0, n)
		if ends[0] != 0.0 or _off(ends[1], 1.0 - pow(0.05, 1.0 / n), 1e-9):
			return "0 of %d: %s" % [n, ends]
	if Reliability.limits(58, 58)[0] >= 0.95 or Reliability.limits(59, 59)[0] <= 0.95:
		return "58 is one too few, 59 is enough."
	# Each limit is the reliability at which so good, or so bad, a count is a 5 % chance: counted out in full.
	for pair: Array in [[6, 10], [14, 20], [26, 27]]:
		var passed: int = pair[0]
		var count: int = pair[1]
		var ends: Array[float] = Reliability.limits(passed, count)
		var as_good: float = 0.0
		var as_bad: float = 0.0
		for i: int in count + 1:
			var ways: float = 1.0
			for j: int in i:
				ways *= float(count - j) / float(j + 1)
			if i >= passed:
				as_good += ways * pow(ends[0], i) * pow(1.0 - ends[0], count - i)
			if i <= passed:
				as_bad += ways * pow(ends[1], i) * pow(1.0 - ends[1], count - i)
		if _off(as_good, 0.05, 1e-6) or _off(as_bad, 0.05, 1e-6):
			return "%d of %d: %s gives %s and %s." % [passed, count, ends, as_good, as_bad]
	var many: Array[float] = Reliability.limits(900, 1000)
	return "" if many[0] > 0.88 and many[0] < 0.9 and many[1] > 0.9 and many[1] < 0.92 else "A long log: %s" % [many]


## The slow way: throw a true error and a measurement, and count the bad ones that pass.
func test_the_false_accept_risk_against_a_simulation() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261222
	for case: Array in [[1.0, 2.0], [0.6, 2.0], [0.6, 4.0]]:
		var sigma: float = case[0]
		var u: float = 1.0 / float(case[1]) / 2.0
		var limit: float = CalUncertainty.acceptance_limit(1.0, 2.0 * u)
		var fooled: int = 0
		var throws: int = 200000
		for i: int in throws:
			var e: float = rng.randfn(0.0, sigma)
			if absf(e) > 1.0 and absf(e + rng.randfn(0.0, u)) <= limit:
				fooled += 1
		var counted: float = float(fooled) / throws
		var got: float = Reliability.false_accept(1.0, limit, sigma, u)
		# Five standard deviations of the count itself.
		if _off(got, counted, 5.0 * sqrt(counted / throws)):
			return "Spread %s, TUR %s: worked out %s, counted %s." % [sigma, case[1], got, counted]
	return ""


func test_the_risk_goes_the_right_way() -> String:
	var at: Callable = func(sigma: float, tur: float, guarded: bool = true) -> float:
		var expanded: float = 1.0 / tur
		return Reliability.false_accept(1.0, CalUncertainty.acceptance_limit(1.0, expanded) if guarded else 1.0, sigma, expanded / 2.0)
	if at.call(0.5, 2.0) <= at.call(0.5, 10.0) or at.call(0.5, 10.0) <= at.call(0.5, 1000.0) or at.call(0.5, 1000.0) > 1e-4:
		return "A better TUR lowers it, to nothing."
	if at.call(0.5, 3.0) >= at.call(0.5, 3.0, false):
		return "A guard band lowers it."
	if at.call(0.15, 3.0) > 1e-6 or at.call(0.3, 3.0) >= at.call(0.6, 3.0):
		return "It is nothing for an instrument that is never far off, and grows with the spread."
	for bad: Array in [[0.0, 1.0, 1.0, 1.0], [1.0, 0.0, 1.0, 1.0], [1.0, 1.0, 0.0, 1.0], [1.0, 1.0, 1.0, 0.0]]:
		if Reliability.false_accept(bad[0], bad[1], bad[2], bad[3]) != 0.0:
			return "Nothing to work out is 0: %s" % [bad]
	return ""


## The errors found hold the measurement's own error too, and that part is taken out once.
func test_the_spread_is_corrected_for_the_measurement() -> String:
	var errors: Array[float] = [3.0, -3.0, 5.0, -5.0, 0.0]
	if _off(Reliability.spread(errors), sqrt(68.0 / 5.0), 1e-9):
		return "About zero, not about their mean: %s" % Reliability.spread(errors)
	if _off(Reliability.true_spread(5.0, 3.0), 4.0, 1e-9) or Reliability.true_spread(1.0, 2.0) != 0.0:
		return "√(5² − 3²) = 4, and never under 0."
	var record: Dictionary = _record(0.4)
	var risk: Dictionary = Reliability.risk_of(record, errors, 0.4)
	if _off(risk["u"], 0.8 / CalUncertainty.coverage_factor(), 1e-9):
		return "The record holds U, and u is U / k: %s" % risk
	if _off(risk["true"], sqrt(13.6 - 0.16), 1e-9) or _off(risk["risk"], Reliability.false_accept(5.0, record["acceptance_limit"], sqrt(13.6 - 0.16), 0.4), 1e-12):
		return "%s" % risk
	return "" if Reliability.risk_of(record, [3.0, 3.0, 3.0, 3.0] as Array[float], 0.4).is_empty() else "Four errors are too few."


## Each error found is corrected for the uncertainty it was found with, not for the newest pass's.
func test_each_measurement_brings_its_own_uncertainty() -> String:
	var k: float = CalUncertainty.coverage_factor()
	var log: Array[Dictionary] = _log(_times(3, _record(0.4, 5, 5, {"standard_uncertainty": 2.0})) + _times(3, _record(0.4)))
	var found: Dictionary = Reliability.of(log, HYGRO, 5)
	if _off(found["noise"], sqrt((4.0 + 0.64) / 2.0) / k, 1e-9):
		return "The RMS of both: %s" % found["noise"]
	var risk: Dictionary = Reliability.risk_of(found["pass"], found["errors"], found["noise"])
	if _off(risk["u"], 0.8 / k, 1e-9) or _off(risk["true"], sqrt(4.0 - 2.32 / (k * k)), 1e-9):
		return "The newest pass keeps its own u: %s" % risk
	return "" if Reliability.of(_log([_record(0.4, 5, 5, {"standard_uncertainty": null})]), HYGRO, 5)["noise"] == 0.0 else "With none on the record nothing is taken out."


# --- The verdicts -----------------------------------------------------------------------

func test_a_verdict_needs_proof() -> String:
	for case: Array in [[4, 4, Reliability.TOO_FEW], [0, 4, Reliability.TOO_FEW], [5, 5, Reliability.GOOD_SO_FAR], [4, 5, Reliability.TOO_FEW],
			[26, 27, Reliability.GOOD_SO_FAR], [6, 10, Reliability.TOO_LONG], [14, 20, Reliability.TOO_LONG], [58, 58, Reliability.GOOD_SO_FAR],
			[59, 59, Reliability.GOOD]]:
		var said: String = Reliability.verdict(case[0], case[1], true)
		if said != case[2]:
			return "%d of %d is %s, not %s." % [case[0], case[1], case[2], said]
	return "" if Reliability.verdict(59, 59, false) == Reliability.COULD_GROW else "With room to grow it could be longer."


func test_what_counts() -> String:
	var log: Array[Dictionary] = _log([_record(0.2), _record(-1.4), _record(0.3, 7, 5, {"on_time": false}), _record(9.0, 5, 5, {"traceable": false}),
		_record(0.1, 5, 5, {"suspect": true}), _record(0.1, 1, 5, {"interval_evidence": false, "half_run": false}),
		_record(0.1, 5, 5, {"interval_evidence": false}), _record(0.1, 5, 5, {"instrument_id": SCALE}), {}, {"instrument_id": HYGRO}])
	var found: Dictionary = Reliability.of(log, HYGRO, 5)
	if found["count"] != 2 or found["passed"] != 1 or found["errors"] != [1.0, -7.0]:
		return "Two on time, one of them in tolerance: %s" % found
	for why: String in Reliability.REASONS:
		if found["left_out"].get(why) != 1:
			return "One is %s: %s" % [why, found["left_out"]]
	return "" if Reliability.of(log, SCALE, 5)["count"] == 1 and Reliability.of(log, "gone", 5)["count"] == 0 else "Each instrument has its own."


## Old intervals prove nothing about today's: a fail after 9 days is not held against 4, nor a pass after 3 counted for 11.
func test_only_use_near_todays_interval_counts_for_the_verdict() -> String:
	var after_nine: Array[Dictionary] = _log(_times(6, _record(1.5, 9, 9)))
	var short: Dictionary = Reliability.of(after_nine, HYGRO, 4)
	if short["near"] != 0 or short["verdict"] != Reliability.TOO_FEW or short["count"] != 6:
		return "Shortened since: %s" % short
	if Reliability.of(after_nine, HYGRO, 9)["verdict"] != Reliability.TOO_LONG:
		return "At 9 days it is too long."
	var after_three: Array[Dictionary] = _log(_times(8, _record(0.1, 3, 5)))
	if Reliability.of(after_three, HYGRO, 11)["near"] != 0 or Reliability.of(after_three, HYGRO, 5)["near"] != 8:
		return "Half of 5 is 3 days, half of 11 is 6."
	if Reliability.of(after_three, HYGRO, 11, true)["near"] != 0:
		return "A short pass without distance evidence counted toward 11 days."
	var parked: Dictionary = _record(0.1, 3, 5, { "half_distance": false })
	var driven: Dictionary = _record(0.1, 1, 5, { "half_distance": true })
	var mixed: Array[Dictionary] = [parked, driven]
	return "" if Reliability.of(mixed, HYGRO, 11, true)["near"] == 1 else "Only the driven gauge covered half the distance."


## The brief's own trap: the page asks for "longer" only while the farm's rule still allows it.
func test_an_interval_at_its_longest_is_not_told_to_grow() -> String:
	var grew: Array = _times(59, _record(0.1))
	if Reliability.of(_log(grew), HYGRO, 5)["verdict"] != Reliability.COULD_GROW:
		return "It still grows."
	grew.append(_record(0.1, 5, 5, {"interval_days": 5}))
	return "" if Reliability.of(_log(grew), HYGRO, 5)["verdict"] == Reliability.GOOD else "The last pass gave no longer one."


# --- The words --------------------------------------------------------------------------

func test_no_number_rounds_over_a_mark() -> String:
	for case: Array in [[199, 200, "99.5 %"], [1999, 2000, "99.95 %"], [5, 5, "100 %"], [26, 27, "96 %"], [19, 20, "95 %"], [189, 200, "94.5 %"], [1899, 2000, "94.95 %"], [0, 5, "0 %"], [1, 400, "0.3 %"]]:
		if Reliability.share_text(case[0], case[1]) != case[2]:
			return "%d of %d: %s, want %s." % [case[0], case[1], Reliability.share_text(case[0], case[1]), case[2]]
	for case: Array in [[0.0, "under 0.01 %"], [0.00291, "0.29 %"], [0.0198, "1.98 %"], [0.02, "2.0 %"], [0.02004, "2.004 %"], [0.031, "3.1 %"]]:
		if Reliability.risk_text(case[0]) != case[1]:
			return "%s: %s, want %s." % [case[0], Reliability.risk_text(case[0]), case[1]]
	return ""


func _with_farm(body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(77)
	var out: Variant = body.call(farm)
	farm.free()
	GameClock.elapsed_days = elapsed
	return out if out is String else "The test stopped early or did not return a String."


static func _row(farm: Node, section: int, id: String = HYGRO) -> Array:
	for row: Dictionary in ReliabilityUI.page(farm)["sections"][section]["rows"]:
		if str(row["cells"][0]).trim_suffix(" *") == farm.instrument_name(id):
			return row["cells"]
	return []


func test_too_few_show_no_figure() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.get_sensor(HYGRO).cal_interval_days = 5
		for count: int in [0, 1, 4]:
			farm.cal_log.assign(_times(count, _record(0.3)))
			if _row(farm, 0)[4] != ReliabilityUI.NOT_ENOUGH or _row(farm, 0)[5] != Reliability.TOO_FEW or _row(farm, 1)[5] != ReliabilityUI.NOT_ENOUGH:
				return "%d records: %s, %s" % [count, _row(farm, 0), _row(farm, 1)]
		farm.cal_log.assign(_times(5, _record(0.3)))
		if _row(farm, 0).slice(2, 7) != ["5 of 5", "5 of 5", "100 % (55 % to 100 %)", Reliability.GOOD_SO_FAR, "None"]:
			return "Five: %s" % [_row(farm, 0)]
		return "" if _row(farm, 1)[5].ends_with(" %") else "Five: %s" % [_row(farm, 1)])


func test_a_bad_interval_is_named_first() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.get_sensor(HYGRO).cal_interval_days = 5
		farm.cal_log.assign(_times(6, _record(0.3)) + _times(4, _record(1.3)))
		var page: Dictionary = ReliabilityUI.page(farm)
		if not (ReliabilityUI.LONG % farm.instrument_name(HYGRO)) in page["note"]:
			return page["note"]
		var first: Dictionary = page["sections"][0]["rows"][0]
		if first["cells"][0] != farm.instrument_name(HYGRO) or first["cells"][5] != Reliability.TOO_LONG or first["cells"][4] != "60 % (30 % to 85 %)":
			return "%s" % first
		return "" if page["sections"][0]["rows"].size() == farm.unit_ids().size() else "Every instrument in service has a row.")


## A true error nobody has measured since never shows, and the page changes nothing on the farm.
func test_the_page_only_reads_the_records() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.cal_log.assign(_times(7, _record(0.3)))
		var before: String = str(ReliabilityUI.page(farm))
		var kept: String = str(farm.farm_to_dict())
		ReliabilityUI.page(farm)
		if str(farm.farm_to_dict()) != kept:
			return "Reading the page changed the farm."
		for id: String in farm.unit_ids():
			farm.get_sensor(id).error = farm.get_sensor(id).mpe * 1.7
		return "" if str(ReliabilityUI.page(farm)) == before else "The page follows an error nobody has found.")


func test_a_guest_reads_the_same_page() -> String:
	return _with_farm(func(host: Node) -> String:
		for i: int in 6:
			host.get_sensor(HYGRO).error = 1.0 + i
			GameClock.elapsed_days = GameClock.elapsed_at_hour(6 + 3 * i, 12.0)
			host.calibrate(HYGRO, host.local_player_id)
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		FarmCommands.guest = true
		var problem: String = FarmSync.join(FarmSync.capture(host), guest)
		FarmCommands.guest = false
		if problem == "" and str(ReliabilityUI.page(guest)) != str(ReliabilityUI.page(host)):
			problem = "The guest reads %s, the host %s." % [ReliabilityUI.page(guest), ReliabilityUI.page(host)]
		if problem == "" and _row(host, 0)[2] == "None":
			problem = "Setup: nothing was counted. %s" % [_row(host, 0)]
		guest.free()
		return problem)


# --- The panel --------------------------------------------------------------------------

func _press(page: ReliabilityUI, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	page._input(event)


func test_the_menu_opens_it_and_keys_reach_the_end() -> String:
	var held: Dictionary = SaveGame.snapshot().duplicate(true)
	GameState.cal_log.assign(_times(3, _record(0.3)))
	var menu := ActionsMenuUI.new(ActionsMenuUI.PANEL_ACTIONS)
	_tree().root.add_child(menu)
	menu.open()
	for button: Button in menu.buttons():
		if button.get_meta(&"action") == ActionsMenuUI.RELIABILITY:
			button.pressed.emit()
			break
	var page: ReliabilityUI = _tree().get_first_node_in_group(ReliabilityUI.GROUP)
	var problem: String = "The menu's row opens the page over a closed menu."
	if page != null and not menu.visible:
		problem = await _walk(page)
		if is_instance_valid(page):
			page.close()
	await _tree().process_frame
	menu.free()
	if problem == "" and RoverController.input_blocked:
		problem = "Closed, it frees the rover."
	RoverController.input_blocked = false
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func _walk(page: ReliabilityUI) -> String:
	for i: int in 3:
		await _tree().process_frame
	if not RoverController.input_blocked or not page._close.has_focus():
		return "It holds the rover, on CLOSE."
	var room: Vector2 = page._shade.size
	if page._panel.size.x > room.x or page._panel.size.y > room.y:
		return "%s in a window of %s." % [page._panel.size, room]
	for i: int in 200:
		var at: int = page._scroll.scroll_vertical
		_press(page, &"ui_down")
		await _tree().process_frame
		if page._scroll.scroll_vertical == at:
			break
	var last: Control = page._sections.get_child(-1)
	if last.global_position.y + last.size.y > page._scroll.get_global_rect().end.y + 1.0:
		return "Down reaches the end of the last table."
	var at: int = page._scroll.scroll_vertical
	GameState.calibrate(HYGRO, GameState.local_player_id)
	await _tree().process_frame
	if page._scroll.scroll_vertical != at:
		return "A calibration redraws it where it was."
	_press(page, &"ui_cancel")
	return "" if page.is_queued_for_deletion() else "Cancel closes it."


func test_the_gauge_records_distance_before_the_sticker_changes() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		GameClock.elapsed_days = 3.0
		var id: String = farm.FUEL_GAUGE_ID
		var gauge: DriftingSensor = farm.get_sensor(id)
		gauge.cal_interval_days = 5
		gauge.last_cal_day = 1
		gauge.cal_due_day = 6
		var parked: Dictionary = farm.calibrate(id, "", true, 0.0, "", true)
		gauge.usage_since_cal = gauge.distance_limit() / 2.0
		var driven: Dictionary = farm.calibrate(id, "", true, 0.0, "", true)
		if parked.get("half_distance") != false or driven.get("half_distance") != true:
			return "The calibration lost how far the gauge ran."
		return "" if Reliability.of(farm.cal_log, id, 11, true)["near"] == 1 else "Only the drive counts toward 11 days.")
