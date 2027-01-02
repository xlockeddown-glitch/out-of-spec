extends RefCounted
## The Long Recal (story acts, slices 7 and 8): the offer, the order from the top down, the
## standards' trip, the strict audit, the stamp and its jobs, and saves.

const First: GDScript = preload("res://tests/test_claim_case.gd")
const Rules: GDScript = preload("res://tests/test_form_t4.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const HYGRO: String = "hygrometer"
const HUMIDITY: String = "humidity_generator"
const TABLE_ID: String = "rotary_table"
const STEERING: String = "rover_steering_encoder"
const PROBE: String = "soil_probe"
const KIT: String = "gravimetric_kit"
## A day with no regular audit on it or on the next two.
const DAY: int = 41

var _first: First = First.new()


func _with_farm(body: Callable) -> String:
	return _first._with_farm(func(farm: Node, _walkers: Node) -> String:
		var held: Array[String] = CoopSession.players.duplicate()
		CoopSession.players.clear()
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		Rules.set_day(DAY)
		var out: String = body.call(farm)
		CoopSession.players.assign(held)
		return out)


static func today() -> int:
	return GameClock.get_day_index()


## Every instrument calibrated and in date, by real records: the standards by OIRM. The offer it
## got halfway, with half of them still overdue, is taken back unless `keep_offer`.
static func in_order(farm: Node, keep_offer: bool = false) -> void:
	for id: String in farm.standard_ids():
		farm.oirm_calibrate(id, today())
	for id: String in farm.unit_ids():
		farm.calibrate(id, "", true, 0.0, "", true)
	farm.exposure_tier = 0
	farm.recal_state.offered = keep_offer and farm.recal_state.offered


## A farm that let everything lapse: units and standards overdue, and one unit recalled.
static func let_slide(farm: Node) -> void:
	in_order(farm)
	for id: String in farm.unit_ids() + farm.standard_ids():
		farm.get_sensor(id).cal_due_day = today() - 4 if farm.get_sensor(id).role == "unit" else today() - 1
	farm.suspect_units[STEERING] = today() - 1
	farm._note_exposure(false, today())


static func begin(farm: Node, left: Array = []) -> String:
	let_slide(farm)
	var answer: Dictionary = farm.recal_start(left)
	return "" if answer.ok else "It should start: %s" % answer.line


static func calibrate_all(farm: Node) -> String:
	for id: String in RecoveryChain.members(farm):
		if farm.get_sensor(id).role == "unit":
			var record: Dictionary = farm.calibrate(id, "", true, 0.0, "", true)
			if record.get("refused", false) or not record.traceable:
				return "%s should be calibrated: %s" % [id, record.get("reason", record.get("standard_problem"))]
	return ""


## Played in the right order up to a chain that holds, on the morning the standards are back.
static func to_clean(farm: Node) -> String:
	var why: String = begin(farm)
	if why != "":
		return why
	if not farm.recal_send().ok:
		return "The standards should go up."
	Rules.sleep(farm)
	why = calibrate_all(farm)
	return why if why != "" or farm.recal_stage == "clean" else "Every chain should hold: %s" % RecoveryChain.phone_text(farm)


static func reload(farm: Node, change: Callable = Callable()) -> String:
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	if change.is_valid():
		change.call(saved)
	return farm.farm_from_dict(saved)


# --- The offer ----------------------------------------------------------------

func test_it_opens_at_wonky_and_stays_open_until_taken() -> String:
	return _with_farm(func(farm: Node) -> String:
		in_order(farm)
		farm._note_exposure(false, today())
		if farm.recal_stage != "" or farm.recal_start([]).ok or RecoveryChain.phone_text(farm) != "":
			return "A farm in order has nothing to come back from."
		farm.get_sensor(HYGRO).cal_due_day = today() - 1
		farm._note_exposure(false, today())
		if farm.exposure_tier >= 2 or farm.recal_stage != "":
			return "Below WONKY it stays shut: tier %d." % farm.exposure_tier
		let_slide(farm)
		if farm.exposure_tier < 2 or farm.recal_stage != "offered":
			return "It should open at tier %d, not '%s'." % [farm.exposure_tier, farm.recal_stage]
		farm.update_quests()
		if not farm.quest_state.has(RecoveryChain.QUEST) or not RecoveryChain.phone_text(farm).contains("open"):
			return "The quest and the phone should say so."
		in_order(farm, true)
		Rules.sleep(farm, 3)
		return "" if farm.recal_stage == "offered" else "It stays open until it is taken.")


func test_a_tier_that_only_lags_is_no_offer() -> String:
	return _with_farm(func(farm: Node) -> String:
		in_order(farm)
		farm.exposure_tier = 3
		farm._note_exposure(false, today())
		return "" if farm.exposure_tier == 3 and farm.recal_stage == "" else "Nothing lapsed: there is nothing to come back from.")


func test_an_old_save_at_rogue_is_offered_it() -> String:
	return _with_farm(func(farm: Node) -> String:
		let_slide(farm)
		farm.exposure_tier = 3
		farm.quest_state.erase(RecoveryChain.QUEST)
		var why: String = reload(farm, func(saved: Dictionary) -> void: saved.erase("recal_state"))
		if why != "":
			return "An old save should load: %s" % why
		farm.quests_known.erase(RecoveryChain.QUEST)
		farm.update_quests_on_load()  # As SaveGame does.
		return "" if farm.recal_stage == "offered" and farm.quest_state.has(RecoveryChain.QUEST) else "It should be open on load, not '%s'." % farm.recal_stage)


func test_an_old_save_in_order_loads_with_nothing() -> String:
	return _with_farm(func(farm: Node) -> String:
		in_order(farm)
		var why: String = reload(farm, func(saved: Dictionary) -> void: saved.erase("recal_state"))
		return "" if why == "" and farm.recal_state == RecoveryChain.clean() and not farm.quest_state.has(RecoveryChain.QUEST) else "Nothing should have begun: %s" % why)


func test_taking_it_on_tags_and_stops_the_slide_at_once() -> String:
	return _with_farm(func(farm: Node) -> String:
		let_slide(farm)
		var due: Array[String] = RecoveryChain.to_tag(farm)
		if due.size() != farm.unit_ids().size() + farm.standard_ids().size():
			return "Everything lapsed: %s" % [due]
		if DriftExposure.of(farm, today(), farm.tagged_out())["pct"] < 30.0:
			return "The farm should be WONKY."
		if not farm.recal_start([]).ok:
			return "It should start."
		for id: String in due:
			if not farm.is_tagged(id):
				return "%s has no tag." % id
		if DriftExposure.of(farm, today(), farm.tagged_out())["pct"] != 0.0:
			return "The slide should stop at once."
		var began: Dictionary = farm.recal_state
		return "" if began.began == today() and (began["set"] as Array).size() == due.size() and farm.recal_stage == "running" and not farm.recal_start([]).ok else "It should be under way, once: %s" % began)


func test_one_can_be_left_in_use() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = begin(farm, [PROBE])
		if why != "":
			return why
		if farm.is_tagged(PROBE) or not farm.is_tagged(HYGRO):
			return "Only the soil probe stays in use."
		# It is still part of it.
		return "" if PROBE in RecoveryChain.members(farm) and not RecoveryChain.is_verified(farm, PROBE) else "Its papers still do not hold.")


## More instruments than a command's list has places: none of them may get a tag, even for a moment.
func test_all_of_them_can_be_left_in_use() -> String:
	return _with_farm(func(farm: Node) -> String:
		let_slide(farm)
		var all: Array[String] = RecoveryChain.to_tag(farm)
		var packed: Array = RecoveryChain.pack(all)
		if all.size() <= CoopSession.MAX_PLAYERS or not CoopSession.plain_arguments([packed]):
			return "The list should be long, and still fit in a command: %s" % [packed]
		if RecoveryChain.unpack(packed) != all:
			return "Packing should lose none: %s" % [packed]
		if not farm.recal_start(packed).ok:
			return "It should start."
		return "" if farm.tagged_out().is_empty() else "Nothing should be tagged: %s" % [farm.tagged_out()])


func test_a_list_too_long_to_pack_is_cut_at_an_id() -> String:
	var many: Array[String] = []
	for i: int in 60:
		many.append("instrument_%d" % i)
	var packed: Array = RecoveryChain.pack(many)
	if not CoopSession.plain_arguments([packed]):
		return "It must still fit in a command."
	var kept: Array[String] = RecoveryChain.unpack(packed)
	return "" if kept.size() > CoopSession.MAX_PLAYERS and kept.all(func(id: String) -> bool: return id in many) else "Whole ids only: %s" % [kept]


# --- Top down -----------------------------------------------------------------

func test_the_wrong_order_is_refused_every_time() -> String:
	return _with_farm(func(farm: Node) -> String:
		let_slide(farm)
		if farm.bench_problem(HYGRO) != "":
			return "Before it runs the bench calibrates against an overdue standard, as it always did."
		if not farm.recal_start([]).ok:
			return "It should start."
		for id: String in farm.unit_ids():
			var logged: int = farm.cal_log.size()
			var error: float = farm.get_sensor(id).error
			for attempt: int in 2:
				var record: Dictionary = farm.calibrate(id, "", true, 0.0, "", true)
				if not record.get("refused", false) or not str(record.reason).ends_with("Calibrate that one first.") or not str(record.reason).contains("overdue"):
					return "%s before its standard: %s" % [id, record]
			if farm.cal_log.size() != logged or farm.get_sensor(id).error != error:
				return "A refusal changes nothing."
		# Taking the tag off the standard does not make it good.
		farm.set_tag_out(HUMIDITY, false)
		if not str(farm.calibrate(HYGRO).get("reason", "")).contains("Calibrate that one first."):
			return "An untagged overdue standard is still overdue."
		var text: String = str(farm.calibrate(PROBE).reason)
		var expected: String = "%s: its reference, the %s, is overdue. Calibrate that one first." % [farm.instrument_name(PROBE), farm.instrument_name(KIT)]
		return "" if text == expected else "It said: %s" % text)


func test_the_whole_way_in_the_right_order() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = begin(farm)
		if why != "":
			return why
		var standards: Array[String] = farm.standard_ids()
		var credits: int = farm.credits
		if not farm.recal_send().ok or farm.credits != credits - farm.oirm_fee() or farm.recal_send().ok:
			return "They go up together, once, at one fee."
		for id: String in standards:
			if int(farm.at_oirm.get(id, -1)) != today() + 1:
				return "%s should be back tomorrow." % id
		if farm.calibrate(HYGRO).get("reason", "") != "%s is at OIRM until day %d." % [farm.instrument_name(HUMIDITY, true), today() + 1]:
			return "While it is away: %s" % farm.calibrate(HYGRO)
		if farm.recal_ask().ok:
			return "The audit can't be asked for yet."
		Rules.sleep(farm)
		if not farm.at_oirm.is_empty():
			return "They should be back."
		for id: String in standards:
			if farm.is_tagged(id) or not RecoveryChain.is_verified(farm, id):
				return "%s should be verified." % id
		if farm.recal_stage != "running":
			return "The units are still to do."
		why = calibrate_all(farm)
		if why != "":
			return why
		if farm.recal_stage != "clean" or not farm.tagged_instruments.is_empty() or not farm.suspect_units.is_empty():
			return "Every chain should hold: %s" % RecoveryChain.phone_text(farm)
		if not farm.recal_ask().ok or farm.recal_stage != "asked" or farm.recal_ask().ok:
			return "It is asked for once."
		var on: int = int(farm.recal_state.audit)
		var said: Array[String] = Rules.sleep(farm, on - today())
		if farm.recal_stage != "stamped" or farm.recal_state.stamps != [on]:
			return "The stamp should be day %d: %s\n%s" % [on, farm.recal_state, "\n".join(said)]
		if not said.any(func(text: String) -> bool: return text.contains("RETURNED TO SPEC, day %d" % on)):
			return "The phone should say so."
		return "" if int(farm.quest_state[RecoveryChain.QUEST].done) == on else "The quest should be done.")


## In date and in tolerance, but its standard is in doubt: it waits, and needs no new
## calibration when the standard's as-found is good.
func test_a_unit_in_date_waits_for_its_standard_and_is_not_done_again() -> String:
	return _with_farm(func(farm: Node) -> String:
		in_order(farm)
		farm.get_sensor(HUMIDITY).cal_due_day = today() - 1
		farm.exposure_tier = 3
		farm.recal_state.offered = true
		if not farm.recal_start([]).ok:
			return "It should start."
		if farm.is_tagged(HYGRO) or RecoveryChain.is_verified(farm, HYGRO) or RecoveryChain.trouble(farm, HYGRO).id != HUMIDITY:
			return "The hygrometer is in doubt with its standard, and not overdue."
		if not RecoveryChain.row_text(farm, HYGRO).contains("Wait"):
			return "Its row: %s" % RecoveryChain.row_text(farm, HYGRO)
		farm.recal_send()
		Rules.sleep(farm)
		var records: int = farm.cal_log.size()
		return "" if RecoveryChain.is_verified(farm, HYGRO) and farm.cal_log.size() == records and farm.recal_stage == "clean" else "Its calibration stands: %s" % RecoveryChain.phone_text(farm))


## The other way: the standard comes back out of tolerance, and what it calibrated is recalled.
func test_a_standard_found_out_recalls_what_it_calibrated() -> String:
	return _with_farm(func(farm: Node) -> String:
		in_order(farm)
		var standard: DriftingSensor = farm.get_sensor(HUMIDITY)
		# The standard is off by 1.5 points, so an as-found of +5.5 reads as +4.0: a pass that was none.
		standard.error = 1.5
		farm.hygrometer.error = 5.5
		farm.calibrate(HYGRO)
		standard.cal_due_day = today() - 1
		farm.recal_state.offered = true
		farm.recal_start([])
		farm.recal_send()
		Rules.sleep(farm)
		if not RecoveryChain.is_verified(farm, HUMIDITY):
			return "The standard has a new certificate."
		if not farm.suspect_units.has(HYGRO):
			return "It should be recalled."
		if RecoveryChain.trouble(farm, HYGRO).why != "suspect and not calibrated again since":
			return "The hygrometer should be recalled: %s" % RecoveryChain.row_text(farm, HYGRO)
		return "" if not farm.calibrate(HYGRO).get("refused", false) and RecoveryChain.is_verified(farm, HYGRO) else "It can be calibrated now.")


## A standard zeroed against an overdue one before all this: OIRM can only find how it was left,
## so what it calibrated before is suspect and has to be done again.
func test_an_adjustment_without_a_standard_loses_the_evidence() -> String:
	return _with_farm(func(farm: Node) -> String:
		var meter: String = "field_meter_dc"
		var top: String = farm.get_sensor(meter).calibrated_by
		var unit: String = "terrarium_thermometer"
		for id: String in [top, meter]:
			farm.owned_standards[id] = today()
		in_order(farm)
		farm.calibrate(unit)
		farm.get_sensor(meter).error = farm.get_sensor(meter).mpe * 2.0
		farm.get_sensor(top).cal_due_day = today() - 1
		if farm.calibrate(meter).traceable or farm.suspect_units.has(unit):
			return "The meter is adjusted, not calibrated, and nothing is recalled by it."
		farm.recal_state.offered = true
		if not unit in RecoveryChain.to_tag(farm) or HYGRO in RecoveryChain.to_tag(farm):
			return "The thermometer gets a tag, and only it: %s" % [RecoveryChain.to_tag(farm)]
		farm.recal_start([])
		farm.recal_send()
		Rules.sleep(farm)
		if not RecoveryChain.is_verified(farm, meter) or RecoveryChain.is_verified(farm, unit):
			return "The meter is back, the thermometer still suspect: %s" % RecoveryChain.row_text(farm, unit)
		return "" if not farm.calibrate(unit).get("refused", false) and RecoveryChain.is_verified(farm, unit) else "Calibrated again, it holds.")


## Three deep: the thermometer rests on the FM-3, which rests on the calibrator above it.
func test_a_deep_chain_names_the_top() -> String:
	return _with_farm(func(farm: Node) -> String:
		var meter: String = "field_meter_dc"
		var top: String = farm.get_sensor(meter).calibrated_by
		var unit: String = "terrarium_thermometer"
		for id: String in [top, meter]:
			farm.owned_standards[id] = today()
		in_order(farm)
		if farm.calibrate(meter).get("refused", false) or farm.calibrate(unit).get("refused", false):
			return "The chain should be built on the bench."
		if RecoveryChain.rests_on(farm, meter) != top or RecoveryChain.rests_on(farm, unit) != meter:
			return "The chain is read from the records."
		farm.get_sensor(top).cal_due_day = today() - 1
		farm.recal_state.offered = true
		farm.recal_start([])
		var order: Array[String] = RecoveryChain.members(farm)
		if order.find(top) > order.find(meter) or order.find(meter) > order.find(unit):
			return "From the top down: %s" % [order]
		var said: String = str(farm.calibrate(unit).get("reason", ""))
		if said != "%s: its reference, the %s, rests on the %s, which is overdue. Start there." % [farm.instrument_name(unit), farm.instrument_name(meter), farm.instrument_name(top)]:
			return "It said: %s" % said
		if not str(farm.calibrate(meter).get("reason", "")).ends_with("Calibrate that one first."):
			return "The meter waits for the calibrator."
		if Array(RecoveryChain.to_send(farm)) != [top]:
			return "Only the calibrator has to go up: %s" % [RecoveryChain.to_send(farm)]
		farm.recal_send()
		Rules.sleep(farm)
		return "" if farm.recal_stage == "clean" else "With the top back in tolerance the rest stands: %s" % RecoveryChain.phone_text(farm))


func test_the_refusal_stops_when_it_ends() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = begin(farm)
		if why != "":
			return why
		farm.set_tag_out(HUMIDITY, false)
		if farm.bench_problem(HYGRO) == "":
			return "It should be refused while it runs."
		if not farm.recal_stop().ok or farm.recal_stage != "offered" or not farm.is_tagged(HYGRO):
			return "Called off: open again, and the tags stay."
		if farm.bench_problem(HYGRO) != "":
			return "The refusal should be gone: %s" % farm.bench_problem(HYGRO)
		return "" if farm.recal_start([]).ok and farm.bench_problem(HYGRO) != "" else "It can be taken up again.")


func test_the_managers_grace_is_not_held_up() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = begin(farm)
		if why != "":
			return why
		farm.set_tag_out(HUMIDITY, false)
		return "" if not farm.calibrate(HYGRO, farm.MANAGER_ID).get("refused", false) else "The regular audit's own flow stays as it was.")


# --- The trip -----------------------------------------------------------------

func test_one_fee_the_first_time_and_one_for_each_after() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = to_clean(farm)
		if why != "":
			return why
		farm.recal_ask()
		Rules.sleep(farm, int(farm.recal_state.audit) - today())
		if farm.recal_stage != "stamped":
			return "It should be stamped."
		let_slide(farm)
		farm.recal_start([])
		var count: int = RecoveryChain.to_send(farm).size()
		var credits: int = farm.credits
		farm.recal_send()
		return "" if count > 1 and farm.credits == credits - count * farm.oirm_fee() else "%d standards for %d CR." % [count, credits - farm.credits])


func test_calling_it_off_does_not_buy_a_second_cheap_trip() -> String:
	return _with_farm(func(farm: Node) -> String:
		begin(farm)
		farm.recal_send()
		Rules.sleep(farm)
		farm.recal_stop()
		for id: String in farm.standard_ids():
			farm.get_sensor(id).cal_due_day = today() - 1
		farm.recal_start([])
		return "" if RecoveryChain.trip_fee(farm, 3) == 3 * farm.oirm_fee() else "The one fee was used.")


func test_only_a_player_can_command_it() -> String:
	return _with_farm(func(farm: Node) -> String:
		let_slide(farm)
		farm.robots["test_robot"] = {}
		for who: String in [farm.MANAGER_ID, "test_robot", "nobody_here"]:
			if farm.recal_start([], who).ok or RecoveryChain.is_running(farm) or not farm.tagged_out().is_empty():
				return "'%s' must not take it on." % who
		farm.robots.erase("test_robot")
		begin(farm)
		var credits: int = farm.credits
		for who: String in [farm.MANAGER_ID, "nobody_here"]:
			if farm.recal_send(who).ok or farm.recal_ask(who).ok or farm.recal_stop(who).ok:
				return "'%s' must not steer it." % who
		return "" if farm.credits == credits and farm.at_oirm.is_empty() and RecoveryChain.is_running(farm) else "Nothing should have moved.")


func test_an_empty_wallet_is_no_dead_end_and_no_account_opens() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.owned_standards["reference_gauge"] = today()
		begin(farm)
		farm.credits = 0
		if not farm.recal_send().ok or farm.credits != -farm.oirm_fee():
			return "It goes on the bill."
		if not farm.at_oirm.has("reference_gauge") or farm.has_oirm_account():
			return "The bought gauge goes up too, and the lab gate still opens the account."
		return "" if reload(farm) == "" and farm.at_oirm.has("reference_gauge") else "The trip is saved.")


## The relay's own standard never goes up: it is good again once it locks, and its tag goes.
func test_the_relay_standard_comes_back_with_its_lock() -> String:
	return _with_farm(func(farm: Node) -> String:
		var clock: String = "rubidium_reference"
		farm.owned_standards[clock] = today()
		in_order(farm)
		farm.get_sensor(clock).cal_due_day = today() - 1
		farm.recal_state.offered = true
		farm.recal_start([])
		if not farm.is_tagged(clock) or clock in RecoveryChain.to_send(farm) or not RecoveryChain.row_text(farm, clock).contains("line of sight"):
			return "Tagged, never sent, and the row says how: %s" % RecoveryChain.row_text(farm, clock)
		farm.relay_slotted = true
		farm.slotted_spool_species = "silver_spinner"
		if not farm.relay_has_los():
			farm.rover_uplinks[farm.ROVER] = true
		farm._hold_relay_lock()
		if not farm.is_relay_locked(clock):
			return "The relay should lock it."
		return "" if not farm.is_tagged(clock) and RecoveryChain.is_verified(farm, clock) else "Locked, it is good again.")


# --- The strict audit -----------------------------------------------------------

## What the strict audit must leave alone.
static func _untouched(farm: Node) -> Array:
	return [farm.audit_grace_used, farm.clean_audit_streak, farm.offence_counts.duplicate(true), farm.drop_pod_present, farm._drop_pod_departure_at,
		farm._cal_index_at_last_audit, farm.audit_log.size(), farm.credibility, farm.tier1_unlocked]


## Books the audit for today, changes the farm by `change`, and holds it.
static func _hold(farm: Node, change: Callable) -> Array[String]:
	farm.recal_state.audit = today()
	change.call()
	var from: int = farm.phone_count
	RecoveryChain.dawn(farm, today())
	return Rules.lines_since(farm, from)


func test_what_the_strict_audit_finds_and_leaves_alone() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = to_clean(farm)
		if why != "":
			return why
		farm.clean_audit_streak = 2
		farm.offence_counts = { STEERING: 1 }
		var before: Array = _untouched(farm)
		var hygro: DriftingSensor = farm.get_sensor(HYGRO)
		var cases: Array = [
			["the guard band", func() -> void: hygro.error = hygro.mpe * 0.9, 0, "GUARD BAND"],
			["out of tolerance", func() -> void: hygro.error = hygro.mpe * 1.5, AuditEngine.fine_for(1.5, true, false, 0), "OUT OF TOLERANCE"],
			["overdue", func() -> void: hygro.cal_due_day = today() - 1, AuditEngine.fine_for(0.0, false, true, 0), "OVERDUE"],
			["recalled", func() -> void: farm.suspect_units[HYGRO] = today() - 1, AuditEngine.fine_for(0.0, false, false, 0, true), "SUSPECT"],
			["recalled this morning", func() -> void: farm.suspect_units[HYGRO] = today(), 0, "SUSPECT"],
			["a tag", func() -> void: farm.tagged_instruments.append(HYGRO), 0, "TAGGED"],
			["zeroed from afar", func() -> void: farm.calibrate(HYGRO, "", false), 0, "CHAIN BROKEN"],
			["an old offence", func() -> void: farm.get_sensor(STEERING).cal_due_day = today() - 1, AuditEngine.fine_for(0.0, false, true, 1), "OVERDUE"]]
		for case: Array in cases:
			var credits: int = farm.credits
			var said: Array[String] = _hold(farm, case[1])
			var found: Array = farm.recal_state.found
			if found.size() != 1 or int(found[0].fine) != case[2] or farm.credits != credits - case[2] or not str(found[0].text).contains(case[3]):
				return "%s: %s, %d CR" % [case[0], found, credits - farm.credits]
			if not said.has(found[0].text) or not farm.recal_state.stamps.is_empty() or int(farm.recal_state.audit) >= 0 or int(farm.recal_state.began) < 0:
				return "%s: the list on the phone, no stamp, and it goes on." % case[0]
			if _untouched(farm) != before:
				return "%s moved something of the regular audit's: %s, was %s." % [case[0], _untouched(farm), before]
			farm.suspect_units.erase(HYGRO)
			farm.tagged_instruments.erase(HYGRO)
			farm.calibrate(HYGRO)
			farm.calibrate(STEERING)
			if farm.recal_stage != "clean" or RecoveryChain.ask_problem(farm) != "":
				return "%s: put right, it can be asked for again: %s" % [case[0], RecoveryChain.ask_problem(farm)]
		# Nothing to find.
		_hold(farm, func() -> void: pass)
		if farm.recal_stage != "stamped" or _untouched(farm) != before:
			return "Clean: the stamp, and nothing else."
		return "" if farm.recal_state.found.is_empty() and farm.recal_state["set"].is_empty() else "It is over.")


func test_a_standard_that_lapsed_is_one_finding() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = to_clean(farm)
		if why != "":
			return why
		_hold(farm, func() -> void: farm.get_sensor(TABLE_ID).cal_due_day = today() - 1)
		var found: Array = farm.recal_state.found
		return "" if found.size() == 1 and found[0].id == TABLE_ID else "The table alone, not what rests on it: %s" % [found])


func test_it_can_not_be_asked_for_with_something_open() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = to_clean(farm)
		if why != "":
			return why
		farm.set_tag_out(HYGRO, true)
		if farm.recal_ask().ok:
			return "Not with a tag on."
		farm.set_tag_out(HYGRO, false)
		farm.get_sensor(HYGRO).cal_due_day = today()
		var said: Dictionary = farm.recal_ask()
		if said.ok or not str(said.line).contains("before the audit"):
			return "Due before the audit: %s" % said
		farm.get_sensor(HYGRO).cal_due_day = today() + 5
		return "" if farm.recal_ask().ok else "Now it can.")


func test_nothing_tells_a_true_error_before_the_audit_does() -> String:
	return _with_farm(func(farm: Node) -> String:
		var why: String = to_clean(farm)
		if why != "":
			return why
		var look: Callable = func() -> Array:
			var out: Array = [farm.recal_stage, RecoveryChain.phone_text(farm), RecoveryChain.ask_problem(farm), RecoveryChain.to_send(farm), RecoveryChain.to_tag(farm)]
			for id: String in RecoveryChain.members(farm):
				out.append([RecoveryChain.row_text(farm, id), RecoveryChain.refusal(farm, id), RecoveryChain.trouble(farm, id)])
			return out
		var before: Array = look.call()
		for id: String in RecoveryChain.members(farm):
			farm.get_sensor(id).error = farm.get_sensor(id).mpe * 3.0
		return "" if look.call() == before else "Drift shows somewhere.")


func test_the_regular_audit_goes_first() -> String:
	return _with_farm(func(farm: Node) -> String:
		Rules.set_day(43)
		var why: String = to_clean(farm)  # the morning of day 44; day 45 has a regular audit
		if why != "":
			return why
		if RecoveryChain.audit_day(farm) != 46 or not farm.recal_ask().ok or int(farm.recal_state.audit) != 46:
			return "It is booked past the regular one: %d." % RecoveryChain.audit_day(farm)
		# Booked for that morning all the same (an audit that was held over): it waits a day.
		farm.recal_state.audit = 45
		Rules.sleep(farm)
		if farm.audit_log.is_empty() or int(farm.audit_log[-1].day) != 45 or int(farm.recal_state.audit) != 46 or farm.recal_stage != "asked":
			return "The regular one first: %s" % farm.recal_state
		var audits: int = farm.audit_log.size()
		for id: String in farm.unit_ids():
			farm.calibrate(id, "", true, 0.0, "", true)
		Rules.sleep(farm)
		return "" if farm.recal_state.stamps == [46] and farm.audit_log.size() == audits else "The strict one the next day, in no audit log: %s" % farm.recal_state)


# --- The stamp and its jobs -------------------------------------------------------

func test_the_stamp_on_the_wall_and_on_the_labs_certificates() -> String:
	return _with_farm(func(farm: Node) -> String:
		var meter: String = "field_meter_dc"
		var top: String = farm.get_sensor(meter).calibrated_by
		for id: String in [top, meter]:
			farm.owned_standards[id] = today()
		in_order(farm)
		farm.calibrate(meter)
		if farm.certificates[meter].has("returned_to_spec"):
			return "Not before it is earned."
		farm.recal_state.stamps = [212]
		farm.calibrate(meter)
		if int(farm.certificates[meter].get("returned_to_spec", -1)) != 212:
			return "On the lab's own certificate from then on."
		farm.recal_state.offered = true
		farm.calibrate(meter)
		if farm.certificates[meter].has("returned_to_spec"):
			return "Not while the lab has slid again."
		farm.recal_state.offered = false
		farm.calibrate(meter)
		farm.oirm_calibrate(HUMIDITY, today())
		if farm.certificates[HUMIDITY].has("returned_to_spec"):
			return "OIRM's certificate is OIRM's."
		var wall: Array[Dictionary] = CertificateWall.earned_from(farm)
		var hung: Array = wall.filter(func(entry: Dictionary) -> bool: return entry.kind == "stamp")
		if hung.size() != 1 or CertificateWall.certificate_text(hung[0]) != "RETURNED TO SPEC, day 212":
			return "On the wall: %s" % [hung]
		return "" if reload(farm) == "" and int(farm.certificates[meter].get("returned_to_spec", -1)) == 212 else "It is saved.")


func test_recovery_jobs_come_once_and_pay_more() -> String:
	return _with_farm(func(farm: Node) -> String:
		in_order(farm)
		farm.credibility = 40
		farm.lab_xp = 100000000
		farm.refresh_job_board(today())
		var size: int = farm.job_board.size()
		var plain: Callable = func() -> bool: return farm.job_board.all(func(job: Dictionary) -> bool: return not job.get("recovery", false))
		if size == 0 or not plain.call():
			return "An ordinary board has none."
		farm.recal_state.stamps = [today()]
		var rows: Array = DataManager.get_value(&"economy", "jobs/recovery", [])
		var best: int = 0
		for row: Dictionary in farm._job_templates():
			if int(row.min_tier) == 0 and row.min_band == "Trusted":
				best = maxi(best, int(row.pay))
		var done: Array[String] = []
		for i: int in rows.size():
			GameClock.elapsed_days += 1.0
			farm.refresh_job_board(today())
			var offer: Dictionary = farm.job_board[-1]
			if farm.job_board.size() != size or not offer.get("recovery", false) or offer.id in done or int(offer.pay) <= best:
				return "Morning %d: %s" % [i, offer]
			if RecoveryChain.next_job(farm).id != offer.id:
				return "The next one is %s." % RecoveryChain.next_job(farm)
			farm.job_log.append({ "recovery": offer.id })
			done.append(str(offer.id))
		farm.recal_state.stamps.append(today())
		farm.refresh_job_board(today())
		return "" if plain.call() and farm.job_board.size() == size else "A second stamp brings no more of them.")


func test_a_recovery_job_is_done_like_any_other() -> String:
	return _with_farm(func(farm: Node) -> String:
		in_order(farm)
		farm.recal_state.stamps = [212]
		farm.credibility = 40
		var job: Dictionary = RecoveryChain.next_job(farm)
		job.merge({ "job_id": "JOB-9999", "accepted_day": today(), "due_day": today() + 3 })
		farm.active_jobs.append(job)
		if RecoveryChain.next_job(farm).get("id", "") == job.id:
			return "Taken, it is not offered again."
		var result: Dictionary = farm.complete_job("JOB-9999")
		if not result.get("ok", false) or result.get("recovery", "") != job.id or not farm.job_result_text(result).contains("LAB RETURNED TO SPEC, day 212"):
			return "Done, with the stamp on the customer's certificate: %s" % result
		return "" if RecoveryChain.next_job(farm).get("id", "") != job.id and reload(farm) == "" else "Once only.")


# --- Saves ------------------------------------------------------------------------

func test_it_saves_at_every_stage() -> String:
	return _with_farm(func(farm: Node) -> String:
		let_slide(farm)
		var steps: Array = [["offered", func() -> void: farm.recal_start([PROBE])], ["running", func() -> void: farm.recal_send()],
			["running", func() -> void:
				Rules.sleep(farm)
				calibrate_all(farm)], ["clean", func() -> void: farm.recal_ask()],
			["asked", func() -> void: Rules.sleep(farm, int(farm.recal_state.audit) - today())], ["stamped", func() -> void: pass]]
		for step: Array in steps:
			var was: Dictionary = farm.recal_state.duplicate(true)
			var why: String = reload(farm)
			if why != "" or farm.recal_state != was or farm.recal_stage != step[0]:
				return "At %s: %s, '%s', %s" % [step[0], why, farm.recal_stage, farm.recal_state]
			(step[1] as Callable).call()
		return "" if farm.recal_stage == "stamped" else "It should end stamped.")


func test_a_broken_state_is_turned_away() -> String:
	var good: Dictionary = RecoveryChain.clean()
	if RecoveryChain.problem(good) != "":
		return "A new one is fine: %s" % RecoveryChain.problem(good)
	good.merge({ "began": 3, "set": [HYGRO], "audit": 5, "found": [{ "id": HYGRO, "text": "x", "fine": 50 }], "stamps": [2] }, true)
	if RecoveryChain.problem(good) != "":
		return "One under way is fine: %s" % RecoveryChain.problem(good)
	for bad: Array in [["began", "3"], ["began", -2], ["set", [1]], ["set", {}], ["audit", 1.5], ["offered", 1], ["stamps", [-1]], ["stamps", ["2"]],
			["found", [{ "id": HYGRO }]], ["found", [{ "id": HYGRO, "text": "x", "fine": -1 }]], ["began", -1], ["one_fee_day", null], ["set", []]]:
		var state: Dictionary = good.duplicate(true)
		state[bad[0]] = bad[1]
		if RecoveryChain.problem(state) == "":
			return "%s = %s should be refused." % bad
	good.erase("set")
	return "" if RecoveryChain.problem(good) != "" and RecoveryChain.problem([]) != "" else "A missing key should be refused."


func test_every_line_is_in_the_data_and_fits_its_numbers() -> String:
	var source: String = FileAccess.get_file_as_string("res://scripts/metrology/recovery_chain.gd") + FileAccess.get_file_as_string("res://scripts/ui/long_recal_ui.gd")
	var lines: Dictionary = DataManager.get_value(&"dialogue_dispatches", "long_recal", {})
	var named: RegEx = RegEx.create_from_string("(ZoneSign\\.)?line\\(\"(\\w+)\"(?: if [^\"]*? else \"(\\w+)\")?")
	for hit: RegExMatch in named.search_all(source):
		# The sign's own lines are in the burrow's file, and held just the same.
		var sign: bool = hit.get_string(1) != ""
		for key: String in [hit.get_string(2), hit.get_string(3)]:
			if key != "" and (ZoneSign.line(key) if sign else str(lines.get(key, ""))) == "":
				return "No line '%s'." % key
	return ""


# --- Beside Certainty Plus ----------------------------------------------------------

## The farm subscribes, and its green stickers are on by the morning.
static func subscribe(farm: Node) -> void:
	farm.credits = 1000
	farm.certainty_state = CertaintyCase.begin(today())
	farm.certainty_state.heard = true
	farm.certainty_state.subscribed = true
	CertaintyCase.dawn(farm, today())


func test_green_stickers_hide_nothing_here_and_come_off_with_the_tag() -> String:
	return _with_farm(func(farm: Node) -> String:
		let_slide(farm)
		subscribe(farm)
		if not CertaintyCase.is_stickered(farm, PROBE) or not PROBE in RecoveryChain.to_tag(farm):
			return "A sticker takes nothing off the list."
		if RecoveryChain.offer_text(farm, PROBE) != RecoveryChain.line("ui_under_sticker") % RecoveryChain.line("fault_overdue"):
			return "The offer says what is under it: %s" % RecoveryChain.offer_text(farm, PROBE)
		if (RecoveryChain.findings(farm, today(), [PROBE] as Array[String])["findings"] as Array).is_empty():
			return "The strict audit reads the instrument, not the sticker."
		farm.recal_start([HYGRO])
		if CertaintyCase.is_stickered(farm, PROBE) or not CertaintyCase.is_stickered(farm, HYGRO):
			return "A tag takes the sticker off, and only a tag."
		return "" if RecoveryChain.paper_fault(farm, HYGRO) != "" else "Under its sticker the hygrometer is as overdue as before.")


func test_a_recovery_job_leaves_the_stickered_offer_alone() -> String:
	return _with_farm(func(farm: Node) -> String:
		in_order(farm)
		farm.credibility = 40
		farm.lab_xp = 100000000
		subscribe(farm)
		farm.recal_state.stamps = [today()]
		for i: int in 12:
			GameClock.elapsed_days += 1.0
			farm.refresh_job_board(today())
			var stickered: int = farm.job_board.filter(func(job: Dictionary) -> bool: return job.has("sticker")).size()
			var recovery: int = farm.job_board.filter(func(job: Dictionary) -> bool: return job.get("recovery", false)).size()
			if stickered != 1 or recovery != 1:
				return "Morning %d: %d with a sticker and %d for the stamp." % [i, stickered, recovery]
		return "")


# --- Standards that wait for their instruments ----------------------------------------

## The quests that put the hanging scale, the inertial balance and the dose badge in service.
const LATER: Dictionary = { "field_hanging_scale": "colony_wildlife_survey", "inertial_balance": "belt_balance_job", "dose_badge": "count_the_dose" }


static func _offer_later(farm: Node) -> void:
	farm._hold_waiting_standards()  # As the clock does: the tests set the day without it.
	for quest: String in LATER.values():
		farm.quest_state[quest] = { "accepted": today(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }


func test_instruments_with_standards_of_their_own_are_put_right_too() -> String:
	return _with_farm(func(farm: Node) -> String:
		_offer_later(farm)
		for id: String in LATER:
			farm.calibrate(id, "", true, 0.0, "", true)
		let_slide(farm)
		farm.recal_start([])
		for id: String in LATER:
			var above: String = farm.get_sensor(id).calibrated_by
			var ids: Array[String] = RecoveryChain.members(farm)
			if above == "gravimetric_kit" or not above in ids or not id in ids or ids.find(above) > ids.find(id):
				return "%s comes after its own standard, the %s: %s" % [id, above, ids]
			if not above in RecoveryChain.to_send(farm):
				return "The %s goes up with the rest." % above
			if not farm.calibrate(id, "", true, 0.0, "", true).get("refused", false):
				return "%s waits for the %s." % [id, above]
		farm.recal_stop()
		var why: String = to_clean(farm)
		if why != "":
			return why
		farm.recal_ask()
		Rules.sleep(farm)
		return "" if farm.recal_stage == "stamped" else "The strict audit should pass: %s" % [farm.recal_state.found])


func test_a_standard_that_still_waits_stops_nothing_and_joins_with_its_instrument() -> String:
	return _with_farm(func(farm: Node) -> String:
		var badge: String = "dose_badge"
		var source: String = farm.get_sensor(badge).calibrated_by
		var why: String = to_clean(farm)
		if why != "" or source in RecoveryChain.members(farm):
			return "Without its quest neither is on the list: %s" % why
		if RecoveryChain.ask_problem(farm) != "":
			return "It holds nothing up: %s" % RecoveryChain.ask_problem(farm)
		_offer_later(farm)
		var record: Dictionary = farm.calibrate(badge, "", true, 0.0, "", true)
		if record.get("refused", false) or not record.traceable or not source in farm.standard_ids():
			return "Its first calibration puts both in service: %s" % record
		if badge in RecoveryChain.members(farm):
			return "The list changes in the morning, not under the player's hands."
		Rules.sleep(farm)
		var ids: Array[String] = RecoveryChain.members(farm)
		if not badge in ids or not source in ids:
			return "In the morning both are on the list: %s" % [ids]
		return "" if RecoveryChain.ask_problem(farm) == "" else "And in order: %s" % RecoveryChain.ask_problem(farm))


func test_an_old_record_against_the_soil_kit_still_rests_on_the_kit() -> String:
	return _with_farm(func(farm: Node) -> String:
		var scale: String = "field_hanging_scale"
		_offer_later(farm)
		farm.calibrate(scale, "", true, 0.0, "", true)
		let_slide(farm)
		(farm._last_traceable_record(scale) as Dictionary)["standard_id"] = "gravimetric_kit"  # As an older version made it.
		for id: String in [scale, "reference_mass_set"]:
			farm.get_sensor(id).cal_due_day = today() + 20
		farm.recal_start([])
		if RecoveryChain.trouble(farm, scale).get("id") != "gravimetric_kit":
			return "Its papers rest on the kit that made them: %s" % RecoveryChain.trouble(farm, scale)
		var record: Dictionary = farm.calibrate(scale, "", true, 0.0, "", true)
		if record.get("refused", false) or not record.traceable:
			return "The mass set is in order, so the scale can be done now: %s" % record
		return "" if RecoveryChain.is_verified(farm, scale) else "Now it rests on the masses: %s" % RecoveryChain.trouble(farm, scale))
