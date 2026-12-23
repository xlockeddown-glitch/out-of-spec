extends RefCounted

const Dial := preload("res://tests/test_knob_case.gd")
const Town := preload("res://tests/test_hullabaloo_town.gd")
const People := preload("res://tests/test_hullabaloo_people.gd")
const Parade := preload("res://tests/test_loud_ui.gd")


func test_pru_and_window_are_clear_and_reachable() -> String:
	return await People.new()._unmet(func(hub: HullabalooHub) -> String:
		var here := hub._spots()["Pru"]
		for key: String in hub._spots():
			if key != "Pru" and here.distance_to(hub._spots()[key]) < 1.65:
				return "Pru crowds %s." % key
		var lane := Geometry2D.get_closest_point_to_segment(HullabalooHub.PRU_AT, Vector2(9, 0), HullabalooHub.PAD_AT)
		if lane.distance_to(HullabalooHub.PRU_AT) < 2.85:
			return "Pru is on the pad path."
		var town := Town.new()
		var cells := await town._walkable(hub)
		for key: String in ["Pru", "FieldHouse"]:
			if town._go_to(hub, key, cells) > 1.6:
				return "No clear ground by %s." % key
		for stage: String in ["", "lent", "shrunk"]:
			var why := Parade.new()._clearance(hub, stage)
			if why != "":
				return why
		Dial.offer(GameState)
		hub.walker.global_position = here
		hub._process(0.0)
		if not GameSettings.seen_slam_cards(GameState.local_player_id).has(Hullabaloo.PRU):
			return "No first meeting for Pru."
		hub.slam_card._dismiss()
		hub.person_clicks[Hullabaloo.PRU].activate()
		await People.new()._frames(3)
		var talk := hub.get_tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		if talk == null:
			return "Cannot talk to Pru."
		People.new()._press_conv_first(talk)
		talk.free()
		if GameState.knob_stage != "asked":
			return "Pru did not offer to turn the dial."
		hub.walker.global_position = hub._spots()["FieldHouse"]
		hub.place_clicks["FieldHouse"].activate()
		var screen := hub.get_tree().get_first_node_in_group(DialUI.GROUP) as DialUI
		if screen == null:
			return "Clicking the window did not open the dial."
		var modal := QuestsUI.other_panel_open(hub.get_tree())
		screen.free()
		return "" if modal and not QuestsUI.other_panel_open(hub.get_tree()) else "Modal group not restored.")


func test_late_arrival_fades_and_clock_jumps_without_changing_style() -> String:
	return await People.new()._unmet(func(hub: HullabalooHub) -> String:
		var at := GameClock.elapsed_at_hour(7, 12.0)
		var start := GameClock.elapsed_at_hour(7, 17.0)
		var state := {"knob": {"stage": "chosen", "read": [1, 2, 3, 4, 5], "edition": "festival", "until": at + 1.0 / 24.0}}
		var look := hub.look
		for level: int in [ComicLook.Level.FULL, ComicLook.Level.LIGHT, ComicLook.Level.OFF]:
			GameSettings.set_comic_look(level)
			hub._field(state, at, true)
			if look.visible or look._amount != 0.0:
				return "An arrival during the hour must start plain."
			hub._field(state, at + 2.0 / 24.0)
			if level != ComicLook.Level.OFF:
				if look._ramp == null:
					return "The ink came back at once."
				look._ramp.custom_step(1.5)
				if not is_equal_approx(look._amount, 0.5):
					return "Expected a slow fade back."
				look._ramp.custom_step(2.0)
				hub._field(state, at)
				look._ramp.custom_step(1.5)
				if not is_equal_approx(look._amount, 0.5):
					return "Expected a slow fade down."
				look._ramp.custom_step(2.0)
				hub._field(state, start)
				look._ramp.custom_step(4.0)
			if look.visible != (level != ComicLook.Level.OFF) or GameSettings.comic_look() != level:
				return "The hour changed the player's style."
		hub._field(state, start)
		if not hub.window.paper.visible or hub.window.market.visible:
			return "Festival needs paper at the gantry."
		for scrap: MeshInstance3D in hub.window.paper.get_children():
			if (scrap.material_override as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				return "The comic ink would swallow the paper."
		hub._field(state, GameClock.elapsed_at_hour(7, 17.5))
		if hub.window.paper.visible or KnobCase.confetti(state, GameClock.elapsed_at_hour(8, 17)):
			return "Confetti ran outside its half hour."
		GameSettings.set_reduced_effects(true)
		hub._field(state, start)
		if hub.window.paper.visible:
			return "Reduced effects must have no confetti."
		state.knob.edition = "plain"
		hub._field(state, start)
		if not hub.window.market.visible or not hub._honest:
			return "Plain must put the parcels out and repeat the hour."
		return "")


func _press(screen: DialUI, pad: bool, key: Key, button: JoyButton) -> void:
	var event: InputEvent
	if pad:
		var joy := InputEventJoypadButton.new()
		joy.button_index = button
		joy.pressed = true
		event = joy
	else:
		var stroke := InputEventKey.new()
		stroke.keycode = key
		stroke.pressed = true
		event = stroke
	screen.get_viewport().push_input(event)


func _enter(screen: DialUI, pad: bool) -> void:
	_press(screen, pad, KEY_ENTER, JOY_BUTTON_A)


func _give(screen: DialUI, pad: bool, typed: String, turns: Array) -> void:
	if pad:
		for i: int in turns.size():
			if i > 0:
				_press(screen, true, KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT)
			for j: int in absi(turns[i]):
				_press(screen, true, KEY_UP, JOY_BUTTON_DPAD_UP if turns[i] > 0 else JOY_BUTTON_DPAD_DOWN)
	else:
		for ch: String in typed:
			_press(screen, false, ch.unicode_at(0) as Key, JOY_BUTTON_A)
	_enter(screen, pad)


func _check(screen: DialUI, pad: bool) -> String:
	var people := People.new()
	for step: String in ["asked", "dial_read", "miss", "doubled", "log", "dial_labelled", "honest_hour", "preview", "chosen", "changed"]:
		await people._frames(3)
		# No hub in this viewport to report the walker's feet each frame.
		Dial.window(GameState, GameState.local_player_id)
		var issue := people._cut(screen, screen._panel, screen._side, screen._stops, step)
		if issue != "":
			return issue
		match step:
			"asked":
				for i: int in 5:
					_enter(screen, pad)
			"dial_read":
				if screen._shown != step or screen._wheels == null:
					return "Meter failed: " + screen._message.text
				_enter(screen, pad)
			"miss":
				if not screen._message.text.contains(KnobCase.ratios()):
					return "No ratios after a miss."
				_give(screen, pad, "32", [0, 3, 2])
			"doubled":
				if screen._shown != step:
					return "Not doubled: " + screen._message.text
				_give(screen, pad, "64", [0, -4, 4])
			"log":
				if screen._wheels != null:
					return "The logbook never opened."
				for i: int in 6:
					_press(screen, pad, KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT)
				_enter(screen, pad)
			"dial_labelled":
				if screen._shown != step:
					return "Lost the labels."
				_enter(screen, pad)
			"honest_hour":
				if screen._shown != step:
					return "No Honest Hour."
				_enter(screen, pad)
			"preview":
				if screen._shown != "honest_hour" or not screen._details.text.contains("Otto"):
					return "First press should explain the cost."
				_press(screen, pad, KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT)
				_enter(screen, pad)
				if screen._shown != "honest_hour" or not screen._details.text.contains("Fizz"):
					return "A different choice must preview again."
				_enter(screen, pad)
			"chosen":
				if KnobCase.edition(GameState.hullabaloo_state) != "plain":
					return "Second press must confirm."
				_enter(screen, pad)
				_enter(screen, pad)
			"changed":
				if KnobCase.edition(GameState.hullabaloo_state) != "festival":
					return "Failed to switch back."
	return ""


func test_pad_and_keyboard_at_every_text_size() -> String:
	for scale: float in GameSettings.TEXT_SIZES:
		for pad: bool in [false, true]:
			var people := People.new()
			var why := await people._kept(func() -> String:
				Dial.offer(GameState)
				if GameState.knob_start(GameState.local_player_id) != "":
					return "Pru never started."
				var saved := CoopWalkers.on_moon.duplicate(true)
				var viewport := people._small_screen(scale)
				var screen := DialUI.new()
				viewport.add_child(screen)
				var result: Variant = await _check(screen, pad)
				CoopWalkers.on_moon = saved
				screen.free()
				viewport.free()
				return result if result is String else "Lost the screen.")
			if why != "":
				return "Scale %s, pad %s: %s" % [scale, pad, why]
	return ""


signal host_reply(answer: Dictionary)


func test_mouse_and_a_friends_answer_in_either_order() -> String:
	var people := People.new()
	return await people._kept(func() -> String:
		Dial.offer(GameState)
		var held := FarmCommands.remote
		var problem := ""
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return await host_reply
		for state_first: bool in [true, false]:
			GameState.hullabaloo_state.knob = {"stage": "dial_read", "read": [1, 2, 3, 4, 5]}
			var screen := DialUI.new()
			people._tree().root.add_child(screen)
			await people._frames(2)
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			screen._wheels.keys[2].gui_input.emit(click)
			if screen._wheels.answer() != 1.0:
				problem = "The mouse didn't turn the wheel."
			screen._answer.call()
			if not screen._busy:
				problem = "No wait for a reply."
			var advance := func() -> void:
				GameState.hullabaloo_state.knob.merge({"stage": "doubled", "written": false}, true)
				GameState.hullabaloo_changed.emit()
			if state_first:
				advance.call()
			host_reply.emit({"refused": true, "reason": KnobCase.line("already")})
			if not state_first:
				advance.call()
			if screen._shown != "doubled" or screen._busy or screen._message.text != KnobCase.line("already"):
				problem = "Late answer left a stale screen."
			screen.free()
		FarmCommands.remote = held
		FarmCommands.guest = false
		return problem)


func test_a_hint_goes_with_its_question_in_either_order() -> String:
	var people := People.new()
	return await people._kept(func() -> String:
		Dial.offer(GameState)
		var held := FarmCommands.remote
		var problem := ""
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return await host_reply
		var read := [1, 2, 3, 4, 5]
		# The two ways a friend moves it on: to the next step, or by writing the label within one.
		var moves := [
			[{"stage": "dial_read", "read": read}, {"stage": "doubled", "read": read, "written": false}],
			[{"stage": "doubled", "read": read, "written": false}, {"stage": "doubled", "read": read, "written": true}],
		]
		for move: Array in moves:
			for state_first: bool in [false, true]:
				for right: bool in [false, true]:
					GameState.hullabaloo_state.knob = move[0].duplicate(true)
					var screen := DialUI.new()
					people._tree().root.add_child(screen)
					await people._frames(2)
					var reply := {"ok": true, "right": right, "text": "Two words."}
					var here := "%s, friend first %s, right %s" % [move[1], state_first, right]
					screen._answer.call()
					if not state_first:
						host_reply.emit(reply)
						if screen._message.text != PlayerText.glue("Two words."):
							problem = "The answer's words are missing: " + here
						# News about something else leaves the hint alone.
						GameState.hullabaloo_changed.emit()
						if screen._message.text == "":
							problem = "The words went too early: " + here
					GameState.hullabaloo_state.knob = move[1].duplicate(true)
					GameState.hullabaloo_changed.emit()
					if state_first:
						host_reply.emit(reply)
					if screen._busy or screen._part != move[1]:
						problem = "Still on the old question: " + here
					if (screen._message.text != "") != right:
						problem = "Words '%s': %s" % [screen._message.text, here]
					screen.free()
		FarmCommands.remote = held
		FarmCommands.guest = false
		return problem)


func _stick(screen: DialUI, axis: JoyAxis, value: float) -> void:
	var motion := InputEventJoypadMotion.new()
	motion.axis = axis
	motion.axis_value = value
	screen.get_viewport().push_input(motion)


func test_one_stick_push_is_one_step() -> String:
	var people := People.new()
	return await people._kept(func() -> String:
		Dial.offer(GameState)
		GameState.hullabaloo_state.knob = {"stage": "asked", "read": []}
		var screen := DialUI.new()
		people._tree().root.add_child(screen)
		await people._frames(2)
		var problem := ""
		for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			screen._stops[0].grab_focus()
			# Each entry: where the stick is, and the button that should have the focus then.
			for step: Array in [[0.4, 0], [0.7, 1], [1.0, 1], [0.9, 1], [0.5, 1], [1.0, 1], [0.1, 1], [1.0, 2], [-1.0, 1], [-0.8, 1], [0.0, 1], [-1.0, 0], [0.0, 0]]:
				_stick(screen, axis, step[0])
				var at := screen._stops.find(screen.get_viewport().gui_get_focus_owner())
				if at != step[1] and problem == "":
					problem = "Axis %s at %s: on button %s, not %s." % [axis, step[0], at, step[1]]
		screen.free()
		return problem)


## The hour begins with the look fully on, and stops halfway through its fade.
func _half_faded(hub: HullabalooHub) -> String:
	var at := GameClock.elapsed_at_hour(7, 12.0)
	var state := {"knob": {"stage": "chosen", "read": [1, 2, 3, 4, 5], "edition": "festival", "until": at + 1.0 / 24.0}}
	hub._field(state, at + 2.0 / 24.0, true)
	hub.look.set_amount(1.0)
	hub._field(state, at)
	if hub.look._ramp == null:
		return "The ink went at once."
	hub.look._ramp.custom_step(1.5)
	return "" if is_equal_approx(hub.look._amount, 0.5) and hub.look.visible else "Not halfway: %s." % hub.look._amount


func test_leaving_town_halfway_through_the_fade() -> String:
	return await People.new()._unmet(func(hub: HullabalooHub) -> String:
		GameSettings.set_comic_look(ComicLook.Level.FULL)
		hub.look.set_amount(0.0)
		var plain := hub.camera.environment
		var sun := hub.look._sun
		var blur := sun.shadow_blur
		var why := _half_faded(hub)
		if why != "":
			return why
		if hub.camera.environment == plain or sun.shadow_blur == blur:
			return "The look should still be on halfway."
		var look := hub.look
		hub.get_parent().remove_child(hub)
		await People.new()._frames(3)
		if hub.camera.environment != plain or sun.shadow_blur != blur or look._on:
			return "Leaving halfway left the ink behind."
		if not is_equal_approx(look._amount, 0.5):
			return "The fade ran on after leaving."
		return "")


func test_changing_the_look_halfway_through_the_fade() -> String:
	return await People.new()._unmet(func(hub: HullabalooHub) -> String:
		for level: int in [ComicLook.Level.LIGHT, ComicLook.Level.OFF]:
			GameSettings.set_comic_look(ComicLook.Level.FULL)
			var why := _half_faded(hub)
			if why != "":
				return why
			GameSettings.set_comic_look(level)
			if hub.look._amount != 0.0 or hub.look.visible:
				return "%s halfway should end the fade, plain." % ComicLook.NAMES[level]
			# Back to Full within the hour: the hour still holds, and the pick is kept.
			GameSettings.set_comic_look(ComicLook.Level.FULL)
			if hub.look.visible or GameSettings.comic_look() != ComicLook.Level.FULL:
				return "The town was inked during the hour after %s." % ComicLook.NAMES[level]
			hub._field({}, GameClock.elapsed_at_hour(7, 14.0))
			hub.look._ramp.custom_step(4.0)
			if not hub.look.visible or hub.look._amount != 1.0:
				return "The ink did not come back after %s." % ComicLook.NAMES[level]
		return "")


func test_the_fade_under_reduced_effects() -> String:
	return await People.new()._unmet(func(hub: HullabalooHub) -> String:
		var ink := hub.look.material_override as ShaderMaterial
		GameSettings.set_comic_look(ComicLook.Level.FULL)
		GameSettings.set_reduced_effects(true)
		# Held at Light: the same slow fade, with no hatching at any point.
		var why := _half_faded(hub)
		if why != "":
			return why
		if ink.get_shader_parameter(&"amount") != 0.5 or ink.get_shader_parameter(&"hatch") != null:
			return "Reduced effects should fade the Light look."
		hub.look._ramp.custom_step(2.0)
		if hub.look.visible or GameSettings.comic_look() != ComicLook.Level.FULL:
			return "The hour should be plain and keep the pick."
		# Turned on halfway through a Full fade, it finishes at once.
		GameSettings.set_reduced_effects(false)
		hub._field({}, GameClock.elapsed_at_hour(7, 14.0), true)
		why = _half_faded(hub)
		if why != "":
			return why
		GameSettings.set_reduced_effects(true)
		return "" if hub.look._amount == 0.0 and not hub.look.visible else "Reduced effects left the fade halfway.")
