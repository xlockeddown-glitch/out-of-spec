extends RefCounted
## The collapse: when it comes, what is suspect, the audits after it, the walk-ins, the end, Vance's
## two versions and saves.

const Rules: GDScript = preload("res://tests/test_certainty.gd")
const Base: GDScript = preload("res://tests/test_form_t4.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const HYGRO: String = "hygrometer"

var _rules: Rules = Rules.new()


func _with_farm(body: Callable) -> String:
	return _rules._with_farm(func(farm: Node) -> String:
		farm.audit_grace_used = true
		return body.call(farm))


static func _said(farm: Node, from: int, what: String) -> bool:
	return Rules._said(farm, from, what)


static func today() -> int:
	return GameClock.get_day_index()


## The colony is wonky since `day`, and the clock is at that morning's 08:00.
static func wonky(farm: Node, day: int = 11) -> void:
	Base.set_day(day)
	if farm.certainty_stage == "":
		Rules.reach(farm, "heard")
	CollapseCase._collapse(farm, day)
	farm.certainty_quests()


## Puts the player on foot beside the walk-in.
static func walk_up(farm: Node, who: String = HOST, off: Vector2 = Vector2(1, 0)) -> void:
	var at: Vector2 = CollapseCase.spot(farm) + off
	farm.player_places[who] = [ZonePresence.FARM, 0]
	farm._walkers().out[who] = [at.x, 0.0, at.y, 0.0, 0.0]


## A morning, with every instrument kept in date and nothing broken by the wait.
static func morning(farm: Node) -> void:
	Rules._in_date(farm)
	Base.sleep(farm)
	Rules._in_date(farm)


static func _suspects(farm: Node) -> Array:
	var out: Array = farm.suspect_units.keys()
	out.sort()
	return out


# --- When it comes ----------------------------------------------------------------------

func test_it_comes_some_mornings_after_the_call_with_days_before_the_audit() -> String:
	return _with_farm(func(farm: Node) -> String:
		var wait: int = int(CollapseCase.num("DAYS_AFTER_CALL"))
		var lead: int = int(CollapseCase.num("AUDIT_LEAD"))
		Rules.reach(farm, "called")
		for i: int in wait + 6:
			morning(farm)
		if farm.collapse_stage != "":
			return "Nobody has answered the call yet."
		farm.certainty_step("hear")
		var heard: int = today()
		while farm.collapse_stage == "" and today() < heard + 40:
			morning(farm)
		var day: int = int(farm.certainty_state.collapse.day)
		if farm.collapse_stage != "wonky" or day != today() or day < heard + wait or day > heard + wait + 5:
			return "Heard on day %d, wonky on day %d." % [heard, day]
		if farm.next_audit_day(day) - day < lead or farm.next_audit_day(day - 1) == day or not farm.quest_state.has("mass_approx"):
			return "Day %d is too near an audit, or there is no quest." % day
		return "" if farm.audit_log.all(func(one: Dictionary) -> bool: return one.day != day) else "There was an audit that morning.")


func test_the_mornings_it_waits_out() -> String:
	return _with_farm(func(farm: Node) -> String:
		Rules.reach(farm, "heard")
		var cadence: int = farm.next_audit_day(0)
		var first: int = today() + int(CollapseCase.num("DAYS_AFTER_CALL"))
		var due: Array[int] = []
		for day: int in range(today(), first + cadence):
			if CollapseCase.is_due(farm, day):
				due.append(day)
				if day < first or farm.next_audit_day(day - 1) == day or farm.next_audit_day(day) - day < int(CollapseCase.num("AUDIT_LEAD")):
					return "Not on day %d." % day
		if due.is_empty():
			return "It never comes."
		farm.master_audit = { "status": "booked", "start_day": due[0], "days_done": 0, "cooldown_until": 0, "passed_day": -1 }
		if CollapseCase.is_due(farm, due[0]):
			return "Not with a master audit booked."
		farm.master_audit = {}
		farm.audit_held_day = due[0] - 1
		if CollapseCase.is_due(farm, due[0]):
			return "Not while an audit is held."
		farm.audit_held_day = 0
		farm.recal_state["audit"] = due[0]
		if CollapseCase.is_due(farm, due[0]):
			return "Not with the Long Recal's strict audit asked for."
		farm.recal_state["audit"] = -1
		farm.shuttle_trips[HOST] = { "moon": "phobos" }
		var away: bool = CollapseCase.is_due(farm, due[0])
		farm.shuttle_trips.clear()
		if away or not CollapseCase.is_due(farm, due[0]):
			return "Not with everybody away."
		farm.certainty_state.ever[HYGRO] = today()
		Rules.let_go(farm, HYGRO)
		var standard: String = farm.get_sensor(HYGRO).calibrated_by
		if standard not in farm.standard_ids() or CertaintyCase.touched(farm) != [HYGRO] or not CollapseCase.is_due(farm, due[0]):
			return "The hygrometer would be recalled: %s" % [CertaintyCase.touched(farm)]
		for id: String in farm.standard_ids():
			farm.at_oirm = { id: due[0] + 3 }
			if CollapseCase.is_due(farm, due[0]) == (id == standard):
				return "It waits for the one standard that could redo it, and %s is away." % id
		farm.at_oirm = {}
		farm.certainty_state.ever.clear()
		FarmCommands.guest = true
		var before: Dictionary = farm.certainty_state.duplicate(true)
		CertaintyCase.dawn(farm, due[0])
		FarmCommands.guest = false
		return "" if farm.certainty_state == before else "Only the host's mornings count.")


# --- What is suspect ----------------------------------------------------------------------

func test_a_farm_that_never_had_a_sticker_loses_nothing() -> String:
	return _with_farm(func(farm: Node) -> String:
		for clean: bool in [true, false]:
			farm.certainty_state = {}
			Rules.reach(farm, "heard")
			if not clean:
				Rules.let_go(farm, HYGRO)
			var credits: int = farm.credits
			var from: int = farm.phone_count
			wonky(farm)
			if not farm.suspect_units.is_empty() or farm.credits != credits:
				return "Suspect: %s" % farm.suspect_units
			if not _said(farm, from, CollapseCase.line("collapse_island" if clean else "collapse_never")):
				return "It should hear the right line: %s" % [Base.lines_since(farm, from)]
		return "")


func test_overdue_ones_are_recalled_and_calibrated_ones_are_not() -> String:
	return _with_farm(func(farm: Node) -> String:
		Rules.reach(farm, "subscribed")
		var tagged: String = farm.STEERING_ID
		var standard: String = farm.standard_ids()[0]
		var redone: String = farm.unit_ids().filter(func(id: String) -> bool: return id not in [HYGRO, tagged])[0]
		for id: String in [HYGRO, tagged, redone, standard]:
			Rules.let_go(farm, id)
		CertaintyCase._put_on(farm, today())
		farm.set_tag_out(tagged, true)
		farm.get_sensor(standard).cal_due_day = 60
		if not farm.calibrate(redone).traceable:
			return "The calibration should count."
		var from: int = farm.phone_count
		wonky(farm)
		var want: Array = [HYGRO, tagged]
		want.sort()
		if _suspects(farm) != want or farm.suspect_units[HYGRO] != 11 or CollapseCase.still_suspect(farm).size() != 2:
			return "Suspect: %s" % farm.suspect_units
		if not _said(farm, from, "so we can't trust ") or not _said(farm, from, "day 15") or _said(farm, from, farm.instrument_name(redone)):
			return "The phone: %s" % [Base.lines_since(farm, from)]
		var parts: Dictionary = DriftExposure.of(farm, 11, farm.tagged_out()).parts
		if parts[tagged].severity != 0.0 or parts[HYGRO].severity < 1.0 or TagOut.sticker(farm, HYGRO, 11) != "Recalled":
			return "A tagged one is out of use, and the other counts: %s, '%s'" % [parts, TagOut.sticker(farm, HYGRO, 11)]
		if not farm.calibrate(HYGRO).traceable or farm.suspect_units.has(HYGRO):
			return "A traceable calibration clears it."
		farm.calibrate(tagged)
		return "" if farm.suspect_units.is_empty() and farm.tagged_out().is_empty() and CollapseCase.still_suspect(farm).is_empty() else "The tag and the recall go together.")


func test_all_calibrated_in_time_and_an_older_recall() -> String:
	return _with_farm(func(farm: Node) -> String:
		Rules.reach(farm, "subscribed")
		Rules.let_go(farm, HYGRO)
		CertaintyCase._put_on(farm, today())
		farm.calibrate(HYGRO)
		farm.get_sensor(HYGRO).cal_due_day = 60
		var from: int = farm.phone_count
		wonky(farm)
		if not farm.suspect_units.is_empty() or not _said(farm, from, CollapseCase.line("collapse_redone")):
			return "Nothing to redo: %s" % [Base.lines_since(farm, from)]
		farm.certainty_state = {}
		Base.set_day(7)
		Rules.reach(farm, "subscribed")
		Rules.let_go(farm, HYGRO)
		CertaintyCase._put_on(farm, today())
		farm.suspect_units[HYGRO] = 3
		if CertaintyCase.touched(farm) != [HYGRO]:
			return "The hygrometer should be among the recalled."
		wonky(farm)
		return "" if farm.suspect_units == { HYGRO: 3 } else "An older recall keeps its day: %s" % farm.suspect_units)


## An audit's fine for the hygrometer, recalled on day 11, on the audit of `day`.
func _fined(farm: Node, day: int) -> bool:
	farm.suspect_units = {}
	farm.certainty_state = {}
	farm.offence_counts.clear()
	Base.set_day(6)
	Rules.reach(farm, "subscribed")
	Rules.let_go(farm, HYGRO)
	CertaintyCase._put_on(farm, today())
	wonky(farm)
	Rules._in_date(farm)  # Only the recall is left to judge.
	Base.set_day(day)
	farm._run_audit(day)
	return not farm.audit_log[-1].passed


func test_the_recall_is_never_fined_the_same_morning_and_is_at_the_next_audit() -> String:
	return _with_farm(func(farm: Node) -> String:
		if _fined(farm, 11):
			return "An audit that same morning must let it be."
		if not _fined(farm, 15):
			return "Left undone, the next audit fines it, as it does any recall."
		farm.suspect_units = {}
		farm.certainty_state = {}
		Base.set_day(6)
		Rules.reach(farm, "subscribed")
		Rules.let_go(farm, HYGRO)
		CertaintyCase._put_on(farm, today())
		wonky(farm)
		farm.calibrate(HYGRO)
		Rules._in_date(farm)
		Base.set_day(15)
		farm._run_audit(15)
		return "" if farm.audit_log[-1].passed and farm.audit_log[-1].get("clean", false) else "Redone in time, it is a clean audit: %s" % farm.audit_log[-1])


func test_the_subscription_closes_and_nothing_more_is_charged() -> String:
	return _with_farm(func(farm: Node) -> String:
		Rules.reach(farm, "subscribed")
		Rules.let_go(farm, HYGRO)
		CertaintyCase._put_on(farm, today())
		var credits: int = farm.credits
		wonky(farm)
		if farm.certainty_state.subscribed or not CertaintyCase.stickered(farm).is_empty() or farm.certainty_step("subscribe").ok:
			return "It is closed: %s" % farm.certainty_state
		for i: int in 3:
			CertaintyCase.dawn(farm, today() + i + 1)
		return "" if farm.credits == credits and not CertaintyCase.is_stickered(farm, HYGRO) else "%d CR from %d." % [farm.credits, credits])


## Lin says nothing else is wrong only when nothing is: not with a standard overdue or an older recall.
func test_lin_says_only_what_is_so() -> String:
	return _with_farm(func(farm: Node) -> String:
		var standard: String = farm.standard_ids()[0]
		for stuck: bool in [false, true]:
			for trouble: String in ["", "standard", "at OIRM", "older recall"]:
				farm.suspect_units = {}
				farm.at_oirm = {}
				farm.certainty_state = {}
				Rules._in_date(farm)
				Base.set_day(6)
				Rules.reach(farm, "subscribed" if stuck else "heard")
				if stuck:
					Rules.let_go(farm, HYGRO)
					CertaintyCase._put_on(farm, today())
					farm.calibrate(HYGRO)
					farm.get_sensor(HYGRO).cal_due_day = 60
				match trouble:
					"standard":
						farm.get_sensor(standard).cal_due_day = 5
					"at OIRM":
						farm.get_sensor(standard).cal_due_day = 5
						farm.at_oirm = { standard: 13 }
					"older recall":
						farm.suspect_units[farm.STEERING_ID] = 3
				var from: int = farm.phone_count
				wonky(farm)
				var good: bool = trouble in ["", "at OIRM"]
				var want: String = ("collapse_redone" if good else "collapse_redone_but") if stuck else ("collapse_island" if good else "collapse_never")
				for key: String in ["collapse_redone", "collapse_redone_but", "collapse_island", "collapse_never"]:
					if _said(farm, from, CollapseCase.line(key)) != (key == want):
						return "With '%s', stickers %s: %s" % [trouble, stuck, Base.lines_since(farm, from)]
		return "")


## A sticker that was peeled by nobody still hid something: the first redo after the recall is a record.
func test_a_recalled_one_goes_in_the_folder_once() -> String:
	return _with_farm(func(farm: Node) -> String:
		Rules.reach(farm, "subscribed")
		Rules.let_go(farm, HYGRO)
		CertaintyCase._put_on(farm, today())
		var older: String = farm.STEERING_ID
		farm.suspect_units[older] = 3
		wonky(farm)
		if not CertaintyCase.records(farm).is_empty():
			return "Nothing is redone yet."
		farm.calibrate(HYGRO, HOST, false)
		if not CertaintyCase.records(farm).is_empty() or not farm.suspect_units.has(HYGRO):
			return "One that doesn't count is no record."
		var from: int = farm.phone_count
		var row: Dictionary = farm.calibrate(HYGRO)
		if CertaintyCase.records(farm).size() != 1 or row.sticker != CertaintyCase.SOURCE or not _said(farm, from, "%s: calibrated again since it lost its sticker. %s" % [farm.instrument_name(HYGRO), CertaintyCase.record_text(farm, row)]):
			return "The folder: %s, the phone: %s" % [CertaintyCase.records(farm), Base.lines_since(farm, from)]
		farm.calibrate(HYGRO)
		farm.calibrate(older)
		return "" if CertaintyCase.records(farm).size() == 1 and farm.suspect_units.is_empty() else "Once, and never one that wore no sticker: %s" % [CertaintyCase.records(farm)])


# --- The walk-ins -------------------------------------------------------------------------

func test_one_a_day_and_an_ignored_one_costs_nothing() -> String:
	return _with_farm(func(farm: Node) -> String:
		wonky(farm)
		if not CollapseCase.at_door(farm).is_empty():
			return "They come from the next morning on."
		var trust: int = farm.credibility
		var names: Dictionary = {}
		for i: int in 5:
			var credits: int = farm.credits
			var from: int = farm.phone_count
			CertaintyCase.dawn(farm, 12 + i)
			var here: Dictionary = CollapseCase.at_door(farm)
			if here.is_empty() or here.day != 12 + i or here.job.customer != here.name or not _said(farm, from, here.name):
				return "Morning %d: %s" % [12 + i, here]
			if farm.credits != credits or farm.credibility != trust or not farm.active_jobs.is_empty():
				return "Leaving one standing costs nothing and leaves nothing behind."
			if farm.job_accept_problem(here.job) != "":
				return "The lab can do some of them, so one of those should come: %s" % farm.job_accept_problem(here.job)
			names[here.name] = true
		return "" if names.size() == 5 else "Five mornings, five people: %s" % names)


func test_take_one_in_and_decline_one() -> String:
	return _with_farm(func(farm: Node) -> String:
		wonky(farm)
		CertaintyCase.dawn(farm, 12)
		Base.set_day(12)
		walk_up(farm)
		var here: Dictionary = CollapseCase.at_door(farm)
		var board: Dictionary = farm._job_templates().filter(func(one: Dictionary) -> bool: return one.id == here.job.id)[0]
		if here.job.pay <= board.pay or here.job.pay > board.pay * 1.5:
			return "A little better than the board: %s for %s." % [here.job.pay, board.pay]
		var count: int = farm.job_board.size()
		var answer: Dictionary = farm.walk_in_step("take", 12)
		if not answer.ok or farm.active_jobs.size() != 1 or farm.job_board.size() != count or not CollapseCase.at_door(farm).is_empty():
			return "Taken: %s" % answer
		if farm.walk_in_step("take", 12).ok or farm.active_jobs.size() != 1:
			return "Once is enough."
		CertaintyCase.dawn(farm, 13)
		if not CollapseCase.at_door(farm).is_empty():
			return "Nobody new comes while one's instrument is in the lab."
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		farm._walkers().out.erase(HOST)
		var job: Dictionary = farm.active_jobs[0]
		if job.has("as_found"):
			return "The job gives the as-found away."
		var done: Dictionary = farm.complete_job(job.job_id)
		if not done.ok or done.pay < here.job.pay or CollapseCase.helped(farm) != 1 or CertaintyCase.records(farm).size() != 1:
			return "Done: %s" % done
		CertaintyCase.dawn(farm, 14)
		walk_up(farm)
		var credits: int = farm.credits
		var trust: int = farm.credibility
		answer = farm.walk_in_step("decline", 14)
		if not answer.ok or not CollapseCase.at_door(farm).is_empty() or not farm.active_jobs.is_empty() or farm.credits != credits or farm.credibility != trust:
			return "Turning one down costs nothing: %s" % answer
		CertaintyCase.dawn(farm, 15)
		return "" if not CollapseCase.at_door(farm).is_empty() else "Somebody else comes the next day.")


func test_one_that_runs_out_costs_nothing_and_does_not_come_back() -> String:
	return _with_farm(func(farm: Node) -> String:
		wonky(farm)
		CertaintyCase.dawn(farm, 12)
		Base.set_day(12)
		walk_up(farm)
		farm.walk_in_step("take", 12)
		var trust: int = farm.credibility
		var credits: int = farm.credits
		var last: int = int(farm.active_jobs[0].due_day) + 4
		farm._expire_jobs(last)
		if not farm.active_jobs.is_empty() or farm.credibility != trust or farm.credits != credits:
			return "It should go home for nothing: %s" % [farm.active_jobs]
		Base.set_day(last)
		farm.update_quests()
		if farm.active_jobs.any(CollapseCase._is_walk_in) or CollapseCase.helped(farm) != 0:
			return "Nobody hands it out again."
		CertaintyCase.dawn(farm, last)
		return "" if not CollapseCase.at_door(farm).is_empty() else "And the next one comes.")


func test_who_may_and_from_where() -> String:
	return _with_farm(func(farm: Node) -> String:
		if farm.walk_in_step("take", 12).ok:
			return "Nobody is there before the collapse."
		wonky(farm)
		CertaintyCase.dawn(farm, 12)
		if farm.walk_in_step("take", 12).line != CollapseCase.line("door_on_foot"):
			return "Not from the dome."
		walk_up(farm, HOST, Vector2(9, 0))
		if farm.walk_in_step("take", 12).line != CollapseCase.line("door_far"):
			return "Not from over there."
		walk_up(farm)
		for who: String in [farm.MANAGER_ID, "player_9", ""]:
			if farm.walk_in_step("take", 12, who).line != CollapseCase.line("players_only"):
				return "'%s' isn't a player here." % who
		FarmCommands.guest = true
		var guest: Dictionary = farm.walk_in_step("take", 12)
		FarmCommands.guest = false
		if guest.ok or farm.walk_in_step("dance", 12).ok or not farm.active_jobs.is_empty():
			return "Only the host's farm decides."
		for job: String in CollapseCase.JOBS:
			for day: int in [11, 13]:
				var late: Dictionary = farm.walk_in_step(job, day)
				if late.ok or late.line != CollapseCase.line("door_gone") or CollapseCase.at_door(farm).is_empty():
					return "The card of day %d was about somebody else: %s" % [day, late]
		for id: String in farm.standard_ids():
			farm.get_sensor(id).cal_due_day = 1
		var refused: Dictionary = farm.walk_in_step("take", 12)
		if refused.ok or CollapseCase.at_door(farm).is_empty() or not refused.line.contains("traceable"):
			return "A lab that can't do it says why, and they stay: %s" % refused
		return "" if CollapseCase.reach_problem(farm, HOST) == "" else CollapseCase.reach_problem(farm, HOST))


func test_they_stand_where_nobody_built() -> String:
	return _with_farm(func(farm: Node) -> String:
		if CollapseCase.spot(farm) != CollapseCase.SPOTS[0]:
			return "The first spot is free."
		farm.stone_pieces[Terrain.cell_at(CollapseCase.SPOTS[0])] = 1
		farm.dug[Terrain.cell_at(CollapseCase.SPOTS[1])] = 1
		if CollapseCase.spot(farm) != CollapseCase.SPOTS[2]:
			return "The third is the first free one."
		farm.stone_pieces.clear()
		farm.dug.clear()
		return "")


# --- The end ------------------------------------------------------------------------------

## Takes in and does today's. "" or why not.
static func help(farm: Node) -> String:
	walk_up(farm)
	var answer: Dictionary = farm.walk_in_step("take", int(CollapseCase.at_door(farm).get("day", 0)))
	if not answer.ok:
		return answer.line
	farm._walkers().out.erase(HOST)
	farm.player_places[HOST] = [ZonePresence.DOME, 0]
	var done: Dictionary = farm.complete_job(farm.active_jobs[-1].job_id)
	return "" if done.ok and done.traceable else str(done)


func test_it_folds_after_enough_walk_ins() -> String:
	return _with_farm(func(farm: Node) -> String:
		wonky(farm)
		var need: int = int(CollapseCase.num("WALK_INS"))
		for i: int in need:
			morning(farm)
			if farm.collapse_stage != "wonky":
				return "It folded after %d of %d." % [i, need]
			var why: String = help(farm)
			if why != "":
				return "Walk-in %d: %s" % [i + 1, why]
		if not CollapseCase.wall(farm).is_empty():
			return "The wall waits for the end."
		var from: int = farm.phone_count
		morning(farm)
		if farm.collapse_stage != "folded" or not CollapseCase.at_door(farm).is_empty() or not _said(farm, from, CollapseCase.line("folded")):
			return "It should fold the next morning: %s" % farm.certainty_state
		if not QuestEngine.is_done(farm, "mass_approx"):
			return "The quest ends with it."
		var frames: Array = CertificateWall.earned_from(farm).filter(func(one: Dictionary) -> bool: return one.id == "green_island")
		if frames.size() != 1 or not frames[0].title.contains(str(need)) or frames[0].day != today():
			return "The wall: %s" % [frames]
		var state: Dictionary = farm.certainty_state.duplicate(true)
		for i: int in 3:
			morning(farm)
		farm.certainty_state.erase("on_behalf")  # What comes after (OnBehalfCase) keeps its own key.
		farm.certainty_state.erase("errands")  # So does ChetErrands.
		return "" if farm.certainty_state == state and not farm.certainty_step("subscribe").ok else "It stays folded: %s" % farm.certainty_state)


func test_it_folds_by_itself_if_nobody_is_helped() -> String:
	return _with_farm(func(farm: Node) -> String:
		wonky(farm)
		var mornings: int = 0
		while farm.collapse_stage == "wonky" and mornings < 40:
			morning(farm)
			mornings += 1
		if mornings != int(CollapseCase.num("MORNINGS")) or not QuestEngine.is_done(farm, "mass_approx"):
			return "%d mornings." % mornings
		return "" if CollapseCase.wall(farm).is_empty() and CertificateWall.earned_from(farm).all(func(one: Dictionary) -> bool: return one.id != "green_island") else "Nothing was done, so nothing hangs on the wall.")


func test_an_untraceable_job_is_not_help() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.job_log.append({ "job_id": "JOB-0001", "quest": CollapseCase.WALK_IN + "12", "day": 12, "traceable": false })
		farm.job_log.append({ "job_id": "JOB-0002", "quest": "certified_in_three_fonts", "day": 12, "traceable": true })
		return "" if CollapseCase.helped(farm) == 0 else "Neither of these counts.")


## One still in the lab when the company folds is done and paid as usual, and changes nothing on the wall.
func test_one_done_after_the_end_changes_nothing() -> String:
	return _with_farm(func(farm: Node) -> String:
		for helped: int in 2:
			farm.job_log.clear()
			farm.certainty_state = {}
			wonky(farm)
			if helped == 1:
				farm.job_log.append({ "job_id": "JOB-0900", "customer": "Bram", "item": "x", "quest": CollapseCase.WALK_IN + "12", "day": 12, "traceable": true })
			CertaintyCase.dawn(farm, 20)
			Base.set_day(20)
			walk_up(farm)
			if not farm.walk_in_step("take", 20).ok:
				return "Taken on the last morning."
			var from: int = farm.phone_count
			CollapseCase._fold(farm, 21)
			var said: Array[String] = Base.lines_since(farm, from)
			var before: Dictionary = CollapseCase.wall(farm)
			Base.set_day(21)
			farm._walkers().out.erase(HOST)
			farm.player_places[HOST] = [ZonePresence.DOME, 0]
			Rules._in_date(farm)
			var done: Dictionary = farm.complete_job(farm.active_jobs[-1].job_id)
			if not done.ok or done.pay <= 0 or CollapseCase.helped(farm) != helped + 1:
				return "It is still a job: %s" % done
			if CollapseCase.wall(farm) != before or before.is_empty() != (helped == 0):
				return "The wall changed: %s, %s" % [before, CollapseCase.wall(farm)]
			if said.has(CollapseCase.line("folded_none")) != (helped == 0):
				return "What was said at the end: %s" % [said]
		return "")


## The board keeps a stickered customer until the folder is full, so Presumed Innocent never gets stuck.
func test_the_folder_can_still_be_filled() -> String:
	return _with_farm(func(farm: Node) -> String:
		wonky(farm)
		for fold: bool in [false, true]:
			if fold:
				CollapseCase._fold(farm, today())
			var offered: int = 0
			for day: int in range(21, 41):
				var from: int = farm.phone_count
				farm.refresh_job_board(day)
				offered += int(farm.job_board.any(func(job: Dictionary) -> bool: return job.has("sticker")))
				if _said(farm, from, "WITHDRAWN"):
					return "Nobody withdraws anything now."
			if offered < 16:
				return "Only %d mornings of 20 had a stickered offer." % offered
		farm.quest_state["presumed_innocent"] = { "accepted": 1, "steps_done": ["folder"], "base": {}, "shown": {}, "players": [], "done": 3 }
		farm.refresh_job_board(41)
		return "" if farm.job_board.all(func(job: Dictionary) -> bool: return not job.has("sticker")) else "With the folder full the board is the old one.")


# --- Vance ----------------------------------------------------------------------------------

## The master audit's last morning, and what the phone said.
func _last_morning(farm: Node) -> Array[String]:
	farm.master_audit_passed = false
	farm.master_audit = { "status": "running", "start_day": today() - 1, "days_done": 1, "cooldown_until": 0, "passed_day": -1 }
	var from: int = farm.phone_count
	farm._run_master_audit(today())
	return Base.lines_since(farm, from)


func test_vance_peels_one_and_the_verdict_stays_the_same() -> String:
	return _with_farm(func(farm: Node) -> String:
		for id: String in farm.unit_ids():
			farm.calibrate(id, HOST, true, 0.0, "", true)
		Rules._in_date(farm)
		var bare: Array[String] = _last_morning(farm)
		if bare.any(func(text: String) -> bool: return text.contains("peels")):
			return "Before the call there is nothing to peel."
		Rules.reach(farm, "heard")
		var passed: bool = farm.master_audit_passed
		if not passed:
			return "The audit should pass here: %s" % [bare]
		var plain: Array[String] = _last_morning(farm)
		if not plain.has(CollapseCase.line("vance_plain")) or not farm.master_audit_passed:
			return "The plain one: %s" % [plain]
		farm.job_log.append({ "job_id": "JOB-0001", "customer": "Old Orin", "item": CertaintyCase.line("job_item") % "a field clinometer", "day": 6, "traceable": true,
			"sticker": CertaintyCase.SOURCE, "as_found": -1.75, "mpe": 1.0, "places": 2, "unit": "°", "as_found_result": CalUncertainty.FAIL })
		farm.job_log.append({ "job_id": "JOB-0002", "customer": "Bram", "item": CertaintyCase.line("job_item") % "a workshop thermometer", "day": 7, "traceable": true,
			"sticker": CertaintyCase.SOURCE, "as_found": 1.2, "mpe": 1.0, "places": 1, "unit": " °C", "as_found_result": CalUncertainty.FAIL })
		if not _last_morning(farm).has(CollapseCase.line("vance_plain")):
			return "The folder isn't done yet."
		farm.quest_state["presumed_innocent"] = { "accepted": 1, "steps_done": ["folder"], "base": {}, "shown": {}, "players": [], "done": 3 }
		var folder: Array[String] = _last_morning(farm)
		var peeled: Array = folder.filter(func(text: String) -> bool: return text.contains("peels"))
		if peeled.size() != 1 or not peeled[0].contains("Old Orin, a field clinometer. ") or not peeled[0].contains("As-found: −1.75°, limit ±1.00°. Out of tolerance."):
			return "The furthest out, from the folder: %s" % [peeled]
		var rest: Array = folder.filter(func(text: String) -> bool: return not text.contains("peels"))
		return "" if rest == plain.filter(func(text: String) -> bool: return not text.contains("peels")) and farm.master_audit_passed else "The rest changed: %s / %s" % [rest, plain])


func test_he_reads_an_own_instrument_too() -> String:
	return _with_farm(func(farm: Node) -> String:
		Rules.reach(farm, "subscribed")
		Rules.let_go(farm, HYGRO)
		CertaintyCase._put_on(farm, today())
		var row: Dictionary = farm.calibrate(HYGRO)
		farm.quest_state["presumed_innocent"] = { "accepted": 1, "steps_done": ["folder"], "base": {}, "shown": {}, "players": [], "done": 3 }
		var said: String = CollapseCase.vance(farm)
		return "" if said.contains(farm.instrument_name(HYGRO)) and said.contains(CertaintyCase.record_text(farm, row)) else said)


# --- Saves and lines ---------------------------------------------------------------------------

func test_saves_at_every_stage_and_ones_from_before() -> String:
	return _with_farm(func(farm: Node) -> String:
		var form: Base = Base.new()
		wonky(farm)
		for stage: String in ["wonky", "at the door", "in the lab", "folded"]:
			match stage:
				"at the door":
					CertaintyCase.dawn(farm, 12)
				"in the lab":
					Base.set_day(12)
					walk_up(farm)
					farm.walk_in_step("take", 12)
				"folded":
					CollapseCase._fold(farm, 21)
			var state: Dictionary = farm.certainty_state.duplicate(true)
			var here: Dictionary = CollapseCase.at_door(farm)
			var jobs: Array = farm.active_jobs.duplicate(true)
			var why: String = form._reload(farm)
			if why != "" or farm.certainty_state != state or CollapseCase.at_door(farm) != here or farm.active_jobs != jobs or here.is_empty() == (stage == "at the door"):
				return "%s: %s %s" % [stage, why, farm.certainty_state]
		farm.certainty_state.collapse = { "day": 11, "folded": 0, "at_door": { "day": 12, "who": "nell", "job": "orin_clinometer" } }
		var good: Dictionary = farm.certainty_state.duplicate(true)
		if CertaintyCase.problem(good) != "" or CollapseCase.at_door(farm).is_empty():
			return "This one is right."
		for change: Dictionary in [{ "day": 0 }, { "day": 1.0 }, { "folded": 5 }, { "folded": true }, { "folded": 14 }, { "at_door": [] }, { "at_door": { "day": 12 } }, { "more": 1 },
				{ "at_door": { "day": 3, "who": "nell", "job": "x" } }, { "at_door": { "day": 12, "who": 4, "job": "x" } }, { "at_door": { "day": 12, "who": "x".repeat(5000), "job": "x" } }]:
			var bad: Dictionary = good.duplicate(true)
			(bad.collapse as Dictionary).merge(change, true)
			if CertaintyCase.problem(bad) == "" or form._reload(farm, func(saved: Dictionary) -> void: saved.certainty_state = bad) == "":
				return "%s loads." % change
		for change: Dictionary in [{ "heard_day": 0 }, { "heard_day": "a" }, { "subscribed": true }, { "collapse": [] }, { "collapse": null }]:
			if CertaintyCase.problem(good.merged(change, true)) == "":
				return "%s loads." % change
		farm.certainty_state.collapse.at_door = { "day": 12, "who": "gone", "job": "gone" }
		if form._reload(farm) != "" or not CollapseCase.at_door(farm).is_empty():
			return "A person or a job this build doesn't have is nobody."
		# A save from before the collapse, which has neither key.
		var old: String = form._reload(farm, func(saved: Dictionary) -> void:
			saved.certainty_state.erase("collapse")
			saved.certainty_state.erase("heard_day")
			saved.quest_state.erase("mass_approx"))
		if old != "" or farm.collapse_stage != "":
			return "An older save: %s" % old
		return "" if CollapseCase.is_due(farm, 21) and not CollapseCase.is_due(farm, int(farm.certainty_state.called) + 5) else "It counts from the call then.")


func test_every_line_is_there_and_filled() -> String:
	var source: String = ""
	for path: String in ["quest/collapse_case", "ui/walk_in_ui", "world/wonky_colony", "quest/certainty_case"]:
		source += FileAccess.get_file_as_string("res://scripts/%s.gd" % path)
	for one: RegExMatch in RegEx.create_from_string("line\\(\"([a-z_]+)\"").search_all(source):
		if CollapseCase.line(one.get_string(1)) == "" and not one.get_string(1).ends_with("_"):
			return "There is no line '%s'." % one.get_string(1)
	for key: String in ["collapse_recall_many", "folded_count_one", "folded_count_many", "folded_none", "wall_one", "wall_many", "stand_hint_wonky", "stand_hint_folded", "collapse_never", "door_declined"]:
		if CollapseCase.line(key) == "":
			return "There is no line '%s'." % key
	var ids: Dictionary = {}
	for person: Dictionary in CertaintyCase.lines("walk_ins"):
		if person.name == "" or person.line == "" or ids.has(person.id):
			return "A person needs an id of their own, a name and a line: %s" % person
		ids[person.id] = true
	return "" if ids.size() >= 5 else "Too few people."


# --- The limit on waiting for OIRM ----------------------------------------------------------

## A subscribed farm whose hygrometer wears a sticker, with its standard on a real trip to OIRM that is
## due back `mornings` after the first morning the collapse could come. Returns that first morning.
func _away(farm: Node, mornings: int) -> int:
	Rules.reach(farm, "subscribed")
	Rules.let_go(farm, HYGRO)
	CertaintyCase._put_on(farm, today())
	var first: int = today() + int(CollapseCase.num("DAYS_AFTER_CALL"))
	var standard: String = farm.get_sensor(HYGRO).calibrated_by
	farm.at_oirm[standard] = first + mornings
	farm.oirm_trips.append({ "standard_id": standard, "sent_day": today(), "return_day": first + mornings, "courier": true })
	return first


## Sleeps until the collapse, with everything but the hygrometer kept in date. The day it came, or -1.
func _until_wonky(farm: Node, each: Callable = Callable()) -> int:
	for i: int in 60:
		if each.is_valid():
			each.call()
		for id: String in farm.unit_ids() + farm.standard_ids():
			if id != HYGRO:
				farm.get_sensor(id).cal_due_day = today() + 60
				farm.get_sensor(id).error = 0.0
		farm.credits = 5000
		Base.sleep(farm)
		if farm.collapse_stage != "":
			return today()
	return -1


## The first morning from `day` on that nothing but OIRM could hold back.
func _next_free(farm: Node, day: int) -> int:
	while farm.next_audit_day(day - 1) == day or farm.next_audit_day(day) - day < int(CollapseCase.num("AUDIT_LEAD")):
		day += 1
	return day


func test_it_waits_ten_mornings_for_oirm_and_no_more() -> String:
	var limit: int = int(CollapseCase.num("OIRM_MORNINGS"))
	for mornings: int in [limit - 1, limit, limit + 20]:
		var why: String = _with_farm(func(farm: Node) -> String:
			var first: int = _away(farm, mornings)
			var came: int = _until_wonky(farm)
			var want: int = _next_free(farm, first + mini(mornings, limit))
			if came != want:
				return "Away for %d mornings from day %d, it came on day %d and not %d." % [mornings, first, came, want]
			if farm.certainty_state.has(CollapseCase.WAITED_KEY):
				return "The count is done with."
			return "" if farm.suspect_units == { HYGRO: came } else "Suspect: %s" % farm.suspect_units)
		if why != "":
			return why
	return ""


## Two short trips add up: a farm that always has one away gets the collapse too.
func test_the_mornings_add_up_over_trips() -> String:
	return _with_farm(func(farm: Node) -> String:
		var limit: int = int(CollapseCase.num("OIRM_MORNINGS"))
		var first: int = _away(farm, 0)
		var standard: String = farm.get_sensor(HYGRO).calibrated_by
		# Away on every morning it could come, and at home on the others.
		var came: int = _until_wonky(farm, func() -> void:
			farm.at_oirm.erase(standard)
			if today() + 1 == _next_free(farm, today() + 1):
				farm.at_oirm[standard] = today() + 2)
		var free: int = 0
		for day: int in range(first, came):
			free += int(day == _next_free(farm, day))
		return "" if came > first and free == limit else "It came on day %d, after %d mornings of waiting." % [came, free])


func test_the_limit_leaves_the_other_waits_alone() -> String:
	return _with_farm(func(farm: Node) -> String:
		var first: int = _away(farm, 30)
		farm.certainty_state[CollapseCase.WAITED_KEY] = int(CollapseCase.num("OIRM_MORNINGS"))
		var day: int = _next_free(farm, first)
		if not CollapseCase.is_due(farm, day):
			return "Nothing else holds day %d." % day
		farm.recal_state["audit"] = day + 1
		var booked: bool = CollapseCase.is_due(farm, day)
		farm.recal_state["audit"] = -1
		farm.audit_held_day = day - 1
		var held: bool = CollapseCase.is_due(farm, day)
		farm.audit_held_day = 0
		if booked or held or CollapseCase.is_due(farm, farm.next_audit_day(day)):
			return "Not with a strict audit booked (%s), an audit held (%s) or an audit that morning." % [booked, held]
		# With the strict audit booked all along, it comes on the first free morning after it.
		farm.certainty_state.erase(CollapseCase.WAITED_KEY)
		var until: int = first + 17
		var came: int = _until_wonky(farm, func() -> void: farm.recal_state["audit"] = until if today() + 1 < until else -1)
		return "" if came == _next_free(farm, until) else "It came on day %d, with the strict audit booked until day %d." % [came, until])


## What rests on a standard that is away has until the audit after its return, the hidden due day too.
func test_what_could_not_be_redone_is_fined_only_after_its_standard_is_back() -> String:
	return _with_farm(func(farm: Node) -> String:
		_away(farm, 30)
		var from: int = farm.phone_count
		var came: int = _until_wonky(farm)
		var back: int = farm.oirm_trips[-1].return_day
		var allowed: int = farm.next_audit_day(back)
		if CollapseCase.waits(farm, came) != { HYGRO: back } or not _said(farm, from, "at OIRM until day %d" % back) or not _said(farm, from, "before the audit on day %d" % allowed) or _said(farm, from, "Redo it before the audit"):
			return "The phone should say how long it has: %s, %s" % [CollapseCase.waits(farm, came), Base.lines_since(farm, from)]
		var let_be: String = CollapseCase.line("audit_waits") % [farm.instrument_name(HYGRO), SP811.integer(back), SP811.integer(allowed)]
		var audits: int = farm.audit_log.size()
		var let_by: int = 0
		for day: int in range(came + 1, allowed + 1):
			for id: String in farm.unit_ids() + farm.standard_ids():
				farm.get_sensor(id).error = 0.0
				if id != HYGRO:
					farm.get_sensor(id).cal_due_day = 200
			farm.get_sensor(HYGRO).error = farm.get_sensor(HYGRO).mpe * 2.0  # Well out, and nobody can put it right.
			var tagged: bool = let_by == 1  # At the second audit. A tag says enough by itself.
			if farm.is_tagged(HYGRO) != tagged:
				farm.set_tag_out(HYGRO, tagged)
			var before: int = farm.phone_count
			var streak: int = farm.clean_audit_streak
			Base.sleep(farm)
			if farm.audit_log.size() == audits:
				continue
			audits = farm.audit_log.size()
			var report: Dictionary = farm.audit_log[-1]
			var rows: Array = report.lines.filter(func(one: Dictionary) -> bool: return one.instrument_id == HYGRO)
			if day == allowed:
				if rows.size() != 1 or not rows[0].suspect or not rows[0].overdue or report.passed or _said(farm, before, let_be):
					return "By day %d there was time: %s" % [day, rows]
				continue
			let_by += 1
			if not rows.is_empty() or not report.passed or report.total_fine != 0 or report.suspect_units != 0 or report.get("clean", false) or farm.clean_audit_streak != streak:
				return "Back on day %d, so on day %d it is not judged, and the audit is no clean one: %s" % [back, day, report]
			if _said(farm, before, let_be) == tagged or _said(farm, before, CollapseCase.line("audit_waits_verdict")) == tagged or _said(farm, before, "Disappointing") or report.has("stickered") == tagged:
				return "Vance should say why he lets it be, once: %s" % [Base.lines_since(farm, before)]
		return "" if today() == allowed and let_by >= 2 else "There should be %d audits before day %d, and one on it." % [let_by, allowed])


func test_only_that_recall_and_that_trip_are_let_be() -> String:
	return _with_farm(func(farm: Node) -> String:
		_away(farm, 30)
		farm.suspect_units[HYGRO] = 4
		var came: int = _until_wonky(farm)
		if not CollapseCase.waits(farm, came).is_empty():
			return "An older recall had its time."
		farm.suspect_units[HYGRO] = came
		if CollapseCase.waits(farm, came).size() != 1:
			return "This one waits."
		farm.at_oirm.clear()
		farm.oirm_trips[-1].return_day = came + 4  # An audit on the morning it is back leaves no day to redo.
		if CollapseCase.waits(farm, came + 4).size() != 1 or not CollapseCase.waits(farm, came + 5).is_empty():
			return "Up to and with the morning it is back, and no longer."
		farm.oirm_trips[-1].sent_day = came
		if not CollapseCase.waits(farm, came).is_empty():
			return "Sent up after the recall, it buys no time."
		farm.oirm_trips[-1].sent_day = came - 1
		farm.oirm_trips[-1].return_day = came
		return "" if CollapseCase.waits(farm, came).is_empty() else "Back that same morning, there is time.")


func test_the_count_is_saved_and_checked() -> String:
	return _with_farm(func(farm: Node) -> String:
		var form: Base = Base.new()
		Rules.reach(farm, "heard")
		farm.certainty_state[CollapseCase.WAITED_KEY] = 4
		if form._reload(farm) != "" or farm.certainty_state[CollapseCase.WAITED_KEY] != 4:
			return "It should be saved: %s" % farm.certainty_state
		for bad: Variant in [0, -1, 2.0, "3", null]:
			if CertaintyCase.problem(farm.certainty_state.merged({ CollapseCase.WAITED_KEY: bad }, true)) == "":
				return "%s loads." % bad
		# A farm in the middle of a collapse from before the limit has no count, and nothing changes.
		farm.certainty_state.erase(CollapseCase.WAITED_KEY)
		CollapseCase._collapse(farm, 11)
		var state: Dictionary = farm.certainty_state.duplicate(true)
		if form._reload(farm) != "" or farm.certainty_state != state or not CollapseCase.waits(farm, 12).is_empty():
			return "One under way stays as it was."
		return "" if CertaintyCase.problem(state.merged({ CollapseCase.WAITED_KEY: 3 }, true)) != "" else "No count beside a collapse.")


func test_the_recall_names_no_audit_day_under_the_compliance_sign() -> String:
	return _with_farm(func(farm: Node) -> String:
		Rules.reach(farm, "subscribed")
		Rules.let_go(farm, HYGRO)
		CertaintyCase._put_on(farm, today())
		farm.burrow_end_state["sign"] = today()
		var from: int = farm.phone_count
		wonky(farm)
		return "" if _said(farm, from, "before audits come back") and not _said(farm, from, "before the audit on day") else "%s" % [Base.lines_since(farm, from)])


func test_what_waits_for_oirm_names_no_audit_day_under_the_compliance_sign() -> String:
	return _with_farm(func(farm: Node) -> String:
		_away(farm, 30)
		farm.burrow_end_state["sign"] = today()
		var from: int = farm.phone_count
		if _until_wonky(farm) < 0:
			return "The collapse should come."
		var back: int = farm.oirm_trips[-1].return_day
		if not _said(farm, from, "at OIRM until day %d" % back) or not _said(farm, from, ZoneSign.line("no_audits")) or _said(farm, from, "before the audit on day"):
			return "The phone: %s" % [Base.lines_since(farm, from)]
		farm._run_audit(today())
		for up: bool in [true, false]:
			farm.burrow_end_state["sign"] = today() if up else 0
			var page: String = str(AuditReport.page(farm, farm.audit_log.size() - 1))
			if page.contains("before the audit on day") == up or page.contains(ZoneSign.line("no_audits")) != up:
				return "Sign %s, the page: %s" % [up, page.left(600)]
		return "")
