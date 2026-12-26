extends "res://tests/coop_net.gd"

const HOST := "player_1"
const FRIEND := "player_2"
const TAKE := &"take_skill_step"
const BACK := &"return_skill_step"


func test_budget_order_and_refunds() -> String:
	var host: Node = _host()
	var farm: Node = host.commands.state
	if host.commands.execute(HOST, TAKE, ["stride"]) == "" or not farm.skill_picks.is_empty():
		return _finish("A step was taken without a point.")
	farm.player_skill_xp[HOST] = {"calibration": farm.xp_for_level(13)}
	for bad: String in ["unknown", "forage_"]:
		if host.commands.execute(HOST, TAKE, [bad]) == "":
			return _finish("Took " + bad)
	for id: String in ["stride", "forage_", "hand_mining"]:
		if host.commands.execute(HOST, TAKE, [id]) != "":
			return _finish("Could not take " + id)
	var original: Array = farm.skill_picks[HOST]
	if SkillPaths.left(farm, HOST) != 0 or host.commands.execute(HOST, BACK, ["stride"]) == "":
		return _finish("Steps cost 1, 1, 2 and come off in reverse.")
	if host.commands.execute(HOST, BACK, ["hand_mining"]) != "" or SkillPaths.left(farm, HOST) != 2 or original.size() != 3:
		return _finish("Refund the whole step on a copy.")
	return _finish(host.commands.execute(HOST, TAKE, ["steering_usage"]))


func test_guest_chooses_and_each_screen_follows() -> String:
	var host: Node = _host()
	var guest: Node = _guest(host)
	var other: Node = _guest(host)
	var farm: Node = host.commands.state
	var shown: Node = other.commands.state
	var changes: Array = []
	shown.skill_picks_changed.connect(func() -> void: changes.append(shown.skill_picks.duplicate(true)))
	for player: String in [HOST, FRIEND, "player_3"]:
		farm.give_skill_xp("agronomy", farm.xp_for_level(22), player)
	if host.commands.execute(FRIEND, TAKE, ["stride", HOST]) == "" or not farm.skill_picks.is_empty():
		return _finish("The sender supplied an owner.")
	for id: String in ["as_left_residual", "sweet", "bench_time", "job_pay", "job_pay"]:
		for link: Dictionary in host._links.values():
			link.tokens = host.BURST
		var answer: Array = _request(guest, TAKE, [id])
		if not _until(func() -> bool: return not answer.is_empty()) or answer != [""]:
			return _finish("Guest failed on %s: %s" % [id, answer])
	var bytes: PackedByteArray = FarmSync.capture(farm)
	FarmCommands.guest = true
	var problem: String = FarmSync.update(bytes, shown)
	FarmCommands.guest = false
	if problem != "" or shown.skill_picks.get(FRIEND, []).size() != 4 or changes.is_empty():
		return _finish("The other screen never saw the pin. " + problem)
	var marks: Dictionary = FarmSync.marks_of(FarmSync.snapshot(farm))
	if farm.skill_picks.keys() != [FRIEND] or SkillPaths.left(farm, FRIEND) != 0:
		return _finish("A repeat cost points or changed players.")
	var answer: Array = _request(guest, BACK, ["job_pay"])
	if not _until(func() -> bool: return answer == [""]):
		return _finish("No refund answer.")
	var now: Dictionary = FarmSync.snapshot(farm)
	var part: PackedByteArray = FarmSync.part(now, FarmSync.marks_of(now), marks, [], farm)
	FarmCommands.guest = true
	problem = FarmSync.update_part(part, shown)
	FarmCommands.guest = false
	if problem != "" or shown.skill_picks[FRIEND].size() != 3 or changes.size() != 2:
		return _finish("The refund did not reach both screens.")
	var erased: Array = []
	farm.skill_picks_changed.connect(func() -> void: erased.append(true))
	farm._forget_a_guest([HOST, "player_3"] as Array[String])
	return _finish("" if farm.skill_picks.is_empty() and erased == [true] else "Forgot the friend but kept their picks.")


func test_a_pin_is_worn_only_by_its_owner() -> String:
	var saved: Dictionary = GameState.skill_picks
	var walker := WalkerModel.new()
	var problem: String = ""
	for path: Dictionary in SkillPaths.book().paths:
		GameState.skill_picks = {FRIEND: path.steps.duplicate()}
		walker.dress_suit(HOST)
		if not walker._pins.is_empty():
			problem = "The friend's pin appeared on the host."
		walker.dress_suit(FRIEND)
		if walker._pins.size() != 1 or walker._pins[0].name != path.pin:
			problem = "Missing " + str(path.pin)
		GameState.skill_picks = {FRIEND: path.steps.slice(0, 3)}
		GameState.skill_picks_changed.emit()
		if not walker._pins.is_empty():
			problem = "The pin stayed after a refund."
	walker.free()
	GameState.skill_picks = saved
	GameState.skill_picks_changed.emit()
	return problem


signal reply(answer: Variant)


func test_screen_and_toast() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var saved: Dictionary = SaveGame.snapshot()
	var remote: Callable = FarmCommands.remote
	var guest: bool = FarmCommands.guest
	var view := SkillsUI.new()
	GameState.player_skill_xp = {GameState.local_player_id: {"driving": GameState.xp_for_level(4)}}
	GameState.skill_picks = {}
	tree.root.add_child(view)
	var scale: float = tree.root.content_scale_factor
	var result: Variant = await _screen(view, tree)
	tree.root.content_scale_factor = scale
	view.free()
	FarmCommands.guest = guest
	FarmCommands.remote = remote
	SaveGame.restore(saved)
	return result if result is String else "Screen check stopped early."


## Runs `body` on a fresh screen as a guest of a host that answers when the test says so.
func _guest_screen(body: Callable) -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var saved: Dictionary = SaveGame.snapshot()
	var remote: Callable = FarmCommands.remote
	var guest: bool = FarmCommands.guest
	var scale: float = tree.root.content_scale_factor
	var view := SkillsUI.new()
	GameState.player_skill_xp = {GameState.local_player_id: {"driving": GameState.xp_for_level(4)}}
	GameState.skill_picks = {}
	tree.root.add_child(view)
	GameState.farm_loaded.emit()
	view.open()
	view._page.pressed.emit()
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return await reply
	await tree.process_frame
	var result: Variant = await body.call(view, tree)
	if is_instance_valid(view):
		view.free()
	tree.root.content_scale_factor = scale
	FarmCommands.guest = guest
	FarmCommands.remote = remote
	SaveGame.restore(saved)
	return result if result is String else "Screen check stopped early."


func test_long_footer_words_keep_both_buttons_on_screen() -> String:
	return await _guest_screen(func(view: SkillsUI, tree: SceneTree) -> String:
		var size: Vector2i = tree.root.content_scale_size
		tree.root.content_scale_size = Vector2i(1280, 720)
		tree.root.content_scale_factor = 1.25
		for words: Array in [["Give back step 4 first.", FarmCommands.MAYBE_DONE_TEXT], ["Waiting for host", "A very long refusal. ".repeat(6)]]:
			view._action.text = words[0]
			view._hint.text = words[1]
			for i: int in 3:
				await tree.process_frame
			for part: Control in [view._action, view._close_button, view._scroll]:
				if not view.get_viewport_rect().grow(1).encloses(part.get_global_rect()):
					tree.root.content_scale_size = size
					return "%s fell off the screen with '%s' (canvas %s)." % [part.name, words[0], view.get_viewport_rect().size]
		tree.root.content_scale_size = size
		return "")


func test_freeing_the_screen_during_a_request() -> String:
	return await _guest_screen(func(view: SkillsUI, tree: SceneTree) -> String:
		view._action.pressed.emit()
		if not view._pending:
			return "The request never started."
		view.free()
		reply.emit("Too late.")
		await tree.process_frame
		return "")


func test_a_refusal_after_focus_moved_names_its_step() -> String:
	return await _guest_screen(func(view: SkillsUI, tree: SceneTree) -> String:
		view._action.pressed.emit()
		view._steps["sweet"].grab_focus()
		reply.emit("Needs a point.")
		if not view._hint.text.contains("Calibration, step 1") or not view._hint.text.contains("Needs a point."):
			return "The refusal was lost or unlabelled: " + view._hint.text
		view._steps["as_left_residual"].grab_focus()
		view._action.pressed.emit()
		view._steps["sweet"].grab_focus()
		reply.emit("")
		if view._hint.text.contains("step 1:") or view._pending:
			return "A success should stay quiet."
		return "")


func test_forged_requests_are_refused() -> String:
	var host: Node = _host()
	var farm: Node = host.commands.state
	farm.player_skill_xp[HOST] = {"calibration": farm.xp_for_level(99)}
	for bad: Array in [[5], [null], [["stride"]], ["stride", "extra"], [], ["x".repeat(200)]]:
		if host.commands.execute(HOST, TAKE, bad) == "" or not farm.skill_picks.is_empty():
			return _finish("Accepted %s" % [bad])
	if host.commands.execute("player_9", TAKE, ["as_left_residual"]) == "" or not farm.skill_picks.is_empty():
		return _finish("An unknown player took a step.")
	return _finish("")


func _screen(view: SkillsUI, tree: SceneTree) -> String:
	GameState.farm_loaded.emit()
	view._process(0.01)
	if view._toast.visible:
		return "Old levels made a toast."
	view.open()
	if view._toast.visible or view._points.text != "Points to spend: 1" or not view._close_button.has_focus():
		return "Loading should show points without a toast or a risky focus."
	view._page.pressed.emit()
	await tree.process_frame
	await tree.process_frame
	for scale: float in [1.0, 1.25]:
		tree.root.content_scale_factor = scale
		view._refresh()
		await tree.process_frame
		await tree.process_frame
		for part: Control in [view._points, view._scroll, view._close_button, view._action]:
			if not view.get_viewport_rect().grow(1).encloses(part.get_global_rect()):
				return "Outside at %s: %s" % [scale, part]
		if view._paths.size.x > view._scroll.size.x:
			return "A step is clipped at %s." % scale
	var first: Button = view._steps["as_left_residual"]
	if not first.has_focus() or view._steps.size() != 24:
		return "Open on the first of 24 choices."
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = 1.0
	view._pushed[stick.axis] = 1
	tree.root.push_input(stick)
	if not first.has_focus():
		return "A held stick moved the first focus."
	var key := InputEventKey.new()
	key.keycode = KEY_RIGHT
	key.pressed = true
	tree.root.push_input(key)
	key.pressed = false
	tree.root.push_input(key)
	if not view._steps["sweet"].has_focus() or not view._action.disabled:
		return "Right should reach the next step and explain its lock."
	first.grab_focus()
	view._scroll.scroll_vertical = 40
	var at: int = view._scroll.scroll_vertical
	GameState.skill_picks_changed.emit()
	await tree.process_frame
	await tree.process_frame
	if not first.has_focus() or view._scroll.scroll_vertical != at:
		return "Refresh moved a reader."
	first.pressed.emit()
	view._action.pressed.emit()
	view._process(0.01)
	if view._points.text != "Points to spend: 0" or view._action.text != "Give back" or not first.has_focus():
		return "Take should show the new balance and land safely."
	var card: Node = view._cards["calibration"].get_child(0)
	if (card.get_child(1) as Label).text != "    " + GameState.skill_effects_text("calibration"):
		return "The skill card kept the old numbers."
	view._action.pressed.emit()
	view._process(0.01)
	if view._action.text != "Take" or not GameState.skill_picks.is_empty():
		return "Give back left a boost."
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return await reply
	view._action.pressed.emit()
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	back.pressed = true
	tree.root.push_input(back)
	if view.visible or not view._pending:
		return "B must close while waiting."
	GameState.farm_loaded.emit()
	reply.emit("Old refusal.")
	view.open()
	view._page.pressed.emit()
	if view._pending or view._hint.text.contains("Old refusal"):
		return "A late answer reached a different farm."
	view._action.pressed.emit()
	reply.emit(null)
	if not view._hint.text.contains("No answer"):
		return "Silence looks like a refusal."
	view._action.pressed.emit()
	reply.emit("Needs a point.")
	if view._hint.text != "Needs a point.":
		return "Missing refusal."
	FarmCommands.guest = false
	GameState.give_skill_xp("driving", GameState.xp_for_level(15), GameState.local_player_id)
	view._process(0.01)
	if view._toast.visible:
		return "Toast over a modal."
	view.close()
	view._process(0.01)
	if not view._toast.is_visible_in_tree():
		return "Missing point toast."
	view._process(5.0)
	view._process(0.01)
	return "" if not view._toast.visible else "Multiple points should produce one toast."
