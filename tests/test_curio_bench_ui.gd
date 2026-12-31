extends RefCounted
## Slice 429. Go through the same buttons and host requests as a visitor to Ta-Dah.

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const SEED := 429429
const FRIEND := "player_2"

signal host_replied(result: Dictionary)

var _tree: SceneTree
var _holder: Button
var _screen: CurioBenchUI
var _problems: Array[String] = []


func _run(body: Callable) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	_holder = Button.new()
	_tree.root.add_child(_holder)
	_holder.grab_focus()
	var moon: Dictionary = CoopWalkers.on_moon.duplicate(true)
	var at: Vector3 = HullabalooTown.spot(HullabalooHub.READ_AT.Bench)
	for who: String in [GameState.HOST_PLAYER_ID, FRIEND]:
		CoopWalkers.on_moon[who] = {"moon": Shuttle.HULLABALOO, "pose": [at.x, at.y, at.z, 0.0, 0.0]}
	var block := RoverController.input_blocked
	var remote := FarmCommands.remote
	var waits := GameClock.morning_waits
	var reduced := GameSettings.reduced_effects()
	_problems.clear()
	var result: String = await StateHelper.new()._with_state(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 9.0)
		GameClock.morning_waits = false
		GameState.world_seed = SEED
		GameState.curios = {}
		GameState.boasts = {}
		GameState.player_places[GameState.local_player_id] = [Shuttle.HULLABALOO, 0]
		GameState.player_places[FRIEND] = [Shuttle.HULLABALOO, 0]
		GameState.shuttle_trips[GameState.local_player_id] = {"moon": Shuttle.HULLABALOO, "ends_at": GameClock.elapsed_days + 0.5}
		var wallet := GameState.credits
		await body.call()
		if is_instance_valid(_screen):
			_screen.free()
		if GameState.credits != wallet:
			_problems.append("The bench changed the wallet.")
		return "\n".join(_problems))
	_holder.free()
	CoopWalkers.on_moon = moon
	RoverController.input_blocked = block
	FarmCommands.remote = remote
	GameClock.morning_waits = waits
	if reduced != GameSettings.reduced_effects():
		GameSettings.set_reduced_effects(reduced)
	return result


func _open() -> void:
	if is_instance_valid(_screen):
		_screen.free()
	if not CurioBenchUI.open_for(_holder):
		_problems.append("The bench did not open.")
	_screen = _tree.get_first_node_in_group(CurioBenchUI.GROUP) as CurioBenchUI


func _button(key: String) -> Button:
	for button: Button in _screen.find_children("*", "Button", true, false):
		if button.get_meta(&"station_key", "") == key and button.is_visible_in_tree():
			return button
	return null


func _press(key: String) -> void:
	var button := _button(key)
	if button == null or button.disabled:
		_problems.append("Missing or disabled button " + key)
		return
	button.grab_focus()
	button.pressed.emit()


func _text() -> String:
	var all := PackedStringArray()
	for node: Control in _screen.find_children("*", "Control", true, false):
		if node.is_visible_in_tree() and (node is Label or node is Button):
			all.append(node.get(&"text"))
	return "\n".join(all)


func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	_screen.get_viewport().push_input(key)


func _tab(shift: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_TAB
	event.physical_keycode = KEY_TAB
	event.shift_pressed = shift
	event.pressed = true
	_screen.get_viewport().push_input(event)


func _pad(code: JoyButton) -> void:
	var pad := InputEventJoypadButton.new()
	pad.button_index = code
	pad.pressed = true
	_tree.root.push_input(pad)


func _frames() -> void:
	for i: int in 3:
		await _tree.process_frame


func test_modal_empty_and_trip_end() -> String:
	return await _run(func() -> String:
		RoverController.input_blocked = false
		_open()
		CurioBenchUI.open_for(_holder)
		if not RoverController.input_blocked or not QuestsUI.other_panel_open(_tree) or _tree.get_nodes_in_group(CurioBenchUI.GROUP).size() != 1:
			_problems.append("Expected one modal blocking the walker.")
		if not _text().contains(CurioBenchUI.line("empty")) or not _button("close").has_focus():
			_problems.append("No finds should leave a friendly direction and Close.")
		_key(KEY_ESCAPE)
		await _frames()
		if is_instance_valid(_screen) or RoverController.input_blocked or not _holder.has_focus():
			_problems.append("Escape should return focus and movement.")
		_open()
		_pad(JOY_BUTTON_B)
		await _frames()
		if is_instance_valid(_screen):
			_problems.append("B should close the bench.")
		_open()
		GameState.shuttle_trips.erase(GameState.local_player_id)
		await _frames()
		if is_instance_valid(_screen):
			_problems.append("The trip ended but the bench stayed open.")
		_open()
		GameState.player_places.erase(GameState.local_player_id)
		await _frames()
		if is_instance_valid(_screen) or CurioBenchUI.open_for(_holder):
			_problems.append("The bench should stay on Hullabaloo.")
		return "")


func _solve(piece: Dictionary) -> Dictionary:
	return CurioCase.solve(piece.kind, piece.readings, piece.claim)


func _places(kind: String) -> int:
	return int(CurioCase.kind(kind).decimals) + int(kind == CurioCase.SCALE)


func _type(value: float, kind: String) -> void:
	for ch: String in SP811.number(value, _places(kind)):
		match ch:
			SP811.MINUS:
				_key(KEY_MINUS)
			".":
				_key(KEY_PERIOD)
			_:
				_key(KEY_0 + int(ch))


func _pieces(longest: bool = false) -> Array[Dictionary]:
	# One real box per kind and rarity, including negative readings and both stamps.
	var found: Dictionary = {}
	var lengths := {}
	for day: int in 1000:
		for index: int in CurioCase.finds_per_day():
			var piece := CurioCase.find(SEED, day, index)
			var key: String = piece.kind + piece.rarity
			var length := _length(piece) if longest else 0
			if length > int(lengths.get(key, -1)):
				lengths[key] = length
				found[key] = piece
		if not longest and found.size() == CurioCase.KINDS.size() * CurioCase.rarities().size():
			break
	var pieces: Array[Dictionary] = []
	pieces.assign(found.values())
	return pieces


func _length(piece: Dictionary) -> int:
	var shown := CurioCase.shown(SEED, piece.curio)
	return str(shown.text).length() + str(CurioCase.judge(piece, 0.0).hint).length() + CurioCase.verdict_text(SEED, piece.curio).length()


func test_wheel_range_and_precision_over_thousands_of_finds() -> String:
	var seen := {}
	for day: int in 2000:
		for index: int in CurioCase.finds_per_day():
			var piece := CurioCase.find(SEED, day, index)
			var answer: float = _solve(piece).answer
			var n := _places(piece.kind)
			var rounded := snappedf(answer, pow(10, -n))
			if absf(rounded) >= pow(10, CurioWheels.WHOLE[piece.kind]) or not CurioCase.judge(piece, rounded).right:
				return "The wheels cannot enter %s for %s." % [answer, piece]
			var sign_key: String = piece.kind + str(rounded < 0)
			if not seen.has(sign_key):
				var wheels := CurioWheels.new(CurioCase.shown(SEED, piece.curio))
				var signed_kind: bool = piece.kind in [CurioCase.CLOCK, CurioCase.SCALE]
				var count: int = CurioWheels.WHOLE[piece.kind] + n + int(signed_kind)
				var fits := wheels.keys.size() == count and (wheels.keys[0].text == "+") == signed_kind
				wheels.free()
				if not fits or (rounded < 0 and not signed_kind):
					return "Wrong digit count or sign for %s." % piece
				seen[sign_key] = true
	return "" if seen.size() == 6 else "Expected four kinds including two that take either sign."


func test_each_kind_refusal_hint_common_mistake_and_stamp() -> String:
	return await _run(_prove_each)


func _prove_each() -> void:
	var done := {}
	for piece: Dictionary in _pieces():
		if done.has(piece.kind):
			continue
		var solved := _solve(piece)
		var mistake: float = solved.mistakes.values()[0]
		var judged := CurioCase.judge(piece, snappedf(mistake, pow(10, -_places(piece.kind))))
		if judged.right or judged.mistake == "" or absf(mistake) >= pow(10, CurioWheels.WHOLE[piece.kind]):
			continue
		done[piece.kind] = true
		var shown := CurioCase.shown(SEED, piece.curio)
		GameState.curios = CurioCase.with_carried(GameState.curios, piece.curio, GameState.local_player_id)
		_open()
		_press(piece.curio)
		var before := _text()
		var answer := SP811.number(solved.answer, _places(piece.kind))
		if before.contains(answer) or before.contains(shown.text) or before.contains(CurioCase.verdict(SEED, piece.curio).stamp) or _button("prove") != null:
			_problems.append("The box gave away the test for " + str(piece.kind))
		var time := GameClock.elapsed_days
		for test_id: String in CurioCase.test_ids():
			if test_id != shown.test:
				var refused := GameState.test_curio(piece.curio, test_id, 0.0)
				_press(test_id)
				if not _text().contains(refused.reason) or GameClock.elapsed_days != time or _button("prove") != null:
					_problems.append("The wrong test should be refused for free.")
				break
		_press(shown.test)
		if not _text().contains(shown.text) or not _text().contains(CurioBenchUI.line("cost") % "1") or _screen.find_children("*", "CurioReadings", true, false).is_empty():
			_problems.append("Missing picture, question or cost for " + str(piece.kind))
		_type(0.0, piece.kind)
		_press("prove")
		if not _text().contains(CurioCase.line("wrong")) or not _text().contains(CurioCase.judge(piece, 0.0).hint):
			_problems.append("No general hint for " + str(piece.kind))
		_type(mistake, piece.kind)
		var entered := _screen._wheels.answer()
		_press("prove")
		if not _text().contains(judged.hint) or _screen._wheels.answer() != entered:
			_problems.append("The hint or number went missing for " + str(piece.kind))
		if not is_equal_approx(GameClock.elapsed_days - time, 2 * CurioCase.wrong_minutes() / 1440):
			_problems.append("Two wrong answers should each take one hour.")
		_type(solved.answer, piece.kind)
		_press("prove")
		if not _text().contains(CurioCase.verdict_text(SEED, piece.curio)) or not _text().contains(CurioCase.line("boast")):
			_problems.append("Missing verdict or Boast for %s, saw %s" % [piece.kind, _text()])
		_press("next")
		if not _text().contains(CurioBenchUI.line("empty")):
			_problems.append("The proved gadget stayed on the bench.")
	if done.size() != CurioCase.KINDS.size():
		_problems.append("Missing an example with a distinct common mistake.")


func _mouse(wheel: Button, which: MouseButton, upper: bool = true) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = which
	click.position = wheel.global_position + wheel.size * Vector2(0.5, 0.25 if upper else 0.75)
	click.global_position = click.position
	click.pressed = true
	_tree.root.push_input(click, true)
	click.pressed = false
	_tree.root.push_input(click, true)


func _stick(value: float) -> void:
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_Y
	motion.axis_value = value
	_tree.root.push_input(motion)


func _piece(kind: String) -> Dictionary:
	for piece: Dictionary in _pieces():
		if piece.kind == kind:
			return piece
	return {}


func test_mouse_keyboard_and_pad() -> String:
	return await _run(func() -> String:
		var piece := _piece(CurioCase.CLOCK)
		GameState.curios = CurioCase.with_carried({}, piece.curio, GameState.local_player_id)
		_open()
		_pad(JOY_BUTTON_A)
		for test_id: String in CurioCase.test_ids():
			if test_id == CurioCase.shown(SEED, piece.curio).test:
				break
			_pad(JOY_BUTTON_DPAD_DOWN)
		_pad(JOY_BUTTON_A)
		await _frames()
		var wheels := _screen._wheels
		_key(KEY_MINUS)
		_key(KEY_7)
		_key(KEY_PERIOD)
		_key(KEY_2)
		if not is_equal_approx(wheels.answer(), -7.2):
			_problems.append("A typed minus, short whole part and point must work.")
		_key(KEY_LEFT)
		_key(KEY_UP)
		_pad(JOY_BUTTON_DPAD_RIGHT)
		_pad(JOY_BUTTON_DPAD_DOWN)
		if not is_equal_approx(wheels.answer(), -8.1):
			_problems.append("Arrows and D-pad should pick and turn a wheel.")
		for push: float in [-0.7, -0.95, -0.8, -0.5, -0.65, 0.0, -1.0, 0.0]:
			_stick(push)
		if not is_equal_approx(wheels.answer(), -8.3):
			_problems.append("Two pushes should give two clicks.")
		_mouse(wheels.keys[0], MOUSE_BUTTON_LEFT)
		_mouse(wheels.keys[3], MOUSE_BUTTON_LEFT, false)
		_mouse(wheels.keys[4], MOUSE_BUTTON_WHEEL_UP)
		if not is_equal_approx(wheels.answer(), 7.4):
			_problems.append("Upper and lower clicks and scroll up gave %s." % wheels.answer())
		_mouse(wheels.keys[3], MOUSE_BUTTON_WHEEL_DOWN)
		if not is_equal_approx(wheels.answer(), 6.4):
			_problems.append("Scroll down should turn only the wheel under it.")
		_button("prove").grab_focus()
		_key(KEY_3)
		_key(KEY_PERIOD)
		_key(KEY_5)
		if not is_equal_approx(wheels.answer(), 3.5):
			_problems.append("Typing from Prove It should start a fresh number.")
		return "")


func test_a_friend_proves_the_current_gadget_and_a_new_day_replenishes_boasts() -> String:
	return await _run(func() -> String:
		var mine := _piece(CurioCase.SCALE)
		var other := _piece(CurioCase.THERMOMETER)
		GameState.curios = CurioCase.with_carried({}, other.curio, FRIEND)
		GameState.curios = CurioCase.with_carried(GameState.curios, mine.curio, GameState.local_player_id)
		_open()
		if not _button(mine.curio).has_focus() or not _button(other.curio).text.contains(CoopUI.player_name(FRIEND)):
			_problems.append("Mine should come first and my friend's should have a name.")
		_press(CurioCase.shown(SEED, mine.curio).test)
		_key(KEY_8)
		GameState.curios_changed.emit()
		if not is_equal_approx(_screen._wheels.answer(), 8.0):
			_problems.append("An unrelated update lost my number.")
		GameState.test_curio(mine.curio, CurioCase.shown(SEED, mine.curio).test, _solve(mine).answer, FRIEND)
		if not _text().contains(CurioBenchUI.line("gone")) or _screen._curio != other.curio or _button("prove") != null:
			_problems.append("A friend proved my gadget but the bench didn't move on.")
		var old := _screen._boasts.text
		GameClock.elapsed_days += 1.0
		GameClock.guest_time_shown.emit()
		if _screen._boasts.text == old:
			_problems.append("The guest's new day should refresh the Boasts.")
		GameState.curios = {}
		GameState.curios_changed.emit()
		if not _button("close").has_focus() or not _text().contains(CurioBenchUI.line("gone")):
			_problems.append("The host removed the last gadget.")
		return "")


func test_guest_waits_for_one_reply_and_never_writes_the_farm() -> String:
	return await _run(func() -> String:
		var piece := _piece(CurioCase.NOISEMAKER)
		var test_id: String = CurioCase.shown(SEED, piece.curio).test
		GameState.curios = CurioCase.with_carried({}, piece.curio, FRIEND)
		var before := var_to_str([GameState.curios, GameState.boasts, GameState.hullabaloo_finds_taken])
		var requests := []
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			requests.append([action, args])
			return await host_replied
		FarmCommands.guest = true
		_open()
		_press(test_id)
		_type(_solve(piece).answer, piece.kind)
		var answer := _screen._wheels.answer()
		_press("prove")
		_button("prove").pressed.emit()
		GameState.curios_changed.emit()
		if requests != [[&"test_curio", [piece.curio, test_id + "@7", answer]]] or not _button("prove").disabled:
			_problems.append("A guest must wait for exactly one host judgment.")
		var verdict := CurioCase.verdict(SEED, piece.curio)
		host_replied.emit({"ok": true, "right": true, "text": verdict.text, "stamp": verdict.stamp, "lives_up": verdict.lives_up})
		if not _text().contains(verdict.text) or _button(piece.curio) != null:
			_problems.append("The slip must stay while the farm catches up.")
		_press("next")
		if _button(piece.curio) != null or before != var_to_str([GameState.curios, GameState.boasts, GameState.hullabaloo_finds_taken]):
			_problems.append("A guest must only show and ask.")
		FarmCommands.guest = false
		return "")


func test_fits_all_claims_questions_hints_and_full_shelf_slips() -> String:
	return await _run(_layouts)


func _layouts() -> void:
	var cases := _pieces(true)
	if cases.size() != CurioCase.KINDS.size() * CurioCase.rarities().size():
		_problems.append("Missing a kind or rarity.")
	GameSettings.set_reduced_effects(true)
	GameState.player_loadouts[FRIEND] = {"name": "W".repeat(Loadout.MAX_NAME)}
	for scale: float in GameSettings.TEXT_SIZES:
		var viewport := SubViewport.new()
		viewport.size = Vector2i(1280, 720)
		viewport.size_2d_override = Vector2i(Vector2(1920, 1080) / scale)
		viewport.size_2d_override_stretch = true
		viewport.disable_3d = true
		_tree.root.add_child(viewport)
		for piece: Dictionary in cases:
			# Each wrong answer advances the real clock. Start a fresh visit before recall.
			GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 9.0)
			var waiting := CurioCase.with_carried({}, piece.curio, FRIEND)
			for i: int in CurioCase.shelf_size():
				waiting[CurioCase.SHELF].append(CurioCase.curio_id(8000 + i, 0))
			var back: String = CurioCase.with_shelved(waiting, SEED, piece.curio)[1]
			var old := CurioCase.box(SEED, back)
			GameState.curios = waiting
			_screen = CurioBenchUI.new()
			viewport.add_child(_screen)
			var shown := CurioCase.shown(SEED, piece.curio)
			for wrong: String in CurioCase.test_ids():
				if wrong != shown.test:
					_press(wrong)
			await _check_fit(scale, piece)
			_press(shown.test)
			_press("prove")
			await _check_fit(scale, piece)
			if not is_instance_valid(_screen):
				_problems.append("The bench left during a visit.")
				viewport.free()
				return
			_type(_solve(piece).answer, piece.kind)
			_press("prove")
			var seal := _screen.find_child("Stamp", true, false) as Label
			var landed := seal.position if seal != null else Vector2.INF
			await _check_fit(scale, piece)
			if seal == null or not seal.position.is_equal_approx(landed):
				_problems.append("Reduced effects should put the stamp straight on the slip.")
			var returned := CurioCase.line("shelf_full") % [SP811.integer(CurioCase.shelf_size()), old.rarity_name, old.kind_name]
			if not _text().contains(returned) or not _text().contains(CurioCase.verdict_text(SEED, piece.curio)):
				_problems.append("Missing full shelf or verdict for %s %s at %s." % [piece.rarity, piece.kind, scale])
			_screen.free()
		viewport.free()


func _check_fit(scale: float, piece: Dictionary) -> void:
	await _frames()
	if not is_instance_valid(_screen):
		return
	var panel := _screen._panel.get_global_rect()
	if not _screen.get_viewport().get_visible_rect().grow(1).encloses(panel):
		_problems.append("Panel off screen at %s." % scale)
	var seen: Array[Control] = []
	for node: Control in _screen.find_children("*", "Control", true, false):
		if not node.is_visible_in_tree() or not (node is Label or node is Button or node is CurioReadings):
			continue
		var rect := node.get_global_rect()
		var where := "%s %s at %s, %s" % [piece.rarity, piece.kind, scale, node.get(&"text")]
		var minimum := node.get_combined_minimum_size()
		if not panel.grow(1).encloses(rect) or minimum.x > rect.size.x + 1 or minimum.y > rect.size.y + 1:
			_problems.append("Cut %s. Needs %s, has %s in %s." % [where, minimum, rect, panel])
			return
		if node is Label and node.get_visible_line_count() < node.get_line_count():
			_problems.append("Lost a line of " + where)
			return
		for previous: Control in seen:
			if previous.get_global_rect().intersects(rect):
				_problems.append("Overlap %s and %s." % [where, previous.get(&"text")])
				return
		seen.append(node)


func test_hullabaloo_quest_gadgets_baths_locked_gray_and_shelf() -> String:
	return await _run(func() -> String:
		GameState.hullabaloo_state = { "stage": "sampled", "clock_done": false }
		var before := var_to_str([GameState.curios, GameState.boasts, GameState.hullabaloo_finds_taken])
		_open()
		if _button("whisperer") == null or not _button("whisperer").text.contains("Otto"):
			return "Whisperer should appear first as Otto's box."
		if _button("read_baths") == null:
			return "Whisperer at sampled needs the two-baths button."
		_press("read_baths")
		await _frames()
		if GameState.hullabaloo_stage != "read_two" or not _text().contains("0.30") or not _text().contains("40.50"):
			return "Reading both baths should advance to read_two and show both numbers."
		_press("meter")
		if GameState.hullabaloo_stage != "read_two" or _button("prove") != null:
			return "Wrong test on Whisperer must be refused for free."
		_press("two_baths")
		_type(20.10, CurioCase.THERMOMETER)
		var at := GameClock.elapsed_days
		_press("prove")
		if GameState.hullabaloo_stage != "read_two" or not is_equal_approx(GameClock.elapsed_days - at, 1.0 / 24.0):
			return "Wrong answer on Whisperer should cost 1 hour."
		_type(20.0, CurioCase.THERMOMETER)
		_press("prove")
		if GameState.hullabaloo_stage != "solved" or not _text().contains(HullabalooCase.verdict("whisperer").stamp):
			return "Right answer on Whisperer should show its stamp."
		GameState.hullabaloo_state = { "stage": "three_boxes", "clock_done": false }
		GameState.hullabaloo_changed.emit()
		_press("gray")
		if _button("prove") != null or not _text().contains(PlayerText.clean(CurioBenchUI.line("gray_locked"))):
			return "Gray box should be visibly closed until scale and clock are done."
		_press("scale")
		_press("five_weighings")
		_type(0.412, CurioCase.SCALE)
		_press("prove")
		_press("next")
		_press("clock")
		_press("two_runs")
		_type(259.0, CurioCase.CLOCK)
		_press("prove")
		_press("next")
		if GameState.hullabaloo_stage != "clock_done" or _button("gray") == null:
			return "Gray box should unlock after scale and clock."
		_press("gray")
		_press("two_baths")
		_type(20.0, CurioCase.THERMOMETER)
		_press("prove")
		_press("next")
		if GameState.hullabaloo_stage != "gray_done" or _button("pin_shelf") == null:
			return "Gray_done should offer the pin_shelf button."
		_press("pin_shelf")
		if GameState.hullabaloo_stage != "shelved":
			return "Pressing pin_shelf should pin the gray box."
		if before != var_to_str([GameState.curios, GameState.boasts, GameState.hullabaloo_finds_taken]):
			return "Quest gadgets must not touch curios, boasts, or finds_taken."
		return "")


func test_shift_tab_moves_back_one() -> String:
	return await _run(func() -> String:
		var piece := _piece(CurioCase.CLOCK)
		GameState.curios = CurioCase.with_carried({}, piece.curio, GameState.local_player_id)
		_open()
		var stops: Array = _screen._boxes.values() + _screen._actions + [_screen._close]
		if stops.size() < 3:
			_problems.append("The bench has nowhere to move.")
			return ""
		stops[1].grab_focus()
		_tab(true)
		if _screen.get_viewport().gui_get_focus_owner() != stops[0]:
			_problems.append("Shift+Tab did not move back one.")
		stops[1].grab_focus()
		_tab(false)
		if _screen.get_viewport().gui_get_focus_owner() != stops[2]:
			_problems.append("Tab did not move forward one.")
		return "")
