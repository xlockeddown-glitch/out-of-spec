extends RefCounted
## Form T-4: when it comes, the signatures, the as-found, 05:40, the night bench, Dispatch and saves.

const First: GDScript = preload("res://tests/test_claim_case.gd")
const HOST: String = GameState.HOST_PLAYER_ID

var _first: First = First.new()


func _with_farm(body: Callable) -> String:
	return _first._with_farm(func(farm: Node, _walkers: Node) -> String:
		var held: Array[String] = CoopSession.players.duplicate()
		CoopSession.players.clear()
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		var out: String = body.call(farm)
		CoopSession.players.assign(held)
		return out)


## A farm whose first export went up on `export_day`, in the Accredited band.
static func exported(farm: Node, export_day: int) -> void:
	farm.quest_state[TransferCase.AFTER] = { "accepted": export_day, "steps_done": ["export"], "base": {}, "shown": {}, "players": [], "done": export_day }
	farm.credibility = 100


## Ends the day as the clock does, and gives the lines it posted.
static func sleep(farm: Node, nights: int = 1) -> Array[String]:
	var from: int = farm.phone_count
	for i: int in nights:
		var step: float = floorf(GameClock.elapsed_days) + 1.0 - GameClock.elapsed_days
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0
		farm._on_time_advanced(step)
		farm._on_day_started(GameClock.get_day_index())
	return lines_since(farm, from)


static func lines_since(farm: Node, from: int) -> Array[String]:
	var out: Array[String] = []
	out.assign(farm.phone_log.slice(maxi(farm.phone_log.size() - (farm.phone_count - from), 0)))
	return out


static func set_day(day: int, hour: float = 8.0) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, hour)


## Puts the farm at `stage` by playing the steps before it. The clock ends on that stage's day.
static func reach(farm: Node, stage: String) -> String:
	set_day(9)
	exported(farm, 7)
	sleep(farm, 2)
	for step: Array in [["draft", &"transfer_sign", []], ["signed", &"", []], ["case", &"transfer_read", ["ice"]],
			["case", &"transfer_read", ["gallium"]], ["case", &"transfer_call", ["in"]], ["certified", &"", []], ["arrived", &"transfer_kettle", []]]:
		if stage == farm.transfer_stage:
			return ""
		if farm.transfer_stage != step[0]:
			return "Expected %s, the farm is at '%s'." % [step[0], farm.transfer_stage]
		if step[1] == &"":
			for i: int in 6:
				if farm.transfer_stage == step[0]:
					sleep(farm)
			continue
		var answer: Dictionary = farm.callv(step[1], step[2])
		if not answer.ok:
			return "%s: %s" % [step, answer.line]
	return "" if stage == farm.transfer_stage else "Never got to %s." % stage


func _reload(farm: Node, change: Callable = Callable()) -> String:
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	if change.is_valid():
		change.call(saved)
	return farm.farm_from_dict(saved)


func _quest(farm: Node) -> Dictionary:
	return farm.quest_state.get(TransferCase.QUEST, {})


# --- When it comes ------------------------------------------------------------

func test_it_comes_on_the_first_morning_after_the_audit_that_follows_the_export() -> String:
	return _with_farm(func(farm: Node) -> String:
		set_day(4)
		sleep(farm)  # The day 5 audit is held before the export goes up.
		if farm.audit_log.is_empty() or int(farm.audit_log[-1].day) != 5:
			return "Day 5 should hold an audit."
		exported(farm, 5)
		for day: int in range(6, 11):
			sleep(farm)
			if farm.transfer_stage != "" or not _quest(farm).is_empty():
				return "Nothing should come on day %d." % day
		var said: Array[String] = sleep(farm)
		if farm.transfer_stage != "draft" or _quest(farm).is_empty():
			return "It should come on day 11."
		return "" if said.any(func(text: String) -> bool: return text.contains("Attachment sent in error")) else "The offer isn't on the phone: %s" % [said])


func test_no_export_no_form() -> String:
	return _with_farm(func(farm: Node) -> String:
		set_day(4)
		farm.credibility = 100
		sleep(farm, 8)
		return "" if farm.transfer_stage == "" and _quest(farm).is_empty() else "It came with no export.")


## An older save, exported long ago, has no transfer_state: the form comes the next morning.
func test_an_old_save_gets_it_the_next_morning() -> String:
	return _with_farm(func(farm: Node) -> String:
		set_day(4)
		exported(farm, 2)
		sleep(farm, 3)
		farm.quest_state.erase(TransferCase.QUEST)
		var why: String = _reload(farm, func(saved: Dictionary) -> void: saved.erase("transfer_state"))
		if why != "" or farm.transfer_state != {} or farm.transfer_stage != "":
			return "The old save should load with no form: %s" % why
		sleep(farm)
		return "" if farm.transfer_stage == "draft" and not _quest(farm).is_empty() else "It should come the next morning.")


# --- The form -----------------------------------------------------------------

func test_it_needs_the_accredited_band() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = reach(farm, "draft")
		if why != "":
			return why
		var needed: int = farm._band_index_named(TransferCase.BAND)
		if needed >= farm._cred_bands().size():
			return "economy.json has no band called %s." % TransferCase.BAND
		var least: int = int(farm._cred_bands()[needed].min_points)
		farm.credibility = least - 1
		var answer: Dictionary = farm.transfer_sign()
		if answer.ok or not answer.line.contains(farm.credibility_text()) or not farm.transfer_state.signed.is_empty():
			return "One point short should be refused, with the band: %s" % answer
		farm.credibility = least
		return "" if farm.transfer_sign().ok and farm.transfer_stage == "signed" else "At the band it should sign.")


func test_every_player_here_signs() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = reach(farm, "draft")
		if why != "":
			return why
		CoopSession.players.assign([HOST, "player_2", "player_3"])
		farm.transfer_sign()
		farm.transfer_sign()
		if farm.transfer_state.signed != [HOST] or farm.transfer_stage != "draft":
			return "One name, once, and still open: %s" % farm.transfer_state
		for who: String in ["", farm.MANAGER_ID, "player_9"]:
			if TransferCase.sign_form(farm, who).ok:
				return "'%s' is no player here." % who
		farm.transfer_sign("player_2")
		if farm.transfer_stage != "draft" or TransferCase.unsigned(farm) != ["player_3"]:
			return "It should wait for player_3."
		# player_3 leaves without signing: the next moment of the clock files it.
		CoopSession.players.assign([HOST, "player_2"])
		farm._on_time_advanced(0.001)
		return "" if farm.transfer_stage == "signed" else "A player who left should hold nothing up.")


# --- The thermometer ----------------------------------------------------------

## The sums done by hand: k = 2, U = 2 * sqrt((0.01/sqrt(12))^2 + 0.002^2 + 0.002^2) = 0.0081, up to 0.009.
func test_the_as_found_sums() -> String:
	var state: Dictionary = { "reads": { "ice": TransferCase.reading_at("ice"), "gallium": TransferCase.reading_at("gallium") } }
	if not is_equal_approx(state.reads.ice, 0.02) or not is_equal_approx(state.reads.gallium, 29.78):
		return "It should read 0.02 and 29.78: %s" % state
	if absf(TransferCase.error_of("gallium", 29.78) - 0.0154) > 1e-6 or not is_equal_approx(TransferCase.point_value("gallium"), 29.7646):
		return "The error is the reading less the fixed point."
	if not is_equal_approx(TransferCase.uncertainty("ice"), 0.009) or not is_equal_approx(TransferCase.uncertainty("gallium"), 0.008):
		return "U: %s, %s" % [TransferCase.uncertainty("ice"), TransferCase.uncertainty("gallium")]
	var found: Dictionary = TransferCase.verdict(state)
	if not is_equal_approx(found.worst, 0.02) or absf(found.limit - sqrt(0.05 * 0.05 - 0.009 * 0.009)) > 1e-9 or absf(found.tur - 0.05 / 0.009) > 1e-9:
		return "The verdict's numbers: %s" % found
	if found.result != CalUncertainty.PASS or found.tur < CalUncertainty.tur_clean():
		return "It held: a pass with TUR over 4:1."
	# The guard band decides, not the bare limit.
	for row: Array in [[0.049, CalUncertainty.PASS], [0.05, CalUncertainty.INDETERMINATE], [-0.05, CalUncertainty.INDETERMINATE], [0.06, CalUncertainty.FAIL]]:
		var result: String = TransferCase.verdict({ "reads": { "ice": row[0], "gallium": 29.7646 } }).result
		if result != row[1]:
			return "%s °C should be %s, not %s." % [row[0], row[1], result]
	return "" if TransferCase.verdict({ "reads": { "ice": 0.02 } }).is_empty() else "One point is no verdict."


func test_the_case_is_read_before_it_is_judged() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = reach(farm, "case")
		if why != "":
			return why
		if farm.transfer_call("in").ok:
			return "No verdict before the readings."
		var before: float = GameClock.elapsed_days
		if not farm.transfer_read("ice").ok or farm.transfer_call("in").ok or farm.transfer_read("boil").ok:
			return "One point isn't both, and there's no boil point."
		farm.transfer_read("ice")
		farm.transfer_read("gallium")
		# The clock is this test's: GameClock moved it once for each point, not for the repeat.
		if absf((GameClock.elapsed_days - before) * 24.0 - 2.0 * TransferCase.num("HOURS")) > 0.001:
			return "Two readings take their bench time once each."
		for wrong: String in ["unsure", "out", "", "maybe"]:
			var answer: Dictionary = farm.transfer_call(wrong)
			if answer.ok or farm.transfer_stage != "case" or not answer.line.contains("0.049"):
				return "'%s' is wrong and costs nothing: %s" % [wrong, answer]
		var from: int = farm.phone_count
		if not farm.transfer_call("in").ok or farm.transfer_stage != "certified":
			return "It's in tolerance."
		var said: Array[String] = lines_since(farm, from)
		return "" if said.any(func(text: String) -> bool: return text == "Reference thermometer OB-1: as-found +0.02 °C. It was still in tolerance after 6 years, so it can go longer between calibrations.") else "The phone should say it plainly: %s" % [said])


# --- 05:40 ----------------------------------------------------------------------

func test_she_comes_at_0540_on_the_night_before_the_next_audit() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = reach(farm, "certified")
		if why != "":
			return why
		var audit: int = farm.next_audit_day(GameClock.get_day_index())
		if farm.transfer_state.arrive_day != audit:
			return "She comes for the day %d audit." % audit
		set_day(audit - 1, 5.65)
		farm._on_time_advanced(0.001)
		if farm.transfer_stage != "certified" or farm.transfer_kettle().ok:
			return "Not before 05:40."
		var from: int = farm.phone_count
		set_day(audit - 1, 5.67)
		farm._on_time_advanced(0.001)
		if farm.transfer_stage != "arrived" or lines_since(farm, from).filter(func(t: String) -> bool: return t.contains("bench light")).size() != 1:
			return "At 05:40 the light is on, said once."
		return "" if (farm.audit_log[-1].day as int) < audit else "She is there before Vance.")


## Slept through, or several days skipped at once: she is there either way, and the light is the last word.
func test_sleeping_through_it_misses_nothing() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = reach(farm, "certified")
		if why != "":
			return why
		var said: Array[String] = sleep(farm, farm.transfer_state.arrive_day - GameClock.get_day_index())
		if farm.transfer_stage != "arrived" or said[-1] != TransferCase.line("light_since"):
			return "She should be there, and the light said last: %s" % [said]
		sleep(farm, 7)
		if farm.transfer_stage != "arrived":
			return "She waits for the kettle."
		return "" if farm.transfer_kettle().ok and farm.transfer_stage == "resident" else "The kettle should still go on.")


func test_the_kettle_ends_it_once_and_pays_once() -> String:
	for grace: bool in [true, false]:
		var why: String = _with_farm(func(farm: Node) -> String:
			var problem: String = reach(farm, "arrived")
			if problem != "":
				return problem
			farm.audit_grace_used = grace
			var points: int = (farm.quest_points.get(HOST, {}) as Dictionary).size()
			var said: String = farm.transfer_kettle().line
			if said != TransferCase.line("kettle_grace" if grace else "kettle_plain"):
				return "With the grace %s she says: %s" % [grace, said]
			if int(_quest(farm).get("done", -1)) < 0 or (farm.quest_points[HOST] as Dictionary).size() != points + 1:
				return "The quest should be done and paid."
			if farm.transfer_kettle().ok:
				return "Once is enough."
			var paid: Dictionary = farm.quest_points.duplicate(true)
			sleep(farm, 3)
			return "" if farm.quest_points == paid else "It paid twice.")
		if why != "":
			return why
	return ""


## Without the first night there is nothing for her to have moved, and no line may say so.
func test_nobody_mentions_the_ring() -> String:
	var all: String = FileAccess.get_file_as_string("res://data/form_t4.json")
	var data: Dictionary = JSON.parse_string(all)
	data.erase("_note")
	var words: String = JSON.stringify(data).to_lower()
	for word: String in ["mug ring", "the ring", "that night", "first audit", "coffee"]:
		if words.contains(word):
			return "A line says '%s'." % word
	return "" if not (data.kettle_plain as String).contains("moved") else "The plain line may not say she knows the bench."


# --- The night bench --------------------------------------------------------------

func _resident(body: Callable) -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = reach(farm, "resident")
		if why != "":
			return why
		# Every standard in date, every unit freshly done: each test then spoils one.
		for id: String in farm.standard_ids() + farm.unit_ids():
			farm.get_sensor(id).cal_due_day = GameClock.get_day_index() + 40
		return body.call(farm))


static func _overdue(farm: Node, id: String) -> void:
	farm.get_sensor(id).cal_due_day = GameClock.get_day_index() - 2


func test_one_overdue_instrument_is_done_by_morning() -> String:
	return _resident(func(farm: Node) -> String:
		var ids: Array[String] = TransferCase.overdue(farm)
		if not ids.is_empty():
			return "Nothing is overdue yet: %s" % [ids]
		var id: String = farm.HYGROMETER_ID
		if farm.transfer_leave_out(id).ok:
			return "One in date is no work for a night bench."
		_overdue(farm, id)
		_overdue(farm, farm.STEERING_ID)
		if TransferCase.overdue(farm) != farm.unit_ids().filter(func(one: String) -> bool: return one in [id, farm.STEERING_ID]):
			return "Both are overdue: %s" % [TransferCase.overdue(farm)]
		farm.get_sensor(id).error = farm.get_sensor(id).mpe * 0.4
		farm.transfer_leave_out(farm.STEERING_ID)
		if not farm.transfer_leave_out(id).ok or farm.transfer_state.tonight != id:
			return "The last one left out is tonight's."
		var trust: int = farm.credibility
		var skills: Dictionary = farm.player_skill_xp.duplicate(true)
		var rows: int = farm.cal_log.size()
		var said: Array[String] = sleep(farm)
		if farm.cal_log.size() != rows + 1 or farm.transfer_state.tonight != "" or farm.transfer_state.nights != 1:
			return "One night is one calibration: %s" % [said]
		var row: Dictionary = farm.cal_log[-1]
		if row.instrument_id != id or row.performed_by != farm.MANAGER_ID or row.cal_initials != "OB" or not row.traceable or row.standard_id == "":
			return "Her row should be traceable, under OB: %s" % row
		if row.on_time or row.interval_days != row.previous_interval_days:
			return "A late pass keeps its interval: %s" % row
		if farm.get_sensor(id).is_overdue(GameClock.get_day_index()) or not farm.traceability_chain(id).traceable:
			return "It should be in date with a clean chain."
		if not farm.get_sensor(farm.STEERING_ID).is_overdue(GameClock.get_day_index()):
			return "The other one was not left out."
		if farm.credibility < trust or farm.player_skill_xp != skills:
			return "Her work gives no player XP and costs no trust."
		return "" if said.any(func(t: String) -> bool: return t.contains("done. As-left in your log. O.")) else "Her note: %s" % [said])


func test_a_bad_standard_stops_her_too() -> String:
	return _resident(func(farm: Node) -> String:
		var id: String = farm.HYGROMETER_ID
		var standard: String = farm.get_sensor(id).calibrated_by
		_overdue(farm, id)
		_overdue(farm, standard)
		var answer: Dictionary = farm.transfer_leave_out(id)
		if answer.ok or not answer.line.contains("overdue"):
			return "An overdue standard proves nothing: %s" % answer
		# In date when it was left out, overdue by the time she looks.
		farm.get_sensor(standard).cal_due_day = GameClock.get_day_index()
		if not farm.transfer_leave_out(id).ok:
			return "In date today, it may be left out."
		var rows: int = farm.cal_log.size()
		var said: Array[String] = sleep(farm)
		if farm.cal_log.size() != rows or farm.transfer_state.nights != 0:
			return "She calibrates nothing against an overdue standard."
		return "" if said.any(func(t: String) -> bool: return t.contains("not done") and t.contains("overdue")) else "She should say why: %s" % [said])


## Inside the limit and past the guard band: she says that it is too close to call.
func test_a_close_one_is_not_called_done() -> String:
	return _resident(func(farm: Node) -> String:
		var id: String = farm.HYGROMETER_ID
		_overdue(farm, id)
		var sensor: DriftingSensor = farm.get_sensor(id)
		sensor.error = sensor.mpe * 0.999 + farm.get_sensor(sensor.calibrated_by).error * sensor.standard_sensitivity
		farm.transfer_leave_out(id)
		var said: Array[String] = TransferCase.dawn(farm, GameClock.get_day_index())  # No drift overnight.
		if farm.cal_log[-1].result != CalUncertainty.INDETERMINATE:
			return "The test needs an indeterminate row: %s" % farm.cal_log[-1]
		return "" if said.any(func(t: String) -> bool: return t.contains("too close to it to call")) else "%s" % [said])


func test_what_is_out_of_tolerance_is_said() -> String:
	return _resident(func(farm: Node) -> String:
		var id: String = farm.HYGROMETER_ID
		_overdue(farm, id)
		farm.get_sensor(id).error = farm.get_sensor(id).mpe * 3.0
		farm.transfer_leave_out(id)
		var said: Array[String] = sleep(farm)
		return "" if said.any(func(t: String) -> bool: return t.contains("out of tolerance, so look at what it measured")) and not farm.cal_log[-1].as_found_in_tolerance else "An as-found that failed must be said: %s" % [said])


## It is no second grace: an audit finds whatever was not left out.
func test_it_does_nothing_at_audit_time() -> String:
	return _resident(func(farm: Node) -> String:
		farm.audit_grace_used = true
		set_day(farm.next_audit_day(GameClock.get_day_index()) - 1)
		for id: String in farm.standard_ids() + farm.unit_ids():
			farm.get_sensor(id).cal_due_day = GameClock.get_day_index() + 40
		_overdue(farm, farm.HYGROMETER_ID)
		sleep(farm)
		var report: Dictionary = farm.audit_log[-1]
		if report.day != GameClock.get_day_index() or report.passed or report.get("warning", false):
			return "The overdue one she wasn't given should be fined: %s" % report
		return "" if farm.transfer_state.nights == 0 else "She did what nobody asked.")


func test_the_bench_takes_back_and_refuses() -> String:
	return _resident(func(farm: Node) -> String:
		for id: String in [farm.FUEL_GAUGE_ID, farm.PUMP_METER_ID]:
			if farm.get_sensor(id) != null:
				_overdue(farm, id)
				if farm.transfer_leave_out(id).ok or id in TransferCase.overdue(farm):
					return "%s is proved where it stands." % id
		if farm.transfer_leave_out("no_such_thing").ok or farm.transfer_leave_out("").ok or farm.transfer_leave_out(farm.standard_ids()[0]).ok:
			return "No such unit, nothing to take back, and no standards."
		_overdue(farm, farm.HYGROMETER_ID)
		farm.transfer_leave_out(farm.HYGROMETER_ID)
		farm.transfer_leave_out("")
		var rows: int = farm.cal_log.size()
		sleep(farm)
		if farm.cal_log.size() != rows:
			return "It was taken back."
		farm.transfer_leave_out(farm.HYGROMETER_ID)
		farm.calibrate(farm.HYGROMETER_ID)
		rows = farm.cal_log.size()
		var said: Array[String] = sleep(farm)
		return "" if farm.cal_log.size() == rows and said.any(func(t: String) -> bool: return t.contains("was in date when I got to it")) else "Already done by a player: nothing to do. %s" % [said])


# --- Dispatch without her -------------------------------------------------------

func test_dispatch_is_automated_only_once_she_lives_here() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = reach(farm, "arrived")
		if why != "":
			return why
		var cases: Dictionary = {
			"[Odalys Brandt, BNH Dispatch] Recall in 2 hours. Warmly, Dispatch.": "[BNH Dispatch (automated)] Recall in 2 hours. Regards, Dispatch (automated).",
			"DAY 12  [BNH Compliance] Smile. Warmly, Dispatch.": "DAY 12  [BNH Compliance] Smile. Regards, Dispatch (automated).",
			"ODALYS: Nicely done. Warmly, Dispatch.": "ODALYS: Nicely done. O.",
			"BRAM: It says \"Warmly, Dispatch.\" I'm framing it.": "BRAM: It says \"Warmly, Dispatch.\" I'm framing it.",
		}
		for text: String in cases:
			farm.post_phone(text)
			if farm.phone_log[-1] != text:
				return "Not before the kettle: %s" % farm.phone_log[-1]
		farm.transfer_kettle()
		for text: String in cases:
			farm.post_phone(text)
			if farm.phone_log[-1] != cases[text]:
				return "Now it should read: %s, not %s" % [cases[text], farm.phone_log[-1]]
		# The evening before an audit the machine sends its reminder, a different one each time.
		var seen: Dictionary = {}
		for i: int in 10:
			for text: String in sleep(farm):
				if text.contains("[TIME_OF_DAY]") or text.contains("1 (one) reminder"):
					seen[text] = GameClock.get_day_index()
					if farm.next_audit_day(GameClock.get_day_index()) != GameClock.get_day_index() + 1:
						return "The reminder is for the day before an audit."
		return "" if seen.size() == 2 else "Two audits, two different reminders: %s" % seen)


## The log hides a quest's done line when a scene reloads, whichever way she signed it.
func test_her_signed_lines_are_not_replayed() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = reach(farm, "arrived")
		if why != "":
			return why
		var line: String = ""
		for notice: String in QuestEngine.dialogue_notices():
			if notice.begins_with("ODALYS:") and notice.contains(TransferCase.SIGN_OFF):
				line = notice
		if line == "":
			return "No quest line of hers has the old sign-off: check this test."
		for resident: bool in [false, true]:
			if resident:
				farm.transfer_kettle()
			farm.post_phone(line)
			farm.phone_mark_shown(farm.phone_count)
			if farm.phone_log[-1].ends_with("O.") != resident or farm.phone_log[-1] in farm.phone_replay_lines(6):
				return "Resident %s, it is replayed: %s" % [resident, farm.phone_log[-1]]
		return "")


## Lines shown without the phone log are signed the same way.
func test_the_tunnel_lines_are_signed_the_same() -> String:
	var held: Dictionary = GameState.transfer_state
	GameState.transfer_state = {}
	var before: String = TunnelRecall.text("closed_text")
	GameState.transfer_state = TransferCase.begin().merged({ "stage": "resident" }, true)
	var after: String = TunnelRecall.text("closed_text")
	GameState.transfer_state = held
	return "" if before.begins_with(TransferCase.SENDER) and after.begins_with(TransferCase.line("auto_sender")) and after.ends_with(TransferCase.line("auto_sign")) else "%s / %s" % [before, after]


func test_the_lab_99_mug_changes_only_its_words() -> String:
	for here: bool in [false, true]:
		var why: String = _with_farm(func(farm: Node) -> String:
			var problem: String = reach(farm, "resident" if here else "certified")
			if problem != "":
				return problem
			farm.give_lab_xp(farm.xp_for_level(99) * 2)
			farm._deliver_odalys_mug_if_due()
			if not farm.odalys_mug_sent:
				return "Lab 99 should send the mug."
			var wanted: String = TransferCase.line("mug_phone") if here else Cosmetics.ODALYS_MUG_PHONE
			return "" if wanted in farm.phone_log else "Here %s, the phone should say: %s" % [here, wanted])
		if why != "":
			return why
	return ""


# --- Saves ----------------------------------------------------------------------

## Saved and loaded at every stage, and played on from there.
func test_save_and_load_at_every_stage() -> String:
	for stage: String in TransferCase.STAGES:
		var why: String = _with_farm(func(farm: Node) -> String:
			var problem: String = reach(farm, stage)
			if problem != "":
				return problem
			if stage == "case":
				farm.transfer_read("ice")
			var before: Dictionary = farm.transfer_state.duplicate(true)
			problem = _reload(farm)
			if problem != "" or farm.transfer_state != before or farm.transfer_stage != stage:
				return "At %s: %s %s" % [stage, problem, farm.transfer_state]
			match stage:
				"draft":
					return "" if farm.transfer_sign().ok else "It should sign after a load."
				"case":
					return "" if farm.transfer_read("gallium").ok and farm.transfer_call("in").ok else "It should go on from one reading."
				"certified":
					sleep(farm, 5)
					return "" if farm.transfer_stage == "arrived" else "She should still come."
			return "")
		if why != "":
			return why
	return ""


func test_a_broken_save_is_refused() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = reach(farm, "resident")
		if why != "":
			return why
		var good: Dictionary = farm.transfer_state
		if TransferCase.problem(good) != "" or TransferCase.problem({}) != "" or TransferCase.problem(TransferCase.begin()) != "":
			return "These are fine."
		var bad: Array = [[], { "stage": "draft" }]
		for change: Array in [["stage", "gone"], ["signed", "me"], ["signed", [7]], ["signed", []], ["signed_day", 1.5], ["arrive_day", -4],
				["reads", { "ice": 0.02 }], ["reads", { "ice": NAN, "gallium": 29.78 }], ["reads", { "ice": 0.0, "boil": 99.0 }], ["tonight", 3], ["nights", -9]]:
			var copy: Dictionary = good.duplicate(true)
			copy[change[0]] = change[1]
			bad.append(copy)
		for one: Variant in bad:
			if TransferCase.problem(one) == "":
				return "This should be refused: %s" % [one]
			if _reload(farm, func(saved: Dictionary) -> void: saved.transfer_state = one) == "":
				return "The farm took it: %s" % [one]
		return "" if farm.transfer_state == good else "A refused save changes nothing.")


func test_the_shipped_quest_is_right() -> String:
	var quest: Dictionary = DataManager.get_record(QuestEngine.TABLE, TransferCase.QUEST, QuestEngine.SECTION)
	if quest.is_empty() or QuestEngine.data_problem(quest) != "":
		return "The quest: %s" % QuestEngine.data_problem(quest)
	if quest.gates.get("quest_done", "") != TransferCase.AFTER:
		return "It follows the first export."
	for step: Dictionary in quest.steps:
		for stage: String in step["is"]:
			if stage not in TransferCase.STAGES:
				return "Step %s names no stage: %s" % [step.id, stage]
	return ""


func test_no_reminder_of_an_audit_under_the_compliance_sign() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = reach(farm, "arrived")
		if why != "":
			return why
		farm.transfer_kettle()
		farm.burrow_end_state["sign"] = GameClock.get_day_index()
		var said: Array[String] = sleep(farm, 10)
		for text: String in said:
			if text.contains("[TIME_OF_DAY]") or text.contains("1 (one) reminder"):
				return "No audit comes: %s" % text
		return "")
