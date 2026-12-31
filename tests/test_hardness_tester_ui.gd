extends "res://tests/smith_screen_rig.gd"

const Stage := HardnessTesterUI.Stage
const ID := Smithing.TESTER_ID
const BLOCK := Smithing.BLOCK_ID

var _page: HardnessTesterUI:
	get: return _screen


func _open(mode: int = Mode.STANDARD) -> void:
	_shut()
	_sent.clear()
	MinigameSettings.set_mode(mode)
	HardnessTesterUI.open_for(_root.get_child(0))
	_screen = _root.get_tree().get_first_node_in_group(HardnessTesterUI.GROUP)
	_page.set_process(false)


func _make(kind: String = "hoe") -> void:
	GameState.forge_tool(kind, 795, 332, 75, GameState.local_player_id)


func _start(mode: int = Mode.STANDARD) -> void:
	_make()
	_open(mode)
	_page._stones[0].pressed.emit()


func _raise() -> void:
	_page._hold(_page._wheel)
	_page._process(6.0)


func test_no_tools_or_someone_elses_tool() -> String:
	return await _run(func() -> String:
		GameState.player_places[FRIEND] = [ZonePresence.DOME, 0]
		GameState.forge_tool("hoe", 795, 332, 75, FRIEND)
		_open()
		if Smithing.rows(GameState, FRIEND).is_empty() or not _words(_page).contains("Make a tool at the forge"):
			return "The empty rack needs directions to the forge."
		if not _page._stones.is_empty() or _page._action.visible or _page._wheel.visible:
			return "A tool from another player's rack appeared."
		return "")


func test_the_whole_test_at_both_sizes_with_every_input() -> String:
	return await _run(func() -> String:
		for dim: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
			_root.size = dim
			_root.content_scale_size = GameSettings.units_for(dim)
			for i: int in 4:
				var device: String = ["mouse", "touch", "keyboard", "controller"][i]
				GameState.gem_state = {}
				var kind: String = Smithing.numbers().kinds.keys()[i]
				_make(kind)
				_open()
				await _wait()
				var bad := await _work(device, kind)
				if bad != "":
					return "%s at %s: %s" % [device, dim, bad]
		return "")


func _work(device: String, kind: String) -> String:
	var row: Dictionary = _tools()[0]
	if not await _use(_page._stones[0], device) or _page._tool != row.id or _layout() != "":
		return "The tool could not be chosen. " + _layout()
	if not _words(_page).contains(row.maker_name) or not _words(_page).contains("shape is 75"):
		return "The maker or shape is missing."
	var band: Array = Smithing.numbers().kinds[kind].band_hrc
	for end: float in band:
		if not _words(_page).contains(SP811.number(end, 1)):
			return "The band is wrong for " + kind
	if not await _use(_page._wheel, device, 4.0) or _page._stage != Stage.PULL or _layout() != "" or not _sent.is_empty():
		return "Turning the handwheel did not lead to the lever. " + _layout()
	if not await _use(_page._action, device) or _sent.size() != 1 or _sent[0][0] != &"test_tool" or _sent[0][1] != [row.id]:
		return "One pull should send just the tool's ID."
	_page._process(0.8)
	if _page._stage != Stage.READ or _layout() != "":
		return "The needle did not swing. " + _layout()
	_page._process(2.0)
	await _wait()
	if _page._stage != Stage.DONE or not _words(_page).contains(_sent[0][2]) or not _at_reading(row.tested_tenths):
		return "The words or needle did not settle at the host reading."
	var last := "%s HRC on day %s" % [SP811.number(row.tested_tenths / 10.0, 1), SP811.integer(row.tested_day)]
	if not _words(_page).contains(last) or _layout() != "":
		return "The last result did not fit on the page. " + _layout()
	if not await _use(_page._tabs[1], device) or not _page._check:
		return "The check page could not be reached."
	return _layout()


func _at_reading(tenths: int) -> bool:
	var angle: float = Smithing.numbers().tester.dial_half_radians
	return is_equal_approx(_page._view.needle.rotation.z, lerpf(angle, -angle, tenths / 1000.0))


func test_drift_changes_the_verdict_without_giving_anything_away() -> String:
	return await _run(func() -> String:
		_start()
		var row: Dictionary = _tools()[0]
		row.hard_tenths = 534
		var before := _visible_details()
		GameState.get_sensor(ID).error = 1.2
		_page._refresh()
		if _visible_details() != before:
			return "The work page disclosed drift before the test."
		_raise()
		_page._advance()
		_page._process(3.0)
		var shown := _visible_details()
		if not _at_reading(546) or not shown.contains("54.6 HRC") or not shown.contains(Smithing.TOO_HARD):
			return "The tester corrected its own drift."
		row.hard_tenths = 611
		_page._refresh()
		if shown != _visible_details() or shown.contains("53.4") or shown.contains(Smithing.IN_RANGE_LINE):
			return "The hidden hardness or a second verdict appeared."
		return "")


func test_the_local_mode_changes_the_pace_only() -> String:
	return await _run(func() -> String:
		var last := 0.0
		for mode: int in [Mode.RELAXED, Mode.STANDARD, Mode.SHARP, Mode.OFF]:
			GameState.gem_state = {}
			_start(mode)
			if mode == Mode.OFF:
				if _page._wheel.visible:
					return "The wheel should turn automatically."
				_page._advance()
				_page._process(5.0)
			else:
				_page._hold(_page._wheel)
				_page._process(1.0)
				if _page._lift <= last:
					return "The handwheel ignored the player's speed."
				last = _page._lift
				_page._process(5.0)
				_page._advance()
			_page._process(3.0)
			if _sent.size() != 1 or not _at_reading(520) or _tools()[0].tested_tenths != 520:
				return "Mode %d changed the test." % mode
		return "")


func test_the_real_parts_stay_joined_and_the_tool_meets_the_tip() -> String:
	return await _run(func() -> String:
		for kind: String in Smithing.numbers().kinds:
			GameState.gem_state = {}
			_make(kind)
			_open()
			_page._stones[0].pressed.emit()
			var view := _page._view
			var body: MeshInstance3D = view.tool.find_child("body", true, false)
			if view.tool.scene_file_path != "res://assets/voxels_cute/smith_%s.glb" % kind:
				return "The wrong model is on the table."
			var start := view.table.position
			var pivot := view.wheel.position
			_page._hold(_page._wheel)
			for step: int in 4:
				_page._process(0.8)
				var bounds := body.global_transform * body.get_aabb()
				var lift := view.table.position.y - start.y
				if lift <= 0 or not is_equal_approx(bounds.position.y, view.table.global_position.y) or not view.wheel.position.is_equal_approx(pivot):
					return "The tool, wheel or screw came loose."
				if absf(angle_difference(view.wheel.rotation.y, TAU * lift / 0.14375)) > 0.0001:
					return "The wheel did not follow the thread."
				if (step == 3) != is_equal_approx(bounds.end.y, 8.74):
					return "The tip missed the top of the " + kind
			var hinge := view.lever.position
			_page._advance()
			_page._process(0.2)
			var partial := view.lever.rotation.z
			_page._process(0.6)
			if partial >= 0 or view.lever.rotation.z >= partial or view.lever.position != hinge or _at_reading(0) or _at_reading(520):
				return "The lever left its hinge or the needle skipped its swing."
		return "")


func test_the_block_tag_and_calibration() -> String:
	return await _run(func() -> String:
		GameState.owned_standards.erase(BLOCK)
		GameState.credits = 5000
		GameState.tier1_unlocked = true
		GameState.lab_xp = GameState.xp_for_level(20)
		var problem := GameState.buy_standard(BLOCK, GameState.local_player_id)
		if problem != "":
			return problem
		_start()
		var unit := GameState.get_sensor(ID)
		unit.error = 1.4
		unit.reference_offset = 0.2
		unit.last_cal_day = -1
		_page._turn(true)
		var words := _words(_page)
		if not words.contains("50.0 HRC") or not words.contains("51.2 HRC") or not words.contains("hasn't been calibrated"):
			return "The initial check is wrong. " + words
		GameState.at_oirm[BLOCK] = 17
		_page._process(0.1)
		if not _words(_page).contains("until day 17") or _words(_page).contains("51.2") or not _at_reading(0):
			return "An absent block still gives a reading."
		GameState.at_oirm.erase(BLOCK)
		GameState.set_tag_out(ID, true)
		_page._process(0.1)
		if not _words(_page).contains(TagOut.TAG) or _words(_page).contains("51.2"):
			return "A tagged tester still reads the block."
		_page._turn(false)
		if not _words(_page).contains(TagOut.TAG) or _page._wheel.visible or _page._action.visible:
			return "The test page ignores the tag."
		_page._turn(true)
		var record := GameState.calibrate(ID, GameState.local_player_id)
		_page._process(0.1)
		words = _words(_page)
		var now := SP811.number(50.0 + unit.observed_error, 1)
		if not record.get("traceable", false) or not words.contains("calibrated today") or not words.contains("reads %s HRC" % now) or words.contains(TagOut.TAG):
			return "Calibration did not update the check. " + words
		return "")


func test_a_hold_stops_on_focus_loss_page_turn_or_close() -> String:
	return await _run(func() -> String:
		_start()
		_page._hold(_page._wheel)
		_page._process(1.0)
		var part := _page._lift
		_root.focus_exited.emit()
		_page._process(1.0)
		if part == 0 or part != _page._lift or _page._holding != null:
			return "The wheel kept turning outside the window."
		_page._hold(_page._wheel)
		_page._turn(true)
		if _page._holding != null or _page._view.tool != null:
			return "The wheel or tool stayed on the check page."
		_page._turn(false)
		_page._hold(_page._wheel)
		_page.close()
		if _page._holding != null:
			return "Closing left the wheel turning."
		await _wait()
		if not _sent.is_empty() or _tools()[0].has("tested_day") or RoverController.input_blocked:
			return "Closing early tested the tool or blocked the player."
		return "")


func test_reduced_effects_keep_the_reading() -> String:
	var before := GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(true)
	var result := await _run(func() -> String:
		_start()
		_page._hold(_page._wheel)
		_page._process(1.0)
		if _page._view.table.position.y != _page._view._rest or not is_zero_approx(_page._view.wheel.rotation.y) or _page._lift <= 0:
			return "The wheel should advance without spinning."
		_page._process(3.0)
		var view := _page._view
		if not is_equal_approx(view.table.position.y + _page._motion.tool_height, SmithStand.models.hardness_tester.tip_y) or view.lever.rotation.z != 0:
			return "The screw should jump to contact before the pull."
		_page._advance()
		if not is_equal_approx(view.lever.rotation.z, _page._motion.lever_radians):
			return "The lever should move straight to its stop."
		return "" if _page._stage == Stage.DONE and _at_reading(520) else "The needle should settle immediately.")
	GameSettings.set_reduced_effects(before)
	return result


func test_one_tap_on_a_refused_pull_sends_once() -> String:
	return await _run(func() -> String:
		_start()
		_raise()
		await _wait()
		FarmCommands.guest = true
		FarmCommands.remote = func(_command: StringName, _args: Array) -> String: return Smithing.TEST_NOT_OWNED
		if not await _use(_page._action, "touch") or _sent.size() != 1 or not _words(_page).contains(Smithing.TEST_NOT_OWNED):
			return "A tap on the lever must count once."
		return "")


func test_a_lost_reply_allows_a_retry_and_a_missing_tool_is_released() -> String:
	return await _run(func() -> String:
		_start()
		_raise()
		var calls: Array[Array] = []
		FarmCommands.remote = func(_command: StringName, args: Array) -> Variant:
			calls.append(args)
			await _wait(2)
			return null
		FarmCommands.guest = true
		_page._advance()
		_page._advance()
		await _wait()
		if calls.size() != 1 or _page._busy or not _words(_page).contains(FarmCommands.MAYBE_DONE_TEXT):
			return "A lost answer left the lever stuck or sent twice."
		_page._advance()
		await _wait()
		if calls.size() != 2 or calls[0] != calls[1]:
			return "The same test could not be retried."
		FarmCommands.guest = false
		GameState.scrap_tool(_page._tool, GameState.local_player_id)
		if _page._tool != 0 or _page._view.tool != null or _page._action.visible:
			return "The tester kept a scrapped tool."
		_make()
		_page._stones[0].pressed.emit()
		CoopSession.players.assign([_who, FRIEND])
		GameState.player_places[FRIEND] = [ZonePresence.DOME, 0]
		GameState.give_tool(_page._tool, FRIEND, GameState.local_player_id)
		return "" if _page._tool == 0 and _page._view.tool == null else "The tester kept a gift.")


func test_guest_refusal_and_retry_over_the_network() -> String:
	return await _run(func() -> String:
		var result := _play(func(host: GameStateScript, guest: Node) -> String:
			var copy: GameStateScript = guest.commands.state
			var who := copy.local_player_id
			host.owned_standards[Smithing.STANDARD_ID] = 1
			host.crystal_ore = 10
			host.stone = 10
			host.player_places[who] = [ZonePresence.DOME, 0]
			host.get_sensor(Smithing.ID).error = 0
			host.get_sensor(ID).error = 2.0
			host.forge_tool("hoe", 795, 332, 75, who)
			GameState.local_player_id = who
			GameState.player_places[who] = [ZonePresence.DOME, 0]
			# The network rig has a separate guest farm. Mirror its received rack into the screen's autoload.
			guest.state_received.connect(func(_data: Dictionary) -> void:
				GameState.gem_state = copy.gem_state.duplicate(true)
				GameState.gem_pouch_changed.emit())
			_host_sync.send_farm(who)
			if not _both(func() -> bool: return not Smithing.rows(GameState, who).is_empty()):
				return "The guest got no tool."
			_open()
			_page._stones[0].pressed.emit()
			_raise()
			FarmCommands.remote = guest.commands.remote
			FarmCommands.guest = true
			_page._advance()
			if not _page._busy or not _words(_page).contains(GemScreen.WAITING):
				return "The guest did not wait for the host."
			if not _both(func() -> bool: return not _page._busy) or not _words(_page).contains(Smithing.TEST_NOT_OWNED) or _page._stage != Stage.PULL:
				return "The refusal lost the work. " + _words(_page)
			host.owned_standards[BLOCK] = 1
			FarmCommands.guest = true
			_page._advance()
			if not _both(func() -> bool: return not _page._busy):
				return "The guest got no reply to the retry."
			_page._process(3.0)
			var row: Dictionary = Smithing.rows(host, who)[0]
			var expected := "The tester reads 54.0 HRC. A hoe works best between 50.5 and 53.5 HRC. This one reads too hard."
			if row.get("tested_tenths") != 540 or row.get("tested_day") != GameClock.get_day_index() or Smithing.rows(copy, who) != [row]:
				return "The new reading did not reach both farms."
			if not _at_reading(540) or not _words(_page).contains(expected):
				return "The guest missed the host's verdict. " + _words(_page)
			return "")
		GameState.local_player_id = _who
		return result)


func test_the_last_tool_on_a_full_rack_and_the_returned_row() -> String:
	return await _run(func() -> String:
		for i: int in int(Smithing.numbers().max_tools):
			_make()
		_open()
		await _wait()
		var scroll := _page._list.get_parent() as ScrollContainer
		for button: Button in _page._stones:
			if not await _reach(_root, button, "controller"):
				return "The controller could not reach the next tool."
			await _wait(2)
			if not scroll.get_global_rect().grow(2).encloses(button.get_global_rect()):
				return "The focused tool scrolled out of sight."
		var row: Dictionary = _tools().back()
		if not await _use(_page._stones.back(), "controller") or _page._tool != row.id:
			return "The tester picked the wrong hoe."
		_raise()
		# An answer with no digits must still put the needle at the new reading.
		var answer := Smithing.READS + "within the best range for this tool."
		FarmCommands.guest = true
		FarmCommands.remote = func(_command: StringName, _args: Array) -> String:
			row.tested_tenths = 518
			row.tested_day = GameClock.get_day_index()
			GameState.gem_pouch_changed.emit()
			return answer
		_page._advance()
		_page._process(3.0)
		if not _at_reading(518) or not _words(_page).contains(answer):
			return "The needle needs the row and the message needs the answer."
		return "")


func test_second_press_leaves_the_reading_alone() -> String:
	return await _run(func() -> String:
		for device: String in ["keyboard", "controller"]:
			_start()
			_raise()
			await _wait()
			_send(_root, KEY_ENTER, JOY_BUTTON_A, device)
			if not _page._stones.back().has_focus():
				return "The pull should leave the chosen tool in focus."
			_page._process(3.0)
			_send(_root, KEY_ENTER, JOY_BUTTON_A, device)
			if _page._stage != Stage.DONE or not _at_reading(520) or _sent.size() != 1:
				return "The second press lost the reading."
			GameState.gem_state = {}
		return "")


func test_check_opens_with_a_tagged_tester() -> String:
	return await _run(func() -> String:
		GameState.set_tag_out(ID, true)
		_open()
		_page._turn(true)
		if not _page._card.text.contains(TagOut.TAG) or _words(_page).contains("HRC") or not _at_reading(0):
			return "A tagged tester should show its tag instead of a comparison."
		return "")
