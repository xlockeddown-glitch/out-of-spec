extends RefCounted
## Every reader takes a fresh path. Test clocks and geometry are [PLACEHOLDER].

const Visits = preload("res://tests/test_burrow_visits.gd")
const Rooms = preload("res://tests/test_burrow_sounds.gd")
const Homes = preload("res://tests/test_burrow_homes.gd")
const EXPECT := {
	"why": ["Directly", "I know", "Eight each"],
	"loss": ["my own hands", "Everybody does", "only plants"],
	"fear": ["same size", "nobody here asked", "Half a chair"],
	"next": ["column", "from the porch", "creaks"],
}


func _open(parent: Node, steps: Array[Dictionary]) -> BurrowLastUi:
	var panel := BurrowLastUi.new()
	panel.steps = steps
	parent.add_child(panel)
	return panel


func _press(panel: BurrowLastUi, choice: int = 0) -> void:
	panel._process(0.31)
	panel._buttons[choice].pressed.emit()


func test_all_81_paths_and_their_replies() -> String:
	return Homes.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		farm.burrow_end_state = Visits.new()._signed()
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		for path: int in 81:
			var panel: BurrowLastUi = _open(root, BurrowVisits.last_steps(farm))
			var why: String = _path(panel, path)
			panel.free()
			if why != "":
				return "Path %d. %s" % [path, why]
		return "")


func _path(panel: BurrowLastUi, path: int) -> String:
	var choices: Array = []
	var last: String = ""
	for i: int in 64:
		if panel._closing:
			break
		if panel.get_viewport().gui_get_focus_owner() != panel._buttons[0]:
			return "First button lacks focus."
		var step: Dictionary = panel.steps[panel.index]
		last = panel._words.text
		if step.has("answers") and panel._replies.is_empty():
			if step.answers.size() != 3 or not EXPECT.has(step.id):
				return "Bad answers."
			choices.append(step.id)
			var choice: int = path % 3
			path = floori(path / 3.0)
			if panel._buttons[choice].text != step.answers[choice].say:
				return "Wrong caption."
			_press(panel, choice)
			if not panel._words.text.contains(EXPECT[step.id][choice]):
				return "Wrong reply to %s." % step.answers[choice].say
		else:
			_press(panel)
	return "" if panel._closing and choices == EXPECT.keys() and last.ends_with("missed it.") else "Lost the last line or an answer."


func test_private_answers_and_double_press() -> String:
	return Homes.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var a: BurrowLastUi = _open(root, BurrowVisits.last_steps(farm))
		var b: BurrowLastUi = _open(root, BurrowVisits.last_steps(farm))
		_press(a)
		a._buttons[0].pressed.emit()
		var ok: bool = a.index == 1 and b.index == 0
		for panel: BurrowLastUi in [a, b]:
			for i: int in 10:
				if panel.steps[panel.index].has("answers"):
					break
				_press(panel)
		_press(a, 1)
		_press(b, 2)
		ok = ok and a._words.text.contains("I know") and b._words.text.contains("Eight each")
		_press(b)
		ok = ok and a._words.text.contains("I know")
		b.free()
		a.free()
		return "" if ok else "One press or one reader changed another line.")


## A hasty press never picks an answer, a held stick moves once, and reading it all takes two to three minutes.
func test_answers_wait_the_stick_steps_once_and_the_pace() -> String:
	return Homes.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		farm.burrow_end_state = Visits.new()._signed()
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var steps: Array[Dictionary] = BurrowVisits.last_steps(farm)
		var words: int = 0
		for step: Dictionary in steps:
			words += str(step.get("line", "")).split(" ", false).size()
			for answer: Dictionary in step.get("answers", []):
				words += answer.say.split(" ", false).size()
			if step.has("answers"):
				words += str(step.answers[0].then[0].line).split(" ", false).size()
		var minutes: float = words / 180.0  # A calm reader, words a minute.
		if minutes < 1.8 or minutes > 3.2:
			return "%d words, %.1f minutes." % [words, minutes]
		var panel: BurrowLastUi = _open(root, steps)
		for i: int in 20:
			if panel._buttons[1].visible:
				break
			_press(panel)
			panel._buttons[0].pressed.emit()
		var why: String = ""
		if not panel._buttons[1].visible or not panel._replies.is_empty():
			why = "A second press picked an answer."
		# A real stick reports both axes. The other one wobbling, or joining in, is still the same push.
		for push: Array in [[0.6, 1], [0.9, 1], [1.0, 1], [0.1, 1], [0.8, 2], [0.2, 2, JOY_AXIS_LEFT_X], [0.9, 2], [0.7, 2, JOY_AXIS_LEFT_X],
				[1.0, 2], [0.0, 2, JOY_AXIS_LEFT_X], [0.9, 2], [0.0, 2], [-0.9, 1], [0.1, 1, JOY_AXIS_LEFT_X], [-1.0, 1], [0.0, 1],
				[0.8, 2, JOY_AXIS_LEFT_X], [1.0, 2, JOY_AXIS_LEFT_X], [0.0, 2, JOY_AXIS_LEFT_X], [-0.7, 1, JOY_AXIS_LEFT_X]]:
			var stick := InputEventJoypadMotion.new()
			stick.axis = push[2] if push.size() > 2 else JOY_AXIS_LEFT_Y
			stick.axis_value = push[0]
			panel._input(stick)
			if why == "" and root.gui_get_focus_owner() != panel._buttons[push[1]]:
				why = "The stick at %s is on the wrong answer." % [push]
		panel.free()
		return why)


func _key(code: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	return key


func test_cancel_on_each_line_restores_the_room() -> String:
	return Rooms.new()._in_the_house("walkout", func(scene: WalkAreaScene, _sound: BurrowSounds) -> String:
		var visits := Visits.new()
		GameState.burrow_end_state = visits._signed()
		GameState.burrow_end_state["last"] = 6
		visits._clock(21, 19.0)
		visits._stand(scene, "chairs")
		var before: Array = visits._camera(scene)
		var light := scene.visit._room.get_node("BenchLight") as OmniLight3D
		var energy: float = light.light_energy
		var blocked: bool = RoverController.input_blocked
		var length: int = BurrowVisits.last_steps(GameState).size() + EXPECT.size() + 1  # Her greeting comes first.
		for stop: int in length:
			scene.use_nearest()
			var panel: BurrowLastUi = scene.visit.panel
			if panel == null:
				return "No replay."
			for i: int in stop:
				_press(panel)
			scene.visit._process(0.4)
			panel._input(_key(KEY_ESCAPE))
			var closed: bool = panel._closing
			panel.free()
			if not closed or visits._camera(scene) != before or light.light_energy != energy or blocked != RoverController.input_blocked:
				return "Cancel left something behind at %d." % stop
		return "")


func test_only_the_first_press_sends_anything() -> String:
	return Rooms.new()._in_the_house("walkout", func(scene: WalkAreaScene, sounds: BurrowSounds) -> String:
		var visits := Visits.new()
		GameState.burrow_end_state = visits._signed()
		visits._clock(22, 19.0)
		visits._stand(scene, "chairs")
		# The beds were already dug before the sitter arrived.
		sounds._hush()
		Rooms.new()._step(sounds, 2.0)
		var heard: Array = []
		sounds.played.connect(func(sound: StringName) -> void: heard.append(sound))
		var sent: Array = []
		var note: Callable = func(action: StringName, _args: Array, _answer: Variant) -> void: sent.append(action)
		FarmCommands.answered.connect(note)
		var why: String = ""
		for i: int in 2:
			scene.use_nearest()
			sounds._process(0.1)
			var panel: BurrowLastUi = scene.visit.panel
			if panel == null:
				why = "No talk."
				break
			why = _path(panel, i)
			panel.free()
			if why != "":
				break
			# The button that closes the talk is the one that sits down, on a pad.
			scene.use_nearest()
			if scene.visit.panel != null:
				why = "The last press started it again."
				break
			scene.visit._again_ms = 0
		FarmCommands.answered.disconnect(note)
		if why != "":
			return why
		if heard != [&"chair", &"chair"] or sent != [&"burrow_last"] or GameState.burrow_end_state["last"] != 22:
			return "Sent %s and heard %s." % [sent, heard]
		return "")


func test_distances_are_from_the_cells() -> String:
	return Homes.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		var line: String = ""
		for step: Dictionary in BurrowVisits.last_steps(farm):
			if step.id == "meters":
				line = step.line
		var previous: float = INF
		for place: String in ["porch", "chair1", "chair2"]:
			var at: Vector3 = BurrowEnd.build().cell_to_world(BurrowVisits.PLACES[place])
			var best: float = INF
			for x: float in [-3.0, 1.0, 5.0]:
				for z: float in [-5.0, 5.0]:
					best = minf(best, at.distance_to(Vector3(x - 0.7, 0, z)))
			if not line.contains("%.1f" % best) or best >= previous:
				return "Wrong distances in " + line
			previous = best
		return "")


func test_open_closed_and_six_homes() -> String:
	return Homes.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		farm.burrow_end_state = Visits.new()._signed()
		var homes: Dictionary = farm.burrow_end_state["homes"]
		homes.clear()
		var closed: bool = false
		var seen: bool = false
		for count: int in [0, 1, 6]:
			for kind: String in BurrowSoil.KINDS.slice(0, count):
				homes[kind] = { "count": 1, "walk": 3.0, "day": 1 }
			for day: int in range(10, 10 + BurrowBook.CYCLE):
				Visits.new()._clock(day, 20.95)
				var pal: String = ""
				for kind: String in homes:
					if BurrowBook.at_home(kind, 1, day) > 0:
						pal = kind
						break
				closed = closed or (count == 1 and BurrowBook.is_closed(BurrowSoil.KINDS[0], 1, day))
				seen = seen or pal != ""
				farm.burrow_end_state["sign"] = day % 2
				var steps: Array[Dictionary] = BurrowVisits.last_steps(farm)
				var ids: Array = steps.map(func(s: Dictionary) -> String: return s.id)
				if ("sign" in ids) != (day % 2 == 1) or ("rule" in ids) == ("sign" in ids):
					return "Wrong sign line."
				if ("hidden" in ids) != (pal == "") or ("out" in ids) == ("hidden" in ids):
					return "Wrong doorway line."
				if pal != "" and not str(steps[1].line).contains(Substrates.species_name(pal)):
					return "Named a hidden spider."
		return "" if closed and seen else "Did not exercise both views.")


func _fits(panel: BurrowLastUi) -> String:
	var rect: Rect2 = panel._panel.get_global_rect()
	var screen: Rect2 = panel.get_viewport().get_visible_rect()
	if not screen.encloses(rect) or rect.position.y < screen.size.y * 2.0 / 3.0 - 1.0:
		return "The talk takes more than the bottom third."
	for label: Label in [panel._speaker, panel._words]:
		if label.visible and (label.text == "" or label.text.contains("{") or not rect.encloses(label.get_global_rect()) or label.get_visible_line_count() < label.get_line_count()):
			return "Clipped line " + label.text
	for button: Button in panel._buttons:
		if button.visible and (not rect.encloses(button.get_global_rect()) or button.get_combined_minimum_size().x > button.size.x):
			return "Clipped answer " + button.text
	return ""


## Each size sees both variants and all three replies at each choice.
func _pages() -> Dictionary:
	var pages: Dictionary = {}
	Homes.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		farm.burrow_end_state = Visits.new()._signed()
		var homes: Dictionary = farm.burrow_end_state["homes"]
		homes.clear()
		Visits.new()._clock(12, 20.95)
		pages["keys"] = BurrowVisits.last_steps(farm)
		var longest: String = BurrowSoil.KINDS[0]
		for kind: String in BurrowSoil.KINDS:
			if Substrates.species_name(kind).length() > Substrates.species_name(longest).length():
				longest = kind
		homes[longest] = { "count": 2, "day": 1, "walk": -1.0 }
		farm.burrow_end_state["sign"] = 6
		pages["pad"] = BurrowVisits.last_steps(farm)
		pages["mouse"] = BurrowVisits.last_steps(farm)
		return "")
	return pages


func test_keys_mouse_pad_and_text_sizes() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var held: Array = [root.content_scale_size, root.content_scale_factor]
	var pages: Dictionary = _pages()
	root.content_scale_size = Vector2i(1920, 1080)
	var why: String = ""
	for size: float in GameSettings.TEXT_SIZES:
		root.content_scale_factor = size
		for input: String in ["keys", "mouse", "pad"]:
			var panel: BurrowLastUi = _open(root, pages[input])
			why = await _read(root, panel, input)
			if not root.is_inside_tree():
				return "Lost the window."
			if is_instance_valid(panel):
				panel.free()
			if why != "":
				break
		if why != "":
			break
	root.content_scale_size = held[0]
	root.content_scale_factor = held[1]
	return why


func _read(root: Window, panel: BurrowLastUi, input: String) -> String:
	for i: int in 64:
		for frame: int in 2:
			await root.get_tree().process_frame
			if not is_instance_valid(panel) or not panel.is_inside_tree():
				return "Panel disappeared."
		var problem: String = _fits(panel)
		if problem != "":
			return problem
		var previous: String = panel._words.text
		var last: bool = previous.ends_with("missed it.")
		var choice: bool = panel._buttons[1].visible
		panel._process(0.31)
		match input:
			"keys":
				root.push_input(_key(KEY_ENTER), true)
			"pad":
				if choice:
					_pad(root, JOY_BUTTON_DPAD_DOWN)
				_pad(root, JOY_BUTTON_A)
			"mouse":
				var center: Vector2 = panel._buttons[2 if choice else 0].get_global_rect().get_center()
				for down: bool in [true, false]:
					var click := InputEventMouseButton.new()
					click.position = center
					click.button_index = MOUSE_BUTTON_LEFT
					click.pressed = down
					root.push_input(click, true)
		if panel._closing:
			return "" if last else "Closed too soon."
		if choice:
			var selected: int = ["keys", "pad", "mouse"].find(input)
			if not panel._words.text.contains(EXPECT[panel.steps[panel.index].id][selected]):
				return "Wrong choice using " + input
		if previous == panel._words.text:
			return "Stuck using " + input
	return "Never finished."


func _pad(root: Window, which: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = which
	event.pressed = true
	root.push_input(event, true)
