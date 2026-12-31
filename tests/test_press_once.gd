extends RefCounted
## One real tap, sent with Input.parse_input_event, on each timing button.

const State := preload("res://tests/test_planboard_kestrel_ui.gd")
const Fixed := preload("res://ui/minigames/fixed_points.tscn")

var _root: Window = (Engine.get_main_loop() as SceneTree).root


func test_touch_counts_on_press_and_a_second_finger_counts() -> String:
	return await _run(func() -> String:
		var button := _plain(Vector2(80, 80))
		var other := _plain(Vector2(400, 80))
		PressOnce.arm(button)
		var hits: Array[int] = [0]
		button.pressed.connect(func() -> void: hits[0] += 1)
		await _frames(1)
		_touch(button, true)
		var down := hits[0]
		_touch(button, false)
		if down != 1 or hits[0] != 1:
			return "One tap counted %d on press and %d in all." % [down, hits[0]]
		_touch(other, true)
		_tap(button, 1)
		var still_held := other.button_pressed
		_touch(other, false)
		return "" if hits[0] == 2 and still_held else "The second finger brought the count to %d with the first held: %s." % [hits[0], still_held])


func test_one_pucker_tap_and_hold() -> String:
	return await _run(func() -> String:
		GameState.quest_state[PuckerCase.QUEST_DROP] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
		GameState.pucker_state = {"mark": "q4", "day": 2}
		CoopWalkers.stand(GameState.local_player_id, Vector3(PuckerCase.ODILE_AT.x, 0, PuckerCase.ODILE_AT.y))
		if not PuckerBenchUI.open_for(_plain(Vector2.ZERO)):
			return "The jar did not open: %s" % PuckerBenchUI.reach_problem()
		var page := _root.get_tree().get_first_node_in_group(PuckerBenchUI.GROUP) as PuckerBenchUI
		await _frames(2)
		page._side.ensure_control_visible(page._drop)
		await _frames(1)
		_tap(page._drop)
		if page._taps != 1 or page._holding:
			return "One tap dripped %d times and held: %s." % [page._taps, page._holding]
		_touch(page._drop, true)
		var started: bool = page._taps == 2 and page._holding
		page._process(0.45)
		var held: bool = page._taps > 2 and page._holding
		var stopped: int = page._taps
		_touch(page._drop, false)
		page._process(0.5)
		return "" if started and held and not page._holding and page._taps == stopped else "The drip did not start, repeat and stop with the hold.")


func test_one_bench_tap_takes_one_point() -> String:
	return await _run(func() -> String:
		var fixed := Fixed.instantiate() as FixedPoints
		_root.add_child(fixed)
		GameClock.paused = false
		fixed.play(0.0, MinigameSettings.Mode.STANDARD, 3)
		fixed.set_process(false)
		await _frames(2)
		fixed.advance(BenchGame.ARM_S + 0.05)
		_tap(fixed._action_button)
		return "" if fixed.point_scores().size() == 1 else "One touch took %d points." % fixed.point_scores().size())


func test_one_snow_tap_lands_one_ball() -> String:
	return await _run(func() -> String:
		var page := SnowPage.new()
		_root.add_child(page)
		await _frames(2)
		page.game = SnowStack.new(MinigameSettings.Mode.STANDARD)
		page.game.elapsed = 1.0
		page._drop.show()
		GameClock.paused = false
		_tap(page._drop)
		var hits: int = page.game.hits
		return "" if hits == 1 else "One touch landed %d balls." % hits)


func test_one_umbra_tap_asks_once() -> String:
	return await _run(func() -> String:
		var state: Dictionary = UmbraCase.clean()
		state["stage"] = "blinked"
		GameState.umbra_state = state
		GameClock.elapsed_days = 11.25
		var sent: Array[StringName] = []
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
			sent.append(action)
			return {"ok": false, "reason": "Wait."}
		var page := UmbraNowUI.new()
		page._post = UmbraSky.CAMP
		_root.add_child(page)
		page.set_process(false)
		await _frames(2)
		if not is_instance_valid(page) or page._closing or not page._buttons.has("now"):
			return "The timing page did not open."
		var now: Button = page._buttons["now"]
		page._hold_until = 0
		_tap(now)
		await _frames(2)
		return "" if sent.count(&"umbra_now") == 1 else "One touch asked %d times." % sent.count(&"umbra_now"))


func test_one_wash_tap_sends_one_peg() -> String:
	return await _run(func() -> String:
		var day: int = GameClock.get_day_index()
		GameState.world_seed = 384
		FarmBorders.open_ground(GameState.world_seed)
		var sent: Array[StringName] = []
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
			sent.append(action)
			if action == &"wash_start":
				return {"ok": true, "ticket": 17, "reverse": false, "mode": 0, "step": 0, "pinned": 0, "hat": "", "paid": false, "level": 1}
			return {"ok": false, "reason": "Wait."}
		var page := WashLineUI.new()
		_root.add_child(page)
		page.set_process(false)
		page.start(0, day)
		await _frames(4)
		if not is_instance_valid(page) or page._closed or page._peg == null or page._peg.disabled:
			return "Peg is not ready."
		page._rest = false
		page._start_ms -= 2000
		_tap(page._peg)
		return "" if sent.count(&"wash_finish") == 1 else "One touch sent %d pegs." % sent.count(&"wash_finish"))


func _run(body: Callable) -> String:
	return await State.new()._with_state(func() -> String:
		var children := _root.get_children()
		var kept_size: Vector2i = _root.size
		var kept_scale: Vector2i = _root.content_scale_size
		var kept_touch: bool = Input.emulate_mouse_from_touch
		var kept_remote: Callable = FarmCommands.remote
		var kept_out: Dictionary = CoopWalkers.out.duplicate(true)
		var kept_block: bool = RoverController.input_blocked
		_root.size = Vector2i(1280, 720)
		_root.content_scale_size = Vector2i(1280, 720)
		Input.emulate_mouse_from_touch = true
		var problem: String = await body.call()
		for child: Node in _root.get_children():
			if child not in children:
				child.free()
		_root.size = kept_size
		_root.content_scale_size = kept_scale
		Input.emulate_mouse_from_touch = kept_touch
		FarmCommands.remote = kept_remote
		CoopWalkers.out.assign(kept_out)
		RoverController.input_blocked = kept_block
		return problem)


func _plain(at: Vector2) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(220, 72)
	button.position = at
	_root.add_child(button)
	return button


func _tap(button: Button, index: int = 0) -> void:
	_touch(button, true, index)
	_touch(button, false, index)

func _touch(button: Button, down: bool, index: int = 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = down
	event.position = _root.get_stretch_transform() * button.get_global_transform_with_canvas() * (button.size / 2.0)
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _frames(count: int) -> void:
	for _i: int in count:
		await _root.get_tree().process_frame
