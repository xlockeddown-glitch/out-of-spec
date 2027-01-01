extends RefCounted
## The 4th and 5th job on the board (feat/board-jobs): the board holds the base
## size, plus one at lab level 28 and one more at 65 [PLACEHOLDER], through
## lab_gate_open (so a kept row counts), capped by the eligible templates, the
## same pick for the same day, new slots at the next refresh only, and a phone
## that lists five without clipping. Every GameState and node is freed.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.reset_credibility()
	gs.credibility = 9999
	gs.lab_gates_kept.clear()
	# A large lab with an area for every discipline: the lab's own limits stay out.
	gs.lab_size = gs.lab_sizes().size() - 1
	for discipline: Variant in gs.job_disciplines():
		gs.lab_areas[str(discipline)] = gs.lab_area_spaces_needed("large")
	return gs


func _at(gs: GameStateScript, level: int) -> void:
	gs.lab_xp = gs.xp_for_level(level)


func _ids(gs: GameStateScript) -> Array:
	var ids: Array = []
	for job: Dictionary in gs.job_board:
		ids.append(job["id"])
	return ids


func test_board_size_is_3_4_5_at_levels_27_28_65() -> String:
	var gs: GameStateScript = _state()
	var base: int = int(gs._jobs_number("board_size", 3.0))
	var problem: String = ""
	var l4: int = gs.lab_gate_level("board_4_jobs")
	var l5: int = gs.lab_gate_level("board_5_jobs")
	if l4 != 28 or l5 != 65:
		problem = "The rows are at levels 28 and 65, not %d and %d." % [l4, l5]
	for pair: Array in [[27, 0], [28, 1], [64, 1], [65, 2]]:
		_at(gs, int(pair[0]))
		gs.refresh_job_board(3)
		if problem == "" and (gs.job_board_size() != base + int(pair[1]) or gs.job_board.size() != base + int(pair[1])):
			problem = "Level %d: board %d (size %d), want %d." % [pair[0], gs.job_board.size(), gs.job_board_size(), base + int(pair[1])]
	gs.free()
	return problem


func test_the_board_is_capped_by_the_eligible_templates() -> String:
	var gs: GameStateScript = _state()
	_at(gs, 70)
	gs.refresh_job_board(1)
	var full: int = gs.job_board.size()
	# Take all but two templates off the board: only two are eligible.
	var problem: String = ""
	var all: Array[Dictionary] = gs._job_templates()
	gs._board_day = 1
	gs._board_taken.clear()
	for i: int in range(2, all.size()):
		gs._board_taken.append(str(all[i]["id"]))
	gs.refresh_job_board(1)
	if full != 5:
		problem = "Lab level 70 should fill five places, got %d." % full
	elif gs.job_board.size() != 2:
		problem = "Fewer eligible templates than places: the board holds %d." % gs.job_board.size()
	gs.free()
	return problem


func test_a_kept_row_counts() -> String:
	var gs: GameStateScript = _state()
	_at(gs, 1)
	gs.lab_gates_kept.append("board_4_jobs")
	var size: int = gs.job_board_size()
	var base: int = int(gs._jobs_number("board_size", 3.0))
	gs.free()
	return "" if size == base + 1 else "A kept 4th-job row opens the slot at level 1: size %d." % size


func test_the_same_day_is_the_same_board() -> String:
	var a: GameStateScript = _state()
	var b: GameStateScript = _state()
	_at(a, 70)
	_at(b, 70)
	a.refresh_job_board(9)
	b.refresh_job_board(9)
	var first: Array = _ids(a)
	a.refresh_job_board(9)
	var problem: String = ""
	if _ids(a) != first or _ids(b) != first or first.size() != 5:
		problem = "Day 9 gave %s then %s, other farm %s." % [first, _ids(a), _ids(b)]
	a.free()
	b.free()
	return problem


func test_a_new_slot_waits_for_the_next_refresh() -> String:
	var gs: GameStateScript = _state()
	_at(gs, 27)
	gs.refresh_job_board(4)
	var before: int = gs.job_board.size()
	gs.give_lab_xp(gs.xp_for_level(28) - gs.lab_xp)
	var now: int = gs.job_board.size()
	gs.refresh_job_board(5)
	var after: int = gs.job_board.size()
	gs.free()
	if before != 3 or now != 3 or after != 4:
		return "Level 28 mid-day: board %d -> %d, next refresh %d (want 3, 3, 4)." % [before, now, after]
	return ""


func test_the_note_says_when_the_next_slot_opens() -> String:
	var gs: GameStateScript = _state()
	var problem: String = ""
	_at(gs, 27)
	if gs.job_board_slot_note() != "A fourth job at lab level 28.":
		problem = "Level 27 note: '%s'" % gs.job_board_slot_note()
	_at(gs, 28)
	if problem == "" and gs.job_board_slot_note() != "A fifth job at lab level 65.":
		problem = "Level 28 note: '%s'" % gs.job_board_slot_note()
	_at(gs, 65)
	if problem == "" and gs.job_board_slot_note() != "":
		problem = "Both slots open, no note: '%s'" % gs.job_board_slot_note()
	_at(gs, 1)
	if problem == "" and gs.job_board_slot_note() != "":
		problem = "A shut board has no slot note: '%s'" % gs.job_board_slot_note()
	# Lab level 20 with Provisional credibility: the band shuts the board.
	_at(gs, 20)
	gs.credibility = 0
	if problem == "" and (gs.job_board_note() == "" or gs.job_board_slot_note() != ""):
		problem = "A board shut by credibility has no slot note: '%s'" % gs.job_board_slot_note()
	gs.credibility = 9999
	if problem == "" and gs.job_board_slot_note() != "A fourth job at lab level 28.":
		problem = "Open by band at level 20 names the 4th job: '%s'" % gs.job_board_slot_note()
	gs.free()
	return problem


func test_an_old_save_keeps_its_board_of_three() -> String:
	var gs: GameStateScript = _state()
	_at(gs, 20)
	gs.refresh_job_board(2)
	var data: Dictionary = gs.farm_to_dict()
	data.erase("lab_gates_kept")
	var loaded: GameStateScript = _state()
	var read: String = loaded.farm_from_dict(data)
	var problem: String = ""
	if read != "":
		problem = "An old save loads: %s" % read
	elif loaded.job_board.size() != 3 or loaded.job_board_size() != 3:
		problem = "The old board stays 3 until a refresh: %d, size %d." % [loaded.job_board.size(), loaded.job_board_size()]
	elif "board_4_jobs" in loaded.lab_gates_kept:
		problem = "A save from before the row does not keep it."
	gs.free()
	loaded.free()
	return problem


func test_an_old_save_at_level_28_grows_at_the_next_refresh() -> String:
	var gs: GameStateScript = _state()
	_at(gs, 40)
	gs.refresh_job_board(2)
	gs.job_board.resize(3)
	var data: Dictionary = gs.farm_to_dict()
	data.erase("lab_gates_kept")
	var loaded: GameStateScript = _state()
	var problem: String = ""
	if loaded.farm_from_dict(data) != "":
		problem = "An old save loads."
	elif loaded.job_board.size() != 3:
		problem = "The saved 3 offers stay 3 on load: %d." % loaded.job_board.size()
	elif "board_5_jobs" in loaded.lab_gates_kept or "board_4_jobs" in loaded.lab_gates_kept:
		problem = "Neither new row is kept: %s" % [loaded.lab_gates_kept]
	else:
		loaded.refresh_job_board(3)
		if loaded.job_board.size() != 4:
			problem = "Level 40 grows to 4 at the next refresh: %d." % loaded.job_board.size()
	gs.free()
	loaded.free()
	return problem


func test_the_rotation_at_size_5_is_steady_and_moves_by_day() -> String:
	var gs: GameStateScript = _state()
	_at(gs, 70)
	var seen: Dictionary = {}
	var problem: String = ""
	for day: int in range(1, 7):
		gs.refresh_job_board(day)
		var first: Array = _ids(gs)
		gs.refresh_job_board(day)
		if _ids(gs) != first or first.size() != 5:
			problem = "Day %d is not steady or not five: %s then %s." % [day, first, _ids(gs)]
		seen[str(first)] = true
	if problem == "" and seen.size() < 2:
		problem = "The board never changes across six days."
	gs.free()
	return problem


func test_the_phone_lists_five_offers_and_scrolls() -> String:
	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	preload("res://tests/test_phone_scope.gd").mount_open((Engine.get_main_loop() as SceneTree).root, hud)
	var offers: Array[Dictionary] = []
	for i: int in 5:
		offers.append({ "text": "Kestrel: a long tire pressure gauge job number %d (pressure), 150 CR, 2 days" % i, "disabled": false })
	hud.show_jobs(PackedStringArray(["JOB-0001 Lin: a soil probe, due day 7, 100 CR"]), offers, "", "")
	hud._fit_jobs_scroll()
	var buttons: int = 0
	for child: Node in hud._jobs_box.get_children():
		if child is Button and not child.is_queued_for_deletion():
			buttons += 1
			if (child as Button).autowrap_mode == TextServer.AUTOWRAP_OFF:
				buttons = -100
	var scroll: ScrollContainer = hud._jobs_scroll
	var page_scroll: ScrollContainer = hud._page_scroll
	var problem: String = ""
	if buttons != 5:
		problem = "Five offers, five buttons wrapped: %d." % buttons
	elif scroll.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		problem = "Offers wrap, never scroll sideways."
	elif scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		problem = "Jobs list must not carry a nested scrollbar."
	elif page_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED:
		problem = "Five offers need the page body to scroll up and down."
	for old: Node in hud._jobs_box.get_children():
		hud._jobs_box.remove_child(old)
		old.free()
	hud.show_jobs(PackedStringArray(), offers, "", "A fourth job at lab level 28.")
	var last: Node = null
	for child: Node in hud._jobs_box.get_children():
		if not child.is_queued_for_deletion():
			last = child
	if problem == "" and (not last is Label or (last as Label).text != "A fourth job at lab level 28." \
			or (last as Label).get_theme_color("font_color") != ScopeTheme.CARD_INK_MUTED):
		problem = "The slot note is a muted caption under the offers."
	for old: Node in hud._jobs_box.get_children():
		hud._jobs_box.remove_child(old)
		old.free()
	(Engine.get_main_loop() as SceneTree).root.remove_child(hud)
	hud.free()
	return problem


# --- New customers at lab levels that open nothing else (slices 1145 and 1148) --

func _new_jobs(gs: GameStateScript) -> Array[Dictionary]:
	return gs._job_templates().filter(func(job: Dictionary) -> bool: return job.has("lab_level"))


## Every standard owned, here and in date, so any job can be taken.
func _equip(gs: GameStateScript) -> void:
	for listed: Array in gs.job_disciplines().values():
		for id: String in listed:
			gs.owned_standards[id] = 0
			gs.get_sensor(id).cal_due_day = GameClock.get_day_index() + 99
			gs._issue_certificate(id, GameClock.get_day_index(), null, 0.0, false, "the maker", "MKR")


func test_new_customers_come_at_levels_that_open_nothing_else() -> String:
	var gs: GameStateScript = _state()
	var levels: Array = []
	var problem: String = ""
	for job: Dictionary in _new_jobs(gs):
		if int(job.lab_level) in levels:
			problem = "Lab level %d brings two customers." % int(job.lab_level)
		if levels.any(func(other: int) -> bool: return absi(other - int(job.lab_level)) < gs.NEW_JOB_LEVELS):
			problem = "Lab level %d is too near another: only one customer at a time has the sure place." % int(job.lab_level)
		levels.append(int(job.lab_level))
	for want: Array in [["Trusted", 8, 3, 0], ["Accredited", 8, 2, 2]]:
		var jobs: Array = _new_jobs(gs).filter(func(job: Dictionary) -> bool: return job.min_band == want[0])
		var tier2: int = jobs.filter(func(job: Dictionary) -> bool: return int(job.min_tier) == 2).size()
		var clocks: int = jobs.filter(func(job: Dictionary) -> bool: return job.discipline == "frequency").size()
		if [jobs.size(), tier2, clocks] != want.slice(1):
			problem = "%s: %d new jobs, %d for Tier 2 and %d for the rubidium reference." % [want[0], jobs.size(), tier2, clocks]
	for row: Dictionary in DataManager.get_records(gs.SKILLS_TABLE, "lab_gates"):
		if row.get("built", true) and int(row.get("level", 0)) in levels:
			problem = "Lab level %d already opens '%s'." % [int(row.level), row.id]
	gs.free()
	return problem


func test_a_new_customer_waits_for_the_level_and_then_has_a_sure_place() -> String:
	var gs: GameStateScript = _state()
	_equip(gs)
	var problem: String = ""
	for job: Dictionary in _new_jobs(gs):
		var level: int = int(job.lab_level)
		gs.job_log.clear()
		for day: int in range(1, 41):
			_at(gs, level - 1)
			gs.refresh_job_board(day)
			if job.id in _ids(gs):
				problem = "'%s' is on the board at lab level %d." % [job.id, level - 1]
			for now: int in [level, level + 1]:
				_at(gs, now)
				gs.refresh_job_board(day)
				var ids: Array = _ids(gs)
				if ids.count(job.id) != 1 or ids.size() != gs.job_board_size():
					problem = "Day %d, lab level %d: '%s' should be there once: %s." % [day, now, job.id, ids]
		# Done once, or two levels on: it takes turns with the rest.
		for late: bool in [false, true]:
			_at(gs, level + (2 if late else 0))
			if not late:
				gs.job_log.append({ "customer": job.customer, "item": job.item, "day": 1 })
			var days: int = 0
			for day: int in range(1, 41):
				gs.refresh_job_board(day)
				days += int(job.id in _ids(gs))
			if days == 0 or days > 20:
				problem = "'%s' must take turns then, and was there on %d of 40 days." % [job.id, days]
		if problem != "":
			break
	gs.free()
	return problem


func test_a_job_the_lab_cannot_take_holds_no_place() -> String:
	var gs: GameStateScript = _state()
	_equip(gs)
	gs.owned_standards.erase("torque_standard")
	_at(gs, 29)
	var days: int = 0
	for day: int in range(1, 41):
		gs.refresh_job_board(day)
		days += int("zaza_rigging_wrench" in _ids(gs))
	var why: String = gs.job_accept_problem(_new_jobs(gs).filter(func(job: Dictionary) -> bool: return job.id == "zaza_rigging_wrench")[0])
	gs.free()
	if days == 0 or days > 20:
		return "Without the TW-6 the torque job only takes turns: %d of 40 days." % days
	return "" if why == "Needs your own torque standard (Tier 2 or better)." else "It should say what is missing: '%s'" % why


## A stamped lab's recovery job keeps the last place, and the new customer the first.
func test_a_new_customer_and_a_recovery_job_share_the_board() -> String:
	var gs: GameStateScript = _state()
	_equip(gs)
	_at(gs, 19)
	var problem: String = ""
	gs.recal_state["stamps"] = [1]
	for day: int in range(1, 20):
		gs.refresh_job_board(day)
		var ids: Array = _ids(gs)
		if not "tamsin_laundry_hygrometer" in ids or not gs.job_board[-1].get("recovery", false):
			problem = "Day %d: %s" % [day, ids]
	gs.free()
	return problem


func test_the_level_up_names_the_new_customer() -> String:
	var gs: GameStateScript = _state()
	var problem: String = ""
	var said: Array[String] = []
	gs.phone_message.connect(func(text: String) -> void: said.append(text))
	for pair: Array in [[18, "New customer for the job board: Tamsin Oduya, with a laundry room hygrometer."],
			[28, "New customer for the job board: Nonna Zaza Tolliver, with a trapeze rigging torque wrench. It needs your own torque standard, Tier 2 or better."]]:
		_at(gs, pair[0])
		said.clear()
		gs.give_lab_xp(gs.xp_for_level(int(pair[0]) + 1) - gs.lab_xp)
		if said.is_empty() or not said[0].begins_with("LAB LEVEL UP") or not said[0].ends_with(" " + pair[1]):
			problem = "Lab level %d says: %s" % [int(pair[0]) + 1, said]
	# A lab without the credibility for the job hears nothing about it, and neither does a level without one.
	gs.credibility = 0
	if problem == "" and gs.lab_jobs_opened_text(18, 19) != "":
		problem = "The board is shut, and the phone still names a customer."
	gs.credibility = 9999
	if problem == "" and gs.lab_jobs_opened_text(19, 20) != "":
		problem = "Level 20 brings nobody: '%s'" % gs.lab_jobs_opened_text(19, 20)
	gs.free()
	return problem


## A farm from before these jobs loads as it was; the offer crosses to a save, and so to a guest, whole.
func test_new_customers_in_an_old_save_and_on_a_guests_phone() -> String:
	var host: GameStateScript = _state()
	_equip(host)
	_at(host, 31)
	host.refresh_job_board(2)
	var fresh: Dictionary = host.farm_to_dict()
	var old: Dictionary = fresh.duplicate(true)
	old.job_board = old.job_board.filter(func(job: Dictionary) -> bool: return not job.has("lab_level"))
	var before: Array = old.job_board.map(func(job: Dictionary) -> String: return job.id)
	var wrong: Dictionary = fresh.duplicate(true)
	wrong.job_board[0]["lab_level"] = []
	var loaded: GameStateScript = _state()
	var guest: GameStateScript = _state()
	var problem: String = ""
	if loaded.farm_from_dict(old) != "" or _ids(loaded) != before:
		problem = "An old save keeps its offers: %s, not %s." % [before, _ids(loaded)]
	elif guest.farm_from_dict(fresh) != "" or guest.job_board != host.job_board or not "hester_scope_inclinometer" in _ids(guest):
		problem = "A guest sees the host's offers: %s and %s." % [_ids(host), _ids(guest)]
	elif guest.farm_dict_problem(wrong) == "":
		problem = "A lab level of the wrong type must be refused."
	else:
		loaded.refresh_job_board(3)
		if not "hester_scope_inclinometer" in _ids(loaded):
			problem = "An old farm at lab level 31 gets the new customer the next morning: %s." % [_ids(loaded)]
	for gs: GameStateScript in [host, loaded, guest]:
		gs.free()
	return problem


func test_a_walk_in_brings_no_job_from_a_later_level() -> String:
	var gs: GameStateScript = _state()
	_equip(gs)
	_at(gs, 20)
	var problem: String = ""
	var later: Array = _new_jobs(gs).filter(func(job: Dictionary) -> bool: return int(job.lab_level) > 20).map(func(job: Dictionary) -> String: return job.id)
	for day: int in range(1, 41):
		if CollapseCase._pick(gs, day) in later:
			problem = "Day %d at lab level 20: the walk-in brings %s." % [day, CollapseCase._pick(gs, day)]
	gs.free()
	return problem


# --- Accredited jobs for the large lab (slice 1148) -----------------------------

func _tight(gs: GameStateScript) -> Array:
	return gs.job_board.filter(func(job: Dictionary) -> bool: return job.min_band == "Accredited")


## One offer in three, whatever the size of the board, and each Accredited job as often as the next.
func test_a_large_lab_has_one_accredited_offer_in_three() -> String:
	var gs: GameStateScript = _state()
	var problem: String = ""
	for pair: Array in [[45, 4, 6], [64, 4, 14], [70, 5, 14]]:
		_at(gs, pair[0])
		var seen: Dictionary = {}
		var tight: int = 0
		for day: int in range(1, 85):
			gs.refresh_job_board(day)
			var ids: Array = _ids(gs)
			if ids.size() != pair[1] or ids.any(func(id: String) -> bool: return ids.count(id) > 1):
				problem = "Lab level %d, day %d: %s" % [pair[0], day, ids]
			for job: Dictionary in _tight(gs):
				tight += 1
				seen[job.id] = int(seen.get(job.id, 0)) + 1
			if problem == "" and (_tight(gs).is_empty() or gs.job_board[0].min_band == "Accredited" or gs.job_board[-1].min_band == "Accredited"):
				problem = "Lab level %d, day %d: the first and last places stay with the other jobs: %s" % [pair[0], day, ids]
		if problem == "" and (tight != 84 * int(pair[1]) / 3 or seen.size() != pair[2] or seen.values().max() - seen.values().min() > 1):
			problem = "Lab level %d: %d Accredited offers in 84 days, %s." % [pair[0], tight, seen]
	gs.free()
	return problem


## Before the large lab the board goes through the whole list in order, as it always did.
func test_a_medium_lab_keeps_the_old_order() -> String:
	var gs: GameStateScript = _state()
	gs.lab_size -= 1
	_at(gs, 70)
	var all: Array = gs._job_templates().map(func(job: Dictionary) -> String: return job.id)
	var problem: String = ""
	for day: int in range(1, 20):
		gs.refresh_job_board(day)
		for i: int in 5:
			if gs.job_board[i].id != all[(day * 5 + i) % all.size()]:
				problem = "Day %d: %s" % [day, _ids(gs)]
	gs.free()
	return problem


## A large lab that isn't Accredited, or has taken most of the jobs, still gets a full board.
func test_a_large_lab_without_enough_accredited_jobs_fills_the_board() -> String:
	var gs: GameStateScript = _state()
	_at(gs, 44)
	var problem: String = ""
	for day: int in range(1, 10):
		gs.refresh_job_board(day)
		if gs.job_board.size() != 4 or not _tight(gs).is_empty():
			problem = "Lab level 44, day %d: %s" % [day, _ids(gs)]
	_at(gs, 70)
	for band: String in ["Trusted", "Accredited"]:
		gs.refresh_job_board(20)
		for job: Dictionary in gs._job_templates():
			if job.min_band == band:
				gs._board_taken.append(str(job.id))
		gs.refresh_job_board(20)
		if gs.job_board.size() != 5 or gs.job_board.any(func(job: Dictionary) -> bool: return job.min_band == band):
			problem = "With every %s job taken: %s" % [band, _ids(gs)]
		gs._board_taken.clear()
	gs.free()
	return problem


## The saved offers stay as they are on load, and a second player has no part in who is picked.
func test_an_old_save_of_a_large_lab_gets_the_new_mix_the_next_morning() -> String:
	var gs: GameStateScript = _state()
	_at(gs, 70)
	gs.refresh_job_board(6)
	gs.job_board.assign(gs._jobs_in_turn(gs._job_templates(), 0, 5))
	var before: Array = _ids(gs)
	var loaded: GameStateScript = _state()
	var problem: String = loaded.farm_from_dict(gs.farm_to_dict())
	if problem == "" and _ids(loaded) != before:
		problem = "The saved offers changed on load: %s" % [_ids(loaded)]
	loaded.refresh_job_board(7)
	gs.refresh_job_board(7)
	if problem == "" and (_ids(loaded) != _ids(gs) or _tight(loaded).size() != 2):
		problem = "The next morning: %s and %s." % [_ids(loaded), _ids(gs)]
	gs.free()
	loaded.free()
	return problem


## Nobody sells the Rb-2D, so the level-up and the offer both say where one is. A lab that has it hears less.
func test_a_clock_job_says_where_the_rubidium_reference_is() -> String:
	var gs: GameStateScript = _state()
	_at(gs, 59)
	var hint: String = " You can find one in the last cache of the Olympus Mons vents."
	var said: String = gs.lab_jobs_opened_text(58, 59)
	var job: Dictionary = gs._job_templates().filter(func(row: Dictionary) -> bool: return row.id == "winifred_beacon_oscillator")[0]
	var why: String = gs.job_accept_problem(job)
	_equip(gs)
	var after: String = gs.lab_jobs_opened_text(58, 59)
	var can: String = gs.job_accept_problem(job)
	gs.free()
	if said != " New customer for the job board: Winifred Threlkeld, with a radio beacon oscillator (tight tolerance). It needs your own frequency standard, Tier 3 or better." + hint:
		return "The level-up says: '%s'" % said
	if why != "Needs your own frequency standard (Tier 3 or better)." + hint:
		return "The offer says: '%s'" % why
	return "" if after == said.trim_suffix(hint) and can == "" else "With the Rb-2D: '%s', '%s'" % [after, can]
