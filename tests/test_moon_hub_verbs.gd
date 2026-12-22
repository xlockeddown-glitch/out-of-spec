extends RefCounted
## Every moon hub names its clickables and shows a verb for its pad selection.

const SCENES: Array[String] = [
	SceneSwitcher.PHOBOS_SCENE, SceneSwitcher.DEIMOS_SCENE,
	SceneSwitcher.BELT_SCENE, SceneSwitcher.MOON_HUB_SCENE, SceneSwitcher.OWN_MOON_SCENE,
	SceneSwitcher.HULLABALOO_SCENE,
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


func _make_hub(idx: int) -> PhobosHub:
	var hub: PhobosHub = (load(SCENES[idx]) as PackedScene).instantiate() as PhobosHub
	_root().add_child(hub)
	return hub


func test_space_and_tether_are_not_swallowed_by_the_pad_pointer() -> String:
	var picking: bool = _root().physics_object_picking
	var hub: PhobosHub = _make_hub(0)
	var board: Clickable = hub.board_click
	hub.walker.global_position = hub._spots()["Board"]
	var camera := Camera3D.new()
	hub.add_child(camera)
	camera.global_position = board.global_position + Vector3(0.0, 0.0, 5.0)
	camera.make_current()
	var pointer: DomePadPointer = hub.get_node("DomePadPointer") as DomePadPointer
	pointer.selected = board
	var clicks: Array[int] = [0]
	board.clicked.connect(func() -> void: clicks[0] += 1)
	# Control: the advertised interact button does accept the pick.
	var accept := InputEventJoypadButton.new()
	accept.button_index = JOY_BUTTON_A
	accept.pressed = true
	hub._unhandled_input(accept)
	var accept_worked: bool = clicks[0] == 1
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	hub._unhandled_input(space)
	var space_kept: bool = clicks[0] == 1
	var tether := InputEventJoypadButton.new()
	tether.button_index = JOY_BUTTON_DPAD_LEFT  # moon_tether's pad button, which also steps the pick
	tether.pressed = true
	hub._unhandled_input(tether)
	var tether_kept: bool = clicks[0] == 1 and pointer.selected == board
	hub.free()
	_root().physics_object_picking = picking
	if not accept_worked:
		return "the interact button should accept the pad pick (test setup)"
	if not space_kept:
		return "Space should not accept the pad pick"
	return "" if tether_kept else "moon_tether should not accept or step the pad pick"


func test_toast_beats_the_hint_and_the_mouse_hover_hint_is_the_fallback() -> String:
	var hub: PhobosHub = _make_hub(0)
	var board: Clickable = hub.board_click
	var pointer: DomePadPointer = hub.get_node("DomePadPointer") as DomePadPointer
	pointer.selected = board
	hub._toast("TOAST-X")
	hub._process(0.0)
	var toast_wins: bool = hub._hint.text == "TOAST-X"
	hub._toast_left = 0.0
	pointer.selected = null
	hub._process(0.0)
	var hovered_before: Clickable = Clickable.hovered
	Clickable.hovered = board
	hub._process(0.0)
	var hover_hint: bool = hub._hint.text == board.hint
	Clickable.hovered = hovered_before
	hub.free()
	if not toast_wins:
		return "A toast should keep the bottom line over the selected hint"
	return "" if hover_hint else "With no pad pick the hovered clickable's hint should show"


func test_camp_is_prompted_only_when_open_in_deimos_and_belt() -> String:
	var saved: Array[String] = GameState.camps_open.duplicate()
	var problems: PackedStringArray = []
	for idx: int in [1, 2]:
		var hub: PhobosHub = _make_hub(idx)
		hub.walker.global_position = Camp.position(hub._moon())
		GameState.camps_open.erase(hub._moon())
		if hub._can_prompt(hub.get("camp_click") as Clickable):
			problems.append("%s: a shut camp should not be prompted" % hub._moon())
		GameState.camps_open.append(hub._moon())
		if not hub._can_prompt(hub.get("camp_click") as Clickable):
			problems.append("%s: an open camp in reach should be prompted" % hub._moon())
		hub.free()
	GameState.camps_open = saved
	return "\n".join(problems)


func test_belt_hatch_is_not_prompted_while_hatch_pending() -> String:
	var hub: PhobosHub = _make_hub(2)
	hub.walker.global_position = hub._spots()["Hatch"]
	var was_pending: bool = BeltHub.hatch_pending
	BeltHub.hatch_pending = false
	var free_ok: bool = hub._can_prompt(hub.hatch_click)
	BeltHub.hatch_pending = true
	var pending_hidden: bool = not hub._can_prompt(hub.hatch_click)
	BeltHub.hatch_pending = was_pending
	hub.free()
	if not free_ok:
		return "The belt hatch in reach should be prompted"
	return "" if pending_hidden else "The belt hatch should not be prompted while hatch_pending"
