extends RefCounted
## The moon hubs, the cave and the Belt claim with a controller alone: the left stick walks, the D-pad selects,
## and the button uses what is near. Every press goes through Godot's own input, as a controller sends it.

const Chance: GDScript = preload("res://tests/test_chance_talks.gd")
const Town: GDScript = preload("res://tests/test_hullabaloo_town.gd")
const Depth: GDScript = preload("res://tests/test_belt_depth.gd")
const DPAD: Dictionary[JoyButton, Vector2] = {
	JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT,
	JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN,
}
const WALK_FRAMES: int = 400


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _stick(tilt: Vector2) -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = tilt.x if axis == JOY_AXIS_LEFT_X else tilt.y
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _hold(button: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	event.pressure = 1.0 if down else 0.0
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _press(button: JoyButton) -> void:
	_hold(button, true)
	_hold(button, false)


## Runs `body` with a controller as the device in use, and lets go of everything after.
func _on_pad(body: Callable) -> String:
	var device: Controls.Device = Controls.last_device
	var present: bool = Controls.pad_present_override
	var tethered: bool = PhobosWalker.tethered
	Controls.pad_present_override = true
	Controls.last_device = Controls.Device.PAD
	PhobosWalker.tethered = true
	var problem: Variant = await body.call()
	_stick(Vector2.ZERO)
	_hold(JOY_BUTTON_LEFT_STICK, false)
	PhobosWalker.tethered = tethered
	Controls.pad_present_override = present
	Controls.last_device = device
	return problem if problem is String else "The check did not finish."


## Walks with the stick until the button would use `person`, presses it, and says what went wrong.
func _walk_and_talk(hub: PhobosHub, person: Clickable, from: Vector3) -> String:
	hub.walker.global_position = from
	hub.camera.global_position = hub.camera._desired_position()
	await _tree().physics_frame
	await _tree().process_frame
	if hub._nearest_pick() == person:
		return "The walk starts too near."
	var clicks: Array[int] = [0]
	person.clicked.connect(func() -> void: clicks[0] += 1)
	for frame: int in WALK_FRAMES:
		var way: Vector3 = person.global_position - hub.walker.global_position
		var view: Basis = hub.get_viewport().get_camera_3d().global_basis
		var right := Vector3(view.x.x, 0.0, view.x.z).normalized()
		var back := Vector3(view.z.x, 0.0, view.z.z).normalized()
		_stick(Vector2(way.dot(right), way.dot(back)).normalized())
		await _tree().physics_frame
		if hub._pad_pointer.selected != null:
			return "The stick selected %s." % hub._pad_pointer.selected.verb
		if hub._nearest_pick() == person:
			break
	_stick(Vector2.ZERO)
	await _tree().process_frame
	await _tree().process_frame
	if hub._nearest_pick() != person:
		return "The stick never came near: %s from %s." % [hub.walker.global_position, person.global_position]
	if not hub._verb_prompt.visible or hub._verb_prompt.text != VerbPrompt.text_for(person.verb):
		return "The prompt says '%s'." % hub._verb_prompt.text
	if not hub._hint.text.contains(person.hint):
		return "The bottom line says '%s'." % hub._hint.text
	_press(JOY_BUTTON_A)
	var talks: Array[Node] = _tree().root.find_children("*", "ConversationUI", true, false)
	for talk: Node in talks:
		talk.free()
	return "" if clicks[0] == 1 and not talks.is_empty() else "A was pressed: %d clicks, %d talks." % [clicks[0], talks.size()]


func test_the_stick_walks_to_a_person_in_a_moon_hub_and_a_talks() -> String:
	var chance: RefCounted = Chance.new()
	return await chance._in_the_world(func(_world: RefCounted) -> String:
		return await _on_pad(func() -> String:
			var hub: BeltHub = chance._open(Chance.BELT) as BeltHub
			if hub == null:
				return "Nobody came to the deck."
			var person: Clickable = chance._person(hub).click
			var said: String = await _walk_and_talk(hub, person, chance._person(hub).position + Vector3(0.0, 0.1, 6.0))
			hub.free()
			return said))


func test_the_stick_walks_to_bunting_in_hullabaloo_and_a_talks() -> String:
	return await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		return await _on_pad(func() -> String:
			var at: Vector3 = hub._spots()["Bunting"]
			return await _walk_and_talk(hub, hub.bunting_click, at - Vector3(at.x, 0.0, at.z).normalized() * 7.0)))


func _dpad_fault(hub: PhobosHub) -> String:
	var pointer: DomePadPointer = hub._pad_pointer
	hub.camera.global_position = hub.camera._desired_position()
	await _tree().process_frame
	var tethered: bool = PhobosWalker.tethered
	for button: JoyButton in DPAD:
		# From a thing that has something else on that side.
		var from: Clickable = null
		var to: Clickable = null
		for start: Clickable in pointer.usable_clickables():
			pointer.set_selection(start)
			pointer.step(DPAD[button])
			if pointer.selected != start:
				from = start
				to = pointer.selected
				break
		if from == null:
			return "Nothing to step to with button %d." % button
		pointer.set_selection(from)
		_press(button)
		if pointer.selected != to:
			return "D-pad button %d didn't select." % button
		if PhobosWalker.tethered != tethered:
			return "D-pad button %d switched the tether." % button
	var picked: Clickable = pointer.selected
	_press(JOY_BUTTON_X)
	if PhobosWalker.tethered == tethered or pointer.selected != picked:
		return "X must switch the tether and nothing else."
	_press(JOY_BUTTON_X)
	if PhobosWalker.tethered != tethered or not PhobosWalker.hint_text().contains(Controls.prompt(&"moon_tether")):
		return "X must switch the tether back, and the line must name it."
	_stick(Vector2.RIGHT)
	await _tree().process_frame
	await _tree().process_frame
	if pointer.selected != null:
		return "Walking must let go of what the D-pad picked."
	_stick(Vector2.ZERO)
	return ""


func test_the_dpad_selects_all_four_ways_and_x_is_the_tether() -> String:
	if Controls.pad_label(&"moon_tether") != Controls.PAD_BUTTONS[JOY_BUTTON_X]:
		return "The tether's button reads %s." % Controls.pad_label(&"moon_tether")
	var said: String = await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		return await _on_pad(_dpad_fault.bind(hub)))
	if said != "":
		return "Hullabaloo: " + said
	var chance: RefCounted = Chance.new()
	return await chance._in_the_world(func(_world: RefCounted) -> String:
		return await _on_pad(func() -> String:
			var hub: BeltHub = chance._open(Chance.BELT) as BeltHub
			var fault: String = await _dpad_fault(hub)
			hub.free()
			return fault))


func test_a_mouse_left_lying_on_something_has_no_say() -> String:
	return await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		return await _on_pad(func() -> String:
			var under: Clickable = Clickable.hovered
			hub.walker.global_position = hub._spots()["Bunting"] + Vector3(0.0, 0.1, 1.2)
			# Animals and lumps of ice step back for whatever the mouse is on.
			var near: Clickable = Clickable.new()
			hub._clickable(near, hub.walker.global_position, Vector3.ONE * 0.2, "Look", "Look",
				func() -> bool: return Clickable.hovered in [null, near])
			Clickable.hovered = hub.console_click
			hub._process(0.0)
			var pick: Clickable = hub._nearest_pick()
			var kept: bool = Clickable.hovered == hub.console_click
			var line: String = hub._hint.text
			Clickable.hovered = under
			if pick != near or not kept:
				return "The button would use %s." % ("nothing" if pick == null else pick.verb)
			return "" if line == "Look: press %s." % Controls.prompt(&"interact") else "The line says '%s'." % line))


# --- The Belt claim ---------------------------------------------------------------

## Runs `body(claim)` in the first claim with a controller.
func _in_claim(body: Callable) -> String:
	var depth: RefCounted = Depth.new()
	var held: Dictionary = depth._scene_state()
	depth._arrive(GameState, GameState.local_player_id)
	GameState.change_belt_depth(1, GameState.local_player_id)
	BeltClaim.local_depth = 1
	var said: String = await _on_pad(func() -> String:
		var claim: BeltClaim = (load(BeltClaim.SCENE_PATH) as PackedScene).instantiate()
		claim.change_scene = func(_path: String) -> void: pass
		_tree().root.add_child(claim)
		claim.camera.global_position = claim.camera._desired_position()
		await _tree().process_frame
		await _tree().process_frame
		var fault: Variant = await body.call(claim)
		claim.free()
		return fault if fault is String else "The check did not finish.")
	depth._restore_scene_state(held)
	return said


## Steps the D-pad until a grip is picked.
func _pick_grip(claim: BeltClaim) -> bool:
	for button: JoyButton in DPAD:
		for step: int in 6:
			_press(button)
			if claim._pad_pointer.selected in claim._grips:
				return true
	return false


func test_l3_makes_a_hard_push_at_the_belt_claim() -> String:
	return await _in_claim(func(claim: BeltClaim) -> String:
		var speeds: Array[float] = []
		for hard: bool in [false, true]:
			claim.drift.hold_on(0)
			claim._pad_pointer.clear_selection()
			await _tree().process_frame
			if not _pick_grip(claim):
				return "The D-pad finds no grip."
			if claim._pad_pointer.selected == claim._grips[0]:
				return "The grip in hand is nowhere to push to."
			_hold(JOY_BUTTON_LEFT_STICK, hard)
			# A thumb that presses the stick tilts it too.
			_stick(Vector2(0.5, 0.0) if hard else Vector2.ZERO)
			await _tree().process_frame
			await _tree().process_frame
			if not claim._verb_prompt.visible or claim._verb_prompt.text != VerbPrompt.text_for(BeltClaim.VERB_PUSH):
				return "The prompt says '%s'." % claim._verb_prompt.text
			_press(JOY_BUTTON_A)
			if claim.drift.mode != DriftWalker.Mode.DRIFTING:
				return "A did not push off."
			speeds.append(claim.drift.velocity.length())
			_hold(JOY_BUTTON_LEFT_STICK, false)
			_stick(Vector2.ZERO)
		return "" if speeds[1] > speeds[0] * 1.5 else "A push with L3 held went %.2f m/s, without it %.2f." % [speeds[1], speeds[0]])


func test_the_claims_lines_name_the_buttons_in_use() -> String:
	return await _in_claim(func(claim: BeltClaim) -> String:
		for device: Controls.Device in [Controls.Device.PAD, Controls.Device.KEY]:
			Controls.last_device = device
			claim._pad_pointer.clear_selection()
			claim._process(0.0)
			var lines: Array[String] = [claim._idle_hint(), claim._grips[1].hint]
			for line: String in lines:
				if line.contains("%") or not line.contains("Hold %s for a hard push." % Controls.prompt(&"walk_run")):
					return "'%s' must name %s." % [line, Controls.prompt(&"walk_run")]
				if device == Controls.Device.PAD and line.contains("Shift"):
					return "'%s' names a key." % line
			if not lines[0].contains(Controls.move_prompt()):
				return "'%s' must say how to steer." % lines[0]
		return "")


func test_the_button_uses_the_hatch_one_holds_at_and_never_a_grip() -> String:
	return await _in_claim(func(claim: BeltClaim) -> String:
		var pick: Clickable = claim._nearest_pick()
		if pick == null or not pick.verb in [BeltClaim.VERB_BACK, BeltClaim.VERB_DROP]:
			return "At the first grip the button would use %s." % ("nothing" if pick == null else pick.verb)
		for _tip: int in 3:  # the tips about the suit's air and passing debris, each told once
			claim._toast_left = 0.0
			claim._process(0.0)
		if not claim._hint.text.contains(claim._idle_hint()):
			return "The line must still say how to push off: '%s'." % claim._hint.text
		# With nothing else at the grips there is nothing for the button to use.
		for click: Clickable in claim._verb_checks.keys():
			if not click in claim._grips:
				click.enabled = false
		claim.drift.hold_on(1)
		claim._word_grips()
		if not claim._may_push_to(0):
			return "The first grip can be pushed to from the second."
		return "" if claim._nearest_pick() == null else "The button alone would push off.")


# --- The Moon's cave --------------------------------------------------------------

func test_the_button_works_the_hatch_in_the_moon_cave() -> String:
	var held: Array = [MoonCave.local_depth, GameState.player_places.duplicate(true)]
	MoonCave.local_depth = 1
	var said: String = await _on_pad(func() -> String:
		var cave: MoonCave = (load(MoonCave.SCENE_PATH) as PackedScene).instantiate()
		cave.change_scene = func(_path: String) -> void: pass
		_tree().root.add_child(cave)
		cave.walker.global_position = MoonDepth.HATCH_UP_AT + Vector3(0.0, 0.1, 1.0)
		await _tree().process_frame
		await _tree().process_frame
		var pick: Clickable = cave._nearest_pick()
		var fault: String = ""
		if pick == null or pick.verb != MoonCave.VERB_UP:
			fault = "At the hatch the button would use %s." % ("nothing" if pick == null else pick.verb)
		elif not cave._verb_prompt.visible:
			fault = "The cave shows no prompt."
		else:
			cave._build_depth()
			for click: Variant in cave._verb_checks.keys() + cave._looks:
				if not (click as Clickable).is_inside_tree():
					fault = "A target of the old room is still asked about."
		cave.free()
		return fault)
	MoonCave.local_depth = held[0]
	GameState.player_places = held[1]
	return said
