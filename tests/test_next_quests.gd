extends RefCounted
## Slice 1299. When the next quests open: the lowest lab level above the farm's,
## or the open quest that still blocks one. Daily asks and hidden quests stay out.
## The sample levels 41 and 42 are the ones the slice names. Fixture ids are
## slice1299_* so they do not collide with quests other slices add.

const HOST: String = "player_1"
const GUEST: String = "player_2"
const PIN_PATH: String = "user://test_next_quests_pin.cfg"
const SEEN_PATH: String = "user://test_next_quests_seen.cfg"
const LATE: String = "Late Bench"
const OPEN_TITLE: String = "Opening Day"
const AFTER: String = "After The Day"
const SHUT: String = "Still Shut"
const SECRET_TITLE: String = "Secret Dish"


func _frame() -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame


func _snap() -> Dictionary:
	return {
		"quests": DataManager._records[&"quests"]["quests"],
		"lab_xp": GameState.lab_xp,
		"kept": GameState.lab_gates_kept.duplicate(),
		"quest_state": GameState.quest_state.duplicate(true),
		"player_quest_state": GameState.player_quest_state.duplicate(true),
		"places": GameState.player_places.duplicate(true),
		"visits": GameState.lab_visits.duplicate(true),
		"skills": GameState.player_skill_xp.duplicate(true),
		"actions": GameState.action_counts.duplicate(true),
		"players": CoopSession.players.duplicate(),
		"local": GameState.local_player_id,
		"guest": FarmCommands.guest,
		"credibility": GameState.credibility,
		"pin": QuestPin.path,
		"seen": QuestSeen.path,
	}


func _restore(snap: Dictionary) -> void:
	DirAccess.remove_absolute(PIN_PATH)
	DirAccess.remove_absolute(SEEN_PATH)
	DataManager._records[&"quests"]["quests"] = snap.quests
	GameState.lab_xp = int(snap.lab_xp)
	GameState.lab_gates_kept.assign(snap.kept)
	GameState.quest_state = snap.quest_state
	GameState.player_quest_state = snap.player_quest_state
	GameState.player_places = snap.places
	GameState.lab_visits = snap.visits
	GameState.player_skill_xp = snap.skills
	GameState.action_counts = snap.actions
	CoopSession.players.assign(snap.players)
	GameState.local_player_id = str(snap.local)
	FarmCommands.guest = bool(snap.guest)
	GameState.credibility = int(snap.credibility)
	QuestPin.path = str(snap.pin)
	QuestPin.reset()
	QuestSeen.path = str(snap.seen)
	QuestSeen.reset()


func _quest(id: String, title: String, gates: Dictionary, kind: String = "story", scope: String = "farm") -> Dictionary:
	return {
		"id": id, "kind": kind, "giver": "lin", "title": title, "scope": scope,
		"queue": false, "gates": gates, "offer": {"when": "always"},
		"steps": [{"id": "step", "text": "Till one row.", "check": "counter", "counter": "till", "at_least": 1}],
		"rewards": {},
	}


func _install(quests: Array) -> String:
	var mine: Dictionary = {}
	for quest: Dictionary in quests:
		var problem: String = QuestEngine.data_problem(quest)
		if problem != "":
			return "%s: %s" % [str(quest.get("id", "")), problem]
		if not QuestEngine.is_sound(quest):
			return "%s is not sound." % str(quest.get("id", ""))
		mine[StringName(str(quest.id))] = quest
	DataManager._records[&"quests"]["quests"] = mine
	GameState.quest_state = {}
	GameState.player_quest_state = {}
	GameState.lab_gates_kept.clear()
	return ""


func _at(level: int) -> void:
	GameState.lab_xp = GameState.xp_for_level(level)


func _open(id: String) -> void:
	GameState.quest_state[id] = {"done": -1, "steps_done": []}
	GameState.quests_changed.emit()


func _done(id: String) -> void:
	GameState.quest_state[id] = {"done": 1, "steps_done": ["step"]}
	GameState.quests_changed.emit()


func _level(level: int, now: int) -> Dictionary:
	return {
		"text": "New quests open at lab level %s." % SP811.integer(level),
		"why": "You're at %s. Jobs and calibrations both help." % SP811.integer(now),
	}


func _finish(title: String) -> Dictionary:
	return {"text": "Finish %s to open the next one." % title, "why": ""}


func _waiting() -> Dictionary:
	return {"text": "There are more quests to open.", "why": ""}


func _coming() -> Dictionary:
	return {"text": "More quests are on the way.", "why": "They arrive in the mornings, a few at a time."}


func _every() -> Dictionary:
	return {
		"text": "You've opened every quest there is.",
		"why": "The small things are new each morning.",
	}


func _same(got: Dictionary, want: Dictionary) -> String:
	if str(got.get("text", "")) != str(want.text) or str(got.get("why", "")) != str(want.why):
		return "Got '%s' / '%s', want '%s' / '%s'." % [got.get("text", ""), got.get("why", ""), want.text, want.why]
	return ""


func _pack() -> Array:
	var shut := _quest("slice1299_shut", SHUT, {})
	shut["offer"] = {"when": "day_at_least", "day": 99999}
	var needs := _quest("slice1299_needs_shut", "Needs The Shut One", {"quest_done": "slice1299_shut"})
	var late := _quest("slice1299_late", LATE, {"lab_level": 42})
	var opening := _quest("slice1299_opening", OPEN_TITLE, {})
	opening["offer"] = shut["offer"]
	var after := _quest("slice1299_after", AFTER, {"lab_level": 20, "quest_done": "slice1299_opening"})
	var daily := _quest("slice1299_daily", "Daily Sweep", {"lab_level": 40}, "daily", "player")
	var secret := _quest("slice1299_secret", SECRET_TITLE, {"lab_gate": "relay_dish"})
	var hidden := _quest("slice1299_hidden", "Hidden Chore", {"lab_level": 40})
	hidden["hidden"] = true
	return [shut, needs, late, opening, after, daily, secret, hidden]


## A pure lab wait wins over an open quest, a closed quest, a daily and a secret gate.
func test_the_next_level_is_the_lowest_clear_one() -> String:
	var snap := _snap()
	var later := _quest("slice1299_later", "Later Bench", {"lab_level": 55})
	var problem := _install(_pack() + [later])
	if problem == "":
		_at(39)
		_open("slice1299_opening")
		var got: Dictionary = NextQuests.lines(GameState, HOST)
		problem = _same(got, _level(42, 39))
	_restore(snap)
	return problem


## No higher clear level: name the open quest, never the one it blocks.
func test_an_open_quest_is_named_when_it_blocks_the_next() -> String:
	var snap := _snap()
	var quests: Array = []
	for quest: Dictionary in _pack():
		if str(quest.id) != "slice1299_late":
			quests.append(quest)
	var problem := _install(quests)
	if problem == "":
		_at(41)
		_open("slice1299_opening")
		problem = _same(NextQuests.lines(GameState, HOST), _finish(OPEN_TITLE))
	_restore(snap)
	return problem


## A quest already at its required level may still be waiting to be offered.
func test_nothing_ahead_says_every_quest_is_open() -> String:
	var snap := _snap()
	var problem := _install(_pack())
	if problem == "":
		_at(41)
		for id: String in ["slice1299_shut", "slice1299_needs_shut", "slice1299_late", "slice1299_opening", "slice1299_after"]:
			_done(id)
		var exact := _quest("slice1299_exact", "Already There", {"lab_level": 41})
		problem = QuestEngine.data_problem(exact)
		if problem == "":
			DataManager._records[&"quests"]["quests"][StringName(exact.id)] = exact
			problem = _same(NextQuests.lines(GameState, HOST), _coming())
		if problem == "":
			_open("slice1299_exact")
			problem = _same(NextQuests.lines(GameState, HOST), _every())
	_restore(snap)
	return problem


## The first week and the queue hold quests back whose gates are met. Those come without a level,
## so the level line would mislead. A giver with a story under way is not about to bring one.
func test_a_quest_that_waits_for_a_morning_comes_before_the_level() -> String:
	var snap := _snap()
	var held := _quest("slice1299_held", "Held Back", {})
	var late := _quest("slice1299_late", LATE, {"lab_level": 42})
	var problem := _install([held, late])
	if problem == "":
		_at(41)
		problem = _same(NextQuests.lines(GameState, HOST), _coming())
		if problem == "":
			held["giver"] = "bram"
			var under_way := _quest("slice1299_under_way", "Under Way", {})
			under_way["giver"] = "bram"
			DataManager._records[&"quests"]["quests"][StringName(under_way.id)] = under_way
			_open("slice1299_under_way")
			if not QuestEngine.giver_is_busy(GameState, held, GameState.quest_state, GameState.players_present()):
				problem = "The fixture's giver must be one who gives one story at a time."
			else:
				problem = _same(NextQuests.lines(GameState, HOST), _level(42, 41))
	_restore(snap)
	return problem


## A kept lab gate does not count. One still shut counts as its level.
func test_a_kept_lab_gate_is_already_open() -> String:
	var snap := _snap()
	var problem := _install([_quest("slice1299_permit", "Permit Trip", {"lab_gate": "expedition_permit"})])
	if problem == "":
		_at(10)
		problem = _same(NextQuests.lines(GameState, HOST), _level(30, 10))
		if problem == "":
			GameState.lab_gates_kept.append("expedition_permit")
			_at(11)
			problem = _same(NextQuests.lines(GameState, HOST), _coming())
	_restore(snap)
	return problem


## One option of any_gate can be the lab wait. Once another option holds, nothing is ahead.
func test_any_gate_uses_the_option_that_already_holds() -> String:
	var snap := _snap()
	var quest := _quest("slice1299_either", "Either Way", {})
	quest["any_gate"] = [{"credibility": 20}, {"lab_level": 6}]
	var problem := _install([quest])
	if problem == "":
		_at(1)
		GameState.credibility = 0
		problem = _same(NextQuests.lines(GameState, HOST), _level(6, 1))
		if problem == "":
			GameState.credibility = 20
			GameState.credibility_changed.emit(20)
			problem = _same(NextQuests.lines(GameState, HOST), _coming())
	_restore(snap)
	return problem


func test_a_visit_must_hold_before_its_lab_level_counts() -> String:
	var snap := _snap()
	var trip := _quest("slice1299_trip", "A Trip", {"lab_level": 50})
	trip.offer = {"when": "counter", "counter": "reached_valles_marineris", "at_least": 1}
	var next := _quest("slice1299_later", "Later Bench", {"lab_level": 60})
	var problem := _install([trip, next])
	if problem == "":
		GameState.action_counts = {}
		_at(48)
		problem = _same(NextQuests.lines(GameState, HOST), _level(60, 48))
		if problem == "":
			GameState.action_counts[HOST] = {"reached_valles_marineris": {"count": 1, "xp": 0}}
			_at(49)
			problem = _same(NextQuests.lines(GameState, HOST), _level(50, 49))
	_restore(snap)
	return problem


func test_a_quest_title_requires_the_rest_of_the_gates() -> String:
	var snap := _snap()
	var opening := _quest("slice1299_opening", OPEN_TITLE, {})
	var later := _quest("slice1299_after", AFTER, {"lab_level": 42, "quest_done": "slice1299_opening"})
	var problem := _install([opening, later])
	if problem == "":
		_at(41)
		_open("slice1299_opening")
		problem = _same(NextQuests.lines(GameState, HOST), _waiting())
		if problem == "":
			_at(42)
			problem = _same(NextQuests.lines(GameState, HOST), _finish(OPEN_TITLE))
	_restore(snap)
	return problem


## A skill that is still short is not a lab wait. Training it, with no new book, opens the line.
func test_a_skill_gate_counts_once_it_holds() -> String:
	var snap := _snap()
	var quest := _quest("slice1299_skilled", "Skilled Job", {"lab_level": 42, "skill": {"id": "calibration", "level": 5}})
	var problem := _install([quest])
	if problem == "":
		_at(41)
		_zero_skill("calibration")
		problem = _same(NextQuests.lines(GameState, HOST), _waiting())
		if problem == "":
			_give_skill(HOST, "calibration", 5)
			problem = _same(NextQuests.lines(GameState, HOST), _level(42, 41))
	_restore(snap)
	return problem


func _zero_skill(skill: String) -> void:
	for id: Variant in GameState.player_skill_xp.keys():
		(GameState.player_skill_xp[id] as Dictionary)[skill] = 0


func _give_skill(who: String, skill: String, level: int) -> void:
	var own: Dictionary = GameState.player_skill_xp.get(who, {})
	own[skill] = GameState.xp_for_level(level)
	GameState.player_skill_xp[who] = own
	GameState.skill_leveled.emit(who, skill, level)


## The words stay until the book changes, even if a quest's level is edited in place.
func test_the_answer_stays_until_the_book_changes() -> String:
	var snap := _snap()
	var late := _quest("slice1299_late", LATE, {"lab_level": 42})
	var problem := _install([late])
	if problem == "":
		_at(41)
		var first: Dictionary = NextQuests.lines(GameState, HOST)
		problem = _same(first, _level(42, 41))
		if problem == "":
			first.text = "nope"
			late.gates["lab_level"] = 70
			var second: Dictionary = NextQuests.lines(GameState, HOST)
			problem = _same(second, _level(42, 41))
			if problem == "":
				_open("slice1299_dummy")
				problem = _same(NextQuests.lines(GameState, HOST), _level(70, 41))
	_restore(snap)
	return problem


## A guest has no day_started. The lab level and the book are the host's, so both agree.
func test_a_guest_sees_the_hosts_level() -> String:
	var snap := _snap()
	var problem := _install([_quest("slice1299_late", LATE, {"lab_level": 42})])
	if problem == "":
		_at(41)
		var host: Dictionary = NextQuests.lines(GameState, HOST)
		FarmCommands.guest = true
		GameState.local_player_id = GUEST
		CoopSession.players.assign([HOST, GUEST])
		var guest: Dictionary = NextQuests.lines(GameState, GUEST)
		problem = _same(guest, host)
		if problem == "":
			problem = _same(guest, _level(42, 41))
		if problem == "":
			# Only a skill-gated quest is left. The guest's skill is the one that meets it.
			_done("slice1299_late")
			_zero_skill("calibration")
			_give_skill(GUEST, "calibration", 5)
			var skilled := _quest("slice1299_skilled", "Skilled Job", {"lab_level": 42, "skill": {"id": "calibration", "level": 5}})
			var sound: String = QuestEngine.data_problem(skilled)
			if sound != "":
				problem = sound
			else:
				DataManager._records[&"quests"]["quests"][StringName(skilled.id)] = skilled
				var again: Dictionary = NextQuests.lines(GameState, HOST)
				problem = _same(again, NextQuests.lines(GameState, GUEST))
				if problem == "":
					problem = _same(again, _level(42, 41))
	_restore(snap)
	return problem


func _in_the_dome() -> void:
	GameState.player_places[HOST] = [ZonePresence.DOME, 0]
	var visits: Dictionary = GameState.lab_visits.duplicate(true)
	visits.erase("open")
	GameState.lab_visits = visits


## WHAT NOW? says it only when the list would otherwise be empty.
func test_what_now_says_it_when_nothing_is_left() -> String:
	var snap := _snap()
	var problem := _install(_pack())
	if problem == "":
		_at(41)
		_in_the_dome()
		var rows: Array[Dictionary] = WhatNow.ideas(GameState, HOST)
		if rows.size() != 1 or rows[0].id != "rest" or rows[0].kind != "Rest":
			problem = "An empty list should be the one rest row: %s" % [rows]
		else:
			problem = _same(rows[0], _level(42, 41))
		if problem == "":
			_open("slice1299_opening")
			var busy: Array[Dictionary] = WhatNow.ideas(GameState, HOST)
			if busy.any(func(row: Dictionary) -> bool: return row.id == "rest"):
				problem = "The next-quest line replaced a real row: %s" % [busy]
			elif busy.is_empty():
				problem = "An open quest did not fill WHAT NOW?."
	_restore(snap)
	return problem


## The quests page keeps the same line under the list, with quests and without.
func test_the_quests_page_keeps_the_line() -> String:
	var snap := _snap()
	QuestPin.path = PIN_PATH
	QuestPin.reset()
	QuestSeen.path = SEEN_PATH
	QuestSeen.reset()
	var problem := _install(_pack())
	var ui: QuestsUI = null
	if problem == "":
		_at(41)
		ui = QuestsUI.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(ui)
		ui.open()
		await _frame()
		problem = _note(ui, _level(42, 41), true)
		if problem == "":
			_open("slice1299_opening")
			_at(40)
			GameState.lab_xp_changed.emit()
			await _frame()
			problem = _note(ui, _level(42, 40), false)
		if problem == "":
			_done("slice1299_late")
			await _frame()
			problem = _note(ui, _finish(OPEN_TITLE), false)
	if ui != null:
		if ui.visible:
			ui.close()
		ui.free()
	_restore(snap)
	return problem


func _note(ui: QuestsUI, want: Dictionary, empty: bool) -> String:
	var note: Label = ui._next_quests
	if note == null or not note.is_visible_in_tree() or ui._scroll.is_ancestor_of(note):
		return "The quests page has no visible next-quest line below the scroll."
	if note.focus_mode != Control.FOCUS_NONE:
		return "The next-quest line is a focus stop."
	var texts: Array = ui._rows.get_children().filter(func(n: Node) -> bool: return n is Label).map(func(n: Node) -> String: return (n as Label).text)
	if empty != (QuestsUI.NONE_OPEN in texts):
		return "NONE_OPEN with an empty list is %s, texts %s." % [empty, texts]
	var words: String = str(want.text) if want.why == "" else "%s\n%s" % [want.text, want.why]
	if note.text != words:
		return "Page says '%s', want '%s'." % [note.text, words]
	return ""
