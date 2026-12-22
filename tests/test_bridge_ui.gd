extends RefCounted
## The bridge (slice 421) on the real farm scene: the prompt, E, every button by key and pad,
## the night on the open screen, what stands there, and walking on, off, beside and under it.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const Rules: GDScript = preload("res://tests/test_bridge.gd")
const DONE_TABLE: Dictionary = { "step": 7, "gaps": 3, "matched": true, "temps": true, "cause": false, "cut": 24033, "bridged": false,
	"heard_b": false, "heard_s": false, "choice": "", "by": "", "day": -1, "signed": -1 }


## The state as it is at `stage`.
func _at_stage(stage: String, choice: String = "") -> Dictionary:
	var state: Dictionary = Rules.GREETED.duplicate()
	if stage == "":
		return {}
	if stage == "called":
		return state
	var bridge: Dictionary = DONE_TABLE.duplicate()
	match stage:
		"misfit":
			bridge.merge({ "step": 1, "gaps": 0, "matched": false, "temps": false }, true)
		"caused":
			bridge.merge({ "step": 8, "cause": true }, true)
		"bridged", "heard", "chosen":
			bridge.merge({ "step": 9, "cause": true, "bridged": true, "cut": 24000 }, true)
	if stage in ["heard", "chosen"]:
		bridge.merge({ "step": 11, "heard_b": true, "heard_s": true }, true)
	if stage == "chosen":
		bridge.merge({ "step": 12, "choice": choice, "by": "player_1", "day": GameClock.get_day_index() }, true)
	state["bridge"] = bridge
	return state


func _show_stage(stage: String, choice: String = "") -> void:
	GameState.sticks_state = _at_stage(stage, choice)
	GameState.sticks_changed.emit()


func _on_the_farm(body: Callable) -> String:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var waits: bool = GameClock.morning_waits
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	GameState.groundfall_state = {}
	GameState.sticks_state = Rules.GREETED.duplicate()
	for id: String in [BridgeCase.QUEST, BridgeCase.CHOICE_QUEST]:
		GameState.quest_state[id] = { "accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
	var farm: Node = await world._open_farm()
	await world._stand(SticksBridge.TABLE_STAND_AT)
	await world._frames(3)
	var problem: String = await body.call(world, farm)
	_shut(world)
	GameState.sticks_state = {}
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.morning_waits = waits
	return problem


func _shut(world: ClaimWorld) -> void:
	for screen: Node in world._tree().get_nodes_in_group(BridgeUI.GROUP):
		screen.free()


func _screen(world: ClaimWorld) -> BridgeUI:
	return world._tree().get_first_node_in_group(BridgeUI.GROUP) as BridgeUI


func _own(farm: Node) -> Walker:
	return farm._own_walker() as Walker


func _open(world: ClaimWorld, farm: Node) -> BridgeUI:
	_shut(world)
	var at: Vector2 = BridgeCase.spot(GameState)
	await world._stand(at if BridgeCase.is_built(GameState) else SticksBridge.TABLE_STAND_AT)
	BridgeUI.open_for(farm)
	await world._frames(3)
	return _screen(world)


func _live(screen: BridgeUI) -> Array:
	return screen._buttons.keys().filter(func(key: String) -> bool: return screen.button_for(key) != null)


func _fits(screen: BridgeUI, key: String, live: Array) -> String:
	var got: Array = _live(screen)
	got.sort()
	var want: Array = live.duplicate()
	want.sort()
	if got != want:
		return "After %s these are live: %s, not %s. (%s)" % [key, got, want, screen._message.text]
	if screen.get_viewport().gui_get_focus_owner() not in screen._stops:
		return "After %s the focus is lost." % key
	var extent: Vector2 = screen.get_viewport().get_visible_rect().size
	if screen._panel.size.x > extent.x or screen._panel.size.y > extent.y:
		return "After %s the screen is larger than the window: %s in %s" % [key, screen._panel.size, extent]
	return ""


func _pad(world: ClaimWorld, button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		world._tree().root.push_input(event)
	await world._frames(1)


## Walks the pad's focus to `key`, presses A, and checks what is live then.
func _press(world: ClaimWorld, screen: BridgeUI, key: String, live: Array) -> String:
	var button: Button = screen.button_for(key)
	if button == null:
		return "'%s' can't be pressed; live: %s" % [key, _live(screen)]
	for i: int in 12:
		if screen.get_viewport().gui_get_focus_owner() == button:
			break
		await _pad(world, JOY_BUTTON_DPAD_DOWN)
	if screen.get_viewport().gui_get_focus_owner() != button:
		return "The pad can't reach '%s'." % key
	await _pad(world, JOY_BUTTON_A)
	await world._frames(3)
	return _fits(screen, key, live)


# --- The screen ---------------------------------------------------------------

func test_the_whole_story_can_be_played_with_a_pad() -> String:
	return await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		if not farm.verb_target().has("bridge") or farm.verb_target().get("verb", "") != BridgeCase.line("verb_called"):
			return "E at the table looks at the beam: %s" % farm.verb_target()
		world._tree().root.push_input(world._press(KEY_E))
		await world._frames(3)
		var screen: BridgeUI = _screen(world)
		if screen == null or not RoverController.input_blocked:
			return "E should open the screen and hold the controls."
		var spans: Array = ["span_-10", "span_-1", "span_1", "span_10", "cut"]
		var why: String = _fits(screen, "opening", ["look"])
		var clicks: Array = [["look", ["gap", "match", "temps"]], ["temps", ["gap", "match"]], ["gap", ["gap", "match"]], ["match", ["gap"]], ["gap", ["gap"]],
			["gap", BridgeCase.CAUSES], ["careless", BridgeCase.CAUSES], ["stick", BridgeCase.CAUSES], ["temperature", spans], ["cut", spans]]
		for click: Array in clicks:
			if why == "":
				why = await _press(world, screen, click[0], Array(click[1]))
		if why != "":
			return why
		var spent: float = GameClock.elapsed_days
		if not screen._message.text.contains("33") or GameState.sticks_state.bridge.cut != 24033:
			return "The uncorrected cut should jam and say so: %s" % screen._message.text
		await _press(world, screen, "cut", spans)
		if GameClock.elapsed_days - spent > 0.5 / GameClock.HOURS_PER_DAY:
			return "The same wrong cut again costs nothing."
		for click: String in ["span_-10", "span_-10", "span_-10", "span_-1", "span_-1", "span_-1"]:
			if why == "":
				why = await _press(world, screen, click, spans)
		if why != "" or not screen._span_label.text.contains("24.000"):
			return "Six presses make 24.000 m: %s %s" % [screen._span_label.text, why]
		screen.button_for("cut").pressed.emit()
		await world._frames(4)
		if GameState.bridge_stage != "bridged":
			return "24.000 m should drop on the pins."
		screen = await _open(world, farm)
		if screen == null:
			return "On the bridge the talk should open."
		why = _fits(screen, "bridge", ["hear_b", "hear_s"])
		for click: Array in [["hear_s", ["hear_b"]], ["hear_b", ["bar", "cards"]], ["bar", ["bar", "cards"]]]:
			if why == "":
				why = await _press(world, screen, click[0], click[1])
		if why == "" and (GameState.bridge_choice != "" or screen._buttons.bar.text != BridgeCase.line("ui_sure")):
			why = "The first press only asks: %s" % screen._buttons.bar.text
		for click: Array in [["cards", ["bar", "cards"]], ["cards", ["bar"]], ["bar", ["bar"]], ["bar", ["cards"]]]:
			if why == "":
				why = await _press(world, screen, click[0], click[1])
		if why != "" or GameState.bridge_choice != "bar":
			return "Two presses choose, and two more change it: '%s' %s" % [GameState.bridge_choice, why]
		await _pad(world, JOY_BUTTON_B)
		await world._frames(3)
		return "" if not is_instance_valid(screen) and not RoverController.input_blocked else "B should close the screen."
	)


## A guest never hears GameClock.day_started, only guest_time_shown.
func test_the_night_turns_the_open_screen_on_a_guest_too() -> String:
	for guest: bool in [true, false]:
		var why: String = await _on_the_farm(_night.bind(guest))
		if why != "":
			return "%s: %s" % ["Guest" if guest else "Host", why]
	return ""


func _night(world: ClaimWorld, farm: Node, guest: bool) -> String:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 20.0)
	_show_stage("chosen", "cards")
	var screen: BridgeUI = await _open(world, farm)
	if screen == null:
		return "The screen should open on the bridge: '%s', other panel %s." % [BridgeUI.reach_problem(), QuestsUI.other_panel_open(world._tree())]
	FarmCommands.guest = guest
	var why: String = _fits(screen, "opening", ["bar"])
	if why == "":
		why = await _press(world, screen, "bar", ["bar"])  # Armed, and the day must drop that.
	GameClock.elapsed_days = GameClock.elapsed_at_hour(8, 8.0)
	if guest:
		GameClock.guest_time_shown.emit()
	else:
		GameClock.day_started.emit(GameClock.get_day_index())
	await world._frames(2)
	if why == "":
		why = _fits(screen, "the night", ["sign"])
	FarmCommands.guest = false
	if why == "" and (screen._choice.visible or screen._armed != ""):
		why = "The endings should be gone."
	return why


## What another player does shows on an open screen, and an old message goes.
func test_an_open_screen_follows_a_friend() -> String:
	return await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		_show_stage("heard")
		var screen: BridgeUI = await _open(world, farm)
		if screen == null:
			return "The screen should open on the bridge."
		_show_stage("chosen", "cards")
		GameState.sticks_state.bridge.by = "player_2"
		GameState.sticks_changed.emit()
		await world._frames(2)
		var why: String = _fits(screen, "a friend's choice", ["bar"])
		if why == "" and not screen._said.text.contains(PlayerText.glue(CoopUI.player_name("player_2", GameState))):
			why = "It should say who chose: %s" % screen._said.text
		return why
	)


# --- What stands there --------------------------------------------------------

func test_every_stage_shows_what_it_should() -> String:
	return await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		var site: SticksBridge = farm._sticks_bridge
		for case: Array in [["called", "", 1, 1, 0, 0, 0], ["misfit", "", 1, 1, 0, 0, 0], ["caused", "", 1, 1, 0, 0, 0], ["bridged", "", 1, 0, 1, 0, 0], ["chosen", "bar", 1, 0, 1, 1, 0], ["chosen", "cards", 1, 0, 1, 0, 1]]:
			_show_stage(case[0], case[1])
			await world._frames(1)
			var shown: Array = [site._called, site._misfit, site._bridge, site._bar, site._cards].map(func(node: Node3D) -> int: return int(node.visible))
			if shown != case.slice(2):
				return "%s %s shows %s, not %s." % [case[0], case[1], shown, case.slice(2)]
			if site._people.juniper.visible or site._people.aggie.visible != (case[0] != "called"):
				return "%s: the wrong people are up." % case[0]
		_show_stage("caused")
		var high: float = site._beam.position.y
		if not site._beam_sign.text.contains("33"):
			return "The sign says how far off it is: %s" % site._beam_sign.text
		GameState.sticks_state.bridge.cut = 23980
		GameState.sticks_changed.emit()
		if not site._beam_sign.text.contains("20") or site._beam.position.y >= high:
			return "A short beam should hang low and say 20: %s" % site._beam_sign.text
		_show_stage("chosen", "bar")
		GameState.sticks_state.bridge.signed = GameClock.get_day_index()
		GameState.sticks_changed.emit()
		if not site._people.juniper.visible or site._cup.visible:
			return "Juniper comes up when it is signed; the pea only with the camp there."
		GameState.quest_state.erase(BridgeCase.QUEST)
		GameState.sticks_state = {}
		GameState.sticks_changed.emit()
		return "" if not site._called.visible and not site._people.aggie.visible and not farm.verb_target().has("bridge") else "Before the call there is nothing."
	)


func test_a_missing_model_is_a_plain_box() -> String:
	var parent := Node3D.new()
	SticksBridge._prop(parent, "no_such_model", Vector3.ONE, Color.WHITE)
	var good: bool = parent.get_child_count() == 1 and parent.get_child(0) is MeshInstance3D
	parent.free()
	return "" if good else "A missing model should leave a box."


# --- Walking ------------------------------------------------------------------

func _put(world: ClaimWorld, walker: Walker, at: Vector2, up: float = 0.1) -> void:
	walker.set_physics_process(false)
	var y: float = SticksBridge.surface_y(at)
	walker.global_position = Vector3(at.x, (ClaimPatch.ground(at).y if is_nan(y) else y) + up, at.y)
	walker.velocity = Vector3.ZERO
	_say(walker)
	await world._tree().physics_frame


## What the walker's own step tells the farm, which it does not run here.
func _say(walker: Walker) -> void:
	CoopWalkers.moved(walker.global_position, walker.rotation.y, 0.0)


## Walks towards `goal` for up to `seconds`: how near it came, in meters.
func _go(world: ClaimWorld, walker: Walker, goal: Vector2, seconds: float) -> float:
	var delta: float = 1.0 / Engine.physics_ticks_per_second
	for i: int in int(seconds / delta):
		var at := Vector2(walker.global_position.x, walker.global_position.z)
		if at.distance_to(goal) < 0.15:
			break
		var to: Vector2 = (goal - at).normalized()
		walker.walk(Vector3(to.x, 0, to.y), delta)
		_say(walker)
		await world._tree().physics_frame
	return Vector2(walker.global_position.x, walker.global_position.z).distance_to(goal)


func _settle(world: ClaimWorld, frames: int = 10) -> void:
	for i: int in frames:
		await world._tree().physics_frame


func test_the_bridge_can_be_walked_from_end_to_end_and_off_its_sides() -> String:
	return await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		var rect: Rect2 = SticksBridge.deck_rect()
		for choice: String in BridgeCase.CHOICES:
			_show_stage("chosen", choice)
			await _settle(world)
			if farm._sticks_bridge._deck_body.collision_layer != 1:
				return "The deck should be solid."
			var walker: Walker = _own(farm)
			if walker == null:
				return "No walker."
			var x: float = SticksBridge.DECK_X + 0.3
			await _put(world, walker, SticksBridge.TABLE_STAND_AT)
			# Between the hatch's rock and the posts.
			for way: Vector2 in [Vector2(SticksBridge.TABLE_STAND_AT.x, rect.end.y + 0.9), Vector2(x, rect.end.y + 0.9)]:
				if await _go(world, walker, way, 4.0) > 0.2:
					return "Can't get from the table to the ramp: %s" % walker.global_position
			if await _go(world, walker, Vector2(SticksBridge.DECK_X, rect.end.y - 1.5), 4.0) > 0.2:
				return "Can't get past the posts: %s" % walker.global_position
			if await _go(world, walker, Vector2(x + 0.6, SticksBridge.SPAN_NORTH - 4.0), 6.0) > 0.2 or absf(walker.global_position.y - SticksBridge.deck_top()) > 0.1:
				return "Can't get up the ramp: %s" % walker.global_position
			if await _go(world, walker, Vector2(x + 0.6, SticksBridge.SPAN_SOUTH), 9.0) > 0.2 or absf(walker.global_position.y - SticksBridge.deck_top()) > 0.1:
				return "%s: can't get over the deck: %s" % [choice, walker.global_position]
			await _go(world, walker, Vector2(SticksBridge.DECK_X, rect.position.y + 1.5), 4.0)
			if await _go(world, walker, Vector2(SticksBridge.DECK_X, rect.position.y - 3.5), 5.0) > 0.2:
				return "Can't get down the far ramp: %s" % walker.global_position
			for side: int in [-1, 1]:
				await _put(world, walker, Vector2(SticksBridge.DECK_X + side * 0.5, -56.0))
				var off := Vector2(SticksBridge.DECK_X + side * 4.0, -56.0)
				if await _go(world, walker, off, 4.0) > 0.2:
					return "Can't step off the side: %s" % walker.global_position
				await _settle(world, 3)
				for i: int in 30:
					walker.walk(Vector3.ZERO, 1.0 / 60.0)
				_say(walker)
				if absf(walker.global_position.y - ClaimPatch.ground(off).y) > 0.4:
					return "The walker should stand on the ground beside it: %s" % walker.global_position
				# Walking into the side from the ground must not put anyone inside.
				await _go(world, walker, Vector2(SticksBridge.DECK_X, -56.0), 1.5)
				await _settle(world, 3)
				var here := Vector2(walker.global_position.x, walker.global_position.z)
				var top: float = SticksBridge.surface_y(here)
				if not is_nan(top) and walker.global_position.y < top - SticksBridge.STUCK_M:
					return "The walker is inside the deck: %s" % walker.global_position
				if await _go(world, walker, off + Vector2(side * 2.0, 0), 4.0) > 0.2:
					return "The walker can't leave the side: %s" % walker.global_position
		return ""
	)


func test_a_walker_the_bridge_appears_on_is_lifted() -> String:
	return await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		for at: Vector2 in [Vector2(80.2, -47.0), Vector2(81, -61.5), Vector2(82.8, -40.0), Vector2(81.3, -34.0)]:
			_show_stage("caused")
			await _settle(world)
			var walker: Walker = _own(farm)
			walker.set_physics_process(false)
			walker.global_position = ClaimPatch.ground(at) + Vector3.UP * 0.05
			_say(walker)  # Only now: the lift itself must hold against the farm's own step.
			_show_stage("bridged")
			await _settle(world)
			var top: float = SticksBridge.surface_y(at)
			if walker.global_position.y < top - SticksBridge.STUCK_M:
				return "At %s the walker stands at %.2f, inside the deck (%.2f)." % [at, walker.global_position.y, top]
			if await _go(world, walker, Vector2(SticksBridge.DECK_X + 0.9, -52.0), 9.0) > 0.2:
				return "From %s the walker can't walk on: %s" % [at, walker.global_position]
		return ""
	)


## The bar house, the bench and the beam wait for whoever stands in their place.
func test_solids_wait_for_the_walker_in_them() -> String:
	return await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		var site: SticksBridge = farm._sticks_bridge
		_show_stage("heard")
		await _settle(world)
		var walker: Walker = _own(farm)
		await _put(world, walker, SticksBridge.BAR_AT)
		_show_stage("chosen", "bar")
		await _settle(world)
		var house: StaticBody3D = site._bar.get_node("BarHouse/Solid")
		if house.collision_layer != 0:
			return "The bar house should wait for the walker."
		await _put(world, walker, Vector2(82.4, -56.0))
		await _settle(world)
		if house.collision_layer != 1:
			return "The bar house should be solid now."
		_show_stage("chosen", "cards")
		await _settle(world)
		return "" if house.collision_layer == 0 else "A changed mind takes the bar house away."
	)


func test_a_rover_on_the_spot_is_not_trapped() -> String:
	return await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		var site: SticksBridge = farm._sticks_bridge
		_show_stage("")  # No beam yet, or the rover would be set down on it.
		await world._park(farm, Vector2(SticksBridge.DECK_X, -56.0))
		await _settle(world, 3)
		_show_stage("bridged")
		await _settle(world)
		if site._deck_body.collision_layer != 0:
			return "The deck should wait for the rover: %s" % (farm.get(&"_rover") as Node3D).global_position
		await world._park(farm, Vector2(60, -20))
		await _settle(world)
		return "" if site._deck_body.collision_layer == 1 else "The deck should be solid once the rover has gone."
	)


## Slice 421: with the beam 100 mm short its name was cut to "end of".
func test_the_drawing_names_both_ends_whole() -> String:
	if BridgeUI.Pins.left_x(55.0, 130.0) != 0.0 or BridgeUI.Pins.left_x(230.0, 80.0) != 150.0:
		return "The left name should end by its own end, and never start off the left edge."
	if BridgeUI.Pins.right_x(380.0, 130.0, 420.0) != 290.0 or BridgeUI.Pins.right_x(200.0, 80.0, 420.0) != 200.0:
		return "The right name should start by its own end, and never run off the right edge."
	return ""
