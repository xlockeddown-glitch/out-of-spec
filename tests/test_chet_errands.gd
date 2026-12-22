extends RefCounted
## Chet Delivers: when he calls, the send beside the usual one, what each crate's guess is and
## whether it holds, the ten of them, the wall, saves and words.

const Rules: GDScript = preload("res://tests/test_certainty.gd")
const Collapse: GDScript = preload("res://tests/test_collapse.gd")
const Behalf: GDScript = preload("res://tests/test_on_behalf.gd")
const Base: GDScript = preload("res://tests/test_form_t4.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const IDS: Array[String] = ["field_meter_dc", "rotary_table", "torque_standard", "multi_source_calibrator", "reference_mass_set"]

var _collapse: Collapse = Collapse.new()


func _with_farm(body: Callable) -> String:
	return _collapse._with_farm(func(farm: Node) -> String:
		var pod: bool = farm.drop_pod_present
		var why: String = body.call(farm)
		farm.drop_pod_present = pod
		return why)


## He has called, the standards are owned and in date, and there is money. Day 24, no pod.
static func open(farm: Node) -> void:
	Behalf.folded(farm)
	Base.set_day(24)
	stock(farm)
	ChetErrands.dawn(farm, 24)


static func stock(farm: Node) -> void:
	for id: String in IDS:
		farm.owned_standards[id] = 5
		farm.oirm_calibrate(id, 5)
	farm.credits = 100000
	farm.drop_pod_present = false


## The next crate goes and comes home. What the phone said that morning.
static func carry(farm: Node, id: String = "") -> Array[String]:
	var sent: Dictionary = farm.send_with_chet(id if id != "" else IDS[int(state(farm).sent) % IDS.size()], HOST)
	if not sent.ok:
		return ["Not sent: %s" % sent.reason]
	var day: int = ChetErrands.back_day(farm)
	Base.set_day(day)
	var from: int = farm.phone_count
	farm._receive_oirm_returns(day)
	return Base.lines_since(farm, from)


static func state(farm: Node) -> Dictionary:
	return ChetErrands.state_of(farm)


static func row(guess: float, u: float, scale: float) -> Dictionary:
	return { "no": 2, "id": "rotary_table", "day": 30, "guess": guess, "u": u, "scale": scale, "scale_u": 0.02 }


# --- The call ---------------------------------------------------------------------------------

func test_he_calls_once_after_the_company_has_folded() -> String:
	return _with_farm(func(farm: Node) -> String:
		for stage: String in ["", "heard", "subscribed", "wonky"]:
			farm.certainty_state = {}
			if stage == "wonky":
				Rules.reach(farm, "heard")
				Collapse.wonky(farm, 11)
			elif stage != "":
				Rules.reach(farm, stage)
			ChetErrands.dawn(farm, 60)
			if farm.errands_stage != "":
				return "Not while the company is there: '%s'." % stage
		farm.certainty_state = {}
		Behalf.folded(farm)
		var first: int = 20 + int(ChetErrands.num("MORNINGS"))
		ChetErrands.dawn(farm, first - 1)
		if farm.errands_stage != "":
			return "Too soon."
		if farm.send_with_chet("rotary_table", HOST).reason != ChetErrands.line("no_yet"):
			return "Nobody to send with yet."
		ChetErrands.dawn(farm, first)
		var asked: Dictionary = state(farm).duplicate(true)
		ChetErrands.dawn(farm, first + 1)
		return "" if farm.errands_stage == "open" and state(farm) == asked and asked.day == first else str(asked))


func test_a_night_brings_the_call_and_the_quest() -> String:
	return _with_farm(func(farm: Node) -> String:
		Behalf.folded(farm)
		var said: Array[String] = []
		for i: int in 3:
			var from: int = farm.phone_count
			Behalf.morning(farm)
			said.append_array(Base.lines_since(farm, from))
		var calls: int = said.filter(func(line: String) -> bool: return line.contains("Chet Delivers")).size()
		return "" if farm.errands_stage == "open" and calls == 1 else "Stage '%s', %d calls: %s" % [farm.errands_stage, calls, said])


func test_the_screens_hear_of_every_step() -> String:
	return _with_farm(func(farm: Node) -> String:
		var heard: Array[int] = [0]
		var count: Callable = func() -> void: heard[0] += 1
		Behalf.folded(farm)
		Base.set_day(24)
		stock(farm)
		farm.certainty_changed.connect(count)
		var steps: Dictionary = {
			"the call": func() -> void: ChetErrands.dawn(farm, 24),
			"the send": func() -> void: farm.send_with_chet("rotary_table", HOST),
			"the crate home": func() -> void: farm._receive_oirm_returns(ChetErrands.back_day(farm)),
		}
		var missed: Array[String] = []
		for step: String in steps:
			heard[0] = 0
			steps[step].call()
			if heard[0] == 0:
				missed.append(step)
		farm.certainty_changed.disconnect(count)
		return "" if missed.is_empty() else "Nobody hears of %s." % [missed])


# --- Sending -----------------------------------------------------------------------------------

func test_the_usual_way_is_as_it_was() -> String:
	return _with_farm(func(farm: Node) -> String:
		open(farm)
		var before: int = farm.credits
		if not farm.send_to_oirm("rotary_table").ok:
			return "The usual way still goes."
		if before - farm.credits != farm.oirm_fee() + farm.oirm_courier_surcharge() or int(farm.at_oirm.rotary_table) != 24 + farm.oirm_courier_days():
			return "The same fee and days."
		if state(farm).sent != 0 or state(farm).out != "":
			return "That one isn't his."
		Base.set_day(int(farm.at_oirm.rotary_table))
		farm._receive_oirm_returns(int(farm.at_oirm.rotary_table))
		return "" if state(farm).log.is_empty() else "No guess for a crate he didn't carry.")


func test_he_is_sooner_for_a_little_more_with_and_without_a_pod() -> String:
	return _with_farm(func(farm: Node) -> String:
		for pod: bool in [false, true]:
			farm.certainty_state = {}
			farm.at_oirm.clear()
			open(farm)
			Base.set_day(26)
			farm.drop_pod_present = pod
			var usual: int = farm.oirm_trip_back()
			var fee: int = farm.oirm_trip_fee()
			var before: int = farm.credits
			var sent: Dictionary = farm.send_with_chet("rotary_table", HOST)
			var days: int = int(farm.at_oirm.get("rotary_table", 0)) - 26
			if not sent.ok or before - farm.credits != fee + 40 or fee != farm.oirm_fee() + (0 if pod else farm.oirm_courier_surcharge()):
				return "Pod %s, fee %d: %s" % [pod, before - farm.credits, sent]
			if days != maxi(roundi((usual - 26) * 0.75), 1) or days >= usual - 26:
				return "Pod %s: %d days for %d." % [pod, days, usual - 26]
		return "")


func test_never_longer_than_the_usual_way() -> String:
	return _with_farm(func(farm: Node) -> String:
		open(farm)
		farm.drop_pod_present = true
		for day: int in range(24, 60):
			Base.set_day(day)
			var back: int = ChetErrands.return_day(farm)
			if back <= day or back > farm.oirm_trip_back():
				return "Day %d: back on %d, the usual way %d." % [day, back, farm.oirm_trip_back()]
		return "")


func test_the_certificate_is_the_same_whoever_carried_it() -> String:
	return _with_farm(func(farm: Node) -> String:
		var made: Array = []
		for chet: bool in [false, true]:
			farm.certainty_state = {}
			open(farm)
			var due: int = 40
			if chet:
				farm.send_with_chet("rotary_table", HOST)
			else:
				farm.send_to_oirm("rotary_table")
			farm.at_oirm["rotary_table"] = due  # The same morning, so only the carrier differs.
			Base.set_day(due)
			farm._receive_oirm_returns(due)
			var trip: Dictionary = farm.oirm_trips[-1].duplicate(true)
			var cert: Dictionary = farm.certificates["rotary_table"].duplicate(true)
			cert.erase("id")  # The next number.
			trip.erase("cert_id")
			made.append([trip, cert, farm.get_sensor("rotary_table").cal_due_day, farm.owned_standards.has("rotary_table")])
		return "" if made[0] == made[1] and not made[0][1].is_empty() else str(made))


func test_one_crate_at_a_time_and_what_he_turns_down() -> String:
	return _with_farm(func(farm: Node) -> String:
		open(farm)
		for who: String in [farm.MANAGER_ID, "nobody", ""]:
			if farm.send_with_chet("rotary_table", who).ok:
				return "'%s' is no player." % who
			if farm.send_with_chet("rotary_table", who).reason != CertaintyCase.line("players_only"):
				return "In words."
		farm.credits = ChetErrands.fee(farm) - 1
		var poor: Dictionary = farm.send_with_chet("rotary_table", HOST)
		if poor.ok or farm.credits != ChetErrands.fee(farm) - 1 or state(farm).sent != 0:
			return "Short by one: %s" % poor
		farm.credits = 5000
		if farm.send_with_chet("no_such_thing", HOST).ok or state(farm).out != "":
			return "Nothing to carry."
		if not farm.send_with_chet("rotary_table", HOST).ok:
			return "The first goes."
		var left: int = farm.credits
		var second: Dictionary = farm.send_with_chet("torque_standard", HOST)
		if second.ok or farm.credits != left or farm.at_oirm.has("torque_standard") or state(farm).sent != 1:
			return "One at a time: %s" % second
		if second.reason != ChetErrands.line("no_out", { "day": SP811.integer(ChetErrands.back_day(farm)) }):
			return "He says when he is back: %s" % second.reason
		return "" if farm.send_to_oirm("torque_standard").ok else "The usual way is open meanwhile.")


# --- The guess ----------------------------------------------------------------------------------

func test_whether_it_holds_is_the_game_s_own_rule() -> String:
	# Off by 2 with an honest 3 is true; off by 0.2 with 0.1 isn't; no give-or-take can't be judged.
	for case: Array in [[4.0, 3.0, 6.0, true], [5.8, 0.1, 6.0, false], [6.0, 0.0, 6.0, false], [6.0, 0.0, 6.01, false], [5.0, 20.0, 6.0, true], [4.0, 1.9, 6.0, false]]:
		var one: Dictionary = row(case[0], case[1], case[2])
		if ChetErrands.holds(one) != case[3]:
			return "%s: En %s" % [case, ChetErrands.en(one)]
		if ChetErrands.holds(one) != EnScore.passes(EnScore.score(case[0], case[1], case[2], 0.02)):
			return "Not the game's rule: %s" % [case]
	return ""


func test_the_arc_holds_on_every_farm() -> String:
	for seed: int in 400:
		for id: String in DataManager.get_value(ChetErrands.TABLE, "weights_kg", {}):
			for no: int in range(1, 11):
				var one: Dictionary = ChetErrands.crate(seed * 7919, no, id)
				if ChetErrands.holds(one) != (no >= 5):
					return "Farm %d, crate %d with %s: %s" % [seed, no, id, one]
				if no == 1 and one.u != 0.0 or no in [2, 3, 4] and one.u > 0.5 or no in [5, 6, 7] and one.u < one.scale:
					return "Too small, then too wide: %s" % one
				if no == 10 and ChetErrands.statement(one) != "\u201cAbout 4 kg, give or take 4 kg.\u201d":
					return "The tenth: %s" % ChetErrands.statement(one)
	return ""


func test_later_guesses_are_honest_ones() -> String:
	var held: int = 0
	for no: int in range(11, 2011):
		held += int(ChetErrands.holds(ChetErrands.crate(449, no, "torque_standard")))
	return "" if held > 1840 and held < 1980 else "About 95 %% should hold: %d of 2000." % held


func test_a_guess_is_the_crate_s_own() -> String:
	return _with_farm(func(farm: Node) -> String:
		open(farm)
		farm.send_with_chet("rotary_table", HOST)
		var why: String = Base.new()._reload(farm)
		if why != "" or state(farm).out != "rotary_table":
			return "A crate on the road is saved: %s" % why
		var due: Dictionary = ChetErrands.crate(farm.world_seed, 1, "rotary_table")
		randomize()
		if ChetErrands.crate(farm.world_seed, 1, "rotary_table") != due:
			return "The same after a load."
		if ChetErrands.crate(farm.world_seed + 1, 1, "rotary_table") == due or ChetErrands.crate(farm.world_seed, 2, "rotary_table").scale == due.scale:
			return "Another farm or crate is another one."
		var day: int = ChetErrands.back_day(farm)
		Base.set_day(day)
		farm._receive_oirm_returns(day)
		due["day"] = day
		return "" if state(farm).log == [due] else str(state(farm).log))


# --- Ten of them --------------------------------------------------------------------------------

func test_ten_crates_and_two_more() -> String:
	return _with_farm(func(farm: Node) -> String:
		open(farm)
		farm.certainty_quests()
		if farm.errands_stage != "open":
			return "He has called."
		var usual_xp: int = 0  # A certificate's own, every time.
		for no: int in range(1, 13):
			var xp: int = farm.lab_xp
			var money: int = farm.credits
			var fee: int = ChetErrands.fee(farm)
			var said: Array[String] = carry(farm)
			if state(farm).log.is_empty() or state(farm).log[-1].no != no or state(farm).out != "":
				return "Crate %d: %s, %s" % [no, state(farm), said]
			var his: Array = said.filter(func(line: String) -> bool: return line.begins_with("CHET: "))
			if his.size() != 1 or not his[0].contains(ChetErrands.statement(state(farm).log[-1])):
				return "One line a crate, crate %d: %s" % [no, his]
			if farm.credits != money - fee:
				return "No money in it, crate %d." % no
			if farm.errands_stage != ("done" if no >= 10 else "running") or QuestEngine.is_done(farm, ChetErrands.QUEST) != (no >= 10):
				return "Crate %d: '%s'." % [no, farm.errands_stage]
			if no == 1:
				usual_xp = farm.lab_xp - xp
			if farm.lab_xp - xp != usual_xp + (100 if no == 10 else 0):
				return "XP at the tenth only: crate %d, %d." % [no, farm.lab_xp - xp]
			if no == 7 and (ChetErrands.inside(farm) != 3 or state(farm).log.size() != 7):
				return "3 of 7: %d" % ChetErrands.inside(farm)
			if CertaintyCase.problem(farm.certainty_state) != "" or Base.new()._reload(farm) != "":
				return "Saves at crate %d: %s" % [no, farm.certainty_state]
			if ChetErrands.wall(farm).is_empty() != (no < 10):
				return "The stamp comes with the tenth: %d" % no
		var log: Array = state(farm).log
		if log.size() != 10 or log[0].no != 3 or log[-1].no != 12:
			return "The last ten: %s" % [log]
		return "" if ChetErrands.wall(farm).title.contains("4 kg") else str(ChetErrands.wall(farm)))


func test_the_wall_has_his_stamp() -> String:
	return _with_farm(func(farm: Node) -> String:
		open(farm)
		for want: bool in [false, true]:
			var has: bool = CertificateWall.earned_from(farm).any(func(entry: Dictionary) -> bool: return entry.get("id", "") == "stamp_chet_crates")
			if has != want:
				return "Stamp %s, wanted %s." % [has, want]
			for no: int in 10:
				carry(farm)
		return "")


func test_no_hurry() -> String:
	return _with_farm(func(farm: Node) -> String:
		open(farm)
		carry(farm)
		var was: Dictionary = state(farm).duplicate(true)
		var from: int = farm.phone_count
		for i: int in 30:
			Behalf.morning(farm)
		var nags: Array = Base.lines_since(farm, from).filter(func(line: String) -> bool: return line.begins_with("CHET: ") and line.contains("rate"))
		if state(farm) != was or not nags.is_empty():
			return "He waits quietly: %s, %s" % [state(farm), nags]
		stock(farm)
		carry(farm)
		return "" if state(farm).sent == 2 and state(farm).log.size() == 2 else str(state(farm)))


# --- Saves ----------------------------------------------------------------------------------------

func test_an_older_save_loads_and_he_calls() -> String:
	return _with_farm(func(farm: Node) -> String:
		Behalf.folded(farm)
		Base.set_day(60)
		var why: String = Base.new()._reload(farm)
		if why != "" or farm.certainty_state.has(ChetErrands.KEY):
			return "As it was: %s" % why
		Behalf.morning(farm)
		return "" if farm.errands_stage == "open" else "The next morning.")


func test_a_changed_save_is_turned_down() -> String:
	return _with_farm(func(farm: Node) -> String:
		open(farm)
		for i: int in 11:
			carry(farm)
		farm.send_with_chet("rotary_table", HOST)
		var good: Dictionary = farm.certainty_state.duplicate(true)
		if Base.new()._reload(farm) != "" or farm.certainty_state != good:
			return "The good one loads."
		var bad: Dictionary = {
			"no key": func(e: Dictionary) -> void: e.erase("sent"),
			"extra": func(e: Dictionary) -> void: e["more"] = 1,
			"day kind": func(e: Dictionary) -> void: e.day = 24.0,
			"day before the end": func(e: Dictionary) -> void: e.day = 20,
			"sent": func(e: Dictionary) -> void: e.sent = 13,
			"sent below": func(e: Dictionary) -> void: e.sent = -1,
			"sent kind": func(e: Dictionary) -> void: e.sent = "12",
			"out kind": func(e: Dictionary) -> void: e.out = 3,
			"out elsewhere": func(e: Dictionary) -> void: e.out = "torque_standard",
			"log short": func(e: Dictionary) -> void: e.log.pop_back(),
			"log kind": func(e: Dictionary) -> void: e.log = {},
			"row kind": func(e: Dictionary) -> void: e.log[0] = 4,
			"row number": func(e: Dictionary) -> void: e.log[0].no = 5,
			"row extra": func(e: Dictionary) -> void: e.log[0]["x"] = 1,
			"row id": func(e: Dictionary) -> void: e.log[0].id = "",
			"row day": func(e: Dictionary) -> void: e.log[1].day = e.log[0].day,
			"guess kind": func(e: Dictionary) -> void: e.log[0].guess = 4,
			"guess nan": func(e: Dictionary) -> void: e.log[0].guess = NAN,
			"guess big": func(e: Dictionary) -> void: e.log[0].guess = 1e9,
			"u below": func(e: Dictionary) -> void: e.log[0].u = -1.0,
			"scale none": func(e: Dictionary) -> void: e.log[0].scale = 0.0,
			"done early": func(e: Dictionary) -> void: e.done = 0,
			"done other day": func(e: Dictionary) -> void: e.done += 1,
		}
		for name: String in bad:
			var why: String = Base.new()._reload(farm, func(saved: Dictionary) -> void: bad[name].call(saved.certainty_state[ChetErrands.KEY]))
			if why == "" or farm.certainty_state != good:
				return "Should be refused: %s" % name
		var alone: String = Base.new()._reload(farm, func(saved: Dictionary) -> void:
			saved.certainty_state.erase(CollapseCase.KEY)
			saved.certainty_state.erase(OnBehalfCase.KEY))
		return "" if alone != "" else "Not without the company's end.")


# --- Words ------------------------------------------------------------------------------------------

func test_every_word_is_there_and_filled() -> String:
	return _with_farm(func(farm: Node) -> String:
		open(farm)
		var all: Array[String] = []
		for no: int in 12:
			all.append_array(carry(farm))
		for one: Dictionary in state(farm).log + [row(4.0, 0.0, 5.0), row(4.0, 0.2, 5.0)]:
			all.append_array([ChetErrands.statement(one), ChetErrands.verdict(one), ChetErrands.log_line(one), ChetErrands.note(one)])
		all.append(ChetErrands.wall(farm).title)
		for text: String in all:
			if text == "" or text.contains("{") or text.contains("[PLACEHOLDER]") or text.begins_with("Not sent"):
				return "Unfilled: '%s'" % text
		return "" if ChetErrands.line("sora").contains("concede") else "It concedes.")
