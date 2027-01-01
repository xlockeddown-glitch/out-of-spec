extends RefCounted
## The drill rig screen (slice 384): it opens by the seam, shows only legal jobs, and
## shows the host's reply line.

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const SEED: int = 384
const WD1: String = "reference_gauge"

var _tree: SceneTree
var _holder: Button
var _screen: WellUI
var _problems: Array[String] = []
var _helper := StateHelper.new()


func _run(body: Callable) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var old_out: Dictionary = CoopWalkers.out.duplicate(true)
	var old_guest: bool = FarmCommands.guest
	var old_block: bool = RoverController.input_blocked
	var was_guest: bool = CoopWalkers._was_guest
	var old_well: Dictionary = GameState.well_state.duplicate(true)
	var old_secret: Dictionary = GameState.well_secret.duplicate(true)
	var old_owned: Dictionary = GameState.owned_standards.duplicate(true)
	var old_days: float = GameClock.elapsed_days
	var old_waits: bool = GameClock.morning_waits
	CoopWalkers._was_guest = false
	_holder = Button.new()
	_tree.root.add_child(_holder)
	_holder.grab_focus()
	_problems.clear()
	var result: String = await _helper._with_state(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)  # [PLACEHOLDER] test clock
		GameClock.morning_waits = false
		GameState.world_seed = SEED
		GameState.claim_secret = ClaimCase.draw_secret(SEED)
		GameState.claim_state = ClaimCase.clean()
		GameState.claim_state.stake = { "good": true, "seam": [_seam().x, _seam().y] }
		GameState.well_state = WellRig.clean()
		GameState.well_secret = {}
		GameState.owned_standards.erase(WD1)
		_stand(_seam())
		await body.call()
		if is_instance_valid(_screen):
			_screen.free()
		return "\n".join(_problems))
	_holder.free()
	GameState.well_state = old_well
	GameState.well_secret = old_secret
	GameState.owned_standards = old_owned
	GameClock.elapsed_days = old_days
	GameClock.morning_waits = old_waits
	CoopWalkers.out = old_out
	CoopWalkers._was_guest = was_guest
	FarmCommands.guest = old_guest
	RoverController.input_blocked = old_block
	return result


func _seam() -> Vector2:
	var seams: Array = ClaimCase.draw_secret(SEED).seams
	return Vector2(seams[0][0], seams[0][1])


func _stand(at: Vector2) -> void:
	CoopWalkers.stand(GameState.local_player_id, Vector3(at.x, 0.0, at.y))


func _open() -> void:
	if is_instance_valid(_screen):
		_screen.free()
	if not WellUI.open_for(_holder):
		_problems.append("Couldn't open: '%s'" % WellUI.reach_problem())
	_screen = _tree.get_first_node_in_group(WellUI.GROUP) as WellUI
	if _screen == null:
		_screen = WellUI.new()
		_tree.root.add_child(_screen)


func _keys() -> Array[String]:
	var out: Array[String] = []
	for button: Button in _screen.find_children("*", "Button", true, false):
		var key: String = str(button.get_meta(&"station_key", ""))
		if key != "" and key != "close" and not button.is_queued_for_deletion():
			out.append(key)
	out.sort()
	return out


func _press(key: String) -> void:
	var button: Button = _screen.button_for(key)
	if button == null or button.disabled:
		_problems.append("Missing or disabled: " + key)
		return
	button.pressed.emit()
	await _tree.process_frame
	await _tree.process_frame


func _shows(text: String) -> bool:
	for label: Label in _screen.find_children("*", "Label", true, false):
		if not label.is_queued_for_deletion() and text in label.text:
			return true
	return false


func _expect(keys: Array[String], when: String) -> void:
	var want: Array[String] = keys.duplicate()
	want.sort()
	if _keys() != want:
		_problems.append("%s the buttons should be %s, got %s." % [when, want, _keys()])


func test_it_opens_by_the_seam_and_blocks_driving() -> String:
	return await _run(func() -> void:
		_open()
		if not RoverController.input_blocked:
			_problems.append("The screen should block driving.")
		if _screen.find_child("Dial", true, false) is not PressureDial:
			_problems.append("The screen should show a pressure dial.")
		_expect(["setup"], "Before the rig,")
		_screen.free()
		_stand(_seam() + Vector2(WellRig.REACH_M + 5.0, 0))
		if WellUI.open_for(_holder):
			_problems.append("Too far from the seam, the screen should not open."))


func test_only_legal_buttons_and_the_reply_line_shows() -> String:
	return await _run(func() -> void:
		_open()
		await _press("setup")
		if GameState.well_state.get("stage", "") != "set":
			_problems.append("Set up should put the rig up: %s" % [GameState.well_state])
			return
		var said: String = WellRig.line("set_up")
		if not _shows(said.substr(0, mini(20, said.length()))):
			_problems.append("The reply line should show after set up.")
		_stand(Vector2(GameState.well_state.site[0], GameState.well_state.site[1]))
		_expect(["bolt", "listen", "valve_down", "valve_up"], "Set up without the WD-1,")
		if _screen.button_for("valve_down") != null:
			_problems.append("Valve - should be locked with the valve shut.")
		if not _shows(WellRig.line("ui_no_wd1")):
			_problems.append("Without the WD-1, the screen should say where to get one.")
		await _press("bolt")
		_expect(["listen", "push", "reset", "valve_down", "valve_up"], "Bolted without the WD-1,")
		await _press("valve_up")
		if int(GameState.well_state.valve) != 1:
			_problems.append("Valve + should open the valve a notch.")
		await _press("listen")
		var key: String = "listen_" + str(WellRig.band(GameState.well_state))
		var clue: String = WellRig.line(key)
		if not _shows(clue.substr(0, mini(20, clue.length()))):
			_problems.append("Listening should show the true-pressure clue.")
		GameState.owned_standards[WD1] = 0
		GameState.well_changed.emit()
		await _tree.process_frame
		_expect(["check", "listen", "push", "reset", "valve_down", "valve_up"], "With the WD-1, before a check,")
		await _press("check")
		_expect(["check", "listen", "push", "reset", "trim", "valve_down", "valve_up"], "After a check,")
		if not _shows(WellRig.line("ui_ref").split("%")[0].strip_edges()):
			_problems.append("After a check the WD-1 reading should show."))


func test_status_lines_follow_the_view() -> String:
	var none: Array[String] = WellUI.status_lines({ "rig": false })
	if none != [WellRig.line("ui_stage_none")]:
		return "With no rig, one line: %s" % [none]
	var view: Dictionary = { "rig": true, "stage": "drilling", "band_lo": 110.0, "band_hi": 130.0, "pipes": 1, "sections": 3,
		"mud": 3, "mud_max": 6, "valve": 12, "valve_max": 20, "tries": 4, "burps": 2, "cracks": 1, "wd1": true, "ref": 121.5 }
	var lines: Array[String] = WellUI.status_lines(view)
	var all: String = "\n".join(lines)
	for want: String in ["1", "3", "12", "20", "110", "130"]:
		if not all.contains(want):
			return "The status should show %s: %s" % [want, all]
	if lines.size() != 7:
		return "Drilling with a WD-1 reading should give seven lines: %s" % [lines]
	return ""


# --- Two players at the rig --------------------------------------------------------

const PAL: String = "player_2"
const THIRD: String = "player_3"


func _with_crew(body: Callable, players: Array[String] = [GameState.HOST_PLAYER_ID, PAL, THIRD]) -> String:
	var held: Array[String] = CoopSession.players.duplicate()
	var held_id: String = GameState.local_player_id
	var crew: Dictionary = GameState.well_crew.duplicate()
	var kick: int = GameState.well_kick
	CoopSession.players.assign(players)
	var result: String = await _run(func() -> void:
		var cell0 := Vector2i(9, 9)
		var site: Vector2 = WellRig.site_of(cell0)
		GameState.well_state = { "stage": "bolted", "site": [site.x, site.y], "cell0": [cell0.x, cell0.y], "valve": 12, "pipes": 0,
			"depth": 0, "mud": WellRig.whole("MUD_MAX"), "tries": 0, "burps": 0, "cracks": 0, "trim": 0.0, "dial": 0.0,
			"ref": -1.0, "last": "", "hours": 0.0 }
		GameState.well_secret = { "offset": 25.0 }
		GameState.well_crew = {}
		GameState.well_kick = 0
		WellRig._redial(GameState)
		for who: String in players:
			CoopWalkers.stand(who, Vector3(site.x, 0.0, site.y))
		await body.call())
	GameState.local_player_id = held_id
	CoopSession.players.assign(held)
	GameState.well_crew = crew
	GameState.well_kick = kick
	return result


func _want(ok: bool, what: String) -> void:
	if not ok:
		_problems.append(what)


func test_alone_the_screen_has_no_stations() -> String:
	return await _with_crew(func() -> void:
		_open()
		_expect(["valve_down", "valve_up", "listen", "push", "reset"], "alone at the rig")
		_want(not _shows(WellUI.line("ui_crew_offer")), "Alone, nothing should be said of a crew.")
	, [GameState.HOST_PLAYER_ID])


func test_the_drill_hand_has_the_feel_and_no_dial() -> String:
	return await _with_crew(func() -> void:
		_open()
		_want(_shows(WellUI.line("ui_crew_offer")), "With a friend here, the screen should offer the stations.")
		_expect(["valve_down", "valve_up", "listen", "push", "reset", "take_drill", "take_valve"], "with a friend here")
		_screen.button_for("take_drill").grab_focus()
		await _press("take_drill")
		_want(_screen.get_viewport().gui_get_focus_owner() != _screen.button_for("let_go"), "A second press of Take must not let go.")
		_want(_screen._dial != null, "Until someone is on the valve, the drill hand still reads the dial.")
		GameState.well_station("valve", PAL)
		_expect(["listen", "lean", "reset", "let_go"], "on the drill in a crew")
		_want(_screen._dial == null and _shows(WellUI.line("ui_back")), "The drill hand's back is to the gauge.")
		_screen.button_for("lean").grab_focus()
		await _press("lean")
		_expect(["listen", "push", "let_go"], "with the bit turning")
		_want(_screen.button_for("push").text == WellUI.line("ui_finish"), "The push should read as the finish.")
		_want(_screen.get_viewport().gui_get_focus_owner() == _screen.button_for("listen"), "A second press of Start must not finish.")
		await _press("listen")
		_want(_shows(WellUI.line("feel_low")) or _shows(WellUI.line("feel_high")), "The rod should say how it feels.")
		GameState.well_valve(11, PAL)
		_want(_shows(WellUI.line("ui_feel_old")), "An old feel should not stand once the valve turns.")
	)


func test_the_valve_hand_has_the_dial_and_a_third_player_only_watches() -> String:
	return await _with_crew(func() -> void:
		_open()
		await _press("take_valve")
		GameState.well_station("drill", PAL)
		_expect(["valve_down", "valve_up", "let_go"], "on the valve in a crew")
		var before: float = _screen.shown.dial
		GameState.well_lean(-1, -1, -1, PAL)
		_want(_screen._dial != null and _screen.shown.dial != before, "The valve hand's dial should jump with the kick.")
		_want(_shows(WellUI.line("ui_run_valve")), "The valve hand should be told the line kicked.")
		_want(not _shows(WellUI.line("feel_low")) and not _shows(WellUI.line("feel_high")), "The feel is the drill hand's to tell.")
		GameState.local_player_id = THIRD
		_screen._refresh()
		_expect([], "for a third player")
		_want(_shows(WellUI.line("ui_run_watch")), "A third player should see that the bit is turning.")
		GameState.local_player_id = GameState.HOST_PLAYER_ID
	)


func test_closing_the_screen_lets_go_even_with_a_job_still_out() -> String:
	return await _with_crew(func() -> void:
		_open()
		await _press("take_valve")
		GameState.well_station("drill", PAL)
		GameState.well_lean(-1, -1, -1, PAL)
		_screen.close()
		await _tree.process_frame
		await _tree.process_frame
		_want(WellRig.holder(GameState, "valve") == "" and not WellRig.running(GameState), "Closing should let go: %s" % [GameState.well_crew])
		_want(WellRig.holder(GameState, "drill") == PAL, "Only your own station is let go.")
		# A guest whose last job is still out is refused at first, and must ask again.
		_open()
		await _press("take_valve")
		var held_remote: Callable = FarmCommands.remote
		FarmCommands.guest = true
		FarmCommands._waiting = true
		FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
			FarmCommands.guest = false
			var answer: Variant = GameState.callv(action, arguments)
			FarmCommands.guest = true
			return answer
		_screen.close()
		await _tree.create_timer(WellUI.LET_GO_S * 0.5).timeout
		var stuck: bool = WellRig.holder(GameState, "valve") != ""
		FarmCommands._waiting = false
		await _tree.create_timer(WellUI.LET_GO_S * 2.0).timeout
		FarmCommands.guest = false
		FarmCommands.remote = held_remote
		_want(stuck and WellRig.holder(GameState, "valve") == "", "The let go should be asked again once the last job is back.")
	)


func test_losing_the_valve_hand_takes_the_finish_from_under_the_finger() -> String:
	return await _with_crew(func() -> void:
		for focus: String in ["push", "listen"]:
			_open()
			await _press("take_drill")
			GameState.well_station("valve", PAL)
			await _press("lean")
			await _press("listen")
			_screen.button_for(focus).grab_focus()
			var before: Dictionary = GameState.well_state.duplicate(true)
			GameState.well_station("", PAL)
			_want(_shows(WellUI.line("ui_crew_off")), "The drill hand should hear that the section stopped (%s)." % focus)
			_want(not _shows(WellUI.line("feel_low")) and not _shows(WellUI.line("feel_high")), "The old feel should be gone (%s)." % focus)
			_want(_screen.get_viewport().gui_get_focus_owner() == _screen.button_for("let_go"), "The next press must not drill alone (%s)." % focus)
			await _press("let_go")
			_want(GameState.well_state == before, "Losing a hand should cost nothing (%s)." % focus)
	)


func test_letting_go_never_leaves_the_finger_on_reset() -> String:
	return await _with_crew(func() -> void:
		var focus := func() -> Control: return _screen.get_viewport().gui_get_focus_owner()
		for take: String in ["take_drill", "take_valve"]:
			var other: String = "valve" if take == "take_drill" else "drill"
			GameState.well_station("", PAL)
			_open()
			await _press(take)
			GameState.well_station(other, PAL)
			GameState.well_lean(-1, -1, -1, GameState.HOST_PLAYER_ID if take == "take_drill" else PAL)
			_want(WellRig.running(GameState), "The bit should be turning (%s)." % take)
			GameState.well_state.pipes = 2
			GameState.well_state.depth = 2
			_screen._refresh()
			var hours: float = GameState.well_state.hours
			_screen.button_for("let_go").grab_focus()
			await _press("let_go")
			_want(focus.call() == _screen.button_for(take), "After letting go the finger should be on taking it back (%s)." % take)
			(focus.call() as Button).pressed.emit()
			await _tree.process_frame
			_want(GameState.well_state.pipes == 2 and GameState.well_state.hours == hours, "Let go pressed twice must cost nothing (%s): %s" % [take, GameState.well_state])
		# Whatever goes from under the finger, Reset is not what takes its place.
		GameState.well_station("", PAL)
		_open()
		_screen.button_for("take_drill").grab_focus()
		CoopSession.players.assign([GameState.HOST_PLAYER_ID])
		GameState.well_crew = {}
		_screen._refresh()
		_want(_screen.button_for("reset") != null and focus.call() == _screen.button_for("close"), "Close, not Reset, should take the place of a button that went.")
		_screen.button_for("reset").grab_focus()
		_screen._refresh()
		_want(focus.call() == _screen.button_for("reset"), "A finger already on Reset should stay there.")
	)


## The last friend leaves the game: both stations are cleared, and the jobs under the finger are
## now done alone, for hours and with things to go wrong. The finger goes to Close.
func test_the_last_friend_leaving_the_game_puts_the_finger_on_close() -> String:
	return await _with_crew(func() -> void:
		var focus := func() -> Control: return _screen.get_viewport().gui_get_focus_owner()
		var friends: Array[String] = CoopSession.players.duplicate()
		for case: Array in [["drill", "push"], ["drill", "listen"], ["drill", "let_go"], ["valve", "valve_up"],
				["valve", "let_go"], ["", "take_drill"], ["", "take_valve"]]:
			var mine: String = case[0]
			CoopSession.players.assign(friends)
			GameState.well_crew = {}
			GameState.well_state.merge({ "pipes": 2, "depth": 2, "valve": 1 }, true)
			_open()
			if mine != "":
				await _press("take_" + mine)
				GameState.well_station("valve" if mine == "drill" else "drill", PAL)
				GameState.well_lean(-1, -1, -1, GameState.HOST_PLAYER_ID if mine == "drill" else PAL)
				_want(WellRig.running(GameState), "The bit should be turning (%s)." % [case])
			_screen._refresh()
			_screen.button_for(case[1]).grab_focus()
			var before: String = str([GameState.well_state.pipes, GameState.well_state.depth, GameState.well_state.hours])
			CoopSession.players.assign([GameState.HOST_PLAYER_ID])
			WellRig.tidy(GameState)
			_screen._refresh()
			_want(GameState.well_crew.is_empty(), "Nobody should hold a station (%s)." % [case])
			_want(focus.call() == _screen.button_for("close"), "The finger should be on Close, not on %s (%s)." % [focus.call(), case])
			_want(before == str([GameState.well_state.pipes, GameState.well_state.depth, GameState.well_state.hours]), "A friend leaving must cost nothing (%s)." % [case])
	)


func test_a_station_asked_for_on_an_earlier_screen_is_let_go_by_the_next() -> String:
	return await _with_crew(func() -> void:
		_open()
		var held_remote: Callable = FarmCommands.remote
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
			await _tree.create_timer(WellUI.LET_GO_S * 3.0).timeout
			FarmCommands.guest = false
			var answer: Variant = GameState.callv(action, arguments)
			FarmCommands.guest = true
			return answer
		_screen.button_for("take_drill").pressed.emit()
		_screen.close()
		await _tree.process_frame
		await _tree.process_frame
		_open()
		await _tree.create_timer(WellUI.LET_GO_S * 1.5).timeout
		var early: bool = WellRig.holder(GameState, "drill") == ""
		_screen.close()  # Still no answer, so this screen has never seen the station.
		await _tree.create_timer(WellUI.LET_GO_S * 3.0).timeout
		var given: bool = WellRig.holder(GameState, "drill") != ""
		await _tree.create_timer(WellUI.LET_GO_S * 6.0).timeout
		FarmCommands.guest = false
		FarmCommands.remote = held_remote
		_want(early and given and WellRig.holder(GameState, "drill") == "", "The second screen should let the station go: %s, %s, %s" % [early, given, GameState.well_crew])
	)


func test_a_job_pressed_on_the_next_screen_does_not_forget_the_take_still_out() -> String:
	return await _with_crew(func() -> void:
		_open()
		var held_remote: Callable = FarmCommands.remote
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
			await _tree.create_timer(WellUI.LET_GO_S * 3.0).timeout
			FarmCommands.guest = false
			var answer: Variant = GameState.callv(action, arguments)
			FarmCommands.guest = true
			return answer
		_screen.button_for("take_drill").pressed.emit()
		_screen.close()
		await _tree.process_frame
		await _tree.process_frame
		_open()
		var job: Button = null
		for button: Button in _screen._stops:
			var key: String = str(button.get_meta(&"station_key", ""))
			if not button.disabled and key != "close" and not key.begins_with("take_") and job == null:
				job = button
		_want(job != null, "A job button should be open on the second screen.")
		if job != null:
			job.pressed.emit()
		_screen.close()  # Before the host has answered either.
		await _tree.create_timer(WellUI.LET_GO_S * 14.0).timeout
		FarmCommands.guest = false
		FarmCommands.remote = held_remote
		_want(WellRig.holder(GameState, "drill") == "", "The station still on its way should be let go: %s" % [GameState.well_crew])
	)


func test_closing_before_the_station_is_given_still_lets_go() -> String:
	return await _with_crew(func() -> void:
		_open()
		var held_remote: Callable = FarmCommands.remote
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
			await _tree.create_timer(WellUI.LET_GO_S).timeout
			FarmCommands.guest = false
			var answer: Variant = GameState.callv(action, arguments)
			FarmCommands.guest = true
			return answer
		_screen.button_for("take_drill").pressed.emit()
		_screen.close()
		await _tree.create_timer(WellUI.LET_GO_S * 1.5).timeout
		var given: bool = WellRig.holder(GameState, "drill") != ""
		await _tree.create_timer(WellUI.LET_GO_S * 4.0).timeout
		FarmCommands.guest = false
		FarmCommands.remote = held_remote
		_want(given and WellRig.holder(GameState, "drill") == "", "A station given after the screen closed should be let go: %s, %s" % [given, GameState.well_crew])
	)


func test_the_rig_turns_its_rod_and_the_needle_jumps_while_drilling() -> String:
	var site := WellSite.build()
	var cell0 := Vector2i(9, 9)
	var at: Vector2 = WellRig.site_of(cell0)
	var state: Dictionary = { "stage": "bolted", "site": [at.x, at.y], "cell0": [9, 9], "valve": 12, "pipes": 0, "depth": 0,
		"mud": 6, "tries": 0, "burps": 0, "cracks": 0, "trim": 0.0, "dial": 145.0, "ref": -1.0, "last": "", "hours": 0.0 }
	site.refresh(state)
	var why: String = ""
	var up: float = site._rod.position.y
	if site.is_processing():
		why = "The rod should rest until a section is under way."
	site.refresh(state, {}, { "drill": "a", "valve": "b", "run": true, "dial": 165.0 })
	site._process(0.1)
	if why == "" and (not site.is_processing() or site._rod.position.y >= up or site._rod.rotation.y == 0.0):
		why = "The rod should sink and turn while a section is under way."
	if why == "" and not is_equal_approx(site._needle.rotation.z, WellSite.needle_roll(165.0)):
		why = "The needle should show the kick."
	site.refresh(state)
	if why == "" and (site.is_processing() or site._rod.position.y != up or not is_equal_approx(site._needle.rotation.z, WellSite.needle_roll(145.0))):
		why = "The rod and needle should come back to rest."
	site.free()
	return why


## The page doesn't scroll, so its fullest pages must fit, with the longest reply at the bottom.
func test_the_fullest_pages_fit_without_scrolling() -> String:
	var held_crew: Dictionary = GameState.well_crew.duplicate(true)
	var held_players: Array[String] = CoopSession.players.duplicate()
	var me: String = GameState.local_player_id
	var longest: String = ""
	for id: String in ["burp_green", "no_wd1", "took_valve", "took_drill", "bolted", "no_pad"]:
		if WellRig.line(id).length() > longest.length():
			longest = WellRig.line(id)
	var why: String = await _run(func() -> void:
		CoopSession.players.assign([me, "a friend with a long name"])
		for size: float in GameSettings.TEXT_SIZES:  # Larger text leaves fewer units.
			for stage: String in ["", "set", "drilling"]:
				for crew: Dictionary in [{}, { "drill": me, "valve": "a friend with a long name", "run": true, "dial": 165.0 }, { "drill": "a friend with a long name", "valve": me, "run": true, "dial": 165.0 }]:
					for owns: bool in [false, true]:
						if stage != "drilling" and not crew.is_empty():
							continue
						GameState.well_state = {} if stage == "" else { "stage": stage, "site": [_seam().x, _seam().y], "cell0": [9, 9],
							"valve": 12, "pipes": 2, "depth": 2, "mud": 6, "tries": 10, "burps": 10, "cracks": 10, "trim": 0.0,
							"dial": 145.0, "ref": 145.25 if owns else -1.0, "last": "", "hours": 0.0 }
						GameState.well_crew = crew.duplicate()
						if owns:
							GameState.owned_standards[WD1] = 0
						else:
							GameState.owned_standards.erase(WD1)
						var viewport := SubViewport.new()
						viewport.size = Vector2i(roundi(1920 / size), roundi(1080 / size))
						viewport.disable_3d = true
						_tree.root.add_child(viewport)
						var screen := WellUI.new()
						viewport.add_child(screen)
						(screen.get("_message") as Label).text = PlayerText.glue(longest)
						for i: int in 4:
							await _tree.process_frame
						var panel: Control = screen.get("_panel") as Control
						var needs: Vector2 = panel.get_combined_minimum_size()
						if not Rect2(12, 12, viewport.size.x - 24, viewport.size.y - 24).encloses(panel.get_global_rect()):
							_problems.append("Text %s, stage '%s', crew %s, WD-1 %s: the page needs %s, more than the screen holds." % [size, stage, crew, owns, needs])
						screen.free()
						viewport.free()
	)
	GameState.well_crew = held_crew
	CoopSession.players.assign(held_players)
	return why
