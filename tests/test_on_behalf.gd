extends RefCounted
## On Behalf Of: when the call comes, what each stop accepts, what the work rests on, the end, the
## tidy-up when nobody comes, the wall, saves and words.

const Rules: GDScript = preload("res://tests/test_certainty.gd")
const Collapse: GDScript = preload("res://tests/test_collapse.gd")
const Base: GDScript = preload("res://tests/test_form_t4.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const RIGHT: Dictionary = { "scale": ["write", "down", "honest"], "door": ["two", "setting"], "rover": ["two", "offset"] }

var _collapse: Collapse = Collapse.new()


func _with_farm(body: Callable) -> String:
	return _collapse._with_farm(body)


static func morning(farm: Node) -> void:
	Collapse.morning(farm)


static func today() -> int:
	return GameClock.get_day_index()


## The company folded this morning.
static func folded(farm: Node, subscribed: bool = false) -> void:
	Base.set_day(11)
	Rules.reach(farm, "subscribed" if subscribed else "heard")
	Collapse.wonky(farm, 11)
	Base.set_day(20)
	CollapseCase._fold(farm, 20)


## Dot is at the airlock, and her call is on the phone.
static func offered(farm: Node) -> void:
	folded(farm)
	Base.set_day(21)
	Rules._in_date(farm)
	farm.get_sensor(OnBehalfCase.MASS).cal_due_day = 81  # Held in date by the night itself while its scale waits for service.
	OnBehalfCase.dawn(farm, 21)


static func stand(farm: Node, job: String, who: String = HOST) -> void:
	var at: Vector2 = OnBehalfCase.spot(farm, job) + Vector2(1, 0)
	farm.player_places[who] = [ZonePresence.FARM, 0]
	farm._walkers().out[who] = [at.x, 0.0, at.y, 0.0, 0.0]


static func go(farm: Node, job: String, pick: String = "", who: String = HOST) -> Dictionary:
	stand(farm, job, who)
	return farm.on_behalf_step(job, int(OnBehalfCase.state_of(farm)[job]) if RIGHT.has(job) else 0, pick, who)


## All the right answers of one stop. The last reply.
static func do_stop(farm: Node, id: String) -> Dictionary:
	var last: Dictionary = {}
	for pick: String in RIGHT[id]:
		last = go(farm, id, pick)
	return last


static func state(farm: Node) -> Dictionary:
	return OnBehalfCase.state_of(farm)


# --- The call ---------------------------------------------------------------------------------

func test_the_call_comes_the_morning_after_and_never_twice() -> String:
	return _with_farm(func(farm: Node) -> String:
		for subscribed: bool in [false, true]:
			farm.certainty_state = {}
			folded(farm, subscribed)
			OnBehalfCase.dawn(farm, 20)
			if farm.on_behalf_stage != "" or OnBehalfCase.props_shown(farm):
				return "Not on the day it folds."
			var from: int = farm.phone_count
			morning(farm)
			if farm.on_behalf_stage != "offered" or not Rules._said(farm, from, OnBehalfCase.line(farm, "call")) or int(state(farm).day) != today():
				return "The next morning, subscribed %s: %s" % [subscribed, farm.certainty_state]
			if farm.quest_state.has(OnBehalfCase.QUEST):
				return "Not taken by itself."
			from = farm.phone_count
			for i: int in 3:
				morning(farm)
			if Rules._said(farm, from, OnBehalfCase.line(farm, "call")):
				return "Once is enough."
		return "")


func test_an_old_save_long_past_the_end_gets_the_call_once() -> String:
	return _with_farm(func(farm: Node) -> String:
		folded(farm)
		Base.set_day(60)
		var why: String = Base.new()._reload(farm)
		if why != "" or farm.certainty_state.has(OnBehalfCase.KEY):
			return "It loads as it was: %s" % why
		morning(farm)
		if farm.on_behalf_stage != "offered" or int(state(farm).day) != today():
			return "The next morning."
		for i: int in int(OnBehalfCase.num("MORNINGS")) + 3:
			morning(farm)
		return "" if farm.on_behalf_stage == "tidied" else farm.on_behalf_stage)


func test_nothing_before_the_end_of_the_company() -> String:
	return _with_farm(func(farm: Node) -> String:
		for stage: String in ["", "heard", "subscribed", "wonky"]:
			farm.certainty_state = {}
			if stage == "wonky":
				Collapse.wonky(farm)
			elif stage != "":
				Rules.reach(farm, stage)
			OnBehalfCase.dawn(farm, 30)
			if farm.on_behalf_stage != "" or OnBehalfCase.is_here(farm, 30):
				return "Not at %s." % stage
			if farm.on_behalf_step("scale", 0, "write").ok or farm.on_behalf_step("hear", 0, "").ok:
				return "Nothing to do at %s." % stage
		return "")


func test_nobody_comes_and_she_tidies_up() -> String:
	return _with_farm(func(farm: Node) -> String:
		offered(farm)
		farm.certainty_quests()
		var credits: int = farm.credits
		var from: int = farm.phone_count
		var wait: int = int(OnBehalfCase.num("MORNINGS"))
		OnBehalfCase.dawn(farm, 21 + wait - 1)
		if farm.on_behalf_stage != "offered":
			return "Too early."
		Base.set_day(21 + wait)
		OnBehalfCase.dawn(farm, 21 + wait)
		farm.certainty_quests()
		if farm.on_behalf_stage != "tidied" or OnBehalfCase.props_shown(farm) or OnBehalfCase.is_here(farm, 21 + wait) or not Rules._said(farm, from, OnBehalfCase.line(farm, "call_tidied")):
			return "She tidies up: %s" % farm.certainty_state
		if not QuestEngine.is_done(farm, OnBehalfCase.QUEST) or farm.credits != credits or not farm.quest_state[OnBehalfCase.QUEST].steps_done.is_empty():
			return "The quest closes itself, unpaid: %s" % [farm.quest_state.get(OnBehalfCase.QUEST)]
		if not OnBehalfCase.wall(farm).is_empty() or go(farm, "hear").ok:
			return "There is nothing left to do."
		return "" if CertaintyCase.problem(farm.certainty_state) == "" else "It should still load.")


func test_once_heard_she_waits_for_good() -> String:
	return _with_farm(func(farm: Node) -> String:
		offered(farm)
		if not go(farm, "hear").ok or go(farm, "hear").ok or farm.on_behalf_stage != "heard" or not farm.quest_state.has(OnBehalfCase.QUEST):
			return "Heard once: %s" % state(farm)
		OnBehalfCase.dawn(farm, 90)
		return "" if farm.on_behalf_stage == "heard" and OnBehalfCase.is_here(farm, 90) else "She should wait.")


# --- What it rests on -----------------------------------------------------------------------------

func test_the_tin_as_it_is_is_wrong_and_costs_a_little_time() -> String:
	return _with_farm(func(farm: Node) -> String:
		offered(farm)
		if go(farm, "ref", "lab").ok:
			return "She talks first."
		go(farm, "hear")
		var before: float = GameClock.elapsed_days
		var answer: Dictionary = go(farm, "ref", "tin")
		if answer.ok or answer.line != OnBehalfCase.line(farm, "ref_tin") or state(farm).ref != "":
			return "Out of its interval: %s" % answer
		return "" if is_equal_approx((GameClock.elapsed_days - before) * 24.0, OnBehalfCase.num("WRONG_H")) else "It costs WRONG_H.")


func test_the_tin_comes_back_from_oirm() -> String:
	return _with_farm(func(farm: Node) -> String:
		offered(farm)
		go(farm, "hear")
		if not go(farm, "ref", "send").ok or state(farm).back != today() + int(OnBehalfCase.num("OIRM_DAYS")) or farm.on_behalf_stage != "heard":
			return "Away: %s" % state(farm)
		if go(farm, "ref", "send").ok or go(farm, "ref", "tin").ok:
			return "It is away."
		var waits: Dictionary = go(farm, "scale", "write")
		if waits.ok or waits.line != OnBehalfCase.line(farm, "wait_tin") or not waits.line.contains(SP811.integer(int(state(farm).back))):
			return "Nothing to measure against: %s" % waits
		var from: int = farm.phone_count
		while state(farm).ref == "sent" and today() < 30:
			morning(farm)
		if state(farm).ref != "tin" or today() != 23 or state(farm).back != 0 or not Rules._said(farm, from, OnBehalfCase.line(farm, "tin_back")) or farm.on_behalf_stage != "referenced":
			return "Back on day 23: day %d, %s" % [today(), state(farm)]
		return "" if do_stop(farm, "scale").ok and not go(farm, "ref", "lab").ok else "It carries the work.")


func test_the_labs_own_carry_it_and_are_not_touched() -> String:
	return _with_farm(func(farm: Node) -> String:
		offered(farm)
		go(farm, "hear")
		for id: String in [OnBehalfCase.MASS, OnBehalfCase.TABLE_ID]:
			if OnBehalfCase.tur(farm, id) < CalUncertainty.tur_clean():
				return "%s: %s" % [id, OnBehalfCase.tur(farm, id)]
		var sensors: Array = []
		for id: String in farm.unit_ids() + farm.standard_ids():
			sensors.append([id, farm.get_sensor(id).error, farm.get_sensor(id).cal_due_day])
		var log_size: int = farm.calibration_history.size() if "calibration_history" in farm else 0
		if not go(farm, "ref", "lab").ok or farm.on_behalf_stage != "referenced":
			return "In date and good enough: %s" % OnBehalfCase.lab_problem(farm)
		for id: String in RIGHT:
			if not do_stop(farm, id).ok:
				return id
		var after: Array = []
		for id: String in farm.unit_ids() + farm.standard_ids():
			after.append([id, farm.get_sensor(id).error, farm.get_sensor(id).cal_due_day])
		return "" if sensors == after and farm.on_behalf_stage == "worked" and (not "calibration_history" in farm or log_size == farm.calibration_history.size()) else "The lab's own things were touched.")


func test_a_standard_that_is_missing_or_out_of_date_is_named() -> String:
	return _with_farm(func(farm: Node) -> String:
		for id: String in [OnBehalfCase.MASS, OnBehalfCase.TABLE_ID]:
			var named: String = farm.instrument_name(id, true)
			for how: String in ["not owned", "overdue", "at OIRM", "suspect"]:
				farm.certainty_state = {}
				offered(farm)
				go(farm, "hear")
				var owned: Variant = farm.owned_standards.duplicate(true)
				match how:
					"not owned":
						farm.owned_standards.erase(id)
					"overdue":
						farm.get_sensor(id).cal_due_day = 2
					"at OIRM":
						farm.at_oirm[id] = 40
					"suspect":
						farm.suspect_units[id] = 3
				var before: float = GameClock.elapsed_days
				var answer: Dictionary = go(farm, "ref", "lab")
				if answer.ok or not answer.line.contains(named) or answer.line.contains("{") or state(farm).ref != "" or GameClock.elapsed_days != before:
					return "%s, %s: %s" % [id, how, answer]
				if not go(farm, "ref", "send").ok:
					return "The tin can still go."
				farm.owned_standards = owned
				farm.at_oirm.clear()
				farm.suspect_units.clear()
		return "")


func test_a_standard_that_lapses_halfway_stops_the_work_and_opens_the_choice_again() -> String:
	return _with_farm(func(farm: Node) -> String:
		offered(farm)
		go(farm, "hear")
		go(farm, "ref", "lab")
		do_stop(farm, "door")
		farm.get_sensor(OnBehalfCase.MASS).cal_due_day = 2
		if go(farm, "scale", "write").ok or not OnBehalfCase.ref_open(farm):
			return "Overdue halfway."
		if not go(farm, "ref", "send").ok or not OnBehalfCase.stop_done(farm, "door") or CertaintyCase.problem(farm.certainty_state) != "":
			return "The tin instead, and the door stays done: %s" % state(farm)
		return "")


# --- The stops ----------------------------------------------------------------------------------------

func test_every_answer_of_every_step() -> String:
	return _with_farm(func(farm: Node) -> String:
		offered(farm)
		go(farm, "hear")
		go(farm, "ref", "lab")
		for id: String in RIGHT:
			var steps: Array = DataManager.get_value(OnBehalfCase.TABLE, "stops/%s/steps" % id, [])
			if steps.size() != OnBehalfCase.STOPS[id] or steps.size() != RIGHT[id].size():
				return "%s has %d steps." % [id, steps.size()]
			for at: int in steps.size():
				if steps[at].options.size() != 3 or steps[at].right != RIGHT[id][at]:
					return "%s %d: three answers, one of them right." % [id, at]
				var reasons: Array[String] = []
				for pick: String in steps[at].options:
					if pick == steps[at].right:
						continue
					GameClock.elapsed_days = 21.1
					var before: float = GameClock.elapsed_days
					var answer: Dictionary = go(farm, id, pick)
					if answer.ok or state(farm)[id] != at or answer.line.length() < 40 or answer.line.contains("{") or answer.line in reasons:
						return "%s %d %s: %s" % [id, at, pick, answer]
					if not is_equal_approx((GameClock.elapsed_days - before) * 24.0, OnBehalfCase.num("WRONG_H")):
						return "A wrong answer costs a little time."
					reasons.append(answer.line)
				for bad: String in ["", "nothing", "x".repeat(400)]:
					if go(farm, id, bad).ok:
						return "There is no such answer."
				if farm.on_behalf_step(id, at + 1, RIGHT[id][at]).ok or farm.on_behalf_step(id, -1, RIGHT[id][at]).ok:
					return "The step on the screen has to be the open one."
				var now: float = GameClock.elapsed_days
				if not go(farm, id, RIGHT[id][at]).ok or state(farm)[id] != at + 1 or GameClock.elapsed_days != now:
					return "%s %d: the right one." % [id, at]
				if farm.on_behalf_step(id, at, RIGHT[id][at]).ok:
					return "Sent twice, it counts once."
			if not OnBehalfCase.stop_done(farm, id):
				return id
		return "" if farm.on_behalf_stage == "worked" else farm.on_behalf_stage)


func test_work_before_its_reference_rests_on_nothing() -> String:
	return _with_farm(func(farm: Node) -> String:
		for id: String in RIGHT:
			farm.certainty_state = {}
			offered(farm)
			var last: Dictionary = do_stop(farm, id)
			if last.ok or last.line != OnBehalfCase.line(farm, "hollow") or state(farm)[id] != 0 or OnBehalfCase.stop_done(farm, id):
				return "%s: %s %s" % [id, last, state(farm)]
			if farm.on_behalf_stage != "heard" or not go(farm, "ref", "lab").ok or not do_stop(farm, id).ok:
				return "Then again, on something: %s" % state(farm)
		return "")


## The way round it: everything but the last step against the expired tin, then a reference, then the last.
func test_a_new_reference_starts_half_done_work_again() -> String:
	return _with_farm(func(farm: Node) -> String:
		for pick: String in ["lab", "send"]:
			for id: String in RIGHT:
				farm.certainty_state = {}
				offered(farm)
				go(farm, "hear")
				var last: String = RIGHT[id][-1]
				for early: String in RIGHT[id].slice(0, -1):
					go(farm, id, early)
				if state(farm)[id] != RIGHT[id].size() - 1:
					return "Begun: %s" % state(farm)
				var answer: Dictionary = go(farm, "ref", pick)
				if not answer.ok or not answer.line.ends_with(OnBehalfCase.line(farm, "retake")) or state(farm)[id] != 0:
					return "%s, %s: %s %s" % [id, pick, answer, state(farm)]
				if pick == "send":
					OnBehalfCase.dawn(farm, int(state(farm).back))
				if state(farm).ref != ("tin" if pick == "send" else "lab") or farm.on_behalf_step(id, RIGHT[id].size() - 1, last).ok or go(farm, id, last).ok or state(farm)[id] != 0:
					return "%s, %s: the last step alone: %s" % [id, pick, state(farm)]
				if not do_stop(farm, id).ok or not OnBehalfCase.stop_done(farm, id):
					return "%s, %s: all of it again." % [id, pick]
		return "")


func test_a_reference_that_changes_halfway_never_mixes_with_the_old_one() -> String:
	return _with_farm(func(farm: Node) -> String:
		offered(farm)
		go(farm, "hear")
		if go(farm, "ref", "send").line.contains(OnBehalfCase.line(farm, "retake")) or go(farm, "ref", "lab").line.contains(OnBehalfCase.line(farm, "retake")):
			return "Nothing was begun."
		do_stop(farm, "scale")
		go(farm, "door", "two")
		go(farm, "rover", "two")
		farm.get_sensor(OnBehalfCase.MASS).cal_due_day = 2
		if not go(farm, "ref", "send").line.ends_with(OnBehalfCase.line(farm, "retake")):
			return "It should say why."
		if state(farm).door != 0 or state(farm).rover != 0 or not OnBehalfCase.stop_done(farm, "scale"):
			return "Half-done ones again, the finished one stays: %s" % state(farm)
		OnBehalfCase.dawn(farm, int(state(farm).back))
		if state(farm).ref != "tin" or state(farm).scale_on != "lab" or not OnBehalfCase.prop_word(farm, "scale", "mark").contains("± 0.006)") or CertaintyCase.problem(farm.certainty_state) != "":
			return "The scale keeps what it was finished against: %s" % state(farm)
		return "" if do_stop(farm, "door").ok and do_stop(farm, "rover").ok and farm.on_behalf_stage == "worked" else "And on: %s" % state(farm))


func test_the_scale_states_the_uncertainty_of_what_it_was_measured_against() -> String:
	return _with_farm(func(farm: Node) -> String:
		for ref: String in ["lab", "tin"]:
			farm.certainty_state = {}
			offered(farm)
			go(farm, "hear")
			go(farm, "ref", "lab" if ref == "lab" else "send")
			if ref == "tin":
				OnBehalfCase.dawn(farm, int(state(farm).back))
			var u: String = "(5.000 ± %s) kg" % ("0.006" if ref == "lab" else "0.002")
			go(farm, "scale", "write")
			go(farm, "scale", "down")
			var options: Dictionary = OnBehalfCase.step_now(farm, "scale").options
			var exact: String = go(farm, "scale", "exact").line
			if str(options.honest.caption).format(OnBehalfCase.words(farm)) != u or not exact.contains(u.get_slice("± ", 1).trim_suffix(") kg")):
				return "%s: the choice says %s" % [ref, OnBehalfCase.words(farm).u]
			if not go(farm, "scale", "honest").line.contains(u) or state(farm).scale_on != ref:
				return "%s: as-left" % ref
			for key: String in ["mark", "text"]:
				if not OnBehalfCase.prop_word(farm, "scale", key).contains(u):
					return "%s, %s: %s" % [ref, key, OnBehalfCase.prop_word(farm, "scale", key)]
			if not OnBehalfCase.lines(farm, "certificate").any(func(part: String) -> bool: return part.contains("± 0.002)")):
				return "The tin's certificate stays as it is."
		var bench: Dictionary = CalUncertainty.budget(DriftingSensor.new(), farm.get_sensor(OnBehalfCase.MASS))
		var ours: Dictionary = OnBehalfCase.budget(farm.get_sensor(OnBehalfCase.MASS))
		if not is_equal_approx(bench.u_spec, ours.u_spec) or not is_equal_approx(bench.u_cert, ours.u_cert) or not is_equal_approx(ours.tur, OnBehalfCase.tur(farm, OnBehalfCase.MASS)):
			return "The bench's own sums: %s, %s" % [bench, ours]
		return "" if ours.clean else "At least 4 to 1: %s" % ours.tur)


func test_the_stops_go_in_any_order() -> String:
	return _with_farm(func(farm: Node) -> String:
		for order: Array in [["scale", "door", "rover"], ["rover", "door", "scale"], ["door", "rover", "scale"]]:
			farm.certainty_state = {}
			offered(farm)
			go(farm, "hear")
			go(farm, "ref", "lab")
			for id: String in order:
				if go(farm, "label", "warm").ok or OnBehalfCase.next_spot(farm) == OnBehalfCase.spot(farm, "dot"):
					return "Not finished yet."
				do_stop(farm, id)
			if farm.on_behalf_stage != "worked" or OnBehalfCase.next_spot(farm) != OnBehalfCase.spot(farm, "dot"):
				return str(order)
		return "")


func test_no_answer_costs_the_night() -> String:
	return _with_farm(func(farm: Node) -> String:
		offered(farm)
		go(farm, "hear")
		var waits: bool = GameClock.morning_waits
		GameClock.morning_waits = true
		GameClock.elapsed_days = 21.999
		var answer: Dictionary = go(farm, "ref", "tin")
		var same: bool = is_equal_approx(GameClock.elapsed_days, 21.999)
		GameClock.morning_waits = waits
		return "" if not answer.ok and answer.line == farm.NO_TIME_TONIGHT and same else str(answer))


func test_only_a_player_on_foot_and_near() -> String:
	return _with_farm(func(farm: Node) -> String:
		offered(farm)
		var before: Dictionary = farm.certainty_state.duplicate(true)
		for id: String in ["hear", "scale", "door", "rover"]:
			stand(farm, id)
			var at: Array = farm._walkers().out[HOST]
			at[0] += 20.0
			if farm.on_behalf_step(id, 0, "" if id == "hear" else RIGHT[id][0]).ok:
				return "%s from 20 m off." % id
			farm._walkers().out.erase(HOST)
			if farm.on_behalf_step(id, 0, "" if id == "hear" else RIGHT[id][0]).ok:
				return "%s from a rover." % id
			if go(farm, id, "" if id == "hear" else RIGHT[id][0], farm.MANAGER_ID).ok or go(farm, id, "" if id == "hear" else RIGHT[id][0], "nobody").ok:
				return "%s by somebody who isn't playing." % id
		stand(farm, "hear")
		if farm.on_behalf_step("dance", 0, "").ok or farm.on_behalf_step("hear", 1, "").ok or farm.on_behalf_step("hear", 0, "x").ok:
			return "No such job."
		return "" if farm.certainty_state == before else "Nothing should have moved.")


# --- The end ------------------------------------------------------------------------------------------------

func test_each_label_ends_it_once_and_hangs_the_stamp() -> String:
	return _with_farm(func(farm: Node) -> String:
		for pick: String in OnBehalfCase.LABELS:
			farm.certainty_state = {}
			farm.quest_state.erase(OnBehalfCase.QUEST)
			offered(farm)
			go(farm, "hear")
			go(farm, "ref", "lab")
			for id: String in RIGHT:
				do_stop(farm, id)
			if go(farm, "label", "green").ok or not OnBehalfCase.wall(farm).is_empty():
				return "Not one of the three."
			var credits: int = farm.credits
			var xp: int = farm.lab_xp
			var from: int = farm.phone_count
			if not go(farm, "label", pick).ok or go(farm, "label", "dry").ok or state(farm).label != pick or farm.on_behalf_stage != "done":
				return "%s: %s" % [pick, state(farm)]
			if not QuestEngine.is_done(farm, OnBehalfCase.QUEST) or farm.credits != credits or farm.lab_xp - xp != 100 or farm.phone_count == from:
				return "Lab XP, no credits, and a word: %d CR, %d XP" % [farm.credits - credits, farm.lab_xp - xp]
			var stamps: Array = CertificateWall.earned_from(farm).filter(func(one: Dictionary) -> bool: return one.id == "stamp_on_behalf")
			if stamps.size() != 1 or stamps[0].title != "RETURNED TO SPEC, day 21 (on behalf of: the colony)":
				return "The wall: %s" % [stamps]
			if not OnBehalfCase.is_here(farm, 21) or OnBehalfCase.is_here(farm, 22) or not OnBehalfCase.props_shown(farm):
				return "She goes home; the three stay."
			var kept: Dictionary = farm.certainty_state.duplicate(true)
			for day: int in [22, 23, 60]:
				OnBehalfCase.dawn(farm, day)
			if farm.certainty_state != kept:
				return "It stays as it is."
		return "")


func test_the_same_for_a_lab_that_is_out_of_spec_itself() -> String:
	return _with_farm(func(farm: Node) -> String:
		offered(farm)
		farm.credibility = 5
		go(farm, "hear")
		if not go(farm, "ref", "lab").ok:
			return "Only its standards count."
		for id: String in RIGHT:
			do_stop(farm, id)
		return "" if go(farm, "label", "plain").ok and not OnBehalfCase.wall(farm).is_empty() else "The same end.")


# --- The recovery jobs its stamp opens ------------------------------------------------------------------------

## The label is on: the colony is returned to spec.
static func finished(farm: Node) -> void:
	offered(farm)
	go(farm, "hear")
	go(farm, "ref", "lab")
	for id: String in RIGHT:
		do_stop(farm, id)
	go(farm, "label", "plain")


static func recovery_ids() -> Array:
	return (DataManager.get_value(&"economy", "jobs/recovery", []) as Array).map(func(one: Dictionary) -> String: return one.id)


## The recovery jobs on the boards of the next `mornings`, each done on the day it is offered.
static func recovery_round(farm: Node, mornings: int) -> Array:
	var got: Array = []
	for i: int in mornings:
		GameClock.elapsed_days += 1.0
		farm.refresh_job_board(today())
		for offer: Dictionary in farm.job_board.filter(func(one: Dictionary) -> bool: return one.get("recovery", false)):
			got.append(offer.id)
			farm.job_log.append({ "recovery": offer.id })
	return got


func test_a_clean_lab_gets_the_recovery_jobs_once() -> String:
	return _with_farm(func(farm: Node) -> String:
		offered(farm)
		go(farm, "hear")
		go(farm, "ref", "lab")
		for id: String in RIGHT:
			do_stop(farm, id)
		if farm.on_behalf_stage != "worked" or not recovery_round(farm, 2).is_empty():
			return "Not before the label is on."
		go(farm, "label", "plain")
		if RecoveryChain.stamp_day(farm) != -1 or RecoveryChain.certificate_day(farm) != -1 or farm.recal_stage != "":
			return "The lab itself has returned from nowhere: %s" % farm.recal_state
		var got: Array = recovery_round(farm, recovery_ids().size() + 3)
		return "" if got == recovery_ids() and got.size() == 3 else "Each of them, one a morning, and then no more: %s" % [got])


func test_the_long_recals_own_stamp_still_opens_them() -> String:
	return _with_farm(func(farm: Node) -> String:
		offered(farm)
		farm.recal_state.stamps = [9]
		if farm.on_behalf_stage != "offered" or recovery_round(farm, 6) != recovery_ids():
			return "With the lab's own stamp and nothing done for the colony."
		return "")


func test_both_stamps_give_one_round() -> String:
	for own_first: bool in [true, false]:
		var why: String = _with_farm(func(farm: Node) -> String:
			var own: Callable = func() -> void: farm.recal_state.stamps = [today()]
			offered(farm)
			var got: Array = []
			for first: bool in [true, false]:
				if first == own_first:
					own.call()
				else:
					finished(farm)
				got.append_array(recovery_round(farm, 2 if first else 6))
			return "" if got == recovery_ids() and farm.on_behalf_stage == "done" else "The lab's own first, %s: %s" % [own_first, got])
		if why != "":
			return why
	return ""


## Nobody came, so the colony isn't returned to spec by this lab.
func test_a_tidied_end_opens_nothing() -> String:
	return _with_farm(func(farm: Node) -> String:
		offered(farm)
		OnBehalfCase.dawn(farm, 21 + int(OnBehalfCase.num("MORNINGS")))
		return "" if farm.on_behalf_stage == "tidied" and recovery_round(farm, 3).is_empty() else "At '%s'." % farm.on_behalf_stage)


## A save from before its stamp opened them has no more in it than the stamp.
func test_an_old_save_already_done_gets_them_from_the_next_morning() -> String:
	return _with_farm(func(farm: Node) -> String:
		finished(farm)
		Base.set_day(60)
		farm.job_board.clear()
		var kept: Dictionary = farm.certainty_state.duplicate(true)
		var why: String = Base.new()._reload(farm)
		if why != "" or farm.certainty_state != kept or farm.on_behalf_stage != "done":
			return "It loads as it was: %s" % why
		if recovery_round(farm, 1) != [recovery_ids()[0]]:
			return "The first is on the next morning's board."
		why = Base.new()._reload(farm)
		return "" if why == "" and recovery_round(farm, 6) == recovery_ids().slice(1) else "And after another load only the rest: %s" % why)


# --- Saves and words -------------------------------------------------------------------------------------------

func test_saves_at_every_stage_and_no_bad_ones() -> String:
	return _with_farm(func(farm: Node) -> String:
		var form: Base = Base.new()
		offered(farm)
		for doing: Array in [[], ["hear", ""], ["door", "two"], ["ref", "send"], ["ref", "lab"], ["scale", "write"], ["scale", "down"], ["scale", "honest"], ["door", "two"], ["door", "setting"], ["rover", "two"], ["rover", "offset"], ["label", "dry"]]:
			if not doing.is_empty():
				Rules._in_date(farm)
				var answer: Dictionary = go(farm, doing[0], doing[1])
				if not answer.ok:
					return "%s: %s" % [doing, answer]
			var kept: Dictionary = farm.certainty_state.duplicate(true)
			var why: String = form._reload(farm)
			if why != "" or farm.certainty_state != kept:
				return "%s: %s" % [doing, why]
		var good: Dictionary = farm.certainty_state.duplicate(true)
		if CertaintyCase.problem(good) != "":
			return "This one is right."
		for change: Dictionary in [{ "day": 20 }, { "day": 21.0 }, { "heard": 1 }, { "heard": false }, { "ref": "" }, { "ref": "sent" }, { "ref": "moon" }, { "ref": 3 }, { "back": 30 }, { "back": -1 },
				{ "scale": 2 }, { "scale": 4 }, { "door": -1 }, { "rover": 1.0 }, { "label": "" }, { "label": "green" }, { "label": 2 }, { "done": 0 }, { "done": 3 }, { "tidied": 40 }, { "scale_on": "" }, { "scale_on": "tin" }, { "scale_on": "sent" }, { "scale_on": 1 }, { "more": 1 }]:
			var bad: Dictionary = good.duplicate(true)
			(bad.on_behalf as Dictionary).merge(change, true)
			if CertaintyCase.problem(bad) == "" or form._reload(farm, func(saved: Dictionary) -> void: saved.certainty_state = bad) == "":
				return "%s loads." % change
		for key: String in OnBehalfCase.KEYS:
			var short: Dictionary = good.duplicate(true)
			short.on_behalf.erase(key)
			if CertaintyCase.problem(short) == "":
				return "It loads without %s." % key
		var early: Dictionary = good.duplicate(true)
		early.collapse.folded = 0
		var alone: Dictionary = good.duplicate(true)
		alone.erase("collapse")
		return "" if CertaintyCase.problem(early) != "" and CertaintyCase.problem(alone) != "" and CertaintyCase.problem(good.merged({ "on_behalf": null }, true)) != "" else "Not before the end.")


func _strings(value: Variant, out: Array[String]) -> void:
	if value is String:
		out.append(value)
	elif value is Array:
		for one: Variant in value:
			_strings(one, out)
	elif value is Dictionary:
		for key: String in value:
			if not key.begins_with("_"):
				_strings(value[key], out)


func test_every_word_is_filled_and_in_the_fonts() -> String:
	return _with_farm(func(farm: Node) -> String:
		offered(farm)
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/on_behalf.json"))
		var all: Array[String] = []
		_strings(raw, all)
		var more: Dictionary = { "name": "x", "why": "x", "tur": "4", "floor": "4", "mass_set": "x", "table": "x", "tur_mass": "10", "tur_angle": "50", "how": "x", "label": "x", "day": "21" }
		for text: String in all:
			var said: String = text.format(OnBehalfCase.words(farm)).format(more)
			if said.contains("{") or said.contains("%s") or said.contains("[PLACEHOLDER]") or said.contains("'"):
				return said
		for key: String in OnBehalfCase.DEFAULTS:
			if not raw.model.has(key):
				return "No number for %s." % key
		if OnBehalfCase.prop_word(farm, "scale", "mark") != "(5.000 ± 0.002) kg\nHello.":
			return OnBehalfCase.prop_word(farm, "scale", "mark")
		return "")
