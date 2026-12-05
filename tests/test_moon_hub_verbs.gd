extends RefCounted
## Every moon hub names its clickables and shows a verb for its pad selection.

const SCENES: Array[String] = [
	SceneSwitcher.PHOBOS_SCENE, SceneSwitcher.DEIMOS_SCENE,
	SceneSwitcher.BELT_SCENE, SceneSwitcher.MOON_HUB_SCENE,
]


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func test_every_hub_clickable_names_a_verb() -> String:
	var picking: bool = _root().physics_object_picking
	var problems: PackedStringArray = []
	for path: String in SCENES:
		var hub: PhobosHub = (load(path) as PackedScene).instantiate() as PhobosHub
		_root().add_child(hub)
		var clickables: Array[Node] = hub.find_children("*", "Clickable", true, false)
		if clickables.is_empty():
			problems.append("%s has no clickables" % path)
		for click: Clickable in clickables:
			if click.verb.strip_edges().is_empty() or click.verb == VerbPrompt.FALLBACK_VERB:
				problems.append("%s/%s needs a verb" % [path, hub.get_path_to(click)])
		hub.free()
	_root().physics_object_picking = picking
	return "\n".join(problems)


func test_pad_pick_shows_its_verb_until_cleared_or_a_panel_opens() -> String:
	var picking: bool = _root().physics_object_picking
	var hub: PhobosHub = (load(SCENES[0]) as PackedScene).instantiate() as PhobosHub
	_root().add_child(hub)
	var board: Clickable = hub.board_click
	hub.walker.global_position = hub._spots()["Board"]
	var camera := Camera3D.new()
	hub.add_child(camera)
	camera.global_position = board.global_position + Vector3(0.0, 0.0, 5.0)
	camera.make_current()
	var pointer: DomePadPointer = hub.get_node("DomePadPointer") as DomePadPointer
	var prompt: VerbPrompt = hub.get_node("UI/VerbPrompt") as VerbPrompt
	pointer.selected = board
	hub._process(0.0)
	var showed: bool = prompt.visible and prompt.text == VerbPrompt.text_for(board.verb)
	var hint_matches: bool = hub._hint.text == board.hint
	hub.walker.global_position += Vector3.RIGHT * (PhobosHub.REACH_M + 1.0)
	hub._process(0.0)
	var hid_out_of_reach: bool = not prompt.visible
	hub.walker.global_position = hub._spots()["Board"]
	var panel := Control.new()
	panel.add_to_group(QuestsUI.MODAL_GROUP)
	_root().add_child(panel)
	hub._process(0.0)
	var hid_for_panel: bool = not prompt.visible
	panel.free()
	hub._process(0.0)
	var restored: bool = prompt.visible
	var accept := InputEventJoypadButton.new()
	accept.button_index = JOY_BUTTON_A
	accept.pressed = true
	hub._unhandled_input(accept)
	var read_board: bool = hub._hint.text == hub._board_text()
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(DomePadPointer.MOUSE_TAKEOVER_PX, 0.0)
	hub._input(motion)
	hub._process(0.0)
	var hid_without_pick: bool = not prompt.visible
	hub.free()
	_root().physics_object_picking = picking
	if not showed or not hint_matches:
		return "The pad pick should show the board's verb and hint"
	if not hid_out_of_reach:
		return "The board should offer Read only within reach"
	if not hid_for_panel or not restored:
		return "The verb should hide behind a panel and return when it closes"
	if not read_board:
		return "Pad accept should read the selected board"
	return "" if hid_without_pick else "Moving the mouse should clear the pick and hide the verb"
