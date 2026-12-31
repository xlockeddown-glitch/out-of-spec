extends "res://tests/gem_screen_rig.gd"

const State := preload("res://tests/test_planboard_kestrel_ui.gd")
const Stage := SmithForgeUI.Stage
const Mode := MinigameSettings.Mode
const FRIEND := "player_2"

var _root: Window = (Engine.get_main_loop() as SceneTree).root
var _who := GameState.local_player_id
var _page: SmithForgeUI
var _sent: Array[Array] = []


func _run(body: Callable) -> String:
	var kept := [_root.size, _root.content_scale_size, Input.emulate_mouse_from_touch, MinigameSettings.mode(),
		CoopSession.players.duplicate(), FarmCommands.remote, RoverController.input_blocked, GameState._gem_seen]
	var problem: String = await State.new()._with_state(func() -> String:
		_root.size = Vector2i(844, 390)
		_root.content_scale_size = GameSettings.units_for(_root.size)
		GameState.player_places[_who] = [ZonePresence.DOME, 0]
		GameState.owned_standards[Smithing.STANDARD_ID] = 1
		GameState.get_sensor(Smithing.ID).error = 0
		GameState.get_sensor(Smithing.ID).reference_offset = 0
		GameState.stone = 100
		GameState.crystal_ore = 100
		GameState.gem_state = {}
		GameState.player_skill_xp[_who] = {"smithing": GameState.xp_for_level(20)}
		Input.emulate_mouse_from_touch = true
		FarmCommands.answered.connect(_record)
		var result: String = await body.call()
		_shut()
		FarmCommands.answered.disconnect(_record)
		return result)
	_root.size = kept[0]
	_root.content_scale_size = kept[1]
	Input.emulate_mouse_from_touch = kept[2]
	MinigameSettings.set_mode(kept[3])
	CoopSession.players.assign(kept[4])
	FarmCommands.remote = kept[5]
	RoverController.input_blocked = kept[6]
	GameState._gem_seen = kept[7]
	return problem


func _record(action: StringName, args: Array, answer: Variant) -> void:
	_sent.append([action, args, answer])


func _shut() -> void:
	if is_instance_valid(_page):
		_page.free()


func _open(mode: int = Mode.STANDARD) -> void:
	_shut()
	_sent.clear()
	MinigameSettings.set_mode(mode)
	SmithForgeUI.open_for(_root.get_child(0))
	_page = _root.get_tree().get_first_node_in_group(SmithForgeUI.GROUP)
	_page.set_process(false)


func _tools() -> Array:
	return Smithing.rows(GameState, _who)


func _reading() -> int:
	return _page._reading.text.to_int()


func _input_at(button: Button, device: String, down: bool) -> void:
	var center := button.get_global_transform_with_canvas() * (button.size / 2.0)
	var event: InputEvent
	match device:
		"mouse":
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = center
		"touch":
			event = InputEventScreenTouch.new()
			event.position = _root.get_stretch_transform() * center
		"keyboard":
			event = InputEventKey.new()
			event.keycode = KEY_ENTER
		"controller":
			event = InputEventJoypadButton.new()
			event.button_index = JOY_BUTTON_A
	event.pressed = down
	if device == "touch":
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	else:
		_root.push_input(event, true)


func _use(button: Button, device: String, seconds: float = 0.0) -> bool:
	if not button.is_visible_in_tree() or button.disabled:
		return false
	if device in ["keyboard", "controller"] and not await _reach(_root, button, device):
		return false
	_input_at(button, device, true)
	if seconds > 0.0:
		_page._process(seconds)
	_input_at(button, device, false)
	await _wait(3)
	return _page._holding == null


func _layout() -> String:
	var focus := _root.gui_get_focus_owner()
	if not _page._stops().has(focus):
		return "Focus left the controls."
	var sheet := Rect2(_page._panel.position, _page._panel.size * _page._panel.scale)
	if not _root.get_visible_rect().encloses(sheet) or _page._panel.size != GemScreen.SHEET:
		return "The sheet grew to %s." % _page._panel.size
	for button: Control in _page._stops():
		var box := button.get_global_transform() * Rect2(Vector2.ZERO, button.size)
		if not _page._stones.has(button) or button == focus:
			if not sheet.grow(1.0).encloses(box):
				return "A control leaves the page."
		if roundi(box.size.y * _root.get_stretch_transform().get_scale().y) < 48:
			return "A button is too small."
	return ""


func test_make_every_kind_by_hand_at_both_sizes() -> String:
	return await _run(func() -> String:
		for dim: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
			_root.size = dim
			_root.content_scale_size = GameSettings.units_for(dim)
			for i: int in 4:
				var device: String = ["keyboard", "controller", "mouse", "touch"][i]
				GameState.gem_state = {}
				_open()
				await _wait()
				var problem := await _make(device, i)
				if problem != "":
					return "%s at %s: %s" % [device, dim, problem]
		return "")


func _make(device: String, i: int) -> String:
	var kind: String = Smithing.numbers().kinds.keys()[i]
	if not await _use(_page._stones[i], device) or _page._kind != kind:
		return "The tool could not be selected."
	var problem := _layout()
	if problem != "":
		return problem
	if not await _use(_page._bellows, device, 5.1) or _reading() < 800:
		return "The bellows did not heat and release."
	if not await _use(_page._action, device) or _page._stage != Stage.HAMMER:
		return "The hammer did not appear."
	problem = _layout()
	if problem != "":
		return problem
	for hit: int in 3:
		_page._process(0.55)
		if not await _use(_page._action, device):
			return "The hammer can't be used."
	if _page._stage != Stage.QUENCH or _page._shape() != 100:
		return "Three center strikes did not shape it."
	problem = _layout()
	if problem != "":
		return problem
	var harden := _reading()
	if not await _use(_page._action, device) or _page._stage != Stage.TEMPER:
		return "The steel was not quenched."
	var target: int = [332, 416, 276, 416][i]
	if not _words(_page).contains("%d °C" % target) or not _words(_page).contains("HRC"):
		return "The guide is wrong for " + kind
	if not await _use(_page._bellows, device, 4.1) or not _sent.is_empty():
		return "Tempering failed or spent materials early."
	problem = _layout()
	if problem != "":
		return problem
	var temper := _reading()
	if not await _use(_page._action, device) or _sent.size() != 1 or _sent[0][0] != &"forge_tool" or _sent[0][1] != [kind, harden, temper, 100]:
		return "The readings changed before the host got them: %s." % [_sent]
	if _tools().size() != 1 or _tools()[0].kind != kind or not _words(_page).contains(_sent[0][2]):
		return "The host did not finish the tool: " + _words(_page)
	return ""


func test_tab_focus_cooling_and_free_close() -> String:
	return await _run(func() -> String:
		_open()
		await _wait()
		var stops := _page._stops()
		for reverse: bool in [false, true]:
			for i: int in stops.size():
				var key := InputEventKey.new()
				key.keycode = KEY_TAB
				key.shift_pressed = reverse
				key.pressed = true
				_root.push_input(key)
				await _wait(2)
				var index := posmod((-1 if reverse else 1) * (i + 1), stops.size())
				if _root.gui_get_focus_owner() != stops[index] or _layout() != "":
					return "Tab lost focus at %d: %s, %s." % [index, _root.gui_get_focus_owner(), _layout()]
		_page._bellows.grab_focus()
		_input_at(_page._bellows, "keyboard", true)
		_page._process(1.0)
		var hot := _reading()
		_root.focus_exited.emit()
		_page._process(0.5)
		if _page._holding != null or _reading() >= hot or hot - _reading() > 10:
			return "Losing focus did not let the steel cool slowly."
		_page._advance()
		for i: int in 3:
			_page._advance()
		_page._advance()
		_page._hold(_page._bellows)
		_page.close()
		if _page._holding != null or not _words(_page).contains("costs nothing"):
			return "The hold or closing advice is wrong."
		await _wait()
		if not _sent.is_empty() or GameState.stone != 100 or GameState.crystal_ore != 100 or not _tools().is_empty() or RoverController.input_blocked:
			return "Closing early cost something or kept the player stuck."
		return "")


func test_modes_change_both_heat_and_strikes() -> String:
	return await _run(func() -> String:
		var speed := 0
		var mark := 0.0
		var width := 1.0
		for mode: int in [Mode.RELAXED, Mode.STANDARD, Mode.SHARP]:
			_open(mode)
			_page._hold(_page._bellows)
			_page._process(1.0)
			_page._advance()
			_page._process(0.3)
			if _reading() <= speed or _page._travel <= mark or _page._sweet() >= width:
				return "The pace or band ignored mode %d." % mode
			speed = _reading()
			mark = _page._travel
			width = _page._sweet()
			_page._advance()
			if _page._score >= 1.0 or _reading() >= speed:
				return "A strike missed the middle but got full credit or did not cool the steel."
		_open(Mode.OFF)
		for i: int in 4:
			_page._advance()
		if _page._bellows.visible or _sent.size() != 1 or _sent[0][1] != ["hoe", 795, 332, 75] or _tools().is_empty():
			return "The automatic result is wrong."
		return "")


func test_the_bellows_move_as_one_piece() -> String:
	return await _run(func() -> String:
		_open()
		var view := _page._view
		var book: Dictionary = SmithForgeStand.layout.bellows
		var h: float = book.open_half_angle
		_page._hold(_page._bellows)
		for i: int in 5:
			_page._process(0.05)
			var a := view.board.rotation.z
			var b := h - a / 2
			var scale := Vector3(cos(b) / cos(h), sin(b) / sin(h), 1)
			if a <= 0.0 or not view.folds.scale.is_equal_approx(scale) or not is_equal_approx(view.folds.rotation.z, float(book.open_mid_angle) + a / 2):
				return "The leather came off the board."
		return "")


func test_reduced_effects_keep_the_heat_without_the_motion() -> String:
	var before := GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(true)
	var problem := await _run(func() -> String:
		_open()
		var view := _page._view
		var cold := view._steel.albedo_color
		_page._hold(_page._bellows)
		_page._process(5.1)
		if _reading() < 800 or view._steel.albedo_color == cold or not is_zero_approx(view.board.rotation.z):
			return "Reduced effects should keep the heat and color, with the bellows still."
		_page._advance()
		for i: int in 4:
			_page._advance()
			if view._burst > 0:
				return "Reduced effects left sparks or steam."
		return "")
	GameSettings.set_reduced_effects(before)
	return problem


func test_missing_materials_and_levels_have_reasons() -> String:
	return await _run(func() -> String:
		GameState.player_skill_xp[_who] = {}
		GameState.stone = 1
		_open()
		if not _words(_page).contains("The farm has 1 stone.") or not _words(_page).contains("Reach Smithing level 15.") or _page._action.visible:
			return "The list did not explain what was missing."
		_page._stones.front().pressed.emit()
		if not _page._stones.front().has_focus():
			return "A locked recipe took the focus away from the list."
		return "")


func _automatic() -> void:
	for i: int in 4:
		_page._advance()


func test_drift_check_and_the_rack_keep_the_result_private() -> String:
	return await _run(func() -> String:
		_open(Mode.OFF)
		var unit := GameState.get_sensor(Smithing.ID)
		unit.last_cal_day = GameClock.get_day_index()
		var before := _words(_page)
		unit.error = 24
		_page._update()
		if _words(_page) != before:
			return "The work page gave away the drift."
		_page._turn(true)
		var words := _words(_page)
		if not words.contains("419.5 °C") or not words.contains("443.5 °C") or not words.contains("calibrated today"):
			return "The comparison is wrong: " + words
		GameState.at_oirm[Smithing.STANDARD_ID] = 17
		_page._process(0.1)
		if not _words(_page).contains("until day 17") or _words(_page).contains("443.5"):
			return "The absent set still works."
		GameState.at_oirm.erase(Smithing.STANDARD_ID)
		_page._turn(false)
		_automatic()
		if _sent.size() != 1 or _sent[0][1] != ["hoe", 795, 332, 75] or _tools().size() != 1 or _tools()[0].hard_tenths == 520:
			return "The forge compensated for drift."
		var shown := _visible_details()
		_tools()[0].hard_tenths = 612
		_page._refresh()
		if _visible_details() != shown or shown.contains("61.2") or shown.contains("612"):
			return "The rack leaked a hidden measurement."
		return "")


func _visible_details() -> String:
	var words := _words(_page)
	for control: Control in _page.find_children("*", "Control", true, false):
		words += control.tooltip_text + str(control.get_meta(&"station_key", ""))
		if not str(control.name).begins_with("@"):
			words += str(control.name)
	return words


func test_rework_give_and_confirm_scrap() -> String:
	return await _run(func() -> String:
		_open(Mode.OFF)
		_automatic()
		var row: Dictionary = _tools()[0]
		if not _words(_page).contains(row.maker_name) or not _words(_page).contains("shape is 75"):
			return "The rack lost the maker or shape."
		_page._stones.back().pressed.emit()
		_page._action.pressed.emit()
		_automatic()
		if _sent.size() != 2 or _sent.back()[0] != &"reforge_tool" or _sent.back()[1] != [row.id, 795, 332, 75] or _tools().size() != 1:
			return "Reworking did not keep the tool."
		CoopSession.players.assign([_who, FRIEND])
		GameState.player_places[FRIEND] = ["farm", 0]
		_page._stones.back().pressed.emit()
		if _page._give.visible:
			return "A player outside the dome was offered a tool."
		GameState.player_places[FRIEND] = [ZonePresence.DOME, 0]
		_page._process(0.1)
		if not _page._give.visible:
			return "The other player did not appear."
		_page._give.pressed.emit()
		_page._stones[0].pressed.emit()
		if not _tools().is_empty() or Smithing.rows(GameState, FRIEND).size() != 1:
			return "The gift did not arrive."
		_automatic()
		_page._stones.back().pressed.emit()
		_page._scrap.pressed.emit()
		if _tools().is_empty() or not _page._keep.has_focus() or not _words(_page).contains("scrap?"):
			return "Scrapping did not ask again."
		_page._keep.pressed.emit()
		if _tools().is_empty():
			return "Keeping a tool scrapped it."
		_page._scrap.pressed.emit()
		_page._action.pressed.emit()
		return "" if _tools().is_empty() and _sent.back()[0] == &"scrap_tool" else "The confirmed scrap did not work.")


func test_guest_refusal_and_retry_over_the_network() -> String:
	return await _run(func() -> String:
		var result := _play(func(host: GameStateScript, guest: Node) -> String:
			var who: String = guest.commands.state.local_player_id
			host.owned_standards[Smithing.STANDARD_ID] = 1
			host.crystal_ore = 10
			host.stone = 1
			host.player_places[who] = [ZonePresence.DOME, 0]
			GameState.local_player_id = who
			GameState.player_places[who] = [ZonePresence.DOME, 0]
			_open(Mode.OFF)
			FarmCommands.remote = guest.commands.remote
			FarmCommands.guest = true
			_automatic()
			if not _page._busy or not _words(_page).contains(GemScreen.WAITING):
				return "The guest did not wait."
			if not _both(func() -> bool: return not _page._busy) or not _words(_page).contains("You need 2 stone") or _page._stage != Stage.TEMPER:
				return "The refusal lost the work: " + _words(_page)
			host.stone = 10
			FarmCommands.guest = true
			_page._advance()
			if not _both(func() -> bool: return not _page._busy) or not _words(_page).contains(Smithing.FINISHED):
				return "The retry failed: " + _words(_page)
			var rows := Smithing.rows(host, who)
			if rows.size() != 1 or rows[0].maker != who or rows[0].shape != 75 or host.stone != 8:
				return "The host made the wrong tool."
			return "")
		GameState.local_player_id = _who
		return result)


func test_lost_answer_keeps_both_readings_and_the_strikes() -> String:
	return await _run(func() -> String:
		_open()
		var attempts: Array[Array] = []
		FarmCommands.guest = true
		FarmCommands.remote = func(_command: StringName, args: Array) -> Variant:
			attempts.append(args)
			await _wait(2)
			return null
		_page._hold(_page._bellows)
		_page._process(5.2)
		_page._advance()
		for i: int in 3:
			_page._process(0.35)
			_page._advance()
		_page._advance()
		_page._hold(_page._bellows)
		_page._process(4.5)
		_page._advance()
		_page._advance()
		await _wait()
		_page._process(2.0)
		if _page._busy or attempts.size() != 1 or not _words(_page).contains(FarmCommands.MAYBE_DONE_TEXT):
			return "A lost answer left the player waiting or submitted twice."
		_page._advance()
		await _wait()
		return "" if attempts.size() == 2 and attempts[0] == attempts[1] else "The readings or strikes changed on retry.")


func test_a_held_press_counts_once_and_when_it_goes_down() -> String:
	return await _run(func() -> String:
		for device: String in ["mouse", "touch", "keyboard", "controller"]:
			GameState.gem_state = {}
			_open()
			await _wait()
			_page._degrees = 850.0
			if not await _use(_page._action, device, 0.4) or _page._stage != Stage.HAMMER or _page._swings != 0:
				return "%s: one press on the start took more than one step." % device
			for strike: int in int(_page._work.strikes):
				_page._degrees = 900.0
				_page._travel = 0.5
				if not await _use(_page._action, device, 0.4) or _page._swings != strike + 1 or not is_equal_approx(_page._score, strike + 1.0):
					return "%s: a strike was not judged at the press. Strikes %d, score %.2f." % [device, _page._swings, _page._score]
			if _page._stage != Stage.QUENCH:
				return "%s: the last strike did not lead to the quench alone." % device
			_page._degrees = 850.0
			if not await _use(_page._action, device, 0.4) or _page._stage != Stage.TEMPER or _page._harden_at != 850:
				return "%s: the quench read %d °C and not 850 °C." % [device, _page._harden_at]
			_page._degrees = 230.0
			if not await _use(_page._action, device, 0.4) or _sent.size() != 1 or _sent[0][1][2] != 230:
				return "%s: taking the tool out was not read once at the press: %s" % [device, _sent]
			if _page._stage != Stage.HEAT or _page._rack or _tools().size() != 1:
				return "%s: the press that finished the tool also started the next step." % device
		return "")


func test_a_second_press_on_the_choice_keeps_the_work() -> String:
	return await _run(func() -> String:
		_open(Mode.OFF)
		_automatic()
		for id: int in [0, _tools()[0].id]:
			_open()
			await _wait()
			var at := 0 if id == 0 else _page._stones.size() - 1
			_page._stones[at].pressed.emit()
			if id != 0:
				_page._advance()
			_page._degrees = 850.0
			_page._advance()
			_page._travel = 0.5
			_page._advance()
			await _wait(3)
			for device: String in ["mouse", "touch"]:
				(_page._stones[at].get_parent().get_parent() as ScrollContainer).ensure_control_visible(_page._stones[at])
				await _wait(3)
				if not await _use(_page._stones[at], device):
					return "The choice could not be pressed."
				if _page._stage != Stage.HAMMER or _page._swings != 1 or _page._score != 1.0 or _page._tool != id or _page._rack:
					return "%s: a second press on the choice threw the work away." % device
				if not _page._stones[at].button_pressed:
					return "%s: the choice no longer looks chosen." % device
			var bad := _layout()
			if bad != "":
				return bad
			if not await _use(_page._restart, "touch") or _page._swings != 0 or _page._stage != Stage.HEAT or _page._tool != id:
				return "Start over did not start the work over."
			if _page._restart.visible:
				return "There is nothing to start over yet."
		return "")


func test_a_lost_answer_lets_go_of_a_tool_that_is_gone() -> String:
	return await _run(func() -> String:
		CoopSession.players.assign([_who, FRIEND])
		GameState.player_places[FRIEND] = [ZonePresence.DOME, 0]
		for late: bool in [false, true]:
			for command: StringName in [&"give_tool", &"scrap_tool"]:
				FarmCommands.guest = false
				_open(Mode.OFF)
				_automatic()
				var id: int = _tools()[0].id
				_page._stones.back().pressed.emit()
				var work := func() -> void:
					var answer := GameState.give_tool(id, FRIEND) if command == &"give_tool" else GameState.scrap_tool(id)
					assert(Smithing.worked(answer))
				FarmCommands.remote = func(_command: StringName, _args: Array) -> Variant:
					await _wait(2)
					if not late:
						work.call()
					return null
				FarmCommands.guest = true
				if command == &"give_tool":
					_page._give.pressed.emit()
					_page._stones[0].pressed.emit()
				else:
					_page._scrap.pressed.emit()
					_page._action.pressed.emit()
				await _wait()
				if late:
					if _page._tool != id:
						return "%s: a tool that is still there was let go." % command
					work.call()
					await _wait()
				if not _tools().is_empty():
					return "%s: the tool should be gone." % command
				if _page._busy or _page._tool != 0 or _page._rack or _page._confirm or _page._giving:
					return "%s: the page still holds a tool that is gone (late: %s)." % [command, late]
				if not _words(_page).contains(FarmCommands.MAYBE_DONE_TEXT) or not _page._stops().has(_root.gui_get_focus_owner()):
					return "%s: the message or the focus was lost (late: %s)." % [command, late]
				FarmCommands.guest = false
		return "")


func test_a_second_finger_strikes_while_the_first_holds_the_bellows() -> String:
	return await _run(func() -> String:
		_open()
		await _wait()
		_page._degrees = 850.0
		_page._advance()
		await _wait(3)
		_input_at(_page._bellows, "touch", true)
		for strike: int in 2:
			_page._travel = 0.5
			for down: bool in [true, false]:
				var event := InputEventScreenTouch.new()
				event.index = 1
				event.pressed = down
				event.position = _root.get_stretch_transform() * _page._action.get_global_transform_with_canvas() * (_page._action.size / 2.0)
				Input.parse_input_event(event)
				Input.flush_buffered_events()
				_page._process(0.1)
			await _wait(3)
			if _page._swings != strike + 1:
				return "The second finger's strike %d counted %d times in all." % [strike + 1, _page._swings]
		_input_at(_page._bellows, "touch", false)
		await _wait(3)
		return "" if _page._holding == null else "The bellows did not let go.")
